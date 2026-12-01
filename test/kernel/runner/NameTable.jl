# ============================================================================
# The table of names of a commit.
#
# For each source unit of the repository (`SourceUnit.jl`): its file, its lines,
# its kind, the names that it defines and the names that it uses. A name is the
# module that owns the binding and the name in it, such as
# `ProjecturedKernel.CellModule.Cell`. A worker writes the table for the code
# that it loaded: for a method, the names come from its lowered code and from
# the types of its signature, so a name that a macro writes counts; for another
# unit, from its parsed code. The runner reads the table of a tested commit to
# choose the parts of a change outside a function by the names of the change.
# ============================================================================

"""
    NameTableRow

One source unit in the table of names: `file`, its path in the repository; `first` and
`last`, its lines; `kind`, the kind of the unit ([`SourceUnit`](@ref)); `defines`, the names
that it defines; and `uses`, the names that it uses, of the repository and of
[`NAME_TABLE_READERS`](@ref).
"""
struct NameTableRow
    file::String
    first::Int
    last::Int
    kind::Symbol
    defines::Vector{String}
    uses::Vector{String}
end

"""
    NAME_TABLE_READERS

The functions of Julia that read the code itself, by their names, and what each reads, as
the `reads` of a `TestPart` says it: a part that executed a unit that uses one of them can
see a change of that kind without a call of the changed code.
"""
const NAME_TABLE_READERS = Dict(
    "Base.Docs.doc" => :docstrings, "Base.Docs._doc" => :docstrings, "Base.Docs.meta" => :docstrings,
    "Base.Docs.Binding" => :docstrings, "Base.Docs.MultiDoc" => :docstrings,
    "Base.Docs.DocStr" => :docstrings, "Base.Docs.modules" => :docstrings,
    "Base.methods" => :method_tables, "Base.hasmethod" => :method_tables, "Base.which" => :method_tables,
    "Base.applicable" => :method_tables, "Base.visit" => :method_tables,
    "Base.names" => :module_names)

_qualified_name(owner::Module, name::Symbol) = string(join(fullname(owner), "."), ".", name)

# The names of the types in `type`, a type of a signature, into `found`; a function type
# names no type.
function _type_names!(found::Set{String}, type, seen::IdSet{Any} = IdSet{Any}())
    type in seen && return found
    push!(seen, type)
    if type isa UnionAll
        _type_names!(found, type.body, seen)
    elseif type isa Union
        _type_names!(found, type.a, seen)
        _type_names!(found, type.b, seen)
    elseif type isa TypeVar
        _type_names!(found, type.ub, seen)
    elseif type isa DataType
        type <: Function && isdefined(type, :instance) && return found
        push!(found, _qualified_name(type.name.module, type.name.name))
        foreach(parameter -> _type_names!(found, parameter, seen), type.parameters)
    end
    found
end

# The names that the lowered code of `method` uses, into `found`.
function _lowered_names!(found::Set{String}, method::Method)
    source = try
        Base.uncompressed_ir(method)
    catch
        return found
    end
    function walk(value)
        if value isa GlobalRef
            push!(found, _qualified_name(Base.binding_module(value.mod, value.name), value.name))
        elseif value isa Expr
            foreach(walk, value.args)
        elseif value isa Type
            _type_names!(found, value)
        end
    end
    foreach(walk, source.code)
    found
end

# The symbols in the parsed code `expression`, without the quoted ones, such as the name
# of a field in `a.b`.
function _code_symbols!(found::Set{Symbol}, expression)
    if expression isa Symbol
        push!(found, expression)
    elseif expression isa Expr
        foreach(argument -> _code_symbols!(found, argument), expression.args)
    end
    found
end

# The function that `method` adds a method to, or `nothing`: for a method with keywords,
# the function that the keywords go to.
function _method_function(method::Method)
    signature = Base.unwrap_unionall(method.sig)
    signature isa DataType && !isempty(signature.parameters) || return nothing
    callee = signature.parameters[1]
    callee isa DataType && isdefined(callee, :instance) || return nothing
    instance = callee.instance
    if instance === Core.kwcall && length(signature.parameters) >= 3
        callee = signature.parameters[3]
        callee isa DataType && isdefined(callee, :instance) || return nothing
        instance = callee.instance
    end
    instance
end

# Call `visit(method)` for each method of the session.
function _each_method(visit)
    if isdefined(Core, :methodtable)
        Base.visit(visit, getglobal(Core, :methodtable))
        return
    end
    seen = Set{Method}()
    for owner in Base.loaded_modules_array(), name in names(owner; all = true, imported = true)
        isdefined(owner, name) || continue
        value = try
            getglobal(owner, name)
        catch
            continue
        end
        (value isa Function || value isa Type) || continue
        for method in methods(value)
            method in seen || (push!(seen, method); visit(method))
        end
    end
end

"""
    compute_name_table(root) -> Vector{NameTableRow}

The table of names of the code that this session loaded from the repository at `root`:
one row for each source unit, but a module, of each file under `root` that defines a
method. A method
gives its unit the names of its lowered code and of its signature, and the name of its
function; each other unit of such a file gives the names of its parsed code, in the module
of the methods of the file, and the name that it defines. A name of another module than of
the repository stays only when it is one of [`NAME_TABLE_READERS`](@ref).
"""
function compute_name_table(root::AbstractString)
    prefix = rstrip(root, '/') * "/"
    units = Dict{String, Vector{SourceUnit}}()
    module_of = Dict{Tuple{String, Int}, Module}()                 # of a unit, by its methods
    scope_module_of = Dict{Tuple{String, String}, Module}()        # of a scope of a file, by its methods
    defines = Dict{Tuple{String, Int}, Set{String}}()
    uses = Dict{Tuple{String, Int}, Set{String}}()
    owners = Set{Module}()
    _each_method() do method
        file = String(method.file)
        startswith(file, prefix) && isfile(file) || return
        relative = file[length(prefix) + 1:end]
        found = get!(units, relative) do
            something(read_source_units(read(file, String)), SourceUnit[])
        end
        # The innermost unit of the line: a module holds the units inside it, which follow it.
        k = findlast(unit -> unit.kind !== :module && unit.first <= method.line <= unit.last, found)
        k === nothing && return
        get!(module_of, (relative, k), method.module)
        get!(scope_module_of, (relative, found[k].scope), method.module)
        push!(owners, Base.moduleroot(method.module))
        _lowered_names!(get!(Set{String}, uses, (relative, k)), method)
        _type_names!(get!(Set{String}, uses, (relative, k)), method.sig)
        instance = _method_function(method)
        instance === nothing || push!(get!(Set{String}, defines, (relative, k)),
                                      _qualified_name(parentmodule(instance), nameof(instance)))
    end
    is_kept(name) = haskey(NAME_TABLE_READERS, name) ||
        any(owner -> startswith(name, string(nameof(owner), ".")), owners)
    rows = NameTableRow[]
    for (file, found) in units, (k, unit) in enumerate(found)
        unit.kind === :module && continue
        # A unit with no method takes the module of the methods of its scope; with none,
        # it gives no names, so a change of it goes by the folders of its file.
        owner = get(module_of, (file, k), get(scope_module_of, (file, unit.scope), nothing))
        used = get!(Set{String}, uses, (file, k))
        defined = get!(Set{String}, defines, (file, k))
        if unit.kind !== :function && owner !== nothing
            for symbol in _code_symbols!(Set{Symbol}(), unit.code)
                isdefined(owner, symbol) || continue
                push!(used, _qualified_name(Base.binding_module(owner, symbol), symbol))
            end
            unit.name !== Symbol("") && isdefined(owner, unit.name) &&
                push!(defined, _qualified_name(owner, unit.name))
        end
        push!(rows, NameTableRow(file, unit.first, unit.last, unit.kind,
                                 sort!(collect(defined)), sort!(filter(is_kept, collect(used)))))
    end
    sort!(rows; by = row -> (row.file, row.first))
end

"""
    write_name_table!(path, rows)

Write the table of names `rows` into the file `path`, one row on each line:
`FILE FIRST LAST KIND DEFINES USES`, with a tab between the fields and a comma between the
names. A `path` that ends with `.gz` is packed with `gzip`.
"""
function write_name_table!(path::AbstractString, rows::AbstractVector{NameTableRow})
    write_text_file!(path) do io
        for row in rows
            println(io, row.file, '\t', row.first, '\t', row.last, '\t', row.kind, '\t',
                    join(row.defines, ','), '\t', join(row.uses, ','))
        end
    end
end

"""
    read_name_table(path) -> Vector{NameTableRow}

The table of names that [`write_name_table!`](@ref) wrote into the file `path`.
"""
function read_name_table(path::AbstractString)
    rows = NameTableRow[]
    open_text_file(path) do io
        for line in eachline(io)
            fields = split(line, '\t')
            length(fields) == 6 || continue
            names(text) = String[String(name) for name in split(text, ',') if !isempty(name)]
            push!(rows, NameTableRow(String(fields[1]), parse(Int, fields[2]), parse(Int, fields[3]),
                                     Symbol(fields[4]), names(fields[5]), names(fields[6])))
        end
    end
    rows
end

"""
    join_name_tables!(path, paths) -> Int

Join the tables of names `paths`, each of the code that one job loaded, into the file
`path`, and give the count of its rows. Two rows of the same unit become one, with the
names of both.
"""
function join_name_tables!(path::AbstractString, paths::AbstractVector{<:AbstractString})
    joined = Dict{Tuple{String, Int, Int}, NameTableRow}()
    for source in paths, row in read_name_table(source)
        key = (row.file, row.first, row.last)
        other = get(joined, key, nothing)
        joined[key] = other === nothing ? row :
            NameTableRow(row.file, row.first, row.last, row.kind, sort!(union(other.defines, row.defines)),
                         sort!(union(other.uses, row.uses)))
    end
    rows = sort!(collect(values(joined)); by = row -> (row.file, row.first))
    write_name_table!(path, rows)
    length(rows)
end

"""
The modules of ProjecturEd, their names and their docstrings as text, for a language that has no list of
the names of a program and no docstrings. The assistant answers from it which modules, types and
functions there are and what each one does. Julia reads its loaded modules one time, when it expands
[`@julia_text`](@ref), and the functions here answer from the text.
"""
module ToolNames

import ProjecturedKernel, ProjecturedPlatform
using ProjecturedKernel.ToolModule: ToolModule
using ProjecturedPlatform.DomainModule: is_domain_placeholder

# A text has one record for each module, for each name, or for each docstring. The marks between the
# records and between their parts are the separators of ASCII, which no docstring has.
const RECORD_END = '\x1e'
const PART_END = '\x1f'

"""
What the tools say about a name of a module in place of its value. `module_name` and `name` say where
the value is at home, so two names of one value have equal answers. `marks` has a letter for each fact:

- `t`, `f` or `v`: the value is a type, a function, or another value;
- `e`: the module exports the name;
- `s`: a list of the types of the module has the name;
- `c`: the name is one that `@document` writes beside a type;
- `b`: a supertype of the type has the mark of the assistant and the type has none;
- `a`: the mark of the assistant offers the name;
- `p`: the mark offers the name, and the type is a placeholder that a domain makes for the editor.

`start` and `stop` are the place of its docstrings in the text of the docstrings. A type with the letter
`l` has no docstring, and the list of its fields stands there.
"""
struct ToolName
    module_name::Symbol
    name::Symbol
    marks::String
    start::Int
    stop::Int
end

"What the tools say about a module in place of the module: its name, its name with the modules around it, the name that its package gives it, whether it is a package, and the places of its names and of its docstrings."
struct ToolModuleName
    name::Symbol
    path::Symbol
    bound_name::Symbol
    kind::String
    names_start::Int
    names_stop::Int
    start::Int
    stop::Int
end

# ── the text, which only Julia writes ──

"The literal text that `expression` gives in Julia when the program is written."
macro julia_text(expression)
    return Base.invokelatest(Core.eval, __module__, expression)::String
end

"The text of the docstrings of a binding: for each one its signature, which is empty for the one of the generic function, and its text."
function write_docstrings(docs)
    parts = String[]
    for (signature, text) in docs
        any(mark -> occursin(mark, text), (RECORD_END, PART_END)) && error("a docstring has a mark of the table of names: ", signature)
        push!(parts, signature === Union{} ? "" : string(signature), text)
    end
    return join(parts, PART_END)
end

"The modules that the tools can name: those of the whole surface with the name that their package gives them, the packages, and each other module that owns a marked name."
function collect_named_modules(marked)
    packages = ToolModule._collect_surface_packages()
    rows = Tuple{Symbol, Module, String}[(nameof(package), package, "package") for package in packages]
    append!(rows, [(name, owner, "surface") for (name, owner) in ToolModule._collect_surface_modules()])
    append!(rows, [(nameof(owner), owner, "other") for owner in keys(marked) if Base.moduleroot(owner) in packages && !any(row -> row[2] === owner, rows)])
    return rows
end

"The names that the mark of the assistant offers, by their modules: those of `collect_marked_api` when it refuses the types for which `exclude` is true."
find_marked_names(exclude) = Dict{Module, Set{Symbol}}(entry.module_ => Set{Symbol}(first.(entry.names)) for entry in ToolModule.collect_marked_api(; exclude))

"Whether Julia knows the module and the name of `value`. A union has none."
has_home(value) = value isa Function || (value isa Type && Base.unwrap_unionall(value) isa DataType)

"The module and the name where the value of `owner.name` is at home."
function find_home(owner::Module, name::Symbol, value)
    has_home(value) && isdefined(parentmodule(value), nameof(value)) &&
        getfield(parentmodule(value), nameof(value)) === value && return (parentmodule(value), nameof(value))
    return (which(owner, name), name)
end

"The docstrings of `owner.name`. A union with no docstring has none, and Julia stops at the question for its module."
collect_docstrings(owner::Module, name::Symbol, value) =
    !(value isa Type) || has_home(value) ? ToolModule._collect_binding_docs(owner, name) :
    ToolModule._collect_docs_of_binding(Base.Docs.Binding(owner, name))

"The three texts of the table: the modules, their names, and the docstrings."
function write_tool_names()
    offered = find_marked_names(is_domain_placeholder)
    marked = find_marked_names(type -> false)
    module_rows, name_rows, docstring_rows = String[], String[], String[]
    name_place, docstring_place = Ref(1), Ref(1)
    # A docstring that two names share is in the text one time.
    places = Dict{String, Tuple{Int, Int}}()
    write_place!(docs) = get!(places, write_docstrings(docs)) do
        text = write_docstrings(docs)
        isempty(text) && return (1, 0)
        push!(docstring_rows, text)
        start = docstring_place[]
        docstring_place[] += ncodeunits(text) + 1
        return (start, start + ncodeunits(text) - 1)
    end
    for (bound_name, owner, kind) in collect_named_modules(marked)
        types = Set{Symbol}(first(pair) for pair in ToolModule._struct_types(owner))
        exported = Set{Symbol}(name for name in names(owner) if name !== nameof(owner))
        start = name_place[]
        for name in sort!(names(owner; all = true))
            isdefined(owner, name) && !ToolModule._is_gensym_name(String(name)) || continue
            value = getfield(owner, name)
            value isa Module && !(name in exported) && continue
            docs = collect_docstrings(owner, name, value)
            is_named = name in exported || name in types || name in get(marked, owner, Set{Symbol}())
            is_named || !isempty(docs) || continue
            marks = string(value isa Type ? 't' : value isa Function ? 'f' : 'v', name in exported ? "e" : "", name in types ? "s" : "",
                ToolModule._is_schema_variant(owner, name, value) ? "c" : "",
                ToolModule._is_family_member(value, ToolModule._binding_doc(owner, name)) ? "b" : "",
                !(name in get(marked, owner, Set{Symbol}())) ? "" : name in get(offered, owner, Set{Symbol}()) ? "a" : "p")
            home, home_name = find_home(owner, name, value)
            place = write_place!(docs)
            if 's' in marks && !('c' in marks) && isempty(docs) && !isempty(fieldnames(value))
                marks *= "l"
                place = write_place!(["fields" => join(("- `$(field)::$(fieldtype(value, field))`" for field in fieldnames(value)), "\n")])
            end
            row = string(RECORD_END, join((name, marks, home === owner ? "" : nameof(home), home_name === name ? "" : home_name, place...), PART_END), PART_END)
            push!(name_rows, row)
            name_place[] += ncodeunits(row)
        end
        place = write_place!(ToolModule._collect_binding_docs(parentmodule(owner), nameof(owner)))
        push!(module_rows, join((nameof(owner), join(fullname(owner), '.'), bound_name, kind, start, name_place[] - 1, place...), PART_END))
    end
    return (join(string(RECORD_END, row) for row in module_rows), join(name_rows), join(docstring_rows, RECORD_END))
end

const JULIA_TEXTS = Ref{Any}(nothing)
get_julia_text(number::Int) = (JULIA_TEXTS[] === nothing && (JULIA_TEXTS[] = write_tool_names()); JULIA_TEXTS[][number])

const MODULE_TEXT = @julia_text get_julia_text(1)
const NAME_TEXT = @julia_text get_julia_text(2)
const DOCSTRING_TEXT = @julia_text get_julia_text(3)

# ── the answers from the text ──

"The modules of the table, in the order of the whole surface."
function list_tool_modules()
    rows = ToolModuleName[]
    for record in split(MODULE_TEXT[2:end], RECORD_END)
        push!(rows, make_tool_module(record))
    end
    return rows
end

function make_tool_module(record)
    parts = split(record, PART_END)
    return ToolModuleName(Symbol(parts[1]), Symbol(parts[2]), Symbol(parts[3]), String(parts[4]), parse(Int, parts[5]), parse(Int, parts[6]), parse(Int, parts[7]),
        parse(Int, parts[8]))
end

"The first record of `text` from the byte `start` on whose first part is `name`, or `nothing`."
function find_tool_record(text::String, name::Symbol, start::Int)
    found = findnext(string(RECORD_END, name, PART_END), text, start)
    found === nothing && return nothing
    stop = findnext(RECORD_END, text, last(found))
    return (first(found), String(text[first(found) + 1:(stop === nothing ? ncodeunits(text) : stop - 1)]))
end

"The row of the module with the name `name`, or `nothing`."
function find_tool_module(name::Symbol)
    found = find_tool_record(MODULE_TEXT, name, 1)
    return found === nothing ? nothing : make_tool_module(found[2])
end

"The names of the module with the name `module_name`, each with what the tools say about it."
function list_tool_names(module_name::Symbol)
    found = Pair{Symbol, ToolName}[]
    row = find_tool_module(module_name)
    (row === nothing || row.names_stop < row.names_start) && return found
    for record in split(NAME_TEXT[row.names_start + 1:row.names_stop], RECORD_END)
        parts = split(record, PART_END)
        name = Symbol(parts[1])
        push!(found, name => make_tool_name(module_name, name, parts))
    end
    return found
end

function make_tool_name(module_name::Symbol, name::Symbol, parts)
    home = isempty(parts[3]) ? module_name : Symbol(parts[3])
    home_name = isempty(parts[4]) ? name : Symbol(parts[4])
    return ToolName(home, home_name, String(parts[2]), parse(Int, parts[5]), parse(Int, parts[6]))
end

"What the tools say about the name `name` of the module with the name `module_name`, or `nothing`."
function find_tool_name(module_name::Symbol, name::Symbol)
    row = find_tool_module(module_name)
    row === nothing && return nothing
    found = find_tool_record(NAME_TEXT, name, row.names_start)
    (found === nothing || found[1] > row.names_stop) && return nothing
    return make_tool_name(module_name, name, split(found[2], PART_END))
end

has_tool_mark(value::ToolName, mark::Char) = mark in value.marks

"The docstrings of a name: the signature of each one, which is empty for the one of the generic function, and its text."
list_tool_docstrings(value::ToolName) = has_tool_mark(value, 'l') ? Pair{String, String}[] : read_docstrings(value.start, value.stop)

"The docstrings of a module."
list_tool_docstrings(row::ToolModuleName) = read_docstrings(row.start, row.stop)

"The list of the fields of a type that has no docstring, or an empty text."
find_tool_fields(value::ToolName) = has_tool_mark(value, 'l') ? last(only(read_docstrings(value.start, value.stop))) : ""

function read_docstrings(start::Int, stop::Int)
    found = Pair{String, String}[]
    stop < start && return found
    parts = split(DOCSTRING_TEXT[start:thisind(DOCSTRING_TEXT, stop)], PART_END)
    for index in 1:2:length(parts)
        push!(found, String(parts[index]) => String(parts[index + 1]))
    end
    return found
end

end # module

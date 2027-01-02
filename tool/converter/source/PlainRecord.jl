# A plain record of code, of a type or of a method: a list with symbols, texts and whole numbers. Two processes of Julia
# compare the methods of one program with it, and a process can send code to the other one. So this file uses only `Base`.

"A value that has no record. `text` says what it is."
struct NoRecord <: Exception
    text::String
end

Base.showerror(io::IO, exception::NoRecord) = print(io, exception.text, " has no plain record")

"""
What a record needs beside its value.

- `roots`: the root modules of the program. They can have another place in the other process, so a record has their number.
- `reads_code`: whether the record is only for a comparison. Then a note about a line has no place, and a function or a type with a name
  that Julia made, such as `#get_sum#12`, stands with its methods, because its number is another one in each process.
- `variables`: the type variables around the value.
- `hidden`: the functions and types with such a name whose methods the record has around the value.
"""
struct Recorder
    roots::Vector{Module}
    reads_code::Bool
    variables::Vector{TypeVar}
    hidden::Vector{Any}
end

Recorder(roots::Vector{Module}, reads_code::Bool) = Recorder(roots, reads_code, TypeVar[], Any[])

"Whether Julia made the name, as for a closure or for the body of a method with keywords."
is_made_name(name::Symbol) = occursin('#', string(name))

"The name without the numbers that Julia counts in each process."
remove_name_numbers(name::Symbol) = Symbol(replace(string(name), r"\d+" => ""))

"The place of a module: the number of its root in the program, or the name and the identifier of its package, and then the names on the way to it."
function record_module(recorder::Recorder, owner::Module)
    names = Symbol[]
    while !(owner in recorder.roots) && parentmodule(owner) !== owner
        pushfirst!(names, nameof(owner))
        owner = parentmodule(owner)
    end
    place = findfirst(==(owner), recorder.roots)
    place === nothing || return Any[:module, place, names...]
    package = Base.PkgId(owner)
    return Any[:module, string(something(package.uuid, "")), string(package.name), names...]
end

function read_module(roots, record)
    if record[2] isa Int
        owner, names = roots[record[2]], record[3:end]
        owner === nothing && throw(NoRecord("a module that did not load"))
    else
        package = isempty(record[2]) ? Base.PkgId(record[3]) : Base.PkgId(Base.UUID(record[2]), record[3])
        owner, names = record[3] == "Main" ? Main : record[3] == "Core" ? Core : Base.root_module(package), record[4:end]
    end
    return foldl((outer, name) -> Base.invokelatest(getglobal, outer, name)::Module, names; init = owner)
end

"The record of `value`. It throws a `NoRecord` for a value that another process can not have, such as an address."
function make_record(recorder::Recorder, @nospecialize(value))
    value isa Union{Symbol, String, Int, Nothing} && return value
    value isa Expr && return Any[:code, value.head, Any[make_record(recorder, part) for part in value.args if !(recorder.reads_code && part isa LineNumberNode)]...]
    value isa LineNumberNode && return recorder.reads_code ? nothing : Any[:line, value.line, value.file]
    value isa QuoteNode && return Any[:quoted, make_record(recorder, value.value)]
    value isa GlobalRef && return record_global_name(recorder, value)
    value isa Module && return record_module(recorder, value)
    value isa Union{Type, TypeVar, Core.TypeofVararg} && return record_type(recorder, value)
    value isa Function && Base.issingletontype(typeof(value)) && return record_function(recorder, value)
    value isa Regex && return Any[:pattern, value.pattern, Int(value.compile_options), Int(value.match_options)]
    value isa Union{Ptr, Task, Method, Core.MethodInstance, Core.CodeInfo, IO} && throw(NoRecord(string("a value of the type ", typeof(value))))
    type = make_record(recorder, typeof(value))
    isprimitivetype(typeof(value)) && return Any[:number, type, bytes2hex(reinterpret(UInt8, [value]))]
    value isa Array && return Any[:array, type, Any[size(value)...], (make_record(recorder, item) for item in value)...]
    any(place -> !isdefined(value, place), 1:nfields(value)) && throw(NoRecord(string("a value of the type ", typeof(value), " with an empty field")))
    return Any[:value, type, (make_record(recorder, getfield(value, place)) for place in 1:nfields(value))...]
end

function record_global_name(recorder::Recorder, reference::GlobalRef)
    if recorder.reads_code && is_made_name(reference.name) && Base.invokelatest(isdefined, reference.mod, reference.name)
        return Any[:made_name, make_record(recorder, Base.invokelatest(getglobal, reference.mod, reference.name))]
    end
    return Any[:name, record_module(recorder, reference.mod), reference.name]
end

function record_function(recorder::Recorder, value::Function)
    name, owner = nameof(value), parentmodule(value)
    is_made_name(name) || return Any[:function, record_module(recorder, owner), name]
    return Any[:made_function, record_made_methods(recorder, name, typeof(value))]
end

"The methods of a function or of a closure with a name that Julia made, in the order of their lines."
function record_made_methods(recorder::Recorder, name::Symbol, type::Type)
    recorder.reads_code || throw(NoRecord("a function without a name"))
    place = findfirst(==(type), recorder.hidden)
    place === nothing || return Any[:made_above, place]
    push!(recorder.hidden, type)
    found = [match.method for match in Base._methods_by_ftype(Tuple{type, Vararg{Any}}, -1, Base.get_world_counter())]
    records = Any[record_method(recorder, method) for method in sort!(found; by = method -> (method.line, string(method.sig)))]
    pop!(recorder.hidden)
    return Any[:methods, remove_name_numbers(name), records...]
end

function record_type(recorder::Recorder, @nospecialize(type))
    record_part(part) = make_record(recorder, part)
    if type isa TypeVar
        place = findlast(==(type), recorder.variables)
        place === nothing && throw(NoRecord(string("the type variable ", type.name)))
        return Any[:variable, place]
    elseif type isa Core.TypeofVararg
        return Any[:rest, (isdefined(type, name) ? record_part(getfield(type, name)) : nothing for name in (:T, :N))...]
    elseif type isa Union
        return Any[:union, record_part(type.a), record_part(type.b)]
    elseif type isa UnionAll
        whole = Base.unwrap_unionall(type)
        whole isa DataType && whole.name.wrapper === type && !is_made_name(whole.name.name) && return Any[:type, record_module(recorder, whole.name.module), whole.name.name]
        variable = type.var
        bounds = (record_part(variable.lb), record_part(variable.ub))
        push!(recorder.variables, variable)
        body = record_part(type.body)
        pop!(recorder.variables)
        return Any[:where, remove_name_numbers(variable.name), bounds..., body]
    elseif type === Union{}
        return Any[:no_type]
    elseif !(type isa DataType)                             # `Type{Int}` in newer versions of Julia
        return Any[:type_of, record_part(type.T)]
    elseif type.name === Type.body.name
        return Any[:type_of, record_part(type.parameters[1])]
    end
    type <: Function && isdefined(type, :instance) && return Any[:type_of_function, record_function(recorder, type.instance)]
    parts = (record_part(part) for part in type.parameters)
    is_made_name(type.name.name) && return Any[:made_type, record_made_methods(recorder, type.name.name, type.name.wrapper), parts...]
    return Any[:type, record_module(recorder, type.name.module), type.name.name, :with, parts...]
end

"Whether a call can still reach the method, so no newer method has the same types."
function is_active(method::Method)
    found = Base._which(method.sig; world = Base.get_world_counter(), raise = false)
    return found !== nothing && found.method === method
end

"Whether the method belongs to a closure or to a function with a name that Julia made. It stands in the record of the code that uses it."
function is_made_method(method::Method)
    type = Base.unwrap_unionall(Base.unwrap_unionall(method.sig).parameters[1])
    type isa DataType && type <: Function || return false
    return is_made_name(isdefined(type, :instance) ? nameof(type.instance) : type.name.name)
end

"""
The record of a method: its types and its code. It has no line, because Julia 1.14 gives a method from `@eval` the line of its head, and
a method from the same code in a call of `eval` the line of its body.
"""
function record_method(recorder::Recorder, method::Method)
    isdefined(method, :generator) && throw(NoRecord("a method that makes its code from its types"))
    isdefined(method, :source) || throw(NoRecord("a method without code"))
    variables = copy(recorder.variables)
    empty!(recorder.variables)
    signature = make_record(recorder, method.sig)
    code = Any[make_record(recorder, statement) for statement in Base.uncompressed_ast(method).code]
    copyto!(resize!(recorder.variables, length(variables)), variables)
    return Any[:method, signature, Int(method.nargs), Int(method.isva), code...]
end

"""
The record of what the name `name` of the module `owner` means. A type of this name stands with its fields, and a function stands
without its methods, because each method has a record of its own.
"""
function record_definition(recorder::Recorder, owner::Module, name::Symbol)
    value = Base.invokelatest(getglobal, owner, name)
    plain = value isa Type ? Base.unwrap_unionall(value) : nothing
    plain isa DataType && plain.name.name === name && plain.name.module === owner || return Any[:meaning, name, make_record(recorder, value)]
    variables = TypeVar[]
    while value isa UnionAll
        push!(variables, value.var)
        value = value.body
    end
    bounds = Any[]
    for variable in variables
        push!(bounds, Any[variable.name, make_record(recorder, variable.lb), make_record(recorder, variable.ub)])
        push!(recorder.variables, variable)
    end
    is_primitive, is_abstract = isprimitivetype(plain), isabstracttype(plain)
    record = Any[:definition, name, bounds, make_record(recorder, supertype(plain)), Int(is_abstract), Int(is_primitive), Int(ismutabletype(plain)), is_primitive ? Int(sizeof(plain)) : 0,
        (Any[fieldname(plain, place), make_record(recorder, fieldtype(plain, place)), Int(isconst(plain, place)), Int(Base.isfieldatomic(plain, place))] for place in 1:(is_abstract || is_primitive ? 0 : fieldcount(plain)))...]
    resize!(recorder.variables, length(recorder.variables) - length(variables))
    return record
end

"Whether two records are equal, also in the types of their numbers and texts."
is_same_record(left, right) = left === right
is_same_record(left::Vector{Any}, right::Vector{Any}) = length(left) == length(right) && all(((one, other),) -> is_same_record(one, other), zip(left, right))

"The value of a record that `make_record` made for another process. `roots` are the root modules of the program in this process."
read_record(roots::Vector, record, variables::Vector{TypeVar} = TypeVar[]) = record
function read_record(roots::Vector, record::Vector{Any}, variables::Vector{TypeVar} = TypeVar[])
    kind = record[1]
    read_part(part) = read_record(roots, part, variables)
    read_parts(from) = Any[read_part(part) for part in record[from:end]]
    kind === :code && return Expr(record[2], read_parts(3)...)
    kind === :line && return LineNumberNode(record[2], record[3])
    kind === :quoted && return QuoteNode(read_part(record[2]))
    kind === :name && return GlobalRef(read_module(roots, record[2]), record[3])
    kind === :module && return read_module(roots, record)
    kind === :function && return Base.invokelatest(getglobal, read_module(roots, record[2]), record[3])
    kind === :type_of_function && return typeof(read_part(record[2]))
    kind === :pattern && return Regex(record[2], record[3] % UInt32, record[4] % UInt32)
    kind === :number && return only(reinterpret(read_part(record[2]), hex2bytes(record[3])))
    kind === :array && return copyto!(read_part(record[2])(undef, record[3]...), read_parts(4))
    if kind === :value
        fields = read_parts(3)
        return ccall(:jl_new_structv, Any, (Any, Ptr{Any}, UInt32), read_part(record[2]), fields, length(fields))
    end
    kind === :variable && return variables[record[2]]
    kind === :rest && return record[2] === nothing ? Vararg : record[3] === nothing ? Vararg{read_part(record[2])} : Vararg{read_part(record[2]), read_part(record[3])}
    kind === :union && return Union{read_part(record[2]), read_part(record[3])}
    kind === :no_type && return Union{}
    kind === :type_of && return Type{read_part(record[2])}
    if kind === :where
        variable = TypeVar(record[2], read_part(record[3]), read_part(record[4]))
        return UnionAll(variable, read_record(roots, record[5], [variables; variable]))
    end
    kind === :type || error("a record can not start with ", kind)
    type = Base.invokelatest(getglobal, read_module(roots, record[2]), record[3])
    parts = length(record) > 3 ? read_parts(5) : Any[]
    return length(record) == 3 || isempty(parts) && !(type isa UnionAll || type === Tuple) ? type : Core.apply_type(type, parts...)
end

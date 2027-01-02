# The methods for a type such as `Union{Nothing,T}`, whose part `T` Julia finds at the call:
#
#     read_as(::Type{Union{Nothing,T}}, value) where {T} = value === nothing ? nothing : read_as(T, value)
#
# Giulia does not take a union apart, so no call finds `T`. The converter adds a method for each union that the package of
# the method names, with the other part in the place of `T`:
#
#     read_as(::Type{Union{Nothing,String}}, value) = value === nothing ? nothing : read_as(String, value)
#
# The method of the program stays for each other union, and it throws there. The Julia program does not have the added methods.
# A union with a method of its own, such as `read_as(::Type{Union{Nothing,Int,String}}, value)`, gets none, because Julia takes its own method.

names_union(x) = x === :Union || x isa GlobalRef && x.name === :Union

"The type variable `variable` of the method, its limit `limit`, and the types `closed` that stand beside it in the union of an argument."
struct OpenUnion
    variable::Symbol
    limit::Any
    closed::Any
end

"The open union in the arguments of a method, or `nothing`. Its variable stands nowhere else in the signature, so the union alone decides it."
function find_open_union(names::ProgramNames, definition::Definition)
    signature = definition.form.args[1]
    call, bounds = get_signature_call(signature), collect_bounds(signature)
    get_head(call) === :call && !isempty(bounds) || return nothing
    c = Conversion(names, definition.owner)
    for argument in call.args[2:end]
        type = get_head(argument) === :(::) ? argument.args[end] : nothing
        get_head(type) === :curly && names_type_of_types(type) && get_head(type.args[2]) === :curly && names_union(type.args[2].args[1]) || continue
        parts = type.args[2].args[2:end]
        place = findfirst(bound -> split_bound(bound)[1] in parts, bounds)
        place === nothing && continue
        variable, _, limit = split_bound(bounds[place])
        closed = compute_type(c, Expr(:curly, :Union, filter(!=(variable), parts)...))
        limit = limit === nothing ? Any : compute_type(c, limit)
        closed isa Type && limit isa Type && count_name(signature, variable) == 2 && return OpenUnion(variable, limit, closed)
    end
    return nothing
end

"The type parameters of a signature, such as `T` and `S <: Item`."
collect_bounds(signature) = get_head(signature) === :where ? Any[collect_bounds(signature.args[1]); signature.args[2:end]] : get_head(signature) === :(::) ? collect_bounds(signature.args[1]) : Any[]

"The part of the union `type` that the variable of `open` is, or `nothing` when the method does not take this union."
function find_other_part(open::OpenUnion, type)
    open.closed <: type || return nothing
    part = Union{filter(part -> !(part <: open.closed), Base.uniontypes(type))...}
    return part !== Union{} && part <: open.limit ? part : nothing
end

"The unions that the definitions of the package `package` name, each one time, in the order of their places."
function find_named_unions(names::ProgramNames, definitions::Vector{Definition}, package::Module)
    found, seen = Any[], Set{Any}()
    for definition in definitions
        find_root_module(definition.owner) === find_root_module(package) || continue
        c = Conversion(names, definition.owner)
        function visit(x)
            x isa Expr && x.head !== :quote || return nothing
            if x.head === :curly && names_union(x.args[1]) && !((definition.owner, x) in seen)
                push!(seen, (definition.owner, x))
                type = compute_type(c, x)
                type isa Union && !any(==(type), found) && push!(found, type)
            end
            foreach(visit, x.args)
        end
        visit(definition.form)
    end
    return found
end

"The code that names a type."
function make_type_code(type)
    type isa Union && return Expr(:curly, :Union, map(make_type_code, Base.uniontypes(type))...)
    type isa DataType || return type
    name = GlobalRef(type.name.module, type.name.name)
    return isempty(type.parameters) ? name : Expr(:curly, name, map(make_type_code, type.parameters)...)
end

"The code `x` with `code` in the place of the type variable `variable`, and without this variable in a `where`."
function fill_variable(x, variable::Symbol, code)
    x === variable && return code
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    x.head === :where || return Expr(x.head, map(part -> fill_variable(part, variable, code), x.args)...)
    bounds = filter(bound -> split_bound(bound)[1] !== variable, x.args[2:end])
    inner = fill_variable(x.args[1], variable, code)
    return isempty(bounds) ? inner : Expr(:where, inner, map(bound -> fill_variable(bound, variable, code), bounds)...)
end

"The types of the arguments of each method in `definitions` that belongs to the function of the method `definition`, without those that Julia can not compute."
function list_signatures(names::ProgramNames, definitions::Vector{Definition}, definition::Definition)
    thing = find_defined_thing(names, definition)
    return filter!(!=(Any), Any[compute_signature_type(other) for other in definitions if other.kind === :method && find_defined_thing(names, other) == thing])
end

"Add the methods for the unions of the program, and let each method with an open union throw."
function add_union_methods!(names::ProgramNames, definitions::Vector{Definition})
    made, unions = Definition[], Dict{Module, Vector{Any}}()
    for (place, definition) in enumerate(definitions)
        definition.kind === :method || continue
        open = find_open_union(names, definition)
        open === nothing && continue
        make_copy(form) = Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED)
        signatures = list_signatures(names, definitions, definition)
        for type in get!(() -> find_named_unions(names, definitions, definition.owner), unions, find_root_module(definition.owner))
            part = find_other_part(open, type)
            part === nothing && continue
            copy = make_copy(fill_variable(definition.form, open.variable, make_type_code(part)))
            any(==(compute_signature_type(copy)), signatures) || push!(made, copy)
        end
        message = "the program in Giulia has no method for this union, because its package does not name it"
        body = Expr(:block, Expr(:call, GlobalRef(Base, :error), message))
        definitions[place] = Definition(:method, definition.owner, definition.file, definition.line, definition.written, Expr(definition.form.head, definition.form.args[1], body), definition.macro_name)
    end
    return append!(definitions, made)
end

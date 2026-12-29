# The methods for a call of a type parameter:
#
#     read_as(::Type{T}, value::AbstractDict) where {T<:Message} = T(value)
#
# Giulia makes such a value only when the compiler knows `T` at the call of the method. In `read_as(request.answer_type, value)`, only the run knows it, and the run
# stops. The converter adds a method for each type of the package below the limit, with this type in the place of `T`:
#
#     read_as(::Type{Answer}, value::AbstractDict) = Answer(value)
#
# The limit is an abstract type of the package that has the method, so the package has all these types. The method of the program stays for each other type. A type for
# which Julia selects another method gets none, and the Julia program does not have the added methods.

"The type parameter of the method `definition` that its body calls, with the place of its argument and its limit, or `nothing`."
function find_called_parameter(c::Conversion, definition::Definition)
    signature, constructor = definition.form.args[1], c.names.rules.list_constructor
    call = get_signature_call(signature)
    get_head(call) === :call || return nothing
    for bound in collect_bounds(signature)
        variable, _, limit = split_bound(bound)
        limit === nothing && continue
        place = findfirst(argument -> get_head(argument) === :(::) && argument.args[end] == Expr(:curly, :Type, variable), call.args)
        place !== nothing && calls_name(definition.form.args[2], variable) || continue
        type = compute_type(c, limit)
        type isa DataType && isabstracttype(type) && find_root_module(parentmodule(type)) === find_root_module(definition.owner) || continue
        # The constructor function of the rules makes the values of its types.
        constructor === nothing || typeintersect(type, constructor.supertype) === Union{} || continue
        return (; variable, place, limit = type)
    end
    return nothing
end

"Whether the code `x` has a call of the name `name`."
calls_name(x, name::Symbol) = x isa Expr && !(x.head in (:quote, :inert)) && (x.head === :call && x.args[1] === name || any(part -> calls_name(part, name), x.args))

"The structs without a type parameter that the definitions of the package `package` make below `limit`, in the order of their places."
function find_structs_below(names::ProgramNames, definitions::Vector{Definition}, package::Module, limit::DataType)
    found = DataType[]
    for definition in definitions
        definition.kind === :struct && find_root_module(definition.owner) === package || continue
        thing = find_defined_thing(names, definition)
        type = thing === nothing ? nothing : find_meaning(names, thing...).value
        type isa DataType && isconcretetype(type) && type <: limit && push!(found, type)
    end
    return found
end

"Whether Julia selects the method of `definition` for the type `type` at the place `place`, and for the other arguments as the method has them."
function takes_type(c::Conversion, definition::Definition, place::Int, type::DataType)
    call = get_signature_call(definition.form.args[1])
    meaning = find_global(c, call.args[1])
    meaning !== nothing && meaning.kind === :function || return false
    types = Any[index + 1 == place ? Type{type} : get_head(argument) === :(::) ? compute_type(c, argument.args[end]) : Any for (index, argument) in enumerate(call.args[2:end])]
    all(part -> part isa Type, types) || return false
    selected = Base.invokelatest(which, meaning.value, Tuple{types...})
    return selected.line == definition.line && basename(string(selected.file)) == basename(definition.file)
end

"The methods for the types that a method calls through its type parameter."
function make_type_call_methods(names::ProgramNames, definitions::Vector{Definition})
    made = Definition[]
    for definition in definitions
        definition.kind === :method || continue
        c = Conversion(names, definition.owner)
        called = find_called_parameter(c, definition)
        called === nothing && continue
        for type in find_structs_below(names, definitions, find_root_module(definition.owner), called.limit)
            takes_type(c, definition, called.place, type) || continue
            form = fill_variable(definition.form, called.variable, make_type_code(type))
            push!(made, Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED))
        end
    end
    return made
end

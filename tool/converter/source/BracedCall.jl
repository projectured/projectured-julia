# The values in the call of a constructor with types in its braces.
#
# Julia selects the constructor of `Basket{K,V,Dict{K,V}}(first, dict)` in the run when `first` has no written type:
#
#     Basket{K,V,D}(first::V, dict::D) where {K,V,D} = new{K,V,D}(first, dict)
#     make_basket(::Type{K}, ::Type{V}, first, dict::Dict) where {K,V} = Basket{K,V,Dict{K,V}}(first, dict)
#
# Giulia selects no constructor with types in its braces in the run. But each constructor that can take these values has the type `V` at the first place, and
# the braces give the type `Dict{K,V}` for the second one. So the call names both types, `Basket{K,V,Dict{K,V}}(first::V, dict::Dict{K,V})`, and the
# constructor is known before the run. A value of another type is a fault in Julia too: a `MethodError`, where Giulia gives a `TypeError`.

"The arguments of a call of `callee`, a type with braces. After a message of Giulia, a variable names the type that each constructor has at its place."
function name_braced_types(c::Conversion, callee, arguments)
    :named_types in c.forms || return arguments
    type = Base.unwrap_unionall(compute_type(c, callee))
    type isa DataType && is_own_thing(c.names, (type.name.module, type.name.name)) || return arguments
    is_value(argument) = !(argument isa LineNumberNode || get_head(argument) in (:parameters, :kw))
    values = filter(is_value, arguments)
    # A list with `...` has a count that only the run knows, so only the values in front of it have a place.
    count = something(findfirst(value -> get_head(value) === :..., values), length(values) + 1) - 1
    given = Any[get_declared_type(c, value) for value in values[1:count]]
    types = find_braced_types(type, given, count < length(values))
    place = 0
    return map(arguments) do argument
        is_value(argument) || return argument
        place += 1
        return place <= count && argument isa Symbol && types[place] !== nothing ? Expr(:(::), argument, types[place]) : argument
    end
end

"The written type of the argument `x` of the method. It is `Any` for each other code, and for an argument that gets another value."
get_declared_type(c::Conversion, x) =
    x isa Symbol && haskey(c.argument_types, x) && !has_part(part -> get_head(part) === :(=) && part.args[1] === x, c.code) ? c.argument_types[x] : Any

"""
For each value of a call of the type `type`, the type that all constructors that can take the values have there, with the parts of the braces of `type` in the place of their
type parameters. It is `nothing` when they have two types, when the value has this type already, and when a constructor has no plain type parameters in its braces.
`given` has the written types of the values, and `has_rest` says whether more values can follow.
"""
function find_braced_types(type::DataType, given::Vector{Any}, has_rest::Bool)
    nothings = Any[nothing for _ in given]
    lists = Any[]
    for match in Base._methods_by_ftype(close_type(Tuple{Type{type}, Vararg{Any}}), -1, Base.get_world_counter())
        made = Base.unwrap_unionall(match.method.sig).parameters[1]
        made = made isa typeof(Type{Int}) && made.name === Base.unwrap_unionall(Type).name ? made.parameters[1] : nothing
        made isa DataType && made.name === type.name && all(part -> part isa TypeVar, made.parameters) && allunique(made.parameters) || return nothings
        types = find_place_types(match.method, length(given), has_rest)
        types === nothing && continue
        any(((variable, part),) -> !can_share_values(variable.ub, part), zip(made.parameters, type.parameters)) && continue
        types = Any[put_parts(place_type, made.parameters, type.parameters) for place_type in types]
        all(((wanted, value),) -> can_share_values(wanted, value), zip(types, given)) && push!(lists, types)
    end
    isempty(lists) && return nothings
    get_shared(place) = all(types -> types[place] == lists[1][place], lists) && !(lists[1][place] in (Any, given[place])) ? lists[1][place] : nothing
    return Any[get_shared(place) for place in eachindex(given)]
end

"The type with a `where` for each type parameter that it leaves open. A type parameter alone gives its limit."
function close_type(type)
    type isa TypeVar && return close_type(type.ub)
    return foldl((inner, variable) -> UnionAll(variable, inner), find_free_variables!(TypeVar[], type); init = type)
end

"Add the type parameters that `type` leaves open to `found`. One in the limit of another one stands behind it."
function find_free_variables!(found::Vector{TypeVar}, type, bound = TypeVar[])
    if type isa TypeVar
        type in bound || type in found || (push!(found, type); find_free_variables!(found, type.ub, bound))
    elseif type isa UnionAll
        find_free_variables!(found, type.var.ub, bound)
        find_free_variables!(found, type.body, [bound; type.var])
    elseif type isa Union
        foreach(part -> find_free_variables!(found, part, bound), Base.uniontypes(type))
    elseif type isa Core.TypeofVararg
        isdefined(type, :T) && find_free_variables!(found, type.T, bound)
    elseif type isa Union{DataType, typeof(Type{Int})}         # `Type{Int}` is no `DataType` in Julia 1.14
        foreach(part -> find_free_variables!(found, part, bound), type.parameters)
    end
    return found
end

"Whether some value can have both types. A type parameter stands for each type."
can_share_values(one, other) = typeintersect(close_type(one), close_type(other)) !== Union{}

"The type with the types `parts` in the place of the type parameters `variables`."
function put_parts(type, variables, parts)
    for (variable, part) in zip(variables, parts)
        type === variable && return part
        type isa Type && Base.has_typevar(type, variable) && (type = UnionAll(variable, type){part})
    end
    return type
end

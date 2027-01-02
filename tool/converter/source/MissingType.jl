# The types that Giulia does not have, such as `Regex`. No code can make a value of such a type in Giulia, so no value of a run has it.
#
# A union loses the type: `query::Union{AbstractString,Regex}` becomes `query::AbstractString`, and `Vector{Union{String,Regex}}` becomes
# `Vector{String}`. A field with only such a type, as `pattern::Regex`, becomes `pattern::Never`. So the program has the struct, and its
# functions run for each other value. A test such as `query isa Regex` is false for each value, so its branch goes away. The code that makes
# a value of the type keeps its refusal, so the report still names it.

"""
A type without a value, with the name `Never` in Giulia. It stands for a type that Giulia does not have in a field and in a constructor of the struct.
"""
struct NoValue end

"""
The signature of a method without the types that have no value in Giulia, in the unions of its arguments. It stays as it is when
nothing else is in the union, and when another method has the shorter signature, because Giulia keeps only one of the two. A keyword is
no part of a signature, so a method that loses only the type of a keyword keeps its own signature.
"""
function leave_out_missing_types(c::Conversion, signature::Expr, thing)
    thing === nothing && return signature
    shorten(argument) = get_head(argument) === :parameters ? Expr(:parameters, map(shorten, argument.args)...) :
        get_head(argument) in (:kw, :...) ? Expr(argument.head, shorten(argument.args[1]), argument.args[2:end]...) :
        get_head(argument) === :(::) ? Expr(:(::), argument.args[1:end-1]..., leave_out_missing_types(c, argument.args[end])) : argument
    shorter = Expr(:call, signature.args[1], map(shorten, signature.args[2:end])...)
    shorter == signature && return signature
    find_places(call) = filter(argument -> get_head(argument) !== :parameters, call.args)
    find_places(shorter) != find_places(signature) && has_method_with_signature(c, shorter, thing) || return shorter
    # The refusal names the types.
    types = [type for argument in signature.args[2:end] for type in find_missing_types(c, argument)]
    foreach(type -> write_type_value!(c, type), types)
    return signature
end

"The types without a value in the unions of the arguments in the code `x`."
function find_missing_types(c::Conversion, x)
    get_head(x) === :(::) || return get_head(x) in (:parameters, :kw, :...) ? reduce(vcat, map(part -> find_missing_types(c, part), x.args); init = []) : []
    type = compute_type(c, x.args[end])
    return type isa Union ? filter(part -> is_missing_type(c, part), Base.uniontypes(type)) : []
end

"""
The signature of a constructor inside of a struct, where an argument of a type that Giulia does not have gets the type `Never`. No call can select
this constructor then, as in Julia without a value of the type. The refusal of the constructor would take the struct out of the program.
"""
function name_missing_arguments(c::Conversion, x)
    x isa Expr || return x
    get_head(x) === :(::) && return Expr(:(::), x.args[1:end-1]..., name_field_type(c, x.args[end]))
    get_head(x) === :kw && return Expr(:kw, name_missing_arguments(c, x.args[1]), x.args[2:end]...)
    return get_head(x) in (:call, :where, :parameters, :...) ? Expr(x.head, name_missing_arguments(c, x.args[1]), (x.head === :where ? x.args[2:end] : map(part -> name_missing_arguments(c, part), x.args[2:end]))...) : x
end

"The code of the type of a field, where each type that Giulia does not have leaves its union, or becomes `Never` when it stands alone."
function name_field_type(c::Conversion, x)
    type = compute_type(c, x)
    changed = type isa Type && has_support(c, "Never") ? replace_missing_types(c, type) : type
    return changed === type ? leave_out_missing_types(c, x) : changed
end

"The type `type` for a field: see [`name_field_type`](@ref). The parts of a list, of a dictionary, of a set and of a tuple change too."
function replace_missing_types(c::Conversion, type)
    if type isa Union
        kept = filter(part -> !is_missing_type(c, part), Base.uniontypes(type))
        return isempty(kept) ? NoValue : Union{map(part -> replace_missing_types(c, part), kept)...}
    end
    type isa DataType || return type
    is_missing_type(c, type) && return NoValue
    type <: Union{Vector, AbstractDict, AbstractSet, Tuple} && any(part -> part isa Type, type.parameters) || return type
    parts = Any[part isa Type ? replace_missing_types(c, part) : part for part in type.parameters]
    return all(splat(===), zip(parts, type.parameters)) ? type : type <: Tuple ? Tuple{parts...} : type.name.wrapper{parts...}
end

"The type in the code `x` without the parts of a union that have no value in Giulia, or `x` when there is no such part or no other one."
function leave_out_missing_types(c::Conversion, x)
    type = compute_type(c, x)
    type isa Union || return x
    parts = Base.uniontypes(type)
    kept = filter(part -> !is_missing_type(c, part), parts)
    return length(kept) in (0, length(parts)) ? x : Union{kept...}
end

"""
Whether the definition is already refused for the type `type`. The text of such a definition keeps the type in each union, so Giulia refuses it too:
without the type, a method could get the signature of another one.
"""
function has_missing_reason(c::Conversion, type)
    plain = Base.unwrap_unionall(type)
    plain isa DataType || return false
    name = plain.name.name
    return haskey(c.reasons, Reason(get(TYPE_REASONS, name, :library_type), get_label((plain.name.module, name))))
end

"""
Whether Giulia has no value of the type `type`: the converter has no text for the name of this type, and the library of Giulia has no
type with this name. An abstract type can have values of the types below it, so all of them must be missing too, and `Array` has the values
of `Vector`.
"""
function is_missing_type(c::Conversion, type)
    plain = Base.unwrap_unionall(type)
    plain isa DataType && !(plain <: Function) && !haskey(GIULIA_TYPES, type) || return false
    name = plain.name.name
    trial = Conversion(c.names, c.owner)
    write_type_value!(trial, type)
    has_missing_reason(trial, type) && !haskey(c.names.library.types, string(name)) || return false
    Vector <: type && return false
    return !isabstracttype(plain) || all(below -> is_missing_type(c, below), subtypes(type))
end

"""
The types of `Base` whose values only a constructor or a literal makes. For another type of `Base` that Giulia does not have, such as
`Base.CodeUnits`, the converter can write a value of another type, so a test for that type can not become `false`.
"""
const CONSTRUCTED_TYPES = (Regex, RegexMatch, Cmd, Base.Process)

"""
Whether `x` is the code of a test such as `value isa Regex`, for a variable and a type that Giulia does not have. The type is one of
`CONSTRUCTED_TYPES`, or a type of another library that is no package of the program.
"""
function is_missing_test(c::Conversion, x)
    get_head(x) === :call && length(x.args) == 3 && x.args[2] isa Symbol && has_meaning(c, x.args[1], isa) || return false
    mentions_name(x.args[3], keys(c.locals)) && return false
    meaning = find_global(c, x.args[3])
    meaning !== nothing && meaning.value isa Type && Base.unwrap_unionall(meaning.value) isa DataType || return false
    owner = Base.unwrap_unionall(meaning.value).name.module
    is_outside = !(Base.moduleroot(owner) in (Base, Core)) && !is_own_module(c.names.rules, owner)
    return (is_outside || meaning.value in CONSTRUCTED_TYPES) && is_missing_type(c, meaning.value)
end

"The code `x` without the tests of [`is_missing_test`](@ref), which are false, and without the branches that need one of them."
function leave_out_missing_tests(c::Conversion, x)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    is_missing_test(c, x) && return false
    return take_known_branches(c, x, Any[leave_out_missing_tests(c, part) for part in x.args])
end

"The code `x` with `parts` in the place of its own parts, and without a branch or a test that a part with a known value decides."
function take_known_branches(c::Conversion, x::Expr, parts::Vector{Any})
    all(splat(===), zip(parts, x.args)) && return x
    test = get_only_value(parts[1])
    if x.head in (:if, :elseif) && test isa Bool
        test && return parts[2]
        length(parts) < 3 && return nothing
        return get_head(parts[3]) === :elseif ? Expr(:if, parts[3].args...) : parts[3]
    end
    x.head === :block && return Expr(:block, (part for (place, part) in enumerate(parts) if place == length(parts) || part === x.args[place] || !(part isa Bool))...)
    x.head === :|| && test isa Bool && return test ? true : parts[2]
    x.head === :&& && test isa Bool && return test ? parts[2] : false
    x.head in (:&&, :||) && parts[2] === (x.head === :&&) && return parts[1]
    x.head === :call && length(parts) == 2 && has_meaning(c, parts[1], !) && parts[2] isa Bool && return !parts[2]
    return Expr(x.head, parts...)
end

"The value in a block with one value, or `x`. The test of an `elseif` stands in such a block."
function get_only_value(x)
    get_head(x) === :block || return x
    values = filter(part -> !(part isa LineNumberNode), x.args)
    return length(values) == 1 ? only(values) : x
end

"Whether a function has a method with the types of the arguments in `signature`, for one of the counts of values that a call can give."
function has_method_with_signature(c::Conversion, signature::Expr, thing)
    arguments = filter(argument -> get_head(argument) !== :parameters, signature.args[2:end])
    get_argument_type(argument) = get_head(argument) === :kw ? get_argument_type(argument.args[1]) : get_head(argument) === :... ? Vararg{get_argument_type(argument.args[1])} :
        get_head(argument) === :(::) ? something(compute_type(c, argument.args[end]), Any) : Any
    value = find_meaning(c.names, thing...).value
    types = Any[value isa Type ? Type{value} : typeof(value), map(get_argument_type, arguments)...]         # `Core.Typeof` of a type is not equal to it in Julia 1.14
    least = count(argument -> !(get_head(argument) in (:kw, :...)), arguments) + 1
    signatures = [foldr(UnionAll, collect(values(c.type_variables)); init = Tuple{types[1:count]...}) for count in least:length(types)]
    return any(method -> any(==(method.sig), signatures), Base.invokelatest(methods, value))
end

# The unions in the signature of a method that name a type which Giulia does not have, such as `Regex` in
# `query::Union{AbstractString,Regex}`. No code can make a value of such a type in Giulia, so no call there needs this part of the union.
# The method gets the signature `query::AbstractString`. Its body keeps the refusal of each use of the type. The field of a struct,
# such as `process::Union{Base.Process,Nothing}`, loses the type in the same way.

"""
The signature of a method without the types that have no value in Giulia, in the unions of its arguments. It stays as it is when
nothing else is in the union, and when another method has the shorter signature, because Giulia keeps only one of the two.
"""
function leave_out_missing_types(c::Conversion, signature::Expr, thing)
    thing === nothing && return signature
    shorten(argument) = get_head(argument) === :parameters ? Expr(:parameters, map(shorten, argument.args)...) :
        get_head(argument) in (:kw, :...) ? Expr(argument.head, shorten(argument.args[1]), argument.args[2:end]...) :
        get_head(argument) === :(::) ? Expr(:(::), argument.args[1:end-1]..., leave_out_missing_types(c, argument.args[end])) : argument
    shorter = Expr(:call, signature.args[1], map(shorten, signature.args[2:end])...)
    return shorter == signature || has_method_with_signature(c, shorter, thing) ? signature : shorter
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
Whether Giulia has no value of the type `type`: the converter has no text for the name of this type, and the library of Giulia has no
type with this name. An abstract type can have values of the types below it, so it is never missing.
"""
function is_missing_type(c::Conversion, type)
    plain = Base.unwrap_unionall(type)
    plain isa DataType && !isabstracttype(plain) && !(plain <: Function) || return false
    name = plain.name.name
    trial = Conversion(c.names, c.owner)
    write_type_value!(trial, type)
    return haskey(trial.reasons, Reason(get(TYPE_REASONS, name, :library_type), get_label((plain.name.module, name)))) && !haskey(c.names.library.types, string(name))
end

"Whether a function has a method with the types of the arguments in `signature`, for one of the counts of values that a call can give."
function has_method_with_signature(c::Conversion, signature::Expr, thing)
    arguments = filter(argument -> get_head(argument) !== :parameters, signature.args[2:end])
    get_argument_type(argument) = get_head(argument) === :kw ? get_argument_type(argument.args[1]) : get_head(argument) === :... ? Vararg{get_argument_type(argument.args[1])} :
        get_head(argument) === :(::) ? something(compute_type(c, argument.args[end]), Any) : Any
    value = find_meaning(c.names, thing...).value
    types = Any[Core.Typeof(value), map(get_argument_type, arguments)...]
    least = count(argument -> !(get_head(argument) in (:kw, :...)), arguments) + 1
    signatures = [foldr(UnionAll, collect(values(c.type_variables)); init = Tuple{types[1:count]...}) for count in least:length(types)]
    return any(method -> any(==(method.sig), signatures), Base.invokelatest(methods, value))
end

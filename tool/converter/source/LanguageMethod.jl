# The methods that a program gives to `parse`, `tryparse`, `string`, `read` and `VersionNumber`, such as `Base.parse(::Type{Version}, text)`.
#
# These names belong to the language and to the library of Giulia, and they take no methods. So the methods of the program get a function of their own, and a call
# with a type of the program calls it:
#
#     parse(Version, "1.1")     parse_value(Version, "1.1")
#
# Giulia makes the text of a value with `print`, as Julia does when a type has no `string` of its own. So `string(value)` stays a call of `string`,
# and only a call with an argument whose written type has the method calls `make_string`. This is right when `print` of the type gives the same
# text, so the program must have the method `Base.print(io::IO, value::Version) = print(io, string(value))`.
#
# A call of `read` or `VersionNumber` needs a first argument whose written type has the method, as in `read(connection::Connection) = read(connection, 10)`.

"The functions of Julia that take no methods in Giulia, each with the name of the function that has the methods of a program."
const LANGUAGE_METHOD_NAMES = Dict{Any, Symbol}(parse => :parse_value, tryparse => :tryparse_value, string => :make_string, read => :read_value, VersionNumber => :make_version)

"The functions with these methods, each with the function that Julia knows them by."
const LANGUAGE_METHOD_THINGS = Dict{Thing, Thing}((OpenTypeModule, name) => (Base, nameof(value)) for (value, name) in LANGUAGE_METHOD_NAMES)

"The thing of a method of the program that Julia adds to `thing`: a function of its own for a method of `LANGUAGE_METHOD_NAMES`, and else `thing`."
function find_language_method_thing(names::ProgramNames, definition::Definition, thing::Thing)
    value = find_meaning(names, thing...).value
    haskey(LANGUAGE_METHOD_NAMES, value) && !is_own_thing(names, thing) || return thing
    if value === string
        type = find_text_type(names, definition.owner, definition.form.args[1])
        type in names.text_types || return thing
    end
    name = LANGUAGE_METHOD_NAMES[value]
    Base.invokelatest(isdefined, OpenTypeModule, name) || Core.eval(OpenTypeModule, Expr(:function, name))
    return (OpenTypeModule, name)
end

"The written type of the only argument in the signature of a method, or `nothing`."
function find_text_type(names::ProgramNames, owner::Module, signature)
    get_head(signature) === :call && length(signature.args) == 2 && get_head(signature.args[2]) === :(::) || return nothing
    return compute_type(Conversion(names, owner), signature.args[2].args[end])
end

"Write down each type of the program whose `print` only prints `string(value)`."
function collect_text_types!(names::ProgramNames, definitions::Vector{Definition})
    for definition in definitions
        definition.kind === :method && length(definition.form.args) == 2 && find_defined_thing(names, definition) == (Base, :print) || continue
        signature, body = definition.form.args
        get_head(signature) === :call && length(signature.args) == 3 && all(argument -> get_head(argument) === :(::) && length(argument.args) == 2, signature.args[2:3]) || continue
        output, value = signature.args[2].args[1], signature.args[3].args[1]
        get_only_value(remove_lines(body)) == :(print($output, string($value))) || continue
        type = compute_type(Conversion(names, definition.owner), signature.args[3].args[2])
        type isa Type && push!(names.text_types, type)
    end
    return nothing
end

"The call of the own function for a call of `value` that a method of the program takes, or `nothing` for another call."
function make_language_method_call(c::Conversion, value, arguments)
    haskey(LANGUAGE_METHOD_NAMES, value) && !isempty(arguments) && !any(argument -> get_head(argument) === :..., arguments) || return nothing
    if value === string
        length(arguments) == 1 && arguments[1] isa Symbol && find_written_argument_type(c, arguments[1]) in c.names.text_types || return nothing
    elseif value in (read, VersionNumber)
        type = arguments[1] isa Symbol ? find_written_argument_type(c, arguments[1]) : nothing
        type isa Type && type !== Any && has_own_method(c.names, value, (type, map(argument -> find_call_type(c, argument), arguments[2:end])...)) || return nothing
    else
        type = names_type(c, arguments[1]) ? compute_type(c, arguments[1]) : nothing
        type isa Type && !(type <: Union{Number, Char, Symbol}) && has_own_method(c.names, value, (Type{type}, Any)) || return nothing
    end
    return Expr(:call, GlobalRef(OpenTypeModule, LANGUAGE_METHOD_NAMES[value]), arguments...)
end

"The type of an argument of a call: `Type{Int32}` for the name of a type, as in `read(io, Int32)`, and `Any` for each other code."
function find_call_type(c::Conversion, x)
    type = names_type(c, x) ? compute_type(c, x) : nothing
    return type isa Type ? Type{type} : Any
end

"The written type of the argument `name` of the method, or `nothing`. A variable of the method with this name can have another type."
function find_written_argument_type(c::Conversion, name::Symbol)
    get_head(c.code) in (:function, :(=)) && length(c.code.args) == 2 && is_signature(c.code.args[1]) || return nothing
    name in find_scope_names(c.code.args[2]; is_deep = true).assigned && return nothing
    for argument in get_signature_arguments(c.code.args[1])
        get_head(argument) === :(::) && length(argument.args) == 2 && argument.args[1] === name && return compute_type(c, argument.args[2])
    end
    return nothing
end

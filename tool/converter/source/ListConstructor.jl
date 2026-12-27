# The constructor function of a program: it makes a value of a struct from the type of the
# struct and a list with the values of the fields.
#
# Julia calls a type that only the run knows, as in `T(values...)`. Giulia does not have such
# a call. So the rules of a program can name a function and an abstract type. The converter
# then writes one method of the function for each struct below the abstract type:
#
#     function make_from_list(::Type{<:Box}, values::Vector{Any})
#         length(values) == 1 || error("make_from_list: a Box takes 1 value")
#         return Box(values[1])
#     end
#
# The Julia program does not have these methods. A replacement calls the function in the place
# of `T(values...)`. When Julia has a constructor `Box()` for a struct with fields, an empty list calls it.

"The first `count` type parameters of a struct, as its head has them. The constructors of the struct take them in braces."
function find_constructor_parameters(definition::Definition, count::Int)
    head = definition.form.args[2]
    get_head(head) === :<: && (head = head.args[1])
    parameters = get_head(head) === :curly ? head.args[2:end] : Any[]
    return parameters[1:count]
end

"Whether Julia has a constructor without values for a struct with the first `count` type parameters in braces. One that needs a keyword is none."
function has_empty_constructor(type, count::Int)
    parameters = Base.unwrap_unionall(type).parameters[1:count]
    called = count == 0 ? type : Base.unwrap_unionall(type).name.wrapper{parameters...}
    found = Base.invokelatest(Base.code_typed_by_type, foldr(UnionAll, parameters; init = Tuple{Type{called}}); optimize = false)
    return any(((_, result),) -> result !== Union{}, found)
end

"The method of the constructor function for one struct with `parameter_count` type parameters in braces, as a definition of the module that has the struct."
function make_list_constructor(constructor::ListConstructor, definition::Definition, name::Symbol, type, parameter_count::Int)
    parameters = find_constructor_parameters(definition, parameter_count)
    struct_name = GlobalRef(definition.owner, name)
    is_bound(parameter) = get_head(parameter) in (:<:, :>:)
    callee = isempty(parameters) ? struct_name : Expr(:curly, struct_name, (is_bound(parameter) ? parameter.args[1] : parameter for parameter in parameters)...)
    count = fieldcount(type)
    message = string(constructor.name, ": a ", name, " takes ", count, count == 1 ? " value" : " values")
    values = find_free_name(:values, callee, ())
    call = Expr(:call, GlobalRef(constructor.owner, constructor.name), Expr(:(::), Expr(:curly, :Type, Expr(:<:, callee))),
        Expr(:(::), values, :(Vector{Any})))
    length_call = Expr(:call, GlobalRef(Base, :length), values)
    empty_call = Expr(:&&, Expr(:call, GlobalRef(Base, :(==)), length_call, 0), Expr(:return, Expr(:call, callee)))
    body = Expr(:block, (count > 0 && has_empty_constructor(type, parameter_count) ? (empty_call,) : ())..., Expr(:||, Expr(:call, GlobalRef(Base, :(==)), length_call, count), Expr(:call, GlobalRef(Base, :error), message)),
        Expr(:return, Expr(:call, callee, (Expr(:ref, values, place) for place in 1:count)...)))
    form = Expr(:function, isempty(parameters) ? call : Expr(:where, call, parameters...), body)
    return Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED)
end

"The methods of the constructor function, one for each struct of the program below its abstract type. A struct without a count of parameters gets none."
function make_list_constructors(constructor::ListConstructor, definitions::Vector{Definition})
    made = Definition[]
    for definition in definitions
        definition.kind === :struct || continue
        name = find_struct_name(definition.form)
        name isa Symbol && isdefined(definition.owner, name) || continue
        type = getglobal(definition.owner, name)
        type isa Type && type <: constructor.supertype || continue
        parameter_count = constructor.count_parameters(type)
        parameter_count === nothing || push!(made, make_list_constructor(constructor, definition, name, type, parameter_count))
    end
    return made
end

function find_struct_name(form::Expr)
    head = form.args[2]
    while get_head(head) in (:<:, :curly)
        head = head.args[1]
    end
    return head isa GlobalRef ? head.name : head
end

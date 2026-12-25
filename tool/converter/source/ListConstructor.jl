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
# of `T(values...)`.

"The type parameters that the constructors of a struct take in braces, as the head of the struct has them."
function find_constructor_parameters(constructor::ListConstructor, definition::Definition, type)
    head = definition.form.args[2]
    get_head(head) === :<: && (head = head.args[1])
    parameters = get_head(head) === :curly ? head.args[2:end] : Any[]
    return parameters[1:constructor.count_parameters(type)]
end

"The method of the constructor function for one struct, as a definition of the module that has the struct."
function make_list_constructor(constructor::ListConstructor, definition::Definition, name::Symbol, type)
    parameters = find_constructor_parameters(constructor, definition, type)
    struct_name = GlobalRef(definition.owner, name)
    is_bound(parameter) = get_head(parameter) in (:<:, :>:)
    callee = isempty(parameters) ? struct_name : Expr(:curly, struct_name, (is_bound(parameter) ? parameter.args[1] : parameter for parameter in parameters)...)
    count = fieldcount(type)
    message = string(constructor.name, ": a ", name, " takes ", count, count == 1 ? " value" : " values")
    values = find_free_name(:values, callee, ())
    call = Expr(:call, GlobalRef(constructor.owner, constructor.name), Expr(:(::), Expr(:curly, :Type, Expr(:<:, callee))),
        Expr(:(::), values, :(Vector{Any})))
    length_call = Expr(:call, GlobalRef(Base, :length), values)
    body = Expr(:block, Expr(:||, Expr(:call, GlobalRef(Base, :(==)), length_call, count), Expr(:call, GlobalRef(Base, :error), message)),
        Expr(:return, Expr(:call, callee, (Expr(:ref, values, place) for place in 1:count)...)))
    form = Expr(:function, isempty(parameters) ? call : Expr(:where, call, parameters...), body)
    return Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED)
end

"The methods of the constructor function, one for each struct of the program below its abstract type."
function make_list_constructors(rules::ProgramRules, definitions::Vector{Definition})
    constructor = rules.list_constructor
    made = Definition[]
    constructor === nothing && return made
    for definition in definitions
        definition.kind === :struct || continue
        name = find_struct_name(definition.form)
        name isa Symbol && isdefined(definition.owner, name) || continue
        type = getglobal(definition.owner, name)
        type isa Type && type <: constructor.supertype || continue
        push!(made, make_list_constructor(constructor, definition, name, type))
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

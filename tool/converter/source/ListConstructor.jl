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
# of `T(values...)`. The converter also writes the call for the type that a function gives, as in
# `find_type(Memo)(values...)`, also when a variable holds the type, when Julia knows each struct that the function can give. A part of the program then has the
# methods of each of these structs, also when no other code makes a value of it.
#
# When Julia has a constructor `Box()` for a struct with fields, an empty list calls it. The same is true for a
# list with another count of values, when the program has a call `find_type(x)(a, b)` with this count and `find_type` can give the struct,
# and when the rules give this count for the struct.

"The first `count` type parameters of a struct, as its head has them. The constructors of the struct take them in braces."
function find_constructor_parameters(definition::Definition, count::Int)
    head = definition.form.args[2]
    get_head(head) === :<: && (head = head.args[1])
    parameters = get_head(head) === :curly ? head.args[2:end] : Any[]
    return parameters[1:count]
end

"Whether Julia has a constructor that takes `value_count` values, and no keyword, for a struct with the first `count` type parameters in braces."
function has_constructor(type, count::Int, value_count::Int)
    parameters = Base.unwrap_unionall(type).parameters[1:count]
    called = count == 0 ? type : Base.unwrap_unionall(type).name.wrapper{parameters...}
    values = ntuple(place -> Any, value_count)
    found = Base.invokelatest(Base.code_typed_by_type, foldr(UnionAll, parameters; init = Tuple{Type{called}, values...}); optimize = false)
    return any(((_, result),) -> result !== Union{}, found)
end

"""
The type that the inference of Julia gives for the call `x` of a function of the program, or `nothing` for another call and for one without a type as its
result. An argument that names a type, as in `find_type(Memo)`, is this type for the inference, and each other one can have any type.
"""
function infer_called_type(c::Conversion, x::Expr)
    x.head === :call && !any(value -> get_head(value) === :..., x.args) || return nothing
    meaning = find_global(c, x.args[1])
    meaning !== nothing && meaning.value isa Function && is_own_thing(c.names, meaning.thing) || return nothing
    arguments = Type[is_type_name(c, value) ? Type{find_global(c, value).value} : Any for value in x.args[2:end] if !(get_head(value) in (:parameters, :kw))]
    type = Base.invokelatest(Base.infer_return_type, meaning.value, Tuple{arguments...})
    return type isa Type && type !== Union{} && type <: Type ? type : nothing
end

"""
The type of the type that the variable `name` holds, such as `Union{Type{Note}, Type{Card}}`, or `nothing` when one of its values is no type or when
Julia does not know it. A value is the name of a type, `typeof(value)`, a call of a function of the program, an `if` with such values, or a variable with only such ones.
"""
function infer_held_type(c::Conversion, name::Symbol, seen::Vector{Symbol} = [name])
    function infer_value(x)
        head = get_head(x)
        head === :block && return any(part -> !(part isa LineNumberNode), x.args) ? infer_value(last(x.args)) : nothing
        head in (:if, :elseif) && return length(x.args) == 3 ? join_types(map(infer_value, x.args[2:3])) : nothing
        x isa Symbol && haskey(c.locals, x) && return x in seen ? nothing : infer_held_type(c, x, [seen; x])
        is_type_name(c, x) && return Type{find_global(c, x).value}
        head === :call && length(x.args) == 2 && has_meaning(c, x.args[1], typeof) && return Type
        return x isa Expr ? infer_called_type(c, x) : nothing
    end
    join_types(types) = nothing in types ? nothing : Union{types...}
    values = find_variable_values(c, name)
    return values === nothing ? nothing : join_types(map(infer_value, values))
end

"""
Whether the variable `name` gets more than one value and one of them can be no type, as in `action = is_card ? Card : find_action(name)`. The message of
Giulia about the call of a type names only one of the values, so the run must ask what the variable holds.
"""
function can_hold_other_value(c::Conversion, name::Symbol)
    values = find_variable_values(c, name)
    values === nothing && return false
    return (length(values) > 1 || get_head(only(values)) in (:if, :elseif)) && infer_held_type(c, name) === nothing
end

"""
The type of the type that the code `x` gives as the callee of a call: a call of a function of the program, or a variable that holds the type. A
variable that only ever has the name of one type gives `nothing`, because Giulia knows this type.
"""
function infer_callee_type(c::Conversion, x)
    x isa Expr && return infer_called_type(c, x)
    x isa Symbol && haskey(c.locals, x) || return nothing
    values = something(find_variable_values(c, x), ())
    return all(value -> is_type_name(c, value) && value == first(values), values) ? nothing : infer_held_type(c, x)
end

"""
The structs that the call `x` or the variable `x` can give, such as `Note` and `Card` for `find_type(Memo)`, each below the supertype of `constructor`, a
constructor function of the rules. The result is `nothing` for code that can give another type too, such as a call with the result `Type{<:Memo}`.
"""
function find_given_structs(c::Conversion, x, constructor = c.names.rules.list_constructor)
    constructor === nothing && return nothing
    type = infer_callee_type(c, x)
    type === nothing && return nothing
    types = map(part -> Base.isType(part) ? only(part.parameters) : nothing, Base.uniontypes(type))
    is_struct(type) = type isa Type && type <: constructor.supertype && isstructtype(Base.unwrap_unionall(type)) && !isabstracttype(type)
    return all(is_struct, types) ? types : nothing
end

"The method makes a value of each struct that the code `x` can give, or it gives the type to a method that does."
function add_given_structs!(c::Conversion, x, constructor = c.names.rules.list_constructor)
    for type in something(find_given_structs(c, x, constructor), ())
        add_need!(c, find_global(c, Base.unwrap_unionall(type).name.wrapper).thing)
    end
    return nothing
end

"""
The types that a function of the program gives to a call such as `find_type(x)(a, b)`, each with the count of the values there. The inference
of Julia knows these types. A function that can give each type, such as one with the result `Type`, is not in the list.
"""
function find_called_types(names::ProgramNames, definitions::Vector{Definition})
    called = Set{Pair{Any, Int}}()
    function visit(c, x)
        x isa Expr || return nothing
        foreach(part -> visit(c, part), x.args)
        x.head === :call && !any(value -> get_head(value) in (:parameters, :kw, :...), x.args) || return nothing
        type = infer_callee_type(c, x.args[1])
        type === nothing || DataType <: type || push!(called, type => length(x.args) - 1)
        return nothing
    end
    for definition in definitions
        c = Conversion(names, definition.owner; code = definition.form)
        is_method = get_head(definition.form) in (:function, :(=)) && length(definition.form.args) == 2 && is_signature(definition.form.args[1])
        is_method && foreach(name -> c.locals[name] = "", [find_argument_names(definition.form.args[1]); find_scope_names(definition.form.args[2]; is_deep = true).assigned])
        visit(c, definition.form)
    end
    return called
end

"""
The method of the constructor function for one struct with `parameter_count` type parameters in braces, as a definition of the module that has
the struct. It also takes the counts of values in `other_counts`.
"""
function make_list_constructor(constructor::ListConstructor, definition::Definition, name::Symbol, type, parameter_count::Int, other_counts)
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
    has_length(given) = Expr(:call, GlobalRef(Base, :(==)), length_call, given)
    make_return(given) = Expr(:return, Expr(:call, callee, (Expr(:ref, values, place) for place in 1:given)...))
    others = [given for given in sort!(union([0], other_counts)) if given != count && has_constructor(type, parameter_count, given)]
    body = Expr(:block, (Expr(:&&, has_length(given), make_return(given)) for given in others)..., Expr(:||, has_length(count), Expr(:call, GlobalRef(Base, :error), message)), make_return(count))
    form = Expr(:function, isempty(parameters) ? call : Expr(:where, call, parameters...), body)
    return Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED)
end

"""
The methods of the constructor function, one for each struct of the program below its abstract type. A struct without a count of parameters
gets none. `called` has the types that [`find_called_types`](@ref) finds.
"""
function make_list_constructors(constructor::ListConstructor, definitions::Vector{Definition}, called = ())
    made = Definition[]
    for definition in definitions
        definition.kind === :struct || continue
        name = find_struct_name(definition.form)
        name isa Symbol && Base.invokelatest(isdefined, definition.owner, name) || continue
        type = Base.invokelatest(getglobal, definition.owner, name)
        type isa Type && type <: constructor.supertype || continue
        parameter_count = constructor.count_parameters(type)
        parameter_count === nothing && continue
        other_counts = Int[constructor.find_other_counts(type); (given for (types, given) in called if typeintersect(types, Type{<:type}) !== Union{})...]
        push!(made, make_list_constructor(constructor, definition, name, type, parameter_count, other_counts))
    end
    return made
end

"""
The added methods `setindex!(list::X, value, place::Int)`, one for each list type `X` of the program that no method of the program changes. Each one throws
a `CanonicalIndexError`, as the method of Julia for each `AbstractArray` does. Giulia has no such method.
"""
function make_read_only_list_methods(definitions::Vector{Definition})
    made = Definition[]
    for definition in definitions
        definition.kind === :struct || continue
        name = find_struct_name(definition.form)
        name isa Symbol && Base.invokelatest(isdefined, definition.owner, name) || continue
        type = Base.invokelatest(getglobal, definition.owner, name)
        type isa Type && type <: AbstractVector && is_changed_only_by_base(type) || continue
        call = Expr(:call, GlobalRef(Base, :setindex!), Expr(:(::), :list, name), :value, Expr(:(::), :place, GlobalRef(Core, :Int)))
        exception = Expr(:call, GlobalRef(Base, :CanonicalIndexError), "setindex!", Expr(:call, GlobalRef(Core, :typeof), :list))
        form = Expr(:function, call, Expr(:block, Expr(:call, GlobalRef(Core, :throw), exception)))
        push!(made, Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED))
    end
    return made
end

"Whether each method of `setindex!` that a list of the type `type` can select belongs to `Base`."
is_changed_only_by_base(type::Type) = all(method -> method.module === Base, Base.invokelatest(methods, setindex!, Tuple{type, Any, Vararg{Any}}))

function find_struct_name(form::Expr)
    head = form.args[2]
    while get_head(head) in (:<:, :curly)
        head = head.args[1]
    end
    return head isa GlobalRef ? head.name : head
end

# The types that only the run knows, such as `CellVector{eltype(input)}(rule)` and `find_type(name)(values...)`.
#
# Giulia takes the call of such a type, and code that computes a type in the braces of another one, as Julia does. This file has the
# questions about these types that need another text in Giulia.

"The module that has the functions of the added definitions. Julia gets each function without a method, so that its name has a meaning."
module OpenTypeModule end

"Whether only the run knows the part `x` of a type: a variable, or a call that Julia can not compute without the variables."
is_open_part(c::Conversion, x) = x isa Symbol ? haskey(c.locals, x) : get_head(x) in (:call, :if) && (mentions_name(x, keys(c.locals)) || compute_type(c, x) === nothing)

"Whether a part of the type `x` is open, also in the braces of an inner type such as `Vector{typeof(value)}`."
holds_open_part(c::Conversion, x) = is_open_part(c, x) || get_head(x) === :curly && any(part -> holds_open_part(c, part), x.args[2:end])

"""
The text of a type that only the run knows, such as `K{typeof(value)}` with a type in the variable `K`, `CellVector{eltype(input)}`, or `Tuple{Int,keytype(items)}`.
The result is `nothing` for other code, and for a type of the language that Giulia takes only with known parts.
"""
function write_open_type!(c::Conversion, x)
    get_head(x) === :curly && length(x.args) > 1 && !any(part -> get_head(part) in (:<:, :...), x.args) || return nothing
    head = x.args[1]
    if !(head isa Symbol && (haskey(c.locals, head) || haskey(c.type_variables, head)))
        meaning = find_global(c, head)
        meaning !== nothing && takes_open_parts(meaning) || return nothing
        any(part -> holds_open_part(c, part), x.args[2:end]) || return nothing
    end
    parts = map(part -> is_open_part(c, part) ? write_value!(c, part) : write_type!(c, part), x.args[2:end])
    # `Vararg` is no value of the program, and it stands only in the braces of a tuple type.
    return string(has_meaning(c, head, Vararg) ? "Vararg" : write_value!(c, head), "{", join(parts, ","), "}")
end

"Whether Giulia takes code that computes a type in the braces of this type."
function takes_open_parts(meaning::Meaning)
    any(type -> meaning.value === type, (Tuple, Vararg, Union, Vector)) && return true
    meaning.kind === :type && meaning.value isa UnionAll && meaning.value !== Val || return false
    plain = Base.unwrap_unionall(meaning.value)
    return plain isa DataType && !(plain <: Union{NamedTuple, Type, Array, Ref, Ptr})
end

"""
The type that the inference of Julia gives for the call `x` of a function of the program that gives a type in each run, such as `find_type(Memo)`, or
`nothing` for other code. An argument that names a type is this type for the inference, and each other one can have any type.
"""
function infer_given_type(c::Conversion, x)
    get_head(x) === :call && !any(value -> get_head(value) === :..., x.args) || return nothing
    meaning = find_global(c, x.args[1])
    meaning !== nothing && meaning.value isa Function && is_own_thing(c.names, meaning.thing) || return nothing
    arguments = Type[is_type_name(c, value) ? Type{find_global(c, value).value} : Any for value in x.args[2:end] if !(get_head(value) in (:parameters, :kw))]
    type = infer_result_type(c.names, meaning.value, arguments)
    return type isa Type && type !== Union{} && type <: Type ? type : nothing
end

"""
The method needs each struct that the call `x` can give, such as `Note` and `Card` for `find_type(Memo)`. A function such as `find_note_type(::Type{Memo}) = Note`
only names the struct, so a part of the program gets the methods that make a value of it from the call.
"""
function add_given_structs!(c::Conversion, x)
    type = infer_given_type(c, x)
    type === nothing && return nothing
    for part in Base.uniontypes(type)
        plain = Base.isType(part) ? Base.unwrap_unionall(only(part.parameters)) : nothing
        plain isa DataType && isstructtype(plain) && !isabstracttype(plain) || continue
        thing = (plain.name.module, plain.name.name)
        is_own_thing(c.names, thing) && add_need!(c, thing)
    end
    return nothing
end

"""
The added methods `eltype(value::X) = eltype(typeof(value))`, one for each method `eltype(::Type{<:X})` of the program. Julia has such a method
for each value, and Giulia gives `Any` for the value of a struct.
"""
function make_item_type_methods(names::ProgramNames, definitions::Vector{Definition})
    made = Definition[]
    for definition in definitions
        definition.kind === :method && find_defined_thing(names, definition) == (Base, :eltype) || continue
        argument = last(get_signature_call(definition.form.args[1]).args)
        type = get_head(argument) === :(::) ? argument.args[end] : nothing
        get_head(type) === :curly && type.args[1] === :Type || continue
        owner = get_head(type.args[2]) === :<: ? type.args[2].args[end] : type.args[2]
        owner = get_head(owner) === :curly ? owner.args[1] : owner
        call = Expr(:call, GlobalRef(Base, :eltype), Expr(:(::), :value, owner))
        body = Expr(:call, GlobalRef(Base, :eltype), Expr(:call, GlobalRef(Core, :typeof), :value))
        form = Expr(:function, call, Expr(:block, Expr(:return, body)))
        push!(made, Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED))
    end
    return made
end

"Whether the code `x` is `Type` or `Type{T}`, which an argument has when each of its values is a type."
names_type_of_types(x) = x === :Type || get_head(x) === :curly && x.args[1] === :Type

"""
The code of a tuple with names from the list `x` behind a `;`. The keywords `options...` of the method are one already. A message of Giulia
says when the list has another type. In the older form, an argument without a type always goes through the support function, because only the run knows
its type. So do the pairs of an argument `fields...`, which are a tuple, and the pairs of a rule, such as `(name => value for (name, value) in options)`.
"""
function convert_named_values(c::Conversion, x; is_needed::Bool = :named_values in c.forms)
    x = name_empty_tuples(x)
    signature = get_head(c.code) in (:function, :(=)) ? get_signature_call(c.code.args[1]) : nothing
    arguments = get_head(signature) === :call ? signature.args[2:end] : Any[]
    keywords = Any[part for argument in arguments if get_head(argument) === :parameters for part in argument.args]
    is_open = Expr(:..., x) in arguments || any(argument -> (get_head(argument) === :kw ? argument.args[1] : argument) === x, [arguments; keywords])
    is_own_list = Expr(:..., x) in keywords
    is_rule = get_head(x) in (:generator, :comprehension, :typed_comprehension)
    return (is_needed || OLDER_FORMS in c.forms && (is_open || is_rule)) && !is_own_list && has_support(c, "make_named_values") ? Expr(:support, "make_named_values", x) : x
end

"""
Whether the variable `x` gets its value from `Base.unwrap_unionall` or from `supertype`. In Julia, this value is a `DataType` for each type
that is no union. In Giulia, it is a type without its braces, which can be a `UnionAll`.
"""
is_unwrapped_type(c::Conversion, x) = x isa Symbol && has_part(c.code) do part
    get_head(part) === :(=) && part.args[1] === x && get_head(part.args[2]) === :call && any(value -> has_meaning(c, part.args[2].args[1], value), (Base.unwrap_unionall, supertype))
end

"""
Whether `x` is a type that only the run knows and that can stand before a list: a call that gives the type of the items of a list, as
`eltype(list)[a, b]` has it, a call that gives a struct of the program, as `find_type(Memo)[a, b]`, or the type parameter of a local function, as in `T[a, b]`.
"""
gives_item_type(c::Conversion, x) = has_support(c, "make_list_of_type") &&
    (get_head(x) === :call && length(x.args) == 2 && has_meaning(c, x.args[1], eltype) || infer_given_type(c, x) !== nothing || is_type_of_closure(c, x))

"Whether the variable `x` is a type parameter of a local function, which gets a type as its argument in Giulia."
is_type_of_closure(c::Conversion, x) = x isa Symbol && has_part(c.code) do part
    (part !== c.code && is_local_function(part) || is_closure(part)) && get_head(part.args[1]) === :where && x in part.args[1].args[2:end] &&
        write_out_type_parameters(c, part.args[1]) !== part.args[1]
end

"The added function that gives the name of a type or a function in Julia for its name in Giulia, which can be longer."
const JULIA_NAME = :get_name_in_julia

"""
The method of the added function that `nameof(value)` goes through, or no definition for a program without a type or a function that has a longer name in
Giulia, such as

    function get_name_in_julia(name::Symbol)
        if (name === :ListNode_CollectionModule)
            return :ListNode
        end
        return name
    end

Two modules of a program can have a type or a function with one name, and Giulia has no modules. So the text of Giulia has a longer name for each of them.
The functions have a row only in a program that asks a value for its name.
"""
function make_name_answer(names::ProgramNames, definitions::Vector{Definition})
    has_question = any(definition -> asks_for_name(definition.form), definitions)
    changed = sort!([name => thing[2] for (thing, name) in names.names if name != make_plain_name(thing[2]) &&
        (is_type_at_home(thing...) || has_question && is_function_at_home(thing...))]; by = first)
    isempty(changed) && return Definition[]
    rows = [Expr(:&&, Expr(:call, GlobalRef(Core, :(===)), :name, QuoteNode(Symbol(name))), Expr(:return, QuoteNode(own))) for (name, own) in changed]
    call = Expr(:call, find_added_function(JULIA_NAME), Expr(:(::), :name, GlobalRef(Core, :Symbol)))
    form = Expr(:function, call, Expr(:block, rows..., Expr(:return, :name)))
    get_name(names, (OpenTypeModule, JULIA_NAME))
    neighbor = first(definitions)
    return [Definition(:method, neighbor.owner, neighbor.file, neighbor.line, form, form, ADDED)]
end

"Whether the code names the function `nameof`."
asks_for_name(x) = x isa Expr ? any(asks_for_name, x.args) : (x isa Symbol ? x : x isa QuoteNode ? x.value : x isa GlobalRef ? x.name : nothing) === :nameof

"Whether a type or a function of the program has a longer name in Giulia, so the program has the added function for it."
has_longer_names(names::ProgramNames) = haskey(names.names, (OpenTypeModule, JULIA_NAME))

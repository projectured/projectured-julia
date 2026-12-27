# The text of tuples, of tuples with names, and of a value that is taken apart.

function write_tuple!(c::Conversion, items)
    is_named = any(item -> get_head(item) in (:(=), :parameters, :kw), items)
    if !is_named
        texts = write_elements!(c, items; is_tuple = true)
        return length(texts) == 1 ? string("(", texts[1], ",)") : string("(", join(texts, ", "), ")")
    end
    parts = [part for item in items for part in (get_head(item) === :parameters ? item.args : (item,))]
    parts = Any[get_head(part) === :... ? Expr(:..., convert_named_values(c, part.args[1])) : part for part in parts]
    split = map(split_keyword, parts)
    for (part, (name, _)) in zip(parts, split)
        name === nothing && get_head(part) !== :... && add_reason!(c, :named_tuple)
    end
    texts = write_values!(c, Any[get_head(part) === :... ? value : open_named_part(c, value) for (part, (_, value)) in zip(parts, split)])
    names = [name === nothing ? "a" : make_plain_name(name) for (name, _) in split]
    isempty(parts) && return "(;)"
    if any(part -> get_head(part) === :..., parts)
        return string("(; ", join((get_head(part) === :... ? string(text, "...") : string(name, " = ", text) for (part, name, text) in zip(parts, names, texts)), ", "), ")")
    end
    return string("(", join((string(name, " = ", text) for (name, text) in zip(names, texts)), ", "), length(parts) == 1 ? ",)" : ")")
end

"Whether `x` is the code of a tuple with names, such as `(; a = 1)`."
is_named_tuple(x) = get_head(x) === :tuple && any(item -> get_head(item) in (:(=), :parameters, :kw), x.args)

"""
The code of a value that a tuple with names has as a part. Giulia has no tuple with names whose part has such a type, so the
part gets an open type. The code shows this for a tuple, and a message of Giulia says it for each other value.
"""
function open_named_part(c::Conversion, x)
    is_open = is_named_tuple(x) || :open_named_parts in c.forms && !(x isa Union{Number, String, Char, QuoteNode, Nothing})
    return is_open && has_support(c, "open_value") ? Expr(:support, "open_value", x) : x
end

"""
Write `target = value` for a tuple on the left side, such as `a, b = value`. The text of the
value is there already. Giulia takes names, fields and elements on the left side. Each other
part, such as the tuple in `(a, b), c = value`, gets a variable first.
"""
function write_parts!(c::Conversion, target::Expr, text::String)
    if get_head(target.args[1]) === :parameters || target.head === :parameters
        return write_named_parts!(c, target.head === :parameters ? target.args : target.args[1].args, text)
    end
    inner = Pair{String, Expr}[]
    names, lines = capture_lines!(c) do
        return write_in_order!(part -> write_part_target!(c, inner, part), c, target.args)
    end
    # Julia computes the value before the places.
    isempty(lines) || (text = keep_value!(c, text))
    append!(c.lines, lines)
    if :by_index in c.forms || :parts_alone in c.forms && any(part -> get_head(part) === :ref, target.args)
        list = occursin(r"^\w+$", text) ? text : keep_value!(c, text)
        foreach(((place, name),) -> name == "_" || write_line!(c, string(name, " = ", list, "[", place, "]")), enumerate(names))
    else
        write_line!(c, string(length(names) == 1 ? string("(", names[1], ",)") : join(names, ", "), " = ", text))
    end
    foreach(((name, part),) -> write_parts!(c, part, name), inner)
    return nothing
end

"The text of one part of the left side. A tuple in it gets a variable, and `inner` gets both."
function write_part_target!(c::Conversion, inner, part)
    part isa Symbol && return is_unused_name(part) ? "_" : write_target_name!(c, part)
    if get_head(part) === :tuple
        push!(inner, make_temporary!(c) => part)
        return first(last(inner))
    elseif get_head(part) === :...
        add_reason!(c, :splat_in_target)
        return string(write_part_target!(c, inner, part.args[1]), "...")
    elseif get_head(part) === :(::)
        add_reason!(c, :type_assertion)
        write_type!(c, part.args[2])
        return write_part_target!(c, inner, part.args[1])
    end
    return write_value!(c, part)
end

"`(; a, b) = value` reads the fields with these names."
function write_named_parts!(c::Conversion, parts, text::String)
    list = occursin(r"^\w+$", text) ? text : keep_value!(c, text)
    for part in parts
        name = part isa Symbol ? part : get_head(part) === :(::) && part.args[1] isa Symbol ? (add_reason!(c, :type_assertion); part.args[1]) : nothing
        name === nothing ? add_reason!(c, :splat_in_target) : write_line!(c, string(write_target_name!(c, name), " = ", list, ".", make_plain_name(name)))
    end
    return nothing
end

"The type of a tuple. `Tuple` is a tuple with any number of parts of any type."
function write_tuple_type!(c::Conversion, value)
    if value === NamedTuple
        return "NamedTuple"
    elseif !(value isa DataType)
        add_reason!(c, :type_parameter)
        add_parameter_needs!(c, Base.unwrap_unionall(value))
        return value <: NamedTuple ? "NamedTuple" : "Tuple{Any}"
    elseif value <: NamedTuple
        names, types = value.parameters
        names isa Tuple && types isa DataType || (add_reason!(c, :type_parameter); return "NamedTuple")
        parts = [string(make_plain_name(name), "::", write_type_value!(c, type)) for (name, type) in zip(names, types.parameters)]
        return string("@NamedTuple{", join(parts, ","), "}")
    elseif value === Tuple
        return "Tuple"
    end
    parts = [part isa Core.TypeofVararg ? string("Vararg{", write_type_value!(c, part.T), "}") : write_type_value!(c, part) for part in value.parameters]
    return string("Tuple{", join(parts, ","), "}")
end

"""
The arguments of a call of `callee`, which is a function or a struct of the program. An argument that must be a tuple with one
exact type names it, such as `box::Tuple{Int,Int}`, because Giulia selects no method by the types in a tuple that only
the run knows. The code of a tuple shows its type, and so does the signature. After a message of Giulia, the code of a tuple also names its type.
All methods for this count of values have the same type at this place, so each other value is
a fault in Julia too: a `MethodError`, where Giulia gives a `TypeError`.
"""
function name_tuple_types(c::Conversion, callee, arguments)
    is_value(argument) = !(argument isa LineNumberNode || get_head(argument) in (:parameters, :kw))
    can_be_open(argument) = argument isa Union{Symbol, Expr} && !(get_head(argument) in (:(::), :->)) && !(argument in c.tuple_arguments) && (get_head(argument) !== :tuple || :exact_tuples in c.forms)
    any(argument -> is_value(argument) && can_be_open(argument), arguments) && !any(argument -> get_head(argument) === :..., arguments) || return arguments
    types = find_tuple_types(callee, count(is_value, arguments))
    any(!isnothing, types) || return arguments
    place = 0
    return map(arguments) do argument
        is_value(argument) || return argument
        place += 1
        return types[place] !== nothing && can_be_open(argument) ? Expr(:(::), argument, types[place]) : argument
    end
end

"""
The arguments of `push!(list, items...)`. An item that a message of Giulia named gets the type of the list, as in
`push!(list, band::Tuple{Int,Int})`. The message calls the code of a tuple "the value". A part of a text becomes a `String`,
but not in a list that the converter makes, which has the type of the part. A pair gets the type of the list with `convert_value`,
or with the constructor of this type when only the run knows the type of a part.
"""
function name_item_types(c::Conversion, arguments)
    is_made = arguments[1] isa Symbol && startswith(get(c.locals, arguments[1], ""), "temporary_")
    is_made || (arguments = Any[arguments[1]; make_whole_texts(c, arguments[2:end], "this array")])
    type = any(has_open_part, arguments[2:end]) ? find_pair_type(c, arguments[1]) : nothing
    type === nothing || (arguments = Any[arguments[1]; [has_open_part(item) ? Expr(:call, type, item.args[2:3]...) : item for item in arguments[2:end]]])
    return Any[arguments[1]; [name_item_type(c, argument) for argument in arguments[2:end]]]
end

"Whether `x` is the code of a pair with a part that can have a type that only the run knows: the value of a call, of a field or of a variable."
has_open_part(x) = is_pair(x) && any(part -> part isa Union{Symbol, Expr}, x.args[2:3])

"The type of the pairs in the local list `list`, whose only value is an empty list with a written type, such as `Pair{String,Any}[]`, or `nothing`."
function find_pair_type(c::Conversion, list)
    list isa Symbol && haskey(c.locals, list) && get_head(c.code) in (:function, :(=)) && !mentions_name(c.code.args[1], (list,)) || return nothing
    values = Any[]
    visit(x) = x isa Expr && (get_head(x) === :(=) && x.args[1] === list && push!(values, x.args[2]); foreach(visit, x.args))
    visit(c.code.args[2])
    length(values) == 1 && get_head(values[1]) === :ref && length(values[1].args) == 1 && names_type(c, values[1].args[1]) || return nothing
    type = compute_type(c, values[1].args[1])
    return type isa DataType && type <: Pair && isconcretetype(type) ? values[1].args[1] : nothing
end

"""
The code of the item `x` of a list with the type of the list, when a message of Giulia named the item. For a list that also takes `nothing`,
this is the type of the other items. A tuple with names gets the type of each part, because Giulia changes no such tuple as a whole.
"""
function name_item_type(c::Conversion, x)
    for form in c.forms
        found = match(ITEM_FORM, string(form))
        found === nothing && continue
        types = filter(type -> type <: Union{Tuple, Pair, NamedTuple}, Base.uniontypes(find_julia_type(c.names, found[1])))
        length(types) == 1 || continue
        type = only(types)
        if type <: NamedTuple
            is_named_tuple(x) && found[2] == "the value" && has_support(c, "open_value") && return name_part_types(c, x, type)
            continue
        end
        if type <: Pair
            is_call = get_head(x) === :call && !is_pair(x)
            is_named = is_pair(x) || (is_call ? (meaning = find_global(c, x.args[1])) !== nothing && get_name(c.names, meaning.thing) == found[2] : x isa Symbol && get(c.locals, x, nothing) == found[2])
            is_named && has_support(c, "convert_value") && return Expr(:support, "convert_value", type, x)
            continue
        end
        is_named = get_head(x) === :tuple ? found[2] == "the value" && length(x.args) == fieldcount(type) : x isa Symbol && get(c.locals, x, nothing) == found[2]
        is_named || continue
        get_head(x) === :tuple && :converted_parts in c.forms && (x = Expr(:tuple, map((part, wanted) -> convert_list_part(c, part, wanted), x.args, fieldtypes(type))...))
        return Expr(:(::), x, type)
    end
    return x
end

"The code of the value `x` for the field `name`. When a message of Giulia named the field, a tuple gets the type of the field."
function name_field_tuple(c::Conversion, name::Symbol, x)
    get_head(x) === :tuple || return x
    for form in c.forms
        startswith(string(form), string("the field ", name, " takes ")) || continue
        types = filter(type -> type <: Tuple && fieldcount(type) == length(x.args), Base.uniontypes(find_julia_type(c.names, last(split(string(form), " takes "; limit = 2)))))
        length(types) == 1 && return Expr(:(::), x, only(types))
    end
    return x
end

"The code of the part `x` of a tuple for a place of the type `type`. A message of Giulia said that a list there has other items, so it becomes a list of this type, as in Julia."
convert_list_part(c::Conversion, x, type) = type <: Vector && has_support(c, "convert_value") ? Expr(:support, "convert_value", type, x) : x

"The code of the tuple with names `x`, where each part has its type in the tuple type `type`. Each name of the code must be in the type."
function name_part_types(c::Conversion, x::Expr, type)
    function name_part(part)
        get_head(part) === :parameters && return Expr(:parameters, map(name_part, part.args)...)
        name, value = part isa Symbol ? (part, part) : get_head(part) in (:(=), :kw) ? part.args : return part
        name isa Symbol && hasfield(type, name) || return part
        wanted = fieldtype(type, name)
        value isa Union{Number, String, Char, QuoteNode} && return part
        value = wanted === Any ? Expr(:support, "open_value", value) : :converted_parts in c.forms && wanted <: Vector ? convert_list_part(c, value, wanted) : Expr(:(::), value, wanted)
        return Expr(part isa Symbol ? :kw : part.head, name, value)
    end
    return Expr(x.head, map(name_part, x.args)...)
end

"Whether the value of `x` can be the code of a pair, also in a branch of a conditional."
gives_pair(x) = is_pair(x) || get_head(x) in (:if, :elseif) && any(gives_pair, x.args[2:end]) || get_head(x) === :block && !isempty(x.args) && gives_pair(x.args[end])

"The code of the argument `x` in the signature of the method, such as `x`, `x::Int` or `x...`, or `nothing` when the method has no such argument."
function find_argument(c::Conversion, x::Symbol)
    get_head(c.code) in (:function, :(=)) || return nothing
    signature = get_signature_call(c.code.args[1])
    get_head(signature) === :call || return nothing
    get_code(argument) = get_head(argument) === :kw ? argument.args[1] : argument
    get_name(argument) = get_head(argument) === :... || get_head(argument) === :(::) && length(argument.args) == 2 ? get_name(argument.args[1]) : argument
    arguments = [map(get_code, argument.args) for argument in signature.args[2:end] if get_head(argument) === :parameters]
    codes = Any[Iterators.flatten(arguments)..., (get_code(argument) for argument in signature.args[2:end] if get_head(argument) !== :parameters)...]
    place = findfirst(code -> get_name(code) === x, codes)
    return place === nothing ? nothing : codes[place]
end

"""
Whether the method does not say the type of the list `x`: an argument without a type or without types in braces, a field, or the value of a call.
"""
function is_unknown_list(c::Conversion, x)
    x isa Symbol || return get_head(x) in (:., :call)
    argument = find_argument(c, x)
    return argument isa Symbol || get_head(argument) === :(::) && get_head(argument.args[end]) !== :curly
end

"""
Whether the list `x` in `eachindex(x)` can be a tuple, for which Giulia has no `eachindex`: only the run knows its type, or an answer of Giulia
says so.
"""
can_be_tuple(c::Conversion, x) = has_support(c, "list_tuple_places") && (:tuple_places in c.forms || is_open_list(c, x, true))

"""
The code of `push!(list, name => value)` when only the run knows the type of the list, as calls of the support function `name`, or `nothing` for
each other push. In Julia, a list of pairs changes the type of the pair.
"""
function make_pair_push(c::Conversion, name::String, arguments)
    has_support(c, name) && any(gives_pair, arguments[2:end]) && is_unknown_list(c, arguments[1]) || return nothing
    return foldl((list, item) -> Expr(:support, name, list, item), arguments)
end

"""
The arguments of the constructor `callee`. An empty dictionary, set or list of another type than that of the field, such as
`Dict{Int,Int}()` for a field `Dict{Int,Any}`, gets the type of the field, because the constructor of Julia converts it.
"""
function name_empty_values(c::Conversion, callee, arguments)
    callee isa DataType && isstructtype(callee) && is_own_thing(c.names, (parentmodule(callee), nameof(callee))) || return arguments
    length(arguments) == fieldcount(callee) && !any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments) || return arguments
    any(method -> Any[Base.unwrap_unionall(method.sig).parameters[2:end]...] == Any[fieldtypes(callee)...], Base.invokelatest(methods, callee)) || return arguments
    return map(arguments, fieldtypes(callee)) do argument, field
        get_head(argument) in (:call, :ref) && length(argument.args) == 1 && names_type(c, argument.args[1]) && isconcretetype(field) && field <: Union{Dict, Set, Vector} || return argument
        type = compute_type(c, argument.args[1])
        argument.head === :ref && (type = Vector{type})
        type isa DataType && type !== field && type.name === field.name || return argument
        return field <: Vector ? Expr(:ref, eltype(field)) : Expr(:call, field)
    end
end

"The arguments of the constructor `callee`. A message of Giulia said that a variable can be `nothing`, and that the field with this type takes no `nothing`."
function open_absent_values(c::Conversion, callee, arguments)
    types = [found[1] for found in (match(ABSENT_FORM, string(form)) for form in c.forms) if found !== nothing]
    is_closed(field) = write_type_value!(Conversion(c.names, c.owner), field) in types
    is_plain = !isempty(types) && has_support(c, "open_value") && callee isa DataType && length(arguments) == fieldcount(callee)
    is_plain && !any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments) || return arguments
    return map((argument, field) -> argument isa Symbol && haskey(c.locals, argument) && is_closed(field) ? Expr(:support, "open_value", argument) : argument, arguments, fieldtypes(callee))
end

"Whether a tuple type names the type of each value."
is_exact_tuple(type) = type isa DataType && type <: Tuple && isconcretetype(type)

"For each place of a call with `count` values, the exact tuple type that each method of `callee` has there, or `nothing`."
function find_tuple_types(callee, count::Int)
    lists = Any[]
    for method in Base.invokelatest(methods, callee)
        types = find_place_types(method, count)
        types === nothing || push!(lists, types)
    end
    if callee isa DataType && isstructtype(callee) && count == fieldcount(callee) && length(lists) == 2
        # The two constructors that Julia makes for each struct: one takes the types of the fields, and one converts each value.
        fields = Any[fieldtypes(callee)...]
        fields in lists && fill(Any, count) in lists && (lists = Any[fields])
    end
    return Any[!isempty(lists) && is_exact_tuple(lists[1][place]) && all(types -> types[place] === lists[1][place], lists) ? lists[1][place] : nothing for place in 1:count]
end

"The types that a method has for the places of a call with `count` values, or `nothing` when it takes another count."
function find_place_types(method::Method, count::Int)
    types = Any[Base.unwrap_unionall(method.sig).parameters[2:end]...]
    if !isempty(types) && Base.isvarargtype(types[end])
        rest = pop!(types)
        append!(types, fill(Base.unwrapva(rest), max(count - length(types), 0)))
    end
    return length(types) == count ? types : nothing
end

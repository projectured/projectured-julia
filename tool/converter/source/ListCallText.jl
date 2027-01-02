# The calls that go through one list or through two lists together: the loops over `enumerate` and `zip`,
# the calls with a point, a tuple from a list, and a comparison with one fixed value.

"Whether `x` is a call of `value` with plain arguments, and `count` says yes to their number."
is_plain_call(count::Function, c::Conversion, x, value) = get_head(x) === :call && has_meaning(c, x.args[1], value) &&
    count(length(x.args) - 1) && !any(argument -> get_head(argument) in (:..., :parameters, :kw), x.args[2:end])

"""
The text of `enumerate(items)` or `zip(items, others)` behind the `in` of a loop, or `nothing` for another list.
Leia has both only there. `pairs(items)` of a constant list gives the same values as its `enumerate`.
"""
function write_joined_lists!(c::Conversion, x)
    if is_plain_call(==(1), c, x, enumerate) || OLDER_FORMS in c.forms && is_plain_call(==(1), c, x, pairs) && is_constant_list(c, x.args[2])
        items = x.args[2]
        is_joined = get_head(items) === :call && any(value -> has_meaning(c, items.args[1], value), (enumerate, zip))
        return string("enumerate(", is_joined ? write_value!(c, items) : write_iterated!(c, items), ")")
    end
    if is_plain_call(>(1), c, x, zip)
        # Leia must know that each list behind the first one is an array or a tuple.
        collect_list(arguments...) = Expr(:call, GlobalRef(Base, :collect), arguments...)
        close_list(list) = :exact_lists in c.forms ? collect_list(GlobalRef(Core, :Any), list) : :exact_texts in c.forms ? collect_list(list) : list
        return string("zip(", join(write_values!(c, Any[x.args[2]; map(close_list, x.args[3:end])]), ", "), ")")
    end
    return nothing
end

"""
The code of a list for `enumerate(items)` or `zip(items, others)` as an argument, or `nothing` for another argument. A loop fills
the list, because Leia has both only as the lists of a loop.
"""
function make_joined_list(c::Conversion, x)
    is_places = is_plain_call(==(1), c, x, enumerate)
    is_places || is_plain_call(>(1), c, x, zip) || return nothing
    parts = Expr(:tuple, (gensym("part") for _ in 1:(is_places ? 2 : length(x.args) - 1))...)
    return Expr(:hidden_list, Expr(:comprehension, Expr(:generator, parts, Expr(:(=), parts, x))))
end

"Whether `x` names a constant whose value is a list with the places 1, 2 and so on."
function is_constant_list(c::Conversion, x)
    meaning = find_global(c, x)
    return meaning !== nothing && meaning.kind === :constant && meaning.value isa AbstractVector && eachindex(meaning.value) == 1:length(meaning.value)
end

"The rule `value for item in items` as a function. A tuple of names takes the parts of one item."
function make_item_rule(target, value)
    argument = get_head(target) === :tuple ? Expr(:tuple, target) : target
    return Expr(:->, argument, value)
end

"The functions of Julia for which `f(value)` is the function that compares its argument with `value`."
const COMPARING_FUNCTIONS = Set{Any}([==, !=, <, <=, >, >=, isequal, in, startswith, endswith, contains, occursin])

"""
The function for `==(value)`. In the older form, only a literal goes to the function of the library, because a program can read the operator and the
value of its result, as in `"status" => ==("done")`. Each other value stands in a closure, which computes it once, as Julia does.
"""
function write_comparison!(c::Conversion, compare, value)
    is_literal = value isa Union{Number, String, Char, QuoteNode}
    (is_literal || !(OLDER_FORMS in c.forms)) && has_waiting_method(c.names.library, string(nameof(compare))) && return string(nameof(compare), "(", write_value!(c, value), ")")
    item = gensym("item")
    make_rule(fixed) = Expr(:->, item, Expr(:call, GlobalRef(Base, nameof(compare)), item, fixed))
    is_literal && return write_value!(c, make_rule(value))
    fixed = gensym("fixed")
    return write_value!(c, Expr(:let, Expr(:(=), fixed, value), Expr(:block, make_rule(fixed))))
end

"The functions of the packages of Julia that a program names with their module, each with the function of the library or of the support files that does the same."
const INNER_FUNCTIONS = Dict{Any, String}(Base.tail => "get_rest_values", Base.setindex => "replace_value", Base.n_avail => "count_channel_values",
    Base.structdiff => "remove_named_values", Base.remove_linenums! => "remove_line_numbers!", Iterators.flatten => "join_lists", Iterators.take => "take_values",
    Iterators.drop => "drop", Iterators.countfrom => "countfrom", Iterators.partition => "partition",
    Iterators.reverse => "reverse_iterator", Iterators.filter => "Filter", Libc.strftime => "strftime", Libc.strerror => "strerror",
    Sys.which => "which", Sys.username => "username", Meta.isexpr => "isexpr", esc => "escape_code", base64encode => "base64encode", base64decode => "base64decode", sha256 => "sha256", hmac_sha256 => "hmac_sha256",
    Base.sync_end => "wait_for_tasks",
    Threads.atomic_xchg! => "atomic_xchg!", Threads.atomic_cas! => "atomic_cas!", Threads.atomic_add! => "atomic_add!")

"The function of Leia that does the same as the inner function `value` of `Base`, or `nothing`. The support files have it, or the library."
function find_inner_function(c::Conversion, value)
    name = get(INNER_FUNCTIONS, value, nothing)
    return name in c.names.library.names ? name : nothing
end

"Whether Leia said that an `eachindex` of the method gets a text. Then each `eachindex` there takes a list or a text."
gives_text_places(c::Conversion) = :text_places in c.forms && has_support(c, "list_places")

"""
The code for a call that goes through a list with a support function, or `nothing` for another call: a comparison with
one fixed value, the values of a rule at the end or the start of a list, and `unique`, `only`, `minimum` or `maximum` of the values of a rule.
"""
function write_list_call!(c::Conversion, value, arguments)
    based = write_based_number!(c, value, arguments)
    based === nothing || return based
    # Leia selects the method of `vcat` for a list of lists when the program runs, and it has none for open types.
    value === vcat && any(argument -> get_head(argument) === :..., arguments) && has_support(c, "join_all_lists") &&
        return write_value!(c, Expr(:support, "join_all_lists", Expr(:ref, :Any, arguments...)))
    # `push!` is a function of the language, and it takes no list whose count only the run knows.
    value === push! && get_head(arguments[1]) !== :... && any(argument -> get_head(argument) === :..., arguments) &&
        !any(argument -> get_head(argument) in (:parameters, :kw), arguments) && has_support(c, "push_values!") &&
        return write_value!(c, Expr(:support, "push_values!", arguments[1], Expr(:ref, :Any, arguments[2:end]...)))
    any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments) && return nothing
    value === length && length(arguments) == 3 && has_support(c, "count_characters") && return write_value!(c, Expr(:support, "count_characters", arguments...))
    value === eachindex && length(arguments) == 1 && can_be_tuple(c, arguments[1]) && return write_value!(c, Expr(:support, "list_tuple_places", arguments[1]))
    value === eachindex && length(arguments) == 1 && gives_text_places(c) && return write_value!(c, Expr(:support, "list_places", arguments[1]))
    value === eachindex && length(arguments) == 2 && has_support(c, "list_shared_places") && return write_value!(c, Expr(:support, "list_shared_places", arguments...))
    # The `vcat` of Leia starts with a list.
    OLDER_FORMS in c.forms && value === vcat && length(arguments) > 1 && arguments[1] isa Union{Number, String, Char} && has_support(c, "collect_joined_items") &&
        return write_value!(c, Expr(:support, "collect_joined_items", Expr(:ref, :Any, arguments...)))
    # Two lists at a time, so each step knows its types. Leia has a `vcat` for up to four lists.
    value === vcat && (length(arguments) > 4 || :joined_pairs in c.forms && length(arguments) > 1) && has_support(c, "join_two_lists") &&
        return write_value!(c, foldl((joined, part) -> Expr(:support, "join_two_lists", joined, part), arguments))
    # Leia reads no text from an `IOBuffer`. The only use of such a buffer that the converter has a form for is a loop over its lines.
    (OLDER_FORMS in c.forms || value === readlines) && value in (eachline, readlines) && length(arguments) == 1 && get_head(arguments[1]) === :call && length(arguments[1].args) == 2 && has_meaning(c, arguments[1].args[1], IOBuffer) &&
        !(get_head(arguments[1].args[2]) in (:..., :parameters, :kw)) && has_support(c, "list_lines") && return write_value!(c, Expr(:support, "list_lines", arguments[1].args[2]))
    value === first && length(arguments) == 1 && is_simple_loop(arguments[1]) && return write_first_of_rule!(c, arguments[1])
    value in COMPARING_FUNCTIONS && length(arguments) == 1 && return write_comparison!(c, value, arguments[1])
    inner = find_inner_function(c, value)
    inner === nothing || return write_value!(c, Expr(:support, inner, arguments...))
    if value in (append!, prepend!) && length(arguments) == 2 && get_head(arguments[2]) === :generator
        return write_value!(c, Expr(:call, GlobalRef(Base, nameof(value)), arguments[1], Expr(:hidden_list, Expr(:comprehension, arguments[2]))))
    end
    length(arguments) == 1 && get_head(arguments[1]) in (:generator, :flatten) || return nothing
    value in (minimum, maximum) && !is_simple_generator(arguments[1]) || value in (unique, only) || return nothing
    return write_value!(c, Expr(:call, GlobalRef(Base, nameof(value)), Expr(:hidden_list, Expr(:comprehension, arguments[1]))))
end

"Whether `x` is a rule over one list, with or without a condition."
is_simple_loop(x) = get_head(x) === :generator && length(x.args) == 2 && !(get_head(x.args[1]) in (:generator, :flatten)) &&
    (get_head(x.args[2]) === :(=) || get_head(x.args[2]) === :filter && length(x.args[2].args) == 2)

"The first value of a rule: a loop that ends at this value, because the rule can have an effect or throw at a later one."
function write_first_of_rule!(c::Conversion, x::Expr)
    found, value = make_variable!(c), make_variable!(c)
    write_line!(c, string(c.locals[found], " = false"))
    write_line!(c, string(c.locals[value], " = open_value(nothing)"))
    write_statement!(c, write_generator_loop(item -> Expr(:block, Expr(:(=), value, item), Expr(:(=), found, true), Expr(:break)), x), nothing)
    write_line!(c, string("if !", c.locals[found]))
    write_line!(c, "throw(ArgumentError(\"collection must be non-empty\"))")
    write_line!(c, "end")
    return c.locals[value]
end

"The text of `parse(Int, text; base = 16)` or `tryparse` with a support function, or `nothing` for another call. The type can be the value of a variable."
function write_based_number!(c::Conversion, value, arguments)
    value in (parse, tryparse) && length(arguments) == 3 && has_support(c, "parse_in_base") || return nothing
    place = findfirst(argument -> get_head(argument) in (:parameters, :kw), arguments)
    word = place === nothing ? nothing : get_head(arguments[place]) === :kw ? arguments[place] : length(arguments[place].args) == 1 ? arguments[place].args[1] : nothing
    base = word === :base ? word : get_head(word) === :kw && word.args[1] === :base ? word.args[2] : nothing
    others = deleteat!(copy(arguments), something(place, 1))
    base !== nothing && get_head(others[2]) !== :... && (is_type_name(c, others[1]) || others[1] isa Symbol) || return nothing
    return write_value!(c, Expr(:support, string(nameof(value), is_type_name(c, others[1]) ? "_in_base" : "_in_open_base"), others..., base))
end

"""
The code of a change with a point whose sign is `head`, such as `list[places] .= values`, `list .= values` or `list .+= value`, with a
support function, or `nothing` for another one. The list and its places have no parts to compute, when the change also reads them.
"""
function make_point_assignment(c::Conversion, head::Symbol, target, values)
    is_part = get_head(target) === :ref && length(target.args) == 2 && !mentions_name(target.args[2], (:end, :begin))
    is_part || target isa Symbol || return nothing
    has_support(c, "write_point_values!") || return nothing
    list, places = is_part ? target.args : (target, Expr(:call, GlobalRef(Base, :eachindex), target))
    if head !== :.=
        is_part && !all(is_simple, target.args) && return nothing
        values = Expr(:call, Symbol(chop(string(head))), target, values)
    end
    return Expr(:support, "write_point_values!", list, places, values)
end

"The code `(items...,)` for `Tuple(items)`. The rule of a generator fills a list first."
function make_tuple_code(items)
    list = get_head(items) === :generator ? Expr(:hidden_list, Expr(:comprehension, items)) : items
    return Expr(:tuple, Expr(:..., list))
end

"""
The code of the call of a constructor with one list, such as `Point(parts..., 1)`, or `nothing` for another call. It has a
call for each count of values that a method of Julia takes, because Leia selects the method before the run, and only the
run knows the count of the list. Another count stops with an error, as in Julia. A call of `+` or `*` is a loop over the list.
"""
function make_counted_call(c::Conversion, callee, arguments)
    fold = make_operator_fold(c, callee, arguments)
    fold === nothing || return fold
    places = findall(argument -> get_head(argument) === :..., arguments)
    is_fixed(argument) = argument isa Union{Symbol, Number, String, Char, QuoteNode}
    length(places) == 1 && all(is_fixed, arguments[1:places[1]-1]) && !any(argument -> get_head(argument) in (:parameters, :kw), arguments) || return nothing
    is_type_name(c, callee) || get_head(callee) === :curly && !mentions_name(callee, keys(c.locals)) && !mentions_name(callee, keys(c.type_variables)) || return nothing
    type = Base.unwrap_unionall(compute_type(c, callee))
    type isa DataType || return nothing
    place, others = places[1], length(arguments) - 1
    counts = sort!(unique(method.nargs - 1 for owner in (type, type.name.wrapper) for method in methods(owner) if !method.isva && method.nargs > max(others, 1)))
    items, list = arguments[place].args[1], gensym("list")
    values = get_head(items) === :generator ? Expr(:hidden_list, Expr(:comprehension, items)) : Expr(:vect, arguments[place])
    call_with(count) = Expr(:call, callee, arguments[1:place-1]..., (Expr(:ref, list, item) for item in 1:count-others)..., arguments[place+1:end]...)
    has_count(count) = Expr(:call, GlobalRef(Base, :(==)), Expr(:call, GlobalRef(Base, :length), list), count - others)
    last_call = Expr(:call, GlobalRef(Base, :error), string("no method of ", type.name.name, " takes this count of values"))
    return Expr(:let, Expr(:(=), list, values), Expr(:block, foldr((count, rest) -> Expr(:if, has_count(count), call_with(count), rest), counts; init = last_call)))
end

"""
The loop for `+(first, others...)`, or for the same call of `*`, or `nothing` for another call. Julia computes both from left to right. The
list is the last argument, and a value stands before it. A method of the program that takes more than two values has a meaning of its own.
"""
function make_operator_fold(c::Conversion, callee, arguments)
    operator = findfirst(value -> has_meaning(c, callee, value), (+, *))
    is_list(argument) = get_head(argument) === :...
    operator !== nothing && length(arguments) >= 2 && is_list(arguments[end]) && !any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments[1:end-1]) || return nothing
    any(method -> (method.isva || method.nargs > 3) && is_own_module(c.names, method.module), Base.invokelatest(methods, (+, *)[operator])) && return nothing
    combine = GlobalRef(Base, (:+, :*)[operator])
    start = foldl((left, right) -> Expr(:call, combine, left, right), arguments[1:end-1])
    return write_fold(c, combine, arguments[end].args[1], start, false)
end

"""
The code of a call that gives no value to a keyword without a default value, with its keywords in an open value, or `nothing` for another
call. The answer of Leia names the keyword, because Leia refuses such a call before the run. Julia throws an `UndefKeywordError` in the run.
"""
function make_lacking_call(c::Conversion, callee, arguments)
    asked = [Symbol(match(KEYWORD_FORM, string(form))[1]) for form in c.forms if occursin(KEYWORD_FORM, string(form))]
    (isempty(asked) || !has_support(c, "open_value")) && return nothing
    keywords = [Iterators.flatten(get_head(argument) === :parameters ? argument.args : (argument,) for argument in arguments if get_head(argument) in (:parameters, :kw))...]
    any(keyword -> get_head(keyword) === :..., keywords) && return nothing
    given = [keyword isa Symbol ? keyword : keyword.args[1] for keyword in keywords]
    meaning = callee isa Union{Symbol, GlobalRef} && !haskey(c.locals, callee) ? find_global(c, callee) : nothing
    meaning !== nothing && meaning.value isa Union{Type, Function} || return nothing
    takes(name) = any(method -> name in Base.kwarg_decl(method), methods(meaning.value))
    return any(name -> !(name in given) && takes(name), asked) ? open_call_keywords(Expr(:call, callee, arguments...)) : nothing
end

"Whether the library of Leia has the form of Julia with a dot whose function is `name`, and the definition does not need the older form."
has_dotted_form(c::Conversion, name::String) = !(OLDER_FORMS in c.forms) && name in c.names.library.language_names

"Whether `x` is one value for all elements of a call with a dot, and its text says so: a type, a number, a text or a symbol."
is_dotted_constant(c::Conversion, x) = x isa Union{Number, String, Char, QuoteNode} || is_type_name(c, x)

"""
The text of a call with a dot as in Julia, such as `length.(texts)`, `(left .- right)` or `tryparse.(Float64, words)`, or `nothing` when Leia has no such form
for it. The closure that calls the function for one element shows how the converter writes this call. When the closure calls a plain name or an operator with the
same arguments, the name or the operator stands before the lists. Else the closure stands there, as in `((part) -> part.width).(boxes)`.
"""
function write_dotted_call!(c::Conversion, callee, arguments)
    is_keyword(argument) = get_head(argument) in (:parameters, :kw)
    plain = filter(!is_keyword, arguments)
    keywords = [part for argument in arguments if is_keyword(argument) for part in (argument.head === :parameters ? argument.args : (argument,))]
    has_dotted_form(c, "_get_dotted_item") && !isempty(plain) && !any(argument -> get_head(argument) === :..., [plain; keywords]) || return nothing
    if callee isa Symbol && haskey(c.locals, callee) || get_head(callee) in (:->, :function)
        text = write_value!(c, callee)
        return string(callee isa Symbol ? text : put_in_parentheses(text), ".(", write_arguments!(c, arguments), ")")
    end
    names = [is_dotted_constant(c, argument) ? argument : gensym("part") for argument in plain]
    lists = [index for index in eachindex(plain) if names[index] !== plain[index]]
    isempty(lists) && return nothing
    kept = [Expr(:kw, keyword isa Symbol ? keyword : keyword.args[1], gensym("keyword")) for keyword in keywords]
    options = isempty(kept) ? Any[] : Any[Expr(:parameters, kept...)]
    rule = put_in_parentheses(write_value!(c, Expr(:->, Expr(:tuple, names[lists]..., (keyword.args[2] for keyword in kept)...), Expr(:call, callee, options..., names...))))
    found = match(r"^\(\(([^()]*)\) -> (.*)\)$"s, rule)
    found === nothing && return isempty(keywords) ? string(rule, ".(", write_arguments!(c, plain[lists]), ")") : nothing
    heads, body = split(found[1], ", "), found[2]
    texts = [index in lists ? heads[findfirst(==(index), lists)] : write_value!(c, plain[index]) for index in eachindex(plain)]
    values = join(texts, ", ")
    call = match(r"^([\w.!]+)\((.*)\)$"s, body)
    call !== nothing && has_same_arguments(call[2], values, heads[length(lists)+1:end]) && return string(call[1], ".(", write_arguments!(c, arguments), ")")
    isempty(keywords) || return nothing
    # An operator stands between its two values or before its value. A word such as `in` has no form with a dot there, and it can stand before the lists.
    sign = string(callee isa GlobalRef ? callee.name : callee)
    if body == string("(", join(texts, string(" ", sign, " ")), ")") && length(plain) == 2
        occursin(r"^\w", sign) && return string(sign, ".(", write_arguments!(c, plain), ")")
        return string("(", join(write_values!(c, plain), string(" .", sign, " ")), ")")
    end
    length(plain) == 1 && !occursin(r"^\w", sign) && body in (string(sign, texts[1]), string(sign, "(", texts[1], ")"), string("(", sign, texts[1], ")")) &&
        return string("(.", sign, put_in_parentheses(write_value!(c, plain[1])), ")")
    return string(rule, ".(", write_arguments!(c, plain[lists]), ")")
end

"Whether `text` has the arguments `values`, and then one keyword for each name in `options`, such as `part; digits = keyword`."
function has_same_arguments(text, values, options)
    isempty(options) && return text == values
    parts = startswith(text, string(values, "; ")) ? split(chopprefix(text, string(values, "; ")), ", ") : []
    return length(parts) == length(options) && all(endswith(part, string(" = ", option)) for (part, option) in zip(parts, options))
end

put_in_parentheses(text::String) = startswith(text, '(') && endswith(text, ')') ? text : string("(", text, ")")

"""
The text of a change with a dot as in Julia, such as `list[places] .= values` or `sizes .+= 1`, or `nothing` when Leia has no such form for it. The target is a
name, a field or a place in a list.
"""
function write_dotted_change!(c::Conversion, head::Symbol, target, values)
    has_dotted_form(c, "_assign_dotted!") && (target isa Symbol || get_head(target) in (:ref, :.)) || return nothing
    place = write_value!(c, target)
    occursin(target isa Symbol ? r"^\w[\w!]*$" : get_head(target) === :ref ? r"^\w.*\]$"s : r"^\w.*\.[\w!]+$"s, place) || return nothing
    return string(place, " ", head, " ", write_value!(c, values))
end

"""
The text of a call with a point, such as `f.(items)` or `a .- b`. Without the form of Leia, a support function calls `f` for each part when the program
runs, because only then Leia knows which values are lists. `f` is an operator such as `-`, or code. A function that gets a closure as a value,
such as `string`, gets one here with an argument for each list, as in `string.(names, ":")`.
"""
function write_point_call!(c::Conversion, callee, arguments)
    text = write_dotted_call!(c, callee, arguments)
    text === nothing || return text
    with_keywords = write_out_point_keywords(c, callee, arguments)
    with_keywords === nothing || return write_value!(c, with_keywords)
    is_plain = length(arguments) in 1:2 && !any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments)
    if !(is_plain && has_support(c, "broadcast_values"))
        return add_form!(c, :broadcast, "f.(items)", arguments...)
    end
    names = [gensym("part") for _ in arguments]
    is_operator = callee isa GlobalRef && Base.isoperator(callee.name) || is_type_name(c, callee) || any(value -> has_meaning(c, callee, value), ONE_VALUE_FUNCTIONS)
    rule = is_operator ? Expr(:->, Expr(:tuple, names...), Expr(:call, callee, names...)) : callee
    type = length(arguments) == 1 && has_support(c, "broadcast_to_type") ? find_point_type(c, callee) : nothing
    type === nothing || return write_value!(c, Expr(:support, "broadcast_to_type", type, rule, arguments...))
    return write_value!(c, Expr(:support, "broadcast_values", rule, arguments...))
end

"""
The code of a call with a point and keywords, such as `isapprox.(items, others; atol = limit)`, with a closure that gives the keywords, or `nothing` for
another call. The keywords get their values one time and before the arguments, as in Julia.
"""
function write_out_point_keywords(c::Conversion, callee, arguments)
    is_keyword(argument) = get_head(argument) in (:parameters, :kw)
    keywords = [part for argument in arguments if is_keyword(argument) for part in (argument.head === :parameters ? argument.args : (argument,))]
    plain = filter(!is_keyword, arguments)
    isempty(keywords) && return nothing
    all(keyword -> keyword isa Symbol || get_head(keyword) === :kw, keywords) && (callee isa Union{Symbol, GlobalRef} || get_head(callee) === :.) || return nothing
    length(plain) in 1:2 && !any(argument -> get_head(argument) === :..., plain) && has_support(c, "broadcast_values") || return nothing
    rows = [(name = keyword isa Symbol ? keyword : keyword.args[1], value = keyword isa Symbol ? keyword : keyword.args[2], kept = gensym("keyword")) for keyword in keywords]
    names = [gensym("part") for _ in plain]
    rule = Expr(:->, Expr(:tuple, names...), Expr(:call, callee, Expr(:parameters, (Expr(:kw, row.name, row.kept) for row in rows)...), names...))
    return Expr(:let, Expr(:block, (Expr(:(=), row.kept, row.value) for row in rows)...), Expr(:block, Expr(:., rule, Expr(:tuple, plain...))))
end

"The functions of Julia whose results have one type for each value, with this type."
const ONE_TYPE_FUNCTIONS = (string => GlobalRef(Core, :String), repr => GlobalRef(Core, :String), length => GlobalRef(Core, :Int))

"""
The code of the type that each result of `callee.(items)` has, or `nothing` when `callee` does not say it. A type gives values of
this type. The list for no items needs the type, because no result shows it.
"""
function find_point_type(c::Conversion, callee)
    place = findfirst(row -> has_meaning(c, callee, first(row)), ONE_TYPE_FUNCTIONS)
    place === nothing || return last(ONE_TYPE_FUNCTIONS[place])
    return is_type_name(c, callee) && isconcretetype(compute_type(c, callee)) ? callee : nothing
end

"""
The values of `a, b = (compute() for _ in 1:2)`, each with its own computation, or the same code. The rule must not
use its variable, and the range must have as many numbers as the target has parts.
"""
function write_out_rule(target, value)
    is_simple_generator(value) && get_head(target) === :tuple && !any(part -> get_head(part) === :..., target.args) || return value
    rule, part = value.args
    name, range = part.args
    has_count = get_head(range) === :call && length(range.args) == 3 && range.args[1] === :(:) && all(limit -> limit isa Int, range.args[2:3])
    has_count && name isa Symbol && !mentions_name(rule, (name,)) && length(range.args[2]:range.args[3]) == length(target.args) || return value
    return Expr(:tuple, (rule for _ in target.args)...)
end

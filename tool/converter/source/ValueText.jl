# The text of a value. A form that Giulia does not have adds its reason, and its text is
# then a short example of the form, so that Giulia refuses it for the same cause.

"The name of a variable in Giulia."
function get_local_name!(c::Conversion, name::Symbol)
    return get!(c.locals, name) do
        plain = make_plain_name(name)
        is_taken(text) = text in RESERVED_NAMES || text in values(c.locals)
        is_taken(plain) || return plain
        first(string("$(plain)_$number") for number in Iterators.countfrom(2) if !is_taken("$(plain)_$number"))
    end
end

"Write the values of `items`, and give their texts."
write_values!(c::Conversion, items) = String[write_value!(c, item) for item in items if !(item isa LineNumberNode)]

function write_value!(c::Conversion, x)::String
    x isa Expr && return write_expression!(c, x)
    x isa LineNumberNode && return "nothing"
    x isa Symbol && return write_name!(c, x)
    x isa QuoteNode && return write_quoted!(c, x.value)
    x isa GlobalRef && return write_global!(c, find_global(c, x))
    x isa Union{Function, Type, Module} && return write_global!(c, something(find_global(c, x), Meaning(:module, (Main, :Main), x)))
    return write_literal!(c, x)
end

function write_literal!(c::Conversion, x)
    x === nothing && return "nothing"
    x isa Bool && return string(x)
    x isa Int64 && return x == typemin(Int64) ? "(-9223372036854775807 - 1)" : x < 0 ? "($x)" : string(x)
    x isa Union{Int8, Int16, Int32, UInt8, UInt16, UInt32} && return string(typeof(x), "(", x, ")")
    x isa UInt64 && x <= typemax(Int64) && return string("UInt64(", x, ")")
    x isa Float64 && return isnan(x) ? "NaN" : isinf(x) ? (x > 0 ? "Inf" : "(-Inf)") : write_float(x)
    x isa Float32 && return isfinite(x) ? string("Float32(", write_float(Float64(x)), ")") : isnan(x) ? "NaN32" : x > 0 ? "Inf32" : "(-Inf32)"
    x isa String && return write_text!(c, x)
    x isa Char && return write_character!(c, x)
    x isa Pair && return write_value!(c, Expr(:call, GlobalRef(Base, :(=>)), wrap_literal(x[1]), wrap_literal(x[2])))
    x isa NamedTuple && return add_form!(c, :named_tuple, "(a = 1, b = 2)", map(wrap_literal, values(x))...)
    x isa Tuple && return add_form!(c, :tuple, "(1, 2)", map(wrap_literal, x)...)
    add_reason!(c, :other_form, string("a literal of the type ", nameof(typeof(x))))
    return "0"
end

"A value that a macro put into the code, as code."
wrap_literal(x) = x isa Union{Symbol, Expr} ? QuoteNode(x) : x

write_float(x::Float64) = x < 0 || signbit(x) ? string("(", x, ")") : string(x)

const TEXT_SIGNS = Dict('\n' => "\\n", '\t' => "\\t", '\r' => "\\r", '\\' => "\\\\", '"' => "\\\"", '$' => "\\\$")

function write_text!(c::Conversion, text::String)
    isvalid(text) && !any(letter -> iscntrl(letter) && !haskey(TEXT_SIGNS, letter), text) || add_reason!(c, :other_form, "a text with a control character")
    return string('"', join(get(TEXT_SIGNS, letter, isvalid(letter) && !iscntrl(letter) ? letter : '?') for letter in text), '"')
end

function write_character!(c::Conversion, letter::Char)
    letter == '\'' && return "'\\''"
    letter == '"' && return "'\"'"
    haskey(TEXT_SIGNS, letter) && return letter == '$' ? "'\$'" : string("'", TEXT_SIGNS[letter], "'")
    isvalid(letter) && !iscntrl(letter) && return string("'", letter, "'")
    return string("Char(", UInt32(letter), ")")
end

function write_quoted!(c::Conversion, value)
    value isa Symbol || return value isa Union{Expr, QuoteNode, LineNumberNode} ? (add_reason!(c, :code_as_value); ":(a + b)") : write_literal!(c, value)
    text = string(value)
    occursin(r"^[A-Za-z_][A-Za-z0-9_]*!?$", text) && !(value in (:end, :begin, :if, :for, :function, :let, :struct, :while, :do, :try, :return, :module, :quote,
        :else, :elseif, :catch, :finally, :break, :continue, :const, :global, :local, :macro, :import, :using, :export, :baremodule, :true, :false)) && return string(":", text)
    return string("Symbol(", write_text!(c, text), ")")
end

function write_name!(c::Conversion, name::Symbol)
    haskey(c.locals, name) && return c.locals[name]
    name in c.type_variables && (add_reason!(c, :type_parameter); return "TypeParameter")
    return write_global!(c, find_global(c, name))
end

"The text of a global name in the place of a value."
function write_global!(c::Conversion, meaning::Meaning)
    kind, thing = meaning.kind, meaning.thing
    if kind === :type || kind === :type_value
        return write_type_as_value!(c, meaning.value)
    end
    kind === :module && (add_reason!(c, :module_as_value); return make_plain_name(thing[2]))
    kind === :unknown && (add_reason!(c, :other_form, string("the unknown name ", thing[2])); return make_plain_name(thing[2]))
    is_own = is_own_thing(c.names, thing)
    if kind === :function
        add_reason!(c, :function_as_value)
        is_own || is_library_function(c.names, meaning) ? add_need!(c, thing) : haskey(GIULIA_FUNCTIONS, meaning.value) || haskey(GIULIA_OPERATORS, meaning.value) || add_library_reason!(c, thing)
        return get_name(c.names, thing)
    end
    is_own || return write_library_value!(c, meaning)
    kind === :global && add_reason!(c, :global_state)
    add_need!(c, thing)
    return get_name(c.names, thing)
end

"Giulia takes each type as a value, but no union."
function write_type_as_value!(c::Conversion, value)
    value isa Union && add_reason!(c, :type_as_value)
    return write_type_value!(c, value)
end

function write_library_value!(c::Conversion, meaning::Meaning)
    meaning.value isa Union{Bool, Int64, Float64, Float32, Nothing} && return write_literal!(c, meaning.value)
    add_reason!(c, :library_value, get_label(meaning.thing))
    return make_plain_name(meaning.thing[2])
end

add_library_reason!(c::Conversion, thing::Thing) =
    (kind = get(FUNCTION_REASONS, thing[2], :library_function); add_reason!(c, kind, get_label(thing)))

"Whether `x` has the same value and no effect when it runs two times."
is_simple(x) = x isa Union{Symbol, QuoteNode, Number, String, Char, Nothing, GlobalRef} || get_head(x) === :. && length(x.args) == 2 && is_simple(x.args[1])

function add_form!(c::Conversion, kind::Symbol, text::String, parts...; detail = "")
    add_reason!(c, kind, detail)
    foreach(part -> write_value!(c, part), parts)
    return text
end

function write_expression!(c::Conversion, x::Expr)::String
    head, items = x.head, x.args
    head === :call && return write_call!(c, x)
    head === :. && return write_dot!(c, x)
    head === :ref && return write_index!(c, x)
    if head === :&& || head === :||
        is_jump(items[2]) && add_reason!(c, :jump_in_value)
        return string("(", write_value!(c, items[1]), " ", head, " ", is_jump(items[2]) ? "true" : write_value!(c, items[2]), ")")
    end
    head === :comparison && return write_comparison!(c, items)
    head === :vect && return isempty(items) ? "Any[]" : string("[", join(write_values!(c, items), ", "), "]")
    head === :string && return add_form!(c, :interpolation, "\"\$(value)\"", items...)
    head === :tuple && return write_tuple!(c, items)
    head === :parameters && return add_form!(c, :named_tuple, "(; a = 1)")
    head === :(::) && return length(items) == 2 ? (add_reason!(c, :type_assertion); string("(", write_value!(c, items[1]), "::", write_type!(c, items[2]), ")")) : add_form!(c, :other_form, "0", detail = "`::Type` as a value")
    head === :curly && return get_head(x.args[1]) === nothing && x.args[1] === :Union ? (add_reason!(c, :type_as_value); write_type!(c, x)) : write_type!(c, x)
    head in (:->, :function, :do) && return write_closure!(c, x)
    head in (:comprehension, :generator, :typed_comprehension, :flatten, :filter) && return write_comprehension!(c, x)
    if head === :block
        parts = filter(part -> !(part isa LineNumberNode), items)
        length(parts) == 1 && return write_value!(c, parts[1])
        isempty(parts) && return "nothing"
    end
    if head in (:block, :let, :try, :for, :while)
        add_reason!(c, :block_in_value)
        write_hidden!(c, x)
        return "(begin 0 end)"
    end
    if head === :if || head === :elseif
        add_reason!(c, :condition_in_value)
        write_condition_parts!(c, x)
        return "(true ? 1 : 2)"
    end
    head in (:return, :break, :continue) && return add_form!(c, :jump_in_value, "(return 1)", items...)
    if head === :(=) || haskey(COMPOUND_OPERATORS, head)
        add_reason!(c, :assignment_in_value)
        write_hidden!(c, x)
        return "(value = 1)"
    end
    head === :kw && return write_value!(c, items[2])
    head === :... && return add_form!(c, :splat, "f(items...)", items[1])
    head in (:quote, :inert, :copyast, :$) && return add_form!(c, :code_as_value, ":(a + b)")
    head in (:vcat, :hcat, :row, :nrow, :typed_vcat, :typed_hcat, :ncat, :typed_ncat) && return add_form!(c, :many_indices, "[1 2]", items...)
    head === :<: && return add_form!(c, :reflection, "(A <: B)", detail = "<:")
    head === :isdefined && return add_form!(c, :other_form, "@isdefined(a)", detail = "@isdefined")
    head === :new && return string("new(", join(write_values!(c, items[2:end]), ", "), ")")
    head === :global && return add_form!(c, :global_state, "0")
    startswith(string(head), ".") && return add_form!(c, :broadcast, "f.(items)", items...)
    if head === :macrocall
        add_reason!(c, :own_macro, get_macro_name(items[1]))
        foreach(item -> write_hidden!(c, item), items[3:end])
        return "@macro_call()"
    end
    return add_form!(c, :other_form, "0", detail = head)
end

"Collect the reasons of a statement in the place of a value, and keep its lines out of the text."
function write_hidden!(c::Conversion, x)
    lines, depth = c.lines, c.depth
    c.lines = String[]
    write_statement!(c, x, nothing)
    c.lines, c.depth = lines, depth
    return nothing
end

function write_condition_parts!(c::Conversion, x)
    write_value!(c, x.args[1])
    foreach(branch -> write_hidden!(c, branch), x.args[2:end])
end

is_jump(x) = get_head(x) in (:return, :break, :continue) || get_head(x) === :block && any(is_jump, x.args) ||
    get_head(x) === :symbolicgoto

function write_dot!(c::Conversion, x::Expr)
    items = x.args
    length(items) == 2 && get_head(items[2]) === :tuple && return add_form!(c, :broadcast, "f.(items)", items[2].args...)
    length(items) == 1 && return add_form!(c, :broadcast, "f.(items)")
    meaning = find_global(c, x)
    meaning === nothing || return write_global!(c, meaning)
    field = items[2]
    items[1] in c.open_names && add_reason!(c, :open_field)
    field isa QuoteNode && field.value isa Symbol && return string(write_value!(c, items[1]), ".", make_plain_name(field.value))
    return add_form!(c, :field_by_name, "getfield(value, name)", items[1])
end

function write_index!(c::Conversion, x::Expr)
    target, indices = x.args[1], x.args[2:end]
    meaning = find_global(c, target)
    if meaning !== nothing && meaning.kind in (:type, :type_value) || get_head(target) === :curly
        text = write_type!(c, target)
        isempty(indices) || add_reason!(c, :typed_list)
        return string(text, "[", join(write_values!(c, indices), ", "), "]")
    end
    base = write_value!(c, target)
    target in c.open_names && !isempty(indices) && add_reason!(c, :open_operation, "[]")
    isempty(indices) && return add_form!(c, :empty_index, string(base, "[]"))
    if length(indices) > 1
        return add_form!(c, :many_indices, string(base, "[1, 1]"), filter(index -> !mentions_name(index, (:end, :begin)), indices)...)
    end
    index = indices[1]
    if mentions_name(index, (:end, :begin)) && !(get_head(index) === :call && any(part -> get_head(part) === :ref, index.args))
        add_reason!(c, :end_in_index)
        get_head(index) === :call && index.args[1] === :(:) && add_reason!(c, :range)
        return string(base, "[end]")
    end
    index === :(:) && return add_form!(c, :range, string(base, "[:]"))
    return string(base, "[", write_value!(c, index), "]")
end

function write_comparison!(c::Conversion, items)
    all(is_simple, items[3:2:end-2]) || add_reason!(c, :chained_comparison)
    pairs = [write_value!(c, Expr(:call, items[index+1], items[index], items[index+2])) for index in 1:2:length(items)-2]
    return string("(", join(pairs, " && "), ")")
end

function write_tuple!(c::Conversion, items)
    is_named = any(item -> get_head(item) in (:(=), :parameters, :kw), items)
    is_named || return add_form!(c, :tuple, "(1, 2)", items...)
    add_reason!(c, :named_tuple)
    for item in items, part in (get_head(item) === :parameters ? item.args : (item,))
        get_head(part) === :... && add_reason!(c, :splat)
        write_value!(c, get_head(part) in (:(=), :kw) ? part.args[2] : get_head(part) === :... ? part.args[1] : part)
    end
    return "(a = 1, b = 2)"
end

function write_closure!(c::Conversion, x::Expr)
    add_reason!(c, :closure)
    if x.head === :do
        call = write_value!(c, x.args[1])
        write_closure!(c, x.args[2])
        return call
    end
    head, body = x.args[1], x.args[end]
    if length(x.args) == 2
        write_signature_parts!(c, x.head === :-> && !(get_head(head) in (:tuple, :where, :block)) ? Expr(:tuple, head) : head)
        write_hidden!(c, body)
    end
    return "(value -> value)"
end

function write_comprehension!(c::Conversion, x::Expr)
    add_reason!(c, :comprehension)
    visit(part) = get_head(part) in (:comprehension, :generator, :flatten, :filter) ? foreach(visit, part.args) :
        get_head(part) === :typed_comprehension ? (write_type!(c, part.args[1]); foreach(visit, part.args[2:end])) :
        get_head(part) === :(=) ? (get_head(part.args[1]) === :tuple && add_reason!(c, :destructuring); write_iterated!(c, part.args[2])) :
        (write_value!(c, part); nothing)
    visit(x)
    return "[value for value in values]"
end

"The text of the values of a loop: a range or a list."
function write_iterated!(c::Conversion, x)
    if get_head(x) === :call && x.args[1] === :(:)
        length(x.args) == 3 && return string(write_value!(c, x.args[2]), ":", write_value!(c, x.args[3]))
        return add_form!(c, :range_with_step, "1:2:3", x.args[2:end]...)
    end
    return write_value!(c, x)
end

function write_call!(c::Conversion, x::Expr)::String
    callee = x.args[1]
    arguments = Any[argument for argument in x.args[2:end] if !(argument isa LineNumberNode)]
    callee isa UnexpandedMacro && return add_form!(c, :unexpanded_macro, "@macro_call()", detail = callee.name)
    if callee isa LibraryMacro
        if length(arguments) == 1 && get_head(arguments[1]) === :call
            # Each call of Giulia runs the newest code, so `invokelatest` is only a call.
            callee.name === Symbol("@invokelatest") && return write_value!(c, arguments[1])
            callee.name === Symbol("@invoke") && return write_invoke!(c, arguments[1].args[1], split_typed_arguments(arguments[1].args[2:end])...)
        end
        kind = get(MACRO_REASONS, callee.name, :library_macro)
        add_reason!(c, kind, callee.name)
        kind in (:regular_expression, :c_call) || callee.name in (Symbol("@b_str"), Symbol("@v_str"), Symbol("@big_str")) || foreach(argument -> write_hidden!(c, argument), arguments)
        return "@macro_call()"
    end
    callee === :(:) && return add_form!(c, :range, "(1:2)", arguments...)
    callee isa Symbol && startswith(string(callee), ".") && callee !== :.. && callee !== :(...) && Base.isoperator(callee) && return add_form!(c, :broadcast, "(a .+ b)", arguments...)
    callee === :ccall && return add_form!(c, :c_call, "@ccall f()::Cint", detail = "ccall")
    callee === :new && !haskey(c.locals, :new) && return string("new(", write_arguments!(c, arguments), ")")
    get_head(callee) === :curly && callee.args[1] === :new && return add_form!(c, :type_parameter, "new()", arguments...)
    if get_head(callee) === :curly
        type = write_type!(c, callee)
        startswith(type, "Vector{") && isempty(arguments) && return string(chop(type, head = 7, tail = 1), "[]")
        startswith(type, "Vector{") && add_reason!(c, :library_function, "Vector{T}")
        return string(type, "(", write_arguments!(c, arguments), ")")
    end
    meaning = find_global(c, callee)
    if meaning === nothing
        callee isa Symbol && callee in c.type_variables ? add_reason!(c, :type_parameter) : add_reason!(c, :call_of_value)
        callee isa Symbol || write_value!(c, callee)
        return string(callee isa Symbol && haskey(c.locals, callee) ? c.locals[callee] : "value", "(", write_arguments!(c, arguments), ")")
    end
    kind, thing = meaning.kind, meaning.thing
    is_options(argument) = get_head(argument) === :parameters
    if meaning.value === Base.invokelatest
        values = filter(!is_options, arguments)
        return write_value!(c, Expr(:call, values[1], filter(is_options, arguments)..., values[2:end]...))
    elseif meaning.value === invoke && length(arguments) >= 2 && !is_options(arguments[1]) && get_head(arguments[2]) === :curly
        return write_invoke!(c, arguments[1], arguments[2].args[2:end], arguments[3:end])
    end
    meaning.value === Symbol && length(arguments) != 1 && return add_form!(c, :library_function, "Symbol(1, 2)", arguments...; detail = "Symbol with several values")
    if meaning.value === String && !(length(arguments) == 1 && get_head(arguments[1]) === :call && arguments[1].args[1] === :copy)
        return add_form!(c, :library_function, "String(value)", arguments...; detail = "String")
    end
    if kind === :type || kind === :type_value
        text = write_type_value!(c, meaning.value)
        kind === :type && is_own_thing(c.names, thing) && add_need!(c, thing, count_values(arguments))
        return string(text, "(", write_arguments!(c, arguments), ")")
    end
    if kind !== :function
        kind === :unknown ? add_reason!(c, :other_form, string("the unknown name ", thing[2])) : add_reason!(c, :call_of_value)
        return string(make_plain_name(thing[2]), "(", write_arguments!(c, arguments), ")")
    end
    if is_own_thing(c.names, thing)
        add_need!(c, thing, count_values(arguments))
        return string(get_name(c.names, thing), "(", write_arguments!(c, arguments), ")")
    end
    return write_library_call!(c, meaning, arguments)
end

"The types and the values of the arguments of `@invoke f(a::Int, b)`. An argument without a type gives `typeof(b)`."
function split_typed_arguments(arguments)
    is_typed(argument) = get_head(argument) === :(::) && length(argument.args) == 2
    types = Any[is_typed(argument) ? argument.args[2] : Expr(:call, GlobalRef(Core, :typeof), argument) for argument in arguments if !(get_head(argument) in (:parameters, :kw))]
    return types, Any[is_typed(argument) ? argument.args[1] : argument for argument in arguments]
end

function write_invoke!(c::Conversion, callee, types, arguments)
    add_reason!(c, :invoke)
    meaning = find_global(c, callee)
    name = meaning === nothing || meaning.kind !== :function || !is_own_thing(c.names, meaning.thing) ? write_value!(c, callee) :
        (add_need!(c, meaning.thing, length(types)); get_name(c.names, meaning.thing))
    texts = [get_head(type) === :call ? write_value!(c, type) : write_type!(c, type) for type in types]
    return string("invoke(", name, ", Tuple{", join(texts, ", "), "}, ", write_arguments!(c, arguments), ")")
end

"The functions of the language that take a value with an open type."
const OPEN_FUNCTIONS = (===, !==, typeof, throw, objectid)

"The count of the values that select a method, or -1 when a call gives a list with `...`."
count_values(arguments) = any(argument -> get_head(argument) === :..., arguments) ? -1 : count(argument -> !(get_head(argument) in (:parameters, :kw)), arguments)

function write_library_call!(c::Conversion, meaning::Meaning, arguments)
    value, thing = meaning.value, meaning.thing
    has_splat = any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments)
    (haskey(GIULIA_OPERATORS, value) || haskey(GIULIA_FUNCTIONS, value)) && !(value in OPEN_FUNCTIONS) &&
        any(argument -> argument in c.open_names, value === push! ? arguments[1:1] : arguments) && add_reason!(c, :open_operation, thing[2])
    if value === isnothing && length(arguments) == 1 && !has_splat
        return string("(", write_value!(c, arguments[1]), " === nothing)")
    elseif value === (isa) && length(arguments) == 2
        return string("(", write_value!(c, arguments[1]), " isa ", write_type!(c, arguments[2]), ")")
    elseif value === (!) && length(arguments) == 1
        return string("!", write_operand!(c, arguments[1]))
    elseif value === (-) && length(arguments) == 1
        return string("(-", write_operand!(c, arguments[1]), ")")
    elseif haskey(GIULIA_OPERATORS, value) && length(arguments) >= 2 && !has_splat
        length(arguments) == 2 || value in (+, *) || add_reason!(c, :library_function, thing[2])
        return foldl((left, right) -> string("(", left, " ", GIULIA_OPERATORS[value], " ", right, ")"), write_values!(c, arguments))
    elseif value in (round, reinterpret) && length(arguments) == 2 && !has_splat && is_type_name(c, arguments[1])
        return string(thing[2], "(", write_type!(c, arguments[1]), ", ", write_value!(c, arguments[2]), ")")
    elseif value === error && length(arguments) != 1
        return add_form!(c, :library_function, "error(1, 2)", arguments...; detail = "error with several values")
    elseif haskey(GIULIA_FUNCTIONS, value)
        return string(GIULIA_FUNCTIONS[value], "(", write_arguments!(c, arguments), ")")
    end
    is_library_function(c.names, meaning) ? add_library_need!(c, meaning, arguments) : add_library_reason!(c, thing)
    return string(make_plain_name(thing[2]), "(", write_arguments!(c, arguments), ")")
end

"""
Write down what a call of a function in the library of Giulia needs. A count of values or a
keyword that no method there takes is a reason, except when the program has a method for it.
"""
function add_library_need!(c::Conversion, meaning::Meaning, arguments)
    thing = meaning.thing
    found = c.names.library.functions[string(thing[2])]
    count = count_values(arguments)
    add_need!(c, thing, count)
    count == -1 || count in found.counts || has_own_method(c.names, meaning.value, fill(Any, count)) || add_reason!(c, :library_method, string(thing[2], " with ", count, count == 1 ? " value" : " values"))
    keywords = [keyword for argument in arguments for keyword in (get_head(argument) === :parameters ? argument.args : (argument,)) if get_head(keyword) === :kw || get_head(argument) === :parameters]
    all(keyword -> get_keyword_name(keyword) in found.keywords, keywords) || has_own_method(c.names, meaning.value, (Vararg{Any},)) || add_reason!(c, :library_method, string(thing[2], " with keywords"))
    return nothing
end

"The name of a keyword in a call, or `nothing` for a list of keywords with `...`."
function get_keyword_name(x)
    get_head(x) === :... && return nothing
    name = get_head(x) === :kw ? x.args[1] : get_head(x) === :. ? x.args[2].value : x
    return string(name)
end

is_type_name(c::Conversion, x) = (meaning = find_global(c, x); meaning !== nothing && meaning.kind in (:type, :type_value))

"A value behind a prefix operator. The text of an operator has its own parentheses."
write_operand!(c::Conversion, x) = write_value!(c, x)

function write_arguments!(c::Conversion, arguments)
    positional = String[]; named = String[]
    for argument in arguments
        if get_head(argument) === :parameters
            for keyword in argument.args; push!(named, write_keyword!(c, keyword)); end
        elseif get_head(argument) === :kw
            push!(named, write_keyword!(c, argument))
        elseif get_head(argument) === :...
            add_reason!(c, :splat)
            push!(positional, string(write_value!(c, argument.args[1]), "..."))
        else
            push!(positional, write_value!(c, argument))
        end
    end
    return isempty(named) ? join(positional, ", ") : string(join(positional, ", "), "; ", join(named, ", "))
end

function write_keyword!(c::Conversion, x)
    get_head(x) === :kw && return string(make_plain_name(x.args[1] isa Symbol ? x.args[1] : :name), " = ", write_value!(c, x.args[2]))
    get_head(x) === :... && (add_reason!(c, :splat); return string(write_value!(c, x.args[1]), "..."))
    name = get_head(x) === :. ? x.args[2].value : x
    name isa Symbol || (add_reason!(c, :named_tuple); return "a = 1")
    return string(make_plain_name(name), " = ", write_value!(c, x))
end

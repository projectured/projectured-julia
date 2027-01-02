# The text of a value. A form that Leia does not have adds its reason, and its text is
# then a short example of the form, so that Leia refuses it for the same cause.
#
# An `if`, a block and an assignment can stand in the place of a value. Some values need lines of their own, such as a list from
# a rule. These lines stand in front of the statement with the value, and a variable takes the value there.

"""
The form of a definition for which Leia refuses a form of Julia that it takes in another definition. In this form, an `if`, a block and an assignment are lines in
front of the statement with their value, `sum(items; init = 0)` is a loop, `==(value)` is a closure, `[first, last]` is a call of a support function, and
`"a" * name` is a call of `string`.
"""
const OLDER_FORMS = :older_forms

"The form of a definition in which a loop fills each list from a rule."
const LOOP_LISTS = :loop_lists

"Call `write`, and give its result and the lines that it wrote."
function capture_lines!(write, c::Conversion)
    before = c.lines
    c.lines = String[]
    result = write()
    lines = c.lines
    c.lines = before
    return result, lines
end

"Lines that stand one step deeper. A line with a closure has more than one line of text."
indent_lines(lines) = [string("    ", replace(line, "\n" => "\n    ")) for line in lines]

"The text of a value beside a sign. A sign as a value gets brackets, as in `(==) => :equal`."
add_operator_brackets(text) = Base.isoperator(text) ? string("(", text, ")") : text

"Give the value `text` a variable, and give the name of it."
function keep_value!(c::Conversion, text::String)
    temporary = make_temporary!(c)
    write_line!(c, string(temporary, " = ", text))
    return temporary
end

"Whether the text of the value `x` gives the same value after the code `later` ran."
function is_fixed(c::Conversion, x, text::String, later)
    occursin(r"^temporary_\d+$", text) && return true
    x isa Symbol && haskey(c.locals, x) && return !(x in c.shared_names) && !any(part -> x in find_scope_names(part; is_deep = true).assigned, later)
    return !(x isa Expr) || find_global(c, x) !== nothing
end

"""
Write `items`, which Julia computes from left to right, and give their texts. `write` gives
the text of one item. When an item needs lines, each value before it gets a variable in front
of them, so the order stays.
"""
function write_in_order!(write, c::Conversion, items)
    texts = String[]
    for (index, item) in enumerate(items)
        before = c.lines
        c.lines = String[]
        text = write(item)
        lines = c.lines
        c.lines = before
        if !isempty(lines)
            for place in 1:index-1
                is_fixed(c, items[place], texts[place], items[index:end]) || (texts[place] = keep_value!(c, texts[place]))
            end
            append!(c.lines, lines)
        end
        push!(texts, text)
    end
    return texts
end

"Write the values of `items`, and give their texts."
write_values!(c::Conversion, items) = write_in_order!(item -> write_value!(c, item), c, filter(item -> !(item isa LineNumberNode), items))

function write_value!(c::Conversion, x)::String
    x isa Expr && return write_expression!(c, x)
    x isa LineNumberNode && return "nothing"
    x isa Symbol && return write_name!(c, x)
    x isa QuoteNode && return write_quoted!(c, x.value)
    x isa GlobalRef && return @something(write_type_name!(c, x), write_global!(c, find_global(c, x)))
    x isa TableValue && return write_table_value!(c, x)
    x isa Union{Function, Type, Module} && return write_global!(c, something(find_global(c, x), Meaning(:module, (Main, :Main), x)))
    return write_literal!(c, x)
end

function write_literal!(c::Conversion, x)
    x === nothing && return "nothing"
    x isa Bool && return string(x)
    x isa Int64 && return x == typemin(Int64) ? "(-9223372036854775807 - 1)" : x < 0 ? "($x)" : string(x)
    x isa Union{Int8, Int16, Int32, UInt8, UInt16, UInt32} && return string(typeof(x), "(", x, ")")
    # Leia writes a number as an `Int`, so a larger one is the bits of a negative number.
    x isa UInt64 && return x <= typemax(Int64) ? string("UInt64(", x, ")") : string("reinterpret(UInt64, ", write_literal!(c, reinterpret(Int64, x)), ")")
    x isa Float64 && return isnan(x) ? "NaN" : isinf(x) ? (x > 0 ? "Inf" : "(-Inf)") : write_float(x)
    x isa Float32 && return isfinite(x) ? string("Float32(", write_float(Float64(x)), ")") : isnan(x) ? "NaN32" : x > 0 ? "Inf32" : "(-Inf32)"
    x isa String && return write_text!(c, x)
    x isa Char && return write_character!(c, x)
    x isa Pair && return write_value!(c, Expr(:call, GlobalRef(Base, :(=>)), wrap_literal(x[1]), wrap_literal(x[2])))
    x isa VersionNumber && isempty(x.prerelease) && isempty(x.build) && return write_value!(c, Expr(:call, GlobalRef(Base, :VersionNumber), Int(x.major), Int(x.minor), Int(x.patch)))
    x isa NamedTuple && return write_value!(c, Expr(:tuple, Expr(:parameters, (Expr(:kw, name, wrap_literal(value)) for (name, value) in pairs(x))...)))
    x isa Tuple && return write_value!(c, Expr(:tuple, map(wrap_literal, x)...))
    x isa VersionNumber && find_library_type(c.names, VersionNumber) !== nothing && return write_version!(c, x)
    x isa Vector && return write_value!(c, Expr(:ref, eltype(x), map(wrap_literal, x)...))
    is_own = is_own_thing(c.names, (parentmodule(typeof(x)), nameof(typeof(x))))
    is_own && isprimitivetype(typeof(x)) && !(x isa Enum) && !is_foreign_enumeration(typeof(x)) && return write_primitive_value!(c, x)
    fields = is_own && !ismutable(x) ? find_constructor_values(x) : nothing
    fields === nothing || return write_value!(c, Expr(:call, typeof(x), map(wrap_literal, fields)...))
    add_reason!(c, :other_form, string("a literal of the type ", nameof(typeof(x))))
    return "0"
end

"The version `x`, without its last two parts when they are empty: `VersionNumber(1, 7, 0)`."
function write_version!(c::Conversion, x::VersionNumber)
    others = isempty(x.prerelease) && isempty(x.build) ? () : (x.prerelease, x.build)
    return write_value!(c, Expr(:call, VersionNumber, Int(x.major), Int(x.minor), Int(x.patch), map(wrap_literal, others)...))
end

"A value of a primitive type of the program is its bits: `reinterpret(Kind, UInt16(5))`."
function write_primitive_value!(c::Conversion, x)
    place = findfirst(==(8 * sizeof(x)), PRIMITIVE_SIZES)
    if place === nothing
        add_reason!(c, :other_form, string("a literal of the type ", nameof(typeof(x))))
        return "0"
    end
    return write_value!(c, Expr(:call, GlobalRef(Base, :reinterpret), typeof(x), reinterpret((UInt8, UInt16, UInt32, UInt64)[place], x)))
end

"The values of the fields of the struct `x` when the constructor makes `x` again from them, or `nothing`."
function find_constructor_values(x)
    is_ready = isstructtype(typeof(x)) && all(place -> isdefined(x, place), 1:nfields(x))
    fields = is_ready ? Any[getfield(x, place) for place in 1:nfields(x)] : Any[]
    is_same = is_ready && try
        Base.invokelatest(typeof(x), fields...) === x
    catch
        false
    end
    return is_same ? fields : nothing
end

"A value that a macro put into the code, as code."
wrap_literal(x) = x isa Union{Symbol, Expr} ? QuoteNode(x) : x

write_float(x::Float64) = x < 0 || signbit(x) ? string("(", x, ")") : string(x)

const TEXT_SIGNS = Dict('\n' => "\\n", '\t' => "\\t", '\r' => "\\r", '\\' => "\\\\", '"' => "\\\"", '$' => "\\\$")

"The text of a string. Leia has no sign for the character with the number 0, so a string with it is a call."
function write_text!(c::Conversion, text::String)
    parts = split(text, '\0')
    length(parts) == 1 && return string('"', write_letters!(c, text), '"')
    texts = [isempty(part) ? "" : string('"', write_letters!(c, part), '"') for part in parts]
    pieces = [piece for (place, part) in enumerate(texts) for piece in (place == 1 ? (part,) : ("Char(0)", part)) if !isempty(piece)]
    return string("string(", join(pieces, ", "), ")")
end

"The letters of a string between its quotes. A control character has the sign with its number."
function write_letters!(c::Conversion, text::AbstractString)
    '\0' in text && add_reason!(c, :other_form, "a text that Leia can not write")
    return join(get(() -> has_sign(letter) ? letter : write_numbered_letter(letter), TEXT_SIGNS, letter) for letter in text)
end

"The sign of a control character with its number, such as `\\x1b`, or a sign for each byte when the bytes are no character."
write_numbered_letter(letter::Char) = !isvalid(letter) ? join(string("\\x", string(byte; base = 16, pad = 2)) for byte in codeunits(string(letter))) : letter < '\x80' ? string("\\x", string(UInt32(letter); base = 16, pad = 2)) : string("\\u", string(UInt32(letter); base = 16, pad = 4))

"Whether a text can show the character `letter`."
has_sign(letter::Char) = haskey(TEXT_SIGNS, letter) || isvalid(letter) && !iscntrl(letter)

function write_character!(c::Conversion, letter::Char)
    letter == '\'' && return "'\\''"
    letter == '"' && return "'\"'"
    # A character can hold one byte that is no character, such as `'\x80'`. Leia has no sign for more such bytes.
    isvalid(letter) || ncodeunits(letter) == 1 || add_reason!(c, :other_form, "a character that Leia can not write")
    isvalid(letter) || return string("'", write_numbered_letter(letter), "'")
    # Leia takes no letter between the signs that nobody can see, such as a mark for the direction of a text.
    has_sign(letter) && (isprint(letter) || haskey(TEXT_SIGNS, letter)) || return string("Char(", UInt32(letter), ")")
    return letter == '$' ? "'\$'" : string("'", get(TEXT_SIGNS, letter, letter), "'")
end

"The comparisons that can stand in a chain such as `a < b < c`."
const CHAIN_SIGNS = (:<, :<=, :>, :>=, :(==), :(!=), :(===), :(!==))

"The signs that Leia has as a symbol between brackets, such as `:(==)`."
const QUOTED_SIGNS = Set([:(==), :(!=), :(===), :(!==), :<, :<=, :>, :>=, :+, :-, :*, :/, :^, :%, :÷, :&, :|, :!, :<<, :(=>), :<:, :&&, :||])

function write_quoted!(c::Conversion, value)
    # A place in the source, which a macro of the program gives to a check.
    value isa LineNumberNode && has_support(c, "LineNumberNode") &&
        return write_value!(c, Expr(:support, "LineNumberNode", value.line, QuoteNode(Symbol(get_source_path(c.names.rules, string(value.file))))))
    value isa Symbol || return value isa Union{Expr, QuoteNode, LineNumberNode} ? (add_reason!(c, :code_as_value); ":(a + b)") : write_literal!(c, value)
    text = string(value)
    occursin(r"^[A-Za-z_][A-Za-z0-9_]*!?$", text) && !(text in ("true", "false")) && return string(":", text)
    return value in QUOTED_SIGNS ? string(":(", text, ")") : string("Symbol(", write_text!(c, text), ")")
end

function write_name!(c::Conversion, name::Symbol)
    haskey(c.locals, name) && return c.locals[name]
    haskey(c.typed_arguments, name) && return c.typed_arguments[name]
    haskey(c.type_variables, name) && return make_plain_name(name)
    return @something(write_type_name!(c, name), write_global!(c, find_global(c, name)))
end

"""
Whether `x` is a global name without a value, and the program can say so. In Julia, a read of such a name throws an `UndefVarError`. An example is
the default value in `Box(size = T(1))` for a `struct Box{T}`, because the constructor without the type in braces has no value for `T`.
"""
function is_unknown_name(c::Conversion, x)
    is_name = x isa GlobalRef || x isa Symbol && !haskey(c.locals, x) && !haskey(c.type_variables, x)
    return is_name && has_support(c, "read_unknown_name") && find_global(c, x).kind === :unknown
end

"The text of a global name in the place of a value."
function write_global!(c::Conversion, meaning::Meaning)
    kind, thing = meaning.kind, meaning.thing
    if kind === :type || kind === :type_value
        return write_type_value!(c, meaning.value)
    end
    kind === :module && return write_module!(c, meaning.value)
    kind === :unknown && has_support(c, "read_unknown_name") && return write_value!(c, Expr(:support, "read_unknown_name", QuoteNode(thing[2])))
    kind === :unknown && (add_reason!(c, :other_form, string("the unknown name ", thing[2])); return make_plain_name(thing[2]))
    is_own = is_own_thing(c.names, thing)
    if kind === :function
        call = something(find_inner_function(c, meaning.value), Some(write_function_closure!(c, meaning.value)))
        call === nothing || return call
        if is_own || is_library_function(c.names, meaning)
            add_need!(c, thing)
            return get_name(c.names, thing)
        end
        meaning.value in VALUE_FUNCTIONS && return string(nameof(meaning.value))
        takes_own_methods(c.names, meaning.value, thing[2]) && !(meaning.value in (getindex, setindex!)) && return string(thing[2])
        meaning.value in LANGUAGE_FUNCTIONS ? add_reason!(c, :function_as_value) : add_library_reason!(c, thing)
        return get_name(c.names, thing)
    end
    is_own || return write_library_value!(c, meaning)
    kind === :global && add_reason!(c, :global_state)
    # A constant of `start_constants` is a function in Leia.
    if is_constant_function(c.names, thing)
        add_need!(c, thing, 0)
        return string(get_name(c.names, thing), "()")
    end
    add_need!(c, thing)
    is_changing_value(meaning.value) && kind === :constant && return write_changing_constant!(c, meaning)
    return get_name(c.names, thing)
end

"""
The text of a command between two backticks. Each of `words` is a tuple with the texts and the values that Julia joins to one word. A text
with a letter that has a meaning in a command stands behind a dollar sign, as each value does.
"""
function write_command!(c::Conversion, words)
    write_part(part) = part isa String && occursin(r"^[\w./:=@%+,-]+$"a, part) ? part : write_command_value!(c, part)
    return string("`", join((join(map(write_part, word.args)) for word in words), " "), "`")
end

"The text of a value in a command. A value whose text has a backtick gets a variable before the statement, because the backtick ends the command."
function write_command_value!(c::Conversion, x)
    text = write_value!(c, x)
    occursin('`', text) || return string("\$(", text, ")")
    name = make_temporary!(c)
    write_line!(c, string(name, " = ", text))
    return string("\$(", name, ")")
end

"The functions of the language that a program gives to a function such as `map`, which calls them with one value."
const ONE_VALUE_FUNCTIONS = Set{Any}([string, repr, typeof, nameof, objectid, supertype, fieldnames, isnothing, wait, fetch])

"The functions of the language that a program gives to a function such as `map`, which calls them with two values."
const TWO_VALUE_FUNCTIONS = Set{Any}([getproperty])

"The functions of the language that are values in Leia, although a program can not add a method to them."
const VALUE_FUNCTIONS = Set{Any}([===, !==, isa, <:])

"The functions of the language that a program gives as a value, and that its caller calls without a value."
const CLOCK_FUNCTIONS = Set{Any}([time, time_ns])

"The closure that calls a function of the language, which is no value in Leia, or `nothing` for another function."
function write_function_closure!(c::Conversion, value)
    if value === getindex
        object, index = gensym("object"), gensym("index")
        return write_value!(c, Expr(:->, Expr(:tuple, object, index), Expr(:ref, object, index)))
    end
    value in CLOCK_FUNCTIONS && return write_value!(c, Expr(:->, Expr(:tuple), Expr(:call, GlobalRef(Base, nameof(value)))))
    if value in TWO_VALUE_FUNCTIONS
        one, other = gensym("one"), gensym("other")
        return write_value!(c, Expr(:->, Expr(:tuple, one, other), Expr(:call, GlobalRef(Base, nameof(value)), one, other)))
    end
    is_value = value === isnothing && has_library_method(c.names.library, "isnothing", [["Any"]]) || value === repr && haskey(c.names.library.operation_keywords, "repr")
    value in ONE_VALUE_FUNCTIONS && !is_value || return nothing
    name = gensym("value")
    return write_value!(c, Expr(:->, name, Expr(:call, GlobalRef(Base, nameof(value)), name)))
end

"The values of Julia that are constants of the library of Leia: the environment, the standard streams, the two orders of a sort, and the address of this computer."
const LIBRARY_VALUES = Set{Thing}([[(Base, name) for name in (:ENV, :stdin, :stdout, :stderr, :devnull)]; (Base.Order, :Forward); (Base.Order, :Reverse); (Sockets, :localhost)])

"The variables of Julia about its process and its computer, with the function that gives a program of Leia the value in its run."
const PROCESS_VARIABLES = Dict{Thing, String}((Sys, :CPU_THREADS) => "count_processors", (Sys, :BINDIR) => "find_program_directory")

"""
The text of a value of the library of Julia. A constant with a plain value, such as `Sys.WORD_SIZE`, is written as it is. A variable has the value of the computer that
converts, such as the folder of its Julia, so a program that runs on another computer needs a function in its place.
"""
function write_library_value!(c::Conversion, meaning::Meaning)
    has_module_tables(c.names) && haskey(MODULE_LISTS, meaning.value) && return write_value!(c, Expr(:call, GlobalRef(OpenTypeModule, MODULE_LISTS[meaning.value])))
    question = get(PROCESS_VARIABLES, meaning.thing, "")
    question in c.names.library.names && return string(question, "()")
    is_constant = meaning.kind !== :global
    is_constant && meaning.value isa Union{Bool, Int64, Float64, Float32, String, Nothing} && return write_literal!(c, meaning.value)
    # Julia changes `pi` into a `Float64` in each operation with a `Float64` or an `Int`.
    meaning.value isa AbstractIrrational && return write_literal!(c, Float64(meaning.value))
    meaning.value === C_NULL && return "C_NULL"
    meaning.value === MergeSort && return "MergeSort"
    meaning.value === missing && return "missing"
    meaning.value === Colon() && return ":"
    meaning.thing in LIBRARY_VALUES && string(meaning.thing[2]) in c.names.library.names && return string(meaning.thing[2])
    meaning.value === ENV && has_support(c, "EnvDict") && return "EnvDict()"
    meaning.value isa Base.CoreLogging.LogLevel && has_log(c.names) && string(meaning.thing[2]) in c.names.library.names && return string(meaning.thing[2])
    # The program has the version of the Julia that converted it, as in the answer to `VERSION >= v"1.11"`.
    meaning.value === VERSION && find_library_type(c.names, VersionNumber) !== nothing && return write_version!(c, VERSION)
    add_reason!(c, :library_value, get_label(meaning.thing))
    return make_plain_name(meaning.thing[2])
end

"""
The type that the first value of a call of the function `value` gets, because a message of Leia says that the value can be `nothing`
too, or `nothing` without such a message. Julia throws for `nothing` when the function has no method for it, and so does the written type.
A question about a type, such as `fieldnames`, throws in the same way for each value that is no type.
"""
function find_present_type(c::Conversion, value, name::Symbol)
    forms = filter(!isnothing, [match(PRESENT_FORM, string(form)) for form in c.forms])
    place = findfirst(form -> form[2] == string(name), forms)
    place !== nothing && forms[place][1] == "Type" && return Type
    (place === nothing || Base.invokelatest(hasmethod, value, Tuple{Nothing})) && return nothing
    return find_julia_type(c.names, forms[place][1])
end

add_library_reason!(c::Conversion, thing::Thing) =
    (kind = get(FUNCTION_REASONS, thing[2], :library_function); add_reason!(c, kind, get_label(thing)))

"Whether `x` is the call `RandomDevice()`, whose random bytes come from the system."
makes_system_generator(c::Conversion, x) = get_head(x) === :call && length(x.args) == 1 && has_meaning(c, x.args[1], Random.RandomDevice)

"The function of the library of Leia that gives the value of `parse(IPv4, text)` or of another type of addresses, or `nothing`. `type` is the code of the type."
function find_address_reader(c::Conversion, type)
    place = findfirst(address -> has_meaning(c, type, address), [Sockets.IPAddr, Sockets.IPv4, Sockets.IPv6])
    name = place === nothing ? "" : ("read_address", "IPv4", "IPv6")[place]
    return name in c.names.library.names ? name : nothing
end

"The support function that reads a number from a text with an open type, or `nothing`. `value` is `parse` or `tryparse`, and `type` is the code of the type."
function find_open_parse(c::Conversion, value, type)
    name = has_meaning(c, type, Int) ? string(nameof(value), "_integer") : has_meaning(c, type, Float64) ? string(nameof(value), "_float") : ""
    return has_support(c, name) ? name : nothing
end

"""
The value of the keyword `name` in a call with only this keyword, such as `round(value; digits = 2)` or `round(value; digits)`, or `nothing` for
another call. The parser puts the keyword first.
"""
function find_only_option(arguments, name::Symbol)
    is_plain = !isempty(arguments) && get_head(arguments[1]) === :parameters && !any(argument -> get_head(argument) in (:kw, :...), arguments[2:end])
    is_plain && length(arguments[1].args) == 1 || return nothing
    option = arguments[1].args[1]
    return option === name ? option : get_head(option) === :kw && option.args[1] === name ? option.args[2] : nothing
end

"""
The number, the base and the count of digits of `string(number; base = 16, pad = 2)`, or `nothing` for another call. The
result is also `nothing` when a computed value would run in another order.
"""
function find_number_options(arguments)
    keywords = Any[]
    foreach(argument -> get_head(argument) === :parameters ? append!(keywords, argument.args) : get_head(argument) === :kw && push!(keywords, argument), arguments)
    numbers = filter(argument -> !(get_head(argument) in (:parameters, :kw)), arguments)
    length(numbers) == 1 && get_head(numbers[1]) !== :... && !isempty(keywords) || return nothing
    all(keyword -> get_head(keyword) === :kw && keyword.args[1] in (:base, :pad) && is_simple(keyword.args[2]), keywords) || return nothing
    find_option(name, other) = (place = findfirst(keyword -> keyword.args[1] === name, keywords); place === nothing ? other : keywords[place].args[2])
    return numbers[1], find_option(:base, 10), find_option(:pad, 1)
end

"Whether `x` has the same value and no effect when it runs two times."
is_simple(x) = x isa Union{Symbol, QuoteNode, Number, String, Char, Nothing, GlobalRef} || get_head(x) === :. && length(x.args) == 2 && is_simple(x.args[1])

function add_form!(c::Conversion, kind::Symbol, text::String, parts...; detail = "")
    add_reason!(c, kind, detail)
    foreach(part -> write_value!(c, part), parts)
    return text
end

"Whether brackets with this head and these parts have a space between two values, as in `[1 2; 3 4]`."
is_matrix(head::Symbol, items) = head in (:hcat, :typed_hcat) || head in (:vcat, :typed_vcat) && any(item -> get_head(item) === :row, items)

"The values of each row of a matrix in brackets, without the type before the brackets."
function list_matrix_rows(head::Symbol, items)
    parts = head in (:typed_hcat, :typed_vcat) ? items[2:end] : items
    return head in (:hcat, :typed_hcat) ? [parts] : [get_head(part) === :row ? part.args : Any[part] for part in parts]
end

"""
The text of a matrix in brackets, such as `[1 2; 3 4]` or `Any[1 2]`. A space divides the values of a row. So a value stands in parentheses when its text
starts with a word of the language, such as `if`. The text of each other value with a space has its own parentheses or brackets.
"""
function write_matrix!(c::Conversion, head::Symbol, items)
    type = head in (:typed_hcat, :typed_vcat) ? write_type!(c, items[1]) : ""
    rows = list_matrix_rows(head, items)
    texts = [occursin(r"^(?:if|begin|let|try)\b", text) ? string("(", text, ")") : text for text in write_values!(c, reduce(vcat, rows))]
    return string(type, "[", join((join((popfirst!(texts) for _ in row), " ") for row in rows), "; "), "]")
end

function write_expression!(c::Conversion, x::Expr)::String
    part = choose_system_part(c, x)
    part === x || return write_value!(c, part)
    OLDER_FORMS in c.forms && (x = join_type_tests(c, x))
    head, items = x.head, x.args
    head === :call && return write_call!(c, x)
    head === :. && return write_dot!(c, x)
    head === :value_call && return write_arguments!(c, items[2:end]; callee = items[1])
    # Leia calls a type parameter, and not a value that is a type.
    head === :ref && return write_index!(c, x)
    (head === :&& || head === :||) && return write_junction!(c, x)
    head === :comparison && return write_comparison!(c, items)
    head === :vect && return !isempty(items) ? write_list!(c, items) : OLDER_FORMS in c.forms ? "Any[]" : "[]"
    head === :string && return write_interpolation!(c, items)
    head === :tuple && return write_tuple!(c, items)
    head === :parameters && return write_tuple!(c, Any[x])
    head === :(::) && return length(items) == 2 ? string("(", write_value!(c, items[1]), "::", write_type!(c, items[2]), ")") : add_form!(c, :other_form, "0", detail = "`::Type` as a value")
    head === :curly && return write_type!(c, x)
    if head === :do
        # The closure is the first value of the call.
        call = items[1]
        return write_value!(c, Expr(:call, call.args[1], filter(is_options, call.args[2:end])..., items[2], filter(!is_options, call.args[2:end])...))
    end
    is_closure(x) && return write_closure!(c, x)
    if is_local_function(x)
        write_local_function!(c, x)
        return write_value!(c, get_signature_call(items[1]).args[1])
    end
    is_comprehension(x) && return keeps_rule(c, x) ? write_kept_rule!(c, x) : write_comprehension!(c, x)
    head === :whole_text && return write_value!(c, make_whole_text(c, items[1], "this array"))
    head === :written_pair && return string("(", join(map(add_operator_brackets, write_values!(c, items)), " => "), ")")
    head === :kept_rule && return write_kept_rule!(c, items[1])
    head === :hidden_list && return write_comprehension!(c, items[1]; is_hidden = true)
    head === :block && !needs_lines(x) && return write_block_value!(c, items)
    !(OLDER_FORMS in c.forms) && needs_lines(x) && return write_block_text!(c, x)
    head === :block && return write_block_value!(c, items)
    if head in (:if, :elseif, :let, :try)
        temporary = make_temporary!(c)
        write_statement!(c, x, temporary)
        return temporary
    end
    if head in (:for, :while, :return, :break, :continue, :symbolicgoto, :local)
        write_statement!(c, x, nothing)
        return "nothing"
    end
    if head === :(=) || haskey(COMPOUND_OPERATORS, head)
        is_name = items[1] isa Symbol
        temporary = is_name ? nothing : make_temporary!(c)
        write_statement!(c, x, temporary)
        return is_name ? write_value!(c, items[1]) : temporary
    end
    head === :kw && return write_value!(c, items[2])
    head === :... && (add_reason!(c, :splat_in_list); return string(write_value!(c, items[1]), "..."))
    head in (:quote, :inert, :copyast, :$) && return add_form!(c, :code_as_value, ":(a + b)")
    if head in (:vcat, :typed_vcat) && !(OLDER_FORMS in c.forms) && string(head) in c.names.library.language_names && !any(item -> get_head(item) in (:row, :...), items)
        is_typed = head === :typed_vcat
        type = is_typed ? write_type!(c, items[1]) : ""
        return string(type, "[", join(write_values!(c, items[1+is_typed:end]), "; "), length(items) == 1 + is_typed ? ";]" : "]")
    end
    is_matrix(head, items) && has_matrix_form(c) && !any(part -> get_head(part) === :..., reduce(vcat, list_matrix_rows(head, items))) && return write_matrix!(c, head, items)
    head === :typed_vcat && has_support(c, "append_part!") && !any(item -> get_head(item) in (:row, :...), items) && return write_joined_list!(c, items[1], items[2:end])
    head === :vcat && has_support(c, "collect_joined_items") && !any(item -> get_head(item) in (:row, :...), items) && return write_value!(c, Expr(:support, "collect_joined_items", Expr(:ref, :Any, items...)))
    head in (:vcat, :hcat, :row, :nrow, :typed_vcat, :typed_hcat, :ncat, :typed_ncat) && return add_form!(c, :matrix, "[1 2]", items...)
    head === :support && return string(items[1], "(", write_arguments!(c, items[2:end]), ")")
    head === :support_name && return items[1]
    # A test with `<:` makes no value of a type that it names, so a part of the program does not get the methods for a value of the type.
    head === :<: && length(items) == 2 && return string("(", join(map(item -> names_type(c, item) ? name_types_only!(() -> write_type!(c, item), c) : write_value!(c, item), items), " <: "), ")")
    head === :>: && length(items) == 2 && return write_value!(c, make_type_question!(c, items...))
    head === :isdefined && haskey(c.locals, items[1]) && return string("@isdefined(", c.locals[items[1]], ")")
    head === :isdefined && return add_form!(c, :other_form, "@isdefined(a)", detail = "@isdefined")
    head === :new && return write_new!(c, "new", items[2:end])
    head === :global && return add_form!(c, :global_state, "0")
    startswith(string(head), ".") && return add_form!(c, :broadcast, "f.(items)", items...)
    if head === :macrocall
        add_reason!(c, :own_macro, get_macro_name(items[1]))
        foreach(item -> write_hidden!(c, item), items[3:end])
        return "@macro_call()"
    end
    return add_form!(c, :other_form, "0", detail = head)
end

"Whether the value `x` needs a variable to keep the value that it has before the code `later` runs."
needs_variable(x, later) = x isa Expr || x isa Symbol && any(part -> part isa Expr, later)

"Give the value `x` a variable of the text, and give the name of the variable."
function name_value!(c::Conversion, x)
    name = make_variable!(c)
    write_statement!(c, Expr(:(=), name, x), nothing)
    return name
end

"""
The code `b <: a` for `a >: b`. Julia computes the left side first, so it gets a variable when the order can have an effect. The name
of a type has none.
"""
function make_type_question!(c::Conversion, upper, lower)
    is_free = names_type(c, upper) || names_type(c, lower) || !needs_variable(upper, [lower])
    return Expr(:<:, lower, is_free ? upper : name_value!(c, upper))
end

"""
The call with the support function `show_in_format` for `show(io, format, value)`, `sprint(show, format, value)` and `repr(format, value)`,
or `nothing` for another call. The `show` of Leia has no argument for a format.
"""
function make_formatted_call(c::Conversion, value, arguments)
    has_support(c, "show_in_format") && !any(argument -> get_head(argument) in (:kw, :...), arguments) || return nothing
    options, items = filter(is_options, arguments), filter(!is_options, arguments)
    value === show && isempty(options) && length(items) == 3 && return Expr(:support, "show_in_format", items...)
    value === sprint && length(items) == 3 && has_meaning(c, items[1], show) ? popfirst!(items) : value === repr && length(items) == 2 || return nothing
    output = gensym("output")
    return Expr(:call, GlobalRef(Base, :sprint), options..., Expr(:->, output, Expr(:support, "show_in_format", output, items...)))
end

"Whether the function that `invokelatest` calls with `arguments` gets another form from [`make_formatted_call`](@ref)."
function calls_with_format(c::Conversion, arguments)
    values = filter(!is_options, arguments)
    meaning = isempty(values) ? nothing : find_global(c, values[1])
    return meaning !== nothing && make_formatted_call(c, meaning.value, [filter(is_options, arguments); values[2:end]]) !== nothing
end

"Whether `argument` is the part of a call with the keywords after the `;`."
is_options(argument) = get_head(argument) === :parameters

"""
A call of `ifelse`, which computes both values before it selects one. The text is an `if` with two values, so each branch keeps the
type of its value.
"""
function write_selection!(c::Conversion, arguments)
    parts = [needs_variable(argument, arguments[place+1:end]) ? name_value!(c, argument) : argument for (place, argument) in enumerate(arguments)]
    return write_value!(c, Expr(:if, parts...))
end

"The text of the last value of a block. The other parts are lines in front of it."
function write_block_value!(c::Conversion, items)
    parts = filter(part -> !(part isa LineNumberNode), items)
    isempty(parts) && return "nothing"
    foreach(part -> write_statement!(c, part, nothing), parts[1:end-1])
    return write_value!(c, parts[end])
end

"""
The text of an `if`, a block, a `try`, a `let` or an assignment in the place of a value. The last statement of each path gives the value. The text is
`(test ? a : b)`, `(a; b)` or a text of more lines, as the length and the code say.
"""
function write_block_text!(c::Conversion, x::Expr)
    is_choice = x.head === :if && length(x.args) == 3 && !any(part -> get_head(part) === :block || is_jump(part), x.args[2:3])
    _, lines = capture_lines!(() -> x.head === :if ? (write_branches!(c, x, :value, "if"); write_line!(c, "end")) : write_statement!(c, x, :value), c)
    start = "    "^c.depth
    texts = [chopprefix(line, start) for line in lines]
    is_part(text) = startswith(text, " ") || occursin(r"^(?:else|elseif|catch|finally|end)\b", text)
    if count(!is_part, texts) == 1 && length(texts) > 1
        is_short = is_choice && length(texts) == 5 && texts[3] == "else"
        return is_short ? string("(", chopprefix(texts[1], "if "), " ? ", lstrip(texts[2]), " : ", lstrip(texts[4]), ")") : string("(", join([texts[1]; lines[2:end]], "\n"), ")")
    elseif length(texts) == 1
        is_assignment = x.head === :(=) || haskey(COMPOUND_OPERATORS, x.head)
        return is_assignment ? string("(", write_names_in_brackets(texts[1]), ";)") : is_jump(x) ? string("(", texts[1], ")") : texts[1]
    end
    is_flat = !any(is_part, texts) && !any(contains('\n'), texts) && sum(length, texts) < 100
    return is_flat ? string("(", join(map(write_names_in_brackets, texts), "; "), ")") : string("begin\n", join(indent_lines(lines), "\n"), "\n", start, "end")
end

"The line `a, b = pair` as it stands between brackets, `(a, b) = pair`. Each other line stays."
function write_names_in_brackets(line::AbstractString)
    x = Meta.parse(line; raise = false)
    is_open = get_head(x) === :(=) && get_head(x.args[1]) === :tuple && !startswith(line, "(")
    place = is_open ? findfirst(" = ", line) : nothing
    return place === nothing ? line : string("(", line[1:first(place)-1], ")", line[first(place):end])
end

is_jump(x) = get_head(x) in (:return, :break, :continue, :symbolicgoto)

"""
`a && b` and `a || b` as a value. When `b` needs lines, they stand in an `if`, because they
must not run without `a`.
"""
function write_junction!(c::Conversion, x::Expr)
    left = write_value!(c, x.args[1])
    !(OLDER_FORMS in c.forms) && needs_lines(x.args[2]) && return string("(", left, " ", x.head, " ", write_value!(c, x.args[2]), ")")
    count = c.temporary_count
    temporary = make_temporary!(c)
    _, lines = capture_lines!(() -> write_block!(c, x.args[2], temporary), c)
    start = string("    "^(c.depth + 1), temporary, " = ")
    if length(lines) == 1 && startswith(lines[1], start)
        c.temporary_count = count
        return string("(", left, " ", x.head, " ", chopprefix(lines[1], start), ")")
    end
    write_line!(c, string("if ", x.head === :&& ? left : string("!", left)))
    append!(c.lines, lines)
    write_line!(c, "else")
    write_line!(c, string("    ", temporary, " = ", x.head === :|| ))
    write_line!(c, "end")
    return temporary
end

"A text with values in it. The code between `$(` and `)` stays in one line."
function write_interpolation!(c::Conversion, items)
    is_text(item) = item isa String
    values = write_in_order!(c, filter(!is_text, items)) do item
        text = write_value!(c, item)
        return occursin('\n', text) ? keep_value!(c, text) : text
    end
    parts = map(item -> is_text(item) ? write_letters!(c, item) : string("\$(", popfirst!(values), ")"), items)
    return string('"', join(parts), '"')
end

"Collect the reasons of a statement in the place of a value, and keep its lines out of the text."
function write_hidden!(c::Conversion, x)
    lines, depth = c.lines, c.depth
    c.lines = String[]
    write_statement!(c, x, nothing)
    c.lines, c.depth = lines, depth
    return nothing
end

function write_dot!(c::Conversion, x::Expr)
    items = x.args
    length(items) == 2 && get_head(items[2]) === :tuple && return write_point_call!(c, items[1], items[2].args)
    length(items) == 1 && return add_form!(c, :broadcast, "f.(items)")
    meaning = find_global(c, x)
    meaning === nothing || return @something(write_type_name!(c, x), write_global!(c, meaning))
    field = items[2]
    named = field == QuoteNode(:wrapper) ? find_typename_argument(c, items[1]) : nothing
    named === nothing || return write_plain_type!(c, named)
    from_type = make_type_name_part(c, items[1], field)
    from_type === nothing || return write_value!(c, from_type)
    field == QuoteNode(:name) && has_support(c, "get_type_name") && is_known_type(c, items[1]) && return write_value!(c, Expr(:support, "get_type_name", items[1]))
    if field isa QuoteNode && field.value isa Symbol
        field.value in c.names.property_names && add_need!(c, (Base, :getproperty), 2)
        text = write_value!(c, items[1])
        make_part_form(field.value) in c.forms && has_support(c, "open_value") && (text = string("open_value(", text, ")"))
        return string(text, ".", make_plain_name(field.value))
    end
    return add_form!(c, :field_by_name, "getfield(value, name)", items[1])
end

"The type `T` of `Base.typename(T)` or of `T.name`, or `nothing` for other code."
function find_typename_argument(c::Conversion, x)
    is_typename_call(c, x) && return x.args[2]
    return get_head(x) === :. && length(x.args) == 2 && x.args[2] == QuoteNode(:name) ? x.args[1] : nothing
end

"""
The code for `T.name.module` and `T.name.name`, or `nothing` for other code. Only a type has the first one in a program whose structs have no field `module`.
A struct can have a field `name` whose value has a name too, so the run decides for the second one. `Base.typename(T).name` is the same name.
"""
function make_type_name_part(c::Conversion, x, part)
    type = find_typename_argument(c, x)
    type === nothing && return nothing
    part == QuoteNode(:module) && !is_field_name(c.names, :module) && return Expr(:call, GlobalRef(Base, :parentmodule), type)
    part == QuoteNode(:name) && has_support(c, "get_inner_name") || return nothing
    name = Expr(:support, "get_inner_name", type)
    return has_longer_names(c.names) ? Expr(:call, GlobalRef(OpenTypeModule, JULIA_NAME), name) : name
end

"The functions of Julia that give a type for each argument."
const TYPE_ANSWERS = (typeof, supertype, eltype, fieldtype, typejoin, Base.unwrap_unionall)

"Whether the code `x` gives a type in each run: a call of one of `TYPE_ANSWERS`, or a variable that gets only such values."
function is_known_type(c::Conversion, x)
    gives_type(part) = get_head(part) === :call && length(part.args) > 1 && any(answer -> has_meaning(c, part.args[1], answer), TYPE_ANSWERS)
    x isa Symbol || return gives_type(x)
    signature = get_head(c.code) in (:function, :(=)) ? c.code.args[1] : nothing
    signature === nothing || !mentions_name(signature, (x,)) || return false
    values, has_other = Any[], false
    function visit(part)
        part isa Expr || return nothing
        if part.head === :(=) && part.args[1] === x
            push!(values, part.args[2])
        elseif part.head === :(=) && get_head(part.args[1]) in (:tuple, :(::)) || part.head === :(->)
            has_other |= mentions_name(part.args[1], (x,))
        end
        foreach(visit, part.args)
    end
    visit(c.code)
    return !has_other && !isempty(values) && all(gives_type, values)
end

"Whether `x` is the code `typeof(value).name`, which is the same in Julia for two types with other parts in the braces."
names_type_of_value(c::Conversion, x) = get_head(x) === :. && x.args[2:end] == [QuoteNode(:name)] && get_head(x.args[1]) === :call && length(x.args[1].args) == 2 && has_meaning(c, x.args[1].args[1], typeof)

is_typename_call(c::Conversion, x) = get_head(x) === :call && length(x.args) == 2 && has_meaning(c, x.args[1], Base.typename)

"The type without its braces, as `Box` for `Box{Int}`. Leia has a question for it."
write_plain_type!(c::Conversion, type) = string("get_type_without_braces(", write_value!(c, type), ")")

function write_index!(c::Conversion, x::Expr)
    target, indices = x.args[1], x.args[2:end]
    meaning = find_global(c, target)
    is_parameter = target isa Symbol && haskey(c.typed_arguments, target)
    gives_item_type(c, target) && return write_value!(c, Expr(:support, "make_list_of_type", target, Expr(:ref, :Any, indices...)))
    if is_parameter || meaning !== nothing && meaning.kind in (:type, :type_value) || get_head(target) === :curly
        # Leia converts no part of a list with `...`, so the whole list gets the type.
        names_pair_type(c, target) && any(item -> get_head(item) === :..., indices) &&
            return write_value!(c, Expr(:call, GlobalRef(Base, :convert), Expr(:curly, GlobalRef(Base, :Vector), target), Expr(:ref, :Any, indices...)))
        # `NamedTuple{(:size, :kind)}[]` says only the names of the parts. Leia has no text for this type, so its list takes each tuple with names.
        says_only_names = get_head(target) === :curly && length(target.args) == 2 && has_meaning(c, target.args[1], NamedTuple) && get_head(target.args[2]) === :tuple
        text = says_only_names ? "NamedTuple" : write_type!(c, target)
        fit_item(item) = has_meaning(c, target, String) ? make_whole_text(c, item, "this array") : name_item_type(c, item)
        return string(text, "[", join(write_elements!(c, Any[fit_item(item) for item in indices]; takes_each = has_meaning(c, target, Any)), ", "), "]")
    end
    isempty(indices) && return string(write_value!(c, target), "[]")
    # Leia takes a list of places only for a list, and Julia takes it for a tuple too.
    length(indices) == 1 && get_head(indices[1]) === :vect && all(item -> item isa Int, indices[1].args) && has_support(c, "take_places") &&
        return write_value!(c, Expr(:support, "take_places", target, indices[1]))
    texts, lines = capture_lines!(c) do
        write_in_order!(c, x.args) do item
            item === target ? write_value!(c, item) : write_one_index!(c, item)
        end
    end
    # The lines and a closure stand outside of the index, where `end` means nothing, and a list has its own brackets. Leia has no `begin` in an index.
    if !isempty(lines) && any(index -> has_own_place(index, (:end,)), indices) || any(index -> has_own_place(index, (:begin,)) || hides_place(index), indices)
        return write_value!(c, name_index_places!(c, target, indices))
    end
    append!(c.lines, lines)
    return string(texts[1], "[", join(texts[2:end], ", "), "]")
end

"Whether the index `x` has one of the words `words`, such as `end`, for the value in front of this index. The `end` in `[places[end]]` belongs to `places`."
has_own_place(x, words) = x isa Symbol ? x in words : x isa Expr && !(x.head in (:quote, :inert)) &&
    any(part -> has_own_place(part, words), x.head === :ref ? x.args[1:1] : x.args)

"Whether a closure or a list in the index `x` has the `end` or the `begin` of this index. In Leia, the nearest brackets give `end` its value."
hides_place(x) = x isa Expr && !(x.head in (:quote, :inert)) &&
    (is_closure(x) || is_comprehension(x) || x.head in (:vect, :vcat, :hcat) ? has_own_place(x, (:end, :begin)) : any(hides_place, x.head === :ref ? x.args[1:1] : x.args))

"The index expression with calls of `lastindex` and `firstindex` in the place of `end` and `begin`. The value in front of the index runs one time."
function name_index_places!(c::Conversion, target, indices)
    name = target
    if !(target isa Symbol)
        name = make_variable!(c)
        write_statement!(c, Expr(:(=), name, target), nothing)
    end
    function replace_places(x, place)
        x in (:end, :begin) && return Expr(:call, GlobalRef(Base, x === :end ? :lastindex : :firstindex), name, (length(indices) == 1 ? () : (place,))...)
        x isa Expr && !(x.head in (:quote, :inert)) || return x
        return Expr(x.head, (x.head === :ref && index > 1 ? part : replace_places(part, place) for (index, part) in enumerate(x.args))...)
    end
    return Expr(:ref, name, (replace_places(index, place) for (place, index) in enumerate(indices))...)
end

"The text of an index, where `end` is the last index of the value in front of it."
function write_one_index!(c::Conversion, index)
    is_colon(c, index) && return ":"
    mentions_name(index, (:end, :begin)) || return write_value!(c, index)
    before = c.locals
    c.locals = merge(before, Dict(:end => "end", :begin => "begin"))
    text = write_value!(c, index)
    c.locals = before
    return text
end

"The text of the chain `items`, or `nothing` when a value of it needs lines of its own, or when an operator is no comparison of Julia."
function write_whole_chain!(c::Conversion, items)
    all(sign -> sign in CHAIN_SIGNS && has_meaning(c, sign, getfield(Base, sign)), items[2:2:end]) || return nothing
    reasons, count = copy(c.reasons), c.temporary_count
    texts, lines = capture_lines!(() -> [isodd(place) ? write_value!(c, item) : string(item) for (place, item) in enumerate(items)], c)
    isempty(lines) && return string("(", join(texts, " "), ")")
    merge!(empty!(c.reasons), reasons)
    c.temporary_count = count
    return nothing
end

"A chain such as `a < b < c`. A value in the middle runs one time. So in the older form it gets a variable when it is no simple value."
function write_comparison!(c::Conversion, items)
    if all(is_simple, items[3:2:end-2])
        pairs = [Expr(:call, items[index+1], items[index], items[index+2]) for index in 1:2:length(items)-2]
        return write_value!(c, foldr((left, right) -> Expr(:&&, left, right), pairs))
    end
    chain = OLDER_FORMS in c.forms ? nothing : write_whole_chain!(c, items)
    chain === nothing || return chain
    first_value, middle = make_variable!(c), make_variable!(c)
    write_statement!(c, Expr(:(=), first_value, items[1]), nothing)
    write_statement!(c, Expr(:(=), middle, items[3]), nothing)
    rest = length(items) == 5 ? Expr(:call, items[4], middle, items[5]) : Expr(:comparison, middle, items[4:end]...)
    return write_value!(c, Expr(:&&, Expr(:call, items[2], first_value, middle), rest))
end

"Whether `x` is an argument whose type in the signature lets it be a tuple with names, which names only the run knows."
function takes_named_tuple(c::Conversion, x)
    x isa Symbol && get_head(c.code) in (:function, :(=)) && is_signature(c.code.args[1]) || return false
    place = findfirst(argument -> get_head(argument) === :(::) && argument.args[1] === x, get_signature_call(c.code.args[1]).args)
    type = place === nothing ? nothing : compute_type(c, get_signature_call(c.code.args[1]).args[place].args[2])
    return type isa Type && NamedTuple in Base.uniontypes(type)
end

"Whether the converter has the support function `name` beside the library of Leia."
has_support(c::Conversion, name::String) = name in c.names.library.support_names

"""
The list `[first, last]`. A variable that a closure can change has an open type in Leia, so there the
list gets the type of its values when the program runs.
"""
function write_list!(c::Conversion, items)
    key = find_function_pair_key(c, items)
    type = key !== nothing ? Pair{key, Function} : something(find_literal_type(c, items), find_function_row_type(c, items), Some(nothing))
    type === nothing || return string(write_type_value!(c, type), "[", join(write_elements!(c, items), ", "), "]")
    has_older_form = OLDER_FORMS in c.forms
    has_older_form && has_two_structs(c, items) && has_support(c, "collect_shared") && return write_value!(c, Expr(:support, "collect_shared", Expr(:tuple, items...)))
    has_variables = all(item -> item isa Symbol && haskey(c.locals, item), items)
    is_open = (:open_list in c.forms && has_variables || :mixed_list in c.forms && has_mixed_items(items)) && has_support(c, "make_value_list")
    has_older_form && !is_open && (has_variables || can_mix_types(c, items)) && length(items) in 2:4 && has_support(c, "list_values") && return write_value!(c, Expr(:support, "list_values", items...))
    has_older_form && !is_open && length(items) > 4 && can_mix_types(c, items) && has_support(c, "collect_shared") && return write_value!(c, Expr(:support, "collect_shared", Expr(:tuple, items...)))
    return string(is_open ? "make_value_list(Any[" : "[", join(write_elements!(c, items), ", "), is_open ? "])" : "]")
end

"""
The type that Julia gives the elements of a list of literals with more than one type, such as `Union{Nothing,String}` for
`["a", nothing]`, and `Tuple{String,Any}` for `[("a", nothing), ("b", "c")]`. The result is `nothing` for each other list, and for a list
whose literals become one kind of numbers.
"""
function find_literal_type(c::Conversion, items)
    found = [read_literal(c, item) for item in items]
    (isempty(items) || any(isnothing, found)) && return nothing
    values = map(something, found)
    type = eltype([values...])
    any(value -> value isa Union{Tuple, NamedTuple, Pair, Vector}, values) || return isconcretetype(type) ? nothing : type
    has_only_names(type) && (type = NamedTuple)
    return allequal(map(typeof, values)) || !has_type_text(c, type) ? nothing : type
end

"The value of a literal, also of a tuple, a pair or a list of literals, inside of a `Some`. The result is `nothing` for other code."
function read_literal(c::Conversion, x)
    x isa Union{Number, String, Char} && return Some(x)
    x isa QuoteNode && return x.value isa Symbol ? Some(x.value) : nothing
    (x === nothing || has_meaning(c, x, nothing)) && return Some(nothing)
    parts = is_pair(x) ? x.args[2:3] : get_head(x) in (:tuple, :vect) ? x.args : return nothing
    names = Symbol[part.args[1] for part in parts if get_head(part) === :(=)]
    found = [read_literal(c, get_head(part) === :(=) ? part.args[2] : part) for part in parts]
    (any(isnothing, found) || !isempty(names) && length(names) != length(parts)) && return nothing
    values = map(something, found)
    is_pair(x) && return Some(first(values) => last(values))
    x.head === :vect && return Some([values...])
    return Some(isempty(names) ? Tuple(values) : NamedTuple{Tuple(names)}(Tuple(values)))
end

"""
The type that Julia gives the elements of a list such as `[("near", () -> 1), ("far", () -> 2)]`, here `Tuple{String,Function}`, or `nothing` for
another list. Each function has a type of its own, and the other parts must have one type in all tuples.
"""
function find_function_row_type(c::Conversion, items)
    is_function(part) = makes_function(c, part)
    is_part(part) = part isa Union{Number, String, Char} || part isa QuoteNode && part.value isa Symbol || is_function(part)
    is_row(item) = get_head(item) === :tuple && !isempty(item.args) && all(is_part, item.args)
    length(items) > 1 && all(is_row, items) && allequal(length(item.args) for item in items) || return nothing
    find_part_type(part) = is_function(part) ? Function : part isa QuoteNode ? Symbol : typeof(part)
    columns = [unique(find_part_type(item.args[place]) for item in items) for place in eachindex(items[1].args)]
    return Any[Function] in columns && all(column -> length(column) == 1, columns) ? Tuple{map(only, columns)...} : nothing
end

"""
Whether the items of a list can have different types. The items have one type for sure when each one is a literal, or a tuple or a pair of
literals, and all of them have the same type.
"""
function has_mixed_items(items)
    find_shape(x) = x isa Union{Number, String, Char, Nothing} ? typeof(x) : x isa QuoteNode ? typeof(x.value) :
        get_head(x) === :tuple ? find_shared_shape(x.args) : is_pair(x) ? find_shared_shape(x.args[2:3]) : missing
    find_shared_shape(parts) = (shapes = map(find_shape, parts); any(ismissing, shapes) ? missing : (length(shapes), shapes...))
    shapes = map(find_shape, items)
    return length(items) > 1 && (any(ismissing, shapes) || !allequal(shapes))
end

"""
The type of the keys of a list such as `["near" => () -> 1, "far" => ==(2)]`, or `nothing` for another list. Each function has a type of
its own, so the pairs of the list have the type `Pair{String,Function}`.
"""
function find_function_pair_key(c::Conversion, items)
    is_row(item) = is_pair(item) && makes_function(c, item.args[3]) && (item.args[2] isa String || item.args[2] isa QuoteNode && item.args[2].value isa Symbol)
    length(items) > 1 && all(is_row, items) && allequal(typeof(item.args[2]) for item in items) || return nothing
    return items[1].args[2] isa String ? String : Symbol
end

"Whether `x` is a closure, or a comparison with one value such as `==(true)`."
makes_function(c::Conversion, x) = get_head(x) === :-> ||
    get_head(x) === :call && length(x.args) == 2 && any(compare -> has_meaning(c, x.args[1], compare), COMPARING_FUNCTIONS)

"""
Whether the items of a list are calls that make values of different structs. Such a list has the nearest
type above these structs in Julia, and `collect_shared` finds it when the program runs.
"""
has_two_structs(c::Conversion, items) = length(items) > 1 && all(item -> get_head(item) === :call, items) &&
    (structs = [find_made_struct(c, item) for item in items]; !(nothing in structs) && !allequal(structs))

"""
Whether a list has calls that make structs with types in braces, and beside them a variable or a call of another function. Then the types in
the braces can be different, such as `[PlainTag(1), tag]`, and only the run knows them.
"""
function can_mix_types(c::Conversion, items)
    calls = filter(item -> get_head(item) === :call, items)
    all(item -> item isa Symbol && haskey(c.locals, item) || get_head(item) === :call, items) && !isempty(calls) || return false
    length(calls) == length(items) && allequal(call.args[1] for call in calls) && return false
    structs = [find_made_struct(c, call) for call in calls]
    return !(nothing in structs) && any(struct_type -> struct_type isa UnionAll, structs)
end

"The struct that a call makes, without its braces, or `nothing`. The inference of Julia knows it for a function that makes always the same struct."
function find_made_struct(c::Conversion, x::Expr)
    meaning = find_global(c, x.args[1])
    meaning === nothing && return nothing
    if meaning.kind === :function
        count_places = count(argument -> !(get_head(argument) in (:parameters, :kw)), x.args[2:end])
        made = Base.infer_return_type(meaning.value, NTuple{count_places, Any})
    else
        made = meaning.value
    end
    plain = made isa Type ? Base.unwrap_unionall(made) : nothing
    return plain isa DataType && isstructtype(plain) && is_own_thing(c.names, (plain.name.module, plain.name.name)) ? plain.name.wrapper : nothing
end

"The functions that wait for a task or for a time, and the one that ends a wait, each with its support function for a value with an open type."
const WAIT_FUNCTIONS = Dict{Any, String}(wait => "wait_for_open_value", fetch => "fetch_value", notify => "notify_open_value", sleep => "sleep_for_seconds")

"""
`wait(value)`, `fetch(value)`, `notify(value)` or `sleep(value)` for a value with an open type. A test of the type selects each method of the program, and the support function
takes the types of the library.
"""
function write_open_wait!(c::Conversion, callee, x)
    types = find_own_method_types(c.names, callee)
    isempty(types) && return write_value!(c, Expr(:support, WAIT_FUNCTIONS[callee], x))
    kept = make_variable!(c)
    write_line!(c, string(c.locals[kept], " = ", write_value!(c, x)))
    waits = foldr((type, rest) -> Expr(:if, Expr(:call, GlobalRef(Core, :isa), kept, type), Expr(:call, GlobalRef(Base, nameof(callee)), Expr(:(::), kept, type)), rest), types;
        init = Expr(:support, WAIT_FUNCTIONS[callee], kept))
    return write_value!(c, waits)
end

"Whether Leia has a text for the type."
has_type_text(c::Conversion, type) = (trial = Conversion(c.names, c.owner); merge!(trial.type_variables, c.type_variables); write_type_value!(trial, type); isempty(trial.reasons))

"""
The texts of the elements of a list or a tuple, where `items...` gives each element of another list. With `takes_each`, the list takes
each value, as `Any[items...]` does.
"""
function write_elements!(c::Conversion, items; is_tuple::Bool = false, takes_each::Bool = false)
    is_list(item) = get_head(item) === :...
    lists = Any[is_list(item) ? make_part_list(c, item.args[1], is_tuple) : item for item in items]
    is_open = [is_list(item) && !is_tuple && OLDER_FORMS in c.forms && has_support(c, "get_list_parts") && is_open_list(c, list, takes_each) for (item, list) in zip(items, lists)]
    texts = write_values!(c, Any[open ? Expr(:support, "get_list_parts", list) : list for (open, list) in zip(is_open, lists)])
    # Leia takes the parts of its own lists, and not those of another `AbstractVector`. In a tuple, it also takes no range such as `1:3`.
    has_own_lists = :own_list_parts in c.forms && has_support(c, "narrow_list")
    return [is_list(item) ? string(has_own_lists && !open ? string("collect(", text, ")") : text, "...") : text for (item, open, text) in zip(items, is_open, texts)]
end

"""
Whether only the run knows if the list `x` is an own list of the program: a field, or an argument whose type has values of many types. With
`takes_each`, the list around it has no use for the type, so each variable counts, also when its type is only a limit such as `AbstractVector{Int}`.
"""
function is_open_list(c::Conversion, x, takes_each::Bool)
    x isa Symbol || return get_head(x) === :.
    argument = find_argument(c, x)
    argument === nothing && return takes_each && haskey(c.locals, x)
    get_head(argument) === :(::) || return argument isa Symbol
    get_head(argument.args[end]) === :curly && !takes_each && return false
    type = compute_type(c, argument.args[end])
    return !(type isa Type && isconcretetype(type))
end

"""
The code of the list in `list...`. In the older form, a loop fills a list with the values of a rule first. When only its values count, as in a tuple
and in a call, the type of this list has no effect.
"""
function make_part_list(c::Conversion, x, is_hidden::Bool)
    keeps_rule(c, x) && return Expr(:kept_rule, x)
    get_head(x) === :generator || return x
    list = Expr(:comprehension, x)
    return is_hidden ? Expr(:hidden_list, list) : list
end

"`T[a; b]`: each part that is a list gives its items."
function write_joined_list!(c::Conversion, type, parts)
    texts = write_values!(c, parts)
    list = keep_value!(c, string(write_type!(c, type), "[]"))
    foreach(text -> write_line!(c, string("append_part!(", list, ", ", text, ")")), texts)
    return list
end

"""
The text `[value for a in items if test]` of the list `x` from a rule, or `[value for a in x, b in y]` of a matrix when the library has matrices. It is `nothing`
when only a loop says what Julia computes: for a type that only the run knows, and for a part that needs lines of its own.
"""
function write_rule_list!(c::Conversion, x::Expr, fit_value::Function)
    is_typed = x.head === :typed_comprehension
    (any(in(c.forms), (LOOP_LISTS, OLDER_FORMS, OPEN_RULE_LIST, :by_index)) || is_typed && names_type_variable(c, x.args[1])) && return nothing
    rule = write_whole_rule!(c, x.args[end], fit_value; takes_grid = has_matrix_form(c))
    return rule === nothing ? nothing : string(is_typed ? write_type!(c, x.args[1]) : "", "[", rule, "]")
end

"""
Whether the rule `x` stays a rule, as in `sum(a.size for a in items)` and `return (a.size for a in items)`. Leia computes its values one after the other, as Julia does, when the
library has such a rule.
"""
keeps_rule(c::Conversion, x) = get_head(x) in (:generator, :flatten) && "Generator(Any,Any)" in c.names.library.operations &&
    !any(in(c.forms), (LOOP_LISTS, OLDER_FORMS, OPEN_RULE_LIST, :by_index))

"The text `(value for a in items if test)` of the rule `x`, or the text of a list for a rule that [`write_rule!`](@ref) has no text for."
function write_kept_rule!(c::Conversion, x::Expr)
    rule = write_whole_rule!(c, x, identity)
    return rule === nothing ? write_comprehension!(c, x) : string("(", rule, ")")
end

"The text `value for a in items if test` of a rule, or `nothing` for one that needs a loop of its own."
function write_whole_rule!(c::Conversion, x::Expr, fit_value::Function; takes_grid::Bool = false)
    reasons, count = copy(c.reasons), c.temporary_count
    rule, lines = capture_lines!(() -> write_rule!(c, x, fit_value; takes_grid), c)
    rule !== nothing && isempty(lines) && return string(rule[1], rule[2])
    merge!(empty!(c.reasons), reasons)
    c.temporary_count = count
    return nothing
end

"""
The value and the loops of a rule, such as `("a.size", " for a in items if a.is_open")`, or `nothing` for a rule that needs a loop of its own. With `takes_grid`, the rule can
have two loops with a `,` between them.
"""
function write_rule!(c::Conversion, generator::Expr, fit_value::Function; takes_grid::Bool = false)
    is_flat = generator.head === :flatten
    is_flat && (generator = generator.args[1])
    value, parts = generator.args[1], generator.args[2:end]
    has_test = get_head(parts[1]) === :filter
    test = has_test ? parts[1].args[1] : nothing
    has_test && (parts = parts[1].args[2:end])
    is_flat == (get_head(value) in (:generator, :flatten)) && (length(parts) == 1 || length(parts) == 2 && takes_grid && !is_flat) || return nothing
    targets = Any[part.args[1] for part in parts]
    all(is_name_tree, targets) || return nothing
    lists = [write_iterated!(c, part.args[2]) for part in parts]           # the values of a loop behind a `,` do not see the variable of the other loop
    return write_in_scope!(c, :closure; arguments = reduce(vcat, map(find_target_names, targets))) do
        loop = string(" for ", join([string(write_names!(c, target), " in ", list) for (target, list) in zip(targets, lists)], ", "), has_test ? string(" if ", write_value!(c, test)) : "")
        is_flat || return (write_value!(c, fit_value(value)), loop)
        inner = write_rule!(c, value, fit_value)
        return inner === nothing ? nothing : (inner[1], string(loop, inner[2]))
    end
end

"Whether the code `x` of a type names a type variable of the method, whose value only the run knows."
names_type_variable(c::Conversion, x) = any(name -> haskey(c.type_variables, name), find_names(x))

"""
A list from a rule, whose older form is a loop that fills a list. The code can give the type of its values, and else
the inference of Julia knows it. When this type has values of many types, the list gets the type
of the values that it has, as in Julia. With `is_hidden`, only a function that goes through the
values sees the list, so its own type has no effect.

A rule can also be an argument, as in `make_table(size => 1 for size in sizes)`. In Julia it is no list and has no type for its
values, so the call gets a list with the type of its values also when the inference knows nothing. The list of a rule in brackets
needs the inference only when it is empty, and then an unknown type is an error.
"""
function write_comprehension!(c::Conversion, x::Expr; is_hidden::Bool = false)
    is_argument, has_shape = x.head in (:generator, :flatten), !is_hidden
    is_argument && (x = Expr(:comprehension, x))
    x.head === :typed_comprehension && gives_item_type(c, x.args[1]) &&
        return write_value!(c, Expr(:support, "make_list_of_type", x.args[1], Expr(:typed_comprehension, GlobalRef(Core, :Any), x.args[2:end]...)))
    generator = x.args[end]
    fit_text(value) = value isa Symbol && :whole_text in c.forms ? Expr(:whole_text, value) : make_whole_text(c, value, "this array")
    text = write_rule_list!(c, x, value -> x.head === :typed_comprehension && has_meaning(c, x.args[1], String) ? fit_text(value) : value)
    text === nothing || return text
    type, is_unknown, has_closures = nothing, false, false
    if x.head === :typed_comprehension
        element = write_type!(c, x.args[1])
    elseif x.head === :comprehension
        type = find_element_type(c.names, get_inner_generator(generator))
        has_closures = has_closure_type(type)
        (type === Union{} || has_closures) && (type = nothing)
        is_unknown = !is_hidden && type === nothing && !has_closures && has_support(c, "narrow_filled_list")
        is_argument && has_closures && (is_hidden = true)
        is_unknown && (type = Any)
        # A list whose item type has no text in Leia, or whose items Leia refused for this type, takes each value first.
        type === nothing || (OPEN_RULE_LIST in c.forms || !has_type_text(c, widen_limits(type))) && (is_hidden || has_support(c, "narrow_list")) && (type = Any)
        type === nothing || (element = write_type_value!(c, widen_limits(type)))
    end
    if is_hidden && type === nothing        # nothing sees the type of this list
        type = Any
        element = "Any"
    end
    is_known = x.head === :typed_comprehension || type !== nothing
    is_exact = is_hidden || x.head === :typed_comprehension || isconcretetype(type)
    (is_known && (is_exact || has_support(c, "narrow_list"))) || return write_missing_comprehension!(c, x)
    list = make_variable!(c)
    # The loop below gives a variable of the rule its name in Leia, so an item that is a variable becomes a whole text there.
    fit_value(value) = x.head !== :typed_comprehension ? (type === String ? fit_text(value) : value) : has_meaning(c, x.args[1], String) ? fit_text(value) : value
    body = write_generator_loop(value -> Expr(:call, GlobalRef(Base, :push!), list, fit_value(value)), generator; has_shape)
    body === nothing && return write_missing_comprehension!(c, x)
    write_line!(c, string(c.locals[list], " = ", element, "[]"))
    write_statement!(c, body, nothing)
    return is_exact ? c.locals[list] : string(is_unknown && !is_argument ? "narrow_filled_list(" : "narrow_list(", c.locals[list], ")")
end

"Whether the code `type` is a type such as `Pair{A,B}`."
names_pair_type(c::Conversion, type) = get_head(type) === :curly && length(type.args) == 3 && has_meaning(c, type.args[1], Pair)

"""
The arguments of a call of the library function `value`. A type in the place of a function, as in `sum(Float64, items)`, becomes the closure
`item -> Float64(item)`, because Leia calls no type that only the run knows.
"""
function write_out_called_type(c::Conversion, value, arguments)
    place = OLDER_FORMS in c.forms && haskey(CALLING_FUNCTIONS, value) ? findfirst(argument -> !(get_head(argument) in (:parameters, :kw)), arguments) : nothing
    place !== nothing && is_type_name(c, arguments[place]) && !any(argument -> get_head(argument) === :..., arguments) || return arguments
    given = count(argument -> !(get_head(argument) in (:parameters, :kw)), arguments) - 1
    names = [gensym("item") for _ in 1:(CALLING_FUNCTIONS[value] == -1 ? given : CALLING_FUNCTIONS[value])]
    return Any[arguments[1:place-1]; Expr(:->, Expr(:tuple, names...), Expr(:call, arguments[place], names...)); arguments[place+1:end]]
end

"""
Why no method takes a call of the function or the type `callee` of the program with these arguments, or `nothing` when one can take it. Julia answers for
the count of the values, and then for their types. The type of a literal is sure, and so is the one that the inference finds for a call of a type, such as
`Val(name)`. Each other value can have each type, so a call stays as it is when only the run knows more. An answer of Leia says when the program lacks the methods that Julia has.
"""
function find_missing_cause(c::Conversion, @nospecialize(callee), arguments)
    is_braced = get_head(callee) === :curly
    meaning = find_global(c, is_braced ? callee.args[1] : callee)
    meaning !== nothing && meaning.value isa Union{Function, Type} && is_own_thing(c.names, meaning.thing) || return nothing
    is_asked = any(form -> startswith(string(form), string(make_empty_function_form(""))), c.forms)
    is_asked && make_empty_function_form(get_name(c.names, meaning.thing)) in c.forms && return "the program has no method of it"
    # Julia does not know a method of the converter, and a replacement can have other arguments.
    (meaning.thing in c.names.changed_functions || haskey(LANGUAGE_METHOD_THINGS, meaning.thing)) && return nothing
    # A test of an exception gives its values through `open_value`, which changes no value.
    is_open_value(x) = get_head(x) === :support && length(x.args) == 2 && x.args[1] == "open_value"
    values = Any[is_open_value(argument) ? argument.args[2] : argument for argument in arguments if !(get_head(argument) in (:parameters, :kw))]
    any(value -> get_head(value) in (:..., :support), values) && return nothing
    called = is_braced ? compute_type(c, callee) : meaning.value
    called isa Union{Function, Type} || return nothing
    taken = find_taken_calls(c, called, Any[Any for _ in values])
    taken === :none && return isempty(Base.invokelatest(methods, meaning.value)) ? "Julia has no method of it" : string("Julia has no method of it for this count of values: ", length(values))
    types = taken === :some ? Any[find_sure_type(c, value) for value in values] : Any[]
    all(type -> type === Any, types) || Union{} in types || find_taken_calls(c, called, types) !== :none || return "Julia has no method of it for these types of values"
    return nothing
end

"The type of the value of the code `x` when Julia knows it before the run: the type of a literal, or that of a call of a type. It is `Any` for each other code."
function find_sure_type(c::Conversion, @nospecialize(x))
    x isa Union{Number, String, Char, Nothing} && return typeof(x)
    called = get_head(x) === :call ? find_global(c, x.args[1]) : nothing
    return called !== nothing && called.value isa Type ? something(infer_call_type(c, x), Any) : Any
end

"""
Which calls of `called` with values of the types `types` a method of Julia takes: `:each`, `:some` or `:none`. A type parameter of the definition stands for
each type. No method changes while the converter works, so Julia answers each question one time.
"""
function find_taken_calls(c::Conversion, @nospecialize(called), types::Vector{Any})
    question = Tuple{Core.Typeof(called), types...}
    for variable in values(c.type_variables)
        question = UnionAll(variable, question)
    end
    Base.has_free_typevars(question) && return :some
    haskey(c.names.taken_calls, question) && return c.names.taken_calls[question]
    found = Base._methods_by_ftype(question, -1, Base.get_world_counter())
    return c.names.taken_calls[question] = isempty(found) ? :none : any(method -> method.fully_covers, found) ? :each : :some
end

"""
The text of a call of `callee` that no method takes, or `nothing` for each other call. Leia refuses such a call before the run. So the text gives the function and the
values to `call_in_run`, which makes the call. The values get their value first, and then the call throws a `MethodError` with this function and these
values, as in Julia. The report has each such call with its cause.
"""
function write_missing_call!(c::Conversion, @nospecialize(callee), arguments)
    has_support(c, "call_in_run") || return nothing
    cause = find_missing_cause(c, callee, arguments)
    cause === nothing && return nothing
    is_keyword(argument) = get_head(argument) in (:parameters, :kw)
    is_type = get_head(callee) === :curly || find_global(c, callee).value isa Type
    # A type that no call can make a value of needs no method for its values.
    name = is_type ? name_types_only!(() -> write_value!(c, callee), c, LISTED_TYPE) : write_value!(c, callee)
    is_type && has_open_part(name) && add_reason!(c, :type_as_value)
    text = write_value!(c, Expr(:support, "call_in_run", Expr(:support_name, name), Expr(:tuple, filter(!is_keyword, arguments)...), filter(is_keyword, arguments)...))
    # One text can have two causes, and the order of the definitions must not choose between them.
    mergewith!(min, c.names.missing_calls, Dict(text => cause))
    return text
end

"""
The code `String(x)` for a value `x` that a message of Leia named at the place `place`, or `x` for each other value. `Symbol` also takes a
character in Julia, so its value gets `string(x)`, and so does a character for `parse`. Julia changes a part
of a text into a `String` at a place such as `tryparse(Int, strip(text))` and `lines[1] = strip(text)`, and Leia does not. The message
gives a variable and a call their name, and it calls a part such as `parts[1]` "the value". [`make_text_form`](@ref) has the places.
For a conditional, the message names the value of one of its branches.
"""
function make_whole_text(c::Conversion, x, place)
    head = get_head(x)
    if head in (:if, :elseif, :block) && !isempty(x.args)
        # The values of a conditional stand behind its condition, and the value of a block is its last part.
        first_place = head === :block ? lastindex(x.args) : 2
        parts = Any[index < first_place ? part : make_whole_text(c, part, place) for (index, part) in enumerate(x.args)]
        return all(((old, new),) -> old === new, zip(x.args, parts)) ? x : Expr(head, parts...)
    end
    meaning = head === :call ? find_global(c, x.args[1]) : nothing
    name = x isa Symbol ? get(c.locals, x, "") : head in (:ref, :.) ? "the value" : meaning === nothing ? "" :
        is_own_thing(c.names, meaning.thing) ? get_name(c.names, meaning.thing) : string(meaning.thing[2])
    isempty(name) && return x
    make_text_form(name, name_character_place(place)) in c.forms && return Expr(:call, GlobalRef(Base, :string), x)
    return make_text_form(name, place) in c.forms ? Expr(:call, place == "Symbol" ? GlobalRef(Base, :string) : GlobalRef(Core, :String), x) : x
end

"The arguments of a call with [`make_whole_text`](@ref) for each value."
make_whole_texts(c::Conversion, arguments, place) =
    Any[get_head(x) === :kw ? Expr(:kw, x.args[1], make_whole_text(c, x.args[2], place)) : make_whole_text(c, x, place) for x in arguments]

"The place of [`make_text_form`](@ref) for the arguments of the constructor `callee`, or `nothing` for another function."
function find_text_place(c::Conversion, callee)
    meaning = find_global(c, get_head(callee) === :curly ? callee.args[1] : callee)
    meaning !== nothing && meaning.kind in (:type, :type_value) || return nothing
    return meaning.value === Symbol ? "Symbol" : is_own_thing(c.names, meaning.thing) ? "a field" : nothing
end

"""
Refuse a change of the place `x`, such as `TABLE`, `TABLE[1]` or `TABLE[1].name`, when `TABLE` is a constant with a computed value.
Nothing can change such a value in Leia, and the run ends there. A constant of `start_constants` can change.
"""
function check_changed_place!(c::Conversion, x)
    meaning = find_global(c, x)
    if meaning !== nothing
        meaning.thing in c.names.computed_constants && !is_constant_function(c.names, meaning.thing) && add_reason!(c, :changed_constant, meaning.thing[2])
    elseif get_head(x) in (:ref, :.)
        check_changed_place!(c, x.args[1])
    end
    return nothing
end

"The same for the value that a call changes: a function whose name ends with `!` changes its first value, or the one behind a rule."
function check_changed_value!(c::Conversion, callee, arguments)
    has_meaning(c, callee, !) && return nothing             # `!TABLE[1]` only reads
    values = filter(x -> !(get_head(x) in (:parameters, :kw)), arguments)
    place = any(value -> has_meaning(c, callee, value), (filter!, map!)) ? 2 : 1
    endswith(string(callee), '!') && length(values) >= place && check_changed_place!(c, values[place])
    return nothing
end

"The generator with the value, inside those of `value for a in x for b in y`."
get_inner_generator(x) = get_head(x) === :flatten || get_head(x.args[1]) === :generator ? get_inner_generator(x.args[1]) : x

"""
The loop that runs the code `use(value)` for each value of a generator. The first variable of `value for a in x, b in y` changes fastest, so its loop is
the inner one. It reads its list again for each value of the other variable, so the list must be a variable or a range that changes nothing. Without a
condition, such a rule in brackets gives a matrix. With `has_shape`, the use needs this matrix, and the result is `nothing`.
"""
function write_generator_loop(use::Function, generator; has_shape::Bool = false)
    get_head(generator) === :flatten && return write_generator_loop(use, generator.args[1])
    value, parts = generator.args[1], generator.args[2:end]
    has_condition = get_head(parts[1]) === :filter
    has_condition && (value_condition = parts[1].args[1]; parts = parts[1].args[2:end])
    is_read_again(part) = part.args[2] isa Symbol || get_head(part.args[2]) === :call && part.args[2].args[1] === :(:) && !any(name -> endswith(string(name), "!"), find_names(part.args[2]))
    length(parts) == 1 || (has_condition || !has_shape) && all(is_read_again, parts[1:end-1]) || return nothing
    body = get_head(value) in (:generator, :flatten) ? write_generator_loop(use, value) : use(value)
    body === nothing && return nothing
    has_condition && (body = Expr(:if, value_condition, Expr(:block, body)))
    return foldl((inner, part) -> Expr(:for, part, Expr(:block, inner)), parts; init = body)
end

function write_missing_comprehension!(c::Conversion, x::Expr)
    add_reason!(c, :comprehension)
    names = find_scope_names(x; is_deep = true).assigned
    visit(part) = get_head(part) in (:comprehension, :generator, :flatten, :filter) ? foreach(visit, part.args) :
        get_head(part) === :typed_comprehension ? (write_type!(c, part.args[1]); foreach(visit, part.args[2:end])) :
        get_head(part) === :(=) ? write_iterated!(c, part.args[2]) : write_value!(c, part)
    capture_lines!(() -> write_in_scope!(() -> visit(x), c, :closure; arguments = names), c)
    return "[value for value in values]"
end

"The text of the values of a loop: a range, the places of an array, or a list."
function write_iterated!(c::Conversion, x)
    is_range = get_head(x) === :call && is_colon(c, x.args[1]) && length(x.args) in (3, 4)
    is_places = get_head(x) === :call && length(x.args) == 2 && has_meaning(c, x.args[1], eachindex)
    is_places && return string(can_be_tuple(c, x.args[2]) ? "list_tuple_places(" : gives_text_places(c) ? "list_places(" : "eachindex(", write_value!(c, x.args[2]), ")")
    # Without the iterator of the library, the loop reads a copy, so a loop that changes its list would see the old values.
    is_backwards = !("reverse_iterator" in c.names.library.names) && get_head(x) === :call && length(x.args) == 2 && has_meaning(c, x.args[1], Iterators.reverse)
    is_backwards && return write_value!(c, Expr(:call, GlobalRef(Base, :reverse), x.args[2]))
    joined = write_joined_lists!(c, x)
    joined === nothing || return joined
    if gives_open_names(c, x)
        names = make_variable!(c)
        write_statement!(c, Expr(:(=), names, x), nothing)
        return write_value!(c, names)
    end
    return is_range ? write_range!(c, x.args[2:end]) : write_value!(c, x)
end

"""
Whether `x` is `fieldnames(typeof(value))` with a value that can be a tuple. The names of its parts are numbers. A loop directly over the
names takes only symbols, and a loop over a variable takes both.
"""
gives_open_names(c::Conversion, x) = OLDER_FORMS in c.forms && get_head(x) === :call && length(x.args) == 2 && has_meaning(c, x.args[1], fieldnames) && get_head(x.args[2]) === :call &&
    length(x.args[2].args) == 2 && has_meaning(c, x.args[2].args[1], typeof) && is_open_list(c, x.args[2].args[2], true)

"Whether `x` is the `:` of a range. Inside a macro, it has the name of a module, as each other global name."
is_colon(c::Conversion, x) = x === :(:) || x isa Union{Expr, GlobalRef} && has_meaning(c, x, Colon())

"The text of the count of a new array. A list of one number gives a value with an open type the type `Int`."
write_count!(c::Conversion, x) = x isa Int || !(:exact_count in c.forms) ? write_value!(c, x) : string("Int[", write_value!(c, x), "][1]")

"The text `a:b` or `a:step:b`. An `end` in an index belongs to the list of this index, so it stays outside of other brackets."
function write_range!(c::Conversion, parts)
    write_end(value, text) = value isa Int || !(:exact_range in c.forms) || mentions_name(value, (:end, :begin)) ? text : string("Int[", text, "][1]")
    return join(map(write_end, parts, write_values!(c, parts)), ":")
end

"The code of `@something a b`: the first value that is not `nothing`. It computes a value only when each one before it is `nothing`."
function make_first_something(c::Conversion, arguments)
    something_call(value) = Expr(:call, GlobalRef(Base, :something), value)
    length(arguments) == 1 && return something_call(arguments[1])
    variable = make_variable!(c)
    return Expr(:block, Expr(:(=), variable, arguments[1]),
        Expr(:if, Expr(:call, :(===), variable, nothing), make_first_something(c, arguments[2:end]), something_call(variable)))
end

"The code of `@elapsed code`: the code between two questions for the time. The value is a number of seconds."
function make_timed_code(c::Conversion, code)
    start = make_variable!(c)
    nanoseconds = Expr(:call, GlobalRef(Base, :-), Expr(:call, GlobalRef(Base, :time_ns)), start)
    return Expr(:block, Expr(:(=), start, Expr(:call, GlobalRef(Base, :time_ns))), code, Expr(:call, GlobalRef(Base, :/), Expr(:call, GlobalRef(Core, :Float64), nanoseconds), 1.0e9))
end

"""
The arguments of a call after its `;`, where a rule over written names, such as `(name => find(name) for name in (:first, :last))...`,
becomes one keyword for each name: `first = find(:first), last = find(:last)`. Each other argument stays as it is.
"""
write_out_keywords(x) = get_head(x) !== :parameters ? x : Expr(:parameters, (keyword for argument in x.args for keyword in list_rule_keywords(argument))...)

function list_rule_keywords(x)
    get_head(x) === :... && is_simple_generator(x.args[1]) || return Any[x]
    pair, loop = x.args[1].args
    name, names = loop.args
    is_name(part) = part isa QuoteNode && part.value isa Symbol
    is_pair(pair) && name isa Symbol && pair.args[2] === name && get_head(names) in (:tuple, :vect) && all(is_name, names.args) && allunique(names.args) || return Any[x]
    return Any[Expr(:kw, part.value, Expr(:let, Expr(:(=), name, part), Expr(:block, pair.args[3]))) for part in names.args]
end

function write_call!(c::Conversion, x::Expr)::String
    callee = x.args[1]
    arguments = Any[argument for argument in x.args[2:end] if !(argument isa LineNumberNode)]
    runtime_answer = find_runtime_answer(callee, arguments)
    runtime_answer === nothing || return runtime_answer
    spawned_task = write_spawned_task!(c, x)
    spawned_task === nothing || return spawned_task
    emptied_place = make_emptied_place(callee, arguments)
    emptied_place === nothing || return write_value!(c, emptied_place)
    package_answer = find_package_answer(c, callee, arguments)
    package_answer === nothing || return package_answer
    version_text = find_version_text(c, callee, arguments)
    version_text === nothing || return write_value!(c, version_text)
    foreign_call = read_foreign_call(c, callee, arguments)
    foreign_call === nothing || return write_foreign_call!(c, foreign_call)
    callee isa UnexpandedMacro && return add_form!(c, :unexpanded_macro, "@macro_call()", detail = callee.name)
    arguments = Any[keeps_rule(c, argument) ? Expr(:kept_rule, argument) : write_out_keywords(argument) for argument in arguments]
    if callee isa LibraryMacro
        callee.name === Symbol("@__DIR__") && x.args[2] isa LineNumberNode && return write_value!(c, dirname(abspath(string(x.args[2].file))))
        view_call = make_view_call(c, callee, arguments)
        view_call === nothing || return write_value!(c, view_call)
        if length(arguments) == 1 && get_head(arguments[1]) === :call
            # Each call of Leia runs the newest code, so `invokelatest` is only a call.
            callee.name === Symbol("@invokelatest") && return write_value!(c, arguments[1])
            callee.name === Symbol("@invoke") && return write_invoke!(c, arguments[1].args[1], split_typed_arguments(arguments[1].args[2:end])...)
        end
        # Leia refuses a list with one value of an open type, so its checker asks before the run what `@inferred` asks in the run.
        callee.name === Symbol("@inferred") && length(arguments) == 1 && return string("[", write_value!(c, arguments[1]), "][1]")
        if callee.name === Symbol("@assert") && length(arguments) in 1:2 && has_support(c, "AssertionError")
            return write_assertion!(c, arguments[1], length(arguments) == 2 ? arguments[2] : nothing)
        end
        callee.name === Symbol("@v_str") && length(arguments) == 1 && find_library_type(c.names, VersionNumber) !== nothing && return write_version!(c, VersionNumber(arguments[1]))
        callee.name === Symbol("@something") && !isempty(arguments) && return write_value!(c, make_first_something(c, arguments))
        callee.name === Symbol("@elapsed") && length(arguments) == 1 && return write_value!(c, make_timed_code(c, arguments[1]))
        callee.name in LOG_MACROS && return "nothing"
        callee.name === LOG_CHECK_MACRO && popfirst!(arguments)         # the place of the code
        callee.name === Symbol("@cmd") && find_library_type(c.names, Cmd) !== nothing && return write_command!(c, arguments)
        pattern = get(PATTERN_MACROS, callee.name, nothing)
        pattern === nothing || find_library_type(c.names, pattern) === nothing ||
            return string(find_library_type(c.names, pattern), "(", join((write_text!(c, text) for text in arguments), ", "), ")")
        kind = get(MACRO_REASONS, callee.name, :library_macro)
        add_reason!(c, kind, callee.name)
        kind in (:regular_expression, :c_call) || callee.name in (Symbol("@b_str"), Symbol("@v_str"), Symbol("@big_str")) || foreach(argument -> write_hidden!(c, argument), arguments)
        return "@macro_call()"
    end
    if is_colon(c, callee)
        has_ranges = find_library_type(c.names, UnitRange) !== nothing && length(arguments) in (2, 3)
        return has_ranges ? string("(", write_range!(c, arguments), ")") : add_form!(c, :range, "(1:2)", arguments...)
    end
    callee isa Symbol && startswith(string(callee), ".") && callee !== :.. && callee !== :(...) && Base.isoperator(callee) && return write_point_call!(c, GlobalRef(Base, Symbol(string(callee)[2:end])), arguments)
    callee === :ccall && return add_form!(c, :c_call, "@ccall f()::Cint", detail = "ccall")
    callee === :new && !haskey(c.locals, :new) && return write_new!(c, "new", arguments)
    get_head(callee) === :curly && callee.args[1] === :new && return write_new!(c, string("new{", join((write_new_type!(c, part) for part in callee.args[2:end]), ","), "}"), arguments)
    check_changed_value!(c, callee, arguments)
    missing_call = write_missing_call!(c, callee, arguments)
    missing_call === nothing || return missing_call
    place = find_text_place(c, callee)
    place === nothing || (arguments = make_whole_texts(c, arguments, place))
    named = find_named_parts(c, callee, arguments)
    named === nothing || return write_value!(c, named)
    open_named = write_open_named_parts!(c, callee, arguments)
    open_named === nothing || return open_named
    counted = :counted_call in c.forms ? make_counted_call(c, callee, arguments) : nothing
    counted === nothing || return write_value!(c, counted)
    lacking = make_lacking_call(c, callee, arguments)
    lacking === nothing || return write_value!(c, lacking)
    if get_head(callee) === :curly
        # Only the run knows some types, such as `K{typeof(value)}`.
        is_open = mentions_name(callee, keys(c.locals)) || any(part -> is_open_part(c, part), callee.args[2:end])
        filled = is_open ? nothing : write_dictionary(c, compute_type(c, callee), callee, arguments)
        filled === nothing || return write_value!(c, filled)
        is_open || (arguments = make_set_items(compute_type(c, callee), arguments))
        # Leia takes no name of the program inside of the braces of `Vector{Place}(undef, 1)`.
        named_type = length(arguments) in (2, 3) && arguments[1] === :undef ? nothing : callee
        type = is_open ? write_type!(c, callee) : write_constructor!(c, compute_type(c, callee), arguments, named_type)
        startswith(type, "Vector{") && length(arguments) == 2 && arguments[1] === :undef && return string(type, "(undef, ", write_count!(c, arguments[2]), ")")
        startswith(type, "Matrix{") && length(arguments) == 3 && arguments[1] === :undef && return string(type, "(undef, ", join([write_count!(c, count) for count in arguments[2:3]], ", "), ")")
        # A type that only the run knows stays in the braces, as in the source.
        startswith(type, "Vector{") && isempty(arguments) && return is_open ? string(type, "()") : string(chop(type, head = 7, tail = 1), "[]")
        if startswith(type, "Vector{") && length(arguments) == 1 && !(get_head(arguments[1]) in (:..., :parameters, :kw))
            # The bytes of a text are not its characters, and only the run can know that the value is a text.
            is_bytes = type == "Vector{UInt8}" && has_support(c, "list_bytes") && !(get_head(arguments[1]) === :call && has_meaning(c, arguments[1].args[1], codeunits))
            return write_value!(c, is_bytes ? Expr(:support, "list_bytes", arguments[1]) : Expr(:call, GlobalRef(Base, :collect), callee.args[2], arguments[1]))
        end
        startswith(type, "Vector{") && add_reason!(c, :library_function, "Vector{T}")
        # Julia lets a `Ref{Any}()` have no value until the first write. Leia has no such `Ref`, so `nothing` stands there.
        isempty(arguments) && type == "Ref{Any}" && return "Ref{Any}(nothing)"
        mentions_name(callee, keys(c.locals)) || (arguments = name_braced_types(c, callee, arguments))
        return string(type, "(", write_arguments!(c, arguments), ")")
    end
    if callee isa Symbol && !haskey(c.locals, callee) && haskey(c.type_variables, callee)
        return string(make_plain_name(callee), "(", write_arguments!(c, arguments), ")")
    end
    # Julia reads the function first, so the arguments have no effect.
    is_unknown_name(c, callee) && return write_value!(c, callee)
    meaning = find_global(c, callee)
    if meaning === nothing
        return write_value_call!(c, callee, arguments)
    end
    kind, thing = meaning.kind, meaning.thing
    # A declaration of C gives its arguments to C as they are, so it takes an array for the address of its values.
    kind === :function && is_foreign_module(c.names.rules, thing[1]) && (arguments = Any[use_whole_array(c, argument) for argument in arguments])
    computed = compute_named_type(c, meaning, x)
    computed === nothing || return write_type_value!(c, computed)
    listed = compute_named_list(c, meaning, x)
    listed === nothing || return write_value!(c, listed)
    # No form for a function of Julia fits here, because the call must reach the methods of the program.
    thing in c.names.own_things && return write_own_call!(c, meaning, arguments, x)
    if meaning.value === Base.invokelatest && (OLDER_FORMS in c.forms || !("invokelatest" in c.names.library.names) || calls_with_format(c, arguments))
        # Each call of Leia runs the newest code, so a library without `invokelatest` needs only the call itself. So does a call that gets another form.
        values = filter(!is_options, arguments)
        return write_value!(c, Expr(:call, values[1], filter(is_options, arguments)..., values[2:end]...))
    elseif meaning.value === invoke
        # The keywords after the `;` stand before the other arguments in the code of Julia.
        values = filter(!is_options, arguments)
        length(values) >= 2 && get_head(values[2]) === :curly && return write_invoke!(c, values[1], values[2].args[2:end], [filter(is_options, arguments); values[3:end]])
    end
    # `missing == 1` is `missing` in Julia. The support type has no such methods, so only the program itself and `===` can take the value.
    if kind === :function && !is_own_thing(c.names, thing) && !(meaning.value in MARK_FUNCTIONS) && any(argument -> has_meaning(c, argument, missing), arguments)
        add_reason!(c, :other_form, "a function of Julia with `missing`")
    end
    if meaning.value === ifelse && length(arguments) == 3 && !any(argument -> get_head(argument) in (:parameters, :kw, :...), arguments)
        return write_selection!(c, arguments)
    end
    if meaning.value === MIME && length(arguments) == 1 && !(get_head(arguments[1]) in (:parameters, :kw, :...))
        return string("Val(", write_value!(c, Expr(:call, GlobalRef(Core, :Symbol), arguments[1])), ")")
    end
    formatted = make_formatted_call(c, meaning.value, arguments)
    formatted === nothing || return write_value!(c, formatted)
    if meaning.value === getindex && !isempty(arguments) && all(argument -> !(get_head(argument) in (:parameters, :kw, :...)), arguments)
        return write_value!(c, Expr(:ref, arguments...))
    end
    if meaning.value === sizeof && length(arguments) == 1 && !mentions_name(arguments[1], keys(c.locals))
        type = compute_type(c, arguments[1])
        type isa DataType && isbitstype(type) && return string(sizeof(type))
    end
    if meaning.value === Tuple && length(arguments) == 1 && !(get_head(arguments[1]) in (:..., :parameters, :kw))
        OLDER_FORMS in c.forms && return write_value!(c, make_tuple_code(arguments[1]))
        return string("Tuple(", write_arguments!(c, arguments), ")")
    end
    if meaning.value === Symbol && OLDER_FORMS in c.forms && (length(arguments) != 1 || arguments[1] isa Char || get_head(arguments[1]) === :call && has_meaning(c, arguments[1].args[1], Char))
        return string("Symbol(string(", write_arguments!(c, arguments), "))")
    end
    # A copy of a list that has no name is the same for the program.
    if OLDER_FORMS in c.forms && meaning.value === String && length(arguments) == 1 && (get_head(arguments[1]) in (:comprehension, :typed_comprehension) || get_head(arguments[1]) === :ref && is_type_name(c, arguments[1].args[1]))
        return string("String(copy(", write_value!(c, arguments[1]), "))")
    end
    # For a list with a name, an answer of Leia asks for a function that also empties the list.
    if meaning.value === String && length(arguments) == 1 && :emptied_list in c.forms && !(arguments[1] isa String) && has_support(c, "take_text!")
        return write_value!(c, Expr(:support, "take_text!", arguments[1]))
    end
    if meaning.value === String && length(arguments) == 1 && get_head(arguments[1]) === :vect && all(item -> item isa Char, arguments[1].args)
        return string("string(", write_arguments!(c, arguments[1].args), ")")
    end
    if meaning.value === String && (length(arguments) != 1 || get_head(arguments[1]) in (:parameters, :kw, :...))
        return add_form!(c, :library_function, "String(value)", arguments...; detail = "String")
    end
    if meaning.value === IOContext
        # The language itself reads the pairs of an `IOContext`, also without the pairs of its library.
        arguments = Any[is_pair(argument) ? Expr(:written_pair, argument.args[2:3]...) : argument for argument in arguments]
    elseif is_pair(x) && find_library_type(c.names, Pair) !== nothing
        return write_value!(c, Expr(:written_pair, arguments...))
    end
    if meaning.value === Bool && length(arguments) == 1 && !(get_head(arguments[1]) in (:parameters, :kw, :...)) && has_support(c, "convert_to_bool")
        return write_value!(c, Expr(:support, "convert_to_bool", arguments[1]))
    end
    if kind === :type || kind === :type_value
        own_call = make_language_method_call(c, meaning.value, arguments)
        own_call === nothing || return write_value!(c, own_call)
        # The name of a list type, such as `const Numbers = Vector{Int}`, makes the same lists as the type in braces.
        is_named_list(value) = value isa DataType && value <: Vector
        is_named_list(meaning.value) && return write_value!(c, Expr(:call, Expr(:curly, Vector, eltype(meaning.value)), arguments...))
        meaning.value === IOBuffer && (arguments = drop_size_hint(c, arguments))
        from_module = something(make_module_call(c, meaning.value, arguments), make_home_call(c, meaning.value, arguments), Some(nothing))
        from_module === nothing || return write_value!(c, from_module)
        filled = write_dictionary(c, meaning.value, callee, arguments)
        filled === nothing || return write_value!(c, filled)
        arguments = make_set_items(meaning.value, arguments)
        return string(write_constructor!(c, meaning.value, arguments, callee), "(", write_arguments!(c, name_tuple_types(c, meaning.value, arguments)), ")")
    end
    if kind !== :function
        return write_value_call!(c, callee, arguments)
    end
    is_own_thing(c.names, thing) && return write_own_call!(c, meaning, arguments, x)
    # `a % b` and `rem(a, b)` are one function with two names, and so are `a ÷ b` and `div(a, b)`.
    sign = callee isa GlobalRef ? callee.name : callee
    is_sign = sign in (:%, :÷) && length(arguments) == 2 && !(OLDER_FORMS in c.forms) && !any(part -> get_head(part) in (:..., :parameters, :kw) || is_type_name(c, part), arguments)
    is_sign && return string("(", join(write_values!(c, arguments), string(" ", sign, " ")), ")")
    return write_library_call!(c, meaning, arguments)
end

"The call of a function of the program."
function write_own_call!(c::Conversion, meaning::Meaning, arguments, x)
    add_need!(c, meaning.thing, count_values(arguments))
    any(argument -> is_type_name(c, argument), arguments) && add_given_structs!(c, x)
    return string(get_name(c.names, meaning.thing), "(", write_arguments!(c, name_tuple_types(c, meaning.value, arguments)), ")")
end

"""
The arguments of the constructor of a set, where `Set(name(item) for item in items)` takes the list of these values. `Set{T}`
converts each value, so the type of its list has no effect.
"""
function make_set_items(type, arguments)
    type isa Type && type <: Union{Set, Base.IdSet} && length(arguments) == 1 && get_head(arguments[1]) in (:generator, :flatten) || return arguments
    list = Expr(:comprehension, arguments[1])
    return Any[type isa DataType ? Expr(:hidden_list, list) : list]
end

"Whether the library makes a dictionary from `count` pairs side by side, such as `Dict{K,V}(first => 1, second => 2)`."
takes_pairs(library::LeiaLibrary, count::Int, name::String = "Dict") =
    haskey(library.functions, name) && (count == 1 ? [["Pair"]] : [["Pair"], ["Pair"], ["Pair..."]]) in library.functions[name].arguments

"Whether each key is a written value of one type, and each value too, as in `Dict(:up => \"Up\", :down => \"Down\")`."
function has_one_pair_type(pairs)
    find_type(x) = x isa Union{Number, String, Char} ? typeof(x) : x isa QuoteNode && x.value isa Symbol ? Symbol : nothing
    return all(place -> (types = unique(find_type(pair.args[place]) for pair in pairs); length(types) == 1 && types[1] !== nothing), (2, 3))
end

"""
The code that fills a dictionary from pairs, such as `Dict{K,V}(key => value)` and `Dict{K,V}(pairs...)`, from both side by side, or from a rule, such as
`Dict{K,V}(key => value for item in items)`. The result is `nothing` for another call. Without the
types in braces, the inference of Julia must know them, and only a rule has this form then.
"""
function write_dictionary(c::Conversion, type, callee, arguments)
    type isa Type && type <: Union{Dict, IdDict} && !isempty(arguments) || return nothing
    type === Dict && length(arguments) == 1 && get_head(arguments[1]) === :kept_rule && return name_pair_types(c, callee, arguments[1])
    is_new = !(OLDER_FORMS in c.forms) && all(is_pair, arguments)
    is_new && type isa DataType && takes_pairs(c.names.library, length(arguments), string(nameof(type))) && return nothing
    is_new && type === Dict && has_one_pair_type(arguments) && takes_pairs(c.names.library, length(arguments)) && return nothing
    type isa DataType && all(is_pair, arguments) && return write_filled_dictionary(callee, arguments)
    # The library takes pairs of different types in an `IdDict` as Julia does, and then the list of the pairs has no one type.
    is_new && type === IdDict && length(arguments) > 1 && takes_pairs(c.names.library, length(arguments), "IdDict") && return nothing
    # Without the types in braces, Leia takes them from a list of the pairs.
    type === Dict && length(arguments) > 1 && all(is_pair, arguments) && return Expr(:call, callee, Expr(:vect, arguments...))
    type === IdDict && length(arguments) > 1 && all(is_pair, arguments) && has_support(c, "make_identity_dictionary") &&
        return Expr(:support, "make_identity_dictionary", Expr(:vect, arguments...))
    # No call gets a list whose count only the run knows, and a library with a method for a tuple of pairs takes the list itself.
    type === Dict && length(arguments) == 1 && get_head(arguments[1]) === :... && has_library_method(c.names.library, "Dict", [["Tuple"]]) && return Expr(:call, callee, arguments[1].args[1])
    # Leia does not find a type parameter of the method in `Dict{K,V}(pairs...)`. A part that is no pair is an error in both forms.
    type isa DataType && type <: Dict && length(arguments) == 1 && get_head(arguments[1]) === :... && return Expr(:call, callee, arguments[1].args[1])
    is_joined = type isa DataType && any(is_pair, arguments) && all(argument -> is_pair(argument) || get_head(argument) === :..., arguments)
    is_joined && return write_joined_dictionary(callee, arguments)
    length(arguments) == 1 && get_head(arguments[1]) in (:generator, :flatten) || return nothing
    pair = get_inner_generator(arguments[1]).args[1]
    is_pair(pair) || return nothing
    if !(type isa DataType)
        rule = find_rule_type(c.names, get_inner_generator(arguments[1])); element = rule.element
        element isa DataType && element <: Pair && isconcretetype(element) && !has_closure_type(element) || return type === Dict ? write_open_dictionary(c, rule, arguments[1]) : nothing
        callee = Expr(:curly, callee, element.parameters...)
    end
    dictionary, key, value = gensym("dictionary"), gensym("key"), gensym("value")
    # A pair computes its key first.
    loop = write_generator_loop(arguments[1]) do pair
        Expr(:block, Expr(:(=), key, pair.args[2]), Expr(:(=), value, pair.args[3]), Expr(:(=), Expr(:ref, dictionary, key), value))
    end
    return loop === nothing ? nothing : Expr(:let, Expr(:(=), dictionary, Expr(:call, callee)), Expr(:block, loop, dictionary))
end

"""
`Dict{K,V}(rule)` for `Dict(rule)`, when the types of the pairs come from the argument of a closure, as in `map(page -> Dict(line => 1 for line in page.lines), pages)`.
Leia does not know this argument, and then an empty dictionary has the type `Dict{Any,Any}`. In Julia it has the types that the inference finds. The result is `nothing`
for each other rule.
"""
function name_pair_types(c::Conversion, callee, kept_rule)
    rule = find_rule_type(c.names, get_inner_generator(kept_rule.args[1])); element = rule.element
    rule.needs_item && element isa DataType && element <: Pair && isconcretetype(element) && !has_closure_type(element) || return nothing
    return Expr(:call, Expr(:curly, callee, element.parameters...), kept_rule)
end

"""
The code for `Dict(key => value for item in items)` when only the run knows the types of the pairs. `rule` is what the inference of
Julia finds for them. A dictionary with pairs takes its types from them, as in Julia. An empty one is a `Dict{Any,Any}` when the
inference finds no type of a pair in any run. When a run can find one, only a source of the type `Vector{Any}` gives this dictionary, and an
empty dictionary from another source is an error.
"""
function write_open_dictionary(c::Conversion, rule::RuleType, generator)
    has_support(c, "make_open_dictionary") || return nothing
    is_open = rule.is_settled && get_head(generator) === :generator && !(rule.element isa DataType) && rule.element !== Union{}
    keys, values = gensym("filled_keys"), gensym("filled_values")   # `keys` and `values` are functions of the language
    list = Expr(:ref, GlobalRef(Core, :Any))
    variables = Any[Expr(:(=), keys, list), Expr(:(=), values, list)]
    maker = Expr(:support, is_open ? "make_open_dictionary" : "make_filled_dictionary", keys, values)
    if !is_open && rule.is_open_for_any && has_support(c, "make_sourced_dictionary") && has_plain_source(generator)
        source = gensym("filled_source")
        pushfirst!(variables, Expr(:(=), source, generator.args[2].args[2]))
        generator = Expr(:generator, generator.args[1], Expr(:(=), generator.args[2].args[1], source))
        maker = Expr(:support, "make_sourced_dictionary", keys, values, source)
    end
    # A pair computes its key first.
    loop = write_generator_loop(generator) do pair
        Expr(:block, Expr(:call, GlobalRef(Base, :push!), keys, pair.args[2]), Expr(:call, GlobalRef(Base, :push!), values, pair.args[3]))
    end
    return loop === nothing ? nothing : Expr(:let, Expr(:block, variables...), Expr(:block, loop, maker))
end

"Whether `generator` has one loop without a condition, and reads its list from a variable, a field or a place. A call in the loop can have a form of its own."
has_plain_source(generator) = get_head(generator) === :generator && length(generator.args) == 2 && get_head(generator.args[2]) === :(=) &&
    (generator.args[2].args[2] isa Symbol || get_head(generator.args[2].args[2]) in (:., :ref))

"""
The code that computes the key and the value of each pair, and then fills a new dictionary, in the
order of Julia. It makes no pair, whose type can have parts that only the run knows.
"""
function write_filled_dictionary(callee, pairs)
    dictionary = gensym("dictionary"); lines = Any[]
    function compute_part!(part, label)
        part isa Union{Number, String, Char, QuoteNode} && return part
        name = gensym(label); push!(lines, Expr(:(=), name, part))
        return name
    end
    entries = [(compute_part!(pair.args[2], "key"), compute_part!(pair.args[3], "value")) for pair in pairs]
    writes = [Expr(:(=), Expr(:ref, dictionary, key), value) for (key, value) in entries]
    return Expr(:let, Expr(:block), Expr(:block, lines..., Expr(:(=), dictionary, Expr(:call, callee)), writes..., dictionary))
end

"""
The code that fills a new dictionary from pairs and from lists of pairs side by side, such as `Dict{K,V}(a => 1, (b => 2 for b in names)...)`,
or `nothing` for a rule whose loop the converter does not have.
"""
function write_joined_dictionary(callee, arguments)
    dictionary = gensym("dictionary")
    function write_entry(pair)
        is_pair(pair) || return Expr(:(=), Expr(:ref, dictionary, Expr(:call, GlobalRef(Base, :first), pair)), Expr(:call, GlobalRef(Base, :last), pair))
        key, value = gensym("key"), gensym("value")         # a pair computes its key first
        return Expr(:block, Expr(:(=), key, pair.args[2]), Expr(:(=), value, pair.args[3]), Expr(:(=), Expr(:ref, dictionary, key), value))
    end
    entry = gensym("entry")
    lines = map(arguments) do argument
        is_pair(argument) && return write_entry(argument)
        is_rule = get_head(argument.args[1]) in (:generator, :flatten)
        return is_rule ? write_generator_loop(pair -> is_pair(pair) ? write_entry(pair) : Expr(:block, Expr(:(=), entry, pair), write_entry(entry)), argument.args[1]) :
            Expr(:for, Expr(:(=), entry, argument.args[1]), Expr(:block, write_entry(entry)))
    end
    return nothing in lines ? nothing : Expr(:let, Expr(:(=), dictionary, Expr(:call, callee)), Expr(:block, lines..., dictionary))
end

"""
The code `(; a = x)` for `NamedTuple{(:a,)}((x,))`, which a macro writes, or `nothing` for a call where the names or the values do not stand in the code.
A macro can also put the type itself into its code. The code for `NamedTuple()` is `(;)`. With the types of the parts, as in
`NamedTuple{(:a,),Tuple{Int}}((x,))`, each value gets a `convert`, as in Julia.
"""
function find_named_parts(c::Conversion, callee, arguments)
    isempty(arguments) && has_meaning(c, callee, NamedTuple) && return OLDER_FORMS in c.forms ? Expr(:tuple, Expr(:parameters)) : nothing
    length(arguments) == 1 || return nothing
    is_written(x) = get_head(x) === :tuple && !any(part -> get_head(part) in (:parameters, :(=), :...), x.args)
    names, types = nothing, nothing
    if callee isa Type && callee <: NamedTuple
        names = first(Base.unwrap_unionall(callee).parameters)
    elseif get_head(callee) === :curly && has_meaning(c, callee.args[1], NamedTuple) && length(callee.args) == 2 && is_written(callee.args[2])
        parts = callee.args[2].args
        all(name -> name isa QuoteNode && name.value isa Symbol, parts) && (names = Tuple(name.value for name in parts))
    elseif get_head(callee) === :curly && has_meaning(c, callee.args[1], NamedTuple) && length(callee.args) == 3
        type = compute_type(c, callee)
        type isa DataType && type <: NamedTuple && isconcretetype(type) && ((names, types) = (fieldnames(type), fieldtypes(type)))
    end
    values = arguments[1]
    names isa Tuple && is_written(values) && length(names) == length(values.args) || return nothing
    parts = types === nothing ? values.args : [Expr(:call, GlobalRef(Base, :convert), type, value) for (type, value) in zip(types, values.args)]
    return Expr(:tuple, Expr(:parameters, (Expr(:kw, name, value) for (name, value) in zip(names, parts))...))
end

"The text of `NamedTuple{names}(values)`, where only the run knows the names or the values, or `nothing` for another call."
function write_open_named_parts!(c::Conversion, callee, arguments)
    get_head(callee) === :curly && length(callee.args) == 2 && has_meaning(c, callee.args[1], NamedTuple) || return nothing
    length(arguments) == 1 && !(get_head(arguments[1]) in (:..., :parameters, :kw)) || return nothing
    names, values = write_values!(c, Any[callee.args[2], arguments[1]])
    return string("NamedTuple{", names, "}(", values, ")")
end

"The type that a call makes a value of. The call needs a method of this type. The code `callee` of the type can be a name for it."
function write_constructor!(c::Conversion, value, arguments, callee = nothing)
    plain = Base.unwrap_unionall(value)
    thing = plain isa DataType ? (plain.name.module, plain.name.name) : nothing
    thing === nothing || !is_own_thing(c.names, thing) || add_need!(c, thing, count_values(arguments))
    name = find_constructor_name(c.names, value)
    name === nothing || return name
    if plain isa DataType && !(value <: Tuple)
        named = get_head(callee) === :curly ? (thing !== nothing && is_own_thing(c.names, thing) ? nothing : write_named_type!(c, callee)) : write_type_name!(c, callee)
        named === nothing || return named
    end
    # The library has `NTuple{4,UInt8}(items)`, and no other call of the type of a tuple.
    counted = get_head(callee) === :curly && has_meaning(c, callee.args[1], NTuple) ? write_named_type!(c, callee) : nothing
    counted === nothing || return counted
    value isa Type && value <: Tuple && add_reason!(c, :library_type, "Tuple(items)")      # Leia writes each tuple with its parts
    # A channel of `Nothing` takes only `nothing`, so an open one gives the same values.
    return write_called_type!(c, value === Channel{Nothing} ? Channel : value)
end

"""
The type that the call `x` of a type function of the program gives, or `nothing` for each other call.
A call that names a variable or a type parameter has its value only in a run.
"""
function compute_named_type(c::Conversion, meaning::Meaning, x::Expr)
    any(value -> value === meaning.value, c.names.rules.type_functions) || return nothing
    any(argument -> mentions_name(argument, keys(c.locals)) || mentions_name(argument, keys(c.type_variables)), x.args[2:end]) && return nothing
    value = compute_type(c, x)
    return value isa Type ? value : nothing
end

"The mark of a definition with the list of a list function that can have values of the program and not only types, or with a table of names."
const VALUE_LIST = :value_list

"""
The code of the list that the call `x` of a list function of the program gives, or `nothing` for each other call. A call that names
a variable or a type parameter has its value only in a run. A value of a package that is no part of the program is not in the list.
A part of the program can keep fewer values, and [`find_test_part`](TestPart.jl) says which.
"""
function compute_named_list(c::Conversion, meaning::Meaning, x::Expr)
    any(value -> value === meaning.value, c.names.rules.list_functions) || return nothing
    arguments = Any[find_global(c, argument) for argument in x.args[2:end]]
    all(argument -> argument !== nothing && argument.value isa Union{Function, Type}, arguments) || return nothing
    list = filter(item -> can_be_in_program(c.names, item), Base.invokelatest(meaning.value, (argument.value for argument in arguments)...))
    return make_value_code(filter(item -> keeps_listed_value!(c, item), list))
end

"""
Whether the list of a list function keeps `value`. A value with a type of the program in its type gives the definition with the list the
mark `VALUE_LIST`. A type is a value too, but it makes no other value, so each list keeps it.
"""
function keeps_listed_value!(c::Conversion, value)
    things = value isa Type ? Thing[] : collect_type_things!(Thing[], c.names, typeof(value))
    isempty(things) || push!(c.forms, VALUE_LIST)
    return keeps_listed_things!(c.names, things)
end

"Whether a list or a table of names keeps a value that needs each of the `things`. A thing stays until a part of the program leaves it out."
keeps_listed_things!(names::ProgramNames, things::Vector{Thing}) = all([get!(names.listed_things, thing, true) for thing in things])

"Add the types of the program in `type` to `things`: the type itself and each type in its braces, or the function of the type of a function."
function collect_type_things!(things::Vector{Thing}, names::ProgramNames, type)
    plain = Base.unwrap_unionall(type isa TypeVar ? type.ub : type)
    plain isa Union && foreach(member -> collect_type_things!(things, names, member), Base.uniontypes(plain))
    plain isa DataType || return things
    thing = is_function_type(plain) ? (parentmodule(plain.instance), nameof(plain.instance)) : (plain.name.module, plain.name.name)
    is_own_thing(names, thing) && !(thing in things) && push!(things, thing)
    foreach(part -> part isa Type && collect_type_things!(things, names, part), plain.parameters)
    return things
end

"The body of a method without arguments that belongs to a list function: the list. Each other method has its own `body`."
function find_listed_body(c::Conversion, thing, signature, body)
    (thing === nothing || length(signature.args) > 1) && return body
    list = compute_named_list(c, find_meaning(c.names, thing...), Expr(:call, thing[2]))
    return list === nothing ? body : Expr(:block, Expr(:return, list))
end

"Whether a program can have `value`: it is a type, or has a type, of the program or of the language."
function can_be_in_program(names::ProgramNames, value)
    type = Base.unwrap_unionall(value isa Type ? value : typeof(value))
    type isa DataType || return true
    return is_own_thing(names, (type.name.module, type.name.name)) || Base.moduleroot(type.name.module) in (Base, Core)
end

"A `new` with fewer values than the struct has fields leaves the last fields without a value."
function write_new!(c::Conversion, name::String, arguments)
    any(argument -> get_head(argument) === :..., arguments) && add_reason!(c, :splat)
    count_values(arguments) in (-1, c.field_count) || c.can_leave_fields || add_reason!(c, :field_without_value)
    return string(name, "(", write_arguments!(c, make_whole_texts(c, arguments, "a field")), ")")
end

"The text of a type in the braces of `new{...}`. Leia also takes the type of a variable there, as `typeof(value)`."
function write_new_type!(c::Conversion, x)
    is_call = get_head(x) === :call && length(x.args) == 2 && haskey(c.locals, x.args[2])
    meaning = is_call ? find_global(c, x.args[1]) : nothing
    return meaning !== nothing && meaning.value === typeof ? write_value!(c, x) : write_type!(c, x)
end

"The text of a call of a value, such as a function in a variable or a type that only the run knows."
write_value_call!(c::Conversion, callee, arguments) = write_arguments!(c, arguments; callee)

"The types and the values of the arguments of `@invoke f(a::Int, b)`. An argument without a type gives `typeof(b)`."
function split_typed_arguments(arguments)
    is_typed(argument) = get_head(argument) === :(::) && length(argument.args) == 2
    types = Any[is_typed(argument) ? argument.args[2] : Expr(:call, GlobalRef(Core, :typeof), argument) for argument in arguments if !(get_head(argument) in (:parameters, :kw))]
    return types, Any[is_typed(argument) ? argument.args[1] : argument for argument in arguments]
end

function write_invoke!(c::Conversion, callee, types, arguments)
    meaning = find_global(c, callee)
    name = meaning === nothing || meaning.kind !== :function || !is_own_thing(c.names, meaning.thing) ? write_value!(c, callee) :
        (add_need!(c, meaning.thing, length(types)); get_name(c.names, meaning.thing))
    texts = [get_head(type) === :call ? write_value!(c, type) : write_type!(c, type) for type in types]
    return string("invoke(", name, ", Tuple{", join(texts, ", "), "}, ", write_arguments!(c, arguments), ")")
end

"The functions of Julia that go through a list from left to right when the call gives a start value, each with the function of its step."
const FOLD_FUNCTIONS = Dict{Any, Any}(foldl => nothing, foldr => nothing, reduce => nothing, sum => +, maximum => max, minimum => min)

"""
The loop for a call of a function of `FOLD_FUNCTIONS` with `init = start`, or `nothing` for another
form. The rule of a closure or of a generator stands in the loop itself, so its variables have exact
types there.
"""
function find_fold(c::Conversion, value, arguments)
    plain = filter(argument -> !(get_head(argument) in (:parameters, :kw)), arguments)
    words = [word for argument in arguments if get_head(argument) in (:parameters, :kw) for word in (argument.head === :kw ? (argument,) : argument.args)]
    length(words) == 1 && get_head(words[1]) === :kw && words[1].args[1] === :init && !any(argument -> get_head(argument) === :..., plain) || return nothing
    start = words[1].args[2]
    step = FOLD_FUNCTIONS[value]
    if step === nothing
        return length(plain) == 2 ? write_fold(c, plain..., start, value === foldr) : nothing
    end
    result = gensym("result")
    change(item) = Expr(:(=), result, Expr(:call, step, result, item))
    if length(plain) == 1
        item = gensym("item")
        loop = get_head(plain[1]) in (:generator, :flatten) ? write_generator_loop(change, plain[1]) : Expr(:for, Expr(:(=), item, plain[1]), Expr(:block, change(item)))
    elseif length(plain) == 2
        rule = take_rule(plain[1], ["item"])
        loop = rule === nothing ? nothing : Expr(:for, Expr(:(=), rule[1][1], plain[2]), Expr(:block, change(rule[2])))
    else
        return nothing
    end
    return loop === nothing ? nothing : Expr(:let, Expr(:(=), result, start), Expr(:block, loop, result))
end

"The names of the arguments and the code of the function `rule`, for a place in a loop, or `nothing` for a closure of another form. Another function than a closure gets the names `defaults`."
function take_rule(rule, defaults)
    if get_head(rule) !== :->
        names = gensym.(defaults)
        return names, Expr(:call, rule, names...)
    end
    names = get_signature_arguments(rule.args[1])
    return length(names) == length(defaults) && all(name -> name isa Symbol, names) && !has_return(rule.args[2]) ? (names, rule.args[2]) : nothing
end

"The loop for `foldl(combine, items; init = start)`, or for its `foldr` from the last item to the first one."
function write_fold(c::Conversion, combine, items, start, is_from_right::Bool)
    rule = take_rule(combine, ["left", "right"])
    rule === nothing && return nothing
    names, value = rule
    mentions_name(items, names) && return nothing
    result, item = is_from_right ? reverse(names) : names
    set_result, change_result = Expr(:(=), result, start), Expr(:(=), result, value)
    if !is_from_right
        change(part) = Expr(:let, Expr(:(=), item, part), Expr(:block, change_result))
        loop = get_head(items) in (:generator, :flatten) ? write_generator_loop(change, items) : Expr(:for, Expr(:(=), item, items), Expr(:block, change_result))
        return loop === nothing ? nothing : Expr(:let, set_result, Expr(:block, loop, result))
    end
    list, place = gensym("list"), gensym("place")
    bindings = Expr(:block, Expr(:(=), list, simplify_iterated(c, items, false)), set_result, Expr(:(=), place, Expr(:call, length, list)))
    step = Expr(:block, Expr(:let, Expr(:(=), item, Expr(:ref, list, place)), Expr(:block, change_result)), Expr(:(=), place, Expr(:call, -, place, 1)))
    return Expr(:let, bindings, Expr(:block, Expr(:while, Expr(:call, >, place, 0), step), result))
end

"""
The argument `context = :limit => true` of a `repr` or a `sprint` with an `IOContext`, which Leia needs there. Julia makes the same one
from the pair, and also from a tuple of pairs.
"""
function write_output_context(argument)
    get_head(argument) === :parameters && return Expr(:parameters, map(write_output_context, argument.args)...)
    get_head(argument) === :kw && argument.args[1] === :context || return argument
    context = argument.args[2]
    pairs = get_head(context) === :tuple ? context.args : Any[context]
    !isempty(pairs) && all(is_pair, pairs) || return argument
    return Expr(:kw, :context, Expr(:call, IOContext, Expr(:call, IOBuffer), pairs...))
end

"""
The arguments of an `IOBuffer` without the keyword `sizehint`. It only says how much memory Julia takes before the first write, so the
buffer has the same text without it. A value that can have an effect stays, and Leia refuses the keyword.
"""
function drop_size_hint(c::Conversion, arguments)
    is_hint(argument) = get_head(argument) === :kw && argument.args[1] === :sizehint && is_size(c, argument.args[2])
    kept = Any[is_options(argument) ? Expr(:parameters, filter(!is_hint, argument.args)...) : argument for argument in arguments]
    return filter(argument -> !is_hint(argument) && argument != Expr(:parameters), kept)
end

"Whether `x` computes a size and has no effect, such as `sizeof(text)` or `2 * count`."
is_size(c::Conversion, x) = is_simple(x) || get_head(x) === :call && all(part -> is_size(c, part), x.args[2:end]) &&
    (meaning = find_global(c, x.args[1]); meaning !== nothing && meaning.value in (+, -, *, max, min, length, sizeof))

"The count of the values that select a method, or -1 when a call gives a list with `...`."
count_values(arguments) = any(argument -> get_head(argument) === :..., arguments) ? -1 : count(argument -> !(get_head(argument) in (:parameters, :kw)), arguments)

"""
One type test in the place of `a isa S || a isa T`, or the same code. Behind it, Leia knows that
the variable `a` has one of the types, but it does not follow two tests with a `||`.
"""
function join_type_tests(c::Conversion, x::Expr)
    x.head === :|| || return x
    left, right = map(part -> part isa Expr ? join_type_tests(c, part) : part, x.args)
    is_test(part) = get_head(part) === :call && length(part.args) == 3 && has_meaning(c, part.args[1], isa) && part.args[2] isa Symbol && names_type(c, part.args[3])
    is_test(left) && is_test(right) && left.args[2] === right.args[2] || return x
    return Expr(:call, left.args[1:2]..., Expr(:curly, GlobalRef(Core, :Union), left.args[3], right.args[3]))
end

"The type of a type test without `Module`. Leia has no modules, so no value is one in a program that has no use for a module as a value."
function drop_module_type(c::Conversion, x)
    has_module_values(c.names) && return x
    is_module(part) = has_meaning(c, part, Module)
    is_module(x) && return Union{}
    get_head(x) === :curly && has_meaning(c, x.args[1], Union) && any(is_module, x.args[2:end]) || return x
    return Expr(:curly, x.args[1], filter(!is_module, x.args[2:end])...)
end

"Whether `x` is the rule `value for item in items`, with one loop and no condition."
is_simple_generator(x) = get_head(x) === :generator && length(x.args) == 2 && get_head(x.args[2]) === :(=)

"The rule in a `join(value for item in items, \", \")` as a list of texts, as `join` prints each value. The type of the values is then no question."
function write_joined_texts(c::Conversion, x)
    get_head(x) === :generator || return x
    find_element_type(c.names, x) === String && return Expr(:hidden_list, Expr(:comprehension, x))
    return Expr(:typed_comprehension, GlobalRef(Core, :String), Expr(:generator, Expr(:call, GlobalRef(Base, :string), x.args[1]), x.args[2:end]...))
end

"Whether a method of the library takes this count of values."
takes_values(c::Conversion, thing, count::Int) =
    (found = get(c.names.library.functions, string(thing[2]), nothing); found !== nothing && count in found.counts)

"The code `list[1:3]` for `view(list, 1:3)` and for `@view list[1:3]`, or the same code. A function that only reads the values sees no difference."
function copy_view(c::Conversion, x)
    if get_head(x) === :call && x.args[1] isa LibraryMacro && x.args[1].name === Symbol("@view") && get_head(x.args[end]) === :ref && length(x.args[end].args) == 2
        return copy_view(c, Expr(:call, GlobalRef(Base, :view), x.args[end].args...))
    end
    is_view = get_head(x) === :call && length(x.args) == 3 && has_meaning(c, x.args[1], view)
    return is_view && get_head(x.args[3]) === :call && is_colon(c, x.args[3].args[1]) ? Expr(:ref, x.args[2:3]...) : x
end

"The struct of the program that the code `x` names without its type parameters, or `nothing`. Leia gives the names of the fields only for a type with its parameters."
function find_open_struct(c::Conversion, x)
    meaning = find_global(c, x)
    is_open = meaning !== nothing && meaning.value isa UnionAll && isstructtype(meaning.value) && is_own_thing(c.names, meaning.thing)
    return is_open ? meaning.value : nothing
end

"The argument `name` with the type `Val` when the code `x` is `typeof(name).parameters`, or `nothing`."
function find_value_of_val(c::Conversion, x)
    get_head(x) === :. && x.args[2] == QuoteNode(:parameters) && get_head(x.args[1]) === :call && length(x.args[1].args) == 2 && has_meaning(c, x.args[1].args[1], typeof) || return nothing
    name = x.args[1].args[2]
    is_val = name isa Symbol && has_part(part -> get_head(part) === :(::) && length(part.args) == 2 && part.args[1] === name && has_meaning(c, part.args[2], Val), c.code)
    return is_val && has_support(c, "get_value_of_val") ? name : nothing
end

"The call `view(list, 2:3)` for `@view list[2:3]`, or `nothing` for another macro. A list with a name can also have `end` in its places."
function make_view_call(c::Conversion, callee::LibraryMacro, arguments)
    callee.name === Symbol("@view") && length(arguments) == 1 && get_head(arguments[1]) === :ref && length(arguments[1].args) == 2 || return nothing
    list, places = arguments[1].args
    has_end = mentions_name(places, (:end,))
    has_end && !(list isa Symbol) && return nothing
    replace_end(x) = x === :end ? Expr(:call, GlobalRef(Base, :lastindex), list) : x isa Expr && x.head !== :ref ? Expr(x.head, map(replace_end, x.args)...) : x
    return Expr(:call, GlobalRef(Base, :view), list, has_end ? replace_end(places) : places)
end

function write_library_call!(c::Conversion, meaning::Meaning, arguments)
    OLDER_FORMS in c.forms && meaning.value in READING_FUNCTIONS && (arguments = map(argument -> copy_view(c, argument), arguments))
    value, thing = meaning.value, meaning.thing
    from_module = something(make_module_call(c, value, arguments), make_home_call(c, value, arguments), Some(nothing))
    from_module === nothing || return write_value!(c, from_module)
    # The name that all types of one struct share, as the key of a group. Without the support type, the type without its braces is as good a key.
    if value === Base.typename && length(arguments) == 1 && !(get_head(arguments[1]) in (:..., :parameters, :kw))
        return has_support(c, "get_type_name") ? write_value!(c, Expr(:support, "get_type_name", arguments[1])) : write_plain_type!(c, arguments[1])
    end
    # A program of Leia has only its newest methods, so the call is an ordinary one.
    if value === Base.invoke_in_world && length(arguments) > 1 && !any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments[1:2]) && has_support(c, "take_newest_answer")
        return write_value!(c, Expr(:support, "take_newest_answer", arguments[1], Expr(:call, arguments[2:end]...)))
    end
    arguments = write_out_called_type(c, value, arguments)
    has_splat = any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments)
    value === join && !has_splat && !isempty(arguments) && (arguments = Any[write_joined_texts(c, arguments[1]); arguments[2:end]])
    OLDER_FORMS in c.forms && value in (sort, sort!, sortperm) && (arguments = drop_sort_method(c, arguments))
    if value in ITERATING_FUNCTIONS && !has_splat && !isempty(arguments)
        has_generator = get_head(arguments[end]) === :generator
        if value in (any, all) && length(arguments) == 1 && is_simple_generator(arguments[1])
            # `any` and `all` stop at the first answer, so the rule stays a function.
            test, part = arguments[1].args
            arguments = Any[make_item_rule(part.args[1], test), part.args[2]]
        elseif value === collect && has_generator && length(arguments) == 1
            return write_value!(c, Expr(:comprehension, arguments[1]))
        end
        arguments = Any[simplify_iterated(c, argument, place == 1 && length(arguments) > 1) for (place, argument) in enumerate(arguments)]
        length(arguments) == 2 && get_head(arguments[2]) === :support && (arguments[1] = add_number_type(c, arguments[1]))
    end
    if value in (minimum, maximum) && length(arguments) == 1 && is_simple_generator(arguments[1]) && takes_values(c, thing, 2)
        test, part = arguments[1].args
        return write_value!(c, Expr(:call, GlobalRef(Base, thing[2]), make_item_rule(part.args[1], test), simplify_iterated(c, part.args[2], false)))
    end
    value === something && has_splat && has_support(c, "find_present") && return write_value!(c, Expr(:support, "find_present", Expr(:ref, :Any, arguments...)))
    value === map && !has_splat && length(arguments) == 2 && takes_named_tuple(c, arguments[2]) && has_support(c, "change_parts") &&
        return write_value!(c, Expr(:support, "change_parts", arguments...))
    fold = OLDER_FORMS in c.forms && haskey(FOLD_FUNCTIONS, value) ? find_fold(c, value, arguments) : nothing
    fold === nothing || return write_value!(c, fold)
    list_call = write_list_call!(c, value, arguments)
    list_call === nothing || return list_call
    # In the older form, each value gets a call of its own, and the result is the count of all bytes. A sum can not be a statement in Leia, and a call can.
    if OLDER_FORMS in c.forms && value === write && !has_splat && length(arguments) > 2
        output = arguments[1] isa Symbol ? arguments[1] : gensym("output")
        counts = foldl((left, right) -> Expr(:support, "add_counts", left, right), [Expr(:call, GlobalRef(Base, :write), output, part) for part in arguments[2:end]])
        return write_value!(c, output === arguments[1] ? counts : Expr(:let, Expr(:(=), output, Expr(:support, "take_output", arguments[1])), Expr(:block, counts)))
    end
    # Only the run can know that a value is a character, so the older form has a support function.
    if OLDER_FORMS in c.forms && value === write && !has_splat && length(arguments) == 2 && has_support(c, "write_open_value")
        arguments[2] isa Char && return write_value!(c, Expr(:call, GlobalRef(Base, :write), arguments[1], string(arguments[2])))
        is_text = arguments[2] isa String || get_head(arguments[2]) === :string || get_head(arguments[2]) === :call && has_meaning(c, arguments[2].args[1], string)
        is_text || return write_value!(c, Expr(:support, "write_open_value", arguments...))
    end
    # Leia has no call of `setindex!`. A statement of this kind is an assignment already, and this call gives a value.
    value === setindex! && !has_splat && length(arguments) == 3 && has_support(c, "set_item!") && return write_value!(c, Expr(:support, "set_item!", arguments...))
    value in (repr, sprint) && OLDER_FORMS in c.forms && (arguments = map(write_output_context, arguments))
    if value in (===, !==, ==, !=) && length(arguments) == 2 && all(part -> is_typename_call(c, part) || names_type_of_value(c, part), arguments)
        left, right = map(part -> write_plain_type!(c, find_typename_argument(c, part)), arguments)
        return string("(", left, " ", LEIA_OPERATORS[value], " ", right, ")")
    end
    has_own_answer = c.names.rules.has_one_thread && !is_library_function(c.names, meaning)
    if has_own_answer && value in (Threads.threadid, Threads.nthreads) && isempty(arguments)
        return "1"
    elseif has_own_answer && value === Threads.threadpooltids && length(arguments) == 1 && !has_splat && has_support(c, "get_pool_threads")
        return write_value!(c, Expr(:support, "get_pool_threads", arguments[1]))
    end
    own_call = make_language_method_call(c, value, arguments)
    own_call === nothing || return write_value!(c, own_call)
    answer = find_process_answer(c, value, arguments)
    if answer !== nothing
        return answer
    elseif is_library_question(value, thing) && isempty(arguments)
        return string(Base.invokelatest(value))
    elseif value === round && length(arguments) == 2 && !(OLDER_FORMS in c.forms) && any(name -> find_only_option(arguments, name) !== nothing, (:digits, :sigdigits))
        name = find_only_option(arguments, :digits) === nothing ? :sigdigits : :digits
        return string("round(", write_value!(c, arguments[2]), "; ", name, " = ", write_value!(c, find_only_option(arguments, name)), ")")
    elseif value === round && length(arguments) == 2 && has_support(c, "round_to_digits") && find_only_option(arguments, :digits) !== nothing
        return write_value!(c, Expr(:support, "round_to_digits", arguments[2], find_only_option(arguments, :digits)))
    elseif value === round && length(arguments) == 2 && has_support(c, "round_to_significant_digits") && find_only_option(arguments, :sigdigits) !== nothing
        return write_value!(c, Expr(:support, "round_to_significant_digits", arguments[2], find_only_option(arguments, :sigdigits)))
    elseif value === tempname && find_only_option(arguments, :cleanup) === false
        # Leia removes no such file at the end of the program, so this call needs no keyword.
        return write_value!(c, Expr(:call, GlobalRef(Base, :tempname), arguments[2:end]...))
    elseif value === fetch && length(arguments) == 1 && !has_splat && make_present_form("Task", "fetch") in c.forms && has_support(c, "fetch_value")
        return write_value!(c, Expr(:support, "fetch_value", arguments[1]))
    elseif !has_splat && !isempty(arguments) && get_head(arguments[1]) !== :(::) && (type = find_present_type(c, value, thing[2])) !== nothing
        return write_value!(c, Expr(:call, GlobalRef(Base, thing[2]), Expr(:(::), arguments[1], type), arguments[2:end]...))
    elseif haskey(WAIT_FUNCTIONS, value) && length(arguments) == 1 && !has_splat && get_head(arguments[1]) !== :(::) && :open_wait in c.forms && has_support(c, WAIT_FUNCTIONS[value])
        return write_open_wait!(c, value, arguments[1])
    elseif value === nameof && has_longer_names(c.names) && length(arguments) == 1 && !has_splat && has_support(c, "get_name_of")
        return write_value!(c, Expr(:call, GlobalRef(OpenTypeModule, JULIA_NAME), Expr(:support, "get_name_of", arguments[1])))
    elseif value === nameof && (:open_name in c.forms || has_module_values(c.names)) && length(arguments) == 1 && !has_splat && has_support(c, "get_name_of")
        return write_value!(c, Expr(:support, "get_name_of", arguments[1]))
    elseif value === string && has_splat && :counted_call in c.forms && !any(argument -> get_head(argument) in (:parameters, :kw), arguments)
        return write_value!(c, Expr(:call, GlobalRef(Base, :join), Expr(:ref, :Any, arguments...)))
    elseif value === string && has_support(c, "write_in_base") && (number = find_number_options(arguments)) !== nothing
        OLDER_FORMS in c.forms && return write_value!(c, Expr(:support, "write_in_base", number...))
        return string("string(", write_arguments!(c, arguments), ")")
    elseif value === (~) && length(arguments) == 1 && !has_splat && has_support(c, "flip_bits")
        return write_value!(c, Expr(:support, "flip_bits", arguments...))
    elseif value === unsafe_load && has_support(c, "load_from_bytes") && (part = find_array_part(c, arguments)) !== nothing
        return write_value!(c, Expr(:support, "load_from_bytes", part...))
    elseif value === isnothing && length(arguments) == 1 && !has_splat && !has_library_method(c.names.library, "isnothing", [["Any"]])
        return string("(", write_value!(c, arguments[1]), " === nothing)")
    elseif value === nfields && length(arguments) == 1 && !has_splat
        return write_value!(c, Expr(:call, GlobalRef(Base, :fieldcount), Expr(:call, GlobalRef(Core, :typeof), arguments[1])))
    elseif OLDER_FORMS in c.forms && value === ntuple && length(arguments) == 2 && !has_splat && (rule = add_number_type(c, arguments[1])) !== arguments[1]
        return write_value!(c, Expr(:call, GlobalRef(Base, :ntuple), rule, arguments[2]))
    elseif value === fieldnames && length(arguments) == 1 && !has_splat && (type = find_open_struct(c, arguments[1])) !== nothing
        return write_value!(c, Expr(:tuple, map(QuoteNode, fieldnames(type))...))
    elseif value === only && length(arguments) == 1 && !has_splat && (name = find_value_of_val(c, arguments[1])) !== nothing
        return write_value!(c, Expr(:support, "get_value_of_val", name))
    elseif value === Base.unwrap_unionall && length(arguments) == 1 && !has_splat && has_support(c, "is_no_union")
        return write_value!(c, arguments[1])
    elseif value === Base.issingletontype && length(arguments) == 1 && get_head(arguments[1]) === :call && has_meaning(c, arguments[1].args[1], typeof) && has_support(c, "is_single_value")
        return write_value!(c, Expr(:support, "is_single_value", arguments[1].args[2]))
    elseif value === Base.fieldindex && length(arguments) == 3 && arguments[3] === false && has_support(c, "find_field_index")
        return write_value!(c, Expr(:support, "find_field_index", arguments[1:2]...))
    elseif value === (isa) && length(arguments) == 2
        value_text = write_value!(c, arguments[1])
        type = drop_module_type(c, arguments[2])
        has_meaning(c, type, DataType) && is_unwrapped_type(c, arguments[1]) && has_support(c, "is_no_union") && return string("is_no_union(", value_text, ")")
        return string("(", value_text, " isa ", names_type(c, type) ? write_type!(c, type) : write_value!(c, type), ")")
    elseif value === (!) && length(arguments) == 1
        return string("!", write_operand!(c, arguments[1]))
    elseif value === (∉) && length(arguments) == 2 && !has_splat
        return write_value!(c, Expr(:call, GlobalRef(Base, :!), Expr(:call, GlobalRef(Base, :in), arguments...)))
    elseif value === (⊇) && length(arguments) == 2 && !has_splat
        return write_value!(c, Expr(:call, GlobalRef(Base, :issubset), arguments[2], arguments[1]))
    elseif OLDER_FORMS in c.forms && value === in && length(arguments) == 1 && arguments[1] isa Symbol
        item = gensym("item")
        return write_value!(c, Expr(:->, item, Expr(:call, GlobalRef(Base, :in), item, arguments[1])))
    elseif value === (-) && length(arguments) == 1
        return string("(-", write_operand!(c, arguments[1]), ")")
    elseif value in (<, >) && length(arguments) == 2 && !has_splat && (:tuple_order in c.forms || :open_call in c.forms && any(argument -> get_head(argument) === :tuple, arguments))
        value === (<) && return write_value!(c, Expr(:support, "is_value_before", arguments...))
        # `a > b` is `b < a`, and `a` has its value first.
        left = gensym("left")
        return write_value!(c, Expr(:let, Expr(:(=), left, arguments[1]), Expr(:block, Expr(:support, "is_value_before", arguments[2], left))))
    elseif value === isless && OLDER_FORMS in c.forms && length(arguments) == 2 && all(argument -> get_head(argument) === :tuple, arguments) && takes_values(c, (:Base, :cmp), 2)
        # An older `isless` of Leia compares numbers and characters, and its `cmp` compares any two values in the same order.
        return string("(", write_value!(c, Expr(:call, GlobalRef(Base, :cmp), arguments...)), " < 0)")
    elseif value === (^) && OLDER_FORMS in c.forms && length(arguments) == 2 && !has_splat && (arguments[1] isa Char || gives_text(c, arguments[1]))
        return write_value!(c, Expr(:call, GlobalRef(Base, :repeat), arguments...))
    elseif value === (^) && :open_product in c.forms && length(arguments) == 2 && !has_splat
        return write_value!(c, Expr(:support, "raise_or_repeat", arguments...))
    elseif value in (getproperty, getfield, hasfield, isdefined, fieldtype, setproperty!) && (value in (getfield, isdefined) ? EXACT_READ_NAME : :exact_field_name) in c.forms && length(arguments) == (value === setproperty! ? 3 : 2) && !has_splat && !(arguments[2] isa Union{QuoteNode, Int}) && get_head(arguments[2]) !== :(::)
        return write_value!(c, Expr(:call, GlobalRef(Base, nameof(value)), arguments[1], Expr(:(::), arguments[2], GlobalRef(Core, :Symbol)), arguments[3:end]...))
    elseif value === rethrow && length(arguments) == 1 && !has_splat
        # `rethrow` of Leia takes no value. The new exception only lacks the stack trace of the caught one.
        return write_value!(c, Expr(:call, GlobalRef(Core, :throw), arguments...))
    elseif OLDER_FORMS in c.forms && value === (*) && length(arguments) >= 2 && any(argument -> gives_text(c, argument), arguments)
        return string("string(", write_arguments!(c, arguments), ")")
    elseif has_splat && Base.isoperator(thing[2])
        # An operator that does not stand between two values needs parentheses.
        (haskey(LEIA_OPERATORS, value) || takes_own_methods(c.names, value, thing[2])) || add_library_reason!(c, thing)
        return string("(", thing[2], ")(", write_arguments!(c, arguments), ")")
    elseif haskey(LEIA_OPERATORS, value) && length(arguments) >= 2 && !has_splat
        length(arguments) == 2 || value in (+, *) || add_reason!(c, :library_function, thing[2])
        return foldl((left, right) -> string("(", left, " ", LEIA_OPERATORS[value], " ", right, ")"), map(add_operator_brackets, write_values!(c, arguments)))
    elseif (value === (<:) || value === (>:)) && length(arguments) == 2 && !has_splat
        return write_value!(c, Expr(value === (<:) ? :<: : :>:, arguments...))        # a chain such as `value isa type <: Pair` has the sign as a call
    elseif value === Base._deletebeg! && length(arguments) == 2 && !has_splat
        # The inner function of Julia behind `deleteat!` for the first items of a list.
        return write_value!(c, Expr(:call, GlobalRef(Base, :deleteat!), arguments[1], Expr(:call, GlobalRef(Base, :(:)), 1, arguments[2])))
    elseif value in (round, reinterpret, Base.bitcast) && length(arguments) == 2 && !has_splat && is_type_name(c, arguments[1])
        return string(thing[2], "(", write_type!(c, arguments[1]), ", ", write_value!(c, arguments[2]), ")")
    elseif value === Base.inferencebarrier && length(arguments) == 1 && !has_splat && has_support(c, "open_value")
        # It gives its value. In Julia, the compiler does not know the type of the value.
        return write_value!(c, Expr(:support, "open_value", arguments[1]))
    elseif value === tryparse && length(arguments) == 2 && !has_splat && has_meaning(c, arguments[1], Bool) && has_support(c, "tryparse_truth")
        return write_value!(c, Expr(:support, "tryparse_truth", arguments[2]))
    elseif value === parse && length(arguments) == 2 && !has_splat && find_address_reader(c, arguments[1]) !== nothing
        return string(find_address_reader(c, arguments[1]), "(", write_value!(c, arguments[2]), ")")
    elseif value in (parse, tryparse) && length(arguments) == 2 && !has_splat && make_whole_text(c, arguments[2], thing[2]) !== arguments[2]
        return write_value!(c, Expr(:call, GlobalRef(Base, thing[2]), arguments[1], make_whole_text(c, arguments[2], thing[2])))
    elseif value in (parse, tryparse) && :open_call in c.forms && length(arguments) == 2 && !has_splat && find_open_parse(c, value, arguments[1]) !== nothing
        return string(find_open_parse(c, value, arguments[1]), "(", write_value!(c, arguments[2]), ")")
    elseif value === task_local_storage && (store = write_task_store!(c, arguments)) !== nothing
        return store
    elseif value === rand && length(arguments) == 3 && !has_splat && makes_system_generator(c, arguments[1]) && has_meaning(c, arguments[2], UInt8) && has_support(c, "read_random_bytes")
        return write_value!(c, Expr(:support, "read_random_bytes", arguments[3]))
    elseif value === UUIDs.uuid4 && (isempty(arguments) || length(arguments) == 1 && makes_system_generator(c, arguments[1])) && has_support(c, "uuid4")
        return write_value!(c, Expr(:support, "uuid4"))
    elseif value === error && length(arguments) != 1 && OLDER_FORMS in c.forms
        return string("error(string(", write_arguments!(c, arguments), "))")
    elseif value === applicable && !has_splat && !isempty(arguments)
        return write_value_question!(c, arguments[1], arguments[2:end])
    elseif value === hasmethod && length(arguments) in (2, 3) && !has_splat && get_head(arguments[2]) === :curly
        return write_method_question!(c, arguments[1], arguments[2].args[2:end], arguments[3:end])
    elseif value === which && length(arguments) == 2 && !has_splat && get_head(arguments[2]) === :curly
        return write_method_question!(c, arguments[1], arguments[2].args[2:end]; asks_for_method = true)
    elseif value === ScopedValues.with && !has_splat && length(arguments) >= 2 && all(is_pair, arguments[2:end])
        texts = write_values!(c, [arguments[1]; [part for pair in arguments[2:end] for part in pair.args[2:3]]])
        return string("with(", join([texts[1]; [string(texts[place], " => ", texts[place+1]) for place in 2:2:length(texts)]], ", "), ")")
    elseif value in SILENT_FUNCTIONS
        write_line!(c, string(get(() -> string(nameof(value)), LEIA_FUNCTIONS, value), "(", write_arguments!(c, arguments), ")"))
        return "nothing"
    elseif value === unsafe_store! && !has_splat
        return write_memory_store!(c, arguments)
    elseif value === push! && !has_splat
        # `push!` gives no value in Leia, and its list in Julia.
        texts = write_values!(c, name_item_types(c, arguments))
        list = is_simple(arguments[1]) ? texts[1] : keep_value!(c, texts[1])
        write_push!(c, list, texts[2:end])
        return list
    elseif haskey(LEIA_FUNCTIONS, value) || takes_own_methods(c.names, value, thing[2])
        # Leia has `rand(UInt32)`, and no list of random numbers of a type, as in `rand(UInt32, 3)`.
        value === rand && length(arguments) > 1 && is_type_name(c, arguments[1]) && add_reason!(c, :library_function, "rand of a type with a count")
        library_keywords = get(c.names.library.operation_keywords, string(thing[2]), Set{String}())
        takes_keywords = value === repr || takes_all_keywords(library_keywords, arguments) || has_own_method(c.names, value, (Vararg{Any},))
        takes_keywords || add_reason!(c, :library_function, string(thing[2], " with keywords"))
        Base.isoperator(thing[2]) && length(arguments) == 2 && !has_splat && return string("(", join((Base.isoperator(text) ? "($text)" : text for text in write_values!(c, arguments)), string(" ", thing[2], " ")), ")")
        return string(get(LEIA_FUNCTIONS, value, thing[2]), "(", write_arguments!(c, arguments; library_keywords), ")")
    end
    is_known = is_library_function(c.names, meaning)
    is_known ? add_library_need!(c, meaning, arguments) : add_library_reason!(c, thing)
    library_keywords = is_known ? c.names.library.functions[string(thing[2])].keywords : Set{String}()
    return string(make_plain_name(thing[2]), "(", write_arguments!(c, arguments; library_keywords), ")")
end

"""
An argument of a function that only goes through a list. A range, a tuple and a generator give a
list with the same values. A `getindex` that takes each value is a closure. Leia stops at the list
`[a, b]` when `a` and `b` have an open type and values of different types, so only literals stand in such a list.
"""
function simplify_iterated(c::Conversion, x, is_function::Bool)
    if is_function
        name = gensym("item")
        return has_meaning(c, x, getindex) ? Expr(:->, name, Expr(:ref, name)) : x
    end
    head = get_head(x)
    is_older = OLDER_FORMS in c.forms
    # A range of Leia has whole numbers.
    (is_older || find_library_type(c.names, UnitRange) === nothing || any(part -> part isa AbstractFloat, x isa Expr ? x.args : ())) && head === :call && is_colon(c, x.args[1]) && length(x.args) == 3 && has_support(c, "make_number_list") && return Expr(:support, "make_number_list", x.args[2:end]...)
    is_older && head === :tuple && !isempty(x.args) && !any(part -> get_head(part) in (:parameters, :(=), :...), x.args) &&
        return any(part -> part isa Union{Symbol, GlobalRef, Expr}, x.args) ? Expr(:ref, GlobalRef(Core, :Any), x.args...) : Expr(:vect, x.args...)
    head === :generator && return Expr(:hidden_list, Expr(:comprehension, x))
    return is_older ? something(make_joined_list(c, x), x) : x
end

"The arguments of a sort without `alg = MergeSort`. The sort of Leia always keeps the places of two equal items, as `MergeSort` does."
function drop_sort_method(c::Conversion, arguments)
    is_kept(x) = !(get_head(x) === :kw && x.args[1] === :alg && has_meaning(c, x.args[2], MergeSort))
    keep_others(x) = get_head(x) === :parameters ? Expr(:parameters, filter(is_kept, x.args)...) : x
    return filter(x -> is_kept(x) && x != Expr(:parameters), map(keep_others, arguments))
end

"""
The closure `test` for the numbers of a range, which are all an `Int`. Leia gives an argument
without a type the type `Any`. A number that names a field needs a support function.
"""
function add_number_type(c::Conversion, test)
    get_head(test) === :-> || return test
    arguments = get_signature_arguments(test.args[1])
    length(arguments) == 1 && arguments[1] isa Symbol || return test
    return Expr(:->, Expr(:(::), arguments[1], GlobalRef(Core, :Int)), name_field_places(c, test.args[2], arguments[1]))
end

"The functions of Julia that take the place of a field, each with the support function for a place."
const FIELD_FUNCTIONS = Dict{Any, String}(getfield => "get_field_at", isdefined => "is_field_defined_at")

"The code `x` with a support function for each `getfield(value, place)` and `isdefined(value, place)`, where `place` is a number."
function name_field_places(c::Conversion, x, place)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    parts = map(part -> name_field_places(c, part, place), x.args)
    meaning = x.head === :call && length(parts) == 3 && parts[3] === place ? find_global(c, parts[1]) : nothing
    name = meaning === nothing ? nothing : get(FIELD_FUNCTIONS, meaning.value, nothing)
    return name !== nothing && has_support(c, name) ? Expr(:support, name, parts[2:3]...) : Expr(x.head, parts...)
end

"`push!` takes one value in Leia, so each value gets a call."
write_push!(c::Conversion, list::String, values) = foreach(value -> write_line!(c, string("push!(", list, ", ", value, ")")), values)

is_pair(x) = get_head(x) === :call && length(x.args) == 3 && x.args[1] in (:(=>), GlobalRef(Base, :(=>)))

"""
`hasmethod` asks for a method of a function of the program or of the library, with the types in the text. The type
`Val{name}` of a variable `name` is the type of the value `Val(name)`.

A type whose name only the run knows can stand there too, as in `Type{typeof(value)}` and in `Type{type}` with a variable `type`. The rules of
the program can also name a function for this question ([`MethodQuestion.jl`](MethodQuestion.jl)), which gets `typeof(value)` or `type` itself.
`keywords` is empty, or it has the one value with the names of the keywords that the method must take too. With `asks_for_method`, the
question is `which`, whose answer is the method itself. Leia takes only the name of a function there.
"""
function write_method_question!(c::Conversion, callee, types, keywords = (); asks_for_method = false)
    is_open_type(x) = x isa Symbol ? haskey(c.locals, x) : get_head(x) === :call && has_meaning(c, x.args[1], typeof)
    is_type_of_value(type) = get_head(type) === :curly && length(type.args) == 2 && has_meaning(c, type.args[1], Type) && is_open_type(type.args[2])
    meaning = find_global(c, callee)
    question = meaning === nothing || asks_for_method || !isempty(keywords) || !all(is_type_of_value, types) ? nothing : find_method_question(c.names, meaning.value, length(types))
    question === nothing || return write_value!(c, Expr(:call, GlobalRef(question.owner, question.name), [type.args[2] for type in types]...))
    name = write_asked_function!(c, callee)
    is_open_selector(type) = get_head(type) === :curly && length(type.args) == 2 && has_meaning(c, type.args[1], Val) && type.args[2] isa Symbol && haskey(c.locals, type.args[2])
    write_selector!(type) = OLDER_FORMS in c.forms ? string("typeof(", keep_value!(c, write_value!(c, Expr(:call, type.args...))), ")") : string("Val{", write_value!(c, type.args[2]), "}")
    write_asked_type!(type) = string("Type{", type isa Symbol ? write_value!(c, type) : keep_value!(c, write_value!(c, type)), "}")
    texts = [is_open_selector(type) ? write_selector!(type) :
        is_type_of_value(type) && !(OLDER_FORMS in c.forms) ? write_asked_type!(type.args[2]) :
        get_head(type) === :call ? write_value!(c, type) : write_type!(c, type) for type in types]
    asks_for_method && callee isa Symbol && haskey(c.locals, callee) && add_reason!(c, :question_for_method, "which with a function that only the run knows")
    return string(asks_for_method ? "which(" : "hasmethod(", name, ", Tuple{", join(texts, ", "), "}", (string(", ", write_value!(c, keyword)) for keyword in keywords)..., ")")
end

"""
`applicable(f, a, b)` asks whether `f` has a method for these values. Leia asks for the types of
the values, as in `hasmethod(f, Tuple{typeof(a), typeof(b)})`, and it takes only `typeof` of a variable.
For a function that only the run knows, the question of the rules also gets the function itself.
"""
function write_value_question!(c::Conversion, callee, arguments)
    meaning = find_global(c, callee)
    question = find_method_question(c.names, meaning === nothing ? nothing : meaning.value, length(arguments))
    asked = meaning === nothing ? [callee] : []
    question === nothing || return write_value!(c, Expr(:call, GlobalRef(question.owner, question.name), asked..., arguments...))
    name = write_asked_function!(c, callee)
    texts = write_values!(c, arguments)
    names = [argument isa Symbol && haskey(c.locals, argument) ? text : keep_value!(c, text) for (argument, text) in zip(arguments, texts)]
    return string("hasmethod(", name, ", Tuple{", join((string("typeof(", name, ")") for name in names), ", "), "})")
end

"""
The function that a question for a method asks: a variable, whose value only the run knows, a type with its constructors, or the name of a function.
Leia has no such question for a function of the language, so the rules of the program can name a function for it.
"""
function write_asked_function!(c::Conversion, callee)
    callee isa Symbol && haskey(c.locals, callee) && return write_value!(c, callee)
    meaning = find_global(c, callee)
    meaning !== nothing && meaning.kind === :type && is_own_thing(c.names, meaning.thing) && return write_value!(c, callee)
    is_known = meaning !== nothing && meaning.kind === :function && (is_own_thing(c.names, meaning.thing) || is_library_function(c.names, meaning))
    is_known || (add_reason!(c, :question_for_method, meaning === nothing ? "" : get_label(meaning.thing)); return "unknown_function")
    add_need!(c, meaning.thing)
    return get_name(c.names, meaning.thing)
end

"""
Write down what a call of a function in the library of Leia needs. A count of values or a
keyword that no method there takes is a reason, except when the program has a method for it.
"""
function add_library_need!(c::Conversion, meaning::Meaning, arguments)
    thing = meaning.thing
    found = c.names.library.functions[string(thing[2])]
    count = count_values(arguments)
    add_need!(c, thing, count)
    count == -1 || count in found.counts || has_own_method(c.names, meaning.value, fill(Any, count)) || add_reason!(c, :library_method, string(thing[2], " with ", count, count == 1 ? " value" : " values"))
    takes_all_keywords(found.keywords, arguments) || has_own_method(c.names, meaning.value, (Vararg{Any},)) || add_reason!(c, :library_method, string(thing[2], " with keywords"))
    return nothing
end

"The names of the keywords in the arguments of a call. A list of keywords behind three dots has the name `nothing`."
list_keyword_names(arguments) = [string(first(split_keyword(keyword))) for argument in arguments for keyword in (get_head(argument) === :parameters ? argument.args : (argument,))
    if get_head(keyword) === :kw || get_head(argument) === :parameters]

"Whether a function of the library with the keywords `keywords` takes each keyword of a call. A list such as `options...` in its head takes all."
takes_all_keywords(keywords::Set{String}, arguments) = "..." in keywords || all(in(keywords), list_keyword_names(arguments))

"Whether the code `x` names the thing `value` of Julia."
has_meaning(c::Conversion, x, value) = (meaning = find_global(c, x); meaning !== nothing && meaning.value === value)

"Whether the code `x` shows that its value is a text: a text, a text with values in it, or a `*` with one of them."
gives_text(c::Conversion, x) = x isa String || get_head(x) === :string ||
    get_head(x) === :call && has_meaning(c, x.args[1], *) && any(argument -> gives_text(c, argument), x.args[2:end]) ||
    get_head(x) === :call && length(x.args) == 3 && has_meaning(c, x.args[1], ^) && (x.args[2] isa Char || gives_text(c, x.args[2]))

is_type_name(c::Conversion, x) = (meaning = find_global(c, x); meaning !== nothing && meaning.kind in (:type, :type_value))

"Whether the code `x` names a type, also with types in braces, or a type parameter."
names_type(c::Conversion, x) = is_type_name(c, x) || !mentions_name(x, keys(c.locals)) && (get_head(x) === :curly || x isa Symbol && haskey(c.type_variables, x))

"A value behind a prefix operator. The text of an operator has its own parentheses."
write_operand!(c::Conversion, x) = write_value!(c, x)

"""
The name of a keyword in a call. A reserved name has the ending that `add_variable!` gives to the argument of the method.
A function of the library has the names of Julia, such as `length` of `range`, so each name in `library_keywords` stays.
"""
make_keyword_name(name::Symbol, library_keywords) = (text = make_plain_name(name); text in RESERVED_NAMES && !(text in FUNCTION_WORDS) && !(text in library_keywords) ? string(text, "_2") : text)

"""
The text of the arguments of a call. Julia computes them in the order of the text, and those
behind a `;` last. Leia writes each keyword behind the other arguments, so the value of a
keyword that Julia computes before one of them gets a variable. With `callee`, the text is that
of the whole call, whose function is a value too. `library_keywords` has the names of the
keywords of a function of the library.
"""
function write_arguments!(c::Conversion, arguments; callee = nothing, library_keywords = Set{String}())
    items = callee === nothing ? Any[] : Any[callee]        # the values, in the order of the run
    endings = Dict{Int, String}(); names = Dict{Int, String}()          # by the places of the items
    function add_keyword!(keyword)
        keyword = open_keyword(c, keyword)
        name, value = split_keyword(keyword)
        get_head(keyword) === :... && (value = convert_named_values(c, value))
        name === nothing && get_head(keyword) !== :... && add_reason!(c, :named_tuple)
        push!(items, name !== nothing && :open_named_parts in c.forms && is_named_tuple(value) ? open_named_part(c, value) : value)
        names[length(items)] = name === nothing ? "" : string(make_keyword_name(name, library_keywords), " = ")
        name === nothing && (endings[length(items)] = "...")
    end
    for argument in arguments
        head = get_head(argument)
        (head === :parameters || argument isa LineNumberNode) && continue
        head === :kw && (add_keyword!(argument); continue)
        head === :... || (push!(items, argument); continue)
        # Leia takes the parts of its own lists, and not those of another `AbstractVector`.
        list = make_part_list(c, argument.args[1], true)
        push!(items, :own_list_parts in c.forms && has_support(c, "get_list_parts") ? Expr(:support, "get_list_parts", list) : list)
        endings[length(items)] = "..."
    end
    last_value = something(findlast(place -> !haskey(names, place), eachindex(items)), 0)
    foreach(argument -> get_head(argument) === :parameters && foreach(add_keyword!, argument.args), arguments)
    place = 0
    texts = write_in_order!(c, items) do item
        place += 1
        text = write_value!(c, item)
        return haskey(names, place) && place < last_value && item isa Expr ? keep_value!(c, text) : text
    end
    texts = [string(get(names, place, ""), text, get(endings, place, "")) for (place, text) in enumerate(texts)]
    first_place = callee === nothing ? 1 : 2
    text = join((texts[place] for place in first_place:length(texts) if !haskey(names, place)), ", ")
    isempty(names) || (text = string(text, "; ", join((texts[place] for place in sort!(collect(keys(names)))), ", ")))
    callee === nothing && return text
    # A `function` with lines of its own needs parentheses before its arguments.
    return string(startswith(texts[1], "function ") ? string("(", texts[1], ")") : texts[1], "(", text, ")")
end

"""
The name and the value of a keyword: of `a = 1`, of `a`, and of `point.a`. The name is
`nothing` for a list of keywords with `...`, and for one whose name is a value.
"""
function split_keyword(x)
    head = get_head(x)
    head in (:kw, :(=)) && return x.args[1] isa Symbol ? x.args[1] : nothing, x.args[2]
    x isa Symbol && return x, x
    head === :. && x.args[2] isa QuoteNode && return x.args[2].value, x
    return nothing, head === :... ? x.args[1] : head === :call ? x.args[end] : x
end

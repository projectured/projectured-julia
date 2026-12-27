# Tests for the parser of a marker: the forms that it takes and the texts that it
# refuses, and that each text it takes means in Julia what it means here. For that,
# the tree of the parser is compared with the tree that Julia's own parser makes.

using Test
using ProjecturedPlatform.SerializationModule

"The tree of the value that `text` writes, or `:refused`."
_mp_parse(text) = try
    SerializationModule._parse_marker_value(text)
catch exception
    exception isa SerializationModule._MarkerTextException || rethrow()
    :refused
end

"The value that `text` writes."
_mp_read(text) = SerializationModule._evaluate_pred(SerializationModule._PredNames(), _mp_parse(text))

"The canonical text of a tree, which also tells `1`, `1.0` and `0x01` apart."
_mp_print_tree(tree) = sprint(SerializationModule._print_canonical, tree)

"The canonical text of the tree that Julia's parser makes from `text`."
_mp_print_julia_tree(text) = _mp_print_tree(_mp_convert(Meta.parse(text; raise = false, depwarn = false)))

# The tree of a marker for the tree of Julia. A form that no marker has becomes the
# symbol `:other`, which prints as itself.
_mp_convert(literal) = literal
_mp_convert(name::Symbol) = name === :nothing ? nothing : SerializationModule._MarkerName(name)
_mp_convert(quoted::QuoteNode) = SerializationModule._MarkerSymbol(quoted.value)

function _mp_convert(expression::Expr)
    head, arguments = expression.head, expression.args
    if head === :vect
        return SerializationModule._MarkerList(Any[_mp_convert(argument) for argument in arguments])
    elseif head === :macrocall
        tag = chop(string(arguments[1]); head = 1, tail = 4)
        return SerializationModule._MarkerText(Symbol(tag), arguments[3])
    elseif !(head in (:call, :tuple))
        return SerializationModule._MarkerSymbol(:other)
    end
    positional = Any[]
    keywords = Pair{Symbol,Any}[]
    for argument in (head === :call ? arguments[2:end] : arguments)
        fields = argument isa Expr && argument.head === :parameters ? argument.args : Any[argument]
        for field in fields
            is_named = field isa Expr && field.head in (:kw, :(=))
            is_named ? push!(keywords, field.args[1] => _mp_convert(field.args[2])) : push!(positional, _mp_convert(field))
        end
    end
    head === :call && return SerializationModule._MarkerCall(nothing, arguments[1], positional, keywords)
    has_names = any(argument -> argument isa Expr && argument.head in (:kw, :(=), :parameters), arguments)
    has_names ? SerializationModule._MarkerNamedTuple(keywords) : SerializationModule._MarkerTuple(positional)
end

"The canonical text of the call that `text` writes, or `nothing`."
function _mp_canonical(text)
    tree = SerializationModule._parse_marker_expression(text)
    tree === nothing ? nothing : SerializationModule._canonical_marker(tree)
end

"The text that a `.pred` file writes for `value`."
_mp_print(value) = sprint(io -> SerializationModule._print_pred_value(io, value, "", 0))

# A list of texts and values that is the same in each run.
mutable struct _MpChoices
    count::Int
end

_mp_pick!(choices::_MpChoices, items) = items[mod1(hash(choices.count += 1), length(items))]

const _MP_CHARACTERS = ('a', 'é', '→', '"', '\\', '$', '\n', '\t', '\r', '\e', '\0', '7', ' ', '\'', '😀', '\x7f', '\u200b', '\x80', '#', '`')

_mp_make_text!(choices) = join(_mp_pick!(choices, _MP_CHARACTERS) for _ in 1:_mp_pick!(choices, 0:7))

function _mp_make_value!(choices, depth)
    make_values() = Any[_mp_make_value!(choices, depth - 1) for _ in 1:_mp_pick!(choices, 0:3)]
    kind = _mp_pick!(choices, 1:(depth > 0 ? 11 : 8))
    kind == 1 ? _mp_make_text!(choices) :
    kind == 2 ? _mp_pick!(choices, (0, 1, -1, 42, typemax(Int), typemin(Int))) :
    kind == 3 ? _mp_pick!(choices, (0.0, -0.0, 1.5, -2.5e-7, 1.0e300, 5.0e-324, 0.1, 123456.789)) :
    kind == 4 ? _mp_pick!(choices, (1.5f0, -2.0f-10, 0x05, 0xffff, 0x00000001, typemax(UInt64))) :
    kind == 5 ? _mp_pick!(choices, _MP_CHARACTERS) :
    kind == 6 ? _mp_pick!(choices, (true, false, nothing)) :
    kind == 7 ? _mp_pick!(choices, (:name, :+, :(=), :(==), :(::), :&&, :->, :≤, :end, :λ)) :
    kind == 8 ? _mp_make_text!(choices) :
    kind == 9 ? make_values() :
    kind == 10 ? Tuple(make_values()) : NamedTuple{(:a, :b, :λ)}(Tuple(Any[_mp_make_value!(choices, depth - 1) for _ in 1:3]))
end

# `text` with one character removed, doubled or replaced.
function _mp_break_text!(choices, text)
    characters = collect(text)
    place = _mp_pick!(choices, eachindex(characters))
    kind = _mp_pick!(choices, 1:3)
    replacement = kind == 1 ? Char[] : kind == 2 ? [characters[place], characters[place]] :
        [_mp_pick!(choices, collect("()[]{},;=:.\"'\\\$#-+ \n_!10exa"))]
    splice!(characters, place:place, replacement)
    join(characters)
end

function test_marker_parser()
@testset "Marker parser: the small part of Julia that a marker is" begin

    @testset "a call, with its values, its keywords and the name of a module" begin
        for (text, canonical) in ("file(\"a.md\")" => "file(\"a.md\")",
                                  "file( \"a.md\" , )" => "file(\"a.md\")",
                                  "f(1; b = 2)" => "f(1, b = 2)",
                                  "f(; b = 2, c = 3,)" => "f(b = 2, c = 3)",
                                  "f(\n    b = [1, (2,), (x = 3,)], # a note\n)" => "f(b = [1, (2,), (x = 3,)])",
                                  "#= a #= b =# =# f()" => "f()",
                                  "(f(((1))))" => "f(1)",
                                  "f(node(file(\"a\"), \"b[1]\"), :c)" => "f(node(file(\"a\"), \"b[1]\"), :c)",
                                  "f(Dates.Date(\"2026-11-24\"))" => "f(Dates.Date(\"2026-11-24\"))",
                                  "f(json\"{\\\"a\\\": 1}\")" => "f(json\"{\\\"a\\\": 1}\")",
                                  "f((;), ())" => "f((;), ())")
            @test _mp_canonical(text) == canonical
        end
    end

    @testset "a text of a format loses the margin of its lines" begin
        for (text, value) in ("json\"\"\"\n    {\n      \"a\": 1\n    }\n    \"\"\"" => "{\n  \"a\": 1\n}\n",
                              "json\"\"\"\n    a\n\n    b\"\"\"" => "a\n\nb",
                              "json\"\"\"  a\n    b\n  \"\"\"" => "  a\n  b\n",
                              "json\"\"\"\n  a\r\n  b\r\n  \"\"\"" => "a\nb\n",
                              "json\"a\\\\\\\"b\\n\"" => "a\\\"b\\n")
            @test _mp_parse(text).text == value
        end
    end

    @testset "a text that is no marker" begin
        for text in ("", "x", "42", "\"a\"", "[1]", "f(1", "f(1))", "f(1) g(2)", "f(x)", "f(1 2)", "f(1,,2)", "f(,)",
                     "f (1)", "f(a = 1; 2)", "f(; b)", "f(1 + 1)", "f(-0x05)", "f(- 1)", "f(2x)", "f(1)(2)", "f(1)'",
                     "a = f(1)", "f(a == 1)", "f(a => 1)", "f((a = 1))", "f((1, a = 2))", "f([a = 1])", "f([1; 2])",
                     "f([1 2])", "f(\"\$a\")", "f(\"a\" \"b\")", "f(\"\\q\")", "f('ab')", "f(end = 1)", "end(1)", "f(:(a + b))",
                     "f(:(end))", "f(:true)", "f(var\"a\")", "f(json\"a\"b)", "A.B.c(1)", "f(1).b", "f(1)[1]",
                     "f() do; end", "for i in 1:3 end", "f(\"a", "f(#= a)", "f(9223372036854775808)", "f(1e999)")
            @test _mp_canonical(text) === nothing
        end
    end

    # Each value with names has a type of its own, which Julia compiles code for, so the
    # values are few and each of their texts is broken many times.
    choices = _MpChoices(0)
    values = Any[_mp_make_value!(choices, 3) for _ in 1:300]
    texts = map(_mp_print, values)

    @testset "a value that a file writes reads back, and Julia reads the same one" begin
        @test [text for (value, text) in zip(values, texts) if repr(_mp_read(text)) != repr(value)] == String[]
        @test [text for text in texts if _mp_print_tree(_mp_parse(text)) != _mp_print_julia_tree(text)] == String[]
    end

    @testset "a broken text is refused, or it means the same in Julia" begin
        broken_texts = [_mp_break_text!(choices, _mp_pick!(choices, texts)) for _ in 1:10000]
        accepted_texts = filter(text -> _mp_parse(text) !== :refused, broken_texts)
        @test [text for text in accepted_texts if _mp_print_tree(_mp_parse(text)) != _mp_print_julia_tree(text)] == String[]
        @test 1000 < length(accepted_texts) < 9000
    end

end
end

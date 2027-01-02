# Tests the text of a definition with the form of its source: the comments, the docstrings, the line breaks and the short forms.
#
#     julia --startup-file=no tool/converter/test/source-text-tests.jl
#
# The other tests of the converter run this file too. It needs no Giulia.

using Test
isdefined(@__MODULE__, :ConverterModule) || (include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl")); using .ConverterModule)
using .ConverterModule: join_with_source, parse_source, get_parts, read_source_file, read_long_form, has_same_meaning, get_text, drop_brackets, add_comments, join_update

"The converted text `written` with the form of `source`, which has one definition."
function give_form(source::String, written::String)
    joined = join_with_source(only(get_parts(parse_source(source))), written)
    return joined === nothing ? nothing : joined[1]
end

"What the converted text `written` with the form of `source` has in another form than the source."
list_changes(source::String, written::String) = join_with_source(only(get_parts(parse_source(source))), written)[2]

"Whether the two texts have the same meaning in Giulia, because one is the short form of the other."
have_one_form(left::String, right::String) = has_same_meaning(read_long_form(left), read_long_form(right))

@testset "the text of the source" begin
    @testset "a text without a changed part is that of the source" begin
        source = """
            function sum_sizes(items)
                # The boxes come first.
                total = 0x1f   # the frame

                for item in items
                    total +=
                        item.size
                end
                return total
                # The caller closes the list.
            end"""
        @test give_form(source, """
            function sum_sizes(items)
                total = UInt8(31)
                for item in items
                    total = (total + item.size)
                end
                return total
            end""") == source
        for (short, long) in [
                "area(box) = box.width * 2" => "function area(box)\n    return (box.width * 2)\nend",
                "is_in(low, x, high) = low <= x < high" => "function is_in(low, x, high)\n    return ((low <= x) && (x < high))\nend",
                "function visit(items)\n    is_open(items) && return 0\n    is_known(items) || add!(items)\n    return 1\nend" =>
                    "function visit(items)\n    if is_open(items)\n        return 0\n    end\n    if !is_known(items)\n        add!(items)\n    end\n    return 1\nend",
                "function visit(a, b)\n    for x in a, y in b\n        add!(x, y)\n    end\nend" => "function visit(a, b)\n    for x in a\n        for y in b\n            add!(x, y)\n        end\n    end\nend",
                "each(items) = map(item -> item.size, items)" => "function each(items)\n    return map(((item) -> item.size), items)\nend",
                "each(items) = map(items) do item\n    # the size\n    return item.size\nend" => "function each(items)\n    return map(function (item)\n        return item.size\n    end, items)\nend",
                "first_size(items) = @inbounds items[1].size" => "function first_size(items)\n    return items[1].size\nend",
                "draw(box) = show_box(box; size = 1, color)" => "function draw(box)\n    return show_box(box; size = 1, color = color)\nend",
                "help() = \"\"\"\n    a \"box\"\n    and more\"\"\"" => "function help()\n    return \"a \\\"box\\\"\\nand more\"\nend"]
            @test give_form(short, long) == short
        end
    end

    @testset "the text around a changed part is that of the source" begin
        @test give_form("total(box) = Shapes.area(box) +   # both\n    1", "function total(box)\n    return (area(box) + 1)\nend") == "total(box) = area(box) +   # both\n    1"
        # An operation in the place of a value gets brackets when an operator stands beside it.
        @test give_form("twice(box) = 2 * box.size", "function twice(box)\n    return (2 * (a + b))\nend") == "twice(box) = 2 * (a + b)"
        @test give_form("twice(box) = double(box.size)", "function twice(box)\n    return double((a + b))\nend") == "twice(box) = double(a + b)"
        # The converted text has brackets around each sum of two values.
        @test give_form("total(a, b) = a.size + b.size * 2 + Shapes.area(a)   +\n    b.size", "function total(a, b)\n    return (((a.size + (b.size * 2)) + area(a)) + b.size)\nend") ==
            "total(a, b) = a.size + b.size * 2 + area(a)   +\n    b.size"
        # The last value gets a `return`.
        @test give_form("function area(box)\n    # in meters\n    box.width * 2   # both sides\nend", "function area(box)\n    return (box.width * 2)\nend") ==
            "function area(box)\n    # in meters\n    return box.width * 2   # both sides\nend"
        @test give_form("function add!(box)\n    box.count += 1   # one more\nend", "function add!(box)\n    box.count = (box.count + 1)\n    return nothing\nend") ==
            "function add!(box)\n    box.count += 1   # one more\n    return nothing\nend"
        @test give_form("name(box) = box.size > 9 ? \"many\" :\n    box.size + 1 > 5 ? \"some\" : \"few\"",
            "function name(box)\n    if (box.size > 9)\n        return \"many\"\n    elseif (box.count > 5)\n        return \"some\"\n    else\n        return \"few\"\n    end\nend") ==
            "name(box) = box.size > 9 ? \"many\" :\n    box.count > 5 ? \"some\" : \"few\""
        # A `do` block is a block of lines, so its value needs a `return`, and a value behind a `->` has none.
        @test give_form("add_all(items) = sum(items) do item\n    item.size   # in meters\nend", "function add_all(items)\n    return sum(((item) -> item.size), items)\nend") ==
            "add_all(items) = sum(items) do item\n    return item.size   # in meters\nend"
        @test give_form("function measure(texts)\n    get_size(text) = length(text)   # in letters\n    return map(get_size, texts)\nend",
            "function measure(texts)\n    function get_size(text)::Any\n        return length(text)\n    end\n    return map(get_size, texts)\nend") ==
            "function measure(texts)\n    get_size(text)::Any = length(text)   # in letters\n    return map(get_size, texts)\nend"
        # A line that the converter adds stands before the statement that needs it, and behind its comment.
        source = "function choose(count)\n    # The name.\n    name = find(count > 1 ? \"many\" : \"one\")\n    return name   # as a text\nend"
        written = "function choose(count)\n    if (count > 1)\n        temporary_1 = \"many\"\n    else\n        temporary_1 = \"one\"\n    end\n    name = find(temporary_1)\n    return name\nend"
        @test give_form(source, written) ==
            "function choose(count)\n    # The name.\n    if (count > 1)\n        temporary_1 = \"many\"\n    else\n        temporary_1 = \"one\"\n    end\n    name = find(temporary_1)\n    return name   # as a text\nend"
    end

    @testset "a keyword without a `;` keeps its place around a changed part" begin
        for (source, written, form) in [
                ("draw(box) = show_box(box, size = 1)", "function draw(box)\n    return show_box_2(box; size = 1)\nend", "draw(box) = show_box_2(box, size = 1)"),
                ("draw(box) = Box(\n    size = 1,\n    color = red)", "function draw(box)\n    return Box(; size = 1, color = red_2)\nend", "draw(box) = Box(\n    size = 1,\n    color = red_2)"),
                ("draw(box) = show_box(size = 1, box; color)", "function draw(box)\n    return show_box(box_2; size = 1, color = color)\nend", "draw(box) = show_box(size = 1, box_2; color)")]
            @test give_form(source, written) == form
        end
    end

    @testset "the reasons of another text" begin
        @test isempty(list_changes("area(box) = box.width * 2", "function area(box)\n    return (box.width * 2)\nend"))
        @test list_changes("function area(box)\n    box.width * 2\nend", "function area(box)\n    return (box.width * 2)\nend") == ["a `return` in front of a value"]
        @test list_changes("function visit(box)\n    is_open(box) && return\n    show_box(box)\nend", "function visit(box)\n    if is_open(box)\n        return nothing\n    end\n    show_box(box)\n    return nothing\nend") ==
            ["a `return nothing` for a `return`", "a new line with `return` at the end"]
        # The inner part that has no common shape is no reason, because the part around it has another text.
        @test list_changes("function choose(count)\n    log_count(count)\n    name = find(count > 1 ? \"many\" : \"one\")\n    return Shapes.fill(name)\nend",
            "function choose(count)\n    if (count > 1)\n        temporary_1 = \"many\"\n    else\n        temporary_1 = \"one\"\n    end\n    name = find(temporary_1)\n    return fill(name)\nend") ==
            ["a statement that goes away", "a line that the converter adds", "another text for a part: `?`", "another text for a part: `.`"]
        @test list_changes("get_size(items) = @boundscheck items.size", "function get_size(items)\n    return items.size\nend") == ["a mark of Julia that goes away"]
        @test list_changes("grow(items) = first(push!(items, 1))", "function grow(items)\n    push!(items, 1)\n    return first(items)\nend") == ["the long form of a short method"]
    end

    @testset "a statement that goes away" begin
        @test give_form("function visit(box)\n    log(box)\n\n    # The size.\n    size = box.size\n    log(size)\n    return size\nend", "function visit(box)\n    size = box.size\n    return size\nend") ==
            "function visit(box)\n\n    # The size.\n    size = box.size\n    return size\nend"
        @test give_form("visit(box) = (log(box); size = box.size; log(size); size)", "function visit(box)\n    size = box.size\n    return size\nend") == "visit(box) = (size = box.size; size)"
    end

    @testset "a text that Giulia writes in another way" begin
        # A text and a character with a backslash are the same in both languages.
        @test isempty(list_changes("is_path(sign, name) = sign == '\\\\' || name == \"a\\\\b\"", "function is_path(sign, name)\n    return ((sign == '\\\\') || (name == \"a\\\\b\"))\nend"))
        @test give_form("clear(name) = \"\\e[2K\" * name", "function clear(name)\n    return (\"\\x1b[2K\" * name)\nend") == "clear(name) = \"\\e[2K\" * name"
        @test give_form("break_line(name) = \"\\n\\\"\\\\\" * name", "function break_line(name)\n    return (\"\\n\\\"\\\\\" * name)\nend") == "break_line(name) = \"\\n\\\"\\\\\" * name"
        @test give_form("add_all(first, others...) = +(first, others...) # all", "function add_all(first, others...)\n    return (+)(first, others...)\nend") == "add_all(first, others...) = (+)(first, others...)"
        # The converted text takes the place of a number with a base of 16 and a power, and of a name before a sign. The text around it stays.
        for (part, text) in ["0x1p63" => "9.223372036854776e18", "-0x1p63" => "-9.223372036854776e18", "\"\$name→\"" => "\"\$(name)→\""]
            @test give_form("find(name) = look(name, $part)", "function find(name)\n    return look(name, $text)\nend") == "find(name) = look(name, $text)"
        end
        @test give_form("find(name) = \"\$name, \$name!\"", "function find(name)\n    return \"\$(name), \$(name!)\"\nend") == "find(name) = \"\$name, \$name!\""
        # A pattern with three quotes and a mark with brackets stay. A function inside of a method has no `@noinline`, and a method has one.
        @test give_form("find(name) = match(r\"\"\"^a\"b\"\"\"x, name)", "function find(name)\n    return match(r\"^a\\\"b\"x, name)\nend") == "find(name) = match(r\"\"\"^a\"b\"\"\"x, name)"
        @test give_form("function fill!(box)\n    @inbounds(box.items[1] = 2)   # the first\n    return @inbounds(box.items[1]) + 1\nend",
            "function fill!(box)\n    box.items[1] = 2\n    return (box.items[1] + 1)\nend") == "function fill!(box)\n    @inbounds(box.items[1] = 2)   # the first\n    return @inbounds(box.items[1]) + 1\nend"
        @test give_form("function check(box)\n    # no code of its own\n    @noinline function fail(name)\n        return error(name)\n    end\n    return fail(box)\nend",
            "function check(box)\n    function fail(name)\n        return error(name)\n    end\n    return fail(box)\nend") ==
            "function check(box)\n    # no code of its own\n    function fail(name)\n        return error(name)\n    end\n    return fail(box)\nend"
        @test give_form("@noinline fail(name) = error(name)", "function fail(name)\n    return error(name)\nend") == "@noinline fail(name) = error(name)"
        # An array stays alive in a `GC.@preserve`, so the mark stays with its variables: before a block, before one value and behind an assignment.
        @test give_form("function keep!(held)\n    events = held.events\n    GC.@preserve events begin\n        for index in 1:held.count\n            is_kept(pointer(events, index)) && push!(held.kept, events[index])\n        end\n    end\n    nothing\nend",
            "function keep!(held)\n    events = held.events\n    begin\n        for index in 1:held.count\n            if is_kept(pointer(events, index))\n                push!(held.kept, events[index])\n            end\n        end\n    end\n    return nothing\nend") ==
            "function keep!(held)\n    events = held.events\n    GC.@preserve events begin\n        for index in 1:held.count\n            is_kept(pointer(events, index)) && push!(held.kept, events[index])\n        end\n    end\n    return nothing\nend"
        @test give_form("read_first(items) = GC.@preserve items unsafe_load(pointer(items))", "function read_first(items)\n    return unsafe_load(pointer(items))\nend") == "read_first(items) = GC.@preserve items unsafe_load(pointer(items))"
        @test give_form("function read_first(items, others)\n    first = GC.@preserve items others begin\n        add(pointer(items), pointer(others), 0x01)\n    end\n    first + 1\nend",
            "function read_first(items, others)\n    first = add(pointer(items), pointer(others), UInt8(1))\n    return (first + 1)\nend") ==
            "function read_first(items, others)\n    first = GC.@preserve items others begin\n        add(pointer(items), pointer(others), 0x01)\n    end\n    return first + 1\nend"
    end

    @testset "the brackets that no reader needs" begin
        for (text, short) in ["if (a < b)\n    f((a + 1), (-1))\nend" => "if a < b\n    f(a + 1, -1)\nend", "x = ((a + b) * c)" => "x = (a + b) * c", "return ((a::Int), (b ? c : d))" => "return (a::Int, b ? c : d)",
                "f(((x) -> (x + 1)), y; size = (a && b))" => "f((x) -> x + 1, y; size = a && b)", "a == (b && c)" => "a == (b && c)", "x = (a = 1;)" => "x = (a = 1;)", "f((a...), (b,))" => "f(a..., (b,))",
                "f(([(a + 1) for a in b])..., (Int[1])...)" => "f([a + 1 for a in b]..., Int[1]...)", "([1, 2])[1]" => "([1, 2])[1]", "(a + b)..." => "(a + b)..."]
            @test drop_brackets(text) == short
        end
    end

    @testset "a block in one line" begin
        @test give_form("add(box) = (box.count += 1; box)", "function add(box)\n    box.count = (box.count + 1)\n    return box\nend") == "add(box) = (box.count += 1; box)"
        @test give_form("split(pair) = (((a, b), c) = pair; a + c)", "function split(pair)\n    temporary_1, c = pair\n    a, b = temporary_1\n    return (a + c)\nend") ==
            "split(pair) = ((temporary_1, c) = pair; (a, b) = temporary_1; a + c)"
        # The block gives the value of its last statement without a `return`.
        @test give_form("set!(list, item) = (push!(list, item); show(list))", "function set!(list, item)\n    push!(list, item)\n    show(list)\n    return nothing\nend") ==
            "set!(list, item) = (push!(list, item); show(list); nothing)"
        @test give_form("log(text) = (@info text; text)", "function log(text)\n    return text\nend") == "log(text) = (text)"
    end

    @testset "a short method whose head or body needs the long form" begin
        @test give_form("get_held(holder) = holder.value", "function get_held(holder::Holder{T})::T where {T}\n    return holder.value\nend") ==
            "function get_held(holder::Holder{T})::T where {T}\n    return holder.value\nend"
        @test give_form("check(count) = (@assert count == 1; \"one\")", "function check(count)\n    if !(count == 1)\n        stop()\n    end\n    return \"one\"\nend") ==
            "function check(count)\n    if !(count == 1)\n        stop()\n    end\n    return \"one\"\nend"
        @test give_form("grow(items::Vector{<:Any}) = first(push!(items, 1))", "function grow(items::Vector{<:Any})\n    push!(items, 1)\n    return first(items)\nend") ==
            "function grow(items::Vector{<:Any})\n    push!(items, 1)\n    return first(items)\nend"
    end

    @testset "the head of a struct and of a method gets no brackets" begin
        @test give_form("struct Holder\n    value\nend", "struct Holder{T<:Real} <: Item\n    value::T\nend") == "struct Holder{T<:Real} <: Item\n    value::T\nend"
        @test give_form("abstract type Item end", "abstract type Item <: Thing end") == "abstract type Item <: Thing end"
        @test give_form("make(::Val{K}; options...) where {K} = error(\"no \$K\")", "function make(::Val{K}; options...)::Never where {K}\n    error(\"no \$K\")\nend") ==
            "function make(::Val{K}; options...)::Never where {K}\n    error(\"no \$K\")\nend"
        # The name of an option stands for `size = size` in a call of the head too.
        @test isempty(list_changes("make(size; pen = make_pen(; size)) = pen", "function make(size; pen = make_pen(; size = size))\n    return pen\nend"))
    end

    @testset "the value of the last statement" begin
        @test give_form("function choose(count)\n    check(count)\n    count > 1 ? \"many\" : \"one\"\nend", "function choose(count)\n    check(count)\n    return ((count > 1) ? \"many\" : \"one\")\nend") ==
            "function choose(count)\n    check(count)\n    return count > 1 ? \"many\" : \"one\"\nend"
        @test give_form("function choose(count)\n    # The count.\n    count > 1 ? \"many\" : \"one\"\nend", "function choose(count)\n    if count > 1\n        return \"many\"\n    else\n        return \"one\"\n    end\nend") ==
            "function choose(count)\n    # The count.\n    if count > 1\n        return \"many\"\n    else\n        return \"one\"\n    end\nend"
        # An `&&` in a `try` whose value nothing uses is an `if`.
        source = "function visit(store)\n    try\n        store.wake()\n    catch failure\n        is_known(failure) || rethrow()\n    end\n    return nothing\nend"
        @test give_form(source, "function visit(store)\n    try\n        store.wake()\n    catch failure\n        if !is_known(failure)\n            rethrow()\n        end\n    end\n    return nothing\nend") == source
        # A last `if` with a `return` in each branch leaves the method, so a block in brackets has no place for it.
        @test startswith(give_form("visit(x) = (log(x); if x; 1 else 2 end)", "function visit(x)\n    log(x)\n    if x\n        return 1\n    else\n        return 3\n    end\nend"), "function visit(x)\n")
    end

    @testset "a body without a statement" begin
        written = "function visit(box)\n    return nothing\nend"
        @test give_form("function visit(box) end", written) == "function visit(box) return nothing end"
        @test give_form("function visit(box)\nend", written) == written
        @test give_form("function visit(box)   # The base does nothing.\nend", written) == "function visit(box)   # The base does nothing.\n    return nothing\nend"
    end

    @testset "an update of a place with a call" begin
        for (lines, operator, text) in [(["    temporary_1 = f()", "    box.items[temporary_1] = (box.items[temporary_1] + g())"], :+=, "box.items[f()] += g()"),
                (["temporary_1 = find(x)", "temporary_1.count = (temporary_1.count * (a + b))"], :*=, "find(x).count *= (a + b)"), (["temporary_1 = (a = b;)", "x[temporary_1] = (x[temporary_1] - 1)"], :-=, "x[(a = b;)] -= 1"),
                (["temporary_1 = f()", "x[temporary_1] = div(x[temporary_1], 2)"], :÷=, nothing), (["g()", "x[temporary_1] = (x[temporary_1] - 1)"], :-=, nothing)]
            @test join_update(lines, operator) == text
        end
    end

    @testset "a block in brackets with a `return` in a branch of its last statement" begin
        written = "if a isa Dict\n            return g(a)\n        else\n            return false\n        end"
        @test give_form("function f(x)\n    return h(_ -> (a = g(x);\n        a isa Dict && g(a)))\nend", "function f(x)\n    return h(function (::Any)\n        a = g(x)\n        $written\n    end)\nend") ==
            "function f(x)\n    return h(function (::Any)\n        a = g(x)\n        $written\n    end)\nend"
        @test give_form("f(x) = (a = g(x); a isa Dict && g(a))", "function f(x)\n    a = g(x)\n    if a isa Dict\n        return g(a)\n    else\n        return false\n    end\nend") ==
            "function f(x)\n    a = g(x)\n    if a isa Dict\n        return g(a)\n    else\n        return false\n    end\nend"
    end

    @testset "two texts without a common shape" begin
        @test give_form("@define_reader size", "function read_size(label)\n    return label.size\nend") === nothing
        @test give_form("const LIMIT = 3", "function LIMIT()\n    return 3\nend") === nothing
        # A struct that a macro of the program changes keeps its comments.
        @test give_form("@document struct Box   # a box\n    width::Int   # in meters\nend", "mutable struct Box\n    width::Cell{Int}\nend") === nothing
        @test give_form("@document mutable struct Box   # a box\n    width::Int   # in meters\nend", "mutable struct Box\n    width::Cell{Int}\nend") ==
            "mutable struct Box   # a box\n    width::Cell{Int}   # in meters\nend"
    end

    @testset "the long form of a text" begin
        @test have_one_form("f(a, b = 1; c) = a ≤ b", "function f(a, b = 1; c)\n    return a <= b\nend")
        @test !have_one_form("f(a; c) = a", "f(a; c = c) = a") && !have_one_form("f(a) = g(a; c)", "f(a) = g(a, c)")
        # A block of lines gives no value without a `return`, and a value behind a `=` needs none.
        @test !have_one_form("function f(a)\n    a + 1\nend", "function f(a)\n    return a + 1\nend") && have_one_form("f(a) = a + 1", "function f(a)\n    return a + 1\nend")
        @test !have_one_form("f(a) = begin\n    a + 1\nend", "f(a) = a + 1") && have_one_form("f(a) = (g(a); a)", "function f(a)\n    g(a)\n    return a\nend")
        # A converted text with only a call in the body has a call that gives no value.
        @test have_one_form("f(a) = g(a)", "function f(a)\n    g(a)\nend") && !have_one_form("function f(a)\n    g(a)\nend", "f(a) = g(a)")
        @test have_one_form("f(a) = a ? 1 : b(a) ? 2 : 3", "function f(a)\n    if a\n        return 1\n    elseif b(a)\n        return 2\n    else\n        return 3\n    end\nend")
        @test have_one_form("f(a) = a + 1 + 2", "f(a) = (a + 1) + 2") && !have_one_form("f(a) = a + 1 + 2", "f(a) = a + (1 + 2)") && !have_one_form("f(a) = a - 1 + 2", "f(a) = (a + 1) - 2")
        # `a && b` as a value is no `if`.
        @test !have_one_form("f(a) = a && b(a)", "function f(a)\n    if a\n        return b(a)\n    end\nend")
        @test have_one_form("f(a) = (; a, a.size, b = 2, c(a)...)", "f(a) = (a = a, size = a.size, b = 2, c(a)...)") && !have_one_form("f(a) = (; a, b = 2)", "f(a) = (b = 2, a = a)")
        @test !have_one_form("f(a) = a + 1", "f(a) = a + 2") && read_long_form("f(a = ") === nothing
    end

    @testset "the comments of a file" begin
        mktempdir() do folder
            path = joinpath(folder, "Boxes.jl")
            write(path, """
                # The boxes of the sample.

                using Test
                # The names.
                export Box
                # group of the sides

                # A box.
                "The size of a box."
                struct Box
                    size::Int
                end   # no more fields

                area(box) = box.size   # as a square
                # The end.
                """)
            file = read_source_file(path)
            @test length(file.parts) == 2 && file.lost_count == 2            # the comment of the `export`, and the one at the end
            box, area = file.parts
            @test box.comment == "# The boxes of the sample.\n\n# group of the sides\n\n# A box.\n" && box.behind == "# no more fields" && box.lines == 9:12
            @test area.comment == "" && area.behind == "# as a square" && area.lines == 14:14
            # The program in Giulia has no module, so the docstring of a module and the comment above it are lost.
            write(path, "# A drawing.\n\"\"\"\nThe shapes.\n\"\"\"\nmodule Shapes\n\nusing Test\n\n# The count of the sides.\nconst SIDES = 4\n\nend\n")
            shapes = read_source_file(path)
            @test only(shapes.parts).comment == "# The count of the sides.\n" && get_text(only(shapes.parts).node) == "const SIDES = 4" && shapes.lost_count == 4
            # Julia reads the end of a line of Windows in a docstring as `\\n`.
            write(path, "\"\"\"\r\n    area(box)\r\n\r\nThe area.\r\n\"\"\"\r\narea(box) = box.size\r\n")
            @test get_text(only(read_source_file(path).parts).node) == "\"\"\"\n    area(box)\n\nThe area.\n\"\"\"\narea(box) = box.size"
            # Only one definition of a statement gets the comments. A line with `# group` has a meaning in a text for Giulia.
            @test add_comments(box, "struct Box end", true) == "# The boxes of the sample.\n\n#  group of the sides\n\n# A box.\n\"The size of a box.\"\nstruct Box end   # no more fields"
            @test add_comments(box, "struct Box end", false) == "struct Box end"
        end
    end
end

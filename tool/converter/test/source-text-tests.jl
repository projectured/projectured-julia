# Tests the text of a definition with the form of its source: the comments, the docstrings, the line breaks and the short forms.
#
#     julia --startup-file=no tool/converter/test/source-text-tests.jl
#
# The other tests of the converter run this file too. It needs no Giulia.

using Test
isdefined(@__MODULE__, :ConverterModule) || (include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl")); using .ConverterModule)
using .ConverterModule: join_with_source, parse_source, get_parts, read_source_file, read_long_form, has_same_meaning, get_text, add_comments

"The converted text `written` with the form of `source`, which has one definition."
give_form(source::String, written::String) = join_with_source(only(get_parts(parse_source(source))), written)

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

    @testset "a block in one line" begin
        @test give_form("add(box) = (box.count += 1; box)", "function add(box)\n    box.count = (box.count + 1)\n    return box\nend") == "add(box) = (box.count += 1; box)"
        @test give_form("split(pair) = (((a, b), c) = pair; a + c)", "function split(pair)\n    temporary_1, c = pair\n    a, b = temporary_1\n    return (a + c)\nend") ==
            "split(pair) = ((temporary_1, c) = pair; (a, b) = temporary_1; a + c)"
        @test give_form("log(text) = (@info text; text)", "function log(text)\n    return text\nend") == "log(text) = (text)"
    end

    @testset "a short method whose head or body needs the long form" begin
        @test give_form("get_held(holder) = holder.value", "function get_held(holder::Holder{T})::T where {T}\n    return holder.value\nend") ==
            "function get_held(holder::Holder{T})::T where {T}\n    return holder.value\nend"
        @test give_form("grow(items::Vector{<:Any}) = first(push!(items, 1))", "function grow(items::Vector{<:Any})\n    push!(items, 1)\n    return first(items)\nend") ==
            "function grow(items::Vector{<:Any})\n    push!(items, 1)\n    return first(items)\nend"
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
        # `a && b` as a value is no `if`.
        @test !have_one_form("f(a) = a && b(a)", "function f(a)\n    if a\n        return b(a)\n    end\nend")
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
            # Only one definition of a statement gets the comments. A line with `# group` has a meaning in a text for Giulia.
            @test add_comments(box, "struct Box end", true) == "# The boxes of the sample.\n\n#  group of the sides\n\n# A box.\n\"The size of a box.\"\nstruct Box end   # no more fields"
            @test add_comments(box, "struct Box end", false) == "struct Box end"
        end
    end
end

module EvaluationTest
using Test
using ..EvaluationProgram: count_compiled_codes, find_scratch_value, make_formula_code, make_scratch_module, make_shape_module, run_statements

# The code of one evaluation gives names to the module, and the code of the next one sees them.
function test_kept_names()
    scratch = make_scratch_module()
    @test run_statements(scratch, :(kept = 40), :(kept + 2), :(const label = "a")) == [40, 42, "a"]
    block = quote
        kept = kept + 1
        (kept, label)
    end
    @test run_statements(scratch, block, :((one, two) = (1, 2)), :two) == [(41, "a"), (1, 2), 2]
    @test find_scratch_value(scratch, :kept) == 41 && find_scratch_value(scratch, :lost) === nothing
    # Two modules with one name have names of their own.
    @test find_scratch_value(make_scratch_module(), :kept) === nothing
    @test_throws UndefVarError run_statements(make_scratch_module(), :(kept + 1))
end

function test_objects_in_code()
    scratch = make_scratch_module()
    items = [1, 2, 3]
    @test only(run_statements(scratch, :(kept = $items))) === items
    @test last(run_statements(scratch, :(push!(kept, 4)), :(length(kept)))) == 4 && length(items) == 4
    count = length(items)
    @test only(run_statements(scratch, :(map(item -> item + $count, kept)))) == [5, 6, 7, 8]
    @test only(run_statements(scratch, :((size = 2, items = kept).size))) == 2
    @test only(run_statements(scratch, :(Base.string(kept[1], :a)))) == "1a"
    @test only(run_statements(scratch, QuoteNode(:a))) === :a
    # A block of a function has the value of its last line, as in Julia.
    lines = :(map(kept) do item
        twice = 2 * item
        twice + 1
    end)
    @test only(run_statements(scratch, lines)) == [3, 5, 7, 9]
end

function test_names_of_modules()
    scratch = make_shape_module()
    @test only(run_statements(scratch, :(number + 1))) == 3.718281828459045
    @test run_statements(scratch, :(Shapes.count_corners([1, 2])), :(Shapes.corner_limit + 1)) == [2, 4]
    @test last(run_statements(scratch, :(using .Shapes: count_corners, corner_limit as limit), :(count_corners([1, 2, 3]) + limit))) == 6
    @test last(run_statements(scratch, :(using .Shapes), :(SampleCorner(3).x))) == 3
    @test only(run_statements(scratch, :(SampleCorner(3) isa SampleCorner)))
end

# A loop at the top level writes the names that the module has, as at the prompt of Julia.
function test_written_names()
    scratch = make_scratch_module()
    run_statements(scratch, :(total = 0), :(items = [1, 2, 3]))
    make_soft(code) = Expr(:block, Expr(:softscope, true), code)
    loop = :(for item in items
        total += item
        lost = item
    end)
    @test run_statements(scratch, make_soft(loop), :total) == [nothing, 6]
    @test find_scratch_value(scratch, :lost) === nothing
    @test last(run_statements(scratch, make_soft(:(while total < 10
        total = total + 1
    end)), :total)) == 10
    @test_throws ErrorException run_statements(scratch, make_soft(:(for item in items
        total = 100 * item
        item == 2 && error("stop")
    end)))
    @test find_scratch_value(scratch, :total) == 200
    @test last(run_statements(scratch, :(if total > 100
        kind = "large"
    else
        kind = "small"
    end), :kind)) == "large"
end

function test_code_of_a_text()
    scratch = make_scratch_module()
    run_text(text) = last(run_statements(scratch, Meta.parseall(text).args...))
    @test run_text("first_number = 2\nsecond = first_number + 1    # a comment\nfirst_number * second\n") == 6
    @test run_text("numbers = map(x -> x * second, [1, 2])\n\nsum(numbers)") == 9
    @test run_text("using Dates\nimport Base: string\nstring(second, :a)") == "3a"
    @test run_text("map([1, 2]) do number\n    twice = 2 * number\n    return twice + 1\nend") == [3, 5]
    @test run_text("(; size = second).size") == 3
    @test_throws Exception run_text("kept = 5\nkept = (")
    @test find_scratch_value(scratch, :kept) == 5            # the statements before the error run
end

add_scaled(number, other = 10; scale = 1) = scale * (number + other)

function test_functions_in_a_module()
    scratch = make_scratch_module()
    run_statements(scratch, :(add_twice(number::Real) = $(add_scaled)(number; scale = 2)),
        :(const add_some = (number, other = 1; kwargs...) -> $(add_scaled)(number, other; kwargs...)))
    @test run_statements(scratch, :(add_twice(1)), :(add_some(1)), :(add_some(1, 2; scale = 3)), :(map(add_twice, [1, 2]))) == [22, 2, 9, [22, 24]]
end

# A `QuoteNode` in the code is a value, not a text. One code gets values of different types one after the other, and each result has the type of its own value.
function test_types_of_quoted_values()
    scratch = make_scratch_module()
    run_with(value) = only(run_statements(scratch, make_formula_code(:kept, value, :((kept, [kept, kept], string(kept))))))
    for (value, text) in Any[(2, "2"), (2.5, "2.5"), ("a", "a"), (true, "true"), ('c', "c"), (0x07, "7"), (Int8(-3), "-3"), (1.5f0, "1.5"), (nothing, "nothing"), (3, "3"), (-0.0, "-0.0"), (-4, "-4"), ("", "")]
        found = run_with(value)
        @test found[1] === value && found[3] == text
        @test eltype(found[2]) === typeof(value) && length(found[2]) == 2 && found[2][2] === value
    end
    @test isnan(run_with(NaN)[1]) && run_with(Inf)[1] === Inf
    @test only(run_statements(scratch, make_formula_code(:kept, 7, :(kept / 2)))) === 3.5
    @test only(run_statements(scratch, make_formula_code(:kept, 7.0, :(kept / 2)))) === 3.5
    # The compiler of Giulia finds this error before the code runs, so the exception is another one than in Julia.
    @test_throws Exception run_statements(scratch, make_formula_code(:kept, "a", :(kept / 2)))
    # A number that stands in the code without a `QuoteNode`, of a type with a text and of one without.
    @test run_statements(scratch, :($(Int8(-3)) + 1), :($(0x07) + 0x01), :([$(Int8(5))])) == [-2, 0x08, [5]]
    @test only(run_statements(scratch, :([$(Int8(5))]))) isa Vector{Int8}
end

mutable struct Corner
    x::Int
    name::String
end

# The name of a field and a symbol are names in the code, and the value of a `QuoteNode` is not.
function test_quoted_names()
    scratch = make_scratch_module()
    corner = Corner(3, "first")
    run_statements(scratch, :(corner = $corner))
    @test run_statements(scratch, :(corner.x), :(corner.name)) == [3, "first"]
    @test run_statements(scratch, Expr(Symbol("."), :corner, QuoteNode(:x)), :(getproperty(corner, $(QuoteNode(:name))))) == [3, "first"]
    @test run_statements(scratch, :(corner.x = $(QuoteNode(5))), :(corner.x + $(QuoteNode(1)))) == [5, 6]
    @test corner.x == 5
    @test only(run_statements(scratch, make_formula_code(:place, corner, :(place.x * 2)))) == 10
    @test [only(run_statements(scratch, make_formula_code(:kept, name, :((kept, kept === :x))))) for name in (:x, :name)] == [(:x, true), (:name, false)]
    @test only(run_statements(scratch, :((; x = $(QuoteNode(4)), y = :x).x))) == 4
end

# The code gets the object itself, so a change in the code is a change of the object.
function test_objects_by_quote()
    scratch = make_scratch_module()
    items = [1, 2]
    @test only(run_statements(scratch, QuoteNode(items))) === items
    @test only(run_statements(scratch, make_formula_code(:list, items, :list))) === items
    @test only(run_statements(scratch, make_formula_code(:list, items, :(push!(list, 3); length(list))))) == 3 && items == [1, 2, 3]
    other = [7]
    @test only(run_statements(scratch, make_formula_code(:list, other, :(push!(list, 3); length(list))))) == 2 && other == [7, 3] && length(items) == 3
    code = :(a + b)
    @test only(run_statements(scratch, make_formula_code(:part, code, :part))) == code
end

# Two values in one code, and values inside a function that lives longer than its code.
function test_quoted_values_in_functions()
    scratch = make_scratch_module()
    subtract(first, second) = only(run_statements(scratch, Expr(:call, :-, QuoteNode(first), QuoteNode(second))))
    @test [subtract(5, 3), subtract(3, 5), subtract(5, 2.5), subtract(4, 4)] == [2, -2, 2.5, 0]
    @test subtract(5, 3) isa Int && subtract(5, 2.5) isa Float64
    make_adder(value) = only(run_statements(scratch, :(item -> item + $(QuoteNode(value)))))
    adders = [make_adder(1), make_adder(2), make_adder(0.5)]
    @test [Base.invokelatest(adder, 10) for adder in adders] == [11, 12, 10.5]
    @test only(run_statements(scratch, :(map(item -> item * $(QuoteNode(2)) + $(QuoteNode(1)), [1, 2])))) == [3, 5]
    @test only(run_statements(scratch, :(map([1, 2]) do item
        twice = $(QuoteNode(2)) * item
        twice + $(QuoteNode(10))
    end))) == [12, 14]
    run_statements(scratch, :(scale(number) = number * $(QuoteNode(3))), :(scale_twice(number) = scale(number) * $(QuoteNode(2))))
    @test run_statements(scratch, :(scale(2)), :(scale_twice(2)), :(map(scale, [1, 2]))) == [6, 12, [3, 6]]
    run_statements(scratch, :(total = 0), Expr(:block, Expr(:softscope, true), :(for item in $(QuoteNode([1, 2]))
        total += item * $(QuoteNode(10))
    end)))
    @test find_scratch_value(scratch, :total) == 30
end

# A formula with a new value of its input is no new code.
function test_codes_of_formulas()
    scratch = make_scratch_module()
    compute_sheet(value) = [only(run_statements(scratch, make_formula_code(:A, value, :(A * $index)))) for index in 1:20]
    @test compute_sheet(2) == [2 * index for index in 1:20]
    count = count_compiled_codes()
    @test compute_sheet(3) == [3 * index for index in 1:20] && compute_sheet(4) == [4 * index for index in 1:20]
    @test count_compiled_codes() == count
    @test compute_sheet(0.5) == [0.5 * index for index in 1:20]
end

end # module

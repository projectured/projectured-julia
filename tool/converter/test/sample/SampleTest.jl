"The tests of the small program."
module SampleTest

using Test
using ..SampleProgram
using ..SampleProgram: Box, Holder, Label, Texts, describe, get_area, get_label_size, get_width, is_continuation, measure_box

"A type that only the tests have, below a type of the program."
struct Square <: SampleProgram.Shape
    side::Int
end
SampleProgram.get_area(square::Square) = square.side * square.side

"A type whose values only `test_other` makes, so the part `boxes` has neither the type nor its method."
struct Triangle <: SampleProgram.Shape
    base::Int
    height::Int
end
SampleProgram.get_area(triangle::Triangle) = div(triangle.base * triangle.height, 2)

function test_boxes()
    @testset "boxes" begin
        box = Box(3)
        @test get_area(box) == 9
        @test measure_box(box) == 9

        @testset "a set with the variable of the function" begin
            @test box.width == 3
        end

        @testset "a set that can stand alone" begin
            small = Box(1)
            @test get_area(small) == 1
            @test get_area(Square(2)) == 4
        end

        @testset "a set with a form that Giulia does not have" begin
            holder = Holder(3)
            @test holder.value == 3
        end
    end
end

function test_labels()
    @test describe(nothing) == "none"
    @test describe(Label(20, "x")) == "large"
    @test get_label_size(Label(1, "abc")) == 3
    @test_throws ErrorException error("a fault")
end

function test_library()
    @test get_width("") == 0
    @test get_width("a long line of text") == 19
    @test isempty(Texts(String[])) && !isempty(Texts(["a"]))
    @test is_continuation(Label(1, "")) && !is_continuation(Label(1, "a"))
end

function test_other()
    @test SampleProgram.get_label_type() === Label
    @test get_area(Triangle(2, 3)) == 3
end

end # module

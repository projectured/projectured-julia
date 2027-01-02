"The tests of the small program with `@eval`."
module EvaluatedTest

using Test
using ..EvaluatedProgram: EvaluatedProgram, Box, BreadBasket, Foot, FruitBasket, Meter

test_made_methods() = @testset "methods from a loop" begin
    box = Box(2, 5)
    @test EvaluatedProgram.get_width(box) == 2 && EvaluatedProgram.get_height(box) == 5
    @test EvaluatedProgram.describe(box, Val(:width)) == "2 wide" && EvaluatedProgram.describe(box, Val(:height)) == "5 high"
    @test EvaluatedProgram.get_factor() == 3 && EvaluatedProgram.get_size(box) == 10
end

test_made_types() = @testset "types from a loop" begin
    @test Meter("12").count == 12 && string(Meter(3)) == "3 meter" && repr(Foot("4")) == "4 foot"
    @test Meter(3) == Meter("3") && Meter(1) < Meter(2) && !(Foot(2) < Foot(1))
end

test_values_in_code() = @testset "functions and types in the code" begin
    @test EvaluatedProgram.join_sizes(+, 2, 5) == 7 && EvaluatedProgram.join_sizes(max, 2.5, 1.0) == 2.5
end

test_macro_methods() = @testset "methods from a macro in a loop" begin
    @test length(FruitBasket([3, 4])) == 2 && isempty(BreadBasket(Int[]))
end

end

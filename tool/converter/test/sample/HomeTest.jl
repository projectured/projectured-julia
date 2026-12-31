module HomeTest
using Test
using ..HomeProgram
using ..HomeProgram: Shapes, Signs, describe_type, find_home, find_outer_module, is_own_value, get_module_path, count_outer_modules, get_box_home, get_circle_home, count_by_struct

function test_homes()
    values = Any[Shapes.Box(1), Shapes.Round.Circle(2), Signs.Box('a'), 3, "text", [1, 2], Dict(1 => 2)]
    @testset "the module of a type that only the run knows" begin
        @test map(value -> find_home(typeof(value)), values[1:3]) == [Shapes, Shapes.Round, Signs]
        @test find_home(typeof(values[4])) === Core && find_home(typeof(values[7])) === Base
        @test describe_type(values[2]) == string(Shapes.Round, ".Circle") && describe_type(values[3]) == string(Signs, ".Box") && describe_type(values[4]) == "Core.Int64"
        @test nameof(find_home(typeof(values[2]))) === :Round
    end
    @testset "the modules around a module" begin
        @test find_outer_module(values[2]) === Shapes && find_outer_module(values[1]) === HomeProgram
        @test map(is_own_value, values) == [true, true, true, false, false, false, false]
        @test endswith(get_module_path(typeof(values[2])), "HomeProgram/Shapes/Round")
        @test count_outer_modules(Shapes.Round) == count_outer_modules(Shapes) + 1
    end
    @testset "the values of each struct" begin
        @test sort!(collect(Base.values(count_by_struct(Any[Shapes.Box(1), Signs.Box('a'), Shapes.Box(2), Dict(1 => 2), Dict("a" => 'b')])))) == [1, 2, 2]
    end
    @testset "the module of a type that the text names" begin
        @test get_box_home() === Shapes && get_circle_home() === Shapes && get_box_home() === find_home(typeof(values[1]))
    end
end
end

module ModuleTest
using Test
using ..ModuleProgram

function test_modules()
    shapes = ModuleProgram.find_shape_module()
    @testset "the names of a module" begin
        @test ModuleProgram.list_exported_names(shapes) == [:Box, :SIDE_COUNT, :measure_box]
        @test :hide_box in names(shapes; all = true) && !(:hide_box in names(shapes))
        @test nameof(shapes) === :Shapes && shapes === ModuleProgram.find_shape_module() && shapes != ModuleProgram.find_color_module()
        @test ModuleProgram.find_owner(:hide_box) == (shapes => false) && ModuleProgram.find_owner(:Box) == (shapes => true) && ModuleProgram.find_owner(:mix_colors) === nothing
    end
    @testset "the values of a module" begin
        @test :LEVEL in names(shapes; all = true) && ModuleProgram.find_value(shapes, :get_level)() == 2
        @test ModuleProgram.is_module(shapes) && !ModuleProgram.is_module(:Shapes) && string(shapes) != ""
        @test ModuleProgram.find_value(shapes, :SIDE_COUNT) == 4 && ModuleProgram.find_value(shapes, :none) === nothing
        @test ModuleProgram.get_shape_value(:SIDE_COUNT) == 4
        @test ModuleProgram.Shapes.get_home() === shapes && ModuleProgram.get_shape_value(:get_home)() === shapes
        @test ModuleProgram.find_value(shapes, :Box) === ModuleProgram.Shapes.Box
        # Both modules have a function `get_label`, so each one has a longer name in Giulia.
        @test ModuleProgram.find_value_name(shapes, :get_label) === :get_label && ModuleProgram.Colors.get_label() == "colors"
        @test ModuleProgram.find_value_name(shapes, :measure_box) === :measure_box && ModuleProgram.find_value_name(shapes, :Box) === :Box
        @test :BoxOrWidth in names(shapes; all = true) && !(:BoxOrWidth in names(shapes))
        @test Symbol("@draw") in names(shapes; all = true) && ModuleProgram.find_value(shapes, :count_letters) isa Function
        @test_throws MethodError ModuleProgram.find_value(shapes, :count_letters)(3)
        @test ModuleProgram.find_value(shapes, :measure_box)(ModuleProgram.Shapes.Box(3), 1) == 5
    end
    @testset "a statement without a text stops alone" begin
        steps = Symbol[]
        @test ModuleProgram.compute_answer(:hit, steps) === :hit && ModuleProgram.compute_answer(3, steps) == 3 && steps == [:read, :read]
    end
end
end

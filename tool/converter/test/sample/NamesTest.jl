module NamesTest
using Test
using ..NamesProgram
using ..NamesProgram: Shapes

get_last_name(text) = String(last(split(text, '.')))

function test_names()
    @testset "a walk over the modules" begin
        @test sort!([nameof(mod) for mod in NamesProgram.collect_modules()]) == [:NamesProgram, :Round, :Shapes]
        @test NamesProgram.collect_structs(Shapes.Shape) == [:Box, :Circle, :Line]
        @test NamesProgram.find_package("NoPackage") === nothing
        type = NamesProgram.load_type(Base.PkgId(Base.UUID("ade2ca70-3891-5945-98fb-dc099432e06a"), "Dates"), :Date)
        @test nameof(type) === :Date && string(type("2026-11-24")) == "2026-11-24"
        @test NamesProgram.find_exported_names(Base.PkgId("NoPackage"), [:Date]) == Symbol[]
    end
    @testset "the values of the names" begin
        @test getglobal(Shapes, :Box) === Shapes.Box && getglobal(Shapes, :Circle) === Shapes.Round.Circle && getglobal(Shapes, :Round) === Shapes.Round
        @test getglobal(Shapes, :EDGE_COUNT) == 4 && !isdefined(Shapes, :width) && Symbol("@draw") in names(Shapes; all = true)
        @test Base.isexported(Shapes, :Box) && !Base.isexported(Shapes, :Line) && !Base.isexported(Shapes, :none)
        @test which(Shapes, :Circle) === Shapes.Round && which(Shapes, :Box) === Shapes
        @test NamesProgram.list_exported_functions(Shapes) == [:measure_box => Shapes]
        @test getglobal(Shapes, :measure_round) isa Function && nameof(getglobal(Shapes, :measure_round)) === :measure_circle
        @test parentmodule(getglobal(Shapes, :measure_round)) === Shapes.Round
    end
    @testset "the docstrings of the names" begin
        boxes = NamesProgram.read_docstrings(Shapes, :measure_box)
        @test length(boxes) == 3 && first(boxes) == (nothing => "Measure a box.") && last(boxes[2]) == "Measure a box and add an edge."
        @test startswith(first(boxes[3]), "Tuple{") && occursin("Circle", first(boxes[3]))
        @test only(NamesProgram.read_docstrings(Shapes, :Round)) == (nothing => "The round shapes.")
        @test only(NamesProgram.read_docstrings(Shapes, :ROUND_COUNT)) == (nothing => "The number of the round shapes.")
        @test isempty(NamesProgram.read_docstrings(Shapes, :Line))
        @test NamesProgram.get_type_binding(Shapes.Round.Circle) == Base.Docs.Binding(Shapes, :Circle)
        @test NamesProgram.read_field_docstrings(Shapes, :Box) == Dict(:width => "The width in points.") && isempty(NamesProgram.read_field_docstrings(Shapes, :Line))
        # `Base` has no table in the program, but the question for a name of it with a docstring of the program has an answer.
        @test NamesProgram.list_documented_functions(Shapes.Round) == [:length, :measure_box]
        # The docstring of a module stands in the module itself.
        @test map(get_last_name, NamesProgram.list_documented_names(Shapes)) == ["Shapes", "Box", "measure_box"]
    end
end
end

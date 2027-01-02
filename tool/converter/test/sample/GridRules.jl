# The rules of the sample program with arrays of two dimensions. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "GridProgram.jl"))
include(joinpath(@__DIR__, "GridTest.jl"))

ProgramRules("the sample program with two dimensions", @__DIR__, Module[GridProgram], [joinpath(@__DIR__, "GridProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("grids" => ProgramPart([:test_boards, :test_declared_types, :test_rules], Module[GridTest], [joinpath(@__DIR__, "GridTest.jl")])))

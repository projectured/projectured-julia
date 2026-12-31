# The rules of the sample program that walks over all its modules. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "NamesProgram.jl"))
include(joinpath(@__DIR__, "NamesTest.jl"))

ProgramRules("the sample program that walks over its modules", @__DIR__, Module[NamesProgram], [joinpath(@__DIR__, "NamesProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("names" => ProgramPart([:test_names], Module[NamesTest], [joinpath(@__DIR__, "NamesTest.jl")]; stops = true)))

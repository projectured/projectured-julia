# The rules of the sample program that calls the type that a function gives. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "LayoutProgram.jl"))
include(joinpath(@__DIR__, "LayoutTest.jl"))

ProgramRules("the sample program with layouts", @__DIR__, Module[LayoutProgram], [joinpath(@__DIR__, "LayoutProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("layouts" => ProgramPart([:test_layouts], Module[LayoutTest], [joinpath(@__DIR__, "LayoutTest.jl")])))

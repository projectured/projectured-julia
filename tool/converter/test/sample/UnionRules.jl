# The rules of the sample program with unions in the arguments. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "UnionProgram.jl"))
include(joinpath(@__DIR__, "UnionTest.jl"))

ProgramRules("the sample program with unions", @__DIR__, Module[UnionProgram], [joinpath(@__DIR__, "UnionProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("unions" => ProgramPart([:test_unions], Module[UnionTest], [joinpath(@__DIR__, "UnionTest.jl")])))

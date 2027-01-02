# The rules of the sample program that asks a value for the module of its type. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "HomeProgram.jl"))
include(joinpath(@__DIR__, "HomeTest.jl"))

ProgramRules("the sample program that asks for a module", @__DIR__, Module[HomeProgram], [joinpath(@__DIR__, "HomeProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("homes" => ProgramPart([:test_homes], Module[HomeTest], [joinpath(@__DIR__, "HomeTest.jl")])))

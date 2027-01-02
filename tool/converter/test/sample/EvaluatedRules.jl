# The rules of the sample program with `@eval`. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "EvaluatedProgram.jl"))
include(joinpath(@__DIR__, "EvaluatedTest.jl"))

ProgramRules("the sample program with @eval", @__DIR__, Module[EvaluatedProgram], [joinpath(@__DIR__, "EvaluatedProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("evaluated" => ProgramPart([:test_made_methods, :test_made_types, :test_values_in_code, :test_macro_methods], Module[EvaluatedTest], [joinpath(@__DIR__, "EvaluatedTest.jl")])))

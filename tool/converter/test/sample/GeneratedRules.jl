# The rules of the sample program with methods whose code Julia makes for each type. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "GeneratedProgram.jl"))
include(joinpath(@__DIR__, "GeneratedTest.jl"))

ProgramRules("the sample program with code for each type", @__DIR__, Module[GeneratedProgram], [joinpath(@__DIR__, "GeneratedProgram.jl")], path -> first(splitext(basename(path)));
    generated_types = Type[GeneratedProgram.Options, GeneratedProgram.Place],
    parts = Dict("generated" => ProgramPart([:test_code_for_types, :test_named_types, :test_own_method, :test_other_type], Module[GeneratedTest], [joinpath(@__DIR__, "GeneratedTest.jl")])))

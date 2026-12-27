# The rules of the sample program with a list of the values of two types. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "ListProgram.jl"))
include(joinpath(@__DIR__, "ListTest.jl"))

ProgramRules("the sample program with a list", @__DIR__, Module[ListProgram], [joinpath(@__DIR__, "ListProgram.jl")], path -> first(splitext(basename(path)));
    list_functions = Function[ListProgram.collect_formats],
    parts = Dict(name => ProgramPart([test], Module[ListTest], [joinpath(@__DIR__, "ListTest.jl")]) for (name, test) in ("one type" => :test_plain_ending, "two types" => :test_both_endings)))

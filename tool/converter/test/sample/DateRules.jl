# The rules of the sample program with days and moments. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "DateProgram.jl"))
include(joinpath(@__DIR__, "DateTest.jl"))

ProgramRules("the sample program with Dates", @__DIR__, Module[DateProgram], [joinpath(@__DIR__, "DateProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("dates" => ProgramPart([:test_date_texts, :test_own_names, :test_time_axis, :test_date_types], Module[DateTest], [joinpath(@__DIR__, "DateTest.jl")])))

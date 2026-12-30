# The rules of the sample program that calls the type that a function gives. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "LayoutProgram.jl"))
include(joinpath(@__DIR__, "LayoutTest.jl"))

ProgramRules("the sample program with layouts", @__DIR__, Module[LayoutProgram], [joinpath(@__DIR__, "LayoutProgram.jl")], path -> first(splitext(basename(path)));
    list_constructor = ListConstructor(LayoutProgram, :make_from_list, LayoutProgram.Record, type -> 0),
    name_constructor = NameConstructor(LayoutProgram, :make_from_names, LayoutProgram.Record),
    parts = Dict("layouts" => ProgramPart([:test_layouts], Module[LayoutTest], [joinpath(@__DIR__, "LayoutTest.jl")])))

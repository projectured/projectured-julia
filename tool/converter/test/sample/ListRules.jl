# The rules of the sample program with a list of the values of two types. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "ListProgram.jl"))
include(joinpath(@__DIR__, "ListTest.jl"))

Core.eval(ListProgram, :(list_format_types(packages) = Pair{Symbol, Any}[:PlainFormat => PlainFormat, :TableFormat => TableFormat, :PlainFile => PlainFile, :TableFile => TableFile]))
make_list_part(test::Symbol; options...) = ProgramPart([test], Module[ListTest], [joinpath(@__DIR__, "ListTest.jl")]; options...)

ProgramRules("the sample program with a list", @__DIR__, Module[ListProgram], [joinpath(@__DIR__, "ListProgram.jl")], path -> first(splitext(basename(path)));
    list_functions = Function[ListProgram.collect_formats], replacements = [joinpath(@__DIR__, "ListReplacements.leia")],
    parts = Dict("one type" => make_list_part(:test_plain_ending), "two types" => make_list_part(:test_both_endings), "whole lists" => make_list_part(:test_plain_ending; whole_lists = true)))

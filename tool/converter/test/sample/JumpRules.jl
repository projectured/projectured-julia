# The rules of the sample program with jumps. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "JumpProgram.jl"))
include(joinpath(@__DIR__, "JumpTest.jl"))

ProgramRules("the sample program with jumps", @__DIR__, Module[JumpProgram], [joinpath(@__DIR__, "JumpProgram.jl")], path -> first(splitext(basename(path)));
    fixed_types = Type[Dict{Char, Int}],
    taken_definitions = ["meta.jl" => [:unblock, :ParseError]],
    replacements = [joinpath(@__DIR__, "JumpReplacements.leia")],
    parts = Dict("jumps" => ProgramPart([:test_jumps, :test_written_types, :test_replaced_definitions, :test_definitions_for_julia, :test_forms_of_parser], Module[JumpTest], [joinpath(@__DIR__, "JumpTest.jl")])))

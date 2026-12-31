# The rules of the sample program that calls C. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "SmallEnumeration.jl"))
include(joinpath(@__DIR__, "ForeignDeclarations.jl"))
include(joinpath(@__DIR__, "ForeignProgram.jl"))
include(joinpath(@__DIR__, "ForeignTest.jl"))

ProgramRules("the sample program that calls C", @__DIR__, Module[ForeignProgram], [joinpath(@__DIR__, "ForeignProgram.jl")], path -> first(splitext(basename(path)));
    foreign_packages = [ForeignDeclarations => joinpath(@__DIR__, "ForeignDeclarations.jl")], fixed_types = Type[ForeignProgram.FixedTable, ForeignProgram.FixedList, Vector{ForeignProgram.SizeRule}, Vector{ForeignProgram.GridMark}, Vector{UInt16}],
    start_constants = [make_start_constant(ForeignProgram, name) for name in (:CORNER_NAMES, :CORNER_LABELS, :CORNER_KEYS, :CORNER_VISITS)],
    parts = Dict("calls" => ProgramPart([:test_foreign_calls, :test_process_state, :test_number_types, :test_without_foreign_calls, :start_labels], Module[ForeignTest], [joinpath(@__DIR__, "ForeignTest.jl")])))

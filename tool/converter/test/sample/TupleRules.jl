# The rules of the sample program with the types of a tuple in its signatures. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "TupleProgram.jl"))

ProgramRules("the sample program with tuples", @__DIR__, Module[TupleProgram], [joinpath(@__DIR__, "TupleProgram.jl")], path -> first(splitext(basename(path))))

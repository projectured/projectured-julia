# The rules of the sample program with loops that have no second run. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "RefusedLoopProgram.jl"))
include(joinpath(@__DIR__, "LoadWriteProgram.jl"))

ProgramRules("the sample program with refused loops", @__DIR__, Module[RefusedLoopProgram, LoadWriteProgram],
    [joinpath(@__DIR__, "RefusedLoopProgram.jl"), joinpath(@__DIR__, "LoadWriteProgram.jl")], path -> first(splitext(basename(path))))

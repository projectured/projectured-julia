# The rules of the sample program that watches a folder. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "WatchProgram.jl"))
include(joinpath(@__DIR__, "WatchTest.jl"))

ProgramRules("the sample program with FileWatching", @__DIR__, Module[WatchProgram], [joinpath(@__DIR__, "WatchProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("watches" => ProgramPart([:test_folder_watch, :test_shared_watch], Module[WatchTest], [joinpath(@__DIR__, "WatchTest.jl")])))

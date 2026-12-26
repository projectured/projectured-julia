# The rules of the small program with a window of SDL. The last value of the file is the `ProgramRules`.

import SimpleDirectMediaLayer
include(joinpath(@__DIR__, "SdlSample.jl"))
include(joinpath(@__DIR__, "SdlSampleTest.jl"))

ProgramRules("the small program with a window of SDL", @__DIR__, Module[SdlSample], [joinpath(@__DIR__, "SdlSample.jl")], path -> first(splitext(basename(path)));
    foreign_packages = [SimpleDirectMediaLayer => pathof(SimpleDirectMediaLayer)],
    parts = Dict("window" => ProgramPart([:test_sdl_picture, :test_sdl_window, :test_sdl_events], Module[SdlSampleTest], [joinpath(@__DIR__, "SdlSampleTest.jl")])))

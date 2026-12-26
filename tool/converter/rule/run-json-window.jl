# Runs the tests of the JSON editor in its window in Julia, for the list of the methods that run. JsonWindowRules.jl has the command.

import SimpleDirectMediaLayer, ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON
include(joinpath(@__DIR__, "JsonWindow.jl"))
include(joinpath(@__DIR__, "JsonWindowTest.jl"))
println(JsonWindowTest.test_first_picture(), " ", JsonWindowTest.test_window_inputs())

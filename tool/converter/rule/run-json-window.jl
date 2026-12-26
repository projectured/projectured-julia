# Runs the tests of the JSON editor in its window and all 1,000 inputs in Julia, for the list of the methods that run. JsonWindowRules.jl has the command.

import SimpleDirectMediaLayer, ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON
include(joinpath(@__DIR__, "JsonWindow.jl"))
include(joinpath(@__DIR__, "JsonWindowTest.jl"))
println(JsonWindowTest.test_first_picture(), " ", JsonWindowTest.test_window_inputs(), " ", JsonWindow.compute_text_number(JsonWindow.run_json_windows(1000)))

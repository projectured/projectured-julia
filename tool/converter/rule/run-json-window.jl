# Runs the tests of the JSON editor in its window, all 1,000 inputs and all events in Julia, for the list of the methods that run. JsonWindowRules.jl has
# the command. With two arguments, the first event and the step, a run takes only these events, so many processes can share them.
# An executable on another computer finds no font in the folder of the checkout, so the run also looks for one that is not at its place.

import Logging, SimpleDirectMediaLayer, ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON
# Giulia gets no lines of the log, so the methods that only write them are not in the list.
Logging.disable_logging(Logging.Error)
include(joinpath(@__DIR__, "JsonWindow.jl"))
include(joinpath(@__DIR__, "JsonWindowTest.jl"))
println(JsonWindowTest.test_first_picture(), " ", JsonWindowTest.test_window_inputs(), " ", JsonWindowTest.test_key_and_click_events(), " ", JsonWindow.compute_text_number(JsonWindow.run_json_windows(1000)))
JsonWindow.run_json_events(identity, parse(Int, get(ARGS, 1, "1")), parse(Int, get(ARGS, 2, "1")))
println(ProjecturedPlatform.StyleModule.font_file("no folder/no font.ttf"))

# Runs the application window without a screen in Julia, as the tests run it, and draws it one time with SDL, which gets no screen too. With `--code-coverage`, the lines that ran show the methods that the
# program needs, as `ApplicationRules.jl` says.

using Logging
Logging.disable_logging(Logging.Error)      # the edits of the window write to the log
import ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON

include(joinpath(@__DIR__, "ApplicationWindow.jl"))
include(joinpath(@__DIR__, "ApplicationWindowTest.jl"))
println("the number of the start: ", ApplicationWindow.compute_text_number(ApplicationWindow.run_application_start()))
for name in ApplicationWindow.GESTURE_NAMES
    println("the number of the gesture ", name, ": ", ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture(name)))
end
ENV["SDL_VIDEODRIVER"] = "offscreen"
ENV["SDL_RENDER_DRIVER"] = "software"
ApplicationWindow.write_application_picture([tempname()])

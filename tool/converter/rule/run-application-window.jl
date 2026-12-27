# Runs the application window without a screen in Julia, as the tests run it, and draws it one time with SDL, which gets no screen too. With `--code-coverage`, the lines that ran show the methods that the
# program needs, as `ApplicationRules.jl` says.

using Logging
Logging.disable_logging(Logging.Error)      # the edits of the window write to the log
import ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON, ProjecturedYAML, ProjecturedXML, ProjecturedMarkdown, ProjecturedRST, ProjecturedSQL, ProjecturedBook, ProjecturedMath,
    ProjecturedGraph, ProjecturedChart, ProjecturedSequenceChart, ProjecturedMermaid, ProjecturedWorkflow, ProjecturedFormula, ProjecturedJulia, ProjecturedResearch

include(joinpath(@__DIR__, "ApplicationWindow.jl"))
include(joinpath(@__DIR__, "ApplicationWindowTest.jl"))
println("the number of the start: ", ApplicationWindow.compute_text_number(ApplicationWindow.run_application_start()))
println("a new tab: ", ApplicationWindow.describe_chosen_documents())
for name in ApplicationWindow.GESTURE_NAMES
    println("the number of the gesture ", name, ": ", ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture(name)))
end
println("the answer to code: ", ApplicationWindow.has_code_answer(ApplicationWindow.run_gesture("run code")))
println("the value of a formula: ", ApplicationWindow.compute_example_formula())
println("the number of the part that fails: ", ApplicationWindow.compute_text_number(ApplicationWindow.run_failing_part()))
ProjecturedPlatform.TextModule.make_text_block("the text of a page whose Markdown text can not be read")
for format in ApplicationWindow.FILE_FORMATS
    println("the number of the file ", format, ": ", ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture(format)))
end
redirect_stdout(devnull) do
    ApplicationWindow.print_application_start(String[])
    ApplicationWindow.print_gesture(["Explorer"])
    ApplicationWindow.print_file_gesture(["text"])
end
ENV["SDL_VIDEODRIVER"] = "offscreen"
ENV["SDL_RENDER_DRIVER"] = "software"
ApplicationWindow.write_application_picture([tempname()])

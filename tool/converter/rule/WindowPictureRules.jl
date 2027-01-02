# The rules of the program that draws the JSON example with the SDL backend. The last value of the file is the `ProgramRules`.
#
# The program has the kernel, the platform and the SDL backend of the editor, and no domain.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL
include(joinpath(@__DIR__, "EditorSettings.jl"))
include(joinpath(@__DIR__, "WindowPicture.jl"))
include(joinpath(@__DIR__, "WindowPictureTest.jl"))

let names = ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedSDL"]
    find_area(path) = (parts = splitpath(path); length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[1])
    make_editor_rules("the window with the JSON example", [get_editor_modules(names); WindowPicture],
        [get_editor_entries(names); joinpath(@__DIR__, "WindowPicture.jl")], find_area;
        branch = "window", replacements = ["EditorReplacements.leia", "WindowReplacements.leia"],
        parts = Dict("window" => ProgramPart([:test_window_picture, :test_window_events, :run_draws], Module[WindowPictureTest], [joinpath(@__DIR__, "WindowPictureTest.jl")])))
end

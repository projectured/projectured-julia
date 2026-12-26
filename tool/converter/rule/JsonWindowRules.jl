# The rules of the program that runs the JSON editor in its window. The last value of the file is the `ProgramRules`.
#
# The program has the kernel, the platform, the SDL backend and the JSON domain of the editor.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON
include(joinpath(@__DIR__, "EditorSettings.jl"))
include(joinpath(@__DIR__, "JsonWindow.jl"))
include(joinpath(@__DIR__, "JsonWindowTest.jl"))

let names = ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedSDL", "ProjecturedJSON"]
    find_area(path) = (parts = splitpath(path); length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[1])
    make_editor_rules("the JSON editor in its window", [get_editor_modules(names); JsonWindow],
        [get_editor_entries(names); joinpath(@__DIR__, "JsonWindow.jl")], find_area;
        branch = "json", replacements = ["EditorReplacements.gl", "WindowReplacements.gl"],
        parts = Dict("json" => ProgramPart([:test_first_picture, :test_window_inputs], Module[JsonWindowTest], [joinpath(@__DIR__, "JsonWindowTest.jl")])))
end

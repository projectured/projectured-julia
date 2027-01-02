# The rules of the program that runs the JSON editor in its window. The last value of the file is the `ProgramRules`.
#
# The program has the kernel, the platform, the SDL backend and the JSON domain of the editor. Its list has the methods that the tests, the 1,000
# inputs and all events run in Julia. The list has holes, because a person can press what no test has, and a window of X11 calls more than one of the
# driver `dummy`. So each module on the way of a JSON document to the window is whole: the kernel, the domain, the backend, and those modules of the
# platform. Each other method only stops. These two commands write the list. The first one loads the packages from their source, because the constants of
# the editor call methods at the load too.
#
#     SDL_VIDEODRIVER=dummy SDL_RENDER_DRIVER=software julia -O1 --startup-file=no --compiled-modules=no --project=environment/all \
#         --code-coverage=<file>.info tool/converter/rule/run-json-window.jl
#     julia --project=environment/all tool/converter/write-method-list.jl tool/converter/rule/JsonWindowRules.jl <leia> "json window" <file>.info

import ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON
include(joinpath(@__DIR__, "EditorSettings.jl"))
include(joinpath(@__DIR__, "JsonWindow.jl"))
include(joinpath(@__DIR__, "JsonWindowTest.jl"))

let names = ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedSDL", "ProjecturedJSON"]
    find_area(path) = (parts = splitpath(path); length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[1])
    make_editor_rules("the JSON editor in its window", [get_editor_modules(names); JsonWindow],
        [get_editor_entries(names); joinpath(@__DIR__, "JsonWindow.jl")], find_area;
        branch = "json", method_lists = Dict("json window" => joinpath(@__DIR__, "JsonWindowMethods.txt")), replacements = ["EditorReplacements.leia", "WindowReplacements.leia", "JsonReplacements.leia"],
        parts = Dict("json" => ProgramPart([:test_first_picture, :test_window_inputs, :test_key_and_click_events, :test_window_change_session, :test_fault_session, :test_ends_of_sessions, :test_empty_document_session, :run_json_editor], Module[JsonWindowTest], [joinpath(@__DIR__, "JsonWindowTest.jl")]; run_list = "json window",
            whole_modules = [ProjecturedKernel, ProjecturedSDL, ProjecturedJSON, ProjecturedPlatform.CollectionModule, ProjecturedPlatform.DomainModule,
                ProjecturedPlatform.GraphicsModule, ProjecturedPlatform.PrimitiveModule, ProjecturedPlatform.ProjectionAlgebraModule, ProjecturedPlatform.ScreenModule,
                ProjecturedPlatform.StyleModule, ProjecturedPlatform.SyntaxModule, ProjecturedPlatform.TextModule])))
end

# The use of the editor whose methods are the list "window": a JSON document opens in a window of SDL,
# and the window takes a click, a key, a turn of the wheel, a new size and its end. The window has the
# driver `dummy` of SDL and the renderer that draws into memory, so it needs no screen and no graphics card.
#
#     SDL_VIDEODRIVER=dummy SDL_RENDER_DRIVER=software julia --startup-file=no --project=environment/all \
#         --code-coverage=<file>.info tool/converter/rule/EditorWindow.jl <folder> small|default
#
# `small` has only the wrapper that makes the window, and `default` has each wrapper that is on by default.
# It writes one coverage file for each part of the use into the folder. The packages that the editor calls
# are in the files too, so a file also names the C functions of SDL that ran.

using ProjecturedKernel, ProjecturedPlatform, ProjecturedJSON, ProjecturedSDL
using ProjecturedKernel.EditorModule: build_editor, is_wrapper_default, run_editor!, run_measured_frame!, wait_for_input
using ProjecturedKernel.EventModule
using ProjecturedKernel.FaultModule: get_fault_records
using ProjecturedPlatform.ApplicationModule: DrawnText, WorkloadClick, WorkloadKey, WorkloadTyping, find_workload_inputs
using ProjecturedSDL: SdlModule
using SimpleDirectMediaLayer.LibSDL2

const EXAMPLE_FOLDER = joinpath(@__DIR__, "..", "..", "..", "example", "domain", "json")
include(joinpath(EXAMPLE_FOLDER, "JsonDocumentExample.jl"))
include(joinpath(EXAMPLE_FOLDER, "JsonProjectionExample.jl"))

"Write the lines that ran since the last call into the file of the part `name`."
function end_part(folder::String, name::String)
    ccall(:jl_write_coverage_data, Cvoid, (Cstring,), joinpath(folder, string(name, ".info")))
    ccall(:jl_clear_coverage_data, Cvoid, ())
    println(name, ": done")
    return nothing
end

"Run frames until the window has no more to do."
function run_frames(editor, start_time)
    for _ in 1:6
        Base.invokelatest(wait_for_input, editor.backend, editor.devices, 0.15)
        run_measured_frame!(editor, time() - start_time)
    end
    return nothing
end

"The names of the wrappers that are on by default, without the one of the window."
function find_default_wrappers()
    names = Symbol[]
    for method in methods(is_wrapper_default)
        type = Base.unwrap_unionall(method.sig).parameters[2]
        type isa DataType && !isempty(type.parameters) && type.parameters[1] isa Symbol && push!(names, type.parameters[1])
    end
    return setdiff(names, [:window])
end

function run_window(folder::String, kind::String)
    wrappers = kind == "small" ? [name => false for name in find_default_wrappers()] : []
    backend = SdlModule.SdlBackend()
    push_input(event) = SdlModule._push_workload_event!(backend, :main, event)
    push_step(editor, step) = foreach(input -> SdlModule._push_workload_event!(backend, input.window_id, input.event), find_workload_inputs(editor, step))
    start_time = time()
    editor = build_editor(make_json_document_example(), make_json_projection_example(); backend,
        window = (; title = "JSON", width = 800, height = 600), wrappers...)
    end_part(folder, "1-first-picture")
    println("the ids of the windows: ", collect(backend.window_ids))
    run_frames(editor, start_time)
    end_part(folder, "2-first-frames")
    push_step(editor, WorkloadClick(DrawnText(r"Alice")))
    run_frames(editor, start_time)
    end_part(folder, "3-click")
    push_step(editor, WorkloadTyping("x"))
    run_frames(editor, start_time)
    end_part(folder, "4-text-key")
    foreach(key -> push_step(editor, WorkloadKey(key)), (:left, :right, :down, :backspace))
    run_frames(editor, start_time)
    end_part(folder, "5-other-keys")
    SdlModule._push_sdl_event!(SdlModule._make_sdl_event(SDL_MouseWheelEvent; type = UInt32(SDL_MOUSEWHEEL), windowID = first(keys(backend.window_ids)), y = Int32(-3)))
    run_frames(editor, start_time)
    end_part(folder, "6-wheel")
    SDL_SetWindowSize(first(values(backend.windows)).win, 640, 480)
    run_frames(editor, start_time)
    end_part(folder, "7-new-size")
    SdlModule._push_sdl_event!(SdlModule._make_sdl_event(SDL_QuitEvent; type = UInt32(SDL_QUIT)))
    run_editor!(editor)
    end_part(folder, "8-loop-and-end")
    return editor
end

Base.JLOptions().code_coverage == 0 && error("start Julia with --code-coverage=<file>.info")
get(ENV, "SDL_VIDEODRIVER", "") == "dummy" || error("start this program with SDL_VIDEODRIVER=dummy")
mkpath(ARGS[1])
ccall(:jl_clear_coverage_data, Cvoid, ())
let editor = run_window(ARGS[1], ARGS[2]), records = get_fault_records(editor.faults)
    println("faults: ", length(records))
    foreach(record -> println(first(string(record), 600)), first(records, 3))
end

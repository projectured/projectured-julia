"""
The application window of ProjecturEd without a screen. The program opens the window as `run_application` opens it, with one JSON file and the backend
`WorkloadBackend`, which reads the whole picture and shows nothing. It describes the picture as texts. The converter takes it to show that the
converted application gives the same picture as the one in Julia.

The time of the editor is the number of the frame, and the folder has a fixed name, so two runs give the same result. No file and no variable of the
computer changes the settings. The assistant and the server are off.
"""
module ApplicationWindow

using ProjecturedKernel.BackendModule: Backend, quit_backend!, wait_for_input
using ProjecturedKernel.CellModule: AbstractCell
using ProjecturedKernel.EditorModule: Editor, run_measured_frame!
using ProjecturedKernel.EventModule: Event
using ProjecturedKernel.FaultModule: get_fault_records
using ProjecturedPlatform.ApplicationModule: DrawnText, WorkloadClick, WorkloadKey, WorkloadStep, WorkloadTyping, _is_window_busy, _make_application_editor,
    _make_file_edit_steps, _make_file_open_steps, _make_tool_target, find_workload_inputs, make_application_settings
using ProjecturedPlatform.DisplayModule: WorkloadBackend, send_workload_inputs!
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsLine, GraphicsPointerShape, GraphicsRect, GraphicsText, GraphicsViewport
using ProjecturedPlatform.StyleModule: Appearance, FontFileMeasure
using ProjecturedSDL.SdlModule: SdlBackend, SdlWindowResources
using SimpleDirectMediaLayer.LibSDL2

"The text of the JSON file that the window shows."
const JSON_TEXT = "{\"name\": \"one\", \"values\": [1, 2.5, true, null]}\n"

"The application window with the file `a.json` of the folder `root`."
function open_application_window(root::String; backend::Backend = WorkloadBackend(; events = Event[]))
    settings = make_application_settings(nothing; assistant = :none, mcp = false)
    return _make_application_editor([joinpath(root, "a.json")], settings; backend = backend, root = root,
        width = 1280, height = 800, measure = FontFileMeasure(), appearance = Appearance(), llm = nothing)
end

"The frames that the start of the window gets. After them, no operation waits."
const START_FRAME_COUNT = 10

"Write the folder that the window shows, with its one JSON file. The result is the path of the folder."
function write_example_folder()
    root = joinpath(mktempdir(), "root")
    mkpath(root)
    write(joinpath(root, "a.json"), JSON_TEXT)
    return root
end

"Run the frame `number` of the editor. The time of the editor is the number of the frame in seconds, so a caret that blinks one time in a second has the same color in each frame, and a picture does not depend on the count of the frames."
function run_numbered_frame!(editor::Editor, number::Int)
    wait_for_input(editor.backend, editor.devices, 0.0)
    editor.wake_pending[] = false
    run_measured_frame!(editor, Float64(number))
    return nothing
end

"Open the window, run the frames of its start, and describe its picture."
function run_application_start()
    editor = open_application_window(write_example_folder())
    for number in 1:START_FRAME_COUNT
        run_numbered_frame!(editor, number)
    end
    texts = describe_picture(editor)
    quit_backend!(editor.backend)
    return texts
end

"The bytes of the window of SDL, four for each pixel, and its width and height in pixels."
function read_window_pixels(backend::SdlBackend)
    renderer = (first(values(backend.windows))::SdlWindowResources).renderer
    width, height = Ref{Cint}(0), Ref{Cint}(0)
    SDL_GetRendererOutputSize(renderer, width, height)
    bytes = [0x00 for _ in 1:4*Int(width[])*Int(height[])]
    GC.@preserve bytes SDL_RenderReadPixels(renderer, C_NULL, UInt32(SDL_PIXELFORMAT_ARGB8888), pointer(bytes), Cint(4 * width[]))
    return bytes, Int(width[]), Int(height[])
end

"The start of the program that draws the window with SDL. After the frames of the start, it writes the bytes of the picture into the file `arguments[1]` and prints the size of the picture."
function write_application_picture(arguments::Vector{String})
    backend = SdlBackend()
    editor = open_application_window(write_example_folder(); backend = backend)
    for number in 1:START_FRAME_COUNT
        run_numbered_frame!(editor, number)
    end
    bytes, width, height = read_window_pixels(backend)
    write(arguments[1], bytes)
    println(width, " ", height)
    quit_backend!(backend)
    return 0
end

# ── the gestures ──

"The steps that click the item `item` of the menu `title`."
get_menu_steps(title::String, item::String) = WorkloadStep[WorkloadClick(DrawnText(title; pick = :topmost)), WorkloadClick(DrawnText(item))]

"The steps that click the tool with the text `label` in the bar of the tools."
get_tool_steps(label::String) = WorkloadStep[WorkloadClick(_make_tool_target(label))]

"The names of the gestures. Each menu, each tool and each edit that the window has in Julia is in one of them."
const GESTURE_NAMES = ["menu Gestures", "menu Command palette", "menu Documents", "menu Projections", "menu About", "menu New tab", "menu Close tab",
    "menu Split vertically", "menu Split horizontally", "menu Gesture log", "menu Appearance", "menu Settings", "edit a.json", "Explorer", "Files",
    "Evaluator", "Message log", "Gesture log", "Fault log", "Frame statistics", "Frame times", "Selection", "Appearance", "Settings", "name a buffer",
    "type in the palette", "close with a key"]

"The steps of the gesture `name`. A name that is no other gesture is the text of a tool."
function get_gesture_steps(name::String)
    name == "menu Gestures" && return WorkloadStep[get_menu_steps("Help", "Gestures")..., WorkloadKey(:f1)]
    name == "menu Command palette" && return WorkloadStep[get_menu_steps("Help", "Command palette")..., WorkloadKey(:escape)]
    name in ("menu Documents", "menu Projections", "menu About") && return get_menu_steps("Help", String(name[6:end]))
    name in ("menu New tab", "menu Close tab") && return get_menu_steps("File", String(name[6:end]))
    startswith(name, "menu ") && return get_menu_steps("View", String(name[6:end]))
    name == "edit a.json" && return WorkloadStep[_make_file_open_steps("a.json", "one")..., _make_file_edit_steps("one")...]
    name == "name a buffer" && return WorkloadStep[WorkloadKey(:t; ctrl = true), WorkloadTyping("evaluator"), WorkloadKey(:return)]
    name == "type in the palette" && return WorkloadStep[WorkloadKey(:p; ctrl = true, shift = true), WorkloadTyping("ab"), WorkloadKey(:escape)]
    name == "close with a key" && return WorkloadStep[WorkloadKey(:w; ctrl = true)]
    return get_tool_steps(name)
end

"The most frames that the window gets for one step."
const STEP_FRAME_LIMIT = 400

"Run frames until the window has no more work. The result is the number of the last frame."
function run_until_quiet!(editor::Editor, number::Int)
    for count in 1:STEP_FRAME_LIMIT
        number += 1
        run_numbered_frame!(editor, number)
        yield()
        if any(text -> endswith(text, " reading"), describe_picture(editor))
            sleep(0.01)
        elseif count > 2 && !_is_window_busy(editor)
            return number
        elseif !isempty(editor.timers)
            sleep(max(0.0, find_first_timer(editor.timers) - time()))
        end
    end
    error(string("the window has work after ", STEP_FRAME_LIMIT, " frames"))
end

"The time at which the first of `timers` ends."
function find_first_timer(timers)
    first_time = Inf
    for ending in values(timers)
        first_time = min(first_time, ending)
    end
    return first_time
end

"Run frames until the window draws the target of `step`. The result is the number of the last frame and the inputs of the step, or `nothing` with no target."
function find_step_inputs!(editor::Editor, step::WorkloadStep, number::Int)
    for _ in 1:STEP_FRAME_LIMIT
        inputs = find_workload_inputs(editor, step)
        inputs === nothing || return number, inputs
        number += 1
        run_numbered_frame!(editor, number)
    end
    return number, nothing
end

"Open the window and do the gesture `name`. The result has the texts of the picture before the first step and after each step, and a text of its own for a step with no target."
function run_gesture(name::String)
    editor = open_application_window(write_example_folder())
    number = run_until_quiet!(editor, 0)
    texts = describe_picture(editor)
    for step in get_gesture_steps(name)
        number, inputs = find_step_inputs!(editor, step, number)
        if inputs === nothing
            push!(texts, "a step has no target")
            break
        end
        send_workload_inputs!(editor.backend, inputs)
        number = run_until_quiet!(editor, number)
        append!(texts, describe_picture(editor))
    end
    quit_backend!(editor.backend)
    return texts
end

# ── the picture ──

"The texts of a picture, one for each part, each with its place in the window. After them come the faults of the editor."
function describe_picture(editor::Editor)
    texts = String[]
    for window in editor.iomap.output.windows
        push!(texts, string("window ", window.id, " ", window.title, " ", window.width, " ", window.height))
        describe_part!(texts, window.content, 0, 0)
    end
    append!(texts, [string("fault ", record.message) for record in get_fault_records(editor.faults)])
    return texts
end

"Add the texts of `part`, whose canvas starts at the place `x`, `y` of the window."
function describe_part!(texts::Vector{String}, part, x, y)
    if part isa AbstractCell
        describe_part!(texts, part[], x, y)
    elseif part isa GraphicsCanvas
        for element in part.elements
            describe_part!(texts, element, x + part.x, y + part.y)
        end
    elseif part isa GraphicsViewport
        push!(texts, string("viewport ", x + part.x, " ", y + part.y, " ", part.w, " ", part.h))
        describe_part!(texts, part.content, x + part.x, y + part.y)
    elseif part isa GraphicsText
        push!(texts, string("text ", x + part.x, " ", y + part.y, " ", describe_color(part.color), " ", part.text))
    elseif part isa GraphicsRect
        push!(texts, string("rectangle ", x + part.x, " ", y + part.y, " ", part.w, " ", part.h, " ", describe_color(part.color)))
    elseif part isa GraphicsLine
        push!(texts, string("line ", x + part.x1, " ", y + part.y1, " ", x + part.x2, " ", y + part.y2, " ", describe_color(part.color)))
    elseif part isa GraphicsPointerShape
        push!(texts, string("pointer ", x + part.x, " ", y + part.y, " ", part.w, " ", part.h, " ", part.shape))
    else
        push!(texts, string(nameof(typeof(part))))
    end
    return nothing
end

"A color in parts of 255, so that the last digits of a number do not count."
describe_color(color) = string(round(Int, 255 * color.red), ",", round(Int, 255 * color.green), ",", round(Int, 255 * color.blue), ",", round(Int, 255 * color.alpha))

"A number that differs when one letter or the order of the letters differs."
function compute_text_number(texts::Vector{String})
    total = 7
    for text in texts, letter in text
        total = (total * 31 + Int(letter)) % 1000000007
    end
    return total
end

"The start of the program. It writes the texts of the window after its start, one on each line."
function print_application_start(arguments::Vector{String})
    foreach(text -> println(text), run_application_start())
    return 0
end

"The start of the program that does one gesture. Its argument is the name of the gesture, and it writes the texts of the window, one on each line."
function print_gesture(arguments::Vector{String})
    foreach(text -> println(text), run_gesture(arguments[1]))
    return 0
end

end # module

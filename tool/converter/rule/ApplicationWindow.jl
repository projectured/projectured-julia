"""
The application window of ProjecturEd without a screen. The program opens the window as `run_application` opens it, with one JSON file and the backend
`WorkloadBackend`, which reads the whole picture and shows nothing. It describes the picture as texts. The converter takes it to show that the
converted application gives the same picture as the one in Julia.

The time of the editor is the number of the frame, and the folder has a fixed name, so two runs give the same result. No file and no variable of the
computer changes the settings. The assistant and the server are off.
"""
module ApplicationWindow

using ProjecturedKernel.BackendModule: quit_backend!, wait_for_input
using ProjecturedKernel.CellModule: AbstractCell
using ProjecturedKernel.EditorModule: Editor, run_measured_frame!
using ProjecturedKernel.EventModule: Event
using ProjecturedKernel.FaultModule: get_fault_records
using ProjecturedPlatform.ApplicationModule: _make_application_editor, make_application_settings
using ProjecturedPlatform.DisplayModule: WorkloadBackend
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsLine, GraphicsPointerShape, GraphicsRect, GraphicsText, GraphicsViewport
using ProjecturedPlatform.StyleModule: Appearance, FontFileMeasure

"The text of the JSON file that the window shows."
const JSON_TEXT = "{\"name\": \"one\", \"values\": [1, 2.5, true, null]}\n"

"The application window with the file `a.json` of the folder `root`."
function open_application_window(root::String)
    settings = make_application_settings(nothing; assistant = :none, mcp = false)
    return _make_application_editor([joinpath(root, "a.json")], settings; backend = WorkloadBackend(; events = Event[]), root = root,
        width = 1280, height = 800, measure = FontFileMeasure(), appearance = Appearance(), llm = nothing)
end

"The frames that the start of the window gets. After them, no operation waits."
const START_FRAME_COUNT = 10

"Open the window, run the frames of its start, and describe its picture."
function run_application_start()
    root = joinpath(mktempdir(), "root")
    mkpath(root)
    write(joinpath(root, "a.json"), JSON_TEXT)
    editor = open_application_window(root)
    for number in 1:START_FRAME_COUNT
        wait_for_input(editor.backend, editor.devices, 0.0)
        run_measured_frame!(editor, number * 0.05)
    end
    texts = describe_picture(editor)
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
        foreach(element -> describe_part!(texts, element, x + part.x, y + part.y), part.elements)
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
describe_color(color) = join([string(round(Int, 255 * part)) for part in (color.red, color.green, color.blue, color.alpha)], ",")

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

end # module

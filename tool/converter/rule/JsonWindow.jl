"""
The JSON editor in its window, with inputs from a file. The program opens the JSON example with the SDL backend, gives the window
the lines of `JsonWindowInputs.txt` through the queue of SDL, and describes the document and the picture after them. The converter
takes it to show that the converted editor gives the same document and the same pixels as the one in Julia.

An input can put one number in the place of the whole document, so each group of 25 lines starts with a new window. The events of
`JsonWindowEvents.jl` have a window each: they are what a person can do with the keys and the mouse.

The time of the editor is the number of the frame, so two runs give the same result. The window has only the wrapper of the window
itself: no palette, no menu and no tooltip.
"""
module JsonWindow

using ProjecturedJSON.JsonModule: JsonArray, JsonBool, JsonInsertion, JsonNull, JsonNumber, JsonObject, JsonObjectEntry, JsonString
using ProjecturedKernel.BackendModule: quit_backend!, wait_for_input
using ProjecturedKernel.ClockModule: get_clock_time, set_clock_time!
using ProjecturedKernel.DocumentModule: get_wrapped_document
using ProjecturedKernel.EditorModule: Editor, build_editor, post_operation!, run_editor!, run_measured_frame!
using ProjecturedKernel.EventModule: Event, MouseMove, WindowInput
using ProjecturedKernel.FaultModule: FaultPolicy, get_fault_records, make_fault_record, make_strict_fault_policy
using ProjecturedKernel.FeedModule: FeedModule, Feed
using ProjecturedKernel.OperationModule: OperationModule, Operation
using ProjecturedKernel.ReferenceModule: AFieldReferenceStep, ARangeReferenceStep, ReferenceStep, get_reference_steps
using ProjecturedKernel.SelectionModule: get_stored_selection
using ProjecturedPlatform.GraphicsModule: GraphicsModule
using ProjecturedSDL.SdlModule: SdlBackend, SdlWindowResources, _get_held_mouse_buttons, _has_queued_event, _set_x11_cursor_path!, _set_x11_locale_directory!
using SimpleDirectMediaLayer.LibSDL2

const EXAMPLE_FOLDER = joinpath(@__DIR__, "..", "..", "..", "example", "domain", "json")
include(joinpath(EXAMPLE_FOLDER, "JsonDocumentExample.jl"))
include(joinpath(EXAMPLE_FOLDER, "JsonProjectionExample.jl"))

# ── the editor ──

"""
The JSON example in a window of 800 x 600 pixels. Each wrapper that is on by default is off, but not the one of the window. `feeds` are those of a
session, and `fault_policy` says what a fault does: the editor of a test ends at the first one, and the editor of a person goes on.
"""
function open_json_window(; feeds::Vector{Feed} = Feed[], fault_policy::FaultPolicy = make_strict_fault_policy())
    return build_editor(make_json_document_example(), make_json_projection_example(); backend = SdlBackend(), feeds = feeds, fault_policy = fault_policy,
        window = (; title = "JSON", width = 800, height = 600),
        agent_event = false, appearance = false, context_menu = false, document_release = false, evaluator = false, explorer = false, focus_cycling = false,
        open_files = false, os_clipboard = false, settings = false, system_process = false, tabs = false, task = false, terminal_programs = false,
        tooltip = false, workspace_files = false)
end

"""
The start of the program. Without an argument, it opens one window for a person and runs the loop of the editor until the person closes the window.
After a fault, the editor writes its message and goes on. With arguments, the program writes the texts of [`print_json_windows`](@ref) for a check.
"""
function run_json_editor(arguments::Vector{String})
    isempty(arguments) || return print_json_windows(arguments)
    # The SDL package does this at its load in Julia. An executable of Giulia loads no package.
    _set_x11_locale_directory!()
    _set_x11_cursor_path!()
    run_editor!(open_json_window(; fault_policy = FaultPolicy()))
    return 0
end

"""
Run the two frames that take one input: the first one reads it and changes the document, and the second one shows what waited. The backend can put
an input of its own before them, for example when the colours of the system come, so more frames run until no input waits. They have the time of the
second frame, because their count depends on the computer.

After a frame that changed the window, the backend asks SDL for the mouse and gives the editor a move. SDL does not know that a button of these
inputs is down, so the move gets `held_buttons`. Without them the move ends each drag.
"""
function run_input_frames!(editor::Editor, number::Int, held_buttons::Int = 0)
    for part in 0:1
        wait_for_input(editor.backend, editor.devices, 0.0)
        run_input_frame!(editor, (2 * number + part) * 0.05, held_buttons)
    end
    for _ in 1:WAITING_FRAME_LIMIT
        has_waiting_input(editor.backend) || return nothing
        run_input_frame!(editor, (2 * number + 1) * 0.05, held_buttons)
    end
    error("an input waits after ", WAITING_FRAME_LIMIT, " frames")
end

"""
Run one frame at the time `seconds` of the editor. The backend holds a move of the mouse until 0.03 s of the clock of the computer passed since the
last one. The time of the last one is 0 here, so each move comes at once, and the result does not depend on that clock.
"""
function run_input_frame!(editor::Editor, seconds::Float64, held_buttons::Int)
    editor.backend.last_hover_motion = 0.0
    run_measured_frame!(editor, seconds)
    hold_buttons!(editor.backend, held_buttons)
    return nothing
end

function hold_buttons!(backend::SdlBackend, held_buttons::Int)
    motion = backend.pending_motion
    motion === nothing && return nothing
    move = motion.event
    if move isa MouseMove
        buttons = _get_held_mouse_buttons(UInt32(held_buttons))
        backend.pending_motion = WindowInput(motion.window_id, MouseMove(move.x, move.y, buttons, move.modifiers; time = move.time))
    end
    return nothing
end

"The most frames that one input can need after its two frames."
const WAITING_FRAME_LIMIT = 100

has_waiting_input(backend::SdlBackend) = !isempty(backend.pending_inputs) || !isempty(backend.display_updates) ||
    backend.system_colors_change !== nothing || backend.pending_motion !== nothing || _has_queued_event()

# ── the inputs ──

"The lines of the inputs. The file is one for Julia and Giulia, so both programs get the same inputs."
const INPUT_TEXT = read(joinpath(@__DIR__, "JsonWindowInputs.txt"), String)

list_input_lines() = [String(line) for line in split(INPUT_TEXT, '\n') if !isempty(line) && !startswith(line, "#")]

"Put one event into the queue of SDL. The memory comes from C, as SDL reads it."
function push_event(event::T) where {T}
    memory = SDL_calloc(1, sizeof(SDL_Event))
    unsafe_store!(Ptr{T}(memory), event)
    SDL_PushEvent(Ptr{SDL_Event}(memory)) == 1 || error(unsafe_string(SDL_GetError()))
    SDL_free(memory)
    return nothing
end

"The button is a number of SDL: 1 is the left one, 2 the middle one and 3 the right one. `clicks` is 2 for the second click at one place."
function push_button(window::UInt32, is_down::Bool, x::Int, y::Int, button::Int = 1, clicks::Int = 1)
    type = is_down ? SDL_MOUSEBUTTONDOWN : SDL_MOUSEBUTTONUP
    return push_event(SDL_MouseButtonEvent(UInt32(type), 0, window, 0, button, is_down, clicks, 0, x, y))
end

"Put the mouse of SDL at a place of the window. The editor asks SDL for this place, and an event in the queue does not change it. The move that SDL makes of it goes away."
function put_mouse(window::SdlWindowResources, x::Int, y::Int)
    SDL_WarpMouseInWindow(window.win, x, y)
    SDL_FlushEvent(SDL_MOUSEMOTION)
    return nothing
end

function push_move(window::UInt32, x::Int, y::Int, held_buttons::Int)
    return push_event(SDL_MouseMotionEvent(UInt32(SDL_MOUSEMOTION), 0, window, 0, held_buttons, x, y, 0, 0))
end

push_wheel(window::UInt32, steps::Int) = push_event(SDL_MouseWheelEvent(UInt32(SDL_MOUSEWHEEL), 0, window, 0, 0, steps, 0, 0.0f0, Cfloat(steps)))

function push_key(window::UInt32, is_down::Bool, code::Int, modifiers::Int)
    type = is_down ? SDL_KEYDOWN : SDL_KEYUP
    return push_event(SDL_KeyboardEvent(UInt32(type), 0, window, is_down, 0, 0, 0, SDL_Keysym(SDL_SCANCODE_UNKNOWN, Int32(code), UInt16(modifiers), 0)))
end

"An event of the window itself. `change` is the number of SDL for it, and the two numbers after it belong to that kind of event."
push_window_event(window::UInt32, change::UInt8, first::Int, second::Int) =
    push_event(SDL_WindowEvent(UInt32(SDL_WINDOWEVENT), 0, window, change, 0, 0, 0, first, second))

push_end() = push_event(SDL_QuitEvent(UInt32(SDL_QUIT), 0))

"SDL gives a letter as its bytes in UTF-8, at most four, and a zero after them. A byte is a `Cchar` there, which has a sign."
function push_letter(window::UInt32, letter::Int)
    text = string(Char(letter))
    get_byte(place) = place <= ncodeunits(text) ? reinterpret(Cchar, codeunit(text, place)) : Cchar(0)
    return push_event(SDL_TextInputEvent(UInt32(SDL_TEXTINPUT), 0, window, (get_byte(1), get_byte(2), get_byte(3), get_byte(4), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)))
end

"""
Give the window the input of one line. The codes, the modifiers and the buttons are the numbers of SDL:

- `click <x> <y>` and `key <code> <modifiers>` go down and up
- `down <x> <y> <button> <clicks>`, `up <x> <y> <button> <clicks>` and `move <x> <y> <held buttons>` are the parts of another click or of a drag
- `press <code> <modifiers>` and `release <code> <modifiers>` are the parts of a key, for a click with a modifier
- `letter <number>`, `wheel <steps> <x> <y>` and `size <width> <height>`, and `turn <steps>` for a wheel where the mouse is
- `place <x> <y>` puts the window at another place, and `window <number> <first> <second>` is an event of the window itself, such as its close
- `quit` ends the program
"""
function push_input_line(editor::Editor, line::String)
    words = split(line, ' ')
    kind = words[1]
    kind == "quit" && return push_end()
    numbers = [parse(Int, words[place]) for place in 2:length(words)]
    window = only(values(editor.backend.windows))::SdlWindowResources
    kind in ("click", "down", "up", "move") && put_mouse(window, numbers[1], numbers[2])
    if kind == "click"
        push_button(window.sdl_id, true, numbers[1], numbers[2])
        push_button(window.sdl_id, false, numbers[1], numbers[2])
    elseif kind == "key"
        push_key(window.sdl_id, true, numbers[1], numbers[2])
        push_key(window.sdl_id, false, numbers[1], numbers[2])
    elseif kind == "letter"
        push_letter(window.sdl_id, numbers[1])
    elseif kind == "wheel"
        put_mouse(window, numbers[2], numbers[3])
        push_move(window.sdl_id, numbers[2], numbers[3], 0)
        push_wheel(window.sdl_id, numbers[1])
    elseif kind == "turn"
        push_wheel(window.sdl_id, numbers[1])
    elseif kind == "size"
        # A window system tells the program the new size of a window. The driver `dummy` does not, and the editor paints nothing without this event.
        SDL_SetWindowSize(window.win, numbers[1], numbers[2])
        push_window_event(window.sdl_id, UInt8(SDL_WINDOWEVENT_RESIZED), numbers[1], numbers[2])
    elseif kind == "place"
        SDL_SetWindowPosition(window.win, numbers[1], numbers[2])
    elseif kind == "window"
        push_window_event(window.sdl_id, UInt8(numbers[1]), numbers[2], numbers[3])
    elseif kind == "move"
        push_move(window.sdl_id, numbers[1], numbers[2], numbers[3])
    elseif kind == "press" || kind == "release"
        push_key(window.sdl_id, kind == "press", numbers[1], numbers[2])
    else
        push_button(window.sdl_id, kind == "down", numbers[1], numbers[2], numbers[3], numbers[4])
    end
    return nothing
end

"The buttons that are down after a line of the inputs, when `held_buttons` were down before it. The first bit is the left button."
function get_held_buttons(line::String, held_buttons::Int)
    words = split(line, ' ')
    kind = words[1]
    kind == "move" && return parse(Int, words[4])
    kind == "down" && return held_buttons | (1 << (parse(Int, words[4]) - 1))
    kind == "up" && return held_buttons & ~(1 << (parse(Int, words[4]) - 1))
    return held_buttons
end

# ── the document, the caret and the picture ──

"The JSON text of a document. An empty place is `?` with the text that waits in it."
describe_document(::JsonNull) = "null"
describe_document(document::JsonBool) = string(document.value)
describe_document(document::JsonNumber) = document.value === nothing ? "" : string(document.value)
describe_document(document::JsonString) = string("\"", document.value, "\"")
describe_document(document::JsonInsertion) = string("?", document.value)
describe_document(document::JsonObjectEntry) = string("\"", document.key, "\":", describe_document(document.value))
describe_document(document::JsonArray) = string("[", join([describe_document(element) for element in document.elements], ","), "]")
describe_document(document::JsonObject) = string("{", join([describe_document(entry) for entry in document.entries], ","), "}")
describe_document(document) = string(nameof(typeof(document)))

"The JSON document that the window holds now. An edit can put another document in its place."
find_json_document(editor::Editor) = get_wrapped_document(editor.document).windows[1].content

"The path of the caret or of the selection in the document, such as `.entries[1].value.value{3}`."
function describe_caret(document)
    selection = get_stored_selection(document)
    return selection === nothing ? "no caret" : string("caret", join([describe_step(step) for step in get_reference_steps(selection)]))
end

describe_step(step::AFieldReferenceStep) = string(".", step.name)
describe_step(step::ARangeReferenceStep) = step.direction === :backward ? string("{", step.stop, ":", step.start, "}") : string("{", step.start, ":", step.stop, "}")
describe_step(step::ReferenceStep) = string("(", nameof(typeof(step)), ")")

"The bytes of the window, four for each pixel."
function read_window_pixels(editor::Editor)
    renderer = (only(values(editor.backend.windows))::SdlWindowResources).renderer
    width, height = Ref{Cint}(0), Ref{Cint}(0)
    SDL_GetRendererOutputSize(renderer, width, height)
    bytes = [0x00 for _ in 1:4*Int(width[])*Int(height[])]
    GC.@preserve bytes SDL_RenderReadPixels(renderer, C_NULL, UInt32(SDL_PIXELFORMAT_ARGB8888), pointer(bytes), Cint(4 * width[]))
    return bytes
end

"A number that differs when one byte or the order of the bytes differs."
function compute_check_number(bytes::Vector{UInt8})
    total = 7
    for byte in bytes
        total = (total * 31 + Int(byte)) % 1000000007
    end
    return total
end

"Whether each pixel has the colour of the first one. A pixel has four bytes."
function is_single_color(bytes::Vector{UInt8})
    for place in 5:length(bytes)
        bytes[place] == bytes[place - 4] || return false
    end
    return true
end

"The number of the picture of the window. A picture with only one colour shows nothing of the document, so it has a text in place of the number."
function describe_picture(editor::Editor)
    bytes = read_window_pixels(editor)
    return is_single_color(bytes) ? EMPTY_PICTURE : string(compute_check_number(bytes))
end

const EMPTY_PICTURE = "only one colour"

"A number that differs when one letter or the order of the letters differs."
function compute_text_number(texts::Vector{String})
    total = 7
    for text in texts, letter in text
        total = (total * 31 + Int(letter)) % 1000000007
    end
    return total
end

"The count of the lines that go into one window."
const WINDOW_LINE_COUNT = 25

"""
Give the first `count` lines of the inputs to windows, and quit each window after its lines. The result has one text for the
first picture of each window and one for each line: the line, the document, and for every fifth line the number of the picture.
"""
function run_json_windows(count::Int)
    lines = list_input_lines()
    texts = String[]
    for start in 1:WINDOW_LINE_COUNT:count
        append!(texts, run_json_window(lines[start:min(count, start + WINDOW_LINE_COUNT - 1)]))
    end
    return texts
end

"""
Write texts, one on each line. With one argument, the count of the inputs, they are those of `run_json_windows`. With two arguments, the first event
and the step, they are those of `run_json_events`. With the argument `session`, they are those of `run_json_sessions`. A person can compare the
output with that of Julia.
"""
function print_json_windows(arguments::Vector{String})
    if arguments == ["session"]
        run_json_sessions(text -> println(text))
        return 0
    end
    numbers = [parse(Int, argument) for argument in arguments]
    if length(numbers) == 1
        foreach(text -> println(text), run_json_windows(numbers[1]))
    else
        run_json_events(text -> println(text), numbers[1], numbers[2])
    end
    return 0
end

function run_json_window(lines::Vector{String})
    editor = open_json_window()
    run_input_frames!(editor, 0)
    texts = [describe_state(editor, "start", true)]
    for (number, line) in enumerate(lines)
        push_input_line(editor, line)
        run_input_frames!(editor, number)
        push!(texts, describe_state(editor, line, number % 5 == 0))
    end
    quit_backend!(editor.backend)
    return texts
end

function describe_state(editor::Editor, line::String, has_picture::Bool)
    picture = has_picture ? describe_picture(editor) : "-"
    return string(line, " | ", describe_document(find_json_document(editor)), " | ", picture)
end

"The document, the caret or the selection, and the number of the picture."
describe_window(editor::Editor) = (document = find_json_document(editor);
    string(describe_document(document), " | ", describe_caret(document), " | ", describe_picture(editor)))

# ── one event in each window ──

include("JsonWindowEvents.jl")

"""
Give each event from the number `first`, in steps of `step`, a window of its own. Each text has the event, the document, the caret and the number of the
picture after it. The editor goes on after a fault, as for a person, and the text has the message of each fault. The texts go to `take_text` one by one.
"""
function run_json_events(take_text, first::Int, step::Int)
    events = list_events()
    for place in first:step:length(events)
        take_text(run_json_event(events[place]))
    end
    return nothing
end

function run_json_event(event::String)
    editor = open_json_window(; fault_policy = FaultPolicy())
    run_input_frames!(editor, 0)
    held_buttons = 0
    for (number, line) in enumerate(split(event, ';'))
        push_input_line(editor, String(line))
        held_buttons = get_held_buttons(String(line), held_buttons)
        run_input_frames!(editor, number, held_buttons)
    end
    messages = [string(" | ", record.message) for record in get_fault_records(editor.faults)]
    text = string(event, " | ", describe_window(editor), join(messages))
    quit_backend!(editor.backend)
    return text
end

# ── a session in the loop of the editor ──

include("JsonWindowSession.jl")

end # module

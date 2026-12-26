"""
The JSON editor in its window, with inputs from a file. The program opens the JSON example with the SDL backend, gives the window
the lines of `JsonWindowInputs.txt` through the queue of SDL, and describes the document and the picture after them. The converter
takes it to show that the converted editor gives the same document and the same pixels as the one in Julia.

An input can put one number in the place of the whole document, so each group of 25 lines starts with a new window.

The time of the editor is the number of the frame, so two runs give the same result. The window has only the wrapper of the window
itself: no palette, no menu and no tooltip.
"""
module JsonWindow

using ProjecturedJSON.JsonModule: JsonArray, JsonBool, JsonInsertion, JsonNull, JsonNumber, JsonObject, JsonObjectEntry, JsonString
using ProjecturedKernel.BackendModule: quit_backend!, wait_for_input
using ProjecturedKernel.DocumentModule: get_wrapped_document
using ProjecturedKernel.EditorModule: Editor, build_editor, run_measured_frame!
using ProjecturedSDL.SdlModule: SdlBackend, SdlWindowResources
using SimpleDirectMediaLayer.LibSDL2

const EXAMPLE_FOLDER = joinpath(@__DIR__, "..", "..", "..", "example", "domain", "json")
include(joinpath(EXAMPLE_FOLDER, "JsonDocumentExample.jl"))
include(joinpath(EXAMPLE_FOLDER, "JsonProjectionExample.jl"))

# ── the editor ──

"The JSON example in a window of 800 x 600 pixels. Each wrapper that is on by default is off, but not the one of the window."
function open_json_window()
    return build_editor(make_json_document_example(), make_json_projection_example(); backend = SdlBackend(), window = (; title = "JSON", width = 800, height = 600),
        agent_event = false, appearance = false, context_menu = false, document_release = false, evaluator = false, explorer = false, focus_cycling = false,
        open_files = false, os_clipboard = false, settings = false, system_process = false, tabs = false, task = false, terminal_programs = false,
        tooltip = false, workspace_files = false)
end

"Run the two frames that take one input: the first one reads it and changes the document, and the second one shows what waited."
function run_input_frames!(editor::Editor, number::Int)
    for part in 0:1
        wait_for_input(editor.backend, editor.devices, 0.0)
        run_measured_frame!(editor, (2 * number + part) * 0.05)
    end
    return nothing
end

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

function push_button(window::UInt32, is_down::Bool, x::Int, y::Int)
    type = is_down ? SDL_MOUSEBUTTONDOWN : SDL_MOUSEBUTTONUP
    return push_event(SDL_MouseButtonEvent(UInt32(type), 0, window, 0, SDL_BUTTON_LEFT, is_down, 1, 0, x, y))
end

function push_key(window::UInt32, is_down::Bool, code::Int, modifiers::Int)
    type = is_down ? SDL_KEYDOWN : SDL_KEYUP
    return push_event(SDL_KeyboardEvent(UInt32(type), 0, window, is_down, 0, 0, 0, SDL_Keysym(SDL_SCANCODE_UNKNOWN, Int32(code), UInt16(modifiers), 0)))
end

function push_letter(window::UInt32, letter::Int)
    return push_event(SDL_TextInputEvent(UInt32(SDL_TEXTINPUT), 0, window, (letter, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)))
end

"""
Give the window the input of one line: `click <x> <y>`, `key <code> <modifiers>`, `letter <number>`, `wheel <steps> <x> <y>`
or `size <width> <height>`. The codes and the modifiers are the numbers of SDL.
"""
function push_input_line(editor::Editor, line::String)
    words = split(line, ' ')
    kind = words[1]
    numbers = [parse(Int, words[place]) for place in 2:length(words)]
    window = only(values(editor.backend.windows))::SdlWindowResources
    if kind == "click"
        push_button(window.sdl_id, true, numbers[1], numbers[2])
        push_button(window.sdl_id, false, numbers[1], numbers[2])
    elseif kind == "key"
        push_key(window.sdl_id, true, numbers[1], numbers[2])
        push_key(window.sdl_id, false, numbers[1], numbers[2])
    elseif kind == "letter"
        push_letter(window.sdl_id, numbers[1])
    elseif kind == "wheel"
        push_event(SDL_MouseMotionEvent(UInt32(SDL_MOUSEMOTION), 0, window.sdl_id, 0, 0, numbers[2], numbers[3], 0, 0))
        push_event(SDL_MouseWheelEvent(UInt32(SDL_MOUSEWHEEL), 0, window.sdl_id, 0, 0, numbers[1], 0, 0.0f0, Cfloat(numbers[1])))
    else
        SDL_SetWindowSize(window.win, numbers[1], numbers[2])
    end
    return nothing
end

# ── the document and the picture ──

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
The start of the executable: write the texts of `run_json_windows`, one on each line. The argument is the count of the inputs.
A person can compare the output with that of Julia.
"""
function print_json_windows(arguments::Vector{String})
    for text in run_json_windows(parse(Int, arguments[1]))
        println(text)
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
    picture = has_picture ? string(compute_check_number(read_window_pixels(editor))) : "-"
    return string(line, " | ", describe_document(find_json_document(editor)), " | ", picture)
end

end # module

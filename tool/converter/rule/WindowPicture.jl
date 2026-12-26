"""
A program that draws the JSON example of the editor with the SDL backend, and reads random events with it. It uses
the real backend, and it builds the canvas with plain calls, because no projection of the editor runs in it. The converter takes it to
show that the converted backend draws the same pixels and reads the same inputs as the one in Julia.
"""
module WindowPicture

using ProjecturedKernel.BackendModule: initialize_backend!, quit_backend!, write_to_devices!
using ProjecturedKernel.DeviceModule: Device
using ProjecturedKernel.EventModule: KeyDown, KeyPress, KeyUp, ModifierKeys, MouseButtons, MouseDown, MouseMove, MouseScroll, MouseUp, WindowInput, WindowResize
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsPointerShape, GraphicsRect, GraphicsText, layout_none, layout_vertical
using ProjecturedPlatform.ScreenModule: ScreenDocument, WindowDocument
using ProjecturedPlatform.StyleModule: FontFileMeasure, StyleColor, StyleFont
using ProjecturedSDL.SdlModule: SdlBackend, _poll_window_input
using SimpleDirectMediaLayer.LibSDL2

# ── the canvas ──

"One text of a line, with the name of its color. A bracket is bold."
struct TextPart
    text::String
    color::Symbol
    is_bold::Bool
end

TextPart(text::String, color::Symbol) = TextPart(text, color, false)

const LETTER_WIDTH = 7
const LINE_HEIGHT = 14

"The color of a part, as the JSON example has it."
function get_part_color(name::Symbol)
    name === :key && return StyleColor(0x3a / 255, 0x5b / 255, 0xc7 / 255, 1.0)
    name === :text && return StyleColor(0x21 / 255, 0x83 / 255, 0x58 / 255, 1.0)
    name === :number && return StyleColor(0xc6 / 255, 0x4c / 255, 0x02 / 255, 1.0)
    name === :word && return StyleColor(0xc2 / 255, 0x29 / 255, 0x8a / 255, 1.0)
    name === :hint && return StyleColor(0x80 / 255, 0x83 / 255, 0x8d / 255, 1.0)
    return StyleColor(0x60 / 255, 0x64 / 255, 0x6c / 255, 1.0)
end

add_key!(parts::Vector{TextPart}, name::String) =
    push!(parts, TextPart("\"", :key), TextPart(name, :key), TextPart("\"", :key), TextPart(": ", :sign))
add_text!(parts::Vector{TextPart}, text::String) = push!(parts, TextPart("\"", :sign), TextPart(text, :text), TextPart("\"", :sign))

"The parts of one line: a key or an empty text, a value, and whether a comma follows."
function make_line(key::String, value::String, kind::Symbol, has_comma::Bool)
    parts = TextPart[]
    key == "" || add_key!(parts, key)
    kind === :text ? add_text!(parts, value) : push!(parts, TextPart(value, kind, kind === :bracket))
    has_comma && push!(parts, TextPart(",", :sign))
    return parts
end

"The lines of the JSON example, each with its indentation in letters."
list_lines() = [
    (0, make_line("", "{", :bracket, false)),
    (2, make_line("name", "Alice", :text, true)),
    (2, make_line("age", "30", :number, true)),
    (2, make_line("active", "true", :word, true)),
    (2, make_line("address", "{", :bracket, false)),
    (4, make_line("street", "123 Main St", :text, true)),
    (4, make_line("city", "Wonderland", :text, true)),
    (4, make_line("zip", "12345", :text, false)),
    (2, make_line("", "}", :bracket, true)),
    (2, make_line("scores", "[", :bracket, false)),
    (4, make_line("", "95", :number, true)),
    (4, make_line("", "87", :number, true)),
    (4, make_line("", "100", :number, false)),
    (2, make_line("", "]", :bracket, true)),
    (2, make_line("tags", "[", :bracket, false)),
    (4, make_line("", "admin", :text, true)),
    (4, make_line("", "editor", :text, true)),
    (4, make_line("", "reviewer", :text, false)),
    (2, make_line("", "]", :bracket, true)),
    (2, make_line("meta", "{", :bracket, false)),
    (4, make_line("created", "2025-01-15", :text, true)),
    (4, make_line("version", "2", :number, true)),
    (4, make_line("draft", "false", :word, false)),
    (2, make_line("", "}", :bracket, true)),
    (2, make_line("placeholder", "enter json value", :hint, false)),
    (0, make_line("", "}", :bracket, false))]

"The canvas of one line. Each part stands behind the part before it."
function make_line_canvas(measure::FontFileMeasure, indentation::Int, parts::Vector{TextPart}, y::Int)
    x = indentation * LETTER_WIDTH
    texts = Any[]
    for part in parts
        font = StyleFont("Ubuntu Mono", 14; weight = part.is_bold ? 700 : 400)
        push!(texts, GraphicsText(part.text, x, 0; font, measure, color = get_part_color(part.color)))
        x += LETTER_WIDTH * length(part.text)
    end
    return GraphicsCanvas(texts; y, overlapping = false)
end

"The canvas that the projections of the editor make for the JSON example."
function make_json_canvas()
    measure = FontFileMeasure()
    rows = Any[]
    for (indentation, parts) in list_lines()
        push!(rows, make_line_canvas(measure, indentation, parts, LINE_HEIGHT * length(rows)))
    end
    caret = GraphicsRect(0, 0, 0, 0; color = StyleColor(0x1c / 255, 0x20 / 255, 0x24 / 255, 1.0))
    page = GraphicsCanvas(Any[GraphicsCanvas(Any[]; overlapping = false), GraphicsCanvas(rows; layout = layout_vertical, overlapping = false),
        caret, GraphicsPointerShape(0, 0, 231, 365, :ibeam), GraphicsCanvas(Any[]; w = 231, h = 365)]; w = 231, h = 365)
    return GraphicsCanvas(Any[page, GraphicsPointerShape(0, 0, 0, 0, :default)]; w = 231, h = 365)
end

make_json_screen() = ScreenDocument([WindowDocument(; id = :JSON, title = "JSON", width = 800, height = 600, content = make_json_canvas())])

"The bytes of the window, four for each pixel."
function read_window_pixels(backend::SdlBackend)
    renderer = backend.windows[:JSON].renderer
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

"Draw the JSON example in a new window. The result is the count of the bytes and their check number, for the first picture and after a second draw."
function draw_window()
    backend = SdlBackend()
    initialize_backend!(backend)
    screen = make_json_screen()
    write_to_devices!(backend, Device[], screen)
    first_bytes = read_window_pixels(backend)
    write_to_devices!(backend, Device[], screen)
    second_bytes = read_window_pixels(backend)
    quit_backend!(backend)
    return (length(first_bytes), compute_check_number(first_bytes), compute_check_number(second_bytes))
end

"Draw the example `count` times with one backend. The result has the milliseconds of each draw, and the number of the last picture."
function measure_draws(count::Int)
    backend = SdlBackend()
    initialize_backend!(backend)
    times = Float64[]
    for _ in 1:count
        screen = make_json_screen()
        start = time_ns()
        write_to_devices!(backend, Device[], screen)
        push!(times, Float64(time_ns() - start) / 1.0e6)
    end
    number = compute_check_number(read_window_pixels(backend))
    quit_backend!(backend)
    return times, number
end

"The start of the program that measures the draws. Its argument is their count, and it prints one line."
function run_draws(arguments::Vector{String})::Int
    times, number = measure_draws(parse(Int, arguments[1]))
    first_time = times[1]
    sort!(times)
    println("first ", first_time, " ms, median ", times[div(length(times), 2) + 1], " ms, most ", times[length(times)], " ms, check number ", number)
    return 0
end

# ── random events ──

"The next number of a row of numbers that looks random, from 0 to `limit - 1`."
function draw_number!(state::Base.RefValue{Int}, limit::Int)
    state[] = (state[] * 1103515245 + 12345) % 2147483648
    return (state[] >> 8) % limit
end

"Put one event of any kind into the queue of SDL. The memory comes from C, as SDL reads it."
function push_event(event::T) where {T}
    memory = SDL_calloc(1, sizeof(SDL_Event))
    unsafe_store!(Ptr{T}(memory), event)
    SDL_PushEvent(Ptr{SDL_Event}(memory)) == 1 || error(unsafe_string(SDL_GetError()))
    SDL_free(memory)
    return nothing
end

"The codes of a few keys: letters, signs, and keys without a letter."
list_key_codes() = [97, 122, 48, 32, 44, 13, 9, 27, 8, 127, 1073741903, 1073741904, 1073741905, 1073741906, 1073741898, 1073741901,
    1073741882, 1073742048, 1073742049, 1073742050, 1073741925, 233, 0]

"The bytes of a few texts, each with its length in bytes."
list_typed_bytes() = [(97, 0, 0), (34, 0, 0), (-61, -87, 0), (-30, -126, -84), (32, 0, 0), (0, 0, 0)]

function push_random_event!(state::Base.RefValue{Int}, window::UInt32)
    kind = draw_number!(state, 20)
    window = draw_number!(state, 16) == 0 ? UInt32(77 * draw_number!(state, 2)) : window
    x, y = draw_number!(state, 900) - 50, draw_number!(state, 700) - 50
    if kind < 5
        code = Int32(rand_item!(state, list_key_codes()))
        modifiers = UInt16(rand_item!(state, [0, 1, 2, 64, 128, 256, 512, 1024, 4096, 8192, 65, 833]))
        is_down = draw_number!(state, 3) > 0
        type = is_down ? SDL_KEYDOWN : SDL_KEYUP
        push_event(SDL_KeyboardEvent(UInt32(type), 0, window, is_down, draw_number!(state, 2), 0, 0, SDL_Keysym(SDL_SCANCODE_UNKNOWN, code, modifiers, 0)))
    elseif kind < 8
        a, b, c = rand_item!(state, list_typed_bytes())
        push_event(SDL_TextInputEvent(UInt32(SDL_TEXTINPUT), 0, window, (a, b, c, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)))
    elseif kind < 12
        push_event(SDL_MouseMotionEvent(UInt32(SDL_MOUSEMOTION), 0, window, 0, draw_number!(state, 8), x, y, 0, 0))
    elseif kind < 15
        is_down = draw_number!(state, 2) == 0
        type = is_down ? SDL_MOUSEBUTTONDOWN : SDL_MOUSEBUTTONUP
        push_event(SDL_MouseButtonEvent(UInt32(type), 0, window, 0, draw_number!(state, 7), is_down, 1, 0, x, y))
    elseif kind < 17
        dx, dy = draw_number!(state, 5) - 2, draw_number!(state, 5) - 2
        push_event(SDL_MouseWheelEvent(UInt32(SDL_MOUSEWHEEL), 0, window, 0, dx, dy, 0, Cfloat(dx / 4), Cfloat(dy / 2)))
    elseif kind < 19
        change = rand_item!(state, [1, 3, 5, 7, 9, 11, 13, 14])        # no gain of the focus, which starts a program
        push_event(SDL_WindowEvent(UInt32(SDL_WINDOWEVENT), 0, window, change, 0, 0, 0, 300 + draw_number!(state, 600), 200 + draw_number!(state, 500)))
    elseif draw_number!(state, 4) == 0
        push_event(SDL_QuitEvent(UInt32(SDL_QUIT), 0))
    else
        push_event(SDL_UserEvent(UInt32(SDL_USEREVENT), 0, window, 5, C_NULL, C_NULL))
    end
    return nothing
end

rand_item!(state::Base.RefValue{Int}, items::Vector) = items[1 + draw_number!(state, length(items))]

"The names of the modifier keys that are held."
function describe_modifiers(modifiers::ModifierKeys)
    return string(modifiers.shift ? "S" : "", modifiers.ctrl ? "C" : "", modifiers.alt ? "A" : "", modifiers.meta ? "M" : "")
end

describe_buttons(buttons::MouseButtons) = string(buttons.left ? "L" : "", buttons.middle ? "M" : "", buttons.right ? "R" : "", buttons.back ? "B" : "", buttons.forward ? "F" : "")

"An event of the editor as a text, without its time."
describe_event(event) = string(nameof(typeof(event)))
describe_event(event::KeyDown) = string("down ", event.key, " ", describe_modifiers(event.modifiers), " ", event.repeat)
describe_event(event::KeyUp) = string("up ", event.key, " ", describe_modifiers(event.modifiers))
describe_event(event::KeyPress) = string("press ", event.text, " ", describe_modifiers(event.modifiers))
describe_event(event::MouseDown) = string("button down ", event.button, " ", event.x, " ", event.y, " ", describe_modifiers(event.modifiers))
describe_event(event::MouseUp) = string("button up ", event.button, " ", event.x, " ", event.y, " ", describe_modifiers(event.modifiers))
describe_event(event::MouseMove) = string("move ", event.x, " ", event.y, " ", describe_buttons(event.buttons), " ", describe_modifiers(event.modifiers))
describe_event(event::MouseScroll) = string("wheel ", event.dx, " ", event.dy, " ", event.x, " ", event.y, " ", event.precise_dx, " ", event.precise_dy, " ", describe_modifiers(event.modifiers))
describe_event(event::WindowResize) = string("size ", event.width, " ", event.height)

describe_input(input::WindowInput) = string(input.window_id, " ", describe_event(input.event))

"The inputs that wait, as texts. The backend gives an input or a motion of the pointer, and it keeps the letter of a Return and a Tab."
function read_inputs(backend::SdlBackend)
    texts = String[]
    while true
        input, motion = _poll_window_input(backend)
        input === nothing && motion === nothing && return texts
        input === nothing || push!(texts, describe_input(input))
        motion === nothing || push!(texts, describe_input(motion))
        for waiting in backend.pending_inputs
            push!(texts, describe_input(waiting))
        end
        empty!(backend.pending_inputs)
    end
end

"A number that differs when one letter or the order of the letters differs."
function compute_text_number(texts::Vector{String})
    total = 7
    for text in texts, letter in text
        total = (total * 31 + Int(letter)) % 1000000007
    end
    return total
end

"Push `count` random events into the queue of SDL, 50 at a time, and read them with the backend."
function read_random_events(count::Int)
    backend = SdlBackend()
    initialize_backend!(backend)
    write_to_devices!(backend, Device[], make_json_screen())
    read_inputs(backend)
    state = Ref(4321)
    texts = String[]
    for number in 1:count
        push_random_event!(state, backend.windows[:JSON].sdl_id)
        number % 50 == 0 && append!(texts, read_inputs(backend))
    end
    append!(texts, read_inputs(backend))
    quit_backend!(backend)
    return texts
end

end # module

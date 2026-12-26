"""
A small program with a window of SDL. It draws a picture and reads events with the forms that the backend
uses, and it calls the functions of C that the smallest window of the editor needs. The converter takes it to show
that the declarations of SDL give the same pixels and the same events in Giulia.
"""
module SdlSample

using SimpleDirectMediaLayer: LibSDL2
using SimpleDirectMediaLayer.LibSDL2

"The path of a font of the editor. A macro gives it, because a constant of Giulia is a written value."
macro font_file(name)
    return normpath(joinpath(@__DIR__, "..", "..", "..", "asset", "font", name))
end

const FONT_FILE = @font_file "DejaVuSans.ttf"

"The title of a window. Only the run knows its type, as in a document of the editor."
struct SampleTitle
    text::Any
end

struct SampleWindow
    window::Ptr{SDL_Window}
    renderer::Ptr{SDL_Renderer}
    font::Ptr{TTF_Font}
end

check(status) = status == 0 || error(unsafe_string(SDL_GetError()))

function open_sample(width::Int, height::Int)
    SDL_SetHint(SDL_HINT_RENDER_SCALE_QUALITY, "1")
    check(SDL_Init(SDL_INIT_VIDEO))
    check(TTF_Init())
    window = SDL_CreateWindow(SampleTitle("sample").text, SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED, Int32(width), Int32(height),
        UInt32(SDL_WINDOW_SHOWN | SDL_WINDOW_RESIZABLE | SDL_WINDOW_ALLOW_HIGHDPI))
    window == C_NULL && error(unsafe_string(SDL_GetError()))
    renderer = SDL_CreateRenderer(window, Int32(-1), UInt32(SDL_RENDERER_SOFTWARE))
    renderer == C_NULL && error(unsafe_string(SDL_GetError()))
    font = TTF_OpenFont(FONT_FILE, 18)
    font == C_NULL && error(unsafe_string(SDL_GetError()))
    TTF_SetFontHinting(font, TTF_HINTING_LIGHT)
    SDL_StartTextInput()
    return SampleWindow(window, renderer, font)
end

function close_sample(sample::SampleWindow)
    SDL_StopTextInput()
    TTF_CloseFont(sample.font)
    SDL_DestroyRenderer(sample.renderer)
    SDL_DestroyWindow(sample.window)
    TTF_Quit()
    SDL_Quit()
    return nothing
end

# ── the picture ──

"The surface of one letter, and the row of its baseline."
function render_letter(font::Ptr{TTF_Font}, letter::Char, color::SDL_Color)
    left, right, bottom, top, advance = Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0)
    check(ccall((:TTF_GlyphMetrics32, LibSDL2.libsdl2_ttf), Cint,
        (Ptr{TTF_Font}, UInt32, Ref{Cint}, Ref{Cint}, Ref{Cint}, Ref{Cint}, Ref{Cint}),
        font, UInt32(letter), left, right, bottom, top, advance))
    surface = ccall((:TTF_RenderGlyph32_Blended, LibSDL2.libsdl2_ttf), Ptr{SDL_Surface},
        (Ptr{TTF_Font}, UInt32, SDL_Color), font, UInt32(letter), color)
    return surface, max(Int(TTF_FontAscent(font)), Int(top[])), Int(advance[])
end

"One surface with the letters of a text, as the backend makes it."
function render_text(font::Ptr{TTF_Font}, text::String, color::SDL_Color)
    combined = SDL_CreateRGBSurfaceWithFormat(UInt32(0), Cint(90), Cint(TTF_FontHeight(font)), Cint(32), UInt32(SDL_PIXELFORMAT_ARGB8888))
    SDL_FillRect(combined, C_NULL, SDL_MapRGBA(unsafe_load(combined).format, color.r, color.g, color.b, UInt8(0)))
    place = 0
    for letter in text
        surface, baseline, advance = render_letter(font, letter, color)
        info = unsafe_load(surface)
        SDL_SetSurfaceBlendMode(surface, SDL_BLENDMODE_BLEND)
        destination = Ref(SDL_Rect(Cint(place), Cint(Int(TTF_FontAscent(font)) - baseline), info.w, info.h))
        SDL_BlitSurface(surface, C_NULL, combined, destination)
        SDL_FreeSurface(surface)
        place += advance
    end
    return combined
end

function draw_text(sample::SampleWindow, text::String, x::Int, y::Int)
    surface = render_text(sample.font, text, SDL_Color(0x20, 0x40, 0xa0, 0xff))
    texture = SDL_CreateTextureFromSurface(sample.renderer, surface)
    SDL_FreeSurface(surface)
    SDL_SetTextureScaleMode(texture, SDL_ScaleModeNearest)
    width, height = Ref{Cint}(0), Ref{Cint}(0)
    check(SDL_QueryTexture(texture, C_NULL, C_NULL, width, height))
    check(SDL_RenderCopy(sample.renderer, texture, C_NULL, Ref(SDL_Rect(x, y, width[], height[]))))
    SDL_DestroyTexture(texture)
    return nothing
end

function draw_triangle(renderer::Ptr{SDL_Renderer})
    none = SDL_FPoint(0.0f0, 0.0f0)
    corners = SDL_Vertex[
        SDL_Vertex(SDL_FPoint(Cfloat(70.5), Cfloat(5)), SDL_Color(255, 0, 0, 255), none),
        SDL_Vertex(SDL_FPoint(Cfloat(110), Cfloat(30.25)), SDL_Color(0, 255, 0, 255), none),
        SDL_Vertex(SDL_FPoint(Cfloat(60), Cfloat(35)), SDL_Color(0, 0, 255, 128), none),
    ]
    places = Cint[0, 1, 2]
    GC.@preserve corners places begin
        check(SDL_RenderGeometry(renderer, Ptr{SDL_Texture}(C_NULL), pointer(corners), Cint(3), pointer(places), Cint(3)))
    end
    return nothing
end

"Draw into a texture, as the backend does with each frame, and copy it into the window."
function draw_picture(sample::SampleWindow, width::Int, height::Int)
    renderer = sample.renderer
    target = SDL_CreateTexture(renderer, UInt32(SDL_PIXELFORMAT_ARGB8888), Cint(SDL_TEXTUREACCESS_TARGET), Cint(width), Cint(height))
    check(SDL_SetRenderTarget(renderer, target))
    check(SDL_SetRenderDrawBlendMode(renderer, SDL_BLENDMODE_BLEND))
    SDL_SetRenderDrawColor(renderer, 0xf9, 0xf9, 0xfb, 0xff)
    check(SDL_RenderClear(renderer))
    SDL_SetRenderDrawColor(renderer, UInt8(200), UInt8(30), UInt8(60), UInt8(128))
    check(SDL_RenderFillRect(renderer, Ref(SDL_Rect(Int32(4), Int32(4), Int32(50), Int32(20)))))
    SDL_RenderSetClipRect(renderer, Ref(SDL_Rect(0, 0, 40, height)))
    check(SDL_RenderFillRectF(renderer, Ref(SDL_FRect(Cfloat(10.5), Cfloat(12.25), Cfloat(60), Cfloat(8)))))
    SDL_RenderSetClipRect(renderer, C_NULL)
    draw_triangle(renderer)
    draw_text(sample, "Alma é", 6, 40)
    SDL_RenderSetScale(renderer, Cfloat(2), Cfloat(1.5))
    SDL_RenderFillRect(renderer, Ref(SDL_Rect(50, 45, 5, 4)))
    SDL_RenderSetScale(renderer, 1, 1)
    check(SDL_SetRenderTarget(renderer, C_NULL))
    check(SDL_RenderCopy(renderer, target, C_NULL, C_NULL))
    return target
end

"The bytes of the window, four for each pixel."
function read_pixels(renderer::Ptr{SDL_Renderer}, width::Int, height::Int)
    bytes = [0x00 for _ in 1:4*width*height]
    GC.@preserve bytes check(SDL_RenderReadPixels(renderer, C_NULL, UInt32(SDL_PIXELFORMAT_ARGB8888), pointer(bytes), Cint(4 * width)))
    return bytes
end

"A number that differs when one byte or the order of the bytes differs."
function compute_check_number(bytes::Vector{UInt8})
    total = 7
    for byte in bytes
        total = (total * 257 + Int(byte)) % 1000000007
    end
    return total
end

function draw_sample(width::Int, height::Int)
    sample = open_sample(width, height)
    target = draw_picture(sample, width, height)
    bytes = read_pixels(sample.renderer, width, height)
    SDL_RenderPresent(sample.renderer)
    SDL_DestroyTexture(target)
    close_sample(sample)
    return bytes
end

# ── what the window says ──

function measure_sample(sample::SampleWindow)
    width, height, output_width, output_height = Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0)
    SDL_SetWindowSize(sample.window, Int32(150), Int32(90))
    SDL_GetWindowSize(sample.window, width, height)
    check(SDL_GetRendererOutputSize(sample.renderer, output_width, output_height))
    scale_x, scale_y = Ref{Cfloat}(0), Ref{Cfloat}(0)
    SDL_RenderSetScale(sample.renderer, Cfloat(1.25), Cfloat(0.5))
    SDL_RenderGetScale(sample.renderer, scale_x, scale_y)
    area = Ref(SDL_Rect(Int32(0), Int32(0), Int32(0), Int32(0)))
    check(SDL_GetDisplayUsableBounds(SDL_GetWindowDisplayIndex(sample.window), area))
    return (Int(width[]), Int(height[]), Int(output_width[]), Int(output_height[]), Float64(scale_x[]), Float64(scale_y[]), Int(area[].w), Int(area[].h), Int(SDL_GetNumVideoDisplays()))
end

"Whether SDL answers the questions of the backend that have no fixed number."
function ask_sample(sample::SampleWindow)
    info, version, x, y = Ref{SDL_RendererInfo}(), Ref{SDL_version}(), Ref{Cint}(0), Ref{Cint}(0)
    check(SDL_GetRendererInfo(sample.renderer, info))
    SDL_GetVersion(version)
    SDL_GetWindowPosition(sample.window, x, y)
    density = Ref{Cfloat}(0)
    SDL_GetDisplayDPI(Int32(0), density, C_NULL, C_NULL)
    SDL_CreateSystemCursor(SDL_SYSTEM_CURSOR_HAND)
    before = SDL_GetTicks()
    return (unsafe_string(info[].name) == "software" && (info[].flags & UInt32(SDL_RENDERER_SOFTWARE)) != 0, version[].major == 2 && version[].minor == 32,
        SDL_GetWindowFromID(SDL_GetWindowID(sample.window)) == sample.window, unsafe_string(SDL_GetCurrentVideoDriver()) == "dummy",
        x[] > 0 && y[] > 0, SDL_WasInit(SDL_INIT_VIDEO) == SDL_INIT_VIDEO, Int(SDL_GetModState()) == 0, SDL_RegisterEvents(1) >= UInt32(SDL_USEREVENT),
        SDL_GetTicks() >= before, SDL_GetMouseState(x, y) == 0, SDL_RenderIsClipEnabled(sample.renderer) == SDL_FALSE)
end

# ── the events ──

"Put one event of any kind into the queue of SDL. The memory comes from C, as SDL reads it."
function push_event(event::T) where {T}
    memory = SDL_calloc(1, sizeof(SDL_Event))
    unsafe_store!(Ptr{T}(memory), event)
    SDL_PushEvent(Ptr{SDL_Event}(memory)) == 1 || error(unsafe_string(SDL_GetError()))
    SDL_free(memory)
    return nothing
end

function push_events()
    push_event(SDL_WindowEvent(UInt32(SDL_WINDOWEVENT), 0, 3, UInt8(SDL_WINDOWEVENT_RESIZED), 0, 0, 0, 640, -480))
    push_event(SDL_KeyboardEvent(UInt32(SDL_KEYDOWN), 0, 3, 1, 1, 0, 0, SDL_Keysym(SDL_SCANCODE_A, 97, 0x0041, 0)))
    push_event(SDL_KeyboardEvent(UInt32(SDL_KEYUP), 0, 3, 0, 0, 0, 0, SDL_Keysym(SDL_SCANCODE_UNKNOWN, 1073741904, 0x8000, 0)))
    push_event(SDL_TextInputEvent(UInt32(SDL_TEXTINPUT), 0, 3, (-61, -87, 33, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7)))
    push_event(SDL_MouseMotionEvent(UInt32(SDL_MOUSEMOTION), 0, 3, 0, 5, 100, -20, 1, -1))
    push_event(SDL_MouseButtonEvent(UInt32(SDL_MOUSEBUTTONDOWN), 0, 3, 0, 1, 1, 2, 0, 11, 12))
    push_event(SDL_MouseButtonEvent(UInt32(SDL_MOUSEBUTTONUP), 0, 3, 0, 3, 0, 1, 0, 13, 14))
    push_event(SDL_MouseWheelEvent(UInt32(SDL_MOUSEWHEEL), 0, 3, 0, -1, 2, 0, Cfloat(-1.25), Cfloat(2.5)))
    push_event(SDL_DisplayEvent(UInt32(SDL_DISPLAYEVENT), 0, 1, 2, 0, 0, 0, -9))
    push_event(SDL_UserEvent(UInt32(SDL_USEREVENT), 0, 3, -77, C_NULL, C_NULL))
    push_event(SDL_QuitEvent(UInt32(SDL_QUIT), 0))
    return nothing
end

"The bytes of the text of an event up to the first zero."
function read_event_text(event::SDL_Event)
    letters = event.text.text
    bytes = Int[]
    for letter in letters
        letter == 0 && break
        push!(bytes, Int(letter) & 255)
    end
    return bytes
end

function describe_event(event::SDL_Event)
    kind = event.type
    if kind == SDL_QUIT
        return "quit"
    elseif kind == 0x00000200
        return string("window ", Int(event.window.windowID), " ", event.window.event == UInt8(SDL_WINDOWEVENT_RESIZED), " ", Int(event.window.data1), " ", Int(event.window.data2))
    elseif kind == SDL_KEYDOWN || kind == SDL_KEYUP
        keysym = event.key.keysym
        return string(kind == SDL_KEYDOWN ? "down " : "up ", Int(keysym.sym), " ", Int(keysym.mod), " ", event.key.repeat != 0, " ", keysym.scancode == SDL_SCANCODE_A)
    elseif kind == SDL_TEXTINPUT
        return string("text ", read_event_text(event), " ", length(event.text.text))
    elseif kind == SDL_MOUSEMOTION
        return string("motion ", Int(event.motion.x), " ", Int(event.motion.y), " ", Int(event.motion.state))
    elseif kind in (UInt32(SDL_MOUSEBUTTONDOWN), UInt32(SDL_MOUSEBUTTONUP))
        return string("button ", Int(event.button.button), " ", Int(event.button.clicks), " ", Int(event.button.x), " ", Int(event.button.y))
    elseif kind == SDL_MOUSEWHEEL
        return string("wheel ", Int(event.wheel.x), " ", Int(event.wheel.y), " ", Float64(event.wheel.preciseX), " ", Float64(event.wheel.preciseY))
    elseif kind == SDL_DISPLAYEVENT
        return string("display ", Int(event.display.event), " ", Int(event.display.data1))
    end
    return string("other ", kind == SDL_USEREVENT)
end

"Read each event of the queue. SDL marks the end of a turn in its queue, and a loop stops at the mark of the turn before."
function read_events()
    found = String[]
    place = Ref{SDL_Event}()
    for _ in 1:2
        while Bool(SDL_PollEvent(place))
            push!(found, describe_event(place[]))
        end
    end
    return found
end

"The same events through the list of a caller, as the frame of a window that the user drags needs them."
function peek_events()
    events = Vector{SDL_Event}(undef, 16)
    SDL_PumpEvents()
    count = Int(SDL_PeepEvents(events, Cint(16), SDL_GETEVENT, UInt32(SDL_FIRSTEVENT), UInt32(SDL_LASTEVENT)))
    return [describe_event(events[place]) for place in 1:count]
end

wait_for_event(milliseconds::Integer) =
    (@ccall gc_safe=true LibSDL2.libsdl2.SDL_WaitEventTimeout(C_NULL::Ptr{Cvoid}, Cint(milliseconds)::Cint)::Cint) == 1

function run_events()
    sample = open_sample(60, 40)
    read_events()
    was_empty = !wait_for_event(1)
    push_events()
    has_event = wait_for_event(1)
    first_events = read_events()
    push_events()
    second_events = peek_events()
    close_sample(sample)
    return (first_events, was_empty && has_event && first_events == second_events)
end

end # module

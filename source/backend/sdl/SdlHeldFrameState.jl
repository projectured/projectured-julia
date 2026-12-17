# Fragment of `SdlModule` — the state of the held frames of one code unit, which
# `SdlBackend` holds from `prepare_held_frames!` to `end_held_frames!`. The frames
# that read and write it are in `SdlHeldFrames.jl`.

# A texture of a word of the bar, and its size in device pixels.
struct _HeldTexture
    texture::Ptr{SDL_Texture}
    width::Cint
    height::Cint
end

# The textures of the busy bar of one window, made by its renderer: the words of
# each part of the unit, the digits and the unit of the time, the two controls,
# the notice that a stop has no effect, and the question whether to quit.
struct _HeldBarTextures
    parts::Vector{_HeldTexture}
    digits::Vector{_HeldTexture}
    seconds::_HeldTexture
    stop::_HeldTexture
    quit::_HeldTexture
    notice::_HeldTexture
    question::_HeldTexture
end

# The state of the held frames of one unit, which the loop reads and writes.
mutable struct _HeldFrames
    textures::Dict{Symbol,_HeldBarTextures}
    window_ids::Set{UInt32}
    wake_event_type::UInt32
    started_ticks::UInt32
    bar_ticks::UInt32                         # 0 before the bar shows
    pressed_before::Set{UInt8}                # the buttons down at the start of the hold
    kept_releases::Set{Tuple{UInt8,UInt32}}   # their releases, by button and time
    is_stop_asked::Bool
    is_quit_confirmed::Bool
    is_escape_eaten::Bool
    closes::Int
    needs_present::Bool
    # The Stop and the Quit control of the bar of each window, in the coordinates
    # of its events: (x0, y0, x1, y1), or nothing where the bar shows none.
    controls::Dict{UInt32,Tuple{Any,Any}}
    shown::Tuple{Int,Int,Bool,Bool}           # the second, the part, the notice and the question shown last
    vsync_off::Set{Symbol}                    # the windows whose vertical sync the hold turned off
    events::Vector{SDL_Event}                 # the buffer that the events of the queue go through
end

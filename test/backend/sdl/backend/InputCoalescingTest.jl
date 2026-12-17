# `take_from_devices!` collapses a run of pointer motion into its newest sample,
# and a run of wheel turns into their sum.
# The events are pushed onto the real SDL queue, so what is tested is the path
# the editor actually runs, not a stand-in for it.

using ProjecturedKernel.BackendModule: initialize_backend!, take_from_devices!
using ProjecturedKernel.DeviceModule: Device
using ProjecturedKernel.EventModule: KeyDown, KeyPress, KeyUp, MouseButtons, MouseDown,
    MouseMove, MouseScroll, MouseUp, WindowDefocus, WindowInput, WindowLeave, get_event_time

# The SDL bindings, reached through the backend package: this test package
# depends on `ProjecturedSDL`, not on SDL itself.
const _SDL = ProjecturedSDL.SdlModule.SimpleDirectMediaLayer.LibSDL2

const _SDL_KEYDOWN         = 0x00000300
const _SDL_KEYUP           = 0x00000301
const _SDL_MOUSEMOTION     = 0x00000400
const _SDL_MOUSEBUTTONDOWN = 0x00000401
const _SDL_MOUSEBUTTONUP   = 0x00000402
const _SDL_MOUSEWHEEL      = 0x00000403
const _SDL_BUTTON_LEFT     = 0x01
const _SDL_BUTTON_X1       = 0x04         # the back side button
const _SDL_BUTTON_LMASK    = 0x00000001   # the left button in the `state` of a motion
const _SDLK_LCTRL          = Int32(1073742048)
const _KMOD_LCTRL          = 0x0040

# Write one event of type `T` into an `SDL_Event` blob and push it on the queue.
function _push_sdl_event!(payload::T) where {T}
    event = Ref{_SDL.SDL_Event}()
    GC.@preserve event begin
        base = Base.unsafe_convert(Ptr{_SDL.SDL_Event}, event)
        unsafe_store!(convert(Ptr{T}, base), payload)
        _SDL.SDL_PushEvent(event)
    end
end

_push_motion!(x, y; buttons::UInt32 = UInt32(0)) =
    _push_sdl_event!(_SDL.SDL_MouseMotionEvent(_SDL_MOUSEMOTION, UInt32(0), UInt32(0),
                                               UInt32(0), buttons,
                                               Int32(x), Int32(y), Int32(0), Int32(0)))

_push_button_down!(x, y; button::UInt8 = _SDL_BUTTON_LEFT) =
    _push_sdl_event!(_SDL.SDL_MouseButtonEvent(_SDL_MOUSEBUTTONDOWN, UInt32(0), UInt32(0),
                                               UInt32(0), button, UInt8(1),
                                               UInt8(1), UInt8(0), Int32(x), Int32(y)))

_push_button_up!(x, y; button::UInt8 = _SDL_BUTTON_LEFT) =
    _push_sdl_event!(_SDL.SDL_MouseButtonEvent(_SDL_MOUSEBUTTONUP, UInt32(0), UInt32(0),
                                               UInt32(0), button, UInt8(0),
                                               UInt8(1), UInt8(0), Int32(x), Int32(y)))

_push_window_event!(kind) =
    _push_sdl_event!(_SDL.SDL_WindowEvent(UInt32(_SDL.SDL_WINDOWEVENT), UInt32(0), UInt32(0),
                                          UInt8(kind), UInt8(0), UInt8(0), UInt8(0),
                                          Int32(0), Int32(0)))

# A wheel turn of `dy` steps, as SDL reports it: a positive `dy` is a turn away from
# the user. `precise` is the turn with its fraction, which a touchpad gives, and 0
# leaves it out. The fields of the event differ between the versions of the SDL
# bindings, so each field that the turn does not name is 0.
function _push_wheel!(dy; precise = 0)
    T = _SDL.SDL_MouseWheelEvent
    values = Dict(:type => _SDL_MOUSEWHEEL, :y => dy, :preciseY => precise)
    fields = (fieldtype(T, name)(get(values, name, 0)) for name in fieldnames(T))
    _push_sdl_event!(T(fields...))
end

# A key event of the left Ctrl key, with the modifier mask `mod` that SDL gives it.
_push_ctrl_key!(type, mod) =
    _push_sdl_event!(_SDL.SDL_KeyboardEvent(type, UInt32(0), UInt32(0),
                                            type == _SDL_KEYDOWN ? UInt8(1) : UInt8(0),
                                            UInt8(0), UInt8(0), UInt8(0),
                                            _SDL.SDL_Keysym(_SDL.SDL_SCANCODE_LCTRL,
                                                            _SDLK_LCTRL, UInt16(mod),
                                                            UInt32(0))))

# A key event of the Return key, with the modifier mask `mod`; `repeat` marks a
# key-down that the operating system repeats while the key is held.
_push_return_key!(type, mod; repeat::Bool = false) =
    _push_sdl_event!(_SDL.SDL_KeyboardEvent(type, UInt32(0), UInt32(0),
                                            type == _SDL_KEYDOWN ? UInt8(1) : UInt8(0),
                                            UInt8(repeat), UInt8(0), UInt8(0),
                                            _SDL.SDL_Keysym(_SDL.SDL_SCANCODE_RETURN,
                                                            Int32(13), UInt16(mod),
                                                            UInt32(0))))

# Start from an empty queue and an expired rate limit, so each case sees only
# what it pushed.
function _reset_input!(backend)
    _SDL.SDL_PumpEvents()
    _SDL.SDL_FlushEvents(UInt32(0), typemax(UInt32))
    backend.last_hover_motion = 0.0
end

# The `Display` of the backend below has the density 2, so an event holds the half of
# the device coordinates that SDL reports.
_logical(v) = ProjecturedSDL.SdlModule._to_logical(Int(v), 2.0)

function test_input_coalescing()
# SDL has one session in a process, and the end of a backend of another part stops it.
initialize_backend!(SdlBackend())
@testset "pointer motion is coalesced" begin

    backend = SdlBackend()
    backend.display.density = 2.0

    @testset "a run of motion answers with the newest sample" begin
        _reset_input!(backend)
        for (x, y) in ((10, 10), (20, 20), (30, 30), (44, 55))
            _push_motion!(x, y)
        end
        input = take_from_devices!(backend, Device[])
        @test input isa WindowInput
        @test input.event isa MouseMove
        # The newest sample, not the oldest. Answering with (10, 10) here is what
        # left the highlight a frame behind the pointer.
        @test (input.event.x, input.event.y) == (_logical(44), _logical(55))
        # The whole run was consumed, so nothing stale is owed.
        @test take_from_devices!(backend, Device[]) === nothing
    end

    @testset "an event behind a run does not overtake it" begin
        _reset_input!(backend)
        _push_motion!(1, 1)
        _push_motion!(7, 9)
        _push_button_down!(7, 9)
        first_input = take_from_devices!(backend, Device[])
        @test first_input.event isa MouseMove
        @test (first_input.event.x, first_input.event.y) == (_logical(7), _logical(9))
        second_input = take_from_devices!(backend, Device[])
        @test second_input.event isa MouseDown          # the press, after the motion
        @test take_from_devices!(backend, Device[]) === nothing
    end

    @testset "a sample the rate limit blocks is held, not dropped" begin
        _reset_input!(backend)
        _push_motion!(12, 34)
        probe = take_from_devices!(backend, Device[])
        @test probe.event isa MouseMove
        # The rate limit applies to idle motion only. A button held during the
        # run makes it a drag, which is never rate-limited; skip the case then.
        if probe.event.buttons == MouseButtons()
            backend.last_hover_motion = time()   # the limit is now active
            _push_motion!(60, 70)
            @test take_from_devices!(backend, Device[]) === nothing   # held, not answered
            backend.last_hover_motion = 0.0     # the interval has passed
            held = take_from_devices!(backend, Device[])   # the queue is empty by now
            @test held isa WindowInput
            @test held.event isa MouseMove
            # A pointer that stops sends nothing more. Dropping this sample would
            # leave the highlight one step behind for as long as it rests there.
            @test (held.event.x, held.event.y) == (_logical(60), _logical(70))
        end
        _reset_input!(backend)
    end

    @testset "a motion holds the buttons of its own place in the queue" begin
        # The release waits behind the motion, so the motion is the last sample of
        # a drag and holds the left button, not the buttons at the time of the poll.
        _reset_input!(backend)
        _push_motion!(20, 30; buttons = _SDL_BUTTON_LMASK)
        _push_button_up!(20, 30)
        motion = take_from_devices!(backend, Device[])
        @test motion.event isa MouseMove
        @test motion.event.buttons == MouseButtons(:left)
        @test take_from_devices!(backend, Device[]).event isa MouseUp
        @test take_from_devices!(backend, Device[]) === nothing
    end

    @testset "a side button makes the mouse events of back" begin
        _reset_input!(backend)
        _push_button_down!(10, 10; button = _SDL_BUTTON_X1)
        _push_button_up!(10, 10; button = _SDL_BUTTON_X1)
        @test take_from_devices!(backend, Device[]).event.button === :back
        @test take_from_devices!(backend, Device[]).event.button === :back
    end

    @testset "the buttons and the wheel have the names of the event layer" begin
        # SDL numbers the left button 1, the middle 2 and the right 3, and the side
        # buttons 4 and 5. A higher number has no name in the event layer and makes
        # no event.
        for (button, name) in ((0x01, :left), (0x02, :middle), (0x03, :right),
                               (0x04, :back), (0x05, :forward), (0x06, nothing))
            _reset_input!(backend)
            _push_button_down!(10, 10; button)
            _push_button_up!(10, 10; button)
            if name === nothing
                @test take_from_devices!(backend, Device[]) === nothing
            else
                down = take_from_devices!(backend, Device[]).event
                up = take_from_devices!(backend, Device[]).event
                @test down isa MouseDown && down.button === name
                @test up isa MouseUp && up.button === name
            end
        end
        # A turn of the wheel away from the user scrolls up: a positive `dy`.
        _reset_input!(backend)
        _push_wheel!(1)
        scroll = take_from_devices!(backend, Device[]).event
        @test scroll isa MouseScroll && scroll.dy > 0
        _reset_input!(backend)
    end

    @testset "a run of wheel turns answers with their sum" begin
        _reset_input!(backend)
        for _ in 1:3
            _push_wheel!(-1)
        end
        scroll = take_from_devices!(backend, Device[]).event
        @test scroll isa MouseScroll && scroll.dy == -3
        @test take_from_devices!(backend, Device[]) === nothing
    end

    @testset "a turn of a touchpad keeps its fraction" begin
        _reset_input!(backend)
        _push_wheel!(0; precise = -0.25)
        _push_wheel!(-1; precise = -1.25)
        scroll = take_from_devices!(backend, Device[]).event
        @test scroll.dy == -1
        @test scroll.precise_dy ≈ -1.5
        # A wheel that gives no fraction holds its whole notches.
        _reset_input!(backend)
        _push_wheel!(-2)
        @test take_from_devices!(backend, Device[]).event.precise_dy == -2.0
    end

    @testset "an event behind a run of turns does not overtake it" begin
        _reset_input!(backend)
        _push_wheel!(1)
        _push_wheel!(1)
        _push_button_down!(7, 9)
        _push_wheel!(1)
        first_input = take_from_devices!(backend, Device[]).event
        @test first_input isa MouseScroll && first_input.dy == 2
        @test take_from_devices!(backend, Device[]).event isa MouseDown
        last_input = take_from_devices!(backend, Device[]).event
        @test last_input isa MouseScroll && last_input.dy == 1
        # A move after a turn comes after it.
        _reset_input!(backend)
        _push_wheel!(1)
        _push_motion!(20, 20)
        @test take_from_devices!(backend, Device[]).event isa MouseScroll
        moved = take_from_devices!(backend, Device[]).event
        @test moved isa MouseMove && (moved.x, moved.y) == (_logical(20), _logical(20))
        @test take_from_devices!(backend, Device[]) === nothing
    end

    @testset "a press holds the modifiers of its own place in the queue" begin
        # Ctrl goes down, the button goes down, and Ctrl goes up, all before the
        # poll. The press holds Ctrl, because Ctrl was down when it happened.
        _reset_input!(backend)
        _push_ctrl_key!(_SDL_KEYDOWN, _KMOD_LCTRL)
        _push_button_down!(10, 10)
        _push_ctrl_key!(_SDL_KEYUP, 0x0000)
        @test take_from_devices!(backend, Device[]).event isa KeyDown
        down = take_from_devices!(backend, Device[]).event
        @test down isa MouseDown
        @test down.modifiers.ctrl
        up = take_from_devices!(backend, Device[]).event
        @test up isa KeyUp
        @test !up.modifiers.ctrl
        @test take_from_devices!(backend, Device[]) === nothing
    end

    @testset "Return gives its KeyPress after each KeyDown, behind a held motion too" begin
        # SDL gives no text input for Return, so the backend owes the KeyPress of
        # '\n' after the KeyDown, at the first down and at each repeat, with the
        # modifiers of the key. A motion before the key is answered first.
        _reset_input!(backend)
        _push_motion!(20, 20)
        _push_return_key!(_SDL_KEYDOWN, _KMOD_LCTRL)
        _push_return_key!(_SDL_KEYDOWN, 0x0000; repeat = true)
        _push_return_key!(_SDL_KEYUP, 0x0000)
        @test take_from_devices!(backend, Device[]).event isa MouseMove
        events = [take_from_devices!(backend, Device[]).event for _ in 1:5]
        @test events[1] isa KeyDown && events[1].key === :return && events[1].modifiers.ctrl
        @test events[2] isa KeyPress && events[2].char == '\n' && events[2].modifiers.ctrl
        @test events[3] isa KeyDown && events[3].repeat
        @test events[4] isa KeyPress && events[4].char == '\n' && !events[4].modifiers.ctrl
        @test events[5] isa KeyUp && events[5].key === :return
        @test take_from_devices!(backend, Device[]) === nothing
    end

    @testset "a press and a release keep the times that SDL stamps on them" begin
        # SDL stamps an event when it is pushed. The press is read at once, the
        # release is pushed 0.1 s later and read after a slow frame of 0.5 s: the
        # stamps are 0.1 s apart, inside the click window of a gesture tracker
        # (0.3 s), although the release was read 0.6 s after the press.
        _reset_input!(backend)
        _push_button_down!(10, 10)
        down = take_from_devices!(backend, Device[])
        @test down.event isa MouseDown
        sleep(0.1)
        _push_button_up!(10, 10)
        sleep(0.5)
        # Read what waits, for a bounded number of reads: an idle motion that the
        # rate limit holds back can make a read answer nothing.
        release = nothing
        for _ in 1:20
            input = take_from_devices!(backend, Device[])
            input === nothing && (sleep(0.01); continue)
            input.event isa MouseUp && (release = input.event; break)
        end
        @test release !== nothing
        @test release !== nothing &&
              0.05 < get_event_time(release) - get_event_time(down.event) < 0.3
        _reset_input!(backend)
    end

    @testset "the rate limit of one backend leaves another" begin
        # Each backend keeps the time of its own last idle motion, so a hover in
        # the windows of one editor does not hold the motion of another.
        other = SdlBackend()
        other.display.density = 2.0
        _reset_input!(other)
        _push_motion!(12, 34)
        probe = take_from_devices!(other, Device[])
        @test probe.event isa MouseMove
        # The rate limit applies to idle motion only; skip the case when a
        # button is held.
        if probe.event.buttons == MouseButtons()
            backend.last_hover_motion = time()   # the limit of `backend` is active
            other.last_hover_motion = 0.0        # the limit of `other` is not
            _push_motion!(60, 70)
            answered = take_from_devices!(other, Device[])
            @test answered isa WindowInput
            @test (answered.event.x, answered.event.y) == (_logical(60), _logical(70))
        end
        _reset_input!(other)
        _reset_input!(backend)
    end

    @testset "a window that loses the focus says so, and one that gains it says nothing" begin
        _reset_input!(backend)
        _push_window_event!(_SDL.SDL_WINDOWEVENT_FOCUS_LOST)
        input = take_from_devices!(backend, Device[])
        @test input isa WindowInput
        @test input.event isa WindowDefocus
        _reset_input!(backend)
        _push_window_event!(_SDL.SDL_WINDOWEVENT_FOCUS_GAINED)
        @test take_from_devices!(backend, Device[]) === nothing
        _reset_input!(backend)
    end

    @testset "the pointer that leaves a window is a window event" begin
        _reset_input!(backend)
        _push_window_event!(_SDL.SDL_WINDOWEVENT_LEAVE)
        input = take_from_devices!(backend, Device[])
        @test input isa WindowInput
        @test input.event isa WindowLeave
        _reset_input!(backend)
    end

end
end # test_input_coalescing

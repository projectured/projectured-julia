# The SDL keysym → key symbol table. Each letter key has the name of its
# lower-case letter, `:a` to `:z`. Another printable key that the table does not
# name falls back to `:char`, because its character arrives separately as
# SDL_TEXTINPUT. That fallback is right for typing and wrong for a chord: a
# binding on `KeyDown(:p; ctrl, shift)` can never fire if SDL reports `:char`.
#
# This test is the guard: it fails when a binding names a key the backend cannot
# deliver. The mapping helpers are internal to the backend, so they are qualified.

using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys
using ProjecturedKernel.GestureBindingModule: get_binding_command
using ProjecturedKernel.GestureModule: matches_gesture_pattern
using ProjecturedKernel.ProjectionModule: PrinterContext, get_projection_gesture_bindings,
    print_document
using ProjecturedPlatform.GestureHelpModule: is_command_palette_gesture
using ProjecturedPlatform.ProjectionAlgebraModule: IdentityProjection
using ProjecturedPlatform.UndoModule: UndoBuffer, UndoBufferToAnyProjection,
    UndoChangeCommand

function test_sdl_keysym()
@testset "SDL keysym mapping" begin

    # The keysym of a letter key is the code of its lower-case letter.
    @testset "every letter key has the name of its letter" begin
        for (keysym, letter) in zip(97:122, 'a':'z')
            @test ProjecturedSDL.SdlModule.sdl_keysym_to_symbol(Int32(keysym)) === Symbol(letter)
        end
    end

    # The digit keys, on the top row (the code of the digit) and on the keypad, have the
    # names of their digits.
    @testset "every digit key has the name of its digit" begin
        names = (:zero, :one, :two, :three, :four, :five, :six, :seven, :eight, :nine)
        for (digit, name) in zip(0:9, names)
            @test ProjecturedSDL.SdlModule.sdl_keysym_to_symbol(Int32(48 + digit)) === name
            keypad = digit == 0 ? 1073741922 : 1073741912 + digit
            @test ProjecturedSDL.SdlModule.sdl_keysym_to_symbol(Int32(keypad)) === name
        end
        @test ProjecturedSDL.SdlModule.sdl_to_keydown(Int32(49), UInt16(0x0040), false; time = 0.0) ==
              KeyDown(:one, ModifierKeys(ctrl = true); time = 0.0)
    end

    # The same table through the constructor of the event that the poll calls.
    @testset "sdl_to_keydown names every letter key by its letter" begin
        for (keysym, letter) in zip(97:122, 'a':'z')
            event = ProjecturedSDL.SdlModule.sdl_to_keydown(Int32(keysym), UInt16(0), false;
                                                  time = 0.0)
            @test event == KeyDown(Symbol(letter), ModifierKeys(); time = 0.0)
        end
    end

    # SDL gives the text of a key as bytes of the type `Cchar`, with a zero after
    # them, so a byte of a letter that is not ASCII is negative on most machines.
    @testset "sdl_to_keypress gives a letter with 1, 2, 3 and 4 bytes" begin
        function make_text_event(text)
            bytes = ntuple(i -> i <= ncodeunits(text) ? codeunit(text, i) % Cchar : Cchar(0), 32)
            sdl = ProjecturedSDL.SdlModule
            (; text = sdl.SDL_TextInputEvent(UInt32(sdl.SDL_TEXTINPUT), 0, 1, bytes))
        end
        get_keypress(text) = ProjecturedSDL.SdlModule.sdl_to_keypress(make_text_event(text);
            modifiers = ModifierKeys(shift = true), time = 1.0)
        for text in ("a", "é", "ő", "€", "😀", "e\u0301", "éa", "€"^10 * "a")
            @test get_keypress(text) == KeyPress(first(text), text, ModifierKeys(shift = true); time = 1.0)
            @test get_keypress(text).text == text
        end
        @test get_keypress("") === nothing
    end

    # The workload of the examples presses keys by name. A name that no backend
    # reports matches no binding, so the code behind that key is not compiled.
    @testset "every key the workload of the examples presses is one SDL reports" begin
        reported = Set(ProjecturedSDL.SdlModule.sdl_keysym_to_symbol(Int32(keysym))
                       for keysym in Iterators.flatten((0:255, 1073741824:1073742106)))
        workload = joinpath(@__DIR__, "..", "..", "..", "..", "example", "projectured",
                            "ExampleWorkload.jl")
        keys = match(r"for key in \(([^)]*)\)", read(workload, String))
        pressed = keys === nothing ? Symbol[] :
                  [Symbol(m.captures[1]) for m in eachmatch(r":(\w+)", keys.captures[1])]
        @test !isempty(pressed)
        for key in pressed
            @test key in reported
        end
    end

    # The whole point of naming a key: the reified pattern must match the event the
    # backend builds for that chord.
    @testset "the command palette pattern matches the event SDL builds" begin
        # SDL modifier bits: KMOD_LCTRL = 0x0040, KMOD_LSHIFT = 0x0001.
        event = ProjecturedSDL.SdlModule.sdl_to_keydown(Int32(112), UInt16(0x0040 | 0x0001), false;
                                                time = 0.0)
        @test event.key === :p
        @test is_command_palette_gesture(event)
    end

    @testset "the undo pattern matches the event SDL builds for Ctrl+Z" begin
        # SDL modifier bit: KMOD_LCTRL = 0x0040.
        event = ProjecturedSDL.SdlModule.sdl_to_keydown(Int32(122), UInt16(0x0040), false;
                                              time = 0.0)
        @test event.key === :z
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(),
                               UndoBuffer(make_json_document_example()), PrinterContext())
        bindings = get_projection_gesture_bindings(projection, iomap)
        undo = only(binding for binding in bindings if get_binding_command(binding) == UndoChangeCommand())
        @test matches_gesture_pattern(undo.pattern, event)
    end

end
end

export test_sdl_keysym

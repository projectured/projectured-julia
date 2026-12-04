# The layout of the structs of Sdl3Api.jl against the layout that clang gives
# them, from Sdl3LayoutTable.jl. A struct that SDL fills or reads through a
# pointer is only right when Julia puts each field where C does.

function test_sdl3_layout()
    @testset "each struct of SDL 3 has the size and the field offsets of C" begin
        for (name, size, fields) in SDL3_STRUCT_LAYOUTS
            @test isdefined(Sdl3LibraryModule, name)
            isdefined(Sdl3LibraryModule, name) || continue
            type = getfield(Sdl3LibraryModule, name)
            @test sizeof(type) == size
            # A union, and a struct whose layout Julia can not give field by field,
            # is a struct of its bytes, with the size of C and no fields to compare.
            fieldcount(type) == length(fields) || continue
            @test [fieldoffset(type, index) for index in 1:fieldcount(type)] == last.(fields)
        end
    end
    @testset "a C bool is a Julia Bool, and a window flag is 64 bits" begin
        @test fieldtype(Sdl3LibraryModule.SDL_KeyboardEvent, :down) === Bool
        @test Sdl3LibraryModule.SDL_WINDOW_POPUP_MENU === UInt64(0x80000)
        @test Sdl3LibraryModule.SDL_WINDOWPOS_CENTERED == 0x2fff0000
    end
    @testset "the module exports the key codes and the integer types of SDL" begin
        exported = names(Sdl3LibraryModule)
        @test :SDLK_A in exported && :SDL_SCANCODE_A in exported && :SDL_KMOD_CTRL in exported
        @test :Uint32 in exported && :SDL_CreateWindow in exported && :TTF_OpenFont in exported
        @test :libsdl3 in exported && :libsdl3_ttf in exported && :libsdl3_image in exported
    end
end

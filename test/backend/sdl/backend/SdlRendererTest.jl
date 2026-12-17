# The fonts and the textures of SDL belong to what draws with them
# (`SdlRenderer.jl`): a backend, or an offscreen renderer.

using ProjecturedKernel.BackendModule: initialize_backend!, quit_backend!
using ProjecturedPlatform.CollectionModule: CellVector
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, layout_none
using ProjecturedPlatform.StyleModule: FontFileMeasure, StyleColor, StyleFont

function test_sdl_renderer()
    SDL = ProjecturedSDL.SdlModule
    font = StyleFont("DejaVu Sans", 14)
    measure = FontFileMeasure()
    black = StyleColor(0.0, 0.0, 0.0, 1.0)
    white = (0xff, 0xff, 0xff, 0xff)
    make_canvas(words) = GraphicsCanvas(CellVector(Any[
        GraphicsText(word, 5, 20 * row; font, measure, color = black)
        for (row, word) in enumerate(words)]), layout_none)
    draw!(off, canvas) = SDL._render_canvas_offscreen!(off, canvas, off.width, off.height, white)
    function read_pixels(off)
        surface = unsafe_load(off.surface)
        copy(unsafe_wrap(Array, Ptr{UInt8}(surface.pixels), Int(surface.pitch) * Int(surface.h)))
    end

    @testset "the end of one set of fonts leaves the fonts of another open" begin
        ended, kept = SDL.SdlFonts(), SDL.SdlFonts()
        SDL._get_font(ended, font, 1.0)
        handle = SDL._get_font(kept, font, 1.0)
        height = SDL.TTF_FontHeight(handle)
        @test height > 0
        SDL._close_fonts!(ended)
        @test isempty(ended.handles)
        @test SDL._get_font(kept, font, 1.0) == handle
        @test SDL.TTF_FontHeight(handle) == height
        # A set that ended opens its fonts again for the next text.
        @test SDL.TTF_FontHeight(SDL._get_font(ended, font, 1.0)) == height
        SDL._close_fonts!(ended)
        SDL._close_fonts!(kept)
        @test SDL._close_fonts!(kept) === nothing
    end

    @testset "a renderer keeps the texture of each text, and its end frees them" begin
        canvas = make_canvas(["one", "two", "one"])
        first_off = SDL.open_offscreen_renderer(120, 80)
        other_off = SDL.open_offscreen_renderer(120, 80)
        draw!(first_off, canvas)
        textures = copy(first_off.renderer.textures)
        @test length(textures) == 2
        @test isempty(other_off.renderer.textures)
        draw!(first_off, canvas)
        @test first_off.renderer.textures == textures
        draw!(other_off, canvas)
        @test read_pixels(other_off) == read_pixels(first_off)
        SDL.close_offscreen_renderer(first_off)
        @test isempty(first_off.renderer.textures) && isempty(first_off.renderer.fonts.handles)
        # The other renderer draws with fonts and textures of its own.
        pixels = read_pixels(other_off)
        draw!(other_off, canvas)
        @test read_pixels(other_off) == pixels
        SDL.close_offscreen_renderer(other_off)
    end

    @testset "the end of a backend leaves an offscreen renderer its fonts and textures" begin
        canvas = make_canvas(["kept", "text"])
        off = SDL.open_offscreen_renderer(120, 80)
        draw!(off, canvas)
        pixels, textures = read_pixels(off), copy(off.renderer.textures)
        backend = SdlBackend()
        initialize_backend!(backend)
        quit_backend!(backend)
        @test off.renderer.textures == textures
        draw!(off, canvas)
        @test read_pixels(off) == pixels
        SDL.close_offscreen_renderer(off)
    end

    @testset "renders on several threads draw the same pixels as one render" begin
        canvases = [make_canvas(["render $index", "row $row"]) for index in 1:4, row in 1:4]
        function render(canvas)
            off = SDL.open_offscreen_renderer(120, 80)
            try
                draw!(off, canvas)
                read_pixels(off)
            finally
                SDL.close_offscreen_renderer(off)
            end
        end
        expected = map(render, canvases)
        tasks = map(canvas -> Threads.@spawn(render(canvas)), canvases)
        @test map(fetch, tasks) == expected
    end
end

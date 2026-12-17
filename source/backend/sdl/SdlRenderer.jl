# Fragment of `SdlModule` — what SDL draws a text with: the fonts that SDL_ttf
# opened, and the renderer with the textures of its texts. A set of fonts belongs
# to one backend or to one offscreen renderer, and the textures belong to one
# renderer, because SDL draws a texture on its own renderer only. So an offscreen
# render on the thread of a code unit shares no table with the windows, and the end
# of one backend leaves the fonts and the textures of another.

# ── The fonts ────────────────────────────────────────────────────────────────

# SDL_ttf has one font library and one count of its starts in the process, and no
# lock of its own. Each start, each open and each close of a font takes this lock.
const _FONT_LIBRARY_LOCK = ReentrantLock()

"""
    SdlFonts()

The fonts that SDL_ttf opened for one backend or for one offscreen renderer, by the
path of the font file and the size in device pixels. The set holds one start of
SDL_ttf from its first font until `_close_fonts!`, which closes every font of it.
SDL_ttf counts its starts, so the end of one set leaves the fonts of another open.
"""
mutable struct SdlFonts
    const handles::Dict{Tuple{String,Int},Ptr{TTF_Font}}
    is_started::Bool
end
SdlFonts() = SdlFonts(Dict{Tuple{String,Int},Ptr{TTF_Font}}(), false)

# Start SDL_ttf for `fonts`, once.
function _start_fonts!(fonts::SdlFonts)
    fonts.is_started && return nothing
    status = @lock _FONT_LIBRARY_LOCK TTF_Init()
    @assert status == 0 "TTF init failed: $(unsafe_string(SDL_GetError()))"
    fonts.is_started = true
    nothing
end

# Close each font of `fonts` and end its start of SDL_ttf. The set is empty after
# it, and a text that needs a font starts it again.
function _close_fonts!(fonts::SdlFonts)
    fonts.is_started || return nothing
    @lock _FONT_LIBRARY_LOCK begin
        for handle in values(fonts.handles)
            # `_get_fallback_font` keeps C_NULL for a fallback font that does not
            # open, and TTF_CloseFont(NULL) reads a null pointer.
            handle == C_NULL || TTF_CloseFont(handle)
        end
        TTF_Quit()
    end
    empty!(fonts.handles)
    fonts.is_started = false
    nothing
end

# SDL_ttf's `TTF_HINTING_LIGHT_SUBPIXEL`, which the generated binding lacks.
const _TTF_HINTING_LIGHT_SUBPIXEL = Cint(4)

# The handle of the font file `path` at `size` device pixels, C_NULL when it does
# not open. The font draws as the layout measures it (`TextMeasure`): light hinting
# fits a glyph to the pixel rows only, so its ink keeps the width of the advance
# that the layout gives it.
function _open_font!(fonts::SdlFonts, path::String, size::Int)
    _start_fonts!(fonts)
    handle = @lock _FONT_LIBRARY_LOCK TTF_OpenFont(path, size)
    handle == C_NULL || TTF_SetFontHinting(handle, _TTF_HINTING_LIGHT_SUBPIXEL)
    handle
end

# The handle of `font` at the device size for `ratio`.
function _get_font(fonts::SdlFonts, font::StyleFont, ratio::Float64)
    size = font_device_size(font, ratio)
    key = (compute_font_path(font), size)
    get!(fonts.handles, key) do
        # `font_file` and not the path that `compute_font_path` gives: that path
        # is where the font was when the style package was compiled, and a bundle
        # copied to another machine has it somewhere else. The metrics reader
        # resolves the same way, so SDL and it always open one file.
        path = font_file(first(key))
        handle = _open_font!(fonts, path, size)
        @assert handle != C_NULL "Font load failed: $path@$(size)"
        handle
    end
end

# SDL2_ttf draws a character only in the font it is given, and a font it lacks
# draws as a `.notdef` box. So `compute_placed_glyphs` says which font draws each
# character, as the measure of the text measured it. The fallback fonts are
# monochrome, so every glyph draws through the same blended path.

# The handle of the font file at `path` at `size` device pixels. C_NULL when the
# file is absent or does not open, so a caller draws in the primary font.
function _get_fallback_font(fonts::SdlFonts, path::String, size::Int)
    get!(fonts.handles, (path, size)) do
        file = font_file(path)
        isfile(file) ? _open_font!(fonts, file, size) : Ptr{TTF_Font}(C_NULL)
    end
end

# The font handle that draws `placed` in a text set in `font`, at the device size
# `size`: the font itself, or the fallback font of the glyph when it opens.
function _get_placed_font(fonts::SdlFonts, placed::PlacedGlyph, font::StyleFont,
                          primary::Ptr{TTF_Font}, size::Int)
    placed.file == compute_font_path(font) && return primary
    handle = _get_fallback_font(fonts, placed.file, size)
    handle == C_NULL ? primary : handle
end

# ── The renderer and the textures of its texts ───────────────────────────────

# What makes the texture of one text differ from that of another. The measure and
# the logical size of the font say where the layout places the glyphs, and the
# device size of the font is where SDL rasterizes them.
struct _TextTextureKey
    text::String
    filename::String
    logical_size::Int
    size::Int
    measure::TextMeasure
    color::NTuple{4,UInt8}
end

struct _TextTexture
    texture::Ptr{SDL_Texture}
    dw::Int          # device px width  (the logical size follows at each draw, from the ratio)
    dh::Int          # device px height
    left::Int        # device px from the left of the texture to the pen origin of the text
    ascent::Int      # device px from the top of the texture down to its baseline
    box_ascent::Int  # logical px from the `y` of the text down to its baseline (`compute_text_extent`)
end

# The most textures that a renderer keeps. One document has a limited number of
# texts, and a session shows many documents, so at the limit the renderer drops
# every texture and starts again.
const _TEXT_TEXTURE_LIMIT = 16384

"""
    SdlRenderer(handle, fonts)

A renderer of SDL, the `fonts` that it draws its texts in, and the texture of each
text that it drew. To draw a text, the renderer rasterizes each glyph, composes the
glyphs into one surface and uploads it as a texture. A static text that scrolls
keeps its texture, so it pays for that work once.

A call of SDL takes the object in the place of the handle. `_close_renderer!` frees
the textures and the handle; the fonts stay with the backend or the offscreen
renderer that made them.
"""
struct SdlRenderer
    handle::Ptr{SDL_Renderer}
    fonts::SdlFonts
    textures::Dict{_TextTextureKey,_TextTexture}
end
SdlRenderer(handle::Ptr, fonts::SdlFonts) =
    SdlRenderer(handle, fonts, Dict{_TextTextureKey,_TextTexture}())

Base.unsafe_convert(::Type{Ptr{SDL_Renderer}}, renderer::SdlRenderer) = renderer.handle

# Free the texture of each text of `renderer`, while the renderer is alive.
function _free_text_textures!(renderer::SdlRenderer)
    for entry in values(renderer.textures)
        SDL_DestroyTexture(entry.texture)
    end
    empty!(renderer.textures)
    nothing
end

# Destroy `renderer` with the textures of its texts. The textures go first, because
# the end of a renderer frees the textures that it made.
function _close_renderer!(renderer::SdlRenderer)
    _free_text_textures!(renderer)
    SDL_DestroyRenderer(renderer)
    nothing
end

# A renderer that draws into the pixels of `surface` with `fonts`, with no window
# and no video of SDL, and blends each color over what is there.
function _open_surface_renderer(surface::Ptr{SDL_Surface}, fonts::SdlFonts)
    handle = SDL_CreateSoftwareRenderer(surface)
    @assert handle != C_NULL "SDL software renderer creation failed: $(unsafe_string(SDL_GetError()))"
    SDL_SetRenderDrawBlendMode(handle, SDL_BLENDMODE_BLEND)
    SdlRenderer(handle, fonts)
end

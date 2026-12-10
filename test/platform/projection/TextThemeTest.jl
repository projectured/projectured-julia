# The text and the syntax follow the scales of the appearance. The natural
# renderer gives its text rows the scaled `TextTheme` and its syntax rows the
# scaled `SyntaxTheme` of its appearance: at a font scale of 1.5 a number, a
# string, an empty placeholder and a reflected object draw their text, and the
# whitespace of their layout, 1.5 times as large, the caret
# and the band of a selection follow the line and the radius scales, and a change
# of a scale reaches the next print. A projection built with no theme draws the
# values of the default theme.

using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, GraphicsViewport
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.PrimitiveModule: PrimitiveNumber
using ProjecturedPlatform.StyleModule: Appearance, AppearanceColors, AppearanceScale,
    ColorRole, FixedMeasure, StyleColor, StyleText, color_black, get_scaled_theme!,
    get_theme_defaults, get_theme_value, is_color_equal, resolve_theme_color
using ProjecturedPlatform.SyntaxModule: PrimitiveNumberToSyntaxLeaf, SyntaxTheme
using ProjecturedPlatform.TextModule: TextTheme, TextToGraphics, UNSTYLED_TEXT_FONT,
    make_text_block

"""
    collect_font_sizes(canvas) -> Vector{Int}

The size of the font of each text that the canvas tree `canvas` draws, in order.
"""
function collect_font_sizes(canvas)
    sizes = Int[]
    function walk(c)
        for element in c.elements
            element = element isa Cell ? element[] : element
            if element isa GraphicsCanvas
                walk(element)
            elseif element isa GraphicsViewport
                walk(element.content)
            elseif element isa GraphicsText
                push!(sizes, element.font.size)
            end
        end
    end
    walk(canvas)
    sizes
end

"""
    draw_font_sizes(document, appearance) -> Vector{Int}

The size of the font of each text that the natural renderer draws for `document`
with `appearance`, with a fixed measure in a box of 800 by 600. A domain test
compares the sizes at a font scale with those at no scale.
"""
draw_font_sizes(document, appearance::Appearance) =
    collect_font_sizes(print_document(NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0), appearance),
                                      nothing, document,
                                      PrinterContext(EmptyReference(), Cell(800), Cell(600),
                                                     Dict{Symbol,Any}())).output)

"""
    draw_texts(document, appearance) -> Vector{Tuple{String,StyleColor,Int}}

The text, the colour and the weight of the font of each text that the natural
renderer draws for `document` with `appearance`, in order, as
[`draw_font_sizes`](@ref) draws them. A domain test asserts the role of a name
or a value from what the screen shows.
"""
function draw_texts(document, appearance::Appearance)
    texts = Tuple{String,StyleColor,Int}[]
    function walk(c)
        for element in c.elements
            element = element isa Cell ? element[] : element
            if element isa GraphicsCanvas
                walk(element)
            elseif element isa GraphicsViewport
                walk(element.content)
            elseif element isa GraphicsText
                push!(texts, (element.text, element.color, element.font.weight))
            end
        end
    end
    walk(print_document(NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0), appearance),
                        nothing, document,
                        PrinterContext(EmptyReference(), Cell(800), Cell(600), Dict{Symbol,Any}())).output)
    texts
end

function test_text_and_syntax_themes()
@testset "the text and the syntax follow the scales of the appearance" begin

measure = FixedMeasure(8, 12, 4, 0)
offer = PrinterContext(EmptyReference(), Cell(800), Cell(600), Dict{Symbol,Any}())
drawn(appearance, document) = draw_font_sizes(document, appearance)

@testset "at a font scale of 1.5 the text is 1.5 times as large" begin
    # The last is a reflected object: its fields are indented, and the indentation
    # takes the font of its separators.
    for document in (PrimitiveNumber(42), PrimitiveString("text"), DocumentNothing(),
                     (name = "x", size = 2, inner = (flag = true,)))
        plain = drawn(Appearance(), document)
        large = drawn(Appearance(scale = AppearanceScale(font_scale = 1.5)), document)
        @test !isempty(plain) && length(large) == length(plain)
        @test large == round.(Int, plain .* 1.5)
    end
end

@testset "a change of the scale reaches the next print" begin
    appearance = Appearance()
    projection = NaturalToGraphics(; measure, appearance)
    document = PrimitiveNumber(42)
    print_size() = only(unique(collect_font_sizes(print_document(projection, nothing, document, offer).output)))
    @test print_size() == 14
    appearance.scale.font_scale = 2.0
    @test print_size() == 28
end

@testset "the caret and the band of a selection follow the line and the radius scales" begin
    appearance = Appearance(scale = AppearanceScale(line_scale = 2.0, radius_scale = 1.5))
    text = TextToGraphics(; measure, theme = get_scaled_theme!(appearance, TextTheme))
    @test (text.caret_width, text.highlight_radius) == (4, 6)
    appearance.scale.line_scale = 1.0
    @test text.caret_width == 2
    plain = TextToGraphics(; measure)
    @test (plain.caret_width, plain.highlight_radius) == (2, 4)
    @test plain.caret_color == get_theme_defaults(TextTheme).caret
end

@testset "a text that names no colour draws with the plain text of the theme, and follows the mode" begin
    appearance = Appearance(colors = AppearanceColors(color_mode = :dark))
    text = TextToGraphics(; measure, theme = get_scaled_theme!(appearance, TextTheme))
    function drawn_color(block)
        colors = StyleColor[]
        walk(c) = for element in c.elements
            element = element isa Cell ? element[] : element
            element isa GraphicsCanvas && walk(element)
            element isa GraphicsText && push!(colors, element.color)
        end
        walk(print_document(text, nothing, block, offer).output)
        only(unique(colors))
    end
    plain = make_text_block("plain")
    @test drawn_color(plain) == resolve_theme_color(ColorRole(:text), appearance)
    @test drawn_color(plain) != resolve_theme_color(ColorRole(:text), Appearance())
    # A text that names black stays black.
    @test drawn_color(make_text_block("black", StyleText(UNSTYLED_TEXT_FONT, color_black))) == color_black
    appearance.colors.color_mode = :light
    @test drawn_color(plain) == resolve_theme_color(ColorRole(:text), appearance)
end

@testset "a syntax leaf with no theme has the default style, and with a theme its scaled one" begin
    @test PrimitiveNumberToSyntaxLeaf().style.font.size == 14
    theme = get_scaled_theme!(Appearance(scale = AppearanceScale(font_scale = 1.5)), SyntaxTheme)
    leaf = PrimitiveNumberToSyntaxLeaf(; theme)
    @test leaf.style.font.size == 21
    @test is_color_equal(leaf.style.color, get_theme_value(SyntaxTheme(), :number_text).color)
end

end
end

using ProjecturedPlatform.StyleModule: FixedMeasure, FontFileMeasure, StyleFont,
    compute_font_path, compute_text_extent, font_ascent, font_cap_height, font_descent, font_glyph_bounds,
    font_line_height, font_x_height, get_glyph_id, get_kerning, get_vertical_metrics, load_truetype_font, with_font_size

# The vertical metrics a baseline-aligned layout needs, read from the font's own
# tables. The numbers below are DejaVu's, so a font asset that changes silently
# fails here rather than in a formula.
function test_font_metrics()
@testset "FontMetrics" begin

    measure = FontFileMeasure()
    font = StyleFont("DejaVu Sans", 20)

    @testset "the metrics are ordered and inside the em box" begin
        @test font_ascent(measure, font) > 0
        @test font_descent(measure, font) > 0
        @test font_x_height(measure, font) > 0
        # A lowercase x is shorter than a capital, which is shorter than the
        # ascent. Math leans on that order: the axis is half the x height.
        @test font_x_height(measure, font) < font_cap_height(measure, font) < font_ascent(measure, font)
        @test font_line_height(measure, font) == font_ascent(measure, font) + font_descent(measure, font)
    end

    @testset "DejaVu Sans at size 20" begin
        # ascender 1901, descender −483, sCapHeight 1493, sxHeight 1120,
        # unitsPerEm 2048.
        @test font_ascent(measure, font) == 19
        @test font_descent(measure, font) == 5
        @test font_cap_height(measure, font) == 15
        @test font_x_height(measure, font) == 11
        @test font_line_height(measure, font) == 24
    end

    @testset "the ascent and the descent are the box of a text in the font" begin
        # Ubuntu at 14: the ascender 932 is 13.05 pixels and the descender 189 is
        # 2.65. A backend draws the baseline at the ascent rounded up, 14.
        ubuntu = with_font_size(StyleFont("Ubuntu", 20), 14)
        @test font_ascent(measure, ubuntu) == compute_text_extent(measure, "x", ubuntu)[2] == 14
        @test font_descent(measure, ubuntu) == compute_text_extent(measure, "x", ubuntu)[3] == 3
    end

    @testset "the metrics scale with the size" begin
        small = StyleFont("DejaVu Sans", 14)
        large = StyleFont("DejaVu Sans", 24)
        @test font_ascent(measure, small) < font_ascent(measure, font) < font_ascent(measure, large)
        @test font_x_height(measure, small) < font_x_height(measure, large)
    end

    @testset "an oblique face keeps the metrics of its upright one" begin
        # A variable is set oblique beside upright numbers; they must share a
        # baseline, so the two faces must report the same ascent.
        @test font_ascent(measure, StyleFont("DejaVu Sans", 20; italic = true)) == font_ascent(measure, font)
        @test font_descent(measure, StyleFont("DejaVu Sans", 20; italic = true)) == font_descent(measure, font)
    end

    @testset "a fixed measure gives the metrics that its numbers say" begin
        fixed = FixedMeasure(8, 12, 4, 0)
        @test (font_ascent(fixed, font), font_descent(fixed, font), font_line_height(fixed, font)) == (12, 4, 16)
        @test (font_x_height(fixed, font), font_cap_height(fixed, font)) == (6, 12)
        @test font_glyph_bounds(fixed, font, '(') == (-4, 12)
    end

    @testset "the parser reads every vertical metric of the tables" begin
        # Ubuntu: hhea 932 / -189 / 28, OS/2 typo 776 / -185 / 56, win 932 / 189,
        # unitsPerEm 1000, USE_TYPO_METRICS clear.
        ubuntu = load_truetype_font(measure.store, compute_font_path(StyleFont("Ubuntu", 20)))
        @test (ubuntu.ascent, ubuntu.descent, ubuntu.line_gap) == (932, -189, 28)
        @test (ubuntu.typo_ascent, ubuntu.typo_descent, ubuntu.typo_line_gap) == (776, -185, 56)
        @test (ubuntu.win_ascent, ubuntu.win_descent) == (932, 189)
        @test !ubuntu.use_typo_metrics
        # FreeType takes the hhea metrics of a font that does not ask for the
        # typographic ones.
        @test get_vertical_metrics(ubuntu) == (932, -189, 28)
        # Lucide sets USE_TYPO_METRICS, and FreeType takes its typographic
        # metrics: 1000 / 0 / 90, where hhea says 1000 / 0 / 0.
        lucide = load_truetype_font(measure.store, compute_font_path(StyleFont("Lucide", 20)))
        @test lucide.use_typo_metrics
        @test get_vertical_metrics(lucide) == (1000, 0, 90)
    end

    @testset "the parser reads the kerning pairs of the kern table" begin
        ubuntu = load_truetype_font(measure.store, compute_font_path(StyleFont("Ubuntu", 20)))
        pair(font, left, right) =
            get_kerning(font, get_glyph_id(font, left), get_glyph_id(font, right))
        # The pairs as the kern table of Ubuntu holds them, in font units.
        @test pair(ubuntu, 'A', 'V') == -62
        @test pair(ubuntu, 'T', 'o') == -55
        @test pair(ubuntu, 'L', 'T') == -115
        @test pair(ubuntu, 'W', 'W') == 12
        @test pair(ubuntu, 'f', 'i') == 0
        @test length(ubuntu.kern_pairs) == 5264
        # A monospaced font has no kern table, so no pair moves.
        mono = load_truetype_font(measure.store, compute_font_path(StyleFont("Ubuntu Mono", 20)))
        @test isempty(mono.kern_pairs)
        @test pair(mono, 'A', 'V') == 0
    end

end
end

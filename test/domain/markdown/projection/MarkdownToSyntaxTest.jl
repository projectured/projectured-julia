# The rendered form of Markdown: the reference maps of its texts, and the gestures on
# them.

using ProjecturedMarkdown.MarkdownModule: MarkdownText, MarkdownToSyntax, parse_markdown
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.ProjectionAlgebraModule: RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure

"""
    test_markdown_to_syntax()

The reference maps of the rendered form agree for a heading and a paragraph, also for a
whole run of text, and a whole run of text shows its mark when an Alt+double click
selects it.
"""
function test_markdown_to_syntax()
@testset "MarkdownToSyntax" begin
    test_reference_round_trip("a heading and a paragraph", parse_markdown("# Title\n\nabc **bold** *it*\n"),
                              RecursiveProjection(MarkdownToSyntax(; style = :rendered)))
    test_part_click(Example("markdown_text", () -> MarkdownText("some text"),
                            () -> NaturalToGraphics(measure = FontFileMeasure())))
end
end

using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsToGraphics
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection,
    TypeDispatchingProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: SyntaxDocument, SyntaxToText
using ProjecturedPlatform.TextModule: TextBlock, TextBlockToScrollLayout, TextFolding,
    TextGutter, TextGutterToGraphics, TextLineNumbering, TextToGraphics
using ProjecturedPlatform.WidgetModule: WidgetToGraphics

# Syntax printed with text folds, then numbered, folded and drawn with its gutter.
# The syntax is a stage of its own, with its own recursion, so a child prints to
# text; the outer recursion prints the scroll pane and the marks of the gutter.
function make_syntax_folding_projection_example(; measure = FontFileMeasure())
    code = ChainingProjection(RecursiveProjection(SyntaxToText(text_folds = true)),
                              TextLineNumbering(), TextFolding(), TextBlockToScrollLayout(; measure))
    RecursiveProjection(TypeDispatchingProjection(vcat(
        Pair{Type, Any}[
            SyntaxDocument => code,
            TextBlock => TextToGraphics(; measure),
            TextGutter => TextGutterToGraphics(),
            GraphicsCanvas => GraphicsToGraphics()],
        WidgetToGraphics(; measure).dispatch)))
end

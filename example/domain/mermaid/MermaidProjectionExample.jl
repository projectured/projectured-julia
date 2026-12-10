using ProjecturedMermaid.MermaidModule: MermaidToSyntax
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

# The text form of a diagram: the Mermaid table through the shared Syntax → Text
# → Graphics tail every domain ends with.
function make_mermaid_projection_example(; measure = FontFileMeasure())
    ChainingProjection(
        RecursiveProjection(MermaidToSyntax()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure = measure),
    )
end

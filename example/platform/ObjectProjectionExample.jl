using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: ObjectToSyntax, SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

function make_object_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        RecursiveProjection(ObjectToSyntax()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: PrimitiveStringToSyntaxLeaf, SyntaxLeafToText
using ProjecturedPlatform.TextModule: TextToGraphics

function make_primitive_string_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        PrimitiveStringToSyntaxLeaf(),
        SyntaxLeafToText(),
        TextToGraphics(measure=measure),
    )
end

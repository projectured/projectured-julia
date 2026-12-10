using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, NestingProjection,
    RecursiveProjection, ReversingProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: CollectionToSyntax, PrimitiveStringToSyntaxLeaf,
    SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

function make_reversing_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        ReversingProjection(),
        NestingProjection(CollectionToSyntax(), PrimitiveStringToSyntaxLeaf()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, NestingProjection,
    RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: CollectionToSyntax, PrimitiveStringToSyntaxLeaf,
    SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

function make_collection_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        NestingProjection(CollectionToSyntax(), PrimitiveStringToSyntaxLeaf()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

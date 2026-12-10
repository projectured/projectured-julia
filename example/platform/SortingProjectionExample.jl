using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, NestingProjection,
    RecursiveProjection, SortingProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: CollectionToSyntax, PrimitiveStringToSyntaxLeaf,
    SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

function make_sorting_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        SortingProjection(by = x -> x.value),
        NestingProjection(CollectionToSyntax(), PrimitiveStringToSyntaxLeaf()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

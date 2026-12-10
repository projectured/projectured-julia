using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, FilteringProjection,
    NestingProjection, RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: CollectionToSyntax, PrimitiveStringToSyntaxLeaf,
    SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

function make_filtering_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        FilteringProjection(predicate = x -> startswith(x.value, r"[aeiou]")),
        NestingProjection(CollectionToSyntax(), PrimitiveStringToSyntaxLeaf()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

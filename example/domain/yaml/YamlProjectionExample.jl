using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics
using ProjecturedYAML.YamlModule: YamlToSyntax

function make_yaml_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        RecursiveProjection(YamlToSyntax()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

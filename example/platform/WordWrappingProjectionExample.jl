using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.TextModule: TextToGraphics, WordWrapping

function make_word_wrapping_projection_example(; max_width=600, measure=FontFileMeasure())
    ChainingProjection(
        WordWrapping(max_width=max_width, measure=measure),
        TextToGraphics(measure=measure),
    )
end

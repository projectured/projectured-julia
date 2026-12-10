using ProjecturedPlatform.ProjectionAlgebraModule: RecursiveProjection
using ProjecturedPlatform.TextModule: TextToString

function make_text_to_string_projection_example()
    RecursiveProjection(TextToString())
end

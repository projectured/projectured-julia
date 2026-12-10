using ProjecturedPlatform.StyleModule: StyleColor, StyleFont, color_default
using ProjecturedPlatform.TextModule: TextBlock, TextLine, TextString

function make_text_to_string_document_example()
    TextBlock(
        TextLine(
            TextString("Hello", StyleFont("Ubuntu Mono", 14; weight = 700), StyleColor(0.0, 0.33, 0.8, 1.0)),
            TextString(", ", StyleFont("Ubuntu Mono", 14), color_default),
            TextString("world", StyleFont("Ubuntu Mono", 14), StyleColor(0.8, 0.33, 0.0, 1.0)),
            TextString("!", StyleFont("Ubuntu Mono", 14), color_default),
        ),
        TextLine(TextString("Line two.", StyleFont("Ubuntu Mono", 14), color_default)),
    )
end

using ProjecturedPlatform.StyleModule: StyleFont, color_default
using ProjecturedPlatform.TextModule: HighlightedText, TextBlock, TextLine, TextString

# A text whose matches of "dolor" are highlighted. The pattern is a field of the
# document, so a form of it edits the highlight.
function make_text_highlighting_document_example()
    block = TextBlock(
        TextLine(TextString("Lorem ipsum dolor sit amet,", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("consectetur adipiscing elit, sed do", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("tempor incididunt ut labore et dolore", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("magna aliqua. Ut enim ad minim veniam,", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("quis nostrud exercitation ullamco", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("laboris nisi ut aliquip ex ea commodo.", StyleFont("Ubuntu Mono", 20), color_default)),
    )
    HighlightedText(text = block, pattern = "dolor")
end

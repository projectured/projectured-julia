using ProjecturedPlatform.StyleModule: StyleFont, color_default
using ProjecturedPlatform.TextModule: FilteredText, HighlightedText, TextBlock, TextLine,
    TextString

# A text that keeps only its lines with "dolor". The pattern is a field of the
# document, so a form of it edits the filter.
function make_text_filtering_document_example()
    FilteredText(text = _make_lorem_lines_block(), pattern = "dolor")
end

# Six lines of lorem ipsum, two of them with "dolor".
function _make_lorem_lines_block()
    TextBlock(
        TextLine(TextString("Lorem ipsum dolor sit amet,", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("consectetur adipiscing elit, sed do", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("tempor incididunt ut labore et dolore", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("magna aliqua. Ut enim ad minim veniam,", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("quis nostrud exercitation ullamco", StyleFont("Ubuntu Mono", 20), color_default)),
        TextLine(TextString("laboris nisi ut aliquip ex ea commodo.", StyleFont("Ubuntu Mono", 20), color_default)),
    )
end

# A filter around a highlight: only the lines with a word that starts with "do"
# stay, a regular expression, and in them each "dolor" is highlighted, whatever its
# case. The filter keeps the highlighted lines, and a caret and an edit map back
# through both to the text.
function make_highlighted_filtered_text_document_example()
    highlighted = HighlightedText(text = _make_lorem_lines_block(), pattern = "DOLOR",
                                  case_insensitive = true)
    FilteredText(text = highlighted, pattern = raw"\bdo", regex = true)
end

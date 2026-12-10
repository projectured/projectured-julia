using ProjecturedPlatform.StyleModule: StyleFont, color_default
using ProjecturedPlatform.TextModule: TextBlock, TextLine, TextString

function make_word_wrapping_document_example()
    TextBlock(
        TextLine(TextString("Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat. Duis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur.", StyleFont("Ubuntu Mono", 20), color_default)),
    )
end

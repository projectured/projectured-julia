# Fragment of `MermaidModule` — the theme of a Mermaid diagram: the text of its
# keywords, names, texts, arrows, punctuation and numbers, and the text of a box,
# a note and a link in a drawing.

"""
    MermaidTheme

The colors and the fonts of a Mermaid diagram: the keywords, the names, the texts,
the arrows and the punctuation of its text, and the labels of its drawing.

The theme of the Mermaid projections. `@theme` declares it, so `ScaledMermaidTheme`
holds each value times its scale, and `MermaidTheme()` is the default theme.

The builder gives each Mermaid projection its styles with `get_mermaid_style`, from a
theme scaled or not; a projection built with no styles holds the plain values of
the default theme.
"""
@theme struct MermaidTheme
    "The keywords: `sequenceDiagram`, `participant`, `as`, `Note`, `over`, the kinds of a frame and its sections, `end`, `flowchart` and its direction, `subgraph`, `stateDiagram-v2`, `state`, `note`, `pie`, `showData` and `title`."
    keyword_text::ThemeText     = TextRole(:keyword; font_role = :document_code, weight = 700)
    "The name of a participant, a node and a state."
    name_text::ThemeText        = TextRole(:variable; font_role = :document_code)
    "The text of a participant, a message, a note, a frame, a node, a link, a subgraph, a state, a transition and a slice."
    string_text::ThemeText      = TextRole(:string_literal; font_role = :document_code)
    "The arrow of a message, a link and a transition."
    arrow_text::ThemeText       = TextRole(:operator; font_role = :document_code)
    "The brackets, the quotes, the colons and the commas."
    punctuation_text::ThemeText = TextRole(:punctuation; font_role = :document_code)
    "The value of a slice."
    number_text::ThemeText      = TextRole(:number_literal; font_role = :document_code)
    "The text in a box, a note and on a link of a drawing."
    label_text::ThemeText       = TextRole(:text; font_role = :document_text)
    "The line and the head of each arrow of the drawing of a sequence diagram."
    arrow_color::ThemeColor     = ColorRole(:text_muted)
end

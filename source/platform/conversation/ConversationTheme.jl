# Fragment of `ConversationModule` — the theme of a conversation: the label and
# the glyph beside a turn's role, the tag and the sections of a part, the
# prompts of a form, and the colors the composer draws a typed part with.

"""
    ConversationTheme

The fonts and the colors of a conversation: the label and the glyph beside a
turn, the plain text of a message, the tag of a part, the sections of an
evaluation, the `>`/`=` prompts of a form, and the typed text of the composer.

The theme of the conversation projections. `@theme` declares it, so
`ScaledConversationTheme` holds each value times its scale, and
`ConversationTheme()` is the default theme.

The fields are in groups: the font of the code, the label and the glyph of each
role, the plain text of a message, the tag and the sections of a part, the
prompts of a form, the colors
the composer draws a typed part with, and the gaps of a REPL and of a prompt.
Each field has a docstring that says what it draws, which the
appearance tab shows under its name.

A conversation projection holds its styles and no theme. Its builder
(`ConversationToWidget`, `make_conversation_composer_projection`,
`make_evaluator_form_projection`, `make_evaluator_toplevel_projection`) gives
them with `get_conversation_style`, from a theme scaled or not, and takes the gaps
between the parts from the widget theme; a projection built
with no styles holds the plain values of the default theme.
"""
@theme struct ConversationTheme
    "The font that the code and the prompts of this theme follow: its family, its weight and its size."
    code_font::ThemeFont = FontRole(:code)
    "The label beside a turn whose role is the user."
    user_role_text::ThemeText = TextRole(:accent_text; font_role = :strong_text)
    "The label beside a turn whose role is the assistant."
    assistant_role_text::ThemeText = TextRole(PaletteColor(:teal, 11; minimum_contrast = 4.5); font_role = :strong_text)
    "The label beside a turn whose role is neither the user nor the assistant."
    other_role_text::ThemeText = TextRole(:text_muted; font_role = :strong_text)
    "The glyph beside a turn whose role is the user."
    user_role_icon::ThemeText = TextRole(:accent_text; font = StyleFont("Lucide", 14))
    "The glyph beside a turn whose role is the assistant."
    assistant_role_icon::ThemeText = TextRole(PaletteColor(:teal, 11; minimum_contrast = 4.5); font = StyleFont("Lucide", 14))
    "The glyph beside a turn whose role is neither the user nor the assistant."
    other_role_icon::ThemeText = TextRole(:text_muted; font = StyleFont("Lucide", 14))
    "The plain text of a message, in the composer and in the transcript: a typed message, an answer while it streams, a thought and an error."
    message_text::ThemeText = TextRole(:text; font_role = :document_text)
    "The tag that names a part's kind: a code's language, \"thinking\", or the name of a tool."
    kind_text::ThemeText = TextRole(:text_muted; font_role = :label)
    "The title of a section of an evaluation: its code or its result."
    section_text::ThemeText = TextRole(:text_muted; font_role = :quiet)
    "The title of a section of an evaluation whose result is an error."
    error_text::ThemeText = TextRole(:error_text; font_role = :quiet, weight = 700)
    "The `>`/`=` prompt before the code or the result of a form."
    prompt_text::ThemeText = TextRole(:text_muted; font_role = :code)
    "The `=` prompt before the result of a form whose evaluation failed."
    error_prompt_text::ThemeText = TextRole(:error_text; font_role = :code)
    "The typed text of an editable part of the composer."
    plain_color::ThemeColor = ColorRole(:text)
    "The frame around the part of a draft that holds the keyboard, so a person sees where a key goes."
    focus_ring::ThemeColor = ColorRole(:focus_ring)
    "The placeholder of an empty part, and the static words of a kind chooser."
    placeholder_color::ThemeColor = ColorRole(:text_faint)
    "The value of a kind chooser that names a known kind."
    valid_color::ThemeColor = ColorRole(:success_text)
    "The value of a kind chooser that names no kind."
    invalid_color::ThemeColor = ColorRole(:error_text)
    "The hint that completes the value of a kind chooser."
    completion_hint_color::ThemeColor = ColorRole(:text_faint)
    "The height of a picture in a part, at most; its width follows the shape of the picture."
    picture_height::Int = 160
    "The indent of a section of an evaluation under the panel that holds it."
    section_indent::Spacing = Spacing(Inset(0, 0, 12, 0))
    "The gap between the forms of a standalone REPL."
    element_gap::Spacing = Spacing(8)
    "The gap between the code and the result of a form, and between the rows of a REPL."
    row_gap::Spacing = Spacing(4)
    "The gap between a prompt and what follows it."
    prompt_gap::Spacing = Spacing(8)
    "The least height of the composer under the transcript of the assistant."
    composer_min_height::ControlSize = ControlSize(200)
end

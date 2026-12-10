using ProjecturedPlatform.AppearanceModule: AppearanceDocument
using ProjecturedPlatform.PrimitiveModule: PrimitiveString
using ProjecturedPlatform.StyleModule: Appearance, AppearanceScale, set_theme!
using ProjecturedPlatform.WidgetModule: WidgetTheme

# An `Appearance` with the widget theme, at a font scale of 1.25: the natural
# renderer draws it as the appearance tab.
function make_appearance_document_example()
    appearance = Appearance(scale = AppearanceScale(font_scale = 1.25))
    set_theme!(appearance, WidgetTheme())
    appearance
end

# The appearance of the example above around a string.
make_appearance_document_document_example() =
    AppearanceDocument(make_appearance_document_example(), PrimitiveString("content"))

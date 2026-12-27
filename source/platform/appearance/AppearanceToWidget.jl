# Fragment of `AppearanceModule` — the appearance tab: an `Appearance` shown as
# widgets that step its zoom and its scales.

"""
    AppearanceToWidget(; scroll_pane)

Show an `Appearance` as widgets, in a pane that scrolls:

- the buttons "Save" and "Load", which save the appearance in the file of
  `get_appearance_file` and read it back;
- the card "Scale", for the `scale` of the appearance, and the card "Colors",
  for its `colors`, each with its title and its summary. These two cards do not
  fold. The tab builds their bodies with the functions that the views of the
  parts build their pages with ([`AppearanceScaleToWidget`](@ref),
  [`AppearanceColorsToWidget`](@ref)): a row for the zoom and one for each of
  the six scales, each with its name, a − button, its value in percent, a +
  button and a reset button; and a row for each of the five colour settings, the
  mode, the contrast, the palette, the accent and the neutral, each with its
  name, buttons ‹ and › that step through its values, and its value. Under the
  rows of each, a button "Reset all" writes the default of each of them;
- the themes in three groups, one for each heading ([`ThemeGroup`](@ref)), each
  its title over a card for each of its themes, as the page of a heading shows
  them ([`ThemeGroupToWidget`](@ref)): "Editor", the
  colour theme of the present mode and contrast, with a row for each role, the
  font theme, with a row for each role of the type scale, then the widget, the
  text, the syntax, the reference, the graphics and the tooltip themes, which
  every view draws with; "Tools", the other themes of
  `ProjecturedPlatform`; and "Documents", the themes of the other packages, in
  the order of their names. Every card is as wide as the pane;
- a card for each theme, which folds to its title and the summary of its theme
  type, the first paragraph of its docstring, and which the tab shows open when
  the `open_names` of its heading name it. An open card holds the controls of the
  theme, as the page of the theme shows them ([`ThemeToWidget`](@ref)): the
  presets of the theme, as a choice that writes every field of the preset into
  the theme, and a row for each field, its name and its control; under that row,
  across the card, the docstring of the field, in the small font and the muted
  color of the widget theme. A size has a spin box for each of its parts, a font has buttons that step through
  the font files and a spin box for its size, a colour has its swatch and its
  value as a text, `#rrggbbaa`, that a person edits, and a text style has the
  controls of its colour over those of its font. A step of the font theme has
  buttons that choose the kind of its family, `sans` or `mono`, buttons that step
  through the weights of that family, a checkbox for italic and a spin box for
  its size; the two families of the font theme have buttons that step through the
  font families. A font role that names a role of the font theme has buttons that
  step through the roles, then the weight and the checkbox for italic, and no
  size, because a role never changes its size. A role of the colour theme has
  its swatch, buttons that step through the roles, and a button "Step", which
  writes the step of a ramp that the role names, so the field leaves the role and
  still follows the mode; a step of a ramp has buttons that step through the hues
  and through the steps; both have a button "Fix", which writes the colour that
  they give as a fixed colour. A colour that
  differs from the default of its theme has a button "Reset".

A press of a button answers the operation of the button, and a step of a spin box,
a choice of a preset or an edit of a colour answers a write of the theme, so the
`appearance` wrapper of the editor prints the view again, with this tab.

- A write of a theme is an edit: the wrapper makes it a
  `ReplaceThemeValueOperation`, so a history around the tab, such as the history
  of a window, records it, and Ctrl+Z takes it back and prints the view again.
- A step of the zoom or of a scale takes nothing back, as from its keys.
- A press on the chevron of a card answers a write of `open_names`, and a
  scroll of the tab a write of `scroll_position`. Both are view state: the
  history does not record them, and no view prints again; the card and the pane
  follow their cells.

The gaps of the tab are those of the widget theme of the appearance, so they
follow its spacing scale. `scroll_pane` is the printer
of a `WidgetScrollPane` with the widget theme of the editor, which draws the pane
and, through the recursion, the widgets in it.

The appearance holds the caret of a colour text, and the part under the pointer,
as a path that this projection introduces: a path in its widget tree, from the
pane. The tree has the same form at each print, so the path names the same text
after the print that a write starts.
"""
struct AppearanceToWidget <: Projection
    scroll_pane::Any        # the printer of the pane, with the widget theme of the editor
end

AppearanceToWidget(; scroll_pane) = AppearanceToWidget(scroll_pane)

# `commands` holds the operation of each button of the print, by the `Action` of
# the button: a press answers `InvokeActionOperation` with that `Action`. `writes`
# holds, for each spin box and each choice, the function from the value that it
# writes to the operation that the tab answers. `edits` holds, for each colour
# text, the function from an edit of the text (its start, its stop and the new
# characters) to the write of the colour and the place of the caret after it, or
# to `nothing` when the edit names no colour. `folds` holds, for each card of a
# theme, the name of the theme type.
@iomap struct AppearanceToWidgetIoMap
    projection::Any
    input::Any
    output::Any
    child_iomap::Any
    commands::Any
    writes::Any
    edits::Any
    folds::Any
end

get_child_iomaps(iomap::AppearanceToWidgetIoMap) = Any[iomap.child_iomap]

# The rows of the tab, in order: the field of the appearance and its name.
const _APPEARANCE_ROWS = ((:zoom, "Zoom"), (:font_scale, "Text"), (:icon_scale, "Icons"),
                          (:spacing_scale, "Spacing"), (:control_scale, "Controls"),
                          (:radius_scale, "Corners"), (:line_scale, "Lines"))

# The operation that steps the field `field` of the scale `scale` by `delta`.
_make_step_operation(scale::AppearanceScale, field::Symbol, delta::Integer) =
    field === :zoom ? AdjustZoomOperation(scale, delta) : AdjustScaleOperation(scale, field, delta)

# The note of a button that changes a setting, made when the pointer rests: `title`
# names the change, `text` says it, and `facts()` gives the pairs of the current
# value and of what the button writes.
_make_setting_note(title, text, facts) = () -> TooltipNote(; title, text, facts = facts())

# A factor as a person reads it, in percent.
_get_percent_text(factor::Real) = string(round(Int, factor * 100), "%")

# A write of the field `field` of `theme`. It is an edit: the `appearance` wrapper
# makes it a `ReplaceThemeValueOperation`, and a history around the tab records it.
_write_theme_field(theme, field::Symbol, value) =
    ReplaceReferencedValueOperation(theme, String(field), value)

# The families that a font of a theme can take, in the order of their names: the
# bundled families, without the icon font and the emoji font.
_get_theme_font_families() =
    filter(family -> !(family in ("Lucide", "Noto Emoji")), get_font_families())

# The font `delta` families away from `font` in the list of the families, at the
# size, the weight and the slant of `font`.
function _step_font_family(font::StyleFont, delta::Integer)
    families = _get_theme_font_families()
    i = something(findfirst(==(font.family), families), 1)
    StyleFont(families[mod1(i + delta, length(families))], font.size;
              weight = font.weight, italic = font.italic)
end

# The names of the weights on the scale of CSS.
const _FONT_WEIGHT_NAMES = ImmutableTable(100 => "Thin", 200 => "Extra Light", 300 => "Light",
                                          400 => "Regular", 500 => "Medium", 600 => "Semi Bold",
                                          700 => "Bold", 800 => "Extra Bold", 900 => "Black")

_get_font_weight_name(weight::Integer) = get(_FONT_WEIGHT_NAMES, Int(weight), string(weight))

# The font `delta` weights of its family away from `font`: one heavier for 1, one
# lighter for -1, and no further than the heaviest or the lightest. A weight that
# the family does not have steps from the nearest one that it has.
function _step_font_weight(font::StyleFont, delta::Integer)
    weights = get_font_weights(font.family)
    isempty(weights) && return font
    i = something(findfirst(==(Int(font.weight)), weights), argmin(abs.(weights .- font.weight)))
    StyleFont(font.family, font.size; weight = weights[clamp(i + delta, 1, length(weights))],
              italic = font.italic)
end

# `font` upright, or italic when `italic` is true.
_with_font_italic(font::StyleFont, italic::Bool) =
    StyleFont(font.family, font.size; weight = font.weight, italic)

# A size of a theme with `part` replaced by `value`: a part of an inset, of a
# point, or the size itself.
_replace_length_part(inset::Inset, part::Symbol, value) =
    Inset(part === :top ? value : inset.top[], part === :bottom ? value : inset.bottom[],
          part === :left ? value : inset.left[], part === :right ? value : inset.right[])
_replace_length_part(point::Point2D, part::Symbol, value) =
    Point2D(part === :x ? value : point.x[], part === :y ? value : point.y[])
_replace_length_part(::Real, ::Symbol, value) = value

# The parts of a size that a spin box each edits, with their names.
_get_length_parts(::Inset) = ((:top, "top"), (:bottom, "bottom"), (:left, "left"), (:right, "right"))
_get_length_parts(::Point2D) = ((:x, "width"), (:y, "height"))
_get_length_parts(::Real) = ((:value, ""),)
_get_length_part(inset::Inset, part::Symbol) = getproperty(inset, part)[]
_get_length_part(point::Point2D, part::Symbol) = getproperty(point, part)[]
_get_length_part(value::Real, ::Symbol) = value

# The controls of a view of the appearance. The functions below make a control and
# put it into its table: `commands`, `writes`, `edits` and `folds`, which the
# reader of the view reads (see `AppearanceToWidgetIoMap`). `theme` is the widget
# theme of `appearance`, and `defaults` holds the default theme of each theme
# that a control asked for.
struct _ViewControls
    appearance::Appearance
    theme::Any
    commands::IdDict{Any,Any}
    writes::IdDict{Any,Any}
    edits::IdDict{Any,Any}
    folds::IdDict{Any,Any}
    defaults::IdDict{Any,Any}
end

_make_view_controls(appearance::Appearance) =
    _ViewControls(appearance, _get_widget_theme(appearance), IdDict{Any,Any}(), IdDict{Any,Any}(),
                  IdDict{Any,Any}(), IdDict{Any,Any}(), IdDict{Any,Any}())

# A button whose press answers `operation`. Its callback evaluates the same
# operation, for a view that shows the tab with no reader of this projection.
function _make_button!(controls::_ViewControls, label, operation; tooltip = nothing)
    action = Action(label; callback = editor -> evaluate_operation(editor, operation))
    controls.commands[action] = operation
    WidgetButton(label; action, tooltip)
end

# A spin box of `value`; a step answers `write(value)`.
function _make_spin_box!(controls::_ViewControls, value, write; min = 0, max = 400)
    box = WidgetSpinBox(Int(round(value)); min, max)
    controls.writes[box] = write
    box
end

# A checkbox of `value` that says `label`; a click answers `write(!value)`.
function _make_checkbox!(controls::_ViewControls, value, write; label = nothing)
    box = WidgetCheckbox(value; label)
    controls.writes[box] = write
    box
end

# A choice of `labels`, with the one at `selected` chosen or, at 0, none; the
# choice of an index answers `write(index)`.
function _make_choice!(controls::_ViewControls, labels, write; selected = 0)
    group = WidgetRadioGroup(labels; selected)
    controls.writes[group] = write
    group
end

# The text of the colour that `read()` answers; `write(color)` is the
# operation that sets a new colour.
function _make_color_text!(controls::_ViewControls, read, write)
    text = WidgetText(format_style_color(read()); validator = _is_color_input)
    controls.edits[text] = (start, stop, replacement) ->
        _compute_color_edit(read, write, start, stop, replacement)
    text
end

# The tab builds the bodies of its parts with the functions that the views of the
# parts build their pages with, so every control is a widget of the tab, and Tab
# moves through them all: the scale and the colour settings each in a card with
# its title and its summary, and each heading under its title.
function print_document(p::AppearanceToWidget, recursion, appearance::Appearance,
                        ctx::PrinterContext)
    controls = _make_view_controls(appearance)
    theme = controls.theme
    groups = Any[_make_wired_row(Any[_make_button!(controls, "Save", SaveAppearanceOperation(appearance)),
                                     _make_button!(controls, "Load", LoadAppearanceOperation(appearance))];
                                 gap = theme.button_gap),
                 _make_wired_card(; title = get_document_title(appearance.scale), description = _SCALE_SUMMARY,
                                  content = _make_scale_body(controls, appearance.scale; summary = false)),
                 _make_wired_card(; title = get_document_title(appearance.colors), description = _COLOR_SETTINGS_SUMMARY,
                                  content = _make_colors_body(controls, appearance.colors; summary = false))]
    heading = StyleText(theme.section_font, theme.muted_foreground)
    for group in _get_theme_groups(appearance)
        isempty(_collect_group_themes(group)) && continue
        push!(groups, _make_wired_column(Any[WidgetLabel(group.title; text_style = heading),
                                             _make_group_body(controls, group)];
                                         gap = theme.title_gap, child_width = Fill))
    end
    # Two groups are further apart than two cards of one group, so a heading
    # stands with the cards under it.
    content = _make_wired_column(groups; gap = 2 * theme.section_gap, child_width = Fill)
    # The pane scrolls the cell of the appearance: the next print, which a write of
    # the appearance starts, makes a new pane at the same place.
    pane = WidgetScrollPane(content; scroll_position = getfield(appearance, :scroll_position),
                            grows = (width = false, height = true))
    set_child_path_computations!(content, pane, FieldReferenceStep("content"))
    _follow_tab_paths!(p, appearance, pane)
    child = print_document(p.scroll_pane, recursion, pane, ctx)
    AppearanceToWidgetIoMap(p, appearance, Cell(@computation child.output), child, controls.commands,
                            controls.writes, controls.edits, controls.folds)
end

# The summaries of the two cards of the settings of the appearance, which no theme
# type gives.
const _SCALE_SUMMARY = "The zoom of every view, and the size of the text, the icons, the gaps, " *
                       "the controls, the corners and the lines."
const _COLOR_SETTINGS_SUMMARY = "The mode, the contrast and the palette of the colours, " *
                                "and the hues of the accent and the neutral."

# The body of a part of the appearance: its summary, on a page, its rows, and under
# them a button "Reset all" that answers `reset`. In the tab, the card of the part
# shows the summary.
function _make_settings_body(controls, summary::Union{Nothing, String}, rows, reset)
    caption = StyleText(controls.theme.quiet_font, controls.theme.muted_foreground)
    parts = Any[rows, _make_button!(controls, "Reset all", reset)]
    summary === nothing || pushfirst!(parts, WidgetLabel(summary; text_style = caption))
    _make_wired_column(parts; gap = controls.theme.section_gap)
end

# The name of a row of a card: a scale, a colour setting, a field of a theme. It
# takes the label font of the widget theme, as the name of a field of a form.
_make_name_label(controls, name) =
    WidgetLabel(name; text_style = StyleText(controls.theme.label_font, controls.theme.foreground))

# A horizontal row, a vertical column and a grid of `parts`, and a card with its
# `content`, each of which wires its children where it makes them.
function _make_wired_row(parts::Vector; options...)
    row = HorizontalLayout(parts; options...)
    set_children_path_computations!(parts, row, FieldReferenceStep("children"))
    row
end

function _make_wired_column(parts::Vector; options...)
    column = VerticalLayout(parts; options...)
    set_children_path_computations!(parts, column, FieldReferenceStep("children"))
    column
end

function _make_wired_grid(cells::Vector, columns::Integer; options...)
    grid = GridLayout(cells, columns; options...)
    set_children_path_computations!(cells, grid, FieldReferenceStep("children"))
    grid
end

function _make_wired_card(; content, options...)
    card = WidgetCard(; content, options...)
    set_child_path_computations!(content, card, FieldReferenceStep("content"))
    card
end

# The body of the scale `scale`: a row for the zoom and one for each scale, each
# with its name, a − button, its value in percent, a + button and a reset button.
function _make_scale_body(controls, scale::AppearanceScale; summary::Bool = true)
    cells = Any[]
    for (field, name) in _APPEARANCE_ROWS
        word = lowercase(name)
        current = () -> "Now" => _get_percent_text(getproperty(scale, field))
        push!(cells, _make_name_label(controls, name),
              _make_button!(controls, "−", _make_step_operation(scale, field, -1);
                            tooltip = _make_setting_note("Smaller", "Make the $word smaller by one step.",
                                                         () -> [current()])),
              WidgetLabel(_get_percent_text(getproperty(scale, field))),
              _make_button!(controls, "+", _make_step_operation(scale, field, 1);
                            tooltip = _make_setting_note("Larger", "Make the $word larger by one step.",
                                                         () -> [current()])),
              _make_button!(controls, "Reset", _make_step_operation(scale, field, 0);
                            tooltip = _make_setting_note("Reset", "Set the $word back to its default.",
                                                         () -> [current(), "Default" => _get_percent_text(1.0)])))
    end
    rows = _make_wired_grid(cells, 5; horizontal_gap = controls.theme.label_gap,
                            vertical_gap = controls.theme.form_row_gap, vertical_align = :center)
    reset = CompoundOperation(Any[_make_step_operation(scale, field, 0)
                                  for (field, _) in _APPEARANCE_ROWS])
    _make_settings_body(controls, summary ? _SCALE_SUMMARY : nothing, rows, reset)
end

# The body of the colour settings `colors`: a row for each colour setting.
function _make_colors_body(controls, colors::AppearanceColors; summary::Bool = true)
    reset = CompoundOperation(Any[_write_color_setting(colors, field, value)
                                  for (field, value) in pairs(_COLOR_SETTING_DEFAULTS)])
    _make_settings_body(controls, summary ? _COLOR_SETTINGS_SUMMARY : nothing,
                        _make_color_settings(controls, colors), reset)
end

# The themes of the heading `group`, in order: the colour theme of the present mode
# and contrast first in "Editor", then the themes that the heading holds.
_collect_group_themes(group::ThemeGroup) =
    Any[(group.color_theme === nothing ? () : (group.color_theme,))..., group.themes...]

# The card of `theme` under the heading `group`: its title and the summary of its
# type, and under them the controls of the theme, which show while the
# `open_names` of the heading name the type of the theme. A closed card has no
# controls: the card makes them when it first opens, and keeps them while it closes
# and opens again in this print. `controls` makes the controls of the view and
# holds its widget theme.
function _make_theme_card(controls::_ViewControls, group::ThemeGroup, theme)
    T = get_theme_type(theme)
    name = string(nameof(T))
    body = Cell(nothing)
    children = CellVector(@computation(name in group.open_names ? Any[body[]] : Any[]))
    content = VerticalLayout(children, Cell(:left), Cell(controls.theme.form_row_gap),
                             Cell(nothing), Cell(nothing), Cell(nothing))
    set_cell_computation!(body, () -> _follow_section_body_paths!(content,
                                          _make_theme_body(controls, theme; summary = false)))
    summary = strip_code_marks(compute_docstring_summary(T))
    card = WidgetCard(; title = get_document_title(theme),
                      description = isempty(summary) ? nothing : summary, content,
                      collapsible = true, collapsed = !(name in group.open_names))
    set_child_path_computations!(content, card, FieldReferenceStep("content"))
    set_cell_computation!(getfield(card, :collapsed), () -> !(name in group.open_names))
    controls.folds[card] = (group, name)
    card
end

# The body of a card, which the card makes after the print, takes the paths of the
# first child of `content`, the layout of the card. The widgets below the body take
# theirs where the helpers that make them wire them.
function _follow_section_body_paths!(content, body)
    set_child_path_computations!(body, content, FieldReferenceStep("children"), ElementReferenceStep(1))
    body
end

# The body of the heading `group`: a card for each of its themes.
_make_group_body(controls, group::ThemeGroup) =
    _make_wired_column(Any[_make_theme_card(controls, group, theme) for theme in _collect_group_themes(group)];
                       gap = controls.theme.section_gap, child_width = Fill)

# The body of `theme`: the summary of its type, on a page, and its controls. In
# the tab, the card of the theme shows the summary.
function _make_theme_body(controls, theme; summary::Bool = true)
    text = summary ? strip_code_marks(compute_docstring_summary(get_theme_type(theme))) : ""
    content = _make_theme_section_content(controls, theme)
    isempty(text) && return content
    caption = StyleText(controls.theme.quiet_font, controls.theme.muted_foreground)
    _make_wired_column(Any[WidgetLabel(text; text_style = caption), content]; gap = controls.theme.form_row_gap)
end

# The controls of `theme`: its presets, and for each field a row and the docstring
# of the field under it.
function _make_theme_section_content(controls, theme)
    T = get_theme_type(theme)
    parts = Any[]
    presets = get_theme_presets(T)
    isempty(presets) || push!(parts, _make_choice!(controls, first.(presets), index -> begin
        preset = last(presets[index])()
        CompoundOperation(Any[_write_theme_field(theme, field, getproperty(preset, field))
                              for field in get_theme_field_names(T)])
    end))
    caption = StyleText(controls.theme.quiet_font, controls.theme.muted_foreground)
    cells = Any[]
    # The gap above each row of the grid: a field is a section gap from the field
    # above, and its docstring follows its row with no gap, as a part of it.
    row_gaps = Any[]
    for field in get_theme_field_names(T)
        push!(cells, _make_name_label(controls, replace(String(field), "_" => " ")),
              _make_field_control(controls, theme, field, getproperty(theme, field)))
        push!(row_gaps, nothing)
        text = something(find_theme_field_text(T, field), "")
        if !isempty(text)
            label = WidgetLabel(strip_code_marks(text); text_style = caption)
            constraint = LayoutConstraint(label; column_span = 2)
            set_child_path_computations!(label, constraint, FieldReferenceStep("child"))
            push!(cells, constraint)
            push!(row_gaps, 0)
        end
    end
    push!(parts, _make_wired_grid(cells, 2; horizontal_gap = controls.theme.label_gap,
                                  vertical_gap = controls.theme.section_gap, vertical_align = :center,
                                  row_gaps))
    _make_wired_column(parts; gap = controls.theme.form_row_gap)
end

# The write that opens the card of the theme type named `name` under the heading
# `group`, or closes it when it is open. It is view state, so the history does not
# record it.
function _make_fold_operation(group::ThemeGroup, name::String)
    open = group.open_names
    toggled = name in open ? filter(!=(name), open) : vcat(open, name)
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(group, "open_names", toggled))
end

# The control of the field `field` of `theme`, which holds `value`.
function _make_field_control(controls, theme, field::Symbol, value::ThemeLength)
    kind = Base.typename(typeof(value)).wrapper
    parts = Any[]
    for (part, name) in _get_length_parts(value.value)
        isempty(name) || push!(parts, WidgetLabel(name))
        push!(parts, _make_spin_box!(controls, _get_length_part(value.value, part),
                                     v -> _write_theme_field(theme, field,
                                              kind(_replace_length_part(getproperty(theme, field).value, part, v)))))
    end
    _make_wired_row(parts; gap = controls.theme.label_gap, vertical_align = :center)
end

_make_field_control(controls, theme, field::Symbol, value::StyleFont) =
    _make_font_control(controls, () -> getproperty(theme, field),
                       font -> _write_theme_field(theme, field, font))

# A step of the font theme has the kind of its family, the weights of that family,
# italic and the size. `theme` is the font theme, which names the family of each kind.
function _make_field_control(controls, theme, field::Symbol, value::FontStep)
    read = () -> getproperty(theme, field)
    write = step -> _write_theme_field(theme, field, step)
    font = _get_font_step_font(theme, value)
    gap = controls.theme.label_gap
    kinds = (:sans, :mono)
    _make_wired_row(Any[
        _make_choice!(controls, collect(String.(kinds)), index -> write(_with_font_step(read(); family = kinds[index]));
                      selected = findfirst(==(value.family), kinds)),
        _make_button!(controls, "−", write(_with_font_step(value; weight = _step_font_weight(font, -1).weight));
                      tooltip = _make_weight_note("Lighter", font, -1)),
        WidgetLabel(_get_font_weight_name(font.weight)),
        _make_button!(controls, "+", write(_with_font_step(value; weight = _step_font_weight(font, 1).weight));
                      tooltip = _make_weight_note("Heavier", font, 1)),
        _make_checkbox!(controls, value.italic, v -> write(_with_font_step(read(); italic = v)); label = "italic"),
        _make_spin_box!(controls, value.size, v -> write(_with_font_step(read(); size = v)); min = 6, max = 96),
    ]; gap, vertical_align = :center)
end

# The two families of the font theme step through the font families. A text field
# of any other theme shows its text.
function _make_field_control(controls, theme, field::Symbol, value::String)
    (get_theme_type(theme) === FontTheme && field in (:sans_family, :mono_family)) ||
        return WidgetLabel(value)
    font = StyleFont(value, 13)
    write = family -> _write_theme_field(theme, field, family.family)
    gap = controls.theme.label_gap
    _make_wired_row(Any[
        _make_button!(controls, "‹", write(_step_font_family(font, -1));
                      tooltip = _make_family_note("Previous", font, -1)),
        WidgetLabel(value),
        _make_button!(controls, "›", write(_step_font_family(font, 1));
                      tooltip = _make_family_note("Next", font, 1)),
    ]; gap, vertical_align = :center)
end

_make_field_control(controls, theme, field::Symbol, value::ThemeColor) =
    _make_theme_color_control(controls, () -> getproperty(theme, field),
                              color -> _write_theme_field(theme, field, color),
                              _get_default_field(controls, theme, field))

# A text style has the controls of its colour over those of its font. Each writes
# a new style with the other part as it is.
function _make_field_control(controls, theme, field::Symbol, value::StyleText)
    read = () -> getproperty(theme, field)
    _make_wired_column(Any[
        _make_color_control(controls, () -> read().color,
                            color -> _write_theme_field(theme, field, StyleText(read().font, color))),
        _make_font_control(controls, () -> read().font,
                           font -> _write_theme_field(theme, field, StyleText(font, read().color))),
    ]; gap = controls.theme.item_gap)
end

_make_field_control(controls, theme, field::Symbol, value::FontRole) =
    _make_font_theme_role_control(controls, () -> getproperty(theme, field),
                                  role -> _write_theme_field(theme, field, role))

# A list of colours, such as the colours of the series of a chart, has a swatch
# for each, in the colour that it gives; a person changes them in the colour theme.
_make_field_control(controls, theme, field::Symbol, value::AbstractVector{<:ThemeColor}) =
    _make_wired_row(Any[WidgetSwatch(resolve_theme_color(color, controls.appearance)) for color in value];
                    gap = controls.theme.item_gap, vertical_align = :center)

# A text role has the controls of its colour over those of its font role, or over
# those of its exact font.
function _make_field_control(controls, theme, field::Symbol, value::TextRole)
    read = () -> getproperty(theme, field)
    default = _get_default_field(controls, theme, field)
    font_control = value.font isa StyleFont ? _make_font_control : _make_font_theme_role_control
    _make_wired_column(Any[
        _make_theme_color_control(controls, () -> read().color,
                                  color -> _write_theme_field(theme, field, TextRole(read().font, color)),
                                  default isa TextRole ? default.color : nothing),
        font_control(controls, () -> read().font,
                     font -> _write_theme_field(theme, field, TextRole(font, read().color))),
    ]; gap = controls.theme.item_gap)
end

# A multiple of the natural line height has a spin box in percent.
_make_field_control(controls, theme, field::Symbol, value::MultipleSpacing) =
    _make_wired_row(Any[_make_spin_box!(controls, round(Int, value.factor * 100),
                                        v -> _write_theme_field(theme, field, MultipleSpacing(v / 100));
                                        min = 50, max = 400),
                        WidgetLabel("% of the natural line height")];
                    gap = controls.theme.label_gap, vertical_align = :center)

_make_field_control(controls, theme, field::Symbol, value) = WidgetLabel(string(value))

# `role` with its weight or its slant replaced; it keeps its name.
_with_font_role(role::FontRole; weight = role.weight, italic = role.italic) =
    FontRole(role.role; weight, italic)

# `step` with its kind of family, its size, its weight or its slant replaced.
_with_font_step(step::FontStep; family = step.family, size = step.size, weight = step.weight,
                italic = step.italic) =
    FontStep(family, size; weight, italic)

# The font that `step` gives in the font theme `theme`: the family of its kind.
_get_font_step_font(theme, step::FontStep) =
    StyleFont(step.family === :mono ? theme.mono_family : theme.sans_family, step.size;
              weight = step.weight, italic = step.italic)

# The role `delta` roles away from `role` in the order of the font theme, with the
# weight and the slant of `role`.
function _step_font_role_name(role::FontRole, delta::Integer)
    default = FontTheme()
    names = [name for name in get_theme_field_names(FontTheme) if getproperty(default, name) isa FontStep]
    i = something(findfirst(==(role.role), names), 1)
    FontRole(names[mod1(i + delta, length(names))]; weight = role.weight, italic = role.italic)
end

# The notes of the buttons that step the family or the weight of `font`.
_make_family_note(title, font::StyleFont, delta::Integer) =
    _make_setting_note(title, "Use the $(delta < 0 ? "previous" : "next") font family in the list.",
                       () -> ["Now" => font.family, "Becomes" => _step_font_family(font, delta).family])
_make_weight_note(title, font::StyleFont, delta::Integer) =
    _make_setting_note(title, "Use a $(delta < 0 ? "lighter" : "heavier") weight of the font family.",
                       () -> ["Now" => _get_font_weight_name(font.weight),
                              "Becomes" => _get_font_weight_name(_step_font_weight(font, delta).weight)])

# The controls of the font role that `read()` answers and that names a role of the
# font theme, in one row: buttons that step through the roles and name the role,
# the steps through the weights of the font that it gives, and a checkbox for
# italic. It has no size, because a role never changes its size.
function _make_font_theme_role_control(controls, read, write)
    role = read()
    font = resolve_font_role(role, controls.appearance)
    note(title, delta) = _make_setting_note(title, "Use the $(delta < 0 ? "previous" : "next") role of the font theme.",
        () -> ["Now" => String(role.role), "Becomes" => String(_step_font_role_name(role, delta).role)])
    _make_wired_row(Any[
        _make_button!(controls, "‹", write(_step_font_role_name(role, -1)); tooltip = note("Previous", -1)),
        WidgetLabel(String(role.role)),
        _make_button!(controls, "›", write(_step_font_role_name(role, 1)); tooltip = note("Next", 1)),
        _make_button!(controls, "−", write(_with_font_role(role; weight = _step_font_weight(font, -1).weight));
                      tooltip = _make_weight_note("Lighter", font, -1)),
        WidgetLabel(_get_font_weight_name(font.weight)),
        _make_button!(controls, "+", write(_with_font_role(role; weight = _step_font_weight(font, 1).weight));
                      tooltip = _make_weight_note("Heavier", font, 1)),
        _make_checkbox!(controls, font.italic, v -> write(_with_font_role(read(); italic = v)); label = "italic"),
    ]; gap = controls.theme.label_gap, vertical_align = :center)
end

# The controls of the font that `read()` answers. The first row steps through the
# families and names the family of the font. The second row steps through the
# weights of the family and names the weight, then a checkbox chooses italic and a
# spin box the size. `write(font)` is the operation that sets a new font.
function _make_font_control(controls, read, write)
    font = read()
    gap = controls.theme.label_gap
    _make_wired_column(Any[
        _make_wired_row(Any[
            _make_button!(controls, "‹", write(_step_font_family(font, -1));
                          tooltip = _make_family_note("Previous", font, -1)),
            WidgetLabel(font.family),
            _make_button!(controls, "›", write(_step_font_family(font, 1));
                          tooltip = _make_family_note("Next", font, 1)),
        ]; gap, vertical_align = :center),
        _make_wired_row(Any[
            _make_button!(controls, "−", write(_step_font_weight(font, -1));
                          tooltip = _make_weight_note("Lighter", font, -1)),
            WidgetLabel(_get_font_weight_name(font.weight)),
            _make_button!(controls, "+", write(_step_font_weight(font, 1));
                          tooltip = _make_weight_note("Heavier", font, 1)),
            _make_checkbox!(controls, font.italic, v -> write(_with_font_italic(read(), v)); label = "italic"),
            _make_spin_box!(controls, font.size, v -> write(with_font_size(read(), v)); min = 6, max = 96),
        ]; gap, vertical_align = :center),
    ]; gap)
end

# The controls of the colour that `read()` answers: its swatch and its text.
# `write(color)` is the operation that sets a new colour.
function _make_color_control(controls, read, write)
    _make_wired_row(Any[WidgetSwatch(read(); tooltip = _make_swatch_note(read, nothing)),
                        _make_color_text!(controls, read, write)];
                    gap = controls.theme.label_gap, vertical_align = :center)
end

# The note of a swatch of the colour that `read()` answers, made when the pointer
# rests: the setting, the colour it gives as `#rrggbbaa`, and its `default`.
function _make_swatch_note(read, default, resolve = identity)
    () -> begin
        color = read()
        facts = Any["Setting" => format_theme_color(color), "Color" => format_style_color(resolve(color))]
        default === nothing || push!(facts, "Default" => format_theme_color(default))
        TooltipNote(; title = "Color", facts)
    end
end

# The value of the field `field` in the default theme of `theme`: the colour theme
# of the same mode and contrast for a colour theme of the appearance, and the
# default theme of its type for any other. Each default theme is made once in a
# print.
function _get_default_field(controls, theme, field::Symbol)
    default = get!(controls.defaults, theme) do
        variant = findfirst(held -> held === theme, controls.appearance.color_themes)
        variant === nothing ? get_theme_type(theme)() : make_color_theme(variant)
    end
    getproperty(default, field)
end

# The controls of the colour of a theme that `read()` answers, by its kind, and a
# button "Reset" that writes `default` when the colour differs from it.
# `write(color)` is the operation that sets a new colour.
function _make_theme_color_control(controls, read, write, default)
    color = read()
    resolve(color) = resolve_theme_color(color, controls.appearance)
    step_note(title, text, target) = _make_color_step_note(title, text, color, target)
    swatch = WidgetSwatch(resolve(color); tooltip = _make_swatch_note(read, default, resolve))
    parts = Any[swatch]
    if color isa StyleColor
        push!(parts, _make_color_text!(controls, read, write))
    elseif color isa ColorRole
        append!(parts, Any[_make_button!(controls, "‹", write(_step_color_role(color, -1));
                                         tooltip = step_note("Previous", "Use the previous role of the colours.",
                                                         _step_color_role(color, -1))),
                           WidgetLabel(format_theme_color(color)),
                           _make_button!(controls, "›", write(_step_color_role(color, 1));
                                         tooltip = step_note("Next", "Use the next role of the colours.",
                                                         _step_color_role(color, 1)))])
    else
        append!(parts, Any[_make_button!(controls, "‹", write(_step_palette_hue(color, -1));
                                         tooltip = step_note("Previous", "Use the previous hue.",
                                                         _step_palette_hue(color, -1))),
                           WidgetLabel(String(color.hue)),
                           _make_button!(controls, "›", write(_step_palette_hue(color, 1));
                                         tooltip = step_note("Next", "Use the next hue.",
                                                         _step_palette_hue(color, 1))),
                           _make_button!(controls, "−", write(_step_palette_step(color, -1));
                                         tooltip = step_note("Lower step", "Use the step before this one on the ramp.",
                                                         _step_palette_step(color, -1))),
                           WidgetLabel(string(color.step)),
                           _make_button!(controls, "+", write(_step_palette_step(color, 1));
                                         tooltip = step_note("Higher step", "Use the step after this one on the ramp.",
                                                         _step_palette_step(color, 1)))])
    end
    if color isa ColorRole
        step = _find_role_step(color, controls.appearance)
        step === nothing || push!(parts, _make_button!(controls, "Step", write(step); tooltip = _make_setting_note(
            "Step", "Use the step of the ramp that this role names, which keeps the colour.",
            () -> ["Now" => format_theme_color(color), "Becomes" => format_theme_color(step)])))
    end
    color isa StyleColor ||
        push!(parts, _make_button!(controls, "Fix", write(resolve_theme_color(color, controls.appearance));
                                   tooltip = _make_setting_note(
            "Fix", "Write the colour that this setting gives, so it no longer follows the palette or the mode.",
            () -> ["Now" => format_theme_color(color), "Becomes" => format_style_color(resolve(color))])))
    default === nothing || color == default ||
        push!(parts, _make_button!(controls, "Reset", write(default); tooltip = _make_setting_note(
            "Reset", "Set this colour back to its default.",
            () -> ["Now" => format_theme_color(color), "Default" => format_theme_color(default)])))
    _make_wired_row(parts; gap = controls.theme.label_gap, vertical_align = :center)
end

# The note of a button that steps `color` to `target`.
_make_color_step_note(title, text, color, target) =
    _make_setting_note(title, text, () -> ["Now" => format_theme_color(color), "Becomes" => format_theme_color(target)])

# The step of a ramp that `role` names in the colour theme of the present mode
# and contrast of `appearance`, with the alpha of `role`; `nothing` when the role
# holds no step. A field that takes it leaves the role and keeps its colour, and
# still follows the palette and the mode.
function _find_role_step(role::ColorRole, appearance::Appearance)
    value = getproperty(get_color_theme(appearance), role.role)
    value isa PaletteColor || return nothing
    PaletteColor(value.hue, value.step; alpha = value.alpha * role.alpha,
                 minimum_contrast = value.minimum_contrast, against = value.against)
end

# The role `delta` roles away from `role` in the order of the colour theme.
function _step_color_role(role::ColorRole, delta::Integer)
    names = get_theme_field_names(ColorTheme)
    i = something(findfirst(==(role.role), names), 1)
    ColorRole(names[mod1(i + delta, length(names))]; alpha = role.alpha)
end

# The hues that a step of a ramp steps through: the hues of every palette and the
# accent.
const _STEP_HUES = (PALETTE_HUES..., :accent)

# `color` at the hue `delta` hues away, or at the step `delta` steps away, from 1
# to 12.
function _step_palette_hue(color::PaletteColor, delta::Integer)
    i = something(findfirst(==(color.hue), _STEP_HUES), 1)
    PaletteColor(_STEP_HUES[mod1(i + delta, length(_STEP_HUES))], color.step; alpha = color.alpha,
                 minimum_contrast = color.minimum_contrast, against = color.against)
end
_step_palette_step(color::PaletteColor, delta::Integer) =
    PaletteColor(color.hue, clamp(color.step + delta, 1, 12); alpha = color.alpha,
                 minimum_contrast = color.minimum_contrast, against = color.against)

# ── The colour settings ─────────────────────────────────────────────────────

# The rows of the colour settings, in order: the field of the appearance and its
# name, and the value of each in a new appearance.
const _COLOR_SETTING_ROWS = ((:color_mode, "Mode"), (:color_contrast, "Contrast"),
                             (:color_palette, "Palette"), (:color_accent, "Accent"),
                             (:color_neutral, "Neutral"))
const _COLOR_SETTING_DEFAULTS = (color_mode = :system, color_contrast = :system,
                                 color_palette = DEFAULT_PALETTE_NAME, color_accent = :blue,
                                 color_neutral = :slate)

# A write of the colour setting `field` of `colors`. It changes the look, so the
# `appearance` wrapper prints the view again, and a history records it.
_write_color_setting(colors::AppearanceColors, field::Symbol, value) =
    ReplaceReferencedValueOperation(colors, String(field), value)

# The values that the colour setting `field` of `colors` steps through.
function _get_color_setting_values(colors::AppearanceColors, field::Symbol)
    field === :color_mode && return collect(COLOR_MODES)
    field === :color_contrast && return collect(COLOR_CONTRASTS)
    field === :color_palette && return get_palette_names()
    field === :color_accent && return [:system; [hue for hue in PALETTE_HUES if hue !== :neutral]]
    palette = something(find_palette(colors.color_palette), find_palette(DEFAULT_PALETTE_NAME))
    collect(get_palette_neutrals(palette))
end

# The value `delta` values away from the colour setting `field` of `colors`.
function _step_color_setting(colors::AppearanceColors, field::Symbol, delta::Integer)
    values = _get_color_setting_values(colors, field)
    i = something(findfirst(==(getproperty(colors, field)), values), 1)
    values[mod1(i + delta, length(values))]
end

# The text of the colour setting `field` of `colors`: its value, and for `:system`
# the value of the system in use after it, as "system (dark)".
function _format_color_setting(colors::AppearanceColors, field::Symbol)
    value = getproperty(colors, field)
    value === :system || return string(value)
    used = field === :color_mode ? get_color_mode(colors) :
           field === :color_contrast ? get_color_contrast(colors) : get_color_accent(colors)
    "system ($(used))"
end

# The rows of the colour settings `colors`: for each, its name, the buttons that
# step it, its value, and for the accent and the neutral a swatch of the solid step,
# in the colours of the appearance of the view.
function _make_color_settings(controls, colors::AppearanceColors)
    appearance = controls.appearance
    cells = Any[]
    for (field, name) in _COLOR_SETTING_ROWS
        swatch = field === :color_accent ? PaletteColor(:accent, 9) :
                 field === :color_neutral ? PaletteColor(:neutral, 9) : nothing
        word = lowercase(name)
        note(title, delta) = _make_setting_note(title, "Use the $(lowercase(title)) value of the $word in its list.",
                                                () -> ["Now" => _format_color_setting(colors, field),
                                                       "Becomes" => string(_step_color_setting(colors, field, delta))])
        push!(cells, _make_name_label(controls, name),
              _make_button!(controls, "‹", _write_color_setting(colors, field, _step_color_setting(colors, field, -1));
                            tooltip = note("Previous", -1)),
              WidgetLabel(_format_color_setting(colors, field)),
              _make_button!(controls, "›", _write_color_setting(colors, field, _step_color_setting(colors, field, 1));
                            tooltip = note("Next", 1)),
              swatch === nothing ? WidgetLabel("") :
                                   WidgetSwatch(resolve_theme_color(swatch, appearance)))
    end
    _make_wired_grid(cells, 5; horizontal_gap = controls.theme.label_gap,
                     vertical_gap = controls.theme.form_row_gap, vertical_align = :center)
end

# A text that a colour text takes as typed: hex digits and `#`.
_is_color_input(text::AbstractString) = all(c -> isxdigit(c) || c == '#', text)

# The write of the colour that the text of the colour that `read()` answers names
# after the edit that puts `replacement` between `start` and `stop`, and the place
# of the caret after the edit; or `nothing` when that text names no colour.
# `write(color)` is the write. One character typed with no range replaces the digit
# after the caret, so the text keeps its nine characters.
function _compute_color_edit(read, write, start::Integer, stop::Integer,
                             replacement::AbstractString)
    text = format_style_color(read())
    color = convert_text_to_style_color(splice_string(text, start, stop, replacement))
    color === nothing ||
        return (write(color), min(start + length(replacement), length(text)))
    (start == stop && 1 <= start < length(text) && length(replacement) == 1) || return nothing
    color = convert_text_to_style_color(splice_string(text, start, start + 1, replacement))
    color === nothing ? nothing : (write(color), start + 1)
end

# ── The paths of the tab ──────────────────────────────────────────────────────

# The selection and the part under the pointer of `pane` are the paths in the
# widget tree that `appearance` holds through `p`. Each widget below the pane takes
# the paths of the widget that holds it, from the place where the printer makes it.
# So a layout sends a key to the colour text that holds the caret, and the text
# draws the caret.
function _follow_tab_paths!(p::AppearanceToWidget, appearance::Appearance, pane)
    set_cell_computation!(getfield(pane, :selection),
                          () -> map_selection_forward(appearance, path -> _get_tab_path(p, path)))
    hasfield(typeof(pane), :mouse_target) &&
        set_cell_computation!(getfield(pane, :mouse_target),
                              () -> map_mouse_target_forward(appearance, path -> _get_tab_path(p, path)))
    pane
end

# The path in the widget tree that `reference`, a path of the appearance or of one
# of its parts, names: the path that a step of `p`, the tab or the view of the
# part, holds. Any other path names no widget.
function _get_tab_path(p::Projection, reference)
    reference isa ConcreteReference || return nothing
    step = reference.head
    (step isa ProjectionReferenceStep && step.projection === p) ? step.output_path : nothing
end

# The path that the appearance, or a part of it, holds for `path`, a path in the
# widget tree from the root of the view: a step of the projection of `iomap` around
# it, typed in the tree. The root whole is the document whole.
function _introduce_tab_path(iomap, path::Reference)
    path isa EmptyReference && return EmptyReference(get_reference_node_type(iomap.input))
    pane = iomap.child_iomap.input
    typed = is_fully_typed_reference(path) ? path : annotate_reference_types(pane, path)
    make_introduced_reference(iomap.projection, iomap.input, typed)
end

# The scaled widget theme of `appearance` for the gaps of the tab: the one that it
# holds, or the default theme at its scales. A print writes nothing into the
# appearance.
function _get_widget_theme(appearance::Appearance)
    entry = get(appearance.themes, WidgetTheme, nothing)
    entry === nothing ? make_scaled_theme(WidgetTheme(), appearance) : entry.scaled
end

# The pane reads each input. A press of a button of the tab answers the operation
# of the button, a step of a spin box or a choice of a preset answers the write of
# the theme, an edit of a colour text answers the write of the colour or nothing,
# and a path of the tree becomes the path that the appearance holds; every other
# answer passes on.
read_intent(p::AppearanceToWidget, recursion, change::Intent, iomap::AppearanceToWidgetIoMap) =
    read_child_intent(p, recursion, change, iomap, iomap.child_iomap;
                      read_child = (_, r, c, child) -> _read_tab_child(iomap, p.scroll_pane, r, c, child))

# The answer of `child`, the widgets of a tab that `projection` prints, to `change`,
# translated into the frame of the tab (`_translate_tab_operation`).
function _read_tab_child(iomap, projection, recursion, change::Intent, child)
    inner = read_routed_intent(projection, recursion, change, child)
    operation = inner.operation isa Operation ? _translate_tab_operation(iomap, inner.operation) : nothing
    Intent(inner.gesture, operation, inner.description, inner.domain)
end

_translate_tab_operation(iomap, operation::InvokeActionOperation) =
    get(iomap.commands, operation.action, operation)
function _translate_tab_operation(iomap, operation::ReplaceReferencedValueOperation)
    write = get(iomap.writes, operation.document, nothing)
    write === nothing ? operation : write(operation.value)
end
function _translate_tab_operation(iomap, operation::ReplaceStringRangeOperation)
    found = _find_color_edit(iomap, operation.reference)
    found === nothing && return operation
    edit, range = found
    answer = edit(range.start, range.stop, operation.replacement)
    answer === nothing && return nothing
    write, caret = answer
    path = _place_caret(strip_reference_types(operation.reference), caret)
    CompoundOperation(Any[write, ReplaceSelectionOperation(_introduce_tab_path(iomap, path))])
end
function _translate_tab_operation(iomap, operation::ToggleCollapseOperation)
    fold = get(iomap.folds, operation.target, nothing)
    fold === nothing ? operation : _make_fold_operation(fold...)
end
_translate_tab_operation(iomap, operation::ReplacePathOperation) =
    make_path_operation(operation, _introduce_tab_path(iomap, get_operation_path(operation)))
# An edit that names no colour declines the whole answer that holds it.
function _translate_tab_operation(iomap, operation::CompoundOperation)
    members = Any[_translate_tab_operation(iomap, member) for member in operation.operations]
    any(isnothing, members) ? nothing : CompoundOperation(members)
end
function _translate_tab_operation(iomap, operation::WrappingOperation)
    inner = _translate_tab_operation(iomap, get_wrapped_operation(operation))
    inner === nothing ? nothing : rewrap_operation(operation, inner)
end
_translate_tab_operation(iomap, operation) = operation

# The edit function of the colour text that `reference`, a path from the pane, goes
# through, and the last range of the path, which holds the characters that the
# edit replaces; or `nothing` for a path through no colour text.
function _find_color_edit(iomap, reference)
    node = iomap.child_iomap.input
    rest = reference
    while rest isa ConcreteReference
        edit = get(iomap.edits, node, nothing)
        if edit !== nothing
            range = _find_last_range_step(rest)
            return range === nothing ? nothing : (edit, range)
        end
        node = unwrap_cell(evaluate_reference_step(rest.head, node))
        rest = rest.tail
    end
    nothing
end

# `reference` with its last step, the range of the text, made a caret at `offset`.
function _place_caret(reference, offset::Integer)
    reference isa ConcreteReference || return reference
    reference.tail isa ConcreteReference || return ConcreteReference(PositionReferenceStep(offset), EmptyReference())
    ConcreteReference(reference.head, _place_caret(reference.tail, offset))
end

function _find_last_range_step(reference)
    found = nothing
    while reference isa ConcreteReference
        reference.head isa ARangeReferenceStep && (found = reference.head)
        reference = reference.tail
    end
    found
end

# A path of the appearance through this projection names its path in the widget
# tree, and the drawing maps it on; a widget of the tab maps back to that path.
function map_reference_forward(p::AppearanceToWidget, iomap::AppearanceToWidgetIoMap, reference)
    reference isa EmptyReference && return EmptyReference(get_reference_node_type(iomap.output))
    inner = _get_tab_path(p, reference)
    inner === nothing ? nothing : map_reference_forward(p.scroll_pane, iomap.child_iomap, inner)
end

function map_reference_backward(p::AppearanceToWidget, iomap::AppearanceToWidgetIoMap, reference)
    inner = map_reference_backward(p.scroll_pane, iomap.child_iomap, reference)
    inner isa Reference ? _introduce_tab_path(iomap, inner) : nothing
end

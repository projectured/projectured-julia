# Fragment of `WidgetModule` — the widget document types: the abstract
# `WidgetDocument`, its insertion placeholder, and every concrete widget the
# slice offers.

abstract type WidgetDocument <: View end

# A widget is what a person sees and sets, so its duplicate is a copy of it. The
# `Action` a button shows declares no duplicate, so the duplicate shares it, as
# every control that shows one command shares it. A widget that holds a bare
# function, such as a validator, refuses the duplicate.
has_document_duplicate(::WidgetDocument) = true

"""
    is_widget_or_layout(node) -> Bool

Is `node` a widget, a layout, a layout constraint or a vector of cells that holds
them, such as the row of a table: a part that a view builds to show its input, and
not a document of a domain that the view puts into one of its widgets? It is the
rule of [`follow_widget_output!`](@ref), so the walk gives a part of the selection
to each widget and layout that the view built, and leaves the document of a domain,
which holds its own selection.
"""
is_widget_or_layout(node) =
    node isa WidgetDocument || node isa LayoutDocument || node isa LayoutConstraint || node isa CellVector

"""
    follow_widget_output!(root, input, map_forward; is_followed = is_widget_or_layout) -> root

Make each widget and layout of the output tree `root`, which a view built from
`input`, hold its part of the forward image of each kind of path of `input`: the
selection and the part under the pointer, as `follow_output_selection!` does.
`map_forward(path)` answers the path from `root` of a path of `input`, or
`nothing`. A dormant selection gives no part. So the container that holds a part
that the view drew marks it.

A view calls it once in its printer. A child that a computation of the view builds
later is not in the tree at the print, and [`follow_built_children!`](@ref) gives
it its part.
"""
follow_widget_output!(root, input, map_forward::Function; is_followed = is_widget_or_layout) =
    follow_output_selection!(root, () -> map_selection_forward(input, map_forward);
                             forward_mouse_target = () -> map_mouse_target_forward(input, map_forward),
                             is_followed)

"""
    follow_built_children!(holder; is_followed = is_widget_or_layout) -> holder

Make each child that the computation of the children of `holder`, a layout, builds
hold its part of each kind of path of `holder`, as [`follow_widget_output!`](@ref)
makes the output of the print do. The walk of the print reaches only the children
that are there at the print, so a view calls it on a layout whose children a
computation builds, after it sets that computation and before a read of the
children. The walk reads no cell for the computation.
"""
function follow_built_children!(holder; is_followed = is_widget_or_layout)
    elements = getfield(holder.children, :elements)
    build = get_cell_computation(elements)
    build === nothing && return holder
    set_cell_computation!(elements, () -> begin
        built = build()
        for (k, child) in enumerate(built)
            steps = (FieldReferenceStep("children"), RangeReferenceStep(k - 1, k))
            run_without_cell_tracking(() ->
                follow_widget_output!(unwrap_cell(child), holder, path -> _find_path_below_steps(path, steps);
                                      is_followed))
        end
        built
    end)
    holder
end

# The part of `path` below `steps`, or `nothing` when `path` does not begin with them.
function _find_path_below_steps(path, steps::Tuple)
    path = strip_reference_types(path)
    for step in steps
        (path isa ConcreteReference && path.head == step) || return nothing
        path = path.tail
    end
    path
end

# ── WidgetInsertion ─────────────────────────────────────────────────────

@document struct WidgetInsertion <: WidgetDocument
    value::Any = nothing
    margin::Any = nothing
    border::Any = nothing
    padding::Any = nothing
    style::Any = nothing
    tooltip::Any = nothing
end

# ── WidgetLabel ────────────────────────────────────────────────────────────

"""
    WidgetLabel(content; position, max_lines = 0, line_spacing = nothing, corner_radius = 0,
                gestures = GestureBinding[], <base kwargs>)

A line of text a person reads and does not edit.

Use it to put a caption, a heading or a short note beside another widget, in a
card, a row or a column. `content` is a string, a document, a cell that holds
one, or a function of no arguments. A function makes a live label: it shows what
the function answers now, and an answer that is neither a string nor a document
shows as its text.

A text longer than the width that the parent gives breaks into lines. With
`max_lines` above 0, the label shows at most that many lines, and the last one
ends with "…" where the text goes on. `line_spacing`, a `LineSpacing`, sets the
height of each line, with the half of its leading above the text, so labels of
several sizes keep one rhythm; `nothing` keeps the lines of the font. `corner_radius` rounds the box of the label, as for a chip.
`gestures` are the bindings of the label itself: a press on a chip can select
what the chip names.

# Example

    open_pane!(WidgetLabel("The delay of every run"); title = "Note")

See also `WidgetText`, which a person edits, `WidgetBadge` for one status word,
and `WidgetAlert` for a message with a title.

For the assistant.
"""
@document struct WidgetLabel <: WidgetDocument
    position::Point2D
    content::Any
    # A per-label override. Four things may go here:
    #
    #   * `nothing` — the theme's label style, which is what most labels want;
    #   * a `StyleText` — font AND colour, for a label that owns both;
    #   * a bare `StyleColor` — **this colour, the theme's font**;
    #   * a bare `StyleFont` — **this font, the theme's colour**, for a label
    #     that writes an icon of the icon font beside text of the theme.
    #
    # The bare colour keeps the font of the theme, so a line coloured by
    # severity still follows the window's theme. It wins over `style`.
    text_style::ImmutableCell{Union{StyleText, StyleFont, StyleColor, Nothing}}
    visible::Bool
    max_lines::Int
    line_spacing::Any
    corner_radius::Int
    gestures::Any
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

# A widget that shows a value takes it as the value, as a cell that holds it, or
# as a function of no arguments. A function becomes a computed cell, so the
# widget follows what the function reads. A value that a person edits, such as
# the content of a `WidgetText` or the value of a `WidgetSlider`, takes no
# function: a computed cell takes no edit.

# What a label shows of an answer: a string or a document as it is, and any other
# value as its text.
_make_shown_content(content::Union{AbstractString, Document}) = content
_make_shown_content(content) = string(content)

_make_shown_cell(content::Cell) = content
_make_shown_cell(content::Function) = Cell(@computation _make_shown_content(content()))
_make_shown_cell(content) = Cell(content)

# A part that holds a value of any kind, such as an icon, a list of badges or a
# tooltip, takes it the same three ways, and the value stays what it is.
_make_value_cell(value::Cell) = value
_make_value_cell(value::Function) = Cell(@computation value())
_make_value_cell(value) = Cell(value)

function WidgetLabel(content; position::Point2D=Point2D(0, 0),
                     text_style=nothing,
                     visible::Bool=true,
                     max_lines::Integer=0, line_spacing=nothing, corner_radius::Integer=0,
                     gestures=GestureBinding[],
                     margin=nothing, border=nothing, padding=nothing,
                     style=nothing, tooltip=nothing)
    WidgetLabel(Cell(position), _make_shown_cell(content), Cell(text_style),
                Cell(visible), Cell(Int(max_lines)), Cell(line_spacing), Cell(Int(corner_radius)),
                Cell(gestures), Cell(margin), Cell(border), Cell(padding),
                Cell(style), Cell(tooltip), Cell(nothing))
end

get_instance_gesture_bindings(w::WidgetLabel) = w.gestures

set_cell_computation!(w::WidgetLabel, f::Function) = (set_cell_computation!(getfield(w, :content), f); w)

# ── WidgetText ─────────────────────────────────────────────────────────────

"""
    WidgetText(content; position, width, language, placeholder, <base kwargs>)

One line of text a person edits.

Use it to take a name, a filter expression or a value from a person, in a form
or beside a button that uses it.

# Example

    open_pane!(WidgetText("name =~ *delay*"; width = 240); title = "Filter")

`width` is the width of the box in pixels. A text that is wider is cut at the
box, and the field scrolls its text so that the caret stays in view;
`scroll_position` is that offset, view state that no undo records. A horizontal
turn of the wheel scrolls a text that is cut, as it scrolls a pane, and leaves the
caret where it is; a vertical turn goes on to the pane around the field. The text
stays where the wheel puts it until the selection changes: `scrolled_selection`
is the selection at the last turn, and `wheel_run` the last notch of a run of the
wheel, both view state. `width` is
`0` by default, which is the box that fits its content exactly — and which is a
box of nothing at all when the content is empty. A form gives its fields a width
so that an empty one can still be clicked. `WidgetSpinBox` carries the same field
for the same reason.

`language` names the language of a field of code, such as `:julia`, or is
`nothing`. The field colors its text by [`compute_code_pieces`](@ref), which
the package of the language extends, and it is plain text while no such
package is loaded. The text, its caret and its edits are the same either way.

`placeholder` is a text that the field shows in a muted color while it is
empty, such as an example of what it takes, or `nothing`. It is no part of the
content: the caret, a key and a save see an empty field.

`text_style` is the text of the field instead of the text of the theme: a
`StyleText`, a bare `StyleFont` or a bare `StyleColor`, as for a `WidgetLabel`.
The placeholder takes its font.

`wrap = true` breaks a plain text into lines at the width that the parent gives,
so a field of prose, such as a statement in an outline, grows down and not past
its column. A break is no character: the caret and an edit see the same text.
`line_spacing`, a `LineSpacing`, sets the distance of its lines, as for a label.

A `quiet` field draws its box only while it holds the caret, so a page of fields,
such as the rows of an outline, reads as text and shows where the person types.

See also `WidgetTextarea` for several lines, `WidgetLabel` for text that is
only read, and `WidgetSpinBox` for a number.

For the assistant.
"""
@document struct WidgetText <: WidgetDocument
    position::Point2D
    content::Any
    width::Int
    validator::Any
    language::Any
    placeholder::Any
    text_style::Any
    wrap::Bool
    line_spacing::Any
    quiet::Bool
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
    scroll_position::Point2D   # view state: the offset of a text that the box cuts
    wheel_run::Any             # view state: the last notch of a run of the wheel, or nothing
    scrolled_selection::Any    # view state: the selection at the last turn of the wheel, or nothing
end

function WidgetText(content; position::Point2D=Point2D(0, 0),
                    width::Integer=0,
                    validator=nothing,
                    language::Union{Nothing,Symbol}=nothing,
                    placeholder::Union{Nothing,AbstractString}=nothing,
                    text_style=nothing,
                    wrap::Bool=false,
                    line_spacing=nothing,
                    quiet::Bool=false,
                    visible::Bool=true,
                    enabled::Bool=true,
                    margin=nothing, border=nothing, padding=nothing,
                    style=nothing, tooltip=nothing, scroll_position::Point2D=Point2D(0, 0))
    # `validator` (optional) is a callable consulted before an edit commits (Stage 6).
    WidgetText(Cell(position), Cell(content), Cell(Int(width)), Cell(validator), Cell(language),
               Cell(placeholder), Cell(text_style), Cell(wrap), Cell(line_spacing), Cell(quiet), Cell(visible), Cell(enabled), Cell(margin), Cell(border),
               Cell(padding), Cell(style), Cell(tooltip), Cell(scroll_position), Cell(nothing), Cell(nothing),
               Cell(nothing))
end

"""
    compute_code_pieces(language::Val, text::AbstractString, appearance) -> Vector{Tuple{Int,Any}}

The pieces of `text` in a field of code in `language`, such as `Val(:julia)`, in
order: the count of the characters of each piece, and its `StyleColor`, or
`nothing` for the color of the field. The counts add up to the length of the
text. `appearance` is the `Appearance` of the field, whose theme of the language
gives the colors, or `nothing` for the default theme. The default is one piece of
the color of the field; the package of a language adds a method for it.
"""
compute_code_pieces(::Val, text::AbstractString, appearance) = Tuple{Int,Any}[(length(text), nothing)]

set_cell_computation!(w::WidgetText, f::Function) = (set_cell_computation!(getfield(w, :content), f); w)

"""
    make_numeric_validator(; integer=false, allow_negative=true) -> (String) -> Bool

A text-input validator (input mask, Stage 6): accepts an inserted edit string
made only of digits — plus, when allowed, `-` (sign) and `.` (decimal point). An
empty string (a deletion) is always accepted. Used by `WidgetSpinBox`; pass it
to `WidgetText(...; validator=…)` for a numeric field. A validator is any
`(String) -> Bool` acceptor; the editable reader drops an edit it rejects.
"""
function make_numeric_validator(; integer::Bool=false, allow_negative::Bool=true)
    function (s::AbstractString)
        isempty(s) && return true
        for c in s
            (isdigit(c) ||
             (allow_negative && c == '-') ||
             (!integer && c == '.')) || return false
        end
        true
    end
end

# ── WidgetSpinBox ────────────────────────────────────────────────────────────

"""
    WidgetSpinBox(value; position, min=nothing, max=nothing, step=1, width=0,
                  validator=make_numeric_validator(), <enabled/visible>)

A number with a stepper up and a stepper down.

Use it to let a person choose a number by steps: a run count, a seed, a
repetition. A step adds or subtracts `step` and stays inside `[min, max]`; a
bound of `nothing` is no bound. `width` is a floor, as it is on `WidgetText`.

# Example

    open_pane!(WidgetSpinBox(10; min = 1, max = 100, width = 80); title = "Runs")

The `validator` is a hook for typed entry; a step is always numeric.

See also `WidgetSlider` for a share between zero and one, and `WidgetText` for
a value typed as text.

For the assistant.
"""
@document struct WidgetSpinBox <: WidgetDocument
    position::Point2D
    value::Any
    min::Any
    max::Any
    step::Any
    width::Int
    validator::Any
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetSpinBox(value; position::Point2D=Point2D(0, 0),
                       min=nothing, max=nothing, step=1, width::Integer=0,
                       validator=make_numeric_validator(),
                       visible::Bool=true, enabled::Bool=true,
                       margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing)
    WidgetSpinBox(Cell(position), Cell(value), Cell(min), Cell(max), Cell(step),
                  Cell(Int(width)), Cell(validator), Cell(visible), Cell(enabled),
                  Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))
end

# ── WidgetList ───────────────────────────────────────────────────────────────

"""
    WidgetList(items; position, selected=0, width=0, <enabled/visible>)

A column of rows where one row is selected.

Use it to show the names of the runs, the configurations or the files, and let
a person pick one. `items` are shown as strings; a click selects the row it
hits, and Up and Down move the selection.

# Example

    open_pane!(WidgetList(["Fifo", "TandemQueue"]; selected = 1, width = 200); title = "Configurations")

The row under the pointer lights. The list reads that row from its mouse target,
`items[i]`, which a move writes; the list holds no state of its own for it.

Selection lives in the standard macro-injected `selection` field, as a reference
`items[i-1:i]` — the same representation [`WidgetTable`](@ref) uses for its rows,
so a reader returns a `ReplaceSelectionOperation` like every other widget and an
enclosing projection can map the reference across domains. The `selected`
keyword is 1-based sugar (`0` = none) that builds that reference; read the
selection back with [`get_widget_list_selected`](@ref).

A list that gets a slot on the vertical axis fills it and scrolls its rows
there, inside its border, as a table does; with no slot it is as tall as its
rows. `scroll_position` is the offset of the rows, and `vertical_scroll_bar` and
`horizontal_scroll_bar` are its bars, as a `WidgetScrollPane` takes them.

See also `WidgetTable` for rows with columns, `WidgetSelect` for a list that
opens on a click, and `WidgetRadioGroup` for a few choices that stay visible.

For the assistant.
"""
@document struct WidgetList <: WidgetDocument
    position::Point2D
    items::CellVector
    width::Int
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    scroll_position::Point2D     # view state: the offset of the rows of a list that scrolls itself
    vertical_scroll_bar::Any     # :auto, nothing, or the WidgetScrollBar of an owner
    horizontal_scroll_bar::Any   # :auto, nothing, or the WidgetScrollBar of an owner
    tooltip::Any
end

# `field[i-1:i]` — the canonical "element i of this collection field" selection
# reference, shared by every widget that selects a row of something (a list's
# `items`, a table's `rows`). `nothing` for "no selection".
_widget_element_selection(field::AbstractString, i::Integer) = i <= 0 ? nothing :
    ConcreteReference(FieldReferenceStep(field),
        ConcreteReference(RangeReferenceStep(Int(i) - 1, Int(i)), EmptyReference()))

# The index such a reference points at, or 0 if it is not one (or names a
# different field).
function _widget_element_selected(sel, field::AbstractString)
    sel isa ConcreteReference || return 0
    h = sel.head
    (h isa FieldReferenceStep && h.name == field) || return 0
    t = sel.tail
    t isa ConcreteReference || return 0
    r = t.head
    r isa RangeReferenceStep || return 0
    r.start + 1
end

# The canonical selection reference for row `i` (1-based); `nothing` for none.
make_widget_list_selection(i::Integer) = _widget_element_selection("items", i)

"""
    get_widget_list_selected(list) -> Int

The selected row of a [`WidgetList`](@ref) as a 1-based index, or `0` when
nothing is selected. The inverse of the `selected` construction keyword.
"""
get_widget_list_selected(w::WidgetList) = _widget_element_selected(w.selection, "items")

function WidgetList(items::Vector; position::Point2D=Point2D(0, 0),
                    selected::Integer=0, width::Integer=0,
                    visible::Bool=true, enabled::Bool=true,
                    margin=nothing, border=nothing, padding=nothing, style=nothing,
                    scroll_position::Point2D=Point2D(0, 0),
                    vertical_scroll_bar=:auto, horizontal_scroll_bar=:auto, tooltip=nothing)
    WidgetList(Cell(position), CellVector(Cell[Cell(x) for x in items]),
               Cell(Int(width)), Cell(visible), Cell(enabled),
               Cell(margin), Cell(border), Cell(padding), Cell(style),
               Cell(scroll_position), Cell(vertical_scroll_bar), Cell(horizontal_scroll_bar), Cell(tooltip),
               Cell(make_widget_list_selection(selected)))
end

# ── WidgetCheckbox ─────────────────────────────────────────────────────────

"""
    WidgetCheckbox(content; label, position, <base kwargs>)

A box a person ticks on or off.

Use it to let a person turn one option on or off: whether a plot shows a
legend, whether a run keeps its vectors. `content` is `true` or `false`, and a
click flips it. `label`, a string or `nothing`, says what it means: the box
draws it after the mark, at the label gap of the theme, and a click on it flips
the box too. A form that puts its labels in a column of their own gives none.

# Example

    open_pane!(WidgetCheckbox(true; label = "Record vectors"); title = "Option")

`enabled` (default `true`) is a shared interactivity flag alongside `visible`:
when `false` the checkbox renders muted and its reader refuses to emit the toggle
operation.

See also `WidgetSwitch`, which is the same choice drawn as a slide, and
`WidgetToggleGroup` for one choice among several.

For the assistant.
"""
@document struct WidgetCheckbox <: WidgetDocument
    position::Point2D
    content::Any
    label::Any                  # what the box means, drawn after it, or nothing
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    gestures::Any               # per-instance gesture bindings (see get_instance_gesture_bindings)
    tooltip::Any
end

function WidgetCheckbox(content; label = nothing, position::Point2D=Point2D(0, 0),
                        gestures=GestureBinding[],
                        visible::Bool=true,
                        enabled::Bool=true,
                        margin=nothing, border=nothing, padding=nothing,
                        style=nothing, tooltip=nothing)
    WidgetCheckbox(Cell(position), Cell(content), Cell(label),
                   Cell(visible), Cell(enabled), Cell(margin), Cell(border), Cell(padding),
                   Cell(style), Cell(gestures), Cell(tooltip))
end

set_cell_computation!(w::WidgetCheckbox, f::Function) = (set_cell_computation!(getfield(w, :content), f); w)
get_instance_gesture_bindings(w::WidgetCheckbox) = w.gestures

# ── WidgetButton ───────────────────────────────────────────────────────────

"""
    WidgetButton(content; position, size=nothing, action, <base kwargs>)

A button a person clicks to run a command.

Use it to put an act a person repeats where they can click it: run the sweep
again, stop the runs, open a table. `content` is the label; `action` is what
the click does, a function that takes the editor, or an [`Action`](@ref) that a
menu item or a shortcut shares. `size` is the button's width and height in
pixels.

# Example

    open_pane!(WidgetButton("Run again";
                            action = editor -> rerun_tasks!(find_task_group("T1"; editor); editor));
               title = "Run again")

`action` is that command. Pass an `Action` to bind a shared one: the button
shows its `label`/`icon`, follows its `enabled`, and fires its callback (the
positional `content` may only duplicate the bound label — a differing one has
nowhere to live and errors). Pass a bare callable — or nothing, for an inert
button — and the constructor folds `content` and `icon` into a fresh
`Action(content; icon, callback)`, so after construction the action is always
the source of truth and the printers consult nothing else. An `Action` may also
be passed as the positional `content` directly. Clicking emits
`InvokeActionOperation(action)`; the callback is called with the editor when it
accepts one argument, otherwise with none.

`gestures` is an optional per-instance `Vector{GestureBinding}` for behavior
beyond the plain click: the reader consults it *before* the built-in
click/Enter/Space handling, so a binding can add a gesture (e.g. right-click,
shift-click), override a default (same pattern shadows it), or suppress one (map
the pattern to a `DoNothingOperation()`). Each binding maps a `GesturePattern` to an
`(doc, event) -> Operation | Nothing` builder — the same reified vocabulary the
gesture-help window shows.

`enabled` (default `true`) is a shared interactivity flag alongside `visible`:
when `false` the button renders muted, ignores hover/press, and its reader
refuses to invoke the action.

`labels` names every label the button can show, when its label changes — Pause
and Resume, say. The button is as wide as the widest of them and of its current
label, so the row it stands in does not move when the label changes. Empty (the
default) means the current label alone.

`pressed` is **transient UI state**: it is `true` while the left button is held
down on the button. The printer reads it, and the mouse target of the button,
which says whether the pointer is on it, to pick the surface fill, so a change of
either re-renders only this button. The `WidgetButton` reader writes `pressed` (a
`ReplaceReferencedValueOperation` into its cell); it is not part of the
document's content and is not meant to be serialised.

See also `Action`, `WidgetSwitch` for a state that stays, and `WidgetToggleGroup`
for one choice among several.

For the assistant.
"""
@document struct WidgetButton <: WidgetDocument
    position::Point2D
    size::Point2D
    action::Any
    gestures::Any
    dialog::Any
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    pressed::Bool
    labels::Any
    tooltip::Any
end

function WidgetButton(content; position::Point2D=Point2D(0, 0), size::Union{Nothing,Point2D}=nothing,
                      action=nothing,
                      gestures=GestureBinding[],
                      icon=nothing,
                      dialog=nothing,
                      visible::Bool=true,
                      enabled::Bool=true,
                      margin=nothing, border=nothing, padding=nothing,
                      style=nothing,
                      labels=String[], tooltip=nothing)
    # `gestures` is a per-instance `Vector{GestureBinding}` (behavior, not content).
    # It is consulted by the reader ahead of the built-in click/key handling, so a
    # binding can add (right-click, shift-click, …), override (same pattern), or
    # suppress (map to `DoNothingOperation()`) a default.
    # `icon` (optional) is an icon name drawn left of the label (Stage 5);
    # `dialog` (optional) is a child `WidgetDialog` opened modally on click.
    # `content` and `icon` are constructor sugar, not fields: they fold into the
    # button's `Action`, which is the single home of what the command is.
    WidgetButton(Cell(position), Cell(something(size, Point2D(0, 0))),
                 Cell(resolve_action(content, icon, action)), Cell(gestures),
                 Cell(dialog),
                 Cell(visible), Cell(enabled), Cell(margin), Cell(border), Cell(padding),
                 Cell(style),
                 Cell(false), Cell(labels), Cell(tooltip))
end

# The reactive-label channel: make this button's label computed. The label lives
# on the button's `Action` — for a sugar-built button that action is fresh, so
# the write is local; on a button bound to a SHARED action this renames the
# command in every view of it, deliberately.
set_cell_computation!(w::WidgetButton, f::Function) = (set_cell_computation!(getfield(w.action, :label), f); w)

# Per-instance gesture bindings (see `get_instance_gesture_bindings` / `read_bound_gesture`).
get_instance_gesture_bindings(w::WidgetButton) = w.gestures

"""
    WidgetToolButton(icon; label="", size=Point2D(0, 0), <WidgetButton kwargs>)

An icon-first button (Qt's `QToolButton`): a `WidgetButton` showing `icon` with an
optional short `label`. A thin convenience over `WidgetButton`, so it accepts the
same keywords (`action`, `enabled`, `border`, …). Stage 5.
"""
WidgetToolButton(icon; label="", size::Point2D=Point2D(0, 0), kwargs...) =
    WidgetButton(label; size = size, icon=icon, kwargs...)

# ── WidgetLink ─────────────────────────────────────────────────────────────

"""
    WidgetLink(content, target; icon, tooltip, enabled, position, visible, margin, border, padding, style)

The face and the behaviour of a link, as a link in a browser shows: what it
draws, and what a click opens. A click opens the target here, in the nearest
navigator around the link, or in a new tab when no navigator is around it. Ctrl
and a click, or a middle click, open it in a new tab. Return opens it here while
the link has the focus. A press selects nothing.

`content` is the face: a string, a document that the renderer draws, a cell that
holds one, or a function of no arguments for a face that follows a value. A text
breaks at the edge of the range that the parent gives, as the text of a label
does. `target` is what a click opens, by `make_target_open_operation`:

- a document: its page;
- a `DocumentLocator(document, reference)`: the part at `reference` from
  `document`;
- a `Reference`: a path from the link itself, so `EmptyReference()` opens the
  part that the link shows, and each reader on the way up maps the path.

A domain adds a kind of target with a method of `make_target_open_operation`.

`icon` names an icon that stands before the text. A text face is in the link
color of the theme, with no frame, so the link is as tall as a label. A line
shows under the face while the pointer is on the link. With `enabled = false`, or
a function that answers `false`, the link draws muted and opens nothing, as for a
target that is gone. The link keeps a document target as a locator of it, so a
walk over the output of a view does not go from the link into its target.

Use it to give a face that names what it opens: a title, the name of a file, the id
of a step. A label that names a command, such as "Open stdout", is a
`WidgetButton` with the gestures of `make_open_page_gestures`.

# Example

    WidgetLink("notes.txt", DocumentLocator(folder, @reference(folder, elements[2])))
    WidgetLink(() -> format_tree_node_label(page), page)

See also `open_page!`, `DocumentLocator` and `WidgetButton`.

For the assistant.
"""
@document struct WidgetLink <: WidgetDocument
    position::Point2D
    content::Any
    target::Any
    icon::Any
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetLink(content, target::Union{Document, DocumentLocator, Reference};
                    position::Point2D = Point2D(0, 0), icon = nothing, visible::Bool = true,
                    enabled::Union{Bool, Function} = true,
                    margin = nothing, border = nothing, padding = nothing,
                    style = nothing, tooltip = nothing)
    link = WidgetLink(Cell(position), _make_shown_cell(content), Cell(_make_link_target(target)), Cell(icon),
                      Cell(visible), Cell(enabled isa Bool ? enabled : true),
                      Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip))
    enabled isa Function && set_cell_computation!(getfield(link, :enabled), enabled)
    link
end

# A document that a link opens is kept as a locator of it. A walk over the output
# of a view writes the selection and the mouse target of each node that it
# reaches, and a document of the input must not get them from a widget.
_make_link_target(target::Document) = DocumentLocator(target, EmptyReference())
_make_link_target(target) = target

# ── WidgetTooltip ──────────────────────────────────────────────────────────

"""
    WidgetTooltip(content; position, size=nothing, <base kwargs>)

A floating tooltip overlay..
"""
@document struct WidgetTooltip <: WidgetDocument
    position::Point2D
    size::Point2D
    content::Any
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetTooltip(content; position::Point2D=Point2D(0, 0), size::Union{Nothing,Point2D}=nothing,
                       visible::Bool=true,
                       margin=nothing, border=nothing, padding=nothing,
                       style=nothing, tooltip=nothing)
    WidgetTooltip(Cell(position), Cell(something(size, Point2D(0, 0))), Cell(content),
                  Cell(visible), Cell(margin), Cell(border), Cell(padding),
                  Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetTooltip, f::Function) = (set_cell_computation!(getfield(w, :content), f); w)

# ── WidgetContextMenu ──────────────────────────────────────────────────────

"""
    WidgetContextMenu(child, menu; <base kwargs>)

Wraps `child`, and draws it unchanged. A **right** click anywhere over it opens
`menu`, a `WidgetMenu`, in the context menu window at the pointer. Its gesture
table answers the right click (`make_context_menu_binding`) with an
`OpenContextMenuOperation`, after the child at the point had its turn, so a
nearer part adds its own menu first and the parts around add theirs after it.
`ContextMenuWindowProjection` at the screen opens the window. Every event goes
to `child`, the right click too. A disabled wrapper has no menu, and the child
still works.
"""
@document struct WidgetContextMenu <: WidgetDocument
    child::Any
    menu::Any
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetContextMenu(child, menu;
                          visible::Bool=true,
                          enabled::Bool=true,
                          margin=nothing, border=nothing, padding=nothing,
                          style=nothing, tooltip=nothing)
    WidgetContextMenu(Cell(child), Cell(menu),
                      Cell(visible), Cell(enabled), Cell(margin), Cell(border), Cell(padding),
                      Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetContextMenu, f::Function) = (set_cell_computation!(getfield(w, :child), f); w)

# ── WidgetDialog ───────────────────────────────────────────────────────────

"""
    WidgetDialog(title, content, buttons; popup_id=:widget_dialog, <base kwargs>)

A **modal** dialog (Stage 3 Step 5): a centered card holding `title`, `content`
(a child widget or string), and a row of `buttons` (`WidgetButton`s), over a
translucent scrim. Opened as a window with `modal=true`, so `WindowManager` drops
input to every other window until it is dismissed. Dismissed by **Esc**, a
**backdrop click** (on the scrim outside the card), or a **button**: a button
click runs its action *and* closes the window named by `popup_id` in one
`CompoundOperation`. Build one with `WidgetMessageBox` / `WidgetInputDialog`, or
open it from a `WidgetButton`'s `dialog` field.
"""
@document struct WidgetDialog <: WidgetDocument
    title::Any
    content::Any
    buttons::CellVector
    popup_id::Symbol
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetDialog(title, content, buttons::Vector;
                     popup_id::Symbol=:widget_dialog,
                     visible::Bool=true,
                     margin=nothing, border=nothing, padding=nothing,
                     style=nothing, tooltip=nothing)
    WidgetDialog(Cell(title), Cell(content),
                 CellVector(Cell[Cell(b) for b in buttons]),
                 Cell(popup_id),
                 Cell(visible), Cell(margin), Cell(border), Cell(padding),
                 Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetDialog, f::Function) = (set_cell_computation!(getfield(w, :content), f); w)

"""
    WidgetMessageBox(title, message; buttons=["OK"], popup_id=:widget_dialog)

A `WidgetDialog` whose content is a `WidgetLabel(message)` and whose buttons are
plain closing `WidgetButton`s — the `QMessageBox` analogue. Each button is as
large as its label.
"""
function WidgetMessageBox(title, message; buttons=["OK"], popup_id::Symbol=:widget_dialog)
    btns = Any[WidgetButton(b) for b in buttons]
    WidgetDialog(title, WidgetLabel(message), btns; popup_id=popup_id)
end

"""
    WidgetInputDialog(title, prompt; value="", popup_id=:widget_dialog, theme=nothing)

A `WidgetDialog` whose content is a prompt label above a `WidgetText` field, with
Cancel / OK buttons — the `QInputDialog` analogue. (Editing the field needs the
text-widget projection, as for any `WidgetText`.) `theme` is the scaled widget
theme of the place that opens the dialog, or `nothing` for the default theme:
the field stands `line_gap` below the prompt, and each button is as large as
its label.
"""
function WidgetInputDialog(title, prompt; value="", popup_id::Symbol=:widget_dialog,
                           theme = nothing)
    content = VerticalLayout(Any[WidgetLabel(prompt), WidgetText(value)];
                             gap = _get_line_gap(theme))
    WidgetDialog(title, content, Any[WidgetButton("Cancel"), WidgetButton("OK")];
                 popup_id=popup_id)
end

# ── WidgetMenu ─────────────────────────────────────────────────────────────

"""
    WidgetMenu(elements; orientation = :vertical, highlighted = 0, minimum_width = nothing,
               <base kwargs>)

A menu containing a sequence of `WidgetMenuItem`s.

A vertical menu is as wide as its widest item, and at least `minimum_width`, its
insets included, when that is a number: a menu in a window of a fixed width fills
it, and a row lights across it.

A vertical menu answers the keys of a list: Down and Up light the next and the
previous enabled item, Home and End the first and the last, and Return chooses the
lit item as a click does. `highlighted` is the index in `elements` of the lit item,
or 0 for none. It is view state, so a key that moves it is no edit. A menu in a
popup gets these keys from the window under it, which keeps the focus (the window
manager gives a key to the open popup first), and an item that opens it as its
submenu opens it with no item lit.

A horizontal menu is a menu bar. While the menu of one of its names is open, a move
of the pointer onto another name that has a menu opens that menu in its place
(`SwitchPopupOperation`); with no menu of the bar open, a move opens nothing. The
open of a menu names its name as the opener (`RecordPopupOpenerOperation`), so a
Left or a Right that the open menu does not answer comes back to the bar, by a
route through that name, and opens the menu of the name before or after it.
"""
@document struct WidgetMenu <: WidgetDocument
    elements::CellVector = CellVector()
    orientation::Symbol = :vertical
    highlighted::Int = 0
    minimum_width::Union{Int, Nothing} = nothing
    visible::Bool = true
    margin::Union{Inset, Nothing} = nothing
    border::Union{Inset, Nothing} = nothing
    padding::Union{Inset, Nothing} = nothing
    style::Any = nothing
    tooltip::Any
end

function WidgetMenu(elements::Vector;
                    orientation::Symbol=:vertical,
                    highlighted::Integer=0,
                    minimum_width::Union{Integer, Nothing}=nothing,
                    visible::Bool=true,
                    margin=nothing, border=nothing, padding=nothing,
                    style=nothing, tooltip=nothing)
    WidgetMenu(CellVector(Cell[Cell(x) for x in elements]),
               Cell(orientation), Cell(Int(highlighted)),
               Cell(minimum_width === nothing ? nothing : Int(minimum_width)),
               Cell(visible), Cell(margin), Cell(border), Cell(padding),
               Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetMenu, f::Function) = (set_cell_computation!(getfield(w.elements, :elements), () -> Cell[Cell(x) for x in f()]); w)

# ── WidgetMenuItem ─────────────────────────────────────────────────────────

"""
    WidgetMenuItem(content; action=nothing, submenu=nothing, <base kwargs>)

A single item inside a `WidgetMenu` — a view of an [`Action`], exactly like
[`WidgetButton`](@ref). `action` is the command: an `Action` to bind a shared
one (the item shows its `label`/`icon`, follows its `enabled`, and a click
emits `InvokeActionOperation(action)` — so a menu item, a toolbar button, and a
keyboard shortcut can share one command), or a bare callable/nothing folded
with `content`/`icon` into a fresh `Action`; an `Action` may also be passed as
the positional `content`.
`submenu` is an optional `WidgetMenu` opened as a popup just below the item on
a left click; an item with a submenu opens it **instead of** running its
action, so the one item type serves a menu-bar entry, a nested submenu, and a
leaf command. A click on an enabled leaf item also closes the enclosing popup
(a no-op when the menu is rendered inline). A disabled item (or one bound to a
disabled command) is inert.
`operation` is the edit that the item makes on the part that a context menu
belongs to, relative to that part, or `nothing`. A click on an item that has one
answers [`EditMenuPartOperation`](@ref) in place of its action, and the context
menu window lifts it from the part through the readers around it, so a history
records it as an edit of the person.
`keys` are the keys that do what the item does, each a `GesturePattern` or a
text such as `"Delete"`. The item draws them at its right edge, quiet, so a
person learns them from the menu.
`command` is the [`Command`](@ref) that the item starts, or `nothing`. The item
names its command by its identity, and the context menu window, when it opens the
menu, routes the command to the part that the menu belongs to: the item then
holds the operation that the part makes of it, as an operation from the window,
and the keys that start the command in that part. An item whose command no part
does now is greyed. `WidgetMenuItem(; command)` shows the text of the command.
"""
@document struct WidgetMenuItem <: WidgetDocument
    action::Any
    gestures::Any
    submenu::Any
    operation::Any
    keys::Any
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
    command::Any
end

function WidgetMenuItem(content;
                        action=nothing,
                        gestures=GestureBinding[],
                        icon=nothing,
                        submenu=nothing,
                        operation=nothing,
                        keys=Any[],
                        visible::Bool=true,
                        enabled::Bool=true,
                        margin=nothing, border=nothing, padding=nothing,
                        style=nothing, tooltip=nothing, command=nothing)
    # See `WidgetButton`: `content` and `icon` are sugar that folds into the
    # item's `Action`.
    WidgetMenuItem(Cell(resolve_action(content, icon, action)), Cell(gestures), Cell(submenu), Cell(operation),
                   Cell(keys), Cell(visible), Cell(enabled), Cell(margin), Cell(border), Cell(padding),
                   Cell(style), Cell(tooltip), Cell(command))
end

WidgetMenuItem(; command::Command, keywords...) =
    WidgetMenuItem(describe_command(command); command, keywords...)

"""
    with_menu_item_command_answer(item, operation, keys; submenu = item.submenu) -> WidgetMenuItem

A copy of `item`, whose command a part answered with `operation` and whose command
the part starts with `keys`, both found when the menu opened, with `submenu`. An
item that names a command is greyed when `operation` is `nothing`, and keeps its
own keys when the part has none.
"""
with_menu_item_command_answer(item::WidgetMenuItem, operation, keys; submenu = item.submenu) =
    WidgetMenuItem(item.action; gestures = item.gestures, submenu, operation,
                   keys = isempty(keys) ? item.keys : keys, visible = item.visible,
                   enabled = item.enabled && (item.command === nothing || operation !== nothing),
                   margin = item.margin, border = item.border, padding = item.padding,
                   style = item.style, tooltip = item.tooltip, command = item.command)
get_instance_gesture_bindings(w::WidgetMenuItem) = w.gestures

# See the `WidgetButton` method: the label lives on the item's `Action`.
set_cell_computation!(w::WidgetMenuItem, f::Function) = (set_cell_computation!(getfield(w.action, :label), f); w)

# ── WidgetToolbarItem ──────────────────────────────────────────────────────

"""
    WidgetToolbarItem(content; action=nothing, icon=nothing, <base kwargs>)

One button of a `WidgetToolbar`: a view of an [`Action`], like
[`WidgetMenuItem`](@ref) and [`WidgetButton`](@ref), and made from `content`,
`icon` and `action` the same way. A menu item and a toolbar item bound to one
`Action` are two views of one command.

**It shows the icon of its action alone** when the action has one, and the
label when it has none. The label stays on the action, because it names the
command: an item with no tooltip of its own says the label as its tooltip, so
a button that shows only a picture still says what it does.

It is flat at rest. While the pointer is on it, it draws the surface and the
outline of a button, and while the left button is held down on it, a darker
surface. A left press on an enabled item invokes the action. A disabled item,
or one bound to a disabled action, is inert: it draws no surface and shows no
press.

`pressed` is transient pointer state, as on a [`WidgetButton`](@ref): it is
`true` while the left button is held down on the item, and the reader of the
item writes it.

An item that is not `focusable` is no stop of Tab, as a control of a row that the
pointer shows: the keys reach what it does in another way, such as a menu.

`command` is the [`Command`](@ref) that a press starts, or `nothing`. A press on an
item with a command answers [`RunCommandOperation`](@ref), so the part at the
selection does the command, as its key does.
"""
@document struct WidgetToolbarItem <: WidgetDocument
    action::Any
    gestures::Any
    visible::Bool
    enabled::Bool
    focusable::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    pressed::Bool
    tooltip::Any
    command::Any
end

function WidgetToolbarItem(content;
                           action=nothing,
                           gestures=GestureBinding[],
                           icon=nothing,
                           visible::Bool=true,
                           enabled::Bool=true,
                           focusable::Bool=true,
                           margin=nothing, border=nothing, padding=nothing,
                           style=nothing, tooltip=nothing, command=nothing)
    WidgetToolbarItem(Cell(resolve_action(content, icon, action)), Cell(gestures),
                      Cell(visible), Cell(enabled), Cell(focusable), Cell(margin), Cell(border), Cell(padding),
                      Cell(style), Cell(false), Cell(tooltip), Cell(command))
end
get_instance_gesture_bindings(w::WidgetToolbarItem) = w.gestures

# See the `WidgetButton` method: the label lives on the item's `Action`.
set_cell_computation!(w::WidgetToolbarItem, f::Function) = (set_cell_computation!(getfield(w.action, :label), f); w)

# ── WidgetComposite ────────────────────────────────────────────────────────

"""
    WidgetComposite(elements; position, child_width, child_height, <base kwargs>)

A container that holds child widgets in order, each at its own position.

Use it to group a few widgets that are placed by hand, each with a `position`
of its own. When a row, a column or a grid is wanted, a layout places its
children itself: `HorizontalLayout`, `VerticalLayout` or `GridLayout`.

A child fits its content, up to the edge of the composite. `child_width` and
`child_height` give all children another policy, such as `Fill`, which makes a
child reach the edge; a `LayoutConstraint` gives one child its own.

# Example

    open_pane!(WidgetComposite(Any[WidgetLabel("Delay"),
                                                          WidgetLabel("Throughput"; position = Point2D(0, 24))]);
               title = "Placed")

See also `WidgetCard`, which frames one thing with a title, and `VerticalLayout`.

For the assistant.
"""
@document struct WidgetComposite <: WidgetDocument
    position::Point2D
    elements::CellVector
    child_width::Any
    child_height::Any
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetComposite(elements::Vector; position::Point2D=Point2D(0, 0),
                         child_width::Union{Nothing,SizePolicy}=nothing,
                         child_height::Union{Nothing,SizePolicy}=nothing,
                         visible::Bool=true,
                         margin=nothing, border=nothing, padding=nothing,
                         style=nothing, tooltip=nothing)
    WidgetComposite(Cell(position), CellVector(Cell[Cell(x) for x in elements]),
                    Cell(child_width), Cell(child_height), Cell(visible), Cell(margin), Cell(border), Cell(padding),
                    Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetComposite, f::Function) = (set_cell_computation!(getfield(w.elements, :elements), () -> Cell[Cell(x) for x in f()]); w)

# ── WidgetToolbar ──────────────────────────────────────────────────────────

"""
    WidgetToolbar(elements; <base kwargs>)

A horizontal strip of tool items (buttons, labels, separators) placed
below the menu bar in a `WidgetShell`.
"""
@document struct WidgetToolbar <: WidgetDocument
    elements::CellVector = CellVector()
    visible::Bool = true
    margin::Union{Inset, Nothing} = nothing
    border::Union{Inset, Nothing} = nothing
    padding::Union{Inset, Nothing} = nothing
    style::Any = nothing
    tooltip::Any
end

function WidgetToolbar(elements::Vector;
                       visible::Bool=true,
                       margin=nothing, border=nothing, padding=nothing,
                       style=nothing, tooltip=nothing)
    WidgetToolbar(CellVector(Cell[Cell(x) for x in elements]),
                  Cell(visible), Cell(margin), Cell(border), Cell(padding),
                  Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetToolbar, f::Function) =
    (set_cell_computation!(getfield(w.elements, :elements), () -> Cell[Cell(x) for x in f()]); w)

"""
    make_pager_widget(; from, total, page, move, theme = nothing) -> HorizontalLayout

The strip that moves a WINDOW over a longer sequence: first, previous, next,
last, and a line saying where the reader is.

A `HorizontalLayout` and not a `WidgetToolbar`. A toolbar is a shell's BAND: it
allocates nothing on its main axis and is given a line of height by the shell
that holds it, so three of them stacked in a card draw on top of each other. A
layout measures its children, which is what stacking needs.

**It is here, once, because paging is not a property of any one table.** A log,
a packet list, a result set and a search result are all windows over something
longer, and each of them wanting its own four buttons is how four of them end up
behaving differently. This composes what already exists — a toolbar, four
buttons and a label — and adds no new document, no new projection and no new
row in any dispatch table.

It holds no state. The window belongs to whatever is being paged, which already
knows how many rows it has and which it is showing, and this asks:

- `from()` — the row the window starts at, counting from one;
- `total()` — how many rows exist behind it;
- `page` — how many one window holds;
- `move(row)` — what to do when the reader presses. Called with the row the
  window should start at, already clamped, and never called with the row it is
  already showing.

Both `from` and `total` are read as functions rather than taken as numbers, so
the label follows a sequence that grows while the reader watches it.

`theme` is the widget theme of the place that builds the strip, scaled or not,
or `nothing` for the default theme: the items stand `item_gap` apart, and each
button is as large as its label.
"""
function make_pager_widget(; from, total, page::Integer, move, theme = nothing)
    rows_a_page = max(1, Int(page))
    # The first row of the LAST window. A sequence shorter than one window has
    # exactly one, which starts at one.
    last_start() = max(1, total() - rows_a_page + 1)
    go(where) = () -> begin
        wanted = where === :first    ? 1 :
                 where === :previous ? from() - rows_a_page :
                 where === :next     ? from() + rows_a_page : last_start()
        landing = clamp(wanted, 1, last_start())
        landing == from() || move(landing)
        nothing
    end
    button(label, where) = WidgetButton(label; action = go(where))
    where_label = WidgetLabel("")
    set_cell_computation!(getfield(where_label, :content), () -> begin
        count = total()
        count <= 0 && return "empty"
        first_row = clamp(from(), 1, count)
        last_row = min(count, first_row + rows_a_page - 1)
        # A window that holds everything says so rather than counting to itself.
        first_row == 1 && last_row == count ? "$(count) rows" :
            "rows $(first_row)–$(last_row) of $(count)"
    end)
    HorizontalLayout(Any[button("|<", :first), button("<", :previous),
                         button(">", :next), button(">|", :last), where_label];
                     gap = _get_bar_item_gap(theme))
end

"""
    make_filter_bar_widget(; text, place, regex, apply, theme = nothing) -> HorizontalLayout

The strip a reader types a filter into: a text box, a place box, and a switch
that says whether the text is a regular expression.

Beside `make_pager_widget` and for the same reason. Narrowing a long list is not a
property of any one list — a log, a packet table, a module tree and a result set
all want it — and a filter each of them grew separately is a filter that means
something slightly different in each.

It holds no state either. The filter belongs to whatever is being filtered, and
this asks:

- `text()`, `place()`, `regex()` — what the filter says now;
- `apply(; text, place, regex)` — what to do when the reader presses find. It
  is called with all three so that a caller writes one filter rather than
  merging three edits.

What it does NOT do is decide what the terms mean. A place is a place to
whatever holds the records, and a regular expression is compiled by the thing
that runs it, once, rather than here per keystroke.

`theme` is the widget theme of the place that builds the strip, scaled or not,
or `nothing` for the default theme: the items stand `item_gap` apart, and each
button is as large as its label.
"""
function make_filter_bar_widget(; text, place, regex, apply, theme = nothing)
    # The boxes own what is typed into them. They are NOT derived from the
    # filter: a cell with a function behind it recomputes, and a box that
    # recomputed would erase the reader mid-word. So the filter seeds them once
    # and the reader owns them after that.
    text_box = WidgetText(text())
    place_box = WidgetText(place())
    regex_switch = WidgetToggle(".*"; pressed = regex(), tooltip = "Match the text as a regular expression.")
    # And the press is what says "now". Applying per keystroke would run a
    # filter over the whole history for every letter of a word — the reader
    # would pay for `pack`, `packe` and `packet` to learn about `packet`.
    press = WidgetButton("find";
                         action = () -> begin
                             apply(; text = string(text_box.content),
                                     place = string(place_box.content),
                                     regex = regex_switch.pressed)
                             nothing
                         end)
    HorizontalLayout(Any[WidgetLabel("find"), text_box,
                         WidgetLabel("in"), place_box,
                         regex_switch, press]; gap = _get_bar_item_gap(theme))
end

"""
    make_column_chooser_widget(; columns, is_shown, choose, theme = nothing) -> HorizontalLayout

Which columns a table shows: one checkbox per column, with the label of the
column, ticked when it is shown.

The third of the strips a long table wants, beside `make_pager_widget` and
`make_filter_bar_widget`, and here for the same reason — a table's columns are its
own, but *choosing* them is not.

- `columns` — what may be shown, as `(name, label)` pairs. The name is what the
  caller stores; the label is what the reader reads;
- `is_shown(name)` — whether it is shown now;
- `choose(name, shown)` — what to do when the reader presses one.

It does not decide what happens when every column is turned off. A table that
should keep one is the table that should say so, because which one is not a
question this can answer.

`theme` is the widget theme of the place that builds the strip, scaled or not,
or `nothing` for the default theme: the items stand `item_gap` apart, and each
button is as large as its label.
"""
function make_column_chooser_widget(; columns, is_shown, choose, theme = nothing)
    # A checkbox for each column, with the label of the column. The truth about
    # which columns are shown stays with whatever owns the columns: a box shows
    # what `is_shown` answers, and a press does not flip the box but asks
    # `choose`, through the gestures of the box. The whole strip is rebuilt when
    # the answer changes, which is what makes a tick follow a press.
    function make_box(name, label)
        ask = (document, event, _) -> InvokeActionOperation(Action(label;
            callback = () -> (choose(name, !is_shown(name)); nothing)))
        bind(pattern) = GestureBinding(pattern, ask; description = "Show or hide the column",
                                       domain = "widget")
        WidgetCheckbox(is_shown(name); label,
                       gestures = GestureBinding[bind(MouseClickPattern(:left; modifiers = Symbol[])),
                                                 bind(KeyPressPattern(' '; modifiers = Symbol[])),
                                                 bind(KeyPressPattern('\n'; modifiers = Symbol[]))])
    end
    bar = HorizontalLayout(Any[]; gap = _get_bar_item_gap(theme))
    set_cell_computation!(getfield(bar, :children), () -> Any[
        WidgetLabel("columns");
        [make_box(name, label) for (name, label) in columns]])
    bar
end


# ── WidgetStatusBar ──────────────────────────────────────────────────────────

"""
    WidgetStatusBar(segments; <base kwargs>)

A thin bottom band of status text `segments` (each stringified) — Qt's
`QStatusBar`. Non-interactive in v1. Place one on a `WidgetShell` via its
`status_bar` field; it is rendered below the content.
"""
@document struct WidgetStatusBar <: WidgetDocument
    elements::CellVector = CellVector()
    visible::Bool = true
    margin::Union{Inset, Nothing} = nothing
    border::Union{Inset, Nothing} = nothing
    padding::Union{Inset, Nothing} = nothing
    style::Any = nothing
    tooltip::Any
end

function WidgetStatusBar(segments::Vector;
                         visible::Bool=true,
                         margin=nothing, border=nothing, padding=nothing,
                         style=nothing, tooltip=nothing)
    # A segment given as a cell is kept as it is, so a band can say something
    # that follows the window: `Cell(@computation …)` re-derives when what it
    # read changes, where `Cell(value)` would freeze what it was given.
    WidgetStatusBar(CellVector(Cell[x isa Cell ? x : Cell(x) for x in segments]),
                    Cell(visible), Cell(margin), Cell(border), Cell(padding),
                    Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetStatusBar, f::Function) =
    (set_cell_computation!(getfield(w.elements, :elements), () -> Cell[Cell(x) for x in f()]); w)

# ── WidgetShell ────────────────────────────────────────────────────────────

"""
    WidgetShell(content; size, overlay, menu_bar,
                context_menu, <base kwargs>)

Top-level window shell..
"""
@document struct WidgetShell <: WidgetDocument
    content::Any
    size::Union{Point2D, Nothing}
    overlay::Union{WidgetTooltip, Nothing}
    menu_bar::Union{WidgetMenu, Nothing}
    toolbar::Union{WidgetToolbar, Nothing}
    context_menu::Union{WidgetMenu, Nothing}
    status_bar::Union{WidgetStatusBar, Nothing}
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetShell(content;
                     size=nothing,
                     overlay=nothing,
                     menu_bar=nothing,
                     toolbar=nothing,
                     context_menu=nothing,
                     status_bar=nothing,
                     visible::Bool=true,
                     margin=nothing, border=nothing, padding=nothing,
                     style=nothing, tooltip=nothing)
    WidgetShell(Cell(content), Cell(size),
                Cell(overlay), Cell(menu_bar), Cell(toolbar), Cell(context_menu),
                Cell(status_bar),
                Cell(visible), Cell(margin), Cell(border), Cell(padding),
                Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetShell, f::Function) = (set_cell_computation!(getfield(w, :content), f); w)

# ── WidgetTitlePane ────────────────────────────────────────────────────────

"""
    WidgetTitlePane(title, content; <base kwargs>)

A pane with a title bar over a content area.

Use it to put a title over one widget or document when the border and the
padding of a card are not wanted. `title` and `content` are strings or
documents.

# Example

    open_pane!(WidgetTitlePane("Delay", WidgetLabel("1.5 s")); title = "Delay")

See also `WidgetCard`, which adds a description and a footer, and `open_pane!`,
whose `title` names a tab.

For the assistant.
"""
@document struct WidgetTitlePane <: WidgetDocument
    title::Any
    content::Any
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetTitlePane(title, content;
                         visible::Bool=true,
                         margin=nothing, border=nothing, padding=nothing,
                         style=nothing, tooltip=nothing)
    WidgetTitlePane(Cell(title), Cell(content),
                    Cell(visible), Cell(margin), Cell(border), Cell(padding),
                    Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetTitlePane, f::Function) = (set_cell_computation!(getfield(w, :content), f); w)

# ── WidgetSplitPane ────────────────────────────────────────────────────────

"""
    WidgetSplitPane(orientation, elements; sizes, <base kwargs>)

A container that divides its area between its children along one axis, with a
splitter a person drags.

Use it to put two or more widgets side by side or one above the other and let
a person change how much each gets. `orientation` is `:horizontal` or
`:vertical`; `sizes` gives each child its first size in pixels. For a fixed
arrangement without a splitter, use `HorizontalLayout` or `VerticalLayout`; for
two documents in tabs of their own, use `show_layout` and the panes.

# Example

    table = WidgetTable(["run", "delay"], [[1, "1.5 s"], [2, "1.7 s"]])
    note = WidgetLabel("The delay grows with the load.")
    open_pane!(WidgetSplitPane(:horizontal, Any[table, note]; sizes = [400, 400]); title = "Split")

`active_splitter`, `drag_anchor` and `splitter_under_pointer` are **transient UI
state**. `splitter_under_pointer` is `0`, or `k` while the pointer is on the grab
area of the splitter after slot `k` (see `SetSplitterUnderPointerOperation`);
the print shows a band on that splitter after a short delay. `active_splitter`
and `drag_anchor` hold an in-progress splitter drag (see
`StartSplitterDragOperation`): `active_splitter`
is `0` when no drag is in progress, or `k` while the splitter after slot `k` is
being dragged; `drag_anchor` is `nothing` or a
`(coord, size_a, size_b)` named tuple recording the grab origin so each motion
resizes relative to it. `pinned` is a per-slot `Bool` vector marking slots whose
size was set by a drag — in the constrained layout regime those slots are laid
out at their `sizes` extent exactly (their layout weight is ignored) so a drag
sticks instead of being undone by weighted redistribution. They are not part of
the document's content and are not meant to be serialised.

See also `HorizontalLayout`, `VerticalLayout` and `WidgetTabbedPane`.

For the assistant.
"""
@document struct WidgetSplitPane <: WidgetDocument
    orientation::Symbol
    elements::CellVector
    sizes::CellVector
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    active_splitter::Int
    splitter_under_pointer::Int
    drag_anchor::Any
    pinned::CellVector
    tooltip::Any
end

function WidgetSplitPane(orientation::Symbol, elements::Vector;
                         sizes=nothing,
                         visible::Bool=true,
                         margin=nothing, border=nothing, padding=nothing,
                         style=nothing, tooltip=nothing)
    sizes_cv = sizes isa Vector ? CellVector(Cell[Cell(s) for s in sizes]) : CellVector()
    WidgetSplitPane(Cell(orientation), CellVector(Cell[Cell(x) for x in elements]), sizes_cv,
                    Cell(visible), Cell(margin), Cell(border), Cell(padding),
                    Cell(style), Cell(0), Cell(0), Cell(nothing), CellVector(), Cell(tooltip))
end

WidgetSplitPane(elements::Vector; kwargs...) =
    WidgetSplitPane(:horizontal, elements; kwargs...)

set_cell_computation!(w::WidgetSplitPane, f::Function) = (set_cell_computation!(getfield(w.elements, :elements), () -> Cell[Cell(x) for x in f()]); w)

# ── WidgetTabbedPane ───────────────────────────────────────────────────────

"""
    WidgetTabLabel(text; icon = nothing, icon_role = nothing, badges = Any[], tooltip = nothing)

The label of a tab that says more than a name: an icon before the text, badges
after it, and what the tab says when the pointer rests on it.

Use it as the `selector` of a [`WidgetTabPage`](@ref) when a tab must show a
state, such as a count of the tasks that finished. `icon` is the name of an
icon (a `Symbol`) or `nothing`; `icon_role` draws the icon in the text color of
a role, as a [`WidgetBadge`](@ref) names one, or in the color of the tab's text
when it is `nothing`; `badges` is a vector of `WidgetBadge`s; `tooltip` is a
string or a document. Each part takes a value, a cell that holds it, or a
function of no arguments that computes it, so a label follows what its function
reads with no write. The text is what a rename of the tab edits: a caret in it
is `selector.text{k}`.

# Example

    label = WidgetTabLabel("Fingerprint tests"; icon = :loader,
                           badges = Any[WidgetBadge("37/40"; role = :accent),
                                        WidgetBadge("2 failed"; role = :error)],
                           tooltip = "37 of 40 finished")
    open_pane!(WidgetTabbedPane(Any[WidgetTabPage(label, WidgetLabel("…"))]);
               title = "Tasks")

A label with a text only draws as a plain string selector draws.
"""
@document struct WidgetTabLabel <: WidgetDocument
    text::Any
    icon::Any
    icon_role::Any
    badges::Any
    tooltip::Any
end
WidgetTabLabel(text; icon = nothing, icon_role = nothing, badges = Any[], tooltip = nothing) =
    WidgetTabLabel(_make_shown_cell(text), _make_value_cell(icon), _make_value_cell(icon_role),
                   _make_value_cell(badges), _make_value_cell(tooltip), Cell(nothing))

# The text of a tab's selector: the text of a label, else the selector as a string.
_get_tab_selector_text(selector::WidgetTabLabel) = string(selector.text)
_get_tab_selector_text(selector) = string(selector)

# A single tab page: the tab `selector`, its content `element`, and an optional
# `icon`. The selector is a string, or a
# `WidgetTabLabel` whose own icon wins over `icon`. A page is a Document, so the
# selection chain descends Document→Document through a tabbed pane: the in-place
# selection sync (`replace_selection!`) reaches the leaf and leaves the routing
# ancestors untouched, and a caret move inside a tab does not re-point the
# pane's active tab.
#
# `close` is the close button of the tab, a toolbar button that the strip of a
# `closable` pane draws at the right end of the header. The page carries it, so the
# button stays with its tab when the tab moves.
@document struct WidgetTabPage <: WidgetDocument
    selector::Any
    element::Any
    icon::Any = nothing
    tooltip::Any = nothing
    close::Any = _make_tab_close_button()
end

# The close button of a tab: the icon alone, with no padding, so the tab is as
# wide as its name and its icon need. It is no stop of Tab, because a key closes
# the tab in another way.
_make_tab_close_button() =
    WidgetToolbarItem("Close"; icon = :close, padding = Inset(0, 0, 0, 0), focusable = false)

# `WidgetTabPage(selector, element)` and `(selector, element, icon)` are Rule Y
# constructors: `icon` and `selection` are the trailing defaulted run.

# Wrap a caller's tab entry — a `(selector, element)` or `(selector, element, icon)`
# tuple, or an already-built `WidgetTabPage` — into a `WidgetTabPage`.
_as_tab_page(p::WidgetTabPage) = p
_as_tab_page(p::Tuple) = WidgetTabPage(p[1], p[2], length(p) >= 3 ? p[3] : nothing)

"""
    WidgetTabbedPane(selector_element_pairs; closable, new_tab, <base kwargs>)

A container with a tab strip: one child is shown, and a click on a tab shows
another.

Use it to put several widgets in one place when a person needs one at a time.
`selector_element_pairs` is a `Vector` of `(selector, element)` or
`(selector, element, icon)` tuples, and the selector is the tab's label. The
window already gives each document a tab of its own through `open_pane!`, so
this is for tabs inside a widget.

# Example

    table = WidgetTable(["run", "delay"], [[1, "1.5 s"], [2, "1.7 s"]])
    note = WidgetLabel("The delay grows with the load.")
    open_pane!(WidgetTabbedPane(Any[("Table", table), ("Note", note)]); title = "Results")

Each pair is wrapped in a [`WidgetTabPage`](@ref). `closable` gives every tab a
close button, and a middle click on a tab closes it too. The close button is a
[`WidgetToolbarItem`](@ref): flat at rest, and the surface of a button while the
pointer is on it. The open tab always shows its close button. Another tab shows
it only while the pointer is on that tab, and keeps its space while it is
hidden, so no tab changes its width.
`new_tab` draws a new-tab button after the last tab, and `draggable` makes
a button down on a tab a grab. All three are off by default, and none of them
decides what the gesture *means*: the strip answers with
[`CloseTabOperation`](@ref) / [`OpenTabOperation`](@ref) /
[`DragTabOperation`](@ref), and the projection that owns the tabs decides. During
the drag of a tab, the strip of a `draggable` pane answers the pointer over it
with [`DropTabOperation`](@ref), the place between two tabs, and draws a line at
`drop_place` when the projection that owns the tabs writes one.

In a slot that is narrower than its tabs, the long names shrink so that the tabs
fit, and a cut name ends with "…". When the names at their least width still do
not fit, a menu button at the right end of the strip lists all tabs, and a click
on an item opens its tab. The strip scrolls with the wheel, and shows the open tab.

See also `WidgetAccordion` for sections in a column, and `WidgetSplitPane` for
children shown at once.

For the assistant.
"""
@document struct WidgetTabbedPane <: WidgetDocument
    selector_element_pairs::CellVector = CellVector()
    visible::Bool = true
    margin::Union{Inset, Nothing} = nothing
    border::Union{Inset, Nothing} = nothing
    padding::Union{Inset, Nothing} = nothing
    style::Any = nothing
    tab_scroll::Int = 0
    scrolled_tab::Int = 0
    closable::Bool = false
    new_tab::Bool = false
    draggable::Bool = false
    drop_place::Union{Int,Nothing} = nothing
    tooltip::Any
end

# `tab_scroll` is transient view state (like `WidgetScrollPane.scroll_position`): a
# horizontal pixel offset (≥0) that scrolls the tab strip when it is wider than the
# pane, so overflow tabs stay reachable. 0 ⇒ no scroll. The strip moves by the least
# amount that shows the open tab, except while the open tab is `scrolled_tab`, the tab
# that was open at the last turn of the wheel over the strip (0 for none): then the
# strip stays where the wheel put it. Both are view state.
#
# `drop_place` is view state too: the place in the strip where a tab that a drag
# carries would land, `1` before the first tab to `n + 1` after the last, or
# `nothing`. The strip draws a line at that place. The projection that owns the tabs
# writes it, because the strip only reports the place (`DropTabOperation`).
function WidgetTabbedPane(selector_element_pairs::Vector;
                          visible::Bool=true,
                          margin=nothing, border=nothing, padding=nothing,
                          style=nothing,
                          tab_scroll::Integer=0,
                          closable::Bool=false,
                          new_tab::Bool=false,
                          draggable::Bool=false, tooltip=nothing)
    WidgetTabbedPane(CellVector(Cell[Cell(_as_tab_page(p)) for p in selector_element_pairs]),
                     Cell(visible), Cell(margin), Cell(border), Cell(padding),
                     Cell(style),
                     Cell(Int(tab_scroll)), Cell(0),
                     Cell(closable), Cell(new_tab), Cell(draggable), Cell(nothing),
                     Cell(tooltip), Cell(nothing))
end

# Wire the tabs reactively: `f()` returns the same shape the positional constructor
# takes — `(selector, element)` / `(selector, element, icon)` tuples or `WidgetTabPage`s
# — each wrapped via `_as_tab_page` (so it stays consistent with the eager ctor above,
# which the reader relies on: `selector_element_pairs[i]` is always a `WidgetTabPage`).
set_cell_computation!(w::WidgetTabbedPane, f::Function) = (set_cell_computation!(getfield(w.selector_element_pairs, :elements), () -> Cell[Cell(_as_tab_page(x)) for x in f()]); w)

# ── WidgetScrollPane ───────────────────────────────────────────────────────

"""
    WidgetScrollPane(content; position, size, grows = (width = false, height = false),
                     scroll_position, follow_end, is_selection_revealed = false,
                     vertical_scroll_bar = :auto, horizontal_scroll_bar = :auto,
                     <base kwargs>)

A viewport a person scrolls over content that is taller or wider than its
space.

`grows` says for each axis whether the content fits the view or grows past it.
On an axis that fits, the content gets the view as its exact extent: a text
wraps there, and a part that can scroll stops there. On an axis that grows, the
content gets the view as its minimum and no maximum: a part that fills takes at
least the view, a part that can scroll takes its content, and the pane scrolls
the content. On both, the content gets the view as its visible extent
(`get_visible_height`). A page grows on its height: `grows = (width = false,
height = true)`. A content that is larger than the view scrolls on an axis of
either kind.

The pane draws a scroll bar on each axis over the content, at the inner edge of
its border, and the bar takes no space. A bar shows nothing at rest. It shows
while the pointer is on it or its thumb is dragged, and its thumb shows for a
second after a scroll. Then the thumb fades out. Each of `vertical_scroll_bar` and
`horizontal_scroll_bar` is `:auto`, `nothing` or a `WidgetScrollBar`:

- `:auto`: the pane makes the bar from the extents of its content and its view,
  and shows it while the content is larger than the view. A list that runs
  along the axis has no extent, and gets no bar.
- `nothing`: no bar on that axis. The wheel still scrolls it.
- a `WidgetScrollBar`: the pane draws that bar at its edge while its thumb is
  shorter than its track, and computes nothing. The maker of the bar sets its
  `value` and `thumb_size`, and turns a write of its `value` into a scroll.

`wheel_run` is view state: the last notch of a run of the wheel, as
`(time, direction, distance)`, or `nothing`. A fast run of notches scrolls more
at each notch, and the pane reads the run to know how much.

`at_natural_size` is view state too, `false` by default. The place gives the
width and the height of the view, and the content follows them: a picture shrinks
to fit, a text wraps, a layout shares the width. While `at_natural_size` is
`true`, the pane gives its content no limit on either axis, as an axis that grows
does, so the content takes its natural size and the pane scrolls it. Ctrl+1 sets
it, and Ctrl+0 clears it, when the content reads neither key. Each pane keeps its
own choice, and `grows` stays the rule of the pane when the choice is off. A
history does not record the choice, and a save does not write it.

Use it to show a long table or a long text inside a bounded `size`. With
`follow_end = true` the pane keeps the end of its content in view as content is
added, which is what a log or a transcript wants.

`follow_end` is `true` while a pane that follows its end shows the end, `false`
while such a pane is scrolled away from its end, and `nothing` for a pane that
never follows its end, which is the default. A turn of the wheel or a drag of a
bar changes it between `true` and `false`, and never from `nothing`, so the
content of a pane such as a table or a graph can grow under a view at its end and
the view stays where it is.

# Example

    table = WidgetTable(["run", "delay"], [[n, "1.5 s"] for n in 1:100])
    open_pane!(WidgetScrollPane(table; size = Point2D(600, 300)); title = "Runs")

With `follow_end=true` the pane sticks to the *bottom* of its content — newly
appended content (e.g. streaming chat turns) stays in view instead of scrolling
below the fold — ignoring `scroll_position` on the vertical axis.

`follow_end` may be a cell instead of a value, and the pane then uses that very
cell. A document that owns whether its view follows its end passes its own
field's cell: a scroll that leaves the end writes it, and the document's owner
writes it back to bring the end into view.

`scroll_position` may be a cell too, and a scroll then writes that cell. A
projection that makes a new pane at each print passes the cell of a field of
its document, so the pane keeps its place across the prints.

With `is_selection_revealed = true` the pane shows the selection of its content
when it starts: while the pane holds the scroll position that it starts with, it
scrolls so that the selected part shows in the middle of its view. A part that
the content draws later, such as a line of a text that a read fills, shows when
it comes. The first scroll of a person starts from that offset and writes a new
position, and the pane then stays where the person puts it. `revealed_position`
is the position that the pane starts with, or `nothing` for a pane that does not
show its selection when it starts.

See also `WidgetCard`, whose `height` bounds a body that scrolls.

For the assistant.
"""
@document struct WidgetScrollPane <: WidgetDocument
    content::Any
    position::Union{Point2D, Nothing}
    size::Union{Point2D, Nothing}
    grows::NamedTuple{(:width, :height), Tuple{Bool, Bool}}
    scroll_position::Point2D
    follow_end::Union{Bool,Nothing}
    wheel_run::Any               # view state: the last notch of a run of the wheel, or nothing
    at_natural_size::Bool        # view state: the content has no limit on either axis
    revealed_position::Union{Point2D,Nothing} # the position that the pane starts with to show the selection, or nothing
    vertical_scroll_bar::Any     # :auto, nothing, or the WidgetScrollBar of a maker
    horizontal_scroll_bar::Any   # :auto, nothing, or the WidgetScrollBar of a maker
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetScrollPane(content;
                          position=nothing,
                          size=nothing,
                          grows::NamedTuple=(width = false, height = false),
                          scroll_position::Union{Point2D,AbstractCell}=Point2D(0, 0),
                          follow_end::Union{Bool,Nothing,AbstractCell}=nothing,
                          is_selection_revealed::Bool=false,
                          vertical_scroll_bar=:auto, horizontal_scroll_bar=:auto,
                          visible::Bool=true,
                          margin=nothing, border=nothing, padding=nothing,
                          style=nothing, tooltip=nothing)
    scroll_cell = scroll_position isa AbstractCell ? scroll_position : Cell(scroll_position)
    WidgetScrollPane(Cell(content),
                     Cell(position), Cell(size), Cell(_make_pane_grows(grows)), scroll_cell,
                     follow_end isa AbstractCell ? follow_end : Cell(follow_end), Cell(nothing),
                     Cell(false), Cell(is_selection_revealed ? scroll_cell[] : nothing),
                     Cell(vertical_scroll_bar), Cell(horizontal_scroll_bar),
                     Cell(visible), Cell(margin), Cell(border), Cell(padding),
                     Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetScrollPane, f::Function) = (set_cell_computation!(getfield(w, :content), f); w)

# The `grows` of a pane: whether its content grows past the view on each axis.
_make_pane_grows(grows::NamedTuple) =
    (width = Bool(get(grows, :width, false)), height = Bool(get(grows, :height, false)))

# The `grows` of a pane whose content fits the view on both axes.
const _PANE_FITS = (width = false, height = false)

# ── WidgetTransformPane ──────────────────────────────────────────────────────

"""
    WidgetTransformPane(content; transform, position, size = Point2D(0, 0),
                        grows = (width = false, height = false), <base kwargs>)

A pane that applies a 2-D affine [`AffineTransform`](@ref) to its `content` —
the unification of scrolling (a pure translation) and zooming (a pure scale).
The pane projects to a clipping `GraphicsViewport` whose `transform` carries the
matrix, so content is magnified/panned inside a fixed on-screen box.

`size` is the authored size of the pane; `Point2D(0, 0)` authors none, so the pane
takes the slot that its parent gives.

`transform` is **transient view state** (like `WidgetScrollPane.scroll_position`)
— it is not serialised. It defaults to `affine_identity`. Gestures edit it via a
single-field `ReplaceReferencedValueOperation(pane, "transform", M')`: Ctrl+wheel zooms
about the cursor, a plain wheel pans, and Ctrl+0 resets to the identity. Only the
translate+scale subset is rendered today; rotation/shear is future work.

`wheel_run` is view state, as on a `WidgetScrollPane`: the last notch of a run of
the wheel, so a fast run pans more at each notch.

`grows` says for each axis whether the content fits the view or grows past it,
as on a `WidgetScrollPane`.

Use it to let the person zoom and pan a picture or a drawing that does not scroll
on its own. A tab holds the `content` of the pane, so a picture file in a zoom tab
follows its file.

# Example

    picture_1 = open_file_document!("media/throughput.png")
    zoom_tab_1 = open_pane!(WidgetTransformPane(picture_1); title = "Throughput")
    show_pane!(zoom_tab_1)

See also `open_pane!` and `ImageFile`.

For the assistant.
"""
@document struct WidgetTransformPane <: WidgetDocument
    content::Any
    position::Union{Point2D, Nothing}
    size::Point2D
    grows::NamedTuple{(:width, :height), Tuple{Bool, Bool}}
    transform::AffineTransform
    wheel_run::Any               # view state: the last notch of a run of the wheel, or nothing
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetTransformPane(content;
                            transform::AffineTransform=affine_identity,
                            position=nothing,
                            size=Point2D(0, 0),
                            grows::NamedTuple=(width = false, height = false),
                            visible::Bool=true,
                            margin=nothing, border=nothing, padding=nothing,
                            style=nothing, tooltip=nothing)
    WidgetTransformPane(Cell(content),
                        Cell(position), Cell(size), Cell(_make_pane_grows(grows)), Cell(transform), Cell(nothing),
                        Cell(visible), Cell(margin), Cell(border), Cell(padding),
                        Cell(style), Cell(tooltip), Cell(nothing))
end

set_cell_computation!(w::WidgetTransformPane, f::Function) = (set_cell_computation!(getfield(w, :content), f); w)

# ── WidgetScrollBar ────────────────────────────────────────────────────────

"""
    WidgetScrollBar(orientation; value, thumb_size, position, size, <base kwargs>)

A scroll bar. `orientation` is `:horizontal` or `:vertical`. `value`, from 0
to 1, is the place of the view in the content, and `thumb_size`, from 0 to 1,
is the part of the content that the view shows.

The bar shows nothing at rest, so it hides no content. It shows while the
pointer is on it or its thumb is dragged. Its thumb also shows for a second after
a scroll, which is a change of `value` that keeps `thumb_size`. Then the thumb
fades out.

A press on the track moves the value one page toward the pointer, and
Shift and a press put the middle of the thumb under the pointer. A press on the
thumb starts a drag that keeps the point where the pointer took the thumb;
Escape during the drag puts back the value of the press. One page is
`thumb_size / (1 - thumb_size)` in units of the value.

A `WidgetScrollPane`, a `WidgetList`, a `WidgetTree` and a `WidgetTable` draw
their own bars. Give one of them a bar of your own when only you know where the
view is, as the owner of a list that the widget walks from its head: set its
`value` and `thumb_size`, and turn a write of its `value` into a scroll.
"""
@document struct WidgetScrollBar <: WidgetDocument
    orientation::Symbol
    value::Float64
    thumb_size::Float64
    thumb_drag::Any      # view state: the drag of the thumb that is on, `(along, value, travel)` at the press, or nothing
    position::Union{Point2D, Nothing}
    size::Union{Point2D, Nothing}
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

function WidgetScrollBar(orientation::Symbol;
                         value::Float64=0.0,
                         thumb_size::Float64=0.2,
                         position=nothing,
                         size=nothing,
                         visible::Bool=true,
                         margin=nothing, border=nothing, padding=nothing,
                         style=nothing, tooltip=nothing)
    WidgetScrollBar(Cell(orientation), Cell(value), Cell(thumb_size), Cell(nothing),
                    Cell(position), Cell(size),
                    Cell(visible), Cell(margin), Cell(border), Cell(padding),
                    Cell(style), Cell(tooltip), Cell(nothing))
end

"""
    compute_scroll_bar_value(top_row, count, visible) -> Float64

The value of a vertical [`WidgetScrollBar`](@ref) beside a list of `count`
rows that shows `visible` of them, with the row `top_row` at the top: the place
of the top row among the rows that do not fit, from 0 at the first row to 1
where the last row shows at the bottom, and 0 when every row fits.

Use it in a projection that owns the anchor of a list table, so the bar shows
where the table is. See also [`compute_scroll_bar_top_row`](@ref).
"""
function compute_scroll_bar_value(top_row::Integer, count::Integer, visible::Integer)
    room = count - visible
    room <= 0 && return 0.0
    clamp((top_row - 1) / room, 0.0, 1.0)
end

"""
    compute_scroll_bar_top_row(value, count, visible) -> Int

The row that the value `value` of a vertical [`WidgetScrollBar`](@ref) puts at
the top of a list of `count` rows that shows `visible` of them: the inverse of
[`compute_scroll_bar_value`](@ref). A projection makes a write of the value a
jump to that row.
"""
compute_scroll_bar_top_row(value::Real, count::Integer, visible::Integer) =
    1 + round(Int, clamp(Float64(value), 0.0, 1.0) * max(0, count - visible))

# ════════════════════════════════════════════════════════════════════════════
# Extension widgets (printer-only for now; readers are no-ops)
#
# These carry only the fields they need plus `visible` and `selection` — colors,
# radius and spacing all come from the WidgetTheme at render time, so they don't
# replicate the box-model fields of the older widgets.
# ════════════════════════════════════════════════════════════════════════════

# ── WidgetBadge ─────────────────────────────────────────────────────────────

"""
    WidgetBadge(content; position, variant=:default, role=nothing, <base kwargs>)

A small pill with one word: a status.

Use it to mark a state beside a title or in a row: "running", "failed",
"done", or a count such as `37/40`. `variant` sets its color, one of
`:default`, `:secondary`, `:destructive` and `:outline`. `role` gives it the
colors of a status instead, one of `:success`, `:warning`, `:error`, `:info`
and `:accent`: the surface of the role behind the text of the role. A role wins
over the colors of the variant. `content` takes a function of no arguments too,
and the badge then follows what the function reads.

# Example

    open_pane!(HorizontalLayout(Any[WidgetLabel("TandemQueue"),
                                            WidgetBadge("running"),
                                            WidgetBadge("2 failed"; role = :error)]; gap = 8);
               title = "Status")

The same badge is drawn by every widget that holds badges, such as the label of
a tab ([`WidgetTabLabel`](@ref)).

See also `WidgetAlert` for a message with a title, and `WidgetLabel`.

For the assistant.
"""
@document struct WidgetBadge <: WidgetDocument
    position::Point2D
    content::Any
    variant::Symbol
    role::Any
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetBadge(content; position::Point2D=Point2D(0, 0), variant::Symbol=:default, role=nothing,
            visible::Bool=true, margin=nothing, border=nothing, padding=nothing, style=nothing,
            tooltip=nothing) =
    WidgetBadge(Cell(position), _make_shown_cell(content), Cell(variant), Cell(role), Cell(visible),
               Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetIcon ──────────────────────────────────────────────────────────────

"""
    WidgetIconMark(content; role = nothing)

A mark at a corner of a [`WidgetIcon`](@ref): `content` is a Lucide glyph as a
`Symbol`, or a count as an `Int`, and `role` its color, one of `:success`,
`:warning`, `:error`, `:info` and `:accent`, or `nothing` for the color of the
icon.

Use it to show a fact at a corner of an icon, such as unsaved edits or the count
of what waits for the person.

# Example

    WidgetIconMark(2; role = :warning)

See also `WidgetIcon`.
"""
@document struct WidgetIconMark <: WidgetDocument
    content::Any
    role::Any
    tooltip::Any = nothing
end

WidgetIconMark(content; role = nothing) = WidgetIconMark(content, role)

"""
    WidgetIcon(name; role = nothing, top_left = nothing, top_right = nothing,
               bottom_left = nothing, bottom_right = nothing, size = 0)

An icon with its decoration: the Lucide glyph `name`, tinted in `role`, one of
`:success`, `:warning`, `:error`, `:info` and `:accent`, or `nothing` for the
color of its place, and a [`WidgetIconMark`](@ref) or `nothing` at each corner.
A row of a tree, a tab and a toolbar button draw it the same way: each mark is a
glyph or a count, smaller than the icon, half outside its box, on a disc of the
color behind it. A plain `Symbol` names an icon with no decoration.

Use it to show the state of a thing on its icon, as the decoration of a document
says it. It also stands on its own in any layout, as tall as a line of the label
font, or `size` pixels when `size` is above 0; a toolbar item that shows it as
its action takes the same size, so a mark can be pressed.

# Example

    WidgetIcon(:file; bottom_right = WidgetIconMark(:dot))

See also `WidgetIconMark` and `make_decoration_icon`.
"""
@document struct WidgetIcon <: WidgetDocument
    name::Any
    role::Any
    top_left::Any
    top_right::Any
    bottom_left::Any
    bottom_right::Any
    size::Int
    tooltip::Any = nothing
end

WidgetIcon(name::Symbol; role = nothing, top_left = nothing, top_right = nothing, bottom_left = nothing,
           bottom_right = nothing, size::Integer = 0) =
    WidgetIcon(name, role, top_left, top_right, bottom_left, bottom_right, Int(size))

# ── WidgetSeparator ─────────────────────────────────────────────────────────

"""
    WidgetSeparator(; position, orientation=:horizontal, length=200, <base kwargs>)

A thin rule that divides two parts.

Use it to put a line between two groups in a column or a row. `orientation` is
`:horizontal` or `:vertical`, and `length` is its extent in pixels.

# Example

    open_pane!(VerticalLayout(Any[WidgetLabel("Runs"),
                                          WidgetSeparator(; length = 300),
                                          WidgetLabel("Results")]; gap = 8);
               title = "Divided")

See also `WidgetCard`, which frames a group instead of dividing two.

For the assistant.
"""
@document struct WidgetSeparator <: WidgetDocument
    position::Point2D
    orientation::Symbol
    length::Int
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetSeparator(; position::Point2D=Point2D(0, 0), orientation::Symbol=:horizontal,
                length::Integer=200, visible::Bool=true,
                margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetSeparator(Cell(position), Cell(orientation), Cell(Int(length)), Cell(visible),
                    Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetCard ──────────────────────────────────────────────────────────────

"""
    WidgetCard(; position, title, description, content, footer, width=0, collapsed=false,
               variant=:card, collapsible=false, <base kwargs>)

A surface with a title, a description, a content body and a footer, stacked
from top to bottom; each part is optional.

Use it to frame one thing with a title: a table, a plot, a form, a note. The
`content` is any widget or document, and `width` in pixels bounds it. A card
folds to its title when `collapsible` is `true`, and `variant` says how loud its
surface is.

# Example

    table = WidgetTable(["run", "delay"], [[1, "1.5 s"], [2, "1.7 s"]])
    open_pane!(WidgetCard(; title = "Delay", content = table, width = 600); title = "Delay")

`collapsed` is transient view state (like `WidgetScrollPane.scroll_position`): a
click on the chevron of a collapsible card emits `ToggleCollapseOperation(card)`,
whose default handler flips this cell. A collapsed card draws its header and
nothing else.

`collapsible` says that the card shows its fold state: the renderer draws a
chevron before the title, pointing down when the card is open and right when it
is collapsed, and the chevron is the fold target. A click on the title is a click
on the title. The chevron takes a column of its own, as tall as the title, and
the title, the body and the footer all start past it, so the body lines up under
the title's word. A card that folds without saying so is a card a person can not
read, so a card that is not collapsible does not fold from a click. The
chevron's column is as tall as the header row that the card drew, whatever the
title is. A producer whose fold state lives elsewhere — a domain node's flag —
makes `collapsed` a computed cell that reads it.

`title` is a `String`, a `PrimitiveString` or any other document, and each draws
as follows:

| title | style | a press with Alt |
| --- | --- | --- |
| a `String` | the title style of the card | selects the field `title` of the card as a part, and the selected title draws the band of a selected part |
| a `PrimitiveString` | the title style of the card, which the card gives to the print of the title only, so the content, the description and the footer keep theirs | selects the `PrimitiveString` |
| a `WidgetLabel` or any other document | its own | selects that document |

A `PrimitiveString` title is a document, so its caret and its edits work through
its own printer, and a live title is a `PrimitiveString` whose value is a
computed cell.

`padding` is the card's own padding: an `Inset` with a number of pixels per
side. `nothing`, the default, means the theme's. A `:plain` card with
`padding = Inset(0, 0, 0, 0)` draws nothing and occupies nothing beyond its
content, and one with `padding = Inset(0, 0, 12, 0)` is indented by 12 pixels
and nothing else, which is what a section inside another card needs.

`variant` says how loud the surface is. The card keeps its shape, its padding
and its header in every variant — only the panel behind them changes:

| variant | fill | border |
| --- | --- | --- |
| `:card` | the theme's card color | the theme's border |
| `:tinted` | a neutral between the theme's muted color and its background | the theme's border |
| `:muted` | the theme's muted color | none |
| `:plain` | none | none |
| `:row` | none at rest, the hover layer under the pointer, the selection band while the selection is inside it | none |

A `:row` card is a row of a list that a builder makes of widgets, such as a row
of an outline: it lights while the pointer is on it and tints while the caret
is in it, and both colours follow its `mouse_target` and its `selection`, so a
light draws the band again and builds nothing. A part inside it that shows only
then, such as the menu of the row, reads the same two cells
(`get_mouse_target(card)`, `get_selection(card)`).

`gestures` are the bindings of the card itself. A right click and a dwell on the
card read them after its content, and a key that its content does not take
reads them while the selection is in the card, so a row can open its menu. A
plain left click that nothing inside the card uses reads them too, before the
card takes the click as a solid surface.

A quiet variant is for a surface that groups without announcing itself — the
panel that names a block of code, where a border of its own would be noise
inside the surface that already holds it. It is still a card, so it still folds
from its chevron, and the collapse reader does not care which variant drew it.

`:tinted` and `:muted` differ so that one can sit INSIDE the other and still be
seen. A transcript nests them: the bubble of the person who spoke is tinted, and
the panel around a block of code inside that bubble is muted. Two quiet surfaces
that shared a color would draw one shape.

See also `WidgetTitlePane` for a title bar alone, `WidgetAccordion` for several
folding sections, and `VerticalLayout` to stack cards.

For the assistant.
"""
@document struct WidgetCard <: WidgetDocument
    position::Point2D
    title::Any
    description::Any
    content::Any
    footer::Any
    width::Int
    height::Int
    visible::Bool
    collapsed::Bool
    variant::Symbol
    collapsible::Bool
    gestures::Any
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

"""
    WidgetCard(; position, title, description, content, footer, width=0, height=0, ...)

`height = 0` (the default) is **content-tall**: the card wraps whatever its
content measures, and its content is laid out with no height allocation. A
positive `height` makes the card **fixed**: it is exactly that tall regardless of
its content, and the content is given the remaining interior height to fill.

Fixed height is what lets a scrolling body work — a `WidgetScrollPane` (or any
widget that wants an allocation to scroll within) needs a bounded height to
scroll *inside*; in the content-tall mode there is nothing to scroll against, so
tall content simply extends past the card.
"""
WidgetCard(; position::Point2D=Point2D(0, 0), title=nothing, description=nothing, content=nothing,
           footer=nothing, width::Integer=0, height::Integer=0,
           visible::Bool=true, collapsed::Bool=false, variant::Symbol=:card,
           collapsible::Bool=false, gestures=GestureBinding[], margin=nothing, border=nothing,
           padding=nothing, style=nothing, tooltip=nothing) =
    WidgetCard(Cell(position), Cell(title), Cell(description), Cell(content),
               Cell(footer), Cell(Int(width)), Cell(Int(height)),
               Cell(visible), Cell(collapsed), Cell(variant),
               Cell(collapsible), Cell(gestures), Cell(margin), Cell(border), Cell(padding), Cell(style),
               Cell(tooltip), Cell(nothing))

# The bindings of the card itself, such as the menu of a row on a right click.
get_instance_gesture_bindings(w::WidgetCard) = w.gestures

# ── FindBarView ─────────────────────────────────────────────────────────────

"""
    FindBarView(; bar, content, overlaid = false)

A content with the bar that finds in it, above the content or over it.

Use it to give a text a find bar or a filter bar. `content` is the document that
the bar works on, and `bar` is the bar that the caller builds, such as a
collapsible `WidgetCard` that holds a form of the fields of the content.

The bar has three states, each on its own, and all three are view state, so
undo keeps no step for them:

- shown or hidden: `visible` of the bar;
- expanded or collapsed: `collapsed` of the bar, which its chevron changes;
- above the content or over it: `overlaid` of the view, which a button beside
  the bar changes.

Ctrl+F shows and expands the bar and puts the caret in it. Escape, with the
caret in the bar, hides the bar and puts the caret back in the content. The view
keeps the caret of the side that the caret leaves, so each key puts the caret
back where it was.

# Example

    text = HighlightedText(text = block, pattern = "dolor")
    bar = WidgetCard(; title = "Find", collapsible = true,
                     content = FormLayout([(WidgetLabel("Find"), ObjectField(text, "pattern"))]))
    FindBarView(; bar, content = text)

See also `FindBarViewToWidget`, which draws it.
"""
@document struct FindBarView
    bar::Any
    content::Any
    overlaid::Bool = false
end

# ── WidgetSwitch ────────────────────────────────────────────────────────────

"""
    WidgetSwitch(; label, position, checked=false, duration=0)

An on/off switch, drawn as a knob on a track.

Use it to let a person turn a setting on or off where a checkbox would look
small: a live update, a dark theme. `checked` is the state, and a click flips
it. `label`, a string or `nothing`, says what it means: the switch draws it
after the track, at the label gap of the theme, and a click on it flips the
switch too. A form that puts its labels in a column of their own gives none.

# Example

    open_pane!(WidgetSwitch(; checked = true, label = "Live update"); title = "Setting")

The knob snaps to its new position. `duration`, `anim_from` and `anim_t0` hold
the state of a slide of the knob, but `WidgetSwitchToGraphicsCanvas` draws no
slide: a slide needs a start time on the editor's clock, and the reader of the
switch has no context that reaches that clock.

See also `WidgetCheckbox` and `WidgetToggleGroup`.

For the assistant.
"""
@document struct WidgetSwitch <: WidgetDocument
    position::Point2D
    checked::Union{Bool, Document}   # or a document whose value it shows, such as an `ObjectField`
    label::Any           # what the switch means, drawn after it, or nothing
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    duration::Int        # slide length in ms; the projection draws no slide
    anim_from::Float64   # knob fraction [0,1] when a slide began
    anim_t0::Float64     # editor time (s) when a slide began; NaN = idle
    gestures::Any        # per-instance gesture bindings (see get_instance_gesture_bindings)
    tooltip::Any
end
WidgetSwitch(; label = nothing, position::Point2D=Point2D(0, 0), checked::Union{Bool, Document}=false,
             visible::Bool=true, enabled::Bool=true,
             margin=nothing, border=nothing, padding=nothing, style=nothing,
             duration::Integer=0, gestures=GestureBinding[], tooltip=nothing) =
    WidgetSwitch(Cell(position), Cell(checked), Cell(label), Cell(visible), Cell(enabled),
                 Cell(margin), Cell(border), Cell(padding), Cell(style),
                 Cell(Int(duration)), Cell(0.0), Cell(NaN), Cell(gestures), Cell(tooltip))
get_instance_gesture_bindings(w::WidgetSwitch) = w.gestures

# ── WidgetProgressBar ───────────────────────────────────────────────────────

"""
    WidgetProgressBar(value = nothing; position, width=240)

A bar filled to a share between zero and one.

Use it to show how far a set of runs or a long job is. `value` is a number, a
cell that holds one, a function of no arguments that the bar follows, or
`nothing`; a number is written as the job advances. While the value is
`nothing` the share is not known, and a quarter of the track moves from its
start to its end once a second. `width` is the bar's length in pixels.

# Example

    open_pane!(WidgetProgressBar(0.4; width = 300); title = "Progress")

See also `WidgetProgressRing`, which shows the same value in one line of text,
`WidgetSlider`, which a person drags, and `WidgetBadge` for a state in one word.

For the assistant.
"""
@document struct WidgetProgressBar <: WidgetDocument
    position::Point2D
    value::Union{Nothing, Float64}
    width::Int
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
# The cell of the value of a progress widget: a share, or `nothing` when the share
# is not known. A function that answers `nothing` gives `nothing`.
_make_share_cell(value::Nothing) = Cell(nothing)
_make_share_cell(value::Real) = Cell(Float64(value))
_make_share_cell(value::Cell) = value
_make_share_cell(value::Function) = Cell(@computation _convert_share(value()))
_convert_share(value::Nothing) = nothing
_convert_share(value::Real) = Float64(value)

# @optional: the value stands first, as the content of a label does, and a bar with
# no value is a state of its own: it moves a quarter of its track.
WidgetProgressBar(value::Union{Nothing, Real, Cell, Function} = nothing; position::Point2D=Point2D(0, 0),
                  width::Integer=240, visible::Bool=true,
                  margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetProgressBar(Cell(position), _make_share_cell(value), Cell(Int(width)), Cell(visible),
                      Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetProgressRing ──────────────────────────────────────────────────────

"""
    WidgetProgressRing(value = nothing; position)

A ring filled clockwise from the top to a share between zero and one, as tall as
a line of text.

Use it to show a share where a bar does not fit: in a cell of a table, beside a
label, in a row of a list. `value` is a number, a cell that holds one, a function of no
arguments that the ring follows, or `nothing`. While the value is `nothing` the
share is not known, and a quarter of the ring turns around it once a second. The
ring takes no width: its diameter is one line of the text of the theme.

# Example

    open_pane!(WidgetProgressRing(0.4); title = "Progress")

See also `WidgetProgressBar`, which shows the same value as a bar.

For the assistant.
"""
@document struct WidgetProgressRing <: WidgetDocument
    position::Point2D
    value::Union{Nothing, Float64}
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end

# @optional: the value stands first, as the content of a label does, and a ring with
# no value is a state of its own.
WidgetProgressRing(value::Union{Nothing, Real, Cell, Function} = nothing; position::Point2D=Point2D(0, 0),
                   visible::Bool=true, margin=nothing, border=nothing, padding=nothing, style=nothing,
                   tooltip=nothing) =
    WidgetProgressRing(Cell(position), _make_share_cell(value), Cell(visible),
                       Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetSlider ────────────────────────────────────────────────────────────

"""
    WidgetSlider(value; position, width=240)

A knob a person drags along a track to choose a share between zero and one.

Use it to let a person choose a share: an opacity, a threshold, a fraction of
the runs. `value` is the share, and `width` is the track's length in pixels.

# Example

    open_pane!(WidgetSlider(0.5; width = 300); title = "Threshold")

See also `WidgetSpinBox` for a number chosen by steps, and `WidgetProgressBar` for
a share that is only shown.

For the assistant.
"""
@document struct WidgetSlider <: WidgetDocument
    position::Point2D
    value::Union{Float64, Document}   # or a document whose value it shows, such as an `ObjectField`
    width::Int
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    dragging::Bool     # the knob is held: a move keeps writing until release
    press_value::Any   # the value of the knob at the press while it is held, else nothing
    target::Any        # what a drag writes to, or nothing = this slider
    field::String      # which field of the target a drag writes
    # What the knob's position MEANS, as a function of the fraction along the
    # track. `nothing` is the fraction itself, which is what a slider over a
    # fraction wants.
    #
    # It exists because a track is linear and a great many quantities are not.
    # A playback speed runs from a thousandth of real time to a thousand times
    # it, and on a linear track everything a reader actually wants is crushed
    # into the middle two millimetres. A mapping of `f -> 10^((f - 0.5) * 6)`
    # gives that quantity a track a hand can use.
    #
    # It applies only to what is written to a TARGET. A slider with no target
    # writes its own `value`, and that is the knob's position rather than what
    # the position means.
    mapping::Any
    tooltip::Any
end
WidgetSlider(value::Union{Real, Document}; position::Point2D=Point2D(0, 0), width::Integer=240, visible::Bool=true,
             enabled::Bool=true, margin=nothing, border=nothing, padding=nothing, style=nothing,
             target=nothing, field::AbstractString="value",
             mapping=nothing, tooltip=nothing) =
    WidgetSlider(Cell(position), Cell(value isa Real ? Float64(value) : value), Cell(Int(width)), Cell(visible),
                 Cell(enabled), Cell(margin), Cell(border), Cell(padding), Cell(style),
                 Cell(false), Cell(nothing), Cell(target), Cell(String(field)),
                 Cell(mapping), Cell(tooltip), Cell(nothing))

"""
    resolve_slider_write(w, value) -> (document, field, value)

What a drag on `w` writes: the slider's `target` and `field` when it names one,
and the slider's own `value` when it does not.

The same shape as [`resolve_toggle_group_write`](@ref), and for the same reason:
a control that is *for* something says so in the operation it answers with, so
nothing above has to work out which control was moved.
"""
function resolve_slider_write(w::WidgetSlider, value::Float64)
    target = w.target
    # Its own knob, unscaled: a slider with no target is a fraction of a track
    # and nothing else, and scaling it would make the knob jump under the hand.
    target === nothing && return (w, "value", value)
    (target, String(w.field), w.mapping === nothing ? value : w.mapping(value))
end

# ── WidgetRadioGroup ────────────────────────────────────────────────────────

"""
    WidgetRadioGroup(options; position, selected=1)

A column of round options where one is selected.

Use it to let a person pick one of a few named choices when every choice must
stay visible: a kind of result, a configuration. `options` is a `Vector` of
labels, and `selected` is the 1-based index of the chosen one, or `0` for none.
A press on an option selects it. While the group has the focus, the arrow keys
select the next or the previous option.

# Example

    open_pane!(WidgetRadioGroup(["Scalars", "Vectors", "Histograms"]; selected = 2); title = "Kind")

See also `WidgetToggleGroup` for the same choice in one row, and `WidgetSelect`
for many choices that open on a click.

For the assistant.
"""
@document struct WidgetRadioGroup <: WidgetDocument
    position::Point2D
    options::CellVector
    selected::Union{Int, Document}   # or a document whose value is an option, such as an `ObjectField`
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetRadioGroup(options::Vector; position::Point2D=Point2D(0, 0), selected::Union{Integer, Document}=1, visible::Bool=true, enabled::Bool=true,
                 margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetRadioGroup(Cell(position), CellVector(Cell[Cell(o) for o in options]),
                     Cell(selected isa Integer ? Int(selected) : selected), Cell(visible), Cell(enabled),
                     Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetAvatar ────────────────────────────────────────────────────────────

"""
    WidgetAvatar(initials; position, size=64, <base kwargs>)

A circular avatar `size` pixels across that shows `initials`, a text, or an icon
when `initials` is a `Symbol` that names one, such as `:user` or `:sparkle`. The
text and the icon scale with the size, so a small avatar beside a time reads as
well as a large one. `style` gives the colour of the circle (`content_color`) and
of what it shows (`label_text_color`).
"""
@document struct WidgetAvatar <: WidgetDocument
    position::Point2D
    initials::Any
    size::Int
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetAvatar(initials; position::Point2D=Point2D(0, 0), size::Integer=64, visible::Bool=true,
             margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetAvatar(Cell(position), Cell(initials), Cell(Int(size)), Cell(visible),
                Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetAlert ─────────────────────────────────────────────────────────────

"""
    WidgetAlert(title; position, description=nothing, icon=nothing, variant=:default, width=0, <base kwargs>)

A bordered message with a bold title and a muted description.

`icon` is drawn before the title, as tall as the title: the name of an icon, in
the color of the title, or a [`WidgetIcon`](@ref), in the color of its role, such
as `WidgetIcon(:warning; role = :warning)` for a check that found a difference.

Use it to tell a person something that needs attention: a run failed, a file
is missing, a check passed. `variant = :destructive` draws it in the color of a
fault; `:default` is calm.

# Example

    open_pane!(WidgetAlert("Run failed"; description = "TandemQueue run 3 stopped with an error.", variant = :destructive, width = 400);
               title = "Alert")

See also `WidgetBadge` for one word of status, and `WidgetLabel` for a plain
line.

For the assistant.
"""
@document struct WidgetAlert <: WidgetDocument
    position::Point2D
    title::Any
    description::Any
    icon::Any
    variant::Symbol
    width::Int
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetAlert(title; position::Point2D=Point2D(0, 0), description=nothing, icon=nothing,
            variant::Symbol=:default, width::Integer=0, visible::Bool=true,
            margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetAlert(Cell(position), Cell(title), Cell(description), Cell(icon), Cell(variant),
                Cell(Int(width)), Cell(visible), Cell(margin), Cell(border), Cell(padding),
                Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetSkeleton ──────────────────────────────────────────────────────────

"""
    WidgetSkeleton(; position, width=240, height=20, <base kwargs>)

A muted rounded placeholder block for loading states.
"""
@document struct WidgetSkeleton <: WidgetDocument
    position::Point2D
    width::Int
    height::Int
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetSkeleton(; position::Point2D=Point2D(0, 0), width::Integer=240, height::Integer=20, visible::Bool=true,
               margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetSkeleton(Cell(position), Cell(Int(width)), Cell(Int(height)), Cell(visible),
                  Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetSwatch ────────────────────────────────────────────────────────────

"""
    WidgetSwatch(color; position, size = nothing, <base kwargs>)

A square that shows `color`, such as the color of a field of a theme beside its
text. `size` is the side of the square in pixels, or `nothing` for the
`swatch_size` of the widget theme. A border of the theme frames the square, so a
color near the background shows too. A swatch takes no input.

# Example

    open_pane!(WidgetSwatch(color_solarized_blue); title = "Color")
"""
@document struct WidgetSwatch <: WidgetDocument
    position::Point2D
    color::StyleColor
    size::Any
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetSwatch(color::StyleColor; position::Point2D=Point2D(0, 0), size=nothing, visible::Bool=true,
             margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetSwatch(Cell(position), Cell(color), Cell(size), Cell(visible),
                 Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetHighlight ─────────────────────────────────────────────────────────

"""
    WidgetHighlight(; position, width, height, visible, style)

A translucent accent rectangle with an accent outline: **an area called out**,
not a control. It draws nothing of its own beyond that, takes no input, and is
sized by its caller rather than by content — so it can be laid over other widgets
to say *this is where the thing goes*. A drag's drop indicator is what it was
added for; a selection band over an arbitrary region is the same shape.

It is a highlight and not a [`WidgetSkeleton`](@ref) because the two say opposite
things: a skeleton is a muted stand-in for content that has not arrived, and
disappears into the surface it sits on, which is exactly what a drop indicator
must not do.
"""
@document struct WidgetHighlight <: WidgetDocument
    position::Point2D
    width::Int
    height::Int
    visible::Bool
    style::Any
    tooltip::Any
end
WidgetHighlight(; position::Point2D=Point2D(0, 0), width::Integer=120, height::Integer=80, visible::Bool=true,
                style=nothing, tooltip=nothing) =
    WidgetHighlight(Cell(position), Cell(Int(width)), Cell(Int(height)), Cell(visible), Cell(style),
                    Cell(tooltip), Cell(nothing))

# ── WidgetToggle ────────────────────────────────────────────────────────────

"""
    WidgetToggle(content; position, pressed=false)

A two-state toggle button (pressed = accent surface). A press flips `pressed`,
and so do Return and Space while the toggle has the focus.
"""
@document struct WidgetToggle <: WidgetDocument
    position::Point2D
    content::Any
    pressed::Union{Bool, Document}   # or a document whose value it shows, such as an `ObjectField`
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetToggle(content; position::Point2D=Point2D(0, 0), pressed::Union{Bool, Document}=false, visible::Bool=true, enabled::Bool=true,
             margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetToggle(Cell(position), Cell(content), Cell(pressed), Cell(visible), Cell(enabled),
                Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetToggleGroup ───────────────────────────────────────────────────────

"""
    WidgetToggleGroup(options; position, selected=1, values=nothing, target=nothing, field="selected",
                      look=:row)

A row of segments where one is pressed, or one segment that steps through them.

Use it to let a person pick one of a few short choices in one row: scalars,
vectors, histograms. `options` is what each segment says, and `selected` is the
1-based index of the pressed one.

# Example

    open_pane!(WidgetToggleGroup(["Scalars", "Vectors", "Histograms"]; selected = 1); title = "Kind")

`values` is what each one **means** — the value written when it is picked — and
with none the value is the segment's index.

`target` is what a pick writes to and `field` is which of its fields. With no
target the group writes its own `selected`, which is a control that remembers its
own state and tells nobody. A target is how a segmented control says what it is
*for*: [`WidgetOption`](@ref) carries its `select` the same way, so a pick names
what it changes instead of leaving an enclosing projection to work out which
control was pressed.

`look` chooses how the group looks and what a press does. `:row`, the default,
shows every option, and a press picks the segment under it. `:step` shows the
selected option alone, as wide as the widest option, so the control does not
move when the option changes: a press picks the next option, a press with Shift
the one before, and so do Return and Space, with no modifier, while the group
has the focus. The last option steps to the first. It takes less room for a
choice that a person seldom changes.

See also `WidgetRadioGroup` for the same choice in a column, and `WidgetSwitch`
for on or off.

For the assistant.
"""
@document struct WidgetToggleGroup <: WidgetDocument
    position::Point2D
    options::CellVector
    selected::Int
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    values::Any        # what each option means, or nothing = its index
    target::Any        # what a pick writes to, or nothing = this group
    field::String      # which field of the target a pick writes
    look::Symbol       # :row, every option, or :step, the selected one, which a press steps
    tooltip::Any
end
WidgetToggleGroup(options::Vector; position::Point2D=Point2D(0, 0), selected::Integer=1, visible::Bool=true,
                  enabled::Bool=true, margin=nothing, border=nothing, padding=nothing, style=nothing,
                  values=nothing, target=nothing,
                  field::AbstractString="selected", look::Symbol=:row, tooltip=nothing) =
    WidgetToggleGroup(Cell(position), CellVector(Cell[Cell(o) for o in options]),
                      Cell(Int(selected)), Cell(visible), Cell(enabled),
                      Cell(margin), Cell(border), Cell(padding), Cell(style),
                      Cell(values), Cell(target), Cell(String(field)), Cell(look), Cell(tooltip),
                      Cell(nothing))

"""
    resolve_toggle_group_write(w, segment) -> (document, field, value)

What picking segment `segment` of `w` writes: its target and field when it has
one, its own `selected` when it has not, and the value that segment means.
"""
function resolve_toggle_group_write(w::WidgetToggleGroup, segment::Int)
    target = w.target
    target === nothing && return (w, "selected", segment)
    values = w.values
    (target, String(w.field), values === nothing ? segment : collect(values)[segment])
end

# ── WidgetSelect ────────────────────────────────────────────────────────────

"""
    WidgetSelect(value; position, options=[], width=0)

A box that shows a value and opens a list of options to pick from.

Use it to let a person pick one of many values without showing them all: a
configuration name, a module path. `value` is the current pick, and `options`
lists what can be picked.

# Example

    open_pane!(WidgetSelect("TandemQueue"; options = ["Fifo", "TandemQueue"], width = 200); title = "Configuration")

A click on the box opens a dropdown of those options as a floating popup window
(see `WidgetSelectToGraphicsCanvas`'s reader and [`WidgetOption`]). Picking an
option writes it back to `value` and dismisses the popup. With no options the
box is inert (renders the closed state only).

See also `WidgetRadioGroup` and `WidgetToggleGroup` for a few choices that stay
visible, and `WidgetList` for a list that stays open.

For the assistant.
"""
@document struct WidgetSelect <: WidgetDocument
    position::Point2D
    value::Any
    options::CellVector
    width::Int
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetSelect(value; position::Point2D=Point2D(0, 0), options::Vector=Any[], width::Integer=0,
             visible::Bool=true, enabled::Bool=true,
             margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetSelect(Cell(position), Cell(value),
                 CellVector(Cell[o isa Cell ? o : Cell(o) for o in options]),
                 Cell(Int(width)), Cell(visible), Cell(enabled),
                 Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetOption ──────────────────────────────────────────────────────────────

"""
    WidgetOption(select, value; position, label=string(value), operation=nothing,
                 popup_id=:widget_popup, width=0)

One row of an open `WidgetSelect` dropdown. Holds the target `select` document (an
identity pointer, so its click writes straight back to that object regardless of
where it lives in the tree), the `value` to assign, the `label` to render, the
`operation` that a pick sends, and the `popup_id` of the floating window to
dismiss. A left click emits a `CompoundOperation` of the `operation`, or else of a
write `select.value = value`, and of the close of `popup_id` — the window-route
close is unpacked by `WindowManagingProjection`, the value write bubbles to
`evaluate_operation`. The select fills `operation` when it opens the popup, so a
document in its value slot answers the write.
"""
@document struct WidgetOption <: WidgetDocument
    position::Point2D
    select::Any
    value::Any
    label::Any
    operation::Any     # what a pick sends, or nothing for a write of `value` on `select`
    popup_id::Symbol
    width::Int
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetOption(select, value; position::Point2D=Point2D(0, 0), label=string(value),
             operation=nothing, popup_id::Symbol=:widget_popup, width::Integer=0, visible::Bool=true,
             margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetOption(Cell(position), Cell(select), Cell(value), Cell(label), Cell(operation),
                 Cell(popup_id), Cell(Int(width)), Cell(visible),
                 Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetTextarea ──────────────────────────────────────────────────────────

"""
    WidgetTextarea(content; position, width=0, rows=4)

Several lines of text.

Use it to show or take a paragraph: a note, a NED fragment, a finding.
`content` is a string, and its newlines split the rows; `rows` is the height in
lines and `width` the width in pixels. A larger text is cut at the box, and the
area scrolls its text so that the caret stays in view; `scroll_position` is that
offset, view state that no undo records. A turn of the wheel scrolls a text that is
cut on the axis of the turn, as it scrolls a pane, and leaves the caret where it
is; `scrolled_selection` and `wheel_run` are view state, as for a `WidgetText`.
A string is read only. A text document, such
as a `TextBlock`, is edited as the content of a `WidgetText` is, and Return
types a line break.

# Example

    open_pane!(WidgetTextarea("The delay grows with the load.\\nThe queue is the bottleneck."; width = 400, rows = 4); title = "Note")

See also `WidgetText` for one line, and `WidgetLabel` for text that is only
read.

For the assistant.
"""
@document struct WidgetTextarea <: WidgetDocument
    position::Point2D
    content::Any
    width::Int
    rows::Int
    visible::Bool
    enabled::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
    scroll_position::Point2D   # view state: the offset of a text that the box cuts
    wheel_run::Any             # view state: the last notch of a run of the wheel, or nothing
    scrolled_selection::Any    # view state: the selection at the last turn of the wheel, or nothing
end
WidgetTextarea(content; position::Point2D=Point2D(0, 0), width::Integer=0, rows::Integer=4, visible::Bool=true, enabled::Bool=true,
               margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing,
               scroll_position::Point2D=Point2D(0, 0)) =
    WidgetTextarea(Cell(position), Cell(content), Cell(Int(width)), Cell(Int(rows)),
                   Cell(visible), Cell(enabled),
                   Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(scroll_position),
                   Cell(nothing), Cell(nothing), Cell(nothing))

# ── WidgetAccordion ─────────────────────────────────────────────────────────

# A single accordion item: a `title` and a `body`. A first-class Document rather
# than a raw `(title, body)` tuple, so the selection chain descends
# Document→Document and an in-place caret move in a title/body leaves the
# accordion's routing untouched (printer-locality dimension A; the WidgetTabPage
# fix applied to the accordion).
@document struct WidgetAccordionItem <: WidgetDocument
    title::Any
    body::Any
    tooltip::Any = nothing
end

_as_accordion_item(it::WidgetAccordionItem) = it
_as_accordion_item(it::Tuple) = WidgetAccordionItem(it[1], it[2])

"""
    WidgetAccordion(items; position, expanded=1, width=0)

A column of titled sections where one is open and the others show their title
only.

Use it to put several sections in one column when a person reads one at a
time: the runs, the results, the findings of a study. `items` is a `Vector` of
`(title, body)` tuples, and `expanded` is the 1-based index of the open one, or
`0` for none. A press on the header of an item opens it, or closes it when it is
the open one.

# Example

    table = WidgetTable(["run", "delay"], [[1, "1.5 s"], [2, "1.7 s"]])
    note = WidgetLabel("The delay grows with the load.")
    open_pane!(WidgetAccordion(Any[("Table", table), ("Note", note)]; expanded = 2, width = 600); title = "Results")

Each item is wrapped in a [`WidgetAccordionItem`](@ref).

See also `WidgetTabbedPane` for sections behind tabs, and `WidgetCard` for one
section that folds.

For the assistant.
"""
@document struct WidgetAccordion <: WidgetDocument
    position::Point2D
    items::CellVector
    expanded::Int
    width::Int
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetAccordion(items::Vector; position::Point2D=Point2D(0, 0), expanded::Integer=1, width::Integer=0, visible::Bool=true,
                margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetAccordion(Cell(position), CellVector(Cell[Cell(_as_accordion_item(it)) for it in items]),
                    Cell(Int(expanded)), Cell(Int(width)), Cell(visible),
                    Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip), Cell(nothing))

# ── WidgetFactGroup ─────────────────────────────────────────────────────────

# One row of a group of facts: a `label` and a `value`. A first-class Document, so
# the selection chain descends Document→Document into a value that is a document;
# the group draws it, so it has no printer of its own.
@document struct WidgetFact <: WidgetDocument
    label::Any
    value::Any
    tooltip::Any = nothing
end

_as_fact(fact::WidgetFact) = fact
_as_fact(fact::Pair) = WidgetFact(fact.first, fact.second)

"""
    WidgetFactGroup(facts; title=nothing, position, <base kwargs>)

An optional title over rows of aligned label and value pairs, the facts of a task
or of a project.

Use it where a page tells what something is: its configuration, its run number,
its exit code. The labels stand in a muted column of the width of the widest
label, and the values stand in a column beside it. A value is a string, a number
or a document such as a `WidgetButton`, a `WidgetBadge` or a link. A string wraps
at the width of its column. The group has no surface of its own: it sits inside
a card or a page, and its gaps, fonts and colors come from the theme.

`facts` is a `Vector` of `label => value` pairs, or of [`WidgetFact`](@ref).

# Example

    open_pane!(WidgetFactGroup(["configuration" => "Fifo1", "run" => "#0", "exit code" => "0"]; title = "Run");
               title = "Facts")

See also `WidgetTable` for items of one kind in columns, and `WidgetCard` for a
section that holds a group.
"""
@document struct WidgetFactGroup <: WidgetDocument
    position::Point2D
    title::Any
    facts::CellVector
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    tooltip::Any
end
WidgetFactGroup(facts::Vector; title=nothing, position::Point2D=Point2D(0, 0), visible::Bool=true,
                margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing) =
    WidgetFactGroup(Cell(position), Cell(title), CellVector(Cell[Cell(_as_fact(fact)) for fact in facts]),
                    Cell(visible), Cell(margin), Cell(border), Cell(padding), Cell(style), Cell(tooltip),
                    Cell(nothing))

# ── WidgetTable ─────────────────────────────────────────────────────────────

"""
    WidgetTableRow(; policy = nothing)

The data of a whole row of a table, what the path `rows[r]` names, apart from
its header `row_headers[r]` and from its cells `cells[r][c]`. `policy` is the
`SizePolicy` of the row, or `nothing` for the `row_policy` of the table. Each
field is a cell, so a write of one field reaches only what reads it.
"""
@document struct WidgetTableRow
    policy::Any
end

WidgetTableRow(; policy = nothing) = WidgetTableRow(Cell(policy), Cell(nothing))

"""
    WidgetTableColumn(; policy = nothing, align = nothing, cell_policy = nothing)

The data of a whole column of a table, what the path `columns[c]` names, apart
from its header `column_headers[c]` and from its cells: `policy`, the
`SizePolicy` of the column, or `nothing` for the `column_policy` of the table;
`align`, where a cell sits in it, `:left`, `:center` or `:right`, or `nothing`
for `:left`; and `cell_policy`, `:clip` or `:wrap`, or `nothing` for the
`cell_policy` of the table. Each field is a cell: the drag of the edge of a
header writes `columns[c].policy`, and nothing that reads only the alignment
computes again.
"""
@document struct WidgetTableColumn
    policy::Any
    align::Any
    cell_policy::Any
end

WidgetTableColumn(; policy = nothing, align = nothing, cell_policy = nothing) =
    WidgetTableColumn(Cell(policy), Cell(align), Cell(cell_policy), Cell(nothing))

"""
    WidgetTableRows(count = nothing)
    WidgetTableColumns(count = nothing)

The value of the field `rows` or `columns` of a [`WidgetTable`](@ref) that a
caller gave no data for: it holds the count of the rows or of the columns, or
`nothing` for a list with no end, and `[k]` gives a `WidgetTableRow` or a
`WidgetTableColumn` with the defaults of the table. It keeps the one of each
number that a path reached, so a path meets the same document each time.
"""
struct WidgetTableRows
    count::Union{Nothing,Int}
    reached::Dict{Int,WidgetTableRow}
end

struct WidgetTableColumns
    count::Union{Nothing,Int}
    reached::Dict{Int,WidgetTableColumn}
end

WidgetTableRows(count::Union{Nothing,Integer} = nothing) =
    WidgetTableRows(count === nothing ? nothing : Int(count), Dict{Int,WidgetTableRow}())
WidgetTableColumns(count::Union{Nothing,Integer} = nothing) =
    WidgetTableColumns(count === nothing ? nothing : Int(count), Dict{Int,WidgetTableColumn}())

# A table with no count has rows, and columns, without an end.
_has_table_place(count::Union{Nothing,Int}, i::Integer) = count === nothing || 1 <= i <= count

function Base.getindex(rows::WidgetTableRows, r::Integer)
    _has_table_place(rows.count, r) || throw(BoundsError(rows, r))
    get!(WidgetTableRow, rows.reached, Int(r))
end
Base.get(rows::WidgetTableRows, r::Integer, default) =
    _has_table_place(rows.count, r) ? rows[r] : default

function Base.getindex(columns::WidgetTableColumns, c::Integer)
    _has_table_place(columns.count, c) || throw(BoundsError(columns, c))
    get!(WidgetTableColumn, columns.reached, Int(c))
end
Base.get(columns::WidgetTableColumns, c::Integer, default) =
    _has_table_place(columns.count, c) ? columns[c] : default

Base.show(io::IO, rows::WidgetTableRows) = print(io, "WidgetTableRows(", rows.count, ")")
Base.show(io::IO, columns::WidgetTableColumns) = print(io, "WidgetTableColumns(", columns.count, ")")

"""
    WidgetTable(; position, column_headers, cells, rows, columns, row_headers, ...)
    WidgetTable(headers::Vector, rows::Vector; position)

A grid of cells with optional column headers and row headers.

Use it to show rows of values by hand, when no verb gives a frame for them:
`headers` is a `Vector` of column names and `rows` a `Vector` of rows. A value in
a row can be of any type: a document is shown as itself, and any other value, such
as a `String` or a number, becomes a `WidgetLabel` of the text `string(value)`
gives. For the bare text of a JSON leaf, pass its `.value`. The result verbs make
their own tables: `make_result_table` answers a frame the window draws as this
widget.

# Example

    open_pane!(WidgetTable(["name", "age"], [["Ada", 36], ["Bob", 41]]); title = "People")

The single table abstraction. A grid of **document cells** (each cell is a
`Document`, recursed through the shared recursion — so a cell can be a
`JsonString`, an `XmlElement`, text, even a nested `WidgetTable`) decorated with
borders / hairline rules, optional header strips, and selection bands. Its
renderer ([`WidgetTableToGraphicsCanvas`](@ref)) delegates *all positioning* to
the `GridLayout`s of its parts — the header row, the header column and the
cells, each in a pane of its own — and draws its decorations at the places
that the grids report ("layout is just layout").

# Fields

- `position::Point2D` — top-left origin.
- `column_headers::CellVector` — optional top strip; each entry a `Document` (or
  `nothing`). Empty vector ⇒ no column-header strip.
- `row_headers::CellVector` — optional left strip; each entry a `Document` (or
  `nothing`). Empty vector ⇒ no row-header strip. When `cells` is a list, a
  `ListNode` of headers that moves in step with it: its head is the header of
  the head row.
- A header that is a `CellVector` has levels: one label for each level, the
  outer level first, and every header of the row or of the column has the same
  count of levels. Two neighbours whose labels agree on the first levels share
  them, and the table draws such a run as one header: a run of columns spans
  them, and a run of rows shows its label in its first row and in the row at the
  top of the cells. The last level never merges. `column_headers[c][l]` and
  `row_headers[r][l]` name a label and its run; a press on a run of an outer
  level selects the label of its first column or row, and the table lights the
  run. A `corner` that is a `CellVector` names the levels of the row headers.
  Levels need a table that scrolls its own parts and whose columns are a vector.
- `corner` — `nothing`, or the `Document` drawn where the header row and the
  header column meet. A corner makes the table a table of a list, whose rows
  are a list or, at first, an empty vector. The header column is at least as
  wide as the corner, and the header row at least as tall.
- `cells` — the body: a `CellVector` of rows of cells, or a `ListNode` whose
  values are rows of cells; a row of cells is a `CellVector` of `Document`
  cells, or a `ListNode` of them in a table whose columns are a list. A list is
  drawn one row at a time as a viewport reaches it, and `cells[i]` counts from
  the list's head — the head is row 1, and a row reached through `prev` has an
  index of zero or less.
- `cell_order` — `:row_major`, the default, where the body holds rows of cells
  and a cell is `cells[r][c]`, or `:column_major`, where the body holds columns
  of cells, the same way, and a cell is `cells[c][r]`. Each direction can be a
  list on its own, whatever the order; the order only says which index is the
  outer one. A column-major body has a row where a column of a vector has one,
  so a shorter column is empty at its end; a list of columns has the rows of
  its head column. Its rows move their head as a list of rows does only when
  each column is a list.
- `rows` — the data of the rows: a vector of [`WidgetTableRow`](@ref), or a
  [`WidgetTableRows`](@ref) that holds their count when a caller gave none. The
  path `rows[r]` of a whole row steps through it.
- `columns` — the data of the columns: a vector of
  [`WidgetTableColumn`](@ref), a `ListNode` of them beside a list of column
  headers, or a [`WidgetTableColumns`](@ref) that holds their count when a
  caller gave none. The path `columns[c]` of a whole column steps through it,
  and the count of the columns is its length or its count.

The paths of a table are its field names: `rows[r]` is a row, `columns[c]` a
column, `cells[r][c]` a cell (`cells[c][r]` in a column-major table),
`column_headers[c]` the header of a column and `row_headers[r]` the header of a
row, each a part of its own, `column_headers` the header row, `row_headers` the
header column, and `corner` the corner. A plain press goes to the content of a
part first; one that the content declines selects its row or its column: a
cell its row, a row header its row, a column header its column, and the corner
the table. An Alt+double click selects the part itself, and an Alt+click puts the caret
into its text.
- `border_width::Int` — the width of the outer frame and the grid lines. The
  padding inside a cell is the projection's `cell_padding`, from the theme.
- `column_policy`, `row_policy` — the `SizePolicy` of a column and of a row
  whose data names none.
- `cell_policy::Symbol` — what a cell does with text wider than its column,
  when the column was given a width: `:clip` draws one line and cuts it at the
  column's edge, `:wrap` breaks the lines there and the row grows, for a column
  whose data names none. A column that is its content has no edge to cut at,
  and the policy does nothing there. A header cell sits as the cells of its
  column do.
- `visible::Bool` — standard Document field; `selection` is macro-injected.
- `margin`, `border`, `padding` — the box around the frame and the grid, each
  `nothing` or an `Inset`; `nothing` takes the projection's default (transparent,
  zero width). Distinct from `border_width` and the cell padding above.
- `style` — `nothing`, a `WidgetStyle`, or a `WidgetTableStyle`; overrides one
  color of the projection.
- `scroll_position`, `top_row` — view state: the one offset of the scrolled
  parts, and the row at the top of a list of rows, counted from its head. The
  row or the column under the pointer lights from the table's mouse target.
- `shown` — view state: the rows of a list of rows that the view of the cells
  shows, counted from the head, as a range such as `21:40`, or `nothing` before
  the first scroll. The table writes it beside each scroll that changes it, so
  the owner of the rows knows which rows a person sees, as a tree writes the rows
  that its view shows.
- `column_drag` — view state: the drag of the right edge of a header that is
  on, as `(column, x, width)`, the column and the point and the width at the
  press, or `nothing`. A left press within 3 pixels of that edge starts it, and
  each move gives the column a width ([`SetTableColumnWidthOperation`](@ref)).
- `vertical_scroll_bar`, `horizontal_scroll_bar` — the bars of the cells, as a
  `WidgetScrollPane` takes them: `:auto`, the default, a bar that the table makes
  from the extents of its cells; `nothing`, no bar; or a `WidgetScrollBar` of an
  owner that knows where a list of rows is. The vertical bar starts under the
  header row, and the horizontal bar to the right of the header column. On an
  axis whose parts are a list, `:auto` shows no bar.
- `open_cells` — the cells that the owner of the table holds open, a person's
  edit there that is not committed yet, as `(row = k, column = c, reason)` in the
  numbers of the paths of the table; `reason` is why the last commit of the cell
  failed, or `nothing`. `nothing` in place of the list says that no owner opens
  the cells of the table, so it gives every key to its cells and to the parts
  around it. In an open cell Enter and Tab are the commit of the cell
  ([`CommitTableCellOperation`](@ref)) and Escape is its drop
  ([`DropTableCellOperation`](@ref)), which the owner converts; a cell with a
  reason draws a mark, and a rest of the pointer on it shows the reason. On a
  whole cell that is not open, F2 and a typed character that the cell takes no
  key for open the cell ([`EditTableCellOperation`](@ref)), which the owner
  converts too.

The string convenience constructor wraps each string in a `WidgetLabel` so
existing call sites (`WidgetTable(pos, headers, rows)`) keep working unchanged.

See also `make_result_table` and `WidgetList` for one column.

For the assistant.
"""
@document struct WidgetTable <: WidgetDocument
    position::Point2D
    column_headers::ListDocument # of Document (or nothing) — optional top strip
    row_headers::ListDocument    # of Document (or nothing) — optional left strip; a ListNode beside a list of rows
    corner::Any                  # Document or nothing — where the header row and the header column meet
    cells::Any                   # CellVector of rows of cells, or a ListNode of them; a row is a CellVector of Document cells
    cell_order::Symbol           # :row_major (cells[r][c]) or :column_major (cells[c][r])
    rows::Any                    # the data of the rows: a vector of WidgetTableRow, or a WidgetTableRows
    columns::Any                 # the data of the columns: a vector or a ListNode of WidgetTableColumn, or a WidgetTableColumns
    border_width::Int
    column_policy::Any           # SizePolicy — a body column whose data names none
    row_policy::Any              # SizePolicy — a body row whose data names none
    cell_policy::Symbol          # :clip | :wrap — the cells of a body column whose data names none
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    scroll_position::Point2D     # view state: the one offset of the parts of a table that scrolls itself
    top_row::Int                 # view state: the row at the top of a list of rows, counted from its head
    shown::Any                   # view state: the rows of a list of rows in view, counted from its head, or nothing
    column_drag::Any             # view state: the drag of the edge of a column that is on, or nothing
    vertical_scroll_bar::Any     # :auto, nothing, or the WidgetScrollBar of an owner, beside the cells
    horizontal_scroll_bar::Any   # :auto, nothing, or the WidgetScrollBar of an owner, under the cells
    open_cells::Any              # the cells that an owner holds open, as `(row, column, reason)`, or `nothing`
    tooltip::Any
end

"""
    make_widget_table_row_selection(i) -> Reference
    get_widget_table_selected_row(table) -> Int

The canonical whole-row selection for a [`WidgetTable`](@ref) (`rows[i-1:i]`,
1-based; `0`/`nothing` = none) and its inverse — the pair a row-selecting reader
emits and an enclosing projection maps across domains. Row selection is what the
table's reader produces for a click on the ROW-HEADER strip, so a table that
wants it must be built with `row_headers`.
"""
make_widget_table_row_selection(i::Integer) = _widget_element_selection("rows", i)
get_widget_table_selected_row(w::WidgetTable) = _widget_element_selected(w.selection, "rows")

# Wrap a raw cell value in a renderable widget document; pass Documents through.
_table_cell_doc(v::Document) = v
_table_cell_doc(::Nothing)   = nothing
_table_cell_doc(v::Function) = WidgetLabel(v)
_table_cell_doc(v)           = WidgetLabel(string(v))

# Wrap one body row (a Vector of values or Documents) into a CellVector of cells.
_table_row(r) = CellVector(Cell[Cell(_table_cell_doc(c)) for c in r])
# A column of a column-major body that is a list stays the list.
_table_row(r::ListNode) = r

# The body of a table: a vector of rows of cells becomes a collection of them,
# and a list stays the list, which the table draws one row at a time.
_table_cells(cells::Vector) = CellVector(Cell[Cell(_table_row(r)) for r in cells])
_table_cells(cells::ListNode) = Cell(cells)

"""
    WidgetTable(; position, column_headers, cells, cell_order=:row_major, rows=nothing, columns=nothing,
                row_headers=Any[], corner=nothing, border_width=1, visible=true,
                column_policy=Content, row_policy=Content, cell_policy=:clip,
                scroll_position=Point2D(0, 0))

Document-cell constructor. `column_headers` and `row_headers` are `Vector`s of
`Document`/`nothing`, and a table has no row headers unless it is given some.
`cells` is a `Vector` of rows, each a `Vector` of `Document`/value cells, or a
`ListNode` of rows; with `cell_order = :column_major` it holds columns the same
way, and a cell is `cells[c][r]`. `rows` is a `Vector` of
[`WidgetTableRow`](@ref) and `columns` a `Vector` of
[`WidgetTableColumn`](@ref), the data of the rows and of
the columns, or `nothing`: then the table counts the rows of `cells`, and the
columns of `column_headers` or else of the widest row.

**A table whose rows are a list** is drawn one row at a time as a viewport
reaches it, with no count and no end it has to have. Each node's value is a row,
which [`make_widget_table_row`](@ref) builds from a vector of values or
documents. Every column must be given a width — `Fixed`, or a weight — and the
rows are `Fixed` or `Content`, all alike, so such a table takes no `rows`. Its
`row_headers` are a `ListNode` too, which moves in step with `cells`, and then
every row is `Fixed`: the header column is as wide as `corner` and as the header
of the head row. When `column_headers` is a `ListNode` too, the columns are a
list as well: the cells of every row are a `ListNode` anchored at the same
column, and so is `columns` when it holds data; every column is at least as wide
as its header, and every row is `Fixed`. Such a table fills the height that it
is offered and scrolls its own parts there: the header row holds still above
the rows, and `scroll_position` is the offset of both. `top_row` is the row at
the top of the cells, counted from the head of the list, which the table writes
as it scrolls. When that row is far from the head, the table moves the head of
`cells` to it, so the rows that it builds stay near the head.

**A body column and a body row take a `SizePolicy`**, the way a `GridLayout`'s
do: `column_policy` / `row_policy` say what every one is, and the `policy` of a
column or a row in `columns` or `rows` names one that differs. In a table whose
columns are a list, a column whose `policy` is `nothing` is at least as wide as
its header. Both default to `Content`, which is what a table has always been. A
header strip is always `Content` — it is as wide, or as tall, as the labels in
it — so the policies are the BODY's and the table shifts them over the strip
itself.

**A cell of a column that was given a width clips or wraps**, by `cell_policy`
for every column and the `cell_policy` of a column for one that differs. A
table is a data table until someone says otherwise, so the default is `:clip`:
one line, cut at the column's edge.

**A cell sits at the left of its column** unless the `align` of the column is
`:center` or `:right`, as a `GridLayout`'s `column_align` says.
"""
function WidgetTable(; position::Point2D=Point2D(0, 0), column_headers::Union{Vector,ListNode},
                     cells::Union{Vector,ListNode}, cell_order::Symbol=:row_major, rows=nothing, columns=nothing,
                     row_headers::Union{Vector,ListNode}=Any[], corner=nothing,
                     border_width::Integer=1, visible::Bool=true,
                     column_policy::SizePolicy=Content, row_policy::SizePolicy=Content,
                     cell_policy::Symbol=:clip, scroll_position::Point2D=Point2D(0, 0),
                     vertical_scroll_bar=:auto, horizontal_scroll_bar=:auto, open_cells=nothing,
                     margin=nothing, border=nothing, padding=nothing, style=nothing, tooltip=nothing)
    cell_policy in (:clip, :wrap) ||
        error("WidgetTable: cell_policy is :clip or :wrap, not ", repr(cell_policy))
    cell_order in (:row_major, :column_major) ||
        error("WidgetTable: cell_order is :row_major or :column_major, not ", repr(cell_order))
    (rows === nothing || (rows isa Vector && all(row -> row isa WidgetTableRow, rows))) ||
        error("WidgetTable: `rows` takes the data of the rows, a vector of WidgetTableRow; ",
              "the cells of a table go in `cells`")
    (columns === nothing || ((columns isa Vector || columns isa ListNode) &&
                             (columns isa ListNode || all(column -> column isa WidgetTableColumn, columns)))) ||
        error("WidgetTable: `columns` takes the data of the columns, a vector or a list of WidgetTableColumn")
    if columns isa Vector
        for column in columns
            column.align in (nothing, :left, :center, :right) ||
                error("WidgetTable: a column aligns :left, :center or :right, not ", repr(column.align))
            column.cell_policy in (nothing, :clip, :wrap) ||
                error("WidgetTable: a column's cell_policy is :clip or :wrap, not ", repr(column.cell_policy))
        end
    end
    if cell_order === :row_major
        cells isa ListNode && row_headers isa Vector && !isempty(row_headers) &&
            error("WidgetTable: a table whose rows are a list takes its row headers as a list")
        cells isa Vector && row_headers isa ListNode &&
            error("WidgetTable: a table whose rows are a vector takes its row headers as a vector")
        cells isa Vector && !isempty(cells) && corner !== nothing &&
            error("WidgetTable: a table with a corner draws its rows as a list, and takes a list ",
                  "of rows or an empty vector")
    end
    headers = column_headers isa ListNode ? Cell(column_headers) :
              CellVector(Cell[Cell(_table_cell_doc(h)) for h in column_headers])
    body = _table_cells(cells)
    column_major = cell_order === :column_major
    WidgetTable(Cell(position), headers,
                row_headers isa ListNode ? Cell(row_headers) :
                    CellVector(Cell[Cell(_table_cell_doc(h)) for h in row_headers]),
                Cell(_table_cell_doc(corner)), body, Cell(cell_order),
                _make_table_rows(rows, body, column_major), _make_table_columns(columns, headers, body, column_major),
                Cell(Int(border_width)), Cell(column_policy), Cell(row_policy), Cell(cell_policy),
                Cell(visible), Cell(margin), Cell(border), Cell(padding), Cell(style),
                Cell(scroll_position), Cell(1), Cell(nothing), Cell(nothing),
                Cell(vertical_scroll_bar), Cell(horizontal_scroll_bar),
                Cell(open_cells === nothing ? nothing : collect(Any, open_cells)), Cell(tooltip))
end

# The field `rows` of a table: the data that a caller gave, or the count of the
# rows of `body`, which follows it: its length, or in a column-major table the
# length of its longest column; a list has no count.
_make_table_rows(rows::Vector, body, column_major::Bool) = Cell(collect(Any, rows))
function _make_table_rows(::Nothing, body, column_major::Bool)
    body isa CellVector || return Cell(WidgetTableRows(nothing))
    column_major || return Cell(@computation WidgetTableRows(length(body)))
    Cell(@computation any(column -> column isa ListNode, body) ? WidgetTableRows(nothing) :
                      WidgetTableRows(maximum((length(column) for column in body); init = 0)))
end

# The field `columns` of a table: the data that a caller gave, or the count of
# the columns, of `headers` or else of the widest row of `body`, or of the
# columns of a column-major body, which follows them; a list has no count.
_make_table_columns(columns::Vector, headers, body, column_major::Bool) = Cell(collect(Any, columns))
_make_table_columns(columns::ListNode, headers, body, column_major::Bool) = Cell(columns)
function _make_table_columns(::Nothing, headers, body, column_major::Bool)
    headers isa CellVector || return Cell(WidgetTableColumns(nothing))
    Cell(@computation begin
        n = length(headers)
        if n > 0
            WidgetTableColumns(n)
        elseif !(body isa CellVector)
            WidgetTableColumns(column_major ? nothing : 0)
        else
            WidgetTableColumns(column_major ? length(body) : maximum((length(row) for row in body); init = 0))
        end
    end)
end

"""
    make_widget_table_row(values) -> CellVector

One row of a table, from a vector of values or documents: a document passes
through, a function of no arguments becomes a live `WidgetLabel` that shows its
answer, and anything else becomes a `WidgetLabel` of its text. It is what a node
of a list-backed table holds.
"""
make_widget_table_row(values) = _table_row(values)

# String convenience shim: headers become a column-header strip, rows become the
# body, and `columns` is the data of the columns, or `nothing`, which counts them
# from the headers (or the widest row). A value that
# is not a document becomes a `WidgetLabel` through `_table_cell_doc`, and a
# function a live one.
function WidgetTable(headers::Vector, rows::Vector; position::Point2D=Point2D(0, 0),
                     columns=nothing, border_width::Integer=1, visible::Bool=true,
                     column_policy::SizePolicy=Content, row_policy::SizePolicy=Content,
                     cell_policy::Symbol=:clip,
                     margin=nothing, border=nothing, padding=nothing, style=nothing,
                     tooltip=nothing)
    WidgetTable(; position = position, column_headers = collect(Any, headers), row_headers = Any[],
                cells = collect(Any, rows), columns,
                border_width=border_width, visible=visible,
                column_policy=column_policy, row_policy=row_policy, cell_policy=cell_policy,
                margin=margin, border=border, padding=padding, style=style,
                tooltip=tooltip)
end

"""
    WidgetTable(headers::CellVector, cells::CellVector)

A table whose header row follows `headers`, a collection of documents, and whose
body follows `cells`, a collection of rows, each a `CellVector` of documents. A
header or a row that comes into a collection or goes out of it, as a computation
gives them (`CellVector(@computation …)`), comes into the table or goes out of
it. Every column and every row is its content, and a cell is one line, cut at
the edge of its column.

Use it for a table that a projection derives from a collection that changes,
such as the rows that a filter keeps.
"""
function WidgetTable(headers::CellVector, cells::CellVector)
    WidgetTable(Cell(Point2D(0, 0)), headers,
                CellVector(),                        # no row headers
                Cell(nothing),                       # no corner
                cells, Cell(:row_major),
                Cell(@computation WidgetTableRows(length(cells))),
                Cell(@computation WidgetTableColumns(length(headers))),
                Cell(1),                             # border width
                Cell(Content), Cell(Content),        # every column and row is its content
                Cell(:clip),                         # a cell is one line, cut at the edge
                Cell(true),                          # visible
                Cell(nothing), Cell(nothing), Cell(nothing), Cell(nothing),  # margin, border, padding, style
                Cell(Point2D(0, 0)),                 # scroll position
                Cell(1),                             # top row
                Cell(nothing), Cell(nothing),                       # no rows in view yet, no drag of the edge of a column
                Cell(:auto), Cell(:auto),            # the bars of the cells
                Cell(nothing),                       # no owner opens a cell
                Cell(nothing))                       # no tooltip
end

"""
    get_widget_table_column_count(table) -> Int or nothing

The count of the columns of `table`: the length of its data of the columns, or
the count that its `WidgetTableColumns` holds; `nothing` for columns that are a
list.
"""
get_widget_table_column_count(table::WidgetTable) = _count_table_columns(table.columns)
_count_table_columns(columns::WidgetTableColumns) = columns.count
_count_table_columns(columns::AbstractVector) = length(columns)
_count_table_columns(columns) = nothing

"""
    get_widget_table_row_count(table) -> Int or nothing

The count of the rows of `table`: the length of its data of the rows, or the
count that its `WidgetTableRows` holds; `nothing` for rows that are a list.
"""
get_widget_table_row_count(table::WidgetTable) =
    (rows = table.rows; rows isa WidgetTableRows ? rows.count : length(rows))

# What the REPL and the answer of a tool show of a table: how many rows and
# columns it has, and its column headers, which say what it holds. The rows are
# in the tab, and a model that reads this answer can say how many there are
# without a guess. Julia's own display of a value, so a `print` or a `show` of the
# table is as it was.
function Base.show(io::IO, ::MIME"text/plain", table::WidgetTable)
    headers = [_describe_table_header(header) for header in table.column_headers]
    columns = isempty(headers) ? something(get_widget_table_column_count(table), 0) : length(headers)
    rows = table.cell_order === :column_major ?
        something(_count_table_rows(table.rows), 0) : _count_table_rows(table.cells)
    print(io, "WidgetTable(", rows, " rows × ", columns, " columns")
    isempty(headers) || print(io, ": ", join(headers, ", "))
    print(io, ")")
end

_count_table_rows(rows) = try count(_ -> true, rows) catch; 0 end
_count_table_rows(rows::WidgetTableRows) = rows.count

_describe_table_header(header::Cell) = _describe_table_header(header[])
_describe_table_header(header::AbstractString) = String(header)
_describe_table_header(header::WidgetLabel) = _describe_table_header(header.content)
_describe_table_header(::Nothing) = ""
_describe_table_header(header) =
    hasproperty(header, :value) && header.value isa AbstractString ? String(header.value) :
                                                                     string(nameof(typeof(header)))

# ── WidgetTree ──────────────────────────────────────────────────────────────

"""
    WidgetTreeNode(icon, label, children = []; gestures = GestureBinding[], has_children = nothing,
                   badges = [], detail = "", tooltip = nothing)

A single node of a [`WidgetTree`](@ref) carrying a dedicated **icon** slot
distinct from its text **label** (the decoration model used by typical widget
libraries — Swing `JTree` renderers, Qt's `QTreeView` decoration role). `icon`
is a Lucide glyph as a `Symbol`, a [`WidgetIcon`](@ref) with its tint and its
corner marks, a glyph `String`, or `nothing`. `badges` are `WidgetBadge` pills
that the row draws after the label, and `detail` is dim text between the label
and the pills. `tooltip` is the text that a rest of the pointer on the row
shows, or `nothing`. `children` is a
`Vector` of child nodes (each a `WidgetTreeNode` or a leaf `String`), a
`CellVector` of them, or a `ListNode`: a lazy list, whose children count from its
head. An empty `Vector` or `CellVector` marks a leaf, and a leaf has no chevron.
A tree that scrolls itself and has an open node with a lazy list of children
makes only the rows that a walk reaches, so the list can have millions of
children.

The tree reads `children` only for a row that it draws, to know if the row has
a chevron, and for an open node, to draw the rows under it. So a `CellVector`
whose elements are computed one at a time reads nothing for a node that is not
drawn, and one element for each child row that is drawn.

`has_children` is `nothing`, or a function with no argument that answers whether
the node has children. When a node gives it, its row draws a chevron from it and
reads no children while it is closed, so the children of a closed row are not
read, for example a folder whose entries are not read yet.
"""
struct WidgetTreeNode
    icon::Any                    # a Symbol, a WidgetIcon, a glyph string, or nothing
    label::Any
    children::Any                # a Vector, a CellVector read only when needed, or a
                                 # ListNode counted from its head
    gestures::Any
    has_children::Any            # nothing, or a function () -> Bool for the chevron
    badges::Vector{Any}          # the WidgetBadge pills after the label
    detail::String               # dim text after the label
    tooltip::Any                 # the text of a rest of the pointer on the row, or nothing
end
# A node is a plain value (not a `Document`), so it has no `selection`; its
# per-instance `gestures` are fired by `read_bound_gesture` against the enclosing
# tree's selection. `gestures` defaults empty so existing 2-/3-arg calls are
# unaffected; pass `gestures=[…]` to give a node its own behavior (e.g. a
# right-click / Enter binding that opens what the node stands for).
WidgetTreeNode(icon, label, children, gestures) = WidgetTreeNode(icon, label, children, gestures, nothing)
WidgetTreeNode(icon, label, children, gestures, has_children) =
    WidgetTreeNode(icon, label, children, gestures, has_children, Any[], "", nothing)
WidgetTreeNode(icon, label, children; gestures=GestureBinding[], has_children=nothing, badges=Any[], detail="",
               tooltip=nothing) =
    WidgetTreeNode(icon, label, children, gestures, has_children, Any[badges...], String(detail), tooltip)
WidgetTreeNode(icon, label; gestures=GestureBinding[]) =
    WidgetTreeNode(icon, label, Any[], gestures, nothing)

get_instance_gesture_bindings(node::WidgetTreeNode) = node.gestures

"""
    WidgetTree(roots; position)

A tree / outline view. `roots` is a `Vector` of nodes. A node is a
[`WidgetTreeNode`](@ref) (icon + label + children) or a leaf label (`String`).
For an icon-less tree, a `(label, children::Vector)` tuple is also accepted: the
constructor makes it a `WidgetTreeNode` with no icon, so that a reference of the
tree reaches each child as `children[j]`. Parent nodes get
an expand chevron; an icon (when present) is drawn in its own column before the
label; children are indented. (A widget-styled counterpart to the file-system /
explorer trees.)

`expanded` is **transient UI state** (like [`WidgetButton`](@ref)'s `pressed`):
the set of node paths (1-based index chains) whose children show, toggled by
clicking a parent's chevron. A node is closed until its path is in `expanded`,
so the owner of a tree names the nodes it opens at the start. It is not part of
the tree's content. The row under the pointer lights: the tree reads its node
path from the mouse target of the tree.

`margin`, `border` and `padding` are `nothing` or an `Inset`, each `nothing`
taking the projection's default (transparent, zero width); `style` is `nothing`,
a `WidgetStyle`, or a `WidgetTreeStyle`, overriding one color of the projection.

A tree that gets a slot on the vertical axis fills it and scrolls its rows
there, inside its border, as a table does; with no slot it is as tall as its
open rows. `scroll_position` is the offset of the rows, and `vertical_scroll_bar`
and `horizontal_scroll_bar` are its bars, as a `WidgetScrollPane` takes them.

`anchor` is view state of a tree that makes its rows as a lazy list: the row at
the head of the list, which the tree writes when a scroll takes the row at the
top far from the head, or `nothing` for the first row. The offset counts from
the head.

`shown` is view state of a tree that scrolls itself: the paths of the rows that
its view shows, which the tree writes beside each scroll and each toggle. A
projection that shows documents as the rows of a tree reads that write, as it
reads a write of `expanded`.

`current` is the node path of the row that has the mark of the current page, or
`nothing`: an owner computes it, such as a tree of documents beside a navigator,
whose page is the document of that row.
"""
@document struct WidgetTree <: WidgetDocument
    position::Point2D
    roots::CellVector
    visible::Bool
    margin::Union{Inset, Nothing}
    border::Union{Inset, Nothing}
    padding::Union{Inset, Nothing}
    style::Any
    expanded::Set{Vector{Int}}   # transient: node paths whose children show
    gestures::Any                # per-instance tree-level gesture bindings
    scroll_position::Point2D     # view state: the offset of the rows of a tree that scrolls itself
    vertical_scroll_bar::Any     # :auto, nothing, or the WidgetScrollBar of an owner
    horizontal_scroll_bar::Any   # :auto, nothing, or the WidgetScrollBar of an owner
    tooltip::Any
    anchor::Any = nothing        # view state: the row at the head of a lazy list of rows
    shown::Set{Vector{Int}} = Set{Vector{Int}}()  # view state: the rows in view
    current::Any = nothing       # view state: the node path of the row of the current page
end
WidgetTree(roots::Vector; position::Point2D=Point2D(0, 0), visible::Bool=true,
           margin=nothing, border=nothing, padding=nothing, style=nothing,
           expanded=Set{Vector{Int}}(), gestures=GestureBinding[],
           scroll_position::Point2D=Point2D(0, 0), vertical_scroll_bar=:auto,
           horizontal_scroll_bar=:auto, tooltip=nothing) =
    WidgetTree(Cell(position), CellVector(Cell[Cell(_convert_to_tree_node(n)) for n in roots]),
               Cell(visible), Cell(margin), Cell(border), Cell(padding), Cell(style),
               Cell(Set{Vector{Int}}(expanded)), Cell(gestures),
               Cell(scroll_position), Cell(vertical_scroll_bar),
               Cell(horizontal_scroll_bar), Cell(tooltip), Cell(nothing),
               Cell(Set{Vector{Int}}()))

# A `(label, children)` tuple becomes a node with no icon, and so do the tuples
# among its children. Any other node is kept as it is.
_convert_to_tree_node(node::Tuple{Any, AbstractVector}) =
    WidgetTreeNode("", node[1], Any[_convert_to_tree_node(child) for child in node[2]])
_convert_to_tree_node(node) = node

# Tree-level gestures (over the whole tree); per-node gestures live on each
# `WidgetTreeNode`. See `get_instance_gesture_bindings` / `read_bound_gesture`.
get_instance_gesture_bindings(w::WidgetTree) = w.gestures

# ── Operations ─────────────────────────────────────────────────────────────

"""
    CloseTabOperation(widget, tab_index)

Signals that the close button of tab `tab_index` (1-based) of `widget` was
clicked, or that the tab got a middle click. It only *reports* — the strip knows a button was pressed and nothing
about what closing means, so the projection that owns the tabs answers it with an
edit of its own document. A click on a tab itself is a `ReplaceSelectionOperation`
of `selector_element_pairs[tab_index]`.
"""
struct CloseTabOperation <: Operation
    widget::WidgetTabbedPane
    tab_index::Int
end

"""
    OpenTabOperation(widget)

Signals that the new-tab button of `widget`'s strip was clicked. Reports only;
see [`CloseTabOperation`](@ref).
"""
struct OpenTabOperation <: Operation
    widget::WidgetTabbedPane
end

"""
    DragTabOperation(widget, tab_index)

Signals that a mouse button went down on tab `tab_index` (1-based) of `widget` —
the grab that may become a drag. Reports only: the strip resolves *which tab* was
grabbed, and the projection that owns the tabs runs the drag from there, because
only it knows where a tab may be dropped.
"""
struct DragTabOperation <: Operation
    widget::WidgetTabbedPane
    tab_index::Int
end

"""
    DropTabOperation(widget, place)

Signals that the pointer of a drag is over the strip of `widget`, at `place`: the
gap nearest to the pointer, `1` before the first tab to `n + 1` after the last. The
strip of a `draggable` pane answers it to a `DragOver` and a `DragDrop`. Reports
only: the projection that owns the tabs decides what the place means, and writes
`drop_place` to show the line there.
"""
struct DropTabOperation <: Operation
    widget::WidgetTabbedPane
    place::Int
end

"""
    StartSplitterDragOperation(split, splitter_index, anchor_coord, slot_sizes)

Begin dragging the splitter after slot `splitter_index` of `split`. Materialises
the pane's `sizes` from the currently measured `slot_sizes` (one per slot) when
empty, records the grab origin (`anchor_coord`, the main-axis coordinate of the
press, plus the two adjacent slot sizes) in `drag_anchor`, and marks the pane as
actively dragging via `active_splitter`. Transient UI state only.
"""
struct StartSplitterDragOperation <: Operation
    split::WidgetSplitPane
    splitter_index::Int
    anchor_coord::Int
    slot_sizes::Vector{Int}
end

"""
    ResizeSplitPaneOperation(split, splitter_index, new_size_a, new_size_b)

Redistribute space across the splitter after slot `splitter_index`: write
`sizes[splitter_index] = new_size_a` and `sizes[splitter_index+1] = new_size_b`.
The reader computes both values so their sum equals the pre-drag total (space is
conserved) and each stays within its slot's min/max. A size and a pin that the
pane already holds are not written again, so a move to the point of the last move
writes no cell.
"""
struct ResizeSplitPaneOperation <: Operation
    split::WidgetSplitPane
    splitter_index::Int
    new_size_a::Int
    new_size_b::Int
end

"""
    SetSplitterUnderPointerOperation(split, splitter_index)

Record that the pointer is on the grab area of the splitter after slot
`splitter_index` of `split`, or on none when `splitter_index` is `0`: the
print shows a band on that splitter after a delay. The field is written only
when its value changes. Transient UI state only.
"""
struct SetSplitterUnderPointerOperation <: Operation
    split::WidgetSplitPane
    splitter_index::Int
end

"""
    EndSplitterDragOperation(split)

Finish a splitter drag: reset `active_splitter` to `0` and clear `drag_anchor`.
"""
struct EndSplitterDragOperation <: Operation
    split::WidgetSplitPane
end

"""
    SetTableColumnWidthOperation(table, column, width)

Give column `column` of `table` the width `width`, the width of its cells in
pixels: the drag of the right edge of a header answers it at each move. A table
whose columns are a vector, or that holds only their count, keeps it as
`Fixed(width)` in the `policy` of the column, `columns[c].policy`, and `column`
counts from its first column; a table with no data of its columns gets them,
with the defaults, at the first width. A table whose columns are a list counts
`column` from its head column and keeps no width of its own: the owner that
gives the data of its columns as a list reads the operation and keeps the
width.
"""
struct SetTableColumnWidthOperation <: Operation
    table::WidgetTable
    column::Int
    width::Int
end

"""
    CommitTableCellOperation(table, row, column, key)

The commit of the open cell in row `row` and column `column` of `table`, in the
numbers of the paths of the table: Enter (`key = :return`), Tab (`:tab`) or
Shift+Tab (`:backtab`) in the cell. The owner of the table that holds the cell
open converts it into its own commit and moves the selection by `key`; a table
that no owner converts commits nothing.
"""
struct CommitTableCellOperation <: Operation
    table::WidgetTable
    row::Int
    column::Int
    key::Symbol
end

"""
    DropTableCellOperation(table, row, column)

The drop of the open cell in row `row` and column `column` of `table`, which
Escape in the cell writes: the owner drops what was typed there.
"""
struct DropTableCellOperation <: Operation
    table::WidgetTable
    row::Int
    column::Int
end

"""
    EditTableCellOperation(table, row, column, text)

The opening of the cell in row `row` and column `column` of `table`, in the
numbers of the paths of the table, by a key on the whole cell that the cell takes
no key for: F2 (`text = nothing`) opens it with its value, and a typed character
(`text`, its text) opens it with the text in place of the value. The owner of
the table converts it into its own opening; a table that no owner converts opens
nothing.
"""
struct EditTableCellOperation <: Operation
    table::WidgetTable
    row::Int
    column::Int
    text::Union{Nothing,String}
end

# ── Action (Stage 4) ────────────────────────────────────────────────────────

"""
    Action(label; icon=nothing, enabled=true, shortcut=nothing, callback=nothing)

A command with a label, a callback and an enabled flag, shared by every control
that shows it.

Use it to name one command once and show it in a button, a menu item and a
keyboard shortcut; the `label` and `enabled` drive every one of them, and
setting `enabled` to `false` disables all of them at once. The `callback` runs
when the command is invoked, with the editor when it accepts one argument and
with none otherwise.

# Example

    again = Action("Run again"; callback = editor -> rerun_tasks!(find_task_group("T1"; editor); editor))
    open_pane!(WidgetButton(again); title = "Run again")

`shortcut` is a `KeyDownPattern` (build one with [`Shortcut`]); `icon` is the
name of an icon drawn before the label. A click invokes it through
[`InvokeActionOperation`].

See also `WidgetButton`, which shows one.

For the assistant.
"""
@document struct Action
    label::Any
    icon::Any
    enabled::Bool
    shortcut::Any
    callback::Any
end

function Action(label;
               icon=nothing,
               enabled::Bool=true,
               shortcut=nothing,
               callback=nothing)
    Action(Cell(label), Cell(icon), Cell(enabled), Cell(shortcut), Cell(callback))
end

"""
    show(io::IO, x::Action)

The generic document rendering, with the `callback` named rather than printed.

A callback is a closure, and printing a closure prints what it captured. An
action a projection reader builds captures the io map and the document under
it, so the generic `show` turns one command into megabytes of text — which the
editor then pays for on every operation it logs. Everything else an action
carries is small, so the other fields print as they always did.
"""
function Base.show(io::IO, x::Action)
    depth = get(io, :document_depth, 0)
    print(io, "Action(")
    if depth ≥ DOCUMENT_SHOW_MAX_DEPTH
        print(io, "…")
    else
        inner = IOContext(io, :document_depth => depth + 1)
        first = true
        for f in fieldnames(typeof(x))
            is_view_state_field(f) && continue
            first || print(io, ", ")
            if f === :callback
                print(io, getproperty(x, f) === nothing ? "nothing" : "callback")
            else
                show(inner, getproperty(x, f))
            end
            first = false
        end
    end
    print(io, ")")
end

# How a control acquires its `Action` — the one place the sugar forms resolve.
#
# A bound `Action` (passed as `action =`, `command =`, or the positional
# content) is the source of truth and passes through untouched; a control never
# writes to a shared action, so an own label/icon that DIFFERS from the bound
# action's has nowhere to live and errors loudly (make a second `Action`
# sharing the callback instead). A bare callable — or nothing, for an inert
# control — is folded together with the control's own `content`/`icon` into a
# fresh `Action`, whose cells then ARE the storage: there is exactly one home
# for the command's appearance, and the printers need no precedence rule.
function resolve_action(content, icon, action)
    bound = content isa Action ? content : nothing
    behaviour = action
    if bound !== nothing
        behaviour === nothing ||
            error("the positional content is already an Action; pass no `action` beside it")
        _own_conflicts(icon, bound.icon) &&
            error("an own `icon` differing from the bound Action's cannot be kept — put it on the Action")
        return bound
    end
    if behaviour isa Action
        _own_conflicts(content, behaviour.label) &&
            error("an own content (\"$content\") differing from the bound Action's label cannot be kept — make a second Action sharing the callback")
        _own_conflicts(icon, behaviour.icon) &&
            error("an own `icon` differing from the bound Action's cannot be kept — put it on the Action")
        return behaviour
    end
    Action(content; icon = icon, callback = behaviour)
end

# An own appearance value conflicts with the bound action's only when it is
# actually saying something (a non-empty name or icon) and says something else.
# Restricted to the scalar appearance kinds on purpose: a rich content (an image,
# a nested widget) is never a duplicate of a bound action's label, and comparing
# documents for equality here would be both meaningless and expensive.
_own_conflicts(own::Union{AbstractString,Symbol}, bound) = !isempty(string(own)) && own != bound
_own_conflicts(::Any, ::Any) = false

"""
    Shortcut(key; ctrl=false, alt=false, shift=false, meta=false) -> KeyDownPattern

Build an `Action.shortcut` that matches the physical `key` with exactly the given
modifiers — e.g. `Shortcut(:s; ctrl=true)` for Ctrl+S.
"""
function Shortcut(key::Symbol; ctrl::Bool=false, alt::Bool=false, shift::Bool=false, meta::Bool=false)
    mods = Symbol[]
    ctrl  && push!(mods, :ctrl)
    shift && push!(mods, :shift)
    alt   && push!(mods, :alt)
    meta  && push!(mods, :meta)
    KeyDownPattern(key; modifiers = mods)
end

# True when `evt` fires `action`'s shortcut and the action is enabled. Reuses the
# gesture-layer `matches_gesture_pattern` (exact-modifier `KeyDownPattern` matching).
matches_action_shortcut(action::Action, evt) =
    action.shortcut !== nothing && !(action.enabled === false) && matches_gesture_pattern(action.shortcut, evt)

"""
    InvokeActionOperation(action)

Invoke an [`Action`]'s `callback` — the command shared by a menu item, a toolbar
button, and a keyboard shortcut. Called with the editor when it accepts one
argument, else with none. A disabled action, or a `nothing` callback, is a no-op.
"""
struct InvokeActionOperation <: Operation
    action::Action
end

"""
    RunCommandOperation(command)

The press of a button that starts `command`, such as a button of the toolbar of a
window: when the operation runs, the readers carry the command along the
selection of the editor, and the nearest part on that path that has a method does
it ([`read_rooted_command`](@ref)). So a button does what the key of the command
does where the person works. While nothing is selected, as in a window that no
press reached yet, the command goes to the document that the content of the shell
of the window stands for, which holds its tabs, when the editor has one shell. So
the command passes the wrappers around the tabs, such as the undo history of the
window. A command that no part does now does nothing.
"""
struct RunCommandOperation <: Operation
    command::Command
end

function evaluate_operation(editor, operation::RunCommandOperation)
    answer = read_rooted_command(editor, _find_command_place(getfield(editor, :document)),
                                 operation.command)
    answer === nothing || evaluate_operation(editor, answer)
    nothing
end

# The place of a command of the window, from `root`: the selection, else the
# document that the content of the only shell of the document stands for, inside
# the wrappers around it such as the undo history of the window, else the root.
function _find_command_place(root)
    selection = get_selection(root)
    selection === nothing || return strip_reference_types(selection)
    shells = search_references(root, node -> node isa WidgetShell;
                               walk = DocumentWalk(; descend = (parent, child) -> !(parent isa WidgetShell)),
                               limit = 2)
    length(shells) == 1 || return EmptyReference()
    _extend_to_wrapped_document(root, extend_reference(strip_reference_types(only(shells)),
                                                       FieldReferenceStep("content")))
end

# `place`, a path from `root`, extended to the document that the node at `place`
# stands for (`get_wrapped_document`), inside the wrappers around it, such as the
# undo history of a window around its tabs.
function _extend_to_wrapped_document(root, place::Reference)
    node = evaluate_reference(root, place)
    held = get_wrapped_document(node)
    held === node && return place
    inside = search_references(node, candidate -> candidate === held; limit = 1)
    isempty(inside) ? place : concat_references(place, strip_reference_types(only(inside)))
end

# The operations of this package name their SUBJECT and not a place: the action
# to invoke, the tabbed pane whose tab to close, the split whose divider moved.
# There is nothing for a projection to re-root and nothing for one to place, so
# they travel up the chain as they are — which is what lets a button rendered
# inside a document reach the editor at all. Without this the generic reader of
# `Projection` drops every one of them, and a control inside a card, a pane or a
# page is dead while it looks and draws exactly right.
OperationModule.is_self_contained_operation(::Union{
    InvokeActionOperation, RunCommandOperation, CloseTabOperation, OpenTabOperation,
    DragTabOperation, DropTabOperation, StartSplitterDragOperation,
    ResizeSplitPaneOperation, EndSplitterDragOperation,
    SetSplitterUnderPointerOperation}) = true

"""
    _write_view_state(widget, field, value) -> ReplaceViewStateOperation

The write of a widget's pointer state — `pressed`, a slider's
`dragging` — marked as view state, so a history never records it.
"""
_write_view_state(widget, field::AbstractString, value) =
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(widget, field, value))

# ── Dormant selections ─────────────────────────────────────────────────────
#
# A tabbed pane shows the tab its own selection names, so clearing that selection
# makes it forget which tab it was showing, and forget the caret inside that tab
# with it. Both keep what the live selection leaves behind.
#
# The pane answers as well as the page because the two sit on opposite sides of
# the divergence: switching tabs diverges at the pane's own `selector_element_pairs`
# collection, where the abandoned branch starts at the page, while a selection
# leaving the pane altogether diverges above it.
has_dormant_selection(::WidgetTabbedPane) = true
has_dormant_selection(::WidgetTabPage) = true
# A split pane's selection names which side had the focus, so the same holds for a
# nested split when the focus comes back from outside it.
has_dormant_selection(::WidgetSplitPane) = true
# A find bar view keeps the caret of the bar while the caret is in the content,
# and the caret of the content while it is in the bar, so its keys put the caret
# back where it was.
has_dormant_selection(::FindBarView) = true

# ── Operation evaluation ───────────────────────────────────────────────────

# The three strip reports are inert when nothing claimed them. A press on a close
# button with no projection above to say what closing means must do nothing — the
# report reached the editor because no one answered it, which is not an error.
"""
    evaluate_operation(op)

Apply a widget operation.
"""
evaluate_operation(editor, op::CloseTabOperation) = nothing
evaluate_operation(editor, op::OpenTabOperation) = nothing
evaluate_operation(editor, op::DragTabOperation) = nothing
evaluate_operation(editor, op::DropTabOperation) = nothing

function evaluate_operation(editor, op::StartSplitterDragOperation)
    split = op.split
    sizes = split.sizes
    # Materialise `sizes` from the measured slot extents so the first drag has
    # concrete cells to mutate (otherwise the slot falls back to a fixed size).
    if isempty(sizes) || length(sizes) < length(op.slot_sizes)
        sizes.elements = Cell[Cell(s) for s in op.slot_sizes]
    end
    # Keep the per-slot pin vector the same length as `sizes`.
    pinned = split.pinned
    if length(pinned) != length(sizes)
        pinned.elements = Cell[Cell(false) for _ in 1:length(sizes)]
    end
    k = op.splitter_index
    split.active_splitter = k
    split.drag_anchor = (coord = op.anchor_coord,
                         size_a = Int(sizes[k]),
                         size_b = Int(sizes[k + 1]))
end

function evaluate_operation(editor, op::ResizeSplitPaneOperation)
    split = op.split
    sizes = split.sizes
    k = op.splitter_index
    sizes[k] == op.new_size_a || (sizes[k] = op.new_size_a)
    sizes[k + 1] == op.new_size_b || (sizes[k + 1] = op.new_size_b)
    # Pin every slot but the last. A pinned slot keeps its size exactly, and the
    # last slot takes the rest of the total, so the drag is exact, and a later
    # change of the total, such as a resize of the window, goes to the last slot.
    pinned = split.pinned
    if length(pinned) >= k + 1
        for i in 1:(length(pinned) - 1)
            pinned[i] === true || (pinned[i] = true)
        end
    end
end

function evaluate_operation(editor, op::SetSplitterUnderPointerOperation)
    op.split.splitter_under_pointer == op.splitter_index ||
        (op.split.splitter_under_pointer = op.splitter_index)
end

function evaluate_operation(editor, op::EndSplitterDragOperation)
    op.split.active_splitter = 0
    op.split.drag_anchor = nothing
end

# The width operation names its table, so it travels up a chain as it is, and the
# owner of a table whose columns are a list reads it on the way.
is_self_contained_operation(::SetTableColumnWidthOperation) = true

# The opening, the commit and the drop of a cell name their table, so they travel
# up a chain as they are, and the owner that holds the cell open converts them;
# one that reaches the root found no owner, and does nothing.
is_self_contained_operation(::Union{EditTableCellOperation,CommitTableCellOperation,
                                    DropTableCellOperation}) = true
evaluate_operation(editor, ::Union{EditTableCellOperation,CommitTableCellOperation,DropTableCellOperation}) = nothing

function evaluate_operation(editor, op::SetTableColumnWidthOperation)
    table = op.table
    columns = table.columns
    (columns isa ListNode || op.column < 1) && return nothing
    if !(columns isa AbstractVector && op.column <= length(columns))
        count = max(op.column, something(_count_table_columns(columns), 0))
        has(c) = columns isa AbstractVector ? c <= length(columns) :
                 (columns.count === nothing || c <= columns.count)
        columns = Any[has(c) ? columns[c] : WidgetTableColumn() for c in 1:count]
        table.columns = columns
    end
    column = columns[op.column]
    width = Fixed(op.width)
    column.policy == width && return nothing
    column.policy = width
    nothing
end

function evaluate_operation(editor, op::InvokeActionOperation)
    action = op.action
    action.enabled === false && return        # a disabled action is inert
    callback = action.callback
    callback === nothing && return
    # A callback can be newer than the loop that presses it: a closure typed into
    # the evaluator, or written by the assistant, is made after the loop was
    # compiled. From the loop's own world `applicable` answers false for it, so
    # the check and the call both run in the latest world.
    if Base.invokelatest(applicable, callback, editor)
        Base.invokelatest(callback, editor)
    elseif Base.invokelatest(applicable, callback)
        Base.invokelatest(callback)
    end
end

# ── Focus traversal (Stage 2): which widgets are Tab stops ──────────────────
#
# The walk itself is generic and lives in `FocusModule`. This is the widget
# domain's one answer to its open trait. See plan/done/widget-focus-traversal.md.

# The interactive widget types that are Tab stops — exactly the Stage-1
# `enabled`-bearing leaves. A disabled instance is *not* a stop.
const FocusableWidget = Union{WidgetButton, WidgetCheckbox, WidgetText,
    WidgetTextarea, WidgetSelect, WidgetSwitch, WidgetSlider, WidgetSpinBox,
    WidgetToggle, WidgetToggleGroup, WidgetRadioGroup, WidgetMenuItem,
    WidgetToolbarItem}

# Every FocusableWidget carries the `enabled` cell, so the read is safe.
FocusModule.is_focusable_document(w::FocusableWidget) = !(getfield(w, :enabled)[] === false)
FocusModule.is_focusable_document(w::WidgetToolbarItem) =
    getfield(w, :focusable)[] && !(getfield(w, :enabled)[] === false)

# A link is a stop while it opens something, so Return reaches it.
FocusModule.is_focusable_document(w::WidgetLink) = !(getfield(w, :enabled)[] === false)

# ── What a widget says about itself ──────────────────────────────────────────

# A widget stores what it says about itself, where every other document computes
# it: whoever places a widget knows why it is there, and the widget does not. Both
# fields hold `nothing` until somebody sets one. A `String` is the text of a
# `TooltipNote`, because most tooltips are one line and
# `tooltip = "Run the selected configurations"` is what a caller wants to write;
# any other document, a note too, says itself. A function with no argument makes
# the note when the pointer rests, so a part reads its facts only when a person
# asks, and a fact that changes often costs nothing before that.
_find_widget_tooltip(widget::WidgetDocument) = _as_tooltip_document(widget.tooltip)

_as_tooltip_document(::Nothing) = nothing
_as_tooltip_document(text::AbstractString) = isempty(text) ? nothing : TooltipNote(; text = String(text))
_as_tooltip_document(make::Function) = _as_tooltip_document(make())
_as_tooltip_document(document) = document

# A control of an action says a note: the label of the action is its title, the
# key of the action its key cap, and the tooltip of the control its text. A
# control that shows its label says nothing more with no tooltip of its own; a
# control that shows only a picture says its label and its key all the same.
function _make_action_note(action::Action, tooltip; shows_label::Bool)
    tooltip === nothing || tooltip isa AbstractString || return _as_tooltip_document(tooltip)
    text = tooltip === nothing || isempty(tooltip) ? nothing : String(tooltip)
    text === nothing && shows_label && return nothing
    label = action.label
    title = !(label isa AbstractString) ? label : isempty(label) ? nothing : String(label)
    keys = action.shortcut === nothing ? Any[] : Any[action.shortcut]
    title === nothing && text === nothing && isempty(keys) && return nothing
    TooltipNote(; title, keys, text)
end

# A toolbar item shows only a picture.
_find_widget_tooltip(item::WidgetToolbarItem) = _make_action_note(item.action, item.tooltip; shows_label = false)

_find_widget_tooltip(item::WidgetMenuItem) = _make_action_note(item.action, item.tooltip; shows_label = true)

# A button with an empty label shows only its icon.
_find_widget_tooltip(button::WidgetButton) =
    _make_action_note(button.action, button.tooltip; shows_label = _has_action_label(button.action))

_has_action_label(action::Action) = !(action.label isa AbstractString && isempty(action.label))

# A widget says it when the pointer rests on it: the dwell is a gesture of every
# widget, and a command runs it on the selected one.
get_document_gesture_bindings_own(::Type{WidgetDocument}) =
    GestureBinding[make_tooltip_binding(_find_widget_tooltip)]

# The shell is the window's own frame, so the menu it holds is the window's. A
# right click anywhere in the window reaches the shell last, so its menu is the
# outermost layer of a context menu, which F2 shows from any part of the window.
compute_context_menu(shell::WidgetShell) = shell.context_menu

# Ctrl+Q quits the editor from anywhere in the window: the shell is the nearest
# part of the window on the path of every key. The screen reads the input of its
# windows, which no key pattern matches, so the command is the shell's.
@command QuitEditorCommand "Quit the editor"

make_command_operation(::QuitEditorCommand, ::WidgetShell, place) = QuitEditorOperation()

get_document_gesture_bindings_own(::Type{WidgetShell}) =
    GestureBinding[GestureBinding(KeyDownPattern(:q; modifiers = [:ctrl]), QuitEditorCommand();
                                  domain = "WidgetShell"),
                   make_context_menu_binding(compute_context_menu;
                                             description = "Show the window menu")]

# A right click over the child of a `WidgetContextMenu` opens the menu that the
# wrapper gives the child; a disabled wrapper has none.
get_document_gesture_bindings_own(::Type{WidgetContextMenu}) =
    GestureBinding[make_context_menu_binding(_find_widget_context_menu)]

_find_widget_context_menu(widget::WidgetContextMenu) =
    widget.enabled === false ? nothing : widget.menu

# A shell wraps the window's own document in the chrome it is drawn in, and it is
# transparent to everything that reads the tree rather than the picture: a verb
# that asks for the pane tree, a save that looks for the files a window holds.
get_wrapped_document(shell::WidgetShell) = get_wrapped_document(shell.content)

# A saved user interface holds the window a person arranged, with its size, its
# margins and its style, and not the bands around it. The bands are what the
# binary offers, built fresh from its own vocabulary every time it starts, so
# that one binary's menu is not in a file that another binary opens: the menus
# and the toolbar hold actions with callbacks, the status bar holds computations
# that a file would freeze, and the overlay is a tooltip that shows for a moment.
# On open, a size that the application gives wins over the saved one.
pred_arguments(shell::WidgetShell) =
    (shell.content,), _get_field_keywords(shell, (:overlay, :menu_bar, :toolbar,
                                                  :context_menu, :status_bar))

# A saved window keeps a scroll pane whole: what it holds, its size, and where it
# was scrolled, but not the run of the wheel. A list of the Help menu is a tab of
# this kind.
pred_arguments(pane::WidgetScrollPane) =
    (pane.content,), _get_field_keywords(pane, (:wheel_run, :at_natural_size))

# The size of the content is a choice of the view of a pane, and no part of what it holds.
get_view_state_fields(::Type{<:WidgetScrollPane}) = (:at_natural_size,)

# A transform pane writes what it holds first, as its constructor takes it, and
# its other fields, but the run of the wheel.
pred_arguments(pane::WidgetTransformPane) = (pane.content,), _get_field_keywords(pane, (:wheel_run,))

# The scroll, the first row in view, the rows in view and the drag of a column
# edge are what a person did to the view of a table, and no part of what it holds.
get_view_state_fields(::Type{<:WidgetTable}) = (:scroll_position, :top_row, :shown, :column_drag)

# The offset of a text in a field that cuts it follows the caret, and is no part of
# what the field holds.
get_view_state_fields(::Type{<:WidgetTabbedPane}) = (:tab_scroll, :scrolled_tab, :drop_place)
get_view_state_fields(::Type{<:WidgetText}) = (:scroll_position, :wheel_run, :scrolled_selection)
get_view_state_fields(::Type{<:WidgetTextarea}) = (:scroll_position, :wheel_run, :scrolled_selection)

# A saved table keeps its headers and its cells. The counts of its rows and of
# its columns, which a table without data for them derives from the cells and the
# headers, are built again when the file loads; the data of a row or a column is
# kept.
pred_arguments(table::WidgetTable) =
    (), filter(keyword -> !(last(keyword) isa Union{WidgetTableRows,WidgetTableColumns}),
               last(invoke(pred_arguments, Tuple{Any}, table)))

# The keywords that a file writes for `widget` by default, but for its content,
# which is written as the first argument, and for the fields `left_out`.
_get_field_keywords(widget::WidgetDocument, left_out::Tuple) =
    filter(keyword -> first(keyword) !== :content && !(first(keyword) in left_out),
           last(invoke(pred_arguments, Tuple{Any}, widget)))

# A person sees through a scroll pane to what it shows, which names the pane, and a
# tab of the pane takes an opened file when what the pane shows takes one.
get_edited_field(::WidgetScrollPane) = :content
get_document_title(pane::WidgetScrollPane) = get_document_title(pane.content)
accepts_opened_file(pane::WidgetScrollPane) = accepts_opened_file(pane.content)

# A person sees through a transform pane to what it zooms, as through a scroll pane.
get_edited_field(::WidgetTransformPane) = :content

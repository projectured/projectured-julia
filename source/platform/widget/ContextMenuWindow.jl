# Fragment of `WidgetModule` — the wrapper at the screen that keeps the context
# menu window.

# What the context menu window shows: the first `shown` of `layers`, the
# `(title, menu, below)` triples of an `OpenContextMenuOperation`, the nearest
# part first.
# One layer is the menu of its part as it is. More layers are one `WidgetMenu`
# with the items of each layer in their order: a separator stands between two
# layers, and each layer starts with a mark that names its part, a disabled item
# with the title.
function _make_context_menu_content(layers, shown::Int)
    shown == 1 && return first(layers)[2]
    elements = Any[]
    for index in 1:shown
        title, menu = layers[index]
        index > 1 && push!(elements, WidgetSeparator())
        push!(elements, WidgetMenuItem(title; enabled = false))
        menu isa WidgetMenu ? append!(elements, collect(menu.elements)) :
                              push!(elements, menu)
    end
    WidgetMenu(elements)
end

"""
    ContextMenuWindowState(; content)

The state of the context menu window, around `content`. A view state operation
writes each field, so a history does not record it:

- `layers` — the `(title, menu, below)` triples of the open menu, the nearest
  part first;
- `shown` — how many layers the window shows; `0` when no menu is open;
- `source` — the path of the part that the menu belongs to, from the state,
  through `content`;
- `window` — the `OpenWindowOperation` that opened the window last, which F2 and
  Shift+F2 open again with other content (`show_window_layers`).
"""
@document struct ContextMenuWindowState <: Document
    content::Document
    layers::Any = Tuple{String,Document,Int}[]
    shown::Int = 0
    source::Any = nothing
    window::Any = nothing
end

get_wrapped_document(state::ContextMenuWindowState) = get_wrapped_document(state.content)

"""
    ContextMenuWindowProjection(; inner, id = :widget_popup, theme = nothing)

Show the content of a [`ContextMenuWindowState`](@ref) through `inner`, and keep
the context menu window: the one place that opens it, because a window belongs
to the screen.

**Opening.** The meaning is not here: a part answers a right click with an
[`OpenContextMenuOperation`](@ref) from its own gesture table
([`make_context_menu_binding`](@ref)), and each part around it adds its menu.
This projection takes that operation out of the answer and opens a popup window
with the nearest menu below and right of the point of the click, in screen
coordinates. A command that runs the binding answers with no point, and the
window opens below the part, with the left edges aligned, so it does not cover
the part, `popup_gap` below it. A menu with a placement of its own opens where
that placement puts it. Each place is a placement (`compute_anchored_place`), so
a menu with no room below goes above, and slides inside the area of the display.
A menu whose open names the part that opens it (`RecordPopupOpenerOperation`), as
a name of a menu bar does, opens a window with that part as its opener: the window
manager sends a Left or a Right that the menu does not answer to that part, and a
click on that part closes the menu.
The window takes the extent of the menu, up to
the `context_menu_maximum_size` of the widget theme. `theme` is a `WidgetTheme`,
scaled or not, or `nothing` for the default theme; the projection holds the
maximum size and the popup gap that it reads from it, and reads them each time it
opens a window.

**Closing.** The window is a popup that dismisses itself, with the id of the
popups of the widgets, `:widget_popup`. So the window manager closes it on a
press in another window, on Escape and on the loss of the focus, and a choice of
an item closes it, because an item closes `:widget_popup`. This projection
forgets its layers when the window is gone.

**More and fewer.** F2 shows the menu of the next part outward, and Shift+F2 one
fewer. While more than one menu shows, each starts with a mark that names its
part, and a separator stands between two of them. The state document declares
both keys in its gesture table, so the gesture help lists them.

**Keys.** The window is a popup, so the window under it keeps the focus. While
the window is open, a key of that window goes first to the content of the
menu, after F2 and Shift+F2: a menu that answers a key, such as a list that a
person types into, takes it, and a key that the menu does not answer goes on. A
list that a person types into, and that edits no part, opens its window with the
selection at the end of its typed text (`selection` of `OpenWindowOperation`), so
the text domain edits the typed text; the window manager gives the selection back
when the window closes.

Sit it around the screen, inside the gesture tracker, as the tooltip window
sits. The screen gives the right click to the part at its point.
"""
struct ContextMenuWindowProjection <: Projection
    inner::Projection
    id::Symbol
    maximum_size::Any       # the largest size of a menu, a `Point2D` or a cell of one
    popup_gap::Any          # between the part and a menu below it, a number or a cell
end

ContextMenuWindowProjection(; inner::Projection, id::Symbol = :widget_popup,
                              theme = nothing) =
    ContextMenuWindowProjection(inner, id, get_widget_style(theme, :context_menu_maximum_size),
                                get_widget_style(theme, :popup_gap))

# `output` forwards the output of the content reactively, so the IoMap keeps its
# identity while the content re-derives, and a swap of the content rebuilds the
# child.
@iomap struct ContextMenuWindowIoMap
    projection::Any
    input::Any
    output::Any
    child_iomap::Any
end

ProjectionModule.get_child_iomaps(iomap::ContextMenuWindowIoMap) = Any[iomap.child_iomap]

# ── Printer (transparent) ─────────────────────────────────────────────────

function print_document(p::ContextMenuWindowProjection, recursion,
                        input::ContextMenuWindowState, ctx::PrinterContext)
    child = make_reconciled_child_iomap_cell(() -> input.content,
                                  content -> print_document(p.inner, recursion, content,
                                                            ctx))
    ContextMenuWindowIoMap(p, input, Cell(@computation child[].output), child)
end

# ── The keys of an open menu ──────────────────────────────────────────────

# F2 shows one more menu and Shift+F2 one fewer, while the menu window is open.
get_document_gesture_bindings_own(::Type{ContextMenuWindowState}) =
    make_window_layer_bindings(_make_context_menu_content; domain = "context menu")

# ── Reader ────────────────────────────────────────────────────────────────

function read_intent(p::ContextMenuWindowProjection, recursion, change::Intent,
                     iomap::ContextMenuWindowIoMap)
    change.route === nothing || return _read_routed_menu(p, recursion, change, iomap)
    input = change.gesture
    state = iomap.input
    event = input isa WindowInput ? input.event : nothing
    if event !== nothing && _is_menu_window_open(state)
        own = read_bound_gesture(state, event, nothing)
        own === nothing || return Intent(input, own)
        key = _read_menu_key(p, recursion, iomap, input)
        key === nothing ||
            return Intent(input, _join_menu_operations(key, _is_menu_window_open(state) ? nothing :
                                                            _forget_context_menu(state)))
    end
    menu, rest = _take_context_menu(_read_menu_content(p, recursion, change, iomap))
    rest = _lift_menu_part_edits(p, recursion, iomap, rest)
    # An item that opens a menu of its own, such as Add… of a row, answers it lifted.
    menu === nothing && ((menu, rest) = _take_context_menu(rest))
    own = if menu !== nothing
        _open_context_menu(p, recursion, iomap, menu)
    elseif event !== nothing && state.shown > 0 && !_is_menu_window_open(state)
        _forget_context_menu(state)
    end
    Intent(input, _join_menu_operations(rest, own))
end

# A key of the window under the open menu, read by the content of the menu window
# first: the window under it keeps the focus, so the menu gets no key of its own.
# The answer of the menu, with each edit of the part that it made lifted, or
# `nothing` when the menu does not answer the key, which then goes on. A key that
# closes the window, such as Escape or Return on a row, makes the state forget it.
function _read_menu_key(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                        input::WindowInput)
    event = input.event
    menu = iomap.input.window.id
    (event isa Union{KeyDown, KeyPress} && input.window_id !== menu) || return nothing
    answer = _read_menu_content(p, recursion, Intent(WindowInput(menu, event)), iomap)
    answer isa Operation || return nothing
    _lift_menu_part_edits(p, recursion, iomap, answer)
end

# A change with a route, such as a command that runs a binding on a part with no
# pointer: a menu in the answer opens the window, as the answer to a click does.
function _read_routed_menu(p::ContextMenuWindowProjection, recursion, change::Intent,
                           iomap::ContextMenuWindowIoMap)
    answer = read_routed_child(recursion, change, iomap)
    answer isa Intent || return answer
    menu, rest = _take_context_menu(answer.operation)
    menu === nothing && return answer
    opened = _open_context_menu(p, recursion, iomap, menu)
    Intent(answer.gesture, _join_menu_operations(rest, opened),
           answer.description, answer.domain, answer.route)
end

# ── The commands of the items ─────────────────────────────────────────────

# `menu` with the source that its commands go along: a menu of the selected part
# takes the selection of the state, the place that a key goes to. While nothing is
# selected, it takes the document that the content of the shell of the window of
# the menu stands for, which holds the tabs of the window, else its own source.
function _with_menu_source(state::ContextMenuWindowState, menu::OpenContextMenuOperation)
    menu.selected || return menu
    selection = get_selection(state)
    source = selection !== nothing ? strip_reference_types(selection) :
             something(_find_shell_content_source(state, menu.source), menu.source)
    OpenContextMenuOperation(menu.layers, source, menu.point, menu.placement, menu.selected)
end

# The document that the content of the nearest shell on `source`, a path from the
# state, stands for, inside the wrappers around it, as a path from the state, or
# `nothing` when no shell is on the path. A menu of the bar has its source in the
# bar, which is a part of the shell of its window.
function _find_shell_content_source(state::ContextMenuWindowState, source::Reference)
    steps = get_reference_steps(strip_reference_types(source))
    node = state
    shell_count = 0
    for (count, step) in enumerate(steps)
        node = evaluate_reference(node, extend_reference(EmptyReference(), step), nothing)
        node === nothing && break
        node isa WidgetShell && (shell_count = count)
    end
    shell_count == 0 && return nothing
    _extend_to_wrapped_document(state, extend_reference(EmptyReference(), steps[1:shell_count]...,
                                                        FieldReferenceStep("content")))
end

# `menu` with the command of each item done at the part of its layer, once, when
# the menu opens: the part of a layer is the source without the steps below that
# part. Each item that names a command keeps what the part made of it, and the
# keys of the command; an item whose command no part does now is greyed. A choice
# of the item then answers what it keeps (`RunMenuCommandOperation`).
function _read_menu_commands(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                             menu::OpenContextMenuOperation)
    steps = get_reference_steps(strip_reference_types(menu.source))
    layers = Tuple{String,Document,Int}[
        (title, _read_item_commands(p, recursion, iomap, content, steps[1:(length(steps) - below)]), below)
        for (title, content, below) in menu.layers]
    OpenContextMenuOperation(layers, menu.source, menu.point, menu.placement, menu.selected)
end

function _read_item_commands(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                             menu::WidgetMenu, steps)
    elements = collect(menu.elements)
    read = Any[_read_item_commands(p, recursion, iomap, element, steps) for element in elements]
    all(i -> read[i] === elements[i], eachindex(elements)) && return menu
    WidgetMenu(read; orientation = menu.orientation, highlighted = menu.highlighted,
               minimum_width = menu.minimum_width, visible = menu.visible, margin = menu.margin,
               border = menu.border, padding = menu.padding, style = menu.style,
               tooltip = menu.tooltip)
end
function _read_item_commands(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                             item::WidgetMenuItem, steps)
    command = item.command
    submenu = item.submenu
    read = submenu === nothing ? nothing : _read_item_commands(p, recursion, iomap, submenu, steps)
    command === nothing && read === submenu && return item
    operation = command === nothing ? item.operation : _read_menu_command(p, recursion, iomap, command, steps)
    keys = command === nothing ? item.keys : _find_menu_command_keys(iomap.input, command, steps)
    with_menu_item_command_answer(item, operation, keys; submenu = read)
end
_read_item_commands(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap, element, steps) =
    element

# What the part at `steps`, a path from the state through its content, makes of
# `command`, as an operation from the state: the readers of the content carry the
# command down the path, and the nearest part that has a method does it at the
# rest of the path. `nothing` when no part does it now.
function _read_menu_command(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                            command::Command, steps)
    (isempty(steps) || steps[1] != FieldReferenceStep("content")) && return nothing
    place = extend_reference(EmptyReference(), steps[2:end]...)
    answer = read_intent(p.inner, recursion,
                         Intent(command, nothing, describe_command(command), "", place),
                         iomap.child_iomap)
    operation = answer isa Intent ? answer.operation : answer
    operation isa Operation ? reroot_operation(operation, (FieldReferenceStep("content"),)) : nothing
end

# The keys that start `command` in the nearest document on `steps` from `state`
# whose table has a binding of it, or none.
function _find_menu_command_keys(state::ContextMenuWindowState, command::Command, steps)
    nodes = Any[state]
    node = state
    for step in steps
        node = evaluate_reference(node, extend_reference(EmptyReference(), step), nothing)
        node === nothing && break
        push!(nodes, node)
    end
    for node in Iterators.reverse(nodes)
        node isa Document || continue
        keys = collect_command_keys(typeof(node), command)
        isempty(keys) || return keys
    end
    GesturePattern[]
end

# `operation` with each edit of a part that an item of the menu made lifted from
# that part (`_lift_menu_part_edit`); an edit that no place lifts is dropped. The
# choice of an item that names a command is the operation that the item keeps.
_lift_menu_part_edits(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap, operation) =
    operation
_lift_menu_part_edits(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                      operation::EditMenuPartOperation) =
    _lift_menu_part_edit(p, recursion, iomap, operation)
# The choice of an item that names a command: what the part made of the command
# when the menu opened, which is an operation from the state already.
_lift_menu_part_edits(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                      operation::RunMenuCommandOperation) =
    operation.operation
function _lift_menu_part_edits(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                               operation::CompoundOperation)
    members = Any[_lift_menu_part_edits(p, recursion, iomap, member) for member in operation.operations]
    CompoundOperation(Any[member for member in members if member !== nothing])
end

# The edit of the part that the menu of the item belongs to, lifted from that part
# through the readers of the content, as an operation from the state: from the
# part outward, the first place from which the readers carry it, as
# `find_rooted_operation` looks, with the operation rerooted by the steps from
# that place to the part. The part is the source without the steps below the part
# of the layer that holds the item. `nothing` when no place does, or no menu has a
# part.
function _lift_menu_part_edit(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                              edit::EditMenuPartOperation)
    source = iomap.input.source
    source isa Reference || return nothing
    steps = get_reference_steps(strip_reference_types(source))
    (isempty(steps) || steps[1] != FieldReferenceStep("content")) && return nothing
    steps = steps[2:end]
    part = length(steps) - _find_item_layer_below(iomap.input.layers, edit.operation)
    for depth in part:-1:1
        place = extend_reference(EmptyReference(), steps[1:depth]...)
        operation = reroot_operation(edit.operation, Tuple(steps[(depth + 1):part]))
        answer = read_intent(p.inner, recursion, Intent(nothing, operation, edit.description, "", place),
                             iomap.child_iomap)
        lifted = answer isa Intent ? answer.operation : answer
        lifted isa Operation && return reroot_operation(lifted, (FieldReferenceStep("content"),))
    end
    nothing
end

# The answer of the content to `change`, as an operation from the state. The reader
# reads the table of the state itself, while the menu window is open, so the level of
# the state has no rules of its own for the passing.
read_gesture(::ContextMenuWindowProjection, ::ContextMenuWindowIoMap, gesture; answer = nothing) = nothing

_read_menu_content(p::ContextMenuWindowProjection, recursion, change::Intent, iomap::ContextMenuWindowIoMap) =
    read_child_intent(p, recursion, change, iomap, iomap.child_iomap, (FieldReferenceStep("content"),);
                      read_child = (_, r, c, child) -> read_routed_intent(p.inner, r, c, child)).operation

# Whether the screen that the state wraps holds the window that the state opened,
# with what the state put in it: a popup of another widget has the same id.
function _is_menu_window_open(state::ContextMenuWindowState)
    state.shown > 0 || return false
    opened = state.window
    screen = get_wrapped_document(state)
    hasproperty(screen, :windows) || return false
    any(window -> window isa WindowDocument && window.id === opened.id &&
                  window.content === opened.content,
        screen.windows)
end

# A write of one field of the state, which a history does not record.
_write_menu_state(state::ContextMenuWindowState, field::AbstractString, value) =
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(state, field, value))

# The operations in order, without the ones that are `nothing`, as one operation.
function _join_menu_operations(operations...)
    kept = Any[operation for operation in operations if operation !== nothing]
    isempty(kept) ? nothing : length(kept) == 1 ? kept[1] : CompoundOperation(kept)
end

# The menu in `answer`, and what is left of `answer` without it.
_take_context_menu(answer::OpenContextMenuOperation) = (answer, nothing)
# The open of a menu that names the part that opens it: the menu with that name
# around it, so the window of the menu names that part too.
function _take_context_menu(answer::RecordPopupOpenerOperation)
    menu, left = _take_context_menu(get_wrapped_operation(answer))
    menu === nothing && return (nothing, answer)
    (rewrap_operation(answer, menu), left)
end
# A wrapper, such as a write of view state or the record of an undo step: the menu
# inside it, and the wrapper around what is left.
function _take_context_menu(answer::WrappingOperation)
    menu, left = _take_context_menu(get_wrapped_operation(answer))
    menu === nothing && return (nothing, answer)
    (menu, left === nothing ? nothing : rewrap_operation(answer, left))
end
function _take_context_menu(answer::CompoundOperation)
    menu, rest = nothing, Any[]
    for operation in answer.operations
        found, left = _take_context_menu(operation)
        menu === nothing && found !== nothing && (menu = found)
        left === nothing || push!(rest, left)
    end
    menu, _join_menu_operations(rest...)
end
_take_context_menu(answer) = (nothing, answer)

# Open the window of `menu`, with the source that its commands go along, and the
# command of each item read. A menu that names the part that opens it
# (`RecordPopupOpenerOperation`) opens a window that names that part as its opener.
_open_context_menu(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                   menu::OpenContextMenuOperation) =
    _open_menu_window(p, iomap, _read_menu_commands(p, recursion, iomap, _with_menu_source(iomap.input, menu)))
_open_context_menu(p::ContextMenuWindowProjection, recursion, iomap::ContextMenuWindowIoMap,
                   menu::RecordPopupOpenerOperation) =
    rewrap_operation(menu, _open_context_menu(p, recursion, iomap, get_wrapped_operation(menu)))

# Open the window of `menu`, and keep what it shows. Its placement puts it, and
# while the placement answers no place, the window stands at the point of the
# click, or at the corner of the screen.
function _open_menu_window(p::ContextMenuWindowProjection, iomap::ContextMenuWindowIoMap,
                           menu::OpenContextMenuOperation)
    state = iomap.input
    size = unwrap_cell(p.maximum_size)
    maximum_size = (Int(size.x[]), Int(size.y[]))
    x, y = menu.point === nothing ? (0, 0) : menu.point
    content = _make_context_menu_content(menu.layers, 1)
    window = OpenWindowOperation(; id = p.id, title = "context menu", x = x, y = y,
                                   width = maximum_size[1], height = maximum_size[2],
                                   maximum_size, style = :popup,
                                   auto_dismiss = true,
                                   placement = _make_menu_placement(p, state, menu),
                                   content, selection = _find_window_selection(content))
    CompoundOperation(Any[_write_menu_state(state, "layers", menu.layers),
                          _write_menu_state(state, "shown", 1),
                          _write_menu_state(state, "source",
                                            strip_reference_types(menu.source)),
                          _write_menu_state(state, "window", window),
                          window])
end

# The placement of the window of `menu`: its own placement function applied to
# the reference of the part from the screen; else below and right of the point of
# the click; else below the part, `popup_gap` under it. `nothing` when the menu has
# no point and its part is on no screen. The source of the menu is a path from the
# state, through the wrappers between the state and the screen.
function _make_menu_placement(p::ContextMenuWindowProjection, state::ContextMenuWindowState,
                              menu::OpenContextMenuOperation)
    if menu.placement === nothing && menu.point !== nothing
        anchor = (x = menu.point[1], y = menu.point[2], width = 0, height = 0)
        return context -> compute_anchored_place(context, anchor)
    end
    part = find_screen_reference(state, menu.source)
    part === nothing && return nothing
    menu.placement === nothing || return menu.placement(part)
    gap = Int(unwrap_cell(p.popup_gap))
    context -> (box = find_window_part_box(context, part);
                box === nothing ? nothing : compute_anchored_place(context, box; gap))
end

# The window is gone, so the state forgets what it showed.
_forget_context_menu(state::ContextMenuWindowState) =
    CompoundOperation(Any[_write_menu_state(state, "layers", Tuple{String,Document,Int}[]),
                          _write_menu_state(state, "shown", 0),
                          _write_menu_state(state, "source", nothing),
                          _write_menu_state(state, "window", nothing)])

# ── Reference mapping (transparent, through the `content` field) ───────────

function map_reference_forward(p::ContextMenuWindowProjection,
                               iomap::ContextMenuWindowIoMap, reference)
    reference isa ConcreteReference || return reference
    head = get_reference_head(reference)
    head isa FieldReferenceStep && head.name == "content" || return nothing
    map_reference_forward(p.inner, iomap.child_iomap, get_reference_tail(reference))
end

function map_reference_backward(p::ContextMenuWindowProjection,
                                iomap::ContextMenuWindowIoMap, reference)
    inner = map_reference_backward(p.inner, iomap.child_iomap, reference)
    inner === nothing ? nothing : ConcreteReference(FieldReferenceStep("content"), inner)
end

# ── The wrapper ───────────────────────────────────────────────────────────

"""
    make_context_menu_window_document(document) -> ContextMenuWindowState

Wrap `document` in the state of the context menu window. The selection of
`document` becomes the selection of the wrapper, through its `content` field.
"""
function make_context_menu_window_document(document)
    state = ContextMenuWindowState(; content = document)
    inner = get_selection(document)
    inner === nothing && return state
    content = ConcreteReference(FieldReferenceStep("content"), EmptyReference())
    replace_selection!(state, concat_references(content, strip_reference_types(inner)))
    state
end

"""
    make_context_menu_window_projection(projection; keywords...)
        -> ContextMenuWindowProjection

The projection half of the same wrapper: `projection` shows the content. The
keywords are those of [`ContextMenuWindowProjection`](@ref).
"""
make_context_menu_window_projection(projection; keywords...) =
    ContextMenuWindowProjection(; inner = projection, keywords...)

"""
    wrap_context_menu_window(document, projection; theme = nothing) -> (document, projection)

Both halves at once, the shape that `make_tracking_screen` takes in its list of
`inner_wrappers`. `theme` is the scaled `WidgetTheme` of the window.

Use it to open the menu of the part under the pointer on a right click, in a
window of its own, in every window of the screen.

# Example

    wrappers = [wrap_tooltip_window, wrap_context_menu_window]
    build_editor(document, projection; backend, window = (; inner_wrappers = wrappers))

See also `wrap_tooltip_window`, the wrapper of the tooltip window.
"""
wrap_context_menu_window(document, projection; theme = nothing) =
    (make_context_menu_window_document(document),
     make_context_menu_window_projection(projection; theme))

"""
    context_menu = true

The wrapper of `build_editor` that keeps the context menu window of the screen.
It gives [`wrap_context_menu_window`](@ref) to the wrapper of the window, which
puts it around the screen, inside the trackers and outside the tooltip window,
with the `WidgetTheme` of the appearance of the editor. It is on by default, and `context_menu = false` leaves an editor with no context
menu window.
"""
function wrap_editor!(::Val{:context_menu}, layer::Symbol, argument, parts::EditorParts)
    appearance = get(parts.arguments, :appearance, nothing)
    theme = appearance === nothing ? nothing : get_scaled_theme!(appearance, WidgetTheme)
    push!(parts.window_wrappers,
          (document, projection) -> wrap_context_menu_window(document, projection; theme))
    parts
end

get_wrapper_layers(::Val{:context_menu}) = (:window => -10,)
is_wrapper_default(::Val{:context_menu}) = true

# Fragment of `ScreenModule`.
#
# The screen-domain projection. `ScreenToScreen` owns *all* structural knowledge
# of the screen domain — `ScreenDocument` and `WindowDocument` — so that the
# domain-independent `CopyingProjection` need not. It:
#
# - copies the `ScreenDocument` shell, recursing each window through itself;
# - copies a `WindowDocument`'s metadata verbatim and recurses its `content`
#   through the outer pipeline (`recursion`), seeding the window's
#   `width`/`height` as the available layout extent so layout-aware content
#   sizes itself to the window;
# - puts a graphics content in a canvas of the window with the region of the
#   pointer shape that the screen keeps (`pointer_shape`) over it, so the path of
#   the content in the output is `content.elements[1]`;
# - on the reader side, routes an `WindowInput` to the matching window by
#   `window_id`, hands the inner event to that window's `content` reader, and
#   prepends the `windows[i].content` steps to the operation that comes back.
#
# `ScreenToScreen` is normally the `inner` of a `WindowManagingProjection`, which
# layers window-management *operations* (open/close/resize) on top. The two are
# separate concerns: structural projection here, operation interception there.
struct ScreenToScreen <: Projection end

# ── IoMaps ──────────────────────────────────────────────────────────────────

@iomap struct ScreenToScreenIoMap
    projection::ScreenToScreen
    input::Any              # ScreenDocument
    output::Any             # ScreenDocument
    window_iomaps::Cell     # Vector of ScreenWindowIoMap, one per window
end

@iomap struct ScreenWindowIoMap
    projection::ScreenToScreen
    input::Any              # WindowDocument
    output::Any             # WindowDocument
    content_iomap::Any      # iomap of the recursively-projected content
end

# ── Printer ─────────────────────────────────────────────────────────────────

function print_document(p::ScreenToScreen, recursion, input::ScreenDocument,
                        ctx::PrinterContext)
    iomap_cell = Cell(nothing)
    # Reconcile windows by identity so opening/closing a sibling reuses the
    # surviving windows' iomaps (PAR-STABLE-IOMAP-IDENTITY).
    pointer_shape = getfield(input, :pointer_shape)
    window_iomaps = make_reconciled_child_iomaps_cell(
        () -> input.windows,
        (index, x) -> _print_window(p, recursion, x,
            make_element_context(ctx, index, i -> (FieldReferenceStep("windows"), ElementReferenceStep(i))),
            pointer_shape, iomap_cell))
    out_windows = Cell(@computation CellVector(Cell[Cell(im.output) for im in window_iomaps[]]))
    paths = make_output_path_cells(input, path -> begin
        im = iomap_cell[]
        im === nothing ? nothing : map_reference_forward(p, im, path)
    end)
    output = ScreenDocument(out_windows, pointer_shape, getfield(input, :display_areas),
                            paths.selection, paths.mouse_target)
    iomap = ScreenToScreenIoMap(p, input, output, window_iomaps)
    iomap_cell[] = iomap
    iomap
end

# A window printed on its own is on no screen, so it keeps no pointer shape.
print_document(p::ScreenToScreen, recursion, input::WindowDocument, ctx::PrinterContext) =
    _print_window(p, recursion, input, ctx, Cell(nothing), nothing)

# The window `input` of a screen whose `pointer_shape` cell is `pointer_shape`, and
# whose IO map `screen_iomap` holds once the screen is printed, or `nothing` for a
# window on no screen.
function _print_window(p::ScreenToScreen, recursion, input::WindowDocument, ctx, pointer_shape::Cell,
                       screen_iomap)
    # A window of a fixed size gives its content that size as a slot, so
    # split, tabbed and scroll panes size to the window.
    #
    # A window that fits its content gives it its **minimum** and its **maximum**
    # as a range, and always that: the content draws what it needs between them,
    # and the backend gives the window the extent of what it printed. A range that
    # followed that size would chase it. So a text wraps at the maximum width, and
    # the window ends as wide as the text needed. The maximum of the input says
    # whether the window fits its content on an axis, because a placement computes
    # its bounds only once the screen is printed.
    #
    # A window that a placement places takes its place and its bounds from the
    # placement, in cells that compute them over the printed screen. Only such a
    # window has these computed cells: the window manager replaces a window that
    # gains or loses its placement, and every other window shares its cells with
    # the input, which the backend writes.
    place = _make_window_place_cells(input, screen_iomap)
    maximum_size = place.maximum_size
    offer_width = Cell(@computation((m = maximum_size[];
                                     m[1] > 0 ? m[1] : getfield(input, :width)[])))
    offer_height = Cell(@computation((m = maximum_size[];
                                      m[2] > 0 ? m[2] : getfield(input, :height)[])))
    minimum_width = Cell(@computation(place.minimum_size[][1]))
    minimum_height = Cell(@computation(place.minimum_size[][2]))
    (fits_width, fits_height) = getfield(input, :maximum_size)[] .> 0
    content_ctx = make_child_context(ctx, FieldReferenceStep("content"))
    content_ctx = fits_width ? with_size_range(content_ctx; width = (minimum_width, offer_width)) :
                               with_exact_size(content_ctx; width = offer_width)
    content_ctx = fits_height ? with_size_range(content_ctx; height = (minimum_height, offer_height)) :
                                with_exact_size(content_ctx; height = offer_height)
    # Reconcile the content by identity so replacing a same-id window's content
    # (a re-opened tooltip) re-projects it reactively; a same object mutated in
    # place reuses the iomap and re-derives
    # through its own cells. This is what lets the window manager mutate only the
    # input screen and rely on this stage to mirror the output (PAR-STABLE-IOMAP-IDENTITY).
    content_iomap = make_reconciled_child_iomap_cell(() -> input.content,
                                          c -> print_child(recursion, c, content_ctx))
    cover = _make_pointer_cover(pointer_shape)
    iomap_cell = Cell(nothing)
    paths = make_output_path_cells(input, path -> begin
        im = iomap_cell[]
        im === nothing ? nothing : map_reference_forward(p, im, path)
    end)
    # Metadata cells are shared verbatim (non-document fields), so a metadata edit on
    # the input window is reflected here through the shared cell; only the content
    # and the paths (the selection, the mouse target) are produced fresh.
    # By keyword, and not by position: a field added to `WindowDocument` shifts
    # a positional list, and `x`, `y`, `width` and `height` are all `Int`, so a
    # shifted argument would mis-size or misplace a window with no error.
    output = WindowDocument(; id = getfield(input, :id), title = getfield(input, :title),
                            x = place.x, y = place.y,
                            width = getfield(input, :width), height = getfield(input, :height),
                            minimum_size = place.minimum_size, maximum_size = place.maximum_size,
                            bg = getfield(input, :bg), style = getfield(input, :style),
                            auto_dismiss = getfield(input, :auto_dismiss),
                            modal = getfield(input, :modal),
                            placement = getfield(input, :placement),
                            content = Cell(@computation _cover_window_content(content_iomap[].output,
                                                                              cover)),
                            paths...)
    iomap = ScreenWindowIoMap(p, input, output, content_iomap)
    iomap_cell[] = iomap
    iomap
end

# The cells of the place and the bounds of the output of `input`: the cells of the
# input for a window with no placement, and for a placed window cells that compute
# them from its placement, each field falling back to the field of the input while
# the placement answers `nothing` for it.
function _make_window_place_cells(input::WindowDocument, screen_iomap)
    fields = (x = getfield(input, :x), y = getfield(input, :y),
              minimum_size = getfield(input, :minimum_size),
              maximum_size = getfield(input, :maximum_size))
    peek(getfield(input, :placement)) === nothing && return fields
    place = Cell(@computation _compute_window_place(input, screen_iomap))
    (x = Cell(@computation((q = place[]; q === nothing ? fields.x[] : q.x))),
     y = Cell(@computation((q = place[]; q === nothing ? fields.y[] : q.y))),
     minimum_size = Cell(@computation((q = place[];
                                       q === nothing || q.minimum_size === nothing ?
                                           fields.minimum_size[] : q.minimum_size))),
     maximum_size = Cell(@computation((q = place[];
                                       q === nothing || q.maximum_size === nothing ?
                                           fields.maximum_size[] : q.maximum_size))))
end

# How far the region of the pointer shape that the screen keeps reaches past the
# origin of a window on each side: over the whole window, and past its edges,
# where a window that holds the pressed button still gets the moves.
const _POINTER_COVER_REACH = 1_000_000

# The region of the shape that the screen keeps over a window, of no size while it
# keeps none.
function _make_pointer_cover(pointer_shape::Cell)
    reach(extent) = () -> pointer_shape[] === nothing ? 0 : extent
    GraphicsPointerShape(reach(-_POINTER_COVER_REACH), reach(-_POINTER_COVER_REACH),
                         reach(2 * _POINTER_COVER_REACH), reach(2 * _POINTER_COVER_REACH),
                         () -> something(pointer_shape[], :default))
end

# The canvas of a window: a graphics content and, over it, the region of the
# shape that the screen keeps, so that region is the last one at any point. A
# content that is no canvas is the content itself.
_cover_window_content(content, cover) = content
_cover_window_content(content::GraphicsCanvas, cover) =
    GraphicsCanvas(CellVector(Cell[Cell(content), Cell(cover)]);
                   w = () -> Int(content.w), h = () -> Int(content.h))

# Whether the output of the content of a window is in the canvas of the window.
_is_content_covered(iomap::ScreenWindowIoMap) =
    unwrap_cell(get_iomap_output(iomap.content_iomap)) isa GraphicsCanvas

# The steps from the canvas of a window to its content.
const _COVERED_CONTENT_STEPS = (ICFieldReferenceStep("elements"), ICRangeReferenceStep(0, 1))

# ── Reference mapping (order- and structure-preserving) ───────────────────────

_wval(v) = Int(v isa Cell ? v[] : v)

# Screen level: peel `windows` + `[i]`, delegate the tail to window `i`'s iomap,
# and re-root what it answers at `windows[i]`. A point with no window names no
# part: a screen point reaches a window only through the id of its window.
function _map_screen(fn, iomap::ScreenToScreenIoMap, reference)
    reference isa ConcreteReference || return (reference isa Reference ? reference : nothing)
    h = get_reference_head(reference)
    (h isa FieldReferenceStep && h.name == "windows") || return reference
    rest1 = get_reference_tail(reference)
    rest1 isa ConcreteReference || return reference
    elem = get_reference_head(rest1)
    elem isa RangeReferenceStep || return reference
    i = elem.stop                       # ElementReferenceStep(i) == RangeReferenceStep(i-1, i)
    ims = iomap.window_iomaps
    (i < 1 || i > length(ims)) && return nothing
    wim = ims[i]
    mapped = fn(wim.projection, wim, get_reference_tail(rest1))
    mapped === nothing && return nothing
    ConcreteReference(FieldReferenceStep("windows"), ConcreteReference(elem, mapped))
end

# Window level: peel `content`, delegate the tail to the content iomap, and re-root
# what it answers at `content`. In the output, a content in the canvas of the
# window is one element further: `content.elements[1]`.
function _map_window(fn, iomap::ScreenWindowIoMap, reference)
    reference isa ConcreteReference || return (reference isa Reference ? reference : nothing)
    h = get_reference_head(reference)
    (h isa FieldReferenceStep && h.name == "content") || return reference  # metadata: identity
    cim = iomap.content_iomap
    tail = get_reference_tail(reference)
    covered = _is_content_covered(iomap)
    if fn === map_reference_backward && covered && !_is_point_reference(tail)
        tail isa EmptyReference || (tail = _drop_covered_steps(tail))
        tail === nothing && return nothing
    end
    mapped = fn(cim.projection, cim, tail)
    mapped === nothing && return nothing
    fn === map_reference_forward && covered && mapped isa Reference &&
        (mapped = _prepend(_COVERED_CONTENT_STEPS, mapped))
    ConcreteReference(FieldReferenceStep("content"), mapped)
end

# Whether `reference` is one point step and nothing more, a point of the window.
_is_point_reference(reference) =
    reference isa ConcreteReference && get_reference_head(reference) isa PointReferenceStep &&
    get_reference_tail(reference) isa EmptyReference

# A path in the canvas of a window without the steps to the content, or `nothing`
# for a path to another element, the region of the pointer shape.
function _drop_covered_steps(reference)
    reference isa ConcreteReference || return nothing
    head = get_reference_head(reference)
    (head isa FieldReferenceStep && head.name == "elements") || return nothing
    rest = get_reference_tail(reference)
    (rest isa ConcreteReference && get_reference_head(rest) == ElementReferenceStep(1)) || return nothing
    get_reference_tail(rest)
end

map_reference_forward(::ScreenToScreen, iomap::ScreenToScreenIoMap, reference) =
    _map_screen(map_reference_forward, iomap, reference)
map_reference_backward(::ScreenToScreen, iomap::ScreenToScreenIoMap, reference) =
    _map_screen(map_reference_backward, iomap, reference)
map_reference_forward(::ScreenToScreen, iomap::ScreenWindowIoMap, reference) =
    _map_window(map_reference_forward, iomap, reference)
map_reference_backward(::ScreenToScreen, iomap::ScreenWindowIoMap, reference) =
    _map_window(map_reference_backward, iomap, _move_content_point(iomap, reference))

# The place of the root canvas of the content of a window, `(x, y)` in the frame
# of the window. A widget reads a point in the frame of its own canvas, so the
# window takes this place off a point before the content reads it, as a container
# takes off the place of its child.
function _get_content_place(iomap::ScreenWindowIoMap)
    output = unwrap_cell(get_iomap_output(iomap.content_iomap))
    output isa GraphicsDocument && hasproperty(output, :x) && hasproperty(output, :y) || return (0, 0)
    (_wval(getfield(output, :x)), _wval(getfield(output, :y)))
end

# Whether the point of `event`, in the frame of the root canvas of the content, is
# on that canvas. A canvas with no size leaves the decision to the content.
function _is_event_on_content(iomap::ScreenWindowIoMap, event)
    output = unwrap_cell(get_iomap_output(iomap.content_iomap))
    (output isa GraphicsDocument && hasproperty(output, :w) && hasproperty(output, :h)) ||
        return true
    width, height = _wval(getfield(output, :w)), _wval(getfield(output, :h))
    (width <= 0 || height <= 0) && return true
    0 <= event.x < width && 0 <= event.y < height
end

# `content` followed by a point of the window, with the point in the frame of the
# root canvas of the content.
function _move_content_point(iomap::ScreenWindowIoMap, reference)
    reference isa ConcreteReference || return reference
    tail = get_reference_tail(reference)
    (tail isa ConcreteReference && get_reference_head(tail) isa PointReferenceStep &&
     get_reference_tail(tail) isa EmptyReference) || return reference
    x, y = _get_content_place(iomap)
    (x == 0 && y == 0) && return reference
    point = get_reference_head(tail)
    ConcreteReference(get_reference_head(reference),
        ConcreteReference(PointReferenceStep(point.x - x, point.y - y), EmptyReference()))
end

# ── Reader ────────────────────────────────────────────────────────────────────
# Route an WindowInput to the matching window's content, then prepend the
# steps that lead from the screen root to that content so the operation's path
# is rooted at the ScreenDocument.

function read_intent(p::ScreenToScreen, recursion, change::Intent, iomap::ScreenToScreenIoMap)
    # A change with a route goes to the window its route names, a pointer gesture
    # with its point in the frame of that window.
    if change.route !== nothing
        for (i, wim) in enumerate(iomap.window_iomaps)
            steps = (FieldReferenceStep("windows"), ElementReferenceStep(i))
            routed = follow_intent_route(change, steps...)
            routed === nothing && continue
            routed = Intent(_make_window_event(iomap, routed.gesture, i), routed.operation,
                            routed.description, routed.domain, routed.route)
            inner = read_routed_intent(wim.projection, recursion, routed, wim)
            return Intent(change.gesture, _prefix_op(inner.operation, steps))
        end
        return Intent(change.gesture, nothing)
    end
    window_input = change.gesture
    if window_input isa WindowInput
        event = window_input.event
        index = _find_window_index(iomap, window_input.window_id)
        op = nothing
        if index != 0
            wim = iomap.window_iomaps[index]
            op = read_intent(wim.projection, recursion, change, wim).operation
            # A window that names no part under the pointer is that part itself.
            event isa MouseMove && (op = add_mouse_target(op))
            steps = (FieldReferenceStep("windows"), ElementReferenceStep(index))
            op = read_container_gesture(_prefix_op(op, steps), event, iomap.input; steps)
        else
            op = read_container_gesture(nothing, event, iomap.input)
        end
        if event isa MouseMove || event isa WindowLeave
            op = _read_window_leave(recursion, iomap, index, event, op)
        end
        return Intent(change.gesture, op)
    end
    # Non-window-input change (operation threaded up, or coordless gesture):
    # fall back to the generic per-reference mapping (selection/edit retarget).
    payload = change.operation === nothing ? change.gesture : change.operation
    return Intent(change.gesture, payload isa Operation ? map_operation_backward(p, iomap, payload) :
                                  read_gesture(p, iomap, payload))
end

# The 1-based index of the window whose id is `id`, or 0.
function _find_window_index(iomap::ScreenToScreenIoMap, id)
    for (index, wim) in enumerate(iomap.window_iomaps)
        window = wim.input
        window isa WindowDocument && window.id === id && return index
    end
    0
end

# The gesture of a routed change in the frame of window `index`. A pointer event
# of a window comes as `WindowInput`; when that window is not the one that the
# route names, as when the pointer is over a popup during a drag, the point moves
# by the places of the two windows on the screen.
function _make_window_event(iomap::ScreenToScreenIoMap, gesture, index::Int)
    gesture isa WindowInput || return gesture
    event = gesture.event
    from = _find_window_index(iomap, gesture.window_id)
    (from == 0 || from == index) && return event
    # The output holds the place of a window, also the place that a placement
    # computes; a window with no placement shares it with the input.
    source, target = iomap.window_iomaps[from].output, iomap.window_iomaps[index].output
    shift_event_position(event,
        _wval(getfield(source, :x)) - _wval(getfield(target, :x)),
        _wval(getfield(source, :y)) - _wval(getfield(target, :y)))
end

# The pointer leaves the window that the screen's mouse target names, when a move
# comes in window `index`, another window, or when that window reports the leave
# of the pointer. That window gets a move to a point off it, `(-1, -1)`: the backend
# does not say where the pointer is, and a point off the window reaches only the
# parts that the pointer leaves. Its answer comes before `answer`, the answer of the
# window that the event came in. After a leave the pointer is over no window, and
# the screen itself is the part under it.
function _read_window_leave(recursion, iomap::ScreenToScreenIoMap, index::Int, event, answer)
    target = get_mouse_target(iomap.input)
    old = _get_window_step_index(target, length(iomap.window_iomaps))
    if event isa WindowLeave
        (old != 0 && old == index) || return answer
    else
        (old == 0 || old == index) && return answer
    end
    wim = iomap.window_iomaps[old]
    modifiers = event isa MouseMove ? event.modifiers : ModifierKeys()
    move = MouseMove(-1, -1, MouseButtons(), modifiers; time = get_event_time(event))
    left = read_intent(wim.projection, recursion, Intent(WindowInput(wim.input.id, move), nothing),
                       wim).operation
    left = _prefix_op(left, (FieldReferenceStep("windows"), ElementReferenceStep(old)))
    event isa WindowLeave || return join_move_answers(left, answer)
    join_move_answers(left, answer, ReplaceMouseTargetOperation(EmptyReference()))
end

# The window `i` of a path that begins `windows[i]`, or 0.
function _get_window_step_index(path, n::Int)
    path isa ConcreteReference || return 0
    head = get_reference_head(path)
    (head isa FieldReferenceStep && head.name == "windows") || return 0
    rest = get_reference_tail(path)
    (rest isa ConcreteReference && get_reference_head(rest) isa RangeReferenceStep) || return 0
    index = get_reference_head(rest).stop
    1 <= index <= n ? index : 0
end

function read_intent(p::ScreenToScreen, recursion, change::Intent, iomap::ScreenWindowIoMap)
    if change.route !== nothing
        steps = (FieldReferenceStep("content"),)
        routed = follow_intent_route(change, steps...)
        routed === nothing && return Intent(change.gesture, nothing)
        cim = iomap.content_iomap
        x, y = _get_content_place(iomap)
        inner = read_routed_child_in_frame(recursion, routed, cim;
                                           move_in = (a, b) -> (a - x, b - y),
                                           move_out = (a, b) -> (a + x, b + y))
        return Intent(change.gesture, _open_popup_windows(_prefix_op(inner.operation, steps), iomap.output))
    end
    window_input = change.gesture
    if window_input isa WindowInput
        cim = iomap.content_iomap
        x, y = _get_content_place(iomap)
        event = window_input.event
        event isa Union{Event, Gesture} && (event = shift_event_position(event, -x, -y))
        inner = read_intent(cim.projection, recursion, Intent(event, nothing), cim)
        operation = inner.operation
        # When the content names no part under the pointer and the point is on it,
        # its own backward map of the point names the part.
        if event isa MouseMove && _is_event_on_content(iomap, event) &&
           !has_mouse_target(operation)
            operation = add_mouse_target(operation, compute_part_at_point(cim, event.x, event.y))
        end
        # A dwell or a right click that the content does not answer goes to the
        # documents inside it, as the hand-off of a container gives it.
        if is_outward_gesture(event) && !(operation isa Operation)
            own = read_child_part_gesture(cim, event)
            own === nothing || (operation = own)
        end
        steps = (FieldReferenceStep("content"),)
        op = _prefix_op(shift_operation_position(operation, x, y), steps)
        op = read_container_gesture(op, window_input.event, iomap.input; steps)
        return Intent(change.gesture, _open_popup_windows(op, iomap.output))
    end
    payload = change.operation === nothing ? change.gesture : change.operation
    return Intent(change.gesture, payload isa Operation ? map_operation_backward(p, iomap, payload) :
                                  read_gesture(p, iomap, payload))
end

# A popup that the content of a window answers is in the frame of the window,
# `window` the output window, whose place a placement can compute. It
# opens as a `:popup` window of its own, which never takes the focus, at the
# screen origin of this window plus its position, and it takes the extent of
# what it draws, up to the size of the popup. The mark that kept it out of a history is not needed above the
# window, so a popup inside `ReplaceViewStateOperation` opens bare, and the
# window manager finds it: the open, and the record of its opener or the switch of
# a menu of the bar that holds the open. Any other operation that holds a point, such as a
# tooltip, has it moved into the screen here too (`map_operation_position`), also
# in the answer to a routed gesture, whose point each container on the route moved
# into the frame of its child.
_open_popup_windows(op, window::WindowDocument) = _open_popup_window(op, window)
_open_popup_windows(op, window) = op

_open_popup_window(op, window) =
    map_operation_position(op, (px, py) -> (px + _wval(getfield(window, :x)),
                                            py + _wval(getfield(window, :y))))
# The placement of the popup reads the place of `window` where the screen prints
# it, and while the screen holds no such window the popup stands below its box at
# the place of now. A popup with the id of `window` replaces that window, as a
# submenu in a menu of the same id does, so it stands at the place of now: a
# placement that read the place of its own window would read itself.
function _open_popup_window(op::OpenPopupOperation, window)
    id = window.id
    placement = id === op.id ? nothing : context -> begin
        box = find_window_box(context, id)
        box === nothing && return nothing
        anchor = (x = box.x + op.x, y = box.y + op.y, width = op.anchor_size[1], height = op.anchor_size[2])
        compute_anchored_place(context, anchor; gap = op.gap)
    end
    OpenWindowOperation(; id = op.id, x = _wval(getfield(window, :x)) + op.x,
                          y = _wval(getfield(window, :y)) + op.y + op.anchor_size[2] + op.gap,
                          width = op.width, height = op.height,
                          maximum_size = (op.width, op.height), style = :popup,
                          auto_dismiss = op.auto_dismiss, placement, content = op.content)
end
# A dialog that the content of `window` opens with no place of its own stands at
# the center of that window, unless it replaces that window.
_open_popup_window(op::OpenWindowOperation, window) =
    _is_unplaced_dialog(op) && window.id !== op.id ? _place_at_window_center(op, window.id) : op
function _open_popup_window(op::CompoundOperation, window)
    members = Any[_open_popup_window(member, window) for member in op.operations]
    all(member === original for (member, original) in zip(members, op.operations)) ?
        op : CompoundOperation(members)
end
function _open_popup_window(op::WrappingOperation, window)
    inner = get_wrapped_operation(op)
    opened = _open_popup_window(inner, window)
    opened === inner && return op
    (op isa ReplaceViewStateOperation &&
     opened isa Union{OpenWindowOperation, RecordPopupOpenerOperation, SwitchPopupOperation}) && return opened
    rewrap_operation(op, opened)
end

# Prepend `steps` to the reference path inside `op` (if it carries one), rooting a
# child's operation at the ScreenDocument. Every path-carrying operation type must
# be handled here; an unhandled type would fall through unchanged and apply its
# child-relative path against the screen root (e.g. ReplaceDocumentOperation's
# `.slice` from the clipboard projection).
function _prefix_op(op, steps::Tuple)
    op === nothing && return nothing
    if op isa ReplaceStringRangeOperation
        return ReplaceStringRangeOperation(_prepend(steps, op.reference), op.replacement)
    elseif op isa ReplaceNumberRangeOperation
        return ReplaceNumberRangeOperation(_prepend(steps, op.reference), op.replacement)
    elseif op isa ReplacePathOperation
        return make_path_operation(op, _prepend(steps, get_operation_path(op)))
    elseif op isa ReplaceReferencedValueOperation
        return op.document === nothing ?
            ReplaceReferencedValueOperation(nothing, _prepend(steps, op.reference), op.value) : op
    elseif op isa CompoundOperation
        return CompoundOperation(Any[_prefix_op(o, steps) for o in op.operations])
    elseif op isa WrappingOperation
        return rewrap_operation(op, _prefix_op(get_wrapped_operation(op), steps))
    else
        return reroot_operation(op, steps)
    end
end

function _prepend(steps::Tuple, path::Reference)
    result = path
    for step in reverse(steps)
        result = ConcreteReference(step, result)
    end
    result
end

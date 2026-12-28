# Fragment of `WidgetModule`.
#
# WidgetDocument → GraphicsCanvas projection. One projection struct per widget
# document type, composed via `TypeDispatchingProjection(...)` through the
# `WidgetToGraphics()` factory function. Wrap the result in `RecursiveProjection`
# at the call site to enable recursive child dispatch.
#
# Each widget projection produces a `GraphicsCanvas` as output. Leaf widgets
# emit text and rect elements; container widgets recurse via the `recursion`
# argument and nest child canvases. Event routing (e.g. MouseScroll) is
# delegated through containers to the appropriate child via hit-testing.
#
# `WidgetScrollPaneToGraphicsCanvas` is the one scroll pane projection: a sized
# `GraphicsCanvas` wrapping the `GraphicsViewport` that clips, with the content
# delegated through the recursion argument. Compose it with `NestingProjection`
# to give that content a different recursion table than the surrounding tree.
# ── Styling helpers ─────────────────────────────────────────────────────────

# Fallback viewport / track extents used only when a widget carries no `size`
# *and* its parent gave no exact extent (isolated rendering). Named
# here so the value is stated once — the scroll bar's track size is read by
# both its printer and its hit-test reader, so a single source avoids a drift
# risk between the two.
# No size constant lives here. An extent comes from the widget's own size, from
# what its parent offered, or from its content — and a widget with none of those
# on an axis has no extent there. A number invented in a printer is a size nobody
# chose, in a place nobody looks. See documentation/rule/layout-rules.md.

# All widget geometry is in logical pixels; the device pixel ratio of the
# `Display` applies at the SDL render boundary. `_sc` and `_origin` are identity
# markers for a logical pixel number that a document authors on a widget. A
# theme value reaches the printer through a style field of the projection and
# needs no marker.
_sc(px) = Int(px)

# A widget's authored `position` is in logical pixels, like insets.
_origin(pos::Point2D) = (Int(pos.x[]), Int(pos.y[]))

# Push a themed rounded box (fill + optional outline) of size cw×ch at (x,y). A
# transparent fill with no visible outline draws nothing, so it adds no element.
function _push_panel!(elems::Vector, x::Int, y::Int, cw::Int, ch::Int;
                      fill::StyleColor, border=nothing, border_w::Int=0, radius::Int=0)
    has_outline = border !== nothing && border_w > 0 && !is_color_transparent(border)
    (has_outline || !is_color_transparent(fill)) || return
    if has_outline
        push!(elems, GraphicsRect(x, y, cw, ch; color = fill, radius,
                                  border_width=border_w, border_color=border))
    else
        push!(elems, GraphicsRect(x, y, cw, ch; color = fill, radius))
    end
end

# ── Parts and their overrides ───────────────────────────────────────────────
# A widget document can hold a style in its `style` field: a `WidgetStyle`, or
# the style of its widget type. A field of that style that is not `nothing`
# replaces the style field of the projection with the same name.

function _get_part_color(w, name::Symbol, default)
    style = hasfield(typeof(w), :style) ? w.style : nothing
    (style === nothing || !hasfield(typeof(style), name)) && return default
    color = getproperty(style, name)
    color === nothing ? default : color
end

# The override of a text or a stroke holds only its color, under the name of the
# style field with `_color` added. The font and the width stay the projection's.
function _get_part_text(w, name::Symbol, default::StyleText)
    color = _get_part_color(w, Symbol(name, :_color), nothing)
    color === nothing ? default : StyleText(default.font, color)
end

function _get_part_stroke(w, name::Symbol, default::StyleStroke)
    color = _get_part_color(w, Symbol(name, :_color), nothing)
    color === nothing ? default : StyleStroke(color, default.width; dash = default.dash)
end

# The style field of `part` of the kind `kind` (`:color`, `:text` or `:stroke`) in
# a variant and a state. The names follow `[<variant>_]<part>[_<state>]_<kind>`,
# and a projection that has no field for the variant or the state has one field
# for all of them, so the search drops the state, then the variant. Answers the
# name and whether it names the disabled state.
function _find_style_field(p, part::Symbol, kind::Symbol, variant, state)
    variant_word = variant === nothing ? "" : string(variant, "_")
    state_word = state === nothing ? "" : string("_", state)
    for (name, stated) in ((Symbol(variant_word, part, state_word, "_", kind), true),
                           (Symbol(variant_word, part, "_", kind), false),
                           (Symbol(part, state_word, "_", kind), true),
                           (Symbol(part, "_", kind), false))
        hasfield(typeof(p), name) && return (name, stated && state === :disabled)
    end
    nothing
end

# The color of `part`: the style field that the variant and the state select, or
# the override of the same name. A disabled field ignores the override, so a
# disabled widget looks disabled whatever its style says. A part with no style
# field draws nothing.
function _get_state_color(p, w, part::Symbol; variant = nothing, state = nothing)
    found = _find_style_field(p, part, :color, variant, state)
    found === nothing && return color_transparent
    name, disabled = found
    disabled ? getproperty(p, name) : _get_part_color(w, name, getproperty(p, name))
end

function _get_state_text(p, w, part::Symbol; variant = nothing, state = nothing)
    name, disabled = _find_style_field(p, part, :text, variant, state)
    disabled ? getproperty(p, name) : _get_part_text(w, name, getproperty(p, name))
end

function _get_state_stroke(p, w, part::Symbol; variant = nothing, state = nothing)
    name, disabled = _find_style_field(p, part, :stroke, variant, state)
    disabled ? getproperty(p, name) : _get_part_stroke(w, name, getproperty(p, name))
end

# The colors of the four box parts of `w` in a variant and a state, for
# `_push_box_parts!`.
_get_box_colors(p, w; variant = nothing, state = nothing) =
    (margin  = _get_state_color(p, w, :margin; variant, state),
     border  = _get_state_color(p, w, :border; variant, state),
     padding = _get_state_color(p, w, :padding; variant, state),
     content = _get_state_color(p, w, :content; variant, state))

# ── The box ─────────────────────────────────────────────────────────────────
# A widget with the box insets has four parts, from the outside in: the margin,
# the border, the padding and the content. An inset of the document that is
# `nothing` takes the inset of the projection with the same name, or in a
# variant the field `<variant>_<name>` when the projection has one.

function _get_inset(w, p, name::Symbol; variant = nothing)
    inset = getproperty(w, name)
    inset === nothing || return inset::Inset
    varied = variant === nothing ? name : Symbol(variant, "_", name)
    (hasfield(typeof(p), varied) ? getproperty(p, varied) : getproperty(p, name))::Inset
end

_get_inset_sides(inset::Inset) =
    (_sc(Int(inset.left[])), _sc(Int(inset.top[])), _sc(Int(inset.right[])), _sc(Int(inset.bottom[])))

# The shape of a widget box: from the outside in, the space that the parent gives
# around the box, the margin, the border and the padding, each as
# `(left, top, right, bottom)`. The outer extent of the box is the extent of its
# canvas, so the shape does not hold it. A printer computes the shape once
# (`_make_box_geometry_cell`), and its IO map carries it to the readers
# (`_get_box_geometry`).
#
# The space is the space of the offer (`_get_given_space`). It lies outside the
# margin and inside the canvas of the box, so a parent counts it in the extent,
# as it counts a margin, and the box draws nothing in it. A box offers 0 to what
# it holds.
struct BoxGeometry
    space::NTuple{4, Int}
    margin::NTuple{4, Int}
    border::NTuple{4, Int}
    padding::NTuple{4, Int}
end

# The space of an offer that gives no space.
const _NO_SPACE = (0, 0, 0, 0)

# The shape of a widget that draws no box, such as a widget that is not visible.
const _NO_BOX_GEOMETRY = BoxGeometry(_NO_SPACE, _NO_SPACE, _NO_SPACE, _NO_SPACE)

# The space that the parent of a widget gives around it, `(left, top, right,
# bottom)`: the space of the offer, and none for a print with no context.
_get_given_space(ctx) = ctx === nothing ? _NO_SPACE : ctx.space

# The offer of `ctx` with no space: the range that a box passes on to a part that
# it draws inside its edge.
_with_no_space(ctx) = ctx === nothing ? nothing : with_size_range(ctx)

# The shape of `w` that `p` draws in `variant`, with `space` around it.
_compute_box_geometry(p, w, space::NTuple{4, Int}; variant = nothing) =
    BoxGeometry(space,
                _get_inset_sides(_get_inset(w, p, :margin; variant)),
                _get_inset_sides(_get_inset(w, p, :border; variant)),
                _get_inset_sides(_get_inset(w, p, :padding; variant)))

# The shape in a cell, which each computation of a print reads. The insets of the
# theme and of the document are cells, so a change of one reaches the shape.
_make_box_geometry_cell(p, w, space::NTuple{4, Int}; variant = nothing) =
    Cell(@computation _compute_box_geometry(p, w, space; variant))

# The sides of the box outside its part `part`, which is `:margin`, `:border`,
# `:padding` or `:content`, each as `(left, top, right, bottom)`: the space
# outside the margin, the margin too outside the border, the border too outside
# the padding, and every inset outside the content.
function _get_sides_outside(box::BoxGeometry, part::Symbol)
    part === :margin && return box.space
    sides = box.space .+ box.margin
    part === :border && return sides
    sides = sides .+ box.border
    part === :padding && return sides
    part === :content || throw(ArgumentError("a box has no part $(repr(part))"))
    sides .+ box.padding
end

# The place of the content in the frame of the box.
function _get_content_offset(box::BoxGeometry)
    left, top, _, _ = _get_sides_outside(box, :content)
    (left, top)
end

# The width and the height that the four insets take together.
function _get_inset_total(box::BoxGeometry)
    left, top, right, bottom = _get_sides_outside(box, :content)
    (left + right, top + bottom)
end

# The width and the height that the space takes.
function _get_space_total(box::BoxGeometry)
    left, top, right, bottom = box.space
    (left + right, top + bottom)
end

# The rect `(x, y, width, height)` of the part `part` of the box, `:margin` or
# `:border`, in a box whose outer extent is `width` by `height`: the margin box
# lies inside the space, and the border box inside the space and the margin.
function _get_part_rect(box::BoxGeometry, part::Symbol, width::Int, height::Int)
    left, top, right, bottom = _get_sides_outside(box, part)
    (left, top, width - left - right, height - top - bottom)
end

_get_border_rect(box::BoxGeometry, width::Int, height::Int) = _get_part_rect(box, :border, width, height)

# Push the band of `sides` inside the rectangle `(x, y, width, height)`: one rect
# for each side with a width. A transparent band adds no element.
function _push_band!(elements::Vector, x::Int, y::Int, width::Int, height::Int, sides, color::StyleColor)
    is_color_transparent(color) && return
    left, top, right, bottom = sides
    top > 0 && push!(elements, GraphicsRect(x, y, width, top; color))
    bottom > 0 && push!(elements, GraphicsRect(x, y + height - bottom, width, bottom; color))
    left > 0 && push!(elements, GraphicsRect(x, y + top, left, height - top - bottom; color))
    right > 0 && push!(elements, GraphicsRect(x + width - right, y + top, right, height - top - bottom; color))
end

# True when `_push_box_parts!` can draw something for a box of these insets and
# colours: a colour that is not transparent, and a border only where it has a width.
_is_box_visible(box, colors) =
    !is_color_transparent(colors.margin) || !is_color_transparent(colors.padding) ||
    !is_color_transparent(colors.content) ||
    (any(>(0), box.border) && !is_color_transparent(colors.border))

# Push the four box parts of a widget whose content is `content_width` by
# `content_height`, inside the space of the box at the widget's own origin. `box`
# is the shape of the box, and `colors` a color for each part: `margin`,
# `border`, `padding` and `content`. A transparent part adds no element. With a
# uniform border and one color for the padding and the content, the border, the
# padding and the content are one rounded rect; else each part is a band, so a
# translucent part does not show the color of the part around it.
function _push_box_parts!(elements::Vector, box::BoxGeometry, colors, content_width::Int,
                          content_height::Int; radius::Int = 0)
    space_left, space_top = box.space
    margin_left, margin_top, margin_right, margin_bottom = box.margin
    border_left, border_top, border_right, border_bottom = box.border
    padding_left, padding_top, padding_right, padding_bottom = box.padding
    border_box_width = border_left + padding_left + content_width + padding_right + border_right
    border_box_height = border_top + padding_top + content_height + padding_bottom + border_bottom
    margin_x, margin_y = space_left, space_top
    border_x, border_y = margin_x + margin_left, margin_y + margin_top
    _push_band!(elements, margin_x, margin_y, margin_left + border_box_width + margin_right,
                margin_top + border_box_height + margin_bottom, box.margin, colors.margin)
    uniform = border_left == border_top == border_right == border_bottom
    if uniform && is_color_equal(colors.padding, colors.content)
        _push_panel!(elements, border_x, border_y, border_box_width, border_box_height;
                     fill = colors.padding, border = colors.border, border_w = border_left, radius = radius)
        return
    end
    if uniform
        _push_panel!(elements, border_x, border_y, border_box_width, border_box_height;
                     fill = color_transparent, border = colors.border, border_w = border_left, radius = radius)
    else
        _push_band!(elements, border_x, border_y, border_box_width, border_box_height,
                    box.border, colors.border)
    end
    _push_band!(elements, border_x + border_left, border_y + border_top,
                padding_left + content_width + padding_right, padding_top + content_height + padding_bottom,
                box.padding, colors.padding)
    # The content keeps the corner radius, less the border and the padding
    # that lie between it and the rounded outline.
    _push_panel!(elements, border_x + border_left + padding_left, border_y + border_top + padding_top,
                 content_width, content_height; fill = colors.content,
                 radius = max(0, radius - border_left - padding_left))
end

# Cut the content of a widget at the inner box of `box` (`layout-rules.md` §3b).
# `elements[first:end]` is the content, drawn in the frame of the widget, and it
# reaches `content_width` by `content_height` from the inner edge of the box, in a
# widget whose outer extent is `width` by `height`. When it reaches past the inner
# box on an axis, the content goes into one viewport at the inner box, so it draws
# over neither the border of the widget nor the widget beside it. The canvas in the
# viewport moves the content back by the place of the viewport, so each element
# keeps its place in the frame of the widget. A content that fits keeps its
# elements as they are.
function _cut_content_at_box!(elements::Vector, first::Int, box::BoxGeometry, width::Int, height::Int,
                              content_width::Int, content_height::Int; scroll::Tuple{Int,Int} = (0, 0))
    inset_width, inset_height = _get_inset_total(box)
    content_x, content_y = _get_content_offset(box)
    _cut_elements!(elements, first, content_x, content_y, max(0, width - inset_width),
                   max(0, height - inset_height), content_width, content_height; scroll)
end

# Cut `elements[first:end]` at the rect `(x, y, width, height)` in their frame, when
# they reach `reach_width` by `reach_height` from `(x, y)` and that passes the rect
# on an axis: the elements go into one viewport at the rect, and keep their places.
# A part of a widget that holds a content beside a mark of its own, such as the
# value of a select beside its chevron, cuts the content at the rect of the content.
function _cut_elements!(elements::Vector, first::Int, x::Int, y::Int, width::Int, height::Int,
                        reach_width::Int, reach_height::Int; scroll::Tuple{Int,Int} = (0, 0))
    (reach_width <= width && reach_height <= height) && return elements
    _put_in_viewport!(elements, first, x, y, width, height; scroll)
end

# Put `elements[first:end]` into one viewport at the rect `(x, y, width, height)` in
# their frame; the canvas in the viewport moves them back by the place of the
# viewport, so each element keeps its place, and further by `scroll`, the offset of
# a content that scrolls in its box.
function _put_in_viewport!(elements::Vector, first::Int, x::Int, y::Int, width::Int, height::Int;
                           scroll::Tuple{Int,Int} = (0, 0))
    first > length(elements) && return elements
    content = elements[first:end]
    deleteat!(elements, first:length(elements))
    canvas = GraphicsCanvas(Int32(-x - scroll[1]), Int32(-y - scroll[2]), Int32(0), Int32(0),
                            CellVector(Cell[Cell(element) for element in content]),
                            layout_none, true, Cell(nothing))
    push!(elements, GraphicsViewport(Int32(x), Int32(y), Int32(max(0, width)), Int32(max(0, height)), canvas))
    elements
end

# The place of a content of `extent` in an inner box of `room` on one axis, from the
# inner edge: `offset` when it fits, and the edge when it is larger, so a content
# that is cut shows its start.
_place_in_room(offset::Int, extent::Int, room::Int) = extent > room ? 0 : offset

# Push the band of `sides` inside a rectangle whose origin and size are thunks:
# each rect computes its geometry from them, so it follows the cells that the
# thunks read without a print of the widget. A transparent band adds no element.
function _push_following_band!(elements::Vector, x_of, y_of, width_of, height_of, sides, color::StyleColor)
    is_color_transparent(color) && return
    left, top, right, bottom = sides
    function push_rect!(x, y, width, height)
        push!(elements, GraphicsRect(Cell(@computation Int32(x())), Cell(@computation Int32(y())),
                                     Cell(@computation Int32(max(0, width()))),
                                     Cell(@computation Int32(max(0, height()))),
                                     Cell(color), Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)),
                                     Cell(Int32(0)), Cell(color_transparent), Cell(nothing)))
    end
    top > 0 && push_rect!(x_of, y_of, width_of, () -> top)
    bottom > 0 && push_rect!(x_of, () -> y_of() + height_of() - bottom, width_of, () -> bottom)
    left > 0 && push_rect!(x_of, () -> y_of() + top, () -> left, () -> height_of() - top - bottom)
    right > 0 && push_rect!(() -> x_of() + width_of() - right, () -> y_of() + top, () -> right,
                            () -> height_of() - top - bottom)
end

# Push the margin, the border and the padding of a widget whose content extent
# is a pair of cells, such as the viewport of a pane. The bands follow the cells,
# so a content that grows moves them without a print of the pane. The pane
# paints its content part itself.
function _push_following_box_bands!(elements::Vector, box::BoxGeometry, colors, content_width::Cell,
                                    content_height::Cell)
    space_left, space_top = box.space
    margin_left, margin_top, margin_right, margin_bottom = box.margin
    border_left, border_top, border_right, border_bottom = box.border
    padding_left, padding_top, padding_right, padding_bottom = box.padding
    padding_width() = padding_left + Int(content_width[]) + padding_right
    padding_height() = padding_top + Int(content_height[]) + padding_bottom
    border_width() = border_left + padding_width() + border_right
    border_height() = border_top + padding_height() + border_bottom
    border_x, border_y = space_left + margin_left, space_top + margin_top
    _push_following_band!(elements, () -> space_left, () -> space_top,
                          () -> margin_left + border_width() + margin_right,
                          () -> margin_top + border_height() + margin_bottom, box.margin, colors.margin)
    _push_following_band!(elements, () -> border_x, () -> border_y, border_width, border_height,
                          box.border, colors.border)
    _push_following_band!(elements, () -> border_x + border_left, () -> border_y + border_top,
                          padding_width, padding_height, box.padding, colors.padding)
end

# Push the translucent layer that a hovered or a pressed widget draws over its
# surface, so the state shows over any surface color. `nothing` draws no layer.
function _push_state_layer!(elements::Vector, color, x::Int, y::Int, width::Int, height::Int;
                            radius::Int = 0)
    color === nothing && return
    _push_panel!(elements, x, y, width, height; fill = color, radius = radius)
end

# Push the layer of the light under the pointer, and of the pressed state when
# `pressed_color` is given, over the surface of `w`. The layer is always there:
# its size and its color are cells of its own that read the mouse target and the
# `pressed` cell of `w`, as the focus ring reads the selection. A move onto `w` or
# off it then changes the layer and not the element list or the extent of the
# widget, so only the layer is painted again. While the pointer is off `w` and `w` is not
# pressed, the layer has no size and draws nothing. A `stroke` draws the outline
# of the layer, so a widget that is flat at rest shows the shape of a button
# while the layer shows.
function _push_hover_layer!(elements::Vector, w::WidgetDocument, x::Int, y::Int,
                            width::Int, height::Int; hovered_color::StyleColor,
                            pressed_color = nothing, stroke = nothing, radius::Int = 0)
    is_pressed() = pressed_color !== nothing && w.pressed === true
    is_shown() = is_pressed() || _is_under_pointer(w)
    layer = stroke === nothing ?
        GraphicsRect(x, y, 0, 0; color = hovered_color, radius = radius) :
        GraphicsRect(x, y, 0, 0; color = hovered_color, radius = radius,
                     border_width = stroke.width, border_color = stroke.color)
    set_cell_computation!(getfield(layer, :w), () -> is_shown() ? Int32(width) : Int32(0))
    set_cell_computation!(getfield(layer, :h), () -> is_shown() ? Int32(height) : Int32(0))
    pressed_color === nothing ||
        set_cell_computation!(getfield(layer, :color), () -> is_pressed() ? pressed_color : hovered_color)
    push!(elements, layer)
end

# A focus ring around a focused widget (Stage 2). Focus is selection. The ring is
# a **persistent overlay** (always pushed) whose `w`/`h` read the selection — the
# margin box of `box` in a widget of `width` by `height` when focused, so the ring
# stays inside the space, and 0 when not (a zero-size rect the renderer skips).
# Pushing it unconditionally keeps the selection read OUT of the elements-vector
# thunk, so a pure focus/caret move invalidates only the ring's own geometry cells
# (selection-overlay geometry), not the whole content `CellVector` — the widget
# analogue of the TextToGraphics cursor overlay, preserving selection isolation
# (dimension A; see plan/pending/printer-locality.md). Transparent fill so only the
# ring-coloured border shows.
#
# `whole`, when given, holds the values of the graphics theme, whose ring color
# the ring takes while the widget is selected as a whole, or a value in one of
# its own fields is, such as the text of a text box. A text box with the focus
# holds a caret, so a whole selection of one is a selection of the box as an
# object, and it shows as one. The ring keeps the width of `ring`; only its color
# follows the kind of the selection.
function _push_focus_ring!(elems::Vector, w::WidgetDocument, box::BoxGeometry, width::Int, height::Int,
                           ring::StyleStroke, radius::Int; whole = nothing)
    x, y, cw, ch = _get_part_rect(box, :margin, width, height)
    rect = GraphicsRect(x, y, 0, 0; color = color_transparent, radius,
                        border_width=max(1, Int(ring.width)), border_color=ring.color)
    set_cell_computation!(getfield(rect, :w), () -> _has_live_widget_selection(w) ? Int32(cw) : Int32(0))
    set_cell_computation!(getfield(rect, :h), () -> _has_live_widget_selection(w) ? Int32(ch) : Int32(0))
    whole === nothing ||
        set_cell_computation!(getfield(rect, :border_color), () ->
            _is_whole_widget_selection(w, get_stored_selection(w)) ? whole.selection_ring : ring.color)
    push!(elems, rect)
end

# Whether `w` holds the keyboard: it has a selection, and that selection is the live
# one. A widget that keeps a dormant place while another part holds the keyboard
# shows no ring, so one ring at a time says where a key goes.
_has_live_widget_selection(w) = getfield(w, :selection)[] !== nothing && is_live_selection(w)

# Whether `selection`, the stored selection of `w`, names `w` as a whole, one of
# its own fields as a whole, such as `.content` of a text box, or the value of the
# document in such a field, such as `.content.value` of a `PrimitiveString`
# (`is_whole_selected_field`). A caret in the text is no such selection.
function _is_whole_widget_selection(w, selection)
    selection isa EmptyReference && return true
    selection isa ConcreteReference || return false
    step = first(get_reference_steps(strip_reference_types(selection)))
    step isa FieldReferenceStep && is_whole_selected_field(selection, step.name; document = w)
end

# ── The IO map of a widget ──────────────────────────────────────────────────
# A widget printer puts the shape of its box into its IO map, so its readers, its
# hit tests and the ring of its selection read the shape there. A widget that
# holds no child returns a `WidgetBoxIoMap`, and a container a
# `WidgetChildrenIoMap`. A widget with an IO map of its own holds the shape in
# its field `box`.

# The IO map of a widget that holds no child: the fields of a `SimpleIoMap`, the
# shape of the box, and the lines of text that the widget drew with the part of its
# input that each shows (`DrawnTextLine`).
@iomap struct WidgetBoxIoMap
    projection::Any
    input::Any
    output::Any
    box::Any
    drawn::Any
end

# The IO map of a widget that records no line of text.
WidgetBoxIoMap(projection, input, output, box) =
    WidgetBoxIoMap(projection, input, output, box, _NO_DRAWN_TEXT_LINES)

const _NO_DRAWN_TEXT_LINES = ImmutableList{DrawnTextLine}()

# The IO map of a widget that holds children: the fields of a `ChildrenIoMap`,
# whose `child_iomaps` holds an `(x, y, child_iomap)` entry for each child, and
# the shape of the box.
@iomap struct WidgetChildrenIoMap
    projection::Any
    input::Any
    output::Any
    child_iomaps::Any
    box::Any
end

# The IO map of a card: the fields of a `WidgetChildrenIoMap`, and `header`, the
# header row that the card drew, as `(height, title_box)`. `height` is the
# height of the row, and `title_box` is `(x, y, width, height)` of a title that
# is a `String` in the frame of the card, or `nothing` for any other title.
@iomap struct WidgetCardToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    child_iomaps::Any
    box::Any
    header::Any
    drawn::Any            # the lines of the title and the description (`DrawnTextLine`)
end

# The IO map of a visible fact group: the children of a `WidgetChildrenIoMap`, for
# each fact the node that covers its row and the `(top, bottom)` of the row in the
# frame of the group, and the lines of its texts. The printer derives them in the
# build that draws the rows. PAR-STABLE-IOMAP-IDENTITY.
@iomap struct WidgetFactGroupToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    child_iomaps::Any
    row_nodes::Any
    row_bounds::Any
    box::Any
    drawn::Any            # the lines of the title, the labels and the values (`DrawnTextLine`)
end

# The IO map of a tabbed pane: the fields of a `WidgetChildrenIoMap`, one entry
# for the content of each tab; `name_view`, the IO map of the text view that
# draws the name that holds the caret, or `nothing` for a pane that draws no
# strip; and `close_iomaps`, the IO map of the close button of each tab, or
# `nothing` for each tab of a pane that is not `closable`. The reader gives a key
# in a name to the name view, so the text domain edits a name as it edits every
# text.
@iomap struct WidgetTabbedPaneToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    child_iomaps::Any
    box::Any
    name_view::Any
    close_iomaps::Any
    strip_geometry::Any     # the geometry of the strip that the printer drew, or nothing for a pane that drew none
end

# An IO map that keeps `(x, y, child_iomap)` entries of the children of a container.
const _ChildEntriesIoMap = Union{WidgetChildrenIoMap, WidgetCardToGraphicsCanvasIoMap,
                                WidgetFactGroupToGraphicsCanvasIoMap,
                                WidgetTabbedPaneToGraphicsCanvasIoMap}

# The shape of the box of a widget, from its IO map.
_get_box_geometry(iomap) = iomap.box

# What a route reaches through a container: see `_collect_child_iomaps`.
ProjectionModule.get_child_iomaps(iomap::_ChildEntriesIoMap) =
    _collect_child_iomaps(iomap.child_iomaps...)

# A route reaches the content of each tab, and the close button of each tab.
ProjectionModule.get_child_iomaps(iomap::WidgetTabbedPaneToGraphicsCanvasIoMap) =
    _collect_child_iomaps(iomap.child_iomaps..., iomap.close_iomaps...)

# A widget with no child answers the baseline of its text by a method for its
# projection. One that draws no text answers none.
find_first_baseline(iomap::WidgetBoxIoMap) = find_first_baseline(iomap.projection, iomap)
find_first_baseline(projection, iomap::WidgetBoxIoMap) = nothing

# A container answers the baseline of its first child that has one, offset by the
# place of that child.
function find_first_baseline(iomap::_ChildEntriesIoMap)
    for entry in iomap.child_iomaps
        (entry isa Tuple && length(entry) == 3) || continue
        baseline = find_first_baseline(entry[3])
        baseline === nothing || return Int(unwrap_cell(entry[2])) + baseline
    end
    nothing
end

# ── The light under the pointer ─────────────────────────────────────────────
# An actionable widget draws the layer of the light over its surface while the
# pointer is on it or on a part inside it, and while it is enabled. Its mouse
# target says where the pointer is; no reader writes a state for the light. A
# disabled widget never lights.

# Whether the pointer is on `w` or on a part inside it.
_is_under_pointer(w) = get_mouse_target(w) !== nothing

# ── Projection structs ─────────────────────────────────────────────────────
#
# A widget projection holds one style field for each part and state that it
# draws, named `[<variant>_]<part>[_<state>]_<kind>`, and a constructor that
# fills every field from a scaled `WidgetTheme`. A keyword of that constructor
# replaces one field with a fixed value. A widget with the box insets has the
# default insets `margin`, `border` and `padding`, which an inset of the document
# replaces, and a color for each of its four box parts.
#
# Each projection is `@projection UntrackedCell struct`: a field that the
# constructor fills from the theme, scaled or not, reads it at each read, with no
# edge (`_themed`), and the appearance wrapper makes the view print again after a
# change of the theme. A field can not be written after the projection is built.

@projection UntrackedCell struct WidgetLabelToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText
    placeholder_color::StyleColor          # an image that is not decoded yet
    selected_color::StyleColor             # the band of the text selected as a whole
end

WidgetLabelToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                            margin = inset_default, border = inset_default, padding = inset_default,
                            margin_color = color_transparent, border_color = color_transparent,
                            padding_color = color_transparent, content_color = color_transparent,
                            label_text = _themed(StyleText, theme, _get_body_text),
                            placeholder_color = _themed(StyleColor, theme, t -> t.muted),
                            selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetLabelToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                padding_color, content_color, label_text, placeholder_color, selected_color)

@projection UntrackedCell struct WidgetTextToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    padding_disabled_color::StyleColor
    content_disabled_color::StyleColor
    label_text::StyleText                         # the text of the non-editable form
    label_disabled_text::StyleText
    placeholder_text::StyleText                   # the example that an empty field shows
    focus_ring_stroke::StyleStroke                # the widget holds the focus
    graphics_style::NamedTuple                    # the ring of the widget selected as a whole
    corner_radius::Int
    appearance::Any                               # whose theme of a language colors a field of code
    lines_per_notch::Int                          # lines that one notch of the wheel scrolls
    wheel_growth::Float64                         # factor of each fast notch of a run of the wheel
end

WidgetTextToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                           margin = inset_default,
                           border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                           padding = _themed(Inset, theme, t -> t.control_padding),
                           margin_color = color_transparent,
                           border_color = _themed(StyleColor, theme, t -> t.input),
                           padding_color = _themed(StyleColor, theme, t -> t.background),
                           content_color = _themed(StyleColor, theme, t -> t.background),
                           padding_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                           content_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                           label_text = _themed(StyleText, theme, _get_body_text),
                           label_disabled_text =
                               _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                           placeholder_text =
                               _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                           focus_ring_stroke =
                               _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                           graphics_style = _make_graphics_style(graphics_theme),
                           corner_radius = _themed(Int, theme, t -> t.radius),
                           appearance = theme isa ScaledTheme ? get_theme_appearance(theme) : nothing,
                           lines_per_notch = 3, wheel_growth = 1.25) =
    WidgetTextToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                               padding_color, content_color, padding_disabled_color,
                               content_disabled_color, label_text, label_disabled_text,
                               placeholder_text, focus_ring_stroke, graphics_style, corner_radius,
                               appearance, lines_per_notch, Float64(wheel_growth))

@projection UntrackedCell struct WidgetCheckboxToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    indicator_color::StyleColor              # the empty box
    indicator_checked_color::StyleColor      # the box when checked
    indicator_disabled_color::StyleColor
    indicator_stroke::StyleStroke            # the outline of the empty box
    indicator_disabled_stroke::StyleStroke
    check_color::StyleColor                  # the tick
    check_disabled_color::StyleColor
    focus_ring_stroke::StyleStroke
    indicator_size::Int
    corner_radius::Int
    label_text::StyleText                    # the label after the box
    label_disabled_text::StyleText
    label_gap::Int                           # between the box and its label
end

WidgetCheckboxToGraphicsCanvas(theme; measure,
                               margin = inset_default, border = inset_default, padding = inset_default,
                               margin_color = color_transparent, border_color = color_transparent,
                               padding_color = color_transparent, content_color = color_transparent,
                               indicator_color = _themed(StyleColor, theme, t -> t.background),
                               indicator_checked_color = _themed(StyleColor, theme, t -> t.primary),
                               indicator_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                               indicator_stroke =
                                   _themed(StyleStroke, theme, t -> StyleStroke(t.input, t.stroke)),
                               indicator_disabled_stroke =
                                   _themed(StyleStroke, theme, t -> StyleStroke(t.muted_foreground, t.stroke)),
                               check_color = _themed(StyleColor, theme, t -> t.primary_foreground),
                               check_disabled_color = _themed(StyleColor, theme, t -> t.muted_foreground),
                               focus_ring_stroke =
                                   _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                               indicator_size = _themed(Int, theme, t -> t.indicator_size),
                               corner_radius = _themed(Int, theme, t -> t.radius_small),
                               label_text = _themed(StyleText, theme, _get_body_text),
                               label_disabled_text =
                                   _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                               label_gap = _themed(Int, theme, t -> t.label_gap)) =
    WidgetCheckboxToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                   padding_color, content_color, indicator_color,
                                   indicator_checked_color, indicator_disabled_color, indicator_stroke,
                                   indicator_disabled_stroke, check_color, check_disabled_color,
                                   focus_ring_stroke, indicator_size, corner_radius, label_text,
                                   label_disabled_text, label_gap)

@projection UntrackedCell struct WidgetButtonToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    padding_disabled_color::StyleColor
    content_disabled_color::StyleColor
    label_text::StyleText
    label_disabled_text::StyleText
    layer_hovered_color::StyleColor        # over the surface while the pointer is inside
    layer_pressed_color::StyleColor        # over the surface while it is held down
    shadow_color::StyleColor
    shadow_offset::Int
    placeholder_color::StyleColor          # an image that is not decoded yet
    focus_ring_stroke::StyleStroke
    corner_radius::Int
    label_gap::Int                         # between the icon and the label
    icon_size::Float64                    # times the box of the icon, one line of the label
    selected_color::StyleColor             # the band of the label selected as a whole
end

WidgetButtonToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                             margin = inset_default,
                             border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                             padding = _themed(Inset, theme, t -> t.control_padding),
                             margin_color = color_transparent,
                             border_color = _themed(StyleColor, theme, t -> t.border),
                             padding_color = _themed(StyleColor, theme, t -> t.background),
                             content_color = _themed(StyleColor, theme, t -> t.background),
                             padding_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             content_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             label_text = _themed(StyleText, theme, _get_label_text),
                             label_disabled_text =
                                 _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                             layer_hovered_color = _themed(StyleColor, theme, _get_hover_layer),
                             layer_pressed_color = _themed(StyleColor, theme, _get_pressed_layer),
                             shadow_color = _themed(StyleColor, theme, t -> t.shadow),
                             shadow_offset = _themed(Int, theme, t -> t.shadow_offset),
                             placeholder_color = _themed(StyleColor, theme, t -> t.muted),
                             focus_ring_stroke =
                                 _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                             corner_radius = _themed(Int, theme, t -> t.radius),
                             label_gap = _themed(Int, theme, t -> t.label_gap),
                             icon_size = _themed(Float64, theme, t -> t.icon_size),
                             selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetButtonToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                 padding_color, content_color, padding_disabled_color,
                                 content_disabled_color, label_text, label_disabled_text,
                                 layer_hovered_color, layer_pressed_color, shadow_color, shadow_offset,
                                 placeholder_color, focus_ring_stroke, corner_radius, label_gap,
                                 icon_size, selected_color)

@projection UntrackedCell struct WidgetLinkToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    link_text::StyleText
    link_disabled_text::StyleText          # a link that opens nothing
    underline_width::Int                   # the line under the face while the pointer is on the link
    focus_ring_stroke::StyleStroke
    corner_radius::Int
    label_gap::Int                         # between the icon and the text
    icon_size::Float64                     # times the height of the line of the text
    selected_color::StyleColor             # the band of the text selected as a whole
end

WidgetLinkToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                           margin = inset_default, border = inset_default, padding = inset_default,
                           margin_color = color_transparent, border_color = color_transparent,
                           padding_color = color_transparent, content_color = color_transparent,
                           link_text = _themed(StyleText, theme, _get_link_text),
                           link_disabled_text = _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                           underline_width = _themed(Int, theme, t -> t.border_width),
                           focus_ring_stroke =
                               _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                           corner_radius = _themed(Int, theme, t -> t.radius),
                           label_gap = _themed(Int, theme, t -> t.label_gap),
                           icon_size = _themed(Float64, theme, t -> t.icon_size),
                           selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetLinkToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                               padding_color, content_color, link_text, link_disabled_text, underline_width,
                               focus_ring_stroke, corner_radius, label_gap, icon_size, selected_color)

@projection UntrackedCell struct WidgetTooltipToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText
    corner_radius::Int
end

WidgetTooltipToGraphicsCanvas(theme; measure,
                              margin = inset_default,
                              border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                              padding = _themed(Inset, theme, t -> t.control_padding),
                              margin_color = color_transparent,
                              border_color = _themed(StyleColor, theme, t -> t.border),
                              padding_color = _themed(StyleColor, theme, t -> t.popover),
                              content_color = _themed(StyleColor, theme, t -> t.popover),
                              label_text = _themed(StyleText, theme, t -> StyleText(t.font, t.popover_foreground)),
                              corner_radius = _themed(Int, theme, t -> t.radius)) =
    WidgetTooltipToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                  padding_color, content_color, label_text, corner_radius)

# A menu bar is the variant `horizontal`, with no fields of its own: it draws on
# the surface of the bar that holds it. A dropdown is the variant `vertical`, and
# it draws the popover surface of the theme, because it is a window of its own.
@projection UntrackedCell struct WidgetMenuToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    vertical_border::Inset
    vertical_padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    vertical_border_color::StyleColor
    vertical_padding_color::StyleColor
    vertical_content_color::StyleColor
    font::StyleFont             # used to measure the per-item row height
    bar_gap::Int                # between the items of a horizontal menu bar
    highlighted_color::StyleColor   # behind the item that the keys lit, the selection band
end

WidgetMenuToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                           margin = inset_default, border = inset_default,
                           padding = _themed(Inset, theme, t -> t.menu_bar_padding),
                           vertical_border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                           vertical_padding = _themed(Inset, theme, t -> _make_uniform_inset(t.menu_padding)),
                           margin_color = color_transparent, border_color = color_transparent,
                           padding_color = color_transparent, content_color = color_transparent,
                           vertical_border_color = _themed(StyleColor, theme, t -> t.border),
                           vertical_padding_color = _themed(StyleColor, theme, t -> t.popover),
                           vertical_content_color = _themed(StyleColor, theme, t -> t.popover),
                           font = _themed(StyleFont, theme, t -> t.font),
                           bar_gap = _themed(Int, theme, t -> t.bar_gap),
                           highlighted_color = _make_selected_row_color(graphics_theme)) =
    WidgetMenuToGraphicsCanvas(measure, margin, border, padding, vertical_border, vertical_padding,
                               margin_color, border_color, padding_color, content_color,
                               vertical_border_color, vertical_padding_color,
                               vertical_content_color, font, bar_gap, highlighted_color)

# An item that opens a menu is the name of the menu on a bar, the variant
# `submenu`; any other item is a command of a menu. Each takes its own padding.
@projection UntrackedCell struct WidgetMenuItemToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    submenu_padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText            # font + foreground
    label_disabled_text::StyleText   # label when disabled (item or bound command)
    layer_hovered_color::StyleColor                 # hover surface behind the item (Stage 6)
    label_gap::Int                   # between a leading icon and the label
    popup_gap::Int                   # below the item, where its submenu opens
    icon_size::Float64              # times the box of a leading icon, one line of the label
    keys_text::StyleText             # the keys of the item, at its right edge
    keys_gap::Int                    # between the label and the keys
end

WidgetMenuItemToGraphicsCanvas(theme; measure,
                               margin = inset_default, border = inset_default,
                               padding = _themed(Inset, theme, t -> t.menu_item_padding),
                               submenu_padding = _themed(Inset, theme, t -> t.menu_name_padding),
                               margin_color = color_transparent, border_color = color_transparent,
                               padding_color = color_transparent, content_color = color_transparent,
                               label_text = _themed(StyleText, theme, _get_body_text),
                               label_disabled_text =
                                   _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                               layer_hovered_color = _themed(StyleColor, theme, _get_hover_layer),
                               label_gap = _themed(Int, theme, t -> t.label_gap),
                               popup_gap = _themed(Int, theme, t -> t.popup_gap),
                               icon_size = _themed(Float64, theme, t -> t.icon_size),
                               keys_text = _themed(StyleText, theme, _get_quiet_text),
                               keys_gap = _themed(Int, theme, t -> t.section_gap)) =
    WidgetMenuItemToGraphicsCanvas(measure, margin, border, padding, submenu_padding, margin_color,
                                   border_color, padding_color, content_color, label_text,
                                   label_disabled_text,
                                   layer_hovered_color, label_gap, popup_gap, icon_size, keys_text, keys_gap)

@projection UntrackedCell struct WidgetToolbarItemToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText            # font (the size of the icon) + foreground
    label_disabled_text::StyleText   # icon and label when disabled
    layer_hovered_color::StyleColor                 # the layer while the pointer is on the item
    layer_pressed_color::StyleColor  # the layer while the left button is held on the item
    layer_stroke::StyleStroke        # the outline of the layer: the item shows as a button
    corner_radius::Int
    icon_size::Float64               # times the box of the icon, one line of the label
    badge::Any                       # the colors of the roles of a decorated icon and its marks
    selected_color::StyleColor       # the band of the label selected as a whole
end

WidgetToolbarItemToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                                  margin = inset_default, border = inset_default,
                                  padding = _themed(Inset, theme, t -> t.toolbar_item_padding),
                                  margin_color = color_transparent, border_color = color_transparent,
                                  padding_color = color_transparent, content_color = color_transparent,
                                  label_text = _themed(StyleText, theme, _get_body_text),
                                  label_disabled_text =
                                      _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                                  layer_hovered_color = _themed(StyleColor, theme, _get_hover_layer),
                                  layer_pressed_color = _themed(StyleColor, theme, _get_pressed_layer),
                                  layer_stroke =
                                      _themed(StyleStroke, theme, t -> StyleStroke(t.border, t.border_width)),
                                  corner_radius = _themed(Int, theme, t -> t.radius),
                                  icon_size = _themed(Float64, theme, t -> t.icon_size),
                                  badge = WidgetBadgeToGraphicsCanvas(theme; measure),
                                  selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetToolbarItemToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                      padding_color, content_color, label_text, label_disabled_text,
                                      layer_hovered_color, layer_pressed_color, layer_stroke,
                                      corner_radius, icon_size, badge, selected_color)

@projection UntrackedCell struct WidgetCompositeToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    graphics_style::NamedTuple           # the ring around a child selected as a whole
end

WidgetCompositeToGraphicsCanvas(theme; graphics_theme = nothing,
                                margin = inset_default, border = inset_default, padding = inset_default,
                                margin_color = color_transparent, border_color = color_transparent,
                                padding_color = color_transparent, content_color = color_transparent,
                                graphics_style = _make_graphics_style(graphics_theme)) =
    WidgetCompositeToGraphicsCanvas(margin, border, padding, margin_color, border_color, padding_color,
                                    content_color, graphics_style)

@projection UntrackedCell struct WidgetShellToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    font::StyleFont             # measures the menu/toolbar band heights
    band_gap::Int               # gap below the toolbar band
    band_item_gap::Int          # between the menu bar and the toolbar of one row
    band_color::StyleColor      # the surface of a row that holds both bands
    band_line_stroke::StyleStroke   # the line under the menu bar and the toolbar, above the status bar
end

WidgetShellToGraphicsCanvas(theme;
                            margin = inset_default, border = inset_default, padding = inset_default,
                            margin_color = color_transparent,
                            border_color = color_transparent,
                            padding_color = _themed(StyleColor, theme, t -> t.muted),
                            content_color = _themed(StyleColor, theme, t -> t.muted),
                            font = _themed(StyleFont, theme, t -> t.font),
                            band_gap = _themed(Int, theme, t -> t.band_gap),
                            band_item_gap = _themed(Int, theme, t -> t.bar_gap),
                            band_color = _themed(StyleColor, theme, t -> t.chrome),
                            band_line_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.border, t.border_width))) =
    WidgetShellToGraphicsCanvas(margin, border, padding, margin_color, border_color,
                                padding_color, content_color, font, band_gap, band_item_gap,
                                band_color, band_line_stroke)

@projection UntrackedCell struct WidgetTitlePaneToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    title_bar_color::StyleColor                 # fill of the title row
    title_text::StyleText        # bold title
    body_text::StyleText         # string-content body
    title_gap::Int
end

WidgetTitlePaneToGraphicsCanvas(theme; measure,
                                margin = inset_default, border = inset_default, padding = inset_default,
                                margin_color = color_transparent, border_color = color_transparent,
                                padding_color = color_transparent, content_color = color_transparent,
                                title_bar_color = color_transparent,
                                title_text = _themed(StyleText, theme, _get_title_text),
                                body_text = _themed(StyleText, theme, t -> StyleText(t.font, t.card_foreground)),
                                title_gap = _themed(Int, theme, t -> t.title_gap)) =
    WidgetTitlePaneToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                    padding_color, content_color, title_bar_color, title_text, body_text,
                                    title_gap)

@projection UntrackedCell struct WidgetSplitPaneToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    splitter_stroke::StyleStroke    # divider color + thickness
    slot_padding::Inset             # the space that each slot gives to what it holds
    splitter_band_color::StyleColor # the band of a divider that the pointer rests on or that is dragged
    splitter_band_width::Int        # across the band, centred on the divider
    band_delay::Float64             # seconds that the pointer rests on a divider before its band shows
    fade_duration::Float64          # seconds that the band takes to fade in and to fade out
end

WidgetSplitPaneToGraphicsCanvas(theme;
                                margin = inset_default, border = inset_default, padding = inset_default,
                                margin_color = color_transparent, border_color = color_transparent,
                                padding_color = color_transparent, content_color = color_transparent,
                                splitter_stroke =
                                    _themed(StyleStroke, theme, t -> StyleStroke(t.border, t.border_width)),
                                slot_padding = _themed(Inset, theme, t -> t.slot_padding),
                                splitter_band_color = _themed(StyleColor, theme, t -> t.ring),
                                splitter_band_width = _themed(Int, theme, t -> t.splitter_band_width),
                                band_delay = 0.3, fade_duration = 0.1) =
    WidgetSplitPaneToGraphicsCanvas(margin, border, padding, margin_color, border_color, padding_color,
                                    content_color, splitter_stroke, slot_padding, splitter_band_color,
                                    splitter_band_width, Float64(band_delay), Float64(fade_duration))

@projection UntrackedCell struct WidgetTabbedPaneToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    font::StyleFont
    tab_strip_color::StyleColor           # the tab strip's own fill, the surface of the chrome
    tab_color::StyleColor                 # an unselected tab
    tab_selected_color::StyleColor        # the selected tab's raised fill
    tab_active_stroke::StyleStroke        # the rail over the open tab while the strip holds the keyboard
    tab_text::StyleText
    tab_selected_text::StyleText
    page_color::StyleColor                # the area below the strip
    graphics_style::NamedTuple            # the ring around a page selected as a whole
    tab_padding::Inset
    corner_radius::Int
    label_gap::Int                        # between a tab's icon and its label, and before its button
    icon_size::Float64                   # times the box of an icon and of a button, one line
    badge::Any                            # the badge printer of the theme, for the badges of a label
    tab_row_line_stroke::StyleStroke      # the line under the tab row, open under the selected tab
    slot_padding::Inset                   # the space that the page gives to what it holds
    minimum_name_ems::Int                 # the least width of a name that shrinks, in widths of "M"
    drop_color::StyleColor                # the line at the place where a dragged tab would land
    selected_color::StyleColor            # the band behind a name selected as a whole, or a range in it
end

WidgetTabbedPaneToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                                 margin = inset_default, border = inset_default,
                                 padding = _themed(Inset, theme, t -> t.tabbed_pane_padding),
                                 margin_color = color_transparent, border_color = color_transparent,
                                 padding_color = color_transparent, content_color = color_transparent,
                                 font = _themed(StyleFont, theme, t -> t.font),
                                 tab_strip_color = _themed(StyleColor, theme, t -> t.chrome),
                                 tab_color = color_transparent,
                                 tab_selected_color = _themed(StyleColor, theme, t -> t.muted),
                                 tab_active_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.primary, 2)),
                                 tab_text = _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                                 tab_selected_text = _themed(StyleText, theme, t -> StyleText(t.selected_tab_font, t.foreground)),
                                 page_color = _themed(StyleColor, theme, t -> t.muted),
                                 graphics_style = _make_graphics_style(graphics_theme),
                                 tab_padding = _themed(Inset, theme, t -> t.tab_padding),
                                 corner_radius = _themed(Int, theme, t -> t.radius),
                                 label_gap = _themed(Int, theme, t -> t.label_gap),
                                 icon_size = _themed(Float64, theme, t -> t.icon_size),
                                 badge = WidgetBadgeToGraphicsCanvas(theme; measure),
                                 tab_row_line_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.border, t.border_width)),
                                 slot_padding = _themed(Inset, theme, t -> t.slot_padding),
                                 minimum_name_ems = 4,
                                 drop_color = _themed(StyleColor, theme, t -> t.primary),
                                 selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetTabbedPaneToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                     padding_color, content_color, font, tab_strip_color, tab_color,
                                     tab_selected_color, tab_active_stroke, tab_text, tab_selected_text, page_color,
                                     graphics_style, tab_padding, corner_radius, label_gap,
                                     icon_size, badge, tab_row_line_stroke, slot_padding, minimum_name_ems,
                                     drop_color, selected_color)

# The one scroll pane projection. It emits a `GraphicsCanvas` carrying the
# pane's real width and height — a parent that MEASURES its child (a WidgetCard
# sizing its body) needs them, or it under-sizes and the clipped viewport draws
# past its border — wrapping a `GraphicsViewport` that does the clipping.
#
# `chrome = false` omits the background fill, for a caller that paints its own
# or wants the pane to disappear into its surroundings. That is the only thing
# the retired `WidgetScrollPaneToGraphicsViewport` did differently; it was a
# second copy of the same viewport and the same coordinate arithmetic, and the
# copies drifted — one translated every pointer event and the other only the
# press, so a scrolled list's hover lagged the pointer by the scroll offset.
@projection UntrackedCell struct WidgetScrollPaneToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor        # viewport fill; color_transparent paints none
    font::StyleFont                  # measures the scroll step
    scroll_bar_thickness::Int        # across each bar that the pane draws
    lines_per_notch::Int             # lines that one notch of the wheel scrolls
    wheel_growth::Float64            # factor of each fast notch of a run of the wheel; 1 is no speed-up
end

WidgetScrollPaneToGraphicsCanvas(theme; measure,
                                 font = _themed(StyleFont, theme, t -> t.font),
                                 margin = inset_default, border = inset_default, padding = inset_default,
                                 margin_color = color_transparent, border_color = color_transparent,
                                 padding_color = color_transparent,
                                 content_color = color_transparent,
                                 scroll_bar_thickness = _themed(Int, theme, t -> t.scroll_bar_thickness),
                                 lines_per_notch = 3, wheel_growth = 1.25) =
    WidgetScrollPaneToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                                     content_color, font, scroll_bar_thickness, lines_per_notch,
                                     Float64(wheel_growth))

@projection UntrackedCell struct WidgetTransformPaneToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor         # default viewport fill
    font::StyleFont                   # measures the pan step
    lines_per_notch::Int              # lines that one notch of the wheel pans
    wheel_growth::Float64             # factor of each fast notch of a run of the wheel; 1 is no speed-up
end

WidgetTransformPaneToGraphicsCanvas(theme; measure,
                                    font = _themed(StyleFont, theme, t -> t.font),
                                    margin = inset_default, border = inset_default, padding = inset_default,
                                    margin_color = color_transparent, border_color = color_transparent,
                                    padding_color = color_transparent,
                                    content_color = _themed(StyleColor, theme, t -> t.background),
                                    lines_per_notch = 3, wheel_growth = 1.25) =
    WidgetTransformPaneToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                                        content_color, font, lines_per_notch, Float64(wheel_growth))

@projection UntrackedCell struct WidgetToolbarToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    font::StyleFont          # measures each item's advance
    item_gap::Int
end

WidgetToolbarToGraphicsCanvas(theme; measure,
                              margin = inset_default, border = inset_default,
                              padding = _themed(Inset, theme, t -> t.toolbar_padding),
                              margin_color = color_transparent, border_color = color_transparent,
                              padding_color = color_transparent, content_color = color_transparent,
                              font = _themed(StyleFont, theme, t -> t.font),
                              item_gap = _themed(Int, theme, t -> t.item_gap)) =
    WidgetToolbarToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                  padding_color, content_color, font, item_gap)

@projection UntrackedCell struct WidgetScrollBarToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    track_color::StyleColor           # rail fill at rest
    track_hovered_color::StyleColor   # rail fill while the pointer is on the bar or the thumb is dragged
    thumb_color::StyleColor           # thumb fill at rest
    thumb_hovered_color::StyleColor   # thumb fill while the pointer is on the bar or the thumb is dragged
    thumb_scrolled_color::StyleColor  # thumb fill for `show_duration` after a scroll
    minimum_thumb_length::Int
    thickness::Int                    # across the bar, where nothing sizes it
    show_duration::Float64            # seconds that the thumb shows after a scroll
    fade_duration::Float64            # seconds that the thumb takes to fade out
end

# A bar lies over the content that it scrolls, so it shows nothing at rest and
# covers no content. It shows at once while the pointer is on it or its thumb is
# dragged, and its thumb shows for `show_duration` seconds after a scroll. Then
# the thumb fades out over `fade_duration` seconds. A maker that wants a bar at
# rest gives `thumb_color`.
WidgetScrollBarToGraphicsCanvas(theme;
                                margin = inset_default, border = inset_default, padding = inset_default,
                                margin_color = color_transparent, border_color = color_transparent,
                                padding_color = color_transparent, content_color = color_transparent,
                                track_color = color_transparent,
                                track_hovered_color = _themed(StyleColor, theme, t -> t.muted),
                                thumb_color = color_transparent,
                                thumb_hovered_color = _themed(StyleColor, theme, t -> t.input),
                                thumb_scrolled_color = _themed(StyleColor, theme, t -> t.border),
                                minimum_thumb_length = _themed(Int, theme, t -> t.scroll_thumb_minimum),
                                thickness = _themed(Int, theme, t -> t.scroll_bar_thickness),
                                show_duration = 1.0, fade_duration = 0.15) =
    WidgetScrollBarToGraphicsCanvas(margin, border, padding, margin_color, border_color, padding_color,
                                    content_color, track_color, track_hovered_color, thumb_color,
                                    thumb_hovered_color, thumb_scrolled_color, minimum_thumb_length,
                                    thickness, Float64(show_duration), Float64(fade_duration))

# ── IoMap for WidgetScrollPane ─────────────────────────────────────────────

@iomap struct WidgetScrollPaneToGraphicsCanvasIoMap
    projection::Any
    input::WidgetScrollPane
    output::GraphicsCanvas
    content_iomap::Any
    bars::Any        # the bars that the pane draws: `(field, document, iomap, place)` each
    parts::Any       # the parts of a `ScrollLayout` that the pane takes apart, or `nothing`
    revealed_scroll::Any # the cell of the offset that shows the selection when the pane starts, or `nothing`
    box::Any
end

# What a route reaches through this container: see `_collect_child_iomaps`.
ProjectionModule.get_child_iomaps(iomap::WidgetScrollPaneToGraphicsCanvasIoMap) =
    _collect_child_iomaps(iomap.content_iomap)

# ── IoMap for WidgetTransformPane ──────────────────────────────────────────

@iomap struct WidgetTransformPaneToGraphicsCanvasIoMap
    projection::Any
    input::WidgetTransformPane
    output::GraphicsCanvas
    content_iomap::Any
    box::Any
end

# What a route reaches through this container: see `_collect_child_iomaps`.
ProjectionModule.get_child_iomaps(iomap::WidgetTransformPaneToGraphicsCanvasIoMap) =
    _collect_child_iomaps(iomap.content_iomap)

# ── Text helpers ───────────────────────────────────────────────────────────

# Push `text` as one line whose line box has its top at `y`: the text sits on the
# baseline of that line (`compute_line_box`).
function _push_text!(elems::Vector, measure::TextMeasure, font::StyleFont, text::AbstractString,
                     x::Int, y::Int, fg::StyleColor)
    push!(elems, GraphicsText(text, x, y + compute_line_box(measure, text, font).text_y; font, measure, color = fg))
end

# ── Text that must fit a width ──────────────────────────────────────────────
#
# A widget draws its own text as one measured line, and a line longer than the
# box is drawn past the edge and lost. Where the widget knows a width — the one
# it was told, or the one it was offered — it breaks the text to that width
# instead. Prose in a document is broken by `WordWrapping`, which this cannot
# use: a `String` in a widget field is not a `TextDocument`, and making one of
# it would give every label a domain it does not have.

# The lines `text` breaks into so that each fits `bound`, measured in `font`.
# A line break always ends a line. A text with no line break that fits is one
# line, so a widget whose text fits draws exactly the one line that it measures.
# A word wider than the bound keeps its own line: nothing can make a word
# narrower. A `bound` of zero is no bound.
function _text_lines(measure, font::StyleFont, text::AbstractString, bound::Int)
    !occursin('\n', text) && (bound <= 0 || first(_text_size(measure, font, text)) <= bound) &&
        return String[String(text)]
    out = String[]
    for paragraph in split(text, '\n'; keepempty = true)
        # A line break always ends a line; a line that fits stays whole.
        if bound <= 0 || first(_text_size(measure, font, paragraph)) <= bound
            push!(out, String(paragraph))
            continue
        end
        current = ""
        for word in split(paragraph, ' ')
            candidate = isempty(current) ? String(word) : current * " " * String(word)
            if isempty(current) || first(_text_size(measure, font, candidate)) <= bound
                current = candidate
            else
                push!(out, current)
                current = String(word)
            end
        end
        push!(out, current)
    end
    out
end

# One text, drawn from `x, y` down, broken to `bound`. Answers the width of the
# widest line and the height of all of them. With `max_lines` above 0, only that
# many lines are drawn, and the last ends with an ellipsis where the text goes on.
# A `LineSpacing` in `spacing` sets the height of each line, with the half of its
# leading above the text; `nothing` keeps the lines of the font.
#
# With `drawn`, a vector of `DrawnTextLine`, and `part`, the path of the part of the
# input that `text` shows, each line that the block draws is recorded with the
# character of `text` where it starts.
function _push_text_block!(elements::Vector, measure, style::StyleText,
                           text::AbstractString, x::Int, y::Int, bound::Int;
                           max_lines::Int = 0, spacing = nothing, part = nothing, drawn = nothing)
    width = 0
    height = 0
    lines = _limit_text_lines(measure, style.font, _text_lines(measure, style.font, text, bound),
                              bound, max_lines)
    starts = drawn === nothing ? nothing : _find_line_starts(text, lines)
    for (index, line) in enumerate(lines)
        if spacing === nothing
            drawn_width, step = _text_size(measure, style.font, line)
            lift = 0
        else
            box = compute_line_box(measure, line, style.font; spacing)
            drawn_width, step, lift = box.width, box.height, box.text_y
        end
        _push_text!(elements, measure, style.font, line, x, y + height + Int(lift), style.color)
        drawn === nothing || push!(drawn, DrawnTextLine(last(elements), part, starts[index]))
        width = max(width, Int(drawn_width))
        height += Int(step)
    end
    (width, height)
end

# The lines of a text of at most `max_lines`, when it is above 0: the last line
# that is drawn ends with "…", and it is cut to fit `bound` with the ellipsis.
function _limit_text_lines(measure, font::StyleFont, lines::Vector{String}, bound::Int, max_lines::Int)
    max_lines <= 0 && return lines
    # A kept line that is wider than the bound, such as one long word, is cut too.
    kept = String[_make_ellipsis_line(measure, font, line, bound) for line in lines[1:min(max_lines, length(lines))]]
    length(lines) <= max_lines && return kept
    kept[end] = _make_ellipsis_line(measure, font, kept[end] * " " * lines[max_lines + 1], bound)
    kept
end

# `text` cut at the end so that it and "…" fit `bound`; the whole text when it fits.
function _make_ellipsis_line(measure, font::StyleFont, text::AbstractString, bound::Int)
    (bound <= 0 || first(_text_size(measure, font, text)) <= bound) && return String(text)
    characters = collect(rstrip(text))
    while !isempty(characters)
        pop!(characters)
        candidate = rstrip(String(characters)) * "…"
        first(_text_size(measure, font, candidate)) <= bound && return candidate
    end
    "…"
end

# The width of `text` in `font` and the height of the line that holds it.
function _text_size(measure::TextMeasure, font::StyleFont, text::AbstractString)
    line = compute_line_box(measure, text, font)
    (line.width, line.height)
end

# ── Image / polymorphic content helpers ─────────────────────────────────────

# Decoded pixel payload of an ImageDocument and its natural size, read straight
# from the image's `raw` cell:
#   (data, natural_w, natural_h)  when decoded
#   (nothing, 0, 0)               until decoded (printer draws a placeholder)
# Mirrors TextToGraphics' `_extract_image_data`: the domain layer only *reads*
# the raw bytes, never decodes (that is the backend's job).
function _image_payload(img::ImageDocument)
    raw = hasfield(typeof(img), :raw) ? img.raw : nothing
    if raw isa Tuple && length(raw) == 3
        return (raw, Int(raw[2]), Int(raw[3]))
    end
    (raw, 0, 0)
end

# An `Image` answers its pixel cell itself, which only the paint of a backend
# reads, and its natural size from `get_image_natural_size`, which asks a task for
# the size in the head of the file. Until the first answer it measures as
# `_UNMEASURED_IMAGE_SIZE`, which the slot of the label then fits.
const _UNMEASURED_IMAGE_SIZE = (320, 240)

function _image_payload(img::Image)
    natural_size = get_image_natural_size(img)
    width, height = natural_size === nothing ? _UNMEASURED_IMAGE_SIZE : natural_size
    (getfield(img, :pixels), width, height)
end

# The rendered content size of a widget's polymorphic `content`: an ImageDocument
# measures to its natural size, anything else is stringified and text-measured.
function _content_size(measure, font::StyleFont, content)
    if content isa ImageDocument
        _, iw, ih = _image_payload(content)
        return (iw, ih)
    end
    _text_size(measure, font, string(content))
end

# The size an image draws at: its natural size, or smaller, in its shape, to
# fit the maximum of the range the parent gave on each axis less the box. A free
# axis does not bound the image. The image keeps at least one pixel.
function _fit_image_size(width::Int, height::Int, ctx, inset_width::Int, inset_height::Int)
    (width > 0 && height > 0 && ctx !== nothing) || return (width, height)
    scale = 1.0
    ctx.maximum_width === nothing ||
        (scale = min(scale, max(1, Int(ctx.maximum_width[]) - inset_width) / width))
    ctx.maximum_height === nothing ||
        (scale = min(scale, max(1, Int(ctx.maximum_height[]) - inset_height) / height))
    scale == 1.0 ? (width, height) : (max(1, round(Int, width * scale)), max(1, round(Int, height * scale)))
end

# Push a widget's polymorphic `content` into `elems` at (x, y). An ImageDocument
# becomes a GraphicsImage (a rect in `placeholder_color` when not yet decoded);
# everything else is drawn as label text. `cw`/`ch` are the resolved content box.
function _push_content!(elems::Vector, measure, label::StyleText, content,
                        x::Int, y::Int, cw::Int, ch::Int; placeholder_color::StyleColor)
    if content isa ImageDocument
        data, _, _ = _image_payload(content)
        if data === nothing
            # Not decoded yet — keep layout stable with a placeholder.
            _push_panel!(elems, x, y, cw, ch; fill = placeholder_color)
        else
            # A picture whose pixels have not come, or whose read failed, shows a box under its pixels.
            content isa Image && (content.decoded_count < 0 || content.failure !== nothing) &&
                _push_panel!(elems, x, y, cw, ch; fill = placeholder_color)
            push!(elems, GraphicsImage(Int32(x), Int32(y), Int32(cw), Int32(ch), data))
        end
    else
        _push_text!(elems, measure, label.font, string(content), x, y, label.color)
    end
end

# ── Width resolution (content-aware + layout-aware) ─────────────────────────

# The sizing rule, once, for both axes. The parent gives each axis a range, a
# minimum and a maximum (`PrinterContext`); the widget draws
# `max(minimum, content)`, or its authored size.
#
#   - an exact range (the minimum is the maximum) is the size of the widget, so
#     the widget takes its slot in a layout, and cuts a larger content at its box;
#   - a bounded or a free range has no minimum, so the widget draws its content;
#   - in a bounded or a free range the widget never goes under its content — the
#     measured content plus its padding; an ancestor cuts what passes the maximum.
#
# A widget with no measurable content (progress, slider, skeleton) has a content
# of 0 and sizes from the minimum or from its authored value.
#
# The two axes are the same rule with a different field. Whether a widget fills
# on an axis is decided by the range its parent gave there, which is the parent's
# business and not the widget's.
# An overlay — a tooltip, a menu, a context menu — sizes to its content and to any
# size its caller asked for, and is then CAPPED at the maximum of the range rather
# than stretched to the minimum. A tooltip that filled its window would be a panel.
# An authored size does not hold the space around the box, as in `_resolve_size`.
function _resolve_overlay(ctx, axis::Symbol, authored::Int, content::Int)
    base = max(authored > 0 ? authored + _get_given_space_extent(ctx, axis) : 0, content)
    edge = ctx === nothing ? nothing :
           axis === :x ? ctx.maximum_width : ctx.maximum_height
    edge === nothing ? base : min(base, max(0, Int(edge[])))
end

# A widget's extent on one axis: `max(minimum, content)`, or the authored size.
# `authored` is the size the widget was given — `w.width`, `w.height`, a row
# count — and `content` is what it drew.
#
# An authored size is `Fixed`: a caller that wrote a number meant it, and a range
# that overrode it would take that away. `0` means the widget authored nothing.
# The widget then takes the minimum of the range its parent gave when its
# content is smaller: an exact range stretches it to the slot, and a bounded or
# a free range, whose minimum is 0, leaves it at its content.
#
# An exact range is a size that is decided, and the widget takes it, as it takes
# an authored size. In a bounded or a free range the content is a floor under the
# minimum, so a stack can tell a child that is too big from one that fits. A
# widget told to be 40 wide, or given exactly 40, draws 40 and cuts its content at
# its box (`_cut_content_at_box!`). The maximum of a bounded range does not cut the
# widget: an ancestor cuts what passes it.
#
# An authored size does not hold the space that the parent gives around the box
# (`_get_given_space`), so the widget is the authored size and the space. The
# content, the minimum and an exact range hold the space.
function _resolve_size(ctx, axis::Symbol, authored::Int, content::Int=0)
    authored > 0 && return authored + _get_given_space_extent(ctx, axis)
    ctx === nothing && return content
    exact = axis === :x ? get_exact_width(ctx) : get_exact_height(ctx)
    exact === nothing || return max(0, Int(exact[]))
    minimum = axis === :x ? ctx.minimum_width : ctx.minimum_height
    minimum === nothing ? content : max(0, Int(minimum[]), content)
end

# The extent that the space given around a box takes on `axis`.
function _get_given_space_extent(ctx, axis::Symbol)
    left, top, right, bottom = _get_given_space(ctx)
    axis === :x ? left + right : top + bottom
end

_resolve_width(ctx, authored::Int, content::Int=0) =
    _resolve_size(ctx, :x, authored, content)

_resolve_height(ctx, authored::Int, content::Int=0) =
    _resolve_size(ctx, :y, authored, content)

# ── Canvas construction helper ─────────────────────────────────────────────

# A canvas of already-drawn children, which reports the extent they reach. The
# bounds are a computed cell rather than a number, because a child's own extent
# may be a cell that has no value yet when this is built.
function _make_canvas(x::Int, y::Int, elems::Vector)
    kept = CellVector(Cell[Cell(e) for e in elems])
    bounds = Cell(@computation begin
        w = 0; h = 0
        for e in kept
            ew, eh = get_graphics_size(e)
            w = max(w, ew); h = max(h, eh)
        end
        (w, h)
    end)
    GraphicsCanvas(Int32(x), Int32(y),
                   Cell(@computation Int32(bounds[][1])),
                   Cell(@computation Int32(bounds[][2])),
                   kept, layout_none, true, Cell(nothing))
end

# The same, with its top a cell: a wrapper whose place follows what is above it,
# and that stays the same wrapper when it moves.
function _make_canvas(x::Int, y::Cell, elems::Vector)
    canvas = _make_canvas(x, 0, elems)
    GraphicsCanvas(getfield(canvas, :x), y, getfield(canvas, :w), getfield(canvas, :h),
                   getfield(canvas, :elements), layout_none, true, Cell(nothing))
end

function _make_canvas(x::Int, y::Int, w::Int, h::Int, elems::Vector)
    GraphicsCanvas(Int32(x), Int32(y), Int32(w), Int32(h),
                   CellVector(Cell[Cell(e) for e in elems]),
                   layout_none, true, Cell(nothing))
end

# Reactive analogue of `_make_canvas`: `build_fn()` returns
# `(; width, height, elements)` and is run inside a cell, so a leaf's extent and
# membership re-derive when the widget's cells change while the canvas keeps its
# identity (PAR-STABLE-IOMAP-IDENTITY). `x`/`y` are the leaf's own fixed origin
# (the parent positions it). Reads of the widget/style cells inside `build_fn`
# are what wire the reactivity. Replaces the eager `_make_canvas` at each leaf
# whose extent/membership depends on reactive widget state.
# Build the reactive canvas from an existing build cell (`build[] ->
# (; width, height, elements)`). A leaf whose IoMap must also expose the extent
# (e.g. a form control whose reader hit-tests `control_width`/`control_height`)
# holds the same `build` cell and stores `Cell(@computation build[].width)` etc.,
# so the canvas and the reader read one shared derivation.
function _reactive_canvas_cell(x::Int, y::Int, build::Cell)
    GraphicsCanvas(Int32(x), Int32(y),
                   Cell(@computation Int32(build[].width)),
                   Cell(@computation Int32(build[].height)),
                   CellVector(@computation build[].elements),
                   layout_none, true, Cell(nothing))
end

# Convenience for leaves that need only the canvas: make the build cell from a thunk.
_reactive_canvas(x::Int, y::Int, build_fn) = _reactive_canvas_cell(x, y, Cell(Computation(build_fn)))

# The box a routed child takes in its container's frame, where a selection ring
# goes: the entry's offset, the child canvas's own origin, and the child's
# extent. A canvas that states its extent is taken at its word; any other child
# is measured. A child that takes the focus has no box here, because it draws
# its own focus ring when it is selected.
function _get_entry_box(x, y, cim)
    # A control that takes the focus draws its own ring when it is selected.
    is_focusable_document(get_iomap_input(cim)) && return nothing
    child = cim.output
    child isa GraphicsDocument || return nothing
    x0, y0 = child isa GraphicsCanvas ? (Int(child.x[]), Int(child.y[])) : (0, 0)
    stated = child isa GraphicsCanvas && Int(child.w[]) > 0 && Int(child.h[]) > 0
    w, h = stated ? (Int(child.w[]), Int(child.h[])) : get_graphics_size(child)
    (Int(x isa Cell ? x[] : x) + x0, Int(y isa Cell ? y[] : y) + y0, w, h)
end

# Auto-extent reactive canvas (w = h = 0, sized by its children) with reactive
# membership — the container analogue of the 3-arg `_make_canvas(x, y, elems)`.
# `elems_fn()` returns the (positioned) child element vector, re-derived reactively.
# The canvas reports the bounds of what its children draw, so a layout can place it
# and a scroll pane knows whether it overflows. The text in a child has its own
# measure, so the bounds are the same for each caller.
#
# `cap` is an overlay's context: given one, the extent is capped by what the
# parent offered rather than allowed to run past it. `stretch` is a context whose
# minimum raises the extent, by the rule of every widget (`layout-rules.md` §1).
# `width` and `height` are cells that fix the extent on an axis where the widget
# has a slot.
function _reactive_canvas_auto(x::Int, y::Int, elems_fn; cap = nothing, stretch = nothing,
                               width = nothing, height = nothing)
    elems = CellVector(Computation(elems_fn))
    bounds = Cell(@computation begin
        w = 0; h = 0
        for e in elems
            ew, eh = get_graphics_size(e)
            w = max(w, ew); h = max(h, eh)
        end
        cap === nothing || return (_resolve_overlay(cap, :x, 0, w), _resolve_overlay(cap, :y, 0, h))
        stretch === nothing ? (w, h) : (_resolve_size(stretch, :x, 0, w), _resolve_size(stretch, :y, 0, h))
    end)
    GraphicsCanvas(Int32(x), Int32(y),
                   width === nothing ? Cell(@computation Int32(bounds[][1])) : Cell(@computation Int32(Int(width[]))),
                   height === nothing ? Cell(@computation Int32(bounds[][2])) : Cell(@computation Int32(Int(height[]))),
                   elems, layout_none, true, Cell(nothing))
end

_empty_canvas() = GraphicsCanvas(Int32(0), Int32(0), Int32(0), Int32(0),
                                 CellVector(), layout_none, true, Cell(nothing))

# ── Event routing helper ──────────────────────────────────────────────────

# The point `(x, y)` of a container's frame in the frame of the child of `entry`,
# an `(x, y, child_iomap)` triple whose offsets are numbers or cells, when the
# child drew an element there; `nothing` otherwise. It is the hit test of a
# pointer event and of the backward mapping of a point, so a point maps to the
# child that a click there reaches.
function _find_widget_child_point(entry, x::Int, y::Int)
    entry isa Tuple && length(entry) == 3 || return nothing
    (ox, oy, cim) = entry
    canvas = cim.output
    canvas isa GraphicsCanvas || return nothing
    lx = x - Int(ox isa Cell ? ox[] : ox) - Int(canvas.x)
    ly = y - Int(oy isa Cell ? oy[] : oy) - Int(canvas.y)
    hit_element_at(canvas, lx, ly) === nothing && return nothing
    (lx, ly)
end

# The part of a container at `point` of its canvas: the child that `entries` holds
# at the point, the topmost first (the one drawn last), and on into that child
# with the point in its frame. A child that maps nothing at its point is itself
# the part. The steps from `input` to the child are found by identity, as a route
# reaches a child (`read_routed_child`), so a child held through a node without
# an IoMap of its own is found too.
function _map_point_to_child(input, entries, point::PointReferenceStep)
    for entry in Iterators.reverse(entries)
        local_point = _find_widget_child_point(entry, point.x, point.y)
        local_point === nothing && continue
        child = last(entry)
        steps = _find_child_steps(input, get_iomap_input(child))
        steps === nothing && return nothing
        answer = map_reference_backward(get_iomap_projection(child), child,
                                        PointReferenceStep(local_point...))
        # A child that passes the point through, as a canvas does, answers the
        # point step itself: the point in the child.
        path = answer isa Reference ? answer :
               answer isa ReferenceStep ? ConcreteReference(answer, EmptyReference()) : EmptyReference()
        for step in Base.reverse(steps)
            path = ConcreteReference(step, path)
        end
        return annotate_reference_types(input, path)
    end
    nothing
end

# The steps from `input` to `child`, a document it holds within three steps.
function _find_child_steps(input, child)
    input === child && return ReferenceStep[]
    paths = search_references(input, value -> value === child; maxdepth = 3)
    isempty(paths) ? nothing : collect(get_reference_steps(strip_reference_types(first(paths))))
end

# A point of a container that keeps its children in a `WidgetChildrenIoMap` maps to
# the child drawn at it; any other reference maps to nothing.
function _map_child_point(iomap, reference)
    point = find_reference_point(reference)
    (point === nothing || !(iomap isa _ChildEntriesIoMap)) && return nothing
    _map_point_to_child(iomap.input, getfield(iomap, :child_iomaps)[]::Vector, point)
end

# ── The move of the pointer ────────────────────────────────────────────
#
# A container gives such a move first to the child that its own mouse target
# names, when the point is not on that child: for that child the move is the leave
# of the pointer. Then it gives the move to the child at the point, which is the
# part under the pointer unless it names a part inside itself (`read_child_move`).

# Whether the mouse target of `document` begins with its field `name`.
function _is_mouse_target_in_field(document, name::AbstractString)
    target = get_mouse_target(document)
    target isa ConcreteReference && target.head isa FieldReferenceStep && target.head.name == name
end

# What a reference walk gives for a place that it does not reach, apart from every
# value a node can hold.
struct _NotReached end
const _NOT_REACHED = _NotReached()

# The entry of `entries` whose child the path `target` reaches from `input` within
# three steps, and those steps; `nothing` when the path reaches no child.
function _find_target_entry(input, entries::Vector, target)
    steps = ReferenceStep[]
    value = input
    path = target
    while path isa ConcreteReference && length(steps) < 3
        step = get_reference_head(path)
        value = evaluate_reference_step(step, value, _NOT_REACHED)
        value === _NOT_REACHED && return nothing
        value = unwrap_cell(value)
        push!(steps, step)
        for entry in entries
            entry isa Tuple && get_iomap_input(last(entry)) === value && return (entry, steps)
        end
        path = get_reference_tail(path)
    end
    nothing
end

# A move of the pointer in a container with one child, in its field `field`,
# whose frame lies at `(dx, dy)` of the container's frame. A point on the child
# goes to the child. A point off it goes to the child only when the container's
# own mouse target is in the child. The answer is in the domain of the child.
function _read_single_child_move(input, field::AbstractString, child_iomap, evt::MouseMove,
                                 dx::Int, dy::Int, on_child::Bool)
    if on_child
        return shift_operation_position(read_child_move(child_iomap, shift_event_position(evt, -dx, -dy)), dx, dy)
    end
    _is_mouse_target_in_field(input, field) || return nothing
    read_child_leave(child_iomap, evt, dx, dy)
end

# ── Forward: a part of a container, as the node that draws it ─────────────
#
# The mirror of `_map_point_to_child`. The reference reaches a child, found by
# identity as the input of one of the container's child IoMaps; the child's own
# mapper answers the rest of the reference; and the steps from the container's
# canvas to the child's canvas are found by identity too (`find_node_reference`),
# because a container puts parts of its own before its children, such as the
# parts of its box, whose number varies. The search goes six nodes deep: the
# page of a tabbed pane in a window is there, under the canvas that sizes the
# pane, its own canvas, the canvas of the page, the viewport of the page and the
# canvas in it. The empty reference is the container's own canvas. A part of the
# container that is no child, and a child that the container does not show, have
# no image.
function _map_child_forward(iomap, reference)
    reference isa Reference || return nothing
    reference = strip_reference_types(reference)
    reference isa ConcreteReference || return _map_self_forward(reference)
    children = something(get_child_iomaps(iomap), Any[])
    isempty(children) && return nothing
    node = unwrap_cell(get_iomap_input(iomap))
    rest = reference
    while rest isa ConcreteReference
        node = evaluate_reference_step(get_reference_head(rest), node, _NOT_REACHED)
        node === _NOT_REACHED && return nothing
        node = unwrap_cell(node)
        rest = get_reference_tail(rest)
        for child in children
            child === nothing && continue
            unwrap_cell(get_iomap_input(child)) === node || continue
            # The child reads its part with the types of its own nodes, so the
            # rest is typed again against its input.
            inner = map_reference_forward(get_iomap_projection(child), child, annotate_reference_types(node, rest))
            inner === nothing && return nothing
            outer = find_node_reference(get_iomap_output(iomap), unwrap_cell(get_iomap_output(child));
                                        depth = 6)
            outer === nothing && return nothing
            return concat_references(outer, inner)
        end
    end
    nothing
end

# The image of a widget itself: its own canvas, the empty reference. A widget with
# no parts that a reference names maps nothing else.
_map_self_forward(reference) = reference isa EmptyReference ? EmptyReference() : nothing

# Translate a path-bearing op from `op`'s current domain (this projection's
# child's input domain — what the bubbled-up reader returned) into this
# projection's own input domain by running its reference through
# `map_reference_backward`. Identity-rooted / non-path-bearing ops (an
# identity-rooted `ReplaceReferencedValueOperation`, `CloseTabOperation`, …) pass through
# unchanged; `nothing` passes through.
# Returns `nothing` if the backward mapping rejects the reference.
function _retarget_op(p, iomap, op)
    op === nothing && return nothing
    if op isa ReplacePathOperation
        new_ref = map_reference_backward(p, iomap, get_operation_path(op))
        return new_ref === nothing ? nothing : make_path_operation(op, new_ref)
    elseif op isa ReplaceStringRangeOperation
        new_ref = map_reference_backward(p, iomap, op.reference)
        return new_ref === nothing ? nothing : ReplaceStringRangeOperation(new_ref, op.replacement)
    elseif op isa ReplaceNumberRangeOperation
        new_ref = map_reference_backward(p, iomap, op.reference)
        return new_ref === nothing ? nothing : ReplaceNumberRangeOperation(new_ref, op.replacement)
    elseif op isa ReplaceTextRangeOperation
        # A flat edit of the lines of a text: under a document it stays flat; in the
        # text of a plain value it is a range of that string (`retarget_operation`).
        new_ref = map_reference_backward(p, iomap, op.reference)
        return new_ref === nothing ? nothing : retarget_operation(op, new_ref)
    elseif op isa ReplaceReferencedValueOperation
        # `editor.document`-rooted (document === nothing) ⇒ reroot the reference;
        # a self-contained one (carried root) passes through unchanged.
        op.document === nothing || return op
        new_ref = map_reference_backward(p, iomap, op.reference)
        return new_ref === nothing ? nothing : ReplaceReferencedValueOperation(nothing, new_ref, op.value)
    elseif op isa CompoundOperation
        mapped = Any[_retarget_op(p, iomap, o) for o in op.operations]
        # A move answers every part that it reached: each goes back alone.
        has_mouse_target(op) && return join_move_answers(mapped...)
        return any(isnothing, mapped) ? nothing : CompoundOperation(mapped)
    elseif op isa WrappingOperation
        inner = _retarget_op(p, iomap, get_wrapped_operation(op))
        return inner === nothing ? nothing : rewrap_operation(op, inner)
    elseif op isa CollectedIntentsOperation
        # A collection maps like a compound: every carried operation into this
        # container's input domain. A container that holds its child under a
        # field — a shell holds one at `content` — must add that step here too,
        # or the palette runs a command whose path starts one level too deep.
        # Unlike a compound it never fails as a whole: a row that cannot be run
        # is still worth showing.
        return CollectedIntentsOperation([
            with_intent_operation(intent, intent.operation === nothing ? nothing :
                                              _retarget_op(p, iomap, intent.operation))
            for intent in op.intents])
    else
        # An operation that names a place through `operation_reference`, such as
        # the open of a page, maps that place as any path; any other goes as it is.
        reference = operation_reference(op)
        reference === nothing && return op
        new_ref = map_reference_backward(p, iomap, reference)
        return new_ref === nothing ? nothing : retarget_operation(op, new_ref)
    end
end

# Reference/operation re-rooting lives in `OperationModule`
# (`reroot_operation` / `reroot_reference`) — shared with the layout
# container readers so the prepend logic is defined once.

# ── WidgetLabel ─────────────────────────────────────────────────────────────

# The text style of a label: its own `text_style`, which can be a whole style, a
# bare colour or a bare font, over the label text of the theme and of its style.
function _get_label_style(p::WidgetLabelToGraphicsCanvas, w::WidgetLabel)
    label = _get_part_text(w, :label_text, p.label_text)
    w.text_style === nothing ? label :
    w.text_style isa StyleColor ? StyleText(label.font, w.text_style) :
    w.text_style isa StyleFont ? StyleText(w.text_style, label.color) :
    w.text_style
end

# The baseline of the first line of a label: the top of its content box and the
# baseline of the line box of its text. An image has none.
function find_first_baseline(p::WidgetLabelToGraphicsCanvas, iomap::WidgetBoxIoMap)
    w = iomap.input
    (w.visible == false || get_shown_picture(w.content) isa ImageDocument) && return nothing
    _, content_y = _get_content_offset(_get_box_geometry(iomap))
    font = _get_label_style(p, w).font
    spacing = w.line_spacing
    line = spacing === nothing ? compute_line_box(p.measure, string(w.content), font) :
                                 compute_line_box(p.measure, string(w.content), font; spacing)
    content_y + line.baseline
end

function print_document(p::WidgetLabelToGraphicsCanvas, recursion, w::WidgetLabel,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(Computation(() -> _build_label(p, w, geometry[], ctx)))
    WidgetBoxIoMap(p, w, _make_drawn_text_canvas(_origin(position)..., build, w, p.measure, p.selected_color),
                   geometry, Cell(@computation build[].drawn))
end

# The canvas of a widget that records the lines of its text, from `build`, a cell
# of `(; width, height, elements, drawn)`: its elements, with the caret that a
# plain click puts into the text and the band of a text selected as a whole, which
# an Alt+double click selects (`make_drawn_selection_elements`). The marks read the
# selection of `w` in a cell of their own, so a move of the selection builds no
# widget.
_make_drawn_text_canvas(x::Int, y::Int, build::Cell, w, measure, band_color) =
    GraphicsCanvas(Int32(x), Int32(y),
                   Cell(@computation Int32(build[].width)),
                   Cell(@computation Int32(build[].height)),
                   CellVector(@computation make_drawn_selection_elements(build[].elements, build[].drawn,
                                                                         w.selection, band_color)),
                   layout_none, true, Cell(nothing))

# The box, the text and the lines of a label: `(; width, height, elements, drawn)`.
# A label that draws its content as a text records each line that it draws, as the
# part `.content` from the character where the line starts.
function _build_label(p::WidgetLabelToGraphicsCanvas, w::WidgetLabel, box::BoxGeometry, ctx)
    drawn = DrawnTextLine[]
    content = get_shown_picture(w.content)
    part = _is_drawn_value(content) ? _make_content_part() : nothing
    # A label may carry its own font+color (e.g. a chat card's title) that
    # overrides the theme's default label style — or a bare COLOUR, which
    # takes the theme's font and only changes the ink, or a bare FONT, which
    # takes the theme's ink. The colour is what lets a severity, a diff or a
    # status be coloured without a caller naming a font and so dropping out
    # of the theme; the font is what lets a label write an icon of the icon
    # font in the color of the text beside it. `text_style` wins over the
    # `label_text_color` of a style.
    style = _get_label_style(p, w)
    colors = _get_box_colors(p, w)
    inset_width, inset_height = _get_inset_total(box)
    content_x, content_y = _get_content_offset(box)
    content_width, content_height = _content_size(p.measure, style.font, content)
    content isa ImageDocument &&
        ((content_width, content_height) = _fit_image_size(content_width, content_height, ctx,
                                                           inset_width, inset_height))
    elements = Any[]
    # Text breaks at the edge of the range the parent gave, exact or bounded,
    # less the box. A label in a column holds prose in that column, and a line
    # longer than the column would be drawn past it and lost. An image is not
    # broken; it fills its box.
    edge = ctx === nothing ? nothing : ctx.maximum_width
    bound = edge === nothing || content isa ImageDocument ? 0 : max(0, Int(edge[]) - inset_width)
    radius = w.corner_radius
    text = content isa ImageDocument ? "" : string(content)
    if !(content isa ImageDocument) && (bound > 0 && content_width > bound ||
                                         w.line_spacing !== nothing || occursin('\n', text))
        text_elements = Any[]
        text_width, text_height = _push_text_block!(text_elements, p.measure, style, text,
                                                    content_x, content_y, bound;
                                                    max_lines = w.max_lines, spacing = w.line_spacing,
                                                    part, drawn = part === nothing ? nothing : drawn)
        outer_width = _resolve_width(ctx, 0, text_width + inset_width)
        outer_height = _resolve_height(ctx, 0, text_height + inset_height)
        _push_box_parts!(elements, box, colors, outer_width - inset_width, outer_height - inset_height;
                         radius)
        first_content = length(elements) + 1
        append!(elements, text_elements)
        _cut_content_at_box!(elements, first_content, box, outer_width, outer_height, text_width, text_height)
        return (width = outer_width, height = outer_height, elements = elements, drawn = drawn)
    end
    # No size of its own, so the offer decides and the content is the floor.
    # An image label fills what it is given; text stays where it is drawn, and the
    # box cuts a text that is larger than the box.
    outer_width  = _resolve_width(ctx, 0, content_width + inset_width)
    outer_height = _resolve_height(ctx, 0, content_height + inset_height)
    reach_width, reach_height = content isa ImageDocument ? (0, 0) : (content_width, content_height)
    content_width, content_height = outer_width - inset_width, outer_height - inset_height
    _push_box_parts!(elements, box, colors, content_width, content_height; radius)
    first_content = length(elements) + 1
    _push_content!(elements, p.measure, style, content, content_x, content_y, content_width,
                   content_height; placeholder_color = p.placeholder_color)
    part === nothing || push!(drawn, DrawnTextLine(last(elements), part, 0))
    _cut_content_at_box!(elements, first_content, box, outer_width, outer_height, reach_width, reach_height)
    (width = outer_width, height = outer_height, elements = elements, drawn = drawn)
end

# The part `.content` of a widget that shows its content as a text.
_make_content_part() = ConcreteReference(FieldReferenceStep("content"), EmptyReference())

# Whether a widget draws `value` as a text that it records: a value that is no
# document and no picture, such as a `String` or a number, which the widget draws as
# its `string`. A caret in it is a place in the value, as in the text of a primitive.
_is_drawn_value(value) = !(value isa Document) && !(value isa ImageDocument)

# A widget that shows a text that it draws and records, such as the label, the badge
# and the avatar, maps and reads a click on the text by the three functions below.

# A caret or a range in the text is drawn on its line.
_map_drawn_text_forward(iomap, reference) =
    something(map_drawn_caret_forward(iomap.drawn, iomap.output, reference),
              Some(_map_child_forward(iomap, reference)))
map_reference_forward(::WidgetLabelToGraphicsCanvas, iomap, reference) = _map_drawn_text_forward(iomap, reference)

# A place of characters of the text, and a point on it, is the caret or the range in
# the content; any other place names nothing.
map_reference_backward(p::WidgetLabelToGraphicsCanvas, iomap, reference) =
    _map_drawn_text_backward(p, iomap, reference)
function _map_drawn_text_backward(p, iomap, reference)
    reference === nothing && return nothing
    place = map_drawn_place_backward(iomap.drawn, iomap.output, reference)
    place === nothing || return place
    point = find_reference_point(reference)
    (point === nothing || _is_bound_control(iomap.input)) && return nothing
    find_drawn_caret(iomap.drawn, iomap.output, point.x, point.y)
end

# Whether `w` acts on a press by bindings of its own, as a chip that selects the
# item it names does: such a widget is a control, so a plain click and a move give
# its text no caret, and the move names the widget as a whole; an Alt+click still
# puts the caret there.
_is_bound_control(w) = !isempty(get_instance_gesture_bindings(w))


# ── Every widget checks its own bounds ────────────────────────────────────────
#
# A container is expected to clip a position to a child's frame before handing
# the event down, and every container here does. That is not enough to rely on:
# a widget can be put into anything — a container written elsewhere, a
# projection composed by hand, or nothing at all when it is the root — and a
# contract nothing enforces is not one to build on. A 100x30 button with no
# container above it would answer a press 800 pixels to its right.
#
# So each widget asks whether the position is inside what it drew. A widget
# reads a position in the frame of its own canvas, as its container, or the
# window at the root, took the place of the canvas off; so the canvas spans 0 to
# its width and 0 to its height, one comparison per event with nothing new
# stored.
#
# Only POSITIONED events are judged: a click, a button down and up, a move, a turn
# of the wheel, a dwell, which goes to the part at its point as a click does, and
# the move and the release of a drag that carries a thing (`DragOver`, `DragDrop`).
# A move that the pointer makes off a widget reaches it at a point outside, such as
# `(-1, -1)`. A key carries no position and is routed by selection, and so is the
# leave of a drag, `DragOver` at `(-1, -1)`, so it reaches the part that showed
# where the thing would land.
_positioned_event(evt) = evt isa MouseClick || evt isa MouseDown || evt isa MouseUp ||
                         evt isa MouseMove || evt isa MouseScroll || evt isa MouseDwell ||
                         (evt isa DragOver && !is_drag_leave(evt)) || evt isa DragDrop

function _outside_widget(iomap, evt)
    _positioned_event(evt) || return false
    _is_outside_widget_at(iomap, Int(evt.x), Int(evt.y))
end

# Whether the point `(x, y)` lies off the canvas of the widget of `iomap`.
function _is_outside_widget_at(iomap, x::Int, y::Int)
    canvas = iomap.output
    canvas isa GraphicsCanvas || return false      # nothing drawn: nothing to bound
    canvas.w <= 0 && return false                  # unsized: the container decides
    canvas.h <= 0 && return false
    !(0 <= x < canvas.w && 0 <= y < canvas.h)
end

# The children of a widget container that draws them at places of its own, the
# entries of its IoMap, as the one reader of a container reads them
# (`read_placed_children`): a pointer gesture goes to the topmost child that drew at
# its point, and a point off the container reaches no child. `get_steps(slot)` leads
# to the child at `slot`, and `find_slot(path, n)` gives the slot that a path names,
# or `nothing`.
function _get_widget_children(iomap, get_steps, find_slot)
    entries = getfield(iomap, :child_iomaps)[]::Vector
    n = length(entries)
    PlacedChildren(; find_at = (x, y) -> _is_outside_widget_at(iomap, x, y) ? nothing :
                                         find_topmost_child_at(entries, x, y),
                   find_entry = slot -> 1 <= slot <= n ? entries[slot] : nothing,
                   get_steps,
                   find_slot = path -> find_slot(path, n),
                   get_slots = () -> 1:n)
end

# The slot of the entry of `entries` whose child a path in `input` goes into, found by
# the values that the path reaches (`_find_target_entry`), or `nothing`.
function _find_entry_slot(input, entries::Vector, path)
    found = _find_target_entry(input, entries, path)
    found === nothing && return nothing
    findfirst(entry -> entry === first(found), entries)
end

# The children of a widget container whose path names a child by the value that it
# reaches, with `get_steps(slot)` to the child at `slot`.
_get_entry_children(iomap, get_steps) =
    _get_widget_children(iomap, get_steps,
                         (path, n) -> _find_entry_slot(iomap.input, getfield(iomap, :child_iomaps)[]::Vector, path))

# Whether `gesture` is Tab or Shift+Tab, which a container that walks its children
# reads by `read_placed_tab`.
_is_tab_press(gesture) = gesture isa KeyPress && gesture.char == '\t'

# A key pressed with no modifier. A control takes Return, Space and the arrows
# only bare, so an Alt+arrow still walks the selection and a chord still reaches a
# shortcut.
_is_plain_key(evt, keys::Symbol...) =
    evt isa KeyDown && evt.key in keys && evt.modifiers == ModifierKeys()

# A character typed with no modifier: Return is `'\n'` and Space is `' '`. A key
# that types a character gives its meaning by its `KeyPress`.
_is_plain_typed(evt, chars::Char...) =
    evt isa KeyPress && evt.char in chars && evt.modifiers == ModifierKeys()

# The row that holds `y`, from `(top, bottom)` bounds in the frame of the widget,
# or `nothing` between and past the rows.
function _find_row_index(bounds, y::Real)
    for (index, (top, bottom)) in enumerate(bounds)
        top <= y < bottom && return index
    end
    nothing
end

# A label or a badge takes the gestures that it is given, such as a press on a
# chip, which then acts on a plain click and gives no caret to it. Else a plain
# single click on its text puts the caret at the character under the pointer, and
# a move names that caret as the part under the pointer. An Alt+click puts the
# caret there whatever the widget does, also on a chip, and an Alt+double click
# answers it too, which the container makes the text as a whole
# (`convert_to_whole_selection`). A plain double click is left to the widget around
# it, such as the row that it opens. A key that no binding takes moves the caret or
# the range in the text, read-only, by the key table of the text domain
# (`read_drawn_text_key`), also on a chip that an Alt+click gave the caret. A left
# press puts the caret and starts a drag that selects a range, and with Shift a press
# or a click moves the moving end of the selection to the point
# (`read_drawn_text_pointer`); on a chip only a press with Alt does.
read_gesture(p::WidgetLabelToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) =
    answer === nothing ? (_read_drawn_text(p, iomap, evt)) : nothing
# `iomap` is the IO map of a widget that holds the lines of its text in `drawn`, a
# `WidgetBoxIoMap` or the IO map of a widget with parts, such as an accordion.
function _read_drawn_text(p, iomap, evt)
    w = iomap.input
    # The moves and the end of a drag that a press on the text started reach the
    # widget also off its text.
    evt isa Union{DragMove, DragEnd} && return read_drawn_text_pointer(iomap.drawn, iomap.output, w, evt)
    _outside_widget(iomap, evt) && return nothing
    w.visible == false && return nothing
    # A press that selects never acts, so it reads no binding, and nor does a press
    # with Alt.
    selecting = is_selection_press(evt) || evt isa MouseDown && evt.modifiers.alt
    if !selecting
        bound = read_bound_gesture(w, evt)
        bound === nothing || return bound
        key = read_drawn_text_key(iomap.drawn, w, evt)
        key === nothing || return key
    end
    evt isa MouseDown && return read_drawn_text_pointer(iomap.drawn, iomap.output, w, evt;
                                                        control = _is_bound_control(w))
    !selecting && _is_bound_control(w) && return nothing
    shift = evt isa MouseClick && evt.modifiers == ModifierKeys(shift = true)
    press = selecting ||
            evt isa MouseClick && evt.button === :left && evt.count == 1 && (evt.modifiers == ModifierKeys() || shift)
    (press || evt isa MouseMove) || return nothing
    if press
        path = find_drawn_click_selection(iomap.drawn, iomap.output, w, evt)
        return path === nothing ? nothing : ReplaceSelectionOperation(path)
    end
    caret = find_drawn_caret(iomap.drawn, iomap.output, evt.x, evt.y)
    caret === nothing ? nothing : ReplaceMouseTargetOperation(annotate_reference_types(w, caret))
end

# ── WidgetInsertion ──────────────────────────────────────────────────────────

# Renders the type-replace placeholder ("insert here") as a muted text canvas at
# the origin. WidgetInsertion carries no `position`/`content` value of its own,
# so there is nothing to map; like the sibling JsonInsertion handler it is a
# projection-introduced placeholder and its reference maps are no-ops.
@projection UntrackedCell struct WidgetInsertionToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText
end

WidgetInsertionToGraphicsCanvas(theme; measure,
                                margin = inset_default, border = inset_default, padding = inset_default,
                                margin_color = color_transparent, border_color = color_transparent,
                                padding_color = color_transparent, content_color = color_transparent,
                                label_text = _themed(StyleText, theme, _get_body_text)) =
    WidgetInsertionToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                    padding_color, content_color, label_text)

function print_document(p::WidgetInsertionToGraphicsCanvas, recursion, w::WidgetInsertion,
                        ctx::PrinterContext)
    content = "insert here"
    label = _get_part_text(w, :label_text, p.label_text)
    content_width, content_height = _text_size(p.measure, label.font, content)
    box = _compute_box_geometry(p, w, _get_given_space(ctx))
    inset_width, inset_height = _get_inset_total(box)
    content_x, content_y = _get_content_offset(box)
    elements = Any[]
    _push_box_parts!(elements, box, _get_box_colors(p, w), content_width, content_height)
    _push_text!(elements, p.measure, label.font, content, content_x, content_y, label.color)
    WidgetBoxIoMap(p, w, _make_canvas(0, 0, content_width + inset_width, content_height + inset_height, elements),
                   box)
end

map_reference_forward(::WidgetInsertionToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetInsertionToGraphicsCanvas, iomap, reference) = nothing
read_gesture(::WidgetInsertionToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetInsertionToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# ── WidgetText ──────────────────────────────────────────────────────────────

# IoMap for a WidgetText. The text domain draws the content and makes every caret
# move and every edit, and the widget re-roots what it answers under `content`
# (see `map_reference_backward`). A Document content, typically a `TextBlock`, is
# recursed through the chain. A plain value is drawn through a text view of its
# string, which `_make_plain_text_view` makes. A document whose child gives a value
# and not graphics, such as an `ObjectField` under a nesting of
# `make_object_field_widget_dispatch`, is drawn through a text view of that value:
# `value_iomap` is that child, and an edit asks it to store the new string.
# @iomap so the reader reads content_iomap/input transparently; the content is
# reconciled so a field grows reactively as text is typed
# (PAR-STABLE-IOMAP-IDENTITY).
@iomap struct WidgetTextToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    content_iomap::Any
    value_iomap::Any   # the child of a document in `content` that gives a value, or nothing
    box::Any
    scroll::Any        # the scroll of a text that the box cuts: `(offset, room, view)`, each `(x, y)`
end

# ── A plain value as a text ─────────────────────────────────────────────────
#
# A `WidgetText` or a `WidgetTextarea` whose `content` is a plain value, such as
# a `String`, is edited as a text too. The printer makes one `TextBlock` whose
# text is the string of the value and whose caret is the range of `content` that
# the widget holds, and prints it through the recursion, as it prints a document
# in `content`: each table of rules that draws such a widget holds one rule for a
# `TextBlock`, which draws the text of its documents and the text of its widgets.
# The block is the lines of the string;
# in a field of code, each line holds a run for each piece that `compute_code_pieces`
# gives, in its color. The reader maps what the text domain answers back to a range
# of the `content` field. So a string edit writes the field itself, and the caret after
# the edit is again a range of the field.

# The lines of a field of code: a line for each line of its text, which holds a
# run for each piece of that line, in the color of the piece, or of the field. A
# piece that holds a break ends one line and starts the next. An empty line holds
# one empty run in the style of the field. `appearance` gives the colors of the
# language.
function _make_code_lines(w, style::StyleText, appearance; text = string(w.content))
    lines = TextDocument[]
    runs = TextDocument[]
    start = 1
    for (count, color) in _get_plain_text_pieces(w, text, appearance)
        stop = count == 0 ? start - 1 : nextind(text, start, count) - 1
        piece_style = color === nothing ? style : StyleText(style.font, color)
        parts = split(text[start:min(stop, lastindex(text))], '\n')
        for (k, part) in enumerate(parts)
            if k > 1
                push!(lines, TextLine(isempty(runs) ? TextDocument[TextString("", style)] : runs))
                runs = TextDocument[]
            end
            isempty(part) || push!(runs, TextString(String(part), piece_style))
        end
        start = stop + 1
    end
    push!(lines, TextLine(isempty(runs) ? TextDocument[TextString("", style)] : runs))
    lines
end

# The pieces of the text of `w`: one, or the pieces of the code of its language.
function _get_plain_text_pieces(w, text::AbstractString, appearance)
    language = hasfield(typeof(w), :language) ? w.language : nothing
    language === nothing && return Tuple{Int,Any}[(length(text), nothing)]
    Base.invokelatest(compute_code_pieces, Val(language), text, appearance)
end

# `value_slot` is the cell of the child of a document in `content` that gives the
# value to show, or `nothing` for a plain `content`.
function _make_plain_text_view(w, style::StyleText, appearance; value_slot = nothing)
    text = value_slot === nothing ? () -> string(w.content) : () -> string(value_slot[].output)
    language = hasfield(typeof(w), :language) ? w.language : nothing
    language === nothing ? make_text_block(text, style) :
                           TextBlock(() -> _make_code_lines(w, style, appearance; text = text()))
end

_get_text_view_caret(selection, value_slot::Nothing) = _get_plain_text_caret(selection)
_get_text_view_caret(selection, value_slot) = _get_value_text_caret(selection, value_slot[])

# The caret of the view of the value that the child of a document in `content`
# gives: the path under `content`, mapped forward through the child, which keeps
# it as a path that it introduces (the defaults of `Projection`). A flat range of
# the one span.
function _get_value_text_caret(selection, child)
    selection isa ConcreteReference || return nothing
    stripped = strip_reference_types(selection)
    head = get_reference_head(stripped)
    (head isa FieldReferenceStep && head.name == "content") || return nothing
    inner = map_reference_forward(child.projection, child, get_reference_tail(stripped))
    inner isa ConcreteReference ? inner : nothing
end

# `appearance` is the appearance of a field of code, whose theme of its language
# gives the colors, or `nothing`. The widget gives its text all of its own look: the
# spans carry the font and the color, and the `TextView` that holds the block carries
# the wrap (`wrap` of the widget, else no wrap) and the line spacing (`line_spacing`
# of the widget, else single spacing). The view prints through `recursion`, as the
# document of a `content` does, and the dispatch that composes the widget holds the
# text printer.
function _print_plain_text_view(p, recursion, w, style::StyleText, ctx; appearance = nothing,
                                value_slot = nothing)
    block = _make_plain_text_view(w, style, appearance; value_slot)
    view = _make_widget_text_view(w, block; value_slot)
    make_reconciled_child_iomap_cell(() -> view, v -> print_child(recursion, v, ctx))
end

# The view of the block of a widget: it follows `wrap` and `line_spacing` of the
# widget where it has them, and its caret and its part under the pointer follow
# those of the widget (`_get_text_view_caret`). The block holds no caret.
function _make_widget_text_view(w, block::TextBlock; value_slot = nothing)
    wrap = hasfield(typeof(w), :wrap) ? Cell(@computation w.wrap === true) : false
    line_spacing = hasfield(typeof(w), :line_spacing) ?
        Cell(@computation w.line_spacing === nothing ? SingleSpacing() : w.line_spacing) : SingleSpacing()
    view = TextView(block, wrap, line_spacing)
    set_cell_computation!(getfield(view, :selection),
                          () -> _get_text_view_caret(w.selection, value_slot))
    set_cell_computation!(getfield(view, :mouse_target),
                          () -> _get_text_view_caret(w.mouse_target, value_slot))
    view
end

# The caret of the view: the range of `content` that the widget holds, as a flat
# range of the one span. A widget that holds no such range shows no caret.
function _get_plain_text_caret(selection)
    selection isa Reference || return nothing
    steps = get_reference_steps(strip_reference_types(selection))
    length(steps) == 2 || return nothing
    (steps[1] isa FieldReferenceStep && steps[1].name == "content") || return nothing
    range = steps[2]
    (range isa RangeReferenceStep || range isa TextRangeReferenceStep) || return nothing
    make_flat_range_reference(range.start, range.stop; direction = range.direction)
end

_make_content_range_reference(start::Int, stop::Int, direction::Symbol = :forward) =
    ConcreteReference(FieldReferenceStep("content"),
                      ConcreteReference(RangeReferenceStep(start, stop, start == stop ? :forward : direction),
                                        EmptyReference()))

# A reference of the text view of a block, a place of its lines, mapped to a range
# of the `content` field. The text domain answers a place in either form that a
# text takes, and `get_flat_range` reads both. A flat offset of the view is an
# offset of the string, because the lines of the view are the lines of the string,
# with one break between two and no indentation. The whole view, which a press on
# an empty string answers, is the caret at the end of the string.
function _map_plain_text_reference(view::TextBlock, reference)
    reference === nothing && return nothing
    if isempty(get_reference_steps(strip_reference_types(reference)))
        n = get_flat_length(view)
        return _make_content_range_reference(n, n)
    end
    range = get_flat_range(view, reference)
    range === nothing ? nothing : _make_content_range_reference(range..., get_range_direction(reference))
end

# The view of a plain value, which the text domain prints: the input of the IO map
# of the content of a text widget.
_get_plain_text_view(iomap) = iomap.content_iomap.input.viewed

# The range of the content of a widget that draws its box around it: the range of
# the widget less the insets of its shape `geometry`, a cell, in the same state, so
# a slot stays a slot and an edge stays an edge (§3 of layout-rules.md).
function _get_inner_content_context(geometry::Cell, ctx)
    ctx === nothing && return nothing
    with_inner_size(ctx; width = Cell(@computation _get_inset_total(geometry[])[1]),
                    height = Cell(@computation _get_inset_total(geometry[])[2]))
end

function print_document(p::WidgetTextToGraphicsCanvas, recursion, w::WidgetText,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    pos = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))

    state = w.enabled === false ? :disabled : nothing

    # The content is drawn by the text domain, and the box grows with the text.
    # A Document content (e.g. a TextBlock) is recursed through the outer
    # projection chain (which routes it to TextToGraphics); a plain value is
    # drawn through a text view of its string. Mirrors WidgetScrollPane's
    # content recursion. A document whose child gives a value and not graphics,
    # as an `ObjectField` does under the nesting of a value widget, is drawn
    # through a text view of that value. Which of the two a document is, is read
    # once, here, and with no reader, so the print does not follow the value.
    content_ctx = _get_inner_content_context(geometry, ctx)
    document_iomap = w.content isa Document ?
        make_reconciled_child_iomap_cell(() -> w.content, c -> print_child(recursion, c, content_ctx)) :
        nothing
    value_slot = _is_value_child(document_iomap) ? document_iomap : nothing
    text_style = _get_text_field_style(p, w, state)
    content_iomap = document_iomap !== nothing && value_slot === nothing ? document_iomap :
        _print_plain_text_view(p, recursion, w, text_style, content_ctx;
                               appearance = p.appearance, value_slot)
    build = Cell(@computation begin
        radius = p.corner_radius
        inner = content_iomap[].output::GraphicsCanvas
        # The box is at least as wide as the widget asks for, and always at
        # least one line tall. An empty document measures nothing in both
        # directions, and a form field of nothing cannot be clicked.
        box = geometry[]
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        # An empty field of plain text shows its placeholder, an example of what
        # it takes, where its text begins, and is as wide as the example.
        placeholder = w.placeholder
        # The flag is a `Bool` for inference, so a package that adds `|` for its
        # own type does not make this code invalid.
        shows_placeholder = placeholder !== nothing && !(w.content isa Document) &&
                            isempty(string(w.content)::String)
        shows_placeholder |= placeholder !== nothing && value_slot !== nothing &&
                             isempty(string(value_slot[].output)::String)
        inner_w = Int(inner.w[])
        placeholder_style = StyleText(text_style.font, p.placeholder_text.color)
        shows_placeholder && (inner_w = max(inner_w, _text_size(p.measure, placeholder_style.font,
                                                                String(placeholder))[1]))
        # `w.width` is an authored inner width, so it and the offer are both
        # outer measures here: resolve the outer extent by the one rule, then
        # take the inner box back out of it. The authored extent of the box does
        # not hold the space around it, which `_resolve_width` adds.
        outer_w = _resolve_width(ctx, w.width > 0 ? w.width + inset_width - _get_space_total(box)[1] : 0,
                                 inner_w + inset_width)
        outer_h = _resolve_height(ctx, 0,
                                  max(Int(inner.h[]),
                                      _text_size(p.measure, text_style.font, "X")[2]) + inset_height)
        elems = Any[]
        _push_box_parts!(elems, box, _get_box_colors(p, w; state),
                         outer_w - inset_width, outer_h - inset_height; radius)
        w.quiet && _make_box_quiet!(elems, w)
        # A press anywhere in the box of a field that takes edits puts the caret,
        # and a press on a disabled field does nothing, also over its text.
        margin_rect = _get_part_rect(box, :margin, outer_w, outer_h)
        state === :disabled || push!(elems, GraphicsPointerShape(margin_rect..., :ibeam))
        # The placeholder and the text are the content, which the box cuts.
        first_content = length(elems) + 1
        if shows_placeholder
            style = placeholder_style
            push!(elems, GraphicsText(String(placeholder), content_x, content_y; font = style.font,
                                      measure = p.measure, color = style.color))
        end
        push!(elems, _make_canvas(content_x, content_y, Any[inner]))
        # A text larger than the box scrolls in it, so the caret stays in view. A
        # text that fits reads no selection, so a caret move builds no field.
        view_w, view_h = outer_w - inset_width, outer_h - inset_height
        scroll = inner_w <= view_w && Int(inner.h[]) <= view_h ? _make_fitting_text_scroll(view_w, view_h) :
            _compute_text_scroll(w, () -> _find_content_selection_box(w, value_slot === nothing ? nothing : value_slot[],
                                                                      content_iomap[], inner),
                                 inner_w, Int(inner.h[]), view_w, view_h)
        _cut_content_at_box!(elems, first_content, box, outer_w, outer_h, inner_w, Int(inner.h[]);
                             scroll = scroll.offset)
        state === :disabled && push!(elems, GraphicsPointerShape(margin_rect..., :arrow))
        _push_focus_ring!(elems, w, box, outer_w, outer_h, p.focus_ring_stroke, radius;
                          whole = p.graphics_style)
        (width=outer_w, height=outer_h, elements=elems, scroll=scroll)
    end)
    WidgetTextToGraphicsCanvasIoMap(p, w, _reactive_canvas_cell(_origin(pos)..., build), content_iomap,
                                    value_slot, geometry, Cell(@computation build[].scroll))
end

# The parts of the box of a quiet field take no colour while the field holds no
# caret. The colours follow the selection of the field, so a caret that comes or
# goes draws the box again and prints nothing.
function _make_box_quiet!(elements::Vector, w::WidgetDocument)
    for element in elements
        element isa GraphicsRect || continue
        for name in (:color, :border_color)
            shown = getfield(element, name)[]
            set_cell_computation!(getfield(element, name),
                                  () -> getfield(w, :selection)[] === nothing ? color_transparent : shown)
        end
    end
    elements
end

# The text of a field in `state`: the text of the theme, under the `text_style` of
# the field when it gives one, as for a label.
function _get_text_field_style(p, w, state)
    base = _get_state_text(p, w, :label; state)
    own = hasfield(typeof(w), :text_style) ? w.text_style : nothing
    own === nothing ? base :
    own isa StyleColor ? StyleText(base.font, own) :
    own isa StyleFont ? StyleText(own, base.color) :
    own
end

# Whether the child of a document in `content` gives a value and not graphics.
_is_value_child(document_iomap::Nothing) = false
_is_value_child(document_iomap) =
    !(run_without_cell_tracking(() -> document_iomap[].output) isa GraphicsCanvas)

map_reference_forward(::WidgetTextToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

# A caret or a range in the value that a text widget shows, a plain value or the
# value that the child of a document in `content` gives, is a range of the text of
# its view, and the value as a whole is that text as a whole; both map through the
# IO map of the view to their place in its output. Any other document in `content`
# maps through its child.
map_reference_forward(::WidgetTextToGraphicsCanvas, iomap::WidgetTextToGraphicsCanvasIoMap, reference) =
    something(_map_shown_text_forward(iomap, reference), Some(_map_child_forward(iomap, reference)))

# The place in the output of `reference`, a path under `.content` of a text widget
# that shows a value as a text, or `nothing` for any other reference: `.content`
# and `.content{s:e}` of a plain value, and a path that the child of the document
# in `content` maps to a range of the string of its value.
function _map_shown_text_forward(iomap::WidgetTextToGraphicsCanvasIoMap, reference)
    child = iomap.value_iomap
    (child !== nothing || !(iomap.input.content isa Document)) || return nothing
    view = iomap.content_iomap
    image = _map_content_into_view(iomap.input, child, view, reference)
    image === nothing && return nothing
    outer = find_node_reference(get_iomap_output(iomap), unwrap_cell(get_iomap_output(view)); depth = 6)
    outer === nothing ? nothing : concat_references(outer, image)
end

# The place of `reference`, a path under `.content` of the text widget `w`, in the
# output of `view`, the IO map of its content, or `nothing`. A widget that shows a
# value as a text, a plain value or the value of `value_iomap`, the child of a
# document in `content`, maps `.content` and a range of the value to the text of
# the view. A document in `content` maps the rest of the path itself.
function _map_content_into_view(w, value_iomap, view, reference)
    (view === nothing || !(reference isa Reference)) && return nothing
    steps = collect(get_reference_steps(strip_reference_types(reference)))
    (!isempty(steps) && steps[1] isa FieldReferenceStep && steps[1].name == "content") || return nothing
    if value_iomap === nothing && w.content isa Document
        rest = extend_reference(EmptyReference(), steps[2:end]...)
        return map_reference_forward(get_iomap_projection(view), view,
                                     annotate_reference_types(get_iomap_input(view), rest))
    end
    text = if length(steps) == 1
        EmptyReference()
    elseif value_iomap !== nothing
        rest = extend_reference(EmptyReference(), steps[2:end]...)
        range = map_reference_forward(value_iomap.projection, value_iomap,
                                      annotate_reference_types(value_iomap.input, rest))
        flat = range isa Reference ? strip_reference_types(range) : nothing
        flat isa ConcreteReference && flat.head isa TextRangeReferenceStep ? flat : nothing
    elseif length(steps) == 2 && steps[2] isa RangeReferenceStep
        make_flat_range_reference(steps[2].start, steps[2].stop)
    end
    text === nothing && return nothing
    map_reference_forward(get_iomap_projection(view), view, text)
end

# The box `(x, y, width, height)` of the selection of the text widget `w` in
# `canvas`, the output of `view`, in the frame of that canvas, or `nothing` when
# the selection is not in the content.
function _find_content_selection_box(w, value_iomap, view, canvas)
    selection = get_selection(w)
    selection === nothing && return nothing
    image = _map_content_into_view(w, value_iomap, view, selection)
    image === nothing && return nothing
    box = find_reference_box(canvas, image)
    box === nothing && return nothing
    (box.x - Int(canvas.x), box.y - Int(canvas.y), box.width, box.height)
end

# The scroll of a text widget that draws a text of `text_width` by `text_height` in
# a view of `view_width` by `view_height`: the offset that it draws the text at, the
# largest offset, and the view, each `(x, y)`. The offset is the one that the widget
# stores, moved by the least amount that shows its selection, whose box `find_box()`
# gives. While the widget holds the selection of the last turn of the wheel, it does
# not move the text to show the selection, so the text stays where the wheel put it.
# A caret is as wide as the caret of the theme, so a caret at the end of the text
# shows inside the view.
function _compute_text_scroll(w, find_box, text_width::Int, text_height::Int,
                              view_width::Int, view_height::Int)
    stored = w.scroll_position::Point2D
    x, y = Int(stored.x[]), Int(stored.y[])
    caret = Int(unwrap_cell(get_text_style(nothing, :caret_width)))
    selection_box = _is_following_selection(w) ? find_box() : nothing
    if selection_box !== nothing
        box_x, box_y, box_width, box_height = selection_box
        x = _compute_shown_offset(x, view_width, box_x, max(box_width, caret))
        y = _compute_shown_offset(y, view_height, box_y, box_height)
        text_height = max(text_height, box_y + box_height)
    end
    # The text scrolls past its end by the width of a caret, so a caret at its end
    # shows, and the text stays while that caret moves back.
    room = (max(0, text_width + caret - view_width), max(0, text_height - view_height))
    (offset = (clamp(x, 0, room[1]), clamp(y, 0, room[2])), room = room, view = (view_width, view_height))
end

# The scroll of a text widget whose text fits its view of `view_width` by
# `view_height`: the text does not move.
_make_fitting_text_scroll(view_width::Int, view_height::Int) =
    (offset = (0, 0), room = (0, 0), view = (view_width, view_height))

# Whether the text widget `w` moves its text to show its selection: always, except
# while it holds the selection that it held at the last turn of the wheel. The
# editor changes a stored path in place, so the turn keeps a copy of it, and the
# test compares the path with that copy.
function _is_following_selection(w)
    scrolled = w.scrolled_selection
    scrolled === nothing && return true
    selection = get_selection(w)
    !(selection isa Reference && is_reference_equal(strip_reference_types(selection), scrolled))
end

# The answer of a text widget to `evt`, with the write of the offset that `scroll`
# draws its text at when the widget stores another offset: the next print moves the
# text from where it is, so the text stays while the caret moves inside the view.
# The widget forgets the selection of the last turn of the wheel once it shows its
# selection again, and at the answer to a key or a press, which can edit the text
# at a caret that stays where it is. No answer writes nothing.
function _keep_text_scroll(w, scroll, answer, evt)
    answer === nothing && return nothing
    writes = Any[]
    stored = w.scroll_position::Point2D
    (Int(stored.x[]), Int(stored.y[])) == scroll.offset ||
        push!(writes, _write_view_state(w, "scroll_position", Point2D(scroll.offset...)))
    w.scrolled_selection === nothing ||
        !(evt isa Union{KeyDown, KeyPress, MouseDown, MouseClick} || _is_following_selection(w)) ||
        push!(writes, _write_view_state(w, "scrolled_selection", nothing))
    isempty(writes) ? answer : CompoundOperation(Any[answer, writes...])
end

# A turn of the wheel over a text widget, whose text is in `font`: the write of the
# offset that moves the text by the turn on the axis of the turn, as a turn moves the
# content of a pane. The caret stays where it is: the selection of the widget is
# kept as the selection of the turn, so the next print does not move the text back to
# it. `nothing` when the text can not move that way, so the turn goes on to the pane
# around the widget. Ctrl and the wheel zoom and never scroll.
function _read_text_wheel(p, iomap, evt::MouseScroll, font)
    evt.modifiers.ctrl && return nothing
    w = iomap.input
    scroll = iomap.scroll
    turn_x, turn_y = evt.precise_dx, evt.precise_dy
    horizontal = turn_x != 0 && turn_y == 0
    axis = horizontal ? 1 : 2
    scroll.room[axis] > 0 || return nothing
    _, line = _text_size(p.measure, font, "M")
    largest = max(line, scroll.view[axis] - line)
    step = min(p.lines_per_notch * line, largest)
    distance, run = _compute_wheel_turn(w.wheel_run, horizontal ? turn_x : turn_y, evt.time,
                                        step, largest, p.wheel_growth)
    x, y = scroll.offset
    moved = horizontal ? (clamp(x - distance, 0, scroll.room[1]), y) :
                         (x, clamp(y - distance, 0, scroll.room[2]))
    moved == (x, y) && return nothing
    _add_wheel_run(CompoundOperation(Any[_write_view_state(w, "scroll_position", Point2D(moved...)),
                                         _write_view_state(w, "scrolled_selection",
                                                           copy_reference(strip_reference_types(get_selection(w))))]),
                   w, run)
end

function map_reference_backward(::WidgetTextToGraphicsCanvas, iomap, reference)
    return nothing
end

# Re-root a content-domain reference (already translated by the inner Text-domain
# reader) into this widget's domain by prepending `.content`. Same contribution
# WidgetScrollPane makes for its wrapped document. A reference of the text view
# of a plain value is a range of `content` itself. A point, which a container
# can pass as a bare step, is on the content (`_map_text_point`).
function map_reference_backward(::WidgetTextToGraphicsCanvas, iomap::WidgetTextToGraphicsCanvasIoMap, reference)
    reference === nothing && return nothing
    point = find_reference_point(reference)
    point === nothing || return _map_text_point(point)
    w = iomap.input
    child = iomap.value_iomap
    child === nothing || return _map_value_text_reference(_get_plain_text_view(iomap), child, reference)
    w.content isa Document || return _map_plain_text_reference(_get_plain_text_view(iomap), reference)
    ConcreteReference(FieldReferenceStep("content"), reference)
end

# A reference of the text view of the value that the child of `content` gives,
# mapped back through the child: the range of the view, as a flat range, is a path
# that the child introduces, under `content`.
function _map_value_text_reference(view::TextBlock, child, reference)
    range = _map_plain_text_reference(view, reference)
    range === nothing && return nothing
    step = get_reference_steps(range)[end]
    inner = map_reference_backward(child.projection, child,
                                   make_flat_range_reference(step.start, step.stop; direction = step.direction))
    inner === nothing ? nothing : ConcreteReference(FieldReferenceStep("content"), inner)
end

# A point of a text widget: its content is the part there, at that point. The
# point ends the path, so the content is the same part at every point of it.
_map_text_point(point::PointReferenceStep) =
    ConcreteReference(FieldReferenceStep("content"), ConcreteReference(point, EmptyReference()))

# Invisible text (the printer returned a bare empty canvas): inert.
read_gesture(::WidgetTextToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetTextToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# A text widget gives a change to its content, a text that the Text domain edits,
# and the answer comes back by the backward map of the widget
# (`_read_text_content_change`). A field is one line: Return breaks no line in it,
# and Tab and Shift+Tab indent no line in it, so these keys go on to the bindings
# around the field, such as the find of a bar and the indent of the node of an
# outline. A disabled field takes no edit, but it scrolls.
function read_intent(p::WidgetTextToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetTextToGraphicsCanvasIoMap)
    original = change
    change = _drop_text_widget_route(change)
    change === nothing && return Intent(original.gesture, nothing)
    gesture = change.gesture
    evt = change.operation === nothing ? gesture : change.operation
    w = iomap.input
    _outside_widget(iomap, evt) && return Intent(gesture, nothing)
    # A turn of the wheel is no edit, so a disabled field scrolls too.
    evt isa MouseScroll &&
        return Intent(gesture, _read_text_wheel(p, iomap, evt, _get_text_field_style(p, w, nothing).font))
    w.enabled === false && return Intent(gesture, nothing)   # a disabled text widget accepts no edits
    (_is_plain_typed(evt, '\n') || evt isa KeyPress && evt.char == '\t') && return Intent(gesture, nothing)
    left, top = _get_content_offset(_get_box_geometry(iomap))
    scroll = iomap.scroll
    child = iomap.value_iomap
    finish(operation) = _keep_text_scroll(w, scroll,
        child === nothing ? _validate_text_edit(w, operation) :
                            _make_value_text_store(w, child, _validate_text_edit(w, operation)), evt)
    read_child_intent(p, recursion, change, iomap, iomap.content_iomap;
                      read_child = (_, r, c, _) -> _read_text_content_change(p, r, c, iomap,
                          left - scroll.offset[1], top - scroll.offset[2], finish))
end

# A text widget has no rules of its own on the answer of its content.
read_gesture(::WidgetTextToGraphicsCanvas, ::WidgetTextToGraphicsCanvasIoMap, evt; answer = nothing) = nothing

# An edit of the text view of the value that the child of `content` gives: the
# whole string after the edit, which the child stores (`make_slot_store_operation`),
# and the caret after the inserted text. A store moves no caret, as the edit of a
# plain value does, so the caret move is a second operation.
function _make_value_text_store(w, child, operation::ReplaceStringRangeOperation)
    range = _get_value_text_caret(operation.reference, child)
    range === nothing && return nothing
    step = get_reference_head(range)
    edited = _apply_range(string(child.output), step.start, step.stop, operation.replacement)
    store = make_slot_store_operation(w, :content, child, edited)
    store === nothing && return nothing
    caret = step.start + length(operation.replacement)
    inner = map_reference_backward(child.projection, child, make_flat_range_reference(caret, caret))
    inner === nothing && return store
    CompoundOperation(Any[store,
        ReplaceSelectionOperation(ConcreteReference(FieldReferenceStep("content"), inner))])
end

_make_value_text_store(w, child, operation::CompoundOperation) =
    CompoundOperation(Any[_make_value_text_store(w, child, member) for member in operation.operations])

_make_value_text_store(w, child, operation) = operation

# The answer of the text document that a text widget holds to `change`. The Text
# domain makes every caret move and every edit. A click goes into the frame of the
# content first: `left` and `top` are where the widget draws the content, from its own
# origin. The answer comes back by the backward map of the widget (`_retarget_op`),
# which roots it at `content`, or maps it into the text view of a plain value, and
# `finish` makes the answer of the widget from it.
function _read_text_content_change(p, recursion, change::Intent, iomap, left::Int, top::Int, finish)
    content = iomap.content_iomap
    gesture = change.gesture
    if change.operation === nothing && gesture isa MouseClick
        # The box can be wider and taller than what it holds: it has a `width`
        # floor, and an empty document measures nothing at all. Clamp the press
        # into the content's own extent, so a click anywhere in the box lands in the
        # text — at the nearest character, and at the start when there is no text
        # to be near. Without this an empty field cannot be clicked into at all, and
        # a wide one only over its own letters.
        inner_canvas = content.output
        x, y = gesture.x - left, gesture.y - top
        inner_canvas isa GraphicsCanvas &&
            ((x, y) = (clamp(x, 0, max(0, Int(inner_canvas.w))), clamp(y, 0, max(0, Int(inner_canvas.h)))))
        moved = Intent(map_event_position(gesture, (_, _) -> (x, y)), nothing, change.description, change.domain)
        inner = read_routed_intent(get_iomap_projection(content), recursion, moved, content)
        answer = shift_operation_position(inner.operation isa Operation ? inner.operation : nothing, left, top)
        # A document with nothing in it measures nothing, so it has no position to
        # answer with and an empty field could not be clicked into at all. A left
        # click in the box means "the caret goes here", and on an empty document
        # that is the whole of it. Another button moves no caret.
        answer === nothing && gesture.button === :left && (answer = ReplaceSelectionOperation(EmptyReference()))
    else
        inner = read_routed_intent(get_iomap_projection(content), recursion, change, content)
        answer = inner.operation isa Operation ? inner.operation : nothing
    end
    Intent(gesture, finish(_retarget_op(p, iomap, answer)), inner.description, inner.domain)
end

# A text widget names no children, so a change follows no route, as by default: an
# operation with a route answers nothing, and the change is read with no route.
function _drop_text_widget_route(change::Intent)
    change.route isa ConcreteReference && change.operation !== nothing && return nothing
    Intent(change.gesture, change.operation, change.description, change.domain)
end

# Stage 6 validators: drop a string edit whose inserted text the widget's
# `validator` (an acceptor `(String) -> Bool`) rejects. Non-string ops, a
# `nothing` validator, and deletions (empty replacement) pass through.
function _validate_text_edit(w::WidgetText, op)
    v = w.validator
    (v === nothing || op === nothing) && return op
    op isa ReplaceStringRangeOperation || return op
    (v(string(op.replacement)) === true) ? op : nothing
end

# ── WidgetCheckbox ──────────────────────────────────────────────────────────

# The content of a control with a mark and a label after it, a checkbox or a
# switch: its width and its height, the offset of the mark from the top, and the
# label with its style and its place, or `nothing` when the control has none.
# The mark and the label are each centred in the height of the larger.
function _get_mark_label_layout(p, w, mark_width::Int, mark_height::Int, enabled::Bool)
    label = w.label
    label === nothing && return (width = mark_width, height = mark_height, mark_y = 0, label = nothing)
    text = string(label)
    style = _get_state_text(p, w, :label; state = enabled ? nothing : :disabled)
    text_width, line = _text_size(p.measure, style.font, text)
    height = max(mark_height, line)
    (width = mark_width + p.label_gap + text_width, height, mark_y = (height - mark_height) ÷ 2,
     label = (text = text, style = style, x = mark_width + p.label_gap, y = (height - line) ÷ 2))
end

# The label of `content` (`_get_mark_label_layout`), with the content at (x, y).
function _push_mark_label!(elements::Vector, p, content, x::Int, y::Int)
    label = content.label
    label === nothing && return elements
    _push_text!(elements, p.measure, label.style.font, label.text, x + label.x, y + label.y,
                label.style.color)
end

function print_document(p::WidgetCheckboxToGraphicsCanvas, recursion, w::WidgetCheckbox,
                        ctx::PrinterContext)
    w.visible == false && return WidgetValueIoMap(p, w, _empty_canvas(), nothing, _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    slot = _print_value_slot(recursion, w, :content, ctx)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    WidgetValueIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        checked = _get_slot_value(w, :content, _get_slot_child(slot)) === true
        enabled = !(w.enabled === false)
        box_size = p.indicator_size
        corner_radius = p.corner_radius
        box = geometry[]
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        content = _get_mark_label_layout(p, w, box_size, box_size, enabled)
        x, y = content_x, content_y + content.mark_y
        elements = Any[]
        _push_box_parts!(elements, box, _get_box_colors(p, w), content.width, content.height)
        _push_mark_label!(elements, p, content, content_x, content_y)
        # When disabled, the box uses the muted surface and the tick/outline render in
        # the muted foreground, keeping the checked/unchecked shape but signalling that
        # the control is inert (its reader also swallows clicks).
        state = !enabled ? :disabled : checked ? :checked : nothing
        indicator_color = _get_state_color(p, w, :indicator; state)
        if checked
            _push_panel!(elements, x, y, box_size, box_size; fill=indicator_color, radius=corner_radius)
            _push_icon!(elements, p.measure, :check, x, y, box_size, _get_state_color(p, w, :check; state))
        else
            outline = _get_state_stroke(p, w, :indicator; state)
            _push_panel!(elements, x, y, box_size, box_size; fill=indicator_color,
                         border=outline.color, border_w=max(1, Int(outline.width)), radius=corner_radius)
        end
        outer_width, outer_height = content.width + inset_width, content.height + inset_height
        _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, corner_radius)
        (width=outer_width, height=outer_height, elements=elements)
    end), slot, geometry)
end

map_reference_forward(::WidgetCheckboxToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

function map_reference_backward(::WidgetCheckboxToGraphicsCanvas, iomap, reference)
    return nothing
end

# A click toggles the checkbox: it stores the opposite of the value in `content`
# (`make_slot_store_operation`). A plain value is written on the checkbox itself,
# where a configuring projection (ObjectToWidget) intercepts it by control
# identity and redirects it onto the bound parameter cell; a document in the slot,
# such as an `ObjectField`, answers the write itself. A bare click that does not
# reach here leaves the value unchanged.
_checkbox_toggle(iomap::WidgetValueIoMap) =
    make_slot_store_operation(iomap, :content,
        !(_get_slot_value(iomap.input, :content, iomap.value_iomap) === true))

function read_gesture(::WidgetCheckboxToGraphicsCanvas, iomap::WidgetValueIoMap, evt::MouseClick; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    w.enabled === false && return nothing   # a disabled checkbox swallows the click
    op = read_bound_gesture(w, evt); op === nothing || return op   # per-instance gestures win
    evt.button === :left || return nothing
    _checkbox_toggle(iomap)
end

# Enter / Space with no modifier toggle the focused checkbox (the keystroke
# reaches it via the selection-driven routing). Tab is left to fall through
# (nothing) so focus traversal can claim it.
function read_gesture(::WidgetCheckboxToGraphicsCanvas, iomap::WidgetValueIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    w.enabled === false && return nothing
    op = read_bound_gesture(w, evt); op === nothing || return op   # per-instance gestures win
    _is_plain_typed(evt, '\n', ' ') || return nothing
    _checkbox_toggle(iomap)
end

# ── WidgetButton ────────────────────────────────────────────────────────────

# A control is a view of its `Action` (the constructor guarantees one is always
# there, folding a sugar-built control's own label/icon into a fresh one), so
# the printers read the action and nothing else — no precedence rule.
_button_action(w::WidgetButton) = w.action::Action
# Enablement is a CONJUNCTION, not an override: this view can be inert while the
# shared command stays live in its other views.
_button_enabled(w::WidgetButton) =
    !(w.enabled === false) && !(_button_action(w).enabled === false)
# The label is passed RAW, never string()-coerced here: the polymorphic
# branches downstream (`_content_size` / `_push_content!` render an
# `ImageDocument`, the menu-item printer recurses a `WidgetDocument`) must see
# the value itself, and text stringification already happens at the leaf.
_button_label_content(w::WidgetButton) = _button_action(w).label
# Icon (Stage 5): on the action, like the label.
_button_icon(w::WidgetButton) = _button_action(w).icon

function print_document(p::WidgetButtonToGraphicsCanvas, recursion, w::WidgetButton,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(Computation(() -> _build_button(p, w, geometry[], ctx)))
    WidgetBoxIoMap(p, w, _make_drawn_text_canvas(_origin(position)..., build, w, p.measure, p.selected_color),
                   geometry, Cell(@computation build[].drawn))
end

# The part that the label of a button or a toolbar item shows: the label of its action.
_make_action_label_part() =
    ConcreteReference(FieldReferenceStep("action"), ConcreteReference(FieldReferenceStep("label"), EmptyReference()))

# The box, the icon and the label of a button: `(; width, height, elements, drawn)`.
# A label that the button draws as a text records its line, as the part
# `.action.label`, so an Alt+click puts the caret at its character.
function _build_button(p::WidgetButtonToGraphicsCanvas, w::WidgetButton, box::BoxGeometry, ctx)
    authored_size = w.size::Point2D
    label_content = _button_label_content(w)
    content_width, content_height = _content_size(p.measure, p.label_text.font, label_content)
    # A button that can show several labels is as wide as the widest, so the
    # row it stands in does not move when the label changes.
    for other in w.labels
        content_width = max(content_width, first(_content_size(p.measure, p.label_text.font, other)))
    end
    inset_width, inset_height = _get_inset_total(box)
    content_x, content_y = _get_content_offset(box)
    # An optional leading icon: a square of the height of the label times the icon
    # scale, with a gap before the label. A button with no label has no gap, so
    # its icon sits in the middle. The button is as tall as the larger of the
    # icon and the label. An unknown icon name contributes nothing.
    icon = _button_icon(w)
    icon_sz = scale_length(content_height, p.icon_size)
    icon_w  = icon_width(icon, icon_sz)
    icon_gap = icon_w > 0 && content_width > 0 ? p.label_gap : 0
    full_w = icon_w + icon_gap + content_width
    full_h = max(icon_w, content_height)
    button_width  = _resolve_width(ctx, Int(authored_size.x[]), full_w + inset_width)
    button_height = _resolve_height(ctx, Int(authored_size.y[]), full_h + inset_height)
    inner_width, inner_height = button_width - inset_width, button_height - inset_height
    corner_radius = p.corner_radius
    # State-driven surface. The reader keeps the transient `pressed` cell
    # current, and the mouse target says whether the pointer is on the button.
    # A lit or a pressed button draws a translucent layer over its surface, so
    # the state shows over any surface color; the layer reads the state in
    # cells of its own. A press also drops the shadow, so it is read here. A
    # disabled button (or one bound to a disabled command) ignores both: its
    # own muted surface and label, no shadow, no layer (its reader also never
    # sets `pressed`).
    enabled = _button_enabled(w)
    pressed = enabled && w.pressed === true
    state = enabled ? nothing : :disabled
    label = _get_state_text(p, w, :label; state)
    # The rect of the border: the box without its margin.
    border_x, border_y, border_box_width, border_box_height = _get_border_rect(box, button_width,
                                                                               button_height)
    elements = Any[]
    # Default button: light surface, subtle border, soft shadow, dark label —
    # matching the shadcn default button. A faint offset rect approximates the
    # shadow-sm drop shadow; it is dropped while pressed (so the button "sinks")
    # and while disabled (so it reads as inert/flat).
    if enabled && !pressed
        _push_panel!(elements, border_x, border_y + p.shadow_offset, border_box_width,
                     border_box_height; fill = p.shadow_color, radius = corner_radius)
    end
    _push_box_parts!(elements, box, _get_box_colors(p, w; state), inner_width, inner_height;
                     radius = corner_radius)
    enabled && _push_hover_layer!(elements, w, border_x, border_y, border_box_width, border_box_height;
                                  hovered_color = p.layer_hovered_color,
                                  pressed_color = p.layer_pressed_color, radius = corner_radius)
    # Lay out icon + label as one centered group; the icon tints to the label color
    # (so it mutes with the button), the label sits to its right. A group larger
    # than the box starts at its inner edge, and the box cuts it.
    first_content = length(elements) + 1
    start_x = content_x + _place_in_room((inner_width - full_w) ÷ 2, full_w, inner_width)
    cy = content_y + _place_in_room((inner_height - content_height) ÷ 2, full_h, inner_height)
    if icon_w > 0
        _push_icon!(elements, p.measure, icon, start_x,
                    content_y + _place_in_room((inner_height - icon_sz) ÷ 2, full_h, inner_height), icon_sz,
                    label.color)
    end
    _push_content!(elements, p.measure, label, label_content, start_x + icon_w + icon_gap, cy, content_width,
                   content_height; placeholder_color = p.placeholder_color)
    drawn = DrawnTextLine[]
    _is_drawn_value(label_content) && !isempty(string(label_content)) &&
        push!(drawn, DrawnTextLine(last(elements), _make_action_label_part(), 0))
    _cut_content_at_box!(elements, first_content, box, button_width, button_height, full_w, full_h)
    _push_focus_ring!(elements, w, box, button_width, button_height, p.focus_ring_stroke, corner_radius)
    # A press on a button that acts runs its action.
    enabled && push!(elements, GraphicsPointerShape(_get_part_rect(box, :margin, button_width, button_height)...,
                                                    :pointing_hand))
    (width = button_width, height = button_height, elements = elements, drawn = drawn)
end

# A caret or a range in the label is drawn on its line.
map_reference_forward(::WidgetButtonToGraphicsCanvas, iomap, reference) = _map_drawn_text_forward(iomap, reference)

# A place of characters of the label is the caret or the range in it. A point on
# the button names no caret, because a button is a control: a move names the button.
map_reference_backward(::WidgetButtonToGraphicsCanvas, iomap, reference) =
    reference === nothing ? nothing : map_drawn_place_backward(iomap.drawn, iomap.output, reference)

# The answer of a control to an event on the text that it records, which only a
# press with Alt reaches, because its plain press acts: an Alt+click gives the caret,
# which the container makes the text as a whole on an Alt+double click; a press with
# Alt starts the drag of a range; a key moves the caret or the range, read-only.
# `nothing` for any other event, which the control reads as its own.
_read_control_text(p, iomap, evt) = _read_drawn_control_text(iomap.drawn, iomap.output, iomap.input, evt)

# The same answer of the widget `w` for the lines `drawn` of a text in `canvas`, with
# `evt` in the frame of `canvas`.
function _read_drawn_control_text(drawn, canvas, w, evt)
    evt isa Union{DragMove, DragEnd} && return read_drawn_text_pointer(drawn, canvas, w, evt)
    if is_selection_press(evt)
        path = find_drawn_click_selection(drawn, canvas, w, evt)
        return path === nothing ? nothing : ReplaceSelectionOperation(path)
    end
    evt isa MouseDown && evt.modifiers.alt &&
        return read_drawn_text_pointer(drawn, canvas, w, evt; control = true)
    read_drawn_text_key(drawn, w, evt)
end

# The button owns the transitions of its `pressed` state. A click invokes the
# action; press/release drive the held-down look. A move of the pointer also reaches the button when the
# pointer leaves it; every other pointer event reaches it only when the parent
# hit-tested the pointer onto it.
function read_gesture(p::WidgetButtonToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    w = iomap.input
    # A move off the button reaches it only while it is the part under the pointer,
    # so the pointer left it: a press that was released off the button ends here.
    if evt isa MouseMove && _outside_widget(iomap, evt)
        return w.pressed === true ? _write_view_state(w, "pressed", false) : nothing
    end
    evt isa Union{DragMove, DragEnd} || !_outside_widget(iomap, evt) || return nothing
    # A press with Alt never acts, also on a disabled button, and a key moves in the
    # label while the selection is in it: they reach the label as a text.
    text = _read_control_text(p, iomap, evt)
    text === nothing || return text
    (is_selection_press(evt) || evt isa Union{DragMove, DragEnd} || evt isa MouseDown && evt.modifiers.alt) &&
        return nothing
    # A disabled button (or one bound to a disabled command) is inert: no action,
    # and no hover/press state changes, so it can never show an interaction surface
    # (see the printer's enabled branch).
    _button_enabled(w) || return nothing
    # Per-instance gestures are consulted first, so a binding can add a gesture
    # (right-click, shift-click, …), override a built-in (same pattern shadows it),
    # or suppress one (map the pattern to `DoNothingOperation()`). An empty table returns
    # `nothing` immediately, so a plain button behaves exactly as before.
    op = read_bound_gesture(w, evt)
    op === nothing || return op
    @gesture_case evt begin
        MouseClick(button, x, y) => button === :left ? _button_primary_op(w) : nothing
        MouseDown(button, x, y)  => button === :left ? _write_view_state(w, "pressed", true) : nothing
        MouseUp(button, x, y)    => button === :left ? _write_view_state(w, "pressed", false) : nothing
        # Return / Space with no modifier activate the focused button (key reaches
        # it via selection routing). Tab is not matched, so it falls through to
        # `nothing` and focus traversal can claim it.
        when(KeyPress(c), _is_plain_typed(evt, '\n', ' ')) => _button_primary_op(w)
        _ => nothing
    end
end

# A control reads no operation.
map_operation_backward(::WidgetButtonToGraphicsCanvas, ::WidgetBoxIoMap, operation) = nothing

# The button's *primary* gesture (the built-in default that left-click / Enter /
# Space map to): invoke its bound `command` (Stage 4) if it has one; else open its
# `dialog` as a modal window (Step 5); else run its plain `action`. This is just
# the default primary op — it is not privileged; any gesture (double/right/shift-
# click, …) is expressed as its own per-instance binding. A modal dialog is
# centered, not placed under a widget, so it opens directly as an
# `OpenWindowOperation` at the automatic place, which the screen makes the center
# of the window that holds the button.
# A command that does something wins; the dialog is the fallback for one that
# does not, so a button carrying both a callback and a dialog runs the callback.
function _button_primary_op(w::WidgetButton)
    command = _button_action(w)
    command.callback === nothing || return InvokeActionOperation(command)
    dlg = w.dialog
    dlg === nothing && return InvokeActionOperation(command)
    OpenWindowOperation(; id=dlg.popup_id, modal=true, style=:dialog,
                        x=-1, y=-1, width=480, height=320, content=dlg)
end

# ── WidgetLink ──────────────────────────────────────────────────────────────

# Whether a link opens something: a link with `enabled = false` draws muted.
_is_link_enabled(w::WidgetLink) = w.enabled !== false

# The style of the text of a link: the link color, or the muted color of a link
# that opens nothing.
_get_link_style(p::WidgetLinkToGraphicsCanvas, w::WidgetLink) =
    _is_link_enabled(w) ? _get_part_text(w, :link_text, p.link_text) : p.link_disabled_text

# The icon of a link and the gap after it, for a line of `height`.
function _measure_link_icon(p::WidgetLinkToGraphicsCanvas, w::WidgetLink, height::Integer)
    extent = icon_width(w.icon, scale_length(height, p.icon_size))
    (extent, extent > 0 ? p.label_gap : 0)
end

# The lines of a link: its text broken where a label breaks it, at `bound` less
# the icon, or at its line breaks only when `bound` is 0; the style; and the sizes
# of the icon and of the lines. The icon and the first line stand on the middle
# of the first row.
function _measure_link_lines(p::WidgetLinkToGraphicsCanvas, w::WidgetLink, bound::Int)
    text = string(w.content)
    style = _get_link_style(p, w)
    icon_extent, icon_gap = _measure_link_icon(p, w, compute_line_box(p.measure, text, style.font).height)
    room = bound > 0 ? max(1, bound - icon_extent - icon_gap) : 0
    texts = _text_lines(p.measure, style.font, text, room)
    boxes = [compute_line_box(p.measure, line, style.font) for line in texts]
    first_height = max(icon_extent, boxes[1].height)
    (; style, texts, boxes, icon_extent, icon_gap, first_height,
       height = first_height + sum(box.height for box in boxes[2:end]; init = 0),
       text_top = (first_height - boxes[1].height) ÷ 2,
       width = icon_extent + icon_gap + maximum(box.width for box in boxes))
end

# The baseline of the first line of a link with a text face, from the top of the
# link. A break moves no baseline of the first line, so the text is measured
# whole. A face that is a document gives no baseline.
function find_first_baseline(p::WidgetLinkToGraphicsCanvas, iomap::WidgetBoxIoMap)
    w = iomap.input
    (w.visible == false || w.content isa Document) && return nothing
    _, content_y = _get_content_offset(_get_box_geometry(iomap))
    measured = _measure_link_lines(p, w, 0)
    content_y + measured.text_top + measured.boxes[1].baseline
end

# A link draws its icon and its face, and no frame. A text face is in the link
# color and breaks at the edge of the range that the parent gave, as the text of a
# label does. A face that is a document draws as the renderer draws it: the link
# keeps the child for itself and gives it no event, so a press on the face is a
# press on the link, and the link is the part under the pointer. A line under the
# face and the hand pointer say that a press opens it, while the link is enabled.
function print_document(p::WidgetLinkToGraphicsCanvas, recursion, w::WidgetLink,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    # The child is made only for a face that is a document.
    face = make_reconciled_child_iomap_cell(() -> w.content,
                                            c -> print_child(recursion, c, _get_inner_content_context(geometry, ctx)))
    build = Cell(Computation(() -> _build_link(p, w, geometry[], face, ctx)))
    WidgetBoxIoMap(p, w, _make_drawn_text_canvas(_origin(position)..., build, w, p.measure, p.selected_color),
                   geometry, Cell(@computation build[].drawn))
end

# The box, the icon and the face of a link: `(; width, height, elements, drawn)`.
# A text face records each line that it draws, as the part `.content`.
function _build_link(p::WidgetLinkToGraphicsCanvas, w::WidgetLink, box::BoxGeometry, face::Cell, ctx)
    inset_width, inset_height = _get_inset_total(box)
    content_x, content_y = _get_content_offset(box)
    thickness = max(1, p.underline_width)
    elements = Any[]
    body = Any[]
    lines = DrawnTextLine[]
    if w.content isa Document
        style = _get_link_style(p, w)
        inner = face[].output
        face_width, face_height = inner isa GraphicsCanvas ? (Int(inner.w[]), Int(inner.h[])) : (0, 0)
        icon_extent, icon_gap = _measure_link_icon(p, w, compute_line_box(p.measure, "", style.font).height)
        height = max(icon_extent, face_height)
        face_x = content_x + icon_extent + icon_gap
        face_top = content_y + (height - face_height) ÷ 2
        icon_extent > 0 && _push_icon!(body, p.measure, w.icon, content_x, content_y + (height - icon_extent) ÷ 2,
                                       icon_extent, style.color)
        push!(body, _make_canvas(face_x, face_top, Any[inner]))
        _push_link_underline!(body, w, face_x, face_top + max(0, face_height - thickness), face_width,
                              thickness, style.color)
        width = icon_extent + icon_gap + face_width
    else
        edge = ctx === nothing ? nothing : ctx.maximum_width
        measured = _measure_link_lines(p, w, edge === nothing ? 0 : max(0, Int(edge[]) - inset_width))
        style = measured.style
        if measured.icon_extent > 0
            _push_icon!(body, p.measure, w.icon, content_x, content_y + (measured.first_height - measured.icon_extent) ÷ 2,
                        measured.icon_extent, style.color)
        end
        text_x = content_x + measured.icon_extent + measured.icon_gap
        top = content_y + measured.text_top
        starts = _find_line_starts(string(w.content), measured.texts)
        for (text, line, start) in zip(measured.texts, measured.boxes, starts)
            _push_text!(body, p.measure, style.font, text, text_x, top, style.color)
            isempty(text) || push!(lines, DrawnTextLine(last(body), _make_content_part(), start))
            _push_link_underline!(body, w, text_x, top + min(line.baseline + thickness, line.height - thickness),
                                  line.width, thickness, style.color)
            top += line.height
        end
        width, height = measured.width, measured.height
    end
    outer_width = _resolve_width(ctx, 0, width + inset_width)
    outer_height = _resolve_height(ctx, 0, height + inset_height)
    _push_box_parts!(elements, box, _get_box_colors(p, w), outer_width - inset_width,
                     outer_height - inset_height)
    _cut_content_at_box!(body, 1, box, outer_width, outer_height, width, height)
    append!(elements, body)
    _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, p.corner_radius)
    _is_link_enabled(w) &&
        push!(elements, GraphicsPointerShape(_get_part_rect(box, :margin, outer_width, outer_height)...,
                                             :pointing_hand))
    (width = outer_width, height = outer_height, elements = elements, drawn = lines)
end

# The line under the face of a link, while the pointer is on the link and the
# link is enabled. Its size reads the mouse target in cells of its own, as the
# layer of a button does, so a move onto the link draws only the line.
function _push_link_underline!(elements::Vector, w::WidgetLink, x::Int, y::Int, width::Int,
                               thickness::Int, color::StyleColor)
    line = GraphicsRect(x, y, 0, 0; color)
    is_lit() = _is_link_enabled(w) && _is_under_pointer(w)
    set_cell_computation!(getfield(line, :w), () -> is_lit() ? Int32(width) : Int32(0))
    set_cell_computation!(getfield(line, :h), () -> is_lit() ? Int32(thickness) : Int32(0))
    push!(elements, line)
end

# A caret or a range in the text of a link is drawn on its line.
map_reference_forward(::WidgetLinkToGraphicsCanvas, iomap, reference) = _map_drawn_text_forward(iomap, reference)

# A place of characters of the text is the caret or the range in it; a point names the
# link as a whole.
map_reference_backward(::WidgetLinkToGraphicsCanvas, iomap, reference) =
    reference === nothing ? nothing : map_drawn_place_backward(iomap.drawn, iomap.output, reference)

# A link answers the gestures of its type and of every widget: the opens of
# `make_open_page_gestures` with its own target, and the tooltip. A key reaches it
# while it has the focus. A link acts on the click, so it answers the press before
# the click itself, as a button does, and the press selects nothing: no focus moves
# to the link. A link that is not enabled answers nothing, as a disabled button.
function read_gesture(p::WidgetLinkToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    evt isa Union{DragMove, DragEnd} || !_outside_widget(iomap, evt) || return nothing
    # A press with Alt never opens, also on a link that is not enabled, and a key moves
    # in the text while the selection is there: they reach the text.
    text = _read_control_text(p, iomap, evt)
    text === nothing || return text
    (is_selection_press(evt) || evt isa Union{DragMove, DragEnd} || evt isa MouseDown && evt.modifiers.alt) &&
        return nothing
    _is_link_enabled(iomap.input) || return nothing
    is_focusing_press(evt) && return DoNothingOperation()
    read_bound_gesture(iomap.input, evt)
end

# A control reads no operation.
map_operation_backward(::WidgetLinkToGraphicsCanvas, ::WidgetBoxIoMap, operation) = nothing

# ── WidgetTooltip ───────────────────────────────────────────────────────────

# The range of the content of an overlay, a tooltip or a context menu: the edge of
# its range less its insets, and never a slot, because an overlay is as large as
# its content (§3 of layout-rules.md). A content in a slot would stretch to the
# whole window, and the overlay with it.
function _get_overlay_content_context(geometry::Cell, ctx)
    ctx === nothing && return nothing
    inner = _get_inner_content_context(geometry, ctx)
    with_bounded_size(inner; width = inner.maximum_width, height = inner.maximum_height)
end

function print_document(p::WidgetTooltipToGraphicsCanvas, recursion, w::WidgetTooltip,
                        ctx::PrinterContext)
    w.visible == false && return WidgetChildrenIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY)
    pos = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    # The child is reconciled and forced only in the WidgetDocument branch.
    content_ctx = _get_overlay_content_context(geometry, ctx)
    child_iomap = make_reconciled_child_iomap_cell(() -> w.content, c -> print_child(recursion, c, content_ctx))
    build = Cell(@computation begin
        # The padding of the projection keeps the box off the text, unless the
        # document gives a padding of its own.
        box = geometry[]
        cox, coy = _get_content_offset(box)
        txp, typ = _get_inset_total(box)
        label = _get_part_text(w, :label_text, p.label_text)
        child_iomaps = Any[]
        content = w.content
        elems = Any[]
        # Size the box to its content (at least the requested size).
        cw, ch = 0, 0
        body = Any[]
        if content isa AbstractString
            cw, ch = _text_size(p.measure, label.font, content)
            _push_text!(body, p.measure, label.font, content, cox, coy, label.color)
        elseif content isa WidgetDocument
            cim = child_iomap[]
            inner = cim.output
            cw, ch = inner isa GraphicsCanvas ? (Int(inner.w[]), Int(inner.h[])) : (0, 0)
            push!(child_iomaps, (cox, coy, cim))
            push!(body, _make_canvas(cox, coy, Any[inner]))
        end
        # The size the caller asked for is a floor, its content is the other floor,
        # and the window is the ceiling.
        sz = w.size
        vw = _resolve_overlay(ctx, :x, sz isa Point2D ? Int(sz.x[]) : 0, cw + txp)
        vh = _resolve_overlay(ctx, :y, sz isa Point2D ? Int(sz.y[]) : 0, ch + typ)
        _push_box_parts!(elems, box, _get_box_colors(p, w), vw - txp, vh - typ;
                         radius = p.corner_radius)
        append!(elems, body)
        (width=vw, height=vh, elements=elems, child_iomaps=child_iomaps)
    end)
    WidgetChildrenIoMap(p, w, _reactive_canvas_cell(_origin(pos)..., build),
                        Cell(@computation build[].child_iomaps), geometry)
end

map_reference_forward(::WidgetTooltipToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

map_reference_backward(::WidgetTooltipToGraphicsCanvas, iomap, reference) =
    _map_child_point(iomap, reference)

# A tooltip reads its content by the one reader of a container
# (`read_placed_children`), so a click and a key reach its text as they reach any
# widget text.
read_intent(p::WidgetTooltipToGraphicsCanvas, recursion, change::Intent, iomap::WidgetChildrenIoMap) =
    read_placed_children(p, recursion, change, iomap, _get_entry_children(iomap, _get_content_steps); annotate = false)

read_gesture(p::WidgetTooltipToGraphicsCanvas, iomap::WidgetChildrenIoMap, evt::KeyPress; answer = nothing) =
    read_placed_tab(p, iomap, evt, answer, _get_entry_children(iomap, _get_content_steps); annotate = false)

# ── WidgetContextMenu ─────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetContextMenuToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
end

WidgetContextMenuToGraphicsCanvas(theme;
                                  margin = inset_default, border = inset_default, padding = inset_default,
                                  margin_color = color_transparent, border_color = color_transparent,
                                  padding_color = color_transparent, content_color = color_transparent) =
    WidgetContextMenuToGraphicsCanvas(margin, border, padding, margin_color, border_color,
                                      padding_color, content_color)

# Carries the recursed child's iomap (for event routing + re-rooting).
# @iomap so the reader reads child_iomap transparently; the child is reconciled
# so a content swap rebuilds it (PAR-STABLE-IOMAP-IDENTITY).
@iomap struct WidgetContextMenuToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    child_iomap::Any
    box::Any
end

# What a route reaches through this container: see `_collect_child_iomaps`.
ProjectionModule.get_child_iomaps(iomap::WidgetContextMenuToGraphicsCanvasIoMap) =
    _collect_child_iomaps(iomap.child_iomap)

function print_document(p::WidgetContextMenuToGraphicsCanvas, recursion, w::WidgetContextMenu,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    w.child isa Document || return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    child_ctx = _get_overlay_content_context(geometry, ctx)
    child_iomap = make_reconciled_child_iomap_cell(() -> w.child, c -> print_child(recursion, c, child_ctx))
    build = Cell(@computation begin
        box = geometry[]
        content_x, content_y = _get_content_offset(box)
        inner = child_iomap[].output::GraphicsCanvas
        iw, ih = Int(inner.w[]), Int(inner.h[])
        inset_width, inset_height = _get_inset_total(box)
        # An overlay: content-sized, and capped by the window rather than stretched
        # to it, so a menu opened near an edge does not run past it.
        width = _resolve_overlay(ctx, :x, 0, iw + inset_width)
        height = _resolve_overlay(ctx, :y, 0, ih + inset_height)
        # The menu stands where its child stands, as a `LayoutConstraint` does: its
        # canvas takes the origin of the child's canvas, and the child draws inside
        # the box at the content offset, so the box covers the child wherever the
        # child is placed.
        x, y = Int(inner.x), Int(inner.y)
        elements = Any[]
        _push_box_parts!(elements, box, _get_box_colors(p, w),
                         max(0, width - inset_width), max(0, height - inset_height))
        push!(elements, _make_canvas(content_x - x, content_y - y, Any[inner]))
        (x = x, y = y, width = width, height = height, elements = elements)
    end)
    canvas = GraphicsCanvas(Cell(@computation Int32(build[].x)), Cell(@computation Int32(build[].y)),
                            Cell(@computation Int32(build[].width)),
                            Cell(@computation Int32(build[].height)),
                            CellVector(@computation build[].elements),
                            layout_none, true, Cell(nothing))
    WidgetContextMenuToGraphicsCanvasIoMap(p, w, canvas, child_iomap, geometry)
end

map_reference_forward(::WidgetContextMenuToGraphicsCanvas, iomap::WidgetContextMenuToGraphicsCanvasIoMap, reference) = _map_child_forward(iomap, reference)
map_reference_forward(::WidgetContextMenuToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

# Child ops re-root by prepending `.child`.
# A point maps into the child, in the child's frame, where the child drew
# something; any other reference of the child goes under `child`.
function map_reference_backward(p::WidgetContextMenuToGraphicsCanvas, iomap::WidgetContextMenuToGraphicsCanvasIoMap, reference)
    reference === nothing && return nothing
    point = find_reference_point(reference)
    point === nothing && return ConcreteReference(FieldReferenceStep("child"), reference)
    child_iomap = iomap.child_iomap
    child_iomap === nothing && return nothing
    dx, dy = _get_context_menu_child_offset(p, iomap)
    canvas = child_iomap.output
    lx, ly = point.x - dx, point.y - dy
    canvas isa GraphicsCanvas && hit_element_at(canvas, lx, ly) !== nothing || return nothing
    answer = map_reference_backward(child_iomap.projection, child_iomap, PointReferenceStep(lx, ly))
    annotate_reference_types(iomap.input, ConcreteReference(FieldReferenceStep("child"),
                                                            answer === nothing ? EmptyReference() : answer))
end
map_reference_backward(::WidgetContextMenuToGraphicsCanvas, iomap, reference) = nothing

read_gesture(::WidgetContextMenuToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetContextMenuToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# Every change goes to the child, and the answer comes back rooted at `child`. A
# pointer gesture goes at its point in the frame of the child, and a popup that the
# child opens comes back out of the content offset. A move goes to the child that the
# pointer leaves as well. A dwell and a right click go to the child only where it drew
# something at the point; the menu then reads its own stretch, so its gesture table
# adds its menu to a right click (`make_context_menu_binding`), after the menu of a
# nearer part. A change with a route goes to the child, as by default.
function read_intent(p::WidgetContextMenuToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetContextMenuToGraphicsCanvasIoMap)
    change.route === nothing || return read_routed_child(recursion, change, iomap)
    gesture = change.gesture
    child = iomap.child_iomap
    steps = (FieldReferenceStep("child"),)
    if change.operation === nothing && _positioned_event(gesture)
        gesture isa MouseMove && return Intent(gesture, _read_context_menu_move(p, iomap, gesture))
        (_outside_widget(iomap, gesture) || child === nothing) && return Intent(gesture, nothing)
        entry = _get_context_menu_child_entry(p, iomap)
        is_outward_gesture(gesture) && _find_widget_child_point(entry, gesture.x, gesture.y) === nothing &&
            return read_child_intent(p, recursion, change, iomap, nothing)
        return read_entry_child(p, recursion, change, iomap, entry, steps)
    end
    child === nothing && return Intent(gesture, nothing)
    read_child_intent(p, recursion, change, iomap, child, steps)
end

function _read_context_menu_move(p::WidgetContextMenuToGraphicsCanvas,
                                 iomap::WidgetContextMenuToGraphicsCanvasIoMap, evt::MouseMove)
    child_iomap = iomap.child_iomap
    child_iomap === nothing && return nothing
    dx, dy = _get_context_menu_child_offset(p, iomap)
    canvas = child_iomap.output
    on_child = !_outside_widget(iomap, evt) && canvas isa GraphicsCanvas &&
               hit_element_at(canvas, evt.x - dx, evt.y - dy) !== nothing
    _retarget_op(p, iomap,
                 _read_single_child_move(iomap.input, "child", child_iomap, evt, dx, dy, on_child))
end

# Where the frame of the child of a context menu stands in the menu's frame: at the
# content offset, because the menu stands where its child stands.
_get_context_menu_child_offset(p, iomap::WidgetContextMenuToGraphicsCanvasIoMap) =
    _get_content_offset(_get_box_geometry(iomap))

# The child as an entry of the routing helpers, which take the place of the child's
# own canvas off a point: the offset of the wrapper canvas, the content offset less
# the origin of the child's canvas.
function _get_context_menu_child_entry(p, iomap::WidgetContextMenuToGraphicsCanvasIoMap)
    cox, coy = _get_content_offset(_get_box_geometry(iomap))
    canvas = iomap.child_iomap.output
    canvas isa GraphicsCanvas || return (cox, coy, iomap.child_iomap)
    (cox - Int(canvas.x), coy - Int(canvas.y), iomap.child_iomap)
end

# ── WidgetDialog ──────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetDialogToGraphicsCanvas
    measure::TextMeasure
    margin::Inset                          # space around the card
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    title_text::StyleText
    body_text::StyleText    # content/label fallback font + color
    scrim_color::StyleColor
    gap::Int                               # vertical gap between title / content / buttons
    corner_radius::Int
end

WidgetDialogToGraphicsCanvas(theme; measure,
                             margin = inset_default,
                             border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                             padding = _themed(Inset, theme, t -> t.control_padding),
                             margin_color = color_transparent,
                             border_color = _themed(StyleColor, theme, t -> t.border),
                             padding_color = _themed(StyleColor, theme, t -> t.card),
                             content_color = _themed(StyleColor, theme, t -> t.card),
                             title_text = _themed(StyleText, theme, _get_title_text),
                             body_text = _themed(StyleText, theme, _get_body_text),
                             scrim_color = _themed(StyleColor, theme, t -> t.scrim),
                             gap = _themed(Int, theme, t -> t.section_gap),
                             corner_radius = _themed(Int, theme, t -> t.radius)) =
    WidgetDialogToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                 padding_color, content_color, title_text, body_text, scrim_color,
                                 gap, corner_radius)

# Carries the centered card's bounds (for the backdrop hit-test) plus the content
# and button child-iomaps (for routing + re-rooting), all in dialog-canvas coords.
@iomap struct WidgetDialogToGraphicsCanvasIoMap
    projection::Any
    input::WidgetDialog
    output::GraphicsCanvas
    card::NTuple{4,Int}      # (x, y, w, h)
    content_entry::Any       # (ox, oy, cim) | nothing
    button_entries::Cell     # Vector of (ox, oy, cim)
    box::Any
end

# What a route reaches through this container: see `_collect_child_iomaps`.
ProjectionModule.get_child_iomaps(iomap::WidgetDialogToGraphicsCanvasIoMap) =
    _collect_child_iomaps(iomap.content_entry, iomap.button_entries...)

function print_document(p::WidgetDialogToGraphicsCanvas, recursion, w::WidgetDialog,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    # A dialog fills its window, as a shell does, so it takes no space around it.
    box = _compute_box_geometry(p, w, _NO_SPACE)
    colors = _get_box_colors(p, w)
    margin_left, margin_top, _margin_right, _margin_bottom = box.margin
    border_left, border_top, border_right, border_bottom = box.border
    padding_left, padding_top, padding_right, padding_bottom = box.padding
    gap = p.gap; radius = p.corner_radius
    # The dialog fills its (modal) window; the scrim covers that whole area.
    aw = ctx === nothing ? nothing : get_exact_width(ctx)
    ah = ctx === nothing ? nothing : get_exact_height(ctx)
    avail_w = aw !== nothing ? max(0, Int(aw[])) : 480
    avail_h = ah !== nothing ? max(0, Int(ah[])) : 320

    title_text = _get_part_text(w, :title_text, p.title_text)
    body_text = _get_part_text(w, :body_text, p.body_text)
    title = string(w.title)
    title_w, title_h = _text_size(p.measure, title_text.font, title)

    # The card takes its size from what it holds, so it gives no slot: each part
    # gets the edge of the window less the margin, the border and the padding
    # around it (§3 of layout-rules.md).
    inset_width, inset_height = _get_inset_total(box)
    edge_w = max(0, avail_w - inset_width)
    edge_h = max(0, avail_h - inset_height - title_h)

    # Buttons laid out in a row, which offers no width.
    button_ctx = ctx === nothing ? nothing :
                 with_bounded_size(with_free_axis(ctx, :x); height = Cell(Int32(edge_h)))
    button_iomaps = Any[]
    btn_w = 0; btn_h = 0
    for b in w.buttons
        b isa WidgetDocument || continue
        bim = print_child(recursion, b, button_ctx)
        bc = bim.output
        bw, bh = bc isa GraphicsCanvas ? (Int(bc.w[]), Int(bc.h[])) : (0, 0)
        push!(button_iomaps, (bim, bw, bh))
        btn_w += bw; btn_h = max(btn_h, bh)
    end
    nbtn = length(button_iomaps)
    nbtn > 1 && (btn_w += (nbtn - 1) * gap)

    # Content: a recursed child widget, a plain string, or nothing. It stands
    # between the title and the row of buttons, a gap from each.
    content = w.content
    content_iomap = nothing; content_w = 0; content_h = 0
    if content isa Document
        content_edge_h = max(0, edge_h - gap - (nbtn > 0 ? gap + btn_h : 0))
        content_ctx = ctx === nothing ? nothing :
                      with_bounded_size(ctx; width = Cell(Int32(edge_w)),
                                        height = Cell(Int32(content_edge_h)))
        content_iomap = print_child(recursion, content, content_ctx)
        cc = content_iomap.output
        content_w, content_h = cc isa GraphicsCanvas ? (Int(cc.w[]), Int(cc.h[])) : (0, 0)
    elseif content !== nothing
        content_w, content_h = _text_size(p.measure, body_text.font, string(content))
    end

    has_content = content_w > 0 || content_h > 0
    has_buttons = nbtn > 0
    inner_w = max(title_w, content_w, btn_w)
    inner_h = title_h
    has_content && (inner_h += gap + content_h)
    has_buttons && (inner_h += gap + btn_h)
    # The card is the border box: the border and the padding around the content.
    # The margin goes around the card.
    card_w = border_left + padding_left + inner_w + padding_right + border_right
    card_h = border_top + padding_top + inner_h + padding_bottom + border_bottom
    card_x = max(0, (avail_w - card_w) ÷ 2); card_y = max(0, (avail_h - card_h) ÷ 2)

    elements = Any[]
    _push_panel!(elements, 0, 0, avail_w, avail_h; fill = p.scrim_color)
    box_elements = Any[]
    _push_box_parts!(box_elements, box, colors, inner_w, inner_h; radius)
    push!(elements, _make_canvas(card_x - margin_left, card_y - margin_top, box_elements))
    tx = card_x + border_left + padding_left; ty = card_y + border_top + padding_top
    _push_text!(elements, p.measure, title_text.font, title, tx, ty, title_text.color)
    cursor_y = ty + title_h

    content_entry = nothing
    if has_content
        cursor_y += gap
        if content_iomap !== nothing
            ox = tx; oy = cursor_y
            push!(elements, _make_canvas(ox, oy, Any[content_iomap.output]))
            content_entry = (ox, oy, content_iomap)
        else
            _push_text!(elements, p.measure, body_text.font, string(content), tx, cursor_y, body_text.color)
        end
        cursor_y += content_h
    end

    button_entries = Any[]
    if has_buttons
        cursor_y += gap
        bx = tx + max(0, inner_w - btn_w)   # right-align the row
        for (bim, bw, _bh) in button_iomaps
            push!(elements, _make_canvas(bx, cursor_y, Any[bim.output]))
            push!(button_entries, (bx, cursor_y, bim))
            bx += bw + gap
        end
    end

    canvas = _make_canvas(0, 0, avail_w, avail_h, elements)
    WidgetDialogToGraphicsCanvasIoMap(p, w, canvas, (card_x, card_y, card_w, card_h),
                                      content_entry, Cell(button_entries), box)
end

map_reference_forward(::WidgetDialogToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
# Content ops (e.g. an editable WidgetText field) re-root by prepending `.content`.
function map_reference_backward(::WidgetDialogToGraphicsCanvas, iomap::WidgetDialogToGraphicsCanvasIoMap, reference)
    reference === nothing && return nothing
    point = find_reference_point(reference)
    point === nothing && return ConcreteReference(FieldReferenceStep("content"), reference)
    entries = Any[iomap.content_entry; iomap.button_entries]
    _map_point_to_child(iomap.input, entries, point)
end
map_reference_backward(::WidgetDialogToGraphicsCanvas, iomap, reference) = nothing

read_gesture(::WidgetDialogToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetDialogToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# A dialog reads its buttons and its content by the one reader of a container
# (`read_placed_children`): a pointer gesture goes to the button at its point, and
# elsewhere in the card to the content, rooted at `content`, and a pointer gesture off
# the dialog answers nothing. The close of its window after the click on a button,
# Escape and a click on the backdrop are rules of the dialog (`read_gesture` below).
function read_intent(p::WidgetDialogToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetDialogToGraphicsCanvasIoMap)
    gesture = change.gesture
    children = _get_dialog_children(iomap)
    if change.route === nothing && change.operation === nothing && _positioned_event(gesture) &&
       !(gesture isa MouseMove)
        _outside_widget(iomap, gesture) && return Intent(gesture, nothing)
        # A left click in the card that reaches no child goes to the content.
        if gesture isa MouseClick && gesture.button === :left && iomap.content_entry !== nothing &&
           _is_in_dialog_card(iomap, gesture) && children.find_at(Int(gesture.x), Int(gesture.y)) === nothing
            return read_entry_child(p, recursion, change, iomap, iomap.content_entry, (FieldReferenceStep("content"),))
        end
    end
    read_placed_children(p, recursion, change, iomap, children; annotate = false)
end

# The children of a dialog: the slot 1 is its content, and the slot `i + 1` its
# button `buttons[i]`, so Tab walks the content and then the buttons, in the order
# that the dialog draws them. A point on a button reaches the button, and a point
# where the content drew reaches the content.
function _get_dialog_children(iomap::WidgetDialogToGraphicsCanvasIoMap)
    buttons = iomap.button_entries::Vector
    content = iomap.content_entry
    entries = Any[content, buttons...]
    n = length(entries)
    function find_at(x, y)
        _is_outside_widget_at(iomap, x, y) && return nothing
        slot = find_topmost_child_at(buttons, x, y)
        slot === nothing || return slot + 1
        content !== nothing && find_topmost_child_at(Any[content], x, y) !== nothing ? 1 : nothing
    end
    get_steps(slot) = slot == 1 ? (FieldReferenceStep("content"),) :
                      (FieldReferenceStep("buttons"), RangeReferenceStep(slot - 2, slot - 1))
    PlacedChildren(; find_at, find_entry = slot -> 1 <= slot <= n ? entries[slot] : nothing, get_steps,
                   find_slot = path -> _find_entry_slot(iomap.input, entries, path),
                   get_slots = () -> 1:n)
end

# Whether `answer` is the answer of a button of the dialog to `evt` that acts: a left
# click on a button, or a key to the button that the selection of the dialog names.
# An answer that only moves the selection, such as the caret of an Alt+click, does not
# act, so it closes nothing.
function _is_dialog_button_answer(iomap::WidgetDialogToGraphicsCanvasIoMap, evt, answer)
    (answer isa Operation && !(answer isa ReplaceSelectionOperation)) || return false
    children = _get_dialog_children(iomap)
    slot = evt isa MouseClick ? (evt.button === :left ? children.find_at(Int(evt.x), Int(evt.y)) : nothing) :
                                children.find_slot(getfield(iomap.input, :selection)[])
    slot !== nothing && slot >= 2
end

# The rules of a dialog: the answer of a button, to a left click or to a key, runs the
# action of the button and closes the window; Tab walks the content and the buttons;
# Escape that the content does not answer, and a left click on the backdrop, outside
# the card, close the window.
function read_gesture(p::WidgetDialogToGraphicsCanvas, iomap::WidgetDialogToGraphicsCanvasIoMap,
                      evt::Union{KeyDown, KeyPress, MouseClick}; answer = nothing)
    if answer !== nothing
        _is_dialog_button_answer(iomap, evt, answer) || return nothing
        return CompoundOperation(Any[answer, CloseWindowOperation(iomap.input.popup_id)])
    end
    evt isa KeyPress && return read_placed_tab(p, iomap, evt, answer, _get_dialog_children(iomap); annotate = false)
    evt isa KeyDown && return evt.key === :escape ? CloseWindowOperation(iomap.input.popup_id) : nothing
    evt.button === :left && !_is_in_dialog_card(iomap, evt) ? CloseWindowOperation(iomap.input.popup_id) : nothing
end

# Whether the point of `evt` is on the card of the dialog.
function _is_in_dialog_card(iomap::WidgetDialogToGraphicsCanvasIoMap, evt)
    (cx, cy, cw, ch) = iomap.card
    cx <= evt.x < cx + cw && cy <= evt.y < cy + ch
end

# ── WidgetMenuItem ──────────────────────────────────────────────────────────

# Carries the rendered item size, so a submenu-opener item can open its `submenu`
# as a popup just below itself, in its own frame. `child_iomaps` keeps scroll
# routing into embedded widget content working.
# `natural_width` is the width the item needs, measured without its offer, so a
# dropdown can offer each of its items the width of the widest one.
# @iomap so the reader reads child_iomaps/control_width/control_height
# transparently (all shared from the build cell); PAR-STABLE-IOMAP-IDENTITY.
@iomap struct WidgetMenuItemToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    child_iomaps::Any
    natural_width::Any
    control_width::Any
    control_height::Any
    box::Any
end

# What a route reaches through this container: see `_collect_child_iomaps`.
ProjectionModule.get_child_iomaps(iomap::WidgetMenuItemToGraphicsCanvasIoMap) =
    _collect_child_iomaps(iomap.child_iomaps...)

# A bound command (Stage 4) supplies the item's label, enabled-state, and callback,
# so a menu item / toolbar button / shortcut can share one `Action`.
_menu_item_command(w::WidgetMenuItem) = w.action::Action
# An item that names a command holds an operation only after the context menu
# window routed the command to its part, so with none it is greyed.
_menu_item_enabled(w::WidgetMenuItem) =
    !(w.enabled === false) && !(_menu_item_command(w).enabled === false) &&
    (w.command === nothing || w.operation !== nothing)
_menu_item_icon(w::WidgetMenuItem) = _menu_item_command(w).icon
# The variant of the item: `submenu` for an item that opens a menu, the name of
# the menu on a bar, and `nothing` for a command.
_get_menu_item_variant(w::WidgetMenuItem) = w.submenu === nothing ? nothing : :submenu

function print_document(p::WidgetMenuItemToGraphicsCanvas, recursion, w::WidgetMenuItem,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    space = _get_given_space(ctx)
    geometry = Cell(@computation _compute_box_geometry(p, w, space; variant = _get_menu_item_variant(w)))
    # The child (a recursed widget content) is reconciled and forced only in the
    # WidgetDocument branch. It is offered no width, so what the item needs does
    # not depend on what the item is offered.
    child_iomap = make_reconciled_child_iomap_cell(() -> w.action.label,
                                        c -> print_child(recursion, c,
                                                         with_free_axis(ctx, :x)))
    # What the item draws and the extent it needs. It reads the item and never the
    # offer, because a dropdown reads the width each item needs to offer every item
    # the widest.
    measured = Cell(@computation begin
        box = geometry[]
        content_x, content_y = _get_content_offset(box)
        inset_width, inset_height = _get_inset_total(box)
        command = _menu_item_command(w)
        enabled = _menu_item_enabled(w)
        state = enabled ? nothing : :disabled
        label = _get_state_text(p, w, :label; state)
        # A bound command's label overrides the content; otherwise the content is the
        # label (text) or a recursed widget. The label is passed RAW (the
        # WidgetDocument branch below and the text leaf's own string() do the
        # interpreting), so a bound label keeps the same polymorphism as content.
        content = command.label
        child_iomaps = Any[]
        elems = Any[]
        cw, ch = 0, 0
        if content isa WidgetDocument
            cim = child_iomap[]
            inner = cim.output
            cw, ch = inner isa GraphicsCanvas ? (Int(inner.w[]), Int(inner.h[])) : (0, 0)
            push!(child_iomaps, (content_x, content_y, cim))
            push!(elems, _make_canvas(content_x, content_y, Any[inner]))
        else
            text = string(content)
            cw, line = _text_size(p.measure, label.font, text)
            # An optional leading icon, tinted to the item's foreground: a square of
            # one line times `icon_size`. The row is as tall as the larger of the
            # icon and the line, and each is centred in it.
            icon = _menu_item_icon(w)
            icon_w = icon_width(icon, scale_length(line, p.icon_size))
            gap = icon_w > 0 ? p.label_gap : 0
            ch = max(icon_w, line)
            icon_w > 0 && _push_icon!(elems, p.measure, icon, content_x, content_y + (ch - icon_w) ÷ 2, icon_w, label.color)
            _push_text!(elems, p.measure, label.font, text, content_x + icon_w + gap,
                        content_y + (ch - line) ÷ 2, label.color)
            cw += icon_w + gap
        end
        keys = _describe_menu_item_keys(w)
        keys_width, keys_height = isempty(keys) ? (0, 0) : _text_size(p.measure, p.keys_text.font, keys)
        keys_width > 0 && (cw += p.keys_gap + keys_width)
        (width = cw + inset_width, height = ch + inset_height, inset_width, inset_height,
         enabled, elements = elems, child_iomaps, keys, keys_width,
         keys_y = content_y + (ch - keys_height) ÷ 2, content_x)
    end)
    build = Cell(@computation begin
        needed = measured[]
        control_w = _resolve_width(ctx, 0, needed.width)
        control_h = _resolve_height(ctx, 0, needed.height)
        # A clear surface over the whole item, inside the space around it: a press
        # or a move anywhere on it hits the item, and not only on its label, also
        # where the padding is.
        box = geometry[]
        surface = _get_part_rect(box, :margin, control_w, control_h)
        final = Any[GraphicsRect(surface...; color = color_transparent, radius = 0)]
        _push_box_parts!(final, box, _get_box_colors(p, w),
                         control_w - needed.inset_width, control_h - needed.inset_height)
        # The layer of the light of an enabled item, drawn over the box and under
        # the content. It reads the mouse target in cells of its own, so a light
        # changes no extent.
        needed.enabled && _push_hover_layer!(final, w, surface...; hovered_color = p.layer_hovered_color)
        first_content = length(final) + 1
        append!(final, needed.elements)
        # The keys stand at the right edge of the item, so the keys of the items of
        # a menu make a column.
        if needed.keys_width > 0
            right = control_w - (needed.inset_width - needed.content_x)
            _push_text!(final, p.measure, p.keys_text.font, needed.keys, right - needed.keys_width,
                        needed.keys_y, p.keys_text.color)
        end
        _cut_content_at_box!(final, first_content, box, control_w, control_h, needed.width - needed.inset_width,
                             needed.height - needed.inset_height)
        (width=control_w, height=control_h, elements=final, child_iomaps=needed.child_iomaps)
    end)
    # Bound the canvas to the item's own footprint so `hit_element_at` clips pointer
    # events to it. A `GraphicsText` has no right edge, so an auto-sized (w=h=0) item
    # canvas would claim hits anywhere to the right of its label — harmless in a
    # vertical menu (per-item y-bands differ) but in a *horizontal* toolbar / menu
    # bar the leftmost item then swallows every move, and the first button lights
    # for each. See `hit_element_at` in document/Graphics.jl.
    WidgetMenuItemToGraphicsCanvasIoMap(p, w, _reactive_canvas_cell(0, 0, build),
                                        Cell(@computation build[].child_iomaps),
                                        Cell(@computation measured[].width),
                                        Cell(@computation build[].width), Cell(@computation build[].height),
                                        geometry)
end

map_reference_forward(::WidgetMenuItemToGraphicsCanvas, iomap::WidgetMenuItemToGraphicsCanvasIoMap, reference) = _map_child_forward(iomap, reference)
map_reference_forward(::WidgetMenuItemToGraphicsCanvas, iomap::WidgetBoxIoMap, reference) = _map_child_forward(iomap, reference)
function map_reference_backward(::WidgetMenuItemToGraphicsCanvas, iomap, reference)
    point = find_reference_point(reference)
    (point === nothing || !(iomap isa WidgetMenuItemToGraphicsCanvasIoMap)) && return nothing
    _map_point_to_child(iomap.input, iomap.child_iomaps, point)
end

# The answer to a choice of the enabled item `w`: its action, or the edit of the
# part that its context menu belongs to when it holds one, or the operation that
# the part made of its command when it names one, and the close of the popup that
# holds it.
function _make_menu_item_choice(w::WidgetMenuItem)
    command = _menu_item_command(w)
    operation = w.operation
    label = string(command.label)
    chosen = w.command !== nothing ? RunMenuCommandOperation(operation, label) :
             operation === nothing ? InvokeActionOperation(command) :
             EditMenuPartOperation(operation, label)
    CompoundOperation(Any[chosen, CloseWindowOperation(:widget_popup)])
end

# Whether a menu holds an item that names a command, also in a submenu.
_names_menu_command(menu::WidgetMenu) = any(_names_menu_command, collect(menu.elements))
_names_menu_command(item::WidgetMenuItem) =
    item.command !== nothing || (item.submenu !== nothing && _names_menu_command(item.submenu))
_names_menu_command(element) = false

# The keys of an item, as a person reads them: "Delete", "Shift+F10", with a
# comma between two of them.
_describe_menu_item_keys(w::WidgetMenuItem) =
    join((key isa AbstractString ? String(key) : describe_gesture_pattern(key) for key in w.keys), ", ")

# Invisible item (printer returned a bare empty canvas): inert.
read_gesture(::WidgetMenuItemToGraphicsCanvas, ::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetMenuItemToGraphicsCanvas, ::WidgetBoxIoMap, operation) = nothing

# A menu item gives a dwell and a turn of the wheel to its label at the point; its
# own rules (`read_gesture` below) read every other gesture. It reads no operation.
# A change with a route goes to the label, as by default.
function read_intent(p::WidgetMenuItemToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetMenuItemToGraphicsCanvasIoMap)
    change.route === nothing || return read_routed_child(recursion, change, iomap)
    gesture = change.gesture
    change.operation === nothing || return Intent(gesture, nothing)
    _outside_widget(iomap, gesture) && return Intent(gesture, nothing)
    gesture isa Union{MouseDwell, MouseScroll} ||
        return read_child_intent(p, recursion, change, iomap, nothing)
    _read_widget_child_at(p, recursion, change, iomap, getfield(iomap, :child_iomaps)[]::Vector,
                          _ -> (FieldReferenceStep("action"), FieldReferenceStep("label")))
end

# The rules of a menu item. The gestures of the item win over the answer of its
# label and over the click of the item, for an enabled item only. A left click on an
# enabled item opens its submenu if it has one, or else makes its choice: it invokes
# its bound command or its plain action, and dismisses the enclosing popup (a no-op
# when rendered inline). A disabled item, or one bound to a disabled command, is inert.
function read_gesture(p::WidgetMenuItemToGraphicsCanvas, iomap::WidgetMenuItemToGraphicsCanvasIoMap,
                      evt; answer = nothing)
    w = iomap.input
    if _menu_item_enabled(w)
        op = read_bound_gesture(w, evt)
        op === nothing || return op
    end
    answer === nothing && evt isa MouseClick || return nothing
    (evt.button === :left && _menu_item_enabled(w)) || return nothing
    submenu = w.submenu
    # The subtree wins over the callback here (unlike a button's dialog): a menu-bar
    # entry that opens a submenu is what the item IS.
    submenu === nothing ? _make_menu_item_choice(w) : _open_submenu_popup(p, submenu, iomap)
end

# Open the item's `submenu` as a popup below the item: the box of the item in its
# own frame, which each reader above moves into its own frame, as the
# `WidgetSelect` dropdown does. The popup window takes the extent of what the
# submenu draws, and goes above the item when the display has no room below. The
# menu opens with no item lit, whatever the keys lit when it was open before. The
# open names the item as the opener of the popup, so a Left or a Right that the menu
# does not answer comes back to the item, and the bar around it moves the menu. To
# open a menu is no edit, so the mark of view state holds the whole answer: a
# history reads the outermost operation, and the window opens the popup bare.
#
# A submenu whose items name commands, as a menu of the menu bar of a window does,
# is a menu of the selected part: it opens in the context menu window, `popup_gap`
# below the bottom left corner of the item, as the popup does, and the window
# routes the command of each item along the selection when it opens the menu.
function _open_submenu_popup(p::WidgetMenuItemToGraphicsCanvas, submenu, iomap::WidgetMenuItemToGraphicsCanvasIoMap)
    item = get_iomap_input(iomap)
    opened = ReplaceViewStateOperation(_names_menu_command(submenu) ?
        OpenContextMenuOperation(
            Tuple{String,Document,Int}[(string(_menu_item_command(item).label), submenu, 0)], EmptyReference(),
            (0, Int(unwrap_cell(iomap.control_height)) + Int(unwrap_cell(p.popup_gap))), nothing, true) :
        OpenPopupOperation(; id=:widget_popup, anchor_size=(iomap.control_width, iomap.control_height),
                           gap=p.popup_gap, auto_dismiss=true, content=submenu))
    submenu isa WidgetMenu && submenu.highlighted != 0 &&
        (opened = CompoundOperation(Any[opened, ReplaceViewStateOperation(
                                                    ReplaceReferencedValueOperation(submenu, "highlighted", 0))]))
    ReplaceViewStateOperation(RecordPopupOpenerOperation(item, opened))
end

# ── WidgetToolbarItem ───────────────────────────────────────────────────────

_toolbar_item_command(w::WidgetToolbarItem) = w.action::Action
_toolbar_item_enabled(w::WidgetToolbarItem) =
    !(w.enabled === false) && !(_toolbar_item_command(w).enabled === false)

# The icon alone when the action has one, as tall as a line of the font; the
# label only when there is no icon to show. The canvas is as large as what it
# shows and its padding, so a move in a toolbar lands on the item under the
# pointer and not on its left neighbour.
function print_document(p::WidgetToolbarItemToGraphicsCanvas, recursion, w::WidgetToolbarItem,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(Computation(() -> _build_toolbar_item(p, w, geometry[], ctx)))
    WidgetBoxIoMap(p, w, _make_drawn_text_canvas(0, 0, build, w, p.measure, p.selected_color),
                   geometry, Cell(@computation build[].drawn))
end

# The box, the icon or the label of a toolbar item: `(; width, height, elements, drawn)`.
# A label that the item draws records its line, as the part `.action.label`.
function _build_toolbar_item(p::WidgetToolbarItemToGraphicsCanvas, w::WidgetToolbarItem, box::BoxGeometry, ctx)
    cox, coy = _get_content_offset(box)
    inset_width, inset_height = _get_inset_total(box)
    command = _toolbar_item_command(w)
    enabled = _toolbar_item_enabled(w)
    state = enabled ? nothing : :disabled
    label = _get_state_text(p, w, :label; state)
    _, line = _text_size(p.measure, label.font, "M")
    icon_size = icon_width(command.icon, _get_icon_size(command.icon, scale_length(line, p.icon_size)))
    elements = Any[]
    lines = DrawnTextLine[]
    if icon_size > 0
        # A decorated icon takes the color of its role and its corner marks, as
        # in a row of a tree.
        _push_decorated_icon!(elements, p.badge, command.icon, cox, coy, icon_size, label.color,
                              color_transparent)
        content_width, content_height = icon_size, icon_size
    else
        text = string(command.label)
        content_width, content_height = _text_size(p.measure, label.font, text)
        _push_text!(elements, p.measure, label.font, text, cox, coy, label.color)
        _is_drawn_value(command.label) && !isempty(text) &&
            push!(lines, DrawnTextLine(last(elements), _make_action_label_part(), 0))
    end
    # What it shows, raised to the minimum of its range: a toolbar gives its
    # items no minimum, so an item there is as large as what it shows.
    width = _resolve_width(ctx, 0, content_width + inset_width)
    height = _resolve_height(ctx, 0, content_height + inset_height)
    # A clear surface over the whole button, inside the space around it: a
    # press anywhere on it hits the item, and not only on the strokes of its
    # picture.
    surface = _get_part_rect(box, :margin, width, height)
    drawn = Any[GraphicsRect(surface...; color = color_transparent, radius = 0)]
    _push_box_parts!(drawn, box, _get_box_colors(p, w; state),
                     width - inset_width, height - inset_height; radius = p.corner_radius)
    # Flat at rest; under the pointer the layer draws the surface and the
    # outline of a button, and a darker surface while it is held.
    enabled && _push_hover_layer!(drawn, w, surface...; hovered_color = p.layer_hovered_color,
                                  pressed_color = p.layer_pressed_color,
                                  stroke = p.layer_stroke, radius = p.corner_radius)
    _cut_content_at_box!(elements, 1, box, width, height, content_width, content_height)
    append!(drawn, elements)
    (width = width, height = height, elements = drawn, drawn = lines)
end

# A caret or a range in the label is drawn on its line.
map_reference_forward(::WidgetToolbarItemToGraphicsCanvas, iomap, reference) = _map_drawn_text_forward(iomap, reference)

# A place of characters of the label is the caret or the range in it; a point names
# the item as a whole.
map_reference_backward(::WidgetToolbarItemToGraphicsCanvas, iomap, reference) =
    reference === nothing ? nothing : map_drawn_place_backward(iomap.drawn, iomap.output, reference)

# A left press on an enabled item invokes its action. The item's own gestures come
# first, as on a button.
#
# A left down and up on an enabled item write its transient `pressed`, as on a
# button. The down is the answer of the item, so it does not move the focus.
#
# An Alt+click puts the caret in the label and an Alt+double click selects it
# whole; neither acts. A press with Alt starts the drag of a range, and a key moves
# in the label while the selection is there.
function read_gesture(p::WidgetToolbarItemToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    w = iomap.input
    w.visible == false && return nothing
    # A move off the item reaches it only while it is the part under the pointer,
    # so the pointer left it: a press that was released off the item ends here.
    if evt isa MouseMove && _outside_widget(iomap, evt)
        return w.pressed === true ? _write_view_state(w, "pressed", false) : nothing
    end
    evt isa Union{DragMove, DragEnd} || !_outside_widget(iomap, evt) || return nothing
    text = _read_control_text(p, iomap, evt)
    text === nothing || return text
    (is_selection_press(evt) || evt isa Union{DragMove, DragEnd} || evt isa MouseDown && evt.modifiers.alt) &&
        return nothing
    enabled = _toolbar_item_enabled(w)
    enabled || return nothing
    operation = read_bound_gesture(w, evt)
    operation === nothing || return operation
    @gesture_case evt begin
        MouseClick(button, x, y) =>
            button !== :left ? nothing :
            w.command === nothing ? InvokeActionOperation(_toolbar_item_command(w)) :
            RunCommandOperation(w.command)
        MouseDown(button, x, y) => button === :left ? _write_view_state(w, "pressed", true) : nothing
        MouseUp(button, x, y)   => button === :left ? _write_view_state(w, "pressed", false) : nothing
        _ => nothing
    end
end

# A control reads no operation.
map_operation_backward(::WidgetToolbarItemToGraphicsCanvas, ::WidgetBoxIoMap, operation) = nothing

# ── WidgetMenu ──────────────────────────────────────────────────────────────

# What a menu offers an item. A menu bar is as wide as its items together, so it
# offers them no width and each takes its label's (`layout-rules.md` §3). A
# dropdown is as tall as its items together, so it offers them no height: an
# item draws at least what it is offered, and one offered the height of the
# window would push the others out of it. Each `WidgetMenuItem` of a dropdown is
# offered `row_width`, the width of the widest item, which is what makes a row's
# highlight span the menu; any other widget in it keeps its own width.
function _menu_item_context(w::WidgetMenu, ctx, item, row_width)
    w.orientation === :horizontal && return with_free_axis(ctx, :x)
    column = with_free_axis(ctx, :y)
    item isa WidgetMenuItem ? with_exact_size(column; width = row_width) :
                              with_free_axis(column, :x)
end

# The width of a row of a dropdown: what its widest element needs. An item says
# what it needs without its offer, and any other widget is offered no width. The
# drawn width of an item is never read here, because it depends on this width: an
# item whose IO map a host wraps beyond reach counts nothing, and it still draws
# at least what it needs.
# The least width of a row of a dropdown: its minimum width less the insets of its
# shape `box`.
function _menu_minimum_row_width(w::WidgetMenu, box::BoxGeometry)
    minimum = w.minimum_width
    minimum === nothing && return 0
    inset_width, _ = _get_inset_total(box)
    max(0, minimum - inset_width)
end

function _menu_row_width(child_iomaps)
    width = 0
    for cim in child_iomaps
        cim === nothing && continue
        if cim.input isa WidgetMenuItem
            item = _find_menu_item_iomap(cim)
            item === nothing || (width = max(width, Int(item.natural_width)))
        else
            width = max(width, _menu_item_width(cim))
        end
    end
    width
end

# The IO map of a menu item below the transparent wrappers of a host, such as a
# reference dispatch, which keep the IO map that they wrap in `inner_iomap`.
function _find_menu_item_iomap(iomap)
    iomap = get_content_iomap(iomap)
    while !(iomap isa WidgetMenuItemToGraphicsCanvasIoMap)
        hasfield(typeof(iomap), :inner_iomap) || return nothing
        iomap = get_content_iomap(iomap.inner_iomap)
    end
    iomap
end

# A laid-out item's advance along the main axis. A `WidgetMenuItem` knows its own
# rendered width (its canvas is 0-sized — the size lives on the iomap); any other
# widget carries it on its output canvas.
function _menu_item_width(cim)
    content = get_content_iomap(cim)
    content isa WidgetMenuItemToGraphicsCanvasIoMap ? content.control_width :
        (cim.output isa GraphicsCanvas ? Int(cim.output.w[]) : 0)
end

# The same item's extent across the main axis, so a padded item takes its whole
# row and the next row starts below it.
function _menu_item_height(cim)
    content = get_content_iomap(cim)
    content isa WidgetMenuItemToGraphicsCanvasIoMap ? content.control_height :
        (cim.output isa GraphicsCanvas ? Int(cim.output.h[]) : 0)
end

# The extent that a bar reaches: its box, `box_width` by `box_height`, and each
# item of `child_iomaps` at its place. The box is the insets of the bar around its
# content, also where the box has no color and draws nothing, so the bar keeps
# its padding on every side. A menu item and a toolbar item draw inside the size
# they state, so the bar takes that size, and a parent that asks the size of the
# bar reads no graphic inside such an item, such as the layer that a hover
# changes: a hover does not move what lies under the bar. Any other item is
# measured, because it can draw outside its size, as the shadow of a button does.
function _compute_bar_extent(box_width::Int, box_height::Int, child_iomaps::Vector)
    width, height = box_width, box_height
    for (x, y, cim) in child_iomaps
        item_width, item_height =
            get_iomap_input(cim) isa Union{WidgetMenuItem,WidgetToolbarItem} ?
                (_menu_item_width(cim), _menu_item_height(cim)) :
            cim.output isa GraphicsDocument ? get_graphics_size(cim.output) : (0, 0)
        width = max(width, x + item_width)
        height = max(height, y + item_height)
    end
    (width, height)
end

function print_document(p::WidgetMenuToGraphicsCanvas, recursion, w::WidgetMenu,
                        ctx::PrinterContext)
    w.visible == false && return WidgetChildrenIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY)
    space = _get_given_space(ctx)
    geometry = Cell(@computation _compute_box_geometry(p, w, space; variant = w.orientation))
    # Reconcile every element by identity, keeping the ORIGINAL index so the
    # context of an item names `…elements[i]` and its forward image maps back to
    # graphics coordinates (Step 4c). Non-widget slots reconcile to `nothing` and
    # are skipped when laying out.
    #
    # The row width of a dropdown is read from its items once they exist, so it
    # is a forward cell that the items read and that is installed below.
    row_width = Cell(nothing)
    child_cells = make_reconciled_child_iomaps_cell(
        () -> w.elements,
        (index, item) -> item isa WidgetDocument ?
            print_child(recursion, item,
                make_element_context(_menu_item_context(w, ctx, item, row_width), index,
                                     i -> (FieldReferenceStep("elements"), RangeReferenceStep(i - 1, i)))) :
            nothing)
    w.orientation === :horizontal ||
        set_cell_computation!(row_width, () -> max(_menu_row_width(child_cells[]),
                                                   _menu_minimum_row_width(w, geometry[])))
    build = Cell(@computation begin
        variant = w.orientation
        box = geometry[]
        content_x, content_y = _get_content_offset(box)
        horizontal = w.orientation === :horizontal
        _, item_h = _text_size(p.measure, p.font, "M")
        item_gap = horizontal ? p.bar_gap : 0
        child_iomaps = Any[]
        items = Any[]
        x_cursor = 0
        y_cursor = 0
        item_w = 0
        row_h = item_h
        lit = nothing
        for (index, cim) in enumerate(child_cells[])
            cim === nothing && continue
            push!(child_iomaps, (content_x + x_cursor, content_y + y_cursor, cim))
            push!(items, _make_canvas(content_x + x_cursor, content_y + y_cursor, Any[cim.output]))
            index == w.highlighted && !horizontal &&
                (lit = (content_y + y_cursor, max(item_h, _menu_item_height(cim))))
            if horizontal
                x_cursor += _menu_item_width(cim) + item_gap
                row_h = max(row_h, _menu_item_height(cim))
            else
                item_w = max(item_w, _menu_item_width(cim))
                y_cursor += max(item_h, _menu_item_height(cim))
            end
        end
        content_width = horizontal ? max(0, x_cursor - item_gap) : item_w
        content_height = horizontal ? row_h : y_cursor
        elems = Any[]
        _push_box_parts!(elems, box, _get_box_colors(p, w; variant),
                         content_width, content_height)
        # The item that the keys lit, behind its label, as wide as the menu.
        lit === nothing || push!(elems, GraphicsRect(content_x, lit[1], content_width, lit[2];
                                                     color = p.highlighted_color, radius = 0))
        inset_width, inset_height = _get_inset_total(box)
        width, height = _compute_bar_extent(inset_width + content_width, inset_height + content_height,
                                            child_iomaps)
        append!(elems, items)
        # A menu is an overlay: capped by the window, never stretched to it.
        (width = _resolve_overlay(ctx, :x, 0, width), height = _resolve_overlay(ctx, :y, 0, height),
         elements = elems, child_iomaps = child_iomaps)
    end)
    WidgetChildrenIoMap(p, w, _reactive_canvas_cell(0, 0, build), Cell(@computation build[].child_iomaps),
                        geometry)
end

map_reference_forward(::WidgetMenuToGraphicsCanvas, iomap::WidgetChildrenIoMap, reference) = _map_child_forward(iomap, reference)

map_reference_backward(::WidgetMenuToGraphicsCanvas, iomap, reference) =
    _map_child_point(iomap, reference)

# A menu reads its items by the one reader of a container (`read_placed_children`).
# Its rules: it gives no press and no release to its items, so a menu item, which
# takes the focus, leaves the focus in the content; and its keys move its highlight
# when the item does not answer them (`read_gesture` below). An item gives no caret,
# by its own rule. On a menu bar, a move of the pointer also answers the open of the
# menu of the name at the point, in place of an open menu of the bar
# (`_read_menu_bar_move`), and a Left or a Right that comes by a route through a name
# opens the menu of the name beside it (`_read_menu_bar_arrow`).
function read_intent(p::WidgetMenuToGraphicsCanvas, recursion, change::Intent, iomap::WidgetChildrenIoMap)
    if change.route !== nothing
        moved = _read_menu_bar_arrow(iomap, change)
        moved === nothing || return Intent(change.gesture, moved)
    end
    change.route === nothing && change.operation === nothing && change.gesture isa Union{MouseDown, MouseUp} &&
        return read_child_intent(p, recursion, change, iomap, nothing)
    answer = read_placed_children(p, recursion, change, iomap, _get_element_children(iomap); annotate = false)
    (change.route === nothing && change.operation === nothing && change.gesture isa MouseMove) || return answer
    Intent(answer.gesture, join_move_answers(answer.operation, _read_menu_bar_move(iomap, change.gesture)),
           answer.description, answer.domain)
end

# A Left or a Right that comes to a menu bar by a route through one of its names,
# the name whose menu is open: the open of the menu of the next name to the right
# or to the left that has one, past the end round to the other end, below that
# name. The window manager sends the arrow there when the open menu does not answer
# it, because the open names its name as the opener. `nothing` for any other change.
function _read_menu_bar_arrow(iomap::WidgetChildrenIoMap, change::Intent)
    bar, key = iomap.input, change.gesture
    (bar.orientation === :horizontal && change.operation === nothing && key isa KeyDown &&
     key.key in (:left, :right) && key.modifiers == ModifierKeys()) || return nothing
    # The route names the item in two steps, the field `elements` and the element.
    # The window manager makes it fresh from the document, so each step evaluates.
    items = collect(bar.elements)
    node, route, current = bar, change.route, nothing
    while current === nothing && route isa ConcreteReference && node !== nothing
        node = unwrap_cell(evaluate_reference_step(get_reference_head(route), node))
        route = get_reference_tail(route)
        current = findfirst(item -> item === node, items)
        node isa Union{WidgetMenu, CellVector} || break
    end
    current === nothing && return nothing
    entries = getfield(iomap, :child_iomaps)[]::Vector
    for offset in 1:(length(items) - 1)
        item = items[mod1(current + (key.key === :right ? offset : -offset), length(items))]
        (item isa WidgetMenuItem && item.visible !== false && item.submenu !== nothing &&
         _menu_item_enabled(item)) || continue
        index = findfirst(entry -> get_iomap_input(last(entry)) === item, entries)
        index === nothing && continue
        item_iomap = last(entries[index])
        item_iomap isa WidgetMenuItemToGraphicsCanvasIoMap || continue
        (x, y) = get_child_frame_offset(entries[index])
        return shift_operation_position(_open_submenu_popup(item_iomap.projection, item.submenu, item_iomap), x, y)
    end
    nothing
end

# A move of the pointer onto a name of a menu bar that has a menu: the open of that
# menu below the name, in place of the menu of another name of the bar, as a
# `SwitchPopupOperation`. So while a menu of the bar is open, the menu follows the
# pointer along the bar, and with none open a move opens nothing. The mark of view
# state holds the switch, as it holds the open of a click. `nothing` for a vertical
# menu, and for a point on no enabled name that has a menu.
function _read_menu_bar_move(iomap::WidgetChildrenIoMap, evt::MouseMove)
    bar = iomap.input
    (bar.orientation === :horizontal && !_outside_widget(iomap, evt)) || return nothing
    for entry in Iterators.reverse(getfield(iomap, :child_iomaps)[]::Vector)
        point = _find_widget_child_point(entry, evt.x, evt.y)
        point === nothing && continue
        item_iomap = last(entry)
        item_iomap isa WidgetMenuItemToGraphicsCanvasIoMap || return nothing
        item = get_iomap_input(item_iomap)
        (item.visible !== false && item.submenu !== nothing && _menu_item_enabled(item)) || return nothing
        others = Any[element for element in bar.elements
                     if element isa WidgetMenuItem && element !== item && element.submenu !== nothing]
        isempty(others) && return nothing
        (x, y) = point
        opened = _open_submenu_popup(item_iomap.projection, item.submenu, item_iomap)
        return ReplaceViewStateOperation(
            SwitchPopupOperation(others, shift_operation_position(opened, evt.x - x, evt.y - y)))
    end
    nothing
end

read_gesture(p::WidgetMenuToGraphicsCanvas, iomap::WidgetChildrenIoMap, evt::KeyPress; answer = nothing) =
    read_placed_tab(p, iomap, evt, answer, _get_element_children(iomap); annotate = false)

# The keys of a menu move its highlight and choose its item.
read_gesture(::WidgetMenuToGraphicsCanvas, iomap::WidgetChildrenIoMap, evt::KeyDown;
             answer = nothing) = answer === nothing ? _read_menu_key(iomap.input, evt) : nothing

# The keys of a vertical menu: Down and Up light the next and the previous
# enabled item, Home and End the first and the last, and Return chooses the lit
# item as a click does. The light is view state of the menu.
function _read_menu_key(w::WidgetMenu, evt::KeyDown)
    (w.orientation === :vertical && evt.modifiers == ModifierKeys()) || return nothing
    choices = Int[index for (index, element) in enumerate(w.elements)
                  if element isa WidgetMenuItem && element.visible !== false &&
                     element.submenu === nothing && _menu_item_enabled(element)]
    isempty(choices) && return nothing
    current = findfirst(==(w.highlighted), choices)
    evt.key === :return && return current === nothing ? nothing : _make_menu_item_choice(w.elements[choices[current]])
    next = evt.key === :down ? (current === nothing ? 1 : min(current + 1, length(choices))) :
           evt.key === :up ? (current === nothing ? length(choices) : max(current - 1, 1)) :
           evt.key === :home ? 1 :
           evt.key === :end ? length(choices) : nothing
    next === nothing && return nothing
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(w, "highlighted", choices[next]))
end

# ── WidgetComposite ─────────────────────────────────────────────────────────

function print_document(p::WidgetCompositeToGraphicsCanvas, recursion, w::WidgetComposite,
                        ctx::PrinterContext)
    w.visible == false && return WidgetChildrenIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY)
    pos = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    # A composite renders widget children, embedded layout children (e.g. a
    # GridLayout form from ObjectToWidget) and a child in a `LayoutConstraint`;
    # each re-enters the recursion. Reconcile the filtered children by identity so
    # a structural edit reuses survivors.
    child_cells = make_reconciled_child_iomaps_cell(
        () -> Any[c for c in w.elements
                  if _is_composite_drawn(c)],
        (_, c) -> print_child(recursion, c, _make_composite_child_context(w, geometry, c, ctx)))
    # The natural extent of the children together, before the box around them. A
    # context with a minimum, as a slot that the composite fills gives, makes the
    # box at least that large, so a box of a `Fill` composite reaches the edges of
    # its slot.
    minimum_width = ctx isa PrinterContext ? ctx.minimum_width : nothing
    minimum_height = ctx isa PrinterContext ? ctx.minimum_height : nothing
    extent = Cell(@computation begin
        content_width, content_height = 0, 0
        for cim in child_cells[]
            ew, eh = get_graphics_size(cim.output)
            content_width = max(content_width, ew); content_height = max(content_height, eh)
        end
        minimum_width === nothing ||
            (content_width = max(content_width, Int(minimum_width[]) - _get_inset_total(geometry[])[1]))
        minimum_height === nothing ||
            (content_height = max(content_height, Int(minimum_height[]) - _get_inset_total(geometry[])[2]))
        (content_width, content_height)
    end)
    # The box around the children is a canvas of its own, so the list of the
    # composite reads only which children there are and keeps its wrappers when
    # something inside a child changes. The box reads the size of the children
    # only when it has something to draw: the size of a child reads every graphic
    # in it, and a transparent box would pay for that on every change inside.
    box = GraphicsCanvas(CellVector(@computation begin
        elems = Any[]
        insets, colors = geometry[], _get_box_colors(p, w)
        if _is_box_visible(insets, colors)
            content_width, content_height = extent[]
            _push_box_parts!(elems, insets, colors, content_width, content_height)
        end
        # The space at the right and at the bottom holds no child and no part of
        # the box, so a clear rect gives the composite its extent with the space.
        if insets.space != _NO_SPACE
            content_width, content_height = extent[]
            inset_width, inset_height = _get_inset_total(insets)
            push!(elems, GraphicsRect(0, 0, content_width + inset_width, content_height + inset_height;
                                      color = color_transparent))
        end
        elems
    end))
    # A composite in an exact range takes it, and cuts the children that reach
    # past it at its inner box: the outer extent and the reach of the children, or
    # `nothing` when they fit. The answer is plain data, so a change inside a child
    # that keeps the fit builds nothing.
    exact_width = ctx isa PrinterContext ? get_exact_width(ctx) : nothing
    exact_height = ctx isa PrinterContext ? get_exact_height(ctx) : nothing
    cut = Cell(@computation begin
        (exact_width === nothing && exact_height === nothing) && return nothing
        content_width, content_height = extent[]
        inset_width, inset_height = _get_inset_total(geometry[])
        width = exact_width === nothing ? content_width + inset_width : Int(exact_width[])
        height = exact_height === nothing ? content_height + inset_height : Int(exact_height[])
        (content_width + inset_width <= width && content_height + inset_height <= height) && return nothing
        (width, height, content_width, content_height)
    end)
    build = Cell(@computation begin
        content_x, content_y = _get_content_offset(geometry[])
        cims = child_cells[]
        child_iomaps = Any[(content_x, content_y, cim) for cim in cims]
        elems = Any[box]
        for cim in cims
            push!(elems, _make_canvas(content_x, content_y, Any[cim.output]))
        end
        reach = cut[]
        reach === nothing || _cut_content_at_box!(elems, 2, geometry[], reach...)
        (elements=elems, child_iomaps=child_iomaps)
    end)
    # The ring over the element the composite's selection names as a whole.
    ring = make_selection_ring(() -> begin
        entries = build[].child_iomaps
        i = find_whole_selected_index(w.selection, "elements")
        (i === nothing || !(1 <= i <= length(entries))) && return nothing
        (x, y, cim) = entries[i]
        _get_entry_box(x, y, cim)
    end, p.graphics_style)
    WidgetChildrenIoMap(p, w, _reactive_canvas_auto(_origin(pos)..., () -> vcat(build[].elements, Any[ring]);
                                                    stretch = ctx isa PrinterContext ? ctx : nothing),
                        Cell(@computation build[].child_iomaps), geometry)
end

# The context of a child of a composite. The children overlap, each at its own
# position, so the composite divides neither axis, and it gives each child on both
# axes the range of `make_cross_axis_context`: the policy is the
# `LayoutConstraint` that the child is, else the composite's `child_width` and
# `child_height`, else `Content`. The edge is the maximum of the composite's
# range less the insets of its shape `geometry`, a cell, and less the position of
# the child, so a child that fills ends at the edge of the composite, and a child
# that fits its content draws it up to there.
function _make_composite_child_context(w::WidgetComposite, geometry::Cell, child, ctx)
    ctx isa PrinterContext || return ctx
    position = () -> _get_placed_position(child)
    edge(maximum, inset, coordinate) = maximum === nothing ? nothing :
        Cell(@computation Int32(max(0, Int(maximum[]) - inset() - coordinate())))
    cctx = with_bounded_size(ctx;
        width = edge(ctx.maximum_width, () -> _get_inset_total(geometry[])[1], () -> position()[1]),
        height = edge(ctx.maximum_height, () -> _get_inset_total(geometry[])[2], () -> position()[2]))
    cctx = make_cross_axis_context(cctx, child, :x, w.child_width)
    make_cross_axis_context(cctx, child, :y, w.child_height)
end

# The position of a child placed by hand, `(x, y)`, through a `LayoutConstraint` or
# a `WidgetContextMenu`, which stand where their child stands; `(0, 0)` for a child
# with none.
_get_placed_position(child::LayoutConstraint) = _get_placed_position(child.child)
_get_placed_position(child::WidgetContextMenu) = _get_placed_position(child.child)
function _get_placed_position(child)
    hasfield(typeof(child), :position) || return (0, 0)
    position = child.position
    position isa Point2D ? (round(Int, position.x[]), round(Int, position.y[])) : (0, 0)
end

map_reference_forward(::WidgetCompositeToGraphicsCanvas, iomap::WidgetChildrenIoMap, reference) = _map_child_forward(iomap, reference)

map_reference_backward(::WidgetCompositeToGraphicsCanvas, iomap, reference) =
    _map_child_point(iomap, reference)

# A composite reads its children by the one reader of a container
# (`read_placed_children`), with the slot `i` of the child at `elements[i]`, and keeps
# its own rules: a pointer gesture off the composite answers nothing, and a press over
# no child goes to the first child that takes it (`_read_composite_own_press`). Tab
# walks its children (`read_gesture` below).
function read_intent(p::WidgetCompositeToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetChildrenIoMap)
    children = _get_composite_children(iomap)
    own = _read_composite_own_press(p, recursion, change, iomap, children)
    own === nothing || return own
    read_placed_children(p, recursion, change, iomap, children; annotate = false)
end

read_gesture(p::WidgetCompositeToGraphicsCanvas, iomap::WidgetChildrenIoMap, evt::KeyPress;
             answer = nothing) = read_placed_tab(p, iomap, evt, answer, _get_composite_children(iomap); annotate = false)

# The children of a composite: the slot `i` is its `i`-th drawn element, as its printer
# draws them (`_is_composite_drawn`).
function _get_composite_children(iomap)
    w = iomap.input
    w isa WidgetComposite ||
        return _get_widget_children(iomap, _get_composite_slot_steps, (path, n) -> _find_slot_or_nothing(_get_elements_slot(path, n)))
    _get_widget_children(iomap, slot -> _get_composite_element_steps(w, slot),
                         (path, n) -> _find_composite_element_slot(w, path, n))
end

# Whether a composite draws `element`: a widget, a layout and a child in a
# `LayoutConstraint` re-enter the recursion, and any other element is not drawn.
_is_composite_drawn(element) = element isa WidgetDocument || element isa LayoutDocument || element isa LayoutConstraint

# The steps `elements[i]` to the drawn element at `slot` of a composite.
function _get_composite_element_steps(w::WidgetComposite, slot::Int)
    index = findall(_is_composite_drawn, collect(w.elements))[slot]
    (FieldReferenceStep("elements"), RangeReferenceStep(index - 1, index))
end

# The slot of the drawn element that a path `elements[i].<rest>` goes into, or `nothing`.
function _find_composite_element_slot(w::WidgetComposite, path, n::Int)
    elements = collect(w.elements)
    index = _get_elements_slot(path, length(elements))
    (index == 0 || !_is_composite_drawn(elements[index])) && return nothing
    slot = count(_is_composite_drawn, elements[1:index])
    slot <= n ? slot : nothing
end

_find_slot_or_nothing(slot::Int) = slot == 0 ? nothing : slot

# The rules of a composite and of a split pane before their children: a pointer
# gesture off the container answers nothing, and a press over no child goes to each
# child in turn, and the first child that answers takes it
# (`_read_unhit_composite_press`). `nothing` when neither rule answers, so the
# children read the change.
function _read_composite_own_press(p, recursion, change::Intent, iomap, children::PlacedChildren)
    gesture = change.gesture
    (change.route === nothing && change.operation === nothing && _positioned_event(gesture) &&
     !(gesture isa MouseMove)) || return nothing
    _outside_widget(iomap, gesture) && return Intent(gesture, nothing)
    (gesture isa MouseDown && children.find_at(Int(gesture.x), Int(gesture.y)) === nothing) || return nothing
    _read_unhit_composite_press(p, recursion, change, iomap, getfield(iomap, :child_iomaps)[]::Vector;
                                get_steps = children.get_steps)
end

# The slot of the topmost child of the composite that drew at the point `(x, y)`
# (the one drawn last), the child that the point maps to; 0 when no child did.
function _find_composite_slot_at(child_iomaps::Vector, x::Int, y::Int)
    for i in reverse(eachindex(child_iomaps))
        _find_widget_child_point(child_iomaps[i], x, y) === nothing || return i
    end
    0
end

# The answer of a container to `change`, a pointer gesture, which it gives to the
# topmost child of `entries` that drew at the point, at the point in the frame of the
# child (`read_entry_child`). `get_steps(slot)` gives the steps from the input of the
# container to the child at `slot`. With no child at the point, only the rules of the
# container answer.
function _read_widget_child_at(p, recursion, change::Intent, iomap, entries::Vector, get_steps)
    gesture = change.gesture
    slot = _find_composite_slot_at(entries, gesture.x, gesture.y)
    slot == 0 && return read_child_intent(p, recursion, change, iomap, nothing)
    read_entry_child(p, recursion, change, iomap, entries[slot], get_steps(slot))
end

# The steps `elements[i]` to the child at `slot` of a container that lays out only
# its widget elements, so that its child at `slot` is its widget element at `slot`.
function _get_widget_element_steps(elements, slot::Int)
    index = findall(item -> item isa WidgetDocument, collect(elements))[slot]
    (FieldReferenceStep("elements"), RangeReferenceStep(index - 1, index))
end

# The steps to the one child of a container that holds it in its field `content`.
_get_content_steps(_) = (FieldReferenceStep("content"),)

# A press over no child goes to each child in turn, in its own frame, and the
# first child that answers takes it: a split pane draws its divider in the gap
# between its slots, which is no hit, and the press there must still grab it. The
# rest of a drag comes by the path of the part whose drag is on.
function _read_unhit_composite_press(p, recursion, change::Intent, iomap, child_iomaps::Vector;
                                     get_steps = _get_composite_slot_steps)
    for (i, entry) in enumerate(child_iomaps)
        entry === nothing && continue
        last(entry).output isa GraphicsCanvas || continue
        inner = read_routed_entry_child(recursion, change, last(entry); entries = (entry,))
        inner.operation isa Operation || continue
        return read_child_intent(p, recursion, change, iomap, last(entry), get_steps(i);
                                 read_child = (_...) -> inner)
    end
    nothing
end

# The slot `i` of a path that begins `elements[i]`, or 0.
function _get_elements_slot(path, n::Int)
    path isa ConcreteReference || return 0
    (path.head isa FieldReferenceStep && path.head.name == "elements") || return 0
    t = path.tail
    (t isa ConcreteReference && t.head isa RangeReferenceStep) || return 0
    slot = t.head.start + 1
    1 <= slot <= n ? slot : 0
end

# The steps from a composite to the child in slot `slot`.
_get_composite_slot_steps(slot::Int) =
    (FieldReferenceStep("elements"), RangeReferenceStep(slot - 1, slot))

# The focus walk (`get_first_focusable_path`, `get_last_focusable_path`) lives in
# `FocusModule`, which names no widget type, and the one Tab rule of a container
# (`read_placed_tab`) uses it. `WidgetModule` answers its `is_focusable_document` trait
# for `FocusableWidget`.

# ── WidgetShell ─────────────────────────────────────────────────────────────

function print_document(p::WidgetShellToGraphicsCanvas, recursion, w::WidgetShell,
                        ctx::PrinterContext)
    w.visible == false && return WidgetChildrenIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY)
    # The shell is the frame of a window: it reaches the edges of its slot, takes
    # no space around it, and offers 0 to everything that it holds.
    geometry = _make_box_geometry_cell(p, w, _NO_SPACE)
    # The shell's extent on an axis is its own `size` when it has one, else the
    # space its parent offered, and it has none on an axis where it has neither
    # (`layout-rules.md` §3). A window offers its size, so the shell of a window
    # fills it and follows it when it resizes, with no number of its own.
    authored = getfield(w, :size)[] isa Point2D
    has_width = authored || get_exact_width(ctx) !== nothing
    has_height = authored || get_exact_height(ctx) !== nothing
    outer_width = Cell(@computation begin
        sz = getfield(w, :size)[]
        sz isa Point2D ? Int(sz.x[]) : Int(get_exact_width(ctx)[])
    end)
    outer_height = Cell(@computation begin
        sz = getfield(w, :size)[]
        sz isa Point2D ? Int(sz.y[]) : Int(get_exact_height(ctx)[])
    end)
    # The room inside the shell, across, less its insets.
    avail_w_cell = Cell(@computation begin
        tx, _ = _get_inset_total(geometry[])
        max(0, outer_width[] - tx)
    end)
    # A band spans the shell and is as tall as what it holds, so it is offered
    # the width and no height. An item of a band that is offered the window's
    # height draws as tall as the window.
    band_ctx = with_exact_size(ctx; width = has_width ? avail_w_cell : nothing,
                                    height = nothing)
    # **A window with both bands draws them on one row**, the menu bar at the left
    # and the toolbar after it, so the chrome takes one band's height and not two.
    # The menu bar is as wide as its names, and the toolbar takes the rest of the
    # row; both paint the surface of the chrome, so the row reads as one band. A
    # window with one band draws that band across the row, as it did.
    merged = w.menu_bar isa WidgetDocument && w.toolbar isa WidgetDocument
    menu_ctx = merged ? with_exact_size(ctx; width = nothing, height = nothing) : band_ctx
    # Each named slot is reconciled by its field value and forced only in the
    # branch that renders it (a nil slot never re-projects). Each slot's reference
    # is extended into its field, so a reference inside a slot names the shell's
    # field and forward-maps back through the shell.
    mb_cell = make_reconciled_child_iomap_cell(() -> w.menu_bar,
        c -> print_child(recursion, c, make_child_context(menu_ctx, FieldReferenceStep("menu_bar"))))
    # The toolbar of a merged row takes the width that the menu bar leaves. The menu
    # bar does not read the toolbar, so this closes no cycle.
    tool_ctx = merged && has_width ?
        with_exact_size(ctx; width = Cell(@computation max(0, Int(avail_w_cell[]) -
                                                              _shell_band_width(mb_cell[]) -
                                                              p.band_item_gap)),
                             height = nothing) : band_ctx
    tb_cell = make_reconciled_child_iomap_cell(() -> w.toolbar,
        c -> print_child(recursion, c, make_child_context(tool_ctx, FieldReferenceStep("toolbar"))))
    sb_cell = make_reconciled_child_iomap_cell(() -> w.status_bar,
        c -> print_child(recursion, c, make_child_context(band_ctx, FieldReferenceStep("status_bar"))))
    tt_cell = make_reconciled_child_iomap_cell(() -> w.overlay,
        c -> print_child(recursion, c, make_child_context(_with_no_space(ctx), FieldReferenceStep("overlay"))))
    # A line under the menu bar and the toolbar and above the status bar takes
    # its width of height, as a splitter takes its width.
    line = max(1, Int(p.band_line_stroke.width))
    # Where the bands sit, from the height each one draws. A band's height comes
    # from what it holds, never from the shell, so reading it closes no cycle.
    bands = Cell(@computation begin
        cox, coy = _get_content_offset(geometry[])
        menu_height = w.menu_bar isa WidgetDocument ? _shell_band_height(mb_cell[]) : 0
        tool_height = w.toolbar isa WidgetDocument ? _shell_band_height(tb_cell[]) : 0
        # On one row the row is as tall as the taller band, and the menu bar takes no
        # height of its own; the line under the row belongs to the toolbar.
        row_h = merged ? max(menu_height, tool_height) : tool_height
        menu_h = (!merged && w.menu_bar isa WidgetDocument) ? menu_height + line : 0
        tool_h = w.toolbar isa WidgetDocument ? row_h + p.band_gap + line : 0
        status_h = w.status_bar isa WidgetDocument ? _shell_band_height(sb_cell[]) + line : 0
        (cox=cox, coy=coy, menu_h=menu_h, tool_h=tool_h, row_h=row_h,
         menu_height=menu_height, tool_height=tool_height,
         menu_width = merged ? _shell_band_width(mb_cell[]) : 0,
         content_y=coy + menu_h + tool_h, status_h=status_h)
    end)
    # The room inside the shell, down, less its insets and the bands above and
    # below the content.
    avail_h_cell = Cell(@computation begin
        _, ty = _get_inset_total(geometry[])
        b = bands[]
        max(0, outer_height[] - ty - (b.content_y - b.coy) - b.status_h)
    end)
    # The content is offered that room on each axis where the shell has an
    # extent, and nothing where it has none: then it takes its own extent, and
    # a shell never offers 0.
    content_ctx = with_exact_size(ctx; width = has_width ? avail_w_cell : nothing,
                                       height = has_height ? avail_h_cell : nothing)
    content_cell = make_reconciled_child_iomap_cell(() -> w.content,
        c -> print_child(recursion, c, make_child_context(content_ctx, FieldReferenceStep("content"))))
    # The top of each band. The content hangs under the toolbar, and the status bar
    # runs along the bottom edge when the shell has a height, and under the content
    # when it has none, so a shell that hugs its content still shows it.
    places = Cell(@computation begin
        b = bands[]
        # On one row each band is centred on the height of the row, so a short menu
        # bar sits in the middle of a taller toolbar and not at its top.
        menu_y = merged ? b.coy + (b.row_h - b.menu_height) ÷ 2 : b.coy
        tool_y = merged ? b.coy + (b.row_h - b.tool_height) ÷ 2 : b.coy + b.menu_h
        content_y = b.content_y
        content_bottom = content_y
        w.content !== nothing && !has_height && (content_bottom += _shell_band_height(content_cell[]))
        _, ty = _get_inset_total(geometry[])
        status_y = has_height ? b.coy + outer_height[] - ty - b.status_h : content_bottom
        (menu_bar = menu_y, toolbar = tool_y, content = content_y,
         status_bar = status_y + (w.status_bar isa WidgetDocument ? line : 0),
         menu_line = merged ? content_y - line : b.coy + b.menu_h - line,
         tool_line = content_y - line, status_line = status_y)
    end)
    # The bands the shell draws, each with the iomap it holds and the cell of its top.
    # Which bands there are depends on the fields of the shell and not on how tall
    # a band is, so a status line that changes its text rebuilds nothing here:
    # each band keeps its wrapper, and the top of a band is a cell of its own. A
    # band that keeps its place is then not painted again.
    slots = Cell(@computation begin
        out = Any[]
        w.menu_bar isa WidgetDocument && push!(out, (:menu_bar, mb_cell[]))
        w.toolbar isa WidgetDocument && push!(out, (:toolbar, tb_cell[]))
        # Any content, not only a widget: the recursion decides how it renders, so
        # a shell frames a domain document the same way a tab of a
        # WidgetTabbedPane holds one. An absent content is the only empty case.
        w.content !== nothing && push!(out, (:content, content_cell[]))
        w.status_bar isa WidgetDocument && push!(out, (:status_bar, sb_cell[]))
        w.overlay isa WidgetDocument && push!(out, (:overlay, tt_cell[]))
        out
    end)
    # The toolbar of a merged row starts where the menu bar ends; every other band
    # starts at the content edge of the shell.
    get_band_left(name) =
        name === :overlay ? 0 :
        (name === :toolbar && merged) ?
            _get_content_offset(geometry[])[1] + bands[].menu_width + p.band_item_gap :
        _get_content_offset(geometry[])[1]
    get_band_top(name) = name === :overlay ? 0 : getproperty(places[], name)
    build = Cell(@computation begin
        elems = Any[]
        if has_width && has_height
            box = geometry[]
            inset_width, inset_height = _get_inset_total(box)
            content_width = max(0, Int(outer_width[]) - inset_width)
            content_height = max(0, Int(outer_height[]) - inset_height)
            _push_box_parts!(elems, box, _get_box_colors(p, w), content_width, content_height)
        end
        line_width = has_width ? Int(outer_width[]) :
            maximum((Int(cim.output.w[]) for (_, cim) in slots[] if cim.output isa GraphicsCanvas); init = 0)
        # The surface of the chrome, behind every band above the content. A band
        # paints no surface of its own — a toolbar inside a document is no chrome —
        # so the shell carries it, and a band shorter than its row still reads as a
        # band across the window.
        chrome_height = bands[].content_y - bands[].coy - line
        chrome_height > 0 && push!(elems, GraphicsRect(0, bands[].coy, line_width, chrome_height;
                                                       color = p.band_color))
        for (field, line_name) in ((:menu_bar, :menu_line), (:toolbar, :tool_line), (:status_bar, :status_line))
            # On one row the two bands share the line under the row, which the
            # toolbar draws.
            field === :menu_bar && merged && continue
            getproperty(w, field) isa WidgetDocument &&
                push!(elems, GraphicsRect(0, getproperty(places[], line_name), line_width, line;
                                          color = p.band_line_stroke.color))
        end
        for (name, cim) in slots[]
            push!(elems, _make_canvas(get_band_left(name), Cell(@computation Int32(get_band_top(name))),
                                      Any[cim.output]))
            # The shell gives its content a slot on each axis where it has a size,
            # and cuts the content there.
            if name === :content && (has_width || has_height) && cim.output isa GraphicsCanvas
                content_width, content_height = Int(cim.output.w[]), Int(cim.output.h[])
                _cut_elements!(elems, length(elems), get_band_left(name), Int(get_band_top(name)),
                               has_width ? Int(avail_w_cell[]) : content_width,
                               has_height ? Int(avail_h_cell[]) : content_height, content_width, content_height)
            end
        end
        elems
    end)
    child_iomaps = Cell(@computation Any[(get_band_left(name), get_band_top(name), cim) for (name, cim) in slots[]])
    # The shell takes its size or its slot on each axis by itself, else what it
    # holds, raised to the minimum of its range.
    WidgetChildrenIoMap(p, w, _reactive_canvas_auto(0, 0, () -> build[];
                                                    stretch = ctx isa PrinterContext ? ctx : nothing,
                                                    width = has_width ? outer_width : nothing,
                                                    height = has_height ? outer_height : nothing),
                        child_iomaps, geometry)
end

# How tall a band's printed output is.
_shell_band_height(cim) = cim.output isa GraphicsCanvas ? Int(cim.output.h[]) : 0

# How wide a band's printed output is.
_shell_band_width(cim) = cim.output isa GraphicsCanvas ? Int(cim.output.w[]) : 0

# A shell renders several field-addressed children (`menu_bar`, `toolbar`,
# `status_bar`, `content`, `overlay`), each wrapped at its band offset. Descend the leading
# field step to the matching child (found by identity, since the bands are
# positional/conditional) and shift a coordinate image by that placement; paths
# and unknown fields pass through with no image, and the menu-bar path maps an
# entry of the bar to its position (Step 4c).
_shell_field(w, name) =
    name == "menu_bar" ? w.menu_bar :
    name == "toolbar"  ? w.toolbar  :
    name == "status_bar" ? w.status_bar :
    name == "content"  ? w.content  :
    name == "overlay"  ? w.overlay  : nothing

map_reference_forward(::WidgetShellToGraphicsCanvas, iomap::WidgetChildrenIoMap, reference) = _map_child_forward(iomap, reference)

map_reference_forward(::WidgetShellToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

# A shell reads its bands and its content by the one reader of a container
# (`read_placed_children`), and the answer comes back rooted at the field of the
# child. A key and an operation go to the band that the selection names, and to the
# content when the selection is in no band. Its global shortcuts are a rule of the
# shell (`read_gesture` below). A change with a route goes to the part of the shell
# that its route names (`_read_shell_route`).
function read_intent(p::WidgetShellToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetChildrenIoMap)
    change.route === nothing || return _read_shell_route(recursion, change, iomap)
    gesture = change.gesture
    shell = iomap.input
    children = _get_shell_children(iomap)
    if !(change.operation === nothing && _positioned_event(gesture)) &&
       children.find_slot(getfield(shell, :selection)[]) === nothing
        entries = getfield(iomap, :child_iomaps)[]::Vector
        slot = findfirst(entry -> entry !== nothing && get_iomap_input(last(entry)) === shell.content, entries)
        slot === nothing && return read_child_intent(p, recursion, change, iomap, nothing)
        return read_child_intent(p, recursion, change, iomap, last(entries[slot]), (FieldReferenceStep("content"),))
    end
    read_placed_children(p, recursion, change, iomap, children; annotate = false)
end

read_gesture(p::WidgetShellToGraphicsCanvas, iomap::WidgetChildrenIoMap, evt::KeyPress; answer = nothing) =
    read_placed_tab(p, iomap, evt, answer, _get_shell_children(iomap); annotate = false)

# The children of a shell: its bands and its content, in the order that it draws them.
_get_shell_children(iomap) =
    _get_entry_children(iomap, slot -> _get_shell_entry_steps(iomap.input, getfield(iomap, :child_iomaps)[][slot]))


# The rule of a shell: a key down that matches the shortcut of an enabled command of
# its menu bar or toolbar fires the command, over the answer of the focused child, so
# Ctrl+S works whatever widget is selected.
function read_gesture(p::WidgetShellToGraphicsCanvas, iomap::WidgetChildrenIoMap, evt::KeyDown;
                      answer = nothing)
    for action in _shell_shortcut_actions(iomap.input)
        matches_action_shortcut(action, evt) && return InvokeActionOperation(action)
    end
    invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, evt; answer)
end

# The steps to the child of a shell that `entry` holds: the field of the shell whose
# value is the input of the child.
function _get_shell_entry_steps(shell, entry)
    band = get_iomap_input(last(entry))
    for name in ("menu_bar", "toolbar", "content", "status_bar", "overlay")
        _shell_field(shell, name) === band && return (FieldReferenceStep(name),)
    end
    (FieldReferenceStep("content"),)
end

# A change with a route goes to the part of the shell that its route names, found as
# the forward mapper finds it, with the point of a pointer gesture in the frame of
# that band. A command that no part of the band does goes to the shell itself, at
# the route, as a command reaches each document that its route passes.
function _read_shell_route(recursion, change::Intent, iomap::WidgetChildrenIoMap)
    answer = _read_shell_band_route(recursion, change, iomap)
    answer isa Operation && return Intent(change.gesture, answer)
    command = change.operation === nothing && change.gesture isa Command ? change.gesture : nothing
    command === nothing && return Intent(change.gesture, nothing)
    Intent(change.gesture, read_gesture(iomap.input, command; place = change.route))
end

function _read_shell_band_route(recursion, change::Intent, iomap::WidgetChildrenIoMap)
    head = change.route isa ConcreteReference ? get_reference_head(change.route) : nothing
    head isa FieldReferenceStep || return nothing
    target = _shell_field(iomap.input, head.name)
    target === nothing && return nothing
    for entry in getfield(iomap, :child_iomaps)[]::Vector
        entry === nothing && continue
        (_, _, cim) = entry
        cim.input === target || continue
        inner = read_routed_entry_child(recursion, follow_intent_route(change, head), cim;
                                        entries = (entry,))
        return reroot_operation(inner.operation, (head,))
    end
    nothing
end

# ── Routes through a container ─────────────────────────────────────────────
#
# A change with a route goes on to the child the route names, and comes back
# rerooted by the steps it took, as the answer to a gesture does. The kernel's
# default reader does this for every container whose IoMap names its children
# (`get_child_iomaps`, `read_routed_child`): a `WidgetChildrenIoMap` does, and a
# container with an IoMap of its own says what it holds, next to that IoMap. The
# shell keeps its own reader, because its route names a band of the shell.

# The IoMaps among `entries`: an IoMap, a tuple whose last member is one (a place
# and the IoMap of what is there), or nothing.
function _collect_child_iomaps(entries...)
    found = Any[]
    for entry in entries
        entry isa Tuple && !isempty(entry) && (entry = last(entry))
        entry isa IoMap && push!(found, entry)
    end
    found
end

# The shell wraps a single child widget as its `.content` field. A path
# coming up from the child's reader lives at `.content.<rest>` in the
# shell's input domain.
function map_reference_backward(p::WidgetShellToGraphicsCanvas, iomap::WidgetChildrenIoMap, reference)
    reference === nothing && return nothing
    find_reference_point(reference) === nothing || return _map_child_point(iomap, reference)
    ConcreteReference(FieldReferenceStep("content"), reference)
end

# Collect the shared `Action`s that carry a keyboard shortcut, reachable from a
# shell's `menu_bar` + `toolbar` (recursing submenus). The menu *is* the shortcut
# registry, so there is no separate list to keep in sync (Stage 4).
function _collect_command_actions!(acc::Vector{Action}, w)
    # Every control now carries an `Action`, but only a SHARED one ever declares
    # a shortcut — a sugar-folded action is built without one — so the filter
    # below collects exactly the same set it did when it read `command`.
    if w isa WidgetMenuItem
        c = w.action; c.shortcut !== nothing && push!(acc, c)
        sm = w.submenu; sm isa WidgetMenu && _collect_command_actions!(acc, sm)
    elseif w isa WidgetButton || w isa WidgetToolbarItem
        c = w.action; c.shortcut !== nothing && push!(acc, c)
    elseif w isa WidgetMenu || w isa WidgetToolbar
        for e in w.elements
            e isa WidgetDocument && _collect_command_actions!(acc, e)
        end
    end
    acc
end

function _shell_shortcut_actions(w::WidgetShell)
    acc = Action[]
    mb = w.menu_bar; mb isa WidgetDocument && _collect_command_actions!(acc, mb)
    tb = w.toolbar;  tb isa WidgetDocument && _collect_command_actions!(acc, tb)
    acc
end

# ── WidgetTitlePane ─────────────────────────────────────────────────────────

function print_document(p::WidgetTitlePaneToGraphicsCanvas, recursion, w::WidgetTitlePane,
                        ctx::PrinterContext)
    w.visible == false && return WidgetChildrenIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    content_ctx = _get_title_pane_content_context(p, w, geometry, ctx)
    content_cell = make_reconciled_child_iomap_cell(() -> w.content, c -> print_child(recursion, c, content_ctx))
    build = Cell(@computation begin
        box = geometry[]
        content_x, content_y0 = _get_content_offset(box)
        title_text = _get_part_text(w, :title_text, p.title_text)
        body_text = _get_part_text(w, :body_text, p.body_text)
        title = string(w.title)
        tw, th = _text_size(p.measure, title_text.font, title)
        content_y = content_y0 + th + p.title_gap
        content = w.content
        body_elems = Any[]
        child_iomaps = Any[]
        cw, ch = 0, 0
        if content isa Document
            cim = content_cell[]
            inner = cim.output
            iw, ih = inner isa GraphicsCanvas ? (Int(inner.w[]), Int(inner.h[])) : (0, 0)
            cw, ch = iw, ih
            push!(child_iomaps, (content_x, content_y, cim))
            push!(body_elems, _make_canvas(content_x, content_y, Any[inner]))
        elseif content isa AbstractString
            cw, ch = _text_size(p.measure, body_text.font, content)
            _push_text!(body_elems, p.measure, body_text.font, content, content_x, content_y, body_text.color)
        end
        # The pane takes its slot, and with no slot the title and the content.
        inset_width, inset_height = _get_inset_total(box)
        outer_width = _resolve_width(ctx, 0, max(tw, cw) + inset_width)
        outer_height = _resolve_height(ctx, 0, (content_y - content_y0) + ch + inset_height)
        box_content_width = outer_width - inset_width
        elems = Any[]
        _push_box_parts!(elems, box, _get_box_colors(p, w), box_content_width,
                         outer_height - inset_height)
        title_bar_color = _get_part_color(w, :title_bar_color, p.title_bar_color)
        first_content = length(elems) + 1
        _push_panel!(elems, content_x, content_y0, box_content_width, th; fill = title_bar_color)
        # Card-like: bold title, body in the content style.
        _push_text!(elems, p.measure, title_text.font, title, content_x, content_y0, title_text.color)
        append!(elems, body_elems)
        _cut_content_at_box!(elems, first_content, box, outer_width, outer_height, max(tw, cw),
                             (content_y - content_y0) + ch)
        (width=outer_width, height=outer_height, elements=elems, child_iomaps=child_iomaps)
    end)
    WidgetChildrenIoMap(p, w, _reactive_canvas_cell(0, 0, build), Cell(@computation build[].child_iomaps),
                        geometry)
end

# The range of the content: the range of the pane less the insets of its shape
# `geometry`, a cell, and less the title bar and its gap on the height, in the same
# state, so a slot stays a slot and an edge stays an edge (§3 of layout-rules.md).
function _get_title_pane_content_context(p::WidgetTitlePaneToGraphicsCanvas, w::WidgetTitlePane,
                                         geometry::Cell, ctx)
    ctx === nothing && return nothing
    inset_width = Cell(@computation _get_inset_total(geometry[])[1])
    above = Cell(@computation begin
        title_text = _get_part_text(w, :title_text, p.title_text)
        _get_inset_total(geometry[])[2] + _text_size(p.measure, title_text.font, string(w.title))[2] + p.title_gap
    end)
    with_inner_size(ctx; width = inset_width, height = above)
end

map_reference_forward(::WidgetTitlePaneToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

map_reference_backward(::WidgetTitlePaneToGraphicsCanvas, iomap, reference) =
    _map_child_point(iomap, reference)

# A title pane reads its content by the one reader of a container
# (`read_placed_children`).
read_intent(p::WidgetTitlePaneToGraphicsCanvas, recursion, change::Intent, iomap::WidgetChildrenIoMap) =
    read_placed_children(p, recursion, change, iomap, _get_entry_children(iomap, _get_content_steps); annotate = false)

read_gesture(p::WidgetTitlePaneToGraphicsCanvas, iomap::WidgetChildrenIoMap, evt::KeyPress; answer = nothing) =
    read_placed_tab(p, iomap, evt, answer, _get_entry_children(iomap, _get_content_steps); annotate = false)

# ── WidgetSplitPane ─────────────────────────────────────────────────────────

# Peek through a transparent LayoutConstraint wrapper to the underlying
# widget; split-pane treats the wrapper as opaque for layout policy but
# projects the wrapped child directly so the wrapper's own projection is
# not required to be registered in the dispatcher.
_split_inner(elem) = elem isa LayoutConstraint ? elem.child : elem

# Wrap a child canvas at the (x, y) given by two cells — same shape used
# by the layout projections; local copy here to avoid a circular import
# from LayoutToGraphics into this module.
# A split's slot. The split hands the child a main-axis extent it computed, so it
# clips that axis to what it handed out (§3b of layout-rules.md) — otherwise a
# child too big for its slot draws across its neighbour and past the splitter.
# The cross axis is clipped only when the split was offered one; an axis it
# withholds has nothing to clip against.
function _wrap_child_canvas(child::GraphicsCanvas, x_cell::Cell, y_cell::Cell,
                            w::Int, h::Int)
    GraphicsViewport(x_cell, y_cell, Cell(Int32(max(0, w))), Cell(Int32(max(0, h))),
                     Cell(GraphicsCanvas(Cell(Int32(0)), Cell(Int32(0)),
                                         Cell(Int32(0)), Cell(Int32(0)),
                                         CellVector(Cell[Cell(child)]),
                                         layout_none, true, Cell(nothing))),
                     Cell(affine_identity),
                     Cell(nothing))
end

"""
Per-slot intrinsic main-axis extent: the `LayoutConstraint`'s preferred when
there is one, else the `sizes` vector, else nothing. A slot nobody sized and
nobody weighted takes no room.
"""
function _split_intrinsic(elem, sizes, i::Int, axis::Symbol)
    intrinsic = (!isempty(sizes) && i <= length(sizes)) ? Int(sizes[i]) : 0
    layout_preferred(elem, axis, intrinsic)
end

# Whether a slot takes the extent of its content on the main axis: the child is
# wrapped in a `LayoutConstraint` that says `Content` there, a policy that writes
# no preferred extent and an explicit weight of 0. A bare child, and a constraint
# that writes no weight, are not such a slot: with no size and no weight a slot
# takes no room when the split has an extent to divide.
function _is_split_content_slot(elem, axis::Symbol)
    elem isa LayoutConstraint || return false
    preferred = axis === :x ? elem.preferred_width : elem.preferred_height
    weight = axis === :x ? elem.weight_width : elem.weight_height
    preferred === nothing && weight !== nothing && iszero(weight)
end

# Whether a slot takes the extent of its content on the main axis up to its share:
# the child is wrapped in a `LayoutConstraint` that writes no preferred extent there
# and a weight above 0, as `height = Content, weight_height = 1.0` does. When the
# split has an extent to divide, the slot is offered its share as an edge, and the
# open slots that take no content share what it leaves. A drag pins it as it pins
# any other slot.
function _is_split_share_slot(elem, axis::Symbol)
    elem isa LayoutConstraint || return false
    preferred = axis === :x ? elem.preferred_width : elem.preferred_height
    weight = axis === :x ? elem.weight_width : elem.weight_height
    preferred === nothing && weight !== nothing && weight > 0
end

# The extent that the child of a content slot draws on the main axis, within the
# minimum and the maximum of the slot.
function _get_split_content_extent(elem, cim, axis::Symbol)
    out = cim.output
    drawn = out isa GraphicsCanvas ? Int(axis === :x ? out.w[] : out.h[]) : 0
    clamp(drawn, layout_min(elem, axis, drawn), layout_max(elem, axis, drawn))
end

# The slot list a split lays out: `Document` children, each optionally wrapped in a
# `LayoutConstraint` (transparent for projection, consulted for sizing policy).
function _split_valid_elements(w::WidgetSplitPane)
    result = Any[]
    for i in 1:length(w.elements)
        elem = w.elements[i]
        (elem isa LayoutConstraint || elem isa Document) && push!(result, elem)
    end
    result
end

# Whether each slot is open. A slot whose maximum extent on the main axis is 0 is
# closed: it takes no extent, it draws nothing, and no splitter stands on either
# side of it. So a split hides a slot and keeps the IoMap of what it shows. The
# maximum is read in the cells of the allocation and of the drawing, never in the
# slot list, so a slot that closes or opens prints no child again.
_get_split_open_slots(elements::Vector, axis::Symbol) =
    Bool[layout_max(element, axis, 0) > 0 for element in elements]

# Whether a splitter stands after slot `i`: both slots beside it are open.
_has_split_gap(open::Vector{Bool}, i::Int) = i < length(open) && open[i] && open[i + 1]

# Every per-slot cell, child IoMap and canvas child below is built for the slot
# count it saw, so a slot **added or removed** can not be threaded through the ones
# already standing. `_split_build` is therefore run inside a cell that reads the
# slot list: adding a pane re-derives the layout, and everything that reads the
# output — the canvas, the child IoMaps the reader routes through — follows.
#
# A slot change re-prints the children. Reusing their IoMaps across it would mean
# building each child's context *before* the allocation that context depends on,
# which is the cycle the forward-declared `alloc_cell` below already threads once;
# a second pass through it would have to run inside the very cell it feeds.
function print_document(p::WidgetSplitPaneToGraphicsCanvas, recursion, w::WidgetSplitPane,
                        ctx::PrinterContext)
    w.visible == false && return WidgetChildrenIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY)
    # A split pane is a part of the frame: its dividers reach the edges of its
    # slot, so it takes no space around it.
    geometry = _make_box_geometry_cell(p, w, _NO_SPACE)
    build = Cell(@computation _split_build(p, recursion, w, geometry[], ctx))
    WidgetChildrenIoMap(p, w, Cell(@computation build[].canvas),
                        Cell(@computation build[].child_iomaps), geometry)
end

function _split_build(p::WidgetSplitPaneToGraphicsCanvas, recursion, w::WidgetSplitPane, box::BoxGeometry,
                      ctx)
    colors = _get_box_colors(p, w)
    cox, coy = _get_content_offset(box)
    orientation = w.orientation::Symbol
    main_axis = orientation === :horizontal ? :x : :y
    splitter_stroke = _get_part_stroke(w, :splitter_stroke, p.splitter_stroke)
    splitter_thickness = max(1, Int(splitter_stroke.width))
    splitter_color = splitter_stroke.color

    # Reading the slot list here is what makes the enclosing cell re-derive when a
    # slot is added or removed.
    valid_elems = _split_valid_elements(w)
    n = length(valid_elems)
    n == 0 && return (canvas = _make_canvas(0, 0, Any[]), child_iomaps = Any[])

    # The offer covers the pane's whole box, and the slots live inside its inset.
    # Allocating the full offer and then placing the first child at `cox` made the
    # pane overhang its own offer by exactly the inset, on both axes.
    inset_x, inset_y = _get_inset_total(box)
    outer_avail_w = get_exact_width(ctx)
    outer_avail_h = get_exact_height(ctx)
    avail_w = outer_avail_w === nothing ? nothing :
              Cell(@computation Int32(max(0, Int(outer_avail_w[]) - inset_x)))
    avail_h = outer_avail_h === nothing ? nothing :
              Cell(@computation Int32(max(0, Int(outer_avail_h[]) - inset_y)))
    avail_main = main_axis === :x ? avail_w : avail_h
    avail_cross = main_axis === :x ? avail_h : avail_w

    # Per-slot main-axis size (Cell). When the parent gave us an allocation
    # on the main axis, the slot is the per-child share of that allocation;
    # otherwise the slot falls back to each child's intrinsic preferred
    # extent. Built up-front so we can seed it into each child's available
    # size before recursion — without it the child (typically a scroll
    # pane) has no way to size its viewport to its slot.
    # The allocation is a forward-declared *reactive* cell: slot cells read it now
    # (before it has a value) and the real allocation thunk is installed via
    # `set_cell_computation!` once intrinsic sizes are readable (below). Reading it before then
    # yields `nothing` → a transient 0 slot; `set_cell_computation!` invalidates the slot cells so
    # they recompute with the real allocation. (A plain `Ref` was not reactive, so
    # a slot forced early — e.g. by a follow-end scroll pane measuring its
    # word-wrapped content — both crashed and could cache a stale size.)
    alloc_cell = Cell(nothing)
    # Whether each slot takes the extent of its child. The weights that it reads are
    # read in a cell of its own, whose answer is plain data, so a new weight that
    # keeps each answer, as a drag of a divider of the pane tree writes, builds the
    # split no new time.
    content_slots = Cell(@computation Tuple(_is_split_content_slot(elem, main_axis) for elem in valid_elems))
    is_content = collect(Bool, content_slots[])
    # Whether each slot takes the extent of its child up to its share, read as the
    # content slots are.
    share_slots = Cell(@computation Tuple(_is_split_share_slot(elem, main_axis) for elem in valid_elems))
    is_share = collect(Bool, share_slots[])
    open_cell = Cell(@computation _get_split_open_slots(valid_elems, main_axis))
    slot_main = Cell[]
    # The share of each slot, `alloc_cell`, which a slot that takes its content up
    # to its share is offered as an edge; and the extent of each slot after such a
    # slot took what its child draws, `taken_cell`, which places the slots.
    taken_cell = Cell(nothing)
    share_main = Cell[]
    if avail_main !== nothing
        for i in 1:n
            push!(slot_main, Cell(@computation begin v = taken_cell[]; v === nothing ? 0 : Int(v[i]) end))
            push!(share_main, Cell(@computation begin v = alloc_cell[]; v === nothing ? 0 : Int(v[i]) end))
        end
    else
        # No main-axis offer: there is nothing to divide, so each slot is the
        # child's own extent. A declared size — `sizes[i]` or a `LayoutConstraint`
        # — is that extent; otherwise it is what the child draws, which is only
        # readable after the recursion, so these are forward-declared here and
        # filled in below, as `alloc_cell` is in the offered case.
        for _ in 1:n
            push!(slot_main, Cell(0))
        end
    end

    # Recurse into the wrapped widget (peeking through LayoutConstraint),
    # passing the slot's main-axis extent down via context so the child can
    # size itself to its slot.
    slot_space = _get_inset_sides(p.slot_padding)
    inner_iomaps = Any[]
    for i in 1:n
        elem  = valid_elems[i]
        inner = _split_inner(elem)
        cell  = slot_main[i]
        # Offer the slot only when there is one. Offering an unallocated slot
        # tells the child it has no room at all, and it draws nothing; withholding
        # the axis lets the child size itself, which is what the slot then is.
        # Each slot gives `slot_padding` to what it holds, so the first box in it
        # stands that far from the dividers and the edges. A slot that takes its
        # content up to its share offers its share as an edge.
        cctx  = avail_main === nothing || is_content[i] ? with_free_axis(ctx, main_axis; space = slot_space) :
                is_share[i] ? (main_axis === :x ? with_bounded_size(ctx; width = share_main[i], space = slot_space) :
                                                  with_bounded_size(ctx; height = share_main[i], space = slot_space)) :
                main_axis === :x ? with_exact_size(ctx; width = cell, space = slot_space) :
                                   with_exact_size(ctx; height = cell, space = slot_space)
        cim = print_child(recursion, inner, cctx)
        push!(inner_iomaps, cim)
    end

    # The unoffered slots, now that the children have drawn. The sizes and the pins
    # are read in the cells of the slots and of the allocation, and not here: a
    # drag writes them, and a new build prints every child again, so the view
    # state inside a child, such as the place of its own divider, would start over.
    if avail_main === nothing
        for i in 1:n
            elem_local = valid_elems[i]
            cim_local = inner_iomaps[i]
            set_cell_computation!(slot_main[i], function ()
                open_cell[][i] || return 0
                is_content[i] && return _get_split_content_extent(elem_local, cim_local, main_axis)
                declared = _split_intrinsic(elem_local, w.sizes, i, main_axis)
                declared > 0 && return declared
                out = cim_local.output
                out isa GraphicsCanvas || return 0
                Int(main_axis === :x ? out.w[] : out.h[])
            end)
        end
    end

    # Build the main-axis allocation cell now that intrinsic widths are
    # readable via the inner canvases. Falls back to `sizes` when
    # neither LayoutConstraint nor intrinsic preference is supplied.
    if avail_main !== nothing
        local_elems = valid_elems
        local_cims  = inner_iomaps
        axis        = main_axis
        n_local     = n
        # The minimum, the maximum, the preferred extent and the weight of each
        # slot, and whether a drag pinned a slot.
        function compute_slot_inputs()
            sizes_local = w.sizes
            pinned_cv   = w.pinned
            mins  = Vector{Int}(undef, n_local)
            maxs  = Vector{Int}(undef, n_local)
            prefs = Vector{Int}(undef, n_local)
            wts   = Vector{Float64}(undef, n_local)
            has_pinned = false
            for i in 1:n_local
                elem      = local_elems[i]
                intrinsic = _split_intrinsic(elem, sizes_local, i, axis)
                mins[i]   = layout_min(elem, axis, intrinsic)
                maxs[i]   = layout_max(elem, axis, intrinsic)
                # A content slot is exactly as long as its child draws, and a drag
                # gives it no size.
                # A slot pinned by a drag is laid out at its dragged `sizes`
                # extent exactly: that value becomes a hard pref (overriding any
                # LayoutConstraint preferred) and its weight is zeroed so
                # weighted redistribution leaves it alone.
                if is_content[i]
                    extent   = _get_split_content_extent(elem, local_cims[i], axis)
                    mins[i]  = extent
                    maxs[i]  = extent
                    prefs[i] = extent
                    wts[i]   = 0.0
                elseif i <= length(pinned_cv) && pinned_cv[i] && i <= length(sizes_local)
                    prefs[i] = Int(sizes_local[i])
                    wts[i]   = 0.0
                    has_pinned = true
                else
                    prefs[i] = intrinsic
                    wts[i]   = layout_weight(elem, axis)
                    # A split divides its axis: a pane that declares no size and no
                    # weight takes an equal share.
                    intrinsic == 0 && wts[i] == 0.0 && (wts[i] = 1.0)
                end
            end
            (mins, maxs, prefs, wts, has_pinned)
        end
        # The extent of each slot. A slot in `fixed` keeps its preferred extent.
        function allocate_slots(mins, maxs, prefs, wts, has_pinned, fixed)
            # Only the open slots share the extent, and only the splitters between
            # two of them take a part of it.
            open = open_cell[]
            shown = findall(open)
            result = zeros(Int, n_local)
            isempty(shown) && return result
            # A drag pins every slot but the last, and the last takes the rest of
            # the total, also when it has no weight of its own.
            last_sized = findlast(i -> !fixed[i], shown)
            has_pinned && last_sized !== nothing && wts[shown[last_sized]] == 0.0 &&
                (wts[shown[last_sized]] = 1.0)
            gaps = count(i -> _has_split_gap(open, i), 1:n_local) * splitter_thickness
            result[shown] = allocate_axis(Int(avail_main[]) - gaps; mins = mins[shown],
                                          maxs = maxs[shown], prefs = prefs[shown],
                                          weights = wts[shown], gap = 0, n = length(shown))
            result
        end
        set_cell_computation!(alloc_cell, () -> allocate_slots(compute_slot_inputs()..., is_content))
        # Each open slot that takes its content up to its share, and that no drag
        # pinned, keeps what its child draws within its share, and the other
        # slots share the rest. Its child reads only the share, so no extent reads
        # itself.
        set_cell_computation!(taken_cell, function ()
            shares = alloc_cell[]
            (shares === nothing || !any(is_share)) && return shares
            (mins, maxs, prefs, wts, has_pinned) = compute_slot_inputs()
            pinned_cv = w.pinned
            sizes_local = w.sizes
            open = open_cell[]
            fixed = copy(is_content)
            for i in 1:n_local
                (is_share[i] && open[i]) || continue
                (i <= length(pinned_cv) && pinned_cv[i] && i <= length(sizes_local)) && continue
                extent = min(_get_split_content_extent(local_elems[i], local_cims[i], axis), Int(shares[i]))
                mins[i] = maxs[i] = prefs[i] = extent
                wts[i] = 0.0
                fixed[i] = true
            end
            allocate_slots(mins, maxs, prefs, wts, has_pinned, fixed)
        end)
    end

    # Per-child top-left position cells (running cursor across the main axis).
    child_x = Cell[]
    child_y = Cell[]
    for i in 1:n
        if main_axis === :x
            push!(child_x, Cell(Computation(function ()
                open = open_cell[]
                x = cox
                for j in 1:(i-1)
                    x += Int(slot_main[j][]) + (_has_split_gap(open, j) ? splitter_thickness : 0)
                end
                Int32(x)
            end)))
            push!(child_y, Cell(Int32(coy)))
        else
            push!(child_x, Cell(Int32(cox)))
            push!(child_y, Cell(Computation(function ()
                open = open_cell[]
                y = coy
                for j in 1:(i-1)
                    y += Int(slot_main[j][]) + (_has_split_gap(open, j) ? splitter_thickness : 0)
                end
                Int32(y)
            end)))
        end
    end

    # Outer canvas size: sum of slot main extents (+ splitters) on the
    # main axis; max of child cross extents on the cross axis. If the
    # parent gave us an available cross extent we report that instead so
    # the slot fills the parent's allocation.
    outer_main = Cell(Computation(function ()
        open = open_cell[]
        total = 0
        for i in 1:n
            total += Int(slot_main[i][]) + (_has_split_gap(open, i) ? splitter_thickness : 0)
        end
        Int32(total)
    end))
    outer_cross = if main_axis === :x
        avail_h === nothing ?
            Cell(Computation(function ()
                h = 0
                for cim in inner_iomaps
                    ch = cim.output isa GraphicsCanvas ? Int(cim.output.h[]) : 0
                    ch > h && (h = ch)
                end
                Int32(h)
            end)) :
            Cell(@computation Int32(avail_h[]))
    else
        avail_w === nothing ?
            Cell(Computation(function ()
                wmax = 0
                for cim in inner_iomaps
                    cw = cim.output isa GraphicsCanvas ? Int(cim.output.w[]) : 0
                    cw > wmax && (wmax = cw)
                end
                Int32(wmax)
            end)) :
            Cell(@computation Int32(avail_w[]))
    end
    # Report the whole box: the slots plus the inset they sit inside.
    # With no slot on an axis, the split is what its panes need there, raised to
    # the minimum of its range.
    minimum_w = ctx === nothing ? nothing : ctx.minimum_width
    minimum_h = ctx === nothing ? nothing : ctx.minimum_height
    at_least(extent, slot, minimum, inset) = (slot !== nothing || minimum === nothing) ? extent :
        Cell(@computation Int32(max(Int(extent[]), Int(minimum[]) - inset)))
    outer_main = main_axis === :x ? at_least(outer_main, avail_w, minimum_w, inset_x) :
                                    at_least(outer_main, avail_h, minimum_h, inset_y)
    outer_cross = main_axis === :x ? at_least(outer_cross, avail_h, minimum_h, inset_y) :
                                     at_least(outer_cross, avail_w, minimum_w, inset_x)
    inner_w_cell = main_axis === :x ? outer_main : outer_cross
    inner_h_cell = main_axis === :x ? outer_cross : outer_main
    outer_w_cell = Cell(@computation Int32(Int(inner_w_cell[]) + inset_x))
    outer_h_cell = Cell(@computation Int32(Int(inner_h_cell[]) + inset_y))

    # The band of each divider is a rect of cells of its own, made once for the
    # split, so a change of the pointer or of the clock writes the cells of the band
    # and prints no child again.
    bands = [_make_splitter_band(p, w, k, main_axis, splitter_thickness,
                                 ctx === nothing ? nothing : ctx.clock,
                                 main_axis === :x ? child_x[k + 1] : child_y[k + 1],
                                 main_axis === :x ? coy : cox, outer_cross)
             for k in 1:(n - 1)]

    # Build the outer canvas elements as a CellVector so splitter positions
    # and child wrappers re-flow reactively when slot sizes change. The
    # splitter's cross-axis extent tracks `outer_cross` so it spans exactly
    # the pane's cross dimension instead of overflowing on a fixed length.
    outer_elements = CellVector(Computation(function ()
        result = Any[]
        _push_box_parts!(result, box, colors, Int(inner_w_cell[]), Int(inner_h_cell[]))
        cross_extent = Int(outer_cross[])
        open = open_cell[]
        for i in 1:n
            open[i] || continue
            cim = inner_iomaps[i]
            cim.output isa GraphicsCanvas || continue
            slot = Int(slot_main[i][])
            # A child is measured only when the parent offers no cross extent:
            # its size reads every graphic in it, so a measure that is not used
            # would rebuild this list on every change inside the child.
            cross = avail_cross === nothing ?
                    Int(get_graphics_size(cim.output)[main_axis === :x ? 2 : 1]) : cross_extent
            clip_w = main_axis === :x ? slot : cross
            clip_h = main_axis === :x ? cross : slot
            push!(result, _wrap_child_canvas(cim.output, child_x[i], child_y[i],
                                             clip_w, clip_h))
        end
        if main_axis === :x
            cursor = cox
            for i in 1:(n-1)
                cursor += Int(slot_main[i][])
                _has_split_gap(open, i) || continue
                push!(result, GraphicsRect(cursor, coy, splitter_thickness, cross_extent;
                                           color = splitter_color))
                cursor += splitter_thickness
            end
        else
            cursor = coy
            for i in 1:(n-1)
                cursor += Int(slot_main[i][])
                _has_split_gap(open, i) || continue
                push!(result, GraphicsRect(cox, cursor, cross_extent, splitter_thickness;
                                           color = splitter_color))
                cursor += splitter_thickness
            end
        end
        for i in 1:(n-1)
            _has_split_gap(open, i) && push!(result, bands[i])
        end
        # Where a press grabs a splitter, the pointer is a double arrow along the
        # main axis, over the band of the reader (`_get_splitter_band`).
        for i in 2:n
            _has_split_gap(open, i - 1) || continue
            if main_axis === :x
                start, extent = _get_splitter_band(Int(child_x[i][]), splitter_thickness)
                push!(result, GraphicsPointerShape(start, coy, extent, cross_extent,
                                                   :double_arrow_horizontal))
            else
                start, extent = _get_splitter_band(Int(child_y[i][]), splitter_thickness)
                push!(result, GraphicsPointerShape(cox, start, cross_extent, extent,
                                                   :double_arrow_vertical))
            end
        end
        result
    end))

    outer_canvas = GraphicsCanvas(Cell(Int32(0)), Cell(Int32(0)),
                                  outer_w_cell, outer_h_cell,
                                  outer_elements,
                                  layout_none, true, Cell(nothing))

    child_iomaps = Tuple{Cell,Cell,Any}[]
    for i in 1:n
        push!(child_iomaps, (child_x[i], child_y[i], inner_iomaps[i]))
    end
    (canvas = outer_canvas, child_iomaps = child_iomaps)
end

# The share of the band of a divider that shows `fade` seconds after the pointer
# came to rest on it for `delay` seconds, from the clock time `start` at which it
# came: 0 during the delay, then up to 1 over `fade` seconds, then 1. With no clock
# the pointer never rests, so the share is 0. While the delay and the rise run, the
# read subscribes to the clock; after that it reads none.
function _compute_splitter_rise(clock, start::Float64, delay::Real, fade::Real)
    clock === nothing && return 0.0
    _is_within_duration(clock, start, delay + fade) || return 1.0
    clamp((get_clock_time(clock) - start - delay) / fade, 0.0, 1.0)
end

# The band of the divider after slot `k`, a rect across the divider along the
# cross axis, centred on the line of `thickness` pixels. `next_position` is the
# cell of the main-axis place of slot `k + 1`, `cross_start` the cross-axis place
# of the line and `cross_extent` the cell of its length. The band is the colour of
# `splitter_band_color` with its alpha scaled by a share: 1 at once while the
# divider is dragged, else it rises after the pointer rested on the grab area of
# the divider for `band_delay` seconds of `clock`, and it falls over
# `fade_duration` seconds after the pointer leaves or the drag ends. A split with
# no pointer on a divider and none dragged reads no clock.
function _make_splitter_band(p::WidgetSplitPaneToGraphicsCanvas, w::WidgetSplitPane, k::Int,
                             main_axis::Symbol, thickness::Int, clock,
                             next_position::Cell, cross_start::Int, cross_extent::Cell)
    under = Cell(@computation w.splitter_under_pointer == k)
    dragged = Cell(@computation w.active_splitter == k)
    resting = _make_change_time_cell(() -> under[], clock)
    rise = Cell(Computation(function ()
        rests, since = resting[]
        rests ? _compute_splitter_rise(clock, since, p.band_delay, p.fade_duration) : 0.0
    end))
    lit = Cell(Computation(function ()
        raised = rise[]
        dragged[] || raised > 0
    end))
    lit_since = _make_change_time_cell(() -> lit[], clock)
    # `lit_since` is read each time, so it sees each change of `lit`.
    share = Cell(Computation(function ()
        since = lit_since[][2]
        dragged[] && return 1.0
        rise[] > 0 && return rise[]
        _compute_scroll_bar_share(clock, (false, since), p.fade_duration)
    end))
    band = p.splitter_band_width
    along = Cell(@computation Int32(Int(next_position[]) - thickness + (thickness - band) ÷ 2))
    rect = GraphicsRect(0, 0, 0, 0; color = color_transparent)
    set_cell_computation!(getfield(rect, :x), () -> main_axis === :x ? along[] : Int32(cross_start))
    set_cell_computation!(getfield(rect, :y), () -> main_axis === :x ? Int32(cross_start) : along[])
    set_cell_computation!(getfield(rect, :w), () -> main_axis === :x ? Int32(band) : Int32(cross_extent[]))
    set_cell_computation!(getfield(rect, :h), () -> main_axis === :x ? Int32(cross_extent[]) : Int32(band))
    set_cell_computation!(getfield(rect, :color),
                          () -> _mix_colors(color_transparent, p.splitter_band_color, share[]))
    rect
end

map_reference_forward(::WidgetSplitPaneToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

# The split's input has `.elements[i]` (a CellVector). When the i-th slot
# wraps the child in a LayoutConstraint, the projector recurses into
# `.child` of the constraint; the backward map must account for that to
# re-root the inner path.
function map_reference_backward(p::WidgetSplitPaneToGraphicsCanvas, iomap::WidgetChildrenIoMap, reference)
    reference === nothing && return nothing
    find_reference_point(reference) === nothing || return _map_child_point(iomap, reference)
    # Without a slot index this function can't disambiguate which child;
    # leave path-bearing translation to `read_intent` (which tracks the
    # slot it actually routed to). Cell-cursor mapping for the split's
    # selection is not currently used.
    return nothing
end

# Extra pixels on each side of a splitter's `thickness`-wide gap that still
# count as a grab, so a 1 px hairline is easy to catch with the cursor.
const _SPLITTER_GRAB_TOL = 3

# Main-axis screen coordinate of a child slot (its top-left in the split's own
# coordinate frame — the same frame the reader receives events in).
_split_child_main_pos(entry, orientation::Symbol) =
    (entry::Tuple{Cell,Cell,Any}; orientation === :horizontal ? Int(entry[1][]) : Int(entry[2][]))

# The band of the splitter before the child at `next_position` on the main axis,
# where a press grabs it, as `(start, extent)`: the `thickness`-wide gap before
# that child, widened by `_SPLITTER_GRAB_TOL` on each side, both ends included.
# The reader and the region of the pointer shape both read it.
_get_splitter_band(next_position::Int, thickness::Int) =
    (next_position - thickness - _SPLITTER_GRAB_TOL, thickness + 2 * _SPLITTER_GRAB_TOL + 1)

# Index `k` (1-based) of the splitter band under `(x, y)`, or 0 if none.
# Splitter `k` occupies the `thickness`-wide gap immediately before child `k+1`
# (see the print cursor), widened on each side along the main axis.
function _splitter_band_hit(orientation::Symbol, child_iomaps::Vector,
                            thickness::Int, x::Int, y::Int, open::Vector{Bool})
    n = length(child_iomaps)
    coord = orientation === :horizontal ? x : y
    for k in 1:(n - 1)
        _has_split_gap(open, k) || continue
        nxt = child_iomaps[k + 1]
        nxt === nothing && continue
        start, extent = _get_splitter_band(_split_child_main_pos(nxt, orientation), thickness)
        (start <= coord < start + extent) && return k
    end
    0
end

# Currently measured main-axis extent of every slot. Inner slots are the
# distance between consecutive child positions minus the splitter; the last slot
# fills to the far edge — the child canvas itself can't be trusted, as it may not
# expand to fill its slot. Used to seed `sizes` on the first drag so it starts
# from the on-screen layout.
#
# `content_main` is the extent the split divided: its canvas less its own box
# model on that axis. The first child sits at the leading inset, so the last slot
# is what is left of the content past that child's offset. Reading the canvas
# itself here instead took the far inset for a slot, and an asymmetric box model
# for a symmetric one.
function _split_measured_sizes(child_iomaps::Vector, orientation::Symbol,
                               thickness::Int, content_main::Int, open::Vector{Bool})
    n = length(child_iomaps)
    sizes = Vector{Int}(undef, n)
    pos(i) = _split_child_main_pos(child_iomaps[i], orientation)
    for i in 1:(n - 1)
        sizes[i] = pos(i + 1) - pos(i) - (_has_split_gap(open, i) ? thickness : 0)
    end
    sizes[n] = max(0, content_main - (pos(n) - pos(1)))
    sizes
end

# Drag lifecycle for the splitter gaps. Returns an Operation when the event
# starts, continues, or ends a drag; `nothing` lets the event fall through to
# the normal child-routing path below. A `MouseDown` on a band starts a drag of
# the pane (`StartDragOperation`), so its moves come by the path of the pane,
# wherever the pointer is; `DragMove` resizes the two adjacent slots relative to
# the grab origin (so rounding doesn't accumulate); `DragEnd` ends it, and
# `DragCancel` puts back the sizes of the grab. All are marked as view state, so a
# history records no part of a drag.
function _split_drag_read(p::WidgetSplitPaneToGraphicsCanvas, iomap::WidgetChildrenIoMap,
                          w::WidgetSplitPane, evt)
    child_iomaps = getfield(iomap, :child_iomaps)[]::Vector
    n = length(child_iomaps)
    n < 2 && return nothing
    orientation = w.orientation::Symbol
    thickness   = max(1, Int(p.splitter_stroke.width))
    active      = w.active_splitter::Int

    if evt isa MouseDown && evt.button === :left && active == 0
        open = _get_split_open_slots(_split_valid_elements(w),
                                     orientation === :horizontal ? :x : :y)
        length(open) == n || return nothing
        k = _splitter_band_hit(orientation, child_iomaps, thickness, evt.x, evt.y, open)
        k == 0 && return nothing
        outer = iomap.output
        outer_main = outer isa GraphicsCanvas ?
                     (orientation === :horizontal ? Int(outer.w[]) : Int(outer.h[])) : 0
        inset_x, inset_y = _get_inset_total(_get_box_geometry(iomap))
        content_main = max(0, outer_main - (orientation === :horizontal ? inset_x : inset_y))
        slot_sizes = _split_measured_sizes(child_iomaps, orientation, thickness, content_main, open)
        coord = orientation === :horizontal ? evt.x : evt.y
        return CompoundOperation(Any[
            ReplaceViewStateOperation(StartSplitterDragOperation(w, k, coord, slot_sizes)),
            StartDragOperation(EmptyReference(), nothing),
            make_screen_pointer_shape_operation(orientation === :horizontal ?
                                                :double_arrow_horizontal : :double_arrow_vertical)])
    elseif evt isa DragMove && active != 0
        anchor = w.drag_anchor
        anchor === nothing && return nothing
        k = active
        (1 <= k && k + 1 <= n) || return nothing
        axis   = orientation === :horizontal ? :x : :y
        coord  = orientation === :horizontal ? evt.x : evt.y
        delta  = coord - anchor.coord
        size_a = anchor.size_a
        size_b = anchor.size_b
        elem_a = w.elements[k]
        elem_b = w.elements[k + 1]
        min_a, max_a = layout_min(elem_a, axis, size_a), layout_max(elem_a, axis, size_a)
        min_b, max_b = layout_min(elem_b, axis, size_b), layout_max(elem_b, axis, size_b)
        # A content slot keeps the extent of its child: a drag beside it moves no divider.
        _is_split_content_slot(elem_a, axis) && ((min_a, max_a) = (size_a, size_a))
        _is_split_content_slot(elem_b, axis) && ((min_b, max_b) = (size_b, size_b))
        # Move the boundary by `delta`, conserve the pair's total, and keep both
        # slots within their min/max: clamp A, give/take the rest from B, then
        # re-derive A from the clamped B so the sum is exactly preserved.
        new_a = clamp(size_a + delta, min_a, max_a)
        new_b = clamp(size_b - (new_a - size_a), min_b, max_b)
        new_a = clamp(size_a + size_b - new_b, min_a, max_a)
        new_b = size_a + size_b - new_a
        return ReplaceViewStateOperation(ResizeSplitPaneOperation(w, k, new_a, new_b))
    elseif evt isa DragEnd && active != 0
        return CompoundOperation(Any[ReplaceViewStateOperation(EndSplitterDragOperation(w)),
                                     make_screen_pointer_shape_operation(nothing)])
    elseif evt isa DragCancel && active != 0
        ending = CompoundOperation(Any[ReplaceViewStateOperation(EndSplitterDragOperation(w)),
                                       make_screen_pointer_shape_operation(nothing)])
        anchor = w.drag_anchor
        (anchor === nothing || !(1 <= active && active + 1 <= n)) && return ending
        return CompoundOperation(Any[
            ReplaceViewStateOperation(ResizeSplitPaneOperation(w, active, anchor.size_a,
                                                               anchor.size_b)),
            ending.operations...])
    end
    nothing
end

# A split pane gives a change to one slot and back by the one passing of a child, as
# the composite does, and keeps only its own rules:
#
# - a pointer gesture goes to the topmost slot that drew at its point, and a pointer
#   off the pane answers nothing;
# - a move goes to the slot that the pointer leaves as well, and marks the divider
#   under the pointer (`_read_split_move`);
# - a press over no slot goes to the first slot that takes it;
# - a key, a gesture with no point and an operation go to the slot that the
#   selection of the pane names, and to no slot when the selection is not inside
#   the pane;
# - the drag of a divider and Tab are rules of its level (`read_gesture` below).
#
# A change with a route goes to the slot that the route names, as by default.
function read_intent(p::WidgetSplitPaneToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetChildrenIoMap)
    gesture = change.gesture
    w = iomap.input
    if change.route === nothing && change.operation === nothing && w isa WidgetSplitPane
        # The parts of the drag of a divider come by the path of the pane, wherever
        # the pointer is, so a divider does not stop where the pane ends.
        gesture isa Union{DragMove, DragEnd, DragCancel} &&
            return read_child_intent(p, recursion, change, iomap, nothing)
        gesture isa MouseMove && return Intent(gesture, _read_split_move(p, iomap, w, gesture))
    end
    children = _get_split_children(iomap)
    own = _read_composite_own_press(p, recursion, change, iomap, children)
    own === nothing || return own
    read_placed_children(p, recursion, change, iomap, children; annotate = false)
end

# The children of a split pane: the slot `i` shows `elements[i]`, through the
# `child` of a `LayoutConstraint` that wraps it.
_get_split_children(iomap) =
    _get_widget_children(iomap, slot -> _get_split_slot_steps(iomap.input, slot),
                         (path, n) -> _find_slot_or_nothing(_get_elements_slot(path, n)))

# The rules of a split pane. The drag of a divider wins over the answer of a slot: a
# press on a divider starts it, and its moves, its end and its cancel follow it. Tab
# moves the selection to the next focusable slot when the selected slot declines it.
function read_gesture(p::WidgetSplitPaneToGraphicsCanvas, iomap::WidgetChildrenIoMap, evt;
                      answer = nothing)
    w = iomap.input
    if w isa WidgetSplitPane
        drag = _split_drag_read(p, iomap, w, evt)
        drag === nothing || return drag
        evt isa KeyPress &&
            return read_placed_tab(p, iomap, evt, answer, _get_split_children(iomap); annotate = false)
    end
    invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, evt; answer)
end

# The steps from a split pane to what slot `slot` shows. The slot can be wrapped in
# a LayoutConstraint; then the printer descended into `.child`, and the path walks
# through it.
function _get_split_slot_steps(w, slot::Int)
    steps = (FieldReferenceStep("elements"), RangeReferenceStep(slot - 1, slot))
    w.elements[slot] isa LayoutConstraint ? (steps..., FieldReferenceStep("child")) : steps
end

# A move of the pointer: the answer of the slots, by the one reader of a container,
# joined with the write of the divider whose grab area holds the pointer, when that
# is not the divider that the split holds. A point off the split is on no divider, so
# a leave writes 0. The move still goes to the slot under the point.
function _read_split_move(p::WidgetSplitPaneToGraphicsCanvas, iomap::WidgetChildrenIoMap,
                          w::WidgetSplitPane, evt::MouseMove)
    answer = read_placed_children(p, nothing, Intent(evt), iomap, _get_split_children(iomap);
                                  annotate = false).operation
    child_iomaps = getfield(iomap, :child_iomaps)[]::Vector
    orientation = w.orientation::Symbol
    open = _get_split_open_slots(_split_valid_elements(w), orientation === :horizontal ? :x : :y)
    under = _outside_widget(iomap, evt) || length(open) != length(child_iomaps) ? 0 :
            _splitter_band_hit(orientation, child_iomaps, max(1, Int(p.splitter_stroke.width)),
                               evt.x, evt.y, open)
    under == w.splitter_under_pointer && return answer
    join_move_answers(answer, ReplaceViewStateOperation(SetSplitterUnderPointerOperation(w, under)))
end

# ── WidgetTabbedPane ────────────────────────────────────────────────────────

# Shared tab-strip layout, so the printer's drawing and the reader's hit-testing /
# scroll-clamping agree exactly (including any per-tab icon width — measuring text
# only would shift the reader's tab boundaries left of where they are drawn). Returns
# a NamedTuple of the content offset, the tab padding, the strip height, the strip
# width, one tuple per tab — `(label, icon, icon_w, gap, x, rw, button_w, text_w,
# badges, button_h)`, where `label` is the name as it is drawn, `x`/`rw` are the tab's
# left edge and full width in strip coordinates, `button_w` and `button_h` are the
# size of its close button (0 when the pane is not `closable`, and 0 for the tab
# whose name holds the caret), `text_w` is the width that the name takes, and
# `badges` holds a `(badge, box, width, height)` for each
# badge after the text — the new-tab button's box (`new_x`/`new_w`, `new_w` 0 when the
# pane has no `new_tab`), the menu button's box (`menu_x`/`menu_w`, `menu_w` 0 while
# it does not show), and `view_w`, the width of the part of the strip that scrolls.
#
# The first six fields come in the order a positional destructure reads them.
# `box` is the shape of the pane, `buttons` holds the size of the close button of
# each tab as its IO map printed it, or `nothing` for a tab with none, and `slot_w`
# is the width that the slot gives the strip, or `nothing` with no slot.
#
# **The close button takes no width of its own.** It is drawn at the right edge of
# its tab, over the end of the name, so a tab is as wide as what it says. A tab is
# never narrower than `_LEAST_CLOSE_NAME` buttons, so the part of it beside the
# button still opens it.
#
# In a slot,
# the names shrink so that the tabs fit, and a name that shrinks is cut with "…"
# (`_compute_name_cap`). When the names at their least width do not fit, the menu
# button shows at the right end of the slot, and the rest of the slot is the view of
# the strip, which scrolls.
function _tab_strip_geometry(p::WidgetTabbedPaneToGraphicsCanvas, w::WidgetTabbedPane, box::BoxGeometry,
                             buttons::Vector, slot_w = nothing)
    cox, coy = _get_content_offset(box)
    pad = p.tab_padding
    pad_top, pad_bottom = Int(pad.top[]), Int(pad.bottom[])
    pad_left, pad_right = Int(pad.left[]), Int(pad.right[])
    # The em height sizes the buttons, and gives an empty strip its height — a pane
    # with no tabs still shows a new-tab button, which is the state a fresh layout
    # starts in.
    _, em_h = _text_size(p.measure, p.font, "M")
    closable = w.closable === true
    # The tab whose name holds the caret shows no close button, so the button never
    # covers the text that a person is editing.
    caret = _find_tab_name_range(get_stored_selection(w))
    # An icon and a button are a square of one line times `icon_size`, and the
    # row is as tall as the largest of them and the line.
    side = scale_length(em_h, p.icon_size)
    new_side = w.new_tab === true ? side : 0
    tab_h = max(em_h, new_side)
    # A name takes the wider of the font of a tab and the font of the selected tab,
    # so the name of the selected tab fits, and no tab moves when the selection does.
    name_fonts = (_get_state_text(p, w, :tab).font, _get_state_text(p, w, :tab; state = :selected).font)
    parts = Any[]   # (label, icon, icon_w, gap, rest_w, text_w, badges, button_w, button_h)
    for (i, pair) in enumerate(w.selector_element_pairs)
        selector = pair.selector
        label = _get_tab_selector_text(selector)
        icon  = _get_tab_icon(selector, pair.icon)
        _, th = _text_size(p.measure, p.font, label)
        tw = maximum(first(_text_size(p.measure, font, label)) for font in name_fonts)
        iw  = icon_width(icon, scale_length(th, p.icon_size))
        gap = iw > 0 ? p.label_gap : 0
        badges = Any[]
        badges_w = 0
        for badge in _get_tab_badges(selector)
            badge_box = _compute_box_geometry(p.badge, badge, _NO_SPACE)
            bw, bh = _measure_badge(p.badge, badge, badge_box)
            push!(badges, (badge, badge_box, bw, bh))
            badges_w += p.label_gap + bw
            tab_h = max(tab_h, bh)
        end
        button = (closable && i <= length(buttons) &&
                  !(caret !== nothing && caret.index == i)) ? buttons[i] : nothing
        button_w, button_h = button === nothing ? (0, 0) : button
        # The close button is no part of the width: it draws over the end of the name.
        rest_w = badges_w + iw + gap + pad_left + pad_right
        push!(parts, (label, icon, iw, gap, rest_w, tw, badges, button_w, button_h))
        tab_h = max(tab_h, th, iw, button_h)
    end
    new_w = w.new_tab === true ? new_side + pad_left + pad_right : 0
    # The width of each name: its own, else the shrunk width in a slot that the tabs
    # do not fit at their own widths.
    shown = Int[part[6] for part in parts]
    menu_w = 0
    natural_w = sum((part[5] + part[6] for part in parts); init = 0) + new_w
    if slot_w !== nothing && natural_w > slot_w && !isempty(parts)
        least = p.minimum_name_ems * first(_text_size(p.measure, name_fonts[2], "M"))
        # A name keeps at least the least width, or its own when that is less; the
        # name that holds the caret keeps its own.
        floors = Int[caret !== nothing && caret.index == i ? part[6] : min(part[6], least)
                     for (i, part) in enumerate(parts)]
        room = slot_w - new_w - sum((part[5] for part in parts); init = 0)
        cap = _compute_name_cap(shown, floors, room)
        if cap === nothing
            shown = floors
            menu_w = side + pad_left + pad_right
        else
            shown = Int[max(floors[i], min(shown[i], cap)) for i in eachindex(shown)]
        end
    end
    tabs = Any[]   # (label, icon, icon_w, gap, x, rw, button_w, text_w, badges, button_h)
    x = cox
    for (i, (label, icon, iw, gap, rest_w, tw, badges, button_w, button_h)) in enumerate(parts)
        text_w = shown[i]
        text_w < tw && (label = _cut_tab_name(p.measure, name_fonts, label, text_w))
        # As wide as what the tab says. The button covers the end of the name, so a
        # short name widens its tab to `_LEAST_CLOSE_NAME` buttons: the button then
        # covers half of it at most, and the half beside it still opens the tab.
        rw = rest_w + max(text_w, _LEAST_CLOSE_NAME * button_w)
        push!(tabs, (label, icon, iw, gap, x, rw, button_w, text_w, badges, button_h))
        x += rw
    end
    sel_h = tab_h + pad_top + pad_bottom
    rule = max(1, Int(p.tab_row_line_stroke.width))
    strip_w = (isempty(tabs) && new_w == 0) ? 0 : (x + new_w - cox)
    view_w = slot_w === nothing ? strip_w : max(0, slot_w - menu_w)
    (cox = cox, coy = coy, pad = (top = pad_top, bottom = pad_bottom, left = pad_left, right = pad_right), height = sel_h, strip_w = strip_w,
     tabs = tabs, new_x = x, new_w = new_w, line = em_h,
     rule = rule, page_top = sel_h + rule,
     menu_x = cox + view_w, menu_w = menu_w, view_w = view_w)
end

# The largest width that every name can take so that the names fit `room`: each name
# takes the least of its own width `widths[i]` and the cap, and never less than its
# floor `floors[i]`. So a short name keeps its width, and only a long name shrinks.
# `nothing` when the names at their floors do not fit.
function _compute_name_cap(widths::Vector{Int}, floors::Vector{Int}, room::Int)
    total(cap) = sum(max(floors[i], min(widths[i], cap)) for i in eachindex(widths))
    total(0) > room && return nothing
    low, high = 0, maximum(widths)
    while low < high
        middle = (low + high + 1) ÷ 2
        total(middle) <= room ? (low = middle) : (high = middle - 1)
    end
    low
end

# `label` cut at its end with "…" so that it takes at most `width` in each of `fonts`.
function _cut_tab_name(measure, fonts, label::AbstractString, width::Int)
    widest = argmax(font -> first(_text_size(measure, font, label)), fonts)
    _make_ellipsis_line(measure, widest, label, width)
end

# The icon of a tab: the icon of its label, else the icon of its page.
_get_tab_icon(selector::WidgetTabLabel, page_icon) =
    selector.icon === nothing ? page_icon : selector.icon
_get_tab_icon(selector, page_icon) = page_icon

# The color of a tab's icon: the text color of the role of its label, else `color`.
function _get_tab_icon_color(p::WidgetTabbedPaneToGraphicsCanvas, selector::WidgetTabLabel, color)
    role = selector.icon_role
    role === nothing && return color
    role in _BADGE_ROLES ||
        throw(ArgumentError("a tab label has no role $(repr(role)); the roles are $(_BADGE_ROLES)"))
    getproperty(p.badge, Symbol(role, "_label_text")).color
end
_get_tab_icon_color(p::WidgetTabbedPaneToGraphicsCanvas, selector, color) = color

# The badges a tab draws after its text: the visible badges of its label.
function _get_tab_badges(selector::WidgetTabLabel)
    badges = selector.badges
    badges === nothing && return WidgetBadge[]
    WidgetBadge[badge for badge in badges if badge isa WidgetBadge && badge.visible !== false]
end
_get_tab_badges(selector) = WidgetBadge[]

# The sizes of the close buttons that `close_iomaps` printed, one for each tab, or
# `nothing` for a tab with none.
_get_close_button_sizes(close_iomaps) =
    Any[cim === nothing ? nothing : _get_close_button_size(cim.output) for cim in close_iomaps]

# The size that the button gives its canvas. A walk of what the canvas holds would
# read the layer that shows under the pointer, and lay out the strip at each move.
_get_close_button_size(output::GraphicsCanvas) =
    (Int(unwrap_cell(getfield(output, :w))), Int(unwrap_cell(getfield(output, :h))))
_get_close_button_size(output) = (0, 0)

# The geometry of the strip that `iomap` printed, as the printer computed it. A pane
# that drew no strip, such as one with no tab, has the geometry of its box and its
# new-tab button.
function _get_strip_geometry(p::WidgetTabbedPaneToGraphicsCanvas, w::WidgetTabbedPane, iomap)
    drawn = unwrap_cell(getfield(iomap, :strip_geometry))
    drawn === nothing || return drawn
    _tab_strip_geometry(p, w, _get_box_geometry(iomap), _get_close_button_sizes(getfield(iomap, :close_iomaps)[]))
end

# The box of the close button of a tab in strip coordinates, `(x, y, width,
# height)`: at the right end of the tab, and at the middle of the height of the
# label. `nothing` when the tab has none.
function _get_tab_button_box(g, tab)
    button_w, button_h = tab[7], tab[10]
    button_w > 0 || return nothing
    (tab[5] + tab[6] - g.pad.right - button_w,
     g.coy + g.pad.top + (g.height - g.pad.top - g.pad.bottom - button_h) ÷ 2, button_w, button_h)
end

# The part of the strip that the point `(xx, yy)` on tab `tab` lands on: `:close`
# in the box of its close button, and `:tab` for the rest of the tab.
function _get_tab_part(g, tab, xx::Int, yy::Int)
    box = _get_tab_button_box(g, tab)
    box === nothing && return :tab
    x, y, width, height = box
    (x <= xx < x + width && y <= yy < y + height) ? :close : :tab
end

# The close button of a tab: the output that its IO map printed, at its box, on
# `fill`, the fill of the tab. The button stands over the end of the name, so it
# draws on that fill from `gap` before it to the right edge of the tab, and covers
# the letters under it rather than printing over them. `radius` rounds that patch
# as the tab is rounded.
function _push_tab_close_button!(result, g, tab, close_iomap; fill = nothing, radius = 0, gap = 0)
    box = _get_tab_button_box(g, tab)
    (box === nothing || close_iomap === nothing) && return
    if fill !== nothing
        # Only the letters under the button are covered: the space after it holds no
        # text, and a patch that reached the edge of the tab would blank a part of
        # the tab that shows something else.
        push!(result, GraphicsRect(box[1] - gap, g.coy, box[3] + gap, g.height; color = fill))
    end
    push!(result, _make_canvas(box[1], box[2], Any[close_iomap.output]))
end

# The offset that the strip `g` of `w` is drawn at in a view of `view_w`: the stored
# `tab_scroll`, moved by the least amount that shows the open tab, and kept between 0
# and the part of the strip past the view (0 when the strip fits). While the open tab
# is `scrolled_tab`, the tab that was open at the last turn of the wheel, the strip
# stays where the wheel put it. The printer draws the strip at `-offset`, and the
# reader moves its hit tests and a turn of the wheel by it.
function _tab_scroll_offset(w::WidgetTabbedPane, g, view_w::Int)
    room = max(0, g.strip_w - view_w)
    room == 0 && return 0
    offset = Int(getfield(w, :tab_scroll)[])
    open = _find_open_tab(w, length(g.tabs))
    if open > 0 && open != Int(getfield(w, :scrolled_tab)[])
        tab = g.tabs[open]
        offset = _compute_shown_offset(offset, view_w, tab[5] - g.cox, tab[6])
    end
    clamp(offset, 0, room)
end

# The open tab of `w`, which has `n` tabs: the tab that its selection names, else the
# first; 0 when it has no tab.
function _find_open_tab(w::WidgetTabbedPane, n::Int)
    n == 0 && return 0
    index = _tab_index_from_selection(get_stored_selection(w), n)
    index == 0 ? 1 : index
end

# The menu of the tabs of `w`, at the menu button of its strip `g`: one item for each
# tab, in the order of the strip, with its whole name. The menu is a layer of the
# list of the pages, one step above the first page, and an item selects its element
# of that list, as a click on its tab does. So a projection that shows its own tabs
# as the pages, such as the pane tree, maps the list and the choice to its own.
function _make_tab_menu_operation(w::WidgetTabbedPane, g)
    pages = w.selector_element_pairs
    # The item forgets the tab of the last turn of the wheel, as a click on a tab does,
    # so the strip shows the tab that it opens.
    items = Any[WidgetMenuItem(_get_tab_selector_text(pages[i].selector);
                               operation = CompoundOperation(Any[
                                   ReplaceSelectionOperation(Reference(ElementReferenceStep(i))),
                                   _write_view_state(w, "scrolled_tab", 0)]))
                for i in 1:length(pages)]
    source = Reference(FieldReferenceStep("selector_element_pairs"), ElementReferenceStep(1))
    ReplaceViewStateOperation(
        OpenContextMenuOperation(Tuple{String,Document,Int}[("Tabs", WidgetMenu(items), 1)], source,
                                 (g.menu_x, g.coy + g.height)))
end

# `answer`, the click on a tab, with the writes that keep the strip where it is drawn:
# `offset`, the offset that the strip is drawn at, when the pane stores another one,
# and no tab of the last turn of the wheel, so the strip shows the open tab again.
function _keep_tab_scroll(w::WidgetTabbedPane, offset::Int, answer)
    operations = Any[answer]
    Int(getfield(w, :tab_scroll)[]) == offset || push!(operations, _write_view_state(w, "tab_scroll", offset))
    Int(getfield(w, :scrolled_tab)[]) == 0 || push!(operations, _write_view_state(w, "scrolled_tab", 0))
    length(operations) == 1 ? answer : CompoundOperation(operations)
end

# The width inside the box of a tabbed pane whose strip is `g` and whose page is
# `page_w` wide: `slot_w[]`, the width of its slot less the insets, also when the open
# page has no content, else the wider of the strip and the page.
_get_tabbed_pane_inner_width(g, page_w::Int, slot_w) = slot_w === nothing ? max(g.strip_w, page_w) : Int(slot_w[])

# ── The name that holds the caret ───────────────────────────────────────────
#
# A tab bar draws its names as plain text, except the one that holds the caret.
# That name is drawn through a text view of one span, as a `WidgetText` draws a
# plain value, so the text domain draws its caret and its range as it draws every
# other one. The reader gives a key in the name to the view, so the text domain
# edits the name as it edits every text (`_read_tab_name_key`). The place is
# `selector_element_pairs[i].selector{s:e}`, or
# `selector_element_pairs[i].selector.text{s:e}` in the text of a `WidgetTabLabel`.

# The tab whose name holds the selection, and the range of the selection in it, as
# `(index, start, stop, direction)`, or `nothing`.
function _find_tab_name_range(selection)
    selection isa Reference || return nothing
    # The steps are read one by one, and a path that leaves the name stops the read,
    # so a caret that moves in the page reads no step of the page.
    steps = Any[]
    reference = selection
    while reference isa ConcreteReference && length(steps) < 6
        push!(steps, get_reference_head(reference))
        length(steps) == 1 && !(steps[1] isa FieldReferenceStep && steps[1].name == "selector_element_pairs") &&
            return nothing
        length(steps) == 3 && !(steps[3] isa FieldReferenceStep && steps[3].name == "selector") &&
            return nothing
        reference = get_reference_tail(reference)
    end
    length(steps) in (4, 5) || return nothing
    steps[2] isa RangeReferenceStep || return nothing
    length(steps) == 5 &&
        !(steps[4] isa FieldReferenceStep && steps[4].name == "text") && return nothing
    range = steps[end]
    range isa RangeReferenceStep || return nothing
    (index = steps[2].stop, start = range.start, stop = range.stop, direction = get_range_direction(range))
end

# The view of the name that holds the selection, in the style of the selected tab,
# drawn through `recursion`.
function _print_tab_name_view(p, recursion, w::WidgetTabbedPane, place::Cell, ctx)
    span = TextString(() -> begin
        found = place[]
        pairs = w.selector_element_pairs
        (found === nothing || !(1 <= found.index <= length(pairs))) ? "" :
            _get_tab_selector_text(pairs[found.index].selector)
    end, _get_state_text(p, w, :tab; state = :selected))
    text_view = TextView(TextBlock(TextLine(span)), false, SingleSpacing())
    set_cell_computation!(getfield(text_view, :selection), () -> begin
        found = place[]
        found === nothing ? nothing :
            make_flat_range_reference(found.start, found.stop; direction = found.direction)
    end)
    make_reconciled_child_iomap_cell(() -> text_view, v -> print_child(recursion, v, ctx))
end

function print_document(p::WidgetTabbedPaneToGraphicsCanvas, recursion, w::WidgetTabbedPane,
                        ctx::PrinterContext)
    w.visible == false &&
        return WidgetTabbedPaneToGraphicsCanvasIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY, nothing, Cell(Any[]),
                                                     nothing)
    pairs = w.selector_element_pairs
    child_iomaps = Any[]
    # A tabbed pane is a part of the frame: its strip and its page reach the edges
    # of its slot, so it takes no space around it.
    geometry = _make_box_geometry_cell(p, w, _NO_SPACE)
    # The view of the name that holds the caret. A pane with no tab makes it too:
    # a live editor keeps this IO map when a person adds the first tab, and the
    # keys in the name of that tab go to this view.
    name_place = Cell(@computation _find_tab_name_range(get_stored_selection(w)))
    name_view = _print_tab_name_view(p, recursion, w, name_place, _with_no_space(ctx))
    if isempty(pairs)
        return WidgetTabbedPaneToGraphicsCanvasIoMap(p, w, _empty_canvas(), Cell(child_iomaps), geometry, name_view, Cell(Any[]),
                                                     nothing)
    end

    box = geometry[]                     # stable — independent of the tab count
    colors = _get_box_colors(p, w)
    cox, coy = _get_content_offset(box)  # stable — independent of the tab count
    # The close button of each tab of a `closable` pane, printed as a child: it
    # draws its own look under the pointer, and reads its own press. As in a
    # toolbar, it gets no minimum, so it is as large as what it shows.
    button_ctx = ctx === nothing ? nothing :
                 with_bounded_size(ctx; width = ctx.maximum_width, height = ctx.maximum_height)
    close_iomaps = make_reconciled_child_iomaps_cell(
        () -> Any[w.closable === true ? pair.close : nothing for pair in w.selector_element_pairs],
        (_, button) -> button isa WidgetToolbarItem ? print_child(recursion, button, button_ctx) : nothing)
    # The width that the slot gives the strip: the slot less the insets, or nothing
    # with no slot. `inset_x` is a name of its own, because `tx` is a tab x-position
    # in the selector builder below.
    avail_w = get_exact_width(ctx)
    avail_h = get_exact_height(ctx)
    inset_x, inset_y = _get_inset_total(box)
    strip_slot = avail_w === nothing ? nothing : Cell(@computation max(0, Int(avail_w[]) - inset_x))
    # Reactive tab-strip geometry: re-derives when a tab is added / removed, so the
    # strip and everything sized from it (`sel_h`, `strip_w`, the tab tuples) reflows.
    geom = Cell(@computation _tab_strip_geometry(p, w, geometry[], _get_close_button_sizes(close_iomaps[]),
                                                 strip_slot === nothing ? nothing : strip_slot[]))

    sel_cell = getfield(w, :selection)

    _active_idx(sel, ntabs) = begin
        i = _tab_index_from_selection(sel, ntabs)
        i == 0 ? 1 : i
    end

    selector_cv = CellVector(@computation begin
        g = geom[]
        buttons = close_iomaps[]
        pad, sel_h, tabs = g.pad, g.height, g.tabs
        active = _active_idx(get_stored_selection(w), length(tabs))
        result = Any[]
        tab_radius = p.corner_radius
        tab_strip_color = _get_part_color(w, :tab_strip_color, p.tab_strip_color)
        # The tab strip's own fill behind the whole tab row, across the pane and not
        # only behind the tabs: the strip is a band of the chrome, so it reads as one
        # line from edge to edge. With no slot the pane is as wide as its strip.
        _push_panel!(result, cox, coy, max(g.strip_w, g.view_w), sel_h; fill=tab_strip_color)
        # Each tab is a canvas of its own in the strip, in the order of the tabs,
        # with no size of its own: the header of the tab, the image of its
        # `selector`. No other element of the strip is a canvas.
        for i in eachindex(tabs)
            label, icon, iw, gap, tx, rw, _, tw, badges = tabs[i]
            state = i == active ? :selected : nothing
            tab_color = _get_state_color(p, w, :tab; state)
            header = Any[]
            if i == active
                # Active tab: a raised pill, round where the tab rises out of the
                # strip and square where it meets its page, so the tab and the page
                # read as one surface.
                is_color_transparent(tab_color) ||
                    push!(header, GraphicsRect(tx, coy, rw, sel_h; color = tab_color,
                                               radius_tl = tab_radius, radius_tr = tab_radius,
                                               radius_br = 0, radius_bl = 0))
            end
            # A press on a tab opens it, and on a tab of a pane that drags tabs it
            # grabs it too.
            push!(header, GraphicsPointerShape(tx, coy, rw, sel_h,
                                               w.draggable === true ? :open_hand : :pointing_hand))
            tab_text = _get_state_text(p, w, :tab; state)
            fg = tab_text.color
            # A decorated icon draws its marks on a disc of the color of its tab.
            iw > 0 && _push_decorated_icon!(header, p.badge, icon, tx + pad.left,
                                            coy + pad.top + (sel_h - pad.top - pad.bottom - iw) ÷ 2, iw,
                                            _get_tab_icon_color(p, pairs[i].selector, fg),
                                            state === :selected ? p.tab_selected_color : p.tab_strip_color)
            name_x, name_y = tx + pad.left + iw + gap, coy + pad.top + (sel_h - pad.top - pad.bottom - g.line) ÷ 2
            # The name records its line, so the header draws a band behind it while
            # it is selected as a whole. The name that holds the caret is drawn by
            # its view, which draws the caret and the range.
            found = name_place[]
            line = nothing
            if found !== nothing && found.index == i
                push!(header, _make_canvas(name_x, name_y, Any[name_view[].output]))
            else
                _push_text!(header, p.measure, tab_text.font, label, name_x, name_y, fg)
                line = DrawnTextLine(last(header), _make_tab_name_part(pairs[i].selector, i), 0)
            end
            # The badges follow the text, each centred on the height of the strip.
            badge_x = name_x + tw
            for (badge, badge_box, bw, bh) in badges
                badge_x += p.label_gap
                push!(header, _make_canvas(badge_x, coy + (sel_h - bh) ÷ 2,
                                           _build_badge_elements(p.badge, badge, badge_box, bw, bh)))
                badge_x += bw
            end
            # The close button sits at the tab's right edge, over the end of the
            # name: a tab is as wide as what it says. Every tab shows it only while
            # the pointer is on its header or on the button: a cell of its own
            # canvas reads the mouse target, so a move redraws that canvas and not
            # the strip. It draws on the fill of its tab, so it covers the letters
            # under it. The tab whose name holds the caret has no button.
            close = Any[]
            _push_tab_close_button!(close, g, tabs[i], i <= length(buttons) ? buttons[i] : nothing;
                                    fill = state === :selected ? tab_color : tab_strip_color,
                                    radius = tab_radius, gap = p.label_gap)
            if !isempty(close)
                n = length(tabs)
                push!(header, GraphicsCanvas(Int32(0), Int32(0), Int32(0), Int32(0),
                                             CellVector(@computation _is_tab_header_under_pointer(w, i, n) ? close : Any[]),
                                             layout_none, true, Cell(nothing)))
            end
            # The rail goes over everything in the tab, so the close button does not
            # blank its end while the pointer is on the tab.
            if i == active && _has_live_widget_selection(w)
                rail = max(1, Int(p.tab_active_stroke.width))
                push!(header, GraphicsRect(tx, coy, rw, rail; color = p.tab_active_stroke.color))
            end
            button_box = _get_tab_button_box(g, tabs[i])
            button_box === nothing || push!(header, GraphicsPointerShape(button_box..., :pointing_hand))
            line === nothing ||
                (header = make_drawn_selection_elements(header, [line], get_stored_selection(w),
                                                        p.selected_color))
            push!(result, GraphicsCanvas(Int32(0), Int32(0), Int32(0), Int32(0),
                                         CellVector(Cell[Cell(e) for e in header]),
                                         layout_none, true, Cell(nothing)))
        end
        # The new-tab button follows the last tab.
        new_side = g.new_w - pad.left - pad.right
        g.new_w > 0 && _push_icon!(result, p.measure, :plus, g.new_x + pad.left, coy + pad.top + (sel_h - pad.top - pad.bottom - new_side) ÷ 2,
                                   new_side, _get_part_text(w, :tab_text, p.tab_text).color)
        g.new_w > 0 && push!(result, GraphicsPointerShape(g.new_x, coy, g.new_w, sel_h, :pointing_hand))
        # The place where a tab that a drag carries would land, as a line across the
        # height of the strip.
        place = w.drop_place
        if place isa Int && !isempty(tabs)
            line_w = _TAB_DROP_LINE_WIDTH
            _push_panel!(result, _get_tab_gap_x(g, place) - line_w ÷ 2, coy, line_w, sel_h;
                         fill = p.drop_color)
        end
        result
    end)

    # The content lives inside the pane's border (offset `cox`/`coy`) and below the
    # tab strip, so its extent is the pane's less the horizontal insets, and less the
    # tab strip and the vertical insets. The page's extent inside a slot; with no
    # slot the page is as large as what it holds.
    avail_w_inner = avail_w === nothing ? nothing :
        Cell(@computation max(0, Int(avail_w[]) - inset_x))
    avail_h_inner = avail_h === nothing ? nothing :
        Cell(@computation max(0, Int(avail_h[]) - geom[].page_top - inset_y))
    # The content gets the pane's range less the insets, and less the tab strip
    # on the height, in the same state: a slot stays a slot and an edge stays an
    # edge. The page gives `slot_padding` to what it holds, so the first box in it
    # stands that far from the edges of the page.
    content_ctx = with_inner_size(ctx; width = inset_x, height = Cell(@computation geom[].page_top + inset_y),
                                  space = _get_inset_sides(p.slot_padding))
    # Reconcile the per-tab content iomaps so a tab add / remove reflows the content
    # through the held iomap; a non-widget slot reconciles to `nothing` (no content).
    all_cims = make_reconciled_child_iomaps_cell(
        () -> Any[pair.element for pair in w.selector_element_pairs],
        (_, content) -> content !== nothing ? print_child(recursion, content, content_ctx) : nothing)

    # The page. A tabbed pane hands its content a bounded extent above, so it is the
    # tabbed pane that keeps the promise: the page is a viewport at the content
    # origin, sized to the slot the content was offered. Without it the page is a
    # plain canvas and a content document — drawn as wide as it is — runs across the
    # next pane and over the tab strip.
    #
    # Per bounded axis. An axis the parent did not offer was never bounded, so there
    # is nothing to clip against and the page takes the content's own extent there.
    content_cv = CellVector(@computation begin
        cims = all_cims[]
        sel_h = geom[].page_top
        active = _active_idx(get_stored_selection(w), length(cims))
        idx = active == 0 ? 1 : active
        cim = (1 <= idx <= length(cims)) ? cims[idx] : nothing
        page_w, page_h = 0, 0
        if cim !== nothing
            page_w, page_h = _compute_page_extent(cim, avail_w_inner, avail_h_inner)
        end
        result = Any[]
        page_color = _get_part_color(w, :page_color, p.page_color)
        _push_panel!(result, cox, coy + sel_h, _get_tabbed_pane_inner_width(geom[], page_w, avail_w_inner), page_h;
                     fill = page_color)
        cim === nothing && return result
        push!(result, GraphicsViewport(Cell(Int32(cox)), Cell(Int32(coy + sel_h)),
                             Cell(Int32(page_w)), Cell(Int32(page_h)),
                             Cell(_make_canvas(0, 0, Any[cim.output])),
                             Cell(affine_identity),
                             Cell(nothing)))
        result
    end)

    # The generic box (margin/border/padding/content, all transparent by
    # default) around the strip and the page together.
    box_cv = CellVector(@computation begin
        cims = all_cims[]
        sel_h = geom[].page_top
        active = _active_idx(get_stored_selection(w), length(cims))
        idx = active == 0 ? 1 : active
        cim = (1 <= idx <= length(cims)) ? cims[idx] : nothing
        page_w, page_h = 0, 0
        if cim !== nothing
            page_w, page_h = _compute_page_extent(cim, avail_w_inner, avail_h_inner)
        end
        result = Any[]
        _push_box_parts!(result, box, colors, _get_tabbed_pane_inner_width(geom[], page_w, avail_w_inner),
                         sel_h + page_h)
        result
    end)

    # The view of the strip: the slot less the menu button, so a strip whose names
    # do not fit at their least width is cut there and scrolls; with no slot it is as
    # wide as the strip.
    sel_view_w = Cell(@computation Int32(geom[].view_w))
    # Horizontal scroll: when the strip is wider than the viewport, shift its inner
    # canvas left by the clamped `tab_scroll` so overflow tabs scroll into view (a
    # wheel over the strip drives it — see read_intent). Reactive on both the
    # stored offset and the viewport width.
    scroll_x = Cell(@computation Int32(-cox - _tab_scroll_offset(w, geom[], Int(sel_view_w[]))))
    # The viewport sits at the content origin; its inner canvas is shifted back
    # by that origin (minus any scroll) so the strip elements keep their original
    # coordinates at scroll 0.
    selector_viewport = GraphicsViewport(
        Cell(Int32(cox)), Cell(Int32(coy)), sel_view_w, Cell(@computation Int32(geom[][4])),   # sel_h reactive
        Cell(GraphicsCanvas(scroll_x, Cell(Int32(-coy)), Int32(0), Int32(0),
                            selector_cv, layout_none, true, Cell(nothing))),
        Cell(affine_identity),
        Cell(nothing))

    # The menu button of a strip that does not fit, at the right end of the slot,
    # outside the part that scrolls, on the fill of the strip.
    menu_cv = CellVector(@computation begin
        g = geom[]
        result = Any[]
        g.menu_w > 0 || return result
        _push_panel!(result, g.menu_x, coy, g.menu_w, g.height;
                     fill = _get_part_color(w, :tab_strip_color, p.tab_strip_color))
        side = g.menu_w - g.pad.left - g.pad.right
        _push_icon!(result, p.measure, :chevron_down, g.menu_x + g.pad.left,
                    coy + g.pad.top + (g.height - g.pad.top - g.pad.bottom - side) ÷ 2, side,
                    _get_part_text(w, :tab_text, p.tab_text).color)
        push!(result, GraphicsPointerShape(g.menu_x, coy, g.menu_w, g.height, :pointing_hand))
        result
    end)

    # The line under the tab row runs from the left edge of the padding box to its
    # right edge, and is open under the selected tab, so the tab joins its page.
    rule_cv = CellVector(@computation begin
        g = geom[]
        page_w = 0
        cims = all_cims[]
        idx = _active_idx(get_stored_selection(w), length(cims))
        if 1 <= idx <= length(cims) && cims[idx] !== nothing
            page_w, _ = _compute_page_extent(cims[idx], avail_w_inner, avail_h_inner)
        end
        tab_idx = _active_idx(get_stored_selection(w), length(g.tabs))
        left = cox - box.padding[1]
        right = cox + _get_tabbed_pane_inner_width(g, page_w, avail_w_inner) + box.padding[3]
        y = coy + g.height
        color = p.tab_row_line_stroke.color
        open_from, open_to = right, right
        if !isempty(g.tabs)
            scroll = _tab_scroll_offset(w, g, Int(sel_view_w[]))
            _, _, _, _, tx, rw = g.tabs[tab_idx]
            shown_right = min(right, cox + g.view_w)
            open_from, open_to = clamp(tx - scroll, left, shown_right), clamp(tx + rw - scroll, left, shown_right)
        end
        result = Any[]
        open_from > left && push!(result, GraphicsRect(left, y, open_from - left, g.rule; color))
        right > open_to && push!(result, GraphicsRect(open_to, y, right - open_to, g.rule; color))
        result
    end)

    # The ring over the page, while the document the page shows is selected as a
    # whole. The page's document is in the tree, so its own selection says so.
    ring = make_selection_ring(() -> begin
        cims = all_cims[]
        idx = _active_idx(get_stored_selection(w), length(cims))
        (1 <= idx <= length(cims) && cims[idx] !== nothing) || return nothing
        page = _get_page_document(w, idx)
        _is_whole_selected_page(page) || return nothing
        page_w, page_h = _compute_page_extent(cims[idx], avail_w_inner, avail_h_inner)
        (cox, coy + geom[].page_top, page_w, page_h)
    end, p.graphics_style)

    # A tabbed pane offered an extent reports that extent, not what its strip and
    # its page happen to reach: it bounded them, so its box is its own (§3b).
    inner = _make_canvas(0, 0, Any[
        GraphicsCanvas(box_cv),
        selector_viewport,
        GraphicsCanvas(menu_cv),
        GraphicsCanvas(content_cv),
        GraphicsCanvas(rule_cv),
        ring,
    ])
    # The pane takes its slot on an axis, else what it holds, raised to the
    # minimum of its range. The extent of what it holds is read only in the cells of
    # the extent: a read here makes the cell that prints the pane, such as the build
    # of a split, depend on it, so a change of a size inside the page prints the
    # pane again, and each view state inside it starts over.
    minimum_w = ctx isa PrinterContext ? ctx.minimum_width : nothing
    minimum_h = ctx isa PrinterContext ? ctx.minimum_height : nothing
    extent(slot, own, minimum) =
        slot !== nothing ? Cell(@computation Int32(max(0, Int(slot[])))) :
        minimum === nothing ? Cell(@computation Int32(own[])) :
                              Cell(@computation Int32(max(Int(own[]), Int(minimum[]))))
    canvas = (avail_w === nothing && avail_h === nothing && minimum_w === nothing && minimum_h === nothing) ? inner :
        GraphicsCanvas(Cell(Int32(0)), Cell(Int32(0)),
                       extent(avail_w, getfield(inner, :w), minimum_w), extent(avail_h, getfield(inner, :h), minimum_h),
                       CellVector(Cell[Cell(inner)]),
                       layout_none, true, Cell(nothing))
    # The (x, y, cim) tuples reflow with the reconciled per-tab content iomaps.
    child_iomaps = Cell(@computation Any[(cox, coy + geom[].page_top, cim) for cim in all_cims[] if cim !== nothing])
    WidgetTabbedPaneToGraphicsCanvasIoMap(p, w, canvas, child_iomaps, geometry, name_view, close_iomaps, geom)
end

# The extent of the page of a tabbed pane: the slot offered on each axis, else
# what the content reaches. The content is measured only for an axis with no
# slot, because its size reads every graphic in it: a measure that is not used
# would rebuild the page on every change inside it.
function _compute_page_extent(cim, avail_w_inner, avail_h_inner)
    reach() = get_graphics_size(cim.output)
    (avail_w_inner === nothing ? Int(reach()[1]) : max(0, Int(avail_w_inner[])),
     avail_h_inner === nothing ? Int(reach()[2]) : max(0, Int(avail_h_inner[])))
end

# A page maps as the pane shows it: the open page to the pane's own canvas, a
# page that is not open to nothing, the `selector` of any page to its header in
# the tab strip, its name and a place in it to the text of the name, and the
# `element` of the open page to the content.
function map_reference_forward(p::WidgetTabbedPaneToGraphicsCanvas, iomap, reference)
    reference isa Reference || return nothing
    page = _find_tab_page_place(strip_reference_types(reference))
    page === nothing && return _map_child_forward(iomap, reference)
    index, rest = page
    w = get_iomap_input(iomap)
    w isa WidgetTabbedPane || return nothing
    if rest isa EmptyReference
        active = _tab_index_from_selection(get_stored_selection(w), length(w.selector_element_pairs))
        return index == (active == 0 ? 1 : active) ? EmptyReference() : nothing
    end
    head = get_reference_head(rest)
    # The close button of a tab is the canvas that it printed, in the header.
    head isa FieldReferenceStep && head.name == "close" && return _find_tab_close_reference(iomap, index)
    (head isa FieldReferenceStep && head.name == "selector") || return _map_child_forward(iomap, reference)
    get_reference_tail(rest) isa EmptyReference || return _map_tab_name_forward(p, iomap, index, reference)
    _find_tab_header_reference(iomap, index)
end

# The close button of tab `index`: the canvas that its IO map printed, or `nothing`
# while the strip does not draw it.
function _find_tab_close_reference(iomap, index::Int)
    iomap isa WidgetTabbedPaneToGraphicsCanvasIoMap || return nothing
    close_iomaps = getfield(iomap, :close_iomaps)[]
    (1 <= index <= length(close_iomaps) && close_iomaps[index] !== nothing) || return nothing
    find_node_reference(unwrap_cell(get_iomap_output(iomap)), close_iomaps[index].output; depth = 10)
end

# `selector_element_pairs[i]` and the rest after it, as `(i, rest)`, or `nothing`.
function _find_tab_page_place(reference)
    reference isa ConcreteReference || return nothing
    head = get_reference_head(reference)
    (head isa FieldReferenceStep && head.name == "selector_element_pairs") || return nothing
    rest = get_reference_tail(reference)
    rest isa ConcreteReference || return nothing
    step = get_reference_head(rest)
    (step isa ARangeReferenceStep && is_element_reference_step(step)) || return nothing
    (step.start + 1, get_reference_tail(rest))
end

# The header of tab `index`: the canvas number `index` of the tab strip, which is
# the content of the pane's first viewport.
function _find_tab_header_reference(iomap, index::Int)
    header = _find_tab_header(iomap, index)
    header === nothing ? nothing : find_node_reference(unwrap_cell(get_iomap_output(iomap)), header; depth = 6)
end

# The canvas of the header of tab `index`, or `nothing`. It stands at the origin of
# the strip, which a scroll of `s` moves `s` to the left in the pane.
function _find_tab_header(iomap, index::Int)
    strip = _find_first_viewport_content(unwrap_cell(get_iomap_output(iomap)))
    strip isa GraphicsCanvas || return nothing
    elements = unwrap_cell(getfield(strip, :elements))
    elements isa Union{AbstractVector, CellVector} || return nothing
    count = 0
    for k in 1:length(elements)
        header = unwrap_cell(elements[k])
        header isa GraphicsCanvas || continue
        count += 1
        count == index && return header
    end
    nothing
end

# The part of the input of the pane that the name of tab `index` shows: the
# `selector`, or the `text` of a `WidgetTabLabel`.
_make_tab_name_part(selector::WidgetTabLabel, index::Int) =
    Reference(FieldReferenceStep("selector_element_pairs"), ElementReferenceStep(index),
              FieldReferenceStep("selector"), FieldReferenceStep("text"))
_make_tab_name_part(selector, index::Int) =
    Reference(FieldReferenceStep("selector_element_pairs"), ElementReferenceStep(index),
              FieldReferenceStep("selector"))

# The line of the name of tab `index` and the header that holds it, as
# `(line, header)`, or `nothing`: the text at the place of the name in the header,
# or the text of the view of the name while the name holds the caret.
function _find_tab_name_line(p::WidgetTabbedPaneToGraphicsCanvas, iomap::WidgetTabbedPaneToGraphicsCanvasIoMap,
                             index::Int)
    w = iomap.input
    w isa WidgetTabbedPane || return nothing
    g = _get_strip_geometry(p, w, iomap)
    (1 <= index <= length(g.tabs) && index <= length(w.selector_element_pairs)) || return nothing
    header = _find_tab_header(iomap, index)
    header === nothing && return nothing
    _, _, iw, gap, tx = g.tabs[index]
    name_x = tx + g.pad.left + iw + gap
    part = _make_tab_name_part(w.selector_element_pairs[index].selector, index)
    elements = unwrap_cell(getfield(header, :elements))
    for k in 1:length(elements)
        element = unwrap_cell(elements[k])
        (element isa Union{GraphicsText, GraphicsCanvas} &&
         round(Int, unwrap_cell(getfield(element, :x))) == name_x) || continue
        text = element isa GraphicsText ? element : _find_first_drawn_text(element)
        text === nothing || return (DrawnTextLine(text, part, 0), header)
    end
    nothing
end

# The first text that `canvas` draws, at any depth of its canvases, or `nothing`.
function _find_first_drawn_text(canvas::GraphicsCanvas)
    elements = unwrap_cell(getfield(canvas, :elements))
    elements isa Union{AbstractVector, CellVector} || return nothing
    for k in 1:length(elements)
        element = unwrap_cell(elements[k])
        element isa GraphicsText && return element
        if element isa GraphicsCanvas
            text = _find_first_drawn_text(element)
            text === nothing || return text
        end
    end
    nothing
end

# The place in the canvas of the pane of the name of tab `index` as a whole, its
# text, or of a caret or a range in it, its characters; `nothing` for any other
# reference.
function _map_tab_name_forward(p::WidgetTabbedPaneToGraphicsCanvas, iomap, index::Int, reference)
    iomap isa WidgetTabbedPaneToGraphicsCanvasIoMap || return nothing
    found = _find_tab_name_line(p, iomap, index)
    found === nothing && return nothing
    line, header = found
    header_path = _find_tab_header_reference(iomap, index)
    header_path === nothing && return nothing
    place = strip_reference_types(reference) == strip_reference_types(line.part) ?
            _find_element_path(header, line.text) : map_drawn_caret_forward([line], header, reference)
    place === nothing ? nothing : concat_references(header_path, place)
end

# The caret at the character under `(x, y)`, a point of the pane, in the name of the
# tab there, typed by the pane; `nothing` off a name.
function _find_tab_name_caret(p::WidgetTabbedPaneToGraphicsCanvas, iomap::WidgetTabbedPaneToGraphicsCanvasIoMap,
                              x::Int, y::Int)
    w = iomap.input
    xx = _tab_strip_coordinate(p, w, iomap, x, y)
    xx === nothing && return nothing
    index, part = _find_tab_at_strip_point(_get_strip_geometry(p, w, iomap), xx, y)
    (index > 0 && part === :tab) || return nothing
    found = _find_tab_name_line(p, iomap, index)
    found === nothing && return nothing
    line, header = found
    caret = find_drawn_caret([line], header, xx, y)
    caret === nothing ? nothing : annotate_reference_types(w, caret)
end

# The name of a tab reads like the text of a control (`_read_drawn_control_text`):
# a plain click opens the tab, and only a press with Alt reaches the name. An
# Alt+click puts the caret at the character, a press with Alt starts the drag of
# a range, and a drag moves the end of the range in the name that holds the
# selection. The point of the event is moved into the frame of the header, at the
# origin of the strip. A key in the name goes to the view of the name
# (`_read_tab_name_key`). `nothing` for any other event and off a name.
function _read_tab_name_text(p::WidgetTabbedPaneToGraphicsCanvas, iomap::WidgetTabbedPaneToGraphicsCanvasIoMap, evt)
    w = iomap.input
    w isa WidgetTabbedPane || return nothing
    g = _get_strip_geometry(p, w, iomap)
    if evt isa Union{MouseClick, MouseDown}
        (evt.button === :left && evt.modifiers.alt) || return nothing
        xx = _tab_strip_coordinate(p, w, iomap, evt.x, evt.y)
        xx === nothing && return nothing
        index, part = _find_tab_at_strip_point(g, xx, evt.y)
        (index > 0 && part === :tab) || return nothing
    elseif evt isa Union{DragMove, DragEnd}
        named = _find_tab_name_range(get_stored_selection(w))
        named === nothing && return nothing
        index = named.index
    else
        return nothing
    end
    found = _find_tab_name_line(p, iomap, index)
    found === nothing && return nothing
    line, header = found
    _read_drawn_control_text([line], header, w, shift_event_position(evt, _tab_scroll_offset(w, g, g.view_w), 0))
end

# The content of the first viewport in `canvas`, level by level, at most three
# levels deep.
function _find_first_viewport_content(canvas)
    level = Any[canvas]
    for _ in 1:3
        next = Any[]
        for node in level
            node isa GraphicsCanvas || continue
            elements = unwrap_cell(getfield(node, :elements))
            elements isa Union{AbstractVector, CellVector} || continue
            for k in 1:length(elements)
                child = unwrap_cell(elements[k])
                child isa GraphicsViewport && return unwrap_cell(getfield(child, :content))
                push!(next, child)
            end
        end
        level = next
    end
    nothing
end

# A tabbed pane's input has `.selector_element_pairs[i]` (a Pair whose
# second member is the i-th tab's content widget). The reader prepends
# `selector_element_pairs[i]` to bubbled paths so the active tab is
# encoded; upstream projections (e.g. `PaneGroupToWidgetTabbedPane`)
# decode it. Without a slot index this generic mapper has nothing to add.
function map_reference_backward(p::WidgetTabbedPaneToGraphicsCanvas, iomap, reference)
    point = find_reference_point(reference)
    if point !== nothing
        part = _find_tab_part_at(p, iomap, point)
        return part === nothing ? _map_open_page_point(iomap, point) : part
    end
    # A bare `selector_element_pairs[i]` is a tab-strip click. This projection emits
    # it in its own input coordinates, so it maps back as itself; without the case
    # the generic reader re-targets it to `nothing` and the click is dropped before
    # any upstream projection can read it.
    if reference isa ConcreteReference && reference.head isa FieldReferenceStep &&
       reference.head.name == "selector_element_pairs"
        t = reference.tail
        (t isa ConcreteReference && t.head isa RangeReferenceStep && t.tail isa EmptyReference) &&
            return reference
    end
    return nothing
end

# A point in the page maps into the content of the open page, the one that the
# pane draws: the contents of the other pages are printed, at the same place, but
# not drawn.
function _map_open_page_point(iomap, point)
    iomap isa WidgetTabbedPaneToGraphicsCanvasIoMap || return nothing
    w = iomap.input
    w isa WidgetTabbedPane || return nothing
    pages = w.selector_element_pairs
    isempty(pages) && return nothing
    active = _tab_index_from_selection(get_stored_selection(w), length(pages))
    content = unwrap_cell(pages[active == 0 ? 1 : active].element)
    entries = Any[entry for entry in getfield(iomap, :child_iomaps)[]::Vector
                  if unwrap_cell(get_iomap_input(last(entry))) === content]
    _map_point_to_child(w, entries, point)
end

# The part of the tab whose header is at `point`: its `close` button in the box of
# the button, else its `selector`, the part that the header draws, or `nothing`
# when no header is there.
function _find_tab_part_at(p::WidgetTabbedPaneToGraphicsCanvas, iomap, point)
    iomap isa WidgetTabbedPaneToGraphicsCanvasIoMap || return nothing
    w = iomap.input
    w isa WidgetTabbedPane || return nothing
    strip_x = _tab_strip_coordinate(p, w, iomap, point.x, point.y)
    strip_x === nothing && return nothing
    index, part = _find_tab_at_strip_point(_get_strip_geometry(p, w, iomap), strip_x, point.y)
    index == 0 && return nothing
    annotate_reference_types(w, extend_reference(EmptyReference(), FieldReferenceStep("selector_element_pairs"),
                                                 ElementReferenceStep(index),
                                                 FieldReferenceStep(part === :close ? "close" : "selector")))
end

# The strip-space x of a point that lands in the tab strip, or `nothing` when it
# does not. A tab drawn at screen x sits at strip coordinate `x + scroll`, so every
# strip hit-test starts here.
function _tab_strip_coordinate(p::WidgetTabbedPaneToGraphicsCanvas, w::WidgetTabbedPane,
                               iomap, x::Int, y::Int)
    g = _get_strip_geometry(p, w, iomap)
    (isempty(g.tabs) && g.new_w == 0) && return nothing
    (y >= g.coy && y < g.coy + g.height) || return nothing
    (x >= g.cox && x < g.cox + g.view_w) || return nothing
    x + _tab_scroll_offset(w, g, g.view_w)
end

# How many close buttons wide a tab is at the least, so that the button, which
# covers the end of the name, leaves a part of the tab to press.
const _LEAST_CLOSE_NAME = 2

# The width of the line that marks the place where a dragged tab would land.
const _TAB_DROP_LINE_WIDTH = 2

# The x of the gap `place` of the strip `g`, in strip space: the left edge of the
# first tab for `1`, the right edge of the last tab for `n + 1`, and the middle
# between two tabs for any other place.
function _get_tab_gap_x(g, place::Int)
    tabs = g.tabs
    n = length(tabs)
    place <= 1 && return tabs[1][5]
    place > n && return tabs[n][5] + tabs[n][6]
    left, right = tabs[place - 1], tabs[place]
    (left[5] + left[6] + right[5]) ÷ 2
end

# The place of the strip `g` whose gap is nearest to the strip-space x `xx`: `1`
# before the first tab to `n + 1` after the last.
function _find_tab_drop_place(g, xx::Int)
    n = length(g.tabs)
    n == 0 && return 1
    argmin(place -> abs(_get_tab_gap_x(g, place) - xx), 1:(n + 1))
end

# The 1-based tab at the strip-space point `(xx, yy)`, or 0, and the part of the
# tab there: `:tab` or `:close` (see `_get_tab_part`).
function _find_tab_at_strip_point(g, xx::Int, yy::Int)
    for (i, t) in enumerate(g.tabs)
        tx, rw = t[5], t[6]
        (xx >= tx && xx < tx + rw) || continue
        return (i, _get_tab_part(g, t, xx, yy))
    end
    (0, :tab)
end

# The answer of the close button of tab `index` to `evt`, read in the frame of the
# button. The command of the button closes its tab, so the strip reports it as
# `CloseTabOperation`. Its other answers, such as the write of its `pressed`, name
# the button itself and go up as they are.
function _read_close_button(p::WidgetTabbedPaneToGraphicsCanvas, iomap::WidgetTabbedPaneToGraphicsCanvasIoMap,
                            index::Int, evt)
    w = iomap.input
    close_iomaps = getfield(iomap, :close_iomaps)[]
    (1 <= index <= length(close_iomaps) && close_iomaps[index] !== nothing) || return nothing
    g = _get_strip_geometry(p, w, iomap)
    index <= length(g.tabs) || return nothing
    box = _get_tab_button_box(g, g.tabs[index])
    box === nothing && return nothing
    scroll = _tab_scroll_offset(w, g, g.view_w)
    dx, dy = box[1] - scroll, box[2]
    answer = shift_operation_position(read_child_event(close_iomaps[index], shift_event_position(evt, -dx, -dy)),
                                      dx, dy)
    answer isa InvokeActionOperation ? CloseTabOperation(w, index) : answer
end

# The tab whose close button the pane's mouse target names, or 0.
function _find_mouse_target_close(w::WidgetTabbedPane, n::Int)
    target = get_mouse_target(w)
    index = _tab_index_from_selection(target, n)
    index == 0 && return 0
    rest = target.head isa FieldReferenceStep ? target.tail.tail : target.tail
    (rest isa ConcreteReference && rest.head isa FieldReferenceStep && rest.head.name == "close") ? index : 0
end

# A tabbed pane gives a change to the open page, a pointer gesture at its point in
# the frame of the page, and a key and an operation to the page that the selection
# of the pane is in. The answer of a page comes back rooted at the page,
# `selector_element_pairs[i].element` (`_get_tab_page_steps`). A click, a turn of
# the wheel and a dwell reach the page only where it drew something. A move goes to
# the page that the pointer leaves as well (`_read_tabbed_pane_move`). The strip of
# the tabs is the pane's: a gesture that it takes reaches no page
# (`_find_tab_strip_answer`), and the rules of the pane answer it (`read_gesture`
# below). A change with a route goes to the page that it names, as by default.
function read_intent(p::WidgetTabbedPaneToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetTabbedPaneToGraphicsCanvasIoMap)
    change.route === nothing || return read_routed_child(recursion, change, iomap)
    gesture = change.gesture
    entries = getfield(iomap, :child_iomaps)[]::Vector
    w = iomap.input
    if change.operation === nothing && _positioned_event(gesture)
        gesture isa MouseMove && return Intent(gesture, _read_tabbed_pane_move(p, iomap, entries, gesture))
        _outside_widget(iomap, gesture) && return Intent(gesture, nothing)
        _find_tab_strip_answer(p, iomap, gesture) === nothing ||
            return read_child_intent(p, recursion, change, iomap, nothing)
        return _read_open_tab(p, recursion, change, iomap, entries)
    end
    w isa WidgetTabbedPane || return Intent(gesture, nothing)
    index = _tab_index_from_selection(get_stored_selection(w), length(entries))
    entry = index == 0 ? nothing : entries[index]
    entry === nothing && return read_child_intent(p, recursion, change, iomap, nothing)
    read_child_intent(p, recursion, change, iomap, last(entry), _get_tab_page_steps(w, index))
end

# The answer of the open page to `change`, a pointer gesture, in the frame of the page.
# A press, a release and a move are not hit-tested: a splitter drag inside the open
# page must keep receiving motion even when the cursor strays off the content.
function _read_open_tab(p::WidgetTabbedPaneToGraphicsCanvas, recursion, change::Intent,
                        iomap::WidgetTabbedPaneToGraphicsCanvasIoMap, entries::Vector)
    w = iomap.input
    w isa WidgetTabbedPane || return read_child_intent(p, recursion, change, iomap, nothing)
    index = _active_tab_index(w, length(entries))
    entry = index == 0 ? nothing : entries[index]
    entry === nothing && return read_child_intent(p, recursion, change, iomap, nothing)
    (ox, oy, child) = entry::Tuple{Int,Int,Any}
    canvas = child.output
    canvas isa GraphicsCanvas || return read_child_intent(p, recursion, change, iomap, nothing)
    dx, dy = ox + Int(canvas.x), oy + Int(canvas.y)
    gesture = change.gesture
    gesture isa Union{MouseClick, MouseScroll, MouseDwell} &&
        hit_element_at(canvas, gesture.x - dx, gesture.y - dy) === nothing &&
        return read_child_intent(p, recursion, change, iomap, nothing)
    read_child_in_frame(p, recursion, change, iomap, child, _get_tab_page_steps(w, index);
                        move_in = (x, y) -> (x - dx, y - dy), move_out = (x, y) -> (x + dx, y + dy))
end

# The rules of a tabbed pane. A key while the selection is in the name of a tab goes
# to the text view of the name, over the answer of the page. A gesture that the strip
# of the tabs takes is the strip's (`_find_tab_strip_answer`).
function read_gesture(p::WidgetTabbedPaneToGraphicsCanvas, iomap::WidgetTabbedPaneToGraphicsCanvasIoMap,
                      gesture; answer = nothing)
    if gesture isa Union{KeyDown, KeyPress}
        named = _read_tab_name_key(iomap, gesture)
        named === nothing || return named
    end
    if answer === nothing
        taken = _find_tab_strip_answer(p, iomap, gesture)
        taken === nothing || return something(taken)
    end
    invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, gesture; answer)
end

# The answer of the strip of the tabs to `evt`, as `Some(answer)`, or `nothing` when
# the strip does not take it. A dwell and a right click on a tab are read by the tab
# and the documents around it: the pane draws the header itself, so the backward map
# of the point names it (`read_child_part_gesture`). A left click on the menu button
# opens the menu of the tabs. On a tab, a middle click of a `closable` pane closes the
# tab, as its close button does, and anywhere else in the strip it does nothing; the
# new-tab button opens a tab; a click on the close button is the button's; a click on
# a tab selects it. A wheel over the strip scrolls it horizontally (the strip is a
# horizontal row, so a vertical wheel maps to a horizontal motion); Ctrl and the wheel
# never scroll it. The open tab is kept as the tab of the turn, so the strip stays
# where the turn puts it, also when the open tab goes out of view. A left button down
# or up on the close button is the button's, and a left button down on a tab of a
# `draggable` pane grabs it: the projection that owns the tabs runs the drag from
# there, because only it knows where a tab may be dropped. A `DragOver` or a
# `DragDrop` over the strip answers the place of the nearest gap.
function _find_tab_strip_answer(p::WidgetTabbedPaneToGraphicsCanvas,
                                iomap::WidgetTabbedPaneToGraphicsCanvasIoMap, evt)
    w = iomap.input
    w isa WidgetTabbedPane || return nothing
    text = _read_tab_name_text(p, iomap, evt)
    text === nothing || return Some(text)
    if is_outward_gesture(evt)
        _find_tab_part_at(p, iomap, (x = evt.x, y = evt.y)) === nothing && return nothing
        return Some(read_child_part_gesture(iomap, evt))
    end
    if evt isa MouseClick
        g = _get_strip_geometry(p, w, iomap)
        evt.button === :left && g.menu_w > 0 && g.menu_x <= evt.x < g.menu_x + g.menu_w &&
            g.coy <= evt.y < g.coy + g.height && return Some(_make_tab_menu_operation(w, g))
        xx = _tab_strip_coordinate(p, w, iomap, evt.x, evt.y)
        xx === nothing && return nothing
        if evt.button === :middle
            index, _ = _find_tab_at_strip_point(g, xx, evt.y)
            return Some((index > 0 && w.closable === true) ? CloseTabOperation(w, index) : nothing)
        end
        # The new-tab button first: it follows the last tab, so no tab box can claim it.
        g.new_w > 0 && xx >= g.new_x && xx < g.new_x + g.new_w && return Some(OpenTabOperation(w))
        index, part = _find_tab_at_strip_point(g, xx, evt.y)
        index > 0 && part === :close && return Some(_read_close_button(p, iomap, index, evt))
        # A tab click is a selection change, nothing more. Emitted as this pane's own
        # local path, so the ordinary re-targeting carries it to the document root:
        # the walk then starts high enough to see a sibling group and mark it dormant,
        # which a widget-rooted write never could.
        index > 0 && return Some(_keep_tab_scroll(w, _tab_scroll_offset(w, g, g.view_w),
                                                  ReplaceSelectionOperation(Reference(
                                                      FieldReferenceStep("selector_element_pairs"),
                                                      ElementReferenceStep(index)))))
        return nothing
    end
    if evt isa MouseScroll
        g = _get_strip_geometry(p, w, iomap)
        (!evt.modifiers.ctrl && !isempty(g.tabs) && g.coy <= evt.y < g.coy + g.height) || return nothing
        view_w = g.view_w
        max_s = max(0, g.strip_w - view_w)
        max_s > 0 || return nothing
        step, _ = _text_size(p.measure, p.font, "M")
        delta = evt.dx != 0 ? evt.dx : -evt.dy
        s = _tab_scroll_offset(w, g, view_w)
        new_s = clamp(s + delta * step, 0, max_s)
        return Some(CompoundOperation(Any[_write_view_state(w, "tab_scroll", new_s),
                                          _write_view_state(w, "scrolled_tab", _find_open_tab(w, length(g.tabs)))]))
    end
    if (evt isa MouseDown || evt isa MouseUp) && evt.button === :left
        xx = _tab_strip_coordinate(p, w, iomap, evt.x, evt.y)
        xx === nothing && return nothing
        index, part = _find_tab_at_strip_point(_get_strip_geometry(p, w, iomap), xx, evt.y)
        index > 0 && part === :close && return Some(_read_close_button(p, iomap, index, evt))
        evt isa MouseDown && w.draggable === true && index > 0 && return Some(DragTabOperation(w, index))
    end
    # A drag that carries a thing: the pointer over the strip is at the place of its
    # nearest gap, and the projection that owns the tabs reads what that means.
    if evt isa Union{DragOver, DragDrop} && !is_drag_leave(evt) && w.draggable === true
        xx = _tab_strip_coordinate(p, w, iomap, evt.x, evt.y)
        xx === nothing && return nothing
        return Some(DropTabOperation(w, _find_tab_drop_place(_get_strip_geometry(p, w, iomap), xx)))
    end
    nothing
end

# A key while the selection is in the name of a tab: the answer of the text view
# that draws the name, as an answer of the pane at
# `selector_element_pairs[i].selector.text{s:e}`. The text domain edits the name
# and moves its caret as in every text. A name is one line, so an edit of the
# lines (`changes_lines`) is no answer, and the key goes on.
function _read_tab_name_key(iomap::WidgetTabbedPaneToGraphicsCanvasIoMap, key)
    w = iomap.input
    found = _find_tab_name_range(get_stored_selection(w))
    (found === nothing || !(1 <= found.index <= length(w.selector_element_pairs))) && return nothing
    view = iomap.name_view
    view === nothing && return nothing
    part = _make_tab_name_part(w.selector_element_pairs[found.index].selector, found.index)
    _map_tab_name_operation(view.input.viewed, part, read_intent(view.projection, nothing, Intent(key), view).operation)
end

# The answer of the text view `view` of the name `part` of a tab, as an answer of
# the pane, or `nothing` when a part of it has no place in the name.
_map_tab_name_operation(view::TextBlock, part::Reference, ::Nothing) = nothing

function _map_tab_name_operation(view::TextBlock, part::Reference, operation::CompoundOperation)
    members = Any[_map_tab_name_operation(view, part, member) for member in operation.operations]
    any(isnothing, members) ? nothing : CompoundOperation(members)
end

function _map_tab_name_operation(view::TextBlock, part::Reference, operation::ReplacePathOperation)
    path = _map_tab_name_reference(view, part, get_operation_path(operation))
    path === nothing ? nothing : make_path_operation(operation, path)
end

function _map_tab_name_operation(view::TextBlock, part::Reference, operation::ReplaceRangeOperation)
    changes_lines(operation) && return nothing
    place = _map_tab_name_reference(view, part, operation.reference)
    place === nothing ? nothing : ReplaceStringRangeOperation(place, operation.replacement)
end

_map_tab_name_operation(view::TextBlock, part::Reference, operation) = nothing

# A place of the text view of the name `part` of a tab, in either form that a text
# takes, as the place in the name, in the direction of the range.
function _map_tab_name_reference(view::TextBlock, part::Reference, reference)
    reference === nothing && return nothing
    range = get_flat_range(view, reference)
    range === nothing && return nothing
    direction = range[1] == range[2] ? :forward : get_range_direction(strip_reference_types(reference))
    concat_references(part, ConcreteReference(RangeReferenceStep(range[1], range[2], direction), EmptyReference()))
end

# The steps from a tabbed pane to the document that tab `idx` shows: a
# `WidgetTabPage` holds it in its `element`. The answer of a page comes back rooted
# by them, and the decoder of a pane, `PaneToWidget`, reads a path with the step
# `.element` and without it (`_after_element_step`).
function _get_tab_page_steps(widget::WidgetTabbedPane, idx::Int)
    steps = (FieldReferenceStep("selector_element_pairs"),
             RangeReferenceStep(idx - 1, idx))
    widget.selector_element_pairs[idx] isa WidgetTabPage ?
        (steps..., FieldReferenceStep("element")) : steps
end

# A move of the pointer. The open page gets a move off it first when the
# pane's own mouse target is in that page and the point is not, and so does a
# close button that the pointer leaves, so a press that was released off it ends.
# Then the part at the point answers: a tab header is its `selector`, a close
# button is its `close`, and the open page reads the move itself.
function _read_tabbed_pane_move(p::WidgetTabbedPaneToGraphicsCanvas, iomap::WidgetTabbedPaneToGraphicsCanvasIoMap,
                                child_iomaps::Vector, evt::MouseMove)
    w = iomap.input
    w isa WidgetTabbedPane || return nothing
    answer = _read_tabbed_pane_move_answer(p, iomap, child_iomaps, evt)
    left = _find_mouse_target_close(w, length(child_iomaps))
    (left == 0 || _is_close_button_target(answer, left)) && return answer
    join_move_answers(_read_close_button(p, iomap, left, evt), answer)
end

# Whether `answer` puts the mouse target on the close button of tab `index`.
function _is_close_button_target(answer, index::Int)
    answer isa ReplaceMouseTargetOperation || return false
    place = _find_tab_page_place(strip_reference_types(get_operation_path(answer)))
    place === nothing && return false
    i, rest = place
    i == index && rest isa ConcreteReference && rest.head isa FieldReferenceStep && rest.head.name == "close"
end

function _read_tabbed_pane_move_answer(p::WidgetTabbedPaneToGraphicsCanvas, iomap::WidgetTabbedPaneToGraphicsCanvasIoMap,
                                       child_iomaps::Vector, evt::MouseMove)
    w = iomap.input
    active = _active_tab_index(w, length(child_iomaps))
    entry = active == 0 ? nothing : child_iomaps[active]
    new_answer = nothing
    on_page = false
    if !_outside_widget(iomap, evt)
        header = _find_tab_part_at(p, iomap, (x = evt.x, y = evt.y))
        if header !== nothing
            # On a name, the part under the pointer is the character there, and
            # the header lights from the start of the path.
            new_answer = ReplaceMouseTargetOperation(something(_find_tab_name_caret(p, iomap, evt.x, evt.y), header))
        elseif entry !== nothing
            (ox, oy, cim) = entry::Tuple{Int,Int,Any}
            canvas = cim.output
            if canvas isa GraphicsCanvas
                lx, ly = evt.x - ox - Int(canvas.x), evt.y - oy - Int(canvas.y)
                if hit_element_at(canvas, lx, ly) !== nothing
                    on_page = true
                    answer = shift_operation_position(read_child_move(cim, shift_event_position(evt, lx - evt.x, ly - evt.y)),
                                                      evt.x - lx, evt.y - ly)
                    new_answer = reroot_operation(answer, _get_tab_page_steps(w, active))
                end
            end
        end
    end
    (entry === nothing || on_page || _find_mouse_target_page(w, length(child_iomaps)) != active) &&
        return new_answer
    old_answer = read_child_leave(last(entry), evt, get_child_frame_offset(entry)...)
    join_move_answers(reroot_operation(old_answer, _get_tab_page_steps(w, active)), new_answer)
end

# The tab of the part that the pane's mouse target names, or 0, and whether that
# part is the header of the tab: its `selector`, or its `close` button in it.
function _find_mouse_target_tab(w::WidgetTabbedPane, n::Int)
    target = get_mouse_target(w)
    index = _tab_index_from_selection(target, n)
    index == 0 && return (0, false)
    rest = target.head isa FieldReferenceStep ? target.tail.tail : target.tail
    (index, rest isa ConcreteReference && rest.head isa FieldReferenceStep &&
            rest.head.name in ("selector", "close"))
end

# The tab whose page holds the part that the pane's mouse target names, or 0. A
# header is not in the page.
function _find_mouse_target_page(w::WidgetTabbedPane, n::Int)
    index, is_header = _find_mouse_target_tab(w, n)
    is_header ? 0 : index
end

# Whether the pointer is on the header of tab `i` of the `n` tabs of the pane.
_is_tab_header_under_pointer(w::WidgetTabbedPane, i::Int, n::Int) =
    _find_mouse_target_tab(w, n) == (i, true)

# The 1-based tab a tabbed pane's selection points at, or 0 when there is no
# tab selection. Accepts the forward-projected widget shape
# `selector_element_pairs[i].<rest>` (written by the printer when the document
# selection lands inside a tab) as well as the bare `[i]` shorthand a tab-strip
# click writes.
function _tab_index_from_selection(sel, n::Int)
    sel isa ConcreteReference || return 0
    h = sel.head
    if h isa FieldReferenceStep && h.name == "selector_element_pairs"
        t = sel.tail
        (t isa ConcreteReference && t.head isa RangeReferenceStep) || return 0
        i = t.head.start + 1
    elseif h isa RangeReferenceStep
        i = h.start + 1
    else
        return 0
    end
    1 <= i <= n ? i : 0
end

function _active_tab_index(w::WidgetTabbedPane, n::Int)
    n == 0 && return 0
    i = _tab_index_from_selection(get_stored_selection(w), n)
    i == 0 ? 1 : i
end

# The document tab `idx` shows, or `nothing`.
function _get_page_document(widget::WidgetTabbedPane, idx::Int)
    pairs = widget.selector_element_pairs
    (1 <= idx <= length(pairs)) || return nothing
    page = pairs[idx]
    page isa WidgetTabPage ? page.element : page
end

# Whether a page's document is selected as a whole. A control draws its own
# focus ring, so its page draws none.
_is_whole_selected_page(page) =
    page isa Document && hasfield(typeof(page), :selection) && !is_focusable_document(page) &&
    page.selection isa EmptyReference

# The viewport extent of a viewport on one axis. It is the offer when it has one —
# an authored size or the slot the parent gave. With neither, it is the content's
# own extent between the `minimum` and the `maximum` of its range, each a cell or
# `nothing`: an edge cuts the content, and the viewport scrolls the rest.
function _pane_extent(offer, content_cell, minimum = nothing, maximum = nothing)
    offer !== nothing && return offer
    Cell(@computation begin
        extent = content_cell === nothing ? 0 : max(0, Int(content_cell[]))
        minimum === nothing || (extent = max(extent, Int(minimum[])))
        maximum === nothing || (extent = min(extent, Int(maximum[])))
        Int32(extent)
    end)
end

# ── WidgetScrollPane ────────────────────────────────────────────────────────

# How far down a pane shows its content, in pixels. The printer draws the content
# at this offset and the reader routes a pointer event by it, so a press lands on
# what is drawn under it.
#
# A pane that follows the end shows the end, whatever `scroll_position` holds. A
# stored offset is clamped as it is read, because the content can shrink under a
# position that was valid when it was written. A list has no extent to clamp
# against along its axis: its offset is measured from the head of the list, in
# either direction, and following an end it does not have means staying where it
# is. The ends that a list does have stop it, once the walk from the head reaches
# them (`_clamp_to_list_ends`). A list that runs to the side has its extent down,
# and the pane clamps to it.
#
# `revealed` is the offset that shows the selection when the pane starts, or
# `nothing` (`_get_pane_stored_scroll`).
function _pane_scroll_y(w::WidgetScrollPane, content::GraphicsCanvas, view_h::Integer, revealed = nothing)
    y = _get_pane_stored_scroll(w, revealed)[2]
    if is_infinite_canvas(content)
        _find_list_canvas(content, :y) === nothing &&
            return clamp(y, 0, max(0, Int(content.h) - Int(view_h)))
        return _clamp_to_list_ends(content, y, Int(view_h), :y)
    end
    room = max(0, Int(content.h) - Int(view_h))
    getfield(w, :follow_end)[] === true && return room
    clamp(y, 0, room)
end

# How far to the side a pane shows its content, in pixels. A stored offset is
# clamped as it is read, as the offset down is, because the content can shrink
# under it, as a graph does when its zoom goes out. A list that runs to the side
# stops at its ends as it is read, as a list that runs down does.
function _pane_scroll_x(w::WidgetScrollPane, content::GraphicsCanvas, view_w::Integer, revealed = nothing)
    x = _get_pane_stored_scroll(w, revealed)[1]
    is_infinite_canvas(content) && _find_list_canvas(content, :x) !== nothing &&
        return _clamp_to_list_ends(content, x, Int(view_w), :x)
    clamp(x, 0, max(0, Int(content.w) - Int(view_w)))
end

# The offset that a pane scrolls from, `(x, y)`, before the clamp: its scroll
# position, or `revealed`, the offset that shows the selection of its content when
# the pane starts, while the pane holds the position that it starts with
# (`revealed_position`). The first scroll writes a new position, so the pane then
# scrolls from where the person puts it.
function _get_pane_stored_scroll(w::WidgetScrollPane, revealed)
    point = getfield(w, :scroll_position)[]::Point2D
    (revealed === nothing || getfield(w, :revealed_position)[] !== point) && return (Int(point.x[]), Int(point.y[]))
    revealed
end

# The offset that shows the selection when the pane of `iomap` starts, or `nothing`.
_get_pane_revealed_scroll(iomap::WidgetScrollPaneToGraphicsCanvasIoMap) = iomap.revealed_scroll

# The cell of the offset at which a pane shows the selection of its content when it
# starts, `(x, y)`, or `nothing` while the selected part has no box. The offset is
# found once, the first time the part has a box in a view that has an extent, and
# then holds, so a later move of the selection, such as a click, does not move the
# view.
function _make_pane_revealed_scroll(p, w::WidgetScrollPane, content_iomap, parts, vw_cell, vh_cell)
    found = Ref{Any}(nothing)
    Cell(@computation begin
        found[] === nothing && (found[] = _find_pane_revealed_scroll(p, w, content_iomap, parts, vw_cell, vh_cell))
        found[]
    end)
end

function _find_pane_revealed_scroll(p, w::WidgetScrollPane, content_iomap, parts, vw_cell, vh_cell)
    content = w.content
    content isa Document || return nothing
    path = get_selection(content)
    path isa Reference || return nothing
    view_w, view_h = parts === nothing ? (Int(vw_cell[]), Int(vh_cell[])) : (Int(parts.view_w[]), Int(parts.view_h[]))
    (view_w > 0 && view_h > 0) || return nothing
    box = _find_pane_part_box(p, content_iomap, parts, path)
    box === nothing && return nothing
    start = getfield(w, :revealed_position)[]::Point2D
    (_compute_revealed_offset(Int(start.x[]), view_w, box[1], box[3]),
     _compute_revealed_offset(Int(start.y[]), view_h, box[2], box[4]))
end

# The offset of a view of `size` at `offset` that shows a part from `start` of
# `extent` when a pane starts: the same offset when the part shows, else the offset
# that puts the part in the middle of the view, or its start when it is longer than
# the view.
function _compute_revealed_offset(offset::Int, size::Int, start::Int, extent::Int)
    (start >= offset && start + extent <= offset + size) && return offset
    extent >= size && return start
    max(0, start - (size - extent) ÷ 2)
end

# The box of the part at `path`, a path of the input of the content of a pane, in
# the canvas that the pane scrolls: `(left, top, width, height)` from the origin of
# that canvas, the center of the parts for a content that the pane takes apart.
# `nothing` when the part has no image there.
function _find_pane_part_box(p, content_iomap, parts, path::Reference)
    image = map_reference_forward(content_iomap.projection, content_iomap, path)
    image === nothing && return nothing
    canvas = content_iomap.output
    if parts !== nothing
        (image isa ConcreteReference && image.head isa FieldReferenceStep &&
         image.head.name == String(SCROLL_LAYOUT_PARTS[_PANE_CENTER])) || return nothing
        canvas, image = parts.canvases[_PANE_CENTER], image.tail
    end
    canvas isa GraphicsCanvas || return nothing
    box = find_reference_box(canvas, image)
    box === nothing && return nothing
    (round(Int, box.x) - Int(canvas.x), round(Int, box.y) - Int(canvas.y), round(Int, box.width),
     round(Int, box.height))
end

# The canvas whose elements are a list that runs along `axis` (`:y` down, `:x`
# to the side), with its start on that axis in the coordinates of `content`. It
# is `content` itself, which the pane places at its own origin, or the first of
# its element canvases whose list runs that way. `nothing` when no list runs
# along `axis`.
function _find_list_canvas(content::GraphicsCanvas, axis::Symbol)
    layout = axis === :y ? layout_vertical : layout_horizontal
    start(canvas) = Int(axis === :y ? canvas.y : canvas.x)
    content.elements isa ListNode &&
        return content.layout == layout ? (content, start(content)) : nothing
    for element in content.elements
        (element isa GraphicsCanvas && element.elements isa ListNode && element.layout == layout) ||
            continue
        return (element, start(element))
    end
    nothing
end

# The start and the end of one element of a list along `axis`, in the
# coordinates of the list, or `nothing` for an element that has no extent of
# its own.
function _get_list_element_span(element, axis::Symbol)
    position, extent = axis === :y ? (:y, :h) : (:x, :w)
    (hasfield(typeof(element), position) && hasfield(typeof(element), extent)) || return nothing
    first_edge = Int(getproperty(element, position))
    (first_edge, first_edge + Int(getproperty(element, extent)))
end

# `offset` clamped to the ends of the list that `content` draws along `axis`,
# where a walk from the head reaches them. The last child does not come short of
# the far edge of the viewport, and the first child does not pass the near
# edge. The first child wins, so a list shorter than the viewport starts at its
# start. Each walk stops at an edge of the viewport, so it reads the children
# that a renderer reads to draw them.
function _clamp_to_list_ends(content::GraphicsCanvas, offset::Int, view::Int, axis::Symbol = :y)
    found = _find_list_canvas(content, axis)
    found === nothing && return offset
    list, start = found
    node = list.elements
    while true
        span = _get_list_element_span(node.value, axis)
        span === nothing && return offset
        far_edge = start + span[2]
        far_edge >= offset + view && break
        following = node.next
        if following === nothing
            offset = far_edge - view
            break
        end
        node = following
    end
    node = list.elements
    while true
        span = _get_list_element_span(node.value, axis)
        span === nothing && return offset
        near_edge = start + span[1]
        near_edge <= offset && break
        preceding = node.prev
        if preceding === nothing
            offset = near_edge
            break
        end
        node = preceding
    end
    offset
end

# The extent of the content of a pane along `axis`, which the viewport takes
# there when the pane has no offer on that axis: `extent`, the cell of the extent
# of the content, or, for a content that draws a list along `axis` under an
# `edge`, the extent of the list up to the edge (`_measure_list_extent`).
function _get_listed_content_extent(offer, content_canvas, extent, edge, axis::Symbol)
    (offer === nothing && edge !== nothing && content_canvas !== nothing) || return extent
    Cell(@computation begin
        canvas = content_canvas[]
        _has_no_extent_along(canvas, axis) || return extent[]
        Int32(_measure_list_extent(canvas, axis, Int(edge[])))
    end)
end

# The extent along `axis` of the list that `content` draws, from the start of
# `content`, when a walk from the head reaches both ends of the list within
# `edge`; else `edge`. So a list that ends before the edge takes only its
# children. Each walk stops at the edge, so it reads the children that a
# renderer reads to draw the list.
function _measure_list_extent(content::GraphicsCanvas, axis::Symbol, edge::Int)
    list, start = _find_list_canvas(content, axis)
    head = list.elements
    span = _get_list_element_span(head.value, axis)
    span === nothing && return edge
    near, far = span
    node = head
    while (following = node.next) !== nothing
        start + far - near >= edge && return edge
        node = following
        span = _get_list_element_span(node.value, axis)
        span === nothing && return edge
        far = span[2]
    end
    node = head
    while (preceding = node.prev) !== nothing
        start + far - near >= edge && return edge
        node = preceding
        span = _get_list_element_span(node.value, axis)
        span === nothing && return edge
        near = span[1]
    end
    min(edge, start + far - near)
end

# ── The parts of a ScrollLayout in a scroll pane ────────────────────────────
#
# A content whose output is a `ScrollLayout` gives the pane its parts. The pane
# puts each part in a viewport of its own, in three columns and three rows of its
# view: the left and the right column as wide as the parts in them, the top and
# the bottom row as high as the parts in them, and the center viewport the rest.
# The one offset of the pane moves the center on both axes, the top and the bottom
# edge by its `x`, the left and the right edge by its `y`, and no corner. The
# center is the canvas that the pane scrolls: its extent and its list limit the
# offset, as the extent and the list of a canvas content do.
#
# The content reads a point in the frame in which `LayoutToGraphics` puts the
# parts together (`get_scroll_layout_place`), so it reads one frame in a pane and
# at the end of a chain alike.

# The index of the center in `SCROLL_LAYOUT_PARTS`.
const _PANE_CENTER = findfirst(==(:center), SCROLL_LAYOUT_PARTS)

# The parts that a pane takes apart. `canvases` holds the canvas of each part of
# `SCROLL_LAYOUT_PARTS`, or `nothing`; a part that is no canvas is not drawn.
# `extents` is what `compute_scroll_layout_extents` gives for all the parts, the
# frame in which the content reads a point, and `edges` the extents of the bands
# around the center, which the view of the center is reduced by: a part gives
# only its extent across the band that it decides, so `edges` never reads an
# extent that can follow the center, whose width comes from the width that the
# pane offers. A gutter is as high as the lines beside it, and their height
# depends on that width.
# The printer fills in `elements`, the index of the viewport of each part among
# the elements of the pane, 0 for none, and `view_w` and `view_h`, the cells of
# the extent of the center viewport.
mutable struct _PaneParts
    canvases::Vector{Any}
    extents::Cell
    edges::Cell
    elements::Vector{Int}
    view_w::Any
    view_h::Any
end

function _make_pane_parts(layout::ScrollLayout)
    canvases = Any[]
    for part in SCROLL_LAYOUT_PARTS
        canvas = getproperty(layout, part)
        push!(canvases, canvas isa GraphicsCanvas ? canvas : nothing)
    end
    sizes() = Any[canvas === nothing ? nothing : (Int(canvas.w), Int(canvas.h)) for canvas in canvases]
    function band_sizes()
        out = Any[]
        for (index, canvas) in enumerate(canvases)
            column, row = get_scroll_layout_cell(index)
            push!(out, canvas === nothing ? nothing :
                       (column == 2 ? 0 : Int(canvas.w), row == 2 ? 0 : Int(canvas.h)))
        end
        out
    end
    _PaneParts(canvases,
               Cell(@computation compute_scroll_layout_extents(sizes())),
               Cell(@computation compute_scroll_layout_extents(band_sizes())),
               zeros(Int, length(canvases)), nothing, nothing)
end

# What the parts around the center take from the view of the pane: the width of
# the left and the right column, and the height of the top and the bottom row.
function _get_pane_part_insets(parts::_PaneParts)
    widths, heights = parts.edges[]
    (widths[1] + widths[3], heights[1] + heights[3])
end

# The start and the extent of band `band` (1 near, 2 middle, 3 far) of the view
# of a pane along one axis: the near and the far band are as large as the parts
# in them, `extents`, and the middle band, the view of the center, is `view`.
_get_pane_band_start(band::Int, extents, view::Int) =
    band == 1 ? 0 : band == 2 ? extents[1] : extents[1] + view
_get_pane_band_extent(band::Int, extents, view::Int) =
    band == 1 ? extents[1] : band == 2 ? view : extents[3]

# How far the pane scrolls the center, `(x, y)`.
function _get_pane_part_scroll(w::WidgetScrollPane, parts::_PaneParts, revealed = nothing)
    center = parts.canvases[_PANE_CENTER]
    center === nothing && return (0, 0)
    (_pane_scroll_x(w, center, Int(parts.view_w[]), revealed), _pane_scroll_y(w, center, Int(parts.view_h[]), revealed))
end

# A coordinate of the view of a pane along one axis, in the frame in which the
# parts are put together: the near band stays, the middle band moves by the
# scroll, and the far band follows the middle band of the parts, `middle`, in
# place of the view. `_move_out_of_parts` is its inverse.
function _move_into_parts(v::Int, near::Int, view::Int, scroll::Int, middle::Int)
    v < near && return v
    v < near + view && return v + scroll
    v - view + middle
end

function _move_out_of_parts(a::Int, near::Int, view::Int, scroll::Int, middle::Int)
    a < near && return a
    a < near + middle && return a - scroll
    a - middle + view
end

# Put each part of `parts` in a viewport of its own, at its band of the view of
# the pane, moved by the scroll on the axes on which the part scrolls.
function _push_pane_part_viewports!(elems::Vector, w::WidgetScrollPane, parts::_PaneParts,
                                    cox::Int, coy::Int, vw_cell::Cell, vh_cell::Cell, revealed)
    scroll = Cell(@computation _get_pane_part_scroll(w, parts, revealed === nothing ? nothing : revealed[]))
    for (index, canvas) in enumerate(parts.canvases)
        canvas === nothing && continue
        column, row = get_scroll_layout_cell(index)
        x = Cell(@computation Int32(cox + _get_pane_band_start(column, parts.edges[][1], Int(parts.view_w[]))))
        y = Cell(@computation Int32(coy + _get_pane_band_start(row, parts.edges[][2], Int(parts.view_h[]))))
        view_w = Cell(@computation Int32(_get_pane_band_extent(column, parts.edges[][1], Int(parts.view_w[]))))
        view_h = Cell(@computation Int32(_get_pane_band_extent(row, parts.edges[][2], Int(parts.view_h[]))))
        offset_x = column == 2 ? Cell(@computation Int32(-scroll[][1])) : Cell(Int32(0))
        offset_y = row == 2 ? Cell(@computation Int32(-scroll[][2])) : Cell(Int32(0))
        held_elements = getfield(canvas, :elements)
        held = held_elements isa CellVector ? held_elements : CellVector(Cell[Cell(canvas)])
        push!(elems, GraphicsViewport(x, y, view_w, view_h,
                                      Cell(GraphicsCanvas(offset_x, offset_y, Int32(0), Int32(0), held,
                                                          layout_none, true, Cell(nothing))),
                                      Cell(affine_identity), Cell(nothing)))
        parts.elements[index] = length(elems)
    end
end

# The parts that a pane takes apart, or `nothing`; a transform pane has none.
_get_pane_parts(iomap) = nothing
_get_pane_parts(iomap::WidgetScrollPaneToGraphicsCanvasIoMap) = iomap.parts

# The canvas that a pane scrolls on both axes: the center of its parts, or the
# canvas of its content.
function _get_pane_scroll_canvas(iomap::WidgetScrollPaneToGraphicsCanvasIoMap)
    iomap.parts === nothing || return iomap.parts.canvases[_PANE_CENTER]
    iomap.content_iomap === nothing ? nothing : iomap.content_iomap.output
end

# The view in which a pane scrolls its canvas: the view of the center of its
# parts, or its whole view.
function _get_pane_scroll_view(p, iomap::WidgetScrollPaneToGraphicsCanvasIoMap)
    parts = iomap.parts
    parts === nothing || return (Int(parts.view_w[]), Int(parts.view_h[]))
    tx, ty = _get_inset_total(_get_box_geometry(iomap))
    (max(0, Int(iomap.output.w[]) - tx), max(0, Int(iomap.output.h[]) - ty))
end

# Whether the point `(x, y)` of the frame of the content of a pane lands on
# something that the content drew: on the canvas of the content, or on the part
# at the point.
function _is_pane_content_hit(iomap, x::Int, y::Int)
    canvas = iomap.content_iomap === nothing ? nothing : iomap.content_iomap.output
    canvas isa GraphicsCanvas && hit_element_at(canvas, x, y) !== nothing
end

function _is_pane_content_hit(iomap::WidgetScrollPaneToGraphicsCanvasIoMap, x::Int, y::Int)
    parts = iomap.parts
    parts === nothing && return @invoke _is_pane_content_hit(iomap::Any, x::Int, y::Int)
    widths, heights = parts.extents[]
    index = find_scroll_layout_part_at(x, y, widths, heights)
    index === nothing && return false
    canvas = parts.canvases[index]
    canvas === nothing && return false
    place_x, place_y = get_scroll_layout_place(index, widths, heights)
    hit_element_at(canvas, x - place_x, y - place_y) !== nothing
end

# A reference into the parts that the content answered, `part/...`, as the
# reference of the node that draws it: the canvas in the viewport of the part.
function _map_pane_part_forward(iomap, parts::_PaneParts, inner)
    inner isa ConcreteReference || return nothing
    head = inner.head
    head isa FieldReferenceStep || return nothing
    index = findfirst(part -> String(part) == head.name, SCROLL_LAYOUT_PARTS)
    index === nothing && return nothing
    k = parts.elements[index]
    k == 0 && return nothing
    elements = unwrap_cell(getfield(unwrap_cell(get_iomap_output(iomap)), :elements))
    body = unwrap_cell(elements[k])
    held = find_node_reference(getfield(body, :content), parts.canvases[index]; depth = 1)
    rest = held === nothing ? inner.tail : concat_references(held, inner.tail)
    ConcreteReference(FieldReferenceStep("elements"),
        ConcreteReference(RangeReferenceStep(k - 1, k),
            ConcreteReference(FieldReferenceStep("content"), rest)))
end

# The shape of a scroll pane that is given `space`: the space is a part of its
# padding, inside its border. So the pane cuts its content inside the space on
# every side, at every scroll position, and its bars, which lie at the inner edge
# of the border, stay at its outer edge.
function _compute_scroll_pane_geometry(p::WidgetScrollPaneToGraphicsCanvas, w::WidgetScrollPane,
                                       space::NTuple{4, Int})
    box = _compute_box_geometry(p, w, _NO_SPACE)
    BoxGeometry(_NO_SPACE, box.margin, box.border, box.padding .+ space)
end

# The view of a viewport as the edge of the range that it offers its content on an
# axis where the content fits: a second cell that holds the number of the minimum,
# so the range is bounded with a minimum and gives no slot (`layout-rules.md` §3).
# A content takes at least the view and wraps at it, and a content that can not
# fit stays larger, because the viewport scrolls it; a widget takes an exact size
# and cuts, so an exact offer would leave the viewport nothing to scroll.
_make_view_edge(view::Cell) = Cell(@computation Int32(Int(view[])))

function print_document(p::WidgetScrollPaneToGraphicsCanvas, recursion, w::WidgetScrollPane,
                        ctx::PrinterContext)
    w.visible == false &&
        return WidgetScrollPaneToGraphicsCanvasIoMap(p, w, _empty_canvas(), nothing, Any[], nothing, nothing,
                                                     _NO_BOX_GEOMETRY)
    pos = w.position
    sz  = w.size
    px = pos isa Point2D ? _sc(Int(pos.x[])) : 0
    py = pos isa Point2D ? _sc(Int(pos.y[])) : 0
    # Viewport extent, by the one rule every widget follows: an authored size
    # wins, then the extent the parent offered, then the extent of the content.
    # The extent is held as a `Cell` so reads are deferred: the parent layout may
    # not have built its allocation cell yet when we recurse.
    #
    # An authored size wins because a caller that wrote one meant it. A card sets
    # its panes' size precisely so they do not grow with what they hold, and an
    # offer that overrode it would take that away.
    #
    # The size is read one axis at a time, and 0 on an axis authors nothing on
    # it (`layout-rules.md` §1). So a pane that authors its height and a width of
    # 0 has a fixed height and takes the width its parent offers.
    #
    # On an axis with no authored size and no offer, the pane passes its range on
    # to the content, lets the content size itself, and takes the content between
    # the minimum and the maximum of its range (`layout-rules.md` §1): it
    # stops at an edge that cuts and scrolls the rest, and with no edge it is as
    # large as its content. This is what keeps a pane that clips one axis — a
    # collapsed card body, clipped to a fixed height — as wide as its content on
    # the other. The two cases cannot form a cycle: a clipped axis offers a cell
    # that the content reads, and an unclipped axis reads a cell that the content
    # produces.
    #
    # An authored extent is read inside the cell, so a pane whose size is a
    # computed cell — a tree pane that grows as its rows open — follows it after
    # the first print as well.
    #
    # The pane takes the space that it is given as a part of its padding
    # (`_compute_scroll_pane_geometry`), so it cuts its content inside the space.
    space = _get_given_space(ctx)
    geometry = Cell(@computation _compute_scroll_pane_geometry(p, w, space))
    box = geometry[]
    tx, ty = _get_inset_total(box)
    avail_w = get_exact_width(ctx)
    avail_h = get_exact_height(ctx)
    function extent_cell(authored, avail, inset)
        (authored() > 0 || avail !== nothing) || return nothing
        Cell(@computation begin
            extent = authored()
            extent > 0 ? Int32(extent) :
                avail === nothing ? Int32(0) : Int32(max(0, Int(avail[]) - inset))
        end)
    end
    offer_w = extent_cell(() -> sz isa Point2D ? Int(sz.x[]) : 0, avail_w, tx)
    offer_h = extent_cell(() -> sz isa Point2D ? Int(sz.y[]) : 0, avail_h, ty)
    # The range of the pane less its insets: what the content gets on an axis with
    # no offer, and what the viewport stops at there. The insets hold the space of
    # the slot, and the content gets no space of its own.
    inner_ctx = with_inner_size(ctx; width = tx, height = ty)
    cox, coy = _get_content_offset(box)
    scroll_cell = getfield(w, :scroll_position)
    # Recurse into the content before the extent cells exist: on an unclipped axis
    # the viewport extent is the content's own, so the content must come first.
    content_iomap = nothing
    content = w.content
    inner_canvas = nothing
    parts = nothing
    # What the parts around the center of a `ScrollLayout` take from the view: 0
    # until the content prints, and the extent of its edges after, so the pane
    # offers the content the view of its center, as a table offers its cells the
    # width beside its header column.
    part_inset_w = Cell(Int32(0))
    part_inset_h = Cell(Int32(0))
    if content isa Document
        # A clipped axis gives the content its extent exactly where the content
        # fits the view, and as its minimum where it grows (`grows`). An
        # unclipped axis passes the parent's range on, less the insets: an edge
        # stays an edge, so text in the pane wraps at it, and the pane takes the
        # content's extent there. A clipped axis gives the view as the visible
        # extent too.
        # On an axis that grows and has no offer, the content gets the minimum of
        # the range and no edge, and the edge is its visible extent.
        grows = w.at_natural_size ? (width = true, height = true) : w.grows
        content_ctx = inner_ctx
        content_ctx = offer_w !== nothing ?
            with_size_range(content_ctx; width = (offer_w, grows.width ? nothing : _make_view_edge(offer_w))) :
            grows.width ? with_size_range(content_ctx; width = (inner_ctx.minimum_width, nothing)) : content_ctx
        content_ctx = offer_h !== nothing ?
            with_size_range(content_ctx; height = (offer_h, grows.height ? nothing : _make_view_edge(offer_h))) :
            grows.height ? with_size_range(content_ctx; height = (inner_ctx.minimum_height, nothing)) : content_ctx
        content_ctx = with_inner_size(content_ctx; width = part_inset_w, height = part_inset_h)
        visible_w = offer_w !== nothing ? content_ctx.minimum_width : inner_ctx.maximum_width
        visible_h = offer_h !== nothing ? content_ctx.minimum_height : inner_ctx.maximum_height
        visible_w === nothing || (content_ctx = with_visible_size(content_ctx; width = visible_w))
        visible_h === nothing || (content_ctx = with_visible_size(content_ctx; height = visible_h))
        content_iomap = print_child(recursion, content, content_ctx)
        output = content_iomap.output
        if output isa ScrollLayout
            parts = _make_pane_parts(output)
            set_cell_computation!(part_inset_w, () -> Int32(_get_pane_part_insets(parts)[1]))
            set_cell_computation!(part_inset_h, () -> Int32(_get_pane_part_insets(parts)[2]))
        else
            inner_canvas = output::GraphicsCanvas
        end
    end
    # The canvas of the content now. A content can print a new canvas as its
    # document grows, as one behind a `NestingProjection` does, and its IO map
    # then answers the new one; the extent, the offsets, the viewport and the
    # bars read it through this cell, and the pane does not print again.
    content_canvas = inner_canvas === nothing ? nothing :
        Cell(@computation content_iomap.output::GraphicsCanvas)
    # The content's extent cells and not their values: a value read here would
    # make the pane's own print depend on it, and a content that grows would
    # print the pane and everything in it again. The extent of parts is the
    # extent of the layout that puts them together.
    content_w = parts !== nothing ? Cell(@computation Int32(sum(parts.extents[][1]))) :
                content_canvas === nothing ? nothing : Cell(@computation Int32(content_canvas[].w))
    content_h = parts !== nothing ? Cell(@computation Int32(sum(parts.extents[][2]))) :
                content_canvas === nothing ? nothing : Cell(@computation Int32(content_canvas[].h))
    # A list has no extent of its own, so on an axis with an edge and no offer the
    # pane measures a list that runs along it, up to the edge.
    content_w = _get_listed_content_extent(offer_w, content_canvas, content_w, inner_ctx.maximum_width, :x)
    content_h = _get_listed_content_extent(offer_h, content_canvas, content_h, inner_ctx.maximum_height, :y)
    vw_cell = _pane_extent(offer_w, content_w, inner_ctx.minimum_width, inner_ctx.maximum_width)
    vh_cell = _pane_extent(offer_h, content_h, inner_ctx.minimum_height, inner_ctx.maximum_height)
    if parts !== nothing
        parts.view_w = Cell(@computation Int32(max(0, Int(vw_cell[]) - _get_pane_part_insets(parts)[1])))
        parts.view_h = Cell(@computation Int32(max(0, Int(vh_cell[]) - _get_pane_part_insets(parts)[2])))
    end
    # The offset that shows the selection of the content when the pane starts.
    revealed = getfield(w, :revealed_position)[] === nothing || content_iomap === nothing ? nothing :
               _make_pane_revealed_scroll(p, w, content_iomap, parts, vw_cell, vh_cell)
    get_revealed() = revealed === nothing ? nothing : revealed[]
    # Horizontal offset of the content inside the viewport. A list that runs to
    # the side stops at its ends.
    inner_x = Cell(@computation Int32(-(content_canvas === nothing ?
        Int((scroll_cell[]::Point2D).x[]) : _pane_scroll_x(w, content_canvas[], vw_cell[], get_revealed()))))
    elems = Any[]
    # The margin, the border and the padding follow the viewport extent; the
    # viewport is the content part. A transparent part draws no element.
    colors = _get_box_colors(p, w)
    _push_following_box_bands!(elems, box, colors, vw_cell, vh_cell)
    content_color = colors.content
    # Cell-backed rect so it tracks the viewport extent. It also fills the band of
    # the space that the pane takes inside its padding.
    space_left, space_top, space_right, space_bottom = space
    is_color_transparent(content_color) ||
        push!(elems, GraphicsRect(Cell(Int32(cox - space_left)), Cell(Int32(coy - space_top)),
                              Cell(@computation Int32(Int(vw_cell[]) + space_left + space_right)),
                              Cell(@computation Int32(Int(vh_cell[]) + space_top + space_bottom)),
                              Cell(content_color),
                              Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)),
                              Cell(Int32(0)),
                              Cell(color_transparent),
                              Cell(nothing)))
    if content_canvas !== nothing
        # Vertical offset of the content inside the viewport. With `follow_end`
        # the pane sticks to the bottom of its content, so newly appended content
        # (a streaming chat) stays in view as the content grows.
        inner_y = Cell(@computation Int32(-_pane_scroll_y(w, content_canvas[], vh_cell[], get_revealed())))
        # A content whose elements are a collection is drawn element by element.
        # A content that holds its elements in a cell — a layout of a list — is
        # drawn as its canvas, so a new list in that cell reaches the viewport
        # and the pane reads no cell of its content as it prints.
        viewed = Cell(@computation begin
            canvas = content_canvas[]
            inner_elems_cv = getfield(canvas, :elements)
            held = inner_elems_cv isa CellVector ? inner_elems_cv : CellVector(Cell[Cell(canvas)])
            GraphicsCanvas(inner_x, inner_y, Int32(0), Int32(0), held, layout_none, true, Cell(nothing))
        end)
        push!(elems, GraphicsViewport(Cell(Int32(cox)), Cell(Int32(coy)),
                                      vw_cell, vh_cell, viewed,
                                      Cell(affine_identity),
                                      Cell(nothing)))
    elseif parts !== nothing
        _push_pane_part_viewports!(elems, w, parts, cox, coy, vw_cell, vh_cell, revealed)
    end
    # The bars lie over the content, so they come after it. They scroll the
    # center of parts, in the view of the center.
    bars = parts === nothing ?
        _print_pane_bars(p, recursion, w, box, ctx, content_canvas, vw_cell, vh_cell; revealed) :
        _print_pane_bars(p, recursion, w, box, ctx, parts.canvases[_PANE_CENTER], vw_cell, vh_cell;
                         scroll_view_w = parts.view_w, scroll_view_h = parts.view_h, revealed)
    for bar in bars
        push!(elems, bar.place)
    end
    # Report the pane's own box as the outer canvas extent (viewport + insets)
    # rather than 0×0. A scroll pane occupies a fixed viewport, so a parent that
    # *measures* its child (e.g. WidgetCard sizing its body to the recursed
    # content) needs the real height — otherwise it under-sizes and the clipped
    # viewport draws past the parent's border. Split/tabbed parents allocate the
    # slot and ignore this size, so they are unaffected. `vw_cell`/`vh_cell` are
    # the inset-reduced viewport extents, so the full box adds the insets back.
    outer_w = Cell(@computation Int32(Int(vw_cell[]) + tx))
    outer_h = Cell(@computation Int32(Int(vh_cell[]) + ty))
    outer = GraphicsCanvas(Cell(Int32(px)), Cell(Int32(py)), outer_w, outer_h,
                           CellVector(Cell[Cell(e) for e in elems]),
                           layout_none, true, Cell(nothing))
    WidgetScrollPaneToGraphicsCanvasIoMap(p, w, outer, content_iomap, bars, parts, revealed, geometry)
end

# The viewport of a scroll pane or a transform pane shows the content in a canvas
# of the pane's own, moved by the scroll or the transform, that holds the
# elements of the content's canvas (or the content's canvas itself, when its
# elements are no vector). So `content` is the content of the pane's viewport,
# and the content's own answer goes on from there.
map_reference_forward(::WidgetScrollPaneToGraphicsCanvas, iomap, reference) =
    something(_map_pane_bar_forward(iomap, reference), Some(_map_viewport_content_forward(iomap, reference)))

function _map_viewport_content_forward(iomap, reference)
    reference isa Reference || return nothing
    stripped = strip_reference_types(reference)
    stripped isa ConcreteReference || return _map_self_forward(stripped)
    head = stripped.head
    (head isa FieldReferenceStep && head.name == "content") || return nothing
    children = something(get_child_iomaps(iomap), Any[])
    isempty(children) && return nothing
    child = first(children)
    # The content gets the tail with the node types that the caller gave, so a
    # stage of the content that builds a typed reference from it can.
    inner = map_reference_forward(get_iomap_projection(child), child, reference.tail)
    inner === nothing && return nothing
    parts = _get_pane_parts(iomap)
    parts === nothing || return _map_pane_part_forward(iomap, parts, strip_reference_types(inner))
    elements = unwrap_cell(getfield(unwrap_cell(get_iomap_output(iomap)), :elements))
    k = findfirst(i -> unwrap_cell(elements[i]) isa GraphicsViewport, 1:length(elements))
    k === nothing && return nothing
    body = unwrap_cell(elements[k])
    held = find_node_reference(getfield(body, :content), unwrap_cell(get_iomap_output(child)); depth = 1)
    inner = held === nothing ? inner : concat_references(held, inner)
    ConcreteReference(FieldReferenceStep("elements"),
        ConcreteReference(RangeReferenceStep(k - 1, k),
            ConcreteReference(FieldReferenceStep("content"), inner)))
end

# The scroll pane wraps a single content document as its `.content` field.
# A path arriving from the content's reader is already in the content's
# input domain (the inner pipeline has already translated it); the scroll
# pane's contribution is just to prepend `.content` to re-root it in the
# scroll pane's own input domain.
function map_reference_backward(p::WidgetScrollPaneToGraphicsCanvas, iomap::WidgetScrollPaneToGraphicsCanvasIoMap, reference)
    reference === nothing && return nothing
    point = find_reference_point(reference)
    point === nothing && return ConcreteReference(FieldReferenceStep("content"), reference)
    _is_point_on_canvas(iomap.output, point) || return nothing
    bar = _find_pane_bar_at(iomap, point.x, point.y)
    bar === nothing || return _make_pane_bar_path(iomap.input, bar)
    content_iomap = iomap.content_iomap
    content_iomap === nothing && return nothing
    _map_point_into_content(iomap.input, content_iomap,
                            _find_scroll_pane_local_point(p, iomap, point.x, point.y))
end

# The point `(x, y)` of the pane in the frame of its content: past the content
# origin, and moved by the scroll offset that the printer drew with, so a pane
# that follows the end maps a point to what is drawn at the end, and a list stops
# at the ends that a walk from its head reaches.
function _find_scroll_pane_local_point(p::WidgetScrollPaneToGraphicsCanvas,
                                       iomap::WidgetScrollPaneToGraphicsCanvasIoMap, x::Int, y::Int)
    w = iomap.input
    box = _get_box_geometry(iomap)
    cox, coy = _get_content_offset(box)
    tx, ty = _get_inset_total(box)
    parts = iomap.parts
    if parts === nothing
        content = iomap.content_iomap.output
        revealed = _get_pane_revealed_scroll(iomap)
        sx = _pane_scroll_x(w, content, Int(iomap.output.w) - tx, revealed)
        sy = _pane_scroll_y(w, content, Int(iomap.output.h) - ty, revealed)
        return (x - cox + sx, y - coy + sy)
    end
    # Parts: the frame in which the layout puts them together.
    sx, sy = _get_pane_part_scroll(w, parts, _get_pane_revealed_scroll(iomap))
    widths, heights = parts.extents[]
    edge_widths, edge_heights = parts.edges[]
    (_move_into_parts(x - cox, edge_widths[1], Int(parts.view_w[]), sx, widths[2]),
     _move_into_parts(y - coy, edge_heights[1], Int(parts.view_h[]), sy, heights[2]))
end

# The inverse: a point of the frame of the content as a point of the pane.
function _find_scroll_pane_point(p::WidgetScrollPaneToGraphicsCanvas,
                                 iomap::WidgetScrollPaneToGraphicsCanvasIoMap, x::Int, y::Int)
    parts = iomap.parts
    if parts === nothing
        ox, oy = _find_scroll_pane_local_point(p, iomap, 0, 0)
        return (x - ox, y - oy)
    end
    cox, coy = _get_content_offset(_get_box_geometry(iomap))
    sx, sy = _get_pane_part_scroll(iomap.input, parts, _get_pane_revealed_scroll(iomap))
    widths, heights = parts.extents[]
    edge_widths, edge_heights = parts.edges[]
    (_move_out_of_parts(x, edge_widths[1], Int(parts.view_w[]), sx, widths[2]) + cox,
     _move_out_of_parts(y, edge_heights[1], Int(parts.view_h[]), sy, heights[2]) + coy)
end

# Whether `point` lies on what a widget drew, judged as `_outside_widget` judges a
# pointer event: in the box of its canvas, and an unsized canvas leaves the
# decision to its container.
function _is_point_on_canvas(canvas, point)
    canvas isa GraphicsCanvas || return false
    (canvas.w <= 0 || canvas.h <= 0) && return true
    0 <= point.x < Int(canvas.w) && 0 <= point.y < Int(canvas.h)
end

# The part of a pane at `local_point` of its content: on into the content, whose
# own map names the part; a content that maps nothing there is itself the part.
function _map_point_into_content(input, content_iomap, local_point)
    answer = map_reference_backward(get_iomap_projection(content_iomap), content_iomap,
                                    PointReferenceStep(local_point...))
    annotate_reference_types(input, ConcreteReference(FieldReferenceStep("content"),
                                                      answer === nothing ? EmptyReference() : answer))
end

# A scroll-wheel turn advances `scroll_position` by a delta. Expressed as a write
# of the new (old+delta) value — the old value is read from the pane at read time,
# which equals its value at evaluate time (no intervening mutation in the loop).
# How far a pane can scroll on each axis: the content's extent past the viewport,
# and `0` on an axis where the content fits. `nothing` when there is no content to
# measure, which leaves the scroll unbounded. `nothing` for a list too, which has
# no extent; `_scroll_list_by` finds the ends of a list by a walk.
function _scroll_room(p, iomap)
    out = iomap.output
    cim = iomap.content_iomap
    (out isa GraphicsCanvas && cim !== nothing) || return nothing
    content = _get_pane_scroll_canvas(iomap)
    content isa GraphicsDocument || return nothing
    content isa GraphicsCanvas && is_infinite_canvas(content) && return nothing
    view_w, view_h = _get_pane_scroll_view(p, iomap)
    # The extent that the pane draws with (`_pane_scroll_y`): the size that a
    # canvas declares, or else what is drawn.
    content_w, content_h = content isa GraphicsCanvas ? (Int(content.w), Int(content.h)) :
                           get_graphics_size(content)
    (max(0, Int(content_w) - view_w), max(0, Int(content_h) - view_h))
end

# A scroll that would move nothing is not an operation. Without the clamp a pane
# scrolls its content clean out of its own viewport — a transcript that fits was
# pushed 60 px above the top by one wheel notch — and answering `nothing` at the
# end of the travel is also what lets an outer pane take over from an inner one.
#
# Every write of a scroll is view state, so a history never records it and
# `Ctrl+Z` takes back an edit, not a scroll.
function _scroll_by(sp::WidgetScrollPane, dx, dy, room = nothing, revealed = nothing)
    old_x, old_y = _get_pane_stored_scroll(sp, revealed)
    x = old_x + dx
    y = old_y + dy
    if room !== nothing
        x = clamp(x, 0, room[1])
        y = clamp(y, 0, room[2])
    end
    (x == old_x && y == old_y) && return nothing
    _write_view_state(sp, "scroll_position", Point2D(x, y))
end

# A notch of a run of the wheel that comes sooner than this after the last one,
# in seconds, scrolls more than it; up to `_WHEEL_RUN_END_GAP` it scrolls as much,
# and a longer gap ends the run.
const _WHEEL_RUN_GROWTH_GAP = 0.08
const _WHEEL_RUN_END_GAP = 0.15

# The distance in pixels that a turn of `turn` notches at `time` moves a view, with
# the sign of `turn`, and the run of the wheel after it. The first notch of a run
# moves `step`. A notch in the same direction less than `_WHEEL_RUN_GROWTH_GAP`
# seconds after the last one moves `growth` times the distance of that one, and
# up to `_WHEEL_RUN_END_GAP` seconds as much; a longer gap or the other direction
# starts a new run. The notches of a merged turn share the time since the last
# notch evenly, so the pace of the notches decides, and not the length of a
# frame; a merged turn that starts a run moves `step` for each notch. No notch
# moves more than `largest`. A turn with a fraction comes from a touchpad, which
# the system already speeds up: it moves `turn` steps and ends the run.
function _compute_wheel_turn(run, turn::Float64, time::Float64, step::Real, largest::Real,
                             growth::Real)
    turn == 0 && return (0, run)
    isinteger(turn) || return (round(Int, turn * step), nothing)
    direction = turn > 0 ? 1 : -1
    notches = Int(abs(turn))
    distance = Float64(step)
    grows = false
    if run !== nothing && run.direction == direction
        pace = (time - run.time) / notches
        if 0 <= pace < _WHEEL_RUN_END_GAP
            distance = min(Float64(largest), run.distance)
            grows = pace < _WHEEL_RUN_GROWTH_GAP
        end
    end
    total = 0.0
    for _ in 1:notches
        grows && (distance = min(Float64(largest), distance * growth))
        total += distance
    end
    (direction * round(Int, total), (time = time, direction = direction, distance = distance))
end

# `op` with the write of the run of the wheel `run` into `w`. A turn that moves
# nothing writes no run, so its notch does not count.
_add_wheel_run(op, w, run) =
    op === nothing ? nothing : CompoundOperation(Any[op, _write_view_state(w, "wheel_run", run)])

# Scroll this pane, if the wheel landed on it. Only reached once the content has
# declined the event, so the innermost pane under the pointer wins. A notch
# scrolls `lines_per_notch` lines, more in a fast run, and at most the view less
# one line. Ctrl and the wheel zoom and never scroll, so a zoom that stops at its
# limit does not give the next notch to the page.
function _self_scroll(p, iomap, canvas, evt)
    evt isa MouseScroll || return nothing
    evt.modifiers.ctrl && return nothing
    hit_element_at(canvas, evt.x, evt.y) === nothing && return nothing
    _, line = _text_size(p.measure, p.font, "M")
    # The turn with its fraction, so a touchpad scrolls smoothly.
    turn_x, turn_y = evt.precise_dx, evt.precise_dy
    horizontal = turn_x != 0 && turn_y == 0
    view_w, view_h = _get_pane_scroll_view(p, iomap)
    largest = max(line, (horizontal ? view_w : view_h) - line)
    step = min(p.lines_per_notch * line, largest)
    w = iomap.input
    distance, run = _compute_wheel_turn(w.wheel_run, horizontal ? turn_x : turn_y, evt.time,
                                        step, largest, p.wheel_growth)
    dx, dy = horizontal ? (-distance, 0) : (0, -distance)
    _add_wheel_run(_scroll_pane_by(p, iomap, dx, dy), w, run)
end

# The scroll of the pane of `iomap` by `(dx, dy)` pixels.
#
# `follow_end` is a mode, not a lock. A pane that follows the end draws at the
# end and ignores `scroll_position` — so a reader who scrolls back through a
# transcript must first take the pane off the pin, and the pin goes back on when
# they reach the end again. Without that, the wheel writes a cell that nothing
# reads, and the transcript does not scroll. A pane whose `follow_end` is
# `nothing` never follows its end.
function _scroll_pane_by(p, iomap, dx::Int, dy::Int)
    w = iomap.input
    room = _scroll_room(p, iomap)
    following = getfield(w, :follow_end)[] === true
    if following
        room === nothing && return nothing          # nothing measurable to leave the end for
        dy >= 0 && return nothing                   # already at the end, and asked to go further
        # Release the pin, and start from where the reader is actually looking,
        # which is the end — not from whatever the unread cell happens to hold.
        x = clamp(_get_pane_stored_scroll(w, _get_pane_revealed_scroll(iomap))[1] + dx, 0, room[1])
        y = clamp(room[2] + dy, 0, room[2])
        return CompoundOperation(Any[
            _write_view_state(w, "follow_end", false),
            _write_view_state(w, "scroll_position", Point2D(x, y))])
    end
    content = _get_pane_scroll_canvas(iomap)
    room === nothing && content isa GraphicsCanvas && is_infinite_canvas(content) &&
        return _scroll_list_by(p, iomap, content, dx, dy)
    op = _scroll_by(w, dx, dy, room, _get_pane_revealed_scroll(iomap))
    # Back at the end: follow again, so new turns stay in view.
    if op !== nothing && room !== nothing && room[2] > 0 &&
       Int(get_wrapped_operation(op).value.y[]) == room[2] && getfield(w, :follow_end)[] === false
        return CompoundOperation(Any[op,
            _write_view_state(w, "follow_end", true)])
    end
    op
end

# A wheel turn over a list. It starts from the offset that the pane draws with,
# and along the list it stops at the ends that a walk from the head reaches. So a
# turn past the last child moves nothing and answers `nothing`, and a turn back
# moves at once. Across the list the content has an extent, and a turn stops at
# its edge, as it does over any content.
function _scroll_list_by(p, iomap, content::GraphicsCanvas, dx::Int, dy::Int)
    w = iomap.input
    view_w, view_h = _get_pane_scroll_view(p, iomap)
    revealed = _get_pane_revealed_scroll(iomap)
    drawn_x = _pane_scroll_x(w, content, view_w, revealed)
    drawn_y = _pane_scroll_y(w, content, view_h, revealed)
    x = _find_list_canvas(content, :x) === nothing ?
        clamp(drawn_x + dx, 0, max(0, Int(content.w) - view_w)) :
        _clamp_to_list_ends(content, drawn_x + dx, view_w, :x)
    y = _find_list_canvas(content, :y) === nothing ?
        clamp(drawn_y + dy, 0, max(0, Int(content.h) - view_h)) :
        _clamp_to_list_ends(content, drawn_y + dy, view_h, :y)
    (x == drawn_x && y == drawn_y) && return nothing
    _write_view_state(w, "scroll_position", Point2D(x, y))
end

# Whether the point `(x, y)` of a scroll pane or a transform pane is in the view of
# its content, inside the insets. An unsized pane leaves the decision to the
# content.
function _is_point_in_pane_view(p, iomap, x::Int, y::Int)
    out = iomap.output
    out isa GraphicsCanvas || return false
    (Int(out.w) <= 0 || Int(out.h) <= 0) && return true
    box = _get_box_geometry(iomap)
    cox, coy = _get_content_offset(box)
    tx, ty = _get_inset_total(box)
    cox <= x < cox + Int(out.w) - tx && coy <= y < coy + Int(out.h) - ty
end

# A move of the pointer. A point on the content, in the view, goes to the
# content, which is the target unless it names a part. Any other point goes to the
# content only when the pane's own mouse target is in the content: for the content
# the move is the leave of the pointer.
function _read_scroll_pane_move(p::WidgetScrollPaneToGraphicsCanvas,
                                iomap::WidgetScrollPaneToGraphicsCanvasIoMap, evt::MouseMove)
    bar = _outside_widget(iomap, evt) ? nothing : _find_pane_bar_at(iomap, evt.x, evt.y)
    target = bar === nothing ? nothing : ReplaceMouseTargetOperation(_make_pane_bar_path(iomap.input, bar))
    content_iomap = iomap.content_iomap
    content_iomap === nothing && return target
    lx, ly = _find_scroll_pane_local_point(p, iomap, evt.x, evt.y)
    on_content = bar === nothing && !_outside_widget(iomap, evt) &&
                 _is_point_in_pane_view(p, iomap, evt.x, evt.y) &&
                 _is_pane_content_hit(iomap, lx, ly)
    join_move_answers(_retarget_op(p, iomap, _read_single_child_move(iomap.input, "content", content_iomap,
                                                                     evt, evt.x - lx, evt.y - ly, on_content)),
                      target)
end

# A scroll pane gives a change to its content in the frame of the content: a point
# goes from the frame of the pane by the content origin and the scroll offset that
# the printer drew with (`_find_scroll_pane_local_point`), so a pane that follows
# the end routes a press to what is drawn at the end, and a position of the answer
# comes back by the same offset. Each answer of the content comes back rooted at
# `content` and with the scroll that shows what it selects (`_show_pane_selection`);
# a dwell on the content comes back rooted at `content`. A move goes to the content
# that the pointer leaves as well (`_read_scroll_pane_move`). The drag of a thumb
# comes to the pane, wherever the pointer is, and goes on to the bar whose drag is
# on. A bar lies over the content, so a press, a click and a dwell on it are the
# bar's, and the content does not read them. The bars, the size choice and the
# wheel are rules of the pane (`read_gesture` below). A change with a route goes to
# the content, as by default.
function read_intent(p::WidgetScrollPaneToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetScrollPaneToGraphicsCanvasIoMap)
    change.route === nothing || return read_routed_child(recursion, change, iomap)
    gesture = change.gesture
    content = iomap.content_iomap
    if change.operation === nothing
        if gesture isa Union{DragMove,DragEnd,DragCancel}
            bar = _find_dragged_pane_bar(iomap)
            bar === nothing || return Intent(gesture, _read_pane_bar_event(p, iomap, bar, gesture))
        end
        gesture isa MouseMove && return Intent(gesture, _read_scroll_pane_move(p, iomap, gesture))
        _positioned_event(gesture) && _outside_widget(iomap, gesture) && return Intent(gesture, nothing)
        gesture isa Union{MouseDown,MouseUp,MouseClick,MouseDwell} &&
            _find_pane_bar_at(iomap, gesture.x, gesture.y) !== nothing &&
            return read_child_intent(p, recursion, change, iomap, nothing)
    end
    content === nothing && return read_child_intent(p, recursion, change, iomap, nothing)
    pointer = change.operation === nothing && _positioned_event(gesture)
    if pointer && gesture isa MouseDwell
        point = _find_scroll_pane_local_point(p, iomap, gesture.x, gesture.y)
        (_is_pane_content_hit(iomap, point...) && _is_point_in_pane_view(p, iomap, gesture.x, gesture.y)) ||
            return read_child_intent(p, recursion, change, iomap, nothing)
        dx, dy = gesture.x - point[1], gesture.y - point[2]
        return read_child_in_frame(p, recursion, change, iomap, content, (FieldReferenceStep("content"),);
                                   move_in = (x, y) -> (x - dx, y - dy), move_out = (x, y) -> (x + dx, y + dy))
    end
    read_child_intent(p, recursion, change, iomap, content; read_child = function (projection, r, c, child)
        if pointer
            point = _find_scroll_pane_local_point(p, iomap, gesture.x, gesture.y)
            dx, dy = gesture.x - point[1], gesture.y - point[2]
            inner = read_child_event_in_frame(r, c, child; move_in = (x, y) -> (x - dx, y - dy),
                                              move_out = (x, y) -> (x + dx, y + dy))
        else
            inner = read_routed_intent(projection, r, c, child)
        end
        answer = inner.operation isa Operation ? _show_pane_selection(p, iomap, inner.operation) : nothing
        Intent(c.gesture, answer, inner.description, inner.domain)
    end)
end

# The rules of a scroll pane on what the content declines. A press, a click and a
# dwell on a bar are the bar's. Ctrl+1 and Ctrl+0 choose the size of the content
# (`_read_pane_size_choice`). The wheel scrolls the pane (`_self_scroll`): the wheel
# goes to the innermost pane under the pointer first, so a nested pane scrolls
# before the pane around it.
function read_gesture(p::WidgetScrollPaneToGraphicsCanvas, iomap::WidgetScrollPaneToGraphicsCanvasIoMap,
                      gesture; answer = nothing)
    if answer === nothing
        if gesture isa Union{MouseDown,MouseUp,MouseClick,MouseDwell}
            bar = _find_pane_bar_at(iomap, gesture.x, gesture.y)
            if bar !== nothing
                operation = _read_pane_bar_event(p, iomap, bar, gesture)
                operation === nothing || return operation
            end
        end
        size_choice = _read_pane_size_choice(iomap.input, gesture)
        size_choice === nothing || return size_choice
        scroll = _self_scroll(p, iomap, iomap.output, gesture)
        scroll === nothing || return scroll
    end
    invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, gesture; answer)
end

# Ctrl+1 gives the content of the pane its natural size, and Ctrl+0 gives the size
# back to the rule of the pane. Each key answers only when it changes the choice, so
# Ctrl+0 on a pane at its rule goes on to a transform pane and the zoom of the window.
function _read_pane_size_choice(w::WidgetScrollPane, evt)
    @gesture_case evt begin
        KeyDown(:one; ctrl)  => return w.at_natural_size ? nothing : _write_view_state(w, "at_natural_size", true)
        KeyDown(:zero; ctrl) => return w.at_natural_size ? _write_view_state(w, "at_natural_size", false) : nothing
    end
    nothing
end

# The answer of the content of a pane in the input of the pane, with the scroll
# that brings into view the part that it selects to show, or the scroll that keeps
# under the pointer the point that it moves. A selection of a document that the
# content holds, which no reader below it named, is named here.
function _show_pane_selection(p, iomap, operation)
    if operation isa KeepPointOperation
        inner = _show_pane_selection(p, iomap, get_wrapped_operation(operation))
        scroll = inner === nothing ? nothing : _scroll_pane_with_point(p, iomap, operation.move)
        return scroll === nothing ? inner : CompoundOperation(Any[inner, scroll])
    end
    if operation isa SelectDocumentOperation
        input = get_iomap_input(iomap.content_iomap)
        path = find_document_path(input, operation.document)
        path === nothing ||
            (operation = ShowSelectionOperation(ReplaceSelectionOperation(
                annotate_reference_types(input, concat_references(path, operation.tail)))))
    end
    retargeted = _retarget_op(p, iomap, operation)
    path = _find_shown_path(operation)
    (retargeted === nothing || path === nothing) && return retargeted
    scroll = _scroll_pane_to_show(p, iomap, path)
    scroll === nothing ? retargeted : CompoundOperation(Any[retargeted, scroll])
end

# The scroll of a pane by `move` from the offset that it draws with, so a point of
# the content that an operation moves by `move` stays under the pointer. The
# offset is clamped at 0 only: the operation changes the content, and the pane
# clamps the offset to the new content as it reads it. `nothing` for a pane that
# scrolls parts that keep their own places, or when nothing moves.
function _scroll_pane_with_point(p, iomap, move::Tuple{Int,Int})
    iomap.parts === nothing || return nothing
    content = _get_pane_scroll_canvas(iomap)
    content isa GraphicsCanvas || return nothing
    w = iomap.input
    view_w, view_h = _get_pane_scroll_view(p, iomap)
    revealed = _get_pane_revealed_scroll(iomap)
    x = max(0, _pane_scroll_x(w, content, view_w, revealed) + move[1])
    y = max(0, _pane_scroll_y(w, content, view_h, revealed) + move[2])
    (x, y) == _get_pane_stored_scroll(w, revealed) && return nothing
    _write_view_state(w, "scroll_position", Point2D(x, y))
end

# The path of the part that `operation` asks to show, the selection of a
# `ShowSelectionOperation` or the part of a `RevealPartOperation`, or `nothing`.
_find_shown_path(::Any) = nothing
_find_shown_path(operation::ShowSelectionOperation) =
    operation.operation isa ReplaceSelectionOperation ? operation.operation.path : nothing
_find_shown_path(operation::RevealPartOperation) = operation.reference
function _find_shown_path(operation::CompoundOperation)
    for member in operation.operations
        path = _find_shown_path(member)
        path === nothing || return path
    end
    nothing
end

# The scroll of a pane that brings the part at `path`, a path of the input of its
# content, into its view: the least move that shows the part, its top when the part
# is taller than the view. A content that the pane takes apart shows the part in the
# view of its center. `nothing` when the part shows or has no image.
function _scroll_pane_to_show(p, iomap, path::Reference)
    content_iomap = iomap.content_iomap
    content_iomap === nothing && return nothing
    canvas = _get_pane_scroll_canvas(iomap)
    canvas isa GraphicsCanvas || return nothing
    box = _find_pane_part_box(p, content_iomap, iomap.parts, path)
    box === nothing && return nothing
    view_w, view_h = _get_pane_scroll_view(p, iomap)
    w = iomap.input
    revealed = _get_pane_revealed_scroll(iomap)
    x = _pane_scroll_x(w, canvas, view_w, revealed)
    y = _pane_scroll_y(w, canvas, view_h, revealed)
    shown_x = _compute_shown_offset(x, view_w, box[1], box[3])
    shown_y = _compute_shown_offset(y, view_h, box[2], box[4])
    (shown_x == x && shown_y == y) && return nothing
    _scroll_pane_by(p, iomap, shown_x - x, shown_y - y)
end

# The offset of a view of `size` at `offset` that shows a part from `start` of
# `extent`: the same offset when the part shows, else the least move to show it,
# and its start when it is longer than the view.
function _compute_shown_offset(offset::Int, size::Int, start::Int, extent::Int)
    start < offset && return start
    start + extent > offset + size && return min(start, start + extent - size)
    offset
end

# ── The bars of a scroll pane ─────────────────────────────────────────────────
#
# A pane draws a bar on each axis whose field asks for one. `:auto` is a bar that
# the pane makes from the extents of its content and its view, a
# `WidgetScrollBar` is the bar of its maker, and `nothing` is no bar. A bar lies
# over the content, at the inner edge of the border and over the padding, and it
# shows while its thumb is shorter than its track. Each bar is a part of the
# pane: the field names it in a path, and the drag of its thumb comes to the
# pane, which gives it on to the bar.

const _PANE_BAR_FIELDS = ("vertical_scroll_bar", "horizontal_scroll_bar")

# Whether `content` has no extent along `axis`: a list that runs along it.
_has_no_extent_along(content::GraphicsCanvas, axis::Symbol) =
    is_infinite_canvas(content) && _find_list_canvas(content, axis) !== nothing

# The value and the thumb size of the bar of `field` that a pane makes: the
# offset that the pane draws with among the room that it can scroll, and the part
# of the content that the view shows. A content that fits, or that has no extent
# along the axis, gives a thumb that fills the track.
function _compute_pane_bar_numbers(w::WidgetScrollPane, field::AbstractString,
                                   content::GraphicsCanvas, view_w::Integer, view_h::Integer, revealed = nothing)
    vertical = field == "vertical_scroll_bar"
    _has_no_extent_along(content, vertical ? :y : :x) && return (0.0, 1.0)
    view = vertical ? Int(view_h) : Int(view_w)
    extent = vertical ? Int(content.h) : Int(content.w)
    room = extent - view
    room <= 0 && return (0.0, 1.0)
    offset = vertical ? _pane_scroll_y(w, content, view, revealed) : _pane_scroll_x(w, content, view, revealed)
    (clamp(offset / room, 0.0, 1.0), view / extent)
end

# The bar of `field` that a pane makes. It is lit while the mouse target of the
# pane names it, as a row of a list is lit by the mouse target of the list.
# `content` is the canvas that the pane scrolls, or a cell of the canvas of a
# content that can print a new one, which the numbers read as they compute.
function _make_pane_bar(w::WidgetScrollPane, field::AbstractString, content, view_w::Cell, view_h::Cell,
                        revealed = nothing)
    numbers = Cell(@computation _compute_pane_bar_numbers(w, field, unwrap_cell(content)::GraphicsCanvas,
                                                          view_w[], view_h[],
                                                          revealed === nothing ? nothing : revealed[]))
    target = Cell(@computation _is_mouse_target_in_field(w, field) ? EmptyReference() : nothing)
    # Positional: orientation, value, thumb_size, thumb_drag, position, size,
    # visible, margin, border, padding, style, tooltip, selection, mouse_target.
    WidgetScrollBar(Cell(field == "vertical_scroll_bar" ? :vertical : :horizontal),
                    Cell(@computation numbers[][1]), Cell(@computation numbers[][2]), Cell(nothing),
                    Cell(nothing), Cell(nothing), Cell(true), Cell(nothing), Cell(nothing),
                    Cell(nothing), Cell(nothing), Cell(nothing), Cell(nothing), target)
end

# The bar that the field `field` of a pane asks for, or `nothing`.
function _get_pane_bar(w::WidgetScrollPane, field::AbstractString, content, view_w, view_h, revealed = nothing)
    asked = getfield(w, Symbol(field))[]
    asked isa WidgetScrollBar && return asked
    (asked === :auto && (content isa GraphicsCanvas || content isa Cell)) || return nothing
    _make_pane_bar(w, field, content, view_w, view_h, revealed)
end

# The bars of a pane, each printed along the edge of the view and the padding
# around it, and placed in a canvas over the content. A bar that the thumb
# fills shows nothing and takes no point. When both bars show, each stops before
# the corner square. The numbers of a bar compare `content` with the view in
# which the pane scrolls it, `scroll_view_w` and `scroll_view_h`: the view of the
# center of parts, and else the whole view.
function _print_pane_bars(p::WidgetScrollPaneToGraphicsCanvas, recursion, w::WidgetScrollPane,
                          box::BoxGeometry, ctx, content, view_w, view_h;
                          scroll_view_w = view_w, scroll_view_h = view_h, revealed = nothing)
    thickness = p.scroll_bar_thickness
    asked = [(field, _get_pane_bar(w, field, content, scroll_view_w, scroll_view_h, revealed))
             for field in _PANE_BAR_FIELDS]
    shown = Dict(field => bar === nothing ? Cell(false) :
                          Cell(@computation Float64(bar.thumb_size) < 1.0)
                 for (field, bar) in asked)
    left, top, right, bottom = box.padding
    cox, coy = _get_content_offset(box)
    hidden = _empty_canvas()
    bars = Any[]
    for (field, bar) in asked
        bar === nothing && continue
        vertical = field == "vertical_scroll_bar"
        other = shown[vertical ? "horizontal_scroll_bar" : "vertical_scroll_bar"]
        along = vertical ?
            Cell(@computation Int32(max(0, Int(view_h[]) + top + bottom - (other[] ? thickness : 0)))) :
            Cell(@computation Int32(max(0, Int(view_w[]) + left + right - (other[] ? thickness : 0))))
        across = Cell(Int32(thickness))
        bar_ctx = vertical ? with_exact_size(ctx; width = across, height = along) :
                             with_exact_size(ctx; width = along, height = across)
        bar_iomap = print_child(recursion, bar, bar_ctx)
        drawn = bar_iomap.output
        visible = shown[field]
        x = vertical ? Cell(@computation Int32(cox + Int(view_w[]) + right - thickness)) :
                       Cell(Int32(cox - left))
        y = vertical ? Cell(Int32(coy - top)) :
                       Cell(@computation Int32(coy + Int(view_h[]) + bottom - thickness))
        place = GraphicsCanvas(x, y,
                               Cell(@computation visible[] ? Int32(Int(drawn.w)) : Int32(0)),
                               Cell(@computation visible[] ? Int32(Int(drawn.h)) : Int32(0)),
                               CellVector(Cell[Cell(@computation visible[] ? drawn : hidden)]),
                               layout_none, true, Cell(nothing))
        push!(bars, (field = field, document = bar, iomap = bar_iomap, place = place))
    end
    bars
end

# The bar of a pane at the point `(x, y)` of the pane, or `nothing`.
function _find_pane_bar_at(iomap::WidgetScrollPaneToGraphicsCanvasIoMap, x::Integer, y::Integer)
    for bar in iomap.bars
        place = bar.place
        px, py, pw, ph = Int(place.x), Int(place.y), Int(place.w), Int(place.h)
        (pw > 0 && ph > 0 && px <= x < px + pw && py <= y < py + ph) && return bar
    end
    nothing
end

# The bar of a pane whose thumb is dragged, or `nothing`. An owner keeps the drag
# that it owns, and the pane leaves it.
function _find_dragged_pane_bar(iomap::WidgetScrollPaneToGraphicsCanvasIoMap)
    for bar in iomap.bars
        (bar.document.thumb_drag === nothing || _is_owned_scroll_bar_drag(bar.document)) || return bar
    end
    nothing
end

# The path of a bar in its pane: the field that asks for it.
_make_pane_bar_path(pane::WidgetScrollPane, bar) =
    annotate_reference_types(pane, ConcreteReference(FieldReferenceStep(bar.field), EmptyReference()))

# The image of a bar of a pane: its canvas in the place of the bar.
function _map_pane_bar_forward(iomap, reference)
    reference isa Reference || return nothing
    reference = strip_reference_types(reference)
    (reference isa ConcreteReference && reference.head isa FieldReferenceStep &&
     reference.tail isa EmptyReference) || return nothing
    elements = unwrap_cell(getfield(unwrap_cell(get_iomap_output(iomap)), :elements))
    for bar in iomap.bars
        bar.field == reference.head.name || continue
        k = findfirst(i -> unwrap_cell(elements[i]) === bar.place, 1:length(elements))
        k === nothing && return nothing
        return ConcreteReference(FieldReferenceStep("elements"),
                   ConcreteReference(RangeReferenceStep(k - 1, k),
                       ConcreteReference(FieldReferenceStep("elements"),
                           ConcreteReference(RangeReferenceStep(0, 1), EmptyReference()))))
    end
    nothing
end

# The answer of a bar of a pane to `evt`, a gesture in the frame of the pane: the
# bar reads it in its own frame. A write of the value of a bar that the pane made
# becomes a scroll of the pane; the bar of a maker keeps its write, which the
# maker turns into a scroll of its own. The start of a drag names the pane, so the
# drag comes back to it.
function _read_pane_bar_event(p::WidgetScrollPaneToGraphicsCanvas,
                              iomap::WidgetScrollPaneToGraphicsCanvasIoMap, bar, evt)
    dx, dy = Int(bar.place.x), Int(bar.place.y)
    inner = evt isa DragCancel ? evt : shift_event_position(evt, -dx, -dy)
    answer = read_intent(get_iomap_projection(bar.iomap), nothing, Intent(inner), bar.iomap).operation
    answer isa Operation || return nothing
    answer = shift_operation_position(answer, dx, dy)
    getfield(iomap.input, Symbol(bar.field))[] isa WidgetScrollBar && return answer
    _convert_pane_bar_write(p, iomap, bar, answer)
end

function _convert_pane_bar_write(p, iomap, bar, operation)
    if operation isa CompoundOperation
        converted = Any[o for o in (_convert_pane_bar_write(p, iomap, bar, o) for o in operation.operations)
                        if o !== nothing]
        return isempty(converted) ? nothing : CompoundOperation(converted)
    end
    (operation isa ReplaceReferencedValueOperation && operation.document === bar.document &&
     operation.reference isa ConcreteReference && operation.reference.head == FieldReferenceStep("value")) ||
        return operation
    _scroll_pane_to_bar_value(p, iomap, bar.field, Float64(operation.value))
end

# The scroll that puts the view of a pane at `value` of its room on the axis of
# the bar `field`, as view state. A pane that follows its end stops following
# when the bar leaves the end, and follows again when it comes back to it, as the
# wheel does.
function _scroll_pane_to_bar_value(p, iomap, field::AbstractString, value::Float64)
    w = iomap.input
    room = _scroll_room(p, iomap)
    room === nothing && return nothing
    old_x, old_y = _get_pane_stored_scroll(w, _get_pane_revealed_scroll(iomap))
    if field == "horizontal_scroll_bar"
        x = round(Int, clamp(value, 0.0, 1.0) * room[1])
        x == old_x && return nothing
        return _write_view_state(w, "scroll_position", Point2D(x, old_y))
    end
    y = round(Int, clamp(value, 0.0, 1.0) * room[2])
    following = getfield(w, :follow_end)[]
    operations = Any[_write_view_state(w, "scroll_position", Point2D(old_x, y))]
    following === true && y < room[2] && push!(operations, _write_view_state(w, "follow_end", false))
    following === false && room[2] > 0 && y == room[2] &&
        push!(operations, _write_view_state(w, "follow_end", true))
    length(operations) == 1 ? operations[1] : CompoundOperation(operations)
end

# ── WidgetTransformPane ───────────────────────────────────────────────────────
#
# A transform pane is the scroll pane's generalisation: instead of baking a
# translation into the inner canvas origin, it leaves the inner canvas at the
# origin and drives the viewport's `transform` (an AffineTransform). Today only
# the translate+scale subset is honoured by the backends; rotation/shear is
# future work. Ctrl+wheel zooms about the cursor, a plain wheel pans.

const _ZOOM_STEP = 1.1     # multiplicative zoom per wheel notch
const _ZOOM_MIN  = 0.25    # smallest total scale
const _ZOOM_MAX  = 4.0     # largest total scale

function print_document(p::WidgetTransformPaneToGraphicsCanvas, recursion, w::WidgetTransformPane,
                        ctx::PrinterContext)
    w.visible == false &&
        return WidgetTransformPaneToGraphicsCanvasIoMap(p, w, _empty_canvas(), nothing, _NO_BOX_GEOMETRY)
    pos = w.position
    sz  = w.size
    px = pos isa Point2D ? _sc(Int(pos.x[])) : 0
    py = pos isa Point2D ? _sc(Int(pos.y[])) : 0
    # The same rule as the scroll pane's, one axis at a time: an authored size
    # wins, and 0 authors nothing; then the slot that the parent gives; then the
    # content, between the minimum and the maximum of the range.
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    box = geometry[]
    tx, ty = _get_inset_total(box)
    avail_w = get_exact_width(ctx)
    avail_h = get_exact_height(ctx)
    function offer_cell(authored, avail, inset)
        authored > 0 && return Cell(Int32(authored))
        avail === nothing ? nothing : Cell(@computation Int32(max(0, Int(avail[]) - inset)))
    end
    offer_w = offer_cell(sz isa Point2D ? Int(sz.x[]) : 0, avail_w, tx)
    offer_h = offer_cell(sz isa Point2D ? Int(sz.y[]) : 0, avail_h, ty)
    inner_ctx = with_inner_size(ctx; width = tx, height = ty)
    cox, coy = _get_content_offset(box)
    # The pane's affine transform, read through a Cell so a zoom/pan re-zooms
    # the viewport reactively.
    transform_cell = Cell(@computation getfield(w, :transform)[]::AffineTransform)
    # Recurse into the content first, at the viewport's (unscaled) logical
    # extent — the content lays out at 1× and the viewport's transform magnifies
    # it. On an axis with no offer the viewport extent is the content's.
    content_iomap = nothing
    content = w.content
    if content isa Document
        # The view is the extent of the content on an axis where the content
        # fits, and its minimum where it grows; it is the visible extent on both.
        # On an axis with no offer the content gets the range of the pane.
        grows = w.grows
        content_ctx = inner_ctx
        content_ctx = offer_w !== nothing ?
            with_size_range(content_ctx; width = (offer_w, grows.width ? nothing : _make_view_edge(offer_w))) :
            grows.width ? with_size_range(content_ctx; width = (inner_ctx.minimum_width, nothing)) : content_ctx
        content_ctx = offer_h !== nothing ?
            with_size_range(content_ctx; height = (offer_h, grows.height ? nothing : _make_view_edge(offer_h))) :
            grows.height ? with_size_range(content_ctx; height = (inner_ctx.minimum_height, nothing)) : content_ctx
        visible_w = something(offer_w, inner_ctx.maximum_width, Some(nothing))
        visible_h = something(offer_h, inner_ctx.maximum_height, Some(nothing))
        visible_w === nothing || (content_ctx = with_visible_size(content_ctx; width = visible_w))
        visible_h === nothing || (content_ctx = with_visible_size(content_ctx; height = visible_h))
        content_iomap = print_child(recursion, content, content_ctx)
    end
    # The canvas of the content now, as for a scroll pane: a content can print a new
    # canvas, such as a file that is read after the pane printed, and its IO map then
    # answers the new one; the extent and the viewport read it through this cell.
    content_canvas = content_iomap === nothing ? nothing :
        Cell(@computation content_iomap.output::GraphicsCanvas)
    content_w = content_canvas === nothing ? nothing : Cell(@computation Int32(content_canvas[].w))
    content_h = content_canvas === nothing ? nothing : Cell(@computation Int32(content_canvas[].h))
    vw_cell = _pane_extent(offer_w, content_w, inner_ctx.minimum_width, inner_ctx.maximum_width)
    vh_cell = _pane_extent(offer_h, content_h, inner_ctx.minimum_height, inner_ctx.maximum_height)
    elems = Any[]
    colors = _get_box_colors(p, w)
    _push_following_box_bands!(elems, box, colors, vw_cell, vh_cell)
    content_color = colors.content
    is_color_transparent(content_color) ||
        push!(elems, GraphicsRect(Cell(Int32(cox)), Cell(Int32(coy)), vw_cell, vh_cell,
                              Cell(content_color),
                              Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)),
                              Cell(Int32(0)),
                              Cell(color_transparent),
                              Cell(nothing)))
    if content_canvas !== nothing
        # Inner canvas stays at the origin; the transform carries pan + zoom.
        viewed = Cell(@computation begin
            canvas = content_canvas[]
            inner_elems_cv = getfield(canvas, :elements)
            held = inner_elems_cv isa CellVector ? inner_elems_cv : CellVector(Cell[Cell(canvas)])
            GraphicsCanvas(Cell(Int32(0)), Cell(Int32(0)), Int32(0), Int32(0), held, layout_none, true, Cell(nothing))
        end)
        push!(elems, GraphicsViewport(Cell(Int32(cox)), Cell(Int32(coy)),
                                      vw_cell, vh_cell, viewed, transform_cell,
                                      Cell(nothing)))
    end
    outer_w = Cell(@computation Int32(Int(vw_cell[]) + tx))
    outer_h = Cell(@computation Int32(Int(vh_cell[]) + ty))
    outer = GraphicsCanvas(Cell(Int32(px)), Cell(Int32(py)), outer_w, outer_h,
                           CellVector(Cell[Cell(e) for e in elems]),
                           layout_none, true, Cell(nothing))
    WidgetTransformPaneToGraphicsCanvasIoMap(p, w, outer, content_iomap, geometry)
end

map_reference_forward(::WidgetTransformPaneToGraphicsCanvas, iomap, reference) =
    _map_viewport_content_forward(iomap, reference)

# Like the scroll pane: prepend `.content` to re-root a bubbled path in the
# transform pane's own input domain.
function map_reference_backward(p::WidgetTransformPaneToGraphicsCanvas, iomap::WidgetTransformPaneToGraphicsCanvasIoMap, reference)
    reference === nothing && return nothing
    point = find_reference_point(reference)
    point === nothing && return ConcreteReference(FieldReferenceStep("content"), reference)
    _is_point_on_canvas(iomap.output, point) || return nothing
    iomap.content_iomap === nothing && return nothing
    _map_point_into_content(iomap.input, iomap.content_iomap,
                            _find_transform_pane_local_point(p, iomap, point.x, point.y))
end

# A move of the pointer reaches the content through the inverse transform, as
# every pointer event does, and a position in the answer goes back through the
# transform itself. A point off the content reaches it only when the pane's own
# mouse target is in it.
function _read_transform_pane_move(p::WidgetTransformPaneToGraphicsCanvas,
                                   iomap::WidgetTransformPaneToGraphicsCanvasIoMap, evt::MouseMove)
    content_iomap = iomap.content_iomap
    content_iomap === nothing && return nothing
    w = iomap.input
    lx, ly = _find_transform_pane_local_point(p, iomap, evt.x, evt.y)
    canvas = content_iomap.output
    on_content = !_outside_widget(iomap, evt) && _is_point_in_pane_view(p, iomap, evt.x, evt.y) &&
                 canvas isa GraphicsCanvas && hit_element_at(canvas, lx, ly) !== nothing
    (on_content || _is_mouse_target_in_field(w, "content")) || return nothing
    answer = on_content ?
        read_child_move(content_iomap, map_event_position(evt, (_, _) -> (lx, ly))) :
        read_child_leave(content_iomap, evt, 0, 0)
    M = getfield(w, :transform)[]::AffineTransform
    cox, coy = _get_content_offset(_get_box_geometry(iomap))
    map_outer(x, y) = begin
        px, py = apply_affine_transform(M, Float64(x), Float64(y))
        (round(Int, px) + cox, round(Int, py) + coy)
    end
    _retarget_op(p, iomap, map_operation_position(answer, map_outer))
end

# The point `(x, y)` of the pane in the frame of its content: past the content
# origin, and through the inverse of the pane's transform.
function _find_transform_pane_local_point(p::WidgetTransformPaneToGraphicsCanvas,
                                          iomap::WidgetTransformPaneToGraphicsCanvasIoMap,
                                          x::Int, y::Int)
    w = iomap.input
    M = getfield(w, :transform)[]::AffineTransform
    cox, coy = _get_content_offset(_get_box_geometry(iomap))
    Tuple(round.(Int, apply_affine_transform(compute_affine_inverse(M),
                                             Float64(x - cox), Float64(y - coy))))
end

# Zoom about a viewport-space point: scale by `factor` keeping `(ax, ay)` fixed,
# composed onto the existing matrix. `M' = T(a) ∘ S(f) ∘ T(-a) ∘ M`.
_zoom_about(M::AffineTransform, factor, ax, ay) =
    make_affine_translate(ax, ay) ∘ make_affine_scale(factor, factor) ∘ make_affine_translate(-ax, -ay) ∘ M

# Pan: prepend a screen-space translation. `M' = T(dx, dy) ∘ M`.
_pan_by(M::AffineTransform, dx, dy) = make_affine_translate(dx, dy) ∘ M

# `steps` zoom steps about `(ax, ay)`: a positive count zooms in, a negative one
# out, and 0 does nothing. Returns the write of the transform, or `nothing` if the
# clamp leaves the scale unchanged (already at `_ZOOM_MIN`/`_ZOOM_MAX`). Shared by
# the wheel, which zooms a step for each notch, and keyboard readers. The
# transform is view state, so every write of it is one a history skips.
function _zoom_op(w, M::AffineTransform, steps::Integer, ax, ay)
    steps == 0 && return nothing
    cur = M.a == 0.0 ? 1.0 : M.a
    f = Float64(_ZOOM_STEP)^steps
    new_scale = clamp(cur * f, _ZOOM_MIN, _ZOOM_MAX)
    f = new_scale / cur
    f == 1.0 && return nothing
    _write_view_state(w, "transform", _zoom_about(M, f, ax, ay))
end

# A transform pane gives a change to its content through the inverse transform, so
# a down focuses, and a drag moves, what is drawn under the pointer
# (`_find_transform_pane_local_point`). A position in the answer goes back through
# the transform itself, so a popup opens where its widget is drawn; its size stays
# in screen pixels. The answer comes back rooted at `content`. A dwell goes to the
# content only where the content drew something in the view. A move goes to the
# content that the pointer leaves as well (`_read_transform_pane_move`). The wheel
# goes to the content first, as a scroll pane lets a nested pane scroll first, and the
# zoom and the pan of the wheel are rules of the pane on what the content declines
# (`read_gesture` below). A change with a route goes to the content, as by default.
function read_intent(p::WidgetTransformPaneToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetTransformPaneToGraphicsCanvasIoMap)
    change.route === nothing || return read_routed_child(recursion, change, iomap)
    gesture = change.gesture
    pointer = change.operation === nothing && _positioned_event(gesture)
    pointer && gesture isa MouseMove && return Intent(gesture, _read_transform_pane_move(p, iomap, gesture))
    pointer && _outside_widget(iomap, gesture) && return Intent(gesture, nothing)
    content = iomap.content_iomap
    content === nothing && return read_child_intent(p, recursion, change, iomap, nothing)
    steps = (FieldReferenceStep("content"),)
    pointer || return read_child_intent(p, recursion, change, iomap, content, steps)
    move_in(x, y) = _find_transform_pane_local_point(p, iomap, x, y)
    if gesture isa MouseDwell
        point = move_in(gesture.x, gesture.y)
        (_is_pane_content_hit(iomap, point...) && _is_point_in_pane_view(p, iomap, gesture.x, gesture.y)) ||
            return read_child_intent(p, recursion, change, iomap, nothing)
    end
    M = getfield(iomap.input, :transform)[]::AffineTransform
    cox, coy = _get_content_offset(_get_box_geometry(iomap))
    function move_out(x, y)
        px, py = apply_affine_transform(M, Float64(x), Float64(y))
        (round(Int, px) + cox, round(Int, py) + coy)
    end
    read_child_in_frame(p, recursion, change, iomap, content, steps; move_in, move_out)
end

# The rules of a transform pane on what the content declines.
function read_gesture(p::WidgetTransformPaneToGraphicsCanvas, iomap::WidgetTransformPaneToGraphicsCanvasIoMap,
                      gesture; answer = nothing)
    if answer === nothing
        operation = _read_transform_pane_rule(p, iomap, gesture)
        operation === nothing || return operation
    end
    invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, gesture; answer)
end

# Ctrl and the wheel zoom about the cursor, and the plain wheel pans, vertically by
# `dy` and horizontally by `dx`, `lines_per_notch` lines for each notch. The keys
# zoom about the centre of the view, as a fallback only, so a Ctrl+= or a Ctrl+-
# that the content binds, such as the add and the remove of a collection, wins:
# Ctrl+= zooms in, Ctrl+- zooms out, and Ctrl+0 resets.
function _read_transform_pane_rule(p::WidgetTransformPaneToGraphicsCanvas,
                                   iomap::WidgetTransformPaneToGraphicsCanvasIoMap, evt)
    canvas = iomap.output
    w = iomap.input
    M = getfield(w, :transform)[]::AffineTransform
    box = _get_box_geometry(iomap)
    cox, coy = _get_content_offset(box)
    @gesture_case evt begin
        MouseScroll(dx, dy, x, y; ctrl) => begin
            hit_element_at(canvas, x, y) === nothing && return nothing
            return _zoom_op(w, M, dy, Float64(x - cox), Float64(y - coy))
        end
        MouseScroll(dx, dy, x, y) => begin
            hit_element_at(canvas, x, y) === nothing && return nothing
            _, line = _text_size(p.measure, p.font, "M")
            # The turn with its fraction, so a touchpad pans smoothly. A fast run
            # pans more at each notch, and at most the view less one line.
            turn_x, turn_y = evt.precise_dx, evt.precise_dy
            horizontal = turn_x != 0 && turn_y == 0
            tx, ty = _get_inset_total(box)
            largest = max(line, (horizontal ? Int(canvas.w) - tx : Int(canvas.h) - ty) - line)
            step = min(p.lines_per_notch * line, largest)
            distance, run = _compute_wheel_turn(w.wheel_run, horizontal ? turn_x : turn_y, evt.time,
                                                step, largest, p.wheel_growth)
            pan = horizontal ? _pan_by(M, distance, 0) : _pan_by(M, 0, distance)
            return _add_wheel_run(_write_view_state(w, "transform", pan), w, run)
        end
    end
    tx, ty = _get_inset_total(box)
    cw = Int(canvas.w); ch = Int(canvas.h)
    acx, acy = (cw - tx) / 2.0, (ch - ty) / 2.0
    @gesture_case evt begin
        KeyDown(:equals; ctrl) => return _zoom_op(w, M, 1, acx, acy)
        KeyDown(:minus; ctrl)  => return _zoom_op(w, M, -1, acx, acy)
        KeyDown(:zero; ctrl)   => return M === affine_identity ? nothing :
                                         _write_view_state(w, "transform", affine_identity)
    end
    nothing
end

# ── WidgetToolbar ───────────────────────────────────────────────────────────

function print_document(p::WidgetToolbarToGraphicsCanvas, recursion, w::WidgetToolbar,
                        ctx::PrinterContext)
    w.visible == false && return WidgetChildrenIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    child_cells = make_reconciled_child_iomaps_cell(
        () -> Any[item for item in w.elements if item isa WidgetDocument],
        # A toolbar lays its items out at their own size, side by side, so it gives
        # them no slot and no minimum: an item that took one would stretch to the
        # whole band. It gives its edges instead, as bounded ranges, so an item
        # draws its content and a text in it wraps at the band's edge.
        (_, item) -> print_child(recursion, item, with_bounded_size(ctx; width = ctx.maximum_width,
                                                                         height = ctx.maximum_height)))
    build = Cell(@computation begin
        box = geometry[]
        content_x, content_y = _get_content_offset(box)
        item_gap = p.item_gap
        _, item_h = _text_size(p.measure, p.font, "M")
        child_iomaps = Any[]
        items = Any[]
        x_cursor = 0
        # The row is as tall as its tallest item, and at least a line of the font.
        content_height = item_h
        for cim in child_cells[]
            push!(child_iomaps, (content_x + x_cursor, content_y, cim))
            push!(items, _make_canvas(content_x + x_cursor, content_y, Any[cim.output]))
            # Advance by the item's *rendered* width (includes a leading icon, Stage 5),
            # not just its text — otherwise an icon'd item overlaps the next one.
            iw = _menu_item_width(cim)
            iw <= 0 && (iw = first(compute_text_extent(p.measure, "    ", p.font)))
            x_cursor += iw + item_gap
            content_height = max(content_height, _menu_item_height(cim))
        end
        content_width = max(0, x_cursor - item_gap)
        inset_width, inset_height = _get_inset_total(box)
        width, height = _compute_bar_extent(inset_width + content_width, inset_height + content_height,
                                            child_iomaps)
        width = _resolve_width(ctx, 0, width)
        height = _resolve_height(ctx, 0, height)
        elems = Any[]
        _push_box_parts!(elems, box, _get_box_colors(p, w), width - inset_width,
                         height - inset_height)
        first_item = length(elems) + 1
        append!(elems, items)
        _cut_content_at_box!(elems, first_item, box, width, height, content_width, content_height)
        (width = width, height = height, elements = elems, child_iomaps = child_iomaps)
    end)
    WidgetChildrenIoMap(p, w, _reactive_canvas_cell(0, 0, build), Cell(@computation build[].child_iomaps),
                        geometry)
end

map_reference_forward(::WidgetToolbarToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

map_reference_backward(::WidgetToolbarToGraphicsCanvas, iomap, reference) =
    _map_child_point(iomap, reference)

# A toolbar reads its items by the one reader of a container
# (`read_placed_children`). An item answers a press with its pressed look, so the
# press leaves the focus where it is.
read_intent(p::WidgetToolbarToGraphicsCanvas, recursion, change::Intent, iomap::WidgetChildrenIoMap) =
    read_placed_children(p, recursion, change, iomap, _get_element_children(iomap); annotate = false)

read_gesture(p::WidgetToolbarToGraphicsCanvas, iomap::WidgetChildrenIoMap, evt::KeyPress; answer = nothing) =
    read_placed_tab(p, iomap, evt, answer, _get_element_children(iomap); annotate = false)

# The children of a toolbar or a menu: the slot `i` is its `i`-th widget element.
_get_element_children(iomap) =
    _get_entry_children(iomap, slot -> _get_widget_element_steps(iomap.input.elements, slot))

# ── WidgetStatusBar (Stage 4) ─────────────────────────────────────────────────
# A non-interactive bottom band: stringified `segments` laid left-to-right on a
# muted surface, filling the available width when a parent seeded one.

@projection UntrackedCell struct WidgetStatusBarToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText
    item_gap::Int
end

WidgetStatusBarToGraphicsCanvas(theme; measure,
                                margin = inset_default, border = inset_default,
                                padding = _themed(Inset, theme, t -> t.status_bar_padding),
                                margin_color = color_transparent, border_color = color_transparent,
                                padding_color = _themed(StyleColor, theme, t -> t.chrome),
                                content_color = _themed(StyleColor, theme, t -> t.chrome),
                                label_text = _themed(StyleText, theme, _get_quiet_text),
                                item_gap = _themed(Int, theme, t -> t.item_gap)) =
    WidgetStatusBarToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                    padding_color, content_color, label_text, item_gap)

function print_document(p::WidgetStatusBarToGraphicsCanvas, recursion, w::WidgetStatusBar,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    # A status bar is one line, so its height comes from the font of its labels
    # and from its insets, and not from its words. A segment that says something
    # else, as the selection does on each key, changes what the bar draws and not
    # the room the bands around it have.
    height = Cell(@computation begin
        _, inset_height = _get_inset_total(geometry[])
        label = _get_part_text(w, :label_text, p.label_text)
        _resolve_height(ctx, 0, compute_line_box(p.measure, "", label.font).height + inset_height)
    end)
    build = Cell(@computation begin
        box = geometry[]
        content_x, content_y = _get_content_offset(box)
        inset_width, inset_height = _get_inset_total(box)
        item_gap = p.item_gap
        label = _get_part_text(w, :label_text, p.label_text)
        labels = Any[]
        x = 0
        for (i, seg) in enumerate(w.elements)
            s = string(seg)
            tw, _ = _text_size(p.measure, label.font, s)
            i == 1 || (x += item_gap)
            _push_text!(labels, p.measure, label.font, s, content_x + x, content_y, label.color)
            x += tw
        end
        width = _resolve_width(ctx, 0, x + inset_width)
        elements = Any[]
        _push_box_parts!(elements, box, _get_box_colors(p, w),
                         width - inset_width, height[] - inset_height)
        _, line_height = _text_size(p.measure, label.font, "M")
        _cut_content_at_box!(labels, 1, box, width, height[], x, line_height)
        append!(elements, labels)
        (width=width, elements=elements)
    end)
    WidgetBoxIoMap(p, w, GraphicsCanvas(Int32(0), Int32(0),
                                        Cell(@computation Int32(build[].width)),
                                        Cell(@computation Int32(height[])),
                                        CellVector(@computation build[].elements),
                                        layout_none, true, Cell(nothing)),
                   geometry)
end

map_reference_forward(::WidgetStatusBarToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetStatusBarToGraphicsCanvas, iomap, reference) = nothing
read_gesture(::WidgetStatusBarToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetStatusBarToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# ── WidgetScrollBar ─────────────────────────────────────────────────────────

# The extent of a scroll bar on one axis: its authored size, else the extent
# that its parent offers, else its thickness across and nothing along, raised to
# `minimum`, the minimum of its range, where it has one. `space` is the extent of
# the space given around the bar on the axis, which an offer and a minimum hold
# and an authored size and the thickness do not.
function _get_scroll_bar_extent(authored::Int, offered, along::Bool, thickness::Int, space::Int,
                                minimum = nothing)
    authored > 0 && return authored + space
    offered === nothing || return Int(offered[])
    max(along ? 0 : thickness + space, minimum === nothing ? 0 : Int(minimum[]))
end

# The track of a scroll bar and its thumb inside it, as `(x, y, w, h)` in the
# canvas of the bar, from the shape and the extent of the bar and its value.
function _get_scroll_bar_thumb(p::WidgetScrollBarToGraphicsCanvas, box::BoxGeometry, w::WidgetScrollBar,
                               width::Int, height::Int)
    cox, coy = _get_content_offset(box)
    tx, ty = _get_inset_total(box)
    cw = max(1, width - tx)
    ch = max(1, height - ty)
    value = clamp(Float64(w.value), 0.0, 1.0)
    thumb_size = clamp(Float64(w.thumb_size), 0.05, 1.0)
    if w.orientation === :horizontal
        tw = min(cw, max(p.minimum_thumb_length, Int(round(thumb_size * cw))))
        ((cox, coy, cw, ch), (cox + Int(round(value * (cw - tw))), coy, tw, ch))
    else
        th = min(ch, max(p.minimum_thumb_length, Int(round(thumb_size * ch))))
        ((cox, coy, cw, ch), (cox, coy + Int(round(value * (ch - th))), cw, th))
    end
end

# A cell of the value that `get_value()` gives and the clock time of its last
# change, as `(value, time)`. `is_change(old, new)` says what a change is. The
# first run sees no change, and the time is -Inf until a change. The time is read
# with `get_clock_time`, which records nothing, so the cell computes again only
# when what `get_value` reads changes. With no clock the time stays -Inf.
function _make_change_time_cell(get_value::Function, clock, is_change::Function = !=)
    previous = Ref{Union{Some, Nothing}}(nothing)
    at = Ref(-Inf)
    Cell(@computation begin
        value = get_value()
        seen = previous[]
        if seen !== nothing && clock !== nothing && is_change(something(seen), value)
            at[] = get_clock_time(clock)
        end
        previous[] = Some(value)
        (value, at[])
    end)
end

# Whether less than `duration` seconds passed on `clock` since `start`. While they
# did, the read subscribes to the clock, so the caller computes again on the next
# frame; after that it reads no clock, and the editor draws no frame for it.
function _is_within_duration(clock, start::Float64, duration::Real)
    clock === nothing && return false
    get_clock_time(clock) - start < duration || return false
    get_reactive_clock_time(clock) - start < duration
end

# The share of the shown color of a bar, from the pair `(showing, since)` of
# whether it shows and the clock time of the last change of that: 1 while it
# shows, and from 1 down to 0 over `duration` seconds after it stops.
function _compute_scroll_bar_share(clock, shown::Tuple{Bool, Float64}, duration::Real)
    showing, since = shown
    showing && return 1.0
    _is_within_duration(clock, since, duration) || return 0.0
    1.0 - (get_clock_time(clock) - since) / duration
end

# The color `fraction` of the way from `a` to `b`. The channels mix in
# proportion to the alpha of each end, so a transparent end takes the color of
# the other end and only its alpha changes.
function _mix_colors(a::StyleColor, b::StyleColor, fraction::Real)
    fraction <= 0 && return a
    fraction >= 1 && return b
    alpha = a.alpha + (b.alpha - a.alpha) * fraction
    alpha <= 0 && return color_transparent
    mix(x, y) = (x * a.alpha + (y * b.alpha - x * a.alpha) * fraction) / alpha
    StyleColor(mix(a.red, b.red), mix(a.green, b.green), mix(a.blue, b.blue), alpha)
end

# Whether a bar shows a change of its value from `old` to `new` as a scroll: the
# value moved and the thumb kept its size. A change of both is a change of the
# size of the content or of the view, such as a typed line or a log that grows.
_is_scroll_bar_scroll(old, new) = old[1] != new[1] && old[2] == new[2]

# A scroll bar is as long as its parent offers and as thick as its theme says,
# unless it authors a size. Its track and its thumb read the value in cells, so
# a scroll moves the thumb and prints nothing again. Both take their lit colors
# while the pointer is on the bar or its thumb is dragged. Else the thumb takes
# its scrolled color for `show_duration` seconds of the clock of `ctx` after a
# scroll, and both take their colors at rest, which are transparent unless a
# maker gives them. When the bar stops showing, the thumb goes from its scrolled
# color to its color at rest over `fade_duration` seconds. A clock that no code
# writes keeps a fade at its start. The pointer is an arrow over the bar, also
# over a text under it.
function print_document(p::WidgetScrollBarToGraphicsCanvas, _, w::WidgetScrollBar,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    pos = w.position
    px = pos isa Point2D ? _sc(Int(pos.x[])) : 0
    py = pos isa Point2D ? _sc(Int(pos.y[])) : 0
    sz = w.size
    horizontal = w.orientation === :horizontal
    offered_w = ctx === nothing ? nothing : get_exact_width(ctx)
    offered_h = ctx === nothing ? nothing : get_exact_height(ctx)
    space_width, space_height = _get_given_space_extent(ctx, :x), _get_given_space_extent(ctx, :y)
    minimum_w = ctx === nothing ? nothing : ctx.minimum_width
    minimum_h = ctx === nothing ? nothing : ctx.minimum_height
    width = Cell(@computation Int32(_get_scroll_bar_extent(sz isa Point2D ? Int(sz.x[]) : 0,
                                                           offered_w, horizontal, p.thickness, space_width,
                                                           minimum_w)))
    height = Cell(@computation Int32(_get_scroll_bar_extent(sz isa Point2D ? Int(sz.y[]) : 0,
                                                            offered_h, !horizontal, p.thickness, space_height,
                                                            minimum_h)))
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    parts = Cell(@computation _get_scroll_bar_thumb(p, geometry[], w, Int(width[]), Int(height[])))
    lit = Cell(@computation _is_under_pointer(w) || w.thumb_drag !== nothing)
    clock = ctx === nothing ? nothing : ctx.clock
    scroll = _make_change_time_cell(() -> (Float64(w.value), Float64(w.thumb_size)), clock,
                                    _is_scroll_bar_scroll)
    scrolled = Cell(@computation _is_within_duration(clock, scroll[][2], p.show_duration))
    track_rest, track_lit = _get_state_color(p, w, :track), _get_state_color(p, w, :track; state = :hovered)
    thumb_rest, thumb_lit = _get_state_color(p, w, :thumb), _get_state_color(p, w, :thumb; state = :hovered)
    thumb_scrolled = _get_state_color(p, w, :thumb; state = :scrolled)
    # Whether the bar shows, and the clock time of the last change of that. The
    # scroll is read first, so a scroll under the pointer counts too.
    shown = _make_change_time_cell(() -> (recent = scrolled[]; lit[] || recent), clock)
    share = Cell(@computation _compute_scroll_bar_share(clock, shown[], p.fade_duration))
    track_color = Cell(@computation lit[] ? track_lit : track_rest)
    thumb_color = Cell(@computation (fraction = share[];
                                     lit[] ? thumb_lit : _mix_colors(thumb_rest, thumb_scrolled, fraction)))
    colors = (track_color, thumb_color)
    function make_rect(part::Int)
        rect = GraphicsRect(0, 0, 0, 0; color = color_transparent)
        for (k, field) in enumerate((:x, :y, :w, :h))
            set_cell_computation!(getfield(rect, field), () -> Int32(parts[][part][k]))
        end
        for corner in (:radius_tl, :radius_tr, :radius_br, :radius_bl)
            set_cell_computation!(getfield(rect, corner),
                                  () -> Int32(min(parts[][part][3], parts[][part][4]) ÷ 2))
        end
        color = colors[part]
        set_cell_computation!(getfield(rect, :color), () -> color[])
        rect
    end
    elems = Any[]
    box = geometry[]
    tx, ty = _get_inset_total(box)
    _push_following_box_bands!(elems, box, _get_box_colors(p, w),
                               Cell(@computation Int32(max(1, Int(width[]) - tx))),
                               Cell(@computation Int32(max(1, Int(height[]) - ty))))
    push!(elems, make_rect(1))
    push!(elems, make_rect(2))
    space_left, space_top, _, _ = box.space
    push!(elems, GraphicsPointerShape(Cell(Int32(space_left)), Cell(Int32(space_top)),
                                      Cell(@computation Int32(max(0, Int(width[]) - space_width))),
                                      Cell(@computation Int32(max(0, Int(height[]) - space_height))), :arrow))
    WidgetBoxIoMap(p, w, GraphicsCanvas(Cell(Int32(px)), Cell(Int32(py)), width, height,
                                        CellVector(Cell[Cell(e) for e in elems]),
                                        layout_none, true, Cell(nothing)),
                   geometry)
end

map_reference_forward(::WidgetScrollBarToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

function map_reference_backward(::WidgetScrollBarToGraphicsCanvas, iomap, reference)
    return nothing
end

# The place of the point `(x, y)` along a bar, and the track and the thumb of the
# bar, each `(start, length)` along it, in the frame of the bar.
function _find_scroll_bar_place(p::WidgetScrollBarToGraphicsCanvas, iomap::WidgetBoxIoMap, x::Int, y::Int)
    w = iomap.input
    canvas = iomap.output
    track, thumb = _get_scroll_bar_thumb(p, _get_box_geometry(iomap), w, Int(canvas.w), Int(canvas.h))
    w.orientation === :horizontal ?
        (x - Int(canvas.x), (track[1], track[3]), (thumb[1], thumb[3])) :
        (y - Int(canvas.y), (track[2], track[4]), (thumb[2], thumb[4]))
end

# The value that puts the middle of the thumb at `along`.
_compute_scroll_bar_jump(along::Int, track, thumb) =
    clamp(Float64(along - track[1] - thumb[2] ÷ 2) / max(1, track[2] - thumb[2]), 0.0, 1.0)

# The value one page from `value` toward `along`: one page is the part of the
# content that the view shows, `thumb_size / (1 - thumb_size)` in units of the
# value. A thumb that fills the track moves nothing.
function _compute_scroll_bar_page(w::WidgetScrollBar, along::Int, thumb)
    value = clamp(Float64(w.value), 0.0, 1.0)
    share = clamp(Float64(w.thumb_size), 0.0, 1.0)
    share >= 1.0 && return value
    direction = along < thumb[1] ? -1 : 1
    clamp(value + direction * share / (1.0 - share), 0.0, 1.0)
end

# A write of the value, or `nothing` when the bar already has it.
_write_scroll_bar_value(w::WidgetScrollBar, value::Float64) =
    value == Float64(w.value) ? nothing : ReplaceReferencedValueOperation(w, "value", value)

# The start of a drag of the thumb at `along`, from the value `value`, with
# `travel` pixels of track that the thumb can move along: the place and the value
# of the press are kept, so each move adds its distance to the value of the press
# and the thumb keeps the point where the pointer took it.
function _start_scroll_bar_drag(w::WidgetScrollBar, along::Int, value::Float64, travel::Int)
    operations = Any[_write_view_state(w, "thumb_drag", (along = along, value = value, travel = travel)),
                     StartDragOperation(EmptyReference(), nothing),
                     make_screen_pointer_shape_operation(:arrow)]
    jump = _write_scroll_bar_value(w, value)
    jump === nothing || pushfirst!(operations, jump)
    CompoundOperation(operations)
end

# The end of a drag of the thumb: the thumb is no longer held, and the pointer
# takes the shape of the part under it again.
function _end_scroll_bar_drag(w::WidgetScrollBar)
    w.thumb_drag === nothing && return nothing
    CompoundOperation(Any[_write_view_state(w, "thumb_drag", nothing),
                          make_screen_pointer_shape_operation(nothing)])
end

# The place of a pointer gesture along a bar, in the frame of the gesture.
_get_scroll_bar_along(w::WidgetScrollBar, gesture) = w.orientation === :horizontal ? gesture.x : gesture.y

"""
    read_scroll_bar_drag(bar, gesture) -> Operation or nothing

The answer of `bar` to a part of the drag of its thumb, a `DragMove`, a `DragEnd`
or a `DragCancel`, from its `thumb_drag` alone: a move adds its distance along
the bar to the value of the press, the end lets the thumb go, and the cancel
puts back the value of the press. `nothing` when no drag of the thumb is on.

The point of the gesture is in the frame that the press was kept in. The bar
keeps it in its own frame; an owner that keeps the drag of a bar it gave a
widget keeps it in its own with [`make_owned_scroll_bar_drag`](@ref), and gives
each part of the drag to this function.
"""
function read_scroll_bar_drag(w::WidgetScrollBar, gesture)
    drag = w.thumb_drag
    drag === nothing && return nothing
    if gesture isa DragMove
        value = drag.value + (_get_scroll_bar_along(w, gesture) - drag.along) / max(1, drag.travel)
        return _write_scroll_bar_value(w, clamp(value, 0.0, 1.0))
    end
    gesture isa Union{DragEnd,DragCancel} || return nothing
    ending = _end_scroll_bar_drag(w)
    gesture isa DragEnd && return ending
    back = _write_scroll_bar_value(w, Float64(drag.value))
    back === nothing ? ending : CompoundOperation(Any[ending.operations..., back])
end

"""
    make_owned_scroll_bar_drag(answer, bar, press) -> answer

`answer` with the start of the drag of the thumb of `bar` kept in the frame of
`press`, the gesture that started it, and marked as owned. An owner that gives a
widget a bar and keeps the drag of its thumb itself, because no path reaches the
bar, passes its answer to the press through this, and reads each part of the
drag with [`read_scroll_bar_drag`](@ref) in that same frame. The bar, and the
pane or the table that draws it, leave an owned drag to its owner.
"""
function make_owned_scroll_bar_drag(answer, w::WidgetScrollBar, press)
    answer isa CompoundOperation || return answer
    operations = map(answer.operations) do operation
        write = operation isa ReplaceViewStateOperation ? get_wrapped_operation(operation) : operation
        (write isa ReplaceReferencedValueOperation && write.document === w &&
         write.reference isa ConcreteReference && write.reference.head == FieldReferenceStep("thumb_drag") &&
         write.value isa NamedTuple) || return operation
        _write_view_state(w, "thumb_drag",
                          merge(write.value, (along = _get_scroll_bar_along(w, press), owned = true)))
    end
    CompoundOperation(operations)
end

"""
    keep_owned_scroll_bar_drag(answer, bar, press) -> answer

`answer` to `press`, a press on `bar`, for an owner that draws the bar over its own
canvas and keeps the drag of its thumb: the drag is owned
([`make_owned_scroll_bar_drag`](@ref)), and its start is at the owner, so each part
of the drag comes to the owner, which reads it with [`read_scroll_bar_drag`](@ref).
`press` is in the frame of the owner.
"""
function keep_owned_scroll_bar_drag(answer, w::WidgetScrollBar, press)
    answer = make_owned_scroll_bar_drag(answer, w, press)
    answer isa CompoundOperation || return answer
    CompoundOperation(Any[o isa StartDragOperation ? StartDragOperation(EmptyReference(), o.dragged) : o
                          for o in answer.operations])
end

"""
    convert_scroll_bar_value_writes(answer, bar, convert) -> answer or nothing

`answer` with each write of the value of `bar` replaced by `convert(value)`, the
scroll of the owner that the value asks for, and left out where `convert` gives
`nothing`. `nothing` when nothing is left. An owner that gives a bar to the parts
it draws turns the page of a click on the track, and each move of a drag of the
thumb, into its own scroll with it.
"""
function convert_scroll_bar_value_writes(answer, w::WidgetScrollBar, convert)
    if answer isa CompoundOperation
        kept = Any[]
        for operation in answer.operations
            converted = convert_scroll_bar_value_writes(operation, w, convert)
            converted === nothing || push!(kept, converted)
        end
        return isempty(kept) ? nothing : length(kept) == 1 ? kept[1] : CompoundOperation(kept)
    end
    write = answer isa ReplaceViewStateOperation ? get_wrapped_operation(answer) : answer
    (write isa ReplaceReferencedValueOperation && write.document === w &&
     write.reference isa ConcreteReference && write.reference.head == FieldReferenceStep("value")) ||
        return answer
    convert(write.value)
end

# Whether the drag of the thumb of `w` is on and its owner keeps it.
_is_owned_scroll_bar_drag(w::WidgetScrollBar) =
    (drag = w.thumb_drag; drag isa NamedTuple && get(drag, :owned, false) === true)

# A press on the thumb takes it, and Shift and a press on the track put the
# middle of the thumb under the pointer and take it there. A click on the track
# moves one page toward the pointer: a real click and the click that a script
# sends are one `MouseClick` each, so each moves one page. The drag comes by the
# path of the bar, wherever the pointer is, and the press is kept in the frame of
# the bar.
function read_gesture(p::WidgetScrollBarToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    w = iomap.input
    w isa WidgetScrollBar || return nothing
    @gesture_case evt begin
        MouseDown(button, x, y) => begin
            (button === :left && !_outside_widget(iomap, evt)) || return nothing
            along, track, thumb = _find_scroll_bar_place(p, iomap, x, y)
            travel = track[2] - thumb[2]
            press = _get_scroll_bar_along(w, evt)
            on_thumb = thumb[1] <= along < thumb[1] + thumb[2]
            on_thumb && return _start_scroll_bar_drag(w, press, clamp(Float64(w.value), 0.0, 1.0), travel)
            evt.modifiers.shift || return nothing
            _start_scroll_bar_drag(w, press, _compute_scroll_bar_jump(along, track, thumb), travel)
        end
        MouseClick(button, x, y) => begin
            (button === :left && !_outside_widget(iomap, evt)) || return nothing
            along, track, thumb = _find_scroll_bar_place(p, iomap, x, y)
            evt.modifiers.shift &&
                return _write_scroll_bar_value(w, _compute_scroll_bar_jump(along, track, thumb))
            thumb[1] <= along < thumb[1] + thumb[2] && return nothing
            _write_scroll_bar_value(w, _compute_scroll_bar_page(w, along, thumb))
        end
        DragMove(x, y) => _is_owned_scroll_bar_drag(w) ? nothing : read_scroll_bar_drag(w, evt)
        DragEnd => _is_owned_scroll_bar_drag(w) ? nothing : read_scroll_bar_drag(w, evt)
        DragCancel => _is_owned_scroll_bar_drag(w) ? nothing : read_scroll_bar_drag(w, evt)
        _ => nothing
    end
end

# ════════════════════════════════════════════════════════════════════════════
# Extension widgets
# ════════════════════════════════════════════════════════════════════════════

# The reference maps and the two jobs of a widget that takes no input: an icon, a
# separator, a progress bar or ring, a highlight, a skeleton and a swatch only show
# a value, so no gesture on them makes an operation and no operation maps back.
macro _printer_only(P)
    quote
        map_reference_forward(::$(esc(P)), iomap, reference) = nothing
        map_reference_backward(::$(esc(P)), iomap, reference) = nothing
        read_gesture(::$(esc(P)), iomap, gesture; answer = nothing) = nothing
        map_operation_backward(::$(esc(P)), iomap, operation) = nothing
    end
end

# ── WidgetIcon ──────────────────────────────────────────────────────────────

# The size of `icon` in its place: its own size when it gives one, else `size`.
_get_icon_size(icon::WidgetIcon, size::Int) = icon.size > 0 ? _sc(icon.size) : size
_get_icon_size(icon, size::Int) = size

@projection UntrackedCell struct WidgetIconToGraphicsCanvas
    measure::TextMeasure
    label_text::StyleText            # the colour of an icon with no role, and the line it is as tall as
    badge::Any                       # the colours of the roles of the icon and of its marks
end

WidgetIconToGraphicsCanvas(theme; measure,
                           label_text = _themed(StyleText, theme, t -> StyleText(t.font, t.foreground)),
                           badge = WidgetBadgeToGraphicsCanvas(theme; measure)) =
    WidgetIconToGraphicsCanvas(measure, label_text, badge)

# An icon with its corner marks, as tall as a line of the label font or as its own
# size. The canvas is the box of the glyph, and the marks stand half outside it.
# An icon draws no box. Its shape holds only the space given around it.
function print_document(p::WidgetIconToGraphicsCanvas, recursion, w::WidgetIcon,
                        ctx::PrinterContext)
    box = BoxGeometry(_get_given_space(ctx), _NO_SPACE, _NO_SPACE, _NO_SPACE)
    WidgetBoxIoMap(p, w, _reactive_canvas(0, 0, () -> begin
        _, line = _text_size(p.measure, p.label_text.font, "M")
        size = icon_width(w, _get_icon_size(w, Int(line)))
        x, y = _get_content_offset(box)
        space_width, space_height = _get_space_total(box)
        elements = Any[]
        size > 0 && _push_decorated_icon!(elements, p.badge, w, x, y, size, p.label_text.color,
                                          color_transparent)
        (width = size + space_width, height = size + space_height, elements = elements)
    end), box)
end
@_printer_only WidgetIconToGraphicsCanvas

# ── WidgetBadge ─────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetBadgeToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText
    secondary_padding_color::StyleColor
    secondary_content_color::StyleColor
    secondary_border_color::StyleColor
    secondary_label_text::StyleText
    destructive_padding_color::StyleColor
    destructive_content_color::StyleColor
    destructive_border_color::StyleColor
    destructive_label_text::StyleText
    outline_padding_color::StyleColor
    outline_content_color::StyleColor
    outline_border_color::StyleColor
    outline_label_text::StyleText
    success_surface_color::StyleColor
    success_label_text::StyleText
    warning_surface_color::StyleColor
    warning_label_text::StyleText
    error_surface_color::StyleColor
    error_label_text::StyleText
    info_surface_color::StyleColor
    info_label_text::StyleText
    accent_surface_color::StyleColor
    accent_label_text::StyleText
    selected_color::StyleColor                 # the band of the text selected as a whole
end

# The border inset is the theme's width in every variant, so a badge keeps its
# size when its variant changes; only the outline variant shows a visible
# border color. A role has a surface and a text of its own, and no border.
WidgetBadgeToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                            margin = inset_default,
                            border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                            padding = _themed(Inset, theme, t -> t.compact_padding),
                            margin_color = color_transparent, border_color = color_transparent,
                            padding_color = _themed(StyleColor, theme, t -> t.primary),
                            content_color = _themed(StyleColor, theme, t -> t.primary),
                            label_text = _themed(StyleText, theme, t -> StyleText(t.badge_font, t.primary_foreground)),
                            secondary_padding_color = _themed(StyleColor, theme, t -> t.secondary),
                            secondary_content_color = _themed(StyleColor, theme, t -> t.secondary),
                            secondary_border_color = color_transparent,
                            secondary_label_text =
                                _themed(StyleText, theme, t -> StyleText(t.badge_font, t.secondary_foreground)),
                            destructive_padding_color = _themed(StyleColor, theme, t -> t.destructive),
                            destructive_content_color = _themed(StyleColor, theme, t -> t.destructive),
                            destructive_border_color = color_transparent,
                            destructive_label_text =
                                _themed(StyleText, theme, t -> StyleText(t.badge_font, t.destructive_foreground)),
                            outline_padding_color = _themed(StyleColor, theme, t -> t.background),
                            outline_content_color = _themed(StyleColor, theme, t -> t.background),
                            outline_border_color = _themed(StyleColor, theme, t -> t.border),
                            outline_label_text =
                                _themed(StyleText, theme, t -> StyleText(t.badge_font, t.foreground)),
                            success_surface_color = _themed(StyleColor, theme, t -> t.success_surface),
                            success_label_text =
                                _themed(StyleText, theme, t -> StyleText(t.badge_font, t.success_foreground)),
                            warning_surface_color = _themed(StyleColor, theme, t -> t.warning_surface),
                            warning_label_text =
                                _themed(StyleText, theme, t -> StyleText(t.badge_font, t.warning_foreground)),
                            error_surface_color = _themed(StyleColor, theme, t -> t.error_surface),
                            error_label_text =
                                _themed(StyleText, theme, t -> StyleText(t.badge_font, t.error_foreground)),
                            info_surface_color = _themed(StyleColor, theme, t -> t.info_surface),
                            info_label_text =
                                _themed(StyleText, theme, t -> StyleText(t.badge_font, t.info_foreground)),
                            accent_surface_color = _themed(StyleColor, theme, t -> t.accent),
                            accent_label_text =
                                _themed(StyleText, theme, t -> StyleText(t.badge_font, t.accent_foreground)),
                            selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetBadgeToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                                content_color, label_text,
                                secondary_padding_color, secondary_content_color, secondary_border_color,
                                secondary_label_text,
                                destructive_padding_color, destructive_content_color, destructive_border_color,
                                destructive_label_text,
                                outline_padding_color, outline_content_color, outline_border_color,
                                outline_label_text,
                                success_surface_color, success_label_text,
                                warning_surface_color, warning_label_text,
                                error_surface_color, error_label_text,
                                info_surface_color, info_label_text,
                                accent_surface_color, accent_label_text, selected_color)

# The roles a badge takes, each with a surface and a text in the badge printer.
const _BADGE_ROLES = (:success, :warning, :error, :info, :accent)

# The colors of the four box parts of a badge and the style of its text: those of
# its role when it has one, else those of its variant.
function _get_badge_style(p::WidgetBadgeToGraphicsCanvas, w::WidgetBadge)
    role = w.role
    if role !== nothing
        role in _BADGE_ROLES ||
            throw(ArgumentError("a badge has no role $(repr(role)); the roles are $(_BADGE_ROLES)"))
        surface = getproperty(p, Symbol(role, "_surface_color"))
        return (colors = (margin = color_transparent, border = color_transparent,
                          padding = surface, content = surface),
                label = getproperty(p, Symbol(role, "_label_text")))
    end
    variant = w.variant === :default ? nothing : w.variant
    (colors = _get_box_colors(p, w; variant), label = _get_state_text(p, w, :label; variant))
end

# The size of badge `w` of shape `box` as `p` draws it: its text, its padding and
# its border. A widget that holds badges, such as the strip of a tabbed pane,
# computes the shape of each with the badge printer of its theme, measures it, and
# draws it with `_build_badge_elements`, so a badge looks the same in every host.
function _measure_badge(p::WidgetBadgeToGraphicsCanvas, w::WidgetBadge, box::BoxGeometry)
    style = _get_badge_style(p, w)
    content_width, content_height = _text_size(p.measure, style.label.font, string(w.content))
    inset_width, inset_height = _get_inset_total(box)
    (content_width + inset_width, content_height + inset_height)
end

# The graphics of badge `w` of shape `box`, `width` by `height`, with its top left
# corner at the origin: the pill and its text. With `drawn`, a vector of
# `DrawnTextLine`, a content that the badge draws as a text records its line as the part
# `.content`.
function _build_badge_elements(p::WidgetBadgeToGraphicsCanvas, w::WidgetBadge, box::BoxGeometry,
                               width::Int, height::Int; drawn = nothing)
    style = _get_badge_style(p, w)
    text = string(w.content)
    content_width, content_height = _text_size(p.measure, style.label.font, text)
    inset_width, inset_height = _get_inset_total(box)
    content_x, content_y = _get_content_offset(box)
    border_box_height = box.border[2] + box.padding[2] + content_height + box.padding[4] + box.border[4]
    elements = Any[]
    _push_box_parts!(elements, box, style.colors, width - inset_width, height - inset_height;
                     radius = border_box_height ÷ 2)
    _push_text!(elements, p.measure, style.label.font, text, content_x, content_y, style.label.color)
    drawn === nothing || _is_drawn_value(w.content) && push!(drawn, DrawnTextLine(last(elements), _make_content_part(), 0))
    _cut_content_at_box!(elements, length(elements), box, width, height, content_width, content_height)
end

function print_document(p::WidgetBadgeToGraphicsCanvas, recursion, w::WidgetBadge,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(Computation(() -> begin
        box = geometry[]
        natural_width, natural_height = _measure_badge(p, w, box)
        badge_width  = _resolve_width(ctx, 0, natural_width)
        badge_height = _resolve_height(ctx, 0, natural_height)
        drawn = DrawnTextLine[]
        (width = badge_width, height = badge_height,
         elements = _build_badge_elements(p, w, box, badge_width, badge_height; drawn), drawn = drawn)
    end))
    WidgetBoxIoMap(p, w, _make_drawn_text_canvas(_origin(position)..., build, w, p.measure, p.selected_color),
                   geometry, Cell(@computation build[].drawn))
end

# A badge maps and reads a click on its text as a label does.
map_reference_forward(::WidgetBadgeToGraphicsCanvas, iomap, reference) = _map_drawn_text_forward(iomap, reference)
map_reference_backward(p::WidgetBadgeToGraphicsCanvas, iomap, reference) =
    _map_drawn_text_backward(p, iomap, reference)
read_gesture(p::WidgetBadgeToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) =
    answer === nothing ? (_read_drawn_text(p, iomap, evt)) : nothing

# ── WidgetSeparator ─────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetSeparatorToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    divider_stroke::StyleStroke    # color + width of the rule
end

WidgetSeparatorToGraphicsCanvas(theme;
                                margin = inset_default, border = inset_default, padding = inset_default,
                                margin_color = color_transparent, border_color = color_transparent,
                                padding_color = color_transparent, content_color = color_transparent,
                                divider_stroke =
                                    _themed(StyleStroke, theme, t -> StyleStroke(t.border, t.border_width))) =
    WidgetSeparatorToGraphicsCanvas(margin, border, padding, margin_color, border_color, padding_color,
                                    content_color, divider_stroke)

function print_document(p::WidgetSeparatorToGraphicsCanvas, recursion, w::WidgetSeparator,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    WidgetBoxIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        rule_length = _sc(Int(w.length))
        divider_stroke = _get_state_stroke(p, w, :divider)
        thickness = max(1, Int(divider_stroke.width))
        box = geometry[]
        colors = _get_box_colors(p, w)
        inset_width, inset_height = _get_inset_total(box)
        space_width, space_height = _get_space_total(box)
        content_x, content_y = _get_content_offset(box)
        elements = Any[]
        # An authored length does not hold the space around the box, which
        # `_resolve_size` adds.
        if w.orientation === :vertical
            outer_height = _resolve_height(ctx, rule_length > 0 ? rule_length + inset_height - space_height : 0,
                                           rule_length + inset_height)
            line_length = outer_height - inset_height
            outer_width = thickness + inset_width
            _push_box_parts!(elements, box, colors, thickness, line_length)
            # The rule fills its band, so it draws inside the box.
            push!(elements, GraphicsRect(content_x, content_y, thickness, line_length;
                                         color = divider_stroke.color, radius = 0))
            (width=outer_width, height=outer_height, elements=elements)
        else
            outer_width = _resolve_width(ctx, rule_length > 0 ? rule_length + inset_width - space_width : 0,
                                         rule_length + inset_width)
            line_length = outer_width - inset_width
            outer_height = thickness + inset_height
            _push_box_parts!(elements, box, colors, line_length, thickness)
            push!(elements, GraphicsRect(content_x, content_y, line_length, thickness;
                                         color = divider_stroke.color, radius = 0))
            (width=outer_width, height=outer_height, elements=elements)
        end
    end), geometry)
end
@_printer_only WidgetSeparatorToGraphicsCanvas

# ── WidgetCard ──────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetCardToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor          # card fill, in the :card variant
    content_color::StyleColor          # card fill, in the :card variant
    title_text::StyleText
    description_text::StyleText
    body_text::StyleText
    footer_text::StyleText
    header_color::StyleColor           # behind the title and the description
    header_line_stroke::StyleStroke    # the line under the band of the header
    body_color::StyleColor             # behind the content
    footer_color::StyleColor           # behind the footer
    tinted_border_color::StyleColor
    tinted_padding_color::StyleColor   # card fill, in the :tinted variant
    tinted_content_color::StyleColor   # card fill, in the :tinted variant
    muted_border_color::StyleColor
    muted_padding_color::StyleColor    # card fill, in the :muted variant
    muted_content_color::StyleColor    # card fill, in the :muted variant
    plain_border_color::StyleColor
    plain_padding_color::StyleColor
    plain_content_color::StyleColor
    row_border_color::StyleColor
    row_padding_color::StyleColor
    row_content_color::StyleColor
    row_hovered_color::StyleColor      # the band of a :row card under the pointer
    row_selected_color::StyleColor     # the band of a :row card that holds the selection, and of a text selected as a whole
    chevron_color::StyleColor          # the fold mark of a collapsible card
    graphics_style::NamedTuple         # the ring over the slot selected as a whole
    corner_radius::Int
    title_gap::Int
    section_gap::Int
    chevron_size::Int                  # its half-size
    chevron_nudge::Int                 # the mark, one pixel under the header's middle line
end

# The padding of the projection is the theme's container padding on every side,
# unless the card names its own (`nothing` takes this default, by the rule of
# `_get_inset`).
WidgetCardToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                           margin = inset_default,
                           border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                           padding = _themed(Inset, theme, t -> _make_uniform_inset(t.container_padding)),
                           margin_color = color_transparent,
                           border_color = _themed(StyleColor, theme, t -> t.border),
                           padding_color = _themed(StyleColor, theme, t -> t.card),
                           content_color = _themed(StyleColor, theme, t -> t.card),
                           title_text = _themed(StyleText, theme, _get_title_text),
                           description_text = _themed(StyleText, theme, _get_quiet_text),
                           body_text = _themed(StyleText, theme, t -> StyleText(t.font, t.card_foreground)),
                           footer_text = _themed(StyleText, theme, _get_quiet_text),
                           header_color = _themed(StyleColor, theme, t -> t.background),
                           header_line_stroke =
                               _themed(StyleStroke, theme, t -> StyleStroke(t.border, t.border_width)),
                           body_color = color_transparent,
                           footer_color = color_transparent,
                           # The tint is NEUTRAL, and it is a step of depth rather than a change
                           # of hue. Two quiet surfaces nest — a band holds a panel — so they have
                           # to be ordered, and a ladder only reads as one if every rung moves the
                           # same way. The accent-derived tint moved toward BLUE while `muted`
                           # moved toward grey, so against any other color on the page the band
                           # read as a cast on the background rather than as a surface, and beside
                           # a panel the two pulled apart instead of stacking.
                           #
                           # Neutral leaves the role to be said by the thing that says it well: the
                           # colored mark and word on the role line.
                           tinted_border_color = _themed(StyleColor, theme, t -> t.border),
                           tinted_padding_color =
                               _themed(StyleColor, theme, t -> color_interpolate(t.muted, t.background, 0.5)),
                           tinted_content_color =
                               _themed(StyleColor, theme, t -> color_interpolate(t.muted, t.background, 0.5)),
                           muted_border_color = color_transparent,
                           muted_padding_color = _themed(StyleColor, theme, t -> t.muted),
                           muted_content_color = _themed(StyleColor, theme, t -> t.muted),
                           plain_border_color = color_transparent,
                           plain_padding_color = color_transparent, plain_content_color = color_transparent,
                           row_border_color = color_transparent,
                           row_padding_color = color_transparent, row_content_color = color_transparent,
                           row_hovered_color = _themed(StyleColor, theme, _get_hover_layer),
                           row_selected_color = _make_selected_row_color(graphics_theme),
                           chevron_color = _themed(StyleColor, theme, t -> t.muted_foreground),
                           graphics_style = _make_graphics_style(graphics_theme),
                           corner_radius = _themed(Int, theme, t -> t.radius),
                           title_gap = _themed(Int, theme, t -> t.title_gap),
                           section_gap = _themed(Int, theme, t -> t.section_gap),
                           chevron_size = _themed(Int, theme, t -> t.chevron),
                           chevron_nudge = _themed(Int, theme, t -> t.chevron_nudge)) =
    WidgetCardToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                               content_color, title_text, description_text, body_text, footer_text,
                               header_color, header_line_stroke, body_color, footer_color,
                               tinted_border_color, tinted_padding_color, tinted_content_color,
                               muted_border_color, muted_padding_color, muted_content_color,
                               plain_border_color, plain_padding_color, plain_content_color,
                               row_border_color, row_padding_color, row_content_color,
                               row_hovered_color, row_selected_color,
                               chevron_color, graphics_style, corner_radius, title_gap, section_gap,
                               chevron_size, chevron_nudge)

# The column a collapsible card's chevron takes, left of everything else the
# card draws: two half-sizes of the mark and the title gap. Zero for a card that
# does not fold, or has no title to fold from.
_card_chevron_column(p, w::WidgetCard) =
    (w.collapsible === true && w.title !== nothing) ? 2 * p.chevron_size + p.title_gap : 0

# The box a card of shape `box` folds from, as `(x0, y0, x1, y1)`: the chevron's
# column, as tall as the header row. `nothing` for a card that does not fold from a
# click. Only a collapsible card with a title folds, and only from its chevron, so
# a click on the title is a click on the title.
function _card_fold_box(p, w::WidgetCard, box::BoxGeometry, header_h::Integer)
    (w.collapsible === true && w.title !== nothing) || return nothing
    content_x, content_y = _get_content_offset(box)
    (content_x, content_y, content_x + _card_chevron_column(p, w), content_y + Int(header_h))
end

# Lay out the card body: stack title/description/content/footer top-to-bottom,
# size the card to them, and draw the box and the three region panels behind
# them. Reads the recursed title/content iomaps' reactive sizes (`inner.h[]`/
# `inner.w[]`), so the enclosing `build` cell re-runs when the content grows —
# that is what keeps the card's border, height, and child positions in step
# with reactive content. `box` is the shape of the card.
function _card_build(p, w, box::BoxGeometry, ctx, tim, cim)
    variant = w.variant === :card ? nothing : w.variant
    colors = _get_box_colors(p, w; variant)
    content_x, content_y = _get_content_offset(box)
    inset_width, inset_height = _get_inset_total(box)
    header_elements = Any[]
    drawn = DrawnTextLine[]
    body_elements = Any[]
    footer_elements = Any[]
    child_iomaps = Any[]
    max_content_width = 0   # widest content row, to size the card to its content
    y = content_y
    # A collapsible card draws a chevron in a column of its own, and everything
    # else — the title, the description, the body, the footer — starts past
    # that column, so the body lines up under the title's word and not under
    # the mark. The mark is pushed once the header's height is known, so it sits
    # on the header's own middle line. Reading `collapsed` here is what flips it
    # without a re-print.
    column = _card_chevron_column(p, w)
    padding = content_x + column
    pad_x = inset_width + column
    # The width the card's own texts break to: the width it was told to be, else
    # the width it was offered, less the insets on both sides and the chevron
    # column. With neither there is no bound, and each text is the one line it
    # measures.
    edge_w = ctx === nothing ? nothing : ctx.maximum_width
    # An authored width does not hold the space around the card, and `pad_x` does.
    authored_width = _sc(Int(w.width))
    text_bound = authored_width > 0 ? max(0, authored_width + _get_space_total(box)[1] - pad_x) :
                 edge_w !== nothing ? max(0, Int(edge_w[]) - pad_x) : 0
    header_top = y
    # The bottom of the ink of the header: the band of the head wraps the title and
    # the description, and not the gap that follows them.
    header_ink = y
    header_h = 0
    title_box = nothing
    title_text = _get_state_text(p, w, :title)
    if tim !== nothing
        push!(child_iomaps, (padding, y, tim))
        push!(header_elements, _make_canvas(padding, y, Any[tim.output]))
        inner = tim.output
        if inner isa GraphicsCanvas
            header_h = Int(inner.h[])
            max_content_width = max(max_content_width, Int(inner.w[]))
            header_ink = y + header_h
            y += header_h + p.title_gap
        else
            y += p.title_gap
        end
    elseif w.title !== nothing
        title_width, title_height = _push_text_block!(header_elements, p.measure, title_text,
                                                      string(w.title), padding, y, text_bound;
                                                      part = _card_title_reference(),
                                                      drawn = _is_drawn_value(w.title) ? drawn : nothing)
        title_box = (padding, y, title_width, title_height)
        header_h = title_height
        header_ink = y + title_height
        max_content_width = max(max_content_width, title_width); y += title_height + p.title_gap
    end
    if column > 0
        chevron_size = p.chevron_size
        # The mark sits one pixel under the header's middle line: a word's ink
        # sits under the middle of its box, and the mark belongs beside the ink.
        _push_chevron!(header_elements, p.measure, content_x + chevron_size, content_y + header_h ÷ 2 + p.chevron_nudge,
                       chevron_size, w.collapsed === true ? :right : :down,
                       _get_state_color(p, w, :chevron))
    end
    fold_box = _card_fold_box(p, w, box, header_h)
    if fold_box !== nothing
        # A container routes a press to the card only over something the card
        # drew, and the two strokes of the mark cover little of its column. A
        # transparent rectangle makes the whole column the target.
        x0, y0, x1, y1 = fold_box
        push!(header_elements, GraphicsRect(x0, y0, x1 - x0, y1 - y0; color = color_transparent, radius = 0))
    end
    description_text = _get_state_text(p, w, :description)
    if w.description !== nothing
        description_width, description_height =
            _push_text_block!(header_elements, p.measure, description_text,
                              string(w.description), padding, y, text_bound;
                              part = ConcreteReference(FieldReferenceStep("description"), EmptyReference()),
                              drawn = _is_drawn_value(w.description) ? drawn : nothing)
        max_content_width = max(max_content_width, description_width)
        header_ink = y + description_height
        y += description_height + p.section_gap
    end
    header_bottom = y
    # The band of the head stands the card's own padding under the title as well as
    # over it, then its line, then the gap before the body. So the body begins under
    # the band and nothing of it draws on the band.
    header_fill = _get_state_color(p, w, :header)
    header_rule = max(1, Int(p.header_line_stroke.width))
    band_top = _get_sides_outside(box, :padding)[2]
    band_h = 0
    if !is_color_transparent(header_fill) && header_ink > header_top
        band_h = (header_ink - band_top) + (header_top - band_top)
        y = band_top + band_h + header_rule + p.title_gap
    end
    body_top = y
    content = w.content
    # A collapsed card draws its header and nothing else. Reading `collapsed`
    # here is what lets a card whose body is a plain Document fold: such a body
    # cannot make itself empty the way a reactive `CellVector` content can (see
    # `_collapsible_card` in ObjectToWidget). The recursed `cim` stays alive
    # outside this cell, so unfolding places the child again without a re-print.
    collapsed = w.collapsed === true
    body_text = _get_state_text(p, w, :body)
    if collapsed
        nothing                        # the header is the whole card
    elseif cim !== nothing
        push!(child_iomaps, (padding, y, cim))
        inner = cim.output
        # The card offered its body an inner width, so the card clips that width
        # (§3b of layout-rules.md), and a body wider than the card does not draw
        # past its border. It is the same width the card's own texts break to, so
        # a card of a declared width holds everything it draws. Height is not
        # clipped: the card withholds that axis and takes its own height from
        # what the body drew.
        if inner isa GraphicsCanvas && text_bound > 0
            clip_w = text_bound
            push!(body_elements, GraphicsViewport(Cell(Int32(padding)), Cell(Int32(y)),
                                             Cell(Int32(clip_w)), Cell(Int32(Int(inner.h[]))),
                                             Cell(_make_canvas(0, 0, Any[inner])),
                                             Cell(affine_identity),
                                             Cell(nothing)))
            max_content_width = max(max_content_width, min(Int(inner.w[]), clip_w))
        else
            push!(body_elements, _make_canvas(padding, y, Any[inner]))
            inner isa GraphicsCanvas && (max_content_width = max(max_content_width, Int(inner.w[])))
        end
        y += inner isa GraphicsCanvas ? Int(inner.h[]) : 0
    elseif content isa AbstractString
        content_width, content_height = _push_text_block!(body_elements, p.measure, body_text,
                                                          content, padding, y, text_bound)
        max_content_width = max(max_content_width, content_width); y += content_height
    end
    body_bottom = y
    # The section gap separates the content from a footer. With no footer there
    # is nothing to separate, and the card ends at its padding.
    footer_top = y
    footer_text = _get_state_text(p, w, :footer)
    if w.footer !== nothing
        y += p.section_gap
        footer_top = y
        footer_width, footer_height = _push_text_block!(footer_elements, p.measure, footer_text,
                                                        string(w.footer), padding, y, text_bound)
        max_content_width = max(max_content_width, footer_width); y += footer_height
    end
    footer_bottom = y
    card_width = _resolve_width(ctx, authored_width, max_content_width + pad_x)
    # A fixed card is exactly its declared height and the space around it; a
    # content-tall one grows to fit.
    fixed_height = _sc(Int(w.height))
    bottom_inset = _get_sides_outside(box, :content)[4]
    card_height = fixed_height > 0 ? fixed_height + _get_space_total(box)[2] :
                  _resolve_height(ctx, 0, y + bottom_inset)
    region_width = card_width - inset_width
    # The box, drawn first (behind content). The variant says how loud its
    # surface is; the card keeps its shape and its insets in all four, so only
    # the colors change. `:plain` draws no panel at all: its three box colors
    # are transparent, and `_push_box_parts!` skips a transparent part.
    surface = Any[]
    _push_box_parts!(surface, box, colors, region_width, card_height - inset_height; radius = p.corner_radius)
    w.variant === :row && push!(surface, _make_row_band(p, w, box, region_width + inset_width, card_height))
    # The three regions, each a panel (transparent by default, so it costs
    # nothing) behind the elements that fill it. They are the content, which the
    # box cuts: a title, a footer or a body larger than an authored size.
    first_content = length(surface) + 1
    # The head of a card spans it inside its border and keeps its top corners, so
    # the title reads as the head of the group and not as a strip floating in it.
    if band_h > 0
        band_x, band_y, band_w, _ = _get_part_rect(box, :padding, card_width, card_height)
        # The band lies inside the border of the card, so its corners follow the
        # curve of that border from the inside and leave it drawn.
        band_radius = max(0, p.corner_radius - (band_x - _get_part_rect(box, :border, card_width, card_height)[1]))
        push!(surface, GraphicsRect(band_x, band_y, band_w, band_h; color = header_fill,
                                    radius_tl = band_radius, radius_tr = band_radius,
                                    radius_br = 0, radius_bl = 0))
        is_color_transparent(p.header_line_stroke.color) ||
            push!(surface, GraphicsRect(band_x, band_y + band_h - header_rule, band_w, header_rule;
                                        color = p.header_line_stroke.color))
    end
    append!(surface, header_elements)
    _push_panel!(surface, content_x, body_top, region_width, body_bottom - body_top;
                fill = _get_state_color(p, w, :body))
    append!(surface, body_elements)
    _push_panel!(surface, content_x, footer_top, region_width, footer_bottom - footer_top;
                fill = _get_state_color(p, w, :footer))
    append!(surface, footer_elements)
    _cut_content_at_box!(surface, first_content, box, card_width, card_height, max_content_width + column,
                         y - content_y)
    (w = card_width, h = card_height, elements = surface, child_iomaps = child_iomaps,
     header = (height = header_h, title_box = title_box), drawn = drawn)
end

# The reference of the title of a card as a part: the field `title`.
_card_title_reference() = ConcreteReference(FieldReferenceStep("title"), EmptyReference())

# The band of a `:row` card inside its margin: the selection band while the
# selection is in the card, the hover layer while the pointer is on it, and no
# colour else. The colour is a cell of its own, so a light draws the band again
# and builds no card.
function _make_row_band(p, w::WidgetCard, box::BoxGeometry, width::Int, height::Int)
    band = GraphicsRect(_get_border_rect(box, width, height)...;
                        color = color_transparent, radius = p.corner_radius)
    selected, hovered = p.row_selected_color, p.row_hovered_color
    set_cell_computation!(getfield(band, :color), () ->
        get_selection(w) !== nothing ? selected :
        get_mouse_target(w) !== nothing ? hovered : color_transparent)
    band
end

# The body a card recurses into, and the context to print it with.
#
# A bare document is itself. A `LayoutConstraint` pinning a height becomes a
# viewport with **no size of its own**, printed with that height as its offer — a
# viewport takes the offer when it authored nothing, so one number says it and the
# width still comes from the card. Nothing here needs a `Point2D`, and nothing
# here needs to know the card's inner width.
function _card_body(content, inner_ctx)
    content isa LayoutConstraint || return (content, inner_ctx)
    pinned = content.preferred_height
    pinned === nothing && return (content.child, inner_ctx)
    (WidgetScrollPane(content.child; padding = inset_default),
     with_exact_size(inner_ctx; height = Cell(Int32(Int(pinned)))))
end

function print_document(p::WidgetCardToGraphicsCanvas, recursion, w::WidgetCard,
                        ctx::PrinterContext)
    w.visible == false &&
        return WidgetCardToGraphicsCanvasIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY,
                                               Cell((height = 0, title_box = nothing)), Cell(DrawnTextLine[]))
    position = w.position::Point2D
    ox, oy = _origin(position)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    # Recurse the Document title/content once (stable iomaps); the build cell only
    # reads their reactive sizes, so growing content repaints the card without
    # reprinting the projection.
    #
    # Seed the *interior* width for the recursed content: when a parent allocated
    # a width, the card fills it (see `_resolve_width` in `_card_build`), so its
    # content should fill that allocation minus the card's own padding — letting
    # a responsive body (chat-bubble text, nested cards) wrap to the card rather
    # than overrunning it. Strip the vertical axis: the card is content-tall, so
    # neither the header row nor the body should fill the parent's height.
    # The body is offered the card's OWN inner width. A card told a width draws
    # that width whatever it was offered, so a body sized from the offer would be
    # wider than the card that holds it.
    inset_width, _ = _get_inset_total(geometry[])
    pad_x = inset_width + _card_chevron_column(p, w)
    # Without a width of its own, the card passes its range on, less its
    # padding, in the same state: a slot stays a slot and an edge stays an edge.
    # An authored width does not hold the space around the card, and `pad_x` does.
    authored_width = _sc(Int(w.width))
    space_width = _get_given_space_extent(ctx, :x)
    inner_ctx = authored_width > 0 ?
                with_exact_size(ctx; width = Cell(Int32(max(0, authored_width + space_width - pad_x)))) :
                with_inner_size(ctx; width = pad_x)
    inner_ctx = with_free_axis(inner_ctx, :y)
    tim = w.title isa Document ? print_child(recursion, w.title, _card_title_context(p, w, inner_ctx)) :
          nothing
    # A `LayoutConstraint` around the content is how a caller pins the body's
    # height — a collapsed card showing one row of what it holds. The card does
    # the clipping rather than the caller, because the caller does not know the
    # card's inner width and would have to invent one; the card does know it.
    #
    # With no width to give — nothing offered — there is no viewport to build, so
    # the body draws in full. A clip is a promise about a width, and there is none.
    body, body_ctx = _card_body(w.content, inner_ctx)
    cim = body isa Document ? print_child(recursion, body, body_ctx) : nothing
    build = Cell(@computation _card_build(p, w, geometry[], ctx, tim, cim))
    # The ring over the slot the card's selection names as a whole.
    ring = make_selection_ring(() -> begin
        for entry in build[].child_iomaps
            entry === nothing && continue
            (x, y, child) = entry
            name = _card_slot_name(w, child)
            (name !== nothing && is_whole_selected_field(w.selection, name; document = w)) || continue
            return _get_entry_box(x, y, child)
        end
        nothing
    end, p.graphics_style)
    # The caret in the title or the description, which a plain click puts there.
    outer = GraphicsCanvas(Cell(Int32(ox)), Cell(Int32(oy)),
                           Cell(@computation Int32(build[].w)),
                           Cell(@computation Int32(build[].h)),
                           CellVector(@computation vcat(make_drawn_selection_elements(build[].elements,
                                                                                      build[].drawn, w.selection,
                                                                                      p.row_selected_color),
                                                        Any[ring])),
                           layout_none, true, Cell(nothing))
    WidgetCardToGraphicsCanvasIoMap(p, w, outer, Cell(@computation build[].child_iomaps), geometry,
                                    Cell(@computation build[].header), Cell(@computation build[].drawn))
end

# The context that the title of a card is printed in. A `PrimitiveString` title
# draws in the title style of the card, which the property `:text_style` of the
# context carries to its printer; any other document draws in its own style.
_card_title_context(p, w::WidgetCard, ctx) =
    w.title isa PrimitiveString ? with_property(ctx, :text_style, _get_state_text(p, w, :title)) : ctx

# ── The card's two document slots ───────────────────────────────────────────
#
# A card owns a real reference step: its body hangs off `.content` and a Document
# header off `.title`. Both maps and the reader name the slot they travel
# through, the way `WidgetShellToGraphicsCanvas` names its four.

_card_slot_value(w::WidgetCard, name::AbstractString) =
    name == "content" ? w.content :
    name == "title"   ? w.title   : nothing

# The slot a recursed child sits in, or `nothing` for a child that is neither.
function _card_slot_name(w::WidgetCard, cim)
    cim === nothing && return nothing
    input = cim.input
    input === w.content && return "content"
    input === w.title   && return "title"
    nothing
end


# The steps to the slot of the card that `entry` holds, `content` or `title`, or none.
function _get_card_slot_steps(w::WidgetCard, entry)
    name = _card_slot_name(w, last(entry))
    name === nothing ? () : (FieldReferenceStep(name),)
end

# A card reads its slots, the title and the content, by the one reader of a container
# (`read_placed_children`), and keeps its own rules. A move also names the caret under
# the pointer in the text of the title or the description when it is on no slot, a
# drag goes on in that text, and a pointer gesture off the card answers nothing. A
# key and an operation go to the slot that the selection names, and to the content
# while the selection names no slot: a card onto which nothing projects (every card
# in a plain display, where `selection === nothing`) gives no key to its content. The
# rules of the card read the answer (`read_gesture` below).
function read_intent(p::WidgetCardToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetCardToGraphicsCanvasIoMap)
    change.route === nothing || return read_routed_child(recursion, change, iomap)
    gesture = change.gesture
    w = iomap.input
    entries = getfield(iomap, :child_iomaps)[]::Vector
    children = _get_card_children(iomap)
    pointer = change.operation === nothing && _positioned_event(gesture)
    if change.operation === nothing
        gesture isa Union{DragMove, DragEnd} &&
            return Intent(gesture, read_drawn_text_pointer(iomap.drawn, iomap.output, w, gesture))
        if gesture isa MouseMove
            answer = read_placed_children(p, recursion, change, iomap, children; annotate = false).operation
            drawn = _outside_widget(iomap, gesture) || children.find_at(Int(gesture.x), Int(gesture.y)) !== nothing ?
                    nothing : find_drawn_caret(iomap.drawn, iomap.output, gesture.x, gesture.y)
            drawn === nothing && return Intent(gesture, answer)
            return Intent(gesture, join_move_answers(answer, ReplaceMouseTargetOperation(annotate_reference_types(w, drawn))))
        end
        pointer && _outside_widget(iomap, gesture) && return Intent(gesture, nothing)
    end
    if !pointer
        selection = getfield(w, :selection)[]
        selection === nothing && return Intent(gesture, nothing)
        if children.find_slot(selection) === nothing
            slot = findfirst(entry -> entry !== nothing && last(entry).input === w.content, entries)
            slot === nothing && return read_child_intent(p, recursion, change, iomap, nothing)
            return read_child_intent(p, recursion, change, iomap, last(entries[slot]), (FieldReferenceStep("content"),))
        end
    end
    read_placed_children(p, recursion, change, iomap, children; annotate = false)
end

# The children of a card: its slots, the title and the content.
_get_card_children(iomap) =
    _get_entry_children(iomap, slot -> _get_card_slot_steps(iomap.input, getfield(iomap, :child_iomaps)[][slot]))

# The rules of a card. A click on the chevron of a collapsible card folds it, an
# Alt+double click on the title selects the title as a whole, a press on the text of
# the title or the description puts the caret and starts the drag of a range, only
# with Alt on a card with bindings of its own, and a key moves the caret or the
# range in them, read-only: these win over the answer of a slot. A card is a solid
# surface: a plain left click on it that nothing inside it uses ends there, so it
# does not reach a document that a stack draws under the card, such as the text
# under the bar of a find bar view. The bindings of the card answer such a click
# first; a click on the text of the title or of the description then puts the caret
# at the character under the pointer, and a click with Shift moves the moving end of
# the selection there. An Alt+click puts it there too, and an Alt+double click
# answers it, which the container makes the field as a whole
# (`convert_to_whole_selection`). Any other click goes on, to the menus of the parts
# around the card and to a whole selection. A key that the content does not take
# goes to the bindings of the card, such as the key that opens the menu of a row.
function read_gesture(p::WidgetCardToGraphicsCanvas, iomap::WidgetCardToGraphicsCanvasIoMap, gesture;
                      answer = nothing)
    w = iomap.input
    own = _read_card_own_gesture(p, iomap, gesture)
    own === nothing || return own
    _is_tab_press(gesture) &&
        return read_placed_tab(p, iomap, gesture, answer, _get_card_children(iomap); annotate = false)
    (answer === nothing && gesture isa MouseClick && !is_outward_gesture(gesture)) ||
        return invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, gesture; answer)
    plain = gesture.button === :left && gesture.modifiers == ModifierKeys()
    shift = gesture.button === :left && gesture.count == 1 && gesture.modifiers == ModifierKeys(shift = true)
    (plain || shift || is_selection_press(gesture)) || return nothing
    if plain
        bound = read_bound_gesture(w, gesture)
        bound === nothing || return bound
    end
    path = find_drawn_click_selection(iomap.drawn, iomap.output, w, gesture)
    path === nothing ? (plain ? DoNothingOperation() : nothing) : ReplaceSelectionOperation(path)
end

# The answer of the rules of a card that win over the answer of a slot, or `nothing`.
function _read_card_own_gesture(p::WidgetCardToGraphicsCanvas, iomap::WidgetCardToGraphicsCanvasIoMap, gesture)
    w = iomap.input
    if gesture isa MouseClick
        header = iomap.header
        box = _card_fold_box(p, w, _get_box_geometry(iomap), header.height)
        if box !== nothing
            x0, y0, x1, y1 = box
            (x0 <= gesture.x < x1 && y0 <= gesture.y < y1) && return ToggleCollapseOperation(w)
        end
        if header.title_box !== nothing && is_whole_selection_press(gesture)
            x0, y0, width, height = header.title_box
            (x0 <= gesture.x < x0 + width && y0 <= gesture.y < y0 + height) &&
                return ReplaceSelectionOperation(_card_title_reference())
        end
        return nothing
    end
    gesture isa MouseDown &&
        return read_drawn_text_pointer(iomap.drawn, iomap.output, w, gesture; control = _is_bound_control(w))
    _positioned_event(gesture) && return nothing
    read_drawn_text_key(iomap.drawn, w, gesture)
end

# A caret or a range in the title or the description is drawn on its line; any
# other path goes to the slot that holds it.
map_reference_forward(::WidgetCardToGraphicsCanvas, iomap::WidgetCardToGraphicsCanvasIoMap, reference) =
    something(map_drawn_caret_forward(iomap.drawn, iomap.output, reference),
              Some(_map_child_forward(iomap, reference)))
map_reference_forward(::WidgetCardToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

# A place of characters of the title or the description, and a point on their
# text, is the caret or the range in that field.
function map_reference_backward(p::WidgetCardToGraphicsCanvas, iomap, reference)
    reference === nothing && return nothing
    drawn = iomap isa WidgetCardToGraphicsCanvasIoMap ? iomap.drawn : DrawnTextLine[]
    place = map_drawn_place_backward(drawn, iomap.output, reference)
    place === nothing || return place
    point = find_reference_point(reference)
    point === nothing && return ConcreteReference(FieldReferenceStep("content"), reference)
    child = _map_child_point(iomap, reference)
    child === nothing || return child
    find_drawn_caret(drawn, iomap.output, point.x, point.y)
end

# ── WidgetSwitch ────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetSwitchToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    track_size::Point2D        # width × height of the track
    knob_padding::Int          # inset of the knob from the track edge
    track_color::StyleColor          # track fill when off
    track_checked_color::StyleColor  # track fill when on
    track_disabled_color::StyleColor # track fill when !enabled
    knob_color::StyleColor     # knob fill
    knob_stroke::StyleStroke   # knob outline (color + width)
    focus_ring_stroke::StyleStroke
    label_text::StyleText      # the label after the track
    label_disabled_text::StyleText
    label_gap::Int             # between the track and its label
end

WidgetSwitchToGraphicsCanvas(theme; measure,
                             margin = inset_default, border = inset_default, padding = inset_default,
                             margin_color = color_transparent, border_color = color_transparent,
                             padding_color = color_transparent, content_color = color_transparent,
                             track_size = _themed(Point2D, theme, t -> t.switch_track),
                             knob_padding = _themed(Int, theme, t -> t.switch_knob_padding),
                             track_color = _themed(StyleColor, theme, t -> t.track_off),
                             track_checked_color = _themed(StyleColor, theme, t -> t.primary),
                             track_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             knob_color = _themed(StyleColor, theme, t -> t.knob),
                             knob_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.border, t.border_width)),
                             focus_ring_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                             label_text = _themed(StyleText, theme, _get_body_text),
                             label_disabled_text =
                                 _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                             label_gap = _themed(Int, theme, t -> t.label_gap)) =
    WidgetSwitchToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                 padding_color, content_color, track_size, knob_padding, track_color,
                                 track_checked_color, track_disabled_color, knob_color, knob_stroke,
                                 focus_ring_stroke, label_text, label_disabled_text, label_gap)

function print_document(p::WidgetSwitchToGraphicsCanvas, recursion, w::WidgetSwitch,
                        ctx::PrinterContext)
    w.visible == false && return WidgetValueIoMap(p, w, _empty_canvas(), nothing, _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    slot = _print_value_slot(recursion, w, :checked, ctx)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    WidgetValueIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        on  = _get_slot_value(w, :checked, _get_slot_child(slot)) === true
        enabled = !(w.enabled === false)
        state = !enabled ? :disabled : on ? :checked : nothing
        track_width  = Int(p.track_size.x[])
        track_height = Int(p.track_size.y[])
        box = geometry[]
        colors = _get_box_colors(p, w; state)
        inset_width, inset_height = _get_inset_total(box)
        label_x, label_y = _get_content_offset(box)
        content = _get_mark_label_layout(p, w, track_width, track_height, enabled)
        content_x, content_y = label_x, label_y + content.mark_y
        elements = Any[]
        _push_box_parts!(elements, box, colors, content.width, content.height)
        _push_mark_label!(elements, p, content, label_x, label_y)
        track_color = _get_state_color(p, w, :track; state)
        push!(elements, GraphicsRect(content_x, content_y, track_width, track_height; color = track_color, radius = track_height ÷ 2))
        knob_padding = p.knob_padding
        knob_radius  = (track_height - 2knob_padding) ÷ 2
        left_x  = content_x + knob_padding + knob_radius
        right_x = content_x + track_width - knob_padding - knob_radius
        knob_color = _get_state_color(p, w, :knob; state)
        knob_stroke = _get_state_stroke(p, w, :knob; state)
        knob = GraphicsCircle(on ? right_x : left_x, content_y + track_height ÷ 2, knob_radius; color = knob_color,
                              border_width=max(1, Int(knob_stroke.width)), border_color=knob_stroke.color)
        # The knob snaps to its new position. A slide needs a start time on the
        # editor's clock, and the reader of the switch has no context that reaches it.
        push!(elements, knob)
        outer_width, outer_height = content.width + inset_width, content.height + inset_height
        _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, track_height ÷ 2)
        (width=outer_width, height=outer_height, elements=elements)
    end), slot, geometry)
end

# A click, or Return or Space on the focused switch, toggles `checked`: it stores
# the opposite of the value (`make_slot_store_operation`).
_switch_toggle(iomap::WidgetValueIoMap) =
    make_slot_store_operation(iomap, :checked,
        !(_get_slot_value(iomap.input, :checked, iomap.value_iomap) === true))

function read_gesture(::WidgetSwitchToGraphicsCanvas, iomap::WidgetValueIoMap, evt::MouseClick; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    w.enabled === false && return nothing   # a disabled switch swallows the click
    op = read_bound_gesture(w, evt); op === nothing || return op   # per-instance gestures win
    evt.button === :left || return nothing
    _switch_toggle(iomap)
end

function read_gesture(::WidgetSwitchToGraphicsCanvas, iomap::WidgetValueIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    w.enabled === false && return nothing
    op = read_bound_gesture(w, evt); op === nothing || return op   # per-instance gestures win
    _is_plain_typed(evt, '\n', ' ') || return nothing
    _switch_toggle(iomap)
end

map_reference_forward(::WidgetSwitchToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetSwitchToGraphicsCanvas, iomap, reference) = nothing

# ── WidgetProgressBar ───────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetProgressBarToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    bar_height::Int
    track_color::StyleColor          # unfilled track
    indicator_color::StyleColor      # filled portion
    indeterminate_share::Float64     # the part of the track that moves while the value is not known
    indeterminate_period::Float64    # the seconds of one pass from the start to the end
end

WidgetProgressBarToGraphicsCanvas(theme;
                                  margin = inset_default, border = inset_default, padding = inset_default,
                                  margin_color = color_transparent, border_color = color_transparent,
                                  padding_color = color_transparent, content_color = color_transparent,
                                  bar_height = _themed(Int, theme, t -> t.progress_bar_height),
                                  track_color = _themed(StyleColor, theme, t -> t.muted),
                                  indicator_color = _themed(StyleColor, theme, t -> t.primary),
                                  indeterminate_share = 0.25, indeterminate_period = 1.0) =
    WidgetProgressBarToGraphicsCanvas(margin, border, padding, margin_color, border_color, padding_color,
                                      content_color, bar_height, track_color, indicator_color,
                                      indeterminate_share, indeterminate_period)

function print_document(p::WidgetProgressBarToGraphicsCanvas, recursion, w::WidgetProgressBar,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    clock = ctx === nothing ? nothing : ctx.clock
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    WidgetBoxIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        box = geometry[]
        colors = _get_box_colors(p, w)
        inset_width, inset_height = _get_inset_total(box)
        # An authored extent does not hold the space around the box, which
        # `_resolve_size` adds.
        space_width, space_height = _get_space_total(box)
        content_x, content_y = _get_content_offset(box)
        bar_authored = _sc(Int(w.width))
        outer_width  = _resolve_width(ctx, bar_authored > 0 ? bar_authored + inset_width - space_width : 0,
                                      inset_width)
        # The thickness is `Fixed` and NOT the content, which is the one place
        # step 8's word does not survive the rule: a number passed as content
        # loses to an offer, and a progress bar 700 pixels thick is not a
        # progress bar. A widget that cannot measure its own extent has authored
        # the number it draws.
        outer_height = _resolve_height(ctx, p.bar_height + inset_height - space_height, inset_height)
        bar_width, bar_height = outer_width - inset_width, outer_height - inset_height
        elements = Any[]
        _push_box_parts!(elements, box, colors, bar_width, bar_height)
        track_color = _get_state_color(p, w, :track)
        indicator_color = _get_state_color(p, w, :indicator)
        push!(elements, GraphicsRect(content_x, content_y, bar_width, bar_height; color = track_color, radius = bar_height ÷ 2))
        # Two rectangles show the value for the life of the bar, and only their
        # places and widths read the value, as the arc of a ring does. A known
        # value fills the first from the start. While the value is not known, a
        # part of the track moves from the start to the end once a period: the
        # first rectangle is what is before the end, and the second what passed
        # the end and shows at the start. Only then do they read the clock.
        period = p.indeterminate_period
        segment_width = round(Int, p.indeterminate_share * bar_width)
        compute_offset() = round(Int, _get_clock_phase(clock, period) * bar_width)
        compute_head_x() = w.value === nothing ? compute_offset() : 0
        compute_head_width() = w.value === nothing ? min(segment_width, bar_width - compute_offset()) :
                                                     round(Int, clamp(Float64(w.value), 0.0, 1.0) * bar_width)
        compute_tail_width() = w.value === nothing ? max(0, compute_offset() + segment_width - bar_width) : 0
        push!(elements, GraphicsRect(() -> content_x + compute_head_x(), content_y, compute_head_width, bar_height;
                                     color = indicator_color, radius = bar_height ÷ 2))
        push!(elements, GraphicsRect(content_x, content_y, compute_tail_width, bar_height;
                                     color = indicator_color, radius = bar_height ÷ 2))
        (width=outer_width, height=outer_height, elements=elements)
    end), geometry)
end
@_printer_only WidgetProgressBarToGraphicsCanvas

# ── WidgetProgressRing ──────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetProgressRingToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    font::StyleFont                  # one line of it, times `ring_size`, is the diameter
    ring_size::Float64
    stroke_width::Int
    track_color::StyleColor          # the whole ring
    indicator_color::StyleColor      # the arc of the value
    indeterminate_share::Float64     # the part of the ring that turns while the value is not known
    indeterminate_period::Float64    # the seconds of one turn
end

WidgetProgressRingToGraphicsCanvas(theme; measure,
                                   margin = inset_default, border = inset_default, padding = inset_default,
                                   margin_color = color_transparent, border_color = color_transparent,
                                   padding_color = color_transparent, content_color = color_transparent,
                                   font = _themed(StyleFont, theme, t -> t.font),
                                   ring_size = _themed(Float64, theme, t -> t.progress_ring_size),
                                   stroke_width = _themed(Int, theme, t -> t.stroke),
                                   track_color = _themed(StyleColor, theme, t -> t.muted),
                                   indicator_color = _themed(StyleColor, theme, t -> t.primary),
                                   indeterminate_share = 0.25, indeterminate_period = 1.0) =
    WidgetProgressRingToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                       padding_color, content_color, font, ring_size, stroke_width,
                                       track_color, indicator_color, indeterminate_share,
                                       indeterminate_period)

# The part of `period` seconds that `clock` has run since its last whole period,
# from 0 up to 1. A read subscribes the caller to the clock, so the caller runs
# again on each tick. With no clock the phase stays 0.
_get_clock_phase(clock, period::Real) =
    clock === nothing ? 0.0 : mod(get_reactive_clock_time(clock) / period, 1.0)

# The sweep of the arc of a ring, in degrees: the share of a known value, or the
# turning part `share` while the value is not known.
_compute_ring_sweep(value::Nothing, share::Real) = 360 * share
_compute_ring_sweep(value::Real, share::Real) = 360 * clamp(Float64(value), 0.0, 1.0)

function print_document(p::WidgetProgressRingToGraphicsCanvas, recursion, w::WidgetProgressRing,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    clock = ctx === nothing ? nothing : ctx.clock
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    WidgetBoxIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        box = geometry[]
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        line = compute_line_box(p.measure, "", p.font).height
        radius = max(1, round(Int, scale_length(line, p.ring_size) / 2))
        # The ring authors no size. An exact range stretches its box, and the ring
        # stays at the start of the box and in its vertical middle.
        outer_width  = _resolve_width(ctx, 0, 2radius + inset_width)
        outer_height = _resolve_height(ctx, 0, 2radius + inset_height)
        content_width, content_height = outer_width - inset_width, outer_height - inset_height
        elements = Any[]
        _push_box_parts!(elements, box, _get_box_colors(p, w), content_width, content_height)
        first_ring = length(elements) + 1
        cx = content_x + radius
        cy = content_y + radius + _place_in_room(content_height ÷ 2 - radius, 2radius, content_height)
        stroke = clamp(p.stroke_width, 1, radius)
        push!(elements, GraphicsCircle(cx, cy, radius; color = color_transparent, border_width = stroke,
                                       border_color = _get_state_color(p, w, :track)))
        # One arc shows the value for the life of the ring, and only its two angles
        # read the value. While the value is not known, the start reads the clock,
        # so a tick moves the arc and runs nothing else of the ring. A known value
        # computes the start again without the clock, and that drops the
        # subscription: a cell lets go of what it read only when it computes again.
        period, share = p.indeterminate_period, p.indeterminate_share
        push!(elements, GraphicsArc(cx, cy, radius; width = stroke,
                                    color = _get_state_color(p, w, :indicator),
                                    start_angle = () -> w.value === nothing ?
                                                        360 * _get_clock_phase(clock, period) : 0.0,
                                    sweep_angle = () -> _compute_ring_sweep(w.value, share)))
        _cut_content_at_box!(elements, first_ring, box, outer_width, outer_height, 2radius, 2radius)
        (width=outer_width, height=outer_height, elements=elements)
    end), geometry)
end
@_printer_only WidgetProgressRingToGraphicsCanvas

# ── WidgetSlider ────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetSliderToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    height::Int                 # control height
    track_thickness::Int
    knob_radius::Int
    track_color::StyleColor          # unfilled track
    track_disabled_color::StyleColor
    indicator_color::StyleColor      # filled portion
    indicator_disabled_color::StyleColor
    knob_color::StyleColor           # knob fill
    knob_disabled_color::StyleColor
    knob_stroke::StyleStroke         # knob outline (color + width)
    focus_ring_stroke::StyleStroke
end

WidgetSliderToGraphicsCanvas(theme;
                             margin = inset_default, border = inset_default, padding = inset_default,
                             margin_color = color_transparent, border_color = color_transparent,
                             padding_color = color_transparent, content_color = color_transparent,
                             height = _themed(Int, theme, t -> t.slider_height),
                             track_thickness = _themed(Int, theme, t -> t.slider_track),
                             knob_radius = _themed(Int, theme, t -> t.slider_knob),
                             track_color = _themed(StyleColor, theme, t -> t.muted),
                             track_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             indicator_color = _themed(StyleColor, theme, t -> t.primary),
                             indicator_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             knob_color = _themed(StyleColor, theme, t -> t.knob),
                             knob_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             knob_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.primary, t.stroke)),
                             focus_ring_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width))) =
    WidgetSliderToGraphicsCanvas(margin, border, padding, margin_color, border_color, padding_color,
                                 content_color, height, track_thickness, knob_radius, track_color,
                                 track_disabled_color, indicator_color, indicator_disabled_color,
                                 knob_color, knob_disabled_color, knob_stroke, focus_ring_stroke)

function print_document(p::WidgetSliderToGraphicsCanvas, recursion, w::WidgetSlider,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    # Resolved once, here, and handed to both halves: the printer draws the track
    # at this width and the reader turns a press into a value with it. The
    # track_width the IoMap stores is the width of the track itself, inside the
    # box. An authored extent does not hold the space around the box, which
    # `_resolve_size` adds.
    inset_width_only, _ = _get_inset_total(geometry[])
    space_width, space_height = _get_space_total(geometry[])
    track_authored = _sc(Int(w.width))
    track_outer_width = _resolve_width(ctx, track_authored > 0 ? track_authored + inset_width_only - space_width : 0,
                                       inset_width_only)
    track_width = track_outer_width - inset_width_only
    slot = _print_value_slot(recursion, w, :value, ctx)
    WidgetSliderToGraphicsCanvasIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        enabled = !(w.enabled === false)
        state = enabled ? nothing : :disabled
        value = clamp(Float64(_get_slot_value(w, :value, _get_slot_child(slot))), 0.0, 1.0)
        box = geometry[]
        colors = _get_box_colors(p, w; state)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        slider_width  = track_width
        slider_height = _resolve_height(ctx, p.height + inset_height - space_height, inset_height) - inset_height
        center_y = content_y + slider_height ÷ 2
        track_thickness = p.track_thickness
        filled_width = round(Int, value * slider_width)
        elements = Any[]
        _push_box_parts!(elements, box, colors, slider_width, slider_height)
        track_c = _get_state_color(p, w, :track; state)
        indicator_c = _get_state_color(p, w, :indicator; state)
        knob_c  = _get_state_color(p, w, :knob; state)
        knob_stroke = _get_state_stroke(p, w, :knob; state)
        push!(elements, GraphicsRect(content_x, center_y - track_thickness ÷ 2, slider_width, track_thickness; color = track_c, radius = track_thickness ÷ 2))
        filled_width > 0 && push!(elements, GraphicsRect(content_x, center_y - track_thickness ÷ 2, filled_width, track_thickness; color = indicator_c, radius = track_thickness ÷ 2))
        push!(elements, GraphicsCircle(content_x + filled_width, center_y, p.knob_radius; color = knob_c,
                                       border_width=max(1, Int(knob_stroke.width)), border_color=knob_stroke.color))
        outer_width, outer_height = slider_width + inset_width, slider_height + inset_height
        _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, slider_height ÷ 2)
        (width=outer_width, height=outer_height, elements=elements)
    end), track_width, slot, geometry)
end

# The track width the printer drew with, so a press is turned into a value by the
# same geometry the screen has. A reader that resolved the width for itself would
# answer for a track the screen never had — the toggle group's segment widths are
# carried for the same reason.
@iomap struct WidgetSliderToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    track_width::Any
    value_iomap::Any   # the IO map of a document in `value`, or nothing
    box::Any
end

# What a drag to `value` writes, and the value that the knob then has. A document
# in the value slot stores it (`make_slot_store_operation`), and the `target` of
# the slider is not used; a plain value writes what `resolve_slider_write` names.
function _make_slider_write(w::WidgetSlider, child, value::Float64)
    child === nothing || return (make_slot_store_operation(w, :value, child, value), value)
    document, field, written = resolve_slider_write(w, value)
    (ReplaceReferencedValueOperation(document, field, written), written)
end

map_reference_forward(::WidgetSliderToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetSliderToGraphicsCanvas, iomap, reference) = nothing

# Invisible slider (the printer returned a bare empty canvas): inert.
read_gesture(::WidgetSliderToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetSliderToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# Where along the track `x` falls, as a fraction. Clamped, so a drag that leaves
# the control at either end pins rather than runs away — which is what a slider
# does everywhere and what a reader that only accepted inside-the-track presses
# would get wrong.
_slider_value(track_width::Int, x::Real) =
    track_width <= 0 ? 0.0 : clamp(Float64(x) / track_width, 0.0, 1.0)

# A press picks a value and takes the knob; a move keeps writing while it is
# held; a release lets go. Three events, because a slider is the one control here
# whose whole point is the drag — a press-only slider would answer a click on the
# track and ignore the gesture a person actually makes.
#
# The knob is taken on the raw `MouseDown`. The gesture recognizer makes a
# `MouseClick` only after the `MouseUp`, and only when the up is near the down,
# which a drag never is. A `MouseClick` sets the value and takes nothing: it is
# the click a script sends, and after a real click the knob already has its value.
#
# The value write names the slider's `target` when it has one, so a control that
# is *for* something says so in the operation itself.
function read_gesture(p::WidgetSliderToGraphicsCanvas,
                     iomap::WidgetSliderToGraphicsCanvasIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    w = iomap.input
    w.enabled === false && return nothing
    width  = Int(iomap.track_width)
    content_x, _ = _get_content_offset(_get_box_geometry(iomap))
    child = iomap.value_iomap
    current_value() = Float64(_get_slot_value(w, :value, child))
    write_at(x) = _make_slider_write(w, child, _slider_value(width, x - content_x))
    @gesture_case evt begin
        MouseDown(button, x, y) => begin
            button === :left || return nothing
            _outside_widget(iomap, evt) && return nothing
            write, _ = write_at(x)
            # Taking the knob is a second write, and it is on the slider itself
            # rather than on the target: what is held is a property of the
            # control, not of the value it stands for. The drag starts at the
            # press, so the knob follows the pointer from the first pixel, also
            # off the slider; the value at the press comes back on `DragCancel`.
            # The pointer keeps the arrow of the press while the drag is on, also
            # over a part that has a shape of its own.
            CompoundOperation(Any[_write_view_state(w, "dragging", true),
                                  _write_view_state(w, "press_value", current_value()),
                                  something(write, DoNothingOperation()),
                                  StartDragOperation(EmptyReference(), nothing),
                                  make_screen_pointer_shape_operation(:arrow)])
        end
        MouseClick(button, x, y) => begin
            button === :left || return nothing
            _outside_widget(iomap, evt) && return nothing
            write, value = write_at(x)
            # A value the knob already has is not written again, so a real
            # click leaves one step in the history; the press is still taken.
            current_value() == value && return _write_view_state(w, "dragging", false)
            write
        end
        DragMove(x, y) => begin
            # A drag that wanders off the control still moves it, which is the
            # whole difference between a slider and a row of buttons: the drag
            # comes by the path of the slider, wherever the pointer is.
            w.dragging === true || return nothing
            write, value = write_at(x)
            current_value() == value && return nothing
            write
        end
        DragEnd => _end_slider_drag(w)
        DragCancel => begin
            ending = _end_slider_drag(w)
            ending === nothing && return nothing
            start = w.press_value
            (start isa Real && current_value() != Float64(start)) || return ending
            write, _ = _make_slider_write(w, child, Float64(start))
            write === nothing ? ending : CompoundOperation(Any[ending, write])
        end
        _ => nothing
    end
end

# The end of the drag of a slider: the knob is no longer held, and the pointer
# takes the shape of the part under it again.
function _end_slider_drag(w::WidgetSlider)
    w.dragging === true || return nothing
    CompoundOperation(Any[_write_view_state(w, "dragging", false),
                          _write_view_state(w, "press_value", nothing),
                          make_screen_pointer_shape_operation(nothing)])
end

# ── WidgetRadioGroup ────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetRadioGroupToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText          # option labels
    label_disabled_text::StyleText
    indicator_color::StyleColor           # the circle
    indicator_stroke::StyleStroke         # the ring, unselected
    indicator_selected_stroke::StyleStroke # the ring, selected
    indicator_disabled_stroke::StyleStroke
    dot_color::StyleColor                 # selected inner dot
    dot_disabled_color::StyleColor
    focus_ring_stroke::StyleStroke
    button_size::Int               # outer circle diameter
    label_gap::Int                 # gap between button and label
    row_gap::Int
    dot_radius::Int                # selected inner dot
end

WidgetRadioGroupToGraphicsCanvas(theme; measure,
                                 margin = inset_default, border = inset_default, padding = inset_default,
                                 margin_color = color_transparent, border_color = color_transparent,
                                 padding_color = color_transparent, content_color = color_transparent,
                                 label_text = _themed(StyleText, theme, _get_body_text),
                                 label_disabled_text =
                                     _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                                 indicator_color = _themed(StyleColor, theme, t -> t.background),
                                 indicator_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.input, t.stroke)),
                                 indicator_selected_stroke =
                                     _themed(StyleStroke, theme, t -> StyleStroke(t.primary, t.stroke)),
                                 indicator_disabled_stroke =
                                     _themed(StyleStroke, theme, t -> StyleStroke(t.muted_foreground, t.stroke)),
                                 dot_color = _themed(StyleColor, theme, t -> t.primary),
                                 dot_disabled_color = _themed(StyleColor, theme, t -> t.muted_foreground),
                                 focus_ring_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                                 button_size = _themed(Int, theme, t -> t.indicator_size),
                                 label_gap = _themed(Int, theme, t -> t.label_gap),
                                 row_gap = _themed(Int, theme, t -> t.section_gap),
                                 dot_radius = _themed(Int, theme, t -> t.indicator_dot)) =
    WidgetRadioGroupToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                     padding_color, content_color, label_text, label_disabled_text,
                                     indicator_color, indicator_stroke, indicator_selected_stroke,
                                     indicator_disabled_stroke, dot_color, dot_disabled_color,
                                     focus_ring_stroke, button_size, label_gap, row_gap, dot_radius)

# The rows of the options, so a press is answered by the row it landed in. The
# printer derives them in the build that draws the rows, and the reader reads
# them from here, so the two can not disagree. PAR-STABLE-IOMAP-IDENTITY.
@iomap struct WidgetRadioGroupToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    row_bounds::Any
    value_iomap::Any   # the IO map of a document in `selected`, or nothing
    box::Any
end

# The index of the selected option. A document in `selected` gives an option, and
# the index is its place in `options`, or `0` when it is no option.
function _get_radio_selected(w::WidgetRadioGroup, child)
    child === nothing && return Int(w.selected)
    value = child.output
    index = findfirst(option -> option == value, collect(w.options))
    index === nothing ? 0 : index
end

function print_document(p::WidgetRadioGroupToGraphicsCanvas, recursion, w::WidgetRadioGroup,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    slot = _print_value_slot(recursion, w, :selected, ctx)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(@computation begin
        enabled = !(w.enabled === false)
        selected = _get_radio_selected(w, _get_slot_child(slot))
        diameter = p.button_size
        label_gap = p.label_gap
        row_gap = p.row_gap
        box = geometry[]
        colors = _get_box_colors(p, w)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        # Two passes: the rows are measured first, because a row can be wider
        # than its content when the offer fills more (the rule for a box whose
        # content can grow), and `_push_box_parts!` must see that final size.
        rows = Any[]
        y = 0
        max_width = 0
        for (i, opt) in enumerate(w.options)
            state = !enabled ? :disabled : i == selected ? :selected : nothing
            label = _get_state_text(p, w, :label; state)
            label_str = string(opt)
            label_width, label_height = _text_size(p.measure, label.font, label_str)
            row_height = max(diameter, label_height)
            push!(rows, (i, state, label, label_str, label_width, label_height, row_height, y))
            max_width = max(max_width, diameter + label_gap + label_width)
            y += row_height + row_gap
        end
        content_width  = max_width
        content_height = max(0, y - row_gap)
        group_width  = _resolve_width(ctx, 0, content_width + inset_width) - inset_width
        group_height = _resolve_height(ctx, 0, content_height + inset_height) - inset_height
        elements = Any[]
        row_bounds = Tuple{Int,Int}[]
        _push_box_parts!(elements, box, colors, group_width, group_height)
        first_row = length(elements) + 1
        for (i, state, label, label_str, label_width, label_height, row_height, row_y) in rows
            center_y = content_y + row_y + row_height ÷ 2
            cx = content_x + diameter ÷ 2
            indicator_color = _get_state_color(p, w, :indicator; state)
            indicator_stroke = _get_state_stroke(p, w, :indicator; state)
            push!(elements, GraphicsCircle(cx, center_y, diameter ÷ 2; color = indicator_color,
                                           border_width=max(1, Int(indicator_stroke.width)), border_color=indicator_stroke.color))
            if i == selected
                dot_color = _get_state_color(p, w, :dot; state)
                push!(elements, GraphicsCircle(cx, center_y, p.dot_radius; color = dot_color))
            end
            _push_text!(elements, p.measure, label.font, label_str, content_x + diameter + label_gap,
                       content_y + row_y + (row_height - label_height) ÷ 2, label.color)
            push!(row_bounds, (content_y + row_y, content_y + row_y + row_height))
        end
        outer_width, outer_height = group_width + inset_width, group_height + inset_height
        _cut_content_at_box!(elements, first_row, box, outer_width, outer_height, content_width, content_height)
        _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, 0)
        (width=outer_width, height=outer_height, elements=elements, row_bounds=row_bounds)
    end)
    WidgetRadioGroupToGraphicsCanvasIoMap(p, w, _reactive_canvas_cell(_origin(position)..., build),
                                          Cell(@computation build[].row_bounds), slot, geometry)
end

map_reference_forward(::WidgetRadioGroupToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetRadioGroupToGraphicsCanvas, iomap, reference) = nothing

# Invisible group (the printer returned a bare empty canvas): inert.
read_gesture(::WidgetRadioGroupToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetRadioGroupToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# The option an arrow key moves to: the next or the previous one, around the
# ends, and the first or the last one when no option is on.
function _step_radio_option(selected::Int, count::Int, step::Int)
    (1 <= selected <= count) || return step > 0 ? 1 : count
    mod1(selected + step, count)
end

# A left press on the row of an option selects it: its circle and its label are
# one target. While the group has the focus, the arrow keys select the next or the
# previous option, and Return and Space select the first one when no option is on.
# The option that is already on is not a change, so it answers nothing. A plain
# `selected` stores the index; a document in it stores the option itself
# (`make_slot_store_operation`).
function read_gesture(::WidgetRadioGroupToGraphicsCanvas,
                     iomap::WidgetRadioGroupToGraphicsCanvasIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    w.enabled === false && return nothing
    count = length(w.options)
    count == 0 && return nothing
    child = iomap.value_iomap
    selected = _get_radio_selected(w, child)
    option = if evt isa MouseClick
        evt.button === :left || return nothing
        _find_row_index(iomap.row_bounds, evt.y)
    elseif _is_plain_key(evt, :down, :right)
        _step_radio_option(selected, count, 1)
    elseif _is_plain_key(evt, :up, :left)
        _step_radio_option(selected, count, -1)
    elseif _is_plain_typed(evt, '\n', ' ')
        1 <= selected <= count ? nothing : 1
    else
        nothing
    end
    (option === nothing || option == selected) && return nothing
    make_slot_store_operation(w, :selected, child,
                              child === nothing ? option : collect(w.options)[option])
end

# ── WidgetAvatar ────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetAvatarToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor      # circle fill
    label_text::StyleText          # font + color of the initials
    selected_color::StyleColor     # the band of the initials selected as a whole
end

WidgetAvatarToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                             margin = inset_default, border = inset_default, padding = inset_default,
                             margin_color = color_transparent, border_color = color_transparent,
                             padding_color = color_transparent,
                             content_color = _themed(StyleColor, theme, t -> t.muted),
                             label_text = _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                             selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetAvatarToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                                 content_color, label_text, selected_color)

# The share of the size of an avatar that its text takes, and that its icon takes.
const _AVATAR_TEXT_SHARE = 0.42
const _AVATAR_ICON_SHARE = 0.7

# The margin, the border and the padding are rectangular bands; the content is a
# circle, so it is excluded from the box's own fill and drawn on top of it. Initials
# that the avatar draws as a text record their line as the part `.initials`, so they take the
# caret as the text of a label does.
function print_document(p::WidgetAvatarToGraphicsCanvas, recursion, w::WidgetAvatar,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(Computation(() -> begin
        size = _sc(Int(w.size))
        radius = size ÷ 2
        box = geometry[]
        colors = _get_box_colors(p, w)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        label = _get_state_text(p, w, :label)
        elements = Any[]
        drawn = DrawnTextLine[]
        _push_box_parts!(elements, box, merge(colors, (content = color_transparent,)), size, size; radius)
        push!(elements, GraphicsCircle(content_x + radius, content_y + radius, radius; color = colors.content))
        icon = w.initials isa Symbol ? icon_width(w.initials, max(1, round(Int, size * _AVATAR_ICON_SHARE))) : 0
        if icon > 0
            _push_icon!(elements, p.measure, w.initials, content_x + radius - icon ÷ 2, content_y + radius - icon ÷ 2,
                        icon, label.color)
        else
            initials = string(w.initials)
            font = with_font_size(label.font, max(1, round(Int, size * _AVATAR_TEXT_SHARE)))
            initials_width, initials_height = _text_size(p.measure, font, initials)
            first_initials = length(elements) + 1
            _push_text!(elements, p.measure, font, initials,
                        content_x + _place_in_room(radius - initials_width ÷ 2, initials_width, size),
                        content_y + _place_in_room(radius - initials_height ÷ 2, initials_height, size), label.color)
            _is_drawn_value(w.initials) && push!(drawn, DrawnTextLine(last(elements), _make_initials_part(), 0))
            _cut_content_at_box!(elements, first_initials, box, size + inset_width, size + inset_height,
                                 initials_width, initials_height)
        end
        (width=size + inset_width, height=size + inset_height, elements=elements, drawn = drawn)
    end))
    WidgetBoxIoMap(p, w, _make_drawn_text_canvas(_origin(position)..., build, w, p.measure, p.selected_color),
                   geometry, Cell(@computation build[].drawn))
end

_make_initials_part() = ConcreteReference(FieldReferenceStep("initials"), EmptyReference())

# An avatar maps and reads a click on its initials as a label does on its text.
map_reference_forward(::WidgetAvatarToGraphicsCanvas, iomap, reference) = _map_drawn_text_forward(iomap, reference)
map_reference_backward(p::WidgetAvatarToGraphicsCanvas, iomap, reference) =
    _map_drawn_text_backward(p, iomap, reference)
read_gesture(p::WidgetAvatarToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) =
    answer === nothing ? (_read_drawn_text(p, iomap, evt)) : nothing

# ── WidgetAlert ─────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetAlertToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    title_text::StyleText
    description_text::StyleText        # muted description
    destructive_border_color::StyleColor
    destructive_title_text::StyleText
    title_gap::Int                     # gap between title and description
    corner_radius::Int
    label_gap::Int                     # gap between the icon and the title
    icon_size::Float64                # times the box of the icon, one line of the title
    badge::Any                        # the colors of the role of a decorated icon and of its marks
    selected_color::StyleColor        # the band of a text selected as a whole
end

WidgetAlertToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                            margin = inset_default,
                            border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                            padding = _themed(Inset, theme, t -> _make_uniform_inset(t.container_padding)),
                            margin_color = color_transparent,
                            border_color = _themed(StyleColor, theme, t -> t.border),
                            padding_color = _themed(StyleColor, theme, t -> t.background),
                            content_color = _themed(StyleColor, theme, t -> t.background),
                            title_text = _themed(StyleText, theme, _get_strong_text),
                            description_text = _themed(StyleText, theme, _get_quiet_text),
                            destructive_border_color = _themed(StyleColor, theme, t -> t.destructive),
                            destructive_title_text =
                                _themed(StyleText, theme, t -> StyleText(t.strong_font, t.destructive)),
                            title_gap = _themed(Int, theme, t -> t.title_gap),
                            corner_radius = _themed(Int, theme, t -> t.radius),
                            label_gap = _themed(Int, theme, t -> t.label_gap),
                            icon_size = _themed(Float64, theme, t -> t.icon_size),
                            badge = WidgetBadgeToGraphicsCanvas(theme; measure),
                            selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetAlertToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                                content_color, title_text, description_text, destructive_border_color,
                                destructive_title_text, title_gap, corner_radius, label_gap,
                                icon_size, badge, selected_color)

# A title and a description that the alert draws as a text record their lines as the parts
# `.title` and `.description`, so they take the caret as the text of a label does.
function print_document(p::WidgetAlertToGraphicsCanvas, recursion, w::WidgetAlert,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(Computation(() -> begin
        variant = w.variant === :default ? nothing : w.variant
        box = geometry[]
        colors = _get_box_colors(p, w; variant)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        title = _get_state_text(p, w, :title; variant)
        description = _get_state_text(p, w, :description; variant)
        elements = Any[]
        drawn = DrawnTextLine[]
        max_content_width = 0
        y = content_y
        title_string = string(w.title)
        title_width, title_height = _text_size(p.measure, title.font, title_string)
        # The icon stands before the title: a square of the height of the title
        # times `icon_size`, in the color of the title, or of its role when it is
        # a `WidgetIcon`. The row is as tall as the larger of the icon and the
        # title, and each is centred in it.
        icon_size = icon_width(w.icon, scale_length(title_height, p.icon_size))
        icon_gap = icon_size > 0 ? p.label_gap : 0
        row_height = max(icon_size, title_height)
        icon_size > 0 && _push_decorated_icon!(elements, p.badge, w.icon, content_x,
                                               y + (row_height - icon_size) ÷ 2, icon_size, title.color,
                                               colors.content)
        _push_text!(elements, p.measure, title.font, title_string, content_x + icon_size + icon_gap,
                    y + (row_height - title_height) ÷ 2, title.color)
        _is_drawn_value(w.title) && push!(drawn, DrawnTextLine(last(elements), _make_alert_title_part(), 0))
        max_content_width = max(max_content_width, icon_size + icon_gap + title_width); y += row_height
        if w.description !== nothing
            y += p.title_gap
            # The description breaks at the width that the alert was told, else
            # at the edge of its range.
            authored_width = _sc(Int(w.width))
            edge = ctx === nothing ? nothing : ctx.maximum_width
            bound = authored_width > 0 ? max(0, authored_width - inset_width) :
                    edge !== nothing ? max(0, Int(edge[]) - inset_width) : 0
            description_width, description_height =
                _push_text_block!(elements, p.measure, description, string(w.description), content_x, y, bound;
                                  part = _make_alert_description_part(),
                                  drawn = _is_drawn_value(w.description) ? drawn : nothing)
            max_content_width = max(max_content_width, description_width); y += description_height
        end
        alert_width = _resolve_width(ctx, _sc(Int(w.width)), max_content_width + inset_width)
        bottom_inset = _get_sides_outside(box, :content)[4]
        alert_height = _resolve_height(ctx, 0, y + bottom_inset)
        surface = Any[]
        _push_box_parts!(surface, box, colors, alert_width - inset_width, alert_height - inset_height;
                         radius = p.corner_radius)
        _cut_content_at_box!(elements, 1, box, alert_width, alert_height, max_content_width, y - content_y)
        append!(surface, elements)
        (width=alert_width, height=alert_height, elements=surface, drawn = drawn)
    end))
    WidgetBoxIoMap(p, w, _make_drawn_text_canvas(_origin(position)..., build, w, p.measure, p.selected_color),
                   geometry, Cell(@computation build[].drawn))
end

_make_alert_title_part() = ConcreteReference(FieldReferenceStep("title"), EmptyReference())
_make_alert_description_part() = ConcreteReference(FieldReferenceStep("description"), EmptyReference())

# An alert maps and reads a click on its title and its description as a label does
# on its text.
map_reference_forward(::WidgetAlertToGraphicsCanvas, iomap, reference) = _map_drawn_text_forward(iomap, reference)
map_reference_backward(p::WidgetAlertToGraphicsCanvas, iomap, reference) =
    _map_drawn_text_backward(p, iomap, reference)
read_gesture(p::WidgetAlertToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) =
    answer === nothing ? (_read_drawn_text(p, iomap, evt)) : nothing

# ── WidgetSkeleton ──────────────────────────────────────────────────────────


# The drop-indicator surface: a translucent accent fill under a solid accent
# outline, so the called-out area reads over whatever it covers. It marks an
# area its caller sizes, so it keeps no insets (D11): a margin would move the
# mark away from that area.
@projection UntrackedCell struct WidgetHighlightToGraphicsCanvas
    content_color::StyleColor
    border_stroke::StyleStroke
    corner_radius::Int
end

WidgetHighlightToGraphicsCanvas(theme;
                                content_color = _themed(StyleColor, theme, t -> _with_alpha(t.primary, 0.25)),
                                border_stroke =
                                    _themed(StyleStroke, theme, t -> StyleStroke(t.primary, t.ring_width)),
                                corner_radius = _themed(Int, theme, t -> t.radius_small)) =
    WidgetHighlightToGraphicsCanvas(content_color, border_stroke, corner_radius)

# Everything here is read **inside** a cell, `position` and `visible` included: a
# highlight is moved and shown while it is already printed — that is its whole
# job — and a canvas whose origin was fixed at print time, or an IoMap returned
# early for an invisible widget, would never move or appear.
function print_document(p::WidgetHighlightToGraphicsCanvas, recursion, w::WidgetHighlight,
                        ctx::PrinterContext)
    position = getfield(w, :position)
    shown() = w.visible !== false
    # A highlight draws no box. Its shape holds only the space given around it.
    box = BoxGeometry(_get_given_space(ctx), _NO_SPACE, _NO_SPACE, _NO_SPACE)
    x = Cell(@computation Int32(Int(position[].x[])))
    y = Cell(@computation Int32(Int(position[].y[])))
    width  = Cell(@computation Int32(shown() ? _resolve_width(ctx, max(0, _sc(Int(w.width)))) : 0))
    height = Cell(@computation Int32(shown() ? _resolve_height(ctx, max(0, _sc(Int(w.height)))) : 0))
    elements = CellVector(@computation begin
        rect = _get_part_rect(box, :margin, Int(width[]), Int(height[]))
        (rect[3] <= 0 || rect[4] <= 0) && return Any[]
        content_color = _get_state_color(p, w, :content)
        border_stroke = _get_state_stroke(p, w, :border)
        Any[GraphicsRect(rect...; color = content_color, radius = p.corner_radius,
                         border_width = Int(border_stroke.width), border_color = border_stroke.color)]
    end)
    WidgetBoxIoMap(p, w, GraphicsCanvas(x, y, width, height, elements, layout_none, true, Cell(nothing)),
                   box)
end
@_printer_only WidgetHighlightToGraphicsCanvas

@projection UntrackedCell struct WidgetSkeletonToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor      # the block
    corner_radius::Int
end

WidgetSkeletonToGraphicsCanvas(theme;
                               margin = inset_default, border = inset_default, padding = inset_default,
                               margin_color = color_transparent, border_color = color_transparent,
                               # The padding and the content share the muted default (§4.4), so the
                               # block is one rounded surface, as it is with no padding inset drawn.
                               padding_color = _themed(StyleColor, theme, t -> t.muted),
                               content_color = _themed(StyleColor, theme, t -> t.muted),
                               corner_radius = _themed(Int, theme, t -> t.radius_small)) =
    WidgetSkeletonToGraphicsCanvas(margin, border, padding, margin_color, border_color, padding_color,
                                   content_color, corner_radius)

function print_document(p::WidgetSkeletonToGraphicsCanvas, recursion, w::WidgetSkeleton,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    WidgetBoxIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        # The block is the content of the box, so it does not hold the space that
        # `_resolve_size` adds.
        box = geometry[]
        space_width, space_height = _get_space_total(box)
        block_width  = max(0, _resolve_width(ctx, _sc(Int(w.width))) - space_width)
        block_height = max(0, _resolve_height(ctx, _sc(Int(w.height))) - space_height)
        colors = _get_box_colors(p, w)
        inset_width, inset_height = _get_inset_total(box)
        elements = Any[]
        _push_box_parts!(elements, box, colors, block_width, block_height; radius = p.corner_radius)
        (width=block_width + inset_width, height=block_height + inset_height, elements=elements)
    end), geometry)
end
@_printer_only WidgetSkeletonToGraphicsCanvas

# ── WidgetSwatch ────────────────────────────────────────────────────────────

# The square of a swatch: its color fills the padding and the content, inside a
# border of the theme, so a color near the background shows too.
@projection UntrackedCell struct WidgetSwatchToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    swatch_size::Int
    corner_radius::Int
end

WidgetSwatchToGraphicsCanvas(theme;
                             margin = inset_default,
                             border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                             padding = inset_default,
                             margin_color = color_transparent,
                             border_color = _themed(StyleColor, theme, t -> t.border),
                             swatch_size = _themed(Int, theme, t -> t.swatch_size),
                             corner_radius = _themed(Int, theme, t -> t.radius_small)) =
    WidgetSwatchToGraphicsCanvas(margin, border, padding, margin_color, border_color, swatch_size,
                                 corner_radius)

function print_document(p::WidgetSwatchToGraphicsCanvas, recursion, w::WidgetSwatch,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    WidgetBoxIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        side = w.size === nothing ? p.swatch_size : _sc(Int(w.size))
        box = geometry[]
        colors = (margin = _get_state_color(p, w, :margin), border = _get_state_color(p, w, :border),
                  padding = w.color, content = w.color)
        inset_width, inset_height = _get_inset_total(box)
        elements = Any[]
        _push_box_parts!(elements, box, colors, side, side; radius = p.corner_radius)
        (width=side + inset_width, height=side + inset_height, elements=elements)
    end), geometry)
end
@_printer_only WidgetSwatchToGraphicsCanvas

# Push a small chevron centered at (cx, cy), `s` pixels from its center to its
# tips: the glyph of the icon font. `dir` ∈ :down :right.
function _push_chevron!(elems::Vector, measure::TextMeasure, cx::Int, cy::Int, s::Int, dir::Symbol, color::StyleColor)
    # The chevron glyph fills the middle half of its box, so a box of 4s puts its
    # tips `s` from the center, where a fold mark has them.
    _push_icon!(elems, measure, dir === :right ? :chevron_right : :chevron_down, cx - 2s, cy - 2s, 4s, color)
    nothing
end

# A chevron at the same place, which points down while `is_open()` answers true
# and right otherwise. When both chevrons of the icon registry are one glyph each
# of one font file, the chevron is one text whose cell calls `is_open`, so a toggle
# changes the glyph and not the element list that holds it. Other icons are read
# here, in the computation of the caller.
function _push_open_chevron!(elems::Vector, measure::TextMeasure, cx::Int, cy::Int, s::Int, color::StyleColor,
                             is_open::Function)
    down, right = Any[], Any[]
    _push_chevron!(down, measure, cx, cy, s, :down, color)
    _push_chevron!(right, measure, cx, cy, s, :right, color)
    if length(down) == 1 && length(right) == 1 && only(down) isa GraphicsText &&
       only(right) isa GraphicsText && compute_font_path(only(down).font) == compute_font_path(only(right).font)
        # The two glyphs are read and dropped: the caller's computation must not
        # read the cell that reads `is_open`.
        down_text, right_text = only(down).text, only(right).text
        glyph = only(right)
        push!(elems, GraphicsText(() -> is_open() ? down_text : right_text, glyph.x, glyph.y;
                                  font = glyph.font, measure, color = glyph.color))
    else
        append!(elems, is_open() ? down : right)
    end
    nothing
end

# ── Icons ─────────────────────────────────────────────────────────────────────
#
# An icon is a *named* value, not a `GraphicsImage`. Each name has a renderer
# with the uniform signature `(elems, measure, x, y, size, color) -> nothing`; the widget
# printers ask for the renderer of a name to draw an icon in a `size × size` box,
# tinted like text, and never branch on the backing.
#
# Every built-in icon is a glyph of the Lucide icon font (`asset/font/lucide.ttf`,
# ISC licence in `asset/font/Lucide-ISC.txt`), drawn through the text renderer. So
# an icon has the smooth edges of text on every backend, and all icons have one
# style. A raster picture drops in by name through a method of `get_icon_renderer`
# that `make_image_icon` makes.

"""
    get_icon_renderer(::Val{name}) -> renderer

The renderer of the icon `name` when it is not a glyph of `LUCIDE_ICON_GLYPHS`, as
`renderer(elems, measure, x, y, size, color)`. The renderer pushes graphics into
`elems`, drawing within a `size × size` box at `(x, y)` and tinting with `color`. A
text that it draws takes the text measure `measure`. A package
adds a method for each icon that it draws, with `make_glyph_icon` or
`make_image_icon`. A method for a name of the Lucide table draws in its place.
"""
function get_icon_renderer end

# The font that a Lucide icon is drawn with; the box of the icon scales it.
const _LUCIDE_ICON_FONT = StyleFont("Lucide", 20)  # @style: the size that an icon glyph is made at; the box of the icon scales it

# The renderer of the icon `name`, or `nothing` when no icon has that name.
function _find_icon_renderer(name::Symbol)
    applicable(get_icon_renderer, Val(name)) && return get_icon_renderer(Val(name))
    character = find_icon_character(name)
    character === nothing ? nothing : make_glyph_icon(_LUCIDE_ICON_FONT, character)
end

# Draw the named icon, if one has the name. `color` is the caller's foreground
# (already muted when the widget is disabled). Returns whether anything was drawn.
function _push_icon!(elems::Vector, measure::TextMeasure, name, x::Int, y::Int, size::Int, color::StyleColor)
    name === nothing && return false
    renderer = _find_icon_renderer(name)
    renderer === nothing && return false
    renderer(elems, measure, x, y, size, color)
    true
end

# Layout extent of an icon (square). Zero for `nothing` / unknown names so a widget
# without an icon is unchanged.
icon_width(name, size::Int) =
    name !== nothing && (applicable(get_icon_renderer, Val(name)) ||
                         find_icon_character(name) !== nothing) ? size : 0

"""
    make_glyph_icon(font, codepoint)

An icon renderer that draws the character `codepoint` of the icon font `font`,
at the size of the icon box and in the caller's color. Only the file of `font`
counts: the glyph is drawn at the box size, whatever size `font` names. An icon
font whose ascent is its em, as Lucide's is, fills the box.
"""
make_glyph_icon(font::StyleFont, codepoint) =
    (elems, measure, x, y, size, color) -> begin
        push!(elems, GraphicsText(string(Char(codepoint)), x, y; font = with_font_size(font, size), measure, color))
    end

# A raster icon: blit an `ImageDocument`'s decoded pixels (NOT tinted — for art).
make_image_icon(image::ImageDocument) =
    (elems, _, x, y, size, color) -> begin
        data, _, _ = _image_payload(image)
        data === nothing || push!(elems, GraphicsImage(Int32(x), Int32(y), Int32(size), Int32(size), data))
    end

"""
    LUCIDE_ICON_GLYPHS

The built-in icons: each name and its code point in the Lucide icon font
(lucide-static 1.47.0). A name says what the picture shows, never which widget or
tool uses it, so a second use of a picture needs no second name. The Lucide name
is beside each code point.
"""
const LUCIDE_ICON_GLYPHS = (
    # Controls
    :chevron_down   => 0xe06d,  # chevron-down
    :arrow_left     => 0xe048,  # arrow-left
    :arrow_right    => 0xe049,  # arrow-right
    :arrow_up       => 0xe04a,  # arrow-up
    :arrow_down     => 0xe042,  # arrow-down
    :arrow_up_down  => 0xe37d,  # arrow-up-down
    :refresh        => 0xe145,  # refresh-cw
    :chevron_right  => 0xe06f,  # chevron-right
    :chevron_up     => 0xe070,  # chevron-up
    :check          => 0xe06c,  # check
    :x              => 0xe1b2,  # x
    :close          => 0xe1b2,  # x
    :plus           => 0xe13d,  # plus
    :minus          => 0xe11c,  # minus
    :menu           => 0xe115,  # menu
    # Documents
    :file           => 0xe0c0,  # file
    :file_plus      => 0xe0c9,  # file-plus: a file with a plus
    :file_minus     => 0xe0c6,  # file-minus: a file with a minus
    :file_diff      => 0xe317,  # file-diff: a file with a plus over a minus
    :folder         => 0xe0d7,  # folder
    :save           => 0xe14d,  # save
    :pencil         => 0xe1f9,  # pencil
    :edit           => 0xe1f9,  # pencil
    :trash          => 0xe18e,  # trash-2
    :delete         => 0xe18e,  # trash-2
    :search         => 0xe151,  # search
    # A run
    :play           => 0xe13c,  # play
    :pause          => 0xe12e,  # pause
    :stop           => 0xe167,  # square
    :step_forward   => 0xe3ea,  # step-forward
    :step           => 0xe3ea,  # step-forward
    :finish         => 0xe0d1,  # flag
    :fast_forward   => 0xe0bd,  # fast-forward
    :chevrons_right => 0xe073,  # chevrons-right
    :skip_forward   => 0xe160,  # skip-forward
    :loader         => 0xe10a,  # loader-circle
    :circle_pause   => 0xe07f,  # circle-pause
    :circle_check   => 0xe226,  # circle-check
    :circle         => 0xe076,  # circle
    # The tools of a window
    :chat           => 0xe117,  # message-square
    :chats          => 0xe40d,  # messages-square
    :terminal       => 0xe20a,  # square-terminal
    :list           => 0xe5f4,  # logs
    :keyboard       => 0xe284,  # keyboard
    :warning        => 0xe193,  # triangle-alert
    :chart          => 0xe2a3,  # chart-column
    :chart_line     => 0xe2a5,  # chart-line
    :crosshair      => 0xe0ac,  # crosshair
    :camera         => 0xe064,  # camera
    :broadcast      => 0xe142,  # radio: a dot with waves on both sides
    :broadcast_off  => 0xe6dd,  # radio-off: the dot with waves, crossed out
    # Kinds of file
    :lambda         => 0xe780,  # lambda
    :braces         => 0xe36a,  # braces
    :pilcrow        => 0xe3a3,  # pilcrow
    :diamond        => 0xe2d2,  # diamond
    :hexagon        => 0xe0f3,  # hexagon
    :file_sliders   => 0xe5a0,  # file-sliders
    :palette        => 0xe1dd,  # palette
    :settings       => 0xe154,  # settings: a gear
    :sigma          => 0xe201,  # sigma
    :external_link  => 0xe0b9,  # external-link: open a page in a tab of its own
    # Who speaks
    :user           => 0xe19f,  # user
    :bot            => 0xe1bb,  # bot
    :dot            => 0xe44f,  # dot
    # The marks of a decoration at the corners of an icon
    :lock           => 0xe10b,  # lock: read only
    :funnel         => 0xe0dc,  # filter: a filter or a sort hides or orders the items
    :hourglass      => 0xe296,  # hourglass: not started
    :file_stack     => 0xe4a1,  # file-stack: the open files of an editor
    # The kinds that an explorer shows
    :layers         => 0xe52a,  # layers-2: a section of entries
    :folder_tree    => 0xe33c,  # folder-tree: an explorer
    :files          => 0xe0cf,  # files: the folders of a workspace
    :scroll_text    => 0xe45f,  # scroll-text: a log of messages
    :plug           => 0xe37f,  # plug: the calls of a client
    :table          => 0xe17d,  # table: a roster
    :cpu            => 0xe0a9,  # cpu: the processes of the system
    :circle_help    => 0xe082,  # circle-help: a page of help
    :layout_dashboard => 0xe1c1,  # layout-dashboard: a page of cards
    :panel_top      => 0xe435,  # panel-top: one card of a page
    :package        => 0xe129,  # package: a project that builds and runs
    :circle_play    => 0xe080,  # circle-play: one run of a configuration
    :database       => 0xe0ad,  # database: a store of values on disk
    :circle_dashed  => 0xe4b0,  # circle-dashed: a configuration that only others extend
    # The marks and the facts of a row of a record
    :ellipsis       => 0xe0b6,  # ellipsis: the menu of a part
    :sparkle        => 0xe47e,  # sparkle: what the assistant made
    :circle_x       => 0xe084,  # circle-x: a choice that was set aside
    :circle_slash   => 0xe402,  # circle-slash: a step that was dropped
    :circle_dot     => 0xe345,  # circle-dot: a step that is under way
    :git_branch     => 0xe0e2,  # git-branch: a plan of steps and decisions
    :square_stack   => 0xe4a2,  # square-stack: the documents that a part holds
    :code           => 0xe093,  # code: a piece of code
    :message_square => 0xe117,  # message-square: the entries of a journal
    :copy           => 0xe09e,  # copy: a copy of a document
    :zoom_in        => 0xe1b6,  # zoom-in: a magnifier with a plus
    :zoom_out       => 0xe1b7,  # zoom-out: a magnifier with a minus
    :maximize       => 0xe112,  # maximize: four corners that point out
    :minimize       => 0xe11a,  # minimize: four corners that point in
)

"""
    find_icon_character(name) -> Char or nothing

The character of the built-in icon `name` in the Lucide font, or `nothing` for a
name the table does not hold. It is for a place that writes an icon as text in
`StyleFont("Lucide", 20)`, as a label does, rather than drawing it in a box.
"""
function find_icon_character(name::Symbol)
    for (known, codepoint) in LUCIDE_ICON_GLYPHS
        known === name && return Char(codepoint)
    end
    nothing
end

# ── WidgetToggle ────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetToggleToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    border_checked_color::StyleColor
    padding_checked_color::StyleColor
    content_checked_color::StyleColor
    padding_disabled_color::StyleColor
    content_disabled_color::StyleColor
    label_text::StyleText
    label_checked_text::StyleText
    label_disabled_text::StyleText
    focus_ring_stroke::StyleStroke
    corner_radius::Int
end

WidgetToggleToGraphicsCanvas(theme; measure,
                             margin = inset_default,
                             border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                             padding = _themed(Inset, theme, t -> t.control_padding),
                             margin_color = color_transparent,
                             border_color = _themed(StyleColor, theme, t -> t.border),
                             padding_color = _themed(StyleColor, theme, t -> t.background),
                             content_color = _themed(StyleColor, theme, t -> t.background),
                             border_checked_color = color_transparent,
                             padding_checked_color = _themed(StyleColor, theme, t -> t.accent),
                             content_checked_color = _themed(StyleColor, theme, t -> t.accent),
                             padding_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             content_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             label_text = _themed(StyleText, theme, _get_body_text),
                             label_checked_text =
                                 _themed(StyleText, theme, t -> StyleText(t.font, t.accent_foreground)),
                             label_disabled_text =
                                 _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                             focus_ring_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                             corner_radius = _themed(Int, theme, t -> t.radius)) =
    WidgetToggleToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                 padding_color, content_color, border_checked_color, padding_checked_color,
                                 content_checked_color, padding_disabled_color, content_disabled_color,
                                 label_text, label_checked_text, label_disabled_text,
                                 focus_ring_stroke, corner_radius)

function print_document(p::WidgetToggleToGraphicsCanvas, recursion, w::WidgetToggle,
                        ctx::PrinterContext)
    w.visible == false && return WidgetValueIoMap(p, w, _empty_canvas(), nothing, _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    slot = _print_value_slot(recursion, w, :pressed, ctx)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    WidgetValueIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        text = string(w.content)
        on  = _get_slot_value(w, :pressed, _get_slot_child(slot)) === true
        enabled = !(w.enabled === false)
        state = !enabled ? :disabled : on ? :checked : nothing
        label = _get_state_text(p, w, :label; state)
        text_width, text_height = _text_size(p.measure, label.font, text)
        box = geometry[]
        colors = _get_box_colors(p, w; state)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        outer_width  = _resolve_width(ctx, 0, text_width + inset_width)
        outer_height = _resolve_height(ctx, 0, text_height + inset_height)
        content_width, content_height = outer_width - inset_width, outer_height - inset_height
        radius = p.corner_radius
        elements = Any[]
        _push_box_parts!(elements, box, colors, content_width, content_height; radius)
        _push_text!(elements, p.measure, label.font, text,
                    content_x + _place_in_room((content_width - text_width) ÷ 2, text_width, content_width),
                    content_y + _place_in_room((content_height - text_height) ÷ 2, text_height, content_height),
                    label.color)
        _cut_content_at_box!(elements, length(elements), box, outer_width, outer_height, text_width, text_height)
        _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, radius)
        (width=outer_width, height=outer_height, elements=elements)
    end), slot, geometry)
end

map_reference_forward(::WidgetToggleToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetToggleToGraphicsCanvas, iomap, reference) = nothing

# A left press flips `pressed`, and so do Return and Space while the toggle has
# the focus: a container gives a key only to the child that its selection names.
# The flip stores the opposite of the value (`make_slot_store_operation`).
function read_gesture(::WidgetToggleToGraphicsCanvas, iomap::WidgetValueIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    (w.visible === false || w.enabled === false) && return nothing
    activated = evt isa MouseClick ? evt.button === :left : _is_plain_typed(evt, '\n', ' ')
    activated || return nothing
    make_slot_store_operation(iomap, :pressed,
        !(_get_slot_value(w, :pressed, iomap.value_iomap) === true))
end

# ── WidgetToggleGroup ───────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetToggleGroupToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    padding_disabled_color::StyleColor
    content_disabled_color::StyleColor
    segment_color::StyleColor          # unselected segment fill
    segment_selected_color::StyleColor # raised segment fill
    segment_disabled_color::StyleColor
    label_text::StyleText
    label_selected_text::StyleText
    label_disabled_text::StyleText
    segment_padding::Inset             # a segment's own text padding
    focus_ring_stroke::StyleStroke
    corner_radius::Int
    selected_color::StyleColor         # the band of an option selected as a whole
end

WidgetToggleGroupToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                                  margin = inset_default,
                                  border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                                  padding = _themed(Inset, theme, t -> _make_uniform_inset(t.toggle_group_padding)),
                                  margin_color = color_transparent,
                                  border_color = _themed(StyleColor, theme, t -> t.border),
                                  padding_color = _themed(StyleColor, theme, t -> t.muted),
                                  content_color = _themed(StyleColor, theme, t -> t.muted),
                                  padding_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                                  content_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                                  segment_color = color_transparent,
                                  segment_selected_color = _themed(StyleColor, theme, t -> t.background),
                                  segment_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                                  label_text = _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                                  label_selected_text = _themed(StyleText, theme, _get_body_text),
                                  label_disabled_text =
                                      _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                                  segment_padding = _themed(Inset, theme, t -> t.control_padding),
                                  focus_ring_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                                  corner_radius = _themed(Int, theme, t -> t.radius),
                                  selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetToggleGroupToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                      padding_color, content_color, padding_disabled_color, content_disabled_color,
                                      segment_color, segment_selected_color, segment_disabled_color,
                                      label_text, label_selected_text, label_disabled_text,
                                      segment_padding, focus_ring_stroke, corner_radius, selected_color)

# The segment widths, so a press can be answered by the segment it landed in.
# They are derived from the same measurement the printer draws with, in the same
# build, rather than measured a second time in the reader — a reader that
# measured for itself would answer for a layout the screen never had.
# @iomap so the reader reads `iomap.segment_widths` transparently;
# PAR-STABLE-IOMAP-IDENTITY.
@iomap struct WidgetToggleGroupToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    segment_widths::Any
    box::Any
    drawn::Any
end

function print_document(p::WidgetToggleGroupToGraphicsCanvas, recursion, w::WidgetToggleGroup,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(Computation(() -> _build_toggle_group(p, w, geometry[], ctx)))
    WidgetToggleGroupToGraphicsCanvasIoMap(p, w, _make_drawn_text_canvas(_origin(position)..., build, w, p.measure,
                                                                         p.selected_color),
                                           Cell(@computation build[].segment_widths), geometry,
                                           Cell(@computation build[].drawn))
end

# The box and the segments of a toggle group: `(; width, height, elements, segment_widths, drawn)`.
# The label of an option records its line, as the part `.options[i]`.
function _build_toggle_group(p::WidgetToggleGroupToGraphicsCanvas, w::WidgetToggleGroup, box::BoxGeometry, ctx)
    enabled = !(w.enabled === false)
    state = enabled ? nothing : :disabled
    selected = Int(w.selected)
    colors = _get_box_colors(p, w; state)
    inset_width, inset_height = _get_inset_total(box)
    content_x, content_y = _get_content_offset(box)
    segment_padding_x = Int(p.segment_padding.left[])
    segment_padding_y = Int(p.segment_padding.top[])
    labels = [string(o) for o in w.options]
    _, text_height = _text_size(p.measure, p.label_text.font, "M")
    # The segments divide what the control was given, and the control IS its
    # segments.
    #
    # Their labels are the floor — a segment never shrinks under its own text
    # — and every segment carries the same weight, so an offer is shared
    # equally. That is what makes filling safe here: the reader hit-tests a
    # press against these very widths, so segments that did not tile the
    # control would put the picture and the press in different places.
    #
    # With no offer the sum is the content and `allocate_axis` has nothing to
    # share, which is why every picture is unchanged.
    label_widths = Int[(_text_size(p.measure, p.label_text.font, l)[1] + 2segment_padding_x) for l in labels]
    # The step look shows the selected option alone, in one segment as wide as
    # the widest option.
    stepping = w.look === :step
    if stepping && !isempty(labels)
        label_widths = Int[maximum(label_widths)]
        labels = [labels[clamp(selected, 1, length(labels))]]
    end
    # The option that each segment shows.
    indices = stepping && !isempty(labels) ? [clamp(selected, 1, length(w.options))] : collect(eachindex(labels))
    lines = DrawnTextLine[]
    segment_count = length(label_widths)
    offered_width = _resolve_width(ctx, 0, sum(label_widths; init=0) + inset_width) - inset_width
    segment_widths = segment_count == 0 ? label_widths :
        allocate_axis(offered_width; mins = copy(label_widths),
                      maxs = fill(typemax(Int), segment_count),
                      prefs = copy(label_widths), weights = fill(1.0, segment_count),
                      gap = 0, n = segment_count)
    content_height = _resolve_height(ctx, 0, text_height + 2segment_padding_y + inset_height) - inset_height
    # The segments keep at least the width of their labels, and the box cuts them
    # when the group is given less.
    segments_width = sum(segment_widths; init=0)
    content_width  = max(0, offered_width)
    corner_radius = p.corner_radius
    # The content radius, less the border and the padding that lie between
    # it and the rounded outline — the same rule `_push_box_parts!` applies
    # to its own content part.
    segment_radius = max(0, corner_radius - box.border[1] - box.padding[1])
    elements = Any[]
    _push_box_parts!(elements, box, colors, content_width, content_height; radius = corner_radius)
    first_segment = length(elements) + 1
    x = content_x
    for i in eachindex(labels)
        segment_width = segment_widths[i]
        segment_state = (stepping || i == selected) ? (enabled ? :selected : :disabled) : nothing
        segment_color = _get_state_color(p, w, :segment; state = segment_state)
        _push_panel!(elements, x, content_y, segment_width, content_height;
                    fill = segment_color, radius = segment_radius)
        label_state = !enabled ? :disabled : (stepping || i == selected) ? :selected : nothing
        label = _get_state_text(p, w, :label; state = label_state)
        text_width, segment_text_height = _text_size(p.measure, label.font, labels[i])
        _push_text!(elements, p.measure, label.font, labels[i],
                    x + _place_in_room((segment_width - text_width) ÷ 2, text_width, segment_width),
                    content_y + _place_in_room((content_height - segment_text_height) ÷ 2, segment_text_height,
                                               content_height), label.color)
        _is_drawn_value(w.options[indices[i]]) && !isempty(labels[i]) &&
            push!(lines, DrawnTextLine(last(elements), _make_option_part(indices[i]), 0))
        x += segment_width
    end
    outer_width, outer_height = content_width + inset_width, content_height + inset_height
    _cut_content_at_box!(elements, first_segment, box, outer_width, outer_height, segments_width,
                         text_height + 2segment_padding_y)
    _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, corner_radius)
    (width = outer_width, height = outer_height, elements = elements,
     segment_widths = segment_widths, drawn = lines)
end

# The part that an option of a toggle group shows: `.options[index]`.
_make_option_part(index::Int) = ConcreteReference(FieldReferenceStep("options"),
    ConcreteReference(RangeReferenceStep(index - 1, index), EmptyReference()))

# A caret or a range in the text of an option is drawn on its line. A pick is a value
# written to a field, so a place of characters is the only place that maps back.
map_reference_forward(::WidgetToggleGroupToGraphicsCanvas, iomap, reference) = _map_drawn_text_forward(iomap, reference)
map_reference_backward(::WidgetToggleGroupToGraphicsCanvas, iomap, reference) =
    reference === nothing ? nothing : map_drawn_place_backward(iomap.drawn, iomap.output, reference)

# Invisible group (the printer returned a bare empty canvas): inert.
read_gesture(::WidgetToggleGroupToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetToggleGroupToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# Which segment holds `x`, counting from the group's own left edge, or nothing
# when the widths do not reach it. The widths are the printer's own, so this
# lands where the reader can see a segment drawn.
function _toggle_group_segment(widths, x::Real)
    left = 0
    for i in eachindex(widths)
        right = left + widths[i]
        left <= x < right && return i
        left = right
    end
    nothing
end

# A left press picks the segment under it. The answer is a value write, the way
# `WidgetSelect` answers a picked option and `WidgetSpinBox` answers a stepper —
# a control states its own value. It is NOT a `ReplaceSelectionOperation`: that is
# what `WidgetList` answers with, because a list's selection is a place in a
# document and a segment is not.
#
# What the write names is the group's `target` when it has one, so a control that
# is *for* something says so in the operation itself. Nothing above has to work
# out which control was pressed — see `resolve_toggle_group_write`.
function read_gesture(p::WidgetToggleGroupToGraphicsCanvas,
                      iomap::WidgetToggleGroupToGraphicsCanvasIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    evt isa Union{DragMove, DragEnd} || !_outside_widget(iomap, evt) || return nothing
    w = iomap.input
    # A press with Alt never picks, also on a disabled group, and a key moves in the
    # text of an option while the selection is there: they reach the text.
    text = _read_control_text(p, iomap, evt)
    text === nothing || return text
    (is_selection_press(evt) || evt isa Union{DragMove, DragEnd} || evt isa MouseDown && evt.modifiers.alt) &&
        return nothing
    w.enabled === false && return nothing
    w.look === :step && return _read_toggle_group_step(w, evt)
    content_x, _ = _get_content_offset(_get_box_geometry(iomap))
    @gesture_case evt begin
        MouseClick(button, x, y) => begin
            button === :left || return nothing
            # The border and the padding belong to the control: a press on them
            # picks the segment beside it, so the whole control answers.
            widths = iomap.segment_widths
            local_x = clamp(x - content_x, 0, max(0, sum(widths) - 1))
            segment = _toggle_group_segment(widths, local_x)
            # Pressing the segment that is already on is not a change. Answering
            # nothing rather than a write of the same value keeps an enclosing
            # projection from seeing an edit that edits nothing.
            segment === nothing && return nothing
            segment == Int(w.selected) && return nothing
            document, field, value = resolve_toggle_group_write(w, segment)
            ReplaceReferencedValueOperation(document, field, value)
        end
        _ => nothing
    end
end

# A toggle group reads no operation.
map_operation_backward(::WidgetToggleGroupToGraphicsCanvas, ::WidgetToggleGroupToGraphicsCanvasIoMap,
                       operation) = nothing

# The step look: a left press anywhere on the control picks the next option, and
# with Shift the one before; Return and Space, with no modifier, while the group
# has the focus, pick the next. The last option steps to the first.
function _read_toggle_group_step(w::WidgetToggleGroup, evt)
    count = length(w.options)
    count < 2 && return nothing
    step = evt isa MouseClick && evt.button === :left ? (evt.modifiers.shift ? -1 : 1) :
           _is_plain_typed(evt, '\n', ' ') ? 1 : 0
    step == 0 && return nothing
    document, field, value = resolve_toggle_group_write(w, mod1(Int(w.selected) + step, count))
    ReplaceReferencedValueOperation(document, field, value)
end

# ── WidgetSelect ────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetSelectToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    padding_disabled_color::StyleColor
    content_disabled_color::StyleColor
    label_text::StyleText            # value font + color
    label_disabled_text::StyleText
    chevron_color::StyleColor          # the mark that opens the list
    focus_ring_stroke::StyleStroke     # focus ring when selected
    gap::Int                   # space between value and chevron
    chevron_size::Int
    corner_radius::Int
    popup_gap::Int              # below the box, where the dropdown opens
end

WidgetSelectToGraphicsCanvas(theme; measure,
                             margin = inset_default,
                             border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                             padding = _themed(Inset, theme, t -> t.control_padding),
                             margin_color = color_transparent,
                             border_color = _themed(StyleColor, theme, t -> t.input),
                             padding_color = _themed(StyleColor, theme, t -> t.background),
                             content_color = _themed(StyleColor, theme, t -> t.background),
                             padding_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             content_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                             label_text = _themed(StyleText, theme, _get_body_text),
                             label_disabled_text =
                                 _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                             chevron_color = _themed(StyleColor, theme, t -> t.muted_foreground),
                             focus_ring_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                             gap = _themed(Int, theme, t -> t.label_gap),
                             chevron_size = _themed(Int, theme, t -> t.chevron),
                             corner_radius = _themed(Int, theme, t -> t.radius),
                             popup_gap = _themed(Int, theme, t -> t.popup_gap)) =
    WidgetSelectToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                                 content_color, padding_disabled_color, content_disabled_color, label_text,
                                 label_disabled_text, chevron_color, focus_ring_stroke, gap, chevron_size,
                                 corner_radius, popup_gap)

# Carries the rendered box size, so the reader can open the dropdown popup under
# the box, in its own frame. `control_width` fixes the popup width to the box;
# `control_height` places it just below.
# @iomap so the reader reads `iomap.control_width`/`control_height` transparently
# (the extent is a shared build-derived cell); PAR-STABLE-IOMAP-IDENTITY.
@iomap struct WidgetSelectToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    control_width::Any
    control_height::Any
    value_iomap::Any   # the IO map of a document in `value`, or nothing
    box::Any
end

function print_document(p::WidgetSelectToGraphicsCanvas, recursion, w::WidgetSelect,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    slot = _print_value_slot(recursion, w, :value, ctx)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(@computation begin
        text = string(_get_slot_value(w, :value, _get_slot_child(slot)))
        enabled = !(w.enabled === false)
        state = enabled ? nothing : :disabled
        box = geometry[]
        colors = _get_box_colors(p, w; state)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        label = _get_state_text(p, w, :label; state)
        text_width, text_height = _text_size(p.measure, label.font, text)
        chevron_size = p.chevron_size
        # Fit the value text, a gap and the trailing chevron; the box's own
        # padding is already in `inset_width`.
        content_min = text_width + p.gap + 2chevron_size
        outer_width = _resolve_width(ctx, _sc(Int(w.width)), content_min + inset_width)
        outer_height = _resolve_height(ctx, 0, text_height + inset_height)
        content_width, content_height = outer_width - inset_width, outer_height - inset_height
        radius = p.corner_radius
        chevron_color = _get_state_color(p, w, :chevron; state)
        elements = Any[]
        _push_box_parts!(elements, box, colors, content_width, content_height; radius)
        # The value is cut before the chevron.
        first_value = length(elements) + 1
        _push_text!(elements, p.measure, label.font, text, content_x,
                    content_y + _place_in_room((content_height - text_height) ÷ 2, text_height, content_height),
                    label.color)
        _cut_elements!(elements, first_value, content_x, content_y,
                       max(0, content_width - p.gap - 2chevron_size), content_height, text_width, text_height)
        # The box of the chevron glyph is four chevron sizes high, and a select that is
        # lower cuts it at its own box.
        first_mark = length(elements) + 1
        _push_chevron!(elements, p.measure, content_x + content_width - chevron_size, content_y + content_height ÷ 2, chevron_size,
                       :down, chevron_color)
        4chevron_size > outer_height && _put_in_viewport!(elements, first_mark, 0, 0, outer_width, outer_height)
        _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, radius)
        (width=outer_width, height=outer_height, elements=elements)
    end)
    canvas = _reactive_canvas_cell(_origin(position)..., build)
    WidgetSelectToGraphicsCanvasIoMap(p, w, canvas,
                                      Cell(@computation build[].width), Cell(@computation build[].height),
                                      slot, geometry)
end

map_reference_forward(::WidgetSelectToGraphicsCanvas, iomap::WidgetSelectToGraphicsCanvasIoMap, reference) = _map_child_forward(iomap, reference)
map_reference_forward(::WidgetSelectToGraphicsCanvas, iomap::WidgetBoxIoMap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetSelectToGraphicsCanvas, iomap, reference) = nothing

# Invisible select (printer returned a bare empty canvas): inert.
read_gesture(::WidgetSelectToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetSelectToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# A left click on the box opens the option list as a floating popup window just
# below the box. The reader answers that position in its own frame; each reader
# above moves it into its own frame, and the layer of the window turns it into an
# `OpenWindowOperation`. The deep reader never computes its own screen position.
function read_gesture(p::WidgetSelectToGraphicsCanvas, iomap::WidgetSelectToGraphicsCanvasIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    w.enabled === false && return nothing
    @gesture_case evt begin
        MouseClick(button, x, y) => button === :left ? _open_select_popup(p, w, iomap) : nothing
        _ => nothing
    end
end

# Build the dropdown: a vertical `WidgetMenu` of `WidgetOption`s (one per
# selectable value), so it draws the popover of a menu, wrapped in an
# `OpenPopupOperation` under the box. No options ⇒ nothing to open.
#
# Each option holds the operation that its pick sends, made now, in the window of
# the select (`make_slot_store_operation`): a write of the value on the select, or
# what a document in the value slot gives for it. The pick runs in the window of
# the popup, which has no way back to the select, so the operation must be final
# when the popup opens. A value that the document does not take does nothing.
function _open_select_popup(p::WidgetSelectToGraphicsCanvas, w::WidgetSelect,
                            iomap::WidgetSelectToGraphicsCanvasIoMap)
    opts = collect(w.options)
    isempty(opts) && return nothing
    child = iomap.value_iomap
    items = Any[WidgetOption(w, opt; width=iomap.control_width,
                             operation=something(make_slot_store_operation(w, :value, child, opt),
                                                 DoNothingOperation()))
                for opt in opts]
    ReplaceViewStateOperation(
        OpenPopupOperation(; id=:widget_popup, anchor_size=(iomap.control_width, iomap.control_height),
                           gap=p.popup_gap, auto_dismiss=true, content=WidgetMenu(items)))
end

# ── WidgetOption ──────────────────────────────────────────────────────────────
# One row of an open select dropdown. A plain label on a flat surface; a left
# click writes the value back to the target select and dismisses the popup.

@projection UntrackedCell struct WidgetOptionToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText
    layer_hovered_color::StyleColor   # over the surface while the option is hovered
end

WidgetOptionToGraphicsCanvas(theme; measure,
                             margin = inset_default, border = inset_default,
                             padding = _themed(Inset, theme, t -> t.control_padding),
                             margin_color = color_transparent, border_color = color_transparent,
                             padding_color = _themed(StyleColor, theme, t -> t.background),
                             content_color = _themed(StyleColor, theme, t -> t.background),
                             label_text = _themed(StyleText, theme, _get_body_text),
                             layer_hovered_color = _themed(StyleColor, theme, _get_hover_layer)) =
    WidgetOptionToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                 padding_color, content_color, label_text, layer_hovered_color)

function print_document(p::WidgetOptionToGraphicsCanvas, recursion, w::WidgetOption,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    WidgetBoxIoMap(p, w, _reactive_canvas(_origin(position)..., () -> begin
        label_str = string(w.label)
        box = geometry[]
        colors = _get_box_colors(p, w)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        label = _get_state_text(p, w, :label)
        text_width, text_height = _text_size(p.measure, label.font, label_str)
        outer_width = _resolve_width(ctx, _sc(Int(w.width)), text_width + inset_width)
        outer_height = _resolve_height(ctx, 0, text_height + inset_height)
        content_width, content_height = outer_width - inset_width, outer_height - inset_height
        elements = Any[]
        _push_box_parts!(elements, box, colors, content_width, content_height)
        _push_text!(elements, p.measure, label.font, label_str, content_x, content_y + (content_height - text_height) ÷ 2, label.color)
        (width=outer_width, height=outer_height, elements=elements)
    end), geometry)
end

map_reference_forward(::WidgetOptionToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetOptionToGraphicsCanvas, iomap, reference) = nothing

# Pick: send the operation of the option, or else write `value` onto the target
# select (identity-rooted, so it round-trips unchanged to the real select in the
# default window), and close the popup. The WindowManager's CompoundOperation
# unpacking applies the close; the value write bubbles to `evaluate_operation`.
function _pick_option(w::WidgetOption)
    operation = w.operation
    CompoundOperation(Any[
        operation === nothing ? ReplaceReferencedValueOperation(w.select, "value", w.value) : operation,
        CloseWindowOperation(w.popup_id),
    ])
end

function read_gesture(::WidgetOptionToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    @gesture_case evt begin
        MouseClick(button, x, y) => button === :left ? _pick_option(w) : nothing
        _ => nothing
    end
end

# ── WidgetSpinBox (Stage 6) ───────────────────────────────────────────────────

_spin_clamp(v, lo, hi) = (lo !== nothing && v < lo) ? lo : ((hi !== nothing && v > hi) ? hi : v)

@projection UntrackedCell struct WidgetSpinBoxToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    padding_disabled_color::StyleColor
    content_disabled_color::StyleColor
    label_text::StyleText
    label_disabled_text::StyleText
    stepper_color::StyleColor           # the + and − marks
    stepper_disabled_color::StyleColor
    divider_stroke::StyleStroke         # the line beside the steppers
    focus_ring_stroke::StyleStroke
    corner_radius::Int
    glyph_inset::Int                    # the + and − marks, in from the stepper column's edge
    glyph_minimum::Int                  # the + and − marks never shrink under this
end

WidgetSpinBoxToGraphicsCanvas(theme; measure,
                              margin = inset_default,
                              border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                              padding = _themed(Inset, theme,
                                  t -> Inset(t.control_padding.top[], t.control_padding.bottom[],
                                            t.control_padding.left[], 0)),
                              margin_color = color_transparent,
                              border_color = _themed(StyleColor, theme, t -> t.input),
                              padding_color = _themed(StyleColor, theme, t -> t.background),
                              content_color = _themed(StyleColor, theme, t -> t.background),
                              padding_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                              content_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                              label_text = _themed(StyleText, theme, _get_body_text),
                              label_disabled_text =
                                  _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                              stepper_color = _themed(StyleColor, theme, t -> t.foreground),
                              stepper_disabled_color = _themed(StyleColor, theme, t -> t.muted_foreground),
                              divider_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.input, t.border_width)),
                              focus_ring_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                              corner_radius = _themed(Int, theme, t -> t.radius),
                              glyph_inset = _themed(Int, theme, t -> t.stepper_glyph_inset),
                              glyph_minimum =
                                  _themed(Int, theme, t -> t.stepper_glyph_minimum)) =
    WidgetSpinBoxToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                                  content_color, padding_disabled_color, content_disabled_color, label_text,
                                  label_disabled_text, stepper_color, stepper_disabled_color, divider_stroke,
                                  focus_ring_stroke, corner_radius, glyph_inset, glyph_minimum)

# @iomap so the reader reads control_width/control_height/stepper_w transparently
# (extent shared from the build cell); PAR-STABLE-IOMAP-IDENTITY.
@iomap struct WidgetSpinBoxToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    control_width::Any
    control_height::Any
    stepper_w::Any
    value_iomap::Any   # the IO map of a document in `value`, or nothing
    box::Any
end

function print_document(p::WidgetSpinBoxToGraphicsCanvas, recursion, w::WidgetSpinBox,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    slot = _print_value_slot(recursion, w, :value, ctx)
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    build = Cell(@computation begin
        enabled = !(w.enabled === false)
        state = enabled ? nothing : :disabled
        text = string(_get_slot_value(w, :value, _get_slot_child(slot)))
        box = geometry[]
        colors = _get_box_colors(p, w; state)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        label = _get_state_text(p, w, :label; state)
        tw, th = _text_size(p.measure, label.font, text)
        outer_height = _resolve_height(ctx, 0, th + inset_height)
        content_height = outer_height - inset_height
        padding_top, padding_bottom = box.padding[2], box.padding[4]
        # The stepper column spans the padding above and below the text as well
        # as the text itself, and it ends at the right edge of the content. The
        # default padding has no right side, so the column reaches the border.
        # The gap before it is the left padding, the space before the text.
        stepper_w = padding_top + content_height + padding_bottom
        gap = box.padding[1]
        outer_width = _resolve_width(ctx, _sc(Int(w.width)), tw + gap + stepper_w + inset_width)
        content_width = outer_width - inset_width
        radius = p.corner_radius
        step_color = _get_state_color(p, w, :stepper; state)
        divider_stroke = _get_state_stroke(p, w, :divider; state)
        elements = Any[]
        _push_box_parts!(elements, box, colors, content_width, content_height; radius)
        # The value is cut before the stepper.
        first_value = length(elements) + 1
        _push_text!(elements, p.measure, label.font, text, content_x,
                    content_y + _place_in_room((content_height - th) ÷ 2, th, content_height), label.color)
        _cut_elements!(elements, first_value, content_x, content_y,
                       max(0, content_width - stepper_w - gap), content_height, tw, th)
        sx = content_x + content_width - stepper_w
        sy = content_y - padding_top
        first_stepper = length(elements) + 1
        dw = max(1, Int(divider_stroke.width))
        push!(elements, GraphicsLine(sx, sy, sx, sy + stepper_w; color = divider_stroke.color, width=dw))
        isz = max(p.glyph_minimum, stepper_w ÷ 2 - p.glyph_inset)
        ix = sx + (stepper_w - isz) ÷ 2
        _push_icon!(elements, p.measure, :plus,  ix, sy + (stepper_w ÷ 2 - isz) ÷ 2, isz, step_color)
        _push_icon!(elements, p.measure, :minus, ix, sy + stepper_w ÷ 2 + (stepper_w ÷ 2 - isz) ÷ 2, isz, step_color)
        # A box narrower than the stepper cuts it at the padding box.
        padding_x = content_x - box.padding[1]
        sx < padding_x && _put_in_viewport!(elements, first_stepper, padding_x, sy,
                                            content_width + box.padding[1] + box.padding[3], stepper_w)
        _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, radius)
        (width=outer_width, height=outer_height, stepper_w=stepper_w, elements=elements)
    end)
    canvas = _reactive_canvas_cell(_origin(position)..., build)
    WidgetSpinBoxToGraphicsCanvasIoMap(p, w, canvas,
        Cell(@computation build[].width), Cell(@computation build[].height), Cell(@computation build[].stepper_w),
        slot, geometry)
end

map_reference_forward(::WidgetSpinBoxToGraphicsCanvas, iomap::WidgetSpinBoxToGraphicsCanvasIoMap, reference) = _map_child_forward(iomap, reference)
map_reference_forward(::WidgetSpinBoxToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetSpinBoxToGraphicsCanvas, iomap, reference) = nothing

read_gesture(::WidgetSpinBoxToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetSpinBoxToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing
function read_gesture(p::WidgetSpinBoxToGraphicsCanvas, iomap::WidgetSpinBoxToGraphicsCanvasIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    (w.enabled === false) && return nothing
    box = _get_box_geometry(iomap)
    content_x, content_y = _get_content_offset(box)
    inset_width, _ = _get_inset_total(box)
    content_width = Int(iomap.control_width) - inset_width
    stepper_w = Int(iomap.stepper_w)
    sy = content_y - box.padding[2]
    # A step stores the value after it, inside `min` and `max`
    # (`make_slot_store_operation`).
    child = iomap.value_iomap
    _step(delta) = make_slot_store_operation(w, :value, child,
        _spin_clamp(_get_slot_value(w, :value, child) + delta, w.min, w.max))
    @gesture_case evt begin
        MouseClick(button, x, y) =>
            (button === :left && x - content_x >= content_width - stepper_w) ?
                (y - sy < stepper_w ÷ 2 ? _step(w.step) : _step(-w.step)) : nothing
        when(KeyDown(k), _is_plain_key(evt, :up))   => _step(w.step)
        when(KeyDown(k), _is_plain_key(evt, :down)) => _step(-w.step)
        _ => nothing
    end
end

# ── A list and a tree that scroll themselves ────────────────────────────────
#
# A list and a tree that get a slot on the vertical axis fill it and scroll their
# rows there, as a table does. The widget draws its box at the slot, and prints
# itself again, as its rows alone, in a scroll pane of its own over the box: a
# property of the context says that this print is the rows of the widget, so the
# rows have no box and take no slot. The pane shares the offset and the fields of
# the bars of the widget, and takes its padding, so a bar sits at the inner edge
# of the border. The content of the pane is the widget itself, so a path of the
# pane is a path of the widget without the step `content`.

@iomap struct WidgetRowsPaneIoMap
    projection::Any
    input::Any
    output::Any
    pane::Any        # the IoMap of the pane of the rows
    place::Any       # `(x, y)`: the place of the pane in the canvas of the widget
    box::Any
end

# Whether `w` prints as the rows of its own pane in `ctx`.
_is_printed_as_rows(w, ctx) = ctx !== nothing && get_property(ctx, :rows_of) === w

# The shape of the box of a list or a tree: the box takes the space that its slot
# gives at the top and at the bottom, and its rows take the side space. The rows
# of a widget that prints as the rows of its own pane have no box: the box of the
# widget holds them.
function _make_rows_box_geometry_cell(p, w, ctx)
    _is_printed_as_rows(w, ctx) && return Cell(_NO_BOX_GEOMETRY)
    _, top, _, bottom = _get_given_space(ctx)
    _make_box_geometry_cell(p, w, (0, top, 0, bottom))
end

# The padding at the left and at the right of each row of `w`, a list or a tree:
# the side space that the slot of `w` gives, so the band of a row reaches the edges
# of the slot and its content stands that far inside them, and the side of
# `row_padding`, the row padding of the projection, where the slot gives none. The
# rows of a widget that prints as the rows of its own pane take the side space that
# the pane carries for them. Read it inside a computation: the row padding is a
# value of the theme.
function _get_row_side_padding(row_padding::Inset, w, ctx)
    space = _get_given_space(ctx)
    left, right = _is_printed_as_rows(w, ctx) ? get_property(ctx, :row_side_space, (0, 0)) :
                  (space[1], space[3])
    (left > 0 ? left : Int(row_padding.left[]), right > 0 ? right : Int(row_padding.right[]))
end

# Whether `w` scrolls its rows itself in `ctx`: it gets an edge, exact or bounded,
# on an axis that it scrolls, and it does not print as its rows. Its pane then
# takes the rows up to the edge and scrolls the rest. A list scrolls down; a tree
# scrolls down and to the side.
_scrolls_rows_itself(w, ctx) =
    ctx !== nothing && !_is_printed_as_rows(w, ctx) &&
    (ctx.maximum_height !== nothing || (_scrolls_rows_aside(w) && ctx.maximum_width !== nothing))

_scrolls_rows_aside(w) = false
_scrolls_rows_aside(w::WidgetTree) = true

# The mouse target of the pane of the rows of `w`: the bar that the mouse target
# of `w` names, else the content, which is `w`, with the path of `w`.
function _find_rows_pane_target(w)
    target = get_mouse_target(w)
    target === nothing && return nothing
    (target isa ConcreteReference && target.head isa FieldReferenceStep &&
     target.head.name in _PANE_BAR_FIELDS) && return ConcreteReference(target.head, EmptyReference())
    ConcreteReference(FieldReferenceStep("content"), target)
end

# The box of a list or a tree takes the space that its slot gives at the top and at
# the bottom, and its pane cuts the rows inside it. The rows take the space at the
# left and at the right as their side padding (`_get_row_side_padding`), so the
# band of a row reaches the edges of the slot: the pane carries that side space to
# the print of the rows in the property `:row_side_space`.
function _print_rows_pane(p, recursion, w, ctx)
    space_left, space_top, space_right, space_bottom = _get_given_space(ctx)
    geometry = _make_box_geometry_cell(p, w, (0, space_top, 0, space_bottom))
    box = geometry[]
    colors = _get_box_colors(p, w)
    left, top, right, bottom = _get_sides_outside(box, :padding)
    # Positional: content, position, size, grows, scroll_position, follow_end,
    # wheel_run, at_natural_size, revealed_position, vertical_scroll_bar, horizontal_scroll_bar, visible,
    # margin, border, padding, style, tooltip, selection, mouse_target.
    pane = WidgetScrollPane(Cell(w), Cell(nothing), Cell(nothing), Cell(_PANE_FITS), getfield(w, :scroll_position), Cell(nothing),
                            Cell(nothing), Cell(false), Cell(nothing),
                            getfield(w, :vertical_scroll_bar), getfield(w, :horizontal_scroll_bar), Cell(true),
                            Cell(nothing), Cell(nothing), Cell(_get_inset(w, p, :padding)),
                            Cell(WidgetStyle(; content_color = color_transparent)), Cell(nothing),
                            Cell(nothing), Cell(@computation _find_rows_pane_target(w)))
    pane_ctx = with_property(with_property(with_inner_size(ctx; width = left + right, height = top + bottom),
                                           :rows_of, w), :row_side_space, (space_left, space_right))
    pane_iomap = print_child(recursion, pane, pane_ctx)
    drawn = pane_iomap.output
    tx, ty = _get_inset_total(box)
    width = Cell(@computation Int32(Int(drawn.w) + left + right))
    height = Cell(@computation Int32(Int(drawn.h) + top + bottom))
    content_width = Cell(@computation Int32(max(0, Int(width[]) - tx)))
    content_height = Cell(@computation Int32(max(0, Int(height[]) - ty)))
    elements = Any[]
    _push_following_box_bands!(elements, box, colors, content_width, content_height)
    cox, coy = _get_content_offset(box)
    is_color_transparent(colors.content) ||
        push!(elements, GraphicsRect(Cell(Int32(cox)), Cell(Int32(coy)), content_width, content_height,
                                     Cell(colors.content),
                                     Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)),
                                     Cell(Int32(0)), Cell(color_transparent), Cell(nothing)))
    # The pane is the last element, over the box.
    push!(elements, GraphicsCanvas(Cell(Int32(left)), Cell(Int32(top)), getfield(drawn, :w), getfield(drawn, :h),
                                   CellVector(Cell[Cell(drawn)]), layout_none, true, Cell(nothing)))
    px, py = _origin(w.position::Point2D)
    canvas = GraphicsCanvas(Cell(Int32(px)), Cell(Int32(py)), width, height,
                            CellVector(Cell[Cell(e) for e in elements]), layout_none, true, Cell(nothing))
    WidgetRowsPaneIoMap(p, w, canvas, pane_iomap, (left, top), geometry)
end

# The answer of the pane of the rows to `change`, a change in the frame of the
# widget, with its paths as paths of the widget (`_retarget_op`), as `finish` makes
# it. The pane is drawn at `place`, so a gesture goes into its frame and a position
# of the answer comes back out. The drag of the thumb of a bar comes to the widget,
# wherever the pointer is, and goes on to the pane. The widget has no rules of its
# own on the answer of the pane (`read_gesture` below).
function _read_rows_pane(p, recursion, change::Intent, iomap::WidgetRowsPaneIoMap; finish = identity)
    pane = iomap.pane
    gesture = change.gesture
    if change.operation === nothing && gesture isa Union{DragMove,DragEnd,DragCancel}
        scroll = get_content_iomap(pane)
        (scroll isa WidgetScrollPaneToGraphicsCanvasIoMap && _find_dragged_pane_bar(scroll) !== nothing) ||
            return Intent(gesture, nothing)
    end
    dx, dy = iomap.place
    read_child_intent(p, recursion, change, iomap, pane; read_child = function (_, r, c, child)
        inner = read_routed_child_in_frame(r, c, child; move_in = (x, y) -> (x - dx, y - dy),
                                           move_out = (x, y) -> (x + dx, y + dy))
        answer = inner.operation isa Operation ? finish(_retarget_op(p, iomap, inner.operation)) : nothing
        Intent(c.gesture, answer, c.description, c.domain)
    end)
end

# A path of the pane of the rows of `w` as a path of `w`: the content of the pane
# is `w`, a bar is a field of both, and the pane itself is `w`.
function _strip_rows_pane_path(w, reference)
    path = strip_reference_types(reference)
    path isa ConcreteReference || return annotate_reference_types(w, EmptyReference())
    head = path.head
    head isa FieldReferenceStep || return nothing
    head.name == "content" && return annotate_reference_types(w, path.tail)
    head.name in _PANE_BAR_FIELDS && return annotate_reference_types(w, path)
    nothing
end

# A point of the widget maps through its pane; a path from the answer of the pane
# loses the step `content`.
function _map_rows_pane_backward(iomap::WidgetRowsPaneIoMap, reference)
    reference === nothing && return nothing
    point = find_reference_point(reference)
    if point !== nothing
        _is_point_on_canvas(iomap.output, point) || return nothing
        pane = iomap.pane
        dx, dy = iomap.place
        reference = map_reference_backward(get_iomap_projection(pane), pane,
                                           PointReferenceStep(point.x - dx, point.y - dy))
        reference === nothing && return nothing
    end
    _strip_rows_pane_path(iomap.input, reference)
end

# A part of the widget maps through its pane, the last element of its canvas: a
# bar by its field, and any other part as a part of the content of the pane.
function _map_rows_pane_forward(iomap::WidgetRowsPaneIoMap, reference)
    reference isa Reference || return nothing
    path = strip_reference_types(reference)
    path isa ConcreteReference || return _map_self_forward(path)
    inner = path.head isa FieldReferenceStep && path.head.name in _PANE_BAR_FIELDS ? path :
            ConcreteReference(FieldReferenceStep("content"), path)
    pane = iomap.pane
    image = map_reference_forward(get_iomap_projection(pane), pane, inner)
    image === nothing && return nothing
    k = length(unwrap_cell(getfield(unwrap_cell(get_iomap_output(iomap)), :elements)))
    ConcreteReference(FieldReferenceStep("elements"), ConcreteReference(RangeReferenceStep(k - 1, k),
        ConcreteReference(FieldReferenceStep("elements"), ConcreteReference(RangeReferenceStep(0, 1), image))))
end

# ── WidgetList (Stage 6) ──────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetListToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText
    row_selected_color::StyleColor      # the band of the selected row
    layer_hovered_color::StyleColor     # over a hovered row, behind the band
    row_padding::Inset                  # a row's own text padding
    corner_radius::Int
end

WidgetListToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                           margin = inset_default,
                           border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                           padding = inset_default,
                           margin_color = color_transparent,
                           border_color = _themed(StyleColor, theme, t -> t.border),
                           padding_color = _themed(StyleColor, theme, t -> t.background),
                           content_color = _themed(StyleColor, theme, t -> t.background),
                           label_text = _themed(StyleText, theme, _get_body_text),
                           row_selected_color = _make_selected_row_color(graphics_theme),
                           layer_hovered_color = _themed(StyleColor, theme, _get_hover_layer),
                           row_padding = _themed(Inset, theme, t -> t.control_padding),
                           corner_radius = _themed(Int, theme, t -> t.radius)) =
    WidgetListToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                               content_color, label_text, row_selected_color, layer_hovered_color,
                               row_padding, corner_radius)

# @iomap so the reader reads row_height/control_width transparently (extent shared
# from the build cell); PAR-STABLE-IOMAP-IDENTITY.
@iomap struct WidgetListToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    row_height::Any
    control_width::Any
    rows::Any
    bare::Bool       # the rows of a list that scrolls itself, with no box
    box::Any
    drawn::Any       # the line of the text of each row that is a plain value
end

function print_document(p::WidgetListToGraphicsCanvas, recursion, w::WidgetList,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    _scrolls_rows_itself(w, ctx) && return _print_rows_pane(p, recursion, w, ctx)
    bare = _is_printed_as_rows(w, ctx)
    position = w.position::Point2D
    geometry = _make_rows_box_geometry_cell(p, w, ctx)
    build = Cell(@computation begin
        row_left, row_right = _get_row_side_padding(p.row_padding, w, ctx)
        row_pad_y = Int(p.row_padding.top[])
        items = collect(w.items)
        n = length(items)
        box = geometry[]
        colors = _get_box_colors(p, w)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        label = _get_state_text(p, w, :label)
        _, th = _text_size(p.measure, label.font, "M")
        row_height = th + 2row_pad_y
        intrinsic = 0
        for it in items
            tw, _ = _text_size(p.measure, label.font, string(it))
            intrinsic = max(intrinsic, row_left + tw + row_right)
        end
        outer_width = _resolve_width(ctx, _sc(Int(w.width)), intrinsic + inset_width)
        outer_height = _resolve_height(ctx, 0, max(row_height, n * row_height) + inset_height)
        content_width, content_height = outer_width - inset_width, outer_height - inset_height
        radius = p.corner_radius
        sel = get_widget_list_selected(w)
        enabled = !(w.enabled === false)
        lit_row = enabled ? _widget_element_selected(get_mouse_target(w), "items") : 0
        row_selected_color = _get_state_color(p, w, :row; state = :selected)
        elements = Any[]
        bare || _push_box_parts!(elements, box, colors, content_width, content_height; radius)
        # Each row is a canvas of its own, which holds the row's tint, its band
        # and its text, so a row is a node that a reference reaches. The text of
        # an item that is a plain value records its line, as the part `items[i]`.
        rows = Any[]
        drawn = DrawnTextLine[]
        for (i, it) in enumerate(items)
            row = Any[]
            # The light of the row under the pointer sits UNDER the selection band,
            # so the pointer on the selected row does not repaint it — the same
            # tint that the tree and the table use.
            if i == lit_row && i != sel
                _push_state_layer!(row, p.layer_hovered_color, 0, 0, content_width, row_height)
            end
            if i == sel
                _push_panel!(row, 0, 0, content_width, row_height; fill = row_selected_color)
            end
            _push_text!(row, p.measure, label.font, string(it), row_left, row_pad_y, label.color)
            _is_drawn_value(it) && push!(drawn, DrawnTextLine(last(row), make_widget_list_selection(i), 0))
            push!(rows, GraphicsCanvas(row; x = content_x, y = content_y + (i - 1) * row_height,
                                       w = content_width, h = row_height))
        end
        first_row = length(elements) + 1
        append!(elements, rows)
        # A list with no pane cuts its rows at its box, as a pane does.
        bare || _cut_content_at_box!(elements, first_row, box, outer_width, outer_height, intrinsic,
                                     n * row_height)
        (width=outer_width, height=outer_height, row_height=row_height, elements=elements, rows=rows,
         drawn=drawn)
    end)
    # The rows that a pane of the list shows stand at the origin of the pane; the
    # position of the list places the canvas of the pane (`_print_rows_pane`).
    canvas = _make_drawn_text_canvas((bare ? (0, 0) : _origin(position))..., build, w, p.measure,
                                     p.row_selected_color)
    WidgetListToGraphicsCanvasIoMap(p, w, canvas,
        Cell(@computation build[].row_height), Cell(@computation build[].width),
        Cell(@computation build[].rows), bare, geometry, Cell(@computation build[].drawn))
end

# `items[k]` is the canvas of row `k`, found by identity among the list's
# elements, after the parts of the box.
function map_reference_forward(::WidgetListToGraphicsCanvas, iomap::WidgetListToGraphicsCanvasIoMap, reference)
    reference isa Reference || return nothing
    reference = strip_reference_types(reference)
    reference isa ConcreteReference || return _map_self_forward(reference)
    # A caret or a range in the text of a row is drawn on its line.
    place = map_drawn_caret_forward(iomap.drawn, iomap.output, reference)
    place === nothing || return place
    head = reference.head
    (head isa FieldReferenceStep && head.name == "items") || return nothing
    rest = reference.tail
    (rest isa ConcreteReference && rest.head isa RangeReferenceStep && rest.tail isa EmptyReference) ||
        return nothing
    rows = unwrap_cell(iomap.rows)
    k = rest.head.start + 1
    1 <= k <= length(rows) || return nothing
    find_node_reference(iomap.output, rows[k]; depth = 1)
end
map_reference_forward(::WidgetListToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
# A point on a row, on its text too, is that item, the reference that a click
# there selects. A place of the characters of a row is that place in its item.
function map_reference_backward(p::WidgetListToGraphicsCanvas, iomap, reference)
    iomap isa WidgetListToGraphicsCanvasIoMap || return nothing
    point = find_reference_point(reference)
    point === nothing && return reference === nothing ? nothing :
                                map_drawn_place_backward(iomap.drawn, iomap.output, reference)
    _is_point_on_canvas(iomap.output, point) || return nothing
    row = _find_list_row_at(p, iomap, point.y)
    row == 0 ? nothing : make_widget_list_selection(row)
end

# The row of the list at `y` of its canvas, from the first row down; `0` when no
# row is there.
function _find_list_row_at(p::WidgetListToGraphicsCanvas, iomap::WidgetListToGraphicsCanvasIoMap,
                           y::Int)
    w = iomap.input
    n = length(collect(w.items))
    _, content_y = _get_content_offset(_get_box_geometry(iomap))
    r = (y - content_y) ÷ iomap.row_height + 1
    (1 <= r <= n) ? r : 0
end

read_gesture(::WidgetListToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetListToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing
read_intent(p::WidgetListToGraphicsCanvas, recursion, change::Intent, iomap::WidgetRowsPaneIoMap) =
    _read_rows_pane(p, recursion, change, iomap)
read_gesture(::WidgetListToGraphicsCanvas, ::WidgetRowsPaneIoMap, evt; answer = nothing) = nothing
map_reference_backward(::WidgetListToGraphicsCanvas, iomap::WidgetRowsPaneIoMap, reference) =
    _map_rows_pane_backward(iomap, reference)
map_reference_forward(::WidgetListToGraphicsCanvas, iomap::WidgetRowsPaneIoMap, reference) =
    _map_rows_pane_forward(iomap, reference)
function read_gesture(p::WidgetListToGraphicsCanvas, iomap::WidgetListToGraphicsCanvasIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    (w.enabled === false) && return nothing
    # A plain click on a row chooses it, on its text too. The text of a row reads
    # like the text of a control: only a press with Alt puts the caret there, an
    # Alt+double click selects it, and a drag and a key go on from that caret.
    if evt isa Union{MouseDown, MouseClick, DragMove, DragEnd, KeyDown, KeyPress}
        text = _read_control_text(p, iomap, evt)
        text === nothing || return text
    end
    n = length(collect(w.items))
    n == 0 && return nothing
    sel = get_widget_list_selected(w)
    # Selection is a selection: like every other widget, the reader reports it as
    # a ReplaceSelectionOperation carrying a reference (`items[i-1:i]`), not as a
    # write to a private index field. That is what lets an enclosing projection
    # map the reference into its own domain (and map it back when printing).
    pick(r) = ReplaceSelectionOperation(make_widget_list_selection(r))
    row_at(yy) = _find_list_row_at(p, iomap, yy)
    click_row(yy) = (r = row_at(yy); r == 0 ? nothing : pick(r))
    @gesture_case evt begin
        MouseClick(button, x, y) => button === :left ? click_row(y) : nothing
        when(KeyDown(k), _is_plain_key(evt, :down)) => pick(sel == 0 ? 1 : min(sel + 1, n))
        when(KeyDown(k), _is_plain_key(evt, :up))   => pick(sel <= 1 ? 1 : sel - 1)
        _ => nothing
    end
end

# ── WidgetTextarea ──────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetTextareaToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    padding_disabled_color::StyleColor
    content_disabled_color::StyleColor
    label_text::StyleText            # content font + color
    label_disabled_text::StyleText
    focus_ring_stroke::StyleStroke      # focus ring when selected
    corner_radius::Int
    lines_per_notch::Int                # lines that one notch of the wheel scrolls
    wheel_growth::Float64               # factor of each fast notch of a run of the wheel
end

WidgetTextareaToGraphicsCanvas(theme; measure,
                               margin = inset_default,
                               border = _themed(Inset, theme, t -> _make_uniform_inset(t.border_width)),
                               padding = _themed(Inset, theme, t -> t.control_padding),
                               margin_color = color_transparent,
                               border_color = _themed(StyleColor, theme, t -> t.input),
                               padding_color = _themed(StyleColor, theme, t -> t.background),
                               content_color = _themed(StyleColor, theme, t -> t.background),
                               padding_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                               content_disabled_color = _themed(StyleColor, theme, t -> t.muted),
                               label_text = _themed(StyleText, theme, _get_body_text),
                               label_disabled_text =
                                   _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                               focus_ring_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.ring, t.ring_width)),
                               corner_radius = _themed(Int, theme, t -> t.radius),
                               lines_per_notch = 3, wheel_growth = 1.25) =
    WidgetTextareaToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                   padding_color, content_color, padding_disabled_color,
                                   content_disabled_color, label_text, label_disabled_text,
                                   focus_ring_stroke, corner_radius, lines_per_notch, Float64(wheel_growth))

# IoMap for a WidgetTextarea. The text domain draws and edits the content, as it
# does for a `WidgetText`: a Document content, typically a `TextBlock`, is
# recursed through the chain, and a plain value is drawn through a text view of
# its string. PAR-STABLE-IOMAP-IDENTITY.
@iomap struct WidgetTextareaToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    content_iomap::Any
    box::Any
    scroll::Any        # the scroll of a text that the box cuts: `(offset, room, view)`, each `(x, y)`
end

function print_document(p::WidgetTextareaToGraphicsCanvas, recursion, w::WidgetTextarea,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    state = w.enabled === false ? :disabled : nothing
    # A Document content is recursed through the outer projection chain, which
    # gives it to TextToGraphics; a plain value is drawn through a text view of
    # its string, in the muted color while the area is disabled. The box grows
    # with the text.
    content_ctx = _get_inner_content_context(geometry, ctx)
    content_iomap = if w.content isa Document
        make_reconciled_child_iomap_cell(() -> w.content, c -> print_child(recursion, c, content_ctx))
    else
        _print_plain_text_view(p, recursion, w, _get_state_text(p, w, :label; state), content_ctx)
    end
    build = Cell(@computation begin
        enabled = !(w.enabled === false)
        box = geometry[]
        colors = _get_box_colors(p, w; state)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        label = _get_state_text(p, w, :label; state)
        inner = content_iomap[].output::GraphicsCanvas
        _, line_height = _text_size(p.measure, label.font, "M")
        text_height = max(Int(inner.h[]), line_height)
        # `rows` is the authored height: the area is that many lines tall and cuts
        # the other lines. An authored extent does not hold the space around the
        # box, which `_resolve_size` adds.
        authored_height = Int(w.rows) > 0 ?
            Int(w.rows) * line_height + inset_height - _get_space_total(box)[2] : 0
        outer_height = _resolve_height(ctx, authored_height, text_height + inset_height)
        outer_width = _resolve_width(ctx, _sc(Int(w.width)), Int(inner.w[]) + inset_width)
        radius = p.corner_radius
        elements = Any[]
        _push_box_parts!(elements, box, colors, outer_width - inset_width, outer_height - inset_height;
                         radius)
        # A press anywhere in the box of an area that takes edits puts the caret,
        # and a press on a disabled area does nothing, also over its text.
        margin_rect = _get_part_rect(box, :margin, outer_width, outer_height)
        enabled && push!(elements, GraphicsPointerShape(margin_rect..., :ibeam))
        first_content = length(elements) + 1
        push!(elements, _make_canvas(content_x, content_y, Any[inner]))
        # A text larger than the box scrolls in it, so the caret stays in view. A
        # text that fits reads no selection, so a caret move builds no area.
        view_w, view_h = outer_width - inset_width, outer_height - inset_height
        scroll = Int(inner.w[]) <= view_w && text_height <= view_h ? _make_fitting_text_scroll(view_w, view_h) :
            _compute_text_scroll(w, () -> _find_content_selection_box(w, nothing, content_iomap[], inner),
                                 Int(inner.w[]), text_height, view_w, view_h)
        _cut_content_at_box!(elements, first_content, box, outer_width, outer_height, Int(inner.w[]), text_height;
                             scroll = scroll.offset)
        enabled || push!(elements, GraphicsPointerShape(margin_rect..., :arrow))
        _push_focus_ring!(elements, w, box, outer_width, outer_height, p.focus_ring_stroke, radius)
        (width=outer_width, height=outer_height, elements=elements, scroll=scroll)
    end)
    WidgetTextareaToGraphicsCanvasIoMap(p, w, _reactive_canvas_cell(_origin(position)..., build),
                                        content_iomap, geometry, Cell(@computation build[].scroll))
end

map_reference_forward(::WidgetTextareaToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
map_reference_backward(::WidgetTextareaToGraphicsCanvas, iomap, reference) = nothing

# Re-root a reference of the Text domain under `.content`, as `WidgetText` does.
# A reference of the text view of a plain value is a range of `content` itself,
# and a point is on the content.
function map_reference_backward(::WidgetTextareaToGraphicsCanvas, iomap::WidgetTextareaToGraphicsCanvasIoMap, reference)
    reference === nothing && return nothing
    point = find_reference_point(reference)
    point === nothing || return _map_text_point(point)
    w = iomap.input
    w.content isa Document || return _map_plain_text_reference(_get_plain_text_view(iomap), reference)
    ConcreteReference(FieldReferenceStep("content"), reference)
end

# Invisible text area (the printer returned a bare empty canvas): inert.
read_gesture(::WidgetTextareaToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetTextareaToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# The Text domain edits the content, as it edits the content of a `WidgetText`;
# a plain Return breaks the line there.
function read_intent(p::WidgetTextareaToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetTextareaToGraphicsCanvasIoMap)
    original = change
    change = _drop_text_widget_route(change)
    change === nothing && return Intent(original.gesture, nothing)
    gesture = change.gesture
    evt = change.operation === nothing ? gesture : change.operation
    _outside_widget(iomap, evt) && return Intent(gesture, nothing)
    # A turn of the wheel is no edit, so a disabled area scrolls too.
    evt isa MouseScroll &&
        return Intent(gesture, _read_text_wheel(p, iomap, evt, _get_state_text(p, iomap.input, :label).font))
    iomap.input.enabled === false && return Intent(gesture, nothing)
    left, top = _get_content_offset(_get_box_geometry(iomap))
    scroll = iomap.scroll
    read_child_intent(p, recursion, change, iomap, iomap.content_iomap;
                      read_child = (_, r, c, _) -> _read_text_content_change(p, r, c, iomap,
                          left - scroll.offset[1], top - scroll.offset[2],
                          operation -> _keep_text_scroll(iomap.input, scroll, operation, evt)))
end

# A text area has no rules of its own on the answer of its content.
read_gesture(::WidgetTextareaToGraphicsCanvas, ::WidgetTextareaToGraphicsCanvasIoMap, evt; answer = nothing) =
    nothing

# ── WidgetAccordion ─────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetAccordionToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    title_text::StyleText        # bold title
    body_text::StyleText          # muted body
    divider_stroke::StyleStroke   # hairline between items
    chevron_color::StyleColor     # the mark that opens a section
    item_padding::Inset           # a row's own horizontal + vertical padding
    gap::Int                      # space before the trailing chevron
    body_gap::Int                 # gap above the expanded body
    chevron_size::Int
    selected_color::StyleColor    # the band of a title or a body selected as a whole
end

WidgetAccordionToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                                margin = inset_default, border = inset_default, padding = inset_default,
                                margin_color = color_transparent, border_color = color_transparent,
                                padding_color = color_transparent, content_color = color_transparent,
                                title_text = _themed(StyleText, theme, _get_strong_text),
                                body_text = _themed(StyleText, theme, _get_quiet_text),
                                divider_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.border, t.border_width)),
                                chevron_color = _themed(StyleColor, theme, t -> t.muted_foreground),
                                item_padding = _themed(Inset, theme, t -> t.control_padding),
                                gap = _themed(Int, theme, t -> t.line_gap),
                                body_gap = _themed(Int, theme, t -> t.accordion_body_gap),
                                chevron_size = _themed(Int, theme, t -> t.chevron),
                                selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetAccordionToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                    padding_color, content_color, title_text, body_text, divider_stroke,
                                    chevron_color, item_padding, gap, body_gap, chevron_size, selected_color)

# The header row of each item, so a press is answered by the header it landed in,
# and the place of the open body when it is a document, so a press on the body
# goes to it. The printer derives both in the build that draws the rows, and the
# reader reads them from here. PAR-STABLE-IOMAP-IDENTITY.
@iomap struct WidgetAccordionToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    header_bounds::Any
    body_entry::Any
    headers::Any
    box::Any
    drawn::Any        # the lines of the titles and the open body that are plain values
end

# The part of item `i` that a title or a body is: `items[i].title` or `items[i].body`.
_get_accordion_part(i::Int, field::String) =
    ConcreteReference(FieldReferenceStep("items"),
                      ConcreteReference(RangeReferenceStep(i - 1, i),
                                        ConcreteReference(FieldReferenceStep(field), EmptyReference())))

# What a route reaches through this container: see `_collect_child_iomaps`.
ProjectionModule.get_child_iomaps(iomap::WidgetAccordionToGraphicsCanvasIoMap) =
    _collect_child_iomaps(iomap.body_entry)

# The body of the open item, or `nothing` when no item is open.
function _get_open_accordion_body(w::WidgetAccordion)
    expanded = Int(w.expanded)
    items = w.items
    (1 <= expanded <= length(items)) ? items[expanded].body : nothing
end

# What the accordion of shape `box` offers a title or a body: the width inside its
# box and the padding of a row when it has a width, and no height, because the
# accordion is as tall as its rows.
function _get_accordion_item_context(p::WidgetAccordionToGraphicsCanvas, w::WidgetAccordion,
                                     box::BoxGeometry, ctx)
    ctx === nothing && return ctx
    inset_width, _ = _get_inset_total(box)
    padding = inset_width + 2 * Int(p.item_padding.left[])
    # An authored width does not hold the space around the box, and `padding` does.
    authored = _sc(Int(w.width))
    inner_ctx = authored > 0 ?
                with_exact_size(ctx; width = Cell(Int32(max(0, authored + _get_space_total(box)[1] - padding)))) :
                with_inner_size(ctx; width = padding)
    with_free_axis(inner_ctx, :y)
end

function print_document(p::WidgetAccordionToGraphicsCanvas, recursion, w::WidgetAccordion,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    # A title or a body that is a document is drawn through the recursion, as a
    # card draws its content. Each title is printed once, and the body only
    # while its item is open.
    item_ctx = _get_accordion_item_context(p, w, geometry[], ctx)
    title_iomaps = make_reconciled_child_iomaps_cell(
        () -> Any[item.title for item in w.items],
        (_, title) -> title isa Document ? print_child(recursion, title, item_ctx) : nothing)
    body_iomap = make_reconciled_child_iomap_cell(() -> _get_open_accordion_body(w),
        body -> body isa Document ? print_child(recursion, body, item_ctx) : nothing)
    build = Cell(@computation begin
        expanded = Int(w.expanded)
        box = geometry[]
        colors = _get_box_colors(p, w)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        item_padding_x = Int(p.item_padding.left[])
        item_padding_y = Int(p.item_padding.top[])
        chevron_size = p.chevron_size
        title_style = _get_state_text(p, w, :title)
        body_style  = _get_state_text(p, w, :body)
        chevron_color = _get_state_color(p, w, :chevron)
        divider_stroke = _get_state_stroke(p, w, :divider)
        titles = title_iomaps[]
        body_document = body_iomap[]
        # The size of a title or a body: a document draws its own canvas, and a
        # plain value is drawn as its string.
        size_of(iomap, value, font) = iomap === nothing ?
            _text_size(p.measure, font, string(value)) :
            (Int(iomap.output.w[]), Int(iomap.output.h[]))
        # Size to content: widest title (leaving room for the trailing chevron) and
        # the widest visible (expanded) body. The authored width is the minimum.
        title_min = 0; body_min = 0
        for (i, item) in enumerate(w.items)
            title_min = max(title_min, size_of(titles[i], item.title, title_style.font)[1])
            if i == expanded && item.body !== nothing
                body_min = max(body_min, size_of(body_document, item.body, body_style.font)[1])
            end
        end
        item_content_min = max(2item_padding_x + title_min + p.gap + 2chevron_size,
                               2item_padding_x + body_min)
        outer_width = _resolve_width(ctx, _sc(Int(w.width)), item_content_min + inset_width)
        content_width = outer_width - inset_width
        # The rows are laid out first, because the box behind them is painted at
        # the resolved content height, and `_push_box_parts!` must see that final
        # size before the row elements that draw over it.
        row_elements = Any[]
        header_bounds = Tuple{Int,Int}[]
        # Each header is a canvas of its own, which holds the title and the
        # chevron of its item, so a header is a node that a reference reaches.
        headers = Any[]
        body_entry = nothing
        # A title or a body that is a plain value records the line that it draws,
        # so its text takes the caret as the text of a label does.
        drawn = DrawnTextLine[]
        y = 0
        divider_width = max(1, Int(divider_stroke.width))
        for (i, item) in enumerate(w.items)
            _, title_height = size_of(titles[i], item.title, title_style.font)
            row_height = title_height + 2item_padding_y
            header_elements = Any[]
            if titles[i] === nothing
                _push_text!(header_elements, p.measure, title_style.font, string(item.title),
                           item_padding_x, item_padding_y, title_style.color)
                _is_drawn_value(item.title) &&
                    push!(drawn, DrawnTextLine(last(header_elements), _get_accordion_part(i, "title"), 0))
            else
                push!(header_elements, _make_canvas(item_padding_x, item_padding_y, Any[titles[i].output]))
            end
            # A title is cut before the chevron.
            title_width = size_of(titles[i], item.title, title_style.font)[1]
            _cut_elements!(header_elements, 1, item_padding_x, item_padding_y,
                           max(0, content_width - 2item_padding_x - p.gap - 2chevron_size), title_height,
                           title_width, title_height)
            _push_chevron!(header_elements, p.measure, content_width - item_padding_x - chevron_size,
                           row_height ÷ 2, chevron_size, i == expanded ? :down : :right, chevron_color)
            header = GraphicsCanvas(header_elements; x = content_x, y = content_y + y,
                                    w = content_width, h = row_height)
            push!(row_elements, header)
            push!(headers, header)
            push!(header_bounds, (content_y + y, content_y + y + row_height))
            y += row_height
            if i == expanded && body_document !== nothing
                body_x = content_x + item_padding_x
                body_y = content_y + y + p.body_gap
                push!(row_elements, _make_canvas(body_x, body_y, Any[body_document.output]))
                body_entry = (body_x, body_y, i, body_document)
                y += p.body_gap + Int(body_document.output.h[]) + item_padding_y
            elseif i == expanded && item.body !== nothing && !isempty(string(item.body))
                body = string(item.body)
                _, body_height = _text_size(p.measure, body_style.font, body)
                _push_text!(row_elements, p.measure, body_style.font, body, content_x + item_padding_x,
                           content_y + y + p.body_gap, body_style.color)
                _is_drawn_value(item.body) &&
                    push!(drawn, DrawnTextLine(last(row_elements), _get_accordion_part(i, "body"), 0))
                y += body_height + item_padding_y
            end
            push!(row_elements, GraphicsLine(content_x, content_y + y, content_x + content_width,
                                             content_y + y; color = divider_stroke.color, width=divider_width))
        end
        outer_height = _resolve_height(ctx, 0, y + inset_height)
        elements = Any[]
        _push_box_parts!(elements, box, colors, content_width, outer_height - inset_height)
        first_row = length(elements) + 1
        append!(elements, row_elements)
        _cut_content_at_box!(elements, first_row, box, outer_width, outer_height, item_content_min, y)
        (width=outer_width, height=outer_height, elements=elements,
         header_bounds=header_bounds, body_entry=body_entry, headers=headers, drawn=drawn)
    end)
    WidgetAccordionToGraphicsCanvasIoMap(p, w, _make_drawn_text_canvas(_origin(position)..., build, w, p.measure,
                                                                       p.selected_color),
                                         Cell(@computation build[].header_bounds),
                                         Cell(@computation build[].body_entry),
                                         Cell(@computation build[].headers), geometry,
                                         Cell(@computation build[].drawn))
end

# `items[i]` is the canvas of the header of item `i`, found by identity among the
# accordion's elements, after the parts of the box.
function map_reference_forward(::WidgetAccordionToGraphicsCanvas, iomap::WidgetAccordionToGraphicsCanvasIoMap,
                               reference)
    reference isa Reference || return nothing
    reference = strip_reference_types(reference)
    reference isa ConcreteReference || return _map_self_forward(reference)
    # A caret or a range in a title or a body that the accordion drew is drawn on
    # its line, and the title or the body as a whole is the text of that line.
    drawn = iomap.drawn
    place = map_drawn_caret_forward(drawn, iomap.output, reference)
    place === nothing || return place
    line = findfirst(line -> strip_reference_types(line.part) == reference, drawn)
    line === nothing || return _find_element_path(iomap.output, drawn[line].text)
    head = reference.head
    (head isa FieldReferenceStep && head.name == "items") || return nothing
    rest = reference.tail
    (rest isa ConcreteReference && rest.head isa RangeReferenceStep && rest.tail isa EmptyReference) ||
        return nothing
    headers = unwrap_cell(iomap.headers)
    i = rest.head.start + 1
    1 <= i <= length(headers) || return nothing
    find_node_reference(iomap.output, headers[i]; depth = 1)
end

map_reference_forward(::WidgetAccordionToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
# A point on a header maps to its item, because the header is a control, and a
# point on the open body on into the body, `items[i].body`, with the point in the
# body's frame; a point on a body that the accordion drew as a text is the caret
# there. A place of the characters of a line that it drew is that place in its part.
function map_reference_backward(p::WidgetAccordionToGraphicsCanvas, iomap, reference)
    iomap isa WidgetAccordionToGraphicsCanvasIoMap || return nothing
    point = find_reference_point(reference)
    point === nothing && return reference === nothing ? nothing :
                                map_drawn_place_backward(iomap.drawn, iomap.output, reference)
    _is_point_on_canvas(iomap.output, point) || return nothing
    item = _find_row_index(iomap.header_bounds, point.y)
    item === nothing ||
        return annotate_reference_types(iomap.input, ConcreteReference(FieldReferenceStep("items"),
                                        ConcreteReference(RangeReferenceStep(item - 1, item))))
    caret = find_drawn_caret(iomap.drawn, iomap.output, point.x, point.y)
    caret === nothing || return annotate_reference_types(iomap.input, caret)
    entry = iomap.body_entry
    entry === nothing && return nothing
    (_, _, index, body_iomap) = entry
    canvas = body_iomap.output
    canvas isa GraphicsCanvas || return nothing
    dx, dy = _get_accordion_body_offset(iomap, entry)
    lx, ly = point.x - dx, point.y - dy
    hit_element_at(canvas, lx, ly) === nothing && return nothing
    answer = map_reference_backward(get_iomap_projection(body_iomap), body_iomap,
                                    PointReferenceStep(lx, ly))
    annotate_reference_types(iomap.input,
        ConcreteReference(FieldReferenceStep("items"),
            ConcreteReference(RangeReferenceStep(index - 1, index),
                ConcreteReference(FieldReferenceStep("body"),
                                  answer === nothing ? EmptyReference() : answer))))
end

# How far the frame of the open body lies from the frame of the accordion.
function _get_accordion_body_offset(iomap::WidgetAccordionToGraphicsCanvasIoMap, entry)
    (x, y, _, body_iomap) = entry
    canvas = body_iomap.output
    (x + Int(canvas.x), y + Int(canvas.y))
end

# Invisible accordion (the printer returned a bare empty canvas): inert.
read_gesture(::WidgetAccordionToGraphicsCanvas, iomap::WidgetBoxIoMap, evt; answer = nothing) = nothing
map_operation_backward(::WidgetAccordionToGraphicsCanvas, iomap::WidgetBoxIoMap, operation) = nothing

# A left press on the header of an item opens that item, or closes it when it is
# the open one. `expanded` holds one index, so the accordion shows one item at a
# time, and opening one item closes the item that was open. A pointer event on an
# open body that is a document, where the body drew something, goes to that body,
# and so does a key or an operation while the selection of the accordion is inside
# the body. The answer of the body comes back rooted at `items[i].body`. A move goes
# to the body that the pointer leaves as well (`_read_accordion_move`). The header
# is a rule of the accordion (`read_gesture` below). A change with a route goes to
# the body, as by default.
function read_intent(p::WidgetAccordionToGraphicsCanvas, recursion, change::Intent,
                     iomap::WidgetAccordionToGraphicsCanvasIoMap)
    change.route === nothing || return read_routed_child(recursion, change, iomap)
    gesture = change.gesture
    pointer = change.operation === nothing && _positioned_event(gesture)
    pointer && gesture isa MouseMove && return Intent(gesture, _read_accordion_move(iomap, gesture))
    pointer && _outside_widget(iomap, gesture) && return Intent(gesture, nothing)
    pointer && _is_accordion_header_gesture(iomap, gesture) &&
        return read_child_intent(p, recursion, change, iomap, nothing)
    entry = iomap.body_entry
    entry === nothing && return read_child_intent(p, recursion, change, iomap, nothing)
    (_, _, index, body) = entry
    steps = _get_accordion_body_steps(index)
    if pointer
        canvas = body.output
        dx, dy = _get_accordion_body_offset(iomap, entry)
        (canvas isa GraphicsCanvas && hit_element_at(canvas, gesture.x - dx, gesture.y - dy) !== nothing) ||
            return read_child_intent(p, recursion, change, iomap, nothing)
        return read_child_in_frame(p, recursion, change, iomap, body, steps;
                                   move_in = (x, y) -> (x - dx, y - dy), move_out = (x, y) -> (x + dx, y + dy))
    end
    _is_accordion_body_selected(iomap.input, index) || return read_child_intent(p, recursion, change, iomap, nothing)
    read_child_intent(p, recursion, change, iomap, body, steps)
end

# A left click on a header, and a dwell or a right click on it, are the header's.
_is_accordion_header_gesture(iomap, gesture) =
    (gesture isa MouseClick && gesture.button === :left || is_outward_gesture(gesture)) &&
    _find_row_index(iomap.header_bounds, gesture.y) !== nothing

# The rules of the header of an accordion. A click on a header opens or closes a
# section of the view: it is view state, so a history does not record it. A dwell or
# a right click on a header is read by its item and the documents around it: the
# accordion draws the header itself, so the backward map of the point names the item
# (`read_child_part_gesture`).
function read_gesture(p::WidgetAccordionToGraphicsCanvas, iomap::WidgetAccordionToGraphicsCanvasIoMap,
                      gesture; answer = nothing)
    if answer === nothing
        text = _read_accordion_text(p, iomap, gesture)
        text === nothing || return text
    end
    if answer === nothing && _is_accordion_header_gesture(iomap, gesture)
        if gesture isa MouseClick && gesture.button === :left
            w = iomap.input
            item = _find_row_index(iomap.header_bounds, gesture.y)
            return _write_view_state(w, "expanded", item == Int(w.expanded) ? 0 : item)
        end
        return read_child_part_gesture(iomap, gesture)
    end
    invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, gesture; answer)
end

_get_accordion_body_steps(index::Int) =
    (FieldReferenceStep("items"), RangeReferenceStep(index - 1, index), FieldReferenceStep("body"))

# A title or a body that the accordion drew as a text takes the caret as the text
# of a label does (`_read_drawn_text`). A header is a control: a click opens or
# closes its item, so only a press with Alt puts the caret into a title.
function _read_accordion_text(p::WidgetAccordionToGraphicsCanvas, iomap::WidgetAccordionToGraphicsCanvasIoMap,
                              gesture)
    selecting = is_selection_press(gesture) || gesture isa MouseDown && gesture.modifiers.alt
    on_header = _positioned_event(gesture) && _find_row_index(iomap.header_bounds, gesture.y) !== nothing
    on_header && !selecting && return nothing
    _read_drawn_text(p, iomap, gesture)
end

# A move of the pointer. The open body gets it first when the accordion's own
# mouse target is inside the body and the point is not. Then the part at the point
# answers: a header is the item `items[i]`, and the open body reads the move itself.
function _read_accordion_move(iomap::WidgetAccordionToGraphicsCanvasIoMap, evt::MouseMove)
    w = iomap.input
    entry = iomap.body_entry
    new_answer = nothing
    on_body = false
    if !_outside_widget(iomap, evt)
        item = _find_row_index(iomap.header_bounds, evt.y)
        if item !== nothing
            new_answer = ReplaceMouseTargetOperation(annotate_reference_types(w,
                ConcreteReference(FieldReferenceStep("items"),
                                  ConcreteReference(RangeReferenceStep(item - 1, item)))))
        elseif entry !== nothing
            (_, _, index, body_iomap) = entry
            canvas = body_iomap.output
            dx, dy = canvas isa GraphicsCanvas ? _get_accordion_body_offset(iomap, entry) : (0, 0)
            local_event = shift_event_position(evt, -dx, -dy)
            if canvas isa GraphicsCanvas &&
               hit_element_at(canvas, local_event.x, local_event.y) !== nothing
                on_body = true
                new_answer = reroot_operation(
                    shift_operation_position(read_child_move(body_iomap, local_event), dx, dy),
                    _get_accordion_body_steps(index))
            end
        end
        # A body that the accordion drew as a text names the caret under the pointer.
        if item === nothing && !on_body
            caret = find_drawn_caret(iomap.drawn, iomap.output, evt.x, evt.y)
            caret === nothing || (new_answer = ReplaceMouseTargetOperation(annotate_reference_types(w, caret)))
        end
    end
    (entry === nothing || on_body) && return new_answer
    (_, _, index, body_iomap) = entry
    _is_path_in_accordion_body(get_mouse_target(w), index) || return new_answer
    canvas = body_iomap.output
    dx, dy = canvas isa GraphicsCanvas ? _get_accordion_body_offset(iomap, entry) : (0, 0)
    old_answer = read_child_leave(body_iomap, evt, dx, dy)
    join_move_answers(reroot_operation(old_answer, _get_accordion_body_steps(index)), new_answer)
end

# Whether the selection of the accordion is inside the body of item `index`.
_is_accordion_body_selected(w::WidgetAccordion, index::Int) =
    _is_path_in_accordion_body(w.selection, index)

# Whether `path`, a path in an accordion, is inside the body of item `index`.
function _is_path_in_accordion_body(path, index::Int)
    path isa Reference || return false
    steps = get_reference_steps(strip_reference_types(path))
    length(steps) >= 3 &&
        steps[1] isa FieldReferenceStep && steps[1].name == "items" &&
        steps[2] isa RangeReferenceStep && steps[2].start == index - 1 &&
        steps[3] isa FieldReferenceStep && steps[3].name == "body"
end

# ── WidgetFactGroup ─────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetFactGroupToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    title_text::StyleText         # the line over the rows
    label_text::StyleText         # muted label column
    value_text::StyleText         # a string or a number
    title_gap::Int                # gap between the title and the first row
    column_gap::Int               # gap between the label column and the value column
    row_gap::Int
    selected_color::StyleColor    # the band of a text selected as a whole
end

WidgetFactGroupToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                                margin = inset_default, border = inset_default, padding = inset_default,
                                margin_color = color_transparent, border_color = color_transparent,
                                padding_color = color_transparent, content_color = color_transparent,
                                title_text = _themed(StyleText, theme, _get_title_text),
                                label_text = _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                                value_text = _themed(StyleText, theme, _get_body_text),
                                title_gap = _themed(Int, theme, t -> t.title_gap),
                                column_gap = _themed(Int, theme, t -> t.form_column_gap),
                                row_gap = _themed(Int, theme, t -> t.form_row_gap),
                                selected_color = _make_selected_row_color(graphics_theme)) =
    WidgetFactGroupToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color,
                                    padding_color, content_color, title_text, label_text, value_text,
                                    title_gap, column_gap, row_gap, selected_color)

# The fact `value` drawn as a string; a document is drawn through the recursion.
_format_fact_value(value) = value === nothing ? "" : string(value)

function print_document(p::WidgetFactGroupToGraphicsCanvas, recursion, w::WidgetFactGroup,
                        ctx::PrinterContext)
    w.visible == false && return WidgetChildrenIoMap(p, w, _empty_canvas(), Cell(Any[]), _NO_BOX_GEOMETRY)
    position = w.position::Point2D
    geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    # The label column is as wide as the widest label. The values are offered the
    # width that is left of the width that the group was offered, so a value that
    # is a document breaks or sizes itself to its own column.
    label_column = Cell(@computation begin
        font = _get_state_text(p, w, :label).font
        maximum((first(_text_size(p.measure, font, string(fact.label))) for fact in w.facts); init = 0)
    end)
    edge = ctx isa PrinterContext ? ctx.maximum_width : nothing
    value_edge = edge === nothing ? nothing :
                 Cell(@computation Int32(max(0, Int(edge[]) - _get_inset_total(geometry[])[1] -
                                                label_column[] - p.column_gap)))
    value_ctx = ctx isa PrinterContext ? with_bounded_size(ctx; width = value_edge, height = nothing) : ctx
    values = make_reconciled_child_iomaps_cell(
        () -> Any[fact.value for fact in w.facts],
        (_, value) -> value isa Document ? print_child(recursion, value, value_ctx) : nothing)
    build = Cell(@computation begin
        box = geometry[]
        colors = _get_box_colors(p, w)
        inset_width, inset_height = _get_inset_total(box)
        content_x, content_y = _get_content_offset(box)
        title = _get_state_text(p, w, :title)
        label = _get_state_text(p, w, :label)
        value = _get_state_text(p, w, :value)
        column = label_column[]
        value_x = content_x + column + p.column_gap
        bound = edge === nothing ? 0 : max(0, Int(edge[]) - inset_width - column - p.column_gap)
        elements = Any[]
        child_iomaps = Any[]
        row_bounds = Tuple{Int, Int}[]
        drawn = DrawnTextLine[]
        content_width = 0
        y = content_y
        if w.title !== nothing
            title_string = string(w.title)
            title_width, title_height = _text_size(p.measure, title.font, title_string)
            _push_text!(elements, p.measure, title.font, title_string, content_x, y, title.color)
            _is_drawn_value(w.title) && push!(drawn, DrawnTextLine(last(elements), _make_fact_group_title_part(), 0))
            content_width = title_width; y += title_height + p.title_gap
        end
        value_width = 0
        documents = values[]
        for (i, fact) in enumerate(w.facts)
            i > 1 && (y += p.row_gap)
            row_top = y
            label_string = string(fact.label)
            _, label_height = _text_size(p.measure, label.font, label_string)
            _push_text!(elements, p.measure, label.font, label_string, content_x, y, label.color)
            _is_drawn_value(fact.label) &&
                push!(drawn, DrawnTextLine(last(elements), _make_fact_part(i, "label"), 0))
            row_height = label_height
            if documents[i] === nothing
                text_width, text_height = _push_text_block!(elements, p.measure, value,
                                                            _format_fact_value(fact.value), value_x, y, bound;
                                                            part = _make_fact_part(i, "value"),
                                                            drawn = _is_drawn_value(fact.value) ? drawn : nothing)
                value_width = max(value_width, text_width); row_height = max(row_height, text_height)
            else
                canvas = documents[i].output
                push!(elements, _make_canvas(value_x, y, Any[canvas]))
                push!(child_iomaps, (value_x, y, documents[i]))
                value_width = max(value_width, Int(canvas.w[])); row_height = max(row_height, Int(canvas.h[]))
            end
            y += row_height
            push!(row_bounds, (row_top, y))
        end
        content_width = max(content_width, column + (value_width > 0 ? p.column_gap + value_width : 0))
        group_width = _resolve_width(ctx, 0, content_width + inset_width)
        group_height = _resolve_height(ctx, 0, y + _get_sides_outside(box, :content)[4])
        surface = Any[]
        _push_box_parts!(surface, box, colors, group_width - inset_width, group_height - inset_height)
        row_nodes = Any[_make_fact_row_node(p, w, i, content_x, top, group_width - inset_width, bottom - top)
                        for (i, (top, bottom)) in enumerate(row_bounds)]
        first_content = length(surface) + 1
        append!(surface, row_nodes)
        append!(surface, elements)
        _cut_content_at_box!(surface, first_content, box, group_width, group_height, content_width,
                             y - _get_content_offset(box)[2])
        (width = group_width, height = group_height, elements = surface, child_iomaps = child_iomaps,
         row_nodes = row_nodes, row_bounds = row_bounds, drawn = drawn)
    end)
    x, y = _origin(position)
    # The caret in a text of the group, which a plain click puts there, and the band
    # of a text selected as a whole, which an Alt+double click selects.
    canvas = GraphicsCanvas(Int32(x), Int32(y),
                            Cell(@computation Int32(build[].width)),
                            Cell(@computation Int32(build[].height)),
                            CellVector(@computation make_drawn_selection_elements(build[].elements, build[].drawn,
                                                                                  w.selection, p.selected_color)),
                            layout_none, true, Cell(nothing))
    WidgetFactGroupToGraphicsCanvasIoMap(p, w, canvas,
                                         Cell(@computation build[].child_iomaps),
                                         Cell(@computation build[].row_nodes),
                                         Cell(@computation build[].row_bounds), geometry,
                                         Cell(@computation build[].drawn))
end

_make_fact_group_title_part() = ConcreteReference(FieldReferenceStep("title"), EmptyReference())

# The path of the fact `i`, `facts[i]`.
_make_fact_reference(i::Int) =
    ConcreteReference(FieldReferenceStep("facts"), ConcreteReference(RangeReferenceStep(i - 1, i), EmptyReference()))

# The path of the field `name`, `label` or `value`, of the fact `i`: `facts[i].name`.
_make_fact_part(i::Int, name::AbstractString) =
    concat_references(_make_fact_reference(i), ConcreteReference(FieldReferenceStep(name), EmptyReference()))

# The node that covers the row of the fact `i`: the band of a selected part while the
# selection names the fact as a whole, and no colour else. The colour is a cell of
# its own, so a move of the selection builds no group.
function _make_fact_row_node(p::WidgetFactGroupToGraphicsCanvas, w::WidgetFactGroup, i::Int, x, y, width, height)
    node = GraphicsRect(x, y, width, height; color = color_transparent, radius = 0)
    fact = _make_fact_reference(i)
    selected = p.selected_color
    set_cell_computation!(getfield(node, :color), () -> begin
        selection = w.selection
        selection isa Reference && strip_reference_types(selection) == fact ? selected : color_transparent
    end)
    node
end

# `facts[i]` is the node that covers the row of fact `i`; a caret or a range in a
# text of the group is drawn on its line; a part inside the value of a fact is
# found through the child that draws it.
function map_reference_forward(::WidgetFactGroupToGraphicsCanvas, iomap::WidgetFactGroupToGraphicsCanvasIoMap,
                               reference)
    reference isa Reference || return nothing
    place = map_drawn_caret_forward(iomap.drawn, iomap.output, reference)
    place === nothing || return place
    stripped = strip_reference_types(reference)
    if stripped isa ConcreteReference && stripped.head isa FieldReferenceStep && stripped.head.name == "facts"
        rest = stripped.tail
        if rest isa ConcreteReference && rest.head isa RangeReferenceStep && rest.tail isa EmptyReference
            row_nodes = unwrap_cell(iomap.row_nodes)
            i = rest.head.start + 1
            1 <= i <= length(row_nodes) || return nothing
            return find_node_reference(iomap.output, row_nodes[i]; depth = 1)
        end
    end
    _map_child_forward(iomap, reference)
end
map_reference_forward(::WidgetFactGroupToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

# A place of characters of a text of the group is the caret or the range in its
# field. A point on the value of a fact that is a document maps into the document,
# a point on a text is the caret there, and any other point of a row maps to the
# fact, `facts[i]`.
function map_reference_backward(p::WidgetFactGroupToGraphicsCanvas, iomap, reference)
    iomap isa WidgetFactGroupToGraphicsCanvasIoMap || return nothing
    place = map_drawn_place_backward(iomap.drawn, iomap.output, reference)
    place === nothing || return place
    point = find_reference_point(reference)
    point === nothing && return nothing
    _is_point_on_canvas(iomap.output, point) || return nothing
    inside = _map_point_to_child(iomap.input, getfield(iomap, :child_iomaps)[]::Vector, point)
    inside === nothing || return inside
    caret = find_drawn_caret(iomap.drawn, iomap.output, point.x, point.y)
    caret === nothing || return annotate_reference_types(iomap.input, caret)
    fact = _find_fact_group_row(iomap, point.y)
    fact === nothing ? nothing : annotate_reference_types(iomap.input, fact)
end

# A fact group reads its values by the one reader of a container
# (`read_placed_children`), and the answer is rooted at `facts[i].value`. A move also
# names the caret under the pointer in a text that the group draws, a drag goes on in
# that text, and a pointer gesture off the group answers nothing. A dwell and a right
# click then read the stretch of the group. The texts that the group draws are rules
# of the group (`read_gesture` below).
function read_intent(p::WidgetFactGroupToGraphicsCanvas, recursion, change::Intent,
                     iomap::Union{WidgetChildrenIoMap, WidgetFactGroupToGraphicsCanvasIoMap})
    gesture = change.gesture
    w = iomap.input
    children = _get_entry_children(iomap, slot -> _get_fact_value_steps(w, slot))
    if change.route === nothing && change.operation === nothing
        gesture isa Union{DragMove, DragEnd} &&
            return Intent(gesture, read_drawn_text_pointer(_get_fact_group_lines(iomap), iomap.output, w, gesture))
        if gesture isa MouseMove
            answer = read_placed_children(p, recursion, change, iomap, children; annotate = false).operation
            caret = _outside_widget(iomap, gesture) ? nothing :
                    find_drawn_caret(_get_fact_group_lines(iomap), iomap.output, gesture.x, gesture.y)
            caret === nothing && return Intent(gesture, answer)
            return Intent(gesture, join_move_answers(answer, ReplaceMouseTargetOperation(annotate_reference_types(w, caret))))
        end
        _positioned_event(gesture) && _outside_widget(iomap, gesture) && return Intent(gesture, nothing)
    end
    read_placed_children(p, recursion, change, iomap, children; annotate = false)
end

# The steps `facts[i].value` to the child at `slot`: the group draws a value that is a
# document as a child, so its child at `slot` is the value of its fact at `slot` of
# the facts whose value is a document.
function _get_fact_value_steps(w, slot::Int)
    index = findall(fact -> fact.value isa Document, collect(w.facts))[slot]
    (FieldReferenceStep("facts"), RangeReferenceStep(index - 1, index), FieldReferenceStep("value"))
end

# The rules of the texts that a group draws, on what no value answered. A plain
# single click on a text of the group, the title, a label or a value that is a
# string, puts the caret at the character under the pointer, and a move names that
# caret. An Alt+click puts that caret there too, and an Alt+double click answers it,
# which the container makes the text as a whole; an Alt+double click on the rest of a
# row selects its fact. A plain double click, and a plain click on the rest of a row,
# are left to the widget around the group. A press on such a text starts the drag of
# a range, a click with Shift moves the moving end there, and a key moves the caret
# or the range, read-only, as in the text of a label.
function read_gesture(p::WidgetFactGroupToGraphicsCanvas,
                      iomap::Union{WidgetChildrenIoMap, WidgetFactGroupToGraphicsCanvasIoMap}, gesture;
                      answer = nothing)
    _is_tab_press(gesture) &&
        return read_placed_tab(p, iomap, gesture, answer,
                               _get_entry_children(iomap, slot -> _get_fact_value_steps(iomap.input, slot));
                               annotate = false)
    (answer === nothing && !is_outward_gesture(gesture)) ||
        return invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, gesture; answer)
    w = iomap.input
    drawn = _get_fact_group_lines(iomap)
    key = read_drawn_text_key(drawn, w, gesture)
    key === nothing || return key
    gesture isa MouseDown && return read_drawn_text_pointer(drawn, iomap.output, w, gesture)
    gesture isa MouseClick || return nothing
    whole = is_whole_selection_press(gesture)
    plain = gesture.button === :left && gesture.count == 1 &&
            (gesture.modifiers == ModifierKeys() || gesture.modifiers == ModifierKeys(shift = true))
    (plain || is_selection_press(gesture)) || return nothing
    path = find_drawn_click_selection(drawn, iomap.output, w, gesture)
    path === nothing || return ReplaceSelectionOperation(path)
    whole || return nothing
    fact = _find_fact_group_row(iomap, gesture.y)
    fact === nothing ? nothing : ReplaceSelectionOperation(fact)
end

# The fact of the row that holds `y`, `facts[i]`, or `nothing`.
function _find_fact_group_row(iomap::WidgetFactGroupToGraphicsCanvasIoMap, y)
    fact = _find_row_index(unwrap_cell(iomap.row_bounds), y)
    fact === nothing ? nothing : _make_fact_reference(fact)
end
_find_fact_group_row(iomap, y) = nothing

# The lines of the texts that the group drew; none for a group that a projection
# prints as plain children.
_get_fact_group_lines(iomap::WidgetFactGroupToGraphicsCanvasIoMap) = iomap.drawn
_get_fact_group_lines(iomap) = _NO_DRAWN_TEXT_LINES

# ── WidgetTable ─────────────────────────────────────────────────────────────
#
# The single table abstraction. A table scrolls its own parts: the header row,
# the header column and the cells are each a `GridLayout` in a
# `WidgetScrollPane` of their own, and the corner between the two headers holds
# still. The table owns the one offset of the parts, `scroll_position`: the pane
# of the cells shares it, the pane of the header row reads its `x` and the pane
# of the header column its `y`. A table whose rows are a list is printed by
# `WidgetTableParts.jl`; this section prints a table whose rows are a vector.
#
# **The geometry.** The table keeps the geometry of its whole grid as if it were
# not scrolled, `WTGeometry`: the edge of every column and of every row, the
# header column and the header row first. Its readers work in these
# coordinates, and a point over a part that scrolls moves by the offset that
# the pane of the part draws with.
#
# **The graphics.** A layout positions and draws nothing, so the table draws the
# header bands, the bands of the hover and of the selection, and the rules,
# once, in the coordinates of the geometry. Every region shows them behind its
# pane, moved by its own offset and clipped to its box, so the band of a row
# runs across the header column and the cells, and the band of a column across
# the header row and the cells.
#
# **The widths and the heights.** The cells decide the width of every column
# and the height of every row. A column is at least as wide as its header, and
# a `Content` row at least as tall as its header, unless the header is offered
# the extent and wraps in it. The header row takes the widths as `Fixed`, and
# the header column the heights. A table with no rows has no cells to decide
# the widths, so its header row takes the policies of the columns.
#
# **Padding.** Every gap of a grid is "padding, rule, padding", and the pane of
# each part has the padding and the rule of its edges as its own padding. So
# the rules lie in the gaps and the paddings, and every cell is padded alike. By
# default every part of the box of the table is transparent and every inset is
# zero, so the box costs nothing.
#
# **Selection.** Field names `rows` / `columns` / `cells` / `column_headers` /
# `row_headers` are the public reference vocabulary: `rows[r]` a row,
# `columns[c]` a column, `cells[r][c]` a cell (`cells[c][r]` in a column-major
# table), and a header a part of its own. A whole-element selection
# is a path terminating at the element (`∅`); the table, the one place with the
# geometry, turns a 1-D handle into a 2-D band, and a header into its cell. An in-cell cursor (`cells[r][c].…`) descends into the
# cell's own sub-pipeline and is drawn there.

@projection UntrackedCell struct WidgetTableToGraphicsCanvas
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    divider_stroke::StyleStroke         # the outer frame and the grid lines
    header_row_color::StyleColor        # header strip background
    row_selected_color::StyleColor      # the band of the selected row, column or cell
    layer_hovered_color::StyleColor     # over a hovered row, column or cell, behind the band
    edge_hovered_stroke::StyleStroke    # over the right edge of a header that the pointer is on
    cell_mark_stroke::StyleStroke       # the frame of an open cell whose last commit failed
    cell_padding::Inset                 # inside a cell: top and bottom, left and right
    column_minimum_width::Int           # the least width of a column that takes a share of the width
    row_radius::Int                     # corner radius of the hover and the selection band
end

WidgetTableToGraphicsCanvas(theme; graphics_theme = nothing,
                            margin = inset_default, border = inset_default, padding = inset_default,
                            margin_color = color_transparent, border_color = color_transparent,
                            padding_color = color_transparent, content_color = color_transparent,
                            divider_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.border, t.border_width)),
                            header_row_color = _themed(StyleColor, theme, t -> t.muted),
                            row_selected_color = _make_selected_row_color(graphics_theme),
                            layer_hovered_color = _themed(StyleColor, theme, _get_hover_layer),
                            edge_hovered_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.ring, 3)),
                            cell_mark_stroke = _themed(StyleStroke, theme, t -> StyleStroke(t.destructive, 2)),
                            cell_padding = _themed(Inset, theme, t -> t.control_padding),
                            column_minimum_width = _themed(Int, theme, t -> t.table_column_minimum_width),
                            row_radius = _themed(Int, theme, t -> t.radius_small)) =
    WidgetTableToGraphicsCanvas(margin, border, padding, margin_color, border_color, padding_color,
                                content_color, divider_stroke, header_row_color, row_selected_color,
                                layer_hovered_color, edge_hovered_stroke, cell_mark_stroke, cell_padding,
                                column_minimum_width, row_radius)

# The geometry of a table as if it were not scrolled, in the coordinates of its
# content. `col_x` / `row_y` are the cumulative left/top edges, length
# grid_cols+1 / grid_rows+1, so that `col_x[gc+1]` is the right edge of grid
# column gc. Grid column 1 is the header column and grid row 1 the header row,
# when the table has them.
struct WTGeometry
    nrows::Int
    ncols::Int
    row_offset::Int          # 1 when a column-header strip occupies grid row 1
    col_offset::Int          # 1 when a row-header strip occupies grid column 1
    grid_rows::Int
    grid_cols::Int
    has_row_headers::Bool
    has_col_headers::Bool
    col_x::Vector{Int}
    row_y::Vector{Int}
    total_w::Int
    total_h::Int
    bw::Int                  # border / rule width
    pad_x::Int               # inner padding, left and right of a cell
    pad_y::Int               # inner padding, above and below a cell
    grid_off_x::Int          # from the rule left of a column to its cells (= bw + pad_x)
    grid_off_y::Int          # from the rule above a row to its cells (= bw + pad_y)
end

# IoMap: the panes of the parts, and the geometry that the readers work in (the
# table analog of TextToGraphics's char_to_coord).
@iomap struct WidgetTableToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    parts::Cell              # the panes of the parts and the regions that hold them
    geometry::Cell           # WTGeometry
    box::Any
end

_wt_has_col_headers(w::WidgetTable) = length(w.column_headers) > 0
_wt_has_row_headers(w::WidgetTable) = length(w.row_headers) > 0
_wt_empty_cell() = WidgetLabel("")

# The data of body column `c` of `w`, counted from the head column when the
# columns are a list, or `nothing` where the table holds none, so the defaults of
# the table hold.
function _get_table_column_data(w::WidgetTable, c::Int)
    columns = w.columns
    columns isa AbstractVector && return 1 <= c <= length(columns) ? columns[c] : nothing
    columns isa ListNode || return nothing
    node = _find_list_node(columns, c)
    node === nothing ? nothing : node.value
end

# The data of body row `r` of `w`, or `nothing` where the table holds none.
function _get_table_row_data(w::WidgetTable, r::Int)
    rows = w.rows
    (rows isa AbstractVector && 1 <= r <= length(rows)) ? rows[r] : nothing
end

# The cell policy of body column `c`: the column's own when it names one, else
# the table's.
function _wt_column_cell_policy(w::WidgetTable, c::Int)
    column = _get_table_column_data(w, c)
    policy = column === nothing ? nothing : column.cell_policy
    policy === nothing ? w.cell_policy : policy
end

# Where a cell sits in body column `c`: the column's own alignment, else the
# left.
function _wt_column_align(w::WidgetTable, c::Int)
    column = _get_table_column_data(w, c)
    align = column === nothing ? nothing : column.align
    align === nothing ? :left : Symbol(align)
end

# The policy of body row `r`: the row's own when it names one, else the table's.
function _wt_row_policy(w::WidgetTable, r::Int)
    row = _get_table_row_data(w, r)
    policy = row === nothing ? nothing : row.policy
    policy isa SizePolicy ? policy : w.row_policy
end

# Header `k` of a strip, or an empty cell where the strip has none.
function _wt_get_header(headers, k::Int)
    header = k <= length(headers) ? headers[k] : nothing
    header === nothing ? _wt_empty_cell() : header
end

# Whether the body of `w` holds columns of cells, `cells[c][r]`, and not rows.
_is_column_major(w::WidgetTable) = w.cell_order === :column_major

# Whether the body of `w` is a list in either direction, which the parts of a
# table draw one row at a time. `nothing` is a list with no rows, as in a grid,
# so a table whose list is empty at its print draws the rows that come later.
_is_listed_body(w::WidgetTable) =
    w.cells isa ListNode || w.cells === nothing ||
    (_is_column_major(w) && any(column -> column isa ListNode, w.cells))

# The cell in row `r` and column `c` of the body of `w`, in the order of the
# table, or an empty cell where the body has none.
function _wt_get_cell(w::WidgetTable, r::Int, c::Int)
    outer, inner = _is_column_major(w) ? (c, r) : (r, c)
    cells = w.cells
    line = outer <= length(cells) ? cells[outer] : nothing
    cell = (line !== nothing && inner <= length(line)) ? line[inner] : nothing
    cell === nothing ? _wt_empty_cell() : cell
end

# The count of the rows of a body that is a vector: its length, or in a
# column-major table the length of its longest column.
_count_body_rows(w::WidgetTable) =
    _is_column_major(w) ? maximum((length(column) for column in w.cells); init = 0) : length(w.cells)

# The height of what a part printed for one cell, or 0 for no cell.
_get_part_child_height(cim) =
    (cim !== nothing && cim.output isa GraphicsCanvas) ? Int(cim.output.h) : 0

# The policy of body row `r` of the cells: the table's, and at least as tall as
# the header of the row, `header`, when the row is its content.
function _wt_get_cells_row_policy(w::WidgetTable, r::Int, header)
    policy = _wt_row_policy(w, r)
    header === nothing && return policy
    (policy.min === nothing && policy.preferred === nothing &&
     (policy.weight === nothing || policy.weight == 0)) || return policy
    SizePolicy(_get_part_child_height(header), nothing, policy.max, policy.weight)
end

# ── The parts ────────────────────────────────────────────────────────────────

# The item of a part that sets the size of a column of the other part: the
# header of a column that is its content, which no width reaches.
_wt_is_content_column(policy::SizePolicy) =
    policy.preferred === nothing && (policy.weight === nothing || policy.weight == 0)

# Print the parts of a table whose rows are a vector: the header row, the header
# column and the cells, each a grid in a pane, and the regions that place the
# panes and show the graphics of the table behind them. `ctx` is the context of
# the content of the table.
function _print_eager_table_parts(p::WidgetTableToGraphicsCanvas, recursion, w::WidgetTable,
                                  box::BoxGeometry, ctx, graphics, pad_x::Int, pad_y::Int, bw::Int)
    n = something(get_widget_table_column_count(w), 0)
    m = _count_body_rows(w)
    hgap = 2 * pad_x + bw
    vgap = 2 * pad_y + bw
    content_x, content_y = _get_content_offset(box)
    aligns = Symbol[_wt_column_align(w, c) for c in 1:n]
    wraps = Bool[_wt_column_cell_policy(w, c) === :wrap for c in 1:n]
    offset = getfield(w, :scroll_position)
    # What the cells decide once they print: the width of every column, the
    # height of every row, and the widest cell of every column. And what the
    # headers decide once they print: the height of the header row and the
    # width of the header column.
    widths = Cell[Cell(0) for _ in 1:n]
    heights = Cell[Cell(0) for _ in 1:m]
    widest = Cell[Cell(0) for _ in 1:n]
    header_height = Cell(0)
    header_width = Cell(0)
    # The header row: `Fixed` widths from the cells, or the policies of the
    # columns when there are no cells. A header that is not offered its width
    # is measured, to be a floor for its column.
    column_header_pane = nothing
    if _wt_has_col_headers(w)
        master = m == 0
        policies = master ? Cell(Any[_get_table_column_policy(w, c) for c in 1:n]) :
                            Cell(@computation Any[Fixed(Int(widths[c][])) for c in 1:n])
        offers = Bool[(wraps[c] || _wt_is_weighted_column(_get_table_column_policy(w, c))) &&
                      (master || !_wt_is_content_column(_get_table_column_policy(w, c)))
                      for c in 1:n]
        grid = GridLayout(CellVector(Cell[Cell(_wt_get_header(w.column_headers, c)) for c in 1:n]),
                          Cell(n), Cell(:left), Cell(:top), Cell(hgap), Cell(vgap), Cell(aligns),
                          Cell(master ? w.column_policy : Fixed(0)), Cell(Content), policies,
                          Cell(Any[]), Cell(offers), Cell(Bool[]), Cell(Any[]), Cell(nothing))
        pane = _make_part_pane(grid, Cell(@computation Point2D(Int((offset[]::Point2D).x[]), 0)),
                               Inset(bw + pad_y, pad_y, bw + pad_x, bw + pad_x))
        column_header_pane = print_child(recursion, pane,
                                         with_free_axis(
                                             with_inner_size(ctx; width = header_width),
                                             :y))
    end
    # The header column: `Fixed` heights from the cells. A header is never
    # offered its height, so it is measured, to be a floor for its row.
    row_header_pane = nothing
    if _wt_has_row_headers(w)
        grid = GridLayout(CellVector(Cell[Cell(_wt_get_header(w.row_headers, r)) for r in 1:m]),
                          Cell(1), Cell(:left), Cell(:top), Cell(hgap), Cell(vgap), Cell(Symbol[]),
                          Cell(Content), Cell(Fixed(0)), Cell(Any[]),
                          Cell(@computation Any[Fixed(Int(heights[r][])) for r in 1:m]),
                          Cell(Bool[]), Cell(fill(false, m)), Cell(Any[]), Cell(nothing))
        pane = _make_part_pane(grid, Cell(@computation Point2D(0, Int((offset[]::Point2D).y[]))),
                               Inset(bw + pad_y, bw + pad_y, bw + pad_x, pad_x))
        row_header_pane = print_child(recursion, pane,
                                      with_free_axis(
                                          with_inner_size(ctx; height = header_height),
                                          :x))
    end
    # The cells, which decide the widths and the heights.
    get_column_header(c) = column_header_pane === nothing ? nothing :
                           _get_part_grid(column_header_pane).child_iomaps[c][3]
    get_row_header(r) = row_header_pane === nothing ? nothing :
                        _get_part_grid(row_header_pane).child_iomaps[r][3]
    column_policies = Cell(@computation Any[
        _get_cells_column_policy(w, c, get_column_header(c), p.column_minimum_width, widest[c]) for c in 1:n])
    row_policies = Cell(@computation Any[_wt_get_cells_row_policy(w, r, get_row_header(r)) for r in 1:m])
    grid = GridLayout(CellVector(Cell[Cell(_wt_get_cell(w, r, c)) for r in 1:m for c in 1:n]),
                      Cell(max(1, n)), Cell(:left), Cell(:top), Cell(hgap), Cell(vgap), Cell(aligns),
                      Cell(w.column_policy), Cell(w.row_policy), column_policies, row_policies,
                      Cell(wraps), Cell(Bool[]), Cell(Any[]), Cell(nothing))
    cells_pane = print_child(recursion,
                             _make_cells_pane(w, grid, offset, Inset(bw + pad_y, bw + pad_y, bw + pad_x, bw + pad_x)),
                             with_inner_size(ctx; width = header_width, height = header_height))
    cells = _get_part_grid(cells_pane)
    if m > 0
        for c in 1:n
            set_cell_computation!(widths[c], () -> Int(cells.col_w[c][]))
            set_cell_computation!(widest[c], () -> maximum(
                _get_part_child_width(cells.child_iomaps[(r - 1) * n + c][3]) for r in 1:m))
        end
        for r in 1:m
            set_cell_computation!(heights[r], () -> Int(cells.row_h[r][]))
        end
    end
    column_header_pane === nothing ||
        set_cell_computation!(header_height, () -> Int(column_header_pane.output.h))
    row_header_pane === nothing ||
        set_cell_computation!(header_width, () -> Int(row_header_pane.output.w))

    # The regions, each at its place in the table, with the graphics of the
    # table moved by the place of the region.
    no_offset = Cell(0)
    regions = Any[]
    if column_header_pane !== nothing && row_header_pane !== nothing
        corner = GraphicsCanvas(Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(0)),
                                graphics, layout_none, true, Cell(nothing))
        size_w = Cell(@computation Int32(Int(header_width[])))
        size_h = Cell(@computation Int32(Int(header_height[])))
        viewport = GraphicsViewport(Cell(Int32(0)), Cell(Int32(0)), size_w, size_h, Cell(corner),
                                    Cell(affine_identity), Cell(nothing))
        push!(regions, GraphicsCanvas(Cell(Int32(content_x)), Cell(Int32(content_y)), size_w, size_h,
                                      CellVector(Cell[Cell(viewport)]), layout_none, true, Cell(nothing)))
    end
    get_place(start, offset_cell) = Cell(@computation Int32(start + Int(offset_cell[])))
    column_header_pane === nothing ||
        push!(regions, _make_part_region(column_header_pane, graphics; x = get_place(content_x, header_width),
                                         y = Cell(Int32(content_y)), origin_x = header_width,
                                         origin_y = no_offset, pad_x, pad_y, bw))
    row_header_pane === nothing ||
        push!(regions, _make_part_region(row_header_pane, graphics; x = Cell(Int32(content_x)),
                                         y = get_place(content_y, header_height), origin_x = no_offset,
                                         origin_y = header_height, pad_x, pad_y, bw))
    push!(regions, _make_part_region(cells_pane, graphics; x = get_place(content_x, header_width),
                                     y = get_place(content_y, header_height), origin_x = header_width,
                                     origin_y = header_height, pad_x, pad_y, bw))
    (; column_header_pane, row_header_pane, cells_pane, header_width, header_height, regions,
       rows = m, columns = n)
end

# The geometry of the parts as if they were not scrolled.
function _compute_eager_table_geometry(parts, pad_x::Int, pad_y::Int, bw::Int)
    m, n = parts.rows, parts.columns
    has_ch = parts.column_header_pane !== nothing
    has_rh = parts.row_header_pane !== nothing
    row_offset = has_ch ? 1 : 0
    col_offset = has_rh ? 1 : 0
    grid_rows = m + row_offset
    grid_cols = n + col_offset
    grid_cols == 0 && return _wt_geometry_empty(pad_x, pad_y, bw)
    cells = _get_part_grid(parts.cells_pane)
    # The cells decide the widths; with no rows, the header row does.
    master = m == 0 ? (has_ch ? _get_part_grid(parts.column_header_pane) : nothing) : cells
    col_w = Int[]
    has_rh && push!(col_w, Int(_get_part_grid(parts.row_header_pane).output.w))
    for c in 1:n
        push!(col_w, master === nothing ? 0 : Int(master.col_w[c][]))
    end
    row_h = Int[]
    has_ch && push!(row_h, Int(_get_part_grid(parts.column_header_pane).output.h))
    for r in 1:m
        push!(row_h, Int(cells.row_h[r][]))
    end
    col_x = compute_axis_offsets(col_w, 2 * pad_x + bw)
    row_y = compute_axis_offsets(row_h, 2 * pad_y + bw)
    WTGeometry(m, n, row_offset, col_offset, grid_rows, grid_cols, has_rh, has_ch, col_x, row_y,
               col_x[grid_cols + 1] + bw, row_y[grid_rows + 1] + bw, bw, pad_x, pad_y,
               bw + pad_x, bw + pad_y)
end

_wt_geometry_empty(pad_x::Int, pad_y::Int, bw::Int) =
    WTGeometry(0, 0, 0, 0, 0, 0, false, false, Int[bw], Int[bw], bw, bw, bw,
               pad_x, pad_y, bw + pad_x, bw + pad_y)


# ── Selection-shape recognition ───────────────────────────────────────────────
# `.<field>[index]∅` → (field_name, 1-based index), else nothing.
function _wt_field_element_terminal(sel)
    sel = sel
    sel isa ConcreteReference || return nothing
    h = sel.head
    h isa FieldReferenceStep || return nothing
    t = sel.tail
    t isa ConcreteReference || return nothing
    r = t.head
    (r isa RangeReferenceStep && is_element_reference_step(r)) || return nothing
    t.tail isa EmptyReference || return nothing
    (h.name, r.start + 1)
end

# The name of the field that `sel` names as a whole, `field∅`, or nothing.
function _wt_field_terminal(sel)
    (sel isa ConcreteReference && sel.head isa FieldReferenceStep && sel.tail isa EmptyReference) ||
        return nothing
    sel.head.name
end

# (:table,_,_) | (:row,r,_) | (:col,c,_) | (:cell,r,c) | (:column_header,c,_) |
# (:row_header,r,_) | (:header_row,_,_) | (:header_column,_,_) | nothing. A header
# is a part of its own, apart from its column or its row, and the header row,
# `column_headers∅`, and the header column, `row_headers∅`, are the strips of the
# headers.
function _wt_selection_shape(w::WidgetTable, sel, geom::WTGeometry)
    sel isa EmptyReference && return (:table, 0, 0)
    field = _wt_field_terminal(sel)
    field == "column_headers" && return geom.has_col_headers ? (:header_row, 0, 0) : nothing
    field == "row_headers" && return geom.has_row_headers ? (:header_column, 0, 0) : nothing
    fe = _wt_field_element_terminal(sel)
    if fe !== nothing
        field, idx = fe
        if field == "rows"
            (1 <= idx <= geom.nrows) || return nothing
            return (:row, idx, 0)
        elseif field == "columns"
            (1 <= idx <= geom.ncols) || return nothing
            return (:col, idx, 0)
        elseif field == "column_headers"
            (geom.has_col_headers && 1 <= idx <= geom.ncols) || return nothing
            return (:column_header, idx, 0)
        elseif field == "row_headers"
            (geom.has_row_headers && 1 <= idx <= geom.nrows) || return nothing
            return (:row_header, idx, 0)
        end
        return nothing
    end
    # `cells[r][c]∅` → whole cell (r,c).
    rc = _wt_cell_terminal(w, sel)
    rc === nothing && return nothing
    r, c = rc
    (1 <= r <= geom.nrows && 1 <= c <= geom.ncols) || return nothing
    return (:cell, r, c)
end

# `cells[r][c]…` of `w`, or `cells[c][r]…` of a column-major `w` — the cell in row
# r and column c. Returns `(r, c, tail_after_cell)` for a path that begins with the
# two element steps under `cells`, else nothing. The tail lets a caller
# distinguish a whole cell (`tail` is `∅`) from an in-cell content cursor.
function _wt_cell_split(w::WidgetTable, sel)
    split = _wt_split_cell_path(sel)
    (split === nothing || !_is_column_major(w)) && return split
    (split[2], split[1], split[3])
end

# The two element steps under `cells` and the rest, `(outer, inner, rest)`, in
# the order of the path, or nothing.
function _wt_split_cell_path(sel)
    sel isa ConcreteReference || return nothing
    (sel.head isa FieldReferenceStep && sel.head.name == "cells") || return nothing
    t = sel.tail
    t isa ConcreteReference || return nothing
    (t.head isa RangeReferenceStep && is_element_reference_step(t.head)) || return nothing
    r = t.head.start + 1
    t2 = t.tail
    t2 isa ConcreteReference || return nothing
    (t2.head isa RangeReferenceStep && is_element_reference_step(t2.head)) || return nothing
    c = t2.head.start + 1
    (r, c, t2.tail)
end

# A whole cell, terminating, → (r, c), else nothing.
_wt_cell_terminal(w::WidgetTable, sel) =
    (s = _wt_cell_split(w, sel); s === nothing || !(s[3] isa EmptyReference) ? nothing : (s[1], s[2]))

# A whole cell OR an in-cell content cursor beneath it → (r, c), else nothing —
# unlike `_wt_cell_terminal` it does not require the path to terminate at the
# cell, so an in-cell cursor can be promoted to its enclosing cell.
_wt_cell_prefix(w::WidgetTable, sel) =
    (s = _wt_cell_split(w, sel); s === nothing ? nothing : (s[1], s[2]))

# (x, y, w, h) of the selection highlight band in outer-canvas coordinates, or
# (0, 0, 0, 0) when there is no valid selection — a 0-size rect the renderer skips.
# Drawn as a persistent overlay whose geometry reads the selection, so a caret
# move never rebuilds the table's content vector (printer-locality dimension A).
function _wt_highlight_bounds(w::WidgetTable, sel, geom::WTGeometry)
    shape = _wt_selection_shape(w, sel, geom)
    shape === nothing && return (0, 0, 0, 0)
    kind = shape[1]
    if kind === :table
        return (0, 0, geom.total_w, geom.total_h)
    elseif kind === :row
        gr = shape[2] + geom.row_offset
        return (0, geom.row_y[gr], geom.total_w, geom.row_y[gr + 1] - geom.row_y[gr])
    elseif kind === :col
        gc = shape[2] + geom.col_offset
        return (geom.col_x[gc], 0, geom.col_x[gc + 1] - geom.col_x[gc], geom.total_h)
    elseif kind === :cell
        gr = shape[2] + geom.row_offset
        gc = shape[3] + geom.col_offset
        return (geom.col_x[gc], geom.row_y[gr],
                geom.col_x[gc + 1] - geom.col_x[gc], geom.row_y[gr + 1] - geom.row_y[gr])
    elseif kind === :column_header
        gc = shape[2] + geom.col_offset
        return (geom.col_x[gc], geom.row_y[1], geom.col_x[gc + 1] - geom.col_x[gc], geom.row_y[2] - geom.row_y[1])
    elseif kind === :row_header
        gr = shape[2] + geom.row_offset
        return (geom.col_x[1], geom.row_y[gr], geom.col_x[2] - geom.col_x[1], geom.row_y[gr + 1] - geom.row_y[gr])
    elseif kind === :header_row
        x = geom.col_x[1 + geom.col_offset]
        return (x, geom.row_y[1], geom.col_x[geom.grid_cols + 1] - x, geom.row_y[2] - geom.row_y[1])
    elseif kind === :header_column
        y = geom.row_y[1 + geom.row_offset]
        return (geom.col_x[1], y, geom.col_x[2] - geom.col_x[1], geom.row_y[geom.grid_rows + 1] - y)
    end
    (0, 0, 0, 0)
end


function print_document(p::WidgetTableToGraphicsCanvas, recursion, w::WidgetTable,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    # A cell is one line of a row, so the text of every cell, header and corner
    # draws at single spacing, as the label of a row number does.
    ctx === nothing || (ctx = with_property(ctx, :line_spacing, SingleSpacing()))
    # The printer reads the type of `cells` and nothing else says which table
    # this is: a list in either direction draws the rows a viewport shows, a
    # vector draws them all.
    # A corner makes a table of a list, whose rows can be an empty vector at
    # first. The form is read in a cell of its own, so the print depends on the
    # form and not on the list: a new list of rows is a new head of the grid of
    # the cells, and no new print of the table.
    listed = Cell(@computation _is_listed_body(w))
    (listed[] || w.corner !== nothing) && return _print_table_parts(p, recursion, w, ctx)
    position = w.position::Point2D
    # The cell padding is the projection's, from the theme: how a table is
    # drawn is not what a table is.
    pad_x = Int(p.cell_padding.left[])
    pad_y = Int(p.cell_padding.top[])
    bw  = max(1, _sc(Int(w.border_width)))
    box_geometry = _make_box_geometry_cell(p, w, _get_given_space(ctx))
    box = box_geometry[]
    colors = _get_box_colors(p, w)
    inset_width, inset_height = _get_inset_total(box)
    divider_stroke = _get_state_stroke(p, w, :divider)
    header_row_color = _get_state_color(p, w, :header_row)
    row_selected_color = _get_state_color(p, w, :row; state = :selected)
    # The parts are drawn inside the table's own box, so they get the table's
    # range less its insets, in the same state.
    inner = ctx === nothing ? ctx : with_inner_size(ctx; width = inset_width, height = inset_height)

    # The graphics of the table, in the coordinates of its geometry. The parts
    # read them, and they read the geometry of the parts, only when drawn.
    geometry = Cell(nothing)
    graphics = CellVector(@computation _wt_make_graphics(p, w, geometry[], header_row_color,
                                                         divider_stroke, row_selected_color))
    # The parts, built again when the table changes its shape: a row, a column
    # or a header added or removed.
    parts = Cell(@computation _print_eager_table_parts(p, recursion, w, box_geometry[], inner, graphics,
                                                       pad_x, pad_y, bw))
    set_cell_computation!(geometry, () -> _compute_eager_table_geometry(parts[], pad_x, pad_y, bw))

    table_w = Cell(@computation Int32(Int(parts[].header_width[]) + Int(parts[].cells_pane.output.w) +
                                      inset_width))
    table_h = Cell(@computation Int32(Int(parts[].header_height[]) + Int(parts[].cells_pane.output.h) +
                                      inset_height))
    # Invisible whole-canvas hit target so a table nested in a container (which
    # gates routing on `hit_element_at`) is hoverable/clickable over the whole
    # box, not just over drawn glyphs/rules. Cf. the WidgetTree hit target.
    hit_target = GraphicsRect(0, 0, 0, 0; color = color_transparent, radius = 0)
    set_cell_computation!(getfield(hit_target, :w), () -> Int32(table_w[]))
    set_cell_computation!(getfield(hit_target, :h), () -> Int32(table_h[]))
    elements = CellVector(@computation begin
        result = Any[hit_target]
        # The box: margin, border, padding and content, from the outside in.
        # Transparent and zero-width by default, so it costs nothing.
        _push_box_parts!(result, box, colors, Int(table_w[]) - inset_width,
                         Int(table_h[]) - inset_height)
        append!(result, parts[].regions)
        result
    end)
    canvas = GraphicsCanvas(Cell(Int32(_origin(position)[1])), Cell(Int32(_origin(position)[2])),
                            table_w, table_h, elements, layout_none, true, Cell(nothing))
    WidgetTableToGraphicsCanvasIoMap(p, w, canvas, parts, geometry, box_geometry)
end

# The graphics of a table, in the coordinates of its geometry: the header bands,
# the bands of the light and of the selection, and the rules.
#
# The two bands are persistent rects whose bounds read the row or the column of
# the mouse target and the selected reference (collapsed to 0×0 when there is
# none — the renderer skips it), so a caret move changes only their geometry and
# not these elements (printer-locality dimension A). The band of the light is
# behind the selection band, so a selected row under the pointer still reads as
# selected.
function _wt_make_graphics(p::WidgetTableToGraphicsCanvas, w::WidgetTable, geom::WTGeometry,
                           header_row_color, divider_stroke, row_selected_color)
    result = Any[]
    geom.grid_cols == 0 && return result
    if geom.has_col_headers
        push!(result, GraphicsRect(0, 0, geom.total_w, geom.row_y[2]; color = header_row_color))
    end
    if geom.has_row_headers
        push!(result, GraphicsRect(0, 0, geom.col_x[2], geom.total_h; color = header_row_color))
    end
    push!(result, _wt_make_band(w, () -> _find_wt_lit_reference(w, get_mouse_target(w)), geom,
                                p.layer_hovered_color, p.row_radius))
    push!(result, _wt_make_band(w, () -> w.selection, geom, row_selected_color, p.row_radius))
    # The frame of each open cell whose last commit failed.
    marks = CellVector(@computation begin
        rects = Any[]
        for cell in something(w.open_cells, ())
            cell.reason === nothing && continue
            gr, gc = cell.row + geom.row_offset, cell.column + geom.col_offset
            (1 <= gr <= geom.grid_rows && 1 <= gc <= geom.grid_cols) || continue
            append!(rects, _make_cell_mark_rects(geom.col_x[gc] + geom.bw, geom.row_y[gr] + geom.bw,
                                                 geom.col_x[gc + 1] - geom.col_x[gc] - geom.bw,
                                                 geom.row_y[gr + 1] - geom.row_y[gr] - geom.bw,
                                                 p.cell_mark_stroke))
        end
        rects
    end)
    push!(result, GraphicsCanvas(Cell(Int32(0)), Cell(Int32(0)), Cell(Int32(geom.total_w)),
                                 Cell(Int32(geom.total_h)), marks, layout_none, true, Cell(nothing)))
    # Horizontal rules at row_y[gr] for gr in 1..grid_rows+1 (the top border,
    # the inner rules, the bottom border), and vertical rules likewise.
    for gr in 1:(geom.grid_rows + 1)
        push!(result, GraphicsRect(0, geom.row_y[gr], geom.total_w, geom.bw; color = divider_stroke.color))
    end
    for gc in 1:(geom.grid_cols + 1)
        push!(result, GraphicsRect(geom.col_x[gc], 0, geom.bw, geom.total_h; color = divider_stroke.color))
    end
    result
end

# A band over the row, the column, the cell or the table that `reference()`
# names, or a 0×0 rect when it names none.
function _wt_make_band(w::WidgetTable, reference, geom::WTGeometry, color, radius::Int)
    bounds = Cell(@computation _wt_highlight_bounds(w, reference(), geom))
    rect = GraphicsRect(0, 0, 0, 0; color, radius)
    set_cell_computation!(getfield(rect, :x), () -> Int32(bounds[][1]))
    set_cell_computation!(getfield(rect, :y), () -> Int32(bounds[][2]))
    set_cell_computation!(getfield(rect, :w), () -> Int32(bounds[][3]))
    set_cell_computation!(getfield(rect, :h), () -> Int32(bounds[][4]))
    rect
end

# ── The parts under a place ──────────────────────────────────────────────────

# The place of the region of a part in the content of the table, and the place
# of the grid of the part in the coordinates of the geometry.
function _wt_get_part_places(iomap::WidgetTableToGraphicsCanvasIoMap, pane)
    parts = iomap.parts
    geom = iomap.geometry
    region_x = pane === parts.row_header_pane ? 0 : Int(parts.header_width[])
    region_y = pane === parts.column_header_pane ? 0 : Int(parts.header_height[])
    ((region_x, region_y), (region_x + geom.grid_off_x, region_y + geom.grid_off_y))
end

# A point of the table in the coordinates of its geometry: the table as if it
# were not scrolled. A point over a part that scrolls moves by the offset that
# the pane of the cells draws with, which the headers share.
function _wt_get_unscrolled_point(p::WidgetTableToGraphicsCanvas, iomap::WidgetTableToGraphicsCanvasIoMap,
                                  x::Int, y::Int)
    parts = iomap.parts
    content_x, content_y = _get_content_offset(_get_box_geometry(iomap))
    content = _get_part_content(parts.cells_pane)
    local_x = x - content_x
    local_y = y - content_y
    (local_x < Int(parts.header_width[]) ? local_x : local_x - Int(content.x),
     local_y < Int(parts.header_height[]) ? local_y : local_y - Int(content.y))
end

# The pane that holds the document a reference starts at, the index of that
# document in the grid of the pane, the steps from the table to the document,
# and the rest of the reference: `column_headers[c].…`, `row_headers[r].…` or
# `cells[r][c].…`. `nothing` for any other reference.
function _wt_find_part_entry(iomap::WidgetTableToGraphicsCanvasIoMap, reference)
    parts = iomap.parts
    reference isa ConcreteReference || return nothing
    head = reference.head
    head isa FieldReferenceStep || return nothing
    tail = reference.tail
    tail isa ConcreteReference || return nothing
    step = tail.head
    (step isa RangeReferenceStep && is_element_reference_step(step)) || return nothing
    k = step.start + 1
    if head.name == "column_headers"
        pane = parts.column_header_pane
        (pane === nothing || !(1 <= k <= parts.columns)) && return nothing
        return (pane, k, (FieldReferenceStep("column_headers"), RangeReferenceStep(k - 1, k)), tail.tail)
    elseif head.name == "row_headers"
        pane = parts.row_header_pane
        (pane === nothing || !(1 <= k <= parts.rows)) && return nothing
        return (pane, k, (FieldReferenceStep("row_headers"), RangeReferenceStep(k - 1, k)), tail.tail)
    elseif head.name == "cells"
        split = _wt_cell_split(iomap.input, reference)
        split === nothing && return nothing
        r, c, rest = split
        (1 <= r <= parts.rows && 1 <= c <= parts.columns) || return nothing
        return (parts.cells_pane, (r - 1) * parts.columns + c, _wt_get_cell_steps(iomap.input, r, c), rest)
    end
    nothing
end

# The IO map of the document in entry `i` of the grid of `pane`, and the place of
# its canvas in the coordinates of the geometry; `nothing` when it drew none.
function _wt_find_part_cell(iomap::WidgetTableToGraphicsCanvasIoMap, pane, i::Int)
    entries = _get_part_grid(pane).child_iomaps
    1 <= i <= length(entries) || return nothing
    (x_cell, y_cell, cim) = entries[i]
    cim === nothing && return nothing
    out = cim.output
    out isa GraphicsCanvas || return nothing
    _, (grid_x, grid_y) = _wt_get_part_places(iomap, pane)
    (cim, grid_x + Int(x_cell[]) + Int(out.x), grid_y + Int(y_cell[]) + Int(out.y))
end

# ── Reference mapping ────────────────────────────────────────────────────────
# Forward: a cell, a column header or a row header (`cells[r][c].…`,
# `column_headers[c].…`, `row_headers[r].…`) is a child of the grid of the part
# that holds it, and the pane of that part maps it; the steps from the table's
# canvas to the canvas of the pane are found by identity, after the parts of the
# box. A field of a bar is the bar that the pane of the cells draws. The table
# itself is its own canvas. A whole row has no node of its own, because its band
# is drawn in place, so it has no image.
function map_reference_forward(p::WidgetTableToGraphicsCanvas, iomap::WidgetTableToGraphicsCanvasIoMap, reference)
    reference isa Reference || return nothing
    reference = strip_reference_types(reference)
    reference isa EmptyReference && return EmptyReference()
    (reference isa ConcreteReference && reference.head isa FieldReferenceStep &&
     reference.head.name in _PANE_BAR_FIELDS) &&
        return _map_table_bar_forward(iomap, iomap.parts.cells_pane, reference)
    found = _wt_find_part_entry(iomap, reference)
    found === nothing && return nothing
    pane, i, _, rest = found
    _map_part_forward(iomap, pane, ConcreteReference(RangeReferenceStep(i - 1, i), rest))
end

map_reference_forward(::WidgetTableToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)

# Backward: a point maps to the part at it. A path into the canvas of a part
# names no document of the table by itself, so it maps to no path into the table.
function map_reference_backward(p::WidgetTableToGraphicsCanvas, iomap::WidgetTableToGraphicsCanvasIoMap, reference)
    point = find_reference_point(reference)
    point === nothing && return nothing
    bar = _map_table_bar_point(iomap.input, iomap.parts.cells_pane, _get_wt_cells_place(p, iomap),
                               point.x, point.y)
    bar === nothing ? _map_wt_point(p, iomap, point) : bar
end

# The place of the pane of the cells in a table whose rows are a vector.
function _get_wt_cells_place(p::WidgetTableToGraphicsCanvas, iomap::WidgetTableToGraphicsCanvasIoMap)
    content_x, content_y = _get_content_offset(_get_box_geometry(iomap))
    (region_x, region_y), _ = _wt_get_part_places(iomap, iomap.parts.cells_pane)
    (content_x + region_x, content_y + region_y)
end

# What the table holds at `(x, y)` of its canvas, as `_wt_hit_test` answers it in
# the coordinates of the geometry: a place on the margin, the border or the
# padding is clamped into the grid.
function _find_wt_hit(p::WidgetTableToGraphicsCanvas, iomap::WidgetTableToGraphicsCanvasIoMap,
                      x::Int, y::Int)
    geom = iomap.geometry
    ux, uy = _wt_get_unscrolled_point(p, iomap, x, y)
    _wt_hit_test(geom, clamp(ux, 0, max(0, geom.total_w - 1)),
                       clamp(uy, 0, max(0, geom.total_h - 1)))
end

# A point maps to the cell, the row header, the column header or the corner at
# it: the part itself, which an Alt+double click selects on its padding. A move
# names the part in its content first (`_wt_read_part_move`).
function _map_wt_point(p::WidgetTableToGraphicsCanvas, iomap::WidgetTableToGraphicsCanvasIoMap, point)
    _is_point_on_canvas(iomap.output, point) || return nothing
    hit = _find_wt_hit(p, iomap, point.x, point.y)
    kind = hit[1]
    kind === :corner && return EmptyReference()
    kind === :row && return ConcreteReference(FieldReferenceStep("row_headers"),
                                ConcreteReference(RangeReferenceStep(hit[2] - 1, hit[2])))
    kind === :col && return ConcreteReference(FieldReferenceStep("column_headers"),
                                ConcreteReference(RangeReferenceStep(hit[2] - 1, hit[2])))
    kind === :cell || return nothing
    _wt_cell_ref(iomap.input, hit[2], hit[3])
end

map_reference_backward(::WidgetTableToGraphicsCanvas, iomap, reference) = nothing

# The steps from the table to the body cell in row `r` and column `c`:
# `cells[r][c]`, or `cells[c][r]` in a column-major table.
_wt_get_cell_steps(w::WidgetTable, r::Int, c::Int) =
    _is_column_major(w) ?
        (FieldReferenceStep("cells"), RangeReferenceStep(c - 1, c), RangeReferenceStep(r - 1, r)) :
        (FieldReferenceStep("cells"), RangeReferenceStep(r - 1, r), RangeReferenceStep(c - 1, c))

# ── Reading (gestures) ───────────────────────────────────────────────────────
# Gesture-aware reader. Left clicks resolve here: a plain click goes to the
# content of a cell or a header first. A header keeps every answer but a caret
# in a label (`_find_control_answer`); a click that the header does not keep
# selects its row or its column, and a click that a cell declines selects its
# row. The corner selects the table; an Alt+double click selects the innermost
# part that the content of the cell or the header names under the point, else the
# cell or the header itself, and an Alt+click gives the caret in its text.
# Keyboard grid navigation (the arrows,
# Ctrl+Alt+Home, Shift/Ctrl+Space, Enter, also on a selected header) is resolved
# against the live table. A turn of the wheel scrolls the parts. Every other event goes to a
# cell (`_wt_route_change`). An operation from below finds no cell to go to.
function read_intent(p::WidgetTableToGraphicsCanvas, recursion, change::Intent, iomap::WidgetTableToGraphicsCanvasIoMap)
    g = change.gesture
    (change.operation === nothing && !(g isa Operation)) || return Intent(g, nothing)
    place = _get_wt_cells_place(p, iomap)
    _is_table_bar_event(iomap.parts.cells_pane, place, g) &&
        return Intent(g, _read_table_bar_event(iomap.parts.cells_pane, place, g))
    if g isa Union{DragMove, DragEnd, DragCancel} && change.route isa ConcreteReference
        routed = _wt_read_routed_drag(recursion, change, iomap)
        routed === nothing || return routed
    end
    _positioned_event(g) && !(g isa MouseMove) && _outside_widget(iomap, g) && return Intent(g, nothing)
    g isa MouseClick && g.button === :left && return Intent(g, _wt_mouse_select(p, iomap, g))
    # A pointer motion names the innermost part under the pointer, which the content
    # of the cell or the header there names (`_wt_read_part_move`), else the
    # backward map of the point names the part. A dwell goes to the cell under it.
    g isa MouseMove && return Intent(g, _wt_read_part_move(p, iomap, g))
    if g isa MouseScroll
        (region_x, region_y), _ = _wt_get_part_places(iomap, iomap.parts.cells_pane)
        content_x, content_y = _get_content_offset(_get_box_geometry(iomap))
        return Intent(g, _read_cells_wheel(iomap.output, iomap.parts.cells_pane,
                                           content_x + region_x, content_y + region_y, g))
    end
    if g isa KeyDown || g isa KeyPress
        op = _read_open_cell_key(iomap.input, g)
        op === nothing || return Intent(g, op)
        op = _wt_key_navigate(iomap, g, iomap.geometry)
        op === nothing || return Intent(g, op)
    end
    answer = _wt_route_change(p, recursion, change, iomap)
    answer.operation isa Operation && return answer
    whole = _read_whole_cell_key(iomap.input, g)
    whole === nothing ? answer : Intent(g, whole, answer.description, answer.domain)
end

# What a move of the pointer names: the innermost part that the content of the
# cell or the header under the pointer names there (`_read_whole_part_move`), the
# part that an Alt+double click there selects. `nothing` off the grid and on the
# corner, so that the backward map of the point names the part.
function _wt_read_part_move(p::WidgetTableToGraphicsCanvas, iomap::WidgetTableToGraphicsCanvasIoMap, g::MouseMove)
    _is_point_on_canvas(iomap.output, (x = Int(g.x), y = Int(g.y))) || return nothing
    geom = iomap.geometry
    x, y = _wt_get_unscrolled_point(p, iomap, g.x, g.y)
    (0 <= x < geom.total_w && 0 <= y < geom.total_h) || return nothing
    hit = _wt_hit_test(geom, x, y)
    kind = hit[1]
    part = kind === :row ? _wt_row_header_ref(hit[2]) :
           kind === :col ? _wt_column_header_ref(hit[2]) :
           kind === :cell ? _wt_cell_ref(iomap.input, hit[2], hit[3]) : nothing
    part === nothing && return nothing
    found = _wt_find_part_entry(iomap, part)
    found === nothing && return nothing
    pane, i, steps, _ = found
    _read_whole_part_move(_wt_find_part_cell(iomap, pane, i), steps, g, x, y)
end

# Resolve a left click into a selection operation (or nothing). The margin,
# the border and the padding belong to the table, so a press there is clamped
# into the grid.
function _wt_mouse_select(p::WidgetTableToGraphicsCanvas, iomap::WidgetTableToGraphicsCanvasIoMap, g::MouseClick)
    geom = iomap.geometry
    x, y = _wt_get_unscrolled_point(p, iomap, g.x, g.y)
    x = clamp(x, 0, max(0, geom.total_w - 1))
    y = clamp(y, 0, max(0, geom.total_h - 1))
    hit = _wt_hit_test(geom, x, y)
    kind = hit[1]
    if kind === :corner
        return ReplaceSelectionOperation(EmptyReference())
    elseif kind === :row
        r = hit[2]
        is_whole_selection_press(g) && return _wt_route_whole_press(iomap, _wt_row_header_ref(r), g, x, y)
        return _wt_route_header_click(iomap, _wt_row_header_ref(r), _wt_row_ref(r), g, x, y)
    elseif kind === :col
        c = hit[2]
        is_whole_selection_press(g) && return _wt_route_whole_press(iomap, _wt_column_header_ref(c), g, x, y)
        return _wt_route_header_click(iomap, _wt_column_header_ref(c), _wt_col_ref(c), g, x, y)
    elseif kind === :cell
        r, c = hit[2], hit[3]
        is_whole_selection_press(g) && return _wt_route_whole_press(iomap, _wt_cell_ref(iomap.input, r, c), g, x, y)
        op = _wt_route_cell_click(iomap, r, c, g, x, y)
        return is_caret_press(g) ? convert_to_caret_selection(op) : op
    end
    return nothing
end

# Route an Alt+double click at `(x, y)`, in the coordinates of the geometry, into
# the content of the header or the cell that `part` names: the innermost part that
# the content names under the point (`_read_whole_part_press`), else `part` itself.
function _wt_route_whole_press(iomap::WidgetTableToGraphicsCanvasIoMap, part::Reference, g::MouseClick,
                               x::Int, y::Int)
    whole = ReplaceSelectionOperation(part)
    found = _wt_find_part_entry(iomap, part)
    found === nothing && return whole
    pane, i, steps, _ = found
    something(_read_whole_part_press(_wt_find_part_cell(iomap, pane, i), steps, g, x, y), whole)
end

# Route a plain click at `(x, y)`, in the coordinates of the geometry, into the
# content of the header that `header` names, and root what it keeps of the answer
# under the header (`_find_control_answer`). Else the click selects `line`, its row
# or its column, as the table of a list does.
function _wt_route_header_click(iomap::WidgetTableToGraphicsCanvasIoMap, header::Reference, line::Reference,
                                g::MouseClick, x::Int, y::Int)
    declined = ReplaceSelectionOperation(line)
    found = _wt_find_part_entry(iomap, header)
    found === nothing && return declined
    pane, i, steps, _ = found
    cell = _wt_find_part_cell(iomap, pane, i)
    cell === nothing && return declined
    cim, left, top = cell
    op = _find_control_answer(get_iomap_input(cim),
                             read_intent(cim.projection, nothing, Intent(MouseClick(g.button, x - left, y - top, g.count,
                                                                         g.modifiers; time = g.time)), cim).operation, g)
    op === nothing ? declined : reroot_operation(op, steps)
end

# What a part that is a control of something else, such as the header of a column,
# the corner of a table or a cell of a table of rows, keeps of `operation`, the
# answer of `content`, the document that the part holds, to a plain click: every
# answer but a selection in a text that takes no key, such as the caret in the
# text of a label. So a click on the label of a header acts on what the header
# controls, as a click on a tab switches its page, a click on the label of a cell
# chooses its row, and an action, such as the toggle of a checkbox, and the
# caret in a text that takes keys, such as a text field, stay. An Alt+click,
# `press`, keeps the caret in any text and no action, because it always puts the
# caret. `nothing` when nothing is kept.
function _find_control_answer(content, operation, press)
    is_caret_press(press) && return convert_to_caret_selection(operation)
    operation isa ReplaceSelectionOperation || return operation
    _is_path_in_read_only_text(content, strip_reference_types(operation.path)) ? nothing : operation
end

# Whether `document`, or a document on `path` inside it, shows a text that takes no
# key (`_is_read_only_text`).
function _is_path_in_read_only_text(document, path)
    node = document
    while true
        _is_read_only_text(node) && return true
        path isa ConcreteReference || return false
        node = evaluate_reference(node, ConcreteReference(path.head, EmptyReference()), nothing)
        node === nothing && return false
        path = path.tail
    end
end

# The widgets that show a text that a person reads and does not edit, as a label:
# a caret or a range in it selects text to read or to copy, and edits nothing.
const _ReadOnlyTextWidget = Union{WidgetLabel, WidgetBadge, WidgetAvatar, WidgetAlert}

# Whether `node` shows a read-only text.
_is_read_only_text(node) = false
_is_read_only_text(::_ReadOnlyTextWidget) = true

# A paste and a cut leave a read-only text as it is; a copy takes its characters.
accepts_pasted_text(::_ReadOnlyTextWidget) = false

# The label of a command, which a button and a toolbar item draw, is read-only too.
accepts_pasted_text(::Action) = false

# A card, a group of facts and a fact draw read-only texts too, but they hold other
# documents, such as a form, so a paste leaves only the fields of those texts.
accepts_pasted_text(::WidgetCard, field::Symbol) = field ∉ (:title, :description)
accepts_pasted_text(::WidgetFactGroup, field::Symbol) = field !== :title
accepts_pasted_text(::WidgetFact, field::Symbol) = field ∉ (:label, :value)

# A link draws its content as a read-only text and holds the field `target`.
accepts_pasted_text(::WidgetLink, field::Symbol) = field !== :content

# A toggle group draws its options as read-only texts, and holds the field `values`.
accepts_pasted_text(::WidgetToggleGroup, field::Symbol) = field !== :options

# Classify a click point: :corner | (:row,r) | (:col,c) | (:cell,r,c) | :outside.
function _wt_hit_test(geom::WTGeometry, x::Int, y::Int)
    (0 <= x < geom.total_w && 0 <= y < geom.total_h) || return (:outside, 0, 0)
    gc = something(find_axis_band(geom.col_x, x), 0)
    gr = something(find_axis_band(geom.row_y, y), 0)
    (gc == 0 || gr == 0) && return (:outside, 0, 0)
    header_col = geom.has_row_headers && gc == 1
    header_row = geom.has_col_headers && gr == 1
    if header_col && header_row
        return (:corner, 0, 0)
    elseif header_row
        return (:col, gc - geom.col_offset, 0)
    elseif header_col
        return (:row, gr - geom.row_offset, 0)
    else
        return (:cell, gr - geom.row_offset, gc - geom.col_offset)
    end
end

# ── The light (whole row) ────────────────────────────────────────────────────
# The light marks the *row* of a place in the table (a body cell or a row header →
# that row); a column header → its column, which a press there selects; a whole
# column → that column, as a view of the table names the column under the pointer;
# the corner and the edge of a column (`columns[c].policy`) → none. The reference
# of the row or the column of the place that `target` names, or nothing.
function _find_wt_lit_reference(w::WidgetTable, target)
    cell = _wt_cell_prefix(w, target)
    cell === nothing || cell[1] < 1 || return _wt_row_ref(cell[1])
    # A whole row of a row-major body, `cells[r]`.
    row = _is_column_major(w) ? 0 : _widget_element_selected(target, "cells")
    row > 0 && return _wt_row_ref(row)
    row = _widget_element_selected(target, "rows")
    row > 0 && return _wt_row_ref(row)
    row = _widget_element_selected(target, "row_headers")
    row > 0 && return _wt_row_ref(row)
    column = _widget_element_selected(target, "column_headers")
    column > 0 && return _wt_col_ref(column)
    column = _widget_element_selected(target, "columns")
    column > 0 && target.tail.tail isa EmptyReference && return _wt_col_ref(column)
    nothing
end

# Route a plain click at `(x, y)`, in the coordinates of the geometry, into the
# content of the cell in row `r` and column `c`, in the coordinates of the
# cell, and root what it keeps of the answer under the cell (`_find_control_answer`).
function _wt_route_cell_click(iomap::WidgetTableToGraphicsCanvasIoMap, r::Int, c::Int, g::MouseClick,
                              x::Int, y::Int)
    parts = iomap.parts
    found = _wt_find_part_cell(iomap, parts.cells_pane, (r - 1) * parts.columns + c)
    # A cell that declines the click, or that answers only the caret in a text
    # that takes no key, as a label does, leaves it to the row, and the row is
    # selected: a table of text is a table of rows. An Alt+click keeps the caret.
    # The answer of the cell is re-rooted under the cell; an operation that names
    # its own document, such as the toggle of a checkbox, stays as it is.
    found === nothing && return ReplaceSelectionOperation(_wt_row_ref(r))
    cim, left, top = found
    op = _find_control_answer(get_iomap_input(cim),
                              read_intent(cim.projection, nothing, Intent(MouseClick(g.button, x - left, y - top, g.count,
                                                                                     g.modifiers; time = g.time)), cim).operation, g)
    op === nothing && return ReplaceSelectionOperation(_wt_row_ref(r))
    reroot_operation(op, _wt_get_cell_steps(iomap.input, r, c))
end

# Return on a selected row or column selects its first cell, and on a cell enters
# its content; any other typed character is no navigation.
function _wt_key_navigate(iomap::WidgetTableToGraphicsCanvasIoMap, evt::KeyPress, geom::WTGeometry)
    evt.char == '\n' || return nothing
    (geom.nrows == 0 || geom.ncols == 0) && return nothing
    sel = iomap.input.selection
    shape = _wt_selection_shape(iomap.input, sel, geom)
    cell_rc = _wt_cell_terminal(iomap.input, sel)
    shape !== nothing && shape[1] === :row &&
        return ReplaceSelectionOperation(_wt_cell_ref(iomap.input, shape[2], 1))
    shape !== nothing && shape[1] === :col &&
        return ReplaceSelectionOperation(_wt_cell_ref(iomap.input, 1, shape[2]))
    cell_rc === nothing ? nothing : _wt_enter_cell_content(iomap, cell_rc[1], cell_rc[2])
end

# Keyboard grid navigation, addressed via cells[r][c].
function _wt_key_navigate(iomap::WidgetTableToGraphicsCanvasIoMap, evt::KeyDown, geom::WTGeometry)
    nrows, ncols = geom.nrows, geom.ncols
    (nrows == 0 || ncols == 0) && return nothing
    sel = iomap.input.selection

    if evt.key === :home && evt.modifiers.ctrl && evt.modifiers.alt
        return ReplaceSelectionOperation(EmptyReference())
    end

    shape = _wt_selection_shape(iomap.input, sel, geom)
    cell_rc = _wt_cell_terminal(iomap.input, sel)

    shape !== nothing && shape[1] in (:column_header, :row_header) &&
        return _wt_read_header_key(iomap.input, shape, evt, nrows, ncols)

    if evt.key === :space && (evt.modifiers.shift ⊻ evt.modifiers.ctrl)
        cell_rc === nothing && return nothing
        r, c = cell_rc
        if evt.modifiers.shift
            return ReplaceSelectionOperation(_wt_row_ref(r))
        else
            return ReplaceSelectionOperation(_wt_col_ref(c))
        end
    end

    if (evt.modifiers.alt || shape !== nothing) && evt.key in (:up, :down, :left, :right)
        if shape !== nothing && shape[1] === :row
            r = shape[2]
            if evt.key === :up
                return ReplaceSelectionOperation(_wt_row_ref(max(1, r - 1)))
            elseif evt.key === :down
                return ReplaceSelectionOperation(_wt_row_ref(min(nrows, r + 1)))
            elseif evt.key === :right
                return ReplaceSelectionOperation(_wt_cell_ref(iomap.input, r, 1))
            else
                return nothing
            end
        elseif shape !== nothing && shape[1] === :col
            c = shape[2]
            if evt.key === :left
                return ReplaceSelectionOperation(_wt_col_ref(max(1, c - 1)))
            elseif evt.key === :right
                return ReplaceSelectionOperation(_wt_col_ref(min(ncols, c + 1)))
            elseif evt.key === :down
                return ReplaceSelectionOperation(_wt_cell_ref(iomap.input, 1, c))
            else
                return nothing
            end
        else
            # A whole cell moves directly; an in-cell content cursor (`cells[r][c].…`,
            # so the terminating `cell_rc` is nothing) is first promoted to its whole
            # cell, then moved. A plain arrow never reaches this branch on an in-cell
            # cursor — `shape` is nothing and `alt` is unset, so the block above is
            # skipped and the arrow stays with the cell's own text editing; only
            # Alt+arrow promotes.
            rc = cell_rc === nothing ? _wt_cell_prefix(iomap.input, sel) : cell_rc
            rc === nothing && return nothing
            r, c = rc
            if evt.key === :up
                r = max(1, r - 1)
            elseif evt.key === :down
                r = min(nrows, r + 1)
            elseif evt.key === :left
                c = max(1, c - 1)
            elseif evt.key === :right
                c = min(ncols, c + 1)
            end
            return ReplaceSelectionOperation(_wt_cell_ref(iomap.input, r, c))
        end
    end
    return nothing
end

# A key on a selected header of `w`, whose `shape` is `(:column_header, c, _)` or
# `(:row_header, r, _)`. The arrows move along the headers of its strip and step
# into the cells as its column or its row does. Shift+Space selects in the row
# direction and Ctrl+Space in the column direction: from the header of a column,
# the header row or its column; from the header of a row, its row or the header
# column. `nothing` for any other key.
function _wt_read_header_key(w::WidgetTable, shape, evt::KeyDown, nrows::Int, ncols::Int)
    kind, index = shape[1], shape[2]
    if evt.key === :space && (evt.modifiers.shift ⊻ evt.modifiers.ctrl)
        row_direction = evt.modifiers.shift
        kind === :column_header &&
            return ReplaceSelectionOperation(row_direction ? _wt_header_row_ref() : _wt_col_ref(index))
        return ReplaceSelectionOperation(row_direction ? _wt_row_ref(index) : _wt_header_column_ref())
    end
    if kind === :column_header
        evt.key === :left && return ReplaceSelectionOperation(_wt_column_header_ref(max(1, index - 1)))
        evt.key === :right && return ReplaceSelectionOperation(_wt_column_header_ref(min(ncols, index + 1)))
        evt.key === :down && return ReplaceSelectionOperation(_wt_cell_ref(w, 1, index))
    else
        evt.key === :up && return ReplaceSelectionOperation(_wt_row_header_ref(max(1, index - 1)))
        evt.key === :down && return ReplaceSelectionOperation(_wt_row_header_ref(min(nrows, index + 1)))
        evt.key === :right && return ReplaceSelectionOperation(_wt_cell_ref(w, index, 1))
    end
    nothing
end

# ── The open cells ───────────────────────────────────────────────────────────

# The open cell in row `k` and column `c` of `w`, `(row, column, reason)`, or
# `nothing`.
function _find_open_cell(w::WidgetTable, k::Int, c::Int)
    for cell in something(w.open_cells, ())
        cell.row == k && cell.column == c && return cell
    end
    nothing
end

# Return, Tab, Shift+Tab and Escape in the open cell that the selection is in,
# before the cell reads them: the commit or the drop of the cell, which the owner
# of the table converts; `nothing` for another key or another place.
function _read_open_cell_key(w::WidgetTable, g)
    exit = _find_open_cell_exit(g)
    exit === nothing && return nothing
    isempty(something(w.open_cells, ())) && return nothing
    prefix = _wt_cell_prefix(w, w.selection)
    prefix === nothing && return nothing
    k, c = prefix
    _find_open_cell(w, k, c) === nothing && return nothing
    exit === :escape && return DropTableCellOperation(w, k, c)
    CommitTableCellOperation(w, k, c, exit)
end

# How a key leaves an open cell: `:return`, `:tab`, `:backtab` or `:escape`, or
# `nothing` for a key that does not leave it.
_find_open_cell_exit(g::KeyPress) =
    g.char == '\n' ? :return : g.char == '\t' ? (g.modifiers.shift ? :backtab : :tab) : nothing
_find_open_cell_exit(g::KeyDown) = g.key === :escape ? :escape : nothing
_find_open_cell_exit(g) = nothing

# F2 or a typed character on the whole cell that the selection names, which the
# cell took no key for, and which is not open: the opening of the cell, which the
# owner of the table converts; `nothing` for another key or another place, and
# for a table that no owner opens.
function _read_whole_cell_key(w::WidgetTable, g)
    w.open_cells === nothing && return nothing
    if g isa KeyDown
        (g.key === :f2 && g.modifiers == ModifierKeys()) || return nothing
        text = nothing
    elseif g isa KeyPress
        (g.modifiers.ctrl || g.modifiers.alt || g.modifiers.meta || any(iscntrl, g.text)) && return nothing
        text = g.text
    else
        return nothing
    end
    cell = _wt_cell_terminal(w, w.selection)
    cell === nothing && return nothing
    k, c = cell
    _find_open_cell(w, k, c) === nothing || return nothing
    EditTableCellOperation(w, k, c, text)
end

# The frame of the mark of a cell: four bars of `stroke` inside the box at
# `(x, y)`, `width` by `height`.
function _make_cell_mark_rects(x::Int, y::Int, width::Int, height::Int, stroke::StyleStroke)
    t, color = Int(stroke.width), stroke.color
    Any[GraphicsRect(x, y, width, t; color), GraphicsRect(x, y + height - t, width, t; color),
        GraphicsRect(x, y, t, height; color), GraphicsRect(x + width - t, y, t, height; color)]
end

# The tooltip of the reason of the mark of a cell, for a rest of the pointer on
# it, rooted under the cell; `nothing` for a cell with no mark.
function _read_cell_mark_dwell(w::WidgetTable, k::Int, c::Int, g::MouseDwell)
    cell = _find_open_cell(w, k, c)
    (cell === nothing || cell.reason === nothing) && return nothing
    reroot_operation(make_tooltip_operation(w, TooltipNote(; text = cell.reason, tone = :error), g),
                     _wt_get_cell_steps(w, k, c))
end

_wt_row_ref(r::Int) = ConcreteReference(FieldReferenceStep("rows"),
    ConcreteReference(RangeReferenceStep(r - 1, r), EmptyReference()))
_wt_col_ref(c::Int) = ConcreteReference(FieldReferenceStep("columns"),
    ConcreteReference(RangeReferenceStep(c - 1, c), EmptyReference()))
# The header of column `c` itself, a part apart from its column, and the header
# of row `r`, a part apart from its row.
_wt_column_header_ref(c::Int) = ConcreteReference(FieldReferenceStep("column_headers"),
    ConcreteReference(RangeReferenceStep(c - 1, c), EmptyReference()))
_wt_row_header_ref(r::Int) = ConcreteReference(FieldReferenceStep("row_headers"),
    ConcreteReference(RangeReferenceStep(r - 1, r), EmptyReference()))
# The header row and the header column, each the whole strip of its headers.
_wt_header_row_ref() = ConcreteReference(FieldReferenceStep("column_headers"), EmptyReference())
_wt_header_column_ref() = ConcreteReference(FieldReferenceStep("row_headers"), EmptyReference())
_wt_cell_ref(w::WidgetTable, r::Int, c::Int) = extend_reference(EmptyReference(), _wt_get_cell_steps(w, r, c)...)

# Place a character cursor at the start of a cell's content.
function _wt_enter_cell_content(iomap::WidgetTableToGraphicsCanvasIoMap, r::Int, c::Int)
    parts = iomap.parts
    found = _wt_find_part_cell(iomap, parts.cells_pane, (r - 1) * parts.columns + c)
    found === nothing && return nothing
    cim = found[1]
    op = read_intent(cim.projection, nothing, Intent(KeyDown(:home, ModifierKeys(ctrl=true);
                                                  time = time())), cim).operation
    op isa ReplacePathOperation || return nothing
    reroot_operation(op, _wt_get_cell_steps(iomap.input, r, c))
end

# A change that is not a gesture of the table's own goes to a cell. One with a
# position goes to the cell under it. One with no position, such as a key or a
# character, goes to the cell the selection is in.
function _wt_route_change(p::WidgetTableToGraphicsCanvas, recursion, change::Intent,
                          iomap::WidgetTableToGraphicsCanvasIoMap)
    event = change.gesture
    if event isa MouseDwell && !isempty(something(iomap.input.open_cells, ()))
        # A rest on an open cell whose last commit failed shows the reason of its mark.
        x, y = _wt_get_unscrolled_point(p, iomap, Int(event.x), Int(event.y))
        hit = _wt_hit_test(iomap.geometry, x, y)
        op = hit[1] === :cell ? _read_cell_mark_dwell(iomap.input, hit[2], hit[3], event) : nothing
        op === nothing || return Intent(event, op)
    end
    _positioned_event(event) && return _wt_route_to_cell_under(p, recursion, change, iomap)
    _wt_route_to_selected_cell(p, recursion, change, iomap)
end

# A press of another button than the left, a button down, a button up or a dwell
# goes to the cell under it, a header as well as a body cell, in the coordinates of
# the cell, and its answer is re-rooted under the cell. The table then reads its
# own rules, so its menu is the last layer of a right click.
function _wt_route_to_cell_under(p::WidgetTableToGraphicsCanvas, recursion, change::Intent,
                                 iomap::WidgetTableToGraphicsCanvasIoMap)
    found = _wt_find_cell_under(p, iomap, change.gesture)
    found === nothing && return read_child_intent(p, recursion, change, iomap, nothing)
    cim, steps, dx, dy = found
    read_child_intent(p, recursion, change, iomap, cim, steps;
                      read_child = (_, r, c, child) -> _wt_read_cell_change(r, c, child, dx, dy))
end

# The cell under `event`, with the steps to the cell and the offset of the frame of
# the cell in the frame of the table: `(cell_iomap, steps, dx, dy)`, or `nothing`
# when the event reaches no cell.
function _wt_find_cell_under(p::WidgetTableToGraphicsCanvas, iomap::WidgetTableToGraphicsCanvasIoMap, event)
    geom = iomap.geometry
    x, y = _wt_get_unscrolled_point(p, iomap, Int(event.x), Int(event.y))
    hit = _wt_hit_test(geom, x, y)
    reference = hit[1] === :cell ? _wt_cell_ref(iomap.input, hit[2], hit[3]) :
                hit[1] === :col  ? _wt_column_header_ref(hit[2]) :
                (hit[1] === :row && geom.has_row_headers) ?
                    ConcreteReference(FieldReferenceStep("row_headers"),
                                      ConcreteReference(RangeReferenceStep(hit[2] - 1, hit[2]),
                                                        EmptyReference())) :
                nothing
    reference === nothing && return nothing
    found = _wt_find_part_entry(iomap, reference)
    found === nothing && return nothing
    pane, i, steps, _ = found
    cell = _wt_find_part_cell(iomap, pane, i)
    cell === nothing && return nothing
    cim, left, top = cell
    _wt_translate_event(event, x - left, y - top) === nothing && return nothing
    (cim, Tuple(steps), Int(event.x) - (x - left), Int(event.y) - (y - top))
end

# The answer of the cell `child` to `change`, whose gesture the cell reads in its own
# frame, at `(dx, dy)` of the frame of the table. A dwell goes to the cell as to a
# child at its point (`read_child_event`), and a position in its answer goes back
# into the frame of the table; a click, a button down and a button up go to the
# reader of the cell.
function _wt_read_cell_change(recursion, change::Intent, child, dx::Int, dy::Int)
    gesture = change.gesture
    gesture isa MouseDwell &&
        return read_child_event_in_frame(recursion, change, child; move_in = (x, y) -> (x - dx, y - dy),
                                         move_out = (x, y) -> (x + dx, y + dy))
    moved = Intent(_wt_translate_event(gesture, gesture.x - dx, gesture.y - dy), nothing, change.description,
                   change.domain, change.route)
    inner = read_routed_intent(get_iomap_projection(child), recursion, moved, child)
    Intent(gesture, inner.operation, inner.description, inner.domain)
end

_wt_translate_event(evt::MouseClick, x::Int, y::Int) =
    MouseClick(evt.button, x, y, evt.count, evt.modifiers; time = evt.time)
_wt_translate_event(evt::MouseDown, x::Int, y::Int) =
    MouseDown(evt.button, x, y, evt.modifiers; time = evt.time)
_wt_translate_event(evt::MouseUp, x::Int, y::Int) =
    MouseUp(evt.button, x, y, evt.modifiers; time = evt.time)
_wt_translate_event(evt::MouseDwell, x::Int, y::Int) =
    shift_event_position(evt, x - evt.x, y - evt.y)
_wt_translate_event(evt, x::Int, y::Int) = nothing

# A part of a drag, its move, its end or its cancel, comes by the path of the part
# that started it, a cell or a header, and goes to that part in the frame of its
# canvas, as the press there did, also when the pointer has left the part. The
# answer comes back rooted at the part, with its positions in the frame of the
# table. `nothing` for a route into no part of the table.
function _wt_read_routed_drag(recursion, change::Intent, iomap::WidgetTableToGraphicsCanvasIoMap)
    found = _wt_find_part_entry(iomap, change.route)
    found === nothing && return nothing
    pane, i, steps, _ = found
    cell = _wt_find_part_cell(iomap, pane, i)
    cell === nothing && return nothing
    cim, left, top = cell
    dx, dy = _wt_get_part_frame_offset(iomap, pane, left, top)
    routed = follow_intent_route(change, steps...)
    routed === nothing && return nothing
    answer = read_routed_child_in_frame(recursion, routed, cim; move_in = (x, y) -> (x - dx, y - dy),
                                        move_out = (x, y) -> (x + dx, y + dy))
    Intent(change.gesture, reroot_operation(answer.operation, Tuple(steps)), answer.description, answer.domain)
end

# The place in the frame of the table of a canvas at `(left, top)` of the geometry
# of `pane`: past the box, and moved by the scroll of the cells along each axis on
# which `pane` scrolls, as `_wt_get_unscrolled_point` maps a point back. The cells
# scroll both ways, the column headers along x and the row headers along y.
function _wt_get_part_frame_offset(iomap::WidgetTableToGraphicsCanvasIoMap, pane, left::Int, top::Int)
    parts = iomap.parts
    content_x, content_y = _get_content_offset(_get_box_geometry(iomap))
    content = _get_part_content(parts.cells_pane)
    scroll_x = pane === parts.cells_pane || pane === parts.column_header_pane
    scroll_y = pane === parts.cells_pane || pane === parts.row_header_pane
    (content_x + left + (scroll_x ? Int(content.x) : 0), content_y + top + (scroll_y ? Int(content.y) : 0))
end

# The cell the selection is in reads the event, whether the whole cell is
# selected or a caret is inside it, and its answer is re-rooted under the cell.
# A selected row, column or table is in no cell, and the event goes to none.
function _wt_route_to_selected_cell(p::WidgetTableToGraphicsCanvas, recursion, change::Intent,
                                    iomap::WidgetTableToGraphicsCanvasIoMap)
    geom = iomap.geometry
    selection = iomap.input.selection
    shape = _wt_selection_shape(iomap.input, selection, geom)
    (shape === nothing || shape[1] === :cell) || return Intent(change.gesture, nothing)
    found = _wt_find_part_entry(iomap, selection)
    found === nothing && return Intent(change.gesture, nothing)
    pane, i, steps, _ = found
    entries = _get_part_grid(pane).child_iomaps
    1 <= i <= length(entries) || return Intent(change.gesture, nothing)
    cim = entries[i][3]
    cim === nothing && return Intent(change.gesture, nothing)
    read_child_intent(p, recursion, change, iomap, cim, Tuple(steps))
end

# ── WidgetTree ──────────────────────────────────────────────────────────────

@projection UntrackedCell struct WidgetTreeToGraphicsCanvas
    measure::TextMeasure
    margin::Inset
    border::Inset
    padding::Inset
    margin_color::StyleColor
    border_color::StyleColor
    padding_color::StyleColor
    content_color::StyleColor
    label_text::StyleText         # node labels
    icon_text::StyleText          # node icon glyphs (own column)
    chevron_color::StyleColor                    # the mark that expands a node
    row_selected_color::StyleColor               # the band of the selected row
    layer_hovered_color::StyleColor              # over a hovered row, behind the band
    indent::Int                   # per-depth horizontal step
    chevron_column::Int           # width reserved for the expand chevron
    icon_column::Int              # width reserved for the icon glyph
    row_padding::Inset            # the space around the content of a row
    chevron_size::Int
    row_radius::Int               # corner radius of the hover and the selection band
    label_gap::Int                # between an icon column widened for a glyph and its label
    icon_size::Float64           # times the box of a named icon, one line of the label
    current_color::StyleColor     # the mark at the left edge of the row of the current page
    current_width::Int            # the width of that mark
    badge::Any                    # the badge printer: the pills of a row and the colors of the roles
    detail_text::StyleText        # the dim text after the label
    mark_background::StyleColor   # the disc behind a corner mark of an icon
end

WidgetTreeToGraphicsCanvas(theme; graphics_theme = nothing, measure,
                           margin = inset_default, border = inset_default, padding = inset_default,
                           margin_color = color_transparent, border_color = color_transparent,
                           padding_color = color_transparent, content_color = color_transparent,
                           label_text = _themed(StyleText, theme, _get_body_text),
                           icon_text = _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                           chevron_color = _themed(StyleColor, theme, t -> t.muted_foreground),
                           row_selected_color = _make_selected_row_color(graphics_theme),
                           layer_hovered_color = _themed(StyleColor, theme, _get_hover_layer),
                           indent = _themed(Int, theme, t -> t.indent),
                           chevron_column = _themed(Int, theme, t -> t.tree_chevron_column),
                           icon_column = _themed(Int, theme, t -> t.tree_icon_column),
                           row_padding = _themed(Inset, theme, t -> t.tree_row_padding),
                           chevron_size = _themed(Int, theme, t -> t.chevron),
                           row_radius = _themed(Int, theme, t -> t.radius_small),
                           label_gap = _themed(Int, theme, t -> t.label_gap),
                           icon_size = _themed(Float64, theme, t -> t.icon_size),
                           current_color = _themed(StyleColor, theme, t -> t.primary),
                           current_width = _themed(Int, theme, t -> t.stroke),
                           badge = WidgetBadgeToGraphicsCanvas(theme; measure),
                           detail_text = _themed(StyleText, theme, t -> StyleText(t.font, t.muted_foreground)),
                           mark_background = _themed(StyleColor, theme, t -> t.background)) =
    WidgetTreeToGraphicsCanvas(measure, margin, border, padding, margin_color, border_color, padding_color,
                               content_color, label_text, icon_text, chevron_color, row_selected_color,
                               layer_hovered_color, indent, chevron_column, icon_column, row_padding, chevron_size,
                               row_radius, label_gap, icon_size, current_color, current_width, badge, detail_text,
                               mark_background)

# A node is a WidgetTreeNode (icon + label + children) or a leaf label (String).
# A leaf reports an empty icon.
_tree_icon(node)  = node isa WidgetTreeNode ? node.icon : ""
_tree_badges(node) = node isa WidgetTreeNode ? node.badges : Any[]
_tree_detail(node) = node isa WidgetTreeNode ? node.detail : ""
_tree_tooltip(node) = node isa WidgetTreeNode ? node.tooltip : nothing
_tree_label(node) = node isa WidgetTreeNode ? string(node.label) : string(node)
# The children of a `WidgetTreeNode` are not read here: the caller reads them,
# and the tree reads them only for a drawn row and for an open node.
_tree_children(node) = node isa WidgetTreeNode ? node.children : nothing

# One row of the open tree, placed by arithmetic alone. `path` is the 1-based
# index chain from the roots down to the node (`[i]`, `[i, j]`, …), `depth` its
# level, and `y0`/`height` its band in content-local coordinates.
# `chevron_x0`/`chevron_x1` are the horizontal hit-box of its chevron, so the
# reader can tell a toggle from a select. A row holds no node: the node, and with
# it the label, the icon and whether the row has children, is read when the row
# is drawn.
struct WTreeRow
    path::Vector{Int}
    depth::Int
    chevron_x0::Int
    chevron_x1::Int
    y0::Int
    height::Int
end

# The rows of the open tree in order, the index of each path, the height of one
# row and of all of them. Every row is as high as the others, so the row under a
# point is arithmetic. Persisted on the iomap so the reader can hit-test clicks
# and resolve keyboard navigation.
struct WTreeGeometry
    rows::Vector{WTreeRow}
    index::Dict{Vector{Int},Int}
    row_height::Int
    total_h::Int
end

# The rows of a tree that scrolls itself, from its head: a lazy list whose links
# make the row after a row and the row before it when a walk first reaches them,
# so the tree makes the rows that the renderer and the readers reach and no
# others. The head is the row of the anchor of the tree. `built` gives
# the node of the list of each row that a walk made, by its path. Every row is as
# high as the others.
struct WTreeListGeometry
    head::Union{ListNode,Nothing}
    built::Dict{Vector{Int},ListNode}
    row_height::Int
end

# One row of the lazy list of rows: the row, its count from the head, and the
# place of its node among its siblings, so the walk steps to a sibling by one
# link: the collection that holds the node, its index there, its node of the list
# when the collection is a lazy list, and the row of its parent. A row holds no
# node: the walk reads the node of an open row only, and the node of any other row
# is read when the row is drawn.
struct WTreeListRow
    row::WTreeRow
    count::Int
    siblings::Any
    index::Int
    link::Any
    above::Union{WTreeListRow,Nothing}
end

# The node of the row `row` of a lazy list of rows.
_get_wtree_row_node(row::WTreeListRow) =
    row.link === nothing ? row.siblings[row.index] : row.link.value

# The child `i` of the collection `kids`, or `nothing` past its ends. A lazy list
# counts its children from its head.
function _find_tree_child(kids, i::Int)
    kids === nothing && return nothing
    if kids isa ListNode
        link = find_list_node(kids, i)
        return link === nothing ? nothing : link.value
    end
    1 <= i <= length(kids) ? kids[i] : nothing
end

# The place of the first child of `kids` as `(index, link)`, where `link` is its
# node of the list in a lazy list, or `nothing` for no child. It reads no child.
function _find_first_tree_child(kids)
    kids === nothing && return nothing
    kids isa ListNode && return (1, kids)
    isempty(kids) ? nothing : (1, nothing)
end

# The place of the sibling after the child at `index` of `kids`, whose node of the
# list is `link` in a lazy list, or `nothing` after the last. It reads no child.
function _find_next_tree_child(kids, index::Int, link)
    if link !== nothing
        following = link.next
        return following === nothing ? nothing : (index + 1, following)
    end
    index < length(kids) ? (index + 1, nothing) : nothing
end

# The lazy list of the rows of `w` from its head, or `nothing` for a tree with no
# root. The head is the row of the anchor of the tree while that row is in the open
# tree, else the row of the nearest node above it that is, else the first row.
# `place(path, depth, count)` places a row, and `built` takes the node of each row
# that a walk makes.
function _make_wtree_row_list(w::WidgetTree, expanded, place, built)
    anchor = w.anchor
    shown = anchor isa WTreeListRow ? _find_shown_anchor_row(w, expanded, anchor) :
                                      nothing
    if shown === nothing
        first = _find_first_tree_child(w.roots)
        first === nothing && return nothing
        (index, link) = first
        head = WTreeListRow(place([index], 0, 1), 1, w.roots, index, link, nothing)
    else
        head = WTreeListRow(place(shown.row.path, shown.row.depth, 1), 1, shown.siblings,
                            shown.index, shown.link, shown.above)
    end
    _make_wtree_list_node(expanded, place, built, head)
end

# The row of `anchor`, or of the nearest node above it, that is still in the open
# tree of `w`: a row is in it while its collection is the children of the node of
# the row above it, that node is open, and its index is inside the collection. So
# an anchor under a node that closed gives the row of that node. `nothing` when no
# row of the chain is in the tree.
function _find_shown_anchor_row(w::WidgetTree, expanded, anchor::WTreeListRow)
    chain = WTreeListRow[]
    at = anchor
    while at !== nothing
        push!(chain, at)
        at = at.above
    end
    shown = nothing
    for row in Iterators.reverse(chain)
        above = row.above
        siblings = above === nothing ? w.roots :
                   _tree_children(_get_wtree_row_node(above))
        row.siblings === siblings || break
        (above === nothing || above.row.path in expanded) || break
        (row.link !== nothing || row.index <= length(siblings)) || break
        shown = row
    end
    shown
end

# The node of the list of `row`, whose links make the row after it and the row
# before it when a walk first reads them.
function _make_wtree_list_node(expanded, place, built, row::WTreeListRow)
    list = ListNode(row)
    built[row.row.path] = list
    set_lazy_link!(list, :next, () -> begin
        following = _find_next_wtree_row(expanded, place, row)
        following === nothing && return nothing
        _make_wtree_list_node(expanded, place, built, following)
    end)
    set_lazy_link!(list, :prev, () -> begin
        preceding = _find_previous_wtree_row(expanded, place, row)
        preceding === nothing && return nothing
        _make_wtree_list_node(expanded, place, built, preceding)
    end)
    list
end

# The row before `row`: the last row under the sibling before it, else the row of
# its parent, or `nothing` before the first row. The last row under an open node
# that holds a lazy list of children is found by a walk to the end of that list.
function _find_previous_wtree_row(expanded, place, row::WTreeListRow)
    count = row.count - 1
    preceding = _find_previous_tree_child(row.siblings, row.index, row.link)
    if preceding === nothing
        above = row.above
        above === nothing && return nothing
        parent = place(above.row.path, above.row.depth, count)
        return WTreeListRow(parent, count, above.siblings, above.index, above.link,
                            above.above)
    end
    (index, link) = preceding
    sibling = place(vcat(row.row.path[1:end-1], index), row.row.depth, count)
    at = WTreeListRow(sibling, count, row.siblings, index, link, row.above)
    while at.row.path in expanded
        kids = _tree_children(_get_wtree_row_node(at))
        last = _find_last_tree_child(kids)
        last === nothing && break
        (index, link) = last
        child = place(vcat(at.row.path, index), at.row.depth + 1, count)
        at = WTreeListRow(child, count, kids, index, link, at)
    end
    at
end

# The place of the sibling before the child at `index` of `kids`, whose node of
# the list is `link` in a lazy list, or `nothing` before the first. The first child
# of a lazy list is its head, as `_find_first_tree_child` says, so a node before
# the head is no child. It reads no child.
function _find_previous_tree_child(kids, index::Int, link)
    index > 1 || return nothing
    link === nothing ? (index - 1, nothing) : (index - 1, link.prev)
end

# The place of the last child of `kids` as `(index, link)`, or `nothing` for no
# child. A lazy list is walked to its end.
function _find_last_tree_child(kids)
    kids === nothing && return nothing
    kids isa ListNode || return isempty(kids) ? nothing : (length(kids), nothing)
    (index, link) = (1, kids)
    while link.next !== nothing
        (index, link) = (index + 1, link.next)
    end
    (index, link)
end

# The row after `row`: the first child of its node when it is open, else its next
# sibling, else the next sibling of the nearest node above it, or `nothing` after
# the last row.
function _find_next_wtree_row(expanded, place, row::WTreeListRow)
    count = row.count + 1
    path = row.row.path
    if path in expanded
        kids = _tree_children(_get_wtree_row_node(row))
        first = _find_first_tree_child(kids)
        if first !== nothing
            (index, link) = first
            child = place(vcat(path, index), row.row.depth + 1, count)
            return WTreeListRow(child, count, kids, index, link, row)
        end
    end
    at = row
    while at !== nothing
        following = _find_next_tree_child(at.siblings, at.index, at.link)
        if following !== nothing
            (index, link) = following
            sibling = place(vcat(at.row.path[1:end-1], index), at.row.depth, count)
            return WTreeListRow(sibling, count, at.siblings, index, link, at.above)
        end
        at = at.above
    end
    nothing
end

# The node of the list of the row of `path`, when a walk made it, or `nothing`.
_find_wtree_list_node(geometry::WTreeListGeometry, path) =
    path === nothing ? nothing : get(geometry.built, path, nothing)

# The count of the row of `path` from the head of the rows, or `nothing` when
# the tree has no row for it.
_find_wtree_row_index(geometry::WTreeGeometry, path) = get(geometry.index, path, nothing)

function _find_wtree_row_index(geometry::WTreeListGeometry, path)
    node = _find_wtree_list_node(geometry, path)
    node === nothing ? nothing : node.value.count
end

# The node of the tree `w` at `path`. A lazy list of rows gives the node of a row
# that a walk made, so a reader finds the node of a row far down a lazy list of
# children without a walk from the head of that list.
_find_wtree_node(::WTreeGeometry, w::WidgetTree, path) = _wtree_node_at(w, path)

function _find_wtree_node(geometry::WTreeListGeometry, w::WidgetTree, path)
    link = _find_wtree_list_node(geometry, path)
    link === nothing ? _wtree_node_at(w, path) : _get_wtree_row_node(link.value)
end

# The height of all the rows: a lazy list of rows has none.
_get_wtree_rows_height(geometry::WTreeGeometry) = geometry.total_h
_get_wtree_rows_height(::WTreeListGeometry) = 0

# Whether an open node of `w` whose nodes above are open holds a lazy list of
# children, which has no count. It takes the open paths from the shortest, so it
# meets a node that holds a lazy list before an open path inside that list, and it
# reads no path inside a lazy list. It reads the count of the children of each
# other open node, so a change of them makes the rows again.
function _has_wtree_open_lazy_children(w::WidgetTree, expanded)
    holders = Vector{Int}[]
    for path in sort!(collect(expanded); by = length)
        is_inside(holder) =
            length(holder) < length(path) && path[1:length(holder)] == holder
        any(is_inside, holders) && continue
        all(k -> path[1:k] in expanded, 1:length(path) - 1) || continue
        kids = _tree_children(_wtree_node_at(w, path))
        kids isa ListNode ? push!(holders, path) : (kids === nothing || length(kids))
    end
    !isempty(holders)
end

# The count of the children in `kids`; a lazy list is walked to its end.
function _count_wtree_children(kids)
    kids === nothing && return 0
    kids isa ListNode || return length(kids)
    (count, link) = (1, kids.next)
    while link !== nothing
        (count, link) = (count + 1, link.next)
    end
    count
end

# Whether the row of `path` is in the open tree of `w`: its node exists and each
# node above it is open.
_is_wtree_row_shown(w::WidgetTree, path::Vector{Int}) =
    all(k -> path[1:k] in w.expanded, 1:length(path) - 1) &&
    _wtree_node_at(w, path) !== nothing

# The path of the row after the row of `path` in the open tree of `w`, from its
# nodes: the first child of an open node, else the next sibling, else the next
# sibling of the nearest node above, or `nothing` after the last row.
function _find_wtree_path_after(w::WidgetTree, path::Vector{Int}; expanded = w.expanded)
    kids = path in expanded ? _tree_children(_wtree_node_at(w, path)) : nothing
    _find_first_tree_child(kids) === nothing || return vcat(path, 1)
    at = path
    while !isempty(at)
        following = vcat(at[1:end-1], at[end] + 1)
        _wtree_node_at(w, following) === nothing || return following
        at = at[1:end-1]
    end
    nothing
end

# The path of the row before the row of `path`: the last row under the sibling
# before it, else its parent, or `nothing` before the first row.
function _find_wtree_path_before(w::WidgetTree, path::Vector{Int})
    path[end] == 1 && return length(path) == 1 ? nothing : path[1:end-1]
    before = vcat(path[1:end-1], path[end] - 1)
    while before in w.expanded
        count = _count_wtree_children(_tree_children(_wtree_node_at(w, before)))
        count == 0 && break
        before = vcat(before, count)
    end
    before
end

@iomap struct WidgetTreeToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    geometry::Cell
    width::Cell
    bare::Bool       # the rows of a tree that scrolls itself, with no box
    view_height::Any # the height of the rows that can show, or nothing
    box::Any
    label_column::Cell # the x of the label of a row from the start of its chevron
end

# ── Node-path ⇄ WidgetTree reference ─────────────────────────────────────────
# A node at path `[i, j, k]` is addressed `roots[i].children[j].children[k]`
# (a `FieldReferenceStep` + element `RangeReferenceStep` per level), mirroring how the
# table addresses `cells[r][c]`. These are the single source of truth shared by
# the selection band, the click reader, and the FileSystemToWidget mappers.

function _wtree_path_ref(path::Vector{Int}, k::Int=1)
    isempty(path) && return EmptyReference()
    field = k == 1 ? "roots" : "children"
    idx = path[k]
    tail = k == length(path) ? EmptyReference() : _wtree_path_ref(path, k + 1)
    ConcreteReference(FieldReferenceStep(field),
        ConcreteReference(RangeReferenceStep(idx - 1, idx), tail))
end

# The path of the node that `reference` names or that it goes on inside, as a caret
# in the label of the node does; `nothing` when it starts at no node.
function _find_wtree_node_prefix(reference)
    path = Int[]
    cur = reference
    name = "roots"
    while cur isa ConcreteReference && cur.head == FieldReferenceStep(name)
        t = cur.tail
        (t isa ConcreteReference && t.head isa RangeReferenceStep && is_element_reference_step(t.head)) || break
        push!(path, t.head.start + 1)
        cur = t.tail
        name = "children"
    end
    isempty(path) ? nothing : path
end

function _wtree_ref_path(reference)
    cur = reference
    path = Int[]
    first = true
    while cur isa ConcreteReference
        h = cur.head
        (h isa FieldReferenceStep && h.name == (first ? "roots" : "children")) || return nothing
        t = cur.tail
        (t isa ConcreteReference && t.head isa RangeReferenceStep && is_element_reference_step(t.head)) || return nothing
        push!(path, t.head.start + 1)
        cur = t.tail
        cur isa EmptyReference && return path
        first = false
    end
    isempty(path) ? nothing : path
end

# ── The label of a node ──────────────────────────────────────────────────────
# The label of a node is a text that the tree draws. It shows a part of the input
# of the tree: the field `label` of a `WidgetTreeNode`, and a node that is a plain
# value itself, as an item of a list. The rows of a tree are made one at a time,
# and a lazy tree makes rows with no end, so the tree keeps no list of its lines: a
# row draws the marks of its own label, and a reader finds the line of a row in
# the canvas of that row.

_make_widget_tree_label_part() = ConcreteReference(FieldReferenceStep("label"), EmptyReference())

# The part that the label of `node`, the node at `path`, shows, or `nothing` for a
# label that the tree draws from a document or a picture.
function _find_wtree_label_part(node, path::Vector{Int})
    node isa WidgetTreeNode &&
        return _is_drawn_value(node.label) ? concat_references(_wtree_path_ref(path), _make_widget_tree_label_part()) : nothing
    node === nothing || !_is_drawn_value(node) ? nothing : _wtree_path_ref(path)
end

# The path of the node, the part and the range of `reference` when it names the
# label of a node of `w` as a whole, or a caret or a range in it, as
# `_find_wtree_label_part` names the label: `(path, part, range)`, where `range` is
# `nothing` for the label as a whole. `nothing` for any other reference, such as a
# node itself.
function _split_wtree_label_reference(w::WidgetTree, geometry, reference)
    reference isa Reference || return nothing
    steps = collect(get_reference_steps(strip_reference_types(reference)))
    path = Int[]
    k = 1
    while k + 1 <= length(steps)
        field, index = steps[k], steps[k + 1]
        (field isa FieldReferenceStep && field.name == (isempty(path) ? "roots" : "children") &&
         index isa RangeReferenceStep && is_element_reference_step(index)) || break
        push!(path, index.start + 1)
        k += 2
    end
    isempty(path) && return nothing
    rest = steps[k:end]
    range = !isempty(rest) && last(rest) isa RangeReferenceStep ? last(rest) : nothing
    named = range === nothing ? length(rest) : length(rest) - 1
    (named == 0 && range === nothing) && return nothing
    part = _find_wtree_label_part(_find_wtree_node(geometry, w, path), path)
    part === nothing && return nothing
    given = foldr(ConcreteReference, steps[1:(k - 1 + named)]; init = EmptyReference())
    strip_reference_types(part) == given ? (path, part, range) : nothing
end

# The row of `path` in the open tree, or `nothing`.
function _find_wtree_row(geometry::WTreeGeometry, path)
    index = get(geometry.index, path, nothing)
    index === nothing ? nothing : geometry.rows[index]
end

function _find_wtree_row(geometry::WTreeListGeometry, path)
    link = _find_wtree_list_node(geometry, path)
    link === nothing ? nothing : link.value.row
end

# The path of the canvas of the row of `path` from the canvas of the tree, or
# `nothing` for a node with no row, such as one under a closed node.
function _find_wtree_row_place(iomap::WidgetTreeToGraphicsCanvasIoMap, path)
    row = _find_wtree_row_index(unwrap_cell(iomap.geometry), path)
    row === nothing && return nothing
    last = length(unwrap_cell(getfield(unwrap_cell(iomap.output), :elements)))
    ConcreteReference(FieldReferenceStep("elements"), ConcreteReference(RangeReferenceStep(last - 1, last),
        ConcreteReference(FieldReferenceStep("elements"),
            ConcreteReference(RangeReferenceStep(row - 1, row), EmptyReference()))))
end

# The canvas of the row of `path`, or `nothing`.
function _find_wtree_row_canvas(iomap::WidgetTreeToGraphicsCanvasIoMap, path)
    place = _find_wtree_row_place(iomap, path)
    place === nothing && return nothing
    canvas = unwrap_cell(evaluate_reference(unwrap_cell(iomap.output), place, nothing))
    canvas isa GraphicsCanvas ? canvas : nothing
end

# The line of the label of `row` and the canvas of the row that holds it, or
# `nothing` for a row whose label shows no part. The label is the text of the row
# that starts at the column of the labels.
function _find_wtree_label_line(iomap::WidgetTreeToGraphicsCanvasIoMap, row::WTreeRow)
    node = _find_wtree_node(unwrap_cell(iomap.geometry), iomap.input, row.path)
    part = _find_wtree_label_part(node, row.path)
    part === nothing && return nothing
    canvas = _find_wtree_row_canvas(iomap, row.path)
    canvas === nothing && return nothing
    x = row.chevron_x0 + unwrap_cell(iomap.label_column)
    elements = unwrap_cell(getfield(canvas, :elements))
    for k in 1:length(elements)
        element = unwrap_cell(elements[k])
        element isa GraphicsText && Int(unwrap_cell(getfield(element, :x))) == x &&
            return (DrawnTextLine(element, part, 0), canvas)
    end
    nothing
end

# The place in the canvas of the tree of the label of a node as a whole, its text,
# or of a caret or a range in it, its characters; `nothing` for any other reference.
function _map_wtree_label_forward(iomap::WidgetTreeToGraphicsCanvasIoMap, reference)
    geometry = unwrap_cell(iomap.geometry)
    split = _split_wtree_label_reference(iomap.input, geometry, reference)
    split === nothing && return nothing
    path, _, range = split
    row = _find_wtree_row(geometry, path)
    row === nothing && return nothing
    found = _find_wtree_label_line(iomap, row)
    found === nothing && return nothing
    line, canvas = found
    place = range === nothing ? _find_element_path(canvas, line.text) :
                                map_drawn_caret_forward([line], canvas, reference)
    place === nothing ? nothing : concat_references(_find_wtree_row_place(iomap, path), place)
end

# The path of the node that the selection of the tree names, or of the node whose
# label holds the selection; `nothing` for no node.
function _find_wtree_selected_path(iomap::WidgetTreeToGraphicsCanvasIoMap)
    w = iomap.input
    path = _wtree_ref_path(w.selection)
    path === nothing || return path
    split = _split_wtree_label_reference(w, unwrap_cell(iomap.geometry), w.selection)
    split === nothing ? nothing : first(split)
end

# The label of a node reads like the text of a control (`_read_drawn_control_text`):
# a plain click on it chooses the node (D12), and only a press with Alt reaches the
# text. A move on it names the character under the pointer, as a move on a text
# does, so the part under the pointer is the innermost part. A press and a move
# read the label of the row under them, and a drag and a key the label that holds
# the selection, in the frame of the canvas of that row. `nothing` for any other
# event and off the label.
function _read_wtree_label(p::WidgetTreeToGraphicsCanvas, iomap::WidgetTreeToGraphicsCanvasIoMap, evt)
    evt isa Union{MouseClick, MouseDown, MouseMove, DragMove, DragEnd, KeyDown, KeyPress} || return nothing
    evt isa Union{MouseClick, MouseDown} && !evt.modifiers.alt && return nothing
    geometry = unwrap_cell(iomap.geometry)
    row = if evt isa Union{MouseClick, MouseDown, MouseMove}
        _find_wtree_row_at(p, iomap, evt.y)
    else
        split = _split_wtree_label_reference(iomap.input, geometry, iomap.input.selection)
        split === nothing ? nothing : _find_wtree_row(geometry, first(split))
    end
    row === nothing && return nothing
    found = _find_wtree_label_line(iomap, row)
    found === nothing && return nothing
    line, canvas = found
    content_x, content_y = _get_content_offset(_get_box_geometry(iomap))
    shifted = shift_event_position(evt, -(content_x + Int(unwrap_cell(getfield(canvas, :x)))),
                                   -(content_y + Int(unwrap_cell(getfield(canvas, :y)))))
    if evt isa MouseMove
        caret = find_drawn_caret([line], canvas, shifted.x, shifted.y)
        return caret === nothing ? nothing : ReplaceMouseTargetOperation(annotate_reference_types(iomap.input, caret))
    end
    _read_drawn_control_text([line], canvas, iomap.input, shifted)
end

function print_document(p::WidgetTreeToGraphicsCanvas, recursion, w::WidgetTree,
                        ctx::PrinterContext)
    w.visible == false && return WidgetBoxIoMap(p, w, _empty_canvas(), _NO_BOX_GEOMETRY)
    _scrolls_rows_itself(w, ctx) && return _print_rows_pane(p, recursion, w, ctx)
    bare = _is_printed_as_rows(w, ctx)
    position = w.position::Point2D
    indent = p.indent
    chevron_column = p.chevron_column
    icon_column = p.icon_column
    chevron_size = p.chevron_size
    pad = p.row_padding
    box_geometry = _make_rows_box_geometry_cell(p, w, ctx)
    box = box_geometry[]
    colors = _get_box_colors(p, w)
    inset_width, inset_height = _get_inset_total(box)
    content_x, content_y = _get_content_offset(box)
    label_style = _get_state_text(p, w, :label)
    icon_style = _get_state_text(p, w, :icon)
    chevron_color = _get_state_color(p, w, :chevron)
    row_selected_color = _get_state_color(p, w, :row; state = :selected)
    _, line_height = _text_size(p.measure, label_style.font, "M")
    icon_size = scale_length(line_height, p.icon_size)
    avail_w = ctx === nothing ? nothing : get_exact_width(ctx)
    # The rows that show: a lazy list of rows is measured over them.
    visible_h = get_visible_height(ctx)

    # A named icon is a square of one line times `icon_size`. A tree whose roots
    # show one reserves a column that holds it and a gap, and rows as tall as the
    # larger of the icon and a line; a tree of plain labels keeps the column of its
    # theme and rows of one line. The roots decide, because a row below them is read
    # only when it is drawn, and every row takes the same column and height.
    shows_icons = Cell(@computation any(node -> _tree_icon(node) isa Union{Symbol,WidgetIcon}, w.roots))
    column = Cell(@computation shows_icons[] ? max(icon_column, icon_size + p.label_gap) : icon_column)
    line_box = Cell(@computation shows_icons[] ? max(line_height, icon_size) : line_height)

    # The rows of the open tree. The walk reads the children of an open node and
    # nothing of a closed one: a closed row is a path, and its node is read when
    # the renderer draws the row. Reading `w.expanded` here ties the rows to the
    # open nodes, so a chevron toggle walks again. Rows stay content-local; the
    # content offset is added where they are drawn and where a reader turns a
    # position into a row. A tree whose open nodes each count their children lays
    # out each row, so the renderer starts at the rows in view and the pane has the
    # extent of the rows. A tree that prints as the rows of its own pane, with an
    # open node that holds a lazy list of children, makes its rows as a lazy list
    # from the row of its anchor instead, so it makes the rows that a walk reaches
    # and no others; reading `w.anchor` here makes the rows again when a far scroll
    # moves the head.
    geometry = Cell(@computation begin
        expanded = w.expanded
        row_height = line_box[] + Int(pad.top[]) + Int(pad.bottom[])
        # The content of a row stands the side padding inside the row.
        row_left, _ = _get_row_side_padding(pad, w, ctx)
        if bare && _has_wtree_open_lazy_children(w, expanded)
            function place(path, depth, count)
                x = row_left + depth * indent
                WTreeRow(path, depth, x, x + chevron_column, (count - 1) * row_height,
                         row_height)
            end
            built = Dict{Vector{Int},ListNode}()
            head = _make_wtree_row_list(w, expanded, place, built)
            return WTreeListGeometry(head, built, row_height)
        end
        rows = WTreeRow[]
        index = Dict{Vector{Int},Int}()
        function visit(path, depth, node)
            x = row_left + depth * indent
            push!(rows, WTreeRow(path, depth, x, x + chevron_column, length(rows) * row_height, row_height))
            index[path] = length(rows)
            node === nothing && return
            kids = _tree_children(node)
            kids === nothing && return
            if kids isa ListNode
                (i, link) = (1, kids)
                while link !== nothing
                    child = vcat(path, i)
                    visit(child, depth + 1, child in expanded ? link.value : nothing)
                    (i, link) = (i + 1, link.next)
                end
            else
                for i in 1:length(kids)
                    child = vcat(path, i)
                    visit(child, depth + 1, child in expanded ? kids[i] : nothing)
                end
            end
        end
        roots = w.roots
        for i in 1:length(roots)
            visit([i], 0, [i] in expanded ? roots[i] : nothing)
        end
        WTreeGeometry(rows, index, row_height, length(rows) * row_height)
    end)

    # The height of all the rows; a lazy list of rows has none, so its pane walks to
    # the ends of the list.
    rows_height = Cell(@computation _get_wtree_rows_height(geometry[]))

    # The tree takes the width that its parent offers, and what holds the tree
    # clips a longer label. With no offer the tree is as wide as its widest row,
    # which reads the node of every row of the open tree, and at least the minimum
    # of its range, as a viewport gives its rows; a lazy list of rows is as wide as
    # the rows that a walk from its head to the edges of its view reaches, so it can
    # grow as a person scrolls.
    minimum_w = ctx === nothing ? nothing : ctx.minimum_width
    function measure_width()
        avail_w === nothing || return max(1, Int(avail_w[]) - inset_width)
        widest = 1
        row_right = _get_row_side_padding(pad, w, ctx)[2]
        function measure_row(row, node)
            label = _tree_label(node)
            label_width = first(_text_size(p.measure, label_style.font, label))
            row.chevron_x0 + chevron_column + column[] + label_width + measure_tail(node) + row_right
        end
        g = geometry[]
        if g isa WTreeListGeometry
            top = Int(w.scroll_position.y[])
            bottom = top + max(visible_h === nothing ? 0 : Int(visible_h[]), g.row_height)
            measure_link(link) =
                measure_row(link.value.row, _get_wtree_row_node(link.value))
            link = g.head
            while link !== nothing && link.value.row.y0 < bottom
                widest = max(widest, measure_link(link))
                link = link.next
            end
            link = g.head === nothing ? nothing : g.head.prev
            while link !== nothing && link.value.row.y0 + link.value.row.height > top
                widest = max(widest, measure_link(link))
                link = link.prev
            end
            return widest
        end
        for row in g.rows
            widest = max(widest, measure_row(row, _wtree_node_at(w, row.path)))
        end
        widest
    end
    width = Cell(@computation max(measure_width(), minimum_w === nothing ? 1 : Int(minimum_w[]) - inset_width))

    # What a row draws after its label: the glyphs of the facts of its document, its
    # detail, and its pills, each after a gap. `push_tail!` draws them from `x`, and
    # `measure_tail` answers their width.
    function push_tail!(elements, node, x::Int, row_height::Int, text_y::Int, icon_y::Int)
        for part in _tree_badges(node)
            part isa WidgetIcon || continue
            x += p.label_gap
            _push_decorated_icon!(elements, p.badge, part, x, icon_y, icon_size, icon_style.color,
                                  p.mark_background)
            x += icon_size
        end
        detail = _tree_detail(node)
        if !isempty(detail)
            x += p.label_gap
            _push_text!(elements, p.measure, p.detail_text.font, detail, x, text_y, p.detail_text.color)
            x += first(_text_size(p.measure, p.detail_text.font, detail))
        end
        for part in _tree_badges(node)
            part isa WidgetBadge || continue
            badge_box = _compute_box_geometry(p.badge, part, _NO_SPACE)
            badge_width, badge_height = _measure_badge(p.badge, part, badge_box)
            x += p.label_gap
            push!(elements, _make_canvas(x, (row_height - badge_height) ÷ 2,
                                         _build_badge_elements(p.badge, part, badge_box, badge_width,
                                                               badge_height)))
            x += badge_width
        end
        x
    end
    measure_tail(node) = push_tail!(Any[], node, 0, 0, 0, 0)

    # The band of a row: as wide as the tree, and as high as the row while `read`
    # answers the path of the row. A band reads the selection or the pointer in a
    # cell of its own, so a selection move redraws two bands and no label.
    function make_band(row::WTreeRow, color, read)
        band = GraphicsRect(0, 0, 0, 0; color = color, radius = p.row_radius)
        set_cell_computation!(getfield(band, :w), () -> Int32(width[]))
        set_cell_computation!(getfield(band, :h), () -> Int32(read() == row.path ? row.height : 0))
        band
    end

    # A canvas over a row that holds the marks of its label that `make` answers. It
    # reads the selection in a cell of its own, as a band does, so a selection move
    # makes the marks again and no other element of the row.
    make_label_marks(row::WTreeRow, make) =
        GraphicsCanvas(Cell(Int32(0)), Cell(Int32(0)), Cell(@computation Int32(width[])), Cell(Int32(row.height)),
                       CellVector(Computation(make)), layout_none, true, Cell(nothing))

    # The top of the row of `path` in the open tree, or 0 once the path is not in it.
    function get_row_top(path)
        g = geometry[]
        g isa WTreeGeometry || return Int32(0)
        i = get(g.index, path, nothing)
        i === nothing ? Int32(0) : Int32(g.rows[i].y0)
    end

    # The mark of the row of the current page: a bar at the left edge of the row, as
    # high as the row while the tree names the row as its current one. It reads
    # `current` in a cell of its own, so a move of the page redraws two marks.
    function make_current_mark(row::WTreeRow)
        mark = GraphicsRect(0, 0, Int32(p.current_width), 0; color = p.current_color, radius = 0)
        set_cell_computation!(getfield(mark, :h), () -> Int32(w.current == row.path ? row.height : 0))
        mark
    end

    # The canvas of each row that was drawn, kept by the path of the row. A toggle
    # computes the rows again, and a row that stays keeps its canvas: the top of
    # the canvas reads where its path is now. So a partial repaint paints a row
    # that moved at its old and its new place, and no row that kept its place. The
    # rows of the open tree are the keys of the list, and a path that leaves the
    # open tree leaves the cache.
    kept_rows = Dict{Vector{Int},GraphicsCanvas}()
    function make_row(row::WTreeRow)
        make = () -> make_row_canvas(row, () -> _wtree_node_at(w, row.path),
                                     Cell(@computation get_row_top(row.path)))
        get!(make, kept_rows, row.path)
    end
    function get_open_rows()
        g = geometry[]
        g isa WTreeGeometry || return WTreeRow[]
        filter!(entry -> haskey(g.index, entry.first), kept_rows)
        g.rows
    end

    # One row: a canvas at `top`, whose content the renderer reads only when it
    # draws the row. The content reads the node that `get_node` answers, and
    # whether the node has children: its own answer when it gives one, else a read
    # of its children. The chevron reads whether the row is open in a cell of its
    # own, so a toggle changes the glyph of a chevron and not the content of a row.
    # A row of a lazy list has a transparent band of its own behind everything, so
    # a press on the empty part of the row lands on the row.
    function make_row_canvas(row::WTreeRow, get_node, top::Cell; hit::Bool = false)
        content = CellVector(Computation(function ()
            node = get_node()
            result = Any[]
            if hit
                band = GraphicsRect(0, 0, 0, row.height; color = color_transparent,
                                    radius = 0)
                set_cell_computation!(getfield(band, :w), () -> Int32(width[]))
                push!(result, band)
            end
            push!(result,
                  make_band(row, p.layer_hovered_color, () -> _find_wtree_node_prefix(get_mouse_target(w))),
                  make_band(row, row_selected_color, () -> _wtree_ref_path(w.selection)),
                  make_current_mark(row))
            x = row.chevron_x0
            if _wtree_has_children(node)
                _push_open_chevron!(result, p.measure, x + chevron_column ÷ 2, row.height ÷ 2, chevron_size,
                                    chevron_color, () -> row.path in w.expanded)
            end
            icon = _tree_icon(node)
            text_y = Int(pad.top[]) + (line_box[] - line_height) ÷ 2
            icon_y = Int(pad.top[]) + (line_box[] - icon_size) ÷ 2
            if icon isa Union{Symbol,WidgetIcon}
                # A registered icon name: a glyph, tinted to the icon color, or to the
                # role of a decorated icon, with its corner marks.
                _push_decorated_icon!(result, p.badge, icon, x + chevron_column, icon_y, icon_size,
                                      icon_style.color, p.mark_background)
            elseif icon isa AbstractString && !isempty(icon)
                # A literal glyph string (e.g. an emoji), drawn as text.
                _push_text!(result, p.measure, icon_style.font, icon, x + chevron_column, text_y,
                            icon_style.color)
            end
            label = _tree_label(node)
            label_x = x + chevron_column + column[]
            at = length(result) + 1
            _push_text!(result, p.measure, label_style.font, label, label_x, text_y, label_style.color)
            push_tail!(result, node, label_x + first(_text_size(p.measure, label_style.font, label)),
                       row.height, text_y, icon_y)
            # A label that shows a part of the input records its line: the band of
            # the label as a whole or of a range in it goes behind the label, and
            # the caret on top of the row.
            part = _find_wtree_label_part(node, row.path)
            if part !== nothing
                line = DrawnTextLine(result[at], part, 0)
                insert!(result, at, make_label_marks(row, () -> _make_drawn_bands([line], w.selection,
                                                                                  row_selected_color)))
                push!(result, make_label_marks(row, () -> _make_drawn_caret_elements([line], w.selection)))
            end
            result
        end))
        GraphicsCanvas(Cell(Int32(0)), top,
                       Cell(@computation Int32(width[])),
                       Cell(Int32(row.height)), content, layout_none, true, Cell(nothing))
    end

    # The canvases of the rows: one for each row of the open tree, made at its first
    # read; or, for a lazy list of rows, one for each row that a walk first
    # reaches, at the place of the row below the head.
    laid_out_rows = CellVector(@computation(get_open_rows()); element = make_row)
    row_canvases = Cell(@computation begin
        g = geometry[]
        g isa WTreeListGeometry || return laid_out_rows
        g.head === nothing && return CellVector()
        function make_canvas(link, _, _, _)
            row = link.value
            top = Cell(Int32(row.row.y0))
            make_row_canvas(row.row, () -> _get_wtree_row_node(row), top; hit = true)
        end
        make_mapped_list(make_canvas, g.head)
    end)

    # The rows lie along the vertical axis without overlap, so the renderer draws
    # the rows between the edges of its clip, and a query of the size takes the
    # declared box and reads no row. The canvas of a row is made at its first
    # read, so a toggle makes the rows that the renderer reaches and no others.
    rows_canvas = GraphicsCanvas(Cell(Int32(content_x)), Cell(Int32(content_y)),
                                 Cell(@computation Int32(width[])),
                                 Cell(@computation Int32(rows_height[])),
                                 bare ? row_canvases : laid_out_rows,
                                 layout_vertical, false, Cell(nothing))

    # Whole-canvas transparent hit target. The tree hit-tests by *row band* (a whole
    # row is clickable/hoverable, not just its glyphs), but a parent container gates
    # routing on `hit_element_at`, which only fires over an actual element — so a tree
    # nested in a layout/tab would ignore clicks/hover on the empty part of a row.
    # A full-size (invisible) rect makes the whole canvas a hit target, matching the
    # top-level tree.
    # The tree is at least the minimum of its range on each axis. Its rows in its
    # own pane are as large as they are: the pane holds the view.
    least_w = (bare || ctx === nothing) ? nothing : ctx.minimum_width
    least_h = (bare || ctx === nothing) ? nothing : ctx.minimum_height
    outer_w = Cell(@computation Int32(max(width[] + inset_width, least_w === nothing ? 0 : Int(least_w[]))))
    outer_h = Cell(@computation Int32(max(rows_height[] + inset_height, least_h === nothing ? 0 : Int(least_h[]))))
    hit_target = GraphicsRect(0, 0, 0, 0; color = color_transparent, radius = 0)
    set_cell_computation!(getfield(hit_target, :w), () -> outer_w[])
    set_cell_computation!(getfield(hit_target, :h), () -> outer_h[])

    elements = CellVector(@computation begin
        # The hit target behind everything, then the box: margin, border, padding
        # and content, from the outside in (transparent and zero-width by default),
        # then the rows.
        result = Any[hit_target]
        bare || _push_box_parts!(result, box, colors, Int(outer_w[]) - inset_width, Int(outer_h[]) - inset_height)
        push!(result, rows_canvas)
        result
    end)

    # The rows that a pane of the tree shows stand at the origin of the pane; the
    # position of the tree places the canvas of the pane (`_print_rows_pane`).
    origin_x, origin_y = bare ? (0, 0) : _origin(position)
    canvas = GraphicsCanvas(Cell(Int32(origin_x)), Cell(Int32(origin_y)),
                            outer_w, outer_h,
                            elements, layout_none, true, Cell(nothing))
    WidgetTreeToGraphicsCanvasIoMap(p, w, canvas, geometry, width, bare, visible_h, box_geometry,
                                    Cell(@computation chevron_column + column[]))
end

# A row of the tree is a canvas of its own in the canvas of the rows, the last of
# the tree's elements; a node maps to its row by its index in the open tree. A node
# under a closed one has no row, and so no image. The label of a node, and a caret
# or a range in it, maps to its text in the row.
function map_reference_forward(::WidgetTreeToGraphicsCanvas, iomap::WidgetTreeToGraphicsCanvasIoMap, reference)
    reference isa Reference || return nothing
    reference = strip_reference_types(reference)
    reference isa ConcreteReference || return _map_self_forward(reference)
    label = _map_wtree_label_forward(iomap, reference)
    label === nothing || return label
    path = _wtree_ref_path(reference)
    path === nothing && return nothing
    _find_wtree_row_place(iomap, path)
end

map_reference_forward(::WidgetTreeToGraphicsCanvas, iomap, reference) = _map_child_forward(iomap, reference)
# A point on a row maps to its node, on its label too, the reference that a click
# there selects (D12).
function map_reference_backward(p::WidgetTreeToGraphicsCanvas, iomap, reference)
    point = find_reference_point(reference)
    (point === nothing || !(iomap isa WidgetTreeToGraphicsCanvasIoMap)) && return nothing
    _is_point_on_canvas(iomap.output, point) || return nothing
    row = _find_wtree_row_at(p, iomap, point.y)
    row === nothing ? nothing : _wtree_path_ref(row.path)
end

# The row of the tree at `y` of its canvas, or `nothing`.
_find_wtree_row_at(p::WidgetTreeToGraphicsCanvas, iomap::WidgetTreeToGraphicsCanvasIoMap, y::Int) =
    _wtree_row_at(iomap.geometry, y - _get_content_offset(_get_box_geometry(iomap))[2])

read_intent(p::WidgetTreeToGraphicsCanvas, recursion, change::Intent, iomap::WidgetRowsPaneIoMap) =
    _read_rows_pane(p, recursion, change, iomap; finish = answer -> _add_wtree_scroll_writes(iomap, answer))
read_gesture(::WidgetTreeToGraphicsCanvas, ::WidgetRowsPaneIoMap, evt; answer = nothing) = nothing

# How far from the head the row at the top may be before a tree moves the head of
# its lazy list of rows to it, as a table moves the head of its rows.
const _TREE_RELOCATION_DISTANCE = 200

# A scroll of the rows of a tree, with the write of the rows that its view shows
# after the scroll (`shown`). When the rows are a lazy list and the row at the top
# of the offset is more than `_TREE_RELOCATION_DISTANCE` rows from the head, the
# answer moves the head to that row instead: the anchor of the tree written to
# the row, and the offset less the place of the row, so the row stays at the same
# place on the screen and the walks of the renderer and of the readers stay
# short. Any other answer, as it is.
function _add_wtree_scroll_writes(iomap::WidgetRowsPaneIoMap, op)
    op isa Operation || return op
    # A fault barrier can wrap the pane and its content, as in the print of a window.
    pane = get_content_iomap(iomap.pane)
    pane isa WidgetScrollPaneToGraphicsCanvasIoMap || return op
    rows = get_content_iomap(pane.content_iomap)
    rows isa WidgetTreeToGraphicsCanvasIoMap || return op
    offset = _find_written_offset(op, pane.input)
    offset === nothing && return op
    (x, y) = (Int(offset.x[]), Int(offset.y[]))
    w = iomap.input
    geometry = rows.geometry
    view_height = last(_get_pane_scroll_view(get_iomap_projection(pane), pane))
    shown = _collect_wtree_view_paths(geometry, y, view_height)
    writes = shown == w.shown ? Any[] : Any[_write_view_state(w, "shown", shown)]
    top = geometry isa WTreeListGeometry ? _find_wtree_list_row_at(geometry, y) : nothing
    if top !== nothing && abs(top.count - 1) > _TREE_RELOCATION_DISTANCE
        is_other(o) = _find_written_offset(o, pane.input) === nothing
        others = op isa CompoundOperation ? filter(is_other, op.operations) : Any[]
        rebased = Point2D(x, y - top.row.y0)
        moves = Any[_write_view_state(w, "anchor", top),
                    _write_view_state(w, "scroll_position", rebased)]
        return CompoundOperation(Any[others..., moves..., writes...])
    end
    isempty(writes) ? op : CompoundOperation(Any[op, writes...])
end
map_reference_backward(::WidgetTreeToGraphicsCanvas, iomap::WidgetRowsPaneIoMap, reference) =
    _map_rows_pane_backward(iomap, reference)
map_reference_forward(::WidgetTreeToGraphicsCanvas, iomap::WidgetRowsPaneIoMap, reference) =
    _map_rows_pane_forward(iomap, reference)

# Gesture reader: a left click on a parent's chevron opens or closes it, otherwise
# selects the node under the cursor; ↑/↓ walk the flattened rows. The rules of the
# tree answer only when no part answered, and the default reader of a stage gives
# the gesture to them. Non-gestures return nothing: the tree is a leaf (no child ops
# bubble up to re-target).
#
# Per-instance gestures are consulted first — tree-level, then per-node — so a
# binding can add / override (shadow) / suppress; the built-in select / collapse /
# nav below is the fallback. A press that selects never acts, so it reads no
# binding, such as the double click that opens the file of a row, and opens or
# closes no row: the row under it is the answer. Nor does a press with Alt. Then
# the label of a node reads the event as the text of a control (`_read_wtree_label`):
# a press with Alt on it puts the caret there, and a key moves that caret.
function read_gesture(p::WidgetTreeToGraphicsCanvas, iomap::WidgetTreeToGraphicsCanvasIoMap, evt; answer = nothing)
    answer === nothing || return nothing
    _outside_widget(iomap, evt) && return nothing
    w = iomap.input
    if !(is_selection_press(evt) || evt isa MouseDown && evt.modifiers.alt)
        op = read_bound_gesture(w, evt)
        op === nothing || return op
        nop = _wtree_node_gesture(p, iomap, evt)
        nop === nothing || return nop
    end
    text = _read_wtree_label(p, iomap, evt)
    text === nothing || return text
    evt isa MouseDwell && return _read_wtree_row_dwell(p, iomap, evt)
    if evt isa MouseClick && evt.button === :left
        return _wtree_mouse_press(p, iomap, evt)
    elseif evt isa KeyDown
        return _wtree_key_navigate(iomap, evt)
    end
    return nothing
end

# Resolve the node at 1-based path `[i, j, …]`, mirroring the printer's flatten
# walk (`roots[i]`, then `children[j]`, …). Returns `nothing` for an out-of-range
# path or a leaf that has no such child level.
function _wtree_node_at(w::WidgetTree, path::Vector{Int})
    isempty(path) && return nothing
    coll = w.roots
    node = nothing
    for (level, i) in enumerate(path)
        node = _find_tree_child(coll, i)
        node === nothing && return nothing
        level < length(path) && (coll = _tree_children(node))
    end
    return node
end

# Whether `node` has children. For a node whose children are computed, this reads
# them: a folder reads its listing.
function _wtree_has_children(node)
    node isa WidgetTreeNode && node.has_children !== nothing && return node.has_children() === true
    kids = _tree_children(node)
    kids isa ListNode && return true
    kids !== nothing && !isempty(kids)
end

# The row under the content-local `y`, clamped into the rows, or `nothing` when
# the tree has no rows. Every row is as high as the others, so this is arithmetic.
function _wtree_row_at(geom::WTreeGeometry, y::Int)
    isempty(geom.rows) && return nothing
    geom.rows[clamp(fld(y, geom.row_height) + 1, 1, length(geom.rows))]
end

# In a lazy list of rows, the row that many links from the head, down or up, or
# `nothing` for a point above the first row or below the last one, where a lazy
# list of rows, which declares no height, has no row.
function _wtree_row_at(geometry::WTreeListGeometry, y::Int)
    row = _find_wtree_list_row_at(geometry, y)
    row === nothing ? nothing : row.row
end

function _find_wtree_list_row_at(geometry::WTreeListGeometry, y::Int)
    link = geometry.head
    link === nothing && return nothing
    steps = fld(y, geometry.row_height)
    for _ in 1:abs(steps)
        link = steps > 0 ? link.next : link.prev
        link === nothing && return nothing
    end
    link.value
end

# The paths of the rows that a view of `height` pixels shows at the offset `y`.
function _collect_wtree_view_paths(geometry::WTreeGeometry, y::Int, height::Int)
    count = length(geometry.rows)
    count == 0 && return Set{Vector{Int}}()
    first = clamp(fld(y, geometry.row_height) + 1, 1, count)
    last = clamp(fld(y + max(height, 1) - 1, geometry.row_height) + 1, 1, count)
    Set{Vector{Int}}(geometry.rows[k].path for k in first:last)
end

# In a lazy list of rows, the walk goes from the head to the row at `y`, and stops
# at an end of the rows, then down through the rows that the view crosses.
function _collect_wtree_view_paths(geometry::WTreeListGeometry, y::Int, height::Int)
    paths = Set{Vector{Int}}()
    link = geometry.head
    link === nothing && return paths
    steps = fld(y, geometry.row_height)
    for _ in 1:abs(steps)
        neighbor = steps > 0 ? link.next : link.prev
        neighbor === nothing && break
        link = neighbor
    end
    while link !== nothing && link.value.row.y0 < y + height
        row = link.value.row
        row.y0 + row.height > y && push!(paths, row.path)
        link = link.next
    end
    paths
end

# Per-node gesture consult: find the node targeted by `g` — the row under the
# pointer for a `MouseClick` (any button/modifier; the binding's own pattern does
# the matching), or the currently selected node for a `KeyDown` — and fire its
# `get_instance_gesture_bindings` against the enclosing tree's selection. A node has no
# `selection` of its own, hence the explicit-selection `read_bound_gesture`. The
# margin, the border and the padding belong to the tree, so a press there is
# clamped into the rows.
function _wtree_node_gesture(p::WidgetTreeToGraphicsCanvas, iomap::WidgetTreeToGraphicsCanvasIoMap, g)
    w = iomap.input
    geom = iomap.geometry
    path = nothing
    if g isa MouseClick
        _, content_y = _get_content_offset(_get_box_geometry(iomap))
        row = _wtree_row_at(geom, g.y - content_y)
        row === nothing || (path = row.path)
    elseif g isa Union{KeyDown, KeyPress}
        # A key goes to the selected node; Return gives its meaning by its KeyPress.
        path = _wtree_ref_path(w.selection)
    end
    path === nothing && return nothing
    node = _find_wtree_node(geom, w, path)
    node === nothing && return nothing
    return read_bound_gesture(node, g, w.selection)
end

# The tooltip of the row under a rest of the pointer, titled by its label and
# rooted under its node, as the mark of a cell of a table answers; `nothing` for a
# row whose node has no tooltip.
function _read_wtree_row_dwell(p::WidgetTreeToGraphicsCanvas, iomap::WidgetTreeToGraphicsCanvasIoMap,
                               g::MouseDwell)
    _, content_y = _get_content_offset(_get_box_geometry(iomap))
    row = _wtree_row_at(iomap.geometry, g.y - content_y)
    row === nothing && return nothing
    node = _find_wtree_node(iomap.geometry, iomap.input, row.path)
    tooltip = _as_tooltip_document(_tree_tooltip(node))
    tooltip === nothing && return nothing
    open = OpenTooltipOperation(Tuple{String,Document}[(_tree_label(node), tooltip)],
                                EmptyReference(), (g.x, g.y))
    reroot_operation(ReplaceViewStateOperation(open), Tuple(get_reference_steps(_wtree_path_ref(row.path))))
end

# A left click on the chevron of a row with children opens or closes it; anywhere
# else on a row selects it. A press on the margin, the border or the padding is
# clamped into the rows.
function _wtree_mouse_press(p::WidgetTreeToGraphicsCanvas, iomap::WidgetTreeToGraphicsCanvasIoMap, g::MouseClick)
    w = iomap.input
    content_x, _ = _get_content_offset(_get_box_geometry(iomap))
    row = _find_wtree_row_at(p, iomap, g.y)
    row === nothing && return nothing
    x = clamp(g.x - content_x, 0, max(0, iomap.width - 1))
    node = _find_wtree_node(iomap.geometry, w, row.path)
    if !is_selection_press(g) && row.chevron_x0 <= x < row.chevron_x1 && _wtree_has_children(node)
        return _wtree_toggle_expanded(iomap, row.path)
    end
    ReplaceSelectionOperation(_wtree_path_ref(row.path))
end

# Toggle `path`'s membership in the tree's set of open nodes. Stores a *new* Set
# so the backing cell invalidates and the geometry thunk re-flattens. An open or
# a closed row is view state, so a history does not record it.
function _wtree_toggle_expanded(iomap::WidgetTreeToGraphicsCanvasIoMap, path::Vector{Int})
    w = iomap.input
    next = copy(w.expanded)
    path in next ? delete!(next, path) : push!(next, path)
    write = _write_view_state(w, "expanded", next)
    moves = something(_make_wtree_toggle_moves(iomap, path, next), Any[])
    shown = _collect_wtree_toggle_view_paths(iomap, path, next)
    is_new = shown !== nothing && shown != w.shown
    is_new && push!(moves, _write_view_state(w, "shown", shown))
    isempty(moves) ? write : CompoundOperation(Any[write, moves...])
end

# The paths of the rows that the view of a tree that scrolls itself shows after a
# toggle of the row of `path` with the open nodes `next`: the rows above it in the
# view stay, the row stays where it was pressed, and the rows after it follow the
# open nodes `next` down to the bottom of the view. `nothing` for a tree with no
# view, or when the row has no place.
function _collect_wtree_toggle_view_paths(iomap::WidgetTreeToGraphicsCanvasIoMap,
                                          path::Vector{Int}, next)
    (iomap.bare && iomap.view_height !== nothing) || return nothing
    w = iomap.input
    geometry = iomap.geometry
    view_height = Int(iomap.view_height)
    y = Int(w.scroll_position.y[])
    if geometry isa WTreeListGeometry
        link = _find_wtree_list_node(geometry, path)
        link === nothing && return nothing
        (row, top) = (link.value, link.value.row.y0)
    else
        index = get(geometry.index, path, nothing)
        index === nothing && return nothing
        (row, top) = (_make_wtree_path_row(w, path), geometry.rows[index].y0)
    end
    # Rows that are laid out after the toggle start at the offset that the pane
    # clamps to their new height.
    if !_has_wtree_open_lazy_children(w, next)
        place = geometry isa WTreeListGeometry ?
                _count_wtree_rows_before(w, next, path) * geometry.row_height - top : 0
        return _collect_wtree_laid_out_view_paths(w, next, y + place, view_height,
                                                  geometry.row_height)
    end
    paths = top > y ? _collect_wtree_view_paths(geometry, y, top - y) : Set{Vector{Int}}()
    place(at, depth, count) = WTreeRow(at, depth, 0, 0, 0, 0)
    bottom = top + geometry.row_height
    while row !== nothing && bottom - geometry.row_height < y + view_height
        push!(paths, row.row.path)
        row = _find_next_wtree_row(next, place, row)
        bottom += geometry.row_height
    end
    paths
end

# What a toggle of the row of `path` writes beside the open nodes `next` in a tree
# whose rows are, or become, a lazy list: the row stays where the person pressed
# it. When the rows stay or become a lazy list, the row is the head, and the
# offset is less its place; when they become laid out, the anchor goes, and the
# offset is less its place now and plus its place in the laid-out rows. `nothing`
# for a tree whose rows stay laid out.
function _make_wtree_toggle_moves(iomap::WidgetTreeToGraphicsCanvasIoMap,
                                  path::Vector{Int}, next)
    iomap.bare || return nothing
    w = iomap.input
    geometry = iomap.geometry
    lazy = geometry isa WTreeListGeometry
    becomes_lazy = _has_wtree_open_lazy_children(w, next)
    (lazy || becomes_lazy) || return nothing
    if lazy
        link = _find_wtree_list_node(geometry, path)
        link === nothing && return nothing
        (row, top) = (link.value, link.value.row.y0)
    else
        index = get(geometry.index, path, nothing)
        index === nothing && return nothing
        (row, top) = (_make_wtree_path_row(w, path), geometry.rows[index].y0)
    end
    offset = w.scroll_position
    (x, y) = (Int(offset.x[]), Int(offset.y[]))
    if becomes_lazy
        return Any[_write_view_state(w, "anchor", row),
                   _write_view_state(w, "scroll_position", Point2D(x, y - top))]
    end
    place = _count_wtree_rows_before(w, next, path) * geometry.row_height
    Any[_write_view_state(w, "anchor", nothing),
        _write_view_state(w, "scroll_position", Point2D(x, y - top + place))]
end

# The row of `path` in the open tree of `w` as a row of a lazy list, with its
# place among its siblings at each level, made from the nodes. A row of laid-out
# rows has no lazy list on its path, so each level is an index.
function _make_wtree_path_row(w::WidgetTree, path::Vector{Int})
    (above, siblings) = (nothing, w.roots)
    for level in eachindex(path)
        index = path[level]
        link = siblings isa ListNode ? find_list_node(siblings, index) : nothing
        place = WTreeRow(path[1:level], level - 1, 0, 0, 0, 0)
        above = WTreeListRow(place, 0, siblings, index, link, above)
        siblings = _tree_children(_get_wtree_row_node(above))
    end
    above
end

# The paths of the rows that a view of `height` pixels shows at the offset `y` of
# the laid-out rows of `w` with the open nodes `expanded`, which hold no lazy list
# of children, with the offset clamped to the rows as the pane clamps it.
function _collect_wtree_laid_out_view_paths(w::WidgetTree, expanded, y::Int, height::Int,
                                            row_height::Int)
    first = _find_first_tree_child(w.roots)
    first === nothing && return Set{Vector{Int}}()
    (rows, at) = (Vector{Int}[], [first[1]])
    while at !== nothing
        push!(rows, at)
        at = _find_wtree_path_after(w, at; expanded)
    end
    top = clamp(y, 0, max(0, length(rows) * row_height - height))
    from = fld(top, row_height) + 1
    to = min(length(rows), fld(top + max(height, 1) - 1, row_height) + 1)
    Set{Vector{Int}}(rows[from:to])
end

# The count of the rows before the row of `path` in the open tree of `w` with the
# open nodes `expanded`, which hold no lazy list of children.
function _count_wtree_rows_before(w::WidgetTree, expanded, path::Vector{Int})
    first = _find_first_tree_child(w.roots)
    first === nothing && return 0
    (count, at) = (0, [first[1]])
    while at !== nothing && at != path
        (count, at) = (count + 1, _find_wtree_path_after(w, at; expanded))
    end
    count
end

# Up and Down move the selection by one row. With no modifier, Right opens a closed
# node and goes into an open one, Left closes an open node and goes up from any
# other, Home and End go to the first and the last row, and Page Up and Page Down
# move by the rows that the view holds. A key that the label of a node does not
# take while the selection is in it moves from that node.
function _wtree_key_navigate(iomap::WidgetTreeToGraphicsCanvasIoMap, g::KeyDown)
    w = iomap.input
    selected = _find_wtree_selected_path(iomap)
    if g.key in (:up, :down)
        path = _find_wtree_neighbor_path(iomap.geometry, w, selected, g.key === :down)
    elseif _has_any_modifier_key(g.modifiers)
        return nothing
    elseif g.key in (:right, :left)
        selected === nothing && return nothing
        node = _find_wtree_node(iomap.geometry, w, selected)
        node === nothing && return nothing
        is_open = selected in w.expanded && _wtree_has_children(node)
        if g.key === :right
            _wtree_has_children(node) || return nothing
            is_open || return _wtree_toggle_expanded(iomap, selected)
            path = _find_wtree_path_after(w, selected)
        else
            is_open && return _wtree_toggle_expanded(iomap, selected)
            path = length(selected) > 1 ? selected[1:(end - 1)] : nothing
        end
    elseif g.key === :home
        path = _find_first_tree_child(w.roots) === nothing ? nothing : [1]
    elseif g.key === :end
        geometry = iomap.geometry
        # A lazy list of rows can have no end, so End goes to the last row only of
        # rows that are laid out.
        path = geometry isa WTreeGeometry && !isempty(geometry.rows) ? geometry.rows[end].path : nothing
    elseif g.key in (:page_up, :page_down)
        selected === nothing && return nothing
        path = selected
        for _ in 1:_count_wtree_page_rows(iomap)
            step = g.key === :page_down ? _find_wtree_path_after(w, path) : _find_wtree_path_before(w, path)
            step === nothing && break
            path = step
        end
    else
        return nothing
    end
    path === nothing ? nothing : ReplaceSelectionOperation(_wtree_path_ref(path))
end

_has_any_modifier_key(modifiers) = modifiers.ctrl || modifiers.shift || modifiers.alt || modifiers.meta

# How many rows Page Up and Page Down move: the rows that the view of the tree
# holds, less one, so one row of the page before stays in view. The view is the
# height of the tree that can show, else the canvas of the tree.
function _count_wtree_page_rows(iomap::WidgetTreeToGraphicsCanvasIoMap)
    row_height = iomap.geometry.row_height
    row_height > 0 || return 1
    max(1, Int(something(iomap.view_height, iomap.output.h)) ÷ row_height - 1)
end

# The path of the row after the row of `path` (`down`), or before it: the first
# row when the tree has no row of `path`, and the row itself at an end of the
# rows. `nothing` for a tree with no row.
function _find_wtree_neighbor_path(geometry::WTreeGeometry, w, path, down::Bool)
    isempty(geometry.rows) && return nothing
    index = path === nothing ? 0 : get(geometry.index, path, 0)
    count = length(geometry.rows)
    next = down ? (index == 0 ? 1 : min(count, index + 1)) : max(1, index - 1)
    geometry.rows[next].path
end

# In a lazy list of rows the neighbour of a row that a walk made is one link away,
# and the neighbour of any other row comes from the nodes and the open paths of
# the tree.
function _find_wtree_neighbor_path(geometry::WTreeListGeometry, w::WidgetTree, path,
                                   down::Bool)
    geometry.head === nothing && return nothing
    link = _find_wtree_list_node(geometry, path)
    if link !== nothing
        neighbor = down ? link.next : link.prev
        return (neighbor === nothing ? link : neighbor).value.row.path
    end
    first_path = geometry.head.value.row.path
    (path === nothing || !_is_wtree_row_shown(w, path)) && return first_path
    neighbor = down ? _find_wtree_path_after(w, path) : _find_wtree_path_before(w, path)
    neighbor === nothing ? path : neighbor
end

# ── Factory ────────────────────────────────────────────────────────────────


"""
    WidgetToGraphics(; measure, theme = WidgetTheme(), graphics_theme = nothing, text_theme = nothing)

Build a recursive type-dispatching projection that maps any `WidgetDocument`
subtree to a `GraphicsCanvas`. `measure` ([`TextMeasure`](@ref)) is used for all
text sizing. `theme` is a [`WidgetTheme`](@ref) and `graphics_theme` a
[`GraphicsTheme`](@ref), each scaled or not; `nothing` takes the default graphics
theme. Every widget printer holds the styles that it reads from them, and none
holds a theme. A builder of an editor passes the scaled themes of its
`Appearance`, so every widget of the editor follows its scales; an interface with
no scales passes a theme as it is. The fonts of the widgets come only from the
theme: each is a role of the font theme of the appearance, so a projection that
needs larger text scales the fonts of its appearance.

`text_theme` is a [`TextTheme`](@ref), scaled or not, whose caret and band the text of
a widget draws with; `nothing` takes the default text theme.

The dispatch draws the text of a widget with one rule, `TextView`: a widget prints a
view of its text, which holds the caret and the look (the wrap and the line
spacing), and the rule nests the printer of the view over a word wrapping and a
printer of the lines of `text_theme`.
"""
function WidgetToGraphics(; measure::TextMeasure, theme = WidgetTheme(), graphics_theme = nothing,
                          text_theme = nothing)
    widgets = TypeDispatchingProjection(
        WidgetInsertion  => WidgetInsertionToGraphicsCanvas(theme; measure = measure),
        WidgetLabel      => WidgetLabelToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetText       => WidgetTextToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetCheckbox   => WidgetCheckboxToGraphicsCanvas(theme; measure = measure),
        WidgetButton     => WidgetButtonToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetLink       => WidgetLinkToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetTooltip    => WidgetTooltipToGraphicsCanvas(theme; measure = measure),
        WidgetContextMenu => WidgetContextMenuToGraphicsCanvas(theme),
        WidgetDialog     => WidgetDialogToGraphicsCanvas(theme; measure = measure),
        WidgetMenu       => WidgetMenuToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetMenuItem   => WidgetMenuItemToGraphicsCanvas(theme; measure = measure),
        WidgetToolbarItem => WidgetToolbarItemToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetComposite  => WidgetCompositeToGraphicsCanvas(theme; graphics_theme),
        WidgetShell      => WidgetShellToGraphicsCanvas(theme),
        WidgetTitlePane  => WidgetTitlePaneToGraphicsCanvas(theme; measure = measure),
        WidgetSplitPane  => WidgetSplitPaneToGraphicsCanvas(theme),
        WidgetTabbedPane => WidgetTabbedPaneToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetScrollPane => WidgetScrollPaneToGraphicsCanvas(theme; measure = measure),
        WidgetTransformPane => WidgetTransformPaneToGraphicsCanvas(theme; measure = measure),
        WidgetToolbar    => WidgetToolbarToGraphicsCanvas(theme; measure = measure),
        WidgetStatusBar  => WidgetStatusBarToGraphicsCanvas(theme; measure = measure),
        WidgetScrollBar  => WidgetScrollBarToGraphicsCanvas(theme),
        WidgetBadge      => WidgetBadgeToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetIcon       => WidgetIconToGraphicsCanvas(theme; measure = measure),
        WidgetSeparator  => WidgetSeparatorToGraphicsCanvas(theme),
        WidgetCard       => WidgetCardToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetSwitch     => WidgetSwitchToGraphicsCanvas(theme; measure = measure),
        WidgetProgressBar => WidgetProgressBarToGraphicsCanvas(theme),
        WidgetProgressRing => WidgetProgressRingToGraphicsCanvas(theme; measure = measure),
        WidgetSlider     => WidgetSliderToGraphicsCanvas(theme),
        WidgetRadioGroup => WidgetRadioGroupToGraphicsCanvas(theme; measure = measure),
        WidgetAvatar     => WidgetAvatarToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetAlert      => WidgetAlertToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetSkeleton   => WidgetSkeletonToGraphicsCanvas(theme),
        WidgetSwatch     => WidgetSwatchToGraphicsCanvas(theme),
        WidgetHighlight  => WidgetHighlightToGraphicsCanvas(theme),
        WidgetToggle      => WidgetToggleToGraphicsCanvas(theme; measure = measure),
        WidgetToggleGroup => WidgetToggleGroupToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetSelect      => WidgetSelectToGraphicsCanvas(theme; measure = measure),
        WidgetSpinBox     => WidgetSpinBoxToGraphicsCanvas(theme; measure = measure),
        WidgetList        => WidgetListToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetOption      => WidgetOptionToGraphicsCanvas(theme; measure = measure),
        WidgetTextarea    => WidgetTextareaToGraphicsCanvas(theme; measure = measure),
        WidgetAccordion   => WidgetAccordionToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetFactGroup   => WidgetFactGroupToGraphicsCanvas(theme; graphics_theme, measure = measure),
        WidgetTable       => WidgetTableToGraphicsCanvas(theme; graphics_theme),
        WidgetTree        => WidgetTreeToGraphicsCanvas(theme; graphics_theme, measure = measure),
    )
    # Widgets embed layouts (a composite or a table holds a GridLayout), so the
    # recursion renders an embedded layout without an outer layout dispatcher.
    # A layout draws the ring around a child selected as a whole with the
    # graphics theme.
    TypeDispatchingProjection(vcat(widgets.dispatch,
        LayoutToGraphics(; theme = graphics_theme).dispatch,
        Pair{Type,Any}[TextView => NestingProjection(
            TextViewToGraphicsCanvas(; theme = text_theme),
            ChainingProjection(WordWrapping(; measure),
                               TextBlockToGraphicsCanvas(; measure, theme = text_theme)))]))
end

# ── A route gives a child the point in its own frame ───────────────────────
#
# A container that a route passes moves the point of a pointer gesture into the
# frame of the child that the route reaches, and the positions of the answer
# back, as for a gesture that it gives to the child at the point. Most
# containers keep the place of each child in an `(x, y, child_iomap)` entry; a
# pane, a context menu and an accordion move the point as their own readers do.

const _PlacingWidgetProjection = Union{
    WidgetTooltipToGraphicsCanvas, WidgetMenuToGraphicsCanvas,
    WidgetCompositeToGraphicsCanvas, WidgetTitlePaneToGraphicsCanvas,
    WidgetSplitPaneToGraphicsCanvas, WidgetTabbedPaneToGraphicsCanvas,
    WidgetToolbarToGraphicsCanvas, WidgetCardToGraphicsCanvas,
    WidgetFactGroupToGraphicsCanvas, WidgetMenuItemToGraphicsCanvas}

ProjectionModule.read_child_by_route(::_PlacingWidgetProjection, recursion, change::Intent,
                                     iomap, child) =
    read_routed_entry_child(recursion, change, child;
                            entries = _get_route_entries(iomap.child_iomaps))

# A tabbed pane places the content of each tab, and the close button of each tab
# where the strip draws it.
function ProjectionModule.read_child_by_route(p::WidgetTabbedPaneToGraphicsCanvas, recursion,
                                              change::Intent,
                                              iomap::WidgetTabbedPaneToGraphicsCanvasIoMap, child)
    entries = Any[_get_route_entries(iomap.child_iomaps)...]
    w = iomap.input
    if w isa WidgetTabbedPane
        g = _get_strip_geometry(p, w, iomap)
        scroll = _tab_scroll_offset(w, g, g.view_w)
        for (tab, cim) in zip(g.tabs, getfield(iomap, :close_iomaps)[])
            box = _get_tab_button_box(g, tab)
            (cim === nothing || box === nothing) || push!(entries, (box[1] - scroll, box[2], cim))
        end
    end
    read_routed_entry_child(recursion, change, child; entries)
end

function ProjectionModule.read_child_by_route(::WidgetDialogToGraphicsCanvas, recursion,
                                              change::Intent,
                                              iomap::WidgetDialogToGraphicsCanvasIoMap, child)
    entries = Any[iomap.button_entries...]
    iomap.content_entry === nothing || pushfirst!(entries, iomap.content_entry)
    read_routed_entry_child(recursion, change, child; entries)
end

# The entries of a container, whether its IoMap holds them bare or in a cell.
_get_route_entries(entries::AbstractCell) = _get_route_entries(entries[])
_get_route_entries(entries) = entries

# A pane moves the point past its content origin and its scroll.
function ProjectionModule.read_child_by_route(p::WidgetScrollPaneToGraphicsCanvas, recursion,
                                              change::Intent,
                                              iomap::WidgetScrollPaneToGraphicsCanvasIoMap, child)
    child === iomap.content_iomap ||
        return read_routed_intent(get_iomap_projection(child), recursion, change, child)
    read_routed_child_in_frame(recursion, change, child;
                               move_in = (x, y) -> _find_scroll_pane_local_point(p, iomap, Int(x), Int(y)),
                               move_out = (x, y) -> _find_scroll_pane_point(p, iomap, Int(x), Int(y)))
end

# A transform pane moves the point through the inverse of its transform.
function ProjectionModule.read_child_by_route(p::WidgetTransformPaneToGraphicsCanvas, recursion,
                                              change::Intent,
                                              iomap::WidgetTransformPaneToGraphicsCanvasIoMap,
                                              child)
    child === iomap.content_iomap ||
        return read_routed_intent(get_iomap_projection(child), recursion, change, child)
    M = getfield(iomap.input, :transform)[]::AffineTransform
    cox, coy = _get_content_offset(_get_box_geometry(iomap))
    move_out(x, y) = begin
        px, py = apply_affine_transform(M, Float64(x), Float64(y))
        (round(Int, px) + cox, round(Int, py) + coy)
    end
    read_routed_child_in_frame(recursion, change, child;
                               move_in = (x, y) -> _find_transform_pane_local_point(p, iomap, x, y),
                               move_out)
end

function ProjectionModule.read_child_by_route(p::WidgetContextMenuToGraphicsCanvas, recursion,
                                              change::Intent,
                                              iomap::WidgetContextMenuToGraphicsCanvasIoMap, child)
    child === iomap.child_iomap ||
        return read_routed_intent(get_iomap_projection(child), recursion, change, child)
    dx, dy = _get_context_menu_child_offset(p, iomap)
    read_routed_child_in_frame(recursion, change, child;
                               move_in = (x, y) -> (x - dx, y - dy),
                               move_out = (x, y) -> (x + dx, y + dy))
end

function ProjectionModule.read_child_by_route(::WidgetAccordionToGraphicsCanvas, recursion,
                                              change::Intent,
                                              iomap::WidgetAccordionToGraphicsCanvasIoMap, child)
    entry = iomap.body_entry
    (entry !== nothing && last(entry) === child) ||
        return read_routed_intent(get_iomap_projection(child), recursion, change, child)
    dx, dy = _get_accordion_body_offset(iomap, entry)
    read_routed_child_in_frame(recursion, change, child;
                               move_in = (x, y) -> (x - dx, y - dy),
                               move_out = (x, y) -> (x + dx, y + dy))
end

# ── The rows of the gesture help ─────────────────────────────────────────────
#
# A container gives the query of the gesture help to its children, and lists no row
# of its own: the tooltip and the menu of a widget are its dwell and its right click,
# which the rules of the level read, but the row of a command is the row of the part
# that the command runs on.
read_gesture(::WidgetCompositeToGraphicsCanvas, ::WidgetChildrenIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetTooltipToGraphicsCanvas, ::WidgetChildrenIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetMenuToGraphicsCanvas, ::WidgetChildrenIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetTitlePaneToGraphicsCanvas, ::WidgetChildrenIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetToolbarToGraphicsCanvas, ::WidgetChildrenIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetShellToGraphicsCanvas, ::WidgetChildrenIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetSplitPaneToGraphicsCanvas, ::WidgetChildrenIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetContextMenuToGraphicsCanvas, ::WidgetContextMenuToGraphicsCanvasIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetDialogToGraphicsCanvas, ::WidgetDialogToGraphicsCanvasIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetScrollPaneToGraphicsCanvas, ::WidgetScrollPaneToGraphicsCanvasIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetTransformPaneToGraphicsCanvas, ::WidgetTransformPaneToGraphicsCanvasIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetTabbedPaneToGraphicsCanvas, ::WidgetTabbedPaneToGraphicsCanvasIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetAccordionToGraphicsCanvas, ::WidgetAccordionToGraphicsCanvasIoMap, ::CollectIntents; answer = nothing) = nothing
read_gesture(::WidgetTableToGraphicsCanvas, ::WidgetTableToGraphicsCanvasIoMap, ::CollectIntents; answer = nothing) = nothing

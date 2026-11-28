# Fragment of `GraphModule` — the shape of a vertex: the box that the engine
# places around a content, the outline that the drawing paints around that box,
# where a line from the inside leaves the outline, and where a side port of a
# curved edge stands on it.
#
# An outline is the box of a vertex with the padding of the drawing, as a
# `NamedTuple` `(shape, x, y, w, h)`. A `:rounded`, a `:rectangle` and a `:note`
# outline is its rectangle, and a line leaves it where it leaves the rectangle.
# The other outlines are inside their rectangle, and a line leaves them where the
# test of the inside says.

# The shapes of a vertex, and the shapes whose outline is the rectangle of the box.
const _VERTEX_SHAPES = (:rounded, :rectangle, :stadium, :circle, :diamond, :note, :start, :end)
const _BOXED_SHAPES = (:rounded, :rectangle, :note)

# The shape of `vertex`, and an `ArgumentError` for a shape that the drawing does
# not know. An entry that is no vertex has the box of today.
function _get_vertex_shape(vertex)
    vertex isa GraphVertex || return :rounded
    shape = vertex.shape
    shape in _VERTEX_SHAPES || throw(ArgumentError(
        "GraphVertex: the shape is one of $(join(repr.(_VERTEX_SHAPES), ", ")), " *
        "got $(repr(shape))."))
    shape
end

# Whether a vertex of `shape` shows its content. A `:start` and an `:end` vertex
# are a mark, and show none.
_shows_vertex_content(shape::Symbol) = !(shape === :start || shape === :end)

# The size of the box that the engine places for a content of `w` × `h` in a
# vertex of `shape`: a box that the outline holds the content in, with the content
# in the middle. A `:start` and an `:end` vertex have a box of no size, and the
# drawing paints their dot in its padding.
function _compute_shape_size(shape::Symbol, w::Integer, h::Integer)
    shape in _BOXED_SHAPES && return (Int(w), Int(h))
    shape === :stadium && return (w + h ÷ 2, Int(h))
    if shape === :circle
        d = ceil(Int, hypot(w, h))
        return (d, d)
    end
    # A square diamond holds a box of `w` × `h` when its half diagonal is `(w + h) / 2`.
    shape === :diamond && return (w + h, w + h)
    (0, 0)
end

# Where the content of `cw` × `ch` stands in the box of `w` × `h` of a vertex of
# `shape`, from the corner of the box: in the middle of a box that its shape made
# larger, and at the corner of any other box.
function _get_content_inset(shape::Symbol, w, h, cw, ch)
    shape in _BOXED_SHAPES && return (0, 0)
    (max(0, (w - cw) ÷ 2), max(0, (h - ch) ÷ 2))
end

# The outline that the drawing paints for the box `box` of a vertex of `shape`.
function _get_drawn_outline(shape::Symbol, box, style)
    x, y, w, h = _get_drawn_rim(box, style)
    (; shape, x, y, w, h)
end

_get_outline_rim(outline) = (outline.x, outline.y, outline.w, outline.h)

# Whether the point `(px, py)` is inside `outline`. A point on the outline is
# outside.
function _is_inside_outline(outline, px, py)
    shape = outline.shape
    shape in _BOXED_SHAPES && return _is_inside_rim(_get_outline_rim(outline), px, py)
    x, y, w, h = _get_outline_rim(outline)
    cx, cy = x + w / 2, y + h / 2
    shape === :diamond && return abs(px - cx) / (w / 2) + abs(py - cy) / (h / 2) < 1
    if shape === :stadium
        r = h / 2
        abs(py - cy) < r || return false
        x + r <= px <= x + w - r && return true
        end_x = px < cx ? x + r : x + w - r
        return hypot(px - end_x, py - cy) < r
    end
    hypot(px - cx, py - cy) < min(w, h) / 2
end

# The fraction of the way from `p` to `q` where a segment that starts inside
# `outline` leaves it. An outline that is not its rectangle halves the segment 32
# times, which places the point far closer than a pixel.
function _compute_outline_exit(outline, p, q)
    outline.shape in _BOXED_SHAPES && return _compute_rim_exit(_get_outline_rim(outline), p, q)
    _is_inside_outline(outline, q...) && return 1.0
    low, high = 0.0, 1.0
    for _ in 1:32
        middle = (low + high) / 2
        if _is_inside_outline(outline, _get_point_between(p, q, middle)...)
            low = middle
        else
            high = middle
        end
    end
    high
end

# The point of `outline` that the port `point` on the side of its rectangle with
# the outward direction `normal` stands for: where the line from the middle line of
# the outline to `point` leaves the outline.
function _project_port_onto_outline(outline, point, normal)
    outline.shape in _BOXED_SHAPES && return point
    x, y, w, h = _get_outline_rim(outline)
    inner = normal[1] == 0 ? (Float64(point[1]), y + h / 2) : (x + w / 2, Float64(point[2]))
    round.(Int, _get_point_between(inner, point, _compute_outline_exit(outline, inner, point)))
end

# The elements that paint `outline`: its fill and its border, `border_width` wide
# in `border_color`. The first element stands for the vertex. A `:note` folds its
# top right corner; a `:start` is a dot in the color of an edge; an `:end` is a
# ring around such a dot.
function _make_outline_elements(outline, style; fill, border_color, border_width)
    shape = outline.shape
    x, y, w, h = _get_outline_rim(outline)
    cx, cy = x + w ÷ 2, y + h ÷ 2
    if shape === :rounded || shape === :rectangle || shape === :stadium
        radius = shape === :rounded ? style.node_radius : shape === :stadium ? h ÷ 2 : 0
        return Any[GraphicsRect(x, y, w, h; color = fill, radius, border_width, border_color)]
    elseif shape === :circle
        return Any[GraphicsCircle(cx, cy, min(w, h) ÷ 2; color = fill, border_width, border_color)]
    elseif shape === :diamond
        return Any[GraphicsPolygon(Tuple{Int,Int}[(cx, y), (x + w, cy), (cx, y + h), (x, cy)];
                                   color = fill, border_width, border_color)]
    elseif shape === :note
        fold = min(style.node_padding, w ÷ 4, h ÷ 4)
        corner = Tuple{Int,Int}[(x + w - fold, y), (x + w - fold, y + fold), (x + w, y + fold)]
        return Any[GraphicsPolygon(Tuple{Int,Int}[(x, y), (x + w - fold, y), (x + w, y + fold),
                                                  (x + w, y + h), (x, y + h)];
                                   color = fill, border_width, border_color),
                   GraphicsPolyline(corner; color = border_color, width = border_width)]
    elseif shape === :start
        return Any[GraphicsCircle(cx, cy, min(w, h) ÷ 2; color = style.edge, border_width, border_color)]
    end
    radius = min(w, h) ÷ 2
    Any[GraphicsCircle(cx, cy, radius; color = fill, border_width, border_color),
        GraphicsCircle(cx, cy, radius ÷ 2; color = style.edge)]
end

# The points of the loop of an edge from a vertex to itself: a cubic Bézier curve
# that leaves `outline` at a third of the side `side`, `:right` or `:bottom`, comes
# back at two thirds of it, and stands out `size` from it.
function _compute_loop_points(outline, side::Symbol, size)
    x, y, w, h = _get_outline_rim(outline)
    normal = side === :bottom ? (0.0, 1.0) : (1.0, 0.0)
    ports = side === :bottom ? ((x + w / 3, Float64(y + h)), (x + 2w / 3, Float64(y + h))) :
                               ((Float64(x + w), y + h / 3), (Float64(x + w), y + 2h / 3))
    leave, back = (_project_port_onto_outline(outline, round.(Int, port), normal) for port in ports)
    # A cubic curve reaches three quarters of the way to its two control points.
    reach = 4 * size / 3
    Tuple{Int,Int}[leave, round.(Int, leave .+ reach .* normal), round.(Int, back .+ reach .* normal), back]
end

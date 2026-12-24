# Fragment of `GraphModule`.
#
# Graph → GraphLayout projection. The chicken-and-egg step: **sizing precedes
# placement.**
#
# For each `GraphVertex` the projection recurses its `content` through `recursion`
# to a `GraphicsCanvas` and reads its `w`/`h` cells — the vertex's intrinsic size
# (reactive: a size change invalidates the layout) — and makes it the box that the
# shape of the vertex holds it in. It measures the label of each edge and the
# title of each group the same way. It collects constraints, runs the `GraphLayoutEngine` (memoized on topology
# + sizes + constraints), and builds a `GraphLayout` whose
# `VertexLayout`/`EdgeLayout`/`GroupLayout` cells hold the engine's positions,
# routes and group boxes.
#
# A `VertexLayout.vertex` field carries the **original `GraphVertex`** (by
# identity), so the downstream `GraphLayoutToGraphicsCanvas` projection recurses the same
# content again to draw it, and selection round-trips: `vertices[i]` ↔
# `vertex_layouts[i].vertex` (tutorial School A — peel the one step this projection
# owns and delegate the tail through the same field unchanged).
# IoMap carrying the per-vertex content iomaps (used only for sizing — the
# content is *not* re-rooted into the output here; the original vertex rides in
# `VertexLayout.vertex`). Shaped like ChildrenIoMap for the mappers.
@iomap struct GraphGraphToGraphLayoutIoMap
    projection::Any
    input::Any
    output::Any
    child_iomaps::Cell
end

"""
    GraphGraphToGraphLayout(engine = make_deferred_layout_engine(); extent = nothing,
                            border = 0, constraints = nothing)

Size the vertices, place them, and build the `GraphLayout`.

The default engine is the one that defers its choice to the time of the layout:
`FruchtermanReingoldLayout`, or an engine that a package registered.

`extent` is the box the view has room for, as `(width, height)`, and `border` is
the inset kept inside it. They live on the projection rather than on the engine,
because a projection is what a view builds: the same graph in two panes is two
projections and two extents. Naming no extent asks for an unbounded placement.

`constraints` is `nothing`, or a function of the graph that answers a
`Vector{GraphConstraint}`. It is a function because a constraint names a vertex,
and the vertices are known only once there is a document. It is read inside the
layout cell, so a constraint derived from a reactive field re-runs the layout
when that field changes. The engine gets these constraints first and
`graph.constraints` after them, so a pin of the graph wins over a pin of the
projection.
"""
struct GraphGraphToGraphLayout <: Projection
    engine::GraphLayoutEngine
    extent::Union{Nothing,Tuple{Int,Int}}
    border::Int
    constraints::Any
end

# @optional: the layout engine stands first, as the algorithm the pipeline runs;
# the rest is its chrome.
GraphGraphToGraphLayout(engine::GraphLayoutEngine = make_deferred_layout_engine();
                        extent = nothing, border::Integer = 0, constraints = nothing) =
    GraphGraphToGraphLayout(engine,
                            extent === nothing ? nothing :
                                (Int(extent[1]), Int(extent[2])),
                            Int(border), constraints)

# The context of a part of a graph that the graph prints through its recursion:
# the content of a vertex or the label of an edge. It offers no room on either
# axis, so the part takes the size that it needs. A part that fills the room it
# gets, such as a table, would otherwise take all the room that the host offers
# the graph, and push the other vertices out of the view.
_make_graph_part_context(ctx, document, steps...) =
    with_exact_size(make_child_context(ctx, document, steps...); width = nothing, height = nothing)

# The vertices, by `objectid`, that a `:pin` or a `:start` of `constraints` places.
_collect_placed_vertices(constraints::Vector) =
    Set{UInt}(objectid(constraint.target) for constraint in constraints
              if constraint.kind === :pin || constraint.kind === :start)

# A `:start` at its last corner for each vertex of `graph` in `corners`, when
# `engine` takes a start. A vertex in `placed` has a place already, and gets none.
function _make_kept_starts(engine::GraphLayoutEngine, graph::GraphGraph, corners::IdDict,
                           placed::Set{UInt})
    (isempty(corners) || !(:start in get_supported_constraint_kinds(engine))) &&
        return GraphConstraint[]
    GraphConstraint[GraphConstraint(vertex, :start, corners[vertex])
                    for vertex in layout_vertices(graph)
                    if haskey(corners, vertex) && !(objectid(vertex) in placed)]
end

# The corner of each vertex of `graph` that the engine placed by itself: a vertex
# in `placed` is left out.
function _collect_vertex_corners(graph::GraphGraph, positions::Dict, placed::Set{UInt})
    corners = IdDict{Any,Tuple{Int,Int}}()
    for vertex in layout_vertices(graph)
        objectid(vertex) in placed && continue
        position = get(positions, objectid(vertex), nothing)
        position === nothing || (corners[vertex] = (position[1], position[2]))
    end
    corners
end

_canvas_wh(im) = begin
    o = im === nothing ? nothing : im.output
    o isa GraphicsCanvas ? (Int(o.w), Int(o.h)) : (60, 30)
end

# The space that a group keeps around its vertices and its inner groups when the
# engine places no box for it.
const _GROUP_MARGIN = 20

# The box of each group of `groups` (`_collect_layout_groups`), by its index: the
# box that the engine placed for it, or else the box around its vertices and the
# boxes of its inner groups, `_GROUP_MARGIN` larger on each side, with room for
# its title, whose size `sizes` holds, at the top. A group with nothing in it is
# the box of its title.
function _compute_group_boxes(groups, positions::Dict, sizes::Dict)
    boxes = Vector{NTuple{4,Int}}(undef, length(groups))
    index_of = IdDict{Any,Int}(entry.group => k for (k, entry) in enumerate(groups))
    m = _GROUP_MARGIN
    # An inner group comes after the group that holds it, so the loop goes from the end.
    for k in length(groups):-1:1
        group = groups[k].group
        placed = get(positions, objectid(group), nothing)
        if placed !== nothing
            boxes[k] = placed
            continue
        end
        tw, th = get(sizes, objectid(group), (0, 0))
        hull = nothing
        for vertex in group.vertices
            box = get(positions, objectid(vertex), nothing)
            box === nothing || (hull = _join_boxes(hull, box))
        end
        for inner in group.groups
            j = get(index_of, inner, 0)
            j > k && (hull = _join_boxes(hull, boxes[j]))
        end
        if hull === nothing
            boxes[k] = (0, 0, tw + 2m, th + 2m)
        else
            x, y, w, h = hull
            width = max(w, tw) + 2m
            boxes[k] = (x + w ÷ 2 - width ÷ 2, y - m - th, width, h + 2m + th)
        end
    end
    boxes
end

function print_document(p::GraphGraphToGraphLayout, recursion, graph::GraphGraph,
                        ctx::PrinterContext)
    iomap_cell = Cell(nothing)

    # Recurse each vertex's content to measure its intrinsic size. Reactive: a
    # content edit that changes w/h re-runs the layout cell below.
    child_iomaps = Cell(@computation begin
        n = length(graph.vertices)
        ims = Any[]
        for i in 1:n
            v = graph.vertices[i]
            content = v isa GraphVertex && _shows_vertex_content(_get_vertex_shape(v)) ?
                      getfield(v, :content)[] : nothing
            if content !== nothing
                push!(ims, print_child(recursion, content, _make_graph_part_context(ctx, graph, (@reference_step vertices), (@reference_step [i]), (@reference_step content))))
            else
                push!(ims, nothing)
            end
        end
        ims
    end)

    # Recurse the label of each edge, to measure it: an engine can give it room.
    label_iomaps = Cell(@computation begin
        out = Any[]
        for j in 1:length(graph.edges)
            e = graph.edges[j]
            label = e isa GraphEdge ? getfield(e, :label)[] : nothing
            push!(out, label === nothing ? nothing :
                       print_child(recursion, label, _make_graph_part_context(ctx, graph, (@reference_step edges), (@reference_step [j]), (@reference_step label))))
        end
        out
    end)

    # Recurse the title of each group, to measure it: the box of a group holds its
    # title at the top.
    title_iomaps = Cell(@computation Any[
        entry.group.title === nothing ? nothing :
            print_child(recursion, entry.group.title,
                        _make_graph_part_context(ctx, graph, entry.steps..., FieldReferenceStep("title")))
        for entry in _collect_layout_groups(graph)])

    # The corner of each vertex that the last run of the engine placed by itself.
    # The next run starts each of them there, so a change of a size moves only the
    # boxes that overlap after it, and a new vertex is placed among the others. A
    # vertex that a constraint placed keeps no corner, so the undo of a drop puts
    # it back where the engine places it. A new print starts with no corner, and
    # lays out the graph from the start.
    last_corners = Ref(IdDict{Any,Tuple{Int,Int}}())

    # Run the engine (keyed on the live sizes + topology + constraints). Held in
    # one cell so it re-runs only when a size, the vertex/edge list or a
    # constraint changes.
    placed = Cell(@computation begin
        ims = child_iomaps[]
        n = length(graph.vertices)
        sizes = Dict{UInt,Tuple{Int,Int}}()
        for i in 1:n
            v = graph.vertices[i]
            v isa GraphVertex || continue
            sizes[objectid(v)] = _compute_shape_size(_get_vertex_shape(v),
                                                     _canvas_wh(i <= length(ims) ? ims[i] : nothing)...)
        end
        vertex_count = length(sizes)
        labels = label_iomaps[]
        for j in 1:length(graph.edges)
            e = graph.edges[j]
            label = j <= length(labels) ? labels[j] : nothing
            (e isa GraphEdge && label !== nothing) && (sizes[objectid(e)] = _canvas_wh(label))
        end
        groups = _collect_layout_groups(graph)
        titles = title_iomaps[]
        for (k, entry) in enumerate(groups)
            title = k <= length(titles) ? titles[k] : nothing
            sizes[objectid(entry.group)] = title === nothing ? (0, 0) : _canvas_wh(title)
        end
        # Which engine really runs is decided inside this cell, because an engine
        # that defers its choice reads the vertex count to make it.
        engine = resolve_layout_engine(p.engine, vertex_count)
        # The graph's own constraints come last, so a pin that the person dropped
        # wins over a pin of the projection, and both win over the last corners.
        given = vcat(p.constraints === nothing ? GraphConstraint[] : p.constraints(graph),
                     graph.constraints)
        placed_by_given = _collect_placed_vertices(given)
        constraints = vcat(_make_kept_starts(engine, graph, last_corners[], placed_by_given), given)
        positions, routes = layout_graph(engine, graph, sizes, constraints;
                                         extent = p.extent, border = p.border)
        last_corners[] = _collect_vertex_corners(graph, positions, placed_by_given)
        (positions, routes, layout_engine_name(engine), _compute_group_boxes(groups, positions, sizes),
         get_supported_constraint_kinds(engine))
    end)

    vertex_layouts = CellVector(@computation begin
        positions = placed[][1]
        n = length(graph.vertices)
        out = Any[]
        for i in 1:n
            v = graph.vertices[i]
            v isa GraphVertex || continue
            x, y, w, h = get(positions, objectid(v), (0, 0, 60, 30))
            push!(out, VertexLayout(v, x, y, w, h))
        end
        out
    end)

    # The engine places the label of an edge when it answers a box for the edge.
    edge_layouts = CellVector(@computation begin
        positions, routes = placed[][1], placed[][2]
        n = length(graph.edges)
        out = Any[]
        for i in 1:n
            e = graph.edges[i]
            e isa GraphEdge || continue
            route = get(routes, objectid(e), Tuple{Int,Int}[])
            push!(out, EdgeLayout(; edge = e, route, label_box = get(positions, objectid(e), nothing)))
        end
        out
    end)

    group_layouts = CellVector(@computation begin
        boxes = placed[][4]
        Any[GroupLayout(entry.group, boxes[k]...)
            for (k, entry) in enumerate(_collect_layout_groups(graph)) if k <= length(boxes)]
    end)

    # The highlights pass through as derived cells. They are read by the
    # renderer only, so changing one repaints without disturbing `child_iomaps`
    # or `placed` — the expensive engine run stays cached across a highlight
    # change, which is what makes a live current-state marker affordable.
    layout = GraphLayout(vertex_layouts, edge_layouts,
        Cell(@computation something(graph.direction, :tb)), Cell(40), Cell(60),
        Cell(@computation graph.highlight_vertex),
        Cell(@computation graph.highlight_edge),
        Cell(@computation placed[][3]),
        Cell(graph), Cell(nothing), Cell(nothing), Cell(nothing), group_layouts,
        Cell(@computation placed[][5]),
        Cell(@computation let im = iomap_cell[]
            im === nothing ? nothing : map_reference_forward(p, im, graph.selection)
        end),
        Cell(@computation map_mouse_target_forward(graph, path -> let im = iomap_cell[]
            im === nothing ? nothing : map_reference_forward(p, im, path)
        end)))

    iomap = GraphGraphToGraphLayoutIoMap(p, graph, layout, child_iomaps)
    iomap_cell[] = iomap
    iomap
end

# vertices[i].rest... ↔ vertex_layouts[i].vertex.rest..., and the same for an edge:
# edges[i].rest... ↔ edge_layouts[i].edge.rest... A group, and a group inside
# it, is its place in the list of all groups: groups[i].groups[j].rest... ↔
# group_layouts[k].group.rest...
# The content sub-tree rides unchanged under `.vertex`, so no per-child iomap
# delegation is needed here.
function map_reference_forward(::GraphGraphToGraphLayout, iomap, reference)
    @reference_case reference begin
        ∅ => @reference ::GraphLayout
        ::GraphGraph.vertices[i].rest... => (@reference ::GraphLayout.vertex_layouts::CellVector[i]::VertexLayout.vertex.^(rest))
        ::GraphGraph.edges[i].rest... => (@reference ::GraphLayout.edge_layouts::CellVector[i]::EdgeLayout.edge.^(rest))
        ::GraphGraph.groups[i].rest... => _map_group_reference_forward(iomap.input, i, rest)
        __ => nothing
    end
end

# The path `groups[i].rest` of `graph` as a path from the layout: the group that the
# path names, through the groups inside `groups[i]` that it goes into, is
# `group_layouts[k].group`, and the rest of the path follows.
function _map_group_reference_forward(graph::GraphGraph, i::Int, rest)
    1 <= i <= length(graph.groups) || return nothing
    group = graph.groups[i]
    while true
        inner = @reference_case rest begin
            ::GraphGroup.groups[j].tail... => (j, tail)
            __ => nothing
        end
        inner === nothing && break
        j, rest = inner
        (group isa GraphGroup && 1 <= j <= length(group.groups)) || return nothing
        group = group.groups[j]
    end
    k = findfirst(entry -> entry.group === group, _collect_layout_groups(graph))
    k === nothing && return nothing
    @reference ::GraphLayout.group_layouts::CellVector[k]::GroupLayout.group.^(rest)
end

# The path `group_layouts[k].group.rest` of the layout as a path from `graph`: the
# path of the `k`-th group, with the type of each node from the graph, and the rest.
function _map_group_reference_backward(graph::GraphGraph, k::Int, rest)
    groups = _collect_layout_groups(graph)
    1 <= k <= length(groups) || return nothing
    concat_references(annotate_reference_types(graph, extend_reference(EmptyReference(), groups[k].steps...)),
                      rest)
end

# The path of the graph gets the type of each node from the graph itself. A part
# that got its gesture by a route, as a part of a drag does, answers through the
# drawing with the steps of the route and no node types, and a path that goes on
# from here must name every one.
function map_reference_backward(::GraphGraphToGraphLayout, iomap, reference)
    @reference_case reference begin
        ∅ => @reference ::GraphGraph
        ::GraphLayout.vertex_layouts[i].vertex.rest... => (@reference iomap.input vertices[i].^(rest))
        ::GraphLayout.edge_layouts[i].edge.rest... => (@reference iomap.input edges[i].^(rest))
        ::GraphLayout.group_layouts[k].group.rest... => _map_group_reference_backward(iomap.input, k, rest)
        __ => nothing
    end
end

"""
    GraphToGraphLayout(; engine=make_deferred_layout_engine(), extent=nothing,
                       border=0, constraints=nothing)

Convenience: the type-dispatching graph→layout projection. The default engine
defers its choice to the time of the layout; pass `GridEmbedding()` for a grid,
or an `AdaptagramsLayout` (when available) for the native engine.
"""
function GraphToGraphLayout(; engine::GraphLayoutEngine=make_deferred_layout_engine(),
                            extent = nothing, border::Integer = 0,
                            constraints = nothing)
    GraphGraphToGraphLayout(engine; extent = extent, border = border,
                            constraints = constraints)
end

# The layered engine: the ranks of the vertices, the order of each rank, the places
# of the boxes and of the groups, and the four directions.

using ProjecturedGraph.GraphModule: GraphConstraint, GraphEdge, GraphGraph,
    GraphGraphToGraphLayout, GraphGroup, GraphLayoutToGraphicsCanvas, GraphVertex,
    LayeredLayout, get_supported_constraint_kinds, layout_engine_name, layout_graph,
    layout_vertices
using ProjecturedJSON.JsonModule: JsonString
using ProjecturedKernel.CellModule: unwrap_cell
using ProjecturedKernel.ProjectionModule: print_document
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, NestingProjection
using ProjecturedPlatform.StyleModule: FixedMeasure

# A graph of `count` vertices and the edges `pairs` between them by their numbers,
# with a box of 60 × 30 for each vertex, as `(graph, vertices, edges, sizes)`.
function _glt_make_graph(count, pairs; direction = nothing)
    vertices = [GraphVertex(JsonString("v$i")) for i in 1:count]
    edges = [GraphEdge(vertices[a], vertices[b]) for (a, b) in pairs]
    graph = GraphGraph(vertices, edges; direction)
    (graph, vertices, edges, Dict{UInt,Tuple{Int,Int}}(objectid(v) => (60, 30) for v in vertices))
end

_glt_centre(positions, vertex) = (box = positions[objectid(vertex)]; (box[1] + box[3] / 2, box[2] + box[4] / 2))

_glt_holds(big, small) = big[1] <= small[1] && big[2] <= small[2] &&
                         small[1] + small[3] <= big[1] + big[3] && small[2] + small[4] <= big[2] + big[4]

# The top-left corner of the drawing of `positions` and `routes`: of the boxes and
# of the bends of the routes.
function _glt_find_top_left(positions, routes)
    points = vcat([box[1:2] for box in values(positions)], [point for route in values(routes) for point in route])
    (minimum(first, points), minimum(last, points))
end

_glt_overlap(a, b) = !(a[1] + a[3] <= b[1] || b[1] + b[3] <= a[1] || a[2] + a[4] <= b[2] || b[2] + b[4] <= a[2])

# The crossings of the polylines `routes` of `edges`: two segments of two edges with
# no common vertex that cross each other.
function _glt_count_crossings(edges, routes)
    side(p, q, r) = sign((q[1] - p[1]) * (r[2] - p[2]) - (q[2] - p[2]) * (r[1] - p[1]))
    crosses(a, b, c, d) = side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0
    count = 0
    for i in eachindex(edges), j in (i + 1):length(edges)
        e, f = edges[i], edges[j]
        any(v -> v === f.source || v === f.target, (e.source, e.target)) && continue
        r, s = routes[objectid(e)], routes[objectid(f)]
        count += sum(crosses(r[k], r[k + 1], s[l], s[l + 1]) for k in 1:(length(r) - 1), l in 1:(length(s) - 1))
    end
    count
end

function test_layered_layout()

@testset "the layered engine says what it is and takes no constraint" begin
    @test layout_engine_name(LayeredLayout()) === :layered
    @test get_supported_constraint_kinds(LayeredLayout()) == ()
    graph, vertices, _, sizes = _glt_make_graph(2, [(1, 2)])
    @test_throws ArgumentError layout_graph(LayeredLayout(), graph, sizes,
                                            [GraphConstraint(vertices[1], :pin, (0, 0))])
    positions, routes = layout_graph(LayeredLayout(), GraphGraph(GraphVertex[], GraphEdge[]), Dict(), [])
    @test isempty(positions) && isempty(routes)
    getfield(graph, :direction)[] = :diagonal
    @test_throws ArgumentError layout_graph(LayeredLayout(), graph, sizes, [])
end

@testset "each edge that is not turned back goes from a lower rank to a higher one" begin
    # A diamond, a long edge from its top to its bottom, and a tail.
    graph, vertices, edges, sizes = _glt_make_graph(5, [(1, 2), (1, 3), (2, 4), (3, 4), (1, 4), (4, 5)])
    positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
    y(i) = _glt_centre(positions, vertices[i])[2]
    @test all(y(a) < y(b) for (a, b) in [(1, 2), (1, 3), (2, 4), (3, 4), (1, 4), (4, 5)])
    # The rank is the longest path that reaches a vertex.
    @test y(2) == y(3)
    @test y(1) < y(2) < y(4) < y(5)
    # The long edge bends where it crosses the rank of 2 and 3, and passes beside them.
    long = routes[objectid(edges[5])]
    bends = [point for point in long if point[2] == round(Int, y(2))]
    @test length(bends) == 1
    @test all(!_glt_overlap((bends[1][1], bends[1][2], 1, 1), positions[objectid(vertices[i])]) for i in (2, 3))
    # A route goes from the centre of its source, out of a port and its stub, to the
    # stub and the port of its target and its centre.
    @test length(long) == 7
    @test all(length(routes[objectid(edges[k])]) == 6 for k in (1, 2, 3, 4, 6))

    # A cycle: the walk from the first vertex turns back the edge from 3 to 1.
    graph, vertices, edges, sizes = _glt_make_graph(4, [(1, 2), (2, 3), (3, 1), (3, 4)])
    positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
    cycle_y(i) = _glt_centre(positions, vertices[i])[2]
    @test cycle_y(1) < cycle_y(2) < cycle_y(3) < cycle_y(4)
    # The edge that goes back still goes from its source to its target: out of the
    # top of 3 and into the bottom of 1.
    back = routes[objectid(edges[3])]
    @test back[1][2] == cycle_y(3) && back[end][2] == cycle_y(1)
    @test back[2][2] == positions[objectid(vertices[3])][2]
    box_1 = positions[objectid(vertices[1])]
    @test back[end - 1][2] == box_1[2] + box_1[4]
end

@testset "no two boxes overlap" begin
    pairs = vcat([(i ÷ 2, i) for i in 2:40], [(i, i + 7) for i in 1:3:30], [(i + 5, i) for i in 1:4:20])
    graph, vertices, _, sizes = _glt_make_graph(40, pairs)
    for i in 1:40
        sizes[objectid(vertices[i])] = (40 + 7 * (i % 5), 20 + 5 * (i % 3))
    end
    positions, _ = layout_graph(LayeredLayout(), graph, sizes, [])
    @test length(positions) == 40
    @test _are_boxes_disjoint(positions)
    @test all(positions[objectid(v)][3:4] == sizes[objectid(v)] for v in vertices)
    # The drawing starts at the border.
    positions, routes = layout_graph(LayeredLayout(), graph, sizes, []; border = 7)
    @test _glt_find_top_left(positions, routes) == (7, 7)
end

@testset "the vertices of a group stay together and inside its box" begin
    # Two groups side by side, and a group inside the first, with edges into and out
    # of them, and a vertex of no group on each rank.
    pairs = [(1, 2), (1, 3), (1, 9), (2, 4), (3, 5), (9, 6), (4, 7), (5, 7), (6, 8), (9, 10), (10, 8)]
    graph, vertices, _, sizes = _glt_make_graph(10, pairs)
    inner = GraphGroup(JsonString("inner"), [vertices[3], vertices[5]], GraphGroup[])
    left = GraphGroup(JsonString("left"), [vertices[2], vertices[4]], [inner])
    right = GraphGroup(JsonString("right"), [vertices[6], vertices[9]], GraphGroup[])
    push!(graph.groups, left)
    push!(graph.groups, right)
    groups = [left, inner, right]
    for group in groups
        sizes[objectid(group)] = (50, 15)
    end
    positions, _ = layout_graph(LayeredLayout(), graph, sizes, [])
    box(group) = positions[objectid(group)]
    members = IdDict(left => [2, 3, 4, 5], inner => [3, 5], right => [6, 9])
    for group in groups
        @test haskey(positions, objectid(group))
        for i in 1:10
            vertex_box = positions[objectid(vertices[i])]
            if i in members[group]
                # A member is inside the box, below the title.
                @test _glt_holds(box(group), vertex_box)
                @test vertex_box[2] >= box(group)[2] + 15
            else
                @test !_glt_overlap(box(group), vertex_box)
            end
        end
    end
    @test _glt_holds(box(left), box(inner))
    @test !_glt_overlap(box(left), box(right))
    # On each rank, the vertices of a group stand next to each other.
    ranks = Dict{Float64,Vector{Int}}()
    for i in 1:10
        push!(get!(ranks, _glt_centre(positions, vertices[i])[2], Int[]), i)
    end
    for line in values(ranks), group in groups
        order = sort(line; by = i -> positions[objectid(vertices[i])][1])
        at = findall(i -> i in members[group], order)
        isempty(at) || @test at == collect(first(at):last(at))
    end
    # A title wider than what the group holds makes the box wider.
    sizes[objectid(right)] = (400, 15)
    positions, _ = layout_graph(LayeredLayout(), graph, sizes, [])
    @test box(right)[3] >= 400
    @test !_glt_overlap(box(left), box(right))
end

@testset "the crossings of fixed graphs stay under a fixed bound" begin
    # A tree whose vertices stand in an order that crosses every edge: the sweeps
    # find an order with no crossing.
    graph, vertices, edges, sizes = _glt_make_graph(7, [(1, 7), (1, 6), (7, 2), (7, 5), (6, 3), (6, 4)])
    positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
    @test _glt_count_crossings(edges, routes) == 0
    # Two ranks whose edges cross in the input order.
    graph, vertices, edges, sizes = _glt_make_graph(6, [(1, 6), (2, 5), (3, 4), (1, 5), (2, 4)])
    positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
    @test _glt_count_crossings(edges, routes) == 0
    # A graph of 14 vertices with long edges and a cycle.
    pairs = [(1, 2), (1, 3), (2, 4), (2, 5), (3, 6), (3, 7), (4, 8), (5, 8), (6, 9), (7, 9),
             (8, 10), (9, 10), (1, 10), (2, 9), (3, 8), (10, 11), (11, 12), (12, 13), (13, 14),
             (14, 11), (4, 13), (7, 12)]
    graph, vertices, edges, sizes = _glt_make_graph(14, pairs)
    positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
    @test _glt_count_crossings(edges, routes) <= 5
end

@testset "the same input gives the same layout in each of the four directions" begin
    pairs = [(1, 2), (2, 3), (1, 3), (3, 4), (2, 4), (4, 1)]
    for direction in (:tb, :bt, :lr, :rl)
        graph, vertices, edges, sizes = _glt_make_graph(4, pairs; direction)
        sizes[objectid(vertices[2])] = (120, 50)
        first_run = layout_graph(LayeredLayout(), graph, sizes, [])
        second_run = layout_graph(LayeredLayout(), graph, sizes, [])
        @test first_run == second_run
        # The edges of the chain point in the direction of the graph.
        centre(i) = _glt_centre(first_run[1], vertices[i])
        steps = [centre(i + 1) .- centre(i) for i in 1:3]
        @test all(step -> direction === :tb ? step[2] > 0 : direction === :bt ? step[2] < 0 :
                          direction === :lr ? step[1] > 0 : step[1] < 0, steps)
        @test _are_boxes_disjoint(first_run[1])
        @test _glt_find_top_left(first_run...) == (0, 0)
    end
    # A graph that names no direction is laid out from the top.
    graph, vertices, _, sizes = _glt_make_graph(4, pairs)
    named, _, _, _ = _glt_make_graph(4, pairs; direction = :tb)
    centres(graph) = (vertices = layout_vertices(graph);
                      positions = first(layout_graph(LayeredLayout(), graph,
                                                     Dict(objectid(v) => (60, 30) for v in vertices), []));
                      [_glt_centre(positions, v) for v in vertices])
    @test centres(graph) == centres(named)
end

@testset "a long edge runs straight past the ranks between its ends" begin
    # A chain of five and an edge from its first to its last vertex, beside wide
    # boxes, and a second long edge that crosses the chain.
    graph, vertices, edges, sizes = _glt_make_graph(6, [(1, 2), (2, 3), (3, 4), (4, 5), (1, 5), (6, 4)])
    for i in 2:4
        sizes[objectid(vertices[i])] = (160, 30)
    end
    for direction in (:tb, :lr)
        getfield(graph, :direction)[] = direction
        positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
        across(point) = direction === :tb ? point[1] : point[2]
        # The points between the two stubs are the dummy vertices of the edge.
        long = routes[objectid(edges[5])]
        dummies = long[4:(end - 3)]
        @test length(dummies) == 3
        @test allequal(across.(dummies))
        @test all(!_glt_overlap((dummy..., 1, 1), positions[objectid(vertices[i])]) for dummy in dummies, i in 2:4)
    end
end

@testset "an edge leaves its box at the side that faces the flow" begin
    for direction in (:tb, :bt, :lr, :rl)
        graph, vertices, edges, sizes = _glt_make_graph(4, [(1, 2), (1, 3), (1, 4), (2, 4)]; direction)
        getfield(vertices[1], :shape)[] = :diamond
        positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
        box(i) = positions[objectid(vertices[i])]
        # The side of a box after it in the flow, and the one before it.
        out_side(b) = direction === :tb ? (2, b[2] + b[4]) : direction === :bt ? (2, b[2]) :
                      direction === :lr ? (1, b[1] + b[3]) : (1, b[1])
        in_side(b) = direction === :tb ? (2, b[2]) : direction === :bt ? (2, b[2] + b[4]) :
                     direction === :lr ? (1, b[1]) : (1, b[1] + b[3])
        for (k, (a, b)) in enumerate([(1, 2), (1, 3), (1, 4), (2, 4)])
            route = routes[objectid(edges[k])]
            axis, side = out_side(box(a))
            @test route[2][axis] == side
            axis, side = in_side(box(b))
            @test route[end - 1][axis] == side
            # The stubs stand straight out of their sides.
            @test route[3][3 - axis] == route[2][3 - axis]
            @test route[end - 2][3 - axis] == route[end - 1][3 - axis]
        end
        # The edges of a diamond leave it at its corner; the edges into a box share its side.
        centre = _glt_centre(positions, vertices[1])
        across = direction in (:tb, :bt) ? 1 : 2
        @test all(routes[objectid(edges[k])][2][across] == round(Int, centre[across]) for k in 1:3)
        ends = [routes[objectid(edges[k])][end - 1][across] for k in (3, 4)]
        @test ends[1] != ends[2]
    end
end

@testset "two edges between two boxes take two lines, and their labels do not overlap" begin
    graph, vertices, edges, sizes = _glt_make_graph(2, [(1, 2), (2, 1), (1, 2)])
    positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
    lines = [routes[objectid(edge)] for edge in edges]
    @test lines[1] != lines[3] && lines[1] != reverse(lines[2]) && lines[3] != reverse(lines[2])
    # The ends of the three edges stand at three ports of each side.
    @test allunique([lines[1][2], lines[3][2], lines[2][end - 1]])
    for edge in edges
        sizes[objectid(edge)] = (80, 18)
    end
    positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
    labels = [positions[objectid(edge)] for edge in edges]
    @test all(!_glt_overlap(labels[i], labels[j]) for i in 1:3, j in 1:3 if i < j)
end

@testset "a vertex with a loop gets room for the loop" begin
    graph, vertices, edges, sizes = _glt_make_graph(3, [(1, 2), (1, 3), (2, 2)])
    positions, routes = layout_graph(LayeredLayout(; node_sep = 40), graph, sizes, [])
    a, b = positions[objectid(vertices[2])], positions[objectid(vertices[3])]
    @test a[2] == b[2]
    gap = a[1] < b[1] ? b[1] - (a[1] + a[3]) : a[1] - (b[1] + b[3])
    @test gap >= (a[1] < b[1] ? 80 : 40)
    @test haskey(routes, objectid(edges[3]))
end

@testset "a group in a layout from the left has its title at the top" begin
    graph, vertices, _, sizes = _glt_make_graph(3, [(1, 2), (2, 3)]; direction = :lr)
    group = GraphGroup(JsonString("group"), [vertices[2]], GraphGroup[])
    push!(graph.groups, group)
    sizes[objectid(group)] = (300, 20)
    positions, _ = layout_graph(LayeredLayout(), graph, sizes, [])
    box, member = positions[objectid(group)], positions[objectid(vertices[2])]
    @test _glt_holds(box, member)
    @test member[2] >= box[2] + 20
    @test box[3] >= 300
    @test !_glt_overlap(box, positions[objectid(vertices[3])])
    @test !_glt_overlap(box, positions[objectid(vertices[1])])
end

@testset "the label of an edge gets a place of its own, which covers no box" begin
    for direction in (:tb, :lr)
        pairs = [(1, 2), (1, 3), (2, 4), (3, 4), (1, 4), (4, 4)]
        graph, vertices, edges, sizes = _glt_make_graph(4, pairs; direction)
        labelled = (1, 3, 4, 5, 6)
        for k in labelled
            sizes[objectid(edges[k])] = (90 + 10k, 18)
        end
        positions, routes = layout_graph(LayeredLayout(), graph, sizes, [])
        # An edge with no label and a loop get no box of a label.
        @test !haskey(positions, objectid(edges[2])) && !haskey(positions, objectid(edges[6]))
        boxes = Dict(objectid(v) => positions[objectid(v)] for v in vertices)
        for k in (1, 3, 4, 5)
            label = positions[objectid(edges[k])]
            @test label[3:4] == sizes[objectid(edges[k])]
            boxes[objectid(edges[k])] = label
            # The line of the edge passes through the middle of its label.
            middle = (label[1] + label[3] / 2, label[2] + label[4] / 2)
            @test any(point -> abs(point[1] - middle[1]) <= 1 && abs(point[2] - middle[2]) <= 1,
                      routes[objectid(edges[k])])
        end
        @test _are_boxes_disjoint(boxes)
        # The edges still point in the direction of the graph.
        centre(i) = _glt_centre(positions, vertices[i])
        @test all(direction === :tb ? centre(b)[2] > centre(a)[2] : centre(b)[1] > centre(a)[1]
                  for (a, b) in pairs[1:5])
    end
end

@testset "the drawing puts a label where the engine placed it, on no box" begin
    for direction in (:tb, :lr)
        graph, vertices, edges, _ = _glt_make_graph(4, [(1, 2), (1, 3), (2, 4), (3, 4)]; direction)
        for (k, edge) in enumerate(edges)
            getfield(edge, :label)[] = JsonString("a long label $k")
        end
        content = make_mixed_projection_example(measure = FixedMeasure(10, 15, 5, 0))
        projection = NestingProjection(ChainingProjection(GraphGraphToGraphLayout(LayeredLayout()),
                                                          GraphLayoutToGraphicsCanvas());
                                       recursion = content)
        drawing = print_document(projection, graph).child_iomap.step_iomaps[2][]
        style = unwrap_cell(drawing.projection.style)
        g, pad = style.label_padding, style.node_padding
        labels = [(b[1] - g, b[2] - g, b[3] + 2g, b[4] + 2g) for b in drawing.label_boxes]
        rims = [(b[1] - pad, b[2] - pad, b[3] + 2pad, b[4] + 2pad) for b in drawing.drawn_boxes]
        @test length(labels) == 4
        @test all(!_glt_overlap(label, rim) for label in labels, rim in rims)
        # Each label is in the middle of the box that the engine placed for it, moved
        # by the margin of the drawing.
        for (k, edge_layout) in enumerate(drawing.input.edge_layouts)
            placed = edge_layout.label_box
            @test placed !== nothing
            box = drawing.label_boxes[k]
            @test abs((box[1] + box[3] / 2) - (placed[1] + placed[3] / 2 + pad)) <= 1
            @test abs((box[2] + box[4] / 2) - (placed[2] + placed[4] / 2 + pad)) <= 1
        end
    end
end

@testset "a vertex of a layered layout does not drag" begin
    graph, vertices, _, _ = _glt_make_graph(3, [(1, 2), (2, 3)])
    editor, backend, _ = _gvd_editor(graph; projection = make_graph_projection_example(
        measure = _gvd_measure(), engine = LayeredLayout()))
    drawing = _gvd_find_drawing(editor.iomap)
    layout = drawing.input
    @test layout.constraint_kinds == ()
    before = _gvd_corners(layout)
    origin = _gvd_place_of(editor, drawing.output)
    box = drawing.drawn_boxes[2]
    x, y = origin[1] + box[1] - unwrap_cell(drawing.projection.style).node_padding + 1, origin[2] + box[2] + 2
    _gvd_down!(editor, backend, x, y, 1.0)
    @test layout.drag === nothing
    _gvd_held!(editor, backend, x + 30, y + 20, 1.1)
    _gvd_held!(editor, backend, x + 60, y + 40, 1.2)
    _gvd_up!(editor, backend, x + 60, y + 40, 1.3)
    @test layout.drag === nothing
    @test isempty(graph.constraints)
    @test _gvd_corners(layout) == before
    @test editor.document.content.drag_path === nothing
    # The engine that defers its choice takes a pin, so its vertices drag.
    editor, _, _ = _gvd_editor(_glt_make_graph(3, [(1, 2), (2, 3)])[1])
    @test :pin in _gvd_find_drawing(editor.iomap).input.constraint_kinds
end

@testset "a graph of 300 vertices lays out in a bounded time" begin
    pairs = vcat([(i ÷ 2, i) for i in 2:300], [(i, (i * 7) % 300 + 1) for i in 1:5:300 if (i * 7) % 300 + 1 > i])
    graph, vertices, _, sizes = _glt_make_graph(300, pairs)
    warm, _, _, warm_sizes = _glt_make_graph(10, [(1, 2), (2, 3), (1, 3)])
    layout_graph(LayeredLayout(), warm, warm_sizes, [])
    elapsed = @elapsed positions, _ = layout_graph(LayeredLayout(), graph, sizes, [])
    @test elapsed < 5.0
    @test length(positions) == 300
    @test _are_boxes_disjoint(positions)
end

@testset "the projection of a graph draws its groups where the engine placed them" begin
    graph, vertices, _, _ = _glt_make_graph(3, [(1, 2), (2, 3)]; direction = :lr)
    group = GraphGroup(JsonString("group"), [vertices[2], vertices[3]], GraphGroup[])
    push!(graph.groups, group)
    content = make_mixed_projection_example(measure = FixedMeasure(10, 15, 5, 0))
    layout = print_document(GraphGraphToGraphLayout(LayeredLayout()), content, graph, _gctx()).output
    @test layout.engine === :layered
    @test layout.direction === :lr
    group_layout = only(collect(layout.group_layouts))
    vertex_box(i) = (Int(layout.vertex_layouts[i].x), Int(layout.vertex_layouts[i].y),
                     Int(layout.vertex_layouts[i].w), Int(layout.vertex_layouts[i].h))
    group_box = (Int(group_layout.x), Int(group_layout.y), Int(group_layout.w), Int(group_layout.h))
    @test _glt_holds(group_box, vertex_box(2)) && _glt_holds(group_box, vertex_box(3))
    @test !_glt_overlap(group_box, vertex_box(1))
    @test group_box[1] >= 0 && group_box[2] >= 0
end

end

# The shape of a vertex: the box that the first stage gives the engine around its
# content, the outline that the drawing paints, where an edge stops at it, and
# where a curved edge leaves it.

using ProjecturedGraph.GraphModule: EdgeLayout, GraphEdge, GraphGraph,
    GraphGraphToGraphLayout, GraphLayout, GraphLayoutToGraphicsCanvas, GraphVertex,
    GridEmbedding, VertexLayout
using ProjecturedJSON.JsonModule: JsonString
using ProjecturedKernel.CellModule: unwrap_cell
using ProjecturedKernel.ProjectionModule: map_reference_backward, print_document
using ProjecturedKernel.ReferenceModule: ElementReferenceStep, FieldReferenceStep,
    get_reference_steps, strip_reference_types
using ProjecturedPlatform.CollectionModule: CellVector
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsCircle, GraphicsPolygon,
    GraphicsPolyline, GraphicsRect, GraphicsSpline, PointReferenceStep
using ProjecturedPlatform.StyleModule: FixedMeasure, is_color_equal

# The drawing of one box of each of `shapes` side by side, 200 px apart, each the
# box `(x, 40, w, h)` of the layout, and an edge from the first box to each other
# one, as its IO map.
function _gvs_draw(shapes, w, h; edge_shape = :straight, edges = nothing)
    vertices = [GraphVertex(JsonString("ab"), shape) for shape in shapes]
    layouts = Any[VertexLayout(vertices[i], 20 + 200 * (i - 1), 40, w, h) for i in eachindex(vertices)]
    made = edges === nothing ? [GraphEdge(vertices[1], vertices[i]) for i in 2:length(vertices)] :
           [GraphEdge(vertices[a], vertices[b]) for (a, b) in edges]
    edge_layouts = Any[EdgeLayout(edge, Tuple{Int,Int}[]) for edge in made]
    layout = GraphLayout(; vertex_layouts = CellVector(layouts), edge_layouts = CellVector(edge_layouts))
    content = make_mixed_projection_example(measure = FixedMeasure(10, 15, 5, 0))
    print_document(GraphLayoutToGraphicsCanvas(; edge_shape), content, layout, _gctx())
end

_gvs_elements(drawing) = collect(drawing.output.elements)
_gvs_node(drawing, i) = _gvs_elements(drawing)[drawing.node_elements[i]]

function test_graph_vertex_shape()

@testset "the first stage gives the engine the box that the shape holds the content in" begin
    shapes = (:rounded, :rectangle, :note, :stadium, :circle, :diamond, :start, :end)
    vertices = [GraphVertex(JsonString("ab"), shape) for shape in shapes]
    graph = GraphGraph(vertices, GraphEdge[])
    content = make_mixed_projection_example(measure = FixedMeasure(10, 15, 5, 0))
    layout = print_document(GraphGraphToGraphLayout(GridEmbedding()), content, graph, _gctx()).output
    size(i) = (Int(layout.vertex_layouts[i].w), Int(layout.vertex_layouts[i].h))
    w, h = size(1)
    @test w > 0 && h > 0
    @test size(2) == (w, h) && size(3) == (w, h)
    @test size(4) == (w + h ÷ 2, h)
    d = ceil(Int, hypot(w, h))
    @test size(5) == (d, d)
    @test size(6) == (w + h, w + h)
    # A start and an end are a mark: a box of no size, and no content.
    @test size(7) == (0, 0) && size(8) == (0, 0)
    # The shape is a field of the vertex, so a new shape sizes the box again.
    getfield(vertices[1], :shape)[] = :diamond
    @test size(1) == (w + h, w + h)
    @test GraphVertex(JsonString("x")).shape === :rounded
end

@testset "each shape paints its outline around the box with its padding" begin
    shapes = (:rounded, :rectangle, :stadium, :circle, :diamond, :note, :start, :end)
    drawing = _gvs_draw(shapes, 40, 40)
    style = unwrap_cell(drawing.projection.style)
    pad = style.node_padding
    # The drawing moves the layout by the margin, the padding, and paints the box
    # with its padding, so a painted rectangle starts at the corner of the layout.
    rim(i) = (20 + 200 * (i - 1), 40, 40 + 2pad, 40 + 2pad)
    node(i) = _gvs_node(drawing, i)
    @test node(1) isa GraphicsRect && Int(node(1).radius_tl) == style.node_radius
    @test node(2) isa GraphicsRect && Int(node(2).radius_tl) == 0
    @test node(3) isa GraphicsRect && Int(node(3).radius_tl) == (40 + 2pad) ÷ 2
    @test node(4) isa GraphicsCircle && Int(node(4).radius) == (40 + 2pad) ÷ 2
    @test node(5) isa GraphicsPolygon
    x, y, w, h = rim(5)
    @test collect(node(5).points) == [(x + w ÷ 2, y), (x + w, y + h ÷ 2), (x + w ÷ 2, y + h), (x, y + h ÷ 2)]
    # A note folds its top right corner, with a line, and has the fill of a note.
    @test node(6) isa GraphicsPolygon && length(collect(node(6).points)) == 5
    @test is_color_equal(node(6).color, style.note_fill)
    @test _gvs_elements(drawing)[drawing.node_elements[6] + 1] isa GraphicsPolyline
    # A start is a dot in the color of an edge; an end is a ring around such a dot.
    @test node(7) isa GraphicsCircle && is_color_equal(node(7).color, style.edge)
    ring = drawing.node_elements[8]
    @test node(8) isa GraphicsCircle && _gvs_elements(drawing)[ring + 1] isa GraphicsCircle
    @test Int(_gvs_elements(drawing)[ring + 1].radius) < Int(node(8).radius)
    # A start and an end show no content; every other vertex does.
    @test count(e -> e isa GraphicsCanvas, _gvs_elements(drawing)) == 6
end

@testset "an edge stops at the outline of the shape" begin
    drawing = _gvs_draw((:rounded, :diamond, :circle), 40, 40)
    style = unwrap_cell(drawing.projection.style)
    pad = style.node_padding
    lines = filter(e -> e isa GraphicsPolyline, _gvs_elements(drawing))
    @test length(lines) == 2
    # Both boxes stand on one line, so each edge is level and enters its target at
    # the left corner of the diamond and at the left of the circle.
    for (line, i) in zip(lines, (2, 3))
        @test last(collect(line.points)) == (20 + 200 * (i - 1), 40 + pad + 20)
        @test line.end_arrow
    end
    # A line that is not level stops at the outline too.
    a, b = GraphVertex(JsonString("ab")), GraphVertex(JsonString("ab"), :diamond)
    layout = GraphLayout(; vertex_layouts = CellVector(Any[VertexLayout(a, 10, 10, 40, 40),
                                                          VertexLayout(b, 200, 200, 60, 60)]),
                           edge_layouts = CellVector(Any[EdgeLayout(GraphEdge(a, b), Tuple{Int,Int}[])]))
    content = make_mixed_projection_example(measure = FixedMeasure(10, 15, 5, 0))
    canvas = print_document(GraphLayoutToGraphicsCanvas(), content, layout, _gctx()).output
    tip = last(collect(only(filter(e -> e isa GraphicsPolyline, collect(canvas.elements))).points))
    # The diamond is the box 200..260 moved by the margin and widened by the padding.
    cx, cy, half = 230 + pad, 230 + pad, 30 + pad
    @test abs(abs(tip[1] - cx) + abs(tip[2] - cy) - half) <= 1.5
end

@testset "a curved edge leaves and enters a shape where its side port stands on the outline" begin
    # The diamond stands below the box, so the curve enters the top side of the
    # diamond at its middle, which is the top corner.
    a, b = GraphVertex(JsonString("ab")), GraphVertex(JsonString("ab"), :diamond)
    layout = GraphLayout(; vertex_layouts = CellVector(Any[VertexLayout(a, 100, 10, 40, 20),
                                                          VertexLayout(b, 90, 200, 60, 60)]),
                           edge_layouts = CellVector(Any[EdgeLayout(GraphEdge(a, b), Tuple{Int,Int}[])]))
    content = make_mixed_projection_example(measure = FixedMeasure(10, 15, 5, 0))
    drawing = print_document(GraphLayoutToGraphicsCanvas(edge_shape = :curved), content, layout, _gctx())
    pad = unwrap_cell(drawing.projection.style).node_padding
    curve = only(filter(e -> e isa GraphicsSpline, collect(drawing.output.elements)))
    @test last(collect(curve.points)) == (120 + pad, 200)
    # Two ends on the top side stand at a third and two thirds of it, on the
    # outline of the diamond, below the top of its rectangle.
    c = GraphVertex(JsonString("ab"))
    push!(layout.vertex_layouts, VertexLayout(c, 160, 10, 40, 20))
    push!(layout.edge_layouts, EdgeLayout(GraphEdge(c, b), Tuple{Int,Int}[]))
    curves = filter(e -> e isa GraphicsSpline, collect(drawing.output.elements))
    ends = sort([last(collect(curve.points)) for curve in curves])
    @test all(point -> point[2] > 200, ends)
    @test ends[1][1] < 120 + pad < ends[2][1]
end

@testset "the content of a shape that grows its box stands in the middle of the box" begin
    a = GraphVertex(JsonString("ab"), :diamond)
    layout = GraphLayout(; vertex_layouts = CellVector(Any[VertexLayout(a, 0, 0, 100, 100)]),
                           edge_layouts = CellVector(Any[]))
    content = make_mixed_projection_example(measure = FixedMeasure(10, 15, 5, 0))
    drawing = print_document(GraphLayoutToGraphicsCanvas(), content, layout, _gctx())
    canvas = only(filter(e -> e isa GraphicsCanvas, collect(drawing.output.elements)))
    inner = only(collect(canvas.elements))
    margin = unwrap_cell(drawing.projection.style).node_padding
    @test (Int(canvas.x), Int(canvas.y)) == ((100 - Int(inner.w)) ÷ 2 + margin, (100 - Int(inner.h)) ÷ 2 + margin)
    @test drawing.content_boxes[1][1:2] == (Int(canvas.x), Int(canvas.y))
    # A point in the middle of the diamond reaches its content.
    middle = PointReferenceStep(margin + 50, margin + 50)
    back = map_reference_backward(drawing.projection, drawing, middle)
    @test back !== nothing
    @test collect(get_reference_steps(strip_reference_types(back)))[1:4] ==
          [FieldReferenceStep("vertex_layouts"), ElementReferenceStep(1), FieldReferenceStep("vertex"),
           FieldReferenceStep("content")]
    # A shape that the drawing does not know is an error that names the shapes.
    getfield(a, :shape)[] = :hexagon
    @test_throws ArgumentError ProjecturedGraph.GraphModule._get_vertex_shape(a)
end

end

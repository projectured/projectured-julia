# The drawings of a Mermaid diagram: a sequence diagram as a sequence chart, a
# flowchart and a state diagram as a graph, and a pie chart as a chart. A click on
# a drawn arrow, note, box or label selects its statement.

# The IO map of type `T` in the IO map tree under `root`, or `nothing`.
function _find_mermaid_test_iomap(root, T::Type)
    force(value) = value isa AbstractCell ? force(value[]) : value
    seen = Set{UInt}()
    stack = Any[root]
    while !isempty(stack)
        value = force(pop!(stack))
        value isa T && return value
        if value isa IoMap
            objectid(value) in seen && continue
            push!(seen, objectid(value))
            for name in fieldnames(typeof(value))
                name in (:projection, :input, :output) || push!(stack, getfield(value, name))
            end
        elseif value isa Union{AbstractVector,Tuple}
            append!(stack, value)
        end
    end
    nothing
end

# The drawing of `diagram` as the natural renderer draws it, and its IO map.
function _print_mermaid_test_drawing(diagram)
    entries = make_mermaid_graphics_entries(; measure = FontFileMeasure(), appearance = Appearance())
    projection = last(entries[findfirst(entry -> diagram isa first(entry), entries)])
    (projection, print_document(projection, diagram))
end

# The path of the selection that a click at `(x, y)` answers, in the diagram.
function _read_mermaid_test_click(projection, iomap, x, y)
    operation = read_intent(projection, nothing,
                            Intent(MouseClick(:left, round(Int, x), round(Int, y), 1, ModifierKeys(); time = 0.0)),
                            iomap).operation
    operation isa ReplaceSelectionOperation || return nothing
    strip_reference_types(operation.path)
end

_strip_mermaid_test_path(reference) = strip_reference_types(reference)

# Whether a click answered `path`, the statement of `expected` or a place inside it,
# such as a caret in its text.
_is_mermaid_test_path_within(path, expected) =
    path !== nothing && (path == _strip_mermaid_test_path(expected) ||
                         is_reference_prefix(_strip_mermaid_test_path(expected), path))

function test_mermaid_drawing()
@testset "the drawings of a Mermaid diagram" begin

@testset "a sequence diagram draws as a vertical sequence chart" begin
    diagram = make_mermaid_sequence_diagram_document_example()
    stage = MermaidSequenceDiagramToSequenceChart()
    chart = print_document(stage, diagram).output
    @test chart isa SequenceChart
    @test chart.orientation === :vertical
    @test chart.timeline.mode === :ordinal
    @test chart.gutter.visible == false
    @test [axis.label for axis in chart.axes] == ["client", "server"]
    # Three messages: an arrow each, between two events of one ordinal.
    @test get_arrow_count(chart.arrows) == 3
    events = chart.events
    for k in 1:3
        send, receipt = chart.arrows.sources[k], chart.arrows.targets[k]
        @test events.ordinals[send] == events.ordinals[receipt]
    end
    @test get_arrow_label(chart.arrows, 2) == "200 OK"
    # The dashed message of the frame has a dashed kind, the cross a head.
    kinds = collect(chart.arrow_kinds)
    # Every arrow has the one colour of the theme, and the ends of a message draw no mark.
    @test all(kind -> is_color_equal(kind.color, get_theme_value(MermaidTheme(), :arrow_color)), kinds)
    @test collect(chart.event_kinds)[1].visible == false
    @test kinds[get_arrow_kind(chart.arrows, 2)].line_style === :dashed
    @test kinds[get_arrow_kind(chart.arrows, 3)].line_style === :dashed
    # Two notes: one over one lane and one over two lanes, the text on the first.
    notes = [i for i in 1:get_event_count(events) if get_event_kind(events, i) == 2]
    @test length(notes) == 3
    @test [get_event_label(events, i) for i in notes] == ["reads the file", "the connection stays open", ""]
    @test events.ordinals[notes[2]] == events.ordinals[notes[3]]
    # A message to itself takes two ordinals, so its arrow arcs on its lane.
    own = parse_mermaid("sequenceDiagram\n    A->>A: think")
    own_chart = print_document(stage, own).output
    @test own_chart.events.ordinals == [1, 2]
end

@testset "a click on an arrow, a note and a lane selects its statement" begin
    diagram = make_mermaid_sequence_diagram_document_example()
    projection, iomap = _print_mermaid_test_drawing(diagram)
    @test iomap.output isa GraphicsCanvas
    canvas = _find_mermaid_test_iomap(iomap, SequenceChartPlotToGraphicsCanvasIoMap)
    g, plot = canvas.geometry, canvas.input
    point(flow, cross) = (g.body_x + cross - plot.cross_offset, g.body_y + flow)
    # The first arrow is the first message.
    shape = only(filter(shape -> shape.index == 1, g.shapes))
    x, y = point((shape.f0 + shape.f1) / 2, (shape.c0 + shape.c1) / 2)
    @test _read_mermaid_test_click(projection, iomap, x, y) ==
          _strip_mermaid_test_path(@reference(diagram, statements[3]))
    # The second arrow is the first message inside the frame.
    shape = only(filter(shape -> shape.index == 2, g.shapes))
    x, y = point((shape.f0 + shape.f1) / 2, (shape.c0 + shape.c1) / 2)
    @test _read_mermaid_test_click(projection, iomap, x, y) ==
          _strip_mermaid_test_path(@reference(diagram, statements[5].sections[1].statements[1]))
    # The note over the server.
    row = findfirst(i -> get_event_kind(plot.chart.events, i) == 2, 1:get_event_count(plot.chart.events))
    lane = g.lane_of[get_event_axis(plot.chart.events, row)]
    x, y = point(to_pixel(g.scale, g.coordinates[row]), lane)
    @test _read_mermaid_test_click(projection, iomap, x, y) ==
          _strip_mermaid_test_path(@reference(diagram, statements[4]))
    # A selection of a message maps on to its arrow.
    stage_iomap = iomap.step_iomaps[1][]
    forward = map_reference_forward(stage_iomap.projection, stage_iomap, @reference(diagram, statements[3].text{2}))
    @test forward == get_arrow_reference(stage_iomap.output, 1)
    @test _strip_mermaid_test_path(map_reference_backward(stage_iomap.projection, stage_iomap, forward)) ==
          _strip_mermaid_test_path(@reference(diagram, statements[3]))
    forward = map_reference_forward(stage_iomap.projection, stage_iomap, @reference(diagram, statements[1]))
    @test forward == get_axis_reference(stage_iomap.output, 1)
end

@testset "a flowchart draws as a graph" begin
    chart = make_mermaid_flowchart_document_example()
    graph = print_document(MermaidFlowchartToGraph(), chart).output
    @test graph isa GraphGraph
    @test length(graph.vertices) == 4
    @test length(graph.edges) == 4
    # A vertex holds the node statement that gives it its shape.
    @test graph.vertices[1].content === chart.statements[1].parts[1]
    @test graph.vertices[3].content === chart.statements[2].parts[3]
    # A link with a text is the label of its edge; one without has none.
    @test graph.edges[2].label === chart.statements[2].parts[2]
    @test graph.edges[1].label === nothing
    @test all(edge -> edge.directed, graph.edges)
end

@testset "a click on a box and on a label of a flowchart selects its statement" begin
    chart = make_mermaid_flowchart_document_example()
    projection, iomap = _print_mermaid_test_drawing(chart)
    @test iomap.output isa GraphicsCanvas
    drawing = _find_mermaid_test_iomap(iomap, GraphLayoutToGraphicsCanvasIoMap)
    box = drawing.drawn_boxes[2]
    @test _is_mermaid_test_path_within(
        _read_mermaid_test_click(projection, iomap, box[1] + box[3] / 2, box[2] + box[4] / 2),
        @reference(chart, statements[1].parts[3]))
    label = drawing.label_boxes[2]
    @test label !== nothing
    @test _is_mermaid_test_path_within(
        _read_mermaid_test_click(projection, iomap, label[1] + label[3] / 2, label[2] + label[4] / 2),
        @reference(chart, statements[2].parts[2]))
end

@testset "a state diagram draws as a graph" begin
    diagram = make_mermaid_state_diagram_document_example()
    graph = print_document(MermaidStateDiagramToGraph(), diagram).output
    # Idle, the start, Busy, the end, and the note, in the order of the text.
    @test length(graph.vertices) == 5
    @test graph.vertices[1].content === diagram.statements[1]
    @test graph.vertices[2].content.name == "[*]"
    @test graph.vertices[3].content.name == "Busy"
    @test graph.vertices[5].content === diagram.statements[5]
    # Four transitions and the edge of the note, which draws no line.
    @test length(graph.edges) == 5
    @test graph.edges[2].label === diagram.statements[3]
    @test graph.edges[1].label === nothing
    @test graph.edges[5].visible == false
end

@testset "a click on a state and on a note selects its statement" begin
    diagram = make_mermaid_state_diagram_document_example()
    projection, iomap = _print_mermaid_test_drawing(diagram)
    drawing = _find_mermaid_test_iomap(iomap, GraphLayoutToGraphicsCanvasIoMap)
    centre(box) = (box[1] + box[3] / 2, box[2] + box[4] / 2)
    click(box) = _read_mermaid_test_click(projection, iomap, centre(box)...)
    @test _is_mermaid_test_path_within(click(drawing.drawn_boxes[1]), @reference(diagram, statements[1]))
    # Busy has no statement of its own: the first transition that names it.
    @test click(drawing.drawn_boxes[3]) == _strip_mermaid_test_path(@reference(diagram, statements[3]))
    @test _is_mermaid_test_path_within(click(drawing.drawn_boxes[5]), @reference(diagram, statements[5]))
    # The labels of Idle → Busy and Busy → Idle stand on one line, so the test
    # clicks the label of Busy → [*], which stands alone.
    @test _is_mermaid_test_path_within(click(drawing.label_boxes[4]), @reference(diagram, statements[6]))
end

@testset "a pie chart draws as a chart of one pie" begin
    pie = make_mermaid_pie_chart_document_example()
    stage = MermaidPieChartToChart()
    stage_iomap = print_document(stage, pie)
    chart = stage_iomap.output
    @test chart isa Chart && chart.title == "The fruit in the basket"
    series = only(collect(chart.series))
    @test series isa ChartPieSeries
    @test series.categories == ["apple [5]", "pear [8]", "plum [3]"]
    @test series.values == [5.0, 8.0, 3.0]
    @test _strip_mermaid_test_path(map_reference_forward(stage, stage_iomap, @reference(pie, slices[2]))) ==
          _strip_mermaid_test_path(@reference(chart, series[1]))
    @test _strip_mermaid_test_path(map_reference_backward(stage, stage_iomap, @reference(chart, title{3}))) ==
          _strip_mermaid_test_path(@reference(pie, title{3}))
    projection, iomap = _print_mermaid_test_drawing(pie)
    @test iomap.output isa GraphicsCanvas
end

@testset "the natural renderer draws each kind" begin
    renderer = NaturalToGraphics(; measure = FontFileMeasure())
    for diagram in (make_mermaid_sequence_diagram_document_example(), make_mermaid_flowchart_document_example(),
                    make_mermaid_state_diagram_document_example(), make_mermaid_pie_chart_document_example())
        canvas = print_document(renderer, diagram).output
        @test canvas isa GraphicsCanvas
        @test !isempty(canvas.elements)
    end
end

end
end

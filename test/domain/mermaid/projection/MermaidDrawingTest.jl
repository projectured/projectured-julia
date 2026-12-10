# The drawings of a Mermaid diagram: a sequence diagram as a sequence chart, a
# flowchart and a state diagram as a graph, and a pie chart as a chart. A click on
# a drawn arrow, note, box or label selects its statement.

using ProjecturedChart.ChartModule: Chart, ChartPieSeries
using ProjecturedGraph.GraphModule: GraphGraph, GraphLayoutToGraphicsCanvasIoMap
using ProjecturedKernel.CellModule: AbstractCell
using ProjecturedKernel.EventModule: ModifierKeys
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.IoMapModule: IoMap
using ProjecturedKernel.OperationModule: ReplaceSelectionOperation
using ProjecturedKernel.ProjectionModule: map_reference_backward, map_reference_forward,
    print_document, read_intent
using ProjecturedKernel.ReferenceModule: @reference, is_reference_prefix,
    strip_reference_types
using ProjecturedKernel.SelectionModule: replace_selection!
using ProjecturedMermaid.MermaidModule: MermaidFlowchartToGraph, MermaidPieChartToChart,
    MermaidSequenceDiagramToSequenceChart, MermaidStateDiagramToGraph, MermaidTheme,
    make_mermaid_graphics_entries, parse_mermaid
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.PlotModule: to_pixel
using ProjecturedPlatform.StyleModule: Appearance, FontFileMeasure, get_theme_value,
    is_color_equal
using ProjecturedSequenceChart.SequenceChartModule: SequenceChart,
    SequenceChartPlotToGraphicsCanvasIoMap, get_arrow_count, get_arrow_kind,
    get_arrow_label, get_arrow_reference, get_axis_reference, get_event_axis,
    get_event_count, get_event_kind, get_event_label, get_frame_reference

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
    # Each arrow takes the head of its message.
    @test kinds[get_arrow_kind(chart.arrows, 1)].head === :filled
    @test kinds[get_arrow_kind(chart.arrows, 3)].head === :cross
    @test [kind.head for kind in kinds] == [:filled, :filled, :cross, :cross, :open, :open, :none, :none]
    # The frame reaches from the first to the last event of its statements, with a
    # section at the first event of `else`.
    frames = chart.frames
    @test frames.kinds == ["alt"]
    @test frames.labels == ["[the file exists]"]
    @test (frames.first_events, frames.last_events) == ([4], [7])
    @test (frames.section_frames, frames.section_events) == ([1], [6])
    @test frames.section_labels == ["[the file is missing]"]
    # A message to itself takes one ordinal, so its arrow draws as a loop beside its lane.
    own = parse_mermaid("sequenceDiagram\n    A->>A: think")
    own_chart = print_document(stage, own).output
    @test own_chart.events.ordinals == [1, 1]
    @test own_chart.events.axes == [1, 1]
    # A frame inside a frame is a frame of its own, after the outer one, and a frame
    # that holds no message or note draws nothing.
    nested = parse_mermaid("""
        sequenceDiagram
            loop every second
                opt the queue is full
                    A->>B: drop
                end
            end
            critical nothing
            end
            A->>B: done
        """)
    nested_frames = print_document(stage, nested).output.frames
    @test nested_frames.kinds == ["loop", "opt"]
    @test (nested_frames.first_events, nested_frames.last_events) == ([1, 1], [2, 2])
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
    # A click on the tab of the frame selects the frame, and the frame maps on to its row.
    box = only(g.frame_boxes)
    @test _read_mermaid_test_click(projection, iomap, point(box.f0 + 4, box.c0 + 4)...) ==
          _strip_mermaid_test_path(@reference(diagram, statements[5]))
    forward = map_reference_forward(stage_iomap.projection, stage_iomap,
                                    @reference(diagram, statements[5].sections[2].text{1}))
    @test forward == get_frame_reference(stage_iomap.output, 1)
    # The chart takes the size that it needs, and draws a box for each note.
    @test g.body_w > 0 && length(g.notes) == 2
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
    # The graph runs in the direction of the flowchart, each box takes the shape of
    # its node, and each edge the line of its link.
    @test graph.direction === :tb
    @test [vertex.shape for vertex in graph.vertices] == [:rectangle, :diamond, :rectangle, :rectangle]
    @test [edge.line_style for edge in graph.edges] == [:solid, :solid, :solid, :dotted]
    @test !any(edge -> edge.source_head, graph.edges)
    # A subgraph is a group, with the subgraphs inside it; a node belongs to the
    # first subgraph that ends after it names the node. A bare name is a
    # rectangle, a round node a rounded box, `<-->` has two heads, and `---` none.
    grouped = parse_mermaid("""
        flowchart LR
            subgraph outer["The outside"]
                subgraph inner
                    A("one") <--> B
                end
                B ==> C
            end
            C --- D
        """)
    grouped_graph = print_document(MermaidFlowchartToGraph(), grouped).output
    @test grouped_graph.direction === :lr
    @test [vertex.shape for vertex in grouped_graph.vertices] == [:rounded, :rectangle, :rectangle, :rectangle]
    outer = only(collect(grouped_graph.groups))
    @test outer.title === grouped.statements[1]
    inner = only(collect(outer.groups))
    @test inner.title === grouped.statements[1].statements[1]
    @test collect(inner.vertices) == grouped_graph.vertices[1:2]
    @test collect(outer.vertices) == grouped_graph.vertices[3:3]
    edges = collect(grouped_graph.edges)
    @test (edges[1].directed, edges[1].source_head) == (true, true)
    @test (edges[2].line_style, edges[3].directed) == (:thick, false)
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

@testset "the text of a box breaks its lines at 200 pixels" begin
    chart = parse_mermaid("""
        flowchart TD
            A{"Which profile does the configuration of the station select for the exchange?"} --> B["short"]
        """)
    projection, iomap = _print_mermaid_test_drawing(chart)
    drawing = _find_mermaid_test_iomap(iomap, GraphLayoutToGraphicsCanvasIoMap)
    long, short = drawing.content_boxes[1], drawing.content_boxes[2]
    @test long[3] <= 200
    @test long[4] >= 2 * short[4]
    # The diamond follows the text: a square of its width and its height.
    @test drawing.drawn_boxes[1][3] <= 200 + long[4] + 1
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
    # The start is a dot, the end a dot in a ring, a state a rounded box, and the
    # note a note joined to its state by a dashed edge with no head.
    @test graph.direction === :tb
    @test [vertex.shape for vertex in graph.vertices] == [:rounded, :start, :rounded, :end, :note]
    @test (graph.edges[5].visible, graph.edges[5].directed, graph.edges[5].line_style) == (true, false, :dashed)
    # The edge of the note goes from its state, so the note stands below the state.
    @test graph.edges[5].source === graph.vertices[3] && graph.edges[5].target === graph.vertices[5]
    # A transition of a state to itself is a loop.
    own = print_document(MermaidStateDiagramToGraph(), parse_mermaid("stateDiagram-v2\n    A --> A: again")).output
    @test only(collect(own.edges)).source === only(collect(own.edges)).target
end

@testset "a click on a state and on a note selects its statement" begin
    diagram = make_mermaid_state_diagram_document_example()
    projection, iomap = _print_mermaid_test_drawing(diagram)
    drawing = _find_mermaid_test_iomap(iomap, GraphLayoutToGraphicsCanvasIoMap)
    centre(box) = (box[1] + box[3] / 2, box[2] + box[4] / 2)
    click(box) = _read_mermaid_test_click(projection, iomap, centre(box)...)
    @test _is_mermaid_test_path_within(click(drawing.drawn_boxes[1]), @reference(diagram, statements[1]))
    # Busy has no statement of its own: its name is the target of the first
    # transition that names it, and a click on the name puts the caret there.
    @test _is_mermaid_test_path_within(click(drawing.drawn_boxes[3]), @reference(diagram, statements[3].target))
    stage = MermaidStateDiagramToGraph()
    stage_iomap = print_document(stage, diagram)
    graph = stage_iomap.output
    @test _strip_mermaid_test_path(map_reference_forward(stage, stage_iomap, @reference(diagram, statements[3].target{2}))) ==
          _strip_mermaid_test_path(@reference(graph, vertices[3].content.name{2}))
    @test _strip_mermaid_test_path(map_reference_backward(stage, stage_iomap, @reference(graph, vertices[3].content.name{2}))) ==
          _strip_mermaid_test_path(@reference(diagram, statements[3].target{2}))
    # A selection of the field shows on the name, as a selection of its own.
    busy = graph.vertices[3].content
    replace_selection!(diagram, @reference(diagram, statements[3].target))
    @test _strip_mermaid_test_path(getfield(busy, :selection)[]) == _strip_mermaid_test_path(@reference(busy, name))
    replace_selection!(diagram, @reference(diagram, statements[3].text{1}))
    @test getfield(busy, :selection)[] === nothing
    replace_selection!(diagram, nothing)
    # The rest of the transition is its edge, and the rest of the state its statement.
    @test _strip_mermaid_test_path(map_reference_forward(stage, stage_iomap, @reference(diagram, statements[3]))) ==
          _strip_mermaid_test_path(@reference(graph, edges[2].label))
    @test _strip_mermaid_test_path(map_reference_backward(stage, stage_iomap, @reference(graph, vertices[3]))) ==
          _strip_mermaid_test_path(@reference(diagram, statements[3]))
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

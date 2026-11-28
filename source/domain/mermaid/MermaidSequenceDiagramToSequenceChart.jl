# Fragment of `MermaidModule`.
#
# MermaidSequenceDiagram → SequenceChart: the drawing of a sequence diagram as a
# vertical sequence chart, as a UML sequence diagram stands: the participants side
# by side, and the time down.
#
# - Each participant is a lane, in the order that the text first names it, and its
#   name is its text, or its name when it has no text.
# - Each message is an arrow between two events: the send on the lane of the
#   source and the receipt on the lane of the target. The two share one ordinal,
#   so the arrow is flat, and the timeline is `:ordinal`. A message of a
#   participant to itself takes two ordinals, so its arrow arcs on the lane.
# - The kind of an arrow follows the line and the head of the message: one kind
#   for each of the eight arrows of Mermaid. Each kind takes the colour
#   `arrow_color` of the theme, so every arrow has one colour, as Mermaid draws.
# - Each note is an event of the note kind on each lane that it names, on an
#   ordinal of its own. The first event holds the text of the note.
# - A frame draws nothing, and its statements draw in their place.
# - The chart shows no time scale.
#
# The IO map keeps the statement of each arrow, each event and each lane, so a
# click on an arrow, a note or a lane selects its statement, and a selection of a
# statement maps on to its part.

"""
    MermaidSequenceDiagramToSequenceChart(; arrow_color)

The diagram → chart stage of the drawing of a sequence diagram. The chart that it
prints draws through `make_sequence_chart_projection`. `arrow_color` is the colour of
each arrow, `arrow_color` of a `MermaidTheme`.
"""
@projection UntrackedCell struct MermaidSequenceDiagramToSequenceChart
    arrow_color::StyleColor = get_mermaid_style(nothing, :arrow_color)
end

@iomap struct MermaidSequenceDiagramToSequenceChartIoMap
    projection::Any
    input::Any
    output::Any
    places::Any
end

# The kinds of an event: the end of a message, which shows no mark, and a note.
const _MERMAID_MESSAGE_EVENT_KIND = 1
const _MERMAID_NOTE_EVENT_KIND = 2

_make_mermaid_event_kinds() =
    Any[SequenceChartEventKind("message"; visible = false), SequenceChartEventKind("note"; symbol = :note)]

# The kind of an arrow of each of the eight arrows of a message, in the order of
# `_MERMAID_MESSAGE_ARROWS`, all in `color`.
_make_mermaid_arrow_kinds(color) =
    Any[SequenceChartArrowKind(arrow; color, line_style = line, arrowhead = head !== :none)
        for (arrow, line, head) in _MERMAID_MESSAGE_ARROWS]

_get_mermaid_arrow_kind(message) =
    something(findfirst(arrow -> arrow[2] === message.line && arrow[3] === message.head,
                        _MERMAID_MESSAGE_ARROWS), 1)

# The lanes, the events and the arrows of `diagram`, with the path of the
# statement of each.
function _collect_mermaid_sequence_parts(diagram)
    lane_names = String[]
    lane_labels = String[]
    lane_paths = Union{Nothing,Vector{ReferenceStep}}[]
    times = Float64[]; axes = Int[]; kinds = Int[]; labels = String[]; ordinals = Int[]
    event_paths = Vector{ReferenceStep}[]
    sources = Int[]; targets = Int[]; arrow_kinds = Int[]; arrow_labels = String[]
    arrow_paths = Vector{ReferenceStep}[]
    ordinal = 0
    function find_lane!(name)
        index = findfirst(==(name), lane_names)
        index === nothing || return index
        push!(lane_names, name); push!(lane_labels, name); push!(lane_paths, nothing)
        length(lane_names)
    end
    function push_event!(lane, kind, label, path)
        push!(times, Float64(ordinal)); push!(axes, lane); push!(kinds, kind)
        push!(labels, label); push!(ordinals, ordinal); push!(event_paths, path)
        length(times)
    end
    if diagram isa MermaidSequenceDiagram
        _visit_mermaid_statements(diagram.statements) do statement, path
            if statement isa MermaidParticipant
                lane = find_lane!(statement.name)
                lane_labels[lane] = isempty(statement.text) ? statement.name : statement.text
                lane_paths[lane] = path
            elseif statement isa MermaidMessage
                source, target = find_lane!(statement.source), find_lane!(statement.target)
                ordinal += 1
                send = push_event!(source, _MERMAID_MESSAGE_EVENT_KIND, "", path)
                source == target && (ordinal += 1)
                receipt = push_event!(target, _MERMAID_MESSAGE_EVENT_KIND, "", path)
                push!(sources, send); push!(targets, receipt)
                push!(arrow_kinds, _get_mermaid_arrow_kind(statement))
                push!(arrow_labels, statement.text); push!(arrow_paths, path)
            elseif statement isa MermaidNote
                ordinal += 1
                for (index, name) in enumerate(statement.participants)
                    push_event!(find_lane!(name), _MERMAID_NOTE_EVENT_KIND,
                                index == 1 ? statement.text : "", path)
                end
            end
        end
    end
    (; lane_labels, lane_paths, times, axes, kinds, labels, ordinals, event_paths,
       sources, targets, arrow_kinds, arrow_labels, arrow_paths)
end

function print_document(p::MermaidSequenceDiagramToSequenceChart, recursion,
                        diagram::MermaidSequenceDiagram, ctx)
    iomap_cell = Cell(nothing)
    places = Cell(@computation _collect_mermaid_sequence_parts(diagram))
    paths = make_output_path_cells(diagram, path -> begin
        iomap = iomap_cell[]
        iomap === nothing ? nothing : map_reference_forward(p, iomap, path)
    end)
    # Positional: title, axes, events, arrows, event_kinds, arrow_kinds, axis_order,
    # orientation, timeline, gutter, style, selection, mouse_target.
    chart = SequenceChart(
        Cell(""),
        CellVector(@computation Any[SequenceChartAxis(label) for label in places[].lane_labels]),
        Cell(@computation let parts = places[]
            SequenceChartEvents(parts.times, parts.axes; kinds = parts.kinds, labels = parts.labels,
                                ordinals = parts.ordinals)
        end),
        Cell(@computation let parts = places[]
            SequenceChartArrows(parts.sources, parts.targets; kinds = parts.arrow_kinds, labels = parts.arrow_labels)
        end),
        CellVector(_make_mermaid_event_kinds()),
        CellVector(@computation _make_mermaid_arrow_kinds(p.arrow_color)),
        Cell(nothing),
        Cell(:vertical),
        Cell(SequenceChartTimeline(; mode = :ordinal)),
        Cell(SequenceChartGutter(; visible = false)),
        Cell(SequenceChartStyle(; event_labels = true)),
        paths.selection, paths.mouse_target)
    iomap = MermaidSequenceDiagramToSequenceChartIoMap(p, diagram, chart, places)
    iomap_cell[] = iomap
    iomap
end

# statements[i]… of a message ↔ arrows.row(k), of a note ↔ events.row(k), of a
# participant ↔ axes[i]. A part maps to its whole statement and back.
function map_reference_forward(::MermaidSequenceDiagramToSequenceChart, iomap, reference)
    reference === nothing && return nothing
    reference isa EmptyReference && return @reference ::SequenceChart
    steps = _get_mermaid_reference_steps(reference)
    places, chart = iomap.places, iomap.output
    for (row, path) in enumerate(places.arrow_paths)
        _find_mermaid_path_rest(path, steps) === nothing || return get_arrow_reference(chart, row)
    end
    for (row, path) in enumerate(places.event_paths)
        _find_mermaid_path_rest(path, steps) === nothing || return get_event_reference(chart, row)
    end
    for (lane, path) in enumerate(places.lane_paths)
        path === nothing && continue
        _find_mermaid_path_rest(path, steps) === nothing || return get_axis_reference(chart, lane)
    end
    nothing
end

function map_reference_backward(::MermaidSequenceDiagramToSequenceChart, iomap, reference)
    reference === nothing && return nothing
    places, diagram = iomap.places, iomap.input
    statement(paths, index) = 1 <= index <= length(paths) && paths[index] !== nothing ?
        _make_mermaid_reference(diagram, paths[index]) : nothing
    @reference_case reference begin
        ∅ => @reference ::MermaidSequenceDiagram
        ::SequenceChart.arrows.row(k).rest... => statement(places.arrow_paths, k)
        ::SequenceChart.events.row(k).rest... => statement(places.event_paths, k)
        ::SequenceChart.axes[i].rest... => statement(places.lane_paths, i)
        __ => nothing
    end
end

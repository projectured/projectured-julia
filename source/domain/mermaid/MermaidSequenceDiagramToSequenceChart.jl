# Fragment of `MermaidModule`.
#
# MermaidSequenceDiagram → SequenceChart: the drawing of a sequence diagram as a
# vertical sequence chart, as a UML sequence diagram stands: the participants side
# by side, and the time down. The chart takes the size that it needs.
#
# - Each participant is a lane, in the order that the text first names it, and its
#   name is its text, or its name when it has no text.
# - Each message is an arrow between two events: the send on the lane of the
#   source and the receipt on the lane of the target. The two share one ordinal,
#   so the arrow is flat, and the timeline is `:ordinal`. A message of a
#   participant to itself joins two events on one lane and one ordinal, so its
#   arrow draws as a loop beside the lane.
# - The kind of an arrow follows the line and the head of the message: one kind
#   for each of the eight arrows of Mermaid. Each kind takes the colour
#   `arrow_color` of the theme, so every arrow has one colour, as Mermaid draws.
#   The ends of a message are events of a kind that draws no mark.
# - Each note is an event of the note kind on each lane that it names, on an
#   ordinal of its own, so a note over two lanes draws one box over both. The
#   first event holds the text of the note.
# - Each frame is a frame of the chart, from the first to the last event of its
#   statements, with its kind in the tab and the text of its first section in
#   brackets. Each other section that holds an event is a section of the frame. A
#   frame that holds no event draws nothing.
# - The chart shows no time scale and no hairline.
#
# The IO map keeps the statement of each arrow, each event, each frame and each
# lane, so a click on an arrow, a note, a frame or a lane selects its statement, and
# a selection of a statement maps on to its part.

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
    Any[SequenceChartArrowKind(arrow; color, line_style = line, head)
        for (arrow, line, head) in _MERMAID_MESSAGE_ARROWS]

_get_mermaid_arrow_kind(message) =
    something(findfirst(arrow -> arrow[2] === message.line && arrow[3] === message.head,
                        _MERMAID_MESSAGE_ARROWS), 1)

# The text of a frame and of a section, in brackets as Mermaid draws it, or the
# empty text.
_format_mermaid_frame_text(text::AbstractString) = isempty(text) ? "" : string("[", text, "]")

# The lanes, the events, the arrows and the frames of `diagram`, with the path of
# the statement of each.
function _collect_mermaid_sequence_parts(diagram)
    lane_names = String[]
    lane_labels = String[]
    lane_paths = Union{Nothing,Vector{ReferenceStep}}[]
    times = Float64[]; axes = Int[]; kinds = Int[]; labels = String[]; ordinals = Int[]
    event_paths = Vector{ReferenceStep}[]
    sources = Int[]; targets = Int[]; arrow_kinds = Int[]; arrow_labels = String[]
    arrow_paths = Vector{ReferenceStep}[]
    first_events = Int[]; last_events = Int[]; frame_kinds = String[]; frame_labels = String[]
    frame_paths = Vector{ReferenceStep}[]
    section_frames = Int[]; section_events = Int[]; section_labels = String[]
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
    frames = Pair{MermaidFrame,Vector{ReferenceStep}}[]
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
                receipt = push_event!(target, _MERMAID_MESSAGE_EVENT_KIND, "", path)
                push!(sources, send); push!(targets, receipt)
                push!(arrow_kinds, _get_mermaid_arrow_kind(statement))
                push!(arrow_labels, statement.text); push!(arrow_paths, path)
            elseif statement isa MermaidNote
                ordinal += 1
                for (place, name) in enumerate(statement.participants)
                    push_event!(find_lane!(name), _MERMAID_NOTE_EVENT_KIND,
                                place == 1 ? statement.text : "", path)
                end
            elseif statement isa MermaidFrame
                push!(frames, statement => path)
            end
        end
    end
    # A frame reaches from the first to the last event of its statements, and a
    # section starts at its first event. The events of a frame follow each other.
    holds(path) = event_path -> _find_mermaid_path_rest(path, event_path) !== nothing
    for (frame, path) in frames
        first_event, last_event = findfirst(holds(path), event_paths), findlast(holds(path), event_paths)
        first_event === nothing && continue
        sections = collect(frame.sections)
        push!(first_events, first_event); push!(last_events, last_event)
        push!(frame_kinds, string(frame.kind)); push!(frame_paths, path)
        push!(frame_labels, isempty(sections) ? "" : _format_mermaid_frame_text(sections[1].text))
        for index in 2:length(sections)
            start = findfirst(holds(_extend_mermaid_path(path, "sections", index)), event_paths)
            start === nothing && continue
            push!(section_frames, length(first_events)); push!(section_events, start)
            push!(section_labels, _format_mermaid_frame_text(sections[index].text))
        end
    end
    (; lane_labels, lane_paths, times, axes, kinds, labels, ordinals, event_paths,
       sources, targets, arrow_kinds, arrow_labels, arrow_paths,
       first_events, last_events, frame_kinds, frame_labels, frame_paths,
       section_frames, section_events, section_labels)
end

function print_document(p::MermaidSequenceDiagramToSequenceChart, recursion,
                        diagram::MermaidSequenceDiagram, ctx::PrinterContext)
    iomap_cell = Cell(nothing)
    places = Cell(@computation _collect_mermaid_sequence_parts(diagram))
    paths = make_output_path_cells(diagram, path -> begin
        iomap = iomap_cell[]
        iomap === nothing ? nothing : map_reference_forward(p, iomap, path)
    end)
    # Positional: title, axes, events, arrows, frames, event_kinds, arrow_kinds,
    # axis_order, orientation, timeline, gutter, style, selection, mouse_target.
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
        Cell(@computation let parts = places[]
            SequenceChartFrames(parts.first_events, parts.last_events; kinds = parts.frame_kinds,
                                labels = parts.frame_labels, section_frames = parts.section_frames,
                                section_events = parts.section_events, section_labels = parts.section_labels)
        end),
        CellVector(_make_mermaid_event_kinds()),
        CellVector(@computation _make_mermaid_arrow_kinds(p.arrow_color)),
        Cell(nothing),
        Cell(:vertical),
        Cell(SequenceChartTimeline(; mode = :ordinal)),
        Cell(SequenceChartGutter(; visible = false, hairlines = false)),
        Cell(SequenceChartStyle(; event_labels = true)),
        paths.selection, paths.mouse_target)
    iomap = MermaidSequenceDiagramToSequenceChartIoMap(p, diagram, chart, places)
    iomap_cell[] = iomap
    iomap
end

# statements[i]… of a message ↔ arrows.row(k), of a note ↔ events.row(k), of a
# frame ↔ frames.row(k), of a participant ↔ axes[i]. A part maps to its whole
# statement and back. A frame holds the statements inside it, so a statement maps
# to its own part first, and a frame inside another to its own row.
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
    for row in reverse(eachindex(places.frame_paths))
        _find_mermaid_path_rest(places.frame_paths[row], steps) === nothing ||
            return get_frame_reference(chart, row)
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
        ::SequenceChart.frames.row(k).rest... => statement(places.frame_paths, k)
        ::SequenceChart.axes[i].rest... => statement(places.lane_paths, i)
        __ => nothing
    end
end

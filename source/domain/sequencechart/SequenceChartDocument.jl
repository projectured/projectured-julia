# Fragment of `SequenceChartModule`.
#
# The sequence chart document domain: lanes with occurrences on them, arrows
# between those occurrences, and a mapping from time to a readable axis.
#
# A sequence chart answers one question — *what happened where, in what order, and
# what caused what* — and it answers it for anything with participants and
# messages: a simulation trace, a protocol exchange, a distributed system's logs,
# a UML interaction. So this domain knows only the shapes that question needs:
#
# - an **axis** is a lane, something occurrences happen to;
# - an **event** is an occurrence on a lane at a time;
# - an **arrow** connects two events, one causing the other;
# - a **band** is a value a lane holds between two moments;
# - a **kind** says how a class of events or arrows looks.
#
# Nothing here is specific to any of those sources. The features that *are*
# specific — module hierarchies that fold, filters that hide events, message
# taxonomies, the semantics of a "send" — belong to domains **upstream** of this
# one, which print a sequence chart the way the json domain prints syntax. An
# upstream domain hides a class of arrows by clearing a kind's `visible`; it folds
# a subtree of modules by printing a different lane list; it summarises a filtered
# chain by printing one arrow whose kind is `elided`. This file never learns what
# a module is.
#
# Bulk data — the event and arrow tables — is held as whole column vectors, one
# reactive cell per column, exactly as chart series are: a column is bulk leaf
# data, not navigable structure, and per-row cells would cost far more than they
# buy. Reassigning a column is what repaints, which is also how a live producer
# feeds a growing chart.
using ..KernelModule
using ..PlatformModule

using ..KernelModule



@domain SequenceChart

# ── Axes ─────────────────────────────────────────────────────────────────

"""
A lane: one participant, one horizontal (or vertical) line, and everything that
happened to it.

`bands` are the state strips drawn along the lane — usually none or one. A
`nothing` `color` takes the projection's theme default.
"""
@document struct SequenceChartAxis <: SequenceChartDocument
    label::String
    bands::CellVector = CellVector()
    color::Any = nothing
    visible::Bool = true
end

function SequenceChartAxis(label::AbstractString, bands::AbstractVector;
                           color=nothing, visible::Bool=true)
    SequenceChartAxis(String(label), CellVector(bands), color, visible, nothing)
end

SequenceChartAxis(label::AbstractString; color=nothing, visible::Bool=true) =
    SequenceChartAxis(String(label), CellVector(), color, visible, nothing)

# ── Events ───────────────────────────────────────────────────────────────

"""
Every occurrence in the chart, as parallel columns. The row index is an event's
identity: arrows name their endpoints by it, bands anchor to it.

Rows must ascend by `times`. That order is not a convenience — the `:step` and
`:nonlinear` timeline mappings walk it cumulatively, so it *is* the sequence the
chart shows.

`ordinals` earns its place twice. An upstream filter that drops events keeps the
original numbers here, so `:ordinal` mode still shows a gap where something was
hidden rather than closing ranks. And rows sharing an ordinal share one timeline
coordinate, which is how a single occurrence appears on several lanes — an
initialization step that touches every participant at once — without consuming
several slots.
"""
@document struct SequenceChartEvents <: SequenceChartDocument
    times::Any = Float64[]
    axes::Any = Int[]
    kinds::Any = Int[]
    labels::Any = nothing
    ordinals::Any = nothing
end

function SequenceChartEvents(times::AbstractVector, axes::AbstractVector;
                             kinds=Int[], labels=nothing, ordinals=nothing)
    SequenceChartEvents(times, axes, kinds, labels, ordinals, nothing)
end

"""
    get_event_count(events) -> Int

How many rows the table really has: the shortest of the columns that must be
present, so a half-written table renders what it can instead of throwing.

Use it to know how many events a sequence chart has.

# Example

    events_1 = SequenceChartEvents([0.0, 1.0], [1, 2]; labels = ["send", "receive"])
    count_1 = get_event_count(events_1)

See also `get_event_label` and `get_arrow_count`.

For the assistant.
"""
function get_event_count end

get_event_count(e::SequenceChartEvents) = min(length(e.times), length(e.axes))
get_event_count(events::ReferencedDocument) = get_event_count(get_document(events))

"""
    get_event_axis(events, i) -> Int

Which lane row `i` sits on, by lane *identity* (its index in `chart.axes`), not
by display position.
"""
get_event_axis(e::SequenceChartEvents, i::Integer) = i <= length(e.axes) ? Int(e.axes[i]) : 0

"""
    get_event_kind(events, i) -> Int

Row `i`'s kind index, or `0` when the table leaves kinds unset — which the
projection draws with the domain's default mark.
"""
get_event_kind(e::SequenceChartEvents, i::Integer) = i <= length(e.kinds) ? Int(e.kinds[i]) : 0

"""
    get_event_label(events, i) -> String | nothing

Row `i`'s label, when the table carries any.

Use it to read the label of one event of a sequence chart.

# Example

    events_1 = SequenceChartEvents([0.0, 1.0], [1, 2]; labels = ["send", "receive"])
    label_1 = get_event_label(events_1, 1)

See also `get_event_count` and `get_arrow_label`.

For the assistant.
"""
function get_event_label end

get_event_label(e::SequenceChartEvents, i::Integer) =
    e.labels === nothing || i > length(e.labels) ? nothing : String(e.labels[i])
get_event_label(events::ReferencedDocument, index::Integer) = get_event_label(get_document(events), index)

# ── Arrows ───────────────────────────────────────────────────────────────

"""
Every causal connection, as parallel columns over event row indices.

Arrows connect *events*, not times: outside `:time` mode a bare time names a
range of the axis rather than a point, so only an occurrence pins an end of an
arrow unambiguously.

`source_axes`/`target_axes` override which lane an end attaches to, `0` or
`nothing` meaning "the lane the event is on". That override is what lets an
upstream domain say "this send happened on the caller's lane even though the
event belongs to the callee", and what lets one initialization event fan out to
every lane it touched.
"""
@document struct SequenceChartArrows <: SequenceChartDocument
    sources::Any = Int[]
    targets::Any = Int[]
    kinds::Any = Int[]
    labels::Any = nothing
    source_axes::Any = nothing
    target_axes::Any = nothing
end

function SequenceChartArrows(sources::AbstractVector, targets::AbstractVector;
                             kinds=Int[], labels=nothing,
                             source_axes=nothing, target_axes=nothing)
    SequenceChartArrows(sources, targets, kinds, labels, source_axes, target_axes, nothing)
end

"""
    get_arrow_count(arrows) -> Int

How many arrows the table really has — the shorter of the two endpoint columns.

Use it to know how many arrows a sequence chart has.

# Example

    arrows_1 = SequenceChartArrows([1], [2]; labels = ["request"])
    count_1 = get_arrow_count(arrows_1)

See also `get_arrow_label` and `get_event_count`.

For the assistant.
"""
function get_arrow_count end

get_arrow_count(a::SequenceChartArrows) = min(length(a.sources), length(a.targets))
get_arrow_count(arrows::ReferencedDocument) = get_arrow_count(get_document(arrows))

"""
    get_arrow_kind(arrows, k) -> Int

Arrow `k`'s kind index, or `0` for the default.
"""
get_arrow_kind(a::SequenceChartArrows, k::Integer) = k <= length(a.kinds) ? Int(a.kinds[k]) : 0

"""
    get_arrow_label(arrows, k) -> String | nothing

Arrow `k`'s label, when the table carries any.

Use it to read the label of one arrow of a sequence chart.

# Example

    arrows_1 = SequenceChartArrows([1], [2]; labels = ["request"])
    label_1 = get_arrow_label(arrows_1, 1)

See also `get_arrow_count` and `get_event_label`.

For the assistant.
"""
function get_arrow_label end

get_arrow_label(a::SequenceChartArrows, k::Integer) =
    a.labels === nothing || k > length(a.labels) ? nothing : String(a.labels[k])
get_arrow_label(arrows::ReferencedDocument, index::Integer) = get_arrow_label(get_document(arrows), index)

"""
    get_arrow_source_axis(arrows, events, k) -> Int
    get_arrow_target_axis(arrows, events, k) -> Int

Which lane an arrow's end attaches to: its override when the table carries one,
otherwise the lane of the event it starts or finishes at.
"""
function get_arrow_source_axis(a::SequenceChartArrows, e::SequenceChartEvents, k::Integer)
    override = _axis_override(a.source_axes, k)
    override != 0 && return override
    row = k <= length(a.sources) ? Int(a.sources[k]) : 0
    row == 0 ? 0 : get_event_axis(e, row)
end

function get_arrow_target_axis(a::SequenceChartArrows, e::SequenceChartEvents, k::Integer)
    override = _axis_override(a.target_axes, k)
    override != 0 && return override
    row = k <= length(a.targets) ? Int(a.targets[k]) : 0
    row == 0 ? 0 : get_event_axis(e, row)
end

_axis_override(column, k::Integer) =
    column === nothing || k > length(column) ? 0 : Int(column[k])

# ── Frames ───────────────────────────────────────────────────────────────

"""
Every frame of the chart, as parallel columns over event row indices: a box
around a part of the trace, as UML draws a combined fragment such as an
alternative or a loop.

Frame `k` holds the event rows `first_events[k]` to `last_events[k]`, and its box
reaches over the lanes of those events. `kinds[k]` is the text in the tab at its
top-left corner, such as `"alt"` or `"loop"`, and `labels[k]` the text after the
tab, such as a condition.

The sections are three more parallel columns: section `j` belongs to the frame
`section_frames[j]`, starts at the event row `section_events[j]`, and has the
text `section_labels[j]`. A section draws a dashed line across its frame, with
its text under the line. Frames nest: a frame whose rows lie inside the rows of
another draws inside its box.
"""
@document struct SequenceChartFrames <: SequenceChartDocument
    first_events::Any = Int[]
    last_events::Any = Int[]
    kinds::Any = String[]
    labels::Any = nothing
    section_frames::Any = Int[]
    section_events::Any = Int[]
    section_labels::Any = nothing
end

function SequenceChartFrames(first_events::AbstractVector, last_events::AbstractVector;
                             kinds=String[], labels=nothing, section_frames=Int[],
                             section_events=Int[], section_labels=nothing)
    SequenceChartFrames(first_events, last_events, kinds, labels, section_frames,
                        section_events, section_labels, nothing)
end

# How many frames the table really has — the shorter of the two row columns.
_get_frame_count(f::SequenceChartFrames) = min(length(f.first_events), length(f.last_events))

# The kind and the label of frame `k`, the empty text when the table carries none.
_get_frame_kind(f::SequenceChartFrames, k::Integer) =
    k <= length(f.kinds) ? String(f.kinds[k]) : ""
_get_frame_label(f::SequenceChartFrames, k::Integer) =
    f.labels === nothing || k > length(f.labels) ? "" : String(f.labels[k])

_get_section_count(f::SequenceChartFrames) = min(length(f.section_frames), length(f.section_events))
_get_section_label(f::SequenceChartFrames, j::Integer) =
    f.section_labels === nothing || j > length(f.section_labels) ? "" : String(f.section_labels[j])

# ── Bands ────────────────────────────────────────────────────────────────

"""
A state strip along a lane: sample-and-hold, so `values[i]` holds from its own
moment until the next sample's.

`events` anchors a sample to an event row instead of to a bare time. That
matters wherever several events share a time: the raw time names the whole
zero-time region, while the state changed at one particular point inside it.

`states` names the values for display (`"IDLE"`, `"TRANSMIT"`), and `colors`
overrides the palette. Both are optional; a band with neither shows numbers in
cycled colors.
"""
@document struct SequenceChartBandSeries <: SequenceChartDocument
    times::Any
    values::Any
    events::Any = nothing
    states::Any = nothing
    colors::Any = nothing
end

function SequenceChartBandSeries(times::AbstractVector, values::AbstractVector;
                                 events=nothing, states=nothing, colors=nothing)
    SequenceChartBandSeries(times, values, events, states, colors, nothing)
end

"""
    get_band_state_name(band, value) -> String

What a band value reads as: its entry in `states` when there is one, else the
number itself.
"""
function get_band_state_name(b::SequenceChartBandSeries, value::Real)
    names = b.states
    names === nothing && return _number_label(value)
    index = round(Int, value) + 1        # states are listed from value 0 up
    (1 <= index <= length(names)) ? String(names[index]) : _number_label(value)
end

_number_label(v::Real) = begin
    f = Float64(v)
    isfinite(f) && f == round(f) ? string(round(Int, f)) : string(f)
end

# ── Kinds ────────────────────────────────────────────────────────────────

"""
A class of event and how it draws.

This is the seam an upstream domain styles the chart through: it classifies its
own occurrences — a send, a receive, a timer firing — and the chart renders
whatever the kind says, without knowing what any of those words mean.

`symbol` is the mark of the event, a marker of the chart slice such as
`:circle`, `:diamond` or `:triangle_up`. The symbol `:note` draws no mark: the
event draws its label in a box on its lane. The events of one ordinal and one
note kind draw one box from the first to the last of their lanes, with the label
of the first, so a note can stand over several lanes.
"""
@document struct SequenceChartEventKind <: SequenceChartDocument
    name::String
    symbol::Symbol = :circle
    color::Any = nothing
    visible::Bool = true
end

function SequenceChartEventKind(name::AbstractString; symbol::Symbol=:circle,
                                color=nothing, visible::Bool=true)
    SequenceChartEventKind(String(name), symbol, color, visible, nothing)
end

"""
A class of arrow and how it draws.

`route` picks the shape: `:auto` arcs an arrow whose ends share a lane (a
straight line there would vanish into the lane) and draws every other one
straight. `elided` marks an arrow that stands for a chain of hidden steps rather
than a single one — the zigzag that tells a reader "something was filtered out
between these two points", which is what keeps a filtered chart honest.

`head` is the mark at the end of the arrow: `:filled`, a filled triangle;
`:open`, two lines; `:cross`, an x where the line ends, as UML draws a lost
message; or `:none`.

`visible` is the whole of the show-and-hide story: an upstream domain that wants
its reuse arrows off by default ships them as a kind with `visible = false`.
"""
@document struct SequenceChartArrowKind <: SequenceChartDocument
    name::String
    color::Any = nothing
    line_style::Symbol = :solid
    head::Symbol = :filled
    elided::Bool = false
    route::Symbol = :auto
    visible::Bool = true
end

function SequenceChartArrowKind(name::AbstractString; color=nothing,
                                line_style::Symbol=:solid, head::Symbol=:filled,
                                elided::Bool=false, route::Symbol=:auto,
                                visible::Bool=true)
    SequenceChartArrowKind(String(name), color, line_style, head, elided,
                           route, visible, nothing)
end

# ── Timeline, gutter, style ──────────────────────────────────────────────

"""
How time becomes distance.

`:time` is faithful and often useless: real traces mix microseconds with
seconds, and a proportional axis can show one scale or the other, never both.
`:ordinal` spaces events by their number, `:step` gives each one equal room, and
`:nonlinear` compresses every gap through an arctangent so that the smallest
stays visible, the largest stays finite, and the order of their lengths survives.

`nonlinear_focus` is the gap length treated as typical (`nothing` derives it from
the data); `nonlinear_minimum` is the share of a slot even a zero-length gap
keeps, which is what gives same-time events room to be told apart.
"""
@document struct SequenceChartTimeline <: SequenceChartDocument
    mode::Symbol = :time
    nonlinear_focus::Any = nothing
    nonlinear_minimum::Float64 = 0.1
end

"""
The time scale drawn alongside the chart: tick marks and their labels, the
hairlines that carry a tick across the lanes, the readout that follows the
pointer, and the readout of the window's own extent.
"""
@document struct SequenceChartGutter <: SequenceChartDocument
    visible::Bool = true
    hairlines::Bool = true
    cursor_readout::Bool = true
    range_readout::Bool = true
end

"""
Chart-wide visual style. Every field defaults, so `SequenceChartStyle()`
constructs and a chart names only what it overrides. A `nothing` color or font
means "take the projection's theme default", resolved at print time; a `nothing`
`color_cycle`, the default, takes the `series_colors` of the theme.

The metric fields are the ones that change how the chart *reads* rather than how
it looks: `split_horizon_viewports` decides when an arrow is too long to draw
whole, `arc_height_buckets` how far neighbouring same-lane arcs separate, and
`zero_time_shading` whether the stretches where the clock stands still are
called out.
"""
@document struct SequenceChartStyle <: SequenceChartDocument
    background::Any = nothing
    axis_color::Any = nothing
    axis_label_font::Any = nothing
    label_font::Any = nothing
    gutter_background::Any = nothing
    tick_color::Any = nothing
    color_cycle::Any = nothing
    event_radius::Int = 3
    arrow_width::Int = 1
    arrowhead_size::Int = 8
    arc_min_height::Int = 15
    arc_height_buckets::Int = 4
    split_horizon_viewports::Int = 3
    split_stub_px::Int = 80
    axis_spacing::Any = nothing
    zero_time_shading::Bool = true
    event_labels::Bool = false
    arrow_labels::Bool = true
    band_labels::Bool = true
end

# ── The chart ────────────────────────────────────────────────────────────

"""
A sequence chart: lanes, the occurrences on them, the arrows between those, the
frames around parts of the trace, the kind tables that style them, and how time
maps to distance.

`axes` is identity order — an event's `axes` column indexes into it — while
`axis_order` is the display permutation. Keeping the two apart means reordering
lanes never touches the event table.

`orientation` is `:horizontal` (time runs right, lanes stack down) or
`:vertical` (time runs down, lanes side by side — how a UML sequence diagram
reads). It costs the renderer nothing: everything is computed in flow-and-cross
terms and placed by one frame.
"""
@document struct SequenceChart <: SequenceChartDocument
    title::String = ""
    axes::CellVector = CellVector()
    events::Any = SequenceChartEvents()
    arrows::Any = SequenceChartArrows()
    frames::Any = SequenceChartFrames()
    event_kinds::CellVector = CellVector()
    arrow_kinds::CellVector = CellVector()
    axis_order::Any = nothing
    orientation::Symbol = :horizontal
    timeline::Any = SequenceChartTimeline()
    gutter::Any = SequenceChartGutter()
    style::Any = SequenceChartStyle()
end

function SequenceChart(title::AbstractString, axes::AbstractVector;
                       events=SequenceChartEvents(), arrows=SequenceChartArrows(),
                       frames=SequenceChartFrames(), event_kinds=Any[], arrow_kinds=Any[],
                       axis_order=nothing, orientation::Symbol=:horizontal,
                       timeline=SequenceChartTimeline(), gutter=SequenceChartGutter(),
                       style=SequenceChartStyle())
    SequenceChart(String(title), CellVector(axes), events, arrows, frames,
                  CellVector(event_kinds), CellVector(arrow_kinds),
                  axis_order, orientation, timeline, gutter, style, nothing)
end

"""
    get_axis_display_order(chart) -> Vector{Int}

The lanes in the order they are drawn: the permutation when the chart carries a
valid one, otherwise the order they are listed in.

A permutation that has gone stale — the wrong length, or naming a lane twice —
is ignored rather than obeyed, so a half-finished edit degrades to the listed
order instead of dropping lanes off the picture.
"""
function get_axis_display_order(chart::SequenceChart)
    n = length(chart.axes)
    order = chart.axis_order
    order === nothing && return collect(1:n)
    length(order) == n || return collect(1:n)
    seen = falses(n)
    for value in order
        i = Int(value)
        (1 <= i <= n && !seen[i]) || return collect(1:n)
        seen[i] = true
    end
    Int[Int(value) for value in order]
end

# ── Editing ──────────────────────────────────────────────────────────────
#
# The tables are columns, so an edit is a column rewrite rather than an element
# insert — and because rows are addressed by index, a rewrite that shifts rows
# has to carry every index that pointed at them. These helpers own that
# bookkeeping so no caller has to reproduce it.

_field_reference(document, field::AbstractString) =
    annotate_reference_types(document,
        ConcreteReference(FieldReferenceStep(field), EmptyReference()))

# Rewrite a column through the row map `f`, keeping `nothing` columns absent.
_remap(column, f) = column === nothing ? nothing : [f(Int(v)) for v in column]

"""
    insert_events(chart, at; times, axes, kinds, labels, ordinals) -> Operation

Insert rows into the event table before row `at`, shifting everything after it
along — and with it every arrow endpoint, band anchor and frame row that named a
shifted row, so the chart stays consistent.
"""
function insert_events(chart::SequenceChart, at::Integer; times, axes,
                       kinds=nothing, labels=nothing, ordinals=nothing)
    events = chart.events
    n = get_event_count(events)
    at = clamp(Int(at), 1, n + 1)
    count = min(length(times), length(axes))
    count == 0 && return nothing

    shift(row) = row >= at ? row + count : row
    operations = Any[
        ReplaceReferencedValueOperation(events, "times",
            _splice(events.times, at, times, 0.0)),
        ReplaceReferencedValueOperation(events, "axes",
            _splice(events.axes, at, axes, 0)),
        ReplaceReferencedValueOperation(events, "kinds",
            _splice(events.kinds, at, kinds === nothing ? zeros(Int, count) : kinds, 0))]
    events.labels === nothing || push!(operations,
        ReplaceReferencedValueOperation(events, "labels",
            _splice(events.labels, at, labels === nothing ? fill("", count) : labels, "")))
    events.ordinals === nothing || push!(operations,
        ReplaceReferencedValueOperation(events, "ordinals",
            _splice(events.ordinals, at, ordinals === nothing ? collect(at:(at+count-1)) : ordinals, 0)))
    _push_row_remaps!(operations, chart, shift)
    CompoundOperation(operations)
end

"""
    delete_events(chart, rows; lane_map=identity) -> Operation

Delete event rows, and with them every arrow that ended at one — an arrow whose
cause or consequence is gone has nothing left to mean. A frame whose first or
last row goes, and a section whose first row goes, go with it in the same way.
Surviving indices are renumbered.

`lane_map` renumbers the surviving rows' lane column in the *same* rewrite. It
exists because a caller deleting a lane needs both edits, and issuing them as
two operations would mean the second one was built from the column as it was
before the first — silently putting the deleted rows back.
"""
function delete_events(chart::SequenceChart, rows; lane_map=identity)
    events = chart.events
    n = get_event_count(events)
    doomed = Set{Int}(Int(r) for r in rows if 1 <= Int(r) <= n)
    (isempty(doomed) && lane_map === identity) && return nothing
    keep = [i for i in 1:n if !(i in doomed)]

    # New index of a surviving row; 0 for a deleted one.
    renumber = zeros(Int, n)
    for (new_index, old_index) in enumerate(keep)
        renumber[old_index] = new_index
    end
    map_row(row) = (1 <= row <= n) ? renumber[row] : 0

    operations = Any[
        ReplaceReferencedValueOperation(events, "times", _keep_rows(events.times, keep)),
        ReplaceReferencedValueOperation(events, "axes",
            _narrow(Any[lane_map(Int(events.axes[i])) for i in keep if i <= length(events.axes)])),
        ReplaceReferencedValueOperation(events, "kinds", _keep_rows(events.kinds, keep))]
    events.labels === nothing || push!(operations,
        ReplaceReferencedValueOperation(events, "labels", _keep_rows(events.labels, keep)))
    events.ordinals === nothing || push!(operations,
        ReplaceReferencedValueOperation(events, "ordinals", _keep_rows(events.ordinals, keep)))
    _push_arrow_deletions!(operations, chart, map_row)
    _push_band_remaps!(operations, chart, map_row)
    _push_frame_deletions!(operations, chart, map_row)
    CompoundOperation(operations)
end

"""
    delete_axis(chart, index) -> Operation

Remove a lane, everything that happened on it, and the arrows that reached it.

Three index spaces have to survive this: the events' lane column, the arrows'
lane overrides, and the display permutation. Each is renumbered past the hole
rather than left pointing at the wrong lane.
"""
function delete_axis(chart::SequenceChart, index::Integer)
    n = length(chart.axes)
    index = Int(index)
    (1 <= index <= n) || return nothing
    events = chart.events

    doomed = [i for i in 1:get_event_count(events) if get_event_axis(events, i) == index]
    renumber_axis(lane) = lane > index ? lane - 1 : (lane == index ? 0 : lane)

    # The lane renumbering rides along with the row deletion rather than
    # following it: a second write to the same column would be built from the
    # column as it was *before* the deletion, and would put the deleted rows back.
    operations = Any[]
    deletion = delete_events(chart, doomed; lane_map=renumber_axis)
    deletion === nothing || append!(operations, deletion.operations)
    arrows = chart.arrows
    for field in ("source_axes", "target_axes")
        column = getproperty(arrows, Symbol(field))
        column === nothing && continue
        push!(operations, ReplaceReferencedValueOperation(arrows, field,
            _remap(column, lane -> lane == 0 ? 0 : renumber_axis(lane))))
    end
    order = chart.axis_order
    order === nothing || push!(operations,
        ReplaceReferencedValueOperation(chart, "axis_order",
            Int[renumber_axis(Int(v)) for v in order if Int(v) != index]))
    push!(operations, _delete_axis_element(chart, index))
    CompoundOperation(operations)
end

# The lane list is a CellVector of documents, so removing one is an element
# delete rather than a column rewrite.
function _delete_axis_element(chart::SequenceChart, index::Integer)
    remaining = Any[chart.axes[i] for i in 1:length(chart.axes) if i != index]
    ReplaceReferencedValueOperation(chart, "axes", CellVector(remaining))
end

"""
    move_axis(chart, from, to) -> Operation | Nothing

Move a lane to another position in the display order.

Only the permutation changes: an event still names its lane by identity, so
nothing about the data moves and no index needs repairing. Reordering lanes is
how a reader pulls two participants next to each other to see the traffic
between them, which is why it is cheap by design.
"""
function move_axis(chart::SequenceChart, from::Integer, to::Integer)
    order = get_axis_display_order(chart)
    n = length(order)
    from = Int(from); to = Int(to)
    (1 <= from <= n && 1 <= to <= n && from != to) || return nothing
    moved = order[from]
    deleteat!(order, from)
    insert!(order, to, moved)
    ReplaceReferencedValueOperation(chart, "axis_order", order)
end

# ── The verbs of a sequence chart ───────────────────────────────────────────

"""
    insert_events!(chart, at; times, axes, kinds = nothing, labels = nothing,
                   ordinals = nothing, editor = get_evaluation_editor()) -> chart

Insert events into the event table of the sequence chart `chart` before the row
`at`, and answer `chart`. Each event is one element of each list: `times`, the
time of each event, `axes`, the index of its lane, and, when given, `kinds`,
`labels` and `ordinals`. Every arrow and band that named a later row names the
same event after the insert. `chart` is a sequence chart of the window, as a
part. It is an edit of the editor, so Ctrl+Z undoes it.

Use it to add events to a sequence chart, such as the messages of a run that a
person wants to see beside the others.

# Example

    insert_events!(sequence_chart_1, 1; times = [0.5, 0.75], axes = [1, 2])

See also `delete_events!`, `make_change`.

For the assistant.
"""
function insert_events! end

insert_events!(chart::ReferencedDocument, at::Integer; times, axes, kinds = nothing, labels = nothing,
               ordinals = nothing, editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "insert_events!") do
        apply_change!(make_change(insert_events!, chart, at; times, axes, kinds, labels, ordinals, editor); editor)
        chart
    end

make_change(::typeof(insert_events!), chart::ReferencedDocument, at::Integer; times, axes,
            kinds = nothing, labels = nothing, ordinals = nothing, editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        operation = insert_events(_get_sequence_chart_document(chart), at; times, axes, kinds, labels, ordinals)
        operation === nothing && throw(ArgumentError("insert_events! takes one time and one lane for each event."))
        _make_sequence_chart_change(editor, chart, operation,
                                    string("Insert ", min(length(times), length(axes)), " events into the sequence chart"))
    end

"""
    delete_events!(chart, rows; editor = get_evaluation_editor()) -> chart

Delete the events at the rows `rows` of the event table of the sequence chart
`chart`, and every arrow that starts or ends at one of them, and answer `chart`.
The rows after them move up. `chart` is a sequence chart of the window, as a
part. It is an edit of the editor, so Ctrl+Z undoes it.

Use it to take events out of a sequence chart.

# Example

    delete_events!(sequence_chart_1, [3, 4])

See also `insert_events!`, `delete_axis!`, `make_change`.

For the assistant.
"""
function delete_events! end

delete_events!(chart::ReferencedDocument, rows; editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "delete_events!") do
        apply_change!(make_change(delete_events!, chart, rows; editor); editor)
        chart
    end

make_change(::typeof(delete_events!), chart::ReferencedDocument, rows; editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        document = _get_sequence_chart_document(chart)
        operation = delete_events(document, rows)
        operation === nothing &&
            throw(ArgumentError(string("The sequence chart has ", get_event_count(document.events),
                                       " events, and none of them is at the rows ", repr(rows), ".")))
        _make_sequence_chart_change(editor, chart, operation, "Delete events of the sequence chart")
    end

"""
    delete_axis!(chart, index; editor = get_evaluation_editor()) -> chart

Remove the lane `index` of the sequence chart `chart`, every event on it and every
arrow that reaches it, and answer `chart`. The lanes after it take the place
before. `chart` is a sequence chart of the window, as a part. It is an edit of the
editor, so Ctrl+Z undoes it.

Use it to take a participant out of a sequence chart.

# Example

    delete_axis!(sequence_chart_1, 2)

See also `move_axis!`, `delete_events!`, `make_change`.

For the assistant.
"""
function delete_axis! end

delete_axis!(chart::ReferencedDocument, index::Integer; editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "delete_axis!") do
        apply_change!(make_change(delete_axis!, chart, index; editor); editor)
        chart
    end

make_change(::typeof(delete_axis!), chart::ReferencedDocument, index::Integer; editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        document = _get_sequence_chart_document(chart)
        operation = delete_axis(document, index)
        operation === nothing &&
            throw(ArgumentError(string("The sequence chart has ", length(document.axes), " lanes, so it has no lane ",
                                       index, ".")))
        _make_sequence_chart_change(editor, chart, operation, string("Remove the lane ", index, " of the sequence chart"))
    end

"""
    move_axis!(chart, from, to; editor = get_evaluation_editor()) -> chart

Move the lane at the place `from` of the display order of the sequence chart
`chart` to the place `to`, and answer `chart`. Only the order of the lanes on the
screen changes; each event keeps its lane. `chart` is a sequence chart of the
window, as a part. It is an edit of the editor, so Ctrl+Z undoes it.

Use it to put two participants side by side, so that the traffic between them is
easy to see.

# Example

    move_axis!(sequence_chart_1, 4, 2)

See also `delete_axis!`, `make_change`.

For the assistant.
"""
function move_axis! end

move_axis!(chart::ReferencedDocument, from::Integer, to::Integer; editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "move_axis!") do
        apply_change!(make_change(move_axis!, chart, from, to; editor); editor)
        chart
    end

make_change(::typeof(move_axis!), chart::ReferencedDocument, from::Integer, to::Integer;
            editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        document = _get_sequence_chart_document(chart)
        operation = move_axis(document, from, to)
        operation === nothing &&
            throw(ArgumentError(string("A move of a lane takes two places of the display order, 1 to ",
                                       length(document.axes), ", and not ", from, " and ", to, ".")))
        _make_sequence_chart_change(editor, chart, operation,
                                    string("Move the lane ", from, " of the sequence chart to ", to))
    end

function _get_sequence_chart_document(chart::ReferencedDocument)
    document = get_document(chart)
    document isa SequenceChart ||
        throw(ArgumentError("The part is a " * string(nameof(typeof(document))) * ", not a sequence chart."))
    document
end

# The change of `operation`, which holds the documents of the part `chart`, from
# the root of the editor's document.
function _make_sequence_chart_change(editor, chart::ReferencedDocument, operation, description)
    reference = extend_reference(get_reference(chart), FieldReferenceStep("events"))
    rooted = find_rooted_operation(editor, reference, relative -> operation; description)
    rooted === nothing && throw(ArgumentError("No reader of the window carries an edit of the sequence chart."))
    RootedOperation(rooted, description)
end

# Arrows, bands and frames all index event rows; an edit that renumbers rows
# renumbers them too.
function _push_row_remaps!(operations, chart::SequenceChart, f)
    arrows = chart.arrows
    push!(operations, ReplaceReferencedValueOperation(arrows, "sources", _remap(arrows.sources, f)))
    push!(operations, ReplaceReferencedValueOperation(arrows, "targets", _remap(arrows.targets, f)))
    _push_band_remaps!(operations, chart, f)
    frames = chart.frames
    _get_frame_count(frames) == 0 && return operations
    for field in ("first_events", "last_events", "section_events")
        push!(operations, ReplaceReferencedValueOperation(frames, field,
            _remap(getproperty(frames, Symbol(field)), f)))
    end
    operations
end

# A frame whose first or last row was deleted goes with it, and so does a section
# whose first row was deleted or whose frame goes; the sections that stay name
# their frames by the new numbers.
function _push_frame_deletions!(operations, chart::SequenceChart, map_row)
    frames = chart.frames
    n = _get_frame_count(frames)
    n == 0 && return operations
    keep = [k for k in 1:n
            if map_row(Int(frames.first_events[k])) != 0 && map_row(Int(frames.last_events[k])) != 0]
    renumber = zeros(Int, n)
    for (new_index, old_index) in enumerate(keep)
        renumber[old_index] = new_index
    end
    push!(operations, ReplaceReferencedValueOperation(frames, "first_events",
        [map_row(Int(frames.first_events[k])) for k in keep]))
    push!(operations, ReplaceReferencedValueOperation(frames, "last_events",
        [map_row(Int(frames.last_events[k])) for k in keep]))
    for field in ("kinds", "labels")
        column = getproperty(frames, Symbol(field))
        column === nothing || push!(operations, ReplaceReferencedValueOperation(frames, field, _keep_rows(column, keep)))
    end
    frame_of(j) = (f = Int(frames.section_frames[j]); 1 <= f <= n ? renumber[f] : 0)
    sections = [j for j in 1:_get_section_count(frames)
                if frame_of(j) != 0 && map_row(Int(frames.section_events[j])) != 0]
    push!(operations, ReplaceReferencedValueOperation(frames, "section_frames", Int[frame_of(j) for j in sections]))
    push!(operations, ReplaceReferencedValueOperation(frames, "section_events",
        Int[map_row(Int(frames.section_events[j])) for j in sections]))
    frames.section_labels === nothing || push!(operations,
        ReplaceReferencedValueOperation(frames, "section_labels", _keep_rows(frames.section_labels, sections)))
    operations
end

function _push_band_remaps!(operations, chart::SequenceChart, f)
    for i in 1:length(chart.axes)
        axis = chart.axes[i]
        for j in 1:length(axis.bands)
            band = axis.bands[j]
            band.events === nothing && continue
            push!(operations, ReplaceReferencedValueOperation(band, "events",
                _remap(band.events, f)))
        end
    end
end

# An arrow whose endpoint was deleted goes with it.
function _push_arrow_deletions!(operations, chart::SequenceChart, map_row)
    arrows = chart.arrows
    n = get_arrow_count(arrows)
    keep = [k for k in 1:n
            if map_row(Int(arrows.sources[k])) != 0 && map_row(Int(arrows.targets[k])) != 0]
    push!(operations, ReplaceReferencedValueOperation(arrows, "sources",
        [map_row(Int(arrows.sources[k])) for k in keep]))
    push!(operations, ReplaceReferencedValueOperation(arrows, "targets",
        [map_row(Int(arrows.targets[k])) for k in keep]))
    push!(operations, ReplaceReferencedValueOperation(arrows, "kinds",
        _keep_rows(arrows.kinds, keep)))
    for field in ("labels", "source_axes", "target_axes")
        column = getproperty(arrows, Symbol(field))
        column === nothing && continue
        push!(operations, ReplaceReferencedValueOperation(arrows, field, _keep_rows(column, keep)))
    end
end

# Column surgery. A column shorter than the table (`kinds` left empty, say) is
# padded on the way so the rewrite leaves every column the same length.
function _splice(column, at::Integer, inserted, pad)
    out = collect(Any, column)
    while length(out) < at - 1
        push!(out, pad)
    end
    for (offset, value) in enumerate(inserted)
        insert!(out, min(at + offset - 1, length(out) + 1), value)
    end
    _narrow(out)
end

_keep_rows(column, keep) = column === nothing ? nothing :
    _narrow(Any[column[i] for i in keep if i <= length(column)])

# Keep columns concretely typed: they are read a row at a time in the renderer's
# inner loops, and an Any column would box every value.
function _narrow(values)
    isempty(values) && return values
    all(v -> v isa Integer, values) && return Int[Int(v) for v in values]
    all(v -> v isa Real, values) && return Float64[Float64(v) for v in values]
    all(v -> v isa AbstractString, values) && return String[String(v) for v in values]
    values
end

# ── What a row is ────────────────────────────────────────────────────────
#
# A row of a columnar table has no document of its own, so a reference reaching
# one terminates at the table with a `row(k)` step. What that step evaluates to
# is the row itself, gathered from the columns — which is what makes a selected
# event or arrow something an inspector can show.

"""
    get_event_row(events, i) -> (time, axis, kind, label) | nothing

The `i`-th occurrence, gathered from the columns. `nothing` out of range.
"""
function get_event_row(e::SequenceChartEvents, i::Integer)
    (1 <= i <= get_event_count(e)) || return nothing
    (Float64(e.times[i]), get_event_axis(e, i), get_event_kind(e, i), get_event_label(e, i))
end

"""
    get_arrow_row(arrows, k) -> (source, target, kind, label) | nothing

The `k`-th arrow, gathered from the columns. `nothing` out of range.
"""
function get_arrow_row(a::SequenceChartArrows, k::Integer)
    (1 <= k <= get_arrow_count(a)) || return nothing
    (Int(a.sources[k]), Int(a.targets[k]), get_arrow_kind(a, k), get_arrow_label(a, k))
end

"""
    get_band_row(band, i) -> (time, value) | nothing

The `i`-th sample of a state band.
"""
function get_band_row(b::SequenceChartBandSeries, i::Integer)
    n = min(length(b.times), length(b.values))
    (1 <= i <= n) || return nothing
    (Float64(b.times[i]), Float64(b.values[i]))
end

"""
    get_frame_row(frames, k) -> (first_event, last_event, kind, label) | nothing

The `k`-th frame, gathered from the columns. `nothing` out of range.
"""
function get_frame_row(f::SequenceChartFrames, k::Integer)
    (1 <= k <= _get_frame_count(f)) || return nothing
    (Int(f.first_events[k]), Int(f.last_events[k]), _get_frame_kind(f, k), _get_frame_label(f, k))
end

# The step type is domain-agnostic; what a row *is* depends on the table holding
# it, so the evaluation lives here rather than in the step's own file. A row is
# never `nothing`, so `nothing` from a row lookup is a miss, and a document that is
# not a table of rows holds none.
_find_sequence_chart_row(document::SequenceChartEvents, index) = get_event_row(document, index)
_find_sequence_chart_row(document::SequenceChartArrows, index) = get_arrow_row(document, index)
_find_sequence_chart_row(document::SequenceChartBandSeries, index) = get_band_row(document, index)
_find_sequence_chart_row(document::SequenceChartFrames, index) = get_frame_row(document, index)
_find_sequence_chart_row(document, index) = nothing

function ReferenceModule.evaluate_reference_step(step::SequenceChartRowReferenceStep, document, default)
    row = _find_sequence_chart_row(document, step.index)
    row === nothing ? default : row
end

# ── References ───────────────────────────────────────────────────────────
#
# Built structurally rather than through the `@reference` DSL: the DSL reads a
# lowercase `::t` as a runtime type and cannot then continue into an extension
# step. Annotating against the chart fills in every node's type, including the
# row's own.

"""
    get_event_reference(chart, row) -> Reference

The reference naming one occurrence, fully typed.
"""
get_event_reference(chart::SequenceChart, row::Integer) =
    annotate_reference_types(chart,
        ConcreteReference(FieldReferenceStep("events"),
            ConcreteReference(SequenceChartRowReferenceStep(Int(row)), EmptyReference())))

"""
    get_arrow_reference(chart, row) -> Reference

The reference naming one arrow, fully typed.
"""
get_arrow_reference(chart::SequenceChart, row::Integer) =
    annotate_reference_types(chart,
        ConcreteReference(FieldReferenceStep("arrows"),
            ConcreteReference(SequenceChartRowReferenceStep(Int(row)), EmptyReference())))

"""
    get_frame_reference(chart, row) -> Reference

The reference naming one frame, fully typed.
"""
get_frame_reference(chart::SequenceChart, row::Integer) =
    annotate_reference_types(chart,
        ConcreteReference(FieldReferenceStep("frames"),
            ConcreteReference(SequenceChartRowReferenceStep(Int(row)), EmptyReference())))

"""
    get_axis_reference(chart, index) -> Reference

The reference naming one lane.
"""
get_axis_reference(chart::SequenceChart, index::Integer) =
    annotate_reference_types(chart,
        ConcreteReference(FieldReferenceStep("axes"),
            ConcreteReference(ElementReferenceStep(Int(index)), EmptyReference())))

"""
    get_band_reference(chart; axis, band, row) -> Reference

The reference naming one sample of one lane's state band.
"""
get_band_reference(chart::SequenceChart; axis::Integer, band::Integer, row::Integer) =
    annotate_reference_types(chart,
        ConcreteReference(FieldReferenceStep("axes"),
            ConcreteReference(ElementReferenceStep(Int(axis)),
                ConcreteReference(FieldReferenceStep("bands"),
                    ConcreteReference(ElementReferenceStep(Int(band)),
                        ConcreteReference(SequenceChartRowReferenceStep(Int(row)),
                                          EmptyReference()))))))

_chart_field_reference(chart::SequenceChart, field::AbstractString) =
    annotate_reference_types(chart,
        ConcreteReference(FieldReferenceStep(field), EmptyReference()))

"""
    get_selected_event(chart) -> Int

Which occurrence the selection names, or `0` when it names something else.

Use it to find which event of a sequence chart the person has selected.

# Example

    events_1 = SequenceChartEvents([0.0, 1.0], [1, 2]; labels = ["send", "receive"])
    arrows_1 = SequenceChartArrows([1], [2]; labels = ["request"])
    chart_1 = SequenceChart("Request", [SequenceChartAxis("client"), SequenceChartAxis("server")];
                           events = events_1, arrows = arrows_1)
    event_1 = get_selected_event(chart_1)

See also `get_selected_arrow` and `get_event_label`.

For the assistant.
"""
function get_selected_event end

function get_selected_event(chart::SequenceChart)
    reference = chart.selection
    reference === nothing && return 0
    n = get_event_count(chart.events)
    @reference_case reference begin
        ::SequenceChart.events.row(k) => (1 <= k <= n ? k : 0)
        __ => 0
    end
end

get_selected_event(chart::ReferencedDocument) = get_selected_event(get_document(chart))

"""
    get_selected_arrow(chart) -> Int

Which arrow the selection names, or `0`.

Use it to find which arrow of a sequence chart the person has selected.

# Example

    events_1 = SequenceChartEvents([0.0, 1.0], [1, 2]; labels = ["send", "receive"])
    arrows_1 = SequenceChartArrows([1], [2]; labels = ["request"])
    chart_1 = SequenceChart("Request", [SequenceChartAxis("client"), SequenceChartAxis("server")];
                           events = events_1, arrows = arrows_1)
    arrow_1 = get_selected_arrow(chart_1)

See also `get_selected_event` and `get_arrow_label`.

For the assistant.
"""
function get_selected_arrow end

function get_selected_arrow(chart::SequenceChart)
    reference = chart.selection
    reference === nothing && return 0
    n = get_arrow_count(chart.arrows)
    @reference_case reference begin
        ::SequenceChart.arrows.row(k) => (1 <= k <= n ? k : 0)
        __ => 0
    end
end

get_selected_arrow(chart::ReferencedDocument) = get_selected_arrow(get_document(chart))

"""
    get_selected_axis_index(chart) -> Int

Which lane the selection points into, or `0`. This is what the reorder gestures
act on.
"""
function get_selected_axis_index(chart::SequenceChart)
    reference = chart.selection
    reference === nothing && return 0
    @reference_case reference begin
        ::SequenceChart.axes[i].rest... => (1 <= i <= length(chart.axes) ? i : 0)
        __ => 0
    end
end

# ── Parts, selection and navigation ──────────────────────────────────────
#
# A sequence chart is a document like any other, so its parts are selectable and
# the selection moves with the editor's own navigation keys. The parts are the
# things actually on screen — the title, each lane, the two tables, and the frame
# table when it holds a frame — in the order they read.
#
# `style`, `gutter` and `timeline` are deliberately not among them: they have no
# region on the canvas, so a selection landing there would have nothing to show.
# They are reached through a property inspector instead.

"""
    get_sequence_chart_parts(chart) -> Vector{Reference}

Every selectable part of a chart, in reading order: the title, each lane in
display order, then the event and arrow tables, and the frame table when it holds
a frame.
"""
function get_sequence_chart_parts(chart::SequenceChart)
    parts = Reference[_chart_field_reference(chart, "title")]
    for i in get_axis_display_order(chart)
        push!(parts, get_axis_reference(chart, i))
    end
    push!(parts, _chart_field_reference(chart, "events"))
    push!(parts, _chart_field_reference(chart, "arrows"))
    _get_frame_count(chart.frames) > 0 && push!(parts, _chart_field_reference(chart, "frames"))
    parts
end

"""
    get_sequence_chart_part_index(chart, reference) -> Int

Which part a reference points at (or into), or `0` for the whole chart and
anything unrecognised.
"""
function get_sequence_chart_part_index(chart::SequenceChart, reference)
    reference === nothing && return 0
    order = get_axis_display_order(chart)
    n = length(order)
    @reference_case reference begin
        ::SequenceChart.title.rest... => 1
        ::SequenceChart.axes[i].rest... => begin
            position = findfirst(==(i), order)
            position === nothing ? 0 : 1 + position
        end
        ::SequenceChart.events.rest... => 1 + n + 1
        ::SequenceChart.arrows.rest... => 1 + n + 2
        ::SequenceChart.frames.rest... => (_get_frame_count(chart.frames) > 0 ? 1 + n + 3 : 0)
        __ => 0
    end
end

# ── Causality navigation ─────────────────────────────────────────────────
#
# A sequence chart is a graph, not a picture: the interesting move is not "the
# next thing to the right" but "where did this come from" and "what did it cause".
# These are the lookups behind those gestures.

"""
    get_next_event_on_lane(chart, row, direction) -> Int

The next occurrence on the same lane as `row`, in time order. `0` when there is
none — which declines the gesture rather than consuming it.
"""
function get_next_event_on_lane(chart::SequenceChart, row::Integer, direction::Integer)
    events = chart.events
    n = get_event_count(events)
    (1 <= row <= n) || return 0
    lane = get_event_axis(events, row)
    i = Int(row) + (direction > 0 ? 1 : -1)
    while 1 <= i <= n
        get_event_axis(events, i) == lane && return i
        i += (direction > 0 ? 1 : -1)
    end
    0
end

"""
    get_arrow_from_event(chart, row) -> Int

The first arrow leaving an occurrence — what it caused. `0` when it caused
nothing recorded.
"""
function get_arrow_from_event(chart::SequenceChart, row::Integer)
    arrows = chart.arrows
    for k in 1:get_arrow_count(arrows)
        Int(arrows.sources[k]) == Int(row) && return k
    end
    0
end

"""
    get_arrow_into_event(chart, row) -> Int

The first arrow arriving at an occurrence — what caused it.
"""
function get_arrow_into_event(chart::SequenceChart, row::Integer)
    arrows = chart.arrows
    for k in 1:get_arrow_count(arrows)
        Int(arrows.targets[k]) == Int(row) && return k
    end
    0
end

# Step to another part by offset, clamping at both ends. Returns nothing when
# there is nowhere to go, which declines the gesture rather than consuming it.
function _step_part(chart::SequenceChart, offset::Integer)
    parts = get_sequence_chart_parts(chart)
    isempty(parts) && return nothing
    current = get_sequence_chart_part_index(chart, chart.selection)
    # From the whole chart, a forward step enters the first part and a backward
    # step stays put.
    target = current == 0 ? (offset > 0 ? 1 : 0) : current + offset
    (1 <= target <= length(parts)) || return nothing
    target == current && return nothing
    ReplaceSelectionOperation(parts[target])
end

_select_part(chart::SequenceChart, index::Integer) = begin
    parts = get_sequence_chart_parts(chart)
    (1 <= index <= length(parts)) ? ReplaceSelectionOperation(parts[index]) : nothing
end

_select_whole(chart::SequenceChart) =
    ReplaceSelectionOperation(EmptyReference(get_reference_node_type(chart)))

# Step between occurrences in time order, or between lanes when an event is
# selected and Shift is held.
function _step_event(chart::SequenceChart, offset::Integer)
    row = get_selected_event(chart)
    n = get_event_count(chart.events)
    n == 0 && return nothing
    target = row == 0 ? (offset > 0 ? 1 : n) : row + offset
    (1 <= target <= n) || return nothing
    ReplaceSelectionOperation(get_event_reference(chart, target))
end

function _step_event_on_lane(chart::SequenceChart, direction::Integer)
    row = get_selected_event(chart)
    row == 0 && return nothing
    target = get_next_event_on_lane(chart, row, direction)
    target == 0 && return nothing
    ReplaceSelectionOperation(get_event_reference(chart, target))
end

# Follow causality: to what caused this occurrence, or to what it caused.
function _follow_cause(chart::SequenceChart)
    row = get_selected_event(chart)
    row == 0 && return nothing
    k = get_arrow_into_event(chart, row)
    k == 0 && return nothing
    ReplaceSelectionOperation(get_event_reference(chart, Int(chart.arrows.sources[k])))
end

function _follow_consequence(chart::SequenceChart)
    row = get_selected_event(chart)
    row == 0 && return nothing
    k = get_arrow_from_event(chart, row)
    k == 0 && return nothing
    ReplaceSelectionOperation(get_event_reference(chart, Int(chart.arrows.targets[k])))
end

_move_selected_axis(chart::SequenceChart, offset::Integer) = begin
    index = get_selected_axis_index(chart)
    index == 0 && return nothing
    order = get_axis_display_order(chart)
    position = findfirst(==(index), order)
    position === nothing ? nothing : move_axis(chart, position, position + offset)
end

# Navigation owns the arrow keys, as it does everywhere else in the editor: the
# plain arrows step between parts and Alt+arrows walk the tree. With an
# occurrence selected the arrows follow the trace instead — which is the whole
# point of the chart, since reading one means asking what caused what. Panning
# and zooming the view are the projection's, and reordering lanes takes
# Ctrl+Shift so it collides with neither.
@gestures SequenceChart begin
    KeyDown(:home; ctrl) => "Select the first part" => _select_part(doc, 1)
    KeyDown(:end; ctrl) => "Select the last part" =>
        _select_part(doc, length(get_sequence_chart_parts(doc)))
    KeyDown(:home;) => "Select the first part" => _select_part(doc, 1)
    KeyDown(:end;) => "Select the last part" =>
        _select_part(doc, length(get_sequence_chart_parts(doc)))

    # With an occurrence selected the arrows walk the trace; otherwise they walk
    # the parts. The test lives in the handler rather than in a block guard,
    # which would gate every rule here.
    KeyDown(:left;) => "Select the previous event, or part" =>
        (get_selected_event(doc) == 0 ? _step_part(doc, -1) : _step_event(doc, -1))
    KeyDown(:right;) => "Select the next event, or part" =>
        (get_selected_event(doc) == 0 ? _step_part(doc, 1) : _step_event(doc, 1))
    KeyDown(:up;) => "Select the previous part" => _step_part(doc, -1)
    KeyDown(:down;) => "Select the next part" => _step_part(doc, 1)

    KeyDown(:left; shift) => "Select the previous event on this lane" =>
        _step_event_on_lane(doc, -1)
    KeyDown(:right; shift) => "Select the next event on this lane" =>
        _step_event_on_lane(doc, 1)
    KeyDown(:left; ctrl) => "Follow the arrow back to the cause" => _follow_cause(doc)
    KeyDown(:right; ctrl) => "Follow the arrow on to the consequence" =>
        _follow_consequence(doc)

    KeyDown(:home; ctrl, alt) => "Select the whole chart" => _select_whole(doc)
    # Alt and an arrow walk the chart as they walk any document: up to the
    # whole chart, down to its first part, and sideways between the parts, where
    # the first and the last part keep the selection. A key with nothing to walk
    # to answers nothing, so a walk around the chart can.
    KeyDown(:up; alt) => "Select the whole chart" =>
        (get_sequence_chart_part_index(doc, doc.selection) == 0 ? nothing : _select_whole(doc))
    KeyDown(:down; alt) => "Select the first part" =>
        (get_sequence_chart_part_index(doc, doc.selection) == 0 ? _select_part(doc, 1) : nothing)
    KeyDown(:left; alt) => "Select the previous part" =>
        (get_sequence_chart_part_index(doc, doc.selection) == 0 ? nothing :
         something(_step_part(doc, -1), ReplaceSelectionOperation(doc.selection)))
    KeyDown(:right; alt) => "Select the next part" =>
        (get_sequence_chart_part_index(doc, doc.selection) == 0 ? nothing :
         something(_step_part(doc, 1), ReplaceSelectionOperation(doc.selection)))

    KeyDown(:up; ctrl, shift) => "Move the selected lane earlier" =>
        _move_selected_axis(doc, -1)
    KeyDown(:down; ctrl, shift) => "Move the selected lane later" =>
        _move_selected_axis(doc, 1)
    KeyDown(:delete; alt) => "Remove the selected lane" =>
        (get_selected_axis_index(doc) == 0 ? nothing : delete_axis(doc, get_selected_axis_index(doc)))
end

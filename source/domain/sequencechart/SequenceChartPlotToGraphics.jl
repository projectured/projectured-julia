# Fragment of `SequenceChartModule`.
#
# SequenceChartPlot → Graphics: the sequence chart renderer. Lanes, the
# occurrences on them, the arrows between those, the state bands, and the time
# scale alongside — all composed out of the existing graphics primitives, so a
# sequence chart is vector output like every other projection and stays selectable
# and resolution-independent.
#
# **Three cells, not one.** The work splits by what invalidates it:
#
# 1. `timeline` — the cumulative pass that assigns every event a coordinate. It
#    depends on the times and the mapping and nothing else, so panning, hovering
#    or resizing never re-runs it.
# 2. `geometry` — the frame: the window, the lane positions, which events and
#    arrows are visible, their decimated shapes, the ticks and their measured
#    labels. It depends on the data and the size, and deliberately **not** on the
#    pointer.
# 3. `elements` — the drawable list, which reads the geometry *and* the pointer
#    state. Hover, selection and the cursor readout live only here, so moving the
#    mouse rebuilds the overlay rather than re-deciding the layout.
#
# That last split is the one worth keeping: hover on a dense chart changes at
# pointer-move frequency, and re-deriving a layout over a hundred thousand arrows
# at that rate is the difference between a chart that tracks the mouse and one
# that lags behind it.
#
# Two more cells measure the chart for what does not depend on the window: the
# extents of the steps, the notes and the frames, and the size that the chart needs
# when the projection leaves a size free. The size of the canvas reads the second.
#
# **Cost.** Events are decimated to at most one per lane per pixel and arrows to
# the pixels they actually cover, so the element count is bounded by the size of
# the chart rather than by the length of the trace.
#
# **Tolerance.** A kind index that names nothing, an endpoint row that is out of
# range, a lane column shorter than the event table — none of these throw. They
# are drawn as far as they make sense and skipped where they do not, because a
# chart is often being watched while something upstream is still writing it.

_or(value, fallback) = value === nothing ? fallback : value

"""
    SequenceChartPlotToGraphicsCanvas(; measure, width=900, height=520, theme=nothing)

The sequence chart renderer. `measure::TextMeasure` is how tick, lane and arrow
text is sized: `FontFileMeasure()`, as every backend draws, or a `FixedMeasure`
in a test.

`width`/`height` are the size of the canvas when the printer context carries no
allocation from a parent layout; the chart fits the window into it. With
`nothing` on an axis the chart takes the size that it needs on that axis: across
the time, two neighbouring lanes stand as far apart as the widest label of an
arrow or a note between them, and along the time each step is as long as its
labels, its notes and the tabs of its frames. That size is of the whole trace.

`theme` is a `SequenceChartTheme`, scaled or not, or `nothing` for the default
values. A chart's own `SequenceChartStyle`, and a kind's own color, still take
priority over it; the theme only replaces what neither names.

A plain struct rather than an `@projection`: `measure` is fixed at
construction and needs no reactive field.
"""
struct SequenceChartPlotToGraphicsCanvas <: Projection
    measure::TextMeasure
    width::Union{Int,Nothing}
    height::Union{Int,Nothing}
    style::Any
end

SequenceChartPlotToGraphicsCanvas(; measure::TextMeasure, width::Union{Integer,Nothing}=900,
                                  height::Union{Integer,Nothing}=520, theme=nothing) =
    SequenceChartPlotToGraphicsCanvas(measure, width === nothing ? nothing : Int(width),
                                      height === nothing ? nothing : Int(height),
                                      make_theme_values_field(SequenceChartTheme, theme))

@iomap struct SequenceChartPlotToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    timeline::Cell     # the coordinate of every event, one cumulative pass
    geometry::Cell     # the laid-out frame: window, lanes, ticks, shapes
    frame::Cell        # the elements of the frame, and the lines of the texts that a field holds
    toolbar::Cell      # the print of the buttons while they show, or nothing
    right_scroll_bar::Cell   # the print of the bar along the right edge of the body while it is there, or nothing
    bottom_scroll_bar::Cell  # the print of the bar along the bottom edge of the body while it is there, or nothing
end

# ── The timeline pass ────────────────────────────────────────────────────

# The coordinate of every event, plus the times it was derived from. Kept in its
# own cell because it is the only O(n) pass over the whole trace, and nothing
# about looking at the chart should re-run it.
function _timeline(chart)
    chart isa SequenceChart || return nothing
    events = chart.events
    n = get_event_count(events)
    times = Float64[Float64(events.times[i]) for i in 1:n]
    timeline = chart.timeline
    coordinates = get_timeline_coordinates(times, events.ordinals, timeline.mode;
                                       focus=timeline.nonlinear_focus,
                                       minimum=timeline.nonlinear_minimum)
    (; times, coordinates)
end

# ── The window ───────────────────────────────────────────────────────────

"""
    resolve_window(plot, coordinates) -> (lo, hi)

The coordinate window actually shown: the plot's own, or the whole trace when it
is fitting.

A window is stored relative to an anchor event, so this is where that becomes an
absolute pair. An anchor that has gone out of range — the event it named was
filtered away — falls back to fitting rather than showing an empty stretch of
nothing.

`follow_end` keeps the span but pins its end to the newest event, which is what
lets a chart track a trace that is still being written.
"""
function resolve_window(plot::SequenceChartPlot, coordinates)
    n = length(coordinates)
    n == 0 && return (0.0, 1.0)
    full_lo = coordinates[1]
    full_hi = coordinates[n]
    full_hi > full_lo || (full_hi = full_lo + 1.0)

    view = plot.view
    if view === nothing
        plot.follow_end || return (full_lo, full_hi)
        return (full_lo, full_hi)
    end
    (1 <= view.anchor <= n) || return (full_lo, full_hi)
    span = view.span > 0 ? view.span : (full_hi - full_lo)
    plot.follow_end && return (full_hi - span, full_hi)
    lo = coordinates[view.anchor] + view.offset
    (lo, lo + span)
end

# ── Layout ───────────────────────────────────────────────────────────────

# The parts of a chart outside its body, which do not depend on its size: the
# fonts, the title, the names of the lanes in display order, the time scale, and
# the margins that they take on each side of the body.
#
# The lane labels take a strip beside the body when time runs across, and a header
# band above it when time runs down — in both cases outside the body, so they stay
# put while the content scrolls.
function _measure_sequence_chart_chrome(p::SequenceChartPlotToGraphicsCanvas, chart::SequenceChart, t)
    style = chart.style
    label_font = _or(style.label_font, t.label_font)
    axis_font = _or(style.axis_label_font, t.axis_font)
    title_font = t.title_font
    vertical = chart.orientation === :vertical

    title = chart.title
    title_line = isempty(title) ? nothing : compute_line_box(p.measure, title, title_font)
    title_h = title_line === nothing ? 0 : title_line.height + t.padding ÷ 2
    title_w = title_line === nothing ? 0 : title_line.width

    order = get_axis_display_order(chart)
    labels = String[String(chart.axes[i].label) for i in order]
    label_sizes = LineBox[compute_line_box(p.measure, l, axis_font) for l in labels]
    label_w = isempty(label_sizes) ? 0 : maximum(sz.width for sz in label_sizes)
    label_h = compute_line_box(p.measure, "0", axis_font).height

    gutter_h = chart.gutter.visible ? label_h + 2 * t.gutter_padding : 0
    if vertical
        left = t.padding
        right = t.padding
        top = t.padding + title_h + label_h + t.label_gap + gutter_h
        bottom = t.padding + gutter_h
    else
        left = t.padding + label_w + t.label_gap
        right = t.padding
        top = t.padding + title_h + gutter_h
        bottom = t.padding + gutter_h
    end
    (; vertical, label_font, axis_font, title_font, title, title_h, title_w, order, labels,
       label_sizes, label_w, label_h, gutter_h, left, right, top, bottom)
end

# The scale of the time over the window `lo`..`hi`: linear across the body, or,
# when the chart takes the size that it needs along the time, through the places
# of its steps, stretched to the body.
function _make_flow_scale(flow, lo, hi, flow_lo, flow_hi)
    (flow === nothing || isempty(flow.places)) && return AxisScale(lo, hi, flow_lo, flow_hi)
    factor = (flow_hi - flow_lo) / max(flow.length, 1.0)
    _StepScale(lo, hi, flow_lo + factor * flow.places[1], flow_lo + factor * flow.places[end],
               flow.coordinates, [factor * place for place in flow.places])
end

# The whole frame in one pass: the window, the lane positions, what is visible,
# the shapes, and the ticks with their measured labels.
#
# Deliberately independent of the pointer: hover, selection and the cursor are
# read by the element pass instead, so moving the mouse never lands here.
function _layout(p::SequenceChartPlotToGraphicsCanvas, plot::SequenceChartPlot,
                 timeline, natural, extents, w::Int, h::Int, t)
    chart = plot.chart
    chart isa SequenceChart || return nothing
    timeline === nothing && return nothing
    style = chart.style
    chrome = _measure_sequence_chart_chrome(p, chart, t)
    (; vertical, label_font, axis_font, title_font, title, title_h, order, labels,
       label_sizes, label_w, label_h, gutter_h) = chrome

    times, coordinates = timeline.times, timeline.coordinates
    lo, hi = resolve_window(plot, coordinates)
    hi > lo || (hi = lo + 1.0)

    body_x = chrome.left
    body_y = chrome.top
    body_w = max(w - chrome.left - chrome.right, 40)
    body_h = max(h - chrome.top - chrome.bottom, 40)
    # The frame is **local** to the body: everything it places is drawn inside a
    # viewport positioned at (body_x, body_y), which adds that origin back. The
    # chrome outside the viewport adds it explicitly instead.
    frame = FlowFrame(chart.orientation, 0, 0, body_w, body_h)

    flow_lo, flow_hi = frame_flow_span(frame)
    cross_lo, cross_hi = frame_cross_span(frame)
    scale = _make_flow_scale(natural.flow, lo, hi, flow_lo, flow_hi)

    # A lane carrying a band needs room for the strip as well as the line. The
    # lanes of a chart that takes the size that it needs across the time stand at
    # the places that their labels need. The lanes can scroll as far as the last
    # lane and the margin after it, past the body.
    if natural.lanes === nothing
        band_heights = Float64[_lane_band_height(chart.axes[i], t.band_height) for i in order]
        lanes = get_axis_cross_positions(length(order), band_heights, cross_lo, cross_hi;
                                         spacing=style.axis_spacing,
                                         minimum_spacing=t.lane_spacing,
                                         offset=t.lane_offset)
        cross_room = isempty(lanes) ? 0.0 : max(0.0, lanes[end] + t.lane_offset - cross_hi)
    else
        lanes = Float64[cross_lo + place for place in natural.lanes.places]
        cross_room = max(0.0, cross_lo + natural.lanes.length - cross_hi)
    end
    # Lane identity → cross position, so an event finds its lane by the index it
    # actually carries rather than by where it happens to be drawn.
    lane_of = Dict{Int,Float64}()
    for (position, identity) in zip(lanes, order)
        lane_of[identity] = position
    end

    events = chart.events
    arrows = chart.arrows
    i0, i1 = get_visible_event_range(coordinates, lo, hi)
    visible_events = decimate_events(coordinates, events.axes; scale, i0, i1,
                                     kinds=events.kinds,
                                     separation=max(style.event_radius, 1))
    # Only events whose kind is switched on, and whose lane exists.
    visible_events = Int[i for i in visible_events
                         if _event_visible(chart, events, i) && haskey(lane_of, get_event_axis(events, i))]

    horizon = abs(flow_hi - flow_lo) * max(style.split_horizon_viewports, 1)
    horizon_coordinates = horizon / max(abs(scale.p1 - scale.p0), 1) * (hi - lo)
    candidates = get_visible_arrows(coordinates, arrows.sources, arrows.targets; lo, hi,
                                    horizon=horizon_coordinates)
    shapes = _arrow_shapes(chart, events, arrows, coordinates, scale, lane_of,
                           candidates, horizon, style)

    ticks = flow_ticks(times, coordinates; scale, mode = chart.timeline.mode,
                       target_px=t.tick_spacing)
    neighbourhood = _tick_neighbourhood(times, coordinates, scale, ticks)
    raw_labels = String[get_honest_tick_label(tick_time, neighbourhood) for (_, tick_time) in ticks]
    prefix, tick_labels = tick_common_prefix(raw_labels)

    zero_spans = style.zero_time_shading ? get_zero_time_spans(times, coordinates, lo, hi) :
                                           Tuple{Float64,Float64}[]

    bands = _band_shapes(chart, order, lane_of, times, coordinates, lo, hi)

    # The notes and the frames, which only a chart that has them measures.
    measured = _needs_sequence_chart_extents(chart, natural) ? extents[] : nothing
    reach = _get_note_reach(t)
    notes = _place_notes(measured, coordinates, scale, lanes, flow_lo, flow_hi, reach)
    note_rows = measured === nothing ? Set{Int}() : Set{Int}(row for note in measured.notes for row in note.rows)
    frame_boxes = _place_frames(measured, coordinates, scale, lanes, flow_lo, flow_hi, reach, t,
                                Float64(style.event_radius + 1))

    (; w, h, chart, style, plot, frame, vertical, scale, lo, hi,
       times, coordinates, order, lanes, lane_of, cross_room, labels, label_sizes,
       label_w, label_h, label_font, axis_font, title, title_font, title_h,
       gutter_h, ticks, tick_labels, prefix, zero_spans,
       visible_events, shapes, bands, notes, note_rows, frame_boxes,
       body_x, body_y, body_w, body_h,
       measure = p.measure,
       background = t.background, body_background = t.body_background,
       axis = t.axis, text_color = t.text_color, title_color = t.title_color,
       gutter = t.gutter, gutter_border = t.gutter_border,
       hairline = t.hairline, zero_time = t.zero_time,
       arrow = t.arrow, event = t.event, series_colors = t.series_colors,
       selected = t.selected, hover = t.hover, band_fill = t.band_fill,
       note_fill = t.note_fill, note_border = t.note_border,
       frame_line = t.frame_line, frame_tab = t.frame_tab, frame_font = t.frame_font,
       label_fill = t.label_fill, label_padding = t.label_padding,
       padding = t.padding, gutter_padding = t.gutter_padding,
       label_gap = t.label_gap, band_height = t.band_height,
       note_padding = t.note_padding,
       radius = t.radius, line_width = t.line_width,
       border_width = t.border_width, ring_width = t.ring_width,
       ring_margin = t.ring_margin, selected_width = t.selected_width,
       band_overlay_alpha = t.band_overlay_alpha,
       hairline_dash = t.hairline_dash, cursor_dash = t.cursor_dash,
       dashed_arrow_dash = t.dashed_arrow_dash, dotted_arrow_dash = t.dotted_arrow_dash,
       continuation_dash = t.continuation_dash, section_dash = t.section_dash)
end

_lane_band_height(axis::SequenceChartAxis, band_height) = length(axis.bands) > 0 ? Float64(band_height) : 0.0

# How much time one tick's pixel stands for — what decides how many digits a
# tick label may honestly show.
function _tick_neighbourhood(times, coordinates, scale, ticks)
    length(ticks) >= 2 || return 0.0
    (c0, t0) = ticks[1]
    (c1, t1) = ticks[2]
    pixels = abs(to_pixel(scale, c1) - to_pixel(scale, c0))
    pixels > 0 || return 0.0
    abs(t1 - t0) / pixels / 2
end

# ── Arrow shapes ─────────────────────────────────────────────────────────

# Each visible arrow reduced to what the renderer draws: the route it takes, the
# pixel coordinates of its ends, and whether it had to be split. Computing this
# once here keeps the drawing pass a straight walk and gives the reader the same
# geometry to hit-test against.
function _arrow_shapes(chart, events, arrows, coordinates, scale, lane_of,
                       candidates, horizon, style)
    shapes = Any[]
    flows = Tuple{Float64,Float64}[]
    crosses = Tuple{Float64,Float64}[]
    kept = Int[]
    n = length(coordinates)

    for k in candidates
        kind = _arrow_kind_document(chart, get_arrow_kind(arrows, k))
        (kind === nothing || kind.visible) || continue
        source = Int(arrows.sources[k]); target = Int(arrows.targets[k])
        (1 <= source <= n && 1 <= target <= n) || continue
        source_lane = get_arrow_source_axis(arrows, events, k)
        target_lane = get_arrow_target_axis(arrows, events, k)
        (haskey(lane_of, source_lane) && haskey(lane_of, target_lane)) || continue

        f0 = to_pixel(scale, coordinates[source])
        f1 = to_pixel(scale, coordinates[target])
        c0 = lane_of[source_lane]
        c1 = lane_of[target_lane]
        # An arc whose two ends share a coordinate is a loop, one arc height long,
        # so it has a length of its own and keeps its place in the coverage.
        _is_loop_arrow(kind, source_lane == target_lane, coordinates[source] == coordinates[target]) &&
            (f1 = f0 + _get_loop_size(style, source, target))
        push!(kept, k)
        push!(flows, (f0, f1))
        push!(crosses, (c0, c1))
    end

    surviving = deduplicate_arrow_coverage(kept, flows, crosses)
    positions = Dict{Int,Int}(k => i for (i, k) in enumerate(kept))

    for k in surviving
        index = positions[k]
        f0, f1 = flows[index]
        c0, c1 = crosses[index]
        kind = _arrow_kind_document(chart, get_arrow_kind(arrows, k))
        source = Int(arrows.sources[k]); target = Int(arrows.targets[k])
        loop = _is_loop_arrow(kind, c0 == c1, coordinates[source] == coordinates[target])
        route = loop ? :loop : get_arrow_route(kind === nothing ? :auto : kind.route, c0 == c1)
        split = loop ? nothing : split_arrow(f0, f1, horizon, style.split_stub_px)
        height = route === :arc || route === :loop ?
            arc_height(target - source, abs(c1 - c0) == 0 ?
                       Float64(style.arc_min_height) * 2 : abs(c1 - c0);
                       minimum=style.arc_min_height, buckets=style.arc_height_buckets) : 0.0
        push!(shapes, (; index=k, route, f0, f1, c0, c1, split, height, kind))
    end
    shapes
end

# Whether an arrow is a loop: an arrow on one lane whose two ends share a
# coordinate, as a message that a participant sends to itself in one step, and
# whose kind draws a curve on one lane.
_is_loop_arrow(kind, same_lane::Bool, same_coordinate::Bool) =
    same_lane && same_coordinate && get_arrow_route(kind === nothing ? :auto : kind.route, true) === :arc

# How high an arc on one lane rises, and how long and how wide a loop is.
_get_loop_size(style, source::Integer, target::Integer) =
    arc_height(Int(target) - Int(source), Float64(style.arc_min_height) * 2;
               minimum=style.arc_min_height, buckets=style.arc_height_buckets)

# The control points of the curve of an arc or a loop, in `(flow, cross)` pairs. An
# arc rises before its lane, and a loop goes out after its lane and comes back to
# it: right of the lane in a vertical chart, below it in a horizontal one.
function _get_curve_points(shape)
    points = get_arc_geometry(shape.f0, shape.f1, shape.c0, shape.height)
    shape.route === :loop || return points
    [(f, 2 * shape.c0 - c) for (f, c) in points]
end

# ── Band shapes ──────────────────────────────────────────────────────────

function _band_shapes(chart, order, lane_of, times, coordinates, lo, hi)
    out = Any[]
    for identity in order
        axis = chart.axes[identity]
        haskey(lane_of, identity) || continue
        cross = lane_of[identity]
        for j in 1:length(axis.bands)
            band = axis.bands[j]
            intervals = get_band_intervals(band.times, band.values; events=band.events,
                                           event_times=times, coordinates, lo, hi)
            isempty(intervals) && continue
            push!(out, (; axis=identity, band=j, cross, intervals, document=band))
        end
    end
    out
end

# ── Kind lookup ──────────────────────────────────────────────────────────
#
# A kind index that names nothing is not an error: an upstream domain may be
# mid-write, or a chart may simply not classify its events. It falls back to the
# domain's default mark rather than throwing.

function _event_kind_document(chart, index::Integer)
    (1 <= index <= length(chart.event_kinds)) || return nothing
    chart.event_kinds[index]
end

function _arrow_kind_document(chart, index::Integer)
    (1 <= index <= length(chart.arrow_kinds)) || return nothing
    chart.arrow_kinds[index]
end

_event_visible(chart, events, i::Integer) =
    let kind = _event_kind_document(chart, get_event_kind(events, i))
        kind === nothing || kind.visible
    end

_kind_color(kind, index::Integer, cycle, fallback) =
    kind === nothing ? fallback :
        (kind.color === nothing ? get_series_color(nothing, index, cycle) : kind.color)

# ── The steps, the notes and the frames ──────────────────────────────────
#
# What a chart draws around its steps does not depend on the window: the boxes of
# the notes, the labels of the arrows, and the tabs, the sections and the bottom
# lines of the frames. One pass over the trace measures them, in a cell of its own
# that a zoom does not run again. A chart that takes the size that it needs places
# its steps and its lanes from it, and a frame stacks its tab and its sections on
# its steps with it.
#
# A step is the rows that share a timeline coordinate. Along the time, step `k`
# draws `before[k]` pixels before its place and `after[k]` after it.

_is_note_kind(kind) = kind !== nothing && kind.symbol === :note

# Whether the layout needs the extents: for the size that the chart needs, or for
# its notes and its frames.
function _needs_sequence_chart_extents(chart::SequenceChart, natural)
    (natural.flow !== nothing || natural.lanes !== nothing) && return true
    chart.frames isa SequenceChartFrames && _get_frame_count(chart.frames) > 0 && return true
    kinds = chart.event_kinds
    any(i -> _is_note_kind(kinds[i]), 1:length(kinds))
end

# How far the box of a note over several lanes reaches past its outer lanes.
_get_note_reach(t) = 2.0 * t.note_padding

# The length along the time and the length across it of a box `width` wide and
# `height` high.
_get_flow_cross_size(vertical::Bool, width, height) =
    vertical ? (Float64(height), Float64(width)) : (Float64(width), Float64(height))

# The lines of `label`, as the block that they draw: each line with its box, its
# height and the character of the label where it starts, and the width and the
# height of the block.
function _measure_label_lines(measure, label::AbstractString, font)
    lines = String.(split(label, '\n'))
    boxes = LineBox[compute_line_box(measure, line, font) for line in lines]
    empty_height = any(isempty, lines) ? compute_line_box(measure, "0", font).height : 0
    heights = Int[isempty(line) ? empty_height : box.height for (line, box) in zip(lines, boxes)]
    starts = Int[]
    start = 0
    for line in lines
        push!(starts, start)
        start += length(line) + 1
    end
    (; lines, boxes, heights, starts, width = maximum(box.width for box in boxes), height = sum(heights))
end

# How far the label of an arrow, a block `width` wide and `height` high, reaches
# from the middle of the arrow: before and after it along the time, and before and
# after it across. The label stands above the middle of the arrow, centred on it.
_get_arrow_label_extents(vertical::Bool, width, height) =
    vertical ? (height + 3.0, 0.0, width / 2, width / 2) : (width / 2, width / 2, height + 3.0, 0.0)

# The steps of the trace and what they draw: the step of each row, the coordinate
# of each step, how far each step draws before and after its place, the notes, and
# the frames. A note is the rows of one ordinal and one note kind, with the places
# of its outer lanes in display order and the label of its first row.
function _compute_sequence_chart_extents(p::SequenceChartPlotToGraphicsCanvas, chart, timeline, t)
    (chart isa SequenceChart && timeline !== nothing) || return nothing
    vertical = chart.orientation === :vertical
    style = chart.style
    measure = p.measure
    label_font = _or(style.label_font, t.label_font)
    events = chart.events
    coordinates = timeline.coordinates
    n = length(coordinates)
    place_of = Dict{Int,Int}(identity => position
                             for (position, identity) in enumerate(get_axis_display_order(chart)))
    lane_place(i) = get(place_of, get_event_axis(events, i), 0)

    step_of_row = Vector{Int}(undef, n)
    steps = Float64[]
    for i in 1:n
        (isempty(steps) || coordinates[i] != steps[end]) && push!(steps, coordinates[i])
        step_of_row[i] = length(steps)
    end
    before = zeros(length(steps))
    after = zeros(length(steps))
    widen!(k, ahead, behind) = (before[k] = max(before[k], ahead); after[k] = max(after[k], behind))

    # The marks, and the rows of each note.
    mark = Float64(style.event_radius + 1)
    groups = Dict{Tuple{Float64,Int},Int}()
    note_rows = Vector{Int}[]
    for i in 1:n
        lane_place(i) == 0 && continue
        kind_index = get_event_kind(events, i)
        kind = _event_kind_document(chart, kind_index)
        (kind === nothing || kind.visible) || continue
        if !_is_note_kind(kind)
            widen!(step_of_row[i], mark, mark)
            continue
        end
        key = (get_event_ordinal(events.ordinals, i), kind_index)
        group = get(groups, key, 0)
        if group == 0
            push!(note_rows, Int[i])
            groups[key] = length(note_rows)
        else
            push!(note_rows[group], i)
        end
    end
    padding = Float64(t.note_padding)
    notes = Any[]
    for rows in note_rows
        first = rows[1]
        places = Int[lane_place(i) for i in rows]
        block = _measure_label_lines(measure, something(get_event_label(events, first), ""), label_font)
        flow_size, cross_size = _get_flow_cross_size(vertical, block.width + 2padding, block.height + 2padding)
        widen!(step_of_row[first], flow_size / 2, flow_size / 2)
        push!(notes, (; first, rows, lanes = (minimum(places), maximum(places)), block, flow_size, cross_size))
    end

    # The arrows and their labels. A sloped arrow has its label between its steps.
    # A loop goes on after the place of its step by its length, with its label
    # beside it; across the time it reaches past its lane by `reach`.
    arrows = chart.arrows
    head = Float64(style.arrowhead_size) / 2
    loops = Any[]
    for k in 1:get_arrow_count(arrows)
        kind = _arrow_kind_document(chart, get_arrow_kind(arrows, k))
        (kind === nothing || kind.visible) || continue
        source, target = Int(arrows.sources[k]), Int(arrows.targets[k])
        (1 <= source <= n && 1 <= target <= n) || continue
        source_lane = get_arrow_source_axis(arrows, events, k)
        target_lane = get_arrow_target_axis(arrows, events, k)
        (haskey(place_of, source_lane) && haskey(place_of, target_lane)) || continue
        label = style.arrow_labels ? get_arrow_label(arrows, k) : nothing
        block = label === nothing || isempty(label) ? nothing : _measure_label_lines(measure, label, label_font)
        label_before, label_after = block === nothing ? (0.0, 0.0) :
            _get_arrow_label_extents(vertical, block.width, block.height)
        a, b = minmax(step_of_row[source], step_of_row[target])
        if _is_loop_arrow(kind, source_lane == target_lane, coordinates[source] == coordinates[target])
            loop_size = _get_loop_size(style, source, target)
            label_flow, label_cross = block === nothing ? (0.0, 0.0) :
                _get_flow_cross_size(vertical, block.width, block.height)
            widen!(a, max(0.0, label_flow / 2 - loop_size / 2),
                   max(loop_size + head, loop_size / 2 + label_flow / 2))
            push!(loops, (; row = source, lane = place_of[source_lane],
                            reach = loop_size + (block === nothing ? 0.0 : t.label_gap + label_cross)))
        elseif a == b
            widen!(a, max(head, label_before), max(head, label_after))
        else
            half = (label_before + label_after) / 2
            widen!(a, 0.0, max(head, half))
            widen!(b, max(head, half), 0.0)
        end
    end

    frames = _measure_frames(chart, lane_place, step_of_row, notes, loops, measure, label_font, t,
                             vertical, before, after)
    (; step_of_row, steps, before, after, notes, loops, frames)
end

# The frames of `chart` that hold rows of the trace on its lanes, each with the
# places of its outer lanes, its depth among the frames around it, the frames
# inside it, its tab and its header, its sections, its notes and its loops, and how far its top
# line stands before the place of its first step and its bottom line after the
# place of its last step. Before the content of the step where it starts, a frame
# stacks its tab and a section its label, the frame inside first; after the content
# of the step where it ends, a frame stacks its bottom line in the same way. So
# `before` and `after` grow by what the frames draw.
function _measure_frames(chart, lane_place, step_of_row, notes, loops, measure, label_font, t,
                         vertical::Bool, before, after)
    out = Any[]
    frames = chart.frames
    frames isa SequenceChartFrames || return out
    n = length(step_of_row)
    padding = Float64(t.note_padding)
    gap = Float64(t.frame_padding) / 2

    held = Int[]
    ranges = Tuple{Int,Int}[]
    lane_spans = Tuple{Int,Int}[]
    for f in 1:_get_frame_count(frames)
        first, last = Int(frames.first_events[f]), Int(frames.last_events[f])
        (1 <= first <= last <= n) || continue
        a, b = typemax(Int), 0
        for i in first:last
            place = lane_place(i)
            place == 0 && continue
            a = min(a, place)
            b = max(b, place)
        end
        b == 0 && continue
        push!(held, f)
        push!(ranges, (first, last))
        push!(lane_spans, (a, b))
    end
    m = length(held)
    # Frame `q` holds frame `r` when the rows of `q` hold the rows of `r`; of two
    # frames over the same rows, the first holds the second.
    holds(q, r) = q != r && ranges[q][1] <= ranges[r][1] && ranges[r][2] <= ranges[q][2] &&
                  (ranges[q] != ranges[r] || q < r)
    depth = Int[count(q -> holds(q, r), 1:m) for r in 1:m]
    position_of = Dict{Int,Int}(f => q for (q, f) in enumerate(held))

    tabs = Any[]
    for f in held
        kind = _get_frame_kind(frames, f)
        label = _get_frame_label(frames, f)
        kind_box = compute_line_box(measure, kind, t.frame_font)
        label_block = isempty(label) ? nothing : _measure_label_lines(measure, label, label_font)
        # The cut corner of the tab takes one padding.
        tab_w = kind_box.width + 3padding
        tab_h = max(kind_box.height, label_block === nothing ? 0 : label_block.height) + padding
        header_w = tab_w + (label_block === nothing ? 0.0 : padding + label_block.width + padding)
        push!(tabs, (; kind, kind_box, label_block, tab_w, tab_h, header_w))
    end
    sections = [Any[] for _ in 1:m]
    for j in 1:_get_section_count(frames)
        q = get(position_of, Int(frames.section_frames[j]), 0)
        q == 0 && continue
        row = Int(frames.section_events[j])
        (ranges[q][1] <= row <= ranges[q][2]) || continue
        block = _measure_label_lines(measure, _get_section_label(frames, j), label_font)
        push!(sections[q], (; index = j, row, block))
    end

    tops = zeros(m)
    bottoms = zeros(m)
    section_tops = [zeros(length(sections[q])) for q in 1:m]
    items = Tuple{Int,Int,Int,Int}[]
    for q in 1:m
        push!(items, (step_of_row[ranges[q][1]], depth[q], q, 0))
        for (s, section) in enumerate(sections[q])
            push!(items, (step_of_row[section.row], depth[q], q, s))
        end
    end
    sort!(items; by = item -> (item[1], -item[2], item[3], item[4]))
    for (k, _, q, s) in items
        if s == 0
            before[k] += _get_flow_cross_size(vertical, tabs[q].header_w, tabs[q].tab_h)[1] + gap
            tops[q] = before[k]
        else
            block = sections[q][s].block
            before[k] += _get_flow_cross_size(vertical, block.width + padding, block.height + 2)[1] + gap
            section_tops[q][s] = before[k]
        end
    end
    for q in sortperm(depth; rev = true)
        k = step_of_row[ranges[q][2]]
        after[k] += gap
        bottoms[q] = after[k]
    end

    for q in 1:m
        first, last = ranges[q]
        push!(out, (; index = held[q], first, last, lanes = lane_spans[q], depth = depth[q],
                      inner = Int[r for r in 1:m if holds(q, r)], tabs[q]...,
                      top = tops[q], bottom = bottoms[q],
                      sections = [(; section..., top = section_tops[q][s]) for (s, section) in enumerate(sections[q])],
                      notes = Int[i for (i, note) in enumerate(notes) if first <= note.first <= last],
                      loops = Int[i for (i, loop) in enumerate(loops) if first <= loop.row <= last]))
    end
    out
end

# The place of each step along the time of a chart that takes the size that it
# needs, from the start of the body, and the length of the body: a step stands
# after the one before it by what the two draw between them and the step spacing.
function _compute_step_places(measured, t)
    steps = measured.steps
    m = length(steps)
    margin = Float64(t.padding)
    places = zeros(m)
    for k in 1:m
        places[k] = k == 1 ? margin + measured.before[1] :
            places[k-1] + max(measured.after[k-1] + measured.before[k] + t.step_spacing, 1.0)
    end
    (; coordinates = steps, places, length = m == 0 ? 2margin : places[m] + measured.after[m] + margin)
end

# The place of each lane across the time of a chart that takes the size that it
# needs, in display order from the start of the body, and the length of the body.
# Two neighbouring lanes stand as far apart as what they draw between them needs:
# the half of each name, of each mark and of each note over one lane, each loop
# and its label after its lane, the label of each arrow between them, and the line
# of each frame that ends at one of them. A
# label, a note or the header of a frame over several lanes widens the gaps between
# its outer lanes by the same amount each.
function _compute_lane_places(p::SequenceChartPlotToGraphicsCanvas, chart, chrome, measured, t)
    vertical = chrome.vertical
    style = chart.style
    order = chrome.order
    n = length(order)
    n == 0 && return (; places = Float64[], length = 2.0 * t.lane_offset)
    place_of = Dict{Int,Int}(identity => position for (position, identity) in enumerate(order))
    padding = Float64(t.padding)
    frame_padding = Float64(t.frame_padding)
    reach = _get_note_reach(t)
    # How far the parts of each lane reach before it and after it across the time.
    ahead = Float64[max(style.event_radius + 1.0, _get_flow_cross_size(vertical, box.width, box.height)[2] / 2)
                    for box in chrome.label_sizes]
    behind = copy(ahead)
    reach_both!(j, extent) = (ahead[j] = max(ahead[j], extent); behind[j] = max(behind[j], extent))
    gaps = fill(Float64(t.lane_spacing), n - 1)
    spans = Tuple{Int,Int,Float64}[]
    for note in measured.notes
        a, b = note.lanes
        if a == b
            reach_both!(a, note.cross_size / 2)
        else
            reach_both!(a, reach)
            reach_both!(b, reach)
            push!(spans, (a, b, note.cross_size - 2reach))
        end
    end
    for loop in measured.loops
        behind[loop.lane] = max(behind[loop.lane], loop.reach)
    end
    arrows = chart.arrows
    events = chart.events
    rows = length(measured.step_of_row)
    for k in 1:(style.arrow_labels ? get_arrow_count(arrows) : 0)
        label = get_arrow_label(arrows, k)
        (label === nothing || isempty(label)) && continue
        kind = _arrow_kind_document(chart, get_arrow_kind(arrows, k))
        (kind === nothing || kind.visible) || continue
        a = get(place_of, get_arrow_source_axis(arrows, events, k), 0)
        b = get(place_of, get_arrow_target_axis(arrows, events, k), 0)
        (a == 0 || b == 0) && continue
        source, target = Int(arrows.sources[k]), Int(arrows.targets[k])
        (1 <= source <= rows && 1 <= target <= rows) || continue
        # The label of a loop is in `measured.loops`.
        _is_loop_arrow(kind, a == b, measured.step_of_row[source] == measured.step_of_row[target]) && continue
        block = _measure_label_lines(p.measure, label, chrome.label_font)
        _, _, cross_before, cross_after = _get_arrow_label_extents(vertical, block.width, block.height)
        a, b = minmax(a, b)
        if a == b
            reach_both!(a, max(cross_before, cross_after))
        else
            push!(spans, (a, b, cross_before + cross_after + 2padding))
        end
    end
    left_lines = zeros(Int, n)
    right_lines = zeros(Int, n)
    for frame in measured.frames
        a, b = frame.lanes
        left_lines[a] += 1
        right_lines[b] += 1
        push!(spans, (a, b, frame.header_w))
        for section in frame.sections
            push!(spans, (a, b, section.block.width + 2 * t.note_padding))
        end
    end
    side_before(j) = ahead[j] + frame_padding * left_lines[j]
    side_after(j) = behind[j] + frame_padding * right_lines[j]
    for j in 1:n-1
        gaps[j] = max(gaps[j], side_after(j) + side_before(j + 1) + padding)
    end
    sort!(spans; by = span -> span[2] - span[1])
    for (a, b, need) in spans
        _widen_gaps!(gaps, a, b, need)
    end
    band(j) = _lane_band_height(chart.axes[order[j]], t.band_height)
    places = zeros(n)
    places[1] = max(Float64(t.lane_offset), side_before(1) + padding / 2) + band(1)
    for j in 2:n
        places[j] = places[j-1] + gaps[j-1] + band(j)
    end
    (; places, length = places[n] + max(Float64(t.lane_offset), side_after(n) + padding / 2))
end

# The size that the chart needs on each axis that the projection leaves free, with
# the places of its steps and of its lanes, and the size of the projection on each
# axis that it fixes. The size is of the whole trace, whatever the window.
function _compute_sequence_chart_natural_size(p::SequenceChartPlotToGraphicsCanvas, plot, timeline, extents, t)
    (p.width === nothing || p.height === nothing) ||
        return (; width = p.width, height = p.height, flow = nothing, lanes = nothing)
    chart = plot.chart
    trace = timeline[]
    (chart isa SequenceChart && trace !== nothing) ||
        return (; width = something(p.width, 160), height = something(p.height, 100), flow = nothing, lanes = nothing)
    chrome = _measure_sequence_chart_chrome(p, chart, t)
    vertical = chrome.vertical
    measured = extents[]
    flow = (vertical ? p.height : p.width) === nothing ? _compute_step_places(measured, t) : nothing
    lanes = (vertical ? p.width : p.height) === nothing ? _compute_lane_places(p, chart, chrome, measured, t) : nothing
    body_w, body_h = vertical ? (lanes, flow) : (flow, lanes)
    width = p.width !== nothing ? p.width :
        ceil(Int, max(chrome.left + body_w.length + chrome.right, chrome.title_w + 2 * t.padding))
    height = p.height !== nothing ? p.height : ceil(Int, chrome.top + body_h.length + chrome.bottom)
    (; width, height, flow, lanes)
end

# The span across the time of the box of `note`, from the places of the lanes
# `lanes`: centred on its lane, or from before its first lane to after its last,
# and never narrower than its text.
function _get_note_cross_span(note, lanes, reach)
    a, b = note.lanes
    a == b && return (lanes[a] - note.cross_size / 2, lanes[a] + note.cross_size / 2)
    lo, hi = lanes[a] - reach, lanes[b] + reach
    extra = max(0.0, note.cross_size - (hi - lo)) / 2
    (lo - extra, hi + extra)
end

# The boxes of the notes that the window shows, in flow and cross pixels of the
# body, each centred on the place of its step. A box less than a pixel along the
# time after the last box on the same lanes paints no pixel of its own, so it is
# left out, and the boxes are as many as the pixels of the body at most.
function _place_notes(measured, coordinates, scale, lanes, flow_lo, flow_hi, reach)
    out = Any[]
    measured === nothing && return out
    last_place = Dict{Tuple{Int,Int},Float64}()
    for note in measured.notes
        f = to_pixel(scale, coordinates[note.first])
        f0, f1 = f - note.flow_size / 2, f + note.flow_size / 2
        (f1 >= flow_lo && f0 <= flow_hi) || continue
        f - get(last_place, note.lanes, -Inf) < 1 && continue
        last_place[note.lanes] = f
        c0, c1 = _get_note_cross_span(note, lanes, reach)
        push!(out, (; first = note.first, rows = note.rows, f0, f1, c0, c1, block = note.block))
    end
    out
end

# The boxes of the frames that the window shows, the frame around first, in flow
# and cross pixels of the body. Across the time a frame reaches past its outer
# lanes, the boxes of its notes, its loops and the frames inside it by the frame
# padding, and as far as its header and its sections need.
function _place_frames(measured, coordinates, scale, lanes, flow_lo, flow_hi, reach, t, mark)
    out = Any[]
    measured === nothing && return out
    frames = measured.frames
    padding = Float64(t.frame_padding)
    spans = Vector{Tuple{Float64,Float64}}(undef, length(frames))
    # A frame holds fewer frames than the frame around it, so it comes first.
    for q in sortperm([length(frame.inner) for frame in frames])
        frame = frames[q]
        a, b = frame.lanes
        lo, hi = lanes[a] - mark, lanes[b] + mark
        for i in frame.notes
            c0, c1 = _get_note_cross_span(measured.notes[i], lanes, reach)
            lo = min(lo, c0)
            hi = max(hi, c1)
        end
        for i in frame.loops
            loop = measured.loops[i]
            hi = max(hi, lanes[loop.lane] + loop.reach)
        end
        lo -= padding
        hi += padding
        for r in frame.inner
            lo = min(lo, spans[r][1] - padding)
            hi = max(hi, spans[r][2] + padding)
        end
        widest = maximum((section.block.width + 2 * t.note_padding for section in frame.sections); init = 0.0)
        spans[q] = (lo, max(hi, lo + frame.header_w, lo + widest))
    end
    for q in sortperm([frame.depth for frame in frames])
        frame = frames[q]
        f0 = to_pixel(scale, coordinates[frame.first]) - frame.top
        f1 = to_pixel(scale, coordinates[frame.last]) + frame.bottom
        (f1 >= flow_lo && f0 <= flow_hi) || continue
        sections = [(; index = section.index, f = to_pixel(scale, coordinates[section.row]) - section.top,
                       block = section.block) for section in frame.sections]
        push!(out, (; index = frame.index, f0, f1, c0 = spans[q][1], c1 = spans[q][2],
                      tab_w = frame.tab_w, tab_h = frame.tab_h, kind = frame.kind, kind_box = frame.kind_box,
                      label_block = frame.label_block, sections))
    end
    out
end

# ── Elements ─────────────────────────────────────────────────────────────

# The chart's frame: background, title, the gutters with their ticks, the lane
# labels. Everything here lives outside the scrolling body, so it stays put.
function _frame_elements!(out, g, drawn)
    style = g.style
    push!(out, GraphicsRect(0, 0, g.w, g.h; color = _or(style.background, g.background)))
    push!(out, GraphicsRect(round(Int, g.body_x), round(Int, g.body_y),
                            round(Int, g.body_w), round(Int, g.body_h);
                            color = g.body_background))

    isempty(g.title) || begin
        title_line = compute_line_box(g.measure, g.title, g.title_font)
        push!(out, GraphicsText(g.title, g.padding, g.padding + title_line.text_y;
                                font = g.title_font, measure = g.measure, color = _or(style.tick_color, g.title_color)))
        _record_sequence_chart_text!(drawn, out, FieldReferenceStep("title"))
    end

    _gutter_elements!(out, g)
    _lane_label_elements!(out, g, drawn)
    out
end

# The time scale: a strip at each end of the body with a label at every tick, and
# the shared leading digits pulled out into a prefix so the labels show only what
# actually varies.
function _gutter_elements!(out, g)
    gutter = g.chart.gutter
    gutter.visible || return out
    style = g.style
    background = _or(style.gutter_background, g.gutter)
    text_color = _or(style.tick_color, g.text_color)
    height = g.gutter_h

    for (strip_x, strip_y, strip_w, strip_h) in _gutter_rects(g, height)
        push!(out, GraphicsRect(round(Int, strip_x), round(Int, strip_y),
                                round(Int, strip_w), round(Int, strip_h);
                                color = background, border_width=g.border_width, border_color=g.gutter_border))
    end

    isempty(g.prefix) || begin
        prefix_line = compute_line_box(g.measure, g.prefix, g.axis_font)
        push!(out, GraphicsText(g.prefix, round(Int, g.body_x), g.padding + g.title_h + prefix_line.text_y;
                                font = g.axis_font, measure = g.measure, color = text_color))
    end

    # Both strips carry the labels: a reader following an arrow across the chart
    # should not have to travel back to one edge to find out when it happened.
    for (index, (coordinate, _)) in enumerate(g.ticks)
        index <= length(g.tick_labels) || break
        label = g.tick_labels[index]
        isempty(label) && continue
        text = isempty(g.prefix) ? label : string("+", label)
        flow = to_pixel(g.scale, coordinate)
        line = compute_line_box(g.measure, text, g.axis_font)
        if g.vertical
            y = round(Int, flow + g.body_y - line.height / 2) + line.text_y
            push!(out, GraphicsText(text, round(Int, g.body_x - line.width - g.label_gap),
                                    y; font = g.axis_font, measure = g.measure, color = text_color))
            push!(out, GraphicsText(text, round(Int, g.body_x + g.body_w + g.label_gap),
                                    y; font = g.axis_font, measure = g.measure, color = text_color))
        else
            x = round(Int, flow + g.body_x - line.width / 2)
            push!(out, GraphicsText(text, x,
                                    round(Int, g.body_y - height + g.gutter_padding) + line.text_y;
                                    font = g.axis_font, measure = g.measure, color = text_color))
            push!(out, GraphicsText(text, x,
                                    round(Int, g.body_y + g.body_h + g.gutter_padding) + line.text_y;
                                    font = g.axis_font, measure = g.measure, color = text_color))
        end
    end
    out
end

# The two strips a gutter occupies, one at each end of the body.
function _gutter_rects(g, height::Integer)
    height <= 0 && return ()
    if g.vertical
        ((g.body_x - height, g.body_y, height, g.body_h),
         (g.body_x + g.body_w, g.body_y, height, g.body_h))
    else
        ((g.body_x, g.body_y - height, g.body_w, height),
         (g.body_x, g.body_y + g.body_h, g.body_w, height))
    end
end

# A lane's name, beside its line when time runs across and above the body when
# time runs down. Horizontal in both cases — the backends do not rotate text.
function _lane_label_elements!(out, g, drawn)
    text_color = _or(g.style.axis_color, g.text_color)
    for (position, identity) in enumerate(g.order)
        position <= length(g.lanes) || break
        label = g.labels[position]
        isempty(label) && continue
        line = g.label_sizes[position]
        cross = g.lanes[position]
        if g.vertical
            push!(out, GraphicsText(label, round(Int, cross + g.body_x - line.width / 2),
                                    round(Int, g.body_y - g.label_h - g.label_gap) + line.text_y;
                                    font = g.axis_font, measure = g.measure, color = text_color))
        else
            push!(out, GraphicsText(label, round(Int, g.body_x - line.width - g.label_gap),
                                    round(Int, cross + g.body_y - line.height / 2) + line.text_y;
                                    font = g.axis_font, measure = g.measure, color = text_color))
        end
        _record_sequence_chart_text!(drawn, out, FieldReferenceStep("axes"), ElementReferenceStep(identity),
                                     FieldReferenceStep("label"))
    end
    out
end

# The body: what scrolls and what is clipped. Drawn back to front — the stretches
# where the clock stands still, the hairlines, the lanes, the bands, the frames,
# the notes, the arrows, then the events on top of the arrows that connect them.
# An arrow draws over a note, so a note never hides the arrow of another step.
#
# The rectangles behind the labels go right after the lanes and the bands, so no
# lane crosses a label, and before the first text, where the band of a selected
# label goes, so the band shows over the rectangle.
function _body_elements!(out, g, drawn)
    _zero_time_elements!(out, g)
    _hairline_elements!(out, g)
    _lane_elements!(out, g)
    _band_elements!(out, g)
    at = length(out)
    fills = Any[]
    _frame_box_elements!(out, g, drawn, fills)
    _note_elements!(out, g, drawn)
    _arrow_elements!(out, g, drawn, fills)
    _event_elements!(out, g, drawn)
    splice!(out, (at + 1):at, fills)
    out
end

# The rectangle behind the label block `block` whose top-left corner is `(x, y)`.
_label_fill(g, block, x::Real, y::Real) =
    GraphicsRect(round(Int, x - g.label_padding), round(Int, y - g.label_padding),
                 round(Int, block.width + 2 * g.label_padding), round(Int, block.height + 2 * g.label_padding);
                 color = g.label_fill)

# Where the clock stands still. Under any mapping but :time these stretches have
# width, and width normally reads as duration — so without marking them the
# picture would lie about how long things took.
function _zero_time_elements!(out, g)
    cross_lo, cross_hi = frame_cross_span(g.frame)
    for (c0, c1) in g.zero_spans
        f0 = to_pixel(g.scale, c0); f1 = to_pixel(g.scale, c1)
        f1 - f0 >= 1 || continue
        x, y, w, h = flow_rect(g.frame, f0, cross_lo, f1 - f0, cross_hi - cross_lo)
        push!(out, GraphicsRect(round(Int, x), round(Int, y),
                                round(Int, w), round(Int, h); color = g.zero_time))
    end
    out
end

function _hairline_elements!(out, g)
    g.chart.gutter.hairlines || return out
    cross_lo, cross_hi = frame_cross_span(g.frame)
    for (coordinate, _) in g.ticks
        flow = to_pixel(g.scale, coordinate)
        x0, y0 = flow_point(g.frame, flow, cross_lo)
        x1, y1 = flow_point(g.frame, flow, cross_hi)
        push!(out, GraphicsLine(round(Int, x0), round(Int, y0),
                                round(Int, x1), round(Int, y1);
                                color = g.hairline, width = g.line_width, dash = g.hairline_dash))
    end
    out
end

function _lane_elements!(out, g)
    flow_lo, flow_hi = frame_flow_span(g.frame)
    default = _or(g.style.axis_color, g.axis)
    for (position, identity) in enumerate(g.order)
        position <= length(g.lanes) || break
        axis = g.chart.axes[identity]
        axis.visible || continue
        cross = g.lanes[position]
        x0, y0 = flow_point(g.frame, flow_lo, cross)
        x1, y1 = flow_point(g.frame, flow_hi, cross)
        push!(out, GraphicsLine(round(Int, x0), round(Int, y0),
                                round(Int, x1), round(Int, y1);
                                color = _or(axis.color, default), width = g.line_width))
    end
    out
end

# A state strip: one filled rectangle per held value, with the value's name
# inside when it fits. The strip sits just off the lane so the lane's own events
# stay legible.
function _band_elements!(out, g)
    cycle = _or(g.style.color_cycle, g.series_colors)
    for band in g.bands
        document = band.document
        for (c0, c1, value, index) in band.intervals
            f0 = to_pixel(g.scale, c0); f1 = to_pixel(g.scale, c1)
            width = f1 - f0
            width >= 1 || continue
            color = _band_color(document, value, cycle, g.band_overlay_alpha)
            x, y, w, h = flow_rect(g.frame, f0, band.cross - g.band_height - 2,
                                   width, g.band_height)
            push!(out, GraphicsRect(round(Int, x), round(Int, y),
                                    round(Int, w), round(Int, h); color))
            g.style.band_labels || continue
            name = get_band_state_name(document, value)
            isempty(name) && continue
            line = compute_line_box(g.measure, name, g.label_font)
            line.width + 6 <= w || continue
            push!(out, GraphicsText(name, round(Int, x + (w - line.width) / 2),
                                    round(Int, y + (h - line.height) / 2) + line.text_y;
                                    font = g.label_font, measure = g.measure, color = g.text_color))
        end
    end
    out
end

function _band_color(band::SequenceChartBandSeries, value::Real, cycle, overlay_alpha::Real)
    colors = band.colors
    index = round(Int, value) + 1
    if colors !== nothing && 1 <= index <= length(colors)
        return colors[index]
    end
    color = get_series_color(nothing, max(index, 1), cycle)
    StyleColor(color.red, color.green, color.blue, overlay_alpha)
end

# The lines of the label block `block` from its top-left corner `(x, y)` in the
# canvas, each line centred in the width of the block when `centred`, and each
# recorded by `record(start)`, with the character where the line starts.
function _label_line_elements!(out, block, x::Real, y::Real, font, measure, color; centred::Bool, record)
    top = Float64(y)
    for (index, line) in enumerate(block.lines)
        box = block.boxes[index]
        if !isempty(line)
            left = centred ? x + (block.width - box.width) / 2 : x
            push!(out, GraphicsText(line, round(Int, left), round(Int, top) + box.text_y; font, measure, color))
            record(block.starts[index])
        end
        top += block.heights[index]
    end
    out
end

# The outline of the rectangle `(x, y, w, h)` of the canvas.
_rect_outline(x::Real, y::Real, w::Real, h::Real) =
    let x0 = round(Int, x), y0 = round(Int, y), x1 = round(Int, x + w), y1 = round(Int, y + h)
        [(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)]
    end

# A frame: its box, the tab at its top-left corner with its kind, its label after
# the tab, and a dashed line across the box for each section, with the label of the
# section under the line. The frame around draws first.
function _frame_box_elements!(out, g, drawn, fills)
    frames = g.chart.frames
    padding = g.note_padding
    for box in g.frame_boxes
        x, y, w, h = flow_rect(g.frame, box.f0, box.c0, box.f1 - box.f0, box.c1 - box.c0)
        x0, y0 = round(Int, x), round(Int, y)
        tab_w, tab_h = round(Int, box.tab_w), round(Int, box.tab_h)
        cut = min(padding, tab_h ÷ 2)
        push!(out, GraphicsPolygon([(x0, y0), (x0 + tab_w, y0), (x0 + tab_w, y0 + tab_h - cut),
                                    (x0 + tab_w - cut, y0 + tab_h), (x0, y0 + tab_h)]; color = g.frame_tab))
        push!(out, GraphicsPolyline([(x0 + tab_w, y0), (x0 + tab_w, y0 + tab_h - cut),
                                     (x0 + tab_w - cut, y0 + tab_h), (x0, y0 + tab_h)];
                                    color = g.frame_line, width = g.line_width))
        push!(out, GraphicsPolyline(_rect_outline(x, y, w, h); color = g.frame_line, width = g.line_width))
        kind_box = box.kind_box
        push!(out, GraphicsText(box.kind, x0 + padding, round(Int, y0 + (tab_h - kind_box.height) / 2) + kind_box.text_y;
                                font = g.frame_font, measure = g.measure, color = g.title_color))
        _record_sequence_chart_label!(drawn, out, frames, "frames", box.index; column = "kinds")
        block = box.label_block
        if block !== nothing
            label_x, label_y = x0 + tab_w + padding, y0 + (tab_h - block.height) / 2
            push!(fills, _label_fill(g, block, label_x, label_y))
            _label_line_elements!(out, block, label_x, label_y, g.label_font, g.measure, g.text_color; centred = false,
                record = start -> _record_sequence_chart_label!(drawn, out, frames, "frames", box.index; start))
        end
        for section in box.sections
            sx0, sy0 = flow_point(g.frame, section.f, box.c0)
            sx1, sy1 = flow_point(g.frame, section.f, box.c1)
            push!(out, GraphicsLine(round(Int, sx0), round(Int, sy0), round(Int, sx1), round(Int, sy1);
                                    color = g.frame_line, width = g.line_width, dash = g.section_dash))
            lx, ly = flow_point(g.frame, section.f + 2, box.c0 + padding)
            section.block.width > 0 && push!(fills, _label_fill(g, section.block, lx, ly))
            _label_line_elements!(out, section.block, lx, ly, g.label_font, g.measure, g.text_color; centred = false,
                record = start -> _record_sequence_chart_label!(drawn, out, frames, "frames", section.index;
                                                                column = "section_labels", start))
        end
    end
    out
end

# A note: its label in a box on its lanes, which the events of its rows draw in
# place of their marks.
function _note_elements!(out, g, drawn)
    events = g.chart.events
    for note in g.notes
        x, y, w, h = flow_rect(g.frame, note.f0, note.c0, note.f1 - note.f0, note.c1 - note.c0)
        push!(out, GraphicsRect(round(Int, x), round(Int, y), round(Int, w), round(Int, h);
                                color = g.note_fill, border_width = g.border_width, border_color = g.note_border))
        block = note.block
        _label_line_elements!(out, block, x + (w - block.width) / 2, y + (h - block.height) / 2,
                              g.label_font, g.measure, g.text_color; centred = true,
            record = start -> _record_sequence_chart_label!(drawn, out, events, "events", note.first; start))
    end
    out
end

# The arrows. A same-lane arrow arcs off its lane, because a straight line along
# a lane would be invisible inside it; a long one is drawn as two stubs, because
# at that length the line says nothing its ends do not.
function _arrow_elements!(out, g, drawn, fills)
    style = g.style
    cycle = _or(style.color_cycle, g.series_colors)
    for shape in g.shapes
        kind = shape.kind
        color = _kind_color(kind, shape.index, cycle, g.arrow)
        dash = _line_dash(kind === nothing ? :solid : kind.line_style, g)
        head = kind === nothing ? :filled : kind.head
        if shape.route === :arc || shape.route === :loop
            _arc_elements!(out, g, shape, color, dash, head)
        elseif shape.split === nothing
            x0, y0 = flow_point(g.frame, shape.f0, shape.c0)
            x1, y1 = flow_point(g.frame, shape.f1, shape.c1)
            push!(out, GraphicsPolyline([(round(Int, x0), round(Int, y0)),
                                         (round(Int, x1), round(Int, y1))];
                                        color, width=style.arrow_width, dash=dash,
                                        end_arrow=head === :filled, arrow_size=style.arrowhead_size))
            _head_elements!(out, g, head, x0, y0, x1, y1, color)
        else
            _split_elements!(out, g, shape, color, dash, head)
        end
        (kind !== nothing && kind.elided) && _elided_marker!(out, g, shape, color)
        _arrow_label!(out, g, shape, color, drawn, fills)
    end
    out
end

function _arc_elements!(out, g, shape, color, dash, head)
    placed = [(round(Int, x), round(Int, y))
              for (x, y) in (flow_point(g.frame, f, c) for (f, c) in _get_curve_points(shape))]
    push!(out, GraphicsSpline(placed; color, kind=:bezier, width=g.style.arrow_width,
                              dash=dash, end_arrow=head === :filled,
                              arrow_size=g.style.arrowhead_size))
    _head_elements!(out, g, head, placed[3]..., placed[4]..., color)
    out
end

# The head `head` of an arrow whose last stretch runs from `(x0, y0)` to its end
# `(x1, y1)`: two lines back from the end for `:open`, and an x on the end for
# `:cross`, as UML draws a lost message. The line draws a `:filled` head itself,
# and `:none` draws nothing.
function _head_elements!(out, g, head::Symbol, x0::Real, y0::Real, x1::Real, y1::Real, color)
    head in (:open, :cross) || return out
    distance = hypot(x1 - x0, y1 - y0)
    distance > 0 || return out
    head_size = Float64(g.style.arrowhead_size)
    width = g.style.arrow_width
    if head === :open
        along_x, along_y = (x1 - x0) / distance, (y1 - y0) / distance
        base_x, base_y = x1 - along_x * head_size, y1 - along_y * head_size
        side_x, side_y = -along_y * head_size / 2, along_x * head_size / 2
        push!(out, GraphicsPolyline([(round(Int, base_x + side_x), round(Int, base_y + side_y)),
                                     (round(Int, x1), round(Int, y1)),
                                     (round(Int, base_x - side_x), round(Int, base_y - side_y))];
                                    color, width))
    else
        half = head_size / 2
        push!(out, GraphicsLine(round(Int, x1 - half), round(Int, y1 - half),
                                round(Int, x1 + half), round(Int, y1 + half); color, width))
        push!(out, GraphicsLine(round(Int, x1 - half), round(Int, y1 + half),
                                round(Int, x1 + half), round(Int, y1 - half); color, width))
    end
    out
end

# A split arrow: each end keeps a stub of its own. The anchored end draws solid
# and the continuing end dotted, so the pair reads as "this goes on past the
# edge" rather than as two unrelated marks.
function _split_elements!(out, g, shape, color, dash, head)
    near, far = shape.split
    x0, y0 = flow_point(g.frame, near[1], shape.c0)
    x1, y1 = flow_point(g.frame, near[2], shape.c0)
    push!(out, GraphicsPolyline([(round(Int, x0), round(Int, y0)),
                                 (round(Int, x1), round(Int, y1))];
                                color, width=g.style.arrow_width, dash=dash))
    x2, y2 = flow_point(g.frame, far[2], shape.c1)
    x3, y3 = flow_point(g.frame, far[1], shape.c1)
    push!(out, GraphicsPolyline([(round(Int, x2), round(Int, y2)),
                                 (round(Int, x3), round(Int, y3))];
                                color, width=g.style.arrow_width, dash=g.continuation_dash,
                                end_arrow=head === :filled, arrow_size=g.style.arrowhead_size))
    _head_elements!(out, g, head, x2, y2, x3, y3, color)
    out
end

# The mark that says a chain of hidden steps was summarised into this one arrow.
# Without it a filtered chart would claim a directness it does not have.
function _elided_marker!(out, g, shape, color)
    mid_flow = (shape.f0 + shape.f1) / 2
    mid_cross = (shape.c0 + shape.c1) / 2
    points = Tuple{Int,Int}[]
    for (offset, side) in ((-4, -3), (-1, 3), (2, -3), (5, 3))
        x, y = flow_point(g.frame, mid_flow + offset, mid_cross + side)
        push!(points, (round(Int, x), round(Int, y)))
    end
    push!(out, GraphicsPolyline(points; color, width=g.line_width))
    out
end

function _arrow_label!(out, g, shape, color, drawn, fills)
    g.style.arrow_labels || return out
    label = get_arrow_label(g.chart.arrows, shape.index)
    (label === nothing || isempty(label)) && return out
    mid_flow = (shape.f0 + shape.f1) / 2
    mid_cross = (shape.c0 + shape.c1) / 2
    block = _measure_label_lines(g.measure, label, g.label_font)
    if shape.route === :loop
        # The label of a loop stands beside it, after the loop across the time.
        flow_size, cross_size = _get_flow_cross_size(g.vertical, block.width, block.height)
        x, y, _, _ = flow_rect(g.frame, mid_flow - flow_size / 2, shape.c0 + shape.height + g.label_gap,
                               flow_size, cross_size)
    else
        x, y = flow_point(g.frame, mid_flow, mid_cross)
        x, y = x - block.width / 2, y - block.height - 3
    end
    # An arrow can sit against an edge of the window while its label does not
    # fit there; nudging the text back inside keeps it readable rather than
    # letting the viewport cut it in half.
    x = clamp(x, 0, max(g.body_w - block.width, 0))
    y = clamp(y, 0, max(g.body_h - block.height, 0))
    push!(fills, _label_fill(g, block, x, y))
    arrows = g.chart.arrows
    _label_line_elements!(out, block, x, y, g.label_font, g.measure, g.text_color; centred = true,
        record = start -> _record_sequence_chart_label!(drawn, out, arrows, "arrows", shape.index; start))
end

_line_dash(style::Symbol, g) =
    style === :dashed ? g.dashed_arrow_dash : style === :dotted ? g.dotted_arrow_dash : nothing

function _event_elements!(out, g, drawn)
    events = g.chart.events
    style = g.style
    cycle = _or(style.color_cycle, g.series_colors)
    radius = style.event_radius
    for i in g.visible_events
        lane = get_event_axis(events, i)
        haskey(g.lane_of, lane) || continue
        i in g.note_rows && continue
        kind_index = get_event_kind(events, i)
        kind = _event_kind_document(g.chart, kind_index)
        color = _kind_color(kind, max(kind_index, 1), cycle, g.event)
        flow = to_pixel(g.scale, g.coordinates[i])
        x, y = flow_point(g.frame, flow, g.lane_of[lane])
        symbol = kind === nothing ? :circle : kind.symbol
        _mark!(out, symbol, round(Int, x), round(Int, y), radius, color)
        style.event_labels || continue
        label = get_event_label(events, i)
        (label === nothing || isempty(label)) && continue
        push!(out, GraphicsText(label, round(Int, x + radius + 2),
                                round(Int, y + radius); font = g.label_font, measure = g.measure, color = g.text_color))
        _record_sequence_chart_label!(drawn, out, events, "events", i)
    end
    out
end

# An event's mark. The shapes come from the chart slice's marker vocabulary, so
# the two domains stay recognisably one family.
function _mark!(out, symbol::Symbol, x::Int, y::Int, radius::Int, color)
    if symbol === :circle || symbol === :dot
        push!(out, GraphicsCircle(x, y, radius; color))
    elseif symbol === :square
        push!(out, GraphicsRect(x - radius, y - radius, 2 * radius, 2 * radius; color))
    else
        points = build_marker_polygon(symbol, x, y, radius)
        if points === nothing
            push!(out, GraphicsCircle(x, y, radius; color))
        else
            push!(out, GraphicsPolygon(points; color))
        end
    end
    out
end

# ── Overlay ──────────────────────────────────────────────────────────────
#
# What is selected and what is under the pointer. Kept out of the layout on
# purpose: these change at pointer-move frequency, and re-deriving a frame over
# a long trace that often is the difference between a chart that follows the
# mouse and one that trails it.

# Which occurrence and arrow a reference names, once the plot's own `chart` step
# is off. Selection arrives already in the plot's vocabulary, so both are peeled
# the same way.
function _overlay_rows(g, plot)
    chart = g.chart
    chart isa SequenceChart || return (0, 0, 0, 0, 0, 0)
    target = getfield(plot, :mouse_target)[]
    (_row_of(target, :events), _row_of(target, :arrows), _row_of(target, :frames),
     _row_of(plot.selection, :events), _row_of(plot.selection, :arrows), _row_of(plot.selection, :frames))
end

function _row_of(reference, table::Symbol)
    reference === nothing && return 0
    @reference_case reference begin
        ::SequenceChartPlot.chart.events.row(k) => (table === :events ? k : 0)
        ::SequenceChartPlot.chart.arrows.row(k) => (table === :arrows ? k : 0)
        ::SequenceChartPlot.chart.frames.row(k) => (table === :frames ? k : 0)
        __ => 0
    end
end

function _overlay_elements!(out, g, plot)
    lit_event, lit_arrow, lit_frame, selected_event_row, selected_arrow_row, selected_frame_row =
        _overlay_rows(g, plot)

    # A selected occurrence gets a ring around it rather than a different fill:
    # the mark's own colour carries its kind, and overwriting that to say
    # "selected" would cost the reader the very thing they selected it to see.
    for (row, color) in ((selected_event_row, g.selected), (lit_event, g.hover))
        row == 0 && continue
        _event_ring!(out, g, row, color)
    end
    for (row, color) in ((selected_arrow_row, g.selected), (lit_arrow, g.hover))
        row == 0 && continue
        _arrow_highlight!(out, g, row, color)
    end
    for (row, color) in ((selected_frame_row, g.selected), (lit_frame, g.hover))
        row == 0 && continue
        _frame_highlight!(out, g, row, color)
    end
    _cursor_elements!(out, g, plot)
    out
end

# A frame that is selected or under the pointer draws its box again, thicker.
function _frame_highlight!(out, g, row::Integer, color)
    for box in g.frame_boxes
        box.index == row || continue
        x, y, w, h = flow_rect(g.frame, box.f0, box.c0, box.f1 - box.f0, box.c1 - box.c0)
        push!(out, GraphicsPolyline(_rect_outline(x, y, w, h); color, width = g.selected_width))
        break
    end
    out
end

function _event_ring!(out, g, row::Integer, color)
    (1 <= row <= length(g.coordinates)) || return out
    # The event of a note draws no mark, so the ring goes around the box.
    if row in g.note_rows
        margin = g.ring_margin / 2
        for note in g.notes
            row in note.rows || continue
            x, y, w, h = flow_rect(g.frame, note.f0 - margin, note.c0 - margin,
                                   note.f1 - note.f0 + 2margin, note.c1 - note.c0 + 2margin)
            push!(out, GraphicsPolyline(_rect_outline(x, y, w, h); color, width = g.ring_width))
            break
        end
        return out
    end
    lane = get_event_axis(g.chart.events, row)
    position = get(g.lane_of, lane, nothing)
    position === nothing && return out
    flow = to_pixel(g.scale, g.coordinates[row])
    x, y = flow_point(g.frame, flow, position)
    radius = g.style.event_radius + g.ring_margin
    # Transparent fill, so the mark underneath still shows through the ring.
    push!(out, GraphicsCircle(round(Int, x), round(Int, y), radius;
                              color = color_transparent,
                              border_width=g.ring_width, border_color=color))
    out
end

function _arrow_highlight!(out, g, row::Integer, color)
    for shape in g.shapes
        shape.index == row || continue
        if shape.route === :arc || shape.route === :loop
            placed = [(round(Int, x), round(Int, y))
                      for (x, y) in (flow_point(g.frame, f, c) for (f, c) in _get_curve_points(shape))]
            push!(out, GraphicsSpline(placed; color, kind=:bezier, width=g.selected_width))
        else
            x0, y0 = flow_point(g.frame, shape.f0, shape.c0)
            x1, y1 = flow_point(g.frame, shape.f1, shape.c1)
            push!(out, GraphicsPolyline([(round(Int, x0), round(Int, y0)),
                                         (round(Int, x1), round(Int, y1))];
                                        color, width=g.selected_width))
        end
        break
    end
    out
end

# The pointer's own line through the chart, so the eye can carry a moment across
# every lane at once — the same job the tick hairlines do, for a time that has no
# tick.
function _cursor_elements!(out, g, plot)
    cursor = plot.cursor
    cursor === nothing && return out
    g.chart.gutter.cursor_readout || return out
    coordinate = time_to_coordinate(g.times, g.coordinates, cursor)
    flow = to_pixel(g.scale, coordinate)
    cross_lo, cross_hi = frame_cross_span(g.frame)
    x0, y0 = flow_point(g.frame, flow, cross_lo)
    x1, y1 = flow_point(g.frame, flow, cross_hi)
    push!(out, GraphicsLine(round(Int, x0), round(Int, y0),
                            round(Int, x1), round(Int, y1);
                            color = g.selected, width = g.line_width, dash = g.cursor_dash))
    out
end

# The two readouts in the gutter: the time under the pointer, and the extent of
# the window, which ends at `right`. Both are chrome, so they go in the outer canvas
# where the body's clipping cannot reach them.
function _readout_elements!(out, g, plot, right)
    gutter = g.chart.gutter
    gutter.visible || return out
    text_color = _or(g.style.tick_color, g.text_color)

    if gutter.cursor_readout && plot.cursor !== nothing
        text = get_honest_tick_label(plot.cursor, _cursor_neighbourhood(g))
        line = compute_line_box(g.measure, text, g.axis_font)
        flow = to_pixel(g.scale, time_to_coordinate(g.times, g.coordinates, plot.cursor))
        if g.vertical
            y = round(Int, flow + g.body_y - line.height / 2)
            push!(out, GraphicsRect(round(Int, g.body_x - line.width - g.label_gap - 2), y - 1,
                                    line.width + 4, line.height + 2; color = g.selected))
            push!(out, GraphicsText(text, round(Int, g.body_x - line.width - g.label_gap),
                                    y + line.text_y; font = g.axis_font, measure = g.measure, color = g.body_background))
        else
            x = round(Int, flow + g.body_x - line.width / 2)
            y = round(Int, g.body_y - g.gutter_h + g.gutter_padding)
            push!(out, GraphicsRect(x - 2, y - 1, line.width + 4, line.height + 2; color = g.selected))
            push!(out, GraphicsText(text, x, y + line.text_y; font = g.axis_font, measure = g.measure, color = g.body_background))
        end
    end

    if gutter.range_readout
        span = convert_coordinate_to_time(g.times, g.coordinates, g.hi) -
               convert_coordinate_to_time(g.times, g.coordinates, g.lo)
        text = string(get_honest_tick_label(convert_coordinate_to_time(g.times, g.coordinates, g.lo),
                                        _cursor_neighbourhood(g)),
                      " … Δ", get_honest_tick_label(span, _cursor_neighbourhood(g)))
        line = compute_line_box(g.measure, text, g.axis_font)
        push!(out, GraphicsText(text, round(Int, right - line.width),
                                g.padding + line.text_y; font = g.axis_font, measure = g.measure, color = text_color))
    end
    out
end

# How much time one pixel stands for — the bound on how many digits a readout
# may honestly show.
function _cursor_neighbourhood(g)
    pixels = abs(g.scale.p1 - g.scale.p0)
    pixels > 0 || return 0.0
    t_lo = convert_coordinate_to_time(g.times, g.coordinates, g.lo)
    t_hi = convert_coordinate_to_time(g.times, g.coordinates, g.hi)
    abs(t_hi - t_lo) / pixels / 2
end

# ── Printer ──────────────────────────────────────────────────────────────

# The extent on one axis, by the child rule: the projection's own size, cut at the
# maximum of the range, and at least its minimum. An exact range gives the chart
# its extent, a bounded one caps it, and a free one leaves it its own size.
function _get_sequence_chart_extent(minimum, maximum, natural)
    upper = maximum === nothing ? nothing : maximum[]
    lower = minimum === nothing ? nothing : minimum[]
    extent = upper === nothing ? natural : min(natural, Int(upper))
    lower === nothing ? extent : max(extent, Int(lower))
end

# The width and the height of the canvas: the extent on each axis, from the size
# `natural`, which is the size of the projection or the size that the chart needs,
# and never less than the chart can draw in. Each reads only the cells of its own
# axis: a grid finds the widths of its columns before the heights of its rows, so
# a width that read a height would close a cycle through the rows above. Reading
# the cells here registers the dependency, so a resize reflows without
# re-projecting.
_get_canvas_width(ctx, natural) =
    max(ctx === nothing ? natural.width :
        Int(_get_sequence_chart_extent(ctx.minimum_width, ctx.maximum_width, natural.width)), 160)
_get_canvas_height(ctx, natural) =
    max(ctx === nothing ? natural.height :
        Int(_get_sequence_chart_extent(ctx.minimum_height, ctx.maximum_height, natural.height)), 100)
_canvas_size(ctx, natural) = (_get_canvas_width(ctx, natural), _get_canvas_height(ctx, natural))

function print_document(p::SequenceChartPlotToGraphicsCanvas, recursion,
                        plot::SequenceChartPlot, ctx::PrinterContext)
    # Read once for the whole print: every helper below takes this tuple rather
    # than reading `p.style` again, so a theme costs one read per print, not one
    # per computed cell.
    t = unwrap_cell(p.style)

    # One cumulative pass over the trace, isolated so that looking at the chart
    # never re-runs it. What the steps, the notes and the frames draw, and the size
    # that the chart needs, are of the whole trace too, so a zoom runs neither.
    timeline = Cell(@computation _timeline(plot.chart))
    extents = Cell(@computation _compute_sequence_chart_extents(p, plot.chart, timeline[], t))
    natural = Cell(@computation _compute_sequence_chart_natural_size(p, plot, timeline, extents, t))

    geometry = Cell(@computation begin
        chart_size = natural[]
        w, h = _canvas_size(ctx, chart_size)
        _layout(p, plot, timeline[], chart_size, extents, w, h, t)
    end)
    _bind_scroll_bars!(plot, geometry)

    # The buttons print while the pointer is over the chart, and a bar while its
    # thumb is less than the whole track, through the recursion, which
    # `make_sequence_chart_projection` gives a printer of each. Each wish is a cell
    # of its own, so a move between the parts of the chart does not print them
    # again.
    wants_toolbar = Cell(@computation _is_sequence_chart_toolbar_wanted(p, plot, geometry[]))
    toolbar = Cell(@computation wants_toolbar[] ?
        print_child(recursion, plot.toolbar,
                    with_free_axis(with_free_axis(make_child_context(ctx, FieldReferenceStep("toolbar")),
                                                  :x), :y)) : nothing)
    # A bar is as long as its edge of the body, and as thick as its printer makes
    # it. The bar along the bottom stops before the bar along the right edge.
    right_field = Cell(@computation _get_right_scroll_bar_field(geometry[]))
    right_bar = Cell(@computation getproperty(plot, Symbol(right_field[])))
    wants_right = Cell(@computation _is_sequence_chart_scroll_bar_wanted(right_bar[], geometry[]))
    right_length = Cell(@computation (g = geometry[]; g === nothing ? 0 : round(Int, g.body_h)))
    right = Cell(@computation wants_right[] ?
        print_child(recursion, right_bar[],
                    with_exact_size(make_child_context(ctx, FieldReferenceStep(right_field[]));
                                    width = nothing, height = right_length)) : nothing)
    bottom_field = Cell(@computation _get_bottom_scroll_bar_field(geometry[]))
    bottom_bar = Cell(@computation getproperty(plot, Symbol(bottom_field[])))
    wants_bottom = Cell(@computation _is_sequence_chart_scroll_bar_wanted(bottom_bar[], geometry[]))
    bottom_length = Cell(@computation (g = geometry[]; bar = right[];
        g === nothing ? 0 : round(Int, g.body_w) - (bar === nothing ? 0 : Int(bar.output.w))))
    bottom = Cell(@computation wants_bottom[] ?
        print_child(recursion, bottom_bar[],
                    with_exact_size(make_child_context(ctx, FieldReferenceStep(bottom_field[]));
                                    width = bottom_length, height = nothing)) : nothing)

    # The elements, and the lines of the texts that a field holds, which the maps
    # and the reader of such a text read.
    frame = Cell(@computation begin
        g = geometry[]
        g === nothing && return (elements = _empty_elements(p, ctx, natural[], t), drawn = DrawnTextLine[])
        out = Any[]
        drawn = DrawnTextLine[]
        _frame_elements!(out, g, drawn)

        body = Any[]
        body_drawn = DrawnTextLine[]
        _body_elements!(body, g, body_drawn)
        # Hover and selection are read *here* rather than in the layout, so
        # moving the pointer over a dense chart rebuilds this list and nothing
        # else. They draw last, over everything they call out.
        _overlay_elements!(body, g, plot)
        # A selection in a text that a field holds draws its band behind the text
        # and its caret on top, in the canvas that holds the line of the text: the
        # body for a label, the frame for the title and the name of a lane.
        selection = getfield(plot, :selection)[]
        body = make_drawn_selection_elements(body, body_drawn, selection, t.band_fill)
        # The buttons keep their corner, so a second click finds them; the range
        # readout ends left of them while they show.
        parts = _find_shown_sequence_chart_parts(g, plot, toolbar[], right[], bottom[])
        buttons = findfirst(part -> part.field == "toolbar", parts)
        readout_right = buttons === nothing ? g.w - g.padding : parts[buttons].x - g.label_gap
        _readout_elements!(out, g, plot, readout_right)

        # Cross scrolling is a translation of the body, not a relayout: which
        # lanes are in view changes nothing about the flow axis, the decimation
        # or the shapes.
        offset = plot.cross_offset
        content = GraphicsCanvas(body; x = g.vertical ? -offset : 0,
                                 y = g.vertical ? 0 : -offset,
                                 w = round(Int, g.body_w), h = round(Int, g.body_h))
        push!(out, GraphicsViewport(round(Int, g.body_x), round(Int, g.body_y),
                                    round(Int, g.body_w), round(Int, g.body_h), content))
        # The band of a zoom drag, over the body.
        rect = plot.drag_rect
        if rect !== nothing
            # Fill only, no border: a bordered rect is drawn as the border colour
            # with the fill inset on top of it, so a translucent fill would show
            # the border colour through the whole band rather than around it.
            push!(out, GraphicsRect(rect[1], rect[2], max(rect[3], 1), max(rect[4], 1); color = g.band_fill))
        end
        # The bars, and the buttons over everything.
        for part in reverse(parts)
            push!(out, GraphicsViewport(part.x, part.y, part.w, part.h, part.iomap.output))
        end
        (elements = make_drawn_selection_elements(out, drawn, selection, t.band_fill),
         drawn = vcat(drawn, body_drawn))
    end)
    elements = CellVector(@computation frame[].elements)

    # Width and height are computed rather than fixed so a resize reflows the
    # same canvas object instead of replacing it, and a chart that takes the size
    # that it needs grows with its trace.
    canvas = GraphicsCanvas(Cell(Int32(0)), Cell(Int32(0)),
                            Cell(@computation Int32(_get_canvas_width(ctx, natural[]))),
                            Cell(@computation Int32(_get_canvas_height(ctx, natural[]))),
                            Cell(elements), Cell(layout_none), Cell(true),
                            Cell(nothing))
    SequenceChartPlotToGraphicsCanvasIoMap(p, plot, canvas, timeline, geometry, frame, toolbar, right, bottom)
end

# A chart-shaped placeholder for an empty or not-yet-typed root, so it still
# occupies its space and reads as a chart rather than vanishing.
function _empty_elements(p::SequenceChartPlotToGraphicsCanvas, ctx, natural, t)
    w, h = _canvas_size(ctx, natural)
    Any[GraphicsRect(0, 0, w, h; color = t.background),
        GraphicsRect(t.padding, t.padding, w - 2 * t.padding, h - 2 * t.padding;
                     color = t.body_background, radius = t.radius,
                     border_width=t.border_width, border_color=t.axis),
        GraphicsText("empty sequence chart", t.padding * 2, h ÷ 2;
                     font = t.axis_font, measure = p.measure, color = t.text_color)]
end

"""
    get_lane_cross_position(geometry, identity) -> Float64 | nothing

Where a lane sits on the cross axis, by lane identity. Exposed because the
reader hit-tests against the same positions the printer drew.
"""
get_lane_cross_position(g, identity::Integer) = get(g.lane_of, Int(identity), nothing)

# A chart part is not a cursor position: there is nowhere in the canvas for a
# selection to land, and no output element a reference should follow. Selection
# is instead expressed by what the reader selects and what the overlay
# highlights, so a part maps forward to nothing. A caret or a range in a text
# that a field holds is the place of its characters on the line of that text.
map_reference_forward(::SequenceChartPlotToGraphicsCanvas, iomap, reference) =
    iomap isa SequenceChartPlotToGraphicsCanvasIoMap ?
        map_drawn_caret_forward(iomap.frame.drawn, iomap.output, reference) : nothing

# A point maps back to the part drawn at it, with the hit tests of the reader of
# a click, in its order: a button or a bar, in the body an event, an arrow, a band
# or a lane, and else the plot at that point, which the cursor readout reads;
# beside the body, the lane of the label strip. A point on a text that a field
# holds maps to the caret at the character there, before the parts, so a move
# names the text; a place of its characters maps to the caret or the range there.
function map_reference_backward(p::SequenceChartPlotToGraphicsCanvas, iomap, reference)
    iomap isa SequenceChartPlotToGraphicsCanvasIoMap || return nothing
    point = find_reference_point(reference)
    point === nothing && return reference === nothing ? nothing :
                                map_drawn_place_backward(iomap.frame.drawn, iomap.output, reference)
    g = iomap.geometry
    g === nothing && return nothing
    plot, x, y = iomap.input, point.x, point.y
    chart = plot.chart
    # The buttons and the bars are on top of every part: a point on them is the
    # part of them there.
    shown = find_drawn_child_at(_find_shown_sequence_chart_parts(iomap), x, y)
    shown === nothing || return map_drawn_child_point(plot, shown, x, y)
    caret = find_drawn_caret(iomap.frame.drawn, iomap.output, x, y)
    caret === nothing || return annotate_reference_types(plot, caret)
    if _in_body(g, x, y)
        part = _find_sequence_chart_part(g, plot, x, y)
        part === nothing || return part
        band = find_band_hit(g, plot, x, y)
        band === nothing ||
            return lift_sequence_chart_reference(plot, get_band_reference(chart; band...))
        lane = find_lane_hit(g, plot, x, y)
        lane === nothing ||
            return lift_sequence_chart_reference(plot, get_axis_reference(chart, lane))
        return ConcreteReference(PointReferenceStep(x, y))
    end
    lane = _label_strip_lane(g, x, y)
    lane === nothing ? nothing : lift_sequence_chart_reference(plot, get_axis_reference(chart, lane))
end

# ── The texts that a field holds ─────────────────────────────────────────
#
# The title, the name of a lane, and the label of an arrow or an event are texts
# of fields of the chart. The element pass records the line of each
# (`DrawnTextLine`), with its part from the plot, such as `.chart.axes[2].label`.
# So an Alt+click puts the caret at a character there, an Alt+double click selects
# the text as a whole, a move names the text, and a key moves the caret,
# read-only, as in the text of a label. The labels of the ticks, the prefix of the
# times and the names of the states of a band have no field of their own, so no
# line is recorded for them.

# Record the text that the pass drew last, `out[end]`, as the line of the part of
# the chart at the field steps `steps` that starts at the character `start`.
_record_sequence_chart_text!(drawn, out, steps::ReferenceStep...; start::Integer = 0) =
    push!(drawn, DrawnTextLine(out[end], extend_reference(EmptyReference(), FieldReferenceStep("chart"), steps...),
                               Int(start)))

# Record the text that the pass drew last as the line, from the character `start`,
# of the element `k` of the column `column` of `table`, the arrows, the events or
# the frames of the chart at `field`, while the table holds the column as a list. A
# table that a trace reads holds no list to put a caret in.
function _record_sequence_chart_label!(drawn, out, table, field::String, k::Integer;
                                       column::String = "labels", start::Integer = 0)
    (table isa Union{SequenceChartArrows, SequenceChartEvents, SequenceChartFrames} &&
     getproperty(table, Symbol(column)) isa AbstractVector) || return drawn
    _record_sequence_chart_text!(drawn, out, FieldReferenceStep(field), FieldReferenceStep(column),
                                 ElementReferenceStep(k); start)
end

# The part that a plain click on a text that a field holds selects, from `caret`,
# the caret at the point: the arrow or the event of a label, the lane of a name,
# and the title as a whole. `nothing` for any other text.
function _find_sequence_chart_text_part(plot, caret)
    chart = plot.chart
    steps = get_reference_steps(strip_reference_types(caret))
    length(steps) >= 3 || return nothing
    field = steps[2]
    inner = if field == FieldReferenceStep("title")
        annotate_reference_types(chart, ConcreteReference(FieldReferenceStep("title"), EmptyReference()))
    elseif field == FieldReferenceStep("axes")
        get_axis_reference(chart, steps[3].start + 1)
    elseif field == FieldReferenceStep("frames") && length(steps) >= 4
        _find_frame_of_text(chart, steps[3], steps[4].start + 1)
    elseif length(steps) >= 4 && steps[3] == FieldReferenceStep("labels")
        field == FieldReferenceStep("arrows") ? get_arrow_reference(chart, steps[4].start + 1) :
        field == FieldReferenceStep("events") ? get_event_reference(chart, steps[4].start + 1) : nothing
    else
        nothing
    end
    lift_sequence_chart_reference(plot, inner)
end

# The frame that the element `k` of the column `column` of the frame table names:
# the kind and the label of frame `k`, and the label of section `k`.
function _find_frame_of_text(chart, column, k::Integer)
    frames = chart.frames
    column == FieldReferenceStep("section_labels") || return get_frame_reference(chart, k)
    1 <= k <= _get_section_count(frames) || return nothing
    get_frame_reference(chart, Int(frames.section_frames[k]))
end

# The event, the arrow or the frame drawn at `(x, y)` of the body, as a reference
# from the plot, or `nothing`.
function _find_sequence_chart_part(g, plot, x::Integer, y::Integer)
    chart = plot.chart
    row = find_event_hit(g, plot, x, y)
    row === nothing || return lift_sequence_chart_reference(plot, get_event_reference(chart, row))
    arrow = find_arrow_hit(g, plot, x, y)
    arrow === nothing || return lift_sequence_chart_reference(plot, get_arrow_reference(chart, arrow))
    frame = find_frame_hit(g, plot, x, y)
    frame === nothing ? nothing :
        lift_sequence_chart_reference(plot, get_frame_reference(chart, frame))
end

# ── Hit testing ──────────────────────────────────────────────────────────
#
# Against the same laid-out frame the printer drew, so the two can never
# disagree about where anything is. Canvas coordinates come in; the body's
# origin and the cross scroll come off first.

_in_rect(x, y, rx, ry, rw, rh) = rx <= x < rx + rw && ry <= y < ry + rh

# Canvas point → body-local (flow, cross).
function _local_flow_cross(g, plot, x::Real, y::Real)
    lx = Float64(x) - g.body_x
    ly = Float64(y) - g.body_y
    offset = Float64(plot.cross_offset)
    g.vertical ? (ly, lx + offset) : (lx, ly + offset)
end

_in_body(g, x::Real, y::Real) = _in_rect(x, y, g.body_x, g.body_y, g.body_w, g.body_h)

"""
    find_event_hit(geometry, plot, x, y) -> row | nothing

Which occurrence is under a canvas point, within a few pixels. Only the events
actually drawn are candidates, so a click can never select something that
decimation left out.
"""
function find_event_hit(g, plot, x::Real, y::Real)
    flow, cross = _local_flow_cross(g, plot, x, y)
    events = g.chart.events
    tolerance = g.style.event_radius + 3
    best = nothing
    best_distance = Inf
    for i in g.visible_events
        i in g.note_rows && continue
        lane = get_event_axis(events, i)
        position = get(g.lane_of, lane, nothing)
        position === nothing && continue
        ef = to_pixel(g.scale, g.coordinates[i])
        distance = hypot(ef - flow, position - cross)
        (distance <= tolerance && distance < best_distance) || continue
        best = i; best_distance = distance
    end
    best === nothing || return best
    # A note is the first row of its box; a later note draws on top.
    for note in Iterators.reverse(g.notes)
        (note.f0 <= flow <= note.f1 && note.c0 <= cross <= note.c1) && return note.first
    end
    nothing
end

"""
    find_arrow_hit(geometry, plot, x, y) -> row | nothing

Which arrow is under a canvas point. Distance to the segment for a direct
arrow, and to the chord for an arc — close enough at the tolerance a pointer
works at, and far cheaper than sampling the curve.
"""
function find_arrow_hit(g, plot, x::Real, y::Real)
    flow, cross = _local_flow_cross(g, plot, x, y)
    best = nothing
    best_distance = Inf
    for shape in g.shapes
        distance = if shape.route === :arc
            # An arc leaves its lane and comes back; measuring to its apex band
            # rather than to the lane keeps a click on the curve from selecting
            # the lane underneath instead.
            hypot((shape.f0 + shape.f1) / 2 - flow,
                  (shape.c0 - shape.height) - cross)
        elseif shape.route === :loop
            _get_loop_distance(shape, flow, cross)
        else
            _segment_distance(flow, cross, shape.f0, shape.c0, shape.f1, shape.c1)
        end
        (distance <= 5 && distance < best_distance) || continue
        best = shape.index; best_distance = distance
    end
    best
end

# How far a point is from a loop, which is close to the half of an ellipse from
# `f0` to `f1` along the time that reaches `height` past its lane.
function _get_loop_distance(shape, flow::Real, cross::Real)
    across = cross - shape.c0
    across < -5 && return Inf
    half_length = (shape.f1 - shape.f0) / 2
    (half_length > 0 && shape.height > 0) || return Inf
    radius = hypot((flow - (shape.f0 + half_length)) / half_length, max(across, 0.0) / shape.height)
    abs(radius - 1) * min(half_length, shape.height)
end

function _segment_distance(px, py, x0, y0, x1, y1)
    dx = x1 - x0; dy = y1 - y0
    length_squared = dx * dx + dy * dy
    length_squared == 0 && return hypot(px - x0, py - y0)
    t = clamp(((px - x0) * dx + (py - y0) * dy) / length_squared, 0.0, 1.0)
    hypot(px - (x0 + t * dx), py - (y0 + t * dy))
end

"""
    find_frame_hit(geometry, plot, x, y) -> row | nothing

Which frame has its box, its tab or the line of a section under a canvas point,
within a few pixels. A point inside a box and off its lines is not on the frame,
so a click there reaches what the frame holds. A frame inside another is tried
first, as it draws on top.
"""
function find_frame_hit(g, plot, x::Real, y::Real)
    flow, cross = _local_flow_cross(g, plot, x, y)
    for box in Iterators.reverse(g.frame_boxes)
        _is_on_frame(g, box, flow, cross, 3.0) && return box.index
    end
    nothing
end

function _is_on_frame(g, box, flow::Real, cross::Real, tolerance::Real)
    (box.f0 - tolerance <= flow <= box.f1 + tolerance &&
     box.c0 - tolerance <= cross <= box.c1 + tolerance) || return false
    (abs(flow - box.f0) <= tolerance || abs(flow - box.f1) <= tolerance ||
     abs(cross - box.c0) <= tolerance || abs(cross - box.c1) <= tolerance) && return true
    tab_flow, tab_cross = _get_flow_cross_size(g.vertical, box.tab_w, box.tab_h)
    (flow <= box.f0 + tab_flow && cross <= box.c0 + tab_cross) && return true
    any(section -> abs(flow - section.f) <= tolerance, box.sections)
end

"""
    find_band_hit(geometry, plot, x, y) -> (axis = …, band = …, row = …) | nothing

Which state-band sample is under a canvas point.
"""
function find_band_hit(g, plot, x::Real, y::Real)
    flow, cross = _local_flow_cross(g, plot, x, y)
    for band in g.bands
        top = band.cross - g.band_height - 2
        (top <= cross <= top + g.band_height) || continue
        for (c0, c1, _, index) in band.intervals
            f0 = to_pixel(g.scale, c0); f1 = to_pixel(g.scale, c1)
            (f0 <= flow <= f1) || continue
            return (axis = band.axis, band = band.band, row = index)
        end
    end
    nothing
end

"""
    find_lane_hit(geometry, plot, x, y) -> identity | nothing

Which lane a canvas point falls nearest, counting the label strip as part of the
lane so a click on a name selects it.
"""
function find_lane_hit(g, plot, x::Real, y::Real)
    _, cross = _local_flow_cross(g, plot, x, y)
    best = nothing
    best_distance = Inf
    for (position, identity) in enumerate(g.order)
        position <= length(g.lanes) || break
        distance = abs(g.lanes[position] - cross)
        (distance <= 8 && distance < best_distance) || continue
        best = identity; best_distance = distance
    end
    best
end

# In the label strip beside (or above) the body, a lane is picked by proximity
# alone, since there is no line there to be near.
function _label_strip_lane(g, x::Real, y::Real)
    if g.vertical
        (g.body_y - g.label_h - g.label_gap <= y < g.body_y) || return nothing
        cross = Float64(x) - g.body_x
    else
        (g.body_x - g.label_w - g.label_gap <= x < g.body_x) || return nothing
        cross = Float64(y) - g.body_y
    end
    best = nothing; best_distance = Inf
    for (position, identity) in enumerate(g.order)
        position <= length(g.lanes) || break
        distance = abs(g.lanes[position] - cross)
        distance < best_distance && (best = identity; best_distance = distance)
    end
    best_distance <= 20 ? best : nothing
end

# ── Reader ───────────────────────────────────────────────────────────────

"""
    lift_sequence_chart_reference(plot, inner) -> Reference

Lift a chart-rooted reference into the plot's own vocabulary, which is what the
first stage then peels back off.
"""
function lift_sequence_chart_reference(plot::SequenceChartPlot, inner)
    inner === nothing && return nothing
    ct = get_reference_node_type(plot.chart)
    @reference ::SequenceChartPlot.chart::ct.^(inner)
end

_make_selection_operation(plot, inner) = begin
    reference = lift_sequence_chart_reference(plot, inner)
    reference === nothing ? nothing : ReplaceSelectionOperation(reference)
end

# The gestures of the plot, in the order of what is drawn on top: the buttons and
# the bars first, in their frame, then the gestures of the view and the selection.
# A pointer gesture on a part, a button or a bar, goes to the part in its frame by
# the one passing of a child, and the answer comes back rooted at the field of the
# part. Every other change is read as the default reader reads it: the rules of the
# plot are methods of `read_gesture` below. A change with a route goes to the part
# that it names, as by default.
function read_intent(p::SequenceChartPlotToGraphicsCanvas, recursion, change::Intent, iomap::SequenceChartPlotToGraphicsCanvasIoMap)
    change.route === nothing || return read_routed_child(recursion, change, iomap)
    gesture = change.gesture
    if change.operation === nothing && gesture isa Union{MouseDown, MouseUp, MouseClick, MouseDwell} &&
       iomap.geometry !== nothing
        part = find_drawn_child_at(_find_shown_sequence_chart_parts(iomap), gesture.x, gesture.y)
        part === nothing || return _read_sequence_chart_part_event(p, recursion, change, iomap, part)
    end
    invoke(read_intent, Tuple{Projection, Any, Intent, Any}, p, recursion, change, iomap)
end

# An operation of the output has no image in the input of the plot.
map_operation_backward(::SequenceChartPlotToGraphicsCanvas, ::SequenceChartPlotToGraphicsCanvasIoMap, operation) = nothing

function read_gesture(p::SequenceChartPlotToGraphicsCanvas, iomap::SequenceChartPlotToGraphicsCanvasIoMap, event; answer = nothing)
    g = iomap.geometry
    g === nothing && return nothing
    plot = iomap.input
    # The buttons and the bars are on top: a press, a release, a click, a dwell and
    # a right click on them go to them, in their frame.
    parts = _find_shown_sequence_chart_parts(iomap)
    # A pointer gesture on a part is the part's (`read_intent` above); the plot
    # reads only its menu and its dwell over a part.
    if event isa Union{MouseDown, MouseUp, MouseClick, MouseDwell} &&
       find_drawn_child_at(parts, event.x, event.y) !== nothing
        return invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, event; answer)
    end
    answer === nothing || return nothing

    if event isa MouseScroll
        return _read_scroll(g, plot, event)
    elseif event isa MouseDown && event.button in (:left, :middle)
        # A press with Alt selects, so it starts no zoom and no pan.
        return event.modifiers.alt ? nothing : _drag_start(g, plot, event)
    elseif event isa Union{KeyDown, KeyPress}
        # A key moves a caret or a range in a text that a field holds, read-only.
        text = read_drawn_text_key(iomap.frame.drawn, plot, event)
        text === nothing || return text
        key = _key_intent(g, plot, event)
        key === nothing || return key
        # The commands of the plot, such as its zoom, are rules of its table.
        return invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, event; answer)
    elseif event isa Union{DragMove, DragEnd, DragCancel}
        # The drag comes by the path of the plot, also off the body: the drag of the
        # thumb of a bar, which the plot keeps, or a band or a pan.
        bar = _read_sequence_chart_scroll_bar_drag(g, plot, event)
        bar === nothing || return bar
        event isa DragMove && return _drag_move(g, plot, event)
        event isa DragEnd && return _drag_end(g, plot, event)
        return _cancel_drag(plot)
    elseif event isa MouseMove
        return _read_move(g, plot, parts, event)
    elseif is_outward_gesture(event)
        # A dwell and a right click go to the part at their point, and then out to
        # the plot, whose menu holds the view actions.
        return read_child_part_gesture(iomap, event)
    elseif event isa MouseClick
        return _read_click(g, plot, event, iomap)
    end
    nothing
end

# A left click picks the most specific thing under the pointer. The order is the
# one the reference tool settled on and for the same reason: an occurrence is a
# point and an arrow is a line, so where both are within reach the point was almost
# certainly what was aimed at. Another button moves no selection.
#
# On a text that a field holds, an Alt+click puts the caret at the character, an
# Alt+double click selects the text as a whole, and a plain click selects the part
# that the text names (`_find_sequence_chart_text_part`). A press that selects
# never acts.
function _read_click(g, plot::SequenceChartPlot, gesture::MouseClick, iomap)
    gesture.button === :left || return nothing
    chart = plot.chart
    x, y = gesture.x, gesture.y
    selecting = is_selection_press(gesture)
    caret = find_drawn_caret(iomap.frame.drawn, iomap.output, x, y)
    if caret !== nothing
        if selecting
            answer = ReplaceSelectionOperation(annotate_reference_types(plot, caret))
            return is_caret_press(gesture) ? answer : convert_to_whole_selection(answer, plot)
        end
        part = gesture.count == 1 ? _find_sequence_chart_text_part(plot, caret) : nothing
        part === nothing || return ReplaceSelectionOperation(part)
    end

    # Double-click returns to the whole trace: the reliable way out of a zoom,
    # and the one people reach for without being told. On the time axis it fits
    # the time.
    if gesture.count >= 2 && !selecting && (_in_body(g, x, y) || _is_over_time_axis(g, x, y))
        plot.view === nothing && return nothing
        return _write_view_state(plot, "view", nothing)
    end

    if _in_body(g, x, y)
        row = find_event_hit(g, plot, x, y)
        row === nothing || return _make_selection_operation(plot, get_event_reference(chart, row))
        arrow = find_arrow_hit(g, plot, x, y)
        arrow === nothing || return _make_selection_operation(plot, get_arrow_reference(chart, arrow))
        frame = find_frame_hit(g, plot, x, y)
        frame === nothing || return _make_selection_operation(plot, get_frame_reference(chart, frame))
        band = find_band_hit(g, plot, x, y)
        band === nothing || return _make_selection_operation(plot,
                                 get_band_reference(chart; band...))
        lane = find_lane_hit(g, plot, x, y)
        lane === nothing || return _make_selection_operation(plot, get_axis_reference(chart, lane))
        return nothing
    end

    lane = _label_strip_lane(g, x, y)
    lane === nothing || return _make_selection_operation(plot, get_axis_reference(chart, lane))
    nothing
end

# ── The buttons and the bars in the frame of the chart ───────────────────

# The field of the plot that holds the bar along the right edge of the body, and
# the one along its bottom edge: the time runs across a horizontal chart, so its
# bar is the one along the bottom.
_get_right_scroll_bar_field(g) = (g !== nothing && g.vertical) ? "time_scroll_bar" : "lane_scroll_bar"
_get_bottom_scroll_bar_field(g) = (g !== nothing && g.vertical) ? "lane_scroll_bar" : "time_scroll_bar"

# Whether the buttons of `plot` show: while the pointer is over the chart and no
# drag runs, and not on a chart that takes the size that it needs on both axes, as
# a page shows only the drawing.
_is_sequence_chart_toolbar_wanted(p::SequenceChartPlotToGraphicsCanvas, plot::SequenceChartPlot, g) =
    g !== nothing && !(p.width === nothing && p.height === nothing) &&
    plot.toolbar !== nothing && plot.drag_anchor === nothing && get_mouse_target(plot) !== nothing

# Whether the bar `bar` of a plot is there: while its thumb is less than the whole
# track.
_is_sequence_chart_scroll_bar_wanted(bar, g) =
    g !== nothing && bar !== nothing && bar.thumb_size < 1

_count_sequence_chart_buttons(plot::SequenceChartPlot) =
    plot.toolbar === nothing ? 0 : length(plot.toolbar.elements)

# Where the buttons of the print `toolbar` show, of `count` buttons: the top-right
# corner of the chart, as `(; x, y, w, h, iomap)`, or `nothing` when they do not
# show, or when the body is narrower than four buttons or lower than two.
function _find_shown_sequence_chart_toolbar(g, toolbar, count::Integer)
    (g === nothing || toolbar === nothing || count == 0) && return nothing
    canvas = toolbar.output
    canvas isa GraphicsCanvas || return nothing
    w, h = Int(canvas.w), Int(canvas.h)
    (w > 0 && h > 0) || return nothing
    (g.body_w >= 4 * w / count && g.body_h >= 2 * h) || return nothing
    inset = max(1, round(Int, g.padding) ÷ 2)
    (; x = g.w - w - inset, y = inset, w, h, iomap = toolbar)
end

# The parts that only the plot holds and that show now, the buttons first, as the
# children that the chart draws (`find_drawn_child_at`), with the field that holds
# each: the buttons in the top-right corner of the chart, the bar along the right
# edge of the body, and the bar along its bottom edge.
function _find_shown_sequence_chart_parts(g, plot::SequenceChartPlot, toolbar, right, bottom)
    parts = NamedTuple[]
    g === nothing && return parts
    part(field, x, y, w, h, iomap) = (; field, x, y, w, h, iomap, steps = (FieldReferenceStep(field),))
    shown = _find_shown_sequence_chart_toolbar(g, toolbar, _count_sequence_chart_buttons(plot))
    shown === nothing || push!(parts, part("toolbar", shown.x, shown.y, shown.w, shown.h, toolbar))
    body_x, body_y = round(Int, g.body_x), round(Int, g.body_y)
    body_w, body_h = round(Int, g.body_w), round(Int, g.body_h)
    if right !== nothing && right.output isa GraphicsCanvas
        w, h = Int(right.output.w), Int(right.output.h)
        push!(parts, part(_get_right_scroll_bar_field(g), body_x + body_w - w, body_y, w, h, right))
    end
    if bottom !== nothing && bottom.output isa GraphicsCanvas
        w, h = Int(bottom.output.w), Int(bottom.output.h)
        push!(parts, part(_get_bottom_scroll_bar_field(g), body_x, body_y + body_h - h, w, h, bottom))
    end
    parts
end

_find_shown_sequence_chart_parts(iomap::SequenceChartPlotToGraphicsCanvasIoMap) =
    _find_shown_sequence_chart_parts(iomap.geometry, iomap.input, iomap.toolbar,
                                     iomap.right_scroll_bar, iomap.bottom_scroll_bar)

get_child_iomaps(iomap::SequenceChartPlotToGraphicsCanvasIoMap) =
    Any[child for child in (iomap.toolbar, iomap.right_scroll_bar, iomap.bottom_scroll_bar)
        if child !== nothing]

# The value and the thumb of the bars of `plot` are those of its window among the
# trace and of its lanes among their room, which only the laid-out frame knows, so
# the renderer sets them from its `geometry`.
function _bind_scroll_bars!(plot::SequenceChartPlot, geometry::Cell)
    for (bar, axis) in ((plot.time_scroll_bar, :time), (plot.lane_scroll_bar, :lanes))
        bar === nothing && continue
        place = Cell(@computation _get_scroll_bar_place(geometry[], plot, axis))
        set_cell_computation!(getfield(bar, :value), () -> place[][1])
        set_cell_computation!(getfield(bar, :thumb_size), () -> place[][2])
    end
end

# The window, as a pair of a start and an end among the extent, that the bar of
# `axis` shows: the window of the time among the trace, or the lanes that the body
# shows among all of them.
function _get_scroll_bar_window(g, plot::SequenceChartPlot, axis::Symbol)
    axis === :time && return ((g.lo, g.hi), _get_trace_extent(g.coordinates))
    visible = Float64(_get_lane_page(g))
    ((Float64(plot.cross_offset), plot.cross_offset + visible), (0.0, visible + g.cross_room))
end

function _get_scroll_bar_place(g, plot::SequenceChartPlot, axis::Symbol)
    g === nothing && return (0.0, 1.0)
    window, extent = _get_scroll_bar_window(g, plot, axis)
    (compute_window_scroll_bar_value(window; extent), compute_window_scroll_bar_thumb(window; extent))
end

# The write of the view with the window of `axis` at the place `value` of its bar.
function _move_to_scroll_bar_value(g, plot::SequenceChartPlot, axis::Symbol, value::Real)
    window, extent = _get_scroll_bar_window(g, plot, axis)
    moved = compute_window_at_scroll_bar_value(window, value; extent)
    axis === :time && return _move_window(plot, _get_window_state(g), moved)
    _set_cross_offset(g, plot, round(Int, moved[1]))
end

# A move of the pointer: on a button or a bar it goes to that part and clears the
# readout; elsewhere it tracks the readout. The part that the pointer leaves gets
# the leave, so a press released off a button ends.
function _read_move(g, plot::SequenceChartPlot, parts, event::MouseMove)
    answer = read_drawn_child_move(plot, parts, event)
    on_part = find_drawn_child_at(parts, event.x, event.y) !== nothing
    join_move_answers(answer, on_part ? _clear_cursor(plot) : _track_cursor(g, plot, event))
end

# The answer of a button or a bar to a pointer gesture on it. A press on the thumb
# of a bar starts a drag that the plot keeps, and a write of the value of a bar
# moves the view.
function _read_sequence_chart_part_event(p::SequenceChartPlotToGraphicsCanvas, recursion, change::Intent,
                                         iomap::SequenceChartPlotToGraphicsCanvasIoMap, part)
    plot = iomap.input
    answer = read_child_in_frame(p, recursion, change, iomap, part.iomap, part.steps;
                                 move_in = (x, y) -> (x - part.x, y - part.y),
                                 move_out = (x, y) -> (x + part.x, y + part.y))
    event = change.gesture
    (is_outward_gesture(event) || part.field == "toolbar") && return answer
    operation = answer.operation
    bar = getproperty(plot, Symbol(part.field))
    event isa MouseDown && (operation = keep_owned_scroll_bar_drag(operation, bar, event))
    Intent(answer.gesture, _convert_scroll_bar_answer(iomap.geometry, plot, operation), answer.description,
           answer.domain)
end

# The answer of a bar whose thumb the plot drags to a part of that drag, with the
# value made the move of the view, or `nothing` when no thumb is dragged.
function _read_sequence_chart_scroll_bar_drag(g, plot::SequenceChartPlot, event)
    for bar in (plot.time_scroll_bar, plot.lane_scroll_bar)
        bar === nothing && continue
        answer = read_scroll_bar_drag(bar, event)
        answer === nothing || return _convert_scroll_bar_answer(g, plot, answer)
    end
    nothing
end

# `answer` with each write of the value of a bar of `plot` made the move of the
# view to that value. A move that changes nothing is left out.
function _convert_scroll_bar_answer(g, plot::SequenceChartPlot, answer)
    for (bar, axis) in ((plot.time_scroll_bar, :time), (plot.lane_scroll_bar, :lanes))
        bar === nothing && continue
        answer = convert_scroll_bar_value_writes(answer, bar,
                                                 value -> _move_to_scroll_bar_value(g, plot, axis, value))
    end
    answer
end

# A move writes the time under the pointer, which the gutter and the cursor line
# read, only when it changes. A move off the body clears the readout, such as the
# move to `(-1, -1)` that a container gives to the plot that the pointer leaves, so
# a stale readout never outlives the pointer. What is under the pointer is the
# mouse target of the plot, which the element pass reads, so a pointer move never
# re-runs the layout.
function _track_cursor(g, plot::SequenceChartPlot, event::MouseMove)
    cursor = nothing
    if _in_body(g, event.x, event.y) && plot.chart.gutter.cursor_readout
        cursor = convert_coordinate_to_time(g.times, g.coordinates,
                                            to_data(g.scale, _get_flow(g, event.x, event.y)))
    end
    isequal(plot.cursor, cursor) ? nothing : _write_view_state(plot, "cursor", cursor)
end

function _clear_cursor(plot::SequenceChartPlot)
    plot.cursor === nothing && return nothing
    _write_view_state(plot, "cursor", nothing)
end

# ── View interaction ─────────────────────────────────────────────────────
#
# Every gesture here rewrites the window on the plot, and the frame re-derives
# the ticks, the labels and the decimation from it, so zooming in reveals more
# detail rather than magnifying pixels. The window zooms and pans inside the
# first and the last event, with the arithmetic of the plot slice that the chart
# uses.

const _ZOOM_STEP = 1.15      # per wheel notch
const _PAN_STEP = 0.1        # fraction of the window per notch along the time
const _LANE_SCROLL_STEP = 20 # the pixels that a notch moves the lanes
const _DRAG_MIN = 6          # a rubber band smaller than this is a click, not a zoom

# The window, the lane offset and the pointer are the state of the view, not of
# the trace: a write of one is marked as view state, so a history does not record
# a zoom, a scroll of the lanes or a readout.
_write_view_state(plot::SequenceChartPlot, field::AbstractString, value) =
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(plot, field, value))

# The first and the last coordinate of the trace, between which the window moves.
# A trace of one coordinate has the extent of the window that `resolve_window`
# gives it.
function _get_trace_extent(coordinates)
    isempty(coordinates) && return (0.0, 1.0)
    first_coordinate, last_coordinate = Float64(coordinates[1]), Float64(coordinates[end])
    (first_coordinate, last_coordinate > first_coordinate ? last_coordinate : first_coordinate + 1.0)
end

# What a gesture on the window needs: the coordinate of every event, the window
# that shows now and the extent that it stays in.
_make_window_state(coordinates, lo::Real, hi::Real) =
    (; coordinates, window = (Float64(lo), Float64(hi)), extent = _get_trace_extent(coordinates))

# The state of the window of the laid-out frame `g`, or of the plot alone, which
# lays out the timeline for itself.
_get_window_state(g) = _make_window_state(g.coordinates, g.lo, g.hi)

function _get_window_state(plot::SequenceChartPlot)
    plot.chart isa SequenceChart || return nothing
    coordinates = _timeline(plot.chart).coordinates
    isempty(coordinates) && return nothing
    lo, hi = resolve_window(plot, coordinates)
    _make_window_state(coordinates, lo, hi > lo ? hi : lo + 1.0)
end

# The write of the window `window`: the view `nothing` for the whole trace, and
# nothing for the window that shows now.
function _set_window(plot::SequenceChartPlot, state, window)
    window == state.extent && return plot.view === nothing ? nothing : _write_view_state(plot, "view", nothing)
    window == state.window && return nothing
    _window_operation(plot, state.coordinates, window[1], window[2] - window[1])
end

# The write of the window `window` as a move along the time: a move back from the
# end of a plot that follows the end stops the follow, as a scroll pane does.
function _move_window(plot::SequenceChartPlot, state, window)
    operation = _set_window(plot, state, window)
    (operation === nothing || !plot.follow_end || window[1] >= state.window[1]) && return operation
    CompoundOperation(Any[_write_view_state(plot, "follow_end", false), operation])
end

# The write of the window scaled by `factor` about the coordinate `focus`, or about
# its middle, inside the trace. A zoom at a limit writes nothing.
_zoom_window(plot::SequenceChartPlot, state, factor::Real; focus = nothing) =
    _set_window(plot, state, compute_zoomed_window(state.window, factor; extent = state.extent, focus))

# The write of the window moved by `fraction` of its span toward the end of the
# trace, inside the trace. A move that the trace stops writes nothing.
_pan_window(plot::SequenceChartPlot, state, fraction::Real) =
    _move_window(plot, state, compute_panned_window(state.window, fraction; extent = state.extent))

# The view actions that the keys, the menu and the buttons share: each answers the
# write of the view, or `nothing` at a limit.
_zoom_in_window(plot::SequenceChartPlot, state) = _zoom_window(plot, state, 1 / _ZOOM_STEP)
_zoom_out_window(plot::SequenceChartPlot, state) = _zoom_window(plot, state, _ZOOM_STEP)
_show_whole_trace(plot::SequenceChartPlot, state) = _set_window(plot, state, state.extent)

# The action `action` on the window that `plot` shows now.
function _compute_window_operation(action, plot::SequenceChartPlot)
    state = _get_window_state(plot)
    state === nothing ? nothing : action(plot, state)
end

# The distance of the lanes that the body shows across the time, in pixels.
_get_lane_page(g) = round(Int, g.vertical ? g.body_w : g.body_h)

# The largest scroll of the lanes: the room past the body, and never less than the
# scroll that the plot holds.
_get_cross_limit(g, plot::SequenceChartPlot) = max(Int(plot.cross_offset), ceil(Int, g.cross_room))

# The write of the scroll of the lanes `offset`, inside the room of the lanes. A
# scroll that changes nothing writes nothing.
function _set_cross_offset(g, plot::SequenceChartPlot, offset::Integer)
    offset = clamp(Int(offset), 0, _get_cross_limit(g, plot))
    offset == plot.cross_offset ? nothing : _write_view_state(plot, "cross_offset", offset)
end

# A window is stored relative to an event, so committing one means choosing the
# anchor: the first event at or after the window's start, falling back to the
# last event. Anchoring to an occurrence is what keeps the view still when the
# trace grows behind it.
function _window_operation(plot::SequenceChartPlot, coordinates, lo::Real, span::Real)
    n = length(coordinates)
    n == 0 && return nothing
    span > 0 || return nothing
    anchor = clamp(searchsortedfirst(coordinates, Float64(lo)), 1, n)
    view = SequenceChartView(anchor, Float64(lo) - coordinates[anchor], Float64(span))
    _write_view_state(plot, "view", view)
end

_compound(a, b) = a === nothing ? b : b === nothing ? a : CompoundOperation(Operation[a, b])

# The distance along the time of the canvas point `(x, y)` from the start of the
# body: the pixel that the scale of the window takes.
_get_flow(g, x::Real, y::Real) = g.vertical ? Float64(y) - g.body_y : Float64(x) - g.body_x

# The strips of the time scale, along the body: the gutter above and below it, or
# left and right of it. A drag there pans the time, and a double click fits it.
_is_over_time_axis(g, x::Integer, y::Integer) =
    any(r -> _in_rect(x, y, r...), _gutter_rects(g, g.gutter_h))

# Ctrl and the wheel zoom about the pointer, so whatever is under it stays under
# it — the only zoom that lets someone drive toward a detail rather than hunt for
# it again afterwards. With no Ctrl the wheel scrolls, as in a scroll pane: a
# turn away from the person shows what is above, or what is to the left. A turn
# along the time moves the window inside the first and the last event, and a turn
# across the time scrolls the lanes, as every turn over the lane labels does. A
# turn that moves nothing is not the chart's, so the page around it scrolls.
function _read_scroll(g, plot::SequenceChartPlot, gesture::MouseScroll)
    x, y = gesture.x, gesture.y
    on_labels = _label_strip_lane(g, x, y) !== nothing
    (on_labels || _in_body(g, x, y)) || return nothing
    gesture.modifiers.ctrl || return _scroll_sequence_chart(g, plot, gesture; on_labels)
    on_labels && return nothing

    notches = gesture.dy != 0 ? gesture.dy : gesture.dx
    notches == 0 && return nothing
    _zoom_window(plot, _get_window_state(g), _ZOOM_STEP^(-notches);
                 focus = to_data(g.scale, _get_flow(g, x, y)))
end

# The scroll of a turn with no Ctrl. Shift makes a turn go across also when the
# backend gives it as a vertical turn, and a touchpad moves by the fraction of a
# notch. The time runs across a horizontal chart and down a vertical one.
function _scroll_sequence_chart(g, plot::SequenceChartPlot, gesture::MouseScroll; on_labels::Bool)
    turn_x, turn_y = gesture.precise_dx, gesture.precise_dy
    across = gesture.modifiers.shift || (turn_x != 0 && turn_y == 0)
    turn = across ? (turn_x != 0 ? turn_x : turn_y) : turn_y
    turn == 0 && return nothing
    if on_labels || across == g.vertical
        return _set_cross_offset(g, plot, round(Int, plot.cross_offset - _LANE_SCROLL_STEP * turn))
    end
    _pan_window(plot, _get_window_state(g), -_PAN_STEP * turn)
end

# Dragging in the body draws a rubber band along the time and commits it as the new
# window; with Shift or the middle button it pans the time and the lanes instead,
# and a drag on the time axis pans the time. The lifecycle mirrors the splitter
# drag: the anchor goes down on press and starts the drag of the plot, the
# rectangle grows on each `DragMove`, and `DragEnd` either commits or — if the band
# never grew past a few pixels — leaves the window alone. The anchor keeps the
# view of the press as the plot holds it, so `DragCancel` puts back a pan.
function _drag_start(g, plot::SequenceChartPlot, event::MouseDown)
    mode = _find_drag_mode(g, event)
    mode === nothing && return nothing
    # A pan shows the closed hand while the drag is on; a band keeps the arrow of
    # the press.
    CompoundOperation(Operation[
        _write_view_state(plot, "drag_anchor",
                          (event.x, event.y, mode, (g.lo, g.hi), g.scale, plot.cross_offset,
                           plot.view, plot.follow_end)),
        StartDragOperation(EmptyReference(), nothing),
        make_screen_pointer_shape_operation(mode === :zoom ? :arrow : :closed_hand)])
end

# What a press starts: in the body a band zoom, or a pan with Shift or the middle
# button; on the time axis a pan of the time; elsewhere nothing.
function _find_drag_mode(g, event::MouseDown)
    pan = event.button === :middle || event.modifiers.shift
    _in_body(g, event.x, event.y) && return pan ? :pan : :zoom
    _is_over_time_axis(g, event.x, event.y) && return :pan_time
    nothing
end

# The rectangle that a band from the press `ax`, `ay` to `x`, `y` draws: across
# all the lanes, so the person sees that the release zooms the time alone.
function _get_band_rect(g, ax::Integer, ay::Integer, x::Integer, y::Integer)
    body_x, body_y, body_w, body_h = round(Int, g.body_x), round(Int, g.body_y),
                                     round(Int, g.body_w), round(Int, g.body_h)
    g.vertical ? (body_x, min(ay, y), body_w, abs(y - ay)) : (min(ax, x), body_y, abs(x - ax), body_h)
end

function _drag_move(g, plot::SequenceChartPlot, event::DragMove)
    anchor = plot.drag_anchor
    anchor === nothing && return nothing
    ax, ay, mode, window, scale, offset = anchor
    if mode !== :zoom
        # Pan against the window and the scroll the drag started from, so a slow
        # drag does not accumulate rounding, and a move to the point of the last
        # move gives the same window, which is not written again. The distance
        # along the time is a part of the pixel span of the scale of the press. The
        # lanes follow the pointer across the time, and a pan of the time alone
        # leaves them.
        along, across = g.vertical ? (ay - event.y, ax - event.x) : (ax - event.x, ay - event.y)
        state = _get_window_state(g)
        moved = compute_panned_window(window, along / (scale.p1 - scale.p0); extent = state.extent)
        return _compound(_move_window(plot, state, moved),
                         mode === :pan ? _set_cross_offset(g, plot, offset + across) : nothing)
    end
    _set_drag_rect(plot, _get_band_rect(g, ax, ay, event.x, event.y))
end

function _drag_end(g, plot::SequenceChartPlot, event::DragEnd)
    anchor = plot.drag_anchor
    anchor === nothing && return nothing
    ax, ay, mode, _, scale = anchor
    clear = _clear_drag(plot)
    mode === :zoom || return clear
    from, to = _get_flow(g, ax, ay), _get_flow(g, event.x, event.y)
    abs(to - from) >= _DRAG_MIN || return clear
    state = _get_window_state(g)
    window = compute_limited_window(minmax(to_data(scale, from), to_data(scale, to)); extent = state.extent)
    _compound(_set_window(plot, state, window), clear)
end

_set_drag_rect(plot::SequenceChartPlot, rect) =
    isequal(plot.drag_rect, rect) ? nothing : _write_view_state(plot, "drag_rect", rect)

# The write that ends a drag: the anchor and the band go, and the pointer is an
# arrow again.
_clear_drag(plot::SequenceChartPlot) = CompoundOperation(Operation[
    _write_view_state(plot, "drag_anchor", nothing),
    _write_view_state(plot, "drag_rect", nothing),
    make_screen_pointer_shape_operation(nothing)])

# The end of a drag with no change: a pan puts back the view of the press.
function _cancel_drag(plot::SequenceChartPlot)
    anchor = plot.drag_anchor
    (anchor === nothing && plot.drag_rect === nothing) && return nothing
    clear = _clear_drag(plot)
    (anchor !== nothing && anchor[3] !== :zoom) || return clear
    _, _, _, _, _, offset, view, follow_end = anchor
    back = Operation[]
    isequal(plot.view, view) || push!(back, _write_view_state(plot, "view", view))
    plot.follow_end == follow_end || push!(back, _write_view_state(plot, "follow_end", follow_end))
    plot.cross_offset == offset || push!(back, _write_view_state(plot, "cross_offset", offset))
    isempty(back) ? clear : CompoundOperation(Operation[back..., clear])
end

# The keys of the view that read the drawn window, in the reader. The zoom keys,
# Ctrl+=, Ctrl+- and Ctrl+0, are commands of the table of the plot.
#
# - Page Up and Page Down scroll a page up and down, and with Alt a page across,
#   as in a spreadsheet. A page of the time is the window, and a page of the lanes
#   is the body.
# - The arrows and Shift with the left and right arrows belong to the navigation
#   along the events, so this reader declines them.
function _key_intent(g, plot::SequenceChartPlot, event::KeyDown)
    m = event.modifiers
    m.meta && return nothing
    key = event.key
    state = _get_window_state(g)
    m.ctrl && return nothing
    (key in (:page_up, :page_down) && !m.shift) || return nothing
    page = key === :page_down ? 1 : -1
    # A page along the time when the time runs the way the key points: down in a
    # vertical chart, and across with Alt in a horizontal one.
    m.alt != g.vertical && return _pan_window(plot, state, Float64(page))
    _set_cross_offset(g, plot, plot.cross_offset + page * _get_lane_page(g))
end

# A typed character is no key of the view: the zoom keys that arrive as
# characters, + = - and 0, are rules of the table of the plot.
_key_intent(g, plot::SequenceChartPlot, event::KeyPress) = nothing

# ── The menu and the buttons ─────────────────────────────────────────────

"""
    compute_context_menu(plot::SequenceChartPlot) -> WidgetMenu | Nothing

The menu that a right click on a sequence chart opens: "Zoom in", "Zoom out" and
"Show the whole trace", each with its key. An item whose action changes nothing is
disabled. A plot that holds no chart has no menu.
"""
function compute_context_menu(plot::SequenceChartPlot)
    plot.chart isa SequenceChart || return nothing
    WidgetMenu(Any[WidgetMenuItem("Zoom in"; command = ZoomInCommand()),
                   WidgetMenuItem("Zoom out"; command = ZoomOutCommand()),
                   WidgetMenuItem("Show the whole trace"; command = ShowAllDataCommand())])
end

const _SEQUENCE_CHART_MENU_BINDINGS =
    ImmutableList{GestureBinding}([make_context_menu_binding(compute_context_menu; description = "Show the menu of the sequence chart")])

# The zoom of a sequence chart: the keys, the menu and the buttons start the same
# commands, which the window of the plot does. A key with no change, such as
# Ctrl+0 on a chart that shows its whole trace, is not the chart's, so the zoom of
# the interface answers it.
@gestures SequenceChartPlot begin
    (KeyDown(:equals; ctrl), KeyPress('+';), KeyPress('+'; shift), KeyPress('=';)) => ZoomInCommand =>
        _compute_window_operation(_zoom_in_window, doc)
    (KeyDown(:minus; ctrl), KeyPress('-';)) => ZoomOutCommand => _compute_window_operation(_zoom_out_window, doc)
    (KeyDown(:zero; ctrl), KeyPress('0';)) => ShowAllDataCommand =>
        _compute_window_operation(_show_whole_trace, doc)
    splice(_SEQUENCE_CHART_MENU_BINDINGS)
end

"""
    make_sequence_chart_buttons(plot) -> WidgetToolbar

The buttons that show over `plot` while the pointer is over the chart: "Zoom in",
"Zoom out" and "Show the whole trace". A press does what the key of the button
does, and the tooltip names the key. A button whose action changes nothing is
disabled, so "Show the whole trace" is disabled while the chart shows it.
"""
function make_sequence_chart_buttons(plot::SequenceChartPlot)
    function button(label, icon, command)
        do_command() = make_command_operation(command, plot, EmptyReference())
        key = describe_gesture_pattern(first(collect_command_keys(SequenceChartPlot, command)))
        item = WidgetToolbarItem(label; icon, focusable = false, tooltip = "$label ($key)",
            gestures = GestureBinding[GestureBinding(MouseClickPattern(:left), (_, _, _) -> do_command();
                                                     description = label, domain = "sequence chart")])
        set_cell_computation!(getfield(item, :enabled), () -> do_command() !== nothing)
        item
    end
    WidgetToolbar(Any[button("Zoom in", :zoom_in, ZoomInCommand()),
                      button("Zoom out", :zoom_out, ZoomOutCommand()),
                      button("Show the whole trace", :maximize, ShowAllDataCommand())])
end

"""
    make_sequence_chart_scroll_bar(plot, axis) -> WidgetScrollBar

The bar of `plot` along `axis`, `:time` or `:lanes`, which the renderer draws along
an edge of the body: the time along the edge that the time runs along, and the
lanes along the other. Its thumb is the part of the trace that the window shows,
or the part of the lanes that the body shows, and its value the place of the
window among the trace, or of the scroll among the room of the lanes; the renderer
sets both from its laid-out frame. A write of its value moves the view, and the
plot keeps the drag of its thumb.
"""
function make_sequence_chart_scroll_bar(plot::SequenceChartPlot, axis::Symbol)
    bar = WidgetScrollBar(:horizontal; thumb_size = 1.0)
    set_cell_computation!(getfield(bar, :orientation), () -> begin
        orientation = plot.chart isa SequenceChart ? plot.chart.orientation : :horizontal
        (axis === :time) == (orientation === :horizontal) ? :horizontal : :vertical
    end)
    bar
end

"""
    make_sequence_chart_projection(; measure, widget_theme = WidgetTheme(),
                                   width = 900, height = 520, theme = nothing) -> Projection

A sequence chart view: a `SequenceChart` through `SequenceChartToSequenceChartPlot`
and `SequenceChartPlotToGraphicsCanvas` to a `GraphicsCanvas`, with the buttons
that show while the pointer is over the chart and the bars of a zoomed or
scrolled chart. `theme`, `width` and `height` are those of the renderer of the
chart, so `width = nothing, height = nothing` gives a chart that takes the size
that it needs; `widget_theme` is that of the buttons and the bars.

The renderer prints the buttons and the bars through its recursion, and this
projection gives it a recursion that prints them, so a chart shows them in any
host. A chain of the two stages built by hand must give a recursion that prints a
`WidgetToolbar`, a `WidgetToolbarItem` and a `WidgetScrollBar`.
"""
make_sequence_chart_projection(; measure::TextMeasure, widget_theme = WidgetTheme(), kwargs...) =
    NestingProjection(ChainingProjection(SequenceChartToSequenceChartPlot(),
                                         SequenceChartPlotToGraphicsCanvas(; measure, kwargs...));
                      recursion = TypeDispatchingProjection(
                          WidgetToolbar => WidgetToolbarToGraphicsCanvas(widget_theme; measure),
                          WidgetToolbarItem => WidgetToolbarItemToGraphicsCanvas(widget_theme; measure),
                          WidgetScrollBar => WidgetScrollBarToGraphicsCanvas(widget_theme)))

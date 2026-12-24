# Fragment of `ChartModule`.
#
# ChartPlot → Graphics: the chart renderer. Everything a chart shows — the plot
# frame, gridlines, ticks and their labels, the axis titles, the series geometry —
# is composed here out of the existing graphics primitives. There is no plotting
# library underneath and no rasterization step; a chart is vector output like
# every other projection, so it stays selectable and resolution-independent.
#
# **Layout.** One computed cell (`geometry`) derives the whole frame from the
# chart, the view window and the available size: the data ranges, the plot
# rectangle, the tick positions and their measured labels. Axis margins fall out
# of measuring the labels, so the two-pass measure-then-remeasure dance a
# retained-mode toolkit needs does not arise — the margins are just a cell that
# depends on the ticks.
#
# **Cost.** Series geometry goes through `PlotGeometry.jl`'s `decimate_minmax`,
# so the number of graphics elements is bounded by the size of the plot
# rectangle rather than by the length of the columns. A million-sample series
# and a thousand-sample one produce the same amount of output at the same zoom.
#
# The plot area is a `GraphicsViewport` purely to clip; the data-to-pixel mapping
# is computed from the view window rather than carried as an affine transform, so
# zooming in re-derives ticks and decimation instead of magnifying pixels.
# ── Theme defaults ───────────────────────────────────────────────────────
# A `nothing` style field of a `ChartStyle` means "whatever the theme says";
# `ChartTheme` carries the colors, the fonts and the lengths a chart draws with
# when its style names none of its own.

_or(value, fallback) = value === nothing ? fallback : value

# The colours of the series: the cycle of the style of the chart, or the series
# colours of the theme when the style names none.
_get_color_cycle(style, theme_values) = _or(style.color_cycle, theme_values.series_colors)

# The width of `text` in `font` and the height of the line that holds it.
function _get_text_size(measure::TextMeasure, text::AbstractString, font::StyleFont)
    line = compute_line_box(measure, text, font)
    (line.width, line.height)
end

# `color` with its opacity times `alpha` when `on`. The pointer on one series
# fades the others, so the one under the pointer reads clearly, and the legend
# fades the entry of a hidden series.
_faded(color::StyleColor, on::Bool, alpha::Real) =
    on ? StyleColor(color.red, color.green, color.blue, color.alpha * alpha) : color

# Whether the series at `index` is veiled: the pointer is on some *other* series
# that draws. The pointer on the legend entry of a hidden series veils nothing,
# because that series draws nothing to read clearly.
_is_veiled(g, index::Int) =
    g.lit_index != 0 && g.lit_index != index && any(((i, _),) -> i == g.lit_index, g.series)

# The colour a series draws in: its own or the cycle's, faded while it is veiled.
function _draw_color(g, index::Int, own)
    color = get_series_color(own, index, _get_color_cycle(g.style, g.theme_values))
    _faded(color, _is_veiled(g, index), g.theme_values.veil_alpha)
end

"""
    ChartPlotToGraphicsCanvas(; measure, width=760, height=460, minimum_width=120,
                              minimum_height=80, theme=nothing)

The chart renderer. `measure::TextMeasure` is how tick and title text is sized:
`FontFileMeasure()`, as every backend draws, or a `FixedMeasure` in a test.

`width`/`height` are the fallback canvas size, used when the printer context
carries no allocation from a parent layout. `minimum_width`/`minimum_height` are
the least size that the chart draws at, whatever the parent offers: a chart in
a cell of a table takes a small one.

`theme` is a [`ChartTheme`](@ref), scaled or not, or `nothing` for the default
values; `style` holds every value of the theme as one `NamedTuple`, read once at
each print with `unwrap_cell`, and the plan of a print carries it as
`theme_values`, beside the `ChartStyle` of the chart, `style`.

A plain struct rather than an `@projection`: `measure` is fixed at
construction and needs no reactive field.
"""
struct ChartPlotToGraphicsCanvas <: Projection
    measure::TextMeasure
    width::Int
    height::Int
    minimum_width::Int
    minimum_height::Int
    style::Any
end

ChartPlotToGraphicsCanvas(; measure::TextMeasure, width::Integer=760, height::Integer=460,
                          minimum_width::Integer=120, minimum_height::Integer=80, theme=nothing) =
    ChartPlotToGraphicsCanvas(measure, Int(width), Int(height), Int(minimum_width), Int(minimum_height),
                              make_theme_values_field(ChartTheme, theme))

@iomap struct ChartPlotToGraphicsCanvasIoMap
    projection::Any
    input::Any
    output::Any
    geometry::Cell      # the laid-out frame: ranges, plot rect, scales, ticks
    frame::Cell         # the elements of the frame, and the lines of the texts that a field holds
    toolbar::Cell       # the print of the buttons while they show, or nothing
    horizontal_scroll_bar::Cell  # the print of the bar under the plot while it is there, or nothing
    vertical_scroll_bar::Cell    # the print of the bar right of the plot while it is there, or nothing
end

# ── Data ranges ──────────────────────────────────────────────────────────

# The series of a chart, each paired with its position in the series list. The
# position, not the filtered index, drives the color cycle, so hiding a series
# does not recolor the ones after it. The legend lists all of them.
function _chart_series(chart::Chart)
    out = Tuple{Int,Any}[]
    for i in 1:length(chart.series)
        s = chart.series[i]
        s isa ChartSeries || continue
        push!(out, (i, s))
    end
    out
end

# The series that draw: those whose `visible` is set. A line or scatter series draws
# on a time axis or on a number axis by what its x column holds, and the axis follows
# the first such series. A series of the other kind does not draw, and its legend
# entry says why.
function _visible_series(chart::Chart)
    shown = filter(((_, s),) -> s.visible, _chart_series(chart))
    kind = _find_x_kind(shown)
    kind === nothing ? shown : filter(((_, s),) -> _get_series_x_kind(s) in (nothing, kind), shown)
end

_get_series_x_kind(s::Union{ChartLineSeries,ChartScatterSeries}) = is_date_column(s.x) ? :time : :number
_get_series_x_kind(::Any) = nothing

# `:time` or `:number`, by the first line or scatter series of `series`, or `nothing`
# when it holds none.
function _find_x_kind(series)
    for (_, s) in series
        kind = _get_series_x_kind(s)
        kind === nothing || return kind
    end
    nothing
end

_is_time_chart(chart::Chart) = _find_x_kind(_visible_series(chart)) === :time

# A time axis draws linear.
_is_log_x_axis(chart::Chart) = _is_log_axis(chart.x_axis) && !_is_time_chart(chart)

# Why the visible series `s` does not draw on an axis of kind `axis_kind`, or `nothing`.
function _get_series_x_fault(s, axis_kind)
    kind = _get_series_x_kind(s)
    (kind === nothing || !s.visible) && return nothing
    kind === axis_kind ? nothing :
        kind === :time ? "x holds dates, the axis shows numbers" : "x holds numbers, the axis shows dates"
end

_series_x_bounds(s::ChartLineSeries) = get_column_bounds(get_series_x(s))
_series_x_bounds(s::ChartScatterSeries) = get_column_bounds(get_series_x(s))
# A function series spans its own x range and none otherwise; it samples the window
# that the other series give.
_series_x_bounds(s::ChartFunctionSeries) = s.x_range
# A histogram spans its outermost edges, whatever the values do.
_series_x_bounds(s::ChartHistogramSeries) = get_column_bounds(s.binedges)
# A strip reaches past its last sample when it is told where the trace ends.
function _series_x_bounds(s::ChartStripSeries)
    b = get_column_bounds(s.x)
    (b === nothing || s.x_end === nothing) && return b
    (b[1], max(b[2], Float64(s.x_end)))
end
_series_x_bounds(::Any) = nothing

_series_y_bounds(s::Union{ChartLineSeries,ChartScatterSeries}) = _join_bounds(
    get_column_bounds(s.y),
    s.lower === nothing ? nothing : get_column_bounds(s.lower),
    s.upper === nothing ? nothing : get_column_bounds(s.upper))

# The bounds that hold every one of `bounds`, a missing one left out.
function _join_bounds(bounds...)
    found = filter(b -> b !== nothing, collect(bounds))
    isempty(found) ? nothing : (minimum(first, found), maximum(last, found))
end
# A strip has no y data of its own: which row it occupies depends on the other
# strips, so the extent is contributed by `_data_bounds` over the whole set.
_series_y_bounds(::Any) = nothing

# Histogram bars grow from zero, and the value shown is the transformed one, so
# the y extent has to be taken after the cumulative/density transform.
function _series_y_bounds(s::ChartHistogramSeries)
    vals = _histogram_shown_values(s)
    b = get_column_bounds(vals)
    b === nothing ? nothing : (min(b[1], 0.0), max(b[2], 0.0))
end

"""
    _histogram_shown_values(series) -> Vector{Float64}

The bin values as drawn: the raw counts put through whichever of the four
cumulative/density transforms the series selects, with the under/overflow weight
folded into the normalizing total so a CDF really reaches 1.
"""
function _histogram_shown_values(s::ChartHistogramSeries)
    values = s.binvalues
    total = sum(Float64(v) for v in values; init=0.0) + s.underflows + s.overflows
    compute_histogram_values(s.binedges, values; cumulative=s.cumulative, density=s.density, total)
end

# Which row each visible strip occupies, as the y coordinate of its centre. The
# first strip in the series list sits on top — the order the legend reads in —
# so k strips fill the integer rows k down to 1.
function _strip_rows(series, chart::Chart)
    rows = Dict{Int,Int}()
    # A strip on a category chart is never drawn, so it gets no row either —
    # otherwise its band would still be clickable with nothing in it.
    get_chart_axis_family(chart.x_axis) === :xy || return (rows, 0)
    indices = Int[i for (i, s) in series if s isa ChartStripSeries]
    k = length(indices)
    for (r, i) in enumerate(indices)
        rows[i] = k - r + 1
    end
    (rows, k)
end

# The first visible matrix series as `(index, series)`, or `nothing`. A chart draws
# one matrix: the first.
function _find_shown_matrix(series)
    for (index, s) in series
        s isa ChartMatrixSeries && return (index, s)
    end
    nothing
end

# Whether a chart of a category axis shows matrices and nothing else. Its y axis
# then names the rows of the matrix, and its rows fill the plot.
_is_matrix_chart(chart::Chart, series) =
    get_chart_axis_family(chart.x_axis) === :category && !isempty(series) &&
    all(s -> s isa ChartMatrixSeries, (s for (_, s) in series))

# The data extent of everything drawn, before padding or axis overrides. Bar
# series live on a category axis, where x is the category index and y has to
# include the baseline the bars grow from.
function _data_bounds(series, chart::Chart)
    if get_chart_axis_family(chart.x_axis) === :category
        n = length(chart.x_axis.categories)
        matrix = _find_shown_matrix(series)
        yb = nothing
        if matrix === nothing || any(s -> s isa ChartBarSeries, (s for (_, s) in series))
            yb = (chart.bar_baseline, chart.bar_baseline)
            if chart.bar_placement === :stacked
                yb = merge_bounds(yb, _stacked_bounds(series, n))
            else
                for (_, s) in series
                    s isa ChartBarSeries || continue
                    yb = merge_bounds(yb, get_column_bounds(s.values))
                end
            end
        end
        # A matrix claims one integer row for each of its rows, as strips do.
        matrix === nothing || (yb = merge_bounds(yb, (0.5, length(matrix[2].rows) + 0.5)))
        return ((0.5, n + 0.5), yb)
    end
    xb = nothing; yb = nothing
    for (_, s) in series
        xb = merge_bounds(xb, _series_x_bounds(s))
        yb = merge_bounds(yb, _series_y_bounds(s))
    end
    # Strips claim integer rows rather than data values. The claim belongs here
    # rather than in the layout because the gesture readers resolve the window
    # through `resolve_view` as well, and a window the printer and the readers
    # disagreed about would jump under the first zoom.
    k = count(s -> s isa ChartStripSeries, (s for (_, s) in series))
    k > 0 && (yb = merge_bounds(yb, (0.5, k + 0.5)))
    # A function series holds the y range with its samples over the fit of the x
    # bounds; the window of a zoom is sampled by the layout.
    if xb !== nothing
        lower, upper = _fit_range(xb, chart.x_axis, 0.02; log = _is_log_x_axis(chart))
        for (_, s) in series
            s isa ChartFunctionSeries || continue
            window = _find_function_window(s, lower, upper)
            window === nothing && continue
            samples = _compute_function_samples(s, window...)
            yb = merge_bounds(yb, get_column_bounds(samples.y))
        end
    end
    (xb, yb)
end

# The part of the x window `lower`..`upper` that a function series samples: the
# window, or its part inside the `x_range` of the series; `nothing` when the
# series has none.
function _find_function_window(s::ChartFunctionSeries, lower::Real, upper::Real)
    s.x_range === nothing && return (Float64(lower), Float64(upper))
    from, to = max(Float64(lower), s.x_range[1]), min(Float64(upper), s.x_range[2])
    from < to ? (from, to) : nothing
end

"""
    _compute_function_samples(series, lower, upper) -> (x, y, reason)

The samples of a function series over `lower`..`upper`: `sample_count` points
evenly spaced, each `Float64(callable(x))` called through `Base.invokelatest`, and
the reason that it has none, or `nothing`. A call that raises, or a value that is
no real number, stops the samples and gives the reason. A value that is not finite
is no sample. A callable that is a `Function` gives no number at the x where it
stopped; any other callable, such as a formula, says why in its own words.
"""
function _compute_function_samples(s::ChartFunctionSeries, lower::Real, upper::Real)
    xs = collect(range(Float64(lower), Float64(upper); length = s.sample_count))
    ys = Float64[]
    sampled = Float64[]
    for x in xs
        value = try
            Base.invokelatest(s.callable, x)
        catch exception
            return (x = Float64[], y = Float64[], reason = _get_function_fault_reason(s, x, exception))
        end
        value isa Real || return (x = Float64[], y = Float64[], reason = _get_function_fault_reason(s, x, nothing))
        isfinite(value) || continue
        push!(sampled, x)
        push!(ys, Float64(value))
    end
    (x = sampled, y = ys, reason = nothing)
end

_get_function_fault_reason(s::ChartFunctionSeries, x::Real, exception) =
    exception !== nothing && !(s.callable isa Function) ? sprint(showerror, exception) :
    "gives no number at x = " * format_tick(x)

# The samples of each function series over the window `view`, by series position.
# A chart whose series give no x range at all leaves a function series with no
# range to sample.
function _compute_function_series_samples(series, view)
    samples = Dict{Int,Any}()
    has_range = any(s -> _series_x_bounds(s) !== nothing, (s for (_, s) in series))
    for (index, s) in series
        s isa ChartFunctionSeries || continue
        if !has_range
            samples[index] = (x = Float64[], y = Float64[], reason = "no x range; give x_range")
            continue
        end
        window = _find_function_window(s, view.x_min, view.x_max)
        samples[index] = window === nothing ? (x = Float64[], y = Float64[], reason = nothing) :
                         _compute_function_samples(s, window...)
    end
    samples
end

# Stacked bars reach as high as the running sum in the tallest category, not as
# high as the tallest single series.
function _stacked_bounds(series, n::Integer)
    lo = 0.0; hi = 0.0
    for c in 1:n
        acc = 0.0
        for (_, s) in series
            s isa ChartBarSeries || continue
            c <= length(s.values) || continue
            v = Float64(s.values[c])
            isfinite(v) && (acc += abs(v))
        end
        hi = max(hi, acc)
    end
    (lo, hi)
end

# Fit the data, then let an explicitly pinned axis end override that end only.
function _fit_range(bounds, axis, fraction::Real; log::Bool = axis isa ChartAxis && axis.log)
    lo, hi = bounds === nothing ? (0.0, 1.0) : bounds
    lo, hi = pad_range(lo, hi; fraction=fraction, log=log)
    if axis isa ChartAxis
        axis.min === nothing || (lo = get_plot_coordinate(axis.min))
        axis.max === nothing || (hi = get_plot_coordinate(axis.max))
    end
    hi > lo || (hi = lo + 1.0)
    (lo, hi)
end

"""
    resolve_view(plot) -> ChartView

The window currently shown: the plot's own `view`, or the auto-fit over the
visible data when it has none. Readers call this to materialize a concrete
window before zooming or panning relative to it.
"""
function resolve_view(plot::ChartPlot)
    v = plot.view
    v isa ChartView && return v
    _compute_fit_view(plot)
end

# The window that fits the visible data: what a plot shows before a zoom, and the
# extent that a scroll of the wheel stays inside.
function _compute_fit_view(plot::ChartPlot)
    chart = plot.chart
    chart isa Chart || return ChartView(0.0, 1.0, 0.0, 1.0)
    series = _visible_series(chart)
    xb, yb = _data_bounds(series, chart)
    # A category axis is already exactly as wide as its slots; padding it would
    # push half a category of empty space in at each end.
    x0, x1 = get_chart_axis_family(chart.x_axis) === :category ?
        (xb === nothing ? (0.5, 1.5) : xb) : _fit_range(xb, chart.x_axis, 0.02; log = _is_log_x_axis(chart))
    # The rows of a matrix fill the plot as the slots of a category axis do.
    y0, y1 = _is_matrix_chart(chart, series) && yb !== nothing && yb[2] > yb[1] ? yb :
        _fit_range(yb, chart.y_axis, 0.08)
    ChartView(x0, x1, y0, y1)
end

# The y window that fits the data inside the x window of `view`, padded as the fit
# pads it: what a fit of the y axis shows after a zoom on x. A chart of strips
# keeps its rows, and a window with no data in it fits all the data.
function _compute_shown_y_fit(plot::ChartPlot, view::ChartView)
    chart = plot.chart
    fit = _compute_fit_view(plot)
    chart isa Chart || return (fit.y_min, fit.y_max)
    series = _visible_series(chart)
    yb = _compute_shown_y_bounds(series, chart, view)
    yb === nothing && return (fit.y_min, fit.y_max)
    _fit_range(yb, chart.y_axis, 0.08)
end

# The y bounds of what the series draw inside the x window of `view`, or `nothing`
# when they draw nothing there or are strips, which keep their rows.
function _compute_shown_y_bounds(series, chart::Chart, view::ChartView)
    lo, hi = view.x_min, view.x_max
    if get_chart_axis_family(chart.x_axis) === :category
        # A matrix keeps its rows, as strips do.
        _find_shown_matrix(series) === nothing || return nothing
        n = length(chart.x_axis.categories)
        shown = max(1, ceil(Int, lo - 0.5)):min(n, floor(Int, hi + 0.5))
        isempty(shown) && return nothing
        yb = (chart.bar_baseline, chart.bar_baseline)
        for c in shown
            total = 0.0
            for (_, s) in series
                (s isa ChartBarSeries && c <= length(s.values)) || continue
                v = Float64(s.values[c])
                isfinite(v) || continue
                chart.bar_placement === :stacked ? (total += abs(v)) : (yb = merge_bounds(yb, (v, v)))
            end
            chart.bar_placement === :stacked && (yb = merge_bounds(yb, (0.0, total)))
        end
        return yb
    end
    any(s -> s isa ChartStripSeries, (s for (_, s) in series)) && return nothing
    yb = nothing
    for (_, s) in series
        yb = merge_bounds(yb, _compute_shown_series_y_bounds(s, lo, hi))
    end
    for (_, samples) in _compute_function_series_samples(series, view)
        yb = merge_bounds(yb, get_column_bounds(samples.y))
    end
    yb
end

# The y bounds of a series inside the x window `lo`..`hi`. A line is ascending in x,
# so a binary search finds its part; a scatter cloud is read point by point.
function _compute_shown_series_y_bounds(s::ChartLineSeries, lo::Real, hi::Real)
    i0, i1 = get_visible_range(get_series_x(s), lo, hi)
    i1 < i0 && return nothing
    shown(column) = column === nothing ? nothing :
                    get_column_bounds(@view column[i0:min(i1, length(column))])
    _join_bounds(shown(s.y), shown(s.lower), shown(s.upper))
end

function _compute_shown_series_y_bounds(s::ChartScatterSeries, lo::Real, hi::Real)
    yb = nothing
    x = get_series_x(s)
    for i in 1:min(length(x), length(s.y))
        lo <= x[i] <= hi || continue
        for column in (s.y, s.lower, s.upper)
            (column === nothing || i > length(column)) && continue
            v = Float64(column[i])
            isfinite(v) && (yb = merge_bounds(yb, (v, v)))
        end
    end
    yb
end

# A histogram holds the bins that overlap the window, from zero.
function _compute_shown_series_y_bounds(s::ChartHistogramSeries, lo::Real, hi::Real)
    values = _histogram_shown_values(s)
    yb = nothing
    for k in 1:min(length(values), length(s.binedges) - 1)
        (s.binedges[k + 1] >= lo && s.binedges[k] <= hi) || continue
        v = Float64(values[k])
        isfinite(v) && (yb = merge_bounds(yb, (min(v, 0.0), max(v, 0.0))))
    end
    yb
end

_compute_shown_series_y_bounds(::Any, ::Real, ::Real) = nothing

# ── Layout ───────────────────────────────────────────────────────────────

# Ticks for one axis over the visible window, at a density suited to the pixels
# the axis actually spans. `tick_spacing` is the target pixel distance between
# two ticks.
function _axis_ticks(axis, lo::Real, hi::Real, span_px::Real, tick_spacing::Real)
    target = clamp(round(Int, span_px / tick_spacing), 2, 12)
    (axis isa ChartAxis && axis.log) ? log_ticks(lo, hi) : compute_nice_ticks(lo, hi, target)
end

_tick_step(ticks) = length(ticks) >= 2 ? abs(ticks[2] - ticks[1]) : 0.0

_axis_title(axis) = axis isa ChartAxis || axis isa ChartCategoryAxis ? axis.title : ""
_axis_shows_title(axis) = (axis isa ChartAxis || axis isa ChartCategoryAxis) && axis.show_title
_axis_shows_labels(axis) = (axis isa ChartAxis || axis isa ChartCategoryAxis) && axis.show_labels
# Vertical gridlines through a category axis would just outline the slots the
# bars already fill, so a category axis carries no grid of its own.
_axis_grid(axis) = axis isa ChartAxis ? axis.grid : :none

# Whether a numeric axis names its whole numbers.
_has_axis_names(axis) = axis isa ChartAxis && axis.names !== nothing && !isempty(axis.names)

# The ticks of an axis that names its whole numbers: each whole number from `lo` to
# `hi` that has a name, every `k`-th so that labels of `label_px` fit `span_px`,
# with their names.
function _compute_named_ticks(names, lo::Real, hi::Real, span_px::Real, label_px::Real)
    count = length(names)
    first_shown = lo <= 1 ? 1 : (lo > count ? count + 1 : ceil(Int, lo))
    last_shown = hi >= count ? count : (hi < 1 ? 0 : floor(Int, hi))
    first_shown <= last_shown || return (Float64[], String[])
    shown = first_shown:label_step(last_shown - first_shown + 1, span_px, label_px):last_shown
    (Float64.(shown), String[string(names[i]) for i in shown])
end

# A value on `axis` as a readout says it: the name of the nearest whole number on an
# axis that has one, else the number.
function _format_axis_value(axis, value::Real; time_form::Symbol = :none)
    time_form === :none || return format_time_value(value, time_form)
    if _has_axis_names(axis) && isfinite(value) && 0.5 <= value < length(axis.names) + 0.5
        return string(axis.names[round(Int, value)])
    end
    format_tick(value)
end

# Ticks and their labels for the x axis. A numeric axis picks round numbers, or
# its named whole numbers; a category axis puts one tick per slot and thins the
# labels to whatever fits, which is what keeps a ten-thousand-category axis from
# emitting ten thousand text elements.
function _x_ticks_labels(p::ChartPlotToGraphicsCanvas, axis, view, span_px, font, t; time::Bool = false)
    if time && !(axis isa ChartCategoryAxis)
        ticks, labels = compute_time_ticks(view.x_min, view.x_max, span_px,
                                           label -> first(compute_text_extent(p.measure, label, font)) + t.padding)
        (ticks, _axis_shows_labels(axis) ? labels : String[])
    elseif axis isa ChartCategoryAxis
        cats = axis.categories
        n = length(cats)
        (n == 0 || !axis.show_labels) && return (Float64[], String[])
        widest = maximum((first(compute_text_extent(p.measure, String(c), font)) for c in cats); init=0)
        k = label_step(n, span_px, widest + t.padding)
        idx = [i for i in 1:k:n if view.x_min <= i <= view.x_max]
        (Float64.(idx), String[String(cats[i]) for i in idx])
    elseif _has_axis_names(axis)
        widest = maximum((first(compute_text_extent(p.measure, string(name), font)) for name in axis.names); init=0)
        ticks, labels = _compute_named_ticks(axis.names, view.x_min, view.x_max, span_px, widest + t.padding)
        (ticks, axis.show_labels ? labels : String[])
    else
        ticks = _axis_ticks(axis, view.x_min, view.x_max, span_px, t.tick_spacing)
        step = _tick_step(ticks)
        (ticks, _axis_shows_labels(axis) ? [format_tick(tick, step) for tick in ticks] : String[])
    end
end

# Which series a reference points into, or 0. Used for both the veil of the light and
# the selection highlight; a `ChartPlot`-rooted reference (what the reader
# produces) and a `Chart`-rooted one (what the document holds) both resolve.
function _reference_series_index(chart::Chart, reference)
    reference === nothing && return 0
    n = length(chart.series)
    @reference_case reference begin
        ::ChartPlot.chart.series[i].rest... => (1 <= i <= n ? i : 0)
        ::Chart.series[i].rest... => (1 <= i <= n ? i : 0)
        __ => 0
    end
end

# ── Legend ───────────────────────────────────────────────────────────────

_series_label(s) = hasproperty(s, :label) ? String(s.label) : ""

"""
    _legend_items(chart, t, samples) -> Vector{Tuple{Int,String,Any,Bool}}

What the legend lists, as `(series_index, label, swatch_color, shown)`.

The legend lists every series of the chart in the order of the series list, also
a hidden one. The entry of a hidden series has `shown = false`, and the legend
draws it faded in its place: a click on it shows the series again, and no entry
moves when a click hides or shows a series.

A line, scatter, bar or histogram series is one entry in its own colour. A pie
series is an entry for each slice, in the colour of the slice. A strip
is a *band* of colours, so a colour of its own would stand for nothing on the
chart: it takes a neutral swatch, and its colours are listed separately as the
states they actually mean. Strips sharing a state table share those entries.

The series come first and the states after them, rather than each strip's states
following it: sharing means a second strip on the same table lists none of its
own, and interleaved that reads as though the states belonged to the first strip
alone. Grouped, the first block is what is drawn and the second is what the
colours mean.

An entry that explains a colour, a state of a strip or a shade of a matrix, is
shown while a shown series draws that colour. Two strips share the entries of
their states, so such an entry fades only when both strips are hidden.

A zero index is an entry that names no series, which is what keeps a state entry
inert without the reader knowing about states: zero already reads as "inside the
legend but on nothing", so such an entry neither toggles nor hovers.

A hidden function series computes no samples, so its entry shows its label with
no reason after it. A line or scatter series whose x holds dates on a chart whose axis
shows numbers, or numbers on a chart whose axis shows dates, does not draw, and its
entry gives the reason after the label.
"""
function _legend_items(chart::Chart, t, samples = Dict{Int,Any}())
    cycle = _get_color_cycle(chart.style, t)
    items = Tuple{Int,String,Any,Bool}[]
    states = Tuple{Int,String,Any,Bool}[]
    axis_kind = _find_x_kind(_visible_series(chart))
    for (index, s) in _chart_series(chart)
        shown = s.visible
        if s isa ChartStripSeries
            push!(items, (index, _series_label(s), t.strip_swatch, shown))
            for code in 1:length(s.states)
                label = strip_state_name(s, code)
                color = strip_state_color(s, code, cycle)
                k = findfirst(it -> it[2] == label && it[3] == color, states)
                if k === nothing
                    push!(states, (0, label, color, shown))
                elseif shown
                    states[k] = (0, label, color, true)
                end
            end
        elseif s isa ChartMatrixSeries
            # A matrix names the values of its lightest and of its darkest shade.
            color = get_series_color(s.color, index, cycle)
            push!(items, (index, _series_label(s), color, shown))
            range = _compute_matrix_range(s)
            if range !== nothing
                push!(states, (0, format_tick(range[1]), _get_matrix_shade(color, 1), shown))
                range[2] > range[1] &&
                    push!(states, (0, format_tick(range[2]), _get_matrix_shade(color, _MATRIX_LEVELS), shown))
            end
        elseif s isa ChartPieSeries
            # A pie is one colour for each slice: an entry for each, under its series.
            for (k, category) in enumerate(s.categories)
                own = (s.colors === nothing || k > length(s.colors)) ? nothing : s.colors[k]
                push!(items, (index, string(category), get_series_color(own, k, cycle), shown))
            end
        elseif s isa ChartFunctionSeries
            # A function series that draws no line says why after its label.
            reason = haskey(samples, index) ? samples[index].reason : nothing
            label = reason === nothing ? _series_label(s) : _series_label(s) * ": " * reason
            push!(items, (index, label, get_series_color(s.color, index, cycle), shown))
        else
            # A line or scatter series that the axis can not show says why after its label.
            reason = _get_series_x_fault(s, axis_kind)
            label = reason === nothing ? _series_label(s) : _series_label(s) * ": " * reason
            push!(items, (index, label, get_series_color(s.color, index, cycle), shown))
        end
    end
    append!(items, states)
end

# The legend's items and the box that holds them, before it is positioned, in
# series order unless the legend asks for a dictionary sort. `font` is the
# legend's own font, which may differ from the axis font the frame draws with.
# The rows of strips or of a matrix fill a plot (`filled`), so an inside legend
# of such a plot goes below it.
function _legend_plan(p::ChartPlotToGraphicsCanvas, chart::Chart,
                      font::StyleFont, w::Int, h::Int, t, samples = Dict{Int,Any}(); filled::Bool = false)
    legend = chart.legend
    legend isa ChartLegend || return nothing
    legend.visible || return nothing
    items = _legend_items(chart, t, samples)
    isempty(items) && return nothing
    legend.sort && sort!(items; by = it -> it[2])

    position = filled && legend.position === :inside ? :below : legend.position
    sizes = Tuple{Int,Int}[_get_text_size(p.measure, it[2], font) for it in items]
    horizontal = position in (:above, :below) ||
                 (position === :inside && legend.anchor in (:north, :south))
    area_w = horizontal ? w - 2 * t.padding : w ÷ 3
    area_h = horizontal ? h ÷ 3 : h - 2 * t.padding
    box = compute_legend_layout(sizes; horizontal, area_w, area_h, swatch=t.swatch,
                                gap=t.legend_gap, line_gap=t.legend_line_gap, pad=t.legend_padding)
    (; position, anchor = legend.anchor, border = legend.border,
       font, items, sizes, box, box_w = box.box_w, box_h = box.box_h,
       gap = t.legend_gap, x = 0, y = 0)
end

# Put the box where `position` and `anchor` say. An outside legend is anchored
# within the strip already reserved for it; an inside one within the plot
# rectangle itself. A legend below starts under the ticks and the labels of the x
# axis, which take `axis_h` under the plot.
function _place_legend(plan, plot_x, plot_y, plot_w, plot_h, w, h, top, bottom, left, right, t, axis_h)
    plan === nothing && return nothing
    bw, bh = plan.box_w, plan.box_h
    pad = t.padding
    if plan.position === :inside
        dx, dy = get_anchor_offset(plan.anchor, plot_w - 2 * pad, plot_h - 2 * pad, bw, bh)
        x, y = plot_x + pad + dx, plot_y + pad + dy
    elseif plan.position === :above
        dx, _ = get_anchor_offset(plan.anchor, plot_w, bh, bw, bh)
        x, y = plot_x + dx, top - bh - pad
    elseif plan.position === :below
        dx, _ = get_anchor_offset(plan.anchor, plot_w, bh, bw, bh)
        x, y = plot_x + dx, h - bottom + axis_h + pad
    elseif plan.position === :left
        _, dy = get_anchor_offset(plan.anchor, bw, plot_h, bw, bh)
        x, y = pad, plot_y + dy
    else
        _, dy = get_anchor_offset(plan.anchor, bw, plot_h, bw, bh)
        x, y = w - right + pad, plot_y + dy
    end
    merge(plan, (; x, y))
end

"""
    get_legend_item_rects(legend, pad=6) -> Vector{Tuple{Int,Int,Int,Int,Int}}

Each drawn legend item as `(series_index, x, y, w, h)` in canvas coordinates —
what the printer draws into and what the reader hit-tests against, so the two
can never disagree about where an item is. `pad` is the legend's own padding,
the theme's `legend_padding`.
"""
function get_legend_item_rects(plan, pad::Integer = get_theme_value(ChartTheme, :legend_padding))
    out = Tuple{Int,Int,Int,Int,Int}[]
    plan === nothing && return out
    box = plan.box
    for k in 1:min(box.shown, length(plan.items))
        col = (k - 1) ÷ box.rows
        row = (k - 1) % box.rows
        x = plan.x + pad + col * (box.col_w + plan.gap)
        y = plan.y + pad + row * box.row_h
        push!(out, (plan.items[k][1], x, y, box.col_w, box.row_h))
    end
    out
end

function _legend_elements!(out, g, drawn)
    plan = g.legend
    plan === nothing && return out
    style = g.style
    t = g.theme_values
    text_color = _or(style.title_color, t.text_color)
    label_color = _or(style.title_color, t.legend_color)
    box = plan.box

    # Opaque, because a bordered rect paints the border colour underneath its
    # fill: a translucent legend background would take on the border's colour.
    push!(out, GraphicsRect(plan.x, plan.y, plan.box_w, plan.box_h;
                            color = t.plot_background, radius = t.radius,
                            border_width = plan.border ? t.border_width : 0,
                            border_color = plan.border ? t.axis : nothing))

    rects = get_legend_item_rects(plan, t.legend_padding)
    for (k, (index, x, y, item_w, row_h)) in enumerate(rects)
        _, label, color, shown = plan.items[k]
        cy = y + row_h ÷ 2
        # The entry of a hidden series is faded in its place, so a click on it
        # shows the series again.
        faded = !shown
        # The legend is where a selected or lit series is called out: it is
        # the one place every series has a fixed, findable spot. An entry that
        # names no series has nothing to call out.
        if index != 0
            inset = t.highlight_inset
            if index == g.selected_index
                push!(out, GraphicsRect(x - inset, y, item_w + 2inset, row_h; color = t.selected_fill, radius = t.radius))
            elseif index == g.lit_index
                push!(out, GraphicsRect(x - inset, y, item_w + 2inset, row_h; color = t.hover_fill, radius = t.radius))
            end
        end
        push!(out, GraphicsRect(x, cy - 4, t.swatch, 8; color = _faded(color, faded, t.hidden_alpha),
                                radius = t.swatch_radius))
        # `plan.font` is `legend_font`, the font `g.measure_legend_label` is bound to.
        line = g.measure_legend_label(label)
        th = line.height
        push!(out, GraphicsText(label, x + t.swatch + t.legend_gap, cy - th ÷ 2 + line.text_y;
                                font = plan.font, measure = g.measure, color = _faded(label_color, faded, t.hidden_alpha)))
        # The label of a series is its field `label`; the slices of a pie, the
        # states of a strip and the reason of a function series are other texts.
        if index != 0
            s = g.chart.series[index]
            s isa ChartPieSeries || label != _series_label(s) ||
                _record_chart_text!(drawn, out, FieldReferenceStep("series"), ElementReferenceStep(index),
                                    FieldReferenceStep("label"))
        end
    end

    # Whatever did not fit is accounted for rather than silently dropped.
    if box.truncated
        hidden = length(plan.items) - box.shown
        col = box.shown ÷ box.rows
        row = box.shown % box.rows
        x = plan.x + t.legend_padding + col * (box.col_w + t.legend_gap)
        y = plan.y + t.legend_padding + row * box.row_h
        line = g.measure_legend_label("… and $hidden more")
        push!(out, GraphicsText("… and $hidden more", x, y + line.text_y;
                                font = plan.font, measure = g.measure, color = text_color))
    end
    out
end

# The whole frame in one pass: ranges, then ticks, then the margins the measured
# tick labels imply, then the plot rectangle and the two scales.
function _layout(p::ChartPlotToGraphicsCanvas, plot::ChartPlot, w::Int, h::Int, t)
    chart = plot.chart
    chart isa Chart || return nothing
    style = chart.style
    title_font = _or(style.title_font, t.title_font)
    axis_font = _or(style.axis_font, t.axis_font)
    axis_title_font = _or(style.axis_font, t.axis_title_font)
    legend_font = _or(style.legend_font, t.legend_font)

    view = resolve_view(plot)
    x_axis, y_axis = chart.x_axis, chart.y_axis
    series = _visible_series(chart)
    # The functions are called here, once for each window of the plot.
    function_samples = _compute_function_series_samples(series, view)

    title = chart.title
    if isempty(title)
        title_h = 0
        title_text_y = 0
    else
        title_line = compute_line_box(p.measure, title, title_font)
        title_h = title_line.height + t.padding ÷ 2
        title_text_y = title_line.text_y
    end

    y_title = _axis_shows_title(y_axis) ? _axis_title(y_axis) : ""
    if isempty(y_title)
        y_title_h = 0
        y_title_text_y = 0
    else
        y_title_line = compute_line_box(p.measure, y_title, axis_title_font)
        y_title_h = y_title_line.height + t.axis_title_gap
        y_title_text_y = y_title_line.text_y
    end
    x_title = _axis_shows_title(x_axis) ? _axis_title(x_axis) : ""
    if isempty(x_title)
        x_title_h = 0
        x_title_text_y = 0
    else
        x_title_line = compute_line_box(p.measure, x_title, axis_title_font)
        x_title_h = x_title_line.height + t.axis_title_gap
        x_title_text_y = x_title_line.text_y
    end

    # Provisional plot extent, used only to pick a tick density. The ticks then
    # decide the real margins, and those give the final extent.
    prov_w = max(w - 2 * t.padding - 60, 40)
    prov_h = max(h - 2 * t.padding - title_h - y_title_h - x_title_h - 24, 40)

    # Row-label mode: when the chart is nothing but strips, the y axis is the
    # list of strips, so it carries their labels instead of numbers. Any other
    # series visible — or none at all — and the numeric path runs untouched.
    strip_rows, strip_count = _strip_rows(series, chart)
    strip_only = strip_count >= 1 && all(s -> s isa ChartStripSeries, (s for (_, s) in series))
    # The same mode for a chart of a matrix: the y axis names its rows.
    matrix = get_chart_axis_family(x_axis) === :category ? _find_shown_matrix(series) : nothing
    matrix_only = _is_matrix_chart(chart, series)

    if strip_only
        yticks = Float64[Float64(strip_rows[i]) for (i, _) in series]
        ylabels = _axis_shows_labels(y_axis) ? [_series_label(s) for (_, s) in series] : String[]
    elseif matrix_only
        yticks, ylabels = _compute_matrix_row_ticks(p, matrix[2], view, prov_h, axis_font, y_axis)
    elseif _has_axis_names(y_axis)
        label_height = compute_line_box(p.measure, "0", axis_font).height
        yticks, ylabels = _compute_named_ticks(y_axis.names, view.y_min, view.y_max, prov_h, label_height + 2)
        y_axis.show_labels || (ylabels = String[])
    else
        yticks = _axis_ticks(y_axis, view.y_min, view.y_max, prov_h, t.tick_spacing)
        ylabels = _axis_shows_labels(y_axis) ?
            [format_tick(tick, _tick_step(yticks)) for tick in yticks] : String[]
    end
    x_time = _find_x_kind(series) === :time
    xticks, xlabels = _x_ticks_labels(p, x_axis, view, prov_w, axis_font, t; time = x_time)
    # A chart of pie series has no axes: no ticks and no labels.
    pie = _is_pie_chart(series)
    if pie
        yticks, ylabels = Float64[], String[]
        xticks, xlabels = empty(xticks), String[]
    end

    # Measure each label once, here, and carry the boxes forward — the frame
    # needs them again when it places the text.
    ysizes = LineBox[compute_line_box(p.measure, l, axis_font) for l in ylabels]
    xsizes = LineBox[compute_line_box(p.measure, l, axis_font) for l in xlabels]
    label_h = compute_line_box(p.measure, "0", axis_font).height
    ylabel_w = isempty(ysizes) ? 0 : maximum(sz.width for sz in ysizes)
    xlabel_last_w = isempty(xsizes) ? 0 : last(xsizes).width

    left = t.padding + ylabel_w + (isempty(ylabels) ? 0 : t.label_gap) + t.tick_length
    right = t.padding + xlabel_last_w ÷ 2
    top = t.padding + title_h + y_title_h
    bottom = t.padding + x_title_h + (isempty(xlabels) ? 0 : label_h + t.label_gap) + t.tick_length

    # An outside legend reserves a strip, shrinking the plot; an inside one
    # overlays it and takes nothing.
    legend = _legend_plan(p, chart, legend_font, w, h, t, function_samples; filled = strip_only || matrix_only)
    if legend !== nothing && legend.position !== :inside
        legend.position === :above && (top += legend.box_h + t.padding)
        legend.position === :below && (bottom += legend.box_h + t.padding)
        legend.position === :left && (left += legend.box_w + t.padding)
        legend.position === :right && (right += legend.box_w + t.padding)
    end

    plot_x = left
    plot_y = top
    plot_w = max(w - left - right, 20)
    plot_h = max(h - top - bottom, 20)
    # The labels of the x axis were thinned for a provisional width; long labels of
    # the y axis or a legend at a side can leave the plot narrower, so they are
    # thinned again for the width that the plot has.
    if !pie && plot_w < prov_w
        xticks, xlabels = _x_ticks_labels(p, x_axis, view, plot_w, axis_font, t; time = x_time)
        xsizes = LineBox[compute_line_box(p.measure, l, axis_font) for l in xlabels]
    end
    axis_h = t.tick_length + (isempty(xlabels) ? 0 : label_h + t.label_gap)
    legend = _place_legend(legend, plot_x, plot_y, plot_w, plot_h, w, h, top, bottom, left, right, t, axis_h)

    xlog = x_axis isa ChartAxis && x_axis.log && !x_time
    x_time_form = x_time ? get_time_form(_tick_step(xticks) > 0 ? _tick_step(xticks) : view.x_max - view.x_min) : :none
    ylog = y_axis isa ChartAxis && y_axis.log
    xs = AxisScale(view.x_min, view.x_max, plot_x, plot_x + plot_w; log=xlog)
    ys = AxisScale(view.y_min, view.y_max, plot_y + plot_h, plot_y; log=ylog)

    # A selection in a text that a field holds shows as the band or the caret of
    # that text, so no part and no series lights for it.
    in_text = _is_chart_text_path(chart.selection)
    selected_index = in_text ? 0 : _reference_series_index(chart, chart.selection)
    selected_part = in_text ? 0 : get_chart_part_index(chart, chart.selection)
    whole_selected = chart.selection isa EmptyReference

    measure_label = label -> compute_line_box(p.measure, label, axis_font)
    # The legend draws with its own font, which may differ from the axis font
    # `measure_label` is bound to.
    measure_legend_label = label -> compute_line_box(p.measure, label, legend_font)
    # Decimated series geometry is wanted by the printer once per repaint and by
    # the reader on every pointer move, so it is memoized here — inside the
    # layout, which already dies and is rebuilt whenever the data, the window or
    # the size changes.
    point_cache = Dict{Int,Vector{Tuple{Int,Int}}}()
    # Strip spans, computed here rather than on demand: see `_strip_spans`.
    strip_spans = Dict{Int,Vector{Tuple{Int,Int,Int}}}(
        i => _compute_strip_spans(xs, view, s)
        for (i, s) in series if s isa ChartStripSeries && haskey(strip_rows, i))
    # The cells of the matrix, computed here for the reason of the strip spans.
    matrix_shape = matrix === nothing ? nothing :
        _compute_matrix_shape(p, xs, ys, view, chart, matrix[2], style, axis_font)

    (; w, h, chart, style, theme_values = t, view, series, legend, x_time_form,
       selected_index, selected_part, whole_selected,
       measure = p.measure, measure_label, measure_legend_label,
       plot_x, plot_y, plot_w, plot_h, xs, ys,
       point_cache, function_samples, strip_spans, strip_rows, strip_count, strip_only, pie,
       matrix, matrix_only, matrix_shape,
       xticks, yticks, xlabels, ylabels, xsizes, ysizes, label_h,
       title, title_font, axis_font, axis_title_font, legend_font, title_h, title_text_y,
       x_title, y_title, x_title_h, y_title_h, x_title_text_y, y_title_text_y)
end

# ── Pie ──────────────────────────────────────────────────────────────────

# Whether the visible `series` of a chart are pies: such a chart has no axes and no
# window.
_is_pie_chart(series) = !isempty(series) && all(s -> s isa ChartPieSeries, (s for (_, s) in series))

# The slices of the first visible pie series, in the coordinates of the plot: an
# arc as wide as its radius for each slice, from the top, clockwise, in the
# colour of the slice. An arc keeps its angles exact and a backend draws it on the
# circle, so the pie stays round at any scale of the display. A slice of no
# positive, finite value is not drawn.
function _pie_elements!(out, g)
    isempty(g.series) && return out
    _, s = first(g.series)
    values = Float64[(v isa Real && isfinite(v) && v > 0) ? Float64(v) : 0.0 for v in s.values]
    total = sum(values; init = 0.0)
    total > 0 || return out
    cx, cy = round(Int, g.plot_w / 2), round(Int, g.plot_h / 2)
    radius = max(1, floor(Int, min(g.plot_w, g.plot_h) / 2) - 2)
    cycle = _get_color_cycle(g.style, g.theme_values)
    start = 0.0
    for (k, value) in enumerate(values)
        value > 0 || continue
        sweep = 360 * value / total
        own = (s.colors === nothing || k > length(s.colors)) ? nothing : s.colors[k]
        push!(out, GraphicsArc(cx, cy, radius; width = radius, start_angle = start, sweep_angle = sweep,
                               color = get_series_color(own, k, cycle)))
        start += sweep
    end
    out
end

# ── Frame elements ───────────────────────────────────────────────────────

function _frame_elements!(out, g, drawn)
    style = g.style
    t = g.theme_values
    grid_color = _or(style.grid_color, t.grid)
    text_color = _or(style.title_color, t.text_color)
    px, py, pw, ph = g.plot_x, g.plot_y, g.plot_w, g.plot_h

    push!(out, GraphicsRect(0, 0, g.w, g.h; color = _or(style.background, t.background)))
    push!(out, GraphicsRect(px, py, pw, ph; color = _or(style.plot_background, t.plot_background)))

    chart = g.chart
    grid_x = _axis_grid(chart.x_axis)
    grid_y = _axis_grid(chart.y_axis)

    # In row-label mode the y ticks name the strips rather than measuring
    # anything, so a gridline through each would just underline the bands.
    if grid_y !== :none && !g.strip_only && !g.matrix_only
        for tick in g.yticks
            y = round(Int, to_pixel(g.ys, tick))
            (py <= y <= py + ph) || continue
            push!(out, GraphicsLine(px, y, px + pw, y; color = grid_color, dash=t.grid_dash))
        end
    end
    if grid_x !== :none
        for tick in g.xticks
            x = round(Int, to_pixel(g.xs, tick))
            (px <= x <= px + pw) || continue
            push!(out, GraphicsLine(x, py, x, py + ph; color = grid_color, dash=t.grid_dash))
        end
    end

    # The two axis lines, drawn over the grid. A pie has none.
    if !g.pie
        push!(out, GraphicsLine(px, py + ph, px + pw, py + ph; color = t.axis))
        push!(out, GraphicsLine(px, py, px, py + ph; color = t.axis))
    end

    # Tick marks and their labels.
    for i in eachindex(g.ylabels)
        y = round(Int, to_pixel(g.ys, g.yticks[i]))
        (py - 1 <= y <= py + ph + 1) || continue
        push!(out, GraphicsLine(px - t.tick_length, y, px, y; color = t.axis))
        line = g.ysizes[i]
        tw, th = line.width, line.height
        push!(out, GraphicsText(g.ylabels[i], px - t.tick_length - t.label_gap - tw, y - th ÷ 2 + line.text_y;
                                font = g.axis_font, measure = g.measure, color = text_color))
        # A chart of strips names each strip by the label of its series.
        g.strip_only && _record_chart_text!(drawn, out, FieldReferenceStep("series"),
                                            ElementReferenceStep(g.series[i][1]), FieldReferenceStep("label"))
    end
    for i in eachindex(g.xlabels)
        x = round(Int, to_pixel(g.xs, g.xticks[i]))
        (px - 1 <= x <= px + pw + 1) || continue
        push!(out, GraphicsLine(x, py + ph, x, py + ph + t.tick_length; color = t.axis))
        line = g.xsizes[i]
        push!(out, GraphicsText(g.xlabels[i], x - line.width ÷ 2, py + ph + t.tick_length + t.label_gap + line.text_y;
                                font = g.axis_font, measure = g.measure, color = text_color))
        # On a category axis a tick is the number of its category.
        chart.x_axis isa ChartCategoryAxis &&
            _record_chart_text!(drawn, out, FieldReferenceStep("x_axis"), FieldReferenceStep("categories"),
                                ElementReferenceStep(round(Int, g.xticks[i])))
    end

    _selection_elements!(out, g)

    if !isempty(g.title)
        push!(out, GraphicsText(g.title, px, t.padding + g.title_text_y; font = g.title_font, measure = g.measure,
                                color = _or(style.title_color, t.title_color)))
        _record_chart_text!(drawn, out, FieldReferenceStep("title"))
    end
    # No rotated text: the backends only honour the translate+scale subset of an
    # affine transform, so the y-axis title sits above the axis rather than
    # running up its side.
    if !isempty(g.y_title)
        push!(out, GraphicsText(g.y_title, px, t.padding + g.title_h + g.y_title_text_y;
                                font = g.axis_title_font, measure = g.measure, color = text_color))
        _record_chart_text!(drawn, out, FieldReferenceStep("y_axis"), FieldReferenceStep("title"))
    end
    if !isempty(g.x_title)
        push!(out, GraphicsText(g.x_title, px + pw ÷ 2, g.h - t.padding - g.x_title_h + 2 + g.x_title_text_y;
                                font = g.axis_title_font, measure = g.measure, color = text_color))
        _record_chart_text!(drawn, out, FieldReferenceStep("x_axis"), FieldReferenceStep("title"))
    end
    out
end

# ── The texts that a field holds ─────────────────────────────────────────
#
# The title, the title of an axis, the name of a category, and the label of a
# series in the legend or beside its strip are texts of fields of the chart. The
# element pass records the line of each (`DrawnTextLine`), with its part from the
# plot, such as `.chart.x_axis.title`. So an Alt+click puts the caret at a
# character there, an Alt+double click selects the text as a whole, a move names
# the text, and a key moves the caret, read-only, as in the text of a label. The
# labels of the ticks and the other texts that the chart computes have no field,
# so no line is recorded for them.

# Record the text that the pass drew last, `out[end]`, as the line of the part of
# the chart at the field steps `steps`.
_record_chart_text!(drawn, out, steps::ReferenceStep...) =
    push!(drawn, DrawnTextLine(out[end], extend_reference(EmptyReference(), FieldReferenceStep("chart"), steps...), 0))

# Whether `reference`, a path from the chart, goes into one of those texts.
function _is_chart_text_path(reference)
    reference isa ConcreteReference || return false
    steps = get_reference_steps(strip_reference_types(reference))
    head = steps[1]
    head == FieldReferenceStep("title") && return true
    if head == FieldReferenceStep("x_axis") || head == FieldReferenceStep("y_axis")
        length(steps) >= 2 || return false
        steps[2] == FieldReferenceStep("title") && return true
        return steps[2] == FieldReferenceStep("categories") && length(steps) >= 3
    end
    head == FieldReferenceStep("series") && length(steps) >= 3 && steps[3] == FieldReferenceStep("label")
end

# The part of the frame that the text of `caret`, a caret from the plot in one of
# those texts, belongs to: `:title`, `:x_axis` or `:y_axis`, or `nothing` for the
# label of a series, which its legend item or its strip reads.
function _find_chart_text_part(caret)
    steps = get_reference_steps(strip_reference_types(caret))
    length(steps) >= 2 || return nothing
    field = steps[2]
    field == FieldReferenceStep("title") ? :title :
    field == FieldReferenceStep("x_axis") ? :x_axis :
    field == FieldReferenceStep("y_axis") ? :y_axis : nothing
end

# What a selection looks like. Every part of a chart is a document that can be
# selected, so every part has a region the projection can call out — the title's
# line, either axis' label strip, the legend's box, a series' legend row — and
# the whole chart gets a frame of its own.
function _selection_elements!(out, g)
    px, py, pw, ph = g.plot_x, g.plot_y, g.plot_w, g.plot_h
    t = g.theme_values
    if g.whole_selected
        _outline!(out, 1, 1, g.w - 2, g.h - 2, t.selected_edge, t.selected_width)
        return out
    end
    part = g.selected_part
    if part == 1 && !isempty(g.title)
        line = g.measure_label(g.title)
        tw, th = line.width, line.height
        inset, margin = t.highlight_inset, t.title_highlight_margin
        push!(out, GraphicsRect(px - inset, t.padding - margin, tw + 2inset, g.title_h + 2margin;
                                color = t.selected_fill, radius = t.radius))
    elseif part == 2
        push!(out, GraphicsRect(px, py + ph + t.tick_length, pw, g.h - (py + ph + t.tick_length) - t.padding ÷ 2;
                                color = t.selected_fill, radius = t.radius))
    elseif part == 3
        push!(out, GraphicsRect(t.padding ÷ 2, py, px - t.tick_length - t.padding ÷ 2, ph;
                                color = t.selected_fill, radius = t.radius))
    elseif part == 4 && g.legend !== nothing
        plan = g.legend
        inset = t.highlight_inset
        _outline!(out, plan.x - inset, plan.y - inset, plan.box_w + 2inset, plan.box_h + 2inset,
                 t.selected_edge, t.selected_width)
    end
    out
end

# An outline drawn as its four edges. A rect with a border paints the border
# colour across the whole shape and insets the fill on top, so it cannot express
# "outline only" over content that has to stay visible.
function _outline!(out, x::Integer, y::Integer, w::Integer, h::Integer, color::StyleColor, width::Integer)
    push!(out, GraphicsLine(x, y, x + w, y; color, width))
    push!(out, GraphicsLine(x, y + h, x + w, y + h; color, width))
    push!(out, GraphicsLine(x, y, x, y + h; color, width))
    push!(out, GraphicsLine(x + w, y, x + w, y + h; color, width))
    out
end

# ── Series elements ──────────────────────────────────────────────────────

# A line style as the primitive's (on, off) pixel pattern. `:dashdot` would need
# a four-element pattern, which the primitive does not carry, so it is not among
# the styles offered; anything unrecognised draws solid.
_dash_pattern(style::Symbol, t) =
    style === :dotted ? t.dotted_line_dash :
    style === :dashed ? t.dashed_line_dash : nothing

# Marker shapes. The straight-edged ones are filled polygons; the rest are the
# primitives whose shape they already are.
function _marker!(out, shape::Symbol, x::Int, y::Int, size::Int, color::StyleColor)
    r = max(size ÷ 2, 1)
    polygon = build_marker_polygon(shape, x, y, r)
    if polygon !== nothing
        push!(out, GraphicsPolygon(polygon; color))
    elseif shape === :circle
        push!(out, GraphicsCircle(x, y, r; color))
    elseif shape === :dot
        push!(out, GraphicsCircle(x, y, max(r ÷ 2, 1); color))
    elseif shape === :square
        push!(out, GraphicsRect(x - r, y - r, 2r, 2r; color))
    elseif shape === :plus
        push!(out, GraphicsLine(x - r, y, x + r, y; color))
        push!(out, GraphicsLine(x, y - r, x, y + r; color))
    elseif shape === :cross
        push!(out, GraphicsLine(x - r, y - r, x + r, y + r; color))
        push!(out, GraphicsLine(x - r, y + r, x + r, y - r; color))
    elseif shape === :hline
        push!(out, GraphicsLine(x - r, y, x + r, y; color))
    elseif shape === :vline
        push!(out, GraphicsLine(x, y - r, x, y + r; color))
    end
    out
end

# Pixel points for a line series over the visible window, already decimated and
# translated into the viewport's local frame.
function _line_points(g, s::ChartLineSeries)
    x, y = get_series_x(s), s.y
    (length(x) == 0 || length(y) == 0) && return Tuple{Int,Int}[]
    i0, i1 = get_visible_range(x, g.view.x_min, g.view.x_max; sorted=s.sorted)
    pts = decimate_minmax(x, y; xs=g.xs, ys=g.ys, i0, i1)
    ox, oy = g.plot_x, g.plot_y
    [(px - ox, py - oy) for (px, py) in pts]
end

function _line_elements!(out, g, index::Int, s::ChartLineSeries)
    style = g.style
    t = g.theme_values
    color = _draw_color(g, index, s.color)
    pts = _series_points(g, index, s)
    isempty(pts) && return out
    # A band lies under the line, and a whisker over it.
    s.interval_style === :band && _interval_band!(out, g, s, color)

    if s.draw_style === :pins
        baseline = round(Int, to_pixel(g.ys, 0.0)) - g.plot_y
        for (x, ytop, ybot) in build_pins_segments(pts, baseline)
            push!(out, GraphicsLine(x, ytop, x, ybot; color, width=max(s.line_width, 1),
                                    dash=_dash_pattern(s.line_style, t)))
        end
    elseif s.draw_style !== :none
        shaped = s.draw_style === :linear ? pts : step_points(pts, s.draw_style)
        length(shaped) >= 2 &&
            push!(out, GraphicsPolyline(shaped; color, width=max(s.line_width, 1),
                                        dash=_dash_pattern(s.line_style, t)))
    end

    s.interval_style === :whisker && _interval_whiskers!(out, g, s, color)
    shape = get_series_symbol(s.symbol, index, style.symbol_cycle)
    # Markers only while they still read as individual points; past that they
    # merge into a smear and the line already carries the shape. A series that
    # draws no line has nothing but its markers, so it draws them all; the
    # decimation bounds them by the width of the plot.
    if shape !== :none && (s.draw_style === :none || length(pts) <= style.marker_limit)
        for (x, y) in pts
            _marker!(out, shape, x, y, s.symbol_size, color)
        end
    end
    out
end

# ── Function ─────────────────────────────────────────────────────────────

# Pixel points of a function series: its samples, in the local frame of the plot.
# A value far off the window is clamped, so a pixel stays an integer.
function _compute_function_points(g, index::Int, s::ChartFunctionSeries)
    samples = get(g.function_samples, index, nothing)
    samples === nothing && return Tuple{Int,Int}[]
    ox, oy = g.plot_x, g.plot_y
    pixel(scale, value) = round(Int, clamp(to_pixel(scale, value), -1e6, 1e6))
    Tuple{Int,Int}[(pixel(g.xs, x) - ox, pixel(g.ys, y) - oy) for (x, y) in zip(samples.x, samples.y)]
end

function _function_elements!(out, g, index::Int, s::ChartFunctionSeries)
    pts = _series_points(g, index, s)
    length(pts) >= 2 || return out
    push!(out, GraphicsPolyline(pts; color = _draw_color(g, index, s.color), width = max(s.line_width, 1),
                                dash = _dash_pattern(s.line_style, g.theme_values)))
    out
end

# ── Scatter ──────────────────────────────────────────────────────────────

# Two ways to draw a cloud, chosen by how crowded it is. Below the fold
# threshold each point gets a marker, deduplicated per pixel so overlapping
# samples do not each cost an element. Above it the individual points stopped
# being distinguishable anyway, so the cloud folds into a density grid: one
# shaded cell per occupied bin, alpha carrying the count.
function _scatter_elements!(out, g, index::Int, s::ChartScatterSeries)
    style = g.style
    color = _draw_color(g, index, s.color)
    x = get_series_x(s)
    n = min(length(x), length(s.y))
    n == 0 && return out
    ox, oy = g.plot_x, g.plot_y

    if n > style.scatter_fold_threshold
        cell = max(style.bin_fold_px + 1, 3)
        bands = fold_scatter(x, s.y; xs=g.xs, ys=g.ys, cell_px=cell, i0=1, i1=n, levels=_DENSITY_LEVELS)
        for (px, py, bw, bh, level) in bands
            a = 0.15 + 0.85 * level / _DENSITY_LEVELS
            shade = StyleColor(color.red, color.green, color.blue, color.alpha * a)
            push!(out, GraphicsRect(px - ox, py - oy, bw, bh; color = shade))
        end
        return out
    end

    _interval_whiskers!(out, g, s, color)
    shape = get_series_symbol(s.symbol, index, style.symbol_cycle)
    shape === :none && return out
    seen = Set{Tuple{Int,Int}}()
    @inbounds for i in 1:n
        xv = x[i]; yv = Float64(s.y[i])
        (isfinite(xv) && isfinite(yv)) || continue
        px = round(Int, to_pixel(g.xs, xv)) - ox
        py = round(Int, to_pixel(g.ys, yv)) - oy
        (px, py) in seen && continue
        push!(seen, (px, py))
        _marker!(out, shape, px, py, s.symbol_size, color)
    end
    out
end

# ── Intervals ────────────────────────────────────────────────────────────

# The places of the values of `s` whose interval shows: in the visible window,
# with a finite value and finite bounds.
function _interval_indices(g, s)
    (s.lower === nothing || s.upper === nothing) && return Int[]
    column = get_series_x(s)
    n = min(length(column), length(s.y), length(s.lower), length(s.upper))
    Int[i for i in 1:n
        if (x = column[i]; g.view.x_min <= x <= g.view.x_max) &&
           isfinite(Float64(s.lower[i])) && isfinite(Float64(s.upper[i]))]
end

# A whisker at each value: a vertical line between the bounds, with a cap at
# each end. Past the marker limit the whiskers would merge into a smear, so they
# do not draw.
function _interval_whiskers!(out, g, s, color)
    indices = _interval_indices(g, s)
    (isempty(indices) || length(indices) > g.style.marker_limit) && return out
    ox, oy = g.plot_x, g.plot_y
    cap = max(2, s.symbol_size ÷ 2 + 1)
    column = get_series_x(s)
    for i in indices
        px = round(Int, to_pixel(g.xs, column[i])) - ox
        top = round(Int, to_pixel(g.ys, Float64(s.upper[i]))) - oy
        bottom = round(Int, to_pixel(g.ys, Float64(s.lower[i]))) - oy
        push!(out, GraphicsLine(px, top, px, bottom; color))
        push!(out, GraphicsLine(px - cap, top, px + cap, top; color))
        push!(out, GraphicsLine(px - cap, bottom, px + cap, bottom; color))
    end
    out
end

# A band between the bounds, in the color of the series made lighter.
function _interval_band!(out, g, s, color)
    indices = _interval_indices(g, s)
    length(indices) >= 2 || return out
    ox, oy = g.plot_x, g.plot_y
    column = get_series_x(s)
    pixel(i, bound) = (round(Int, to_pixel(g.xs, column[i])) - ox,
                       round(Int, to_pixel(g.ys, Float64(bound[i]))) - oy)
    points = vcat([pixel(i, s.upper) for i in indices], [pixel(i, s.lower) for i in reverse(indices)])
    push!(out, GraphicsPolygon(points; color = StyleColor(color.red, color.green, color.blue, color.alpha * 0.25)))
    out
end

# The interval of the value of `s` that draws at the pixel `(px, py)`, or
# `nothing`: the nearest value along x that has one.
function _find_interval_at(g, s, px::Integer)
    (s isa Union{ChartLineSeries,ChartScatterSeries}) || return nothing
    indices = _interval_indices(g, s)
    isempty(indices) && return nothing
    x = to_data(g.xs, px + g.plot_x)
    column = get_series_x(s)
    nearest = argmin(i -> abs(column[i] - x), indices)
    (Float64(s.lower[nearest]), Float64(s.upper[nearest]))
end

# ── Bars ─────────────────────────────────────────────────────────────────

# Where each series' bar sits within a category slot, per placement mode:
# `:aligned` splits the slot into one sub-slot per series, `:overlap` steps them
# by half a bar so each stays partly visible, and `:infront`/`:stacked` give
# every series the full slot (they are separated by draw order and by height).
function _bar_geometry(placement::Symbol, slot_w::Float64, count::Int, j::Int)
    usable = slot_w * 0.8
    if placement === :aligned
        w = usable / max(count, 1)
        (-usable / 2 + (j - 1) * w, w)
    elseif placement === :overlap
        w = usable / (1 + (count - 1) * 0.5)
        (-usable / 2 + (j - 1) * w * 0.5, w)
    else
        (-usable / 2, usable)
    end
end

function _bar_elements!(out, g, bar_series)
    chart = g.chart
    style = g.style
    axis = chart.x_axis
    n = length(axis.categories)
    (n == 0 || isempty(bar_series)) && return out
    ox, oy = g.plot_x, g.plot_y
    baseline = to_pixel(g.ys, chart.bar_baseline) - oy
    slot_w = abs(to_pixel(g.xs, 2.0) - to_pixel(g.xs, 1.0))
    placement = chart.bar_placement
    count = length(bar_series)

    # Sub-pixel slots: the individual bars are no longer resolvable, so each
    # series collapses to an envelope over the categories that share a column.
    if slot_w < style.bin_fold_px
        for (index, s) in bar_series
            color = _draw_color(g, index, s.color)
            lefts = Int[round(Int, to_pixel(g.xs, c - 0.5)) - ox for c in 1:n]
            rights = Int[round(Int, to_pixel(g.xs, c + 0.5)) - ox for c in 1:n]
            vals = Float64[c <= length(s.values) ? Float64(s.values[c]) : 0.0 for c in 1:n]
            for (l, r, lo, hi) in fold_bins(lefts, rights, vals; min_px = style.bin_fold_px)
                ylo = to_pixel(g.ys, hi) - oy
                yhi = to_pixel(g.ys, lo) - oy
                push!(out, GraphicsRect(l, round(Int, min(ylo, yhi)), max(r - l, 1),
                                        max(round(Int, abs(yhi - ylo)), 1); color))
            end
        end
        return out
    end

    # Later series are drawn first so the earlier ones end up in front, which is
    # what makes the overlap and in-front placements read correctly.
    order = placement in (:overlap, :infront) ? reverse(1:count) : (1:count)
    stack = zeros(Float64, n)
    for j in order
        index, s = bar_series[j]
        color = _draw_color(g, index, s.color)
        dx, bw = _bar_geometry(placement, slot_w, count, j)
        for c in 1:n
            c <= length(s.values) || continue
            v = Float64(s.values[c])
            isfinite(v) || continue
            centre = to_pixel(g.xs, Float64(c)) - ox
            if placement === :stacked
                base = to_pixel(g.ys, chart.bar_baseline + stack[c]) - oy
                stack[c] += abs(v)
                top = to_pixel(g.ys, chart.bar_baseline + stack[c]) - oy
            else
                base = baseline
                top = to_pixel(g.ys, v) - oy
            end
            x = round(Int, centre + dx)
            y0, y1 = min(base, top), max(base, top)
            push!(out, GraphicsRect(x, round(Int, y0), max(round(Int, bw), 1),
                                    max(round(Int, y1 - y0), 1); color))
        end
    end

    # The reference line bars grow from, drawn over them so it stays readable.
    bl = round(Int, baseline)
    if 0 <= bl <= g.plot_h
        push!(out, GraphicsLine(0, bl, g.plot_w, bl;
                                color = _or(chart.bar_baseline_color, g.theme_values.axis)))
    end
    out
end

# ── Histograms ───────────────────────────────────────────────────────────

function _histogram_elements!(out, g, index::Int, s::ChartHistogramSeries)
    style = g.style
    t = g.theme_values
    color = _draw_color(g, index, s.color)
    edges = s.binedges
    values = _histogram_shown_values(s)
    n = min(length(values), length(edges) - 1)
    n >= 1 || return out
    ox, oy = g.plot_x, g.plot_y
    baseline = round(Int, to_pixel(g.ys, 0.0) - oy)

    lefts = Int[round(Int, to_pixel(g.xs, Float64(edges[i]))) - ox for i in 1:n]
    rights = Int[round(Int, to_pixel(g.xs, Float64(edges[i+1]))) - ox for i in 1:n]
    bars = fold_bins(lefts, rights, Float64.(values[1:n]); min_px = style.bin_fold_px)

    if s.draw === :outline
        # A silhouette instead of filled cells: several overlaid histograms stay
        # readable, which is the whole point of the outline mode.
        pts = Tuple{Int,Int}[]
        for (l, r, _, hi) in bars
            y = round(Int, to_pixel(g.ys, hi) - oy)
            push!(pts, (l, y)); push!(pts, (r, y))
        end
        if !isempty(pts)
            pushfirst!(pts, (first(bars)[1], baseline))
            push!(pts, (last(bars)[2], baseline))
            push!(out, GraphicsPolyline(pts; color, width=t.histogram_outline_width))
        end
    else
        for (l, r, lo, hi) in bars
            ytop = to_pixel(g.ys, hi) - oy
            ybot = to_pixel(g.ys, lo == hi ? 0.0 : lo) - oy
            y0, y1 = min(ytop, ybot, baseline), max(ytop, ybot, baseline)
            push!(out, GraphicsRect(l, round(Int, y0), max(r - l, 1),
                                    max(round(Int, y1 - y0), 1); color,
                                    border_width=t.border_width, border_color=t.axis))
        end
    end

    # Under/overflow cells span from the axis edge to the outermost bin, drawn
    # translucent so they read as "everything beyond here" rather than as data.
    if s.show_overflow
        faint = StyleColor(color.red, color.green, color.blue, color.alpha * t.overflow_alpha)
        if s.underflows > 0
            l = round(Int, to_pixel(g.xs, g.view.x_min)) - ox
            r = first(lefts)
            y = round(Int, to_pixel(g.ys, s.underflows) - oy)
            r > l && push!(out, GraphicsRect(l, min(y, baseline), r - l,
                                             max(abs(baseline - y), 1); color = faint))
        end
        if s.overflows > 0
            l = last(rights)
            r = round(Int, to_pixel(g.xs, g.view.x_max)) - ox
            y = round(Int, to_pixel(g.ys, s.overflows) - oy)
            r > l && push!(out, GraphicsRect(l, min(y, baseline), r - l,
                                             max(abs(baseline - y), 1); color = faint))
        end
    end
    out
end

# ── Strips ───────────────────────────────────────────────────────────────
#
# A strip draws one filled rect per run of equal values, from each sample's time
# to the next one's — a value holds until something replaces it. The band, its
# drawn right edge and the pixel spans are all computed here and used by both the
# printer and the hit-testing, so what is drawn and what is clickable cannot
# drift apart.

# Half the height of a band, in rows. Bands are placed in data coordinates so
# they scale with a y zoom like everything else.
const _STRIP_HALF = 0.4

# The band a strip occupies, in absolute pixels, or `nothing` when the series
# has no row — hidden, or not a strip at all.
function _strip_band(g, index::Int)
    center = get(g.strip_rows, index, 0)
    center == 0 && return nothing
    a = to_pixel(g.ys, center + _STRIP_HALF)
    b = to_pixel(g.ys, center - _STRIP_HALF)
    (round(Int, min(a, b)), round(Int, max(a, b)))
end

# Where the last segment stops: the trace's own end when it has one, otherwise
# the edge of the view — a state with nothing after it is still in effect.
_strip_end(s::ChartStripSeries, view) =
    s.x_end === nothing ? view.x_max : Float64(s.x_end)

"""
    _strip_spans(g, index) -> AbstractVector{Tuple{Int,Int,Int}}

The `(left, right, code)` pixel spans a strip draws over the visible window:
clipped to the window, runs of equal values coalesced, and sub-pixel runs folded
to whichever state holds them longest. Absolute pixels, bounded by the plot
width no matter how long the columns are.

Computed once in the layout rather than on demand. Walking the visible index
range is the whole column when the chart is zoomed out, and both the printer and
the overlay want the result on every repaint — which is every pointer move,
since the crosshair reads the cursor. Doing it in the layout is also what makes
the reactivity right: the layout reads the value column, so replacing that
column rebuilds the layout, where a cache filled on demand would have gone stale
behind an unchanged one. (Strips contribute no y bounds, so nothing else in the
layout reads `values`.)
"""
const _NO_SPANS = ImmutableList{Tuple{Int,Int,Int}}()

_strip_spans(g, index::Int) = get(g.strip_spans, index, _NO_SPANS)

function _compute_strip_spans(xs::AxisScale, view, s::ChartStripSeries)
    x, values = s.x, s.values
    n = min(length(x), length(values))
    n >= 1 || return Tuple{Int,Int,Int}[]
    i0, i1 = get_visible_range(x, view.x_min, view.x_max)
    i1 = min(i1, n)
    i0 > i1 && return Tuple{Int,Int,Int}[]
    runs = strip_runs(values, i0, i1)
    isempty(runs) && return Tuple{Int,Int,Int}[]
    drawn_end = _strip_end(s, view)
    lefts = Vector{Float64}(undef, length(runs))
    rights = Vector{Float64}(undef, length(runs))
    codes = Vector{Int}(undef, length(runs))
    for (k, (a, b)) in enumerate(runs)
        lefts[k] = to_pixel(xs, Float64(x[a]))
        rights[k] = b < n ? to_pixel(xs, Float64(x[b + 1])) : to_pixel(xs, drawn_end)
        codes[k] = Int(values[a])
    end
    fold_strips(lefts, rights, codes; min_px = 1)
end

# Enough contrast to read a state name against whatever colour that state took.
_strip_label_color(color::StyleColor, text_color::StyleColor, light::StyleColor) =
    (0.299 * color.red + 0.587 * color.green + 0.114 * color.blue) > 0.55 ?
    text_color : light

function _strip_elements!(out, g, index::Int, s::ChartStripSeries)
    band = _strip_band(g, index)
    band === nothing && return out
    top, bottom = band
    ox, oy = g.plot_x, g.plot_y
    height = max(bottom - top, 1)
    spans = _strip_spans(g, index)
    cycle = _get_color_cycle(g.style, g.theme_values)
    veiled = _is_veiled(g, index)
    t = g.theme_values

    for (l, r, code) in spans
        color = _faded(strip_state_color(s, code, cycle), veiled, t.veil_alpha)
        push!(out, s.draw_edges ?
            GraphicsRect(l - ox, top - oy, max(r - l, 1), height; color,
                         border_width=t.border_width, border_color=t.strip_edge) :
            GraphicsRect(l - ox, top - oy, max(r - l, 1), height; color))
    end

    # A state names itself inside its own segment when the name fits. No
    # rotation: the backends only honour the translate+scale subset of an affine
    # transform, so a name that does not fit is left out rather than turned.
    if s.show_labels
        for (l, r, code) in spans
            name = strip_state_name(s, code)
            isempty(name) && continue
            line = g.measure_label(name)
            tw, th = line.width, line.height
            (tw + 6 <= r - l && th + 2 <= height) || continue
            color = strip_state_color(s, code, cycle)
            push!(out, GraphicsText(name, l - ox + (r - l - tw) ÷ 2,
                                    top - oy + (height - th) ÷ 2 + line.text_y;
                                    font = g.axis_font, measure = g.measure,
                                    color = _strip_label_color(color, t.text_color, t.strip_contrast_text)))
        end
    end
    out
end

# ── Matrices ─────────────────────────────────────────────────────────────
#
# A matrix draws a cell for each value, in a shade of its colour. A cell narrower
# or lower than a few pixels folds with its neighbours into one block, which shows
# the greatest value of the block, so the cost of a matrix depends on the size of
# the plot and not on the size of the matrix.

# The count of the shades of a matrix. Quantized shades let neighbour blocks of
# one shade merge into one rectangle.
const _MATRIX_LEVELS = 8

# The most labels of cells that one layout measures.
const _MATRIX_LABEL_LIMIT = 2000

# The rows that the y axis names in the window of `view`, from the top: every
# `k`-th row, so that the names fit the height. Answers the ticks and the names.
function _compute_matrix_row_ticks(p::ChartPlotToGraphicsCanvas, s::ChartMatrixSeries, view,
                                   span_px, font, axis)
    count = length(s.rows)
    shown = Int[r for r in 1:count if view.y_min <= count - r + 1 <= view.y_max]
    isempty(shown) && return (Float64[], String[])
    height = compute_line_box(p.measure, "0", font).height
    k = label_step(length(shown), span_px, height + 2)
    rows = shown[1:k:end]
    ticks = Float64[count - r + 1 for r in rows]
    (ticks, _axis_shows_labels(axis) ? String[string(s.rows[r]) for r in rows] : String[])
end

# The groups of consecutive indices from `first` to `last` that draw as one span,
# each at least `min_px` pixels long, as `(first index, last index, lower pixel,
# upper pixel)`. `edges(i)` answers the two pixel edges of index `i`.
function _group_matrix_spans(edges, first::Int, last::Int, min_px::Int)
    groups = NTuple{4,Int}[]
    i = first
    while i <= last
        a, b = edges(i)
        lower, upper = min(a, b), max(a, b)
        j = i
        while upper - lower < min_px && j < last
            j += 1
            a, b = edges(j)
            lower, upper = min(lower, a, b), max(upper, a, b)
        end
        push!(groups, (i, j, round(Int, lower), round(Int, upper)))
        i = j + 1
    end
    groups
end

# The cell of the greatest value in the rows `ra:rb` and the columns `ca:cb`, as
# `(row, column, value)`, or `nothing` when every cell there is empty.
function _find_matrix_block_peak(s::ChartMatrixSeries, ra::Int, rb::Int, ca::Int, cb::Int)
    peak = nothing
    for row in ra:rb, column in ca:cb
        value = _find_matrix_value(s, row, column)
        value === nothing && continue
        (peak === nothing || value > peak[3]) && (peak = (row, column, value))
    end
    peak
end

"""
    _compute_matrix_shape(p, xs, ys, view, chart, series, style, font) -> NamedTuple

What a matrix draws in the window of `view`, in absolute pixels: the groups of the
rows and of the columns, the blocks as `(left, top, width, height, shade)`, the
labels that fit their cells as `(x, y, text, shade)`, the range of the values, and
whether the cells are large enough for a gap between them.
"""
function _compute_matrix_shape(p::ChartPlotToGraphicsCanvas, xs, ys, view, chart::Chart,
                               s::ChartMatrixSeries, style, font)
    columns = length(chart.x_axis.categories)
    count = length(s.rows)
    range = _compute_matrix_range(s)
    c0 = max(1, ceil(Int, view.x_min - 0.5))
    c1 = min(columns, floor(Int, view.x_max + 0.5))
    r0 = max(1, count + 1 - floor(Int, view.y_max + 0.5))
    r1 = min(count, count + 1 - ceil(Int, view.y_min - 0.5))
    min_px = max(style.bin_fold_px + 1, 3)
    column_groups = c0 <= c1 ?
        _group_matrix_spans(c -> (to_pixel(xs, c - 0.5), to_pixel(xs, c + 0.5)), c0, c1, min_px) :
        NTuple{4,Int}[]
    row_groups = r0 <= r1 ?
        _group_matrix_spans(r -> (to_pixel(ys, count - r + 1.5), to_pixel(ys, count - r + 0.5)),
                            r0, r1, min_px) :
        NTuple{4,Int}[]
    blocks = NTuple{5,Int}[]
    labels = Tuple{Int,Int,String,Int}[]
    folded = any(group -> group[1] != group[2], column_groups) ||
             any(group -> group[1] != group[2], row_groups)
    gap = !folded && !isempty(column_groups) && !isempty(row_groups) &&
          minimum(group -> group[4] - group[3], column_groups) >= 6 &&
          minimum(group -> group[4] - group[3], row_groups) >= 6
    range === nothing && return (; range, column_groups, row_groups, blocks, labels, gap)
    measured = 0
    for (ra, rb, top, bottom) in row_groups
        run = nothing
        for (ca, cb, left, right) in column_groups
            peak = _find_matrix_block_peak(s, ra, rb, ca, cb)
            if peak === nothing
                run === nothing || push!(blocks, (run[1], top, run[2] - run[1], bottom - top, run[3]))
                run = nothing
                continue
            end
            level = _get_matrix_level(peak[3], range, s.log, _MATRIX_LEVELS)
            if gap
                push!(blocks, (left, top, right - left, bottom - top, level))
            elseif run !== nothing && run[3] == level && run[2] == left
                run = (run[1], right, level)
            else
                run === nothing || push!(blocks, (run[1], top, run[2] - run[1], bottom - top, run[3]))
                run = (left, right, level)
            end
            (s.show_labels && ra == rb && ca == cb && measured < _MATRIX_LABEL_LIMIT) || continue
            text = _get_matrix_label(s, ra, ca)
            isempty(text) && continue
            measured += 1
            line = compute_line_box(p.measure, text, font)
            (line.width + 4 <= right - left && line.height + 2 <= bottom - top) || continue
            push!(labels, (left + (right - left - line.width) ÷ 2,
                           top + (bottom - top - line.height) ÷ 2 + line.text_y, text, level))
        end
        run === nothing || push!(blocks, (run[1], top, run[2] - run[1], bottom - top, run[3]))
    end
    (; range, column_groups, row_groups, blocks, labels, gap)
end

# The colour of the shade `level`: the colour of the series, more opaque for a
# greater value, as the folded cloud of a scatter series shades its density.
_get_matrix_shade(color::StyleColor, level::Integer) =
    StyleColor(color.red, color.green, color.blue, color.alpha * (0.15 + 0.85 * level / _MATRIX_LEVELS))

# The opaque colour that `color` gives over `background`.
_blend_color_over(color::StyleColor, background::StyleColor) =
    StyleColor(background.red + (color.red - background.red) * color.alpha,
               background.green + (color.green - background.green) * color.alpha,
               background.blue + (color.blue - background.blue) * color.alpha, 1.0)

function _draw_matrix_cells!(out, g)
    g.matrix === nothing && return out
    index, s = g.matrix
    shape = g.matrix_shape
    ox, oy = g.plot_x, g.plot_y
    t = g.theme_values
    color = _draw_color(g, index, s.color)
    gap = shape.gap ? 1 : 0
    for (left, top, width, height, level) in shape.blocks
        push!(out, GraphicsRect(left - ox, top - oy, max(width - gap, 1), max(height - gap, 1);
                                color = _get_matrix_shade(color, level)))
    end
    for (x, y, text, level) in shape.labels
        shown = _blend_color_over(_get_matrix_shade(color, level), t.plot_background)
        push!(out, GraphicsText(text, x - ox, y - oy; font = g.axis_font, measure = g.measure,
                                color = _strip_label_color(shown, t.text_color, t.strip_contrast_text)))
    end
    out
end

# The group of rows and the group of columns of the block under the absolute pixel
# `x`, `y`, or `nothing` when no block of the matrix is there.
function _find_matrix_block(g, x::Integer, y::Integer)
    g.matrix === nothing && return nothing
    shape = g.matrix_shape
    column = findfirst(group -> group[3] <= x < group[4], shape.column_groups)
    row = findfirst(group -> group[3] <= y < group[4], shape.row_groups)
    (column === nothing || row === nothing) && return nothing
    (shape.row_groups[row], shape.column_groups[column])
end

# The cell under the absolute pixel `x`, `y` as `(series_index, sample_index)`:
# the cell whose value the block shows. An empty block selects no cell.
function _find_matrix_sample(g, x::Integer, y::Integer)
    block = _find_matrix_block(g, x, y)
    block === nothing && return nothing
    (ra, rb, _, _), (ca, cb, _, _) = block
    index, s = g.matrix
    peak = _find_matrix_block_peak(s, ra, rb, ca, cb)
    peak === nothing ? nothing : (index, _get_matrix_sample_index(s, peak[1], peak[2]))
end

# The selected cell, outlined where it is drawn: the block that holds it.
function _outline_selected_matrix_cell!(out, g, index::Int, s::ChartMatrixSeries, k::Integer)
    (g.matrix === nothing || g.matrix[1] != index) && return out
    cell = _get_matrix_cell(s, k)
    cell === nothing && return out
    row, column = cell
    shape = g.matrix_shape
    rows = findfirst(group -> group[1] <= row <= group[2], shape.row_groups)
    columns = findfirst(group -> group[1] <= column <= group[2], shape.column_groups)
    (rows === nothing || columns === nothing) && return out
    _, _, top, bottom = shape.row_groups[rows]
    _, _, left, right = shape.column_groups[columns]
    t = g.theme_values
    _outline!(out, left - g.plot_x, top - g.plot_y, max(right - left, 1), max(bottom - top, 1),
              t.selected_edge, t.selected_width)
end

# What the pointer is over inside a matrix: the row, the column and the value of
# the cell that its block shows, and the label of the cell.
function _format_matrix_readout(g, x::Integer, y::Integer)
    block = _find_matrix_block(g, x, y)
    block === nothing && return nothing
    (ra, rb, _, _), (ca, cb, _, _) = block
    _, s = g.matrix
    peak = _find_matrix_block_peak(s, ra, rb, ca, cb)
    peak === nothing && return nothing
    row, column, value = peak
    categories = g.chart.x_axis.categories
    name = column <= length(categories) ? string(categories[column]) : string(column)
    text = string(_series_label(s), "  ", string(s.rows[row]), ", ", name, ": ", format_tick(value))
    label = _get_matrix_label(s, row, column)
    isempty(label) || (text = string(text, " (", label, ")"))
    _add_link_readout(text, find_chart_sample_link(s, _get_matrix_sample_index(s, row, column)))
end

# A readout names the link of its sample, which Ctrl and a click follow.
_add_link_readout(text::AbstractString, link) = link === nothing ? text : string(text, "  link: ", link)

# ── Overlay ──────────────────────────────────────────────────────────────
#
# What is drawn over the series inside the plot viewport: the crosshair with its
# value readout, and the rubber band while a zoom drag is in progress.

# The data point nearest the cursor, within a small halo, so the readout snaps to
# real samples instead of reporting wherever the pointer happens to be. The
# search is over already-decimated geometry, so it costs pixels, not samples.
function _snap_point(g, lx::Int, ly::Int)
    best = nothing; best_d = _HIT_TOLERANCE^2 * 4
    for (index, s) in g.series
        get_chart_series_family(s) === get_chart_axis_family(g.chart.x_axis) || continue
        for (px, py) in _hit_points(g, index, s)
            d = (px - lx)^2 + (py - ly)^2
            d <= best_d && (best_d = d; best = (index, px, py))
        end
    end
    best
end

function _overlay_elements!(out, g, plot::ChartPlot)
    t = g.theme_values
    rect = plot.drag_rect
    if rect !== nothing
        rx, ry, rw, rh = rect
        # Fill only, no border: a bordered rect is drawn as the border colour
        # with the fill inset on top of it, so a translucent fill would show the
        # border colour through the whole band rather than around it.
        push!(out, GraphicsRect(rx - g.plot_x, ry - g.plot_y, max(rw, 1), max(rh, 1);
                                color = t.band_fill))
    end

    # The selected sample, called out whether or not the pointer is near it.
    # Which callout is the series type's business, not the sample value's: a
    # histogram bin is a triple too, and rings nothing.
    sample = get_selected_sample(g.chart)
    if sample !== nothing
        series = g.chart.series[sample[1]]
        if series isa ChartStripSeries
            _selected_strip!(out, g, sample[1], series, sample[2])
        elseif series isa ChartMatrixSeries
            _outline_selected_matrix_cell!(out, g, sample[1], series, sample[2])
        else
            point = get_chart_sample(series, sample[2])
            if point isa Tuple && length(point) == 2
                sx = round(Int, to_pixel(g.xs, point[1])) - g.plot_x
                sy = round(Int, to_pixel(g.ys, point[2])) - g.plot_y
                color = get_series_color(series.color, sample[1], _get_color_cycle(g.style, g.theme_values))
                push!(out, GraphicsCircle(sx, sy, 6; color = color_transparent,
                                          border_width=t.selected_width, border_color=t.selected_edge))
                push!(out, GraphicsCircle(sx, sy, 3; color))
            end
        end
    end

    cursor = plot.cursor
    cursor === nothing && return out
    cx = round(Int, to_pixel(g.xs, cursor[1])) - g.plot_x
    cy = round(Int, to_pixel(g.ys, cursor[2])) - g.plot_y
    push!(out, GraphicsLine(cx, 0, cx, g.plot_h; color = t.crosshair, dash=t.crosshair_dash))
    push!(out, GraphicsLine(0, cy, g.plot_w, cy; color = t.crosshair, dash=t.crosshair_dash))

    snapped = _snap_point(g, cx, cy)
    text_color = _or(g.style.title_color, t.text_color)
    if snapped === nothing
        # Inside a band, the y coordinate is a row number and reading it back as
        # a value would be meaningless — the state holding there is the answer.
        strip = _strip_readout(g, cursor[1], cy + g.plot_y)
        strip === nothing && (strip = _format_matrix_readout(g, cx + g.plot_x, cy + g.plot_y))
        label = strip === nothing ?
            string(_format_axis_value(g.chart.x_axis, cursor[1]; time_form = g.x_time_form), ", ", _format_axis_value(g.chart.y_axis, cursor[2])) :
            strip
        push!(out, GraphicsText(label, cx + 6, cy - 18; font = g.axis_font, measure = g.measure, color = text_color))
        return out
    end

    index, px, py = snapped
    color = get_series_color(g.chart.series[index].color, index, _get_color_cycle(g.style, g.theme_values))
    push!(out, GraphicsCircle(px, py, 4; color, border_width=t.border_width, border_color=t.plot_background))
    label = string(_series_label(g.chart.series[index]), "  ",
                   _format_axis_value(g.chart.x_axis, to_data(g.xs, px + g.plot_x); time_form = g.x_time_form), ", ",
                   _format_axis_value(g.chart.y_axis, to_data(g.ys, py + g.plot_y)))
    # A value with an interval says it beside the value.
    interval = _find_interval_at(g, g.chart.series[index], px)
    interval === nothing ||
        (label *= string("  [", format_tick(interval[1]), ", ", format_tick(interval[2]), "]"))
    # A series with links names the link of the sample under the point.
    if hasproperty(g.chart.series[index], :links) && g.chart.series[index].links !== nothing
        hit = _sample_hit(g, px + g.plot_x, py + g.plot_y)
        hit === nothing || hit[1] != index ||
            (label = _add_link_readout(label, find_chart_sample_link(g.chart.series[index], hit[2])))
    end
    # Flip the readout to the other side of the cursor near the right edge so it
    # is never clipped away by the viewport.
    line = g.measure_label(label)
    tw, th = line.width, line.height
    lx = px + tw + 12 > g.plot_w ? px - tw - 8 : px + 8
    push!(out, GraphicsRect(lx - 4, py - th - 8, tw + 8, th + 6;
                            color = t.plot_background, radius = t.radius,
                            border_width=t.border_width, border_color=t.axis))
    push!(out, GraphicsText(label, lx, py - th - 5 + line.text_y; font = g.axis_font, measure = g.measure, color = text_color))
    out
end

# The selected segment, outlined where it is actually drawn: the span it folded
# into if it folded, and out to the drawn end if it is the last one.
# `get_chart_sample` keeps reporting the extent in the data, which does not move
# with the zoom, so the two deliberately differ.
function _selected_strip!(out, g, index::Int, s::ChartStripSeries, k::Integer)
    band = _strip_band(g, index)
    band === nothing && return out
    n = min(length(s.x), length(s.values))
    (1 <= k <= n) || return out
    left = round(Int, to_pixel(g.xs, Float64(s.x[k])))
    right = round(Int, k < n ? to_pixel(g.xs, Float64(s.x[k + 1])) :
                       to_pixel(g.xs, _strip_end(s, g.view)))
    for (sl, sr, _) in _strip_spans(g, index)
        if sl <= left < sr
            left, right = sl, sr
            break
        end
    end
    _outline!(out, left - g.plot_x, band[1] - g.plot_y,
              max(right - left, 1), max(band[2] - band[1], 1), g.theme_values.selected_edge, g.theme_values.selected_width)
end

# What the pointer is over inside a band: the strip and the state holding at
# that moment, which is what a strip is read for.
function _strip_readout(g, at::Real, y::Integer)
    for (index, s) in g.series
        s isa ChartStripSeries || continue
        band = _strip_band(g, index)
        band === nothing && continue
        (band[1] <= y <= band[2]) || continue
        k = _strip_sample_at(g, s, at)
        k === nothing && continue
        return _add_link_readout(string(_series_label(s), "  ", strip_state_name(s, s.values[k]),
                                        " @ ", format_tick(Float64(at))),
                                 find_chart_sample_link(s, k))
    end
    nothing
end

_series_elements!(out, g, index::Int, s::ChartLineSeries) = _line_elements!(out, g, index, s)
_series_elements!(out, g, index::Int, s::ChartScatterSeries) = _scatter_elements!(out, g, index, s)
_series_elements!(out, g, index::Int, s::ChartFunctionSeries) = _function_elements!(out, g, index, s)
_series_elements!(out, g, index::Int, s::ChartHistogramSeries) = _histogram_elements!(out, g, index, s)
_series_elements!(out, g, index::Int, s::ChartStripSeries) = _strip_elements!(out, g, index, s)
# Bar series are drawn as a group rather than one at a time: how wide a bar is
# and where in its slot it sits both depend on how many other bar series there
# are, so `_bar_elements!` takes the whole set.
_series_elements!(out, g, ::Int, ::Any) = out

# ── Printer ──────────────────────────────────────────────────────────────

# The extent on one axis, by the child rule: the projection's own size, cut at the
# maximum of the range, and at least its minimum. An exact range gives the chart
# its extent, a bounded one caps it, and a free one leaves it its own size.
function _get_chart_extent(minimum, maximum, natural)
    upper = maximum === nothing ? nothing : maximum[]
    lower = minimum === nothing ? nothing : minimum[]
    extent = upper === nothing ? natural : min(natural, Int(upper))
    lower === nothing ? extent : max(extent, Int(lower))
end

# The width and the height of the canvas: the extent on each axis, and never less
# than the chart can draw in. Each reads only the cells of its own axis: a grid
# finds the widths of its columns before the heights of its rows, so a width that
# read a height would close a cycle through the rows above. Reading the cells here
# registers the dependency, so a resize reflows without re-projecting.
_get_canvas_width(p::ChartPlotToGraphicsCanvas, ctx) =
    max(ctx === nothing ? p.width : Int(_get_chart_extent(ctx.minimum_width, ctx.maximum_width, p.width)),
        p.minimum_width)
_get_canvas_height(p::ChartPlotToGraphicsCanvas, ctx) =
    max(ctx === nothing ? p.height : Int(_get_chart_extent(ctx.minimum_height, ctx.maximum_height, p.height)),
        p.minimum_height)
_canvas_size(p::ChartPlotToGraphicsCanvas, ctx) = (_get_canvas_width(p, ctx), _get_canvas_height(p, ctx))

function print_document(p::ChartPlotToGraphicsCanvas, recursion, plot::ChartPlot,
                        ctx::PrinterContext)
    t = unwrap_cell(p.style)
    geometry = Cell(@computation begin
        w, h = _canvas_size(p, ctx)
        _layout(p, plot, w, h, t)
    end)
    # The buttons print while the pointer is over the chart, and a bar while the
    # chart is zoomed on its axis, through the recursion, which
    # `make_chart_projection` gives a printer of each. Each wish is a cell of its
    # own, so a move between the parts of the chart does not print them again.
    wants_toolbar = Cell(@computation _is_chart_toolbar_wanted(plot, geometry[]))
    toolbar = Cell(@computation wants_toolbar[] ?
        print_child(recursion, plot.toolbar,
                    with_free_axis(with_free_axis(make_child_context(ctx, FieldReferenceStep("toolbar")),
                                                  :x), :y)) : nothing)
    # A bar is as long as its edge of the plot area, and as thick as its printer
    # makes it. The bar under the plot stops before the bar right of it.
    wants_vertical = Cell(@computation _is_chart_scroll_bar_wanted(plot.vertical_scroll_bar, geometry[]))
    vertical_length = Cell(@computation (g = geometry[]; g === nothing ? 0 : g.plot_h))
    vertical = Cell(@computation wants_vertical[] ?
        print_child(recursion, plot.vertical_scroll_bar,
                    with_exact_size(make_child_context(ctx, FieldReferenceStep("vertical_scroll_bar"));
                                    width = nothing, height = vertical_length)) : nothing)
    wants_horizontal = Cell(@computation _is_chart_scroll_bar_wanted(plot.horizontal_scroll_bar, geometry[]))
    horizontal_length = Cell(@computation (g = geometry[]; bar = vertical[];
        g === nothing ? 0 : g.plot_w - (bar === nothing ? 0 : Int(bar.output.w))))
    horizontal = Cell(@computation wants_horizontal[] ?
        print_child(recursion, plot.horizontal_scroll_bar,
                    with_exact_size(make_child_context(ctx, FieldReferenceStep("horizontal_scroll_bar"));
                                    width = horizontal_length, height = nothing)) : nothing)

    # The elements, and the lines of the texts that a field holds, which the maps
    # and the reader of such a text read.
    frame = Cell(@computation begin
        g = geometry[]
        g === nothing && return (elements = _empty_elements(p, plot, ctx, t), drawn = DrawnTextLine[])
        # The series that the pointer is on lights, and the others are veiled. The
        # element pass reads it, which each move of the cursor runs, and the
        # layout does not.
        g = merge(g, (lit_index = _reference_series_index(g.chart, getfield(plot, :mouse_target)[]),))
        out = Any[]
        drawn = DrawnTextLine[]
        _frame_elements!(out, g, drawn)

        # A series whose family does not match the x axis is a configuration
        # error, not a crash: it is left out and the frame still draws.
        family = get_chart_axis_family(g.chart.x_axis)
        drawable = [(i, s) for (i, s) in g.series if get_chart_series_family(s) === family]
        series_out = Any[]
        if g.pie
            _pie_elements!(series_out, g)
        elseif family === :category
            _draw_matrix_cells!(series_out, g)
            _bar_elements!(series_out, g, [(i, s) for (i, s) in drawable if s isa ChartBarSeries])
        else
            for (index, s) in drawable
                _series_elements!(series_out, g, index, s)
            end
        end
        _overlay_elements!(series_out, g, plot)
        content = GraphicsCanvas(series_out; w = g.plot_w, h = g.plot_h)
        push!(out, GraphicsViewport(g.plot_x, g.plot_y, g.plot_w, g.plot_h, content))
        # Last, so an inside legend sits over the series rather than under them.
        _legend_elements!(out, g, drawn)
        # The bars, and the buttons over everything.
        for part in reverse(_find_shown_chart_parts(g, plot, toolbar[], horizontal[], vertical[]))
            push!(out, GraphicsViewport(part.x, part.y, part.w, part.h, part.iomap.output))
        end
        (elements = out, drawn)
    end)
    # A selection in such a text draws its band behind the text and its caret on top.
    elements = CellVector(@computation make_drawn_selection_elements(frame[].elements, frame[].drawn,
                                                                     getfield(plot, :selection)[],
                                                                     t.selected_fill))

    # Width and height are computed rather than fixed so a resize reflows the
    # same canvas object instead of replacing it.
    canvas = GraphicsCanvas(Cell(Int32(0)), Cell(Int32(0)),
                            Cell(@computation Int32(_get_canvas_width(p, ctx))),
                            Cell(@computation Int32(_get_canvas_height(p, ctx))),
                            Cell(elements), Cell(layout_none), Cell(true),
                            Cell(nothing))
    ChartPlotToGraphicsCanvasIoMap(p, plot, canvas, geometry, frame, toolbar, horizontal, vertical)
end

# Whether the buttons of `plot` show: while the pointer is over the chart and no
# drag runs, on a chart that has a window.
_is_chart_toolbar_wanted(plot::ChartPlot, g) =
    g !== nothing && !g.pie && plot.toolbar !== nothing && plot.drag_anchor === nothing &&
    get_mouse_target(plot) !== nothing

# Where the buttons of the print `toolbar` show, of `count` buttons: the top-right
# corner of the chart, as `(; x, y, w, h, iomap)`, or `nothing` when they do not
# show, or when the plot is narrower than four buttons or lower than two.
function _find_shown_chart_toolbar(g, toolbar, count::Integer)
    (g === nothing || toolbar === nothing || count == 0) && return nothing
    canvas = toolbar.output
    canvas isa GraphicsCanvas || return nothing
    w, h = Int(canvas.w), Int(canvas.h)
    (w > 0 && h > 0) || return nothing
    (g.plot_w >= 4 * w / count && g.plot_h >= 2 * h) || return nothing
    inset = max(1, g.theme_values.padding ÷ 2)
    (; x = g.w - w - inset, y = inset, w, h, iomap = toolbar)
end

_count_chart_buttons(plot::ChartPlot) = plot.toolbar === nothing ? 0 : length(plot.toolbar.elements)

# Whether the bar `bar` of a plot is there: while the window does not show all the
# data on its axis, on a chart that has a window.
_is_chart_scroll_bar_wanted(bar, g) =
    g !== nothing && !g.pie && bar !== nothing && bar.thumb_size < 1

# The parts that only the plot holds and that show now, the buttons first, as the
# children that the chart draws (`find_drawn_child_at`), with the field that holds
# each: the buttons in the top-right corner of the chart, the vertical bar along the
# right edge of the plot area, and the horizontal bar along its bottom edge.
function _find_shown_chart_parts(g, plot::ChartPlot, toolbar, horizontal, vertical)
    parts = NamedTuple[]
    g === nothing && return parts
    part(field, x, y, w, h, iomap) = (; field, x, y, w, h, iomap, steps = (FieldReferenceStep(field),))
    shown = _find_shown_chart_toolbar(g, toolbar, _count_chart_buttons(plot))
    shown === nothing || push!(parts, part("toolbar", shown.x, shown.y, shown.w, shown.h, toolbar))
    if vertical !== nothing && vertical.output isa GraphicsCanvas
        w, h = Int(vertical.output.w), Int(vertical.output.h)
        push!(parts, part("vertical_scroll_bar", g.plot_x + g.plot_w - w, g.plot_y, w, h, vertical))
    end
    if horizontal !== nothing && horizontal.output isa GraphicsCanvas
        w, h = Int(horizontal.output.w), Int(horizontal.output.h)
        push!(parts, part("horizontal_scroll_bar", g.plot_x, g.plot_y + g.plot_h - h, w, h, horizontal))
    end
    parts
end

_find_shown_chart_parts(iomap::ChartPlotToGraphicsCanvasIoMap) =
    _find_shown_chart_parts(iomap.geometry, iomap.input, iomap.toolbar,
                            iomap.horizontal_scroll_bar, iomap.vertical_scroll_bar)

get_child_iomaps(iomap::ChartPlotToGraphicsCanvasIoMap) =
    Any[child for child in (iomap.toolbar, iomap.horizontal_scroll_bar, iomap.vertical_scroll_bar)
        if child !== nothing]

"""
    make_chart_projection(; measure, theme = nothing, widget_theme = WidgetTheme(),
                          width = 760, height = 460, minimum_width = 120,
                          minimum_height = 80) -> Projection

A chart view: a `Chart` through `ChartToChartPlot` and `ChartPlotToGraphicsCanvas`
to a `GraphicsCanvas`, with the buttons that show while the pointer is over the
chart and the bars of a zoomed chart. `theme`, the size and the minimum size are
those of the renderer of the chart; `widget_theme` is that of the buttons and the
bars.

The renderer prints the buttons and the bars through its recursion, and this
projection gives it a recursion that prints them, so a chart shows them in any
host. A chain of the two stages built by hand must give a recursion that prints a
`WidgetToolbar`, a `WidgetToolbarItem` and a `WidgetScrollBar`.
"""
make_chart_projection(; measure::TextMeasure, widget_theme = WidgetTheme(), kwargs...) =
    NestingProjection(ChainingProjection(ChartToChartPlot(), ChartPlotToGraphicsCanvas(; measure, kwargs...));
                      recursion = TypeDispatchingProjection(
                          WidgetToolbar => WidgetToolbarToGraphicsCanvas(widget_theme; measure),
                          WidgetToolbarItem => WidgetToolbarItemToGraphicsCanvas(widget_theme; measure),
                          WidgetScrollBar => WidgetScrollBarToGraphicsCanvas(widget_theme)))

# A chart-shaped placeholder for a `ChartNothing`/`ChartInsertion` root, so an
# empty chart still occupies its space and reads as a chart rather than
# vanishing.
function _empty_elements(p::ChartPlotToGraphicsCanvas, plot::ChartPlot, ctx, t)
    w, h = _canvas_size(p, ctx)
    Any[GraphicsRect(0, 0, w, h; color = t.background),
        GraphicsRect(t.padding, t.padding, w - 2 * t.padding, h - 2 * t.padding; color = t.plot_background,
                     radius = t.placeholder_radius, border_width=t.border_width, border_color=t.axis),
        GraphicsText("empty chart", t.padding * 2, h ÷ 2; font = t.axis_font, measure = p.measure, color = t.text_color)]
end

# A chart part is not a cursor position: there is nowhere in the canvas for a
# selection to land, and no output element a reference should follow. Selection
# is instead expressed by what the reader selects and what the frame highlights,
# so a part maps forward to nothing. A caret or a range in a text that a field
# holds is the place of its characters on the line of that text.
map_reference_forward(::ChartPlotToGraphicsCanvas, iomap, reference) =
    iomap isa ChartPlotToGraphicsCanvasIoMap ? map_drawn_caret_forward(iomap.frame.drawn, iomap.output, reference) :
    nothing

# A point maps back to the part drawn at it, with the hit tests of the reader of
# a click, in its order: a legend item to its series and the rest of the legend
# to the legend, a part of the frame to that part, a data point to the point, a
# series line to its series. Any other point of the plot area maps to the plot
# at that point, which the cursor readout reads. A point on a text that a field
# holds maps to the caret at the character there, before the parts, so a move
# names the text; a place of its characters maps to the caret or the range there.
function map_reference_backward(p::ChartPlotToGraphicsCanvas, iomap, reference)
    iomap isa ChartPlotToGraphicsCanvasIoMap || return nothing
    point = find_reference_point(reference)
    point === nothing && return reference === nothing ? nothing :
                                map_drawn_place_backward(iomap.frame.drawn, iomap.output, reference)
    g = iomap.geometry
    g === nothing && return nothing
    plot, x, y = iomap.input, point.x, point.y
    # A click arrives only on what the chart drew; a point past its box is nothing
    # of the chart, whatever the frame tests say of it.
    canvas = iomap.output
    canvas isa GraphicsCanvas && canvas.w > 0 && canvas.h > 0 &&
        !_in_rect(x, y, Int(canvas.x), Int(canvas.y), Int(canvas.w), Int(canvas.h)) && return nothing
    # The buttons and the bars are on top of every part: a point on them is the
    # part of them there.
    shown = find_drawn_child_at(_find_shown_chart_parts(iomap), x, y)
    shown === nothing || return map_drawn_child_point(plot, shown, x, y)
    caret = find_drawn_caret(iomap.frame.drawn, canvas, x, y)
    caret === nothing || return annotate_reference_types(plot, caret)
    index = _legend_hit(g, x, y)
    index isa Int && return index > 0 ? get_chart_series_reference(index, plot) :
                                        get_chart_part_reference(:legend, plot)
    part = _part_hit(g, x, y)
    part === nothing || return get_chart_part_reference(part, plot)
    hit = _sample_hit(g, x, y)
    hit === nothing || return chart_plot_sample_reference(plot, hit[1], hit[2])
    index = _series_hit(g, x, y)
    index === nothing || return get_chart_series_reference(index, plot)
    _in_rect(x, y, g.plot_x, g.plot_y, g.plot_w, g.plot_h) || return nothing
    ConcreteReference(PointReferenceStep(x, y))
end

# ── Reader ───────────────────────────────────────────────────────────────

_in_rect(x, y, rx, ry, rw, rh) = rx <= x < rx + rw && ry <= y < ry + rh

# Which legend item, if any, is under a point.
function _legend_hit(g, x::Integer, y::Integer)
    plan = g.legend
    plan === nothing && return nothing
    _in_rect(x, y, plan.x, plan.y, plan.box_w, plan.box_h) || return nothing
    for (index, ix, iy, iw, ih) in get_legend_item_rects(plan, g.theme_values.legend_padding)
        _in_rect(x, y, ix, iy, iw, ih) && return index
    end
    0    # inside the box but between items: consumed, but names no series
end

# Which part of the chart frame a point falls on. The plot area itself is not a
# part — clicks there belong to the view interactions.
function _part_hit(g, x::Integer, y::Integer)
    px, py, pw, ph = g.plot_x, g.plot_y, g.plot_w, g.plot_h
    y < py - g.title_h && return :title
    _in_rect(x, y, px, py + ph, pw, g.h - py - ph) && return :x_axis
    _in_rect(x, y, 0, py, px, ph) && return :y_axis
    nothing
end

"""
    get_chart_part_reference(part, plot) -> Reference

The whole-element reference naming one part of the chart, in the reader's own
(`ChartPlot`) domain. Stage 1 peels the `chart` step off on the way back, so
what reaches the document is a plain `Chart` reference.
"""
function get_chart_part_reference(part::Symbol, plot::ChartPlot)
    chart = plot.chart
    ct = get_reference_node_type(chart)
    part === :title && return @reference ::ChartPlot.chart::ct.title::String
    # Every node of a reference names the type it reaches, terminal included, and
    # an axis or legend can be any of several document types — so the terminal
    # type is read off the object rather than written literally.
    if part === :x_axis
        at = get_reference_node_type(chart.x_axis)
        return @reference ::ChartPlot.chart::ct.x_axis::at
    elseif part === :y_axis
        at = get_reference_node_type(chart.y_axis)
        return @reference ::ChartPlot.chart::ct.y_axis::at
    elseif part === :legend
        lt = get_reference_node_type(chart.legend)
        return @reference ::ChartPlot.chart::ct.legend::lt
    end
    @reference ::ChartPlot
end

function get_chart_series_reference(index::Integer, plot::ChartPlot)
    chart = plot.chart
    ct = get_reference_node_type(chart)
    st = get_reference_node_type(chart.series[index])
    @reference ::ChartPlot.chart::ct.series::CellVector[index]::st
end

# The reader speaks the plot's vocabulary — stage 1 peels the `chart` step off
# on the way back — so a chart-rooted sample path is prefixed rather than
# rebuilt.
function chart_plot_sample_reference(plot::ChartPlot, series_index::Integer, sample_index::Integer)
    chart = plot.chart
    ct = get_reference_node_type(chart)
    inner = make_chart_sample_reference(chart, series_index, sample_index)
    @reference ::ChartPlot.chart::ct.^(inner)
end

# A pointer gesture on a part, a button or a bar, goes to the part in its frame by
# the one passing of a child, and the answer comes back rooted at the field of the
# part. Every other change is read as the default reader reads it: the rules of the
# plot are methods of `read_gesture` below. A change with a route goes to the part
# that it names, as by default.
function read_intent(p::ChartPlotToGraphicsCanvas, recursion, change::Intent, iomap::ChartPlotToGraphicsCanvasIoMap)
    change.route === nothing || return read_routed_child(recursion, change, iomap)
    gesture = change.gesture
    if change.operation === nothing && gesture isa Union{MouseDown, MouseUp, MouseClick, MouseDwell} &&
       iomap.geometry !== nothing
        part = find_drawn_child_at(_find_shown_chart_parts(iomap), gesture.x, gesture.y)
        part === nothing || return _read_chart_part_event(p, recursion, change, iomap, part)
    end
    invoke(read_intent, Tuple{Projection, Any, Intent, Any}, p, recursion, change, iomap)
end

# An operation of the output has no image in the input of the plot.
map_operation_backward(::ChartPlotToGraphicsCanvas, ::ChartPlotToGraphicsCanvasIoMap, operation) = nothing

function read_gesture(p::ChartPlotToGraphicsCanvas, iomap::ChartPlotToGraphicsCanvasIoMap, event; answer = nothing)
    g = iomap.geometry
    g === nothing && return nothing
    plot = iomap.input
    # A chart with no axes, a pie, has no window: it takes no view gesture, so the
    # page around it gets the turn and the keys.
    has_window = !g.pie
    # The buttons and the bars are on top: a press, a release, a click, a dwell and
    # a right click on them go to them, in their frame.
    parts = _find_shown_chart_parts(iomap)
    # A pointer gesture on a part is the part's (`read_intent` above); the plot
    # reads only its menu and its dwell over a part.
    if event isa Union{MouseDown, MouseUp, MouseClick, MouseDwell} &&
       find_drawn_child_at(parts, event.x, event.y) !== nothing
        return invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, event; answer)
    end
    answer === nothing || return nothing

    if event isa MouseScroll
        return has_window ? _scroll_intent(g, plot, event) : nothing
    elseif event isa MouseDown && event.button in (:left, :middle)
        # A press with Alt selects, so it starts no zoom and no pan.
        return has_window && !event.modifiers.alt ? _drag_start(g, plot, event) : nothing
    elseif event isa Union{KeyDown, KeyPress}
        # A key moves a caret or a range in a text that a field holds, read-only.
        text = read_drawn_text_key(iomap.frame.drawn, plot, event)
        text === nothing || return text
        key = has_window ? _key_intent(g, plot, event) : nothing
        key === nothing || return key
        # The commands of the plot, such as its zoom, are rules of its table.
        return invoke(read_gesture, Tuple{Projection, Any, Any}, p, iomap, event; answer)
    elseif event isa Union{DragMove, DragEnd, DragCancel}
        # The drag comes by the path of the plot, also off the plot: the drag of
        # the thumb of a bar, which the chart keeps, or a band or a pan.
        bar = _read_chart_scroll_bar_drag(plot, event)
        bar === nothing || return bar
        event isa DragMove && return _drag_move(g, plot, event)
        event isa DragEnd && return _drag_end(g, plot, event)
        return _cancel_drag(plot)
    elseif event isa MouseMove
        return _read_chart_move(g, plot, parts, event)
    elseif is_outward_gesture(event)
        # A dwell and a right click go to the part at their point, and then out to
        # the plot, whose menu holds the view actions.
        return read_child_part_gesture(iomap, event)
    elseif event isa MouseClick && event.button === :left
        # An Alt+click on a text that a field holds puts the caret at the character,
        # and an Alt+double click selects the text as a whole. A press that selects
        # never acts, so off such a text it selects the part at the point.
        selecting = is_selection_press(event)
        if selecting
            caret = find_drawn_caret(iomap.frame.drawn, iomap.output, event.x, event.y)
            if caret !== nothing
                answer = ReplaceSelectionOperation(annotate_reference_types(plot, caret))
                return is_caret_press(event) ? answer : convert_to_whole_selection(answer, plot)
            end
        end
        # A double click in the plot shows all the data again, and a double click
        # on an axis fits that axis. A fit that changes nothing goes on to the
        # click, which selects the axis.
        if has_window && event.count >= 2 && !selecting
            _in_rect(event.x, event.y, g.plot_x, g.plot_y, g.plot_w, g.plot_h) &&
                return _set_view(plot, nothing)
            fit = _is_over_x_axis(g, event.x, event.y) ? _fit_axis_view(plot, :x) :
                  _is_over_y_axis(g, event.x, event.y) ? _fit_axis_view(plot, :y) : nothing
            fit === nothing || return fit
        end
        index = _legend_hit(g, event.x, event.y)
        index isa Int && index > 0 && selecting &&
            return ReplaceSelectionOperation(get_chart_series_reference(index, plot))
        if index isa Int && index > 0
            # Clicking a legend item hides or shows the series it stands for —
            # a content edit, unlike everything else the legend does.
            s = g.chart.series[index]
            return ReplaceReferencedValueOperation(s, "visible", !s.visible)
        elseif index isa Int
            return ReplaceSelectionOperation(get_chart_part_reference(:legend, plot))
        end
        # A plain click on the title or on a text of an axis selects that part,
        # also where the title of an axis lies beside the strip of the axis.
        caret = event.count == 1 ? find_drawn_caret(iomap.frame.drawn, iomap.output, event.x, event.y) :
                nothing
        part = caret === nothing ? nothing : _find_chart_text_part(caret)
        part === nothing || return ReplaceSelectionOperation(get_chart_part_reference(part, plot))
        part = _part_hit(g, event.x, event.y)
        part === nothing || return ReplaceSelectionOperation(get_chart_part_reference(part, plot))
        # A click on a data point selects the point; anywhere else on a series'
        # geometry selects the series. Ctrl and a click on a point with a link
        # follow the link, and Ctrl+Shift opens it in a new tab, as on a link of
        # the source view of a Markdown page, where a plain click places the caret.
        hit = _sample_hit(g, event.x, event.y)
        if hit !== nothing && event.modifiers.ctrl
            link = find_chart_sample_link(g.chart.series[hit[1]], hit[2])
            link === nothing ||
                return OpenPageOperation(nothing, EmptyReference(), event.modifiers.shift ? :new_tab : :here;
                                         target = link)
        end
        hit === nothing ||
            return ReplaceSelectionOperation(chart_plot_sample_reference(plot, hit[1], hit[2]))
        index = _series_hit(g, event.x, event.y)
        index === nothing || return ReplaceSelectionOperation(get_chart_series_reference(index, plot))
    end
    nothing
end

# ── The buttons and the bars in the frame of the chart ───────────────────

# A move of the pointer: on a button or a bar it goes to that part and clears the
# readout; elsewhere it tracks the readout. The part that the pointer leaves gets
# the leave, so a press released off a button ends.
function _read_chart_move(g, plot::ChartPlot, parts, event::MouseMove)
    answer = read_drawn_child_move(plot, parts, event)
    on_part = find_drawn_child_at(parts, event.x, event.y) !== nothing
    join_move_answers(answer, on_part ? _clear_cursor(plot) : _track_cursor(g, plot, event.x, event.y))
end

# The answer of a button or a bar to a pointer gesture on it. A press on the thumb
# of a bar starts a drag that the chart keeps, and a write of the value of a bar
# moves the view.
function _read_chart_part_event(p::ChartPlotToGraphicsCanvas, recursion, change::Intent,
                                iomap::ChartPlotToGraphicsCanvasIoMap, part)
    plot = iomap.input
    answer = read_child_in_frame(p, recursion, change, iomap, part.iomap, part.steps;
                                 move_in = (x, y) -> (x - part.x, y - part.y),
                                 move_out = (x, y) -> (x + part.x, y + part.y))
    event = change.gesture
    (is_outward_gesture(event) || part.field == "toolbar") && return answer
    operation = answer.operation
    bar = getproperty(plot, Symbol(part.field))
    event isa MouseDown && (operation = keep_owned_scroll_bar_drag(operation, bar, event))
    Intent(answer.gesture, _convert_chart_scroll_bar_answer(plot, operation), answer.description, answer.domain)
end

# The answer of a bar whose thumb the chart drags to a part of that drag, with the
# value made the move of the view, or `nothing` when no thumb is dragged.
function _read_chart_scroll_bar_drag(plot::ChartPlot, event)
    for bar in (plot.horizontal_scroll_bar, plot.vertical_scroll_bar)
        bar === nothing && continue
        answer = read_scroll_bar_drag(bar, event)
        answer === nothing || return _convert_chart_scroll_bar_answer(plot, answer)
    end
    nothing
end

# `answer` with each write of the value of a bar of `plot` made the move of the
# view to that value. A move that changes nothing is left out.
function _convert_chart_scroll_bar_answer(plot::ChartPlot, answer)
    for (bar, axis) in ((plot.horizontal_scroll_bar, :x), (plot.vertical_scroll_bar, :y))
        bar === nothing && continue
        answer = convert_scroll_bar_value_writes(answer, bar,
                                                 value -> _move_chart_view_to_bar_value(plot, axis, value))
    end
    answer
end

# ── View interaction ─────────────────────────────────────────────────────
#
# Zooming a chart is not zooming a picture. Every gesture here rewrites the data
# window on the plot, and the frame re-derives ticks, labels and decimation from
# it — so zooming in reveals more detail rather than magnifying pixels.

const _ZOOM_STEP = 1.15      # per wheel notch
const _PAN_STEP = 0.1        # fraction of the window per keyboard pan
const _DRAG_MIN = 6          # a rubber band smaller than this is a click, not a zoom
const _THIN_BAND_MAX = 20    # a band thinner than this across one axis can zoom the other alone

# The strips of the axes: under the plot for the x axis, left of it for the y axis,
# and not on a legend there. Ctrl and the wheel zoom one axis there, a drag pans it,
# and a double click fits it.
_is_over_x_axis(g, x::Integer, y::Integer) =
    y >= g.plot_y + g.plot_h && g.plot_x <= x <= g.plot_x + g.plot_w && _legend_hit(g, x, y) === nothing
_is_over_y_axis(g, x::Integer, y::Integer) =
    x <= g.plot_x && g.plot_y <= y <= g.plot_y + g.plot_h && _legend_hit(g, x, y) === nothing

# The write of the view with one axis fitted: the x axis to all the data, the y
# axis to the data that the x window shows. A fit that changes nothing writes
# nothing.
function _fit_axis_view(plot::ChartPlot, axis::Symbol)
    view = resolve_view(plot)
    fit = _compute_fit_view(plot)
    axis === :x &&
        return _set_view(plot, _make_chart_view(fit, (fit.x_min, fit.x_max), (view.y_min, view.y_max)))
    y = compute_limited_window(_compute_shown_y_fit(plot, view); extent = (fit.y_min, fit.y_max),
                               log = _is_log_axis(plot.chart.y_axis))
    _set_view(plot, _make_chart_view(fit, (view.x_min, view.x_max), y))
end

# The axes that a band of `w` by `h` pixels zooms: both; the x axis alone when the
# band is thin across it, or the y axis alone, as Plotly does; or none, for a band
# that did not grow. A band is thin across an axis when it is less high there than
# 0.6 of its length, and less than `_THIN_BAND_MAX`.
function _find_band_axes(w::Integer, h::Integer)
    _is_thin_band(h, w) && return :x
    _is_thin_band(w, h) && return :y
    (w >= _DRAG_MIN && h >= _DRAG_MIN) ? :both : nothing
end

_is_thin_band(across::Integer, along::Integer) =
    along >= _DRAG_MIN && across < min(max(0.6 * along, _DRAG_MIN), _THIN_BAND_MAX)

# The rectangle that a band from the press `ax`, `ay` to `x`, `y` draws: across the
# whole plot on an axis that it does not zoom, so the person sees what the release
# does.
function _get_band_rect(g, ax::Integer, ay::Integer, x::Integer, y::Integer)
    w, h = abs(x - ax), abs(y - ay)
    axes = _find_band_axes(w, h)
    axes === :x && return (min(ax, x), g.plot_y, w, g.plot_h)
    axes === :y && return (g.plot_x, min(ay, y), g.plot_w, h)
    (min(ax, x), min(ay, y), w, h)
end

_compound(a, b) = a === nothing ? b : b === nothing ? a :
                  CompoundOperation(Operation[a, b])

# The window, the pointer and the rubber band are the state of the view, not of
# the chart: a write of one is marked as view state, so a history does not record
# a zoom, a readout or a drag. The visibility of a series is the chart's own, and a
# legend click writes it as an edit.
_write_view_state(plot::ChartPlot, field::AbstractString, value) =
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(plot, field, value))

# A view that the plot holds is not written again, so a move to the point of the
# last move writes no cell.
_set_view(plot::ChartPlot, view) =
    isequal(plot.view, view) ? nothing : _write_view_state(plot, "view", view)

# Whether an axis zooms and pans in its log space.
_is_log_axis(axis) = axis isa ChartAxis && axis.log

# The view of a window on each axis: `nothing` when the two windows are the fit,
# so a chart that shows all its data follows a change of the data.
_make_chart_view(fit::ChartView, x, y) =
    (x == (fit.x_min, fit.x_max) && y == (fit.y_min, fit.y_max)) ? nothing :
    ChartView(x[1], x[2], y[1], y[2])

# The write of `view` scaled by `kx` and `ky` about the data point `fx`, `fy`, or
# about the middle of an axis that has no point, inside the limits of the fit. A
# factor of 1 leaves its axis alone. A zoom at a limit writes nothing.
function _zoom_view(plot::ChartPlot, view::ChartView, kx::Real, ky::Real;
                    fx = nothing, fy = nothing)
    chart = plot.chart
    fit = _compute_fit_view(plot)
    x = (view.x_min, view.x_max)
    y = (view.y_min, view.y_max)
    kx == 1 || (x = compute_zoomed_window(x, kx; extent = (fit.x_min, fit.x_max), focus = fx,
                                          log = _is_log_x_axis(chart)))
    ky == 1 || (y = compute_zoomed_window(y, ky; extent = (fit.y_min, fit.y_max), focus = fy,
                                          log = _is_log_axis(chart.y_axis)))
    _set_view(plot, _make_chart_view(fit, x, y))
end

# The write of `view` moved by `fraction_x` and `fraction_y` of its spans toward
# the high ends of the axes, inside the fit. A move that the fit stops writes
# nothing.
function _pan_view(plot::ChartPlot, view::ChartView, fraction_x::Real, fraction_y::Real)
    chart = plot.chart
    fit = _compute_fit_view(plot)
    x = (view.x_min, view.x_max)
    y = (view.y_min, view.y_max)
    fraction_x == 0 ||
        (x = compute_panned_window(x, fraction_x; extent = (fit.x_min, fit.x_max),
                                   log = _is_log_x_axis(chart)))
    fraction_y == 0 ||
        (y = compute_panned_window(y, fraction_y; extent = (fit.y_min, fit.y_max),
                                   log = _is_log_axis(chart.y_axis)))
    _set_view(plot, _make_chart_view(fit, x, y))
end

# The write of the window `x` by `y` inside the limits of the fit: the end of a
# band zoom.
function _limit_view(plot::ChartPlot, x, y)
    chart = plot.chart
    fit = _compute_fit_view(plot)
    x = compute_limited_window(x; extent = (fit.x_min, fit.x_max), log = _is_log_x_axis(chart))
    y = compute_limited_window(y; extent = (fit.y_min, fit.y_max), log = _is_log_axis(chart.y_axis))
    _set_view(plot, _make_chart_view(fit, x, y))
end

# The view actions that the keys, the menu and the buttons share: each answers the
# write of the view, or `nothing` at a limit.
_zoom_in_view(plot::ChartPlot) =
    _has_chart_window(plot) ? _zoom_view(plot, resolve_view(plot), 1 / _ZOOM_STEP, 1 / _ZOOM_STEP) : nothing
_zoom_out_view(plot::ChartPlot) =
    _has_chart_window(plot) ? _zoom_view(plot, resolve_view(plot), _ZOOM_STEP, _ZOOM_STEP) : nothing
_show_all_view(plot::ChartPlot) = _set_view(plot, nothing)

# Whether a plot has a window to move: an empty chart and a chart of pie series
# have no axes.
_has_chart_window(plot::ChartPlot) =
    plot.chart isa Chart && !_is_pie_chart(_visible_series(plot.chart))

# ── The menu and the buttons ─────────────────────────────────────────────

"""
    compute_context_menu(plot::ChartPlot) -> WidgetMenu | Nothing

The menu that a right click on a chart opens: "Zoom in", "Zoom out", "Show all
the data", "Fit the x axis" and "Fit the y axis", each with its key. An item
whose action changes nothing is disabled. A chart with no window, a pie, has no
menu.
"""
function compute_context_menu(plot::ChartPlot)
    _has_chart_window(plot) || return nothing
    item(label, operation, keys) =
        WidgetMenuItem(label; keys, enabled = operation !== nothing,
                       operation = something(operation, DoNothingOperation()))
    WidgetMenu(Any[WidgetMenuItem("Zoom in"; command = ZoomInCommand()),
                   WidgetMenuItem("Zoom out"; command = ZoomOutCommand()),
                   WidgetMenuItem("Show all the data"; command = ShowAllDataCommand()),
                   item("Fit the x axis", _fit_axis_view(plot, :x), Any["Double click on the x axis"]),
                   item("Fit the y axis", _fit_axis_view(plot, :y), Any["Double click on the y axis"])])
end

const _CHART_MENU_BINDINGS =
    ImmutableList{GestureBinding}([make_context_menu_binding(compute_context_menu; description = "Show the menu of the chart")])

# The zoom of a chart with axes: the keys, the menu and the buttons start the same
# commands. A key with no change, such as Ctrl+0 on a chart that shows all its
# data, is not the chart's, so the zoom of the interface answers it.
@gestures ChartPlot begin
    when(_has_chart_window(doc))
    (KeyDown(:equals; ctrl), KeyPress('+';), KeyPress('+'; shift), KeyPress('=';)) => ZoomInCommand => _zoom_in_view(doc)
    (KeyDown(:minus; ctrl), KeyPress('-';)) => ZoomOutCommand => _zoom_out_view(doc)
    (KeyDown(:zero; ctrl), KeyPress('0';)) => ShowAllDataCommand => _show_all_view(doc)
    splice(_CHART_MENU_BINDINGS)
end

"""
    make_chart_buttons(plot) -> WidgetToolbar

The buttons that show over `plot` while the pointer is over the chart: "Zoom in",
"Zoom out" and "Show all the data". A press does what the key of the button does,
and the tooltip names the key. A button whose action changes nothing is disabled,
so "Show all the data" is disabled while the chart shows all its data.
"""
function make_chart_buttons(plot::ChartPlot)
    function button(label, icon, command)
        do_command() = make_command_operation(command, plot, EmptyReference())
        key = describe_gesture_pattern(first(collect_command_keys(ChartPlot, command)))
        item = WidgetToolbarItem(label; icon, focusable = false, tooltip = "$label ($key)",
            gestures = GestureBinding[GestureBinding(MouseClickPattern(:left), (_, _, _) -> do_command();
                                                     description = label, domain = "chart")])
        set_cell_computation!(getfield(item, :enabled), () -> do_command() !== nothing)
        item
    end
    WidgetToolbar(Any[button("Zoom in", :zoom_in, ZoomInCommand()),
                      button("Zoom out", :zoom_out, ZoomOutCommand()),
                      button("Show all the data", :maximize, ShowAllDataCommand())])
end

"""
    make_chart_scroll_bar(plot, axis) -> WidgetScrollBar

The bar of `plot` along `axis`, `:x` or `:y`, which the renderer draws along the
bottom or the right edge of the plot area. Its thumb is the part of the data that
the window shows on that axis, and its value the place of the window, from the
left and from the top, both in the space of the axis. It is there while the
window does not show all the data on that axis. A write of its value moves the
view, and the chart keeps the drag of its thumb.
"""
function make_chart_scroll_bar(plot::ChartPlot, axis::Symbol)
    bar = WidgetScrollBar(axis === :x ? :horizontal : :vertical)
    place = Cell(@computation _get_chart_scroll_bar_place(plot, axis))
    set_cell_computation!(getfield(bar, :value), () -> place[][1])
    set_cell_computation!(getfield(bar, :thumb_size), () -> place[][2])
    bar
end

# The window, the extent and the kind of `axis` of `plot`, as the window
# arithmetic takes them.
function _get_chart_axis_window(plot::ChartPlot, view::ChartView, fit::ChartView, axis::Symbol)
    axis === :x && return ((view.x_min, view.x_max), (fit.x_min, fit.x_max), _is_log_x_axis(plot.chart))
    ((view.y_min, view.y_max), (fit.y_min, fit.y_max), _is_log_axis(plot.chart.y_axis))
end

# The value and the thumb of the bar of `axis`. A y axis grows up, so the value of
# its bar is 0 at the top of the data.
function _get_chart_scroll_bar_place(plot::ChartPlot, axis::Symbol)
    _has_chart_window(plot) || return (0.0, 1.0)
    window, extent, log = _get_chart_axis_window(plot, resolve_view(plot), _compute_fit_view(plot), axis)
    value = compute_window_scroll_bar_value(window; extent, log)
    (axis === :x ? value : 1.0 - value, compute_window_scroll_bar_thumb(window; extent, log))
end

# The write of the view with the window of `axis` at the place `value` of its bar.
function _move_chart_view_to_bar_value(plot::ChartPlot, axis::Symbol, value::Real)
    _has_chart_window(plot) || return nothing
    view = resolve_view(plot)
    fit = _compute_fit_view(plot)
    window, extent, log = _get_chart_axis_window(plot, view, fit, axis)
    moved = compute_window_at_scroll_bar_value(window, axis === :x ? value : 1.0 - value; extent, log)
    axis === :x && return _set_view(plot, _make_chart_view(fit, moved, (view.y_min, view.y_max)))
    _set_view(plot, _make_chart_view(fit, (view.x_min, view.x_max), moved))
end

# Ctrl and the wheel zoom; over an axis strip they zoom only that axis, which is
# how a chart offers per-axis zoom without a separate control. A plain turn
# scrolls the window up and down, and Shift and the wheel, or a turn across,
# scroll it across, as a scroll pane does: a turn away from the person shows what
# is above, or what is to the left. A scroll stops at the edges of the fit of the
# data, and a turn that moves nothing is not the chart's, so the page around a
# chart that shows all its data scrolls.
function _scroll_intent(g, plot::ChartPlot, event::MouseScroll)
    over_plot = _in_rect(event.x, event.y, g.plot_x, g.plot_y, g.plot_w, g.plot_h)
    over_x = _is_over_x_axis(g, event.x, event.y)
    over_y = _is_over_y_axis(g, event.x, event.y)
    (over_plot || over_x || over_y) || return nothing
    view = resolve_view(plot)
    event.modifiers.ctrl || return _scroll_view(plot, view, event)

    notches = event.dy != 0 ? event.dy : event.dx
    notches == 0 && return nothing
    k = _ZOOM_STEP^(-notches)
    fx = to_data(g.xs, clamp(event.x, g.plot_x, g.plot_x + g.plot_w))
    fy = to_data(g.ys, clamp(event.y, g.plot_y, g.plot_y + g.plot_h))
    kx = over_y ? 1.0 : k
    ky = over_x ? 1.0 : k
    _zoom_view(plot, view, kx, ky; fx, fy)
end

# The scroll of `view` by a turn of the wheel with no Ctrl: `_PAN_STEP` of the
# window for each notch, and the fraction of a notch from a touchpad, inside the
# fit of the data. Shift makes a turn go across also when the backend gives it as
# a vertical turn.
function _scroll_view(plot::ChartPlot, view::ChartView, event::MouseScroll)
    turn_x, turn_y = event.precise_dx, event.precise_dy
    across = event.modifiers.shift || (turn_x != 0 && turn_y == 0)
    turn = across ? (turn_x != 0 ? turn_x : turn_y) : turn_y
    turn == 0 && return nothing
    across && return _pan_view(plot, view, -_PAN_STEP * turn, 0.0)
    _pan_view(plot, view, 0.0, _PAN_STEP * turn)
end

# Dragging in the plot draws a rubber band and commits it as the new window;
# with Shift or the middle button it pans instead, and a drag on an axis pans that
# axis. The lifecycle mirrors the splitter drag: the anchor goes down on press and
# starts the drag of the plot, the rectangle grows on each `DragMove`, and
# `DragEnd` either commits or — if the band never grew past a few pixels — leaves
# the window alone. The anchor keeps the view of the press as the plot holds it,
# so `DragCancel` puts back a pan.
function _drag_start(g, plot::ChartPlot, event::MouseDown)
    mode = _find_drag_mode(g, event)
    mode === nothing && return nothing
    # A pan shows the closed hand while the drag is on; a band keeps the arrow of
    # the press.
    CompoundOperation(Operation[
        _write_view_state(plot, "drag_anchor",
                          (event.x, event.y, mode, resolve_view(plot), g.xs, g.ys, plot.view)),
        StartDragOperation(EmptyReference(), nothing),
        make_screen_pointer_shape_operation(mode === :zoom ? :arrow : :closed_hand)])
end

# What a press starts: in the plot a band zoom, or a pan with Shift or the middle
# button; on an axis a pan of that axis; elsewhere nothing.
function _find_drag_mode(g, event::MouseDown)
    pan = event.button === :middle || event.modifiers.shift
    _in_rect(event.x, event.y, g.plot_x, g.plot_y, g.plot_w, g.plot_h) && return pan ? :pan : :zoom
    _is_over_x_axis(g, event.x, event.y) && return :pan_x
    _is_over_y_axis(g, event.x, event.y) && return :pan_y
    nothing
end

function _drag_move(g, plot::ChartPlot, event::DragMove)
    anchor = plot.drag_anchor
    anchor === nothing && return nothing
    ax, ay, mode, start_view, xs, ys = anchor
    if mode !== :zoom
        # Pan against the window and the scales the drag started from, so a slow
        # drag does not accumulate rounding, and a move to the point of the last
        # move gives the same window, which is not written again. The distance is
        # the part of the pixel span of each axis, so the value under the press
        # stays under the pointer on a log axis too. A pan of one axis leaves the
        # other alone.
        fraction_x = mode === :pan_y ? 0.0 : (ax - event.x) / (xs.p1 - xs.p0)
        fraction_y = mode === :pan_x ? 0.0 : (ay - event.y) / (ys.p1 - ys.p0)
        return _pan_view(plot, start_view, fraction_x, fraction_y)
    end
    _rect_op(plot, _get_band_rect(g, ax, ay, event.x, event.y))
end

function _drag_end(g, plot::ChartPlot, event::DragEnd)
    anchor = plot.drag_anchor
    anchor === nothing && return nothing
    ax, ay, mode, start_view = anchor
    clear = CompoundOperation(Operation[
        _write_view_state(plot, "drag_anchor", nothing),
        _write_view_state(plot, "drag_rect", nothing),
        make_screen_pointer_shape_operation(nothing)])
    mode === :zoom || return clear
    axes = _find_band_axes(abs(event.x - ax), abs(event.y - ay))
    axes === nothing && return clear

    x = axes === :y ? (start_view.x_min, start_view.x_max) :
        minmax(to_data(g.xs, ax), to_data(g.xs, event.x))
    y = axes === :x ? (start_view.y_min, start_view.y_max) :
        minmax(to_data(g.ys, ay), to_data(g.ys, event.y))
    _compound(_limit_view(plot, x, y), clear)
end

_rect_op(plot::ChartPlot, rect) =
    isequal(plot.drag_rect, rect) ? nothing :
    _write_view_state(plot, "drag_rect", rect)

# The end of a drag with no change: a pan puts back the view of the press.
function _cancel_drag(plot::ChartPlot)
    anchor = plot.drag_anchor
    (anchor === nothing && plot.drag_rect === nothing) && return nothing
    clear = CompoundOperation(Operation[
        _write_view_state(plot, "drag_anchor", nothing),
        _write_view_state(plot, "drag_rect", nothing),
        make_screen_pointer_shape_operation(nothing)])
    (anchor !== nothing && anchor[3] !== :zoom) || return clear
    _compound(_set_view(plot, anchor[7]), clear)
end

# The keys of the view that read the drawn window, in the reader. The zoom keys,
# Ctrl+=, Ctrl+- and Ctrl+0, are commands of the table of the plot.
#
# - Page Up and Page Down scroll a page up and down, and with Alt a page across,
#   as in a spreadsheet. A page is the window.
# - Shift and an arrow pan a tenth of the window. Bare and Alt arrows belong to
#   selection navigation, as everywhere else in the editor, and Ctrl+Shift and an
#   arrow move the selected series, so this reader declines them.
function _key_intent(g, plot::ChartPlot, event::KeyDown)
    m = event.modifiers
    m.meta && return nothing
    key = event.key
    m.ctrl && return nothing
    if key in (:page_up, :page_down) && !m.shift
        page = key === :page_up ? 1.0 : -1.0
        return m.alt ? _pan_view(plot, resolve_view(plot), -page, 0.0) :
                       _pan_view(plot, resolve_view(plot), 0.0, page)
    end
    (m.shift && !m.alt) || return nothing
    view = resolve_view(plot)
    key === :left && return _pan_view(plot, view, -_PAN_STEP, 0.0)
    key === :right && return _pan_view(plot, view, _PAN_STEP, 0.0)
    key === :up && return _pan_view(plot, view, 0.0, _PAN_STEP)
    key === :down && return _pan_view(plot, view, 0.0, -_PAN_STEP)
    nothing
end

# A typed character is no key of the view: the zoom keys that arrive as
# characters, + = - and 0, are rules of the table of the plot.
_key_intent(g, plot::ChartPlot, event::KeyPress) = nothing

# A move writes the pointer in data coordinates, which the crosshair reads, only
# when it changes. A move off the plot area clears it, such as the move to
# `(-1, -1)` that a container gives to the plot that the pointer leaves. What is
# under the pointer is the mouse target of the plot.
function _track_cursor(g, plot::ChartPlot, x::Integer, y::Integer)
    _in_rect(x, y, g.plot_x, g.plot_y, g.plot_w, g.plot_h) || return _clear_cursor(plot)
    cursor = (to_data(g.xs, x), to_data(g.ys, y))
    isequal(plot.cursor, cursor) ? nothing : _write_view_state(plot, "cursor", cursor)
end

function _clear_cursor(plot::ChartPlot)
    plot.cursor === nothing && return nothing
    _write_view_state(plot, "cursor", nothing)
end

# The series nearest a click inside the plot area. Line and scatter series are
# matched against their already-decimated geometry rather than their raw
# columns, so the search is over pixels and not over samples.
function _series_hit(g, x::Integer, y::Integer)
    _in_rect(x, y, g.plot_x, g.plot_y, g.plot_w, g.plot_h) || return nothing
    lx, ly = x - g.plot_x, y - g.plot_y
    best = nothing; best_d = _HIT_TOLERANCE^2
    for (index, s) in g.series
        get_chart_series_family(s) === get_chart_axis_family(g.chart.x_axis) || continue
        for (px, py) in _hit_points(g, index, s)
            d = (px - lx)^2 + (py - ly)^2
            d <= best_d && (best_d = d; best = index)
        end
    end
    best === nothing || return best
    # A strip claims its whole band, so the empty space before its first sample
    # or past where it ends still means that series.
    _strip_band_hit(g, y)
end

# The strip whose band a pixel row falls in. Bands do not overlap, so the first
# match is the only one.
function _strip_band_hit(g, y::Integer)
    for (index, s) in g.series
        s isa ChartStripSeries || continue
        band = _strip_band(g, index)
        band === nothing && continue
        band[1] <= y <= band[2] && return index
    end
    nothing
end

const _HIT_TOLERANCE = 8

# The sample nearest a click, as `(series_index, sample_index)`.
#
# Sorted line series are binary-searched, so this costs the same on a million
# samples as on a hundred. A folded scatter cloud is excluded: its individual
# points are not drawn, so there is nothing there to have clicked on.
function _sample_hit(g, x::Integer, y::Integer)
    _in_rect(x, y, g.plot_x, g.plot_y, g.plot_w, g.plot_h) || return nothing
    best = nothing; best_d = Inf
    for (index, s) in g.series
        get_chart_series_family(s) === get_chart_axis_family(g.chart.x_axis) || continue
        (s isa ChartLineSeries || s isa ChartScatterSeries) || continue
        sorted = s isa ChartLineSeries && s.sorted
        column = get_series_x(s)
        n = min(length(column), length(s.y))
        s isa ChartScatterSeries && n > g.style.scatter_fold_threshold && continue
        i0, i1 = sorted ? get_visible_range(column, g.view.x_min, g.view.x_max) : (1, n)
        found = find_nearest_sample(column, s.y; xs=g.xs, ys=g.ys, px=x, py=y, i0, i1,
                                    sorted=sorted, tolerance=_HIT_TOLERANCE)
        found === nothing && continue
        found[2] < best_d && (best_d = found[2]; best = (index, found[1]))
    end
    # A point within reach wins: it is a smaller target than a whole band, so
    # the click that could have meant either meant the point.
    best === nothing || return best
    strip = _strip_sample_hit(g, x, y)
    strip === nothing ? _find_matrix_sample(g, x, y) : strip
end

# The segment a click lands on, as `(series_index, sample_index)`. The index is
# the raw sample's, not the coalesced run's, so a reference to it survives the
# zoom that changes how the runs fold.
function _strip_sample_hit(g, x::Integer, y::Integer)
    for (index, s) in g.series
        s isa ChartStripSeries || continue
        band = _strip_band(g, index)
        band === nothing && continue
        (band[1] <= y <= band[2]) || continue
        k = _strip_sample_at(g, s, to_data(g.xs, x))
        k === nothing || return (index, k)
    end
    nothing
end

# Which sample holds at a time, bounded at the drawn end so a click only counts
# where something is actually painted — past an explicit `x_end` the band is
# empty, and the click means the series instead.
function _strip_sample_at(g, s::ChartStripSeries, at::Real)
    x = s.x
    n = min(length(x), length(s.values))
    n >= 1 || return nothing
    (Float64(at) < Float64(x[1]) || Float64(at) > _strip_end(s, g.view)) && return nothing
    k = searchsortedlast(x, at)
    k < 1 ? nothing : min(k, n)
end

# How many shades a folded scatter cloud is drawn in. Quantizing the density is
# what lets neighbouring cells of equal darkness merge into one band.
const _DENSITY_LEVELS = 8

"""
    _series_points(g, index, series) -> Vector{Tuple{Int,Int}}

The series' decimated pixel points, computed once per layout.
"""
_series_points(g, index::Int, s::ChartLineSeries) =
    get!(() -> _line_points(g, s), g.point_cache, index)

_hit_points(g, index::Int, s::ChartLineSeries) = _series_points(g, index, s)
_series_points(g, index::Int, s::ChartFunctionSeries) =
    get!(() -> _compute_function_points(g, index, s), g.point_cache, index)
_hit_points(g, index::Int, s::ChartFunctionSeries) = _series_points(g, index, s)
_hit_points(g, index::Int, s::ChartScatterSeries) =
    get!(() -> _scatter_points(g, s), g.point_cache, index)

function _scatter_points(g, s::ChartScatterSeries)
    out = Tuple{Int,Int}[]
    x = get_series_x(s)
    n = min(length(x), length(s.y))
    # A folded cloud draws no individual markers, so there is nothing to snap
    # to — and scanning a million points on every pointer move would not do.
    n > g.style.scatter_fold_threshold && return out
    ox, oy = g.plot_x, g.plot_y
    seen = Set{Tuple{Int,Int}}()
    @inbounds for i in 1:n
        xv = x[i]; yv = Float64(s.y[i])
        (isfinite(xv) && isfinite(yv)) || continue
        pt = (round(Int, to_pixel(g.xs, xv)) - ox, round(Int, to_pixel(g.ys, yv)) - oy)
        pt in seen || (push!(seen, pt); push!(out, pt))
    end
    out
end
_hit_points(g, ::Int, ::Any) = Tuple{Int,Int}[]

# Fragment of `ChartModule`.
#
# The chart document domain: a `Chart` holds a list of data series, two axes, a
# legend and a style. This file is **pure semantic content** — everything here
# serializes. Transient view state (the zoom window, the cursor, an in-progress
# drag) lives on `ChartPlot` in `ChartPlot.jl`, which is projection
# output, exactly as `GraphLayout` holds geometry outside `GraphGraph`.
#
# Series data is held as whole column vectors, one reactive cell per column: a
# column is bulk numeric leaf data, not navigable structure, so per-point cells
# would cost ~88 bytes each and buy nothing. Reassigning a column is what makes a
# chart repaint. Any `AbstractVector{<:Real}` works, so a data-frame column can be
# handed straight to a series without this package depending on DataFrames.
#
# Two axis families:
# - **XY** (`ChartAxis` on x) carries `ChartLineSeries`, `ChartScatterSeries`,
#   `ChartHistogramSeries` and `ChartStripSeries`, which may be mixed on one chart.
# - **Category** (`ChartCategoryAxis` on x) carries `ChartBarSeries`.
using ..KernelModule
using ..PlatformModule



@domain Chart

"""
Common supertype of every data series a `Chart` can hold.
"""
abstract type ChartSeries <: ChartDocument end

# ── Style ────────────────────────────────────────────────────────────────
# The colour and marker cycles themselves live in `PlotModule`, beside the
# plot arithmetic: a sequence chart hands colours out by the same rule.

"""
Chart-wide visual style. Every field defaults, so `ChartStyle()` constructs and a
chart only names what it overrides. A `nothing` color/font means "take the
projection's theme default", resolved at print time rather than baked in here.
So a `nothing` `color_cycle`, the default, takes the `series_colors` of the
theme, which follow the colour settings of the appearance.

`marker_limit`, `scatter_fold_threshold` and `bin_fold_px` are the scalability
knobs: how many visible points of a line still get individual markers (a line
series of `draw_style = :none` draws all of its markers), when a scatter cloud
folds to a density grid, and how narrow a bar/bin may get before adjacent ones
fold into an envelope.
"""
@document struct ChartStyle <: ChartDocument
    background::Any = nothing
    plot_background::Any = nothing
    grid_color::Any = nothing
    title_color::Any = nothing
    title_font::Any = nothing
    axis_font::Any = nothing
    legend_font::Any = nothing
    color_cycle::Any = nothing
    symbol_cycle::Any = default_symbol_cycle()
    marker_limit::Int = 64
    scatter_fold_threshold::Int = 10_000
    bin_fold_px::Int = 2
end

# ── Axes ─────────────────────────────────────────────────────────────────

"""
A numeric axis. `min`/`max` are `nothing` for auto-ranging from the data (with
the usual padding), a number to pin that end. `grid` is `:none`, `:major` or
`:all`. `names` is `nothing`, or a name for each whole number from 1: the axis
then puts its ticks at the whole numbers that have a name, each with its name, as
many as fit, and a readout gives the name of the nearest whole number.

A line or scatter series whose `x` holds `Date` or `DateTime` values makes the x
axis a time axis by itself: the room between two points is the time between them,
and the ticks fall on whole days, months or years. `min` and `max` of a time axis
are dates. Give `names` only for places that are no dates.

Use it to set the range, the title and the grid of a numeric axis of a chart, and
to name the places of a line, such as the files or the runs that its points
follow.

# Example

    chart_1 = Chart("Sales", [ChartLineSeries("2025", 1:12, rand(12))];
                    y_axis = ChartAxis(title = "units", min = 0, max = 1))
    open_pane!(chart_1; title = "Sales")
    chart_2 = Chart("Runs", [ChartLineSeries("time", 1:3, [4.0, 3.5, 3.6])];
                    x_axis = ChartAxis(names = ["first", "second", "third"], min = 0.5, max = 3.5))
    open_pane!(chart_2; title = "Runs")
    using Dates
    chart_3 = Chart("Repaired", [ChartLineSeries("repaired", [Date(2026, 11, 18), Date(2026, 11, 25)], [1, 3])];
                    x_axis = ChartAxis(min = Date(2026, 11, 15), max = Date(2026, 12, 1)))

See also `Chart`, which holds it, and `ChartCategoryAxis`.

For the assistant.
"""
@document struct ChartAxis <: ChartDocument
    title::String = ""
    min::Any = nothing
    max::Any = nothing
    log::Bool = false
    grid::Symbol = :major
    show_title::Bool = true
    show_labels::Bool = true
    names::Any = nothing
end

"""
A categorical axis: one slot per entry of `categories`. Bars occupy the slots;
the axis coordinate is the category index, so zoom and pan work on index space
just as they do on a numeric axis.

Use it to name the groups on the axis of a chart of bars.

# Example

    chart_1 = Chart("Fruit", [ChartBarSeries("sold", [5, 8, 3])];
                    x_axis = ChartCategoryAxis(categories = ["apple", "pear", "plum"]))
    open_pane!(chart_1; title = "Fruit")

See also `Chart`, which holds it, and `ChartAxis`.

For the assistant.
"""
@document struct ChartCategoryAxis <: ChartDocument
    title::String = ""
    categories::Any = String[]
    wrap_labels::Bool = true
    show_title::Bool = true
    show_labels::Bool = true
end

# ── Legend ───────────────────────────────────────────────────────────────

"""
The legend box. `position` is `:inside`, `:above`, `:below`, `:left` or
`:right`; `anchor` is one of the eight compass points, placing the box within
whichever strip `position` reserved. `sort` switches item order from the series
order to a dictionary sort of the labels. The rows of a chart of only strips or of
only a matrix fill its plot, so an `:inside` legend of such a chart goes below it.

Use it to place the box that names the series of a chart.

# Example

    chart_1 = Chart("Sales", [ChartLineSeries("2025", 1:12, rand(12))];
                    legend = ChartLegend(position = :below))
    open_pane!(chart_1; title = "Sales")

See also `Chart`, which holds it, and `ChartAxis`.

For the assistant.
"""
@document struct ChartLegend <: ChartDocument
    visible::Bool = true
    position::Symbol = :inside
    anchor::Symbol = :north
    border::Bool = false
    sort::Bool = false
end

# ── Series ───────────────────────────────────────────────────────────────

"""
A line series over paired `x`/`y` columns. `x` holds numbers, or `Date` or
`DateTime` values for a line over time, which puts the series on a time axis.

`sorted` records that `x` ascends, which lets the projection binary-search the
visible index range instead of scanning the column. `draw_style` is `:none`,
`:linear`, `:pins`, `:steps_post`, `:steps_pre` or `:steps_mid`; `line_style` is
`:solid`, `:dotted` or `:dashed`. A `nothing` `color` takes the next entry of the
chart's color cycle.

`lower` and `upper` are an interval around each value, such as a confidence
interval of a mean: columns as long as `y`, or `nothing` for none. A value with
no interval holds `NaN` in both. `interval_style` says how it draws: `:whisker`,
a vertical line with caps at each point, or `:band`, a lighter area under the
line between the two bounds. The range of the y axis holds the intervals.

Use it to draw a value that changes along x: a trend, a measure over time, a
mean with its interval.

# Example

    chart_1 = Chart("Sales", [ChartLineSeries("2025", 1:12, rand(12); symbol = :circle)])
    open_pane!(chart_1; title = "Sales")

    means = [0.10, 0.17, 0.18, 0.14]
    chart_2 = Chart("Throughput", [ChartLineSeries("pure", [0.1, 0.3, 0.5, 1.0], means;
                                                   lower = means .- 0.01, upper = means .+ 0.01)])

    using Dates
    days = [Date(2026, 11, 18), Date(2026, 11, 20), Date(2026, 11, 23)]
    chart_3 = Chart("Repaired", [ChartLineSeries("repaired", days, [1, 2, 3]; symbol = :circle)])

See also `Chart`, which holds it, and `ChartScatterSeries`.

For the assistant.
"""
@document struct ChartLineSeries <: ChartSeries
    label::String
    x::Any
    y::Any
    sorted::Bool = true
    draw_style::Symbol = :linear
    line_style::Symbol = :solid
    line_width::Int = 1
    symbol::Symbol = :none
    symbol_size::Int = 4
    color::Any = nothing
    visible::Bool = true
    lower::Any = nothing
    upper::Any = nothing
    interval_style::Symbol = :whisker
    links::Any = nothing
end

"""
    CHART_INTERVAL_STYLES

How the interval of a value of a `ChartLineSeries` draws: `:whisker`, a vertical
line with caps at each point, and `:band`, a lighter area between the bounds.
"""
const CHART_INTERVAL_STYLES = (:whisker, :band)

# The columns positional, the styling by keyword — the shape anyone actually
# writes. The macro generates either all-positional or all-keyword, never the
# mix, so this is hand-written (as `GraphEdge` is); the typed arguments keep it
# strictly more specific than the generated arity-3 form.
function ChartLineSeries(label::AbstractString, x::AbstractVector, y::AbstractVector;
                         sorted::Bool=issorted(x), draw_style::Symbol=:linear,
                         line_style::Symbol=:solid, line_width::Integer=1,
                         symbol::Symbol=:none, symbol_size::Integer=4,
                         color=nothing, visible::Bool=true,
                         lower=nothing, upper=nothing, interval_style::Symbol=:whisker,
                         links=nothing)
    interval_style in CHART_INTERVAL_STYLES ||
        throw(ArgumentError("an interval draws as one of $(CHART_INTERVAL_STYLES), not $(repr(interval_style))"))
    ChartLineSeries(String(label), x, y, sorted, draw_style, line_style,
                    Int(line_width), symbol, Int(symbol_size), color, visible,
                    lower, upper, interval_style, links, nothing)
end

"""
A scatter series over paired `x`/`y` columns: markers only, no connecting line.
`x` holds numbers, or `Date` or `DateTime` values, which put the series on a time
axis.
Above the style's `scatter_fold_threshold` visible points the projection folds
the cloud into a density grid instead of drawing one marker per point.

`lower` and `upper` are an interval around each value, drawn as a whisker at
each point, as for a `ChartLineSeries`.

Use it to draw a cloud of points: it shows how two measures relate.

# Example

    chart_1 = Chart("Delay and size", [ChartScatterSeries("runs", rand(50), rand(50))])
    open_pane!(chart_1; title = "Delay")

See also `Chart`, which holds it, and `ChartLineSeries`.

For the assistant.
"""
@document struct ChartScatterSeries <: ChartSeries
    label::String
    x::Any
    y::Any
    symbol::Symbol = :circle
    symbol_size::Int = 4
    color::Any = nothing
    visible::Bool = true
    lower::Any = nothing
    upper::Any = nothing
    links::Any = nothing
end

function ChartScatterSeries(label::AbstractString, x::AbstractVector, y::AbstractVector;
                            symbol::Symbol=:circle, symbol_size::Integer=4,
                            color=nothing, visible::Bool=true, lower=nothing, upper=nothing,
                            links=nothing)
    ChartScatterSeries(String(label), x, y, symbol, Int(symbol_size), color, visible, lower, upper,
                       links, nothing)
end

"""
    ChartFunctionSeries(label, callable; x_range = nothing, sample_count = 200,
                        line_style = :solid, line_width = 1, color = nothing, visible = true)

A function drawn as a line: `callable` is anything that takes one number and
answers one, a Julia function, a formula of a sheet or a callable object. The
chart calls it at `sample_count` points, evenly spaced over the x window that the
plot shows, in each print, and again at each new window such as a zoom, so a zoom
shows more detail.

The x window comes from the other visible series, and a series with an `x_range`,
a pair `(lower, upper)`, draws only the part of the window inside it. A function
series alone needs an `x_range`. The y range of the chart holds the curve.

A call that raises, or a value that is no real number, stops the samples: the
series then draws no line and keeps its legend entry, which says why after the
label. A function series has no sample to select.

Use it to draw a closed form against measured points.

# Example

    chart_1 = Chart("Sine", [ChartFunctionSeries("sin", sin; x_range = (0, 2π))])
    open_pane!(chart_1; title = "Sine")

See also `Chart`, which holds it, and `ChartLineSeries`.

For the assistant.
"""
@document struct ChartFunctionSeries <: ChartSeries
    label::String
    callable::Any
    x_range::Any = nothing
    sample_count::Int = 200
    line_style::Symbol = :solid
    line_width::Int = 1
    color::Any = nothing
    visible::Bool = true
end

function ChartFunctionSeries(label::AbstractString, callable; x_range=nothing, sample_count::Integer=200,
                             line_style::Symbol=:solid, line_width::Integer=1,
                             color=nothing, visible::Bool=true)
    range = nothing
    if x_range !== nothing
        (length(x_range) == 2 && all(bound -> bound isa Real, x_range) && x_range[1] < x_range[2]) ||
            throw(ArgumentError("x_range is a pair (lower, upper) of numbers with lower below upper, " *
                                "not $(repr(x_range))"))
        range = (Float64(x_range[1]), Float64(x_range[2]))
    end
    sample_count >= 2 || throw(ArgumentError("a function series needs at least 2 samples, not $sample_count"))
    ChartFunctionSeries(String(label), callable, range, Int(sample_count), line_style,
                        Int(line_width), color, visible, nothing)
end

"""
A bar series: one value per category of the chart's `ChartCategoryAxis`. How
several bar series share a category slot is the chart's `bar_placement`.

Use it to draw one bar for each category: it compares a value between groups.

# Example

    chart_1 = Chart("Fruit", [ChartBarSeries("sold", [5, 8, 3])];
                    x_axis = ChartCategoryAxis(categories = ["apple", "pear", "plum"]))
    open_pane!(chart_1; title = "Fruit")

See also `Chart`, `ChartCategoryAxis` and `ChartHistogramSeries`.

For the assistant.
"""
@document struct ChartBarSeries <: ChartSeries
    label::String
    values::Any
    color::Any = nothing
    visible::Bool = true
end

"""
    ChartPieSeries(label, categories, values; colors = nothing, visible = true)

A pie series: one slice for each entry of `categories`, as large as its entry of
`values` of the total. A chart of pie series draws no axes; the first visible
pie series fills the plot, from the top, clockwise. `colors` gives a colour to
each slice, or `nothing` for the colour cycle of the chart. A value that is not
finite or below zero draws no slice.

Use it to draw the share of each part in a whole.

# Example

    chart_1 = Chart("Share", [ChartPieSeries("fruit", ["apple", "pear", "plum"], [5, 8, 3])])
    open_pane!(chart_1; title = "Share")

See also `Chart`, which holds it, and `ChartBarSeries`.

For the assistant.
"""
@document struct ChartPieSeries <: ChartSeries
    label::String
    categories::Any
    values::Any
    colors::Any = nothing
    visible::Bool = true
end

ChartPieSeries(label::AbstractString, categories::AbstractVector, values::AbstractVector;
               colors = nothing, visible::Bool = true) =
    ChartPieSeries(String(label), categories, values, colors, visible, nothing)

"""
A histogram series: `binedges` holds `n+1` ascending edges, `binvalues` the `n`
per-bin values, and `underflows`/`overflows` the weight outside the outermost
edges (drawn as extra cells when `show_overflow`).

`cumulative` and `density` select the four value transforms — raw count, density
(value per unit width per total weight), running sum, and CDF.

`ChartHistogramSeries(label, values; nbins)` bins a raw sample column instead.

Use it to draw how the values of a sample spread over equal bins.

# Example

    chart_1 = Chart("Delays", [ChartHistogramSeries("delay", randn(500); nbins = 20)])
    open_pane!(chart_1; title = "Delays")

See also `Chart`, which holds it, and `ChartBarSeries`.

For the assistant.
"""
@document struct ChartHistogramSeries <: ChartSeries
    label::String
    binedges::Any
    binvalues::Any
    underflows::Float64 = 0.0
    overflows::Float64 = 0.0
    draw::Symbol = :solid
    cumulative::Bool = false
    density::Bool = false
    show_overflow::Bool = false
    color::Any = nothing
    visible::Bool = true
end

function ChartBarSeries(label::AbstractString, values::AbstractVector;
                        color=nothing, visible::Bool=true)
    ChartBarSeries(String(label), values, color, visible, nothing)
end

function ChartHistogramSeries(label::AbstractString, binedges::AbstractVector,
                              binvalues::AbstractVector;
                              underflows::Real=0.0, overflows::Real=0.0,
                              draw::Symbol=:solid, cumulative::Bool=false,
                              density::Bool=false, show_overflow::Bool=false,
                              color=nothing, visible::Bool=true)
    ChartHistogramSeries(String(label), binedges, binvalues,
                         Float64(underflows), Float64(overflows), draw,
                         cumulative, density, show_overflow, color, visible, nothing)
end

"""
    ChartHistogramSeries(label, values; nbins=20)

Bin a raw sample column into `nbins` equal-width bins. Arity 2, so it never
collides with the edges-and-values form above.
"""
function ChartHistogramSeries(label::AbstractString, values::AbstractVector; nbins::Integer=20)
    edges, counts = compute_bin_values(values, nbins)
    ChartHistogramSeries(String(label), edges, counts)
end

"""
A strip series: a column of enumerated values — usually the states of a machine
— over an ascending time column, drawn as a band of colored segments. Segment
`i` spans `[x[i], x[i+1])`, so a value holds until the next sample replaces it.

`values` holds 1-based codes into the `states` name table; a code outside the
table is drawn and labelled as its own number. `x_end` ends the last segment,
which otherwise runs to the edge of the view — a state persists until something
ends it. `state_colors`, when given, replaces the color a code would take from
the chart's cycle.

`x` must ascend, non-strictly: equal adjacent times are legal (a machine can
pass through a state within one dispatch) and fold away. Nothing recovers a
column that does not ascend — the clipping and the hit-testing both binary-search
it — so the convenience constructors check, and a series built through the
generated all-positional form is the caller's responsibility.
"""
@document struct ChartStripSeries <: ChartSeries
    label::String
    x::Any
    values::Any
    states::Any = String[]
    x_end::Any = nothing
    state_colors::Any = nothing
    show_labels::Bool = true
    draw_edges::Bool = false
    color::Any = nothing
    visible::Bool = true
    links::Any = nothing
end

"""
    ChartStripSeries(label, x, values; states, x_end, …)

`values` may be the codes themselves, or the state names: a column of strings or
symbols is pooled into codes and a `states` table in order of first appearance,
the same convenience `ChartHistogramSeries(label, values; nbins)` offers over
raw samples.
"""
function ChartStripSeries(label::AbstractString, x::AbstractVector, values::AbstractVector;
                          states=nothing, x_end=nothing, state_colors=nothing,
                          show_labels::Bool=true, draw_edges::Bool=false,
                          color=nothing, visible::Bool=true, links=nothing)
    issorted(x) || throw(ArgumentError("ChartStripSeries needs an ascending x column"))
    if x_end !== nothing && !isempty(x) && x_end < last(x)
        throw(ArgumentError("ChartStripSeries x_end must not precede the last sample"))
    end
    codes, pooled = _strip_codes(values)
    ChartStripSeries(String(label), x, codes,
                     states === nothing ? pooled : states,
                     x_end, state_colors, show_labels, draw_edges,
                     color, visible, links, nothing)
end

# A named column pools; a code column is handed through untouched, so a
# million-sample trace is not copied to be wrapped in a series.
_strip_named_column(values::AbstractVector) =
    eltype(values) <: Union{AbstractString, Symbol} ||
    (!isempty(values) && !(eltype(values) <: Integer) &&
     first(values) isa Union{AbstractString, Symbol})

function _strip_codes(values::AbstractVector)
    _strip_named_column(values) || return (values, String[])
    table = String[]
    index = Dict{String, Int}()
    codes = Vector{Int}(undef, length(values))
    for (i, value) in enumerate(values)
        name = String(string(value))
        codes[i] = get!(index, name) do
            push!(table, name)
            length(table)
        end
    end
    (codes, table)
end

"""
    strip_state_name(series, code) -> String

What a code is called: its entry in the series' `states`, or its own number when
the table does not reach it — a truncated table degrades visibly instead of
erroring.
"""
function strip_state_name(series::ChartStripSeries, code)
    states = series.states
    c = Int(code)
    (1 <= c <= length(states)) ? String(states[c]) : string(c)
end

"""
    strip_state_color(series, code, cycle) -> StyleColor

The color of a state: the series' own `state_colors` entry, else the cycle
entry for that code. Colors follow the code rather than the series, so the same
state reads the same across every strip on the chart.
"""
function strip_state_color(series::ChartStripSeries, code, cycle)
    c = Int(code)
    own = series.state_colors
    own !== nothing && 1 <= c <= length(own) && return own[c]
    get_series_color(nothing, c, cycle)
end

"""
A matrix series: a grid of cells, one row for each entry of `rows` and one column
for each category of the chart's `ChartCategoryAxis`. The shade of a cell gives
its value: a light tint of the series colour at `min`, the full colour at `max`.
`min` and `max` are `nothing` to fit the values; `log` shades by the logarithm
of the value.

`values` holds one vector for each row, with one value for each column. A value
that is `nothing`, `missing` or not finite is an empty cell: it draws nothing and
a click there selects no cell. `labels`, when given, holds a text for each cell in
the same shape, which the cell shows when it fits, and `links` a link for each
cell (see `find_chart_sample_link`). A matrix can also be given as an
`AbstractMatrix`, which the constructor turns into rows.

The first row is on top, and the y axis names the rows. A chart draws its first
visible matrix series.

Use it to show a value for each pair of two categories, such as a count for each
test and each group of results.

# Example

    chart_1 = Chart("Moved values",
                    [ChartMatrixSeries("count", ["test a", "test b"], [[3, nothing], [12, 1]])];
                    x_axis = ChartCategoryAxis(categories = ["nav", "queueLength"]))
    open_pane!(chart_1; title = "Moved values")

See also `Chart`, `ChartCategoryAxis` and `ChartBarSeries`.

For the assistant.
"""
@document struct ChartMatrixSeries <: ChartSeries
    label::String
    rows::Any
    values::Any
    labels::Any = nothing
    min::Any = nothing
    max::Any = nothing
    log::Bool = false
    show_labels::Bool = true
    color::Any = nothing
    visible::Bool = true
    links::Any = nothing
end

function ChartMatrixSeries(label::AbstractString, rows::AbstractVector, values;
                           labels = nothing, min = nothing, max = nothing, log::Bool = false,
                           show_labels::Bool = true, color = nothing, visible::Bool = true,
                           links = nothing)
    ChartMatrixSeries(String(label), rows, _get_matrix_rows(values),
                      labels === nothing ? nothing : _get_matrix_rows(labels),
                      min, max, log, show_labels, color, visible,
                      links === nothing ? nothing : _get_matrix_rows(links), nothing)
end

# The rows of a matrix: a vector of rows as it is, and an `AbstractMatrix` as one
# vector for each of its rows.
_get_matrix_rows(values::AbstractMatrix) = [collect(values[r, :]) for r in axes(values, 1)]
_get_matrix_rows(values) = values

# The value of the cell at `row` and `column` as a finite `Float64`, or `nothing`
# for an empty cell or a place outside the matrix.
function _find_matrix_value(series::ChartMatrixSeries, row::Integer, column::Integer)
    values = series.values
    (1 <= row <= length(values)) || return nothing
    line = values[row]
    (line isa AbstractVector && 1 <= column <= length(line)) || return nothing
    value = line[column]
    value isa Real || return nothing
    number = Float64(value)
    isfinite(number) ? number : nothing
end

# The text of the cell at `row` and `column`, or `""` when it has none.
function _get_matrix_label(series::ChartMatrixSeries, row::Integer, column::Integer)
    labels = series.labels
    (labels === nothing || !(1 <= row <= length(labels))) && return ""
    line = labels[row]
    (line isa AbstractVector && 1 <= column <= length(line)) || return ""
    text = line[column]
    text === nothing ? "" : string(text)
end

# A cell of a matrix is one sample. Its index counts down the rows first, as a
# `Matrix` of Julia does, so the series alone decodes it: `rows` gives the stride.
_get_matrix_sample_index(series::ChartMatrixSeries, row::Integer, column::Integer) =
    (column - 1) * length(series.rows) + row

function _get_matrix_cell(series::ChartMatrixSeries, index::Integer)
    count = length(series.rows)
    (count >= 1 && index >= 1) || return nothing
    (mod(index - 1, count) + 1, div(index - 1, count) + 1)
end

# The values that the shades span: `min` and `max` of the series, or else the
# least and the greatest value of the cells. A log scale spans the positive
# values only. `nothing` when no cell has such a value.
function _compute_matrix_range(series::ChartMatrixSeries)
    lower = series.min === nothing ? Inf : Float64(series.min)
    upper = series.max === nothing ? -Inf : Float64(series.max)
    if series.min === nothing || series.max === nothing
        for line in series.values
            line isa AbstractVector || continue
            for value in line
                value isa Real || continue
                number = Float64(value)
                (isfinite(number) && (!series.log || number > 0)) || continue
                series.min === nothing && (lower = Base.min(lower, number))
                series.max === nothing && (upper = Base.max(upper, number))
            end
        end
    end
    (isfinite(lower) && isfinite(upper)) || return nothing
    series.log && lower <= 0 && return nothing
    (lower, Base.max(lower, upper))
end

# The shade of `value`, from 1 (the tint at the lower end) to `levels` (the full
# colour). A value at or below the lower end, or not positive on a log scale,
# takes 1.
function _get_matrix_level(value::Float64, range, log::Bool, levels::Integer)
    lower, upper = range
    upper > lower || return levels
    if log
        value <= 0 && return 1
        fraction = (log10(value) - log10(lower)) / (log10(upper) - log10(lower))
    else
        fraction = (value - lower) / (upper - lower)
    end
    clamp(1 + floor(Int, fraction * levels), 1, levels)
end

# ── Chart ────────────────────────────────────────────────────────────────

"""
A chart: a title, a list of `ChartSeries` (the order is both the draw order and
the legend order), the two axes, the legend and the style.

The bar fields are chart-wide because placement is a property of how the series
share a category slot, not of any one series: `:aligned` gives each series its
own sub-slot, `:overlap` offsets them by half a bar, `:infront` draws them over
each other from the baseline, and `:stacked` sums them.

Use it to draw data for the person: it shows one or more series with a title, axes and a legend.

# Example

    open_pane!(Chart("Sales", [ChartLineSeries("2025", 1:12, rand(12))]); title = "Sales")

See also `ChartLineSeries`, `ChartBarSeries` and `ChartAxis`.

For the assistant.
"""
@document struct Chart <: ChartDocument
    title::String
    series::CellVector = CellVector()
    x_axis::Any = ChartAxis()
    y_axis::Any = ChartAxis()
    legend::Any = ChartLegend()
    style::Any = ChartStyle()
    bar_placement::Symbol = :aligned
    bar_baseline::Float64 = 0.0
    bar_baseline_color::Any = nothing
end

function Chart(title::AbstractString, series::AbstractVector;
               x_axis=ChartAxis(), y_axis=ChartAxis(),
               legend=ChartLegend(), style=ChartStyle(),
               bar_placement::Symbol=:aligned, bar_baseline::Real=0.0,
               bar_baseline_color=nothing)
    Chart(String(title), CellVector(series), x_axis, y_axis, legend, style,
          bar_placement, Float64(bar_baseline), bar_baseline_color, nothing)
end

# A chart is data that a person reads and changes, so its duplicate is a copy of
# it: a chart of its own, with its axes, its legend, its style and its series. A
# function series holds a function, which a copy can not own, so a duplicate shares
# the series and draws the same function. The plot that draws a chart is no data,
# and has no duplicate.
has_document_duplicate(::Union{Chart, ChartAxis, ChartCategoryAxis, ChartLegend, ChartStyle,
                               ChartLineSeries, ChartScatterSeries, ChartBarSeries, ChartPieSeries,
                               ChartHistogramSeries, ChartStripSeries}) = true

# The title of a chart is its name, so a tab that shows the chart has that name.
get_document_title(chart::Chart) = isempty(chart.title) ? nothing : chart.title

# What a chart holds now: the number of its series, which a reader needs first, and
# its title.
function describe_document(chart::Chart)
    count = length(chart.series)
    "a chart of " * string(count) * " series" * (isempty(chart.title) ? "" : ", " * chart.title)
end

# ── Family traits ────────────────────────────────────────────────────────

"""
    get_chart_series_family(series) -> :xy | :category | :unknown

Which axis family a series needs on x. The projection leaves out a series
whose family does not match the chart's x axis, and the frame still draws,
rather than throwing.
"""
get_chart_series_family(::Any) = :unknown
get_chart_series_family(::ChartLineSeries) = :xy
get_chart_series_family(::ChartScatterSeries) = :xy
get_chart_series_family(::ChartFunctionSeries) = :xy
get_chart_series_family(::ChartHistogramSeries) = :xy
get_chart_series_family(::ChartStripSeries) = :xy
get_chart_series_family(::ChartBarSeries) = :category
get_chart_series_family(::ChartMatrixSeries) = :category
get_chart_series_family(::ChartPieSeries) = :pie

"""
    get_chart_axis_family(axis) -> :xy | :category | :unknown

The counterpart of [`get_chart_series_family`](@ref) for an x axis.
"""
get_chart_axis_family(::Any) = :unknown
get_chart_axis_family(::ChartAxis) = :xy
get_chart_axis_family(::ChartCategoryAxis) = :category

# ── Plot coordinates ─────────────────────────────────────────────────────

"""
    get_plot_coordinate(value) -> Float64

The place of an x value on the axis of a plot: a number as itself, and a `Date` or
a `DateTime` as the milliseconds of `DateTime(value)`, which a `Float64` holds
exactly. Every read of x in a chart goes through it.
"""
get_plot_coordinate(value::Real) = Float64(value)
get_plot_coordinate(value::Union{Dates.Date,Dates.DateTime}) = Float64(Dates.value(Dates.DateTime(value)))

# Whether the elements of `column` are dates. The element type says it, and for a
# column whose element type says nothing, such as the `Vector{Any}` that a `.pred`
# file reads, its first element does: the test walks no other value.
is_date_column(column) =
    eltype(column) <: Union{Dates.Date,Dates.DateTime} ||
    (!isconcretetype(eltype(column)) && !isempty(column) &&
     first(column) isa Union{Dates.Date,Dates.DateTime})

# The plot coordinates of a column of dates, read from the column at each access:
# a copy of the column per print would cost memory in proportion to its length.
struct ChartDateColumn{C} <: AbstractVector{Float64}
    column::C
end

Base.size(c::ChartDateColumn) = size(c.column)
Base.IndexStyle(::Type{<:ChartDateColumn}) = IndexLinear()
Base.@propagate_inbounds Base.getindex(c::ChartDateColumn, i::Int) = get_plot_coordinate(c.column[i])

"""
    get_series_x(series) -> AbstractVector

The x column of a line or scatter series as plot coordinates: the column itself
when it holds numbers, and a lazy view of it when it holds dates.
"""
get_series_x(s::Union{ChartLineSeries,ChartScatterSeries}) = is_date_column(s.x) ? ChartDateColumn(s.x) : s.x

# ── Samples ──────────────────────────────────────────────────────────────

"""
    get_chart_sample(series, index) -> value | nothing

What the `index`-th sample of a series is: the `(x, y)` pair of a line or
scatter point, the `(lower, upper, value)` of a histogram bin, the value of a
bar. `nothing` when the index is out of range.

This is what a `ChartSampleReferenceStep` evaluates to — every reference in the
tree descends to a value, and this is a sample's. A step whose index is out of
range reaches no place.
"""
get_chart_sample(::Any, ::Integer) = nothing

function get_chart_sample(s::Union{ChartLineSeries, ChartScatterSeries}, index::Integer)
    x = get_series_x(s)
    n = min(length(x), length(s.y))
    (1 <= index <= n) || return nothing
    (Float64(x[index]), Float64(s.y[index]))
end

function get_chart_sample(s::ChartBarSeries, index::Integer)
    (1 <= index <= length(s.values)) || return nothing
    Float64(s.values[index])
end

function get_chart_sample(s::ChartHistogramSeries, index::Integer)
    (1 <= index <= min(length(s.binvalues), length(s.binedges) - 1)) || return nothing
    (Float64(s.binedges[index]), Float64(s.binedges[index+1]), Float64(s.binvalues[index]))
end

# The extent evaluated here is the one in the data, not the one on screen: the
# last segment is drawn out to the end of the view, but a reference must not
# evaluate differently as someone zooms.
function get_chart_sample(s::ChartStripSeries, index::Integer)
    n = min(length(s.x), length(s.values))
    (1 <= index <= n) || return nothing
    lower = Float64(s.x[index])
    upper = index < n ? Float64(s.x[index + 1]) :
            (s.x_end === nothing ? lower : Float64(s.x_end))
    (lower, upper, strip_state_name(s, s.values[index]))
end

# A cell is `(row, column, value)`; an empty cell is no sample.
function get_chart_sample(s::ChartMatrixSeries, index::Integer)
    cell = _get_matrix_cell(s, index)
    cell === nothing && return nothing
    value = _find_matrix_value(s, cell...)
    value === nothing ? nothing : (cell[1], cell[2], value)
end

"""
    find_chart_sample_link(series, index) -> String | nothing

The link of the `index`-th sample of a series, or `nothing` when it has none. The
`links` of a line, scatter or strip series hold one text or `nothing` for each
sample; the `links` of a matrix series hold one row of them for each row, as its
`values` do. A link is the target of a Markdown link: an absolute address such as
`file:///home/me/report.pred` or `git+file:///home/me/project#3fa2c1d`, or a path
that the page resolves. Ctrl+click on the sample follows it, and Ctrl+Shift+click
opens it in a new tab.

Use it to read where a sample of a chart leads.

# Example

    chart_1 = Chart("Steps", [ChartScatterSeries("step", [1, 2], [31, 1];
                                                 links = ["file:///tmp/step-1.pred", nothing])])
    find_chart_sample_link(chart_1.series[1], 1)   # "file:///tmp/step-1.pred"

See also `Chart`, `ChartScatterSeries` and `ChartMatrixSeries`.

For the assistant.
"""
function find_chart_sample_link end

find_chart_sample_link(::Any, ::Integer) = nothing

function find_chart_sample_link(s::Union{ChartLineSeries,ChartScatterSeries,ChartStripSeries},
                                index::Integer)
    _find_link_text(s.links, index)
end

function find_chart_sample_link(s::ChartMatrixSeries, index::Integer)
    cell = _get_matrix_cell(s, index)
    (cell === nothing || s.links === nothing || !(1 <= cell[1] <= length(s.links))) && return nothing
    _find_link_text(s.links[cell[1]], cell[2])
end

# The text at `index` of `links` when it is a text that is not empty.
function _find_link_text(links, index::Integer)
    (links isa AbstractVector && 1 <= index <= length(links)) || return nothing
    link = links[index]
    (link isa AbstractString && !isempty(link)) ? String(link) : nothing
end

# The step type is domain-agnostic; what a sample *is* depends on the series
# holding it, so the evaluation lives here rather than in the step's own file. A
# sample is never `nothing`, so `nothing` from `get_chart_sample` is a miss.
function ReferenceModule.evaluate_reference_step(step::ChartSampleReferenceStep, document, default)
    sample = get_chart_sample(document, step.index)
    sample === nothing ? default : sample
end

"""
    make_chart_sample_reference(chart, series_index, sample_index) -> Reference

The reference naming one sample of one series, fully typed.
"""
function make_chart_sample_reference(chart::Chart, series_index::Integer, sample_index::Integer)
    # Built structurally rather than through the `@reference` DSL: the DSL reads
    # a lowercase `::t` as a runtime type and cannot then continue into an
    # extension step. Annotating against the chart fills in every node's type,
    # including the sample's own, which is whatever `get_chart_sample` returns.
    annotate_reference_types(chart,
        ConcreteReference(FieldReferenceStep("series"),
            ConcreteReference(ElementReferenceStep(series_index),
                ConcreteReference(ChartSampleReferenceStep(sample_index),
                                  EmptyReference()))))
end

"""
    get_selected_sample(chart) -> (series_index, sample_index) | nothing

Which sample the chart's selection names, or `nothing` when it names something
coarser.
"""
function get_selected_sample(chart::Chart)
    reference = chart.selection
    reference === nothing && return nothing
    n = length(chart.series)
    @reference_case reference begin
        ::Chart.series[i].sample(k) => (1 <= i <= n ? (i, k) : nothing)
        __ => nothing
    end
end

# ── Parts, selection and navigation ──────────────────────────────────────
#
# A chart is a document like any other, so its parts are selectable and the
# selection moves with the editor's own navigation keys. The parts are the
# things that are actually on screen — the title, the two axes, the legend and
# each series — in the order they read: chrome first, then the data.
#
# `style` is deliberately not among them. It has no region on the canvas, so a
# selection landing there would have nothing to show; it is reached through a
# property inspector instead.

_chart_field_reference(chart::Chart, field::AbstractString) =
    annotate_reference_types(chart,
        ConcreteReference(FieldReferenceStep(field), EmptyReference()))

_chart_series_reference(chart::Chart, index::Integer) =
    annotate_reference_types(chart,
        ConcreteReference(FieldReferenceStep("series"),
            ConcreteReference(ElementReferenceStep(index), EmptyReference())))

"""
    collect_chart_parts(chart) -> Vector{Reference}

Every selectable part of a chart, in reading order: the title, the x axis, the
y axis, the legend, then each series. Navigation walks this list, and the
projection draws whichever entry is selected.

Use it to list the parts of a chart that a person can select or that an edit can act on.

# Example

    chart_1 = Chart("Sales", [ChartLineSeries("2025", 1:12, rand(12))])
    parts_1 = collect_chart_parts(chart_1)

See also `Chart` and `ChartAxis`.

For the assistant.
"""
function collect_chart_parts end

function collect_chart_parts(chart::Chart)
    parts = Reference[_chart_field_reference(chart, "title"),
                      _chart_field_reference(chart, "x_axis"),
                      _chart_field_reference(chart, "y_axis"),
                      _chart_field_reference(chart, "legend")]
    for i in 1:length(chart.series)
        push!(parts, _chart_series_reference(chart, i))
    end
    parts
end

collect_chart_parts(chart::ReferencedDocument) = collect_chart_parts(get_document(chart))

"""
    get_chart_part_index(chart, reference) -> Int

Which part a reference points at (or into), or `0` for the whole chart and
anything unrecognised.
"""
function get_chart_part_index(chart::Chart, reference)
    reference === nothing && return 0
    n = length(chart.series)
    @reference_case reference begin
        ::Chart.title.rest... => 1
        ::Chart.x_axis.rest... => 2
        ::Chart.y_axis.rest... => 3
        ::Chart.legend.rest... => 4
        ::Chart.series[i].rest... => (1 <= i <= n ? 4 + i : 0)
        __ => 0
    end
end

"""
    get_selected_series_index(chart) -> Int

Which series the chart's selection points into, or `0`. The series list is both
the draw order and the legend order, so this is what the reorder gestures act
on.
"""
function get_selected_series_index(chart::Chart)
    reference = chart.selection
    reference === nothing && return 0
    @reference_case reference begin
        ::Chart.series[i].rest... => (1 <= i <= length(chart.series) ? i : 0)
        __ => 0
    end
end

# Step to another part by offset, clamping at both ends. Returns nothing when
# there is nowhere to go, which declines the gesture rather than consuming it.
function _step_part(chart::Chart, offset::Integer)
    parts = collect_chart_parts(chart)
    isempty(parts) && return nothing
    current = get_chart_part_index(chart, chart.selection)
    # From the whole chart, a forward step enters the first part and a backward
    # step stays put.
    target = current == 0 ? (offset > 0 ? 1 : 0) : current + offset
    (1 <= target <= length(parts)) || return nothing
    target == current && return nothing
    ReplaceSelectionOperation(parts[target])
end

_select_part(chart::Chart, index::Integer) = begin
    parts = collect_chart_parts(chart)
    (1 <= index <= length(parts)) ? ReplaceSelectionOperation(parts[index]) : nothing
end

_select_whole(chart::Chart) =
    ReplaceSelectionOperation(EmptyReference(get_reference_node_type(chart)))

"""
    move_series(chart, from, to) -> Operation | Nothing

Move a series within the list, as a delete paired with an insert. The selection
follows the series to its new position, so a run of reorder gestures keeps
acting on the same one.

Reordering *is* the ordering feature: the list order decides both which series
draws on top and the order the legend lists them in.
"""
function move_series(chart::Chart, from::Integer, to::Integer)
    move = _make_series_move(chart, from, to)
    move === nothing && return nothing
    landing = concat_references(_chart_field_reference(chart, "series"),
        ConcreteReference(ElementReferenceStep(to),
                          EmptyReference(get_reference_node_type(chart.series[from]))))
    CompoundOperation(Any[move.operations..., ReplaceSelectionOperation(landing)])
end

# The move of a series in the list, as a delete paired with an insert, or
# `nothing` when `from` and `to` are not two places of the list.
function _make_series_move(chart::Chart, from::Integer, to::Integer)
    n = length(chart.series)
    (1 <= from <= n && 1 <= to <= n && from != to) || return nothing
    field_path = _chart_field_reference(chart, "series")
    CompoundOperation(Any[
        make_delete_elements_operation(field_path, from; root=chart),
        make_insert_elements_operation(field_path, to, Any[chart.series[from]]; root=chart)])
end

"""
    remove_series(chart) -> Operation | Nothing

Delete whichever series the selection points into, or nothing when it points
somewhere else.
"""
function remove_series(chart::Chart)
    index = get_selected_series_index(chart)
    index == 0 && return nothing
    make_delete_elements_operation(_chart_field_reference(chart, "series"), index;
                                   root=chart)
end

# ── The verbs of a chart ────────────────────────────────────────────────────

"""
    move_series!(chart, from, to; editor = get_evaluation_editor()) -> chart

Move the series at the place `from` of the list of `chart` to the place `to`, and
answer `chart`. The order of the list decides which series draws on top and the
order in which the legend names them. `chart` is a chart of the window, as a
part. It is an edit of the editor, so Ctrl+Z undoes it.

Use it to draw a series above the others, or to change the order of the legend.

# Example

    move_series!(chart_1, 3, 1)

See also `remove_series!`, `make_change`.

For the assistant.
"""
function move_series! end

move_series!(chart::ReferencedDocument, from::Integer, to::Integer; editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "move_series!") do
        apply_change!(make_change(move_series!, chart, from, to; editor); editor)
        chart
    end

make_change(::typeof(move_series!), chart::ReferencedDocument, from::Integer, to::Integer;
            editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        document = _get_chart_document(chart)
        move = _make_series_move(document, from, to)
        move === nothing &&
            throw(ArgumentError(string("A move of a series takes two places of the list, 1 to ",
                                       length(document.series), ", and not ", from, " and ", to, ".")))
        _make_chart_change(editor, chart, move, string("Move the series ", from, " of the chart to ", to))
    end

"""
    remove_series!(chart, index; editor = get_evaluation_editor()) -> chart

Remove the series at the place `index` of the list of `chart`, and answer `chart`.
`chart` is a chart of the window, as a part. It is an edit of the editor, so
Ctrl+Z undoes it.

Use it to take a series out of a chart.

# Example

    remove_series!(chart_1, 2)

See also `move_series!`, `make_change`.

For the assistant.
"""
function remove_series! end

remove_series!(chart::ReferencedDocument, index::Integer; editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "remove_series!") do
        apply_change!(make_change(remove_series!, chart, index; editor); editor)
        chart
    end

make_change(::typeof(remove_series!), chart::ReferencedDocument, index::Integer;
            editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        document = _get_chart_document(chart)
        n = length(document.series)
        1 <= index <= n ||
            throw(ArgumentError(string("The chart has ", n, " series, so it has no series ", index, ".")))
        _make_chart_change(editor, chart,
                           make_delete_elements_operation(_chart_field_reference(document, "series"), index;
                                                          root = document),
                           string("Remove the series ", index, " of the chart"))
    end

function _get_chart_document(chart::ReferencedDocument)
    document = get_document(chart)
    document isa Chart ||
        throw(ArgumentError("The part is a " * string(nameof(typeof(document))) * ", not a chart."))
    document
end

# The change of `operation`, which holds the chart of the part `chart`, from the
# root of the editor's document.
function _make_chart_change(editor, chart::ReferencedDocument, operation, description)
    reference = extend_reference(get_reference(chart), FieldReferenceStep("series"))
    rooted = find_rooted_operation(editor, reference, relative -> operation; description)
    rooted === nothing && throw(ArgumentError("No reader of the window carries an edit of the chart."))
    RootedOperation(rooted, description)
end

# Navigation owns the arrow keys, as it does everywhere else in the editor: the
# plain arrows step between parts and Alt+arrows walk the tree. Panning and
# zooming the view are the projection's, on Shift+arrow and the wheel, and
# reordering takes Ctrl+Shift so it collides with neither.
@gestures Chart begin
    KeyDown(:home; ctrl) => "Select the first part" => _select_part(doc, 1)
    KeyDown(:end; ctrl) => "Select the last part" => _select_part(doc, length(collect_chart_parts(doc)))
    KeyDown(:home;) => "Select the first part" => _select_part(doc, 1)
    KeyDown(:end;) => "Select the last part" => _select_part(doc, length(collect_chart_parts(doc)))
    KeyDown(:left;) => "Select the previous part" => _step_part(doc, -1)
    KeyDown(:up;) => "Select the previous part" => _step_part(doc, -1)
    KeyDown(:right;) => "Select the next part" => _step_part(doc, 1)
    KeyDown(:down;) => "Select the next part" => _step_part(doc, 1)

    KeyDown(:home; ctrl, alt) => "Select the whole chart" => _select_whole(doc)
    # Alt and an arrow walk the chart as they walk any document: up to the
    # whole chart, down to its first part, and sideways between the parts, where
    # the first and the last part keep the selection. A key with nothing to walk
    # to answers nothing, so a walk around the chart can.
    KeyDown(:up; alt) => "Select the whole chart" =>
        (get_chart_part_index(doc, doc.selection) == 0 ? nothing : _select_whole(doc))
    KeyDown(:down; alt) => "Select the first part" =>
        (get_chart_part_index(doc, doc.selection) == 0 ? _select_part(doc, 1) : nothing)
    KeyDown(:left; alt) => "Select the previous part" =>
        (get_chart_part_index(doc, doc.selection) == 0 ? nothing :
         something(_step_part(doc, -1), ReplaceSelectionOperation(doc.selection)))
    KeyDown(:right; alt) => "Select the next part" =>
        (get_chart_part_index(doc, doc.selection) == 0 ? nothing :
         something(_step_part(doc, 1), ReplaceSelectionOperation(doc.selection)))

    # The "is a series selected" test lives in the handlers rather than in a
    # guard: a block-level `when` would gate the navigation rules above as well,
    # and a per-rule guard sees only the event, not the document.
    KeyDown(:up; ctrl, shift) => "Move the selected series earlier" =>
        move_series(doc, get_selected_series_index(doc), get_selected_series_index(doc) - 1)
    KeyDown(:down; ctrl, shift) => "Move the selected series later" =>
        move_series(doc, get_selected_series_index(doc), get_selected_series_index(doc) + 1)
    KeyDown(:delete; alt) => "Remove the selected series" => remove_series(doc)
end

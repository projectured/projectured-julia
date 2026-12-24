# Fragment of `MermaidModule`.
#
# MermaidPieChart → Chart: the drawing of a pie chart as a chart of one pie series,
# one slice for each slice statement. The title of the chart is the title of the
# pie. With `showData`, the legend shows the value of each slice in brackets after
# its label, as Mermaid shows it.
#
# The title maps to the title of the chart, and a slice to the series of the pie:
# the chart names no slice of a pie by a reference of its own.

"""
    MermaidPieChartToChart()

The pie → chart stage of the drawing of a pie chart. The chart that it prints draws
through `make_chart_projection`.
"""
struct MermaidPieChartToChart <: Projection end

@iomap struct MermaidPieChartToChartIoMap
    projection::Any
    input::Any
    output::Any
end

# The label of a slice in the legend.
_format_mermaid_slice_label(pie, slice) =
    pie.show_data ? string(slice.label, " [", _format_mermaid_value(slice.value), "]") : slice.label

function print_document(p::MermaidPieChartToChart, recursion,
                        pie::MermaidPieChart, ctx::PrinterContext)
    iomap_cell = Cell(nothing)
    paths = make_output_path_cells(pie, path -> begin
        iomap = iomap_cell[]
        iomap === nothing ? nothing : map_reference_forward(p, iomap, path)
    end)
    # Positional: title, series, x_axis, y_axis, legend, style, bar_placement,
    # bar_baseline, bar_baseline_color, selection, mouse_target.
    chart = Chart(Cell(@computation pie isa MermaidPieChart ? pie.title : ""),
                  CellVector(@computation begin
                      slices = pie isa MermaidPieChart ? collect(pie.slices) : Any[]
                      Any[ChartPieSeries("", String[_format_mermaid_slice_label(pie, slice) for slice in slices],
                                         Float64[slice.value for slice in slices])]
                  end),
                  Cell(ChartAxis()), Cell(ChartAxis()), Cell(ChartLegend()), Cell(ChartStyle()),
                  Cell(:aligned), Cell(0.0), Cell(nothing),
                  paths.selection, paths.mouse_target)
    iomap = MermaidPieChartToChartIoMap(p, pie, chart)
    iomap_cell[] = iomap
    iomap
end

# title… ↔ title…, slices[k]… → series[1], and series[1]… → the whole pie.
function map_reference_forward(::MermaidPieChartToChart, iomap, reference)
    reference === nothing && return nothing
    @reference_case reference begin
        ∅ => @reference ::Chart
        ::MermaidPieChart.title.rest... => (@reference ::Chart.title.^(rest))
        ::MermaidPieChart.slices[k].rest... => (@reference ::Chart.series::CellVector[1]::ChartPieSeries)
        __ => nothing
    end
end

function map_reference_backward(::MermaidPieChartToChart, iomap, reference)
    reference === nothing && return nothing
    @reference_case reference begin
        ∅ => @reference ::MermaidPieChart
        ::Chart.title.rest... => (@reference ::MermaidPieChart.title.^(rest))
        ::Chart.series[k].rest... => (@reference ::MermaidPieChart)
        __ => nothing
    end
end

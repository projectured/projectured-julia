"""
    ChartModule

Chart documents: a chart, the plot that it becomes, the projection that draws the
plot, and a reference to one sample. A reference step names one sample inside a
chart. This file holds the step, because the rest of the slice is written in terms
of it.

The `ChartSampleReferenceStep` step type — a reference step naming one sample
inside a chart series.

A series holds its data as whole column vectors precisely so that a million
samples do not become a million reactive cells, which leaves nothing for a
reference to descend *into*: there is no per-sample document to carry a
selection. So a sample is addressed the way a pixel offset inside a rendered
element already is, with a `:structural` step that names a position within an
otherwise opaque leaf — exactly what `PointReferenceStep` does for graphics
coordinates. The selection still terminates at a real `Document`, the series.

Registers its own `.sample(i)` entry with the kernel `@reference` /
`@reference_case` DSLs through the reference layer's `build_reference_step` /
`match_reference_step` seams. What a sample *evaluates* to depends on the kind
of series holding it, so the chart domain supplies `evaluate_reference_step`
rather than this file guessing.
"""
module ChartModule

using Dates: Dates

# Imported to extend: this module adds a method to each of these.
import ..ProjectionModule: print_document, read_intent, map_reference_forward, map_reference_backward,
    get_child_iomaps, map_operation_backward
import ..GestureBindingModule: read_gesture
import ..DomainModule: compute_context_menu
import ..DisplayModule: make_workload_file
import ..EditorModule: make_change
import ..DocumentModule: get_document_title, has_document_duplicate
import ..PaneModule: describe_document
import ..AssistantModule: get_assistant_api_description
import ..NaturalModule: make_natural_graphics_rows

using ..AgentModule
using ..CellModule
using ..CellStructModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..EditorModule
using ..EventModule
using ..FocusModule
using ..FrameStatisticsModule
using ..GestureBindingModule
using ..GestureModule
using ..GraphicsModule
using ..ImmutableModule
using ..IntentModule
using ..IoMapModule
using ..LayoutModule
using ..OperationModule
using ..PlotModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..ScreenModule
using ..SerializationModule
using ..StyleModule
using ..ToolModule
using ..WidgetModule

export ChartSampleReferenceStep
export ChartTheme, ScaledChartTheme
export ChartSeries, get_chart_series_family, get_chart_axis_family,
       get_selected_series_index, move_series, remove_series, move_series!, remove_series!,
       collect_chart_parts, get_chart_part_index,
       get_chart_sample, make_chart_sample_reference, get_selected_sample, find_chart_sample_link
export ChartView, get_chart_view, is_point_in_chart_view
export ChartToChartPlot, ChartToChartPlotIoMap
export ChartPlotToGraphicsCanvas, ChartPlotToGraphicsCanvasIoMap, resolve_view,
       get_legend_item_rects, get_chart_part_reference, get_chart_series_reference,
       make_chart_buttons, make_chart_scroll_bar, make_chart_projection
export ChartDocument, Chart, ChartNothing, ChartPlot, ChartAxis, ChartCategoryAxis, ChartLegend, ChartStyle, ChartLineSeries, ChartScatterSeries, ChartFunctionSeries, ChartBarSeries, ChartPieSeries, ChartHistogramSeries, ChartStripSeries, ChartMatrixSeries, strip_state_name
export CHART_INTERVAL_STYLES
export FrameTimeSeriesToChart


include("ChartSampleReferenceStep.jl")
include("ChartDocument.jl")
include("ChartTimeAxis.jl")
include("ChartPlot.jl")
include("ChartToChartPlot.jl")
include("ChartTheme.jl")
include("ChartPlotToGraphics.jl")
include("FrameTimeSeriesToChart.jl")

# The rows that let a tab draw a chart, and the frame times of the statistics as
# a chart, and the names a model makes a chart with. Each call builds its own
# projection instances.
make_natural_graphics_rows(::Val{:frame_time_series}; measure, appearance) = Pair{Type,Any}[
    FrameTimeSeries => ChainingProjection(FrameTimeSeriesToChart(),
        make_chart_projection(; measure, theme = get_scaled_theme!(appearance, ChartTheme),
                              widget_theme = get_scaled_theme!(appearance, WidgetTheme))),
]

make_natural_graphics_rows(::Val{:chart}; measure, appearance) = Pair{Type,Any}[
    Chart => make_chart_projection(; measure, theme = get_scaled_theme!(appearance, ChartTheme),
                                   widget_theme = get_scaled_theme!(appearance, WidgetTheme)),
]

get_assistant_api_description(::Val{:chart}) =
    "A chart is a `Chart` that draws series of numbers, such as lines and bars."

# The file that a workload of the window opens (`run_file_workload`).
make_workload_file(::Type{Chart}) =
    (; name = "a.pred",
     text = print_pred_text(Chart("Queue delay", [ChartLineSeries("q1", collect(0.0:1.0:10.0),
                                                                  collect(10.0:-1.0:0.0))])),
     shown = r"Queue delay")

end # module

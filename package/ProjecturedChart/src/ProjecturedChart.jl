"""
    ProjecturedChart

The chart domain.

The data-series documents and axes, the plot document that holds the transient
view state, and the two stages that turn a chart into a plot and draw it.

The arithmetic and the colour and marker vocabulary are not here: a sequence
chart needs them too, so they live in visual's plot slice.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedChart

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: AgentModule, CellModule, CellStructModule, DocumentModule,
    EditorModule, EventModule, GestureBindingModule, GestureModule, ImmutableModule, IntentModule,
    IoMapModule, OperationModule, ProjectionModule, ReferenceModule, ToolModule
using ProjecturedPlatform: AssistantModule, CollectionModule, DisplayModule, DomainModule,
    FocusModule, FrameStatisticsModule, GraphicsModule, LayoutModule, NaturalModule,
    PaneModule, PlotModule, ProjectionAlgebraModule, ScreenModule, SerializationModule,
    StyleModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/chart/ChartModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedChart`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .ChartModule
export ACChart, ACChartAxis, ACChartBarSeries, ACChartCategoryAxis, ACChartFunctionSeries,
       ACChartHistogramSeries, ACChartInsertion, ACChartLegend, ACChartLineSeries,
       ACChartMatrixSeries, ACChartNothing, ACChartPieSeries, ACChartPlot,
       ACChartScatterSeries, ACChartStripSeries, ACChartStyle, ACChartTheme, AChart,
       AChartAxis, AChartBarSeries, AChartCategoryAxis, AChartFunctionSeries,
       AChartHistogramSeries, AChartInsertion, AChartLegend, AChartLineSeries,
       AChartMatrixSeries, AChartNothing, AChartPieSeries, AChartPlot, AChartScatterSeries,
       AChartStripSeries, AChartStyle, AChartTheme, CHART_INTERVAL_STYLES, Chart, ChartAxis,
       ChartBarSeries, ChartCategoryAxis, ChartDocument, ChartFunctionSeries,
       ChartHistogramSeries, ChartInsertion, ChartLegend, ChartLineSeries,
       ChartMatrixSeries, ChartNothing, ChartPieSeries, ChartPlot,
       ChartPlotToGraphicsCanvas, ChartPlotToGraphicsCanvasIoMap, ChartSampleReferenceStep,
       ChartScatterSeries, ChartSeries, ChartStripSeries, ChartStyle, ChartTheme,
       ChartToChartPlot, ChartToChartPlotIoMap, ChartView, DCChart, DCChartAxis,
       DCChartBarSeries, DCChartCategoryAxis, DCChartFunctionSeries, DCChartHistogramSeries,
       DCChartInsertion, DCChartLegend, DCChartLineSeries, DCChartMatrixSeries,
       DCChartNothing, DCChartPieSeries, DCChartPlot, DCChartScatterSeries,
       DCChartStripSeries, DCChartStyle, DCChartTheme, FrameTimeSeriesToChart, ICChart,
       ICChartAxis, ICChartBarSeries, ICChartCategoryAxis, ICChartFunctionSeries,
       ICChartHistogramSeries, ICChartInsertion, ICChartLegend, ICChartLineSeries,
       ICChartMatrixSeries, ICChartNothing, ICChartPieSeries, ICChartPlot,
       ICChartScatterSeries, ICChartStripSeries, ICChartStyle, ICChartTheme, MCChart,
       MCChartAxis, MCChartBarSeries, MCChartCategoryAxis, MCChartFunctionSeries,
       MCChartHistogramSeries, MCChartInsertion, MCChartLegend, MCChartLineSeries,
       MCChartMatrixSeries, MCChartNothing, MCChartPieSeries, MCChartPlot,
       MCChartScatterSeries, MCChartStripSeries, MCChartStyle, MCChartTheme, MChart,
       MChartAxis, MChartBarSeries, MChartCategoryAxis, MChartFunctionSeries,
       MChartHistogramSeries, MChartInsertion, MChartLegend, MChartLineSeries,
       MChartMatrixSeries, MChartNothing, MChartPieSeries, MChartPlot, MChartScatterSeries,
       MChartStripSeries, MChartStyle, MChartTheme, RCChart, RCChartAxis, RCChartBarSeries,
       RCChartCategoryAxis, RCChartFunctionSeries, RCChartHistogramSeries, RCChartInsertion,
       RCChartLegend, RCChartLineSeries, RCChartMatrixSeries, RCChartNothing,
       RCChartPieSeries, RCChartPlot, RCChartScatterSeries, RCChartStripSeries,
       RCChartStyle, RCChartTheme, ScaledChartTheme, collect_chart_parts,
       find_chart_sample_link, get_chart_axis_family, get_chart_part_index,
       get_chart_part_reference, get_chart_sample, get_chart_series_family,
       get_chart_series_reference, get_chart_style, get_chart_view, get_legend_item_rects,
       get_selected_sample, get_selected_series_index, is_point_in_chart_view,
       make_chart_buttons, make_chart_projection, make_chart_sample_reference,
       make_chart_scroll_bar, move_series, move_series!, remove_series, remove_series!,
       resolve_view, strip_state_name

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(ChartModule)
    run_file_workload(ChartModule.Chart)
end

end # module ProjecturedChart

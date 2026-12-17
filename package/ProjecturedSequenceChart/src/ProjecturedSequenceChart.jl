"""
    ProjecturedSequenceChart

The sequence chart domain.

Events on timelines and the arrows between them: the documents, the flow
geometry, the plot document, and the two stages that place and draw them.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedSequenceChart

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: AgentModule, CellModule, CellStructModule, DocumentModule,
    EditorModule, EventModule, GestureBindingModule, GestureModule, ImmutableModule, IntentModule,
    IoMapModule, OperationModule, ProjectionModule, ReferenceModule, ToolModule
using ProjecturedPlatform: CollectionModule, DomainModule, FocusModule, GraphicsModule,
    LayoutModule, PlotModule, ProjectionAlgebraModule, ScreenModule, StyleModule,
    WidgetModule

include("../../../source/domain/sequencechart/SequenceChartModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedSequenceChart`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .SequenceChartModule
export ACSequenceChart, ACSequenceChartArrowKind, ACSequenceChartArrows,
       ACSequenceChartAxis, ACSequenceChartBandSeries, ACSequenceChartEventKind,
       ACSequenceChartEvents, ACSequenceChartFrames, ACSequenceChartGutter,
       ACSequenceChartInsertion, ACSequenceChartNothing, ACSequenceChartPlot,
       ACSequenceChartStyle, ACSequenceChartTheme, ACSequenceChartTimeline, ASequenceChart,
       ASequenceChartArrowKind, ASequenceChartArrows, ASequenceChartAxis,
       ASequenceChartBandSeries, ASequenceChartEventKind, ASequenceChartEvents,
       ASequenceChartFrames, ASequenceChartGutter, ASequenceChartInsertion,
       ASequenceChartNothing, ASequenceChartPlot, ASequenceChartStyle, ASequenceChartTheme,
       ASequenceChartTimeline, DCSequenceChart, DCSequenceChartArrowKind,
       DCSequenceChartArrows, DCSequenceChartAxis, DCSequenceChartBandSeries,
       DCSequenceChartEventKind, DCSequenceChartEvents, DCSequenceChartFrames,
       DCSequenceChartGutter, DCSequenceChartInsertion, DCSequenceChartNothing,
       DCSequenceChartPlot, DCSequenceChartStyle, DCSequenceChartTheme,
       DCSequenceChartTimeline, FlowFrame, ICSequenceChart, ICSequenceChartArrowKind,
       ICSequenceChartArrows, ICSequenceChartAxis, ICSequenceChartBandSeries,
       ICSequenceChartEventKind, ICSequenceChartEvents, ICSequenceChartFrames,
       ICSequenceChartGutter, ICSequenceChartInsertion, ICSequenceChartNothing,
       ICSequenceChartPlot, ICSequenceChartStyle, ICSequenceChartTheme,
       ICSequenceChartTimeline, MCSequenceChart, MCSequenceChartArrowKind,
       MCSequenceChartArrows, MCSequenceChartAxis, MCSequenceChartBandSeries,
       MCSequenceChartEventKind, MCSequenceChartEvents, MCSequenceChartFrames,
       MCSequenceChartGutter, MCSequenceChartInsertion, MCSequenceChartNothing,
       MCSequenceChartPlot, MCSequenceChartStyle, MCSequenceChartTheme,
       MCSequenceChartTimeline, MSequenceChart, MSequenceChartArrowKind,
       MSequenceChartArrows, MSequenceChartAxis, MSequenceChartBandSeries,
       MSequenceChartEventKind, MSequenceChartEvents, MSequenceChartFrames,
       MSequenceChartGutter, MSequenceChartInsertion, MSequenceChartNothing,
       MSequenceChartPlot, MSequenceChartStyle, MSequenceChartTheme, MSequenceChartTimeline,
       RCSequenceChart, RCSequenceChartArrowKind, RCSequenceChartArrows,
       RCSequenceChartAxis, RCSequenceChartBandSeries, RCSequenceChartEventKind,
       RCSequenceChartEvents, RCSequenceChartFrames, RCSequenceChartGutter,
       RCSequenceChartInsertion, RCSequenceChartNothing, RCSequenceChartPlot,
       RCSequenceChartStyle, RCSequenceChartTheme, RCSequenceChartTimeline,
       ScaledSequenceChartTheme, SequenceChart, SequenceChartArrowKind, SequenceChartArrows,
       SequenceChartAxis, SequenceChartBandSeries, SequenceChartDocument,
       SequenceChartEventKind, SequenceChartEvents, SequenceChartFrames,
       SequenceChartGutter, SequenceChartInsertion, SequenceChartNothing, SequenceChartPlot,
       SequenceChartPlotToGraphicsCanvas, SequenceChartPlotToGraphicsCanvasIoMap,
       SequenceChartRowReferenceStep, SequenceChartStyle, SequenceChartTheme,
       SequenceChartTimeline, SequenceChartToSequenceChartPlot,
       SequenceChartToSequenceChartPlotIoMap, SequenceChartView, arc_height,
       convert_coordinate_to_time, decimate_events, deduplicate_arrow_coverage,
       default_nonlinear_focus, delete_axis, delete_axis!, delete_events, delete_events!,
       find_arrow_hit, find_band_hit, find_event_hit, find_frame_hit, find_lane_hit,
       flow_point, flow_rect, flow_ticks, frame_cross_span, frame_flow_span,
       get_arc_geometry, get_arrow_count, get_arrow_from_event, get_arrow_into_event,
       get_arrow_kind, get_arrow_label, get_arrow_reference, get_arrow_route, get_arrow_row,
       get_arrow_source_axis, get_arrow_target_axis, get_axis_cross_positions,
       get_axis_display_order, get_axis_reference, get_band_intervals, get_band_reference,
       get_band_row, get_band_state_name, get_event_axis, get_event_count, get_event_kind,
       get_event_label, get_event_ordinal, get_event_reference, get_event_row,
       get_frame_reference, get_frame_row, get_honest_tick_label, get_lane_cross_position,
       get_next_event_on_lane, get_selected_arrow, get_selected_axis_index,
       get_selected_event, get_sequence_chart_part_index, get_sequence_chart_parts,
       get_sequence_chart_style, get_sequence_chart_view, get_timeline_coordinates,
       get_visible_arrows, get_visible_event_range, get_zero_time_spans, insert_events,
       insert_events!, lift_sequence_chart_reference, make_sequence_chart_buttons,
       make_sequence_chart_projection, make_sequence_chart_scroll_bar, move_axis,
       move_axis!, resolve_window, split_arrow, tick_common_prefix, time_to_coordinate,
       view_contains

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedSequenceChart

"""
    FrameStatisticsModule

What the editor loop measures about itself, as documents a person opens like
any other. The kernel keeps the measurements of the recent frames in the
editor's `FrameMeasurementStore`. The [`FrameStatisticsFeed`](FrameStatisticsFeed.jl)
flushes them on its own deadline, and only while a view shows them, into two
documents of [`FrameStatisticsDocument.jl`](FrameStatisticsDocument.jl):
`FrameStatistics`, a table of one summary for each measurement, and
`FrameTimeSeries`, the times of the recent frames.
[`FrameStatisticsToWidget`](FrameStatisticsToWidget.jl) draws the table as
widgets: a table of the parts of a frame, a table of the other measurements, a
table of the recent frames, a choice of what two of them show, and a Pause
toggle. The
chart of the frame times is a projection of the chart domain,
`FrameTimeSeriesToChart`, so this module depends on no domain.
"""
module FrameStatisticsModule

using Printf: @sprintf

using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..EventModule
using ..FeedModule
using ..GestureModule
using ..ImmutableModule
using ..IntentModule
using ..IoMapModule
using ..LayoutModule
using ..NaturalModule
using ..OperationModule
using ..PerformanceModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..RosterModule
using ..SerializationModule
using ..StyleModule
using ..TooltipModule
using ..WidgetModule
using ..EditorModule
using ..ToolModule

# Imported to extend: this module adds a method to each of these.
import ..DocumentModule: get_document_title
import ..DomainModule: get_insertion_aliases, make_insertion_document, get_document_decoration
import ..FeedModule: drain_changes!, compute_wake_deadline
import ..ProjectionModule: print_document, map_operation_backward, map_reference_forward
import ..GestureBindingModule: read_gesture
import ..SerializationModule: pred_arguments, make_pred_document
import ..RosterModule: collect_roster_parts, collect_roster_items, describe_roster_source, make_roster_source
import ..EditorModule: wrap_editor!, get_wrapper_layers
import ..NaturalModule: make_natural_graphics_rows

export FrameStatisticsRow, FrameStatistics, get_session_frame_statistics,
       flush_frame_statistics!
export FrameTimeSeries, get_session_frame_time_series, flush_frame_time_series!
export FrameStatisticsFeed
export FrameStatisticsTheme, ScaledFrameStatisticsTheme
export FrameStatisticsToWidget, make_frame_statistics_projection

include("FrameStatisticsDocument.jl")
include("FrameStatisticsFeed.jl")
include("FrameStatisticsTheme.jl")
include("FrameStatisticsToWidget.jl")

# The recent frames of the session, as a source of a roster.
make_roster_source(::Val{:frames}, link) = _SessionFrames()
describe_roster_source(::Val{:frames}) =
    "the recent frames of the session: frame, and the time of each stage in seconds"

# The row that lets a tab draw the table; the chart domain gives the row of
# the frame times. Each call builds its own projection
# instance. The widgets that the projection builds come back through
# the renderer, which draws them with the rows of the widgets.
make_natural_graphics_rows(::Val{:statistics}; measure, appearance) = Pair{Type,Any}[
    FrameStatistics => ChainingProjection(
        make_frame_statistics_projection(;
            theme = get_scaled_theme!(appearance, FrameStatisticsTheme), measure,
            widget_theme = get_scaled_theme!(appearance, WidgetTheme)),
        VerticalLayoutToGraphicsCanvas())]

end # module

"""
    ProjecturedDataFrames

Opt-in package: views and edits of the native structures of DataFrames.jl. It
is a stem of its own and not a domain package, because it owns a third-party
dependency, so no other package carries DataFrames.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedDataFrames

# The platform loads before DataFrames, as in a session that writes `using
# Projectured, DataFrames`. So the build meets the platform code that the
# methods of DataFrames invalidate, and the workload compiles it into this image.
using ProjecturedKernel
using ProjecturedPlatform

using DataFrames

using ProjecturedKernel: AgentModule, CellModule, DocumentModule, EditorModule, EventModule,
    GestureBindingModule, GestureModule, ImmutableModule, IntentModule, IoMapModule, OperationModule,
    ProjectionModule, ReferenceModule, ToolModule
using ProjecturedPlatform: AppearanceModule, ArrangementModule, AssistantModule,
    CollectionModule, DomainModule, FocusModule, GraphicsModule, LayoutModule,
    NavigatorModule, PrimitiveModule, ProjectionAlgebraModule, ScreenModule, StyleModule,
    TooltipModule, WidgetModule

include("../../../source/adapter/dataframes/DataFramesModule.jl")

# A person loads this package by name, so its names are exported here.
using .DataFramesModule: DataFrameColumnFilter, DataFrameSortKey, DataFrameQuery, DataFrameView, jump_to_row, make_data_frame_cell,
                         DataFrameColumn, RefreshDataFrameViewOperation,
                         DataFrameViewToWidget, make_data_frame_view_projection

export DataFrameColumnFilter, DataFrameSortKey, DataFrameQuery, DataFrameView, jump_to_row, make_data_frame_cell,
       DataFrameColumn, RefreshDataFrameViewOperation,
       DataFrameViewToWidget, make_data_frame_view_projection

# A person who names this package gets the names that most users call.
using ProjecturedPlatform.EssentialsModule
export EditorDisplay, display_in_editor, close_display_editor!, refresh_display_editor!,
       Editor, build_editor, run_editor!,
       parse_natural_text, NaturalToGraphics, FontFileMeasure,
       print_document, write_image

# The workload of this package: the first window of a data frame, with the
# column types that a frame has most, so that the image holds the code of its
# view. The frame has more rows than a window shows, so the rows come from the
# lazy list.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    frame = DataFrame(n = 1:200, square = (1:200) .^ 2, ratio = (1:200) ./ 3,
                      name = string.("row ", 1:200), even = iseven.(1:200),
                      maybe = [isodd(i) ? i : missing for i in 1:200])
    ProjecturedPlatform.run_display_workload(frame)
end

end # module ProjecturedDataFrames

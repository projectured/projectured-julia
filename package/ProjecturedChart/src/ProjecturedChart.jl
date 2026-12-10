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
    EditorModule, EventModule, GestureBindingModule, GestureModule, IntentModule,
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

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(ChartModule)
    run_file_workload(ChartModule.Chart)
end

end # module ProjecturedChart

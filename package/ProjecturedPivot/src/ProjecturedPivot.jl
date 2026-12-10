"""
    ProjecturedPivot

The pivot domain.

The pivot table, its dimensions and its measures, the cross table that cuts the
rows of any table of the table interface into parts, and the view of the parts.
A cell can show a chart of its part, so this depends on `ProjecturedChart`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedPivot

using ProjecturedChart
using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedChart: ChartModule
using ProjecturedKernel: AgentModule, CellModule, DocumentModule, EditorModule, EventModule,
    GestureBindingModule, GestureModule, IntentModule, IoMapModule, OperationModule,
    ProjectionModule, ReferenceModule, ToolModule
using ProjecturedPlatform: AssistantModule, CollectionModule, DomainModule, DraggingModule,
    GraphicsModule, LayoutModule, ProjectionAlgebraModule, StyleModule, TooltipModule,
    WidgetModule

using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/pivot/PivotModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedPivot`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .PivotModule

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(PivotModule)
end

end # module ProjecturedPivot

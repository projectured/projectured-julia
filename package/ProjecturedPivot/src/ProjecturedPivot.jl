"""
    ProjecturedPivot

The pivot domain.

The pivot table, its dimensions and its measures, the cross table that cuts the
rows of any table of the table interface into parts, and the view of the parts.
A cell can show a chart of its part, so this depends on `ProjecturedChart`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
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

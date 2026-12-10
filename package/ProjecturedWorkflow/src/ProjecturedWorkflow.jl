"""
    ProjecturedWorkflow

The workflow domain.

The record of a piece of human work: steps, decisions and their options, a
dated journal on each of them, and cards that show documents of any domain.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedWorkflow

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: AgentModule, CellModule, DocumentModule, EditorModule,
    GestureBindingModule, GestureModule, IoMapModule, OperationModule, ProjectionModule,
    ReferenceModule, SelectionModule, ToolModule
using ProjecturedPlatform: ArrangementModule, AssistantModule, CollectionModule,
    DisplayModule, DomainModule, FileFormatModule, LayoutModule, NaturalModule,
    OutlineModule, PaneModule, PrimitiveModule, ProjectionAlgebraModule, RosterModule,
    SerializationModule, StyleModule, TooltipModule, TreeModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

for _src in (ProjecturedKernel, ProjecturedPlatform)
    for _n in names(_src; all = true)
        isdefined(_src, _n) || continue
        _m = getfield(_src, _n)
        # Every submodule of a Projectured package this source binds: the ones it
        # defines, and the ones it re-aliases from a package below it.
        (_m isa Module && _m !== _src && parentmodule(_m) !== Main) || continue
        Core.eval(@__MODULE__, Expr(:const, Expr(:(=), _n, _m)))
    end
end

include("../../../source/domain/workflow/WorkflowModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedWorkflow`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .WorkflowModule
for _n in names(WorkflowModule)
    _n === :WorkflowModule || Core.eval(@__MODULE__, Expr(:export, _n))
end

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(WorkflowModule)
    run_file_workload(WorkflowModule.WorkflowStep)
end

end # module ProjecturedWorkflow

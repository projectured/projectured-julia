"""
    ProjecturedChart

The chart domain.

The data-series documents and axes, the plot document that holds the transient
view state, and the two stages that turn a chart into a plot and draw it.

The arithmetic and the colour and marker vocabulary are not here: a sequence
chart needs them too, so they live in visual's plot slice.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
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

include("../../../source/domain/chart/ChartModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedChart`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .ChartModule
for _n in names(ChartModule)
    _n === :ChartModule || Core.eval(@__MODULE__, Expr(:export, _n))
end

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(ChartModule)
    run_file_workload(ChartModule.Chart)
end

end # module ProjecturedChart

"""
    ProjecturedGraph

The graph diagram domain.

The vertex and edge documents, the layout document that holds their geometry,
the layout-engine seam, and the two stages that size and place a graph and then
draw it.

A vertex's content re-enters the surrounding renderer, so a diagram node may be
a widget, prose or a table. The native layout engine lives in the opt-in
`ProjecturedAdaptagrams`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedGraph

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    GestureModule, IntentModule, IoMapModule, OperationModule, ProjectionModule,
    ReferenceModule, ToolModule
using ProjecturedPlatform: AssistantModule, CollectionModule, DisplayModule, GraphicsModule,
    LayoutModule, NaturalModule, PrimitiveModule, ProjectionAlgebraModule, ScreenModule,
    SerializationModule, StyleModule, TooltipModule, WidgetModule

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

include("../../../source/domain/graph/GraphModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedGraph`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .GraphModule
for _n in names(GraphModule)
    _n === :GraphModule || Core.eval(@__MODULE__, Expr(:export, _n))
end
# The two layouters the C++ original draws a network with, ported file for file
# from its layout folder. Each keeps the C++ file's name and the order of its
# definitions, so a later fix over there can be read across.

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(GraphModule)
    run_file_workload(GraphModule.GraphGraph)
end

end # module ProjecturedGraph

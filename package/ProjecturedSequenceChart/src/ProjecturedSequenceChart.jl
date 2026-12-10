"""
    ProjecturedSequenceChart

The sequence chart domain.

Events on timelines and the arrows between them: the documents, the flow
geometry, the plot document, and the two stages that place and draw them.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedSequenceChart

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: AgentModule, CellModule, CellStructModule, DocumentModule,
    EditorModule, EventModule, GestureBindingModule, GestureModule, IntentModule,
    IoMapModule, OperationModule, ProjectionModule, ReferenceModule, ToolModule
using ProjecturedPlatform: CollectionModule, DomainModule, FocusModule, GraphicsModule,
    LayoutModule, PlotModule, ProjectionAlgebraModule, ScreenModule, StyleModule,
    WidgetModule

include("../../../source/domain/sequencechart/SequenceChartModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedSequenceChart`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .SequenceChartModule

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedSequenceChart

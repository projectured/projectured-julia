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

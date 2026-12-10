"""
    ProjecturedFSM

The finite state machine domain.

The state and transition documents, the diagram document, the notation printer,
the two stages that draw the diagram as a graph, and the code generator.

Guards, actions and entry code are Julia expressions, and the diagram prints
into a graph, so this depends on `ProjecturedJulia` and `ProjecturedGraph`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedFSM

using ProjecturedGraph
using ProjecturedJulia
using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedGraph: GraphModule
using ProjecturedJulia: JuliaModule
using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    IoMapModule, ProjectionModule, ReferenceModule, SelectionModule
using ProjecturedPlatform: CollectionModule, DomainModule, NaturalModule,
    ProjectionAlgebraModule, StyleModule, SyntaxModule, TextModule

include("../../../source/domain/fsm/FsmModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedFSM`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .FsmModule

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedFSM

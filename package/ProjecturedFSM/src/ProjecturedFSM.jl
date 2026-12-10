"""
    ProjecturedFSM

The finite state machine domain.

The state and transition documents, the diagram document, the notation printer,
the two stages that draw the diagram as a graph, and the code generator.

Guards, actions and entry code are Julia expressions, and the diagram prints
into a graph, so this depends on `ProjecturedJulia` and `ProjecturedGraph`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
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

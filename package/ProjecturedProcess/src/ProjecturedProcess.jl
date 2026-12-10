"""
    ProjecturedProcess

The process domain.

A flowchart language: the step documents, the runtime that walks them, the
diagram, the notation printer, the two stages that draw the flowchart as a
graph, the code generator, and the debug session.

Actions and conditions are Julia expressions, and the flowchart prints into a
graph, so this depends on `ProjecturedJulia` and `ProjecturedGraph`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedProcess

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

include("../../../source/domain/process/ProcessModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedProcess`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .ProcessModule

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedProcess

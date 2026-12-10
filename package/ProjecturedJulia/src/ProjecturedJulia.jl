"""
    ProjecturedJulia

The Julia source domain.

The Julia abstract syntax documents, the parser that reads Julia source into
them, the syntax projection, the file wrapper, and the source hole with its
keyword scaffolds.

Several domains embed Julia expressions — a state machine guard, a process
action, a spreadsheet formula — so they depend on this package.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedJulia

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    IoMapModule, OperationModule, ProjectionModule, ReferenceModule, SelectionModule
using ProjecturedPlatform: ArrangementModule, CollectionModule, DisplayModule, DomainModule,
    FileFormatModule, GraphicsModule, NaturalModule, ProjectionAlgebraModule,
    SerializationModule, StyleModule, SyntaxModule, TextModule, TooltipModule, UndoModule,
    WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/julia/JuliaModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedJulia`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .JuliaModule

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(JuliaModule)
    run_file_workload(JuliaModule.JuliaFile)
end

end # module ProjecturedJulia

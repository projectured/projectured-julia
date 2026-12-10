"""
    ProjecturedRST

The reStructuredText source domain.

The section and directive documents, the text parser, the syntax projection,
the file wrapper, and the layout projection that renders a page as a stack of
blocks. An RST section owns its blocks, so the layout takes two rules where
markdown takes one.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedRST

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, GestureBindingModule, GestureModule,
    IntentModule, IoMapModule, OperationModule, ProjectionModule, ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, FileFormatModule,
    LayoutModule, LinkModule, NaturalModule, NavigatorModule, PrimitiveModule,
    ProjectionAlgebraModule, SerializationModule, StyleModule, SyntaxModule, TextModule,
    TooltipModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/rst/RstModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedRST`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .RstModule

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(RstModule)
    run_file_workload(RstModule.RstFile)
end

end # module ProjecturedRST

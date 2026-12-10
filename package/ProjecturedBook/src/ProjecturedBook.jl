"""
    ProjecturedBook

The book domain.

A small structured-prose document — chapters, sections, paragraphs — and its
syntax projection.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedBook

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, IoMapModule, ProjectionModule,
    ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, FileFormatModule,
    GraphicsModule, LinkModule, NaturalModule, PrimitiveModule, ProjectionAlgebraModule,
    SerializationModule, StyleModule, SyntaxModule, TextModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/book/BookModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedBook`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .BookModule

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(BookModule)
    run_file_workload(BookModule.BookDocument)
end

end # module ProjecturedBook

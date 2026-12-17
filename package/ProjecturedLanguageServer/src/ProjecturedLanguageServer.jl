"""
    ProjecturedLanguageServer

The language server adapter, a package of its own because it needs JSON3. It
starts a language server, such as `clangd`, for each editor, and gives the
names of a source file the colours of their kinds. The slice is
`LanguageServerModule`, in `source/adapter/languageserver/`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedLanguageServer

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EditorModule, ImmutableModule, OperationModule,
    ReferenceModule
using ProjecturedPlatform: DomainModule, FileFormatModule, GraphicsModule,
    ProjectionAlgebraModule, SerializationModule, StyleModule, TextModule, UndoModule,
    WidgetModule

using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/adapter/languageserver/LanguageServerModule.jl")

# A person loads this package by name, so its names are exported here.
using .LanguageServerModule

# The view of a source file is a natural row, which every first window of the
# display builds.
# The workload of this package: the natural rows of this domain, which every
# first window of the display builds.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(LanguageServerModule)
end

end # module ProjecturedLanguageServer

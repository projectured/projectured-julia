"""
    ProjecturedJSON

The JSON source domain: the document types (`JsonObject`, `JsonArray`,
`JsonString`, …), the text parser, the syntax projection that renders and edits
them, and the `JsonFile` wrapper that reads and writes `.json`.

Depends only on the three engine packages, and on no other domain.

The loop below binds every submodule of the packages below this one as a `const`,
so a source file here names a module exactly as the module names itself — inside
a submodule of `ProjecturedJSON`, `..SyntaxModule` resolves through the
`const SyntaxModule = ProjecturedPlatform.SyntaxModule` the loop wrote. The
`parentmodule` guard skips a package's re-exported aliases of a lower package, so
each module is bound once, under its own name.
"""
module ProjecturedJSON

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    OperationModule, ProjectionModule, ReferenceModule, SelectionModule
using ProjecturedPlatform: AssistantModule, CollectionModule, DisplayModule, DomainModule,
    FileFormatModule, FocusModule, NaturalModule, PrimitiveModule, ProjectionAlgebraModule,
    SerializationModule, StyleModule, SyntaxModule, TextModule, TooltipModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/json/JsonModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedJSON`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .JsonModule

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(JsonModule)
    run_file_workload(JsonModule.JsonFile)
end

end # module ProjecturedJSON

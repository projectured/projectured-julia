"""
    ProjecturedXML

The XML source domain.

The element and attribute documents, the text parser, the syntax projection,
and the `XmlFile` wrapper that reads and writes `.xml`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedXML

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    ProjectionModule, ReferenceModule, SelectionModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, NaturalModule,
    PrimitiveModule, ProjectionAlgebraModule, SerializationModule, StyleModule,
    SyntaxModule, TextModule, TooltipModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/xml/XmlModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedXML`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .XmlModule

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(XmlModule)
    run_file_workload(XmlModule.XmlFile)
end

end # module ProjecturedXML

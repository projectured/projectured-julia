"""
    ProjecturedPDF

The PDF backend. It exports the graphics domain as a vector PDF and needs no
third-party package, so the umbrella still aggregates it. It is a peer of
`ProjecturedSDL`, `ProjecturedWeb` and `ProjecturedConsole`, which is what a
concrete backend is.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedPDF

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, IoMapModule, ProjectionModule, ReferenceModule
using ProjecturedPlatform: GraphicsModule, StyleModule

include("../../../source/backend/pdf/PdfModule.jl")

# A person loads this package by name, so its names are exported here.
using .PdfModule: write_pdf, GraphicsCanvasToPdfFile
export write_pdf, GraphicsCanvasToPdfFile

# A person who names this package gets the names that most users call.
using ProjecturedPlatform.EssentialsModule

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedPDF

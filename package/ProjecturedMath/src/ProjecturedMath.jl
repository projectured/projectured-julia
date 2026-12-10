"""
    ProjecturedMath

The mathematical notation domain.

The formula documents and their two printers: a linear one through syntax, and
a two-dimensional typesetter that places real boxes and draws them directly.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedMath

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, CellStructModule, DocumentModule, EventModule,
    GestureBindingModule, GestureModule, IntentModule, IoMapModule, OperationModule,
    ProjectionModule, ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, GraphicsModule, NaturalModule,
    PrimitiveModule, ProjectionAlgebraModule, SerializationModule, StyleModule,
    SyntaxModule, TextModule, TooltipModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/math/MathModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedMath`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .MathModule

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(MathModule)
    run_file_workload(MathModule.MathFile)
end

end # module ProjecturedMath

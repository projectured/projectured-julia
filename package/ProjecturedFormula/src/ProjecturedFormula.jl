"""
    ProjecturedFormula

The spreadsheet formula domain.

A cell formula and its syntax projection. A formula's expression is a Julia
expression, so this depends on `ProjecturedJulia`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedFormula

using ProjecturedJulia
using ProjecturedKernel
using ProjecturedMath
using ProjecturedPlatform

using ProjecturedJulia: JuliaModule
using ProjecturedKernel: AgentModule, CellModule, DocumentModule, EditorModule, EventModule,
    GestureBindingModule, GestureModule, IntentModule, IoMapModule, OperationModule,
    ProjectionModule, ReferenceModule, ToolModule
using ProjecturedMath: MathModule
using ProjecturedPlatform: AssistantModule, CollectionModule, DomainModule, LayoutModule,
    NaturalModule, PrimitiveModule, ProjectionAlgebraModule, SerializationModule,
    StyleModule, SyntaxModule, TextModule, TooltipModule, WidgetModule

using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/formula/FormulaModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedFormula`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .FormulaModule

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(FormulaModule)
end

end # module ProjecturedFormula

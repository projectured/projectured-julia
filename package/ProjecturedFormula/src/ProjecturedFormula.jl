"""
    ProjecturedFormula

The spreadsheet formula domain.

A cell formula and its syntax projection. A formula's expression is a Julia
expression, so this depends on `ProjecturedJulia`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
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

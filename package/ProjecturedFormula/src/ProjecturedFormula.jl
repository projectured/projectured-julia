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

for _src in (ProjecturedJulia, ProjecturedKernel, ProjecturedMath, ProjecturedPlatform)
    for _n in names(_src; all = true)
        isdefined(_src, _n) || continue
        _m = getfield(_src, _n)
        # Every submodule of a Projectured package this source binds: the ones it
        # defines, and the ones it re-aliases from a package below it.
        (_m isa Module && _m !== _src && parentmodule(_m) !== Main) || continue
        Core.eval(@__MODULE__, Expr(:const, Expr(:(=), _n, _m)))
    end
end

include("../../../source/domain/formula/FormulaModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedFormula`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .FormulaModule
for _n in names(FormulaModule)
    _n === :FormulaModule || Core.eval(@__MODULE__, Expr(:export, _n))
end

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(FormulaModule)
end

end # module ProjecturedFormula

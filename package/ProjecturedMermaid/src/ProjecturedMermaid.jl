"""
    ProjecturedMermaid

The Mermaid diagram domain.

The documents of a sequence diagram, a flowchart, a state diagram and a pie chart,
the reader of their text, the text form that writes them back, and the format of a
`.mmd` file.

The diagrams draw through the sequence chart, the graph and the chart, so this
depends on `ProjecturedSequenceChart`, `ProjecturedGraph` and `ProjecturedChart`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedMermaid

using ProjecturedChart
using ProjecturedGraph
using ProjecturedKernel
using ProjecturedPlatform
using ProjecturedSequenceChart

using ProjecturedChart: ChartModule
using ProjecturedGraph: GraphModule
using ProjecturedKernel: CellModule, DocumentModule, IoMapModule, ProjectionModule,
    ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, NaturalModule,
    ProjectionAlgebraModule, SerializationModule, StyleModule, SyntaxModule, TextModule,
    WidgetModule
using ProjecturedSequenceChart: SequenceChartModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

for _src in (ProjecturedChart, ProjecturedGraph, ProjecturedKernel, ProjecturedPlatform, ProjecturedSequenceChart)
    for _n in names(_src; all = true)
        isdefined(_src, _n) || continue
        _m = getfield(_src, _n)
        # Every submodule of a Projectured package this source binds: the ones it
        # defines, and the ones it re-aliases from a package below it.
        (_m isa Module && _m !== _src && parentmodule(_m) !== Main) || continue
        Core.eval(@__MODULE__, Expr(:const, Expr(:(=), _n, _m)))
    end
end

include("../../../source/domain/mermaid/MermaidModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedMermaid`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .MermaidModule
for _n in names(MermaidModule)
    _n === :MermaidModule || Core.eval(@__MODULE__, Expr(:export, _n))
end

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(MermaidModule)
    run_file_workload(MermaidModule.MermaidFile)
end

end # module ProjecturedMermaid

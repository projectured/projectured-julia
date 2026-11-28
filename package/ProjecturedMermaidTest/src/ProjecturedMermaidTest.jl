"""
    ProjecturedMermaidTest

The Mermaid tier of the test-package DAG: the suites whose fixtures are Mermaid
diagrams. A suite whose fixture names several domains lives in `ProjecturedTest`
instead.

Everything is aggregated by `test_mermaid()`.
"""
module ProjecturedMermaidTest

using Test
import ProjecturedMermaid
import ProjecturedChart
import ProjecturedGraph
import ProjecturedKernel
import ProjecturedPlatform
import ProjecturedSequenceChart
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedMermaidExample
using ProjecturedPlatformExample
using ProjecturedPlatformTest

const _SOURCES = (ProjecturedPlatform, ProjecturedMermaid, ProjecturedChart, ProjecturedGraph, ProjecturedKernel,
                  ProjecturedSequenceChart)

for _src in _SOURCES
    _srcname = nameof(_src)
    for _n in names(_src; all = true)
        isdefined(_src, _n) || continue
        _m = getfield(_src, _n)
        # Every submodule of a Projectured package this source binds: the ones it
        # defines, and the ones it re-aliases from a package below it.
        (_m isa Module && _m !== _src && parentmodule(_m) !== Main) || continue
        # An aggregate repeats the modules and the names that this loop binds.
        nameof(_m) in (:KernelModule, :PlatformModule) && continue
        Core.eval(@__MODULE__, Expr(:const, Expr(:(=), _n, _m)))
        _syms = [s for s in names(_m) if s !== nameof(_m) && isdefined(_m, s)]
        isempty(_syms) && continue
        Core.eval(@__MODULE__, Expr(:using, Expr(:(:),
            Expr(:., _srcname, _n), (Expr(:., s) for s in _syms)...)))
    end
end

include("../../../test/domain/mermaid/document/MermaidParserTest.jl")
include("../../../test/domain/mermaid/projection/MermaidToSyntaxTest.jl")
include("../../../test/domain/mermaid/projection/MermaidDrawingTest.jl")

include("../../../test/domain/mermaid/MermaidSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_mermaid)

end # module ProjecturedMermaidTest

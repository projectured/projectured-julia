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

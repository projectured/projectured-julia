"""
    ProjecturedSequenceChartTest

The SequenceChart tier of the test-package DAG: the suites whose fixtures are sequencechart
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_sequencechart()`.
"""
module ProjecturedSequenceChartTest

using Test
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedSequenceChart
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedSequenceChartExample
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/sequencechart/projection/SequenceChartGeometryTest.jl")
include("../../../test/domain/sequencechart/projection/SequenceChartProjectionTest.jl")
include("../../../test/domain/sequencechart/projection/SequenceChartThemeTest.jl")
include("../../../test/domain/sequencechart/editor/SequenceChartVerbsTest.jl")
include("../../../test/domain/sequencechart/editor/SequenceChartViewGestureTest.jl")

include("../../../test/domain/sequencechart/SequenceChartSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_sequencechart)

end # module ProjecturedSequenceChartTest

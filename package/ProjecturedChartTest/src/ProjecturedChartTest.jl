"""
    ProjecturedChartTest

The Chart tier of the test-package DAG: the suites whose fixtures are chart
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_chart()`.
"""
module ProjecturedChartTest

using Test
import ProjecturedChart
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedChartExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/chart/projection/ChartProjectionTest.jl")
include("../../../test/domain/chart/projection/ChartTimeAxisTest.jl")
include("../../../test/domain/chart/projection/ChartThemeTest.jl")
include("../../../test/domain/chart/projection/ChartPieTest.jl")
include("../../../test/domain/chart/editor/ChartVerbsTest.jl")
include("../../../test/domain/chart/editor/ChartTabTest.jl")
include("../../../test/domain/chart/editor/ChartViewGestureTest.jl")

include("../../../test/domain/chart/ChartSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_chart)

end # module ProjecturedChartTest

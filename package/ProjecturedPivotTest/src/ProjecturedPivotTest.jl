"""
    ProjecturedPivotTest

The Pivot tier of the test-package DAG: the suites whose fixtures are pivot
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_pivot()`.
"""
module ProjecturedPivotTest

using Test
import ProjecturedPivot
import ProjecturedChart
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedPivotExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/pivot/document/PivotCrossTableTest.jl")
include("../../../test/domain/pivot/document/PivotTotalsTest.jl")
include("../../../test/domain/pivot/document/PivotDerivedTest.jl")
include("../../../test/domain/pivot/document/PivotTableDisplayTest.jl")
include("../../../test/domain/pivot/projection/PivotTableToWidgetTest.jl")
include("../../../test/domain/pivot/projection/PivotZoneEditTest.jl")
include("../../../test/domain/pivot/projection/PivotCellViewTest.jl")
include("../../../test/domain/pivot/projection/PivotChartViewTest.jl")
include("../../../test/domain/pivot/projection/PivotGroupViewTest.jl")
include("../../../test/domain/pivot/editor/PivotModuleTest.jl")

include("../../../test/domain/pivot/PivotSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_pivot)

end # module ProjecturedPivotTest

"""
    ProjecturedGraphTest

The Graph tier of the test-package DAG: the suites whose fixtures are graph
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_graph()`.
"""
module ProjecturedGraphTest

using Test
import ProjecturedGraph
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample
using ProjecturedXMLExample
import ProjecturedJSON
import ProjecturedXML
using ProjecturedGraphExample
using ProjecturedKernelTest
using ProjecturedPlatformTest

include("../../../test/domain/graph/document/GraphNoteTest.jl")
include("../../../test/domain/graph/projection/GraphProjectionTest.jl")
include("../../../test/domain/graph/projection/FruchtermanReingoldLayoutTest.jl")
include("../../../test/domain/graph/projection/GraphVertexShapeTest.jl")
include("../../../test/domain/graph/projection/LayeredLayoutTest.jl")
include("../../../test/domain/graph/projection/GraphThemeTest.jl")
include("../../../test/domain/graph/projection/GraphVertexDragTest.jl")
include("../../../test/domain/graph/projection/GraphLayoutZoomTest.jl")
include("../../../test/domain/graph/projection/GraphScrollPaneTest.jl")
include("../../../test/domain/graph/projection/GraphContextMenuTest.jl")

include("../../../test/domain/graph/GraphSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_graph)

end # module ProjecturedGraphTest

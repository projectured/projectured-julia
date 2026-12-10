"""
    ProjecturedFSMTest

The Fsm tier of the test-package DAG: the suites whose fixtures are fsm
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_fsm()`.
"""
module ProjecturedFSMTest

using Test
import ProjecturedFSM
import ProjecturedGraph
import ProjecturedJulia
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedGraphExample
using ProjecturedKernelExample
using ProjecturedPlatformExample
using ProjecturedXMLExample
import ProjecturedJSON
import ProjecturedXML
using ProjecturedFSMExample
using ProjecturedKernelTest
using ProjecturedPlatformTest

include("../../../test/domain/fsm/document/FsmDocumentTest.jl")
include("../../../test/domain/fsm/projection/FsmDiagramTest.jl")
include("../../../test/domain/fsm/projection/FsmToJuliaCodeTest.jl")
include("../../../test/domain/fsm/projection/FsmExampleRunTest.jl")
include("../../../test/domain/fsm/projection/FsmToSyntaxTest.jl")
include("../../../test/domain/fsm/projection/FsmThemeTest.jl")

include("../../../test/domain/fsm/FsmSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_fsm)

end # module ProjecturedFSMTest

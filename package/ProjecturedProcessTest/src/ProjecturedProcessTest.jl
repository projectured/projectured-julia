"""
    ProjecturedProcessTest

The Process tier of the test-package DAG: the suites whose fixtures are process
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_process()`.
"""
module ProjecturedProcessTest

using Test
import ProjecturedGraph
import ProjecturedJulia
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedProcess
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedProcessExample
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/process/document/ProcessDocumentTest.jl")
include("../../../test/domain/process/projection/ProcessDebugTest.jl")
include("../../../test/domain/process/projection/ProcessDiagramTest.jl")
include("../../../test/domain/process/projection/ProcessToJuliaCodeTest.jl")
include("../../../test/domain/process/projection/ProcessToSyntaxTest.jl")
include("../../../test/domain/process/projection/ProcessThemeTest.jl")

include("../../../test/domain/process/ProcessSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_process)

end # module ProjecturedProcessTest

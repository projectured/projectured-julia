"""
    ProjecturedRSTTest

The Rst tier of the test-package DAG: the suites whose fixtures are rst
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_rst()`.
"""
module ProjecturedRSTTest

using Test
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedRST
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedRSTExample
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/rst/document/RstParserTest.jl")
include("../../../test/domain/rst/document/RstLinkTargetTest.jl")
include("../../../test/domain/rst/projection/RstEmbedCardTest.jl")
include("../../../test/domain/rst/projection/RstThemeTest.jl")
include("../../../test/domain/rst/projection/RstToSyntaxTest.jl")

include("../../../test/domain/rst/RstSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_rst)

end # module ProjecturedRSTTest

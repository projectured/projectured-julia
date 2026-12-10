"""
    ProjecturedResearchTest

The Research tier of the test-package DAG: the suites whose fixtures are
research documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_research()`.
"""
module ProjecturedResearchTest

using Test
import Dates
import ProjecturedResearch
import ProjecturedKernel
import ProjecturedPlatform
using ProjecturedResearchExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/research/document/ResearchDocumentTest.jl")
include("../../../test/domain/research/document/ResearchEditsTest.jl")
include("../../../test/domain/research/projection/ResearchToWidgetTest.jl")
include("../../../test/domain/research/projection/ResearchWalkthroughTest.jl")
include("../../../test/domain/research/projection/ResearchMapToGraphTest.jl")
include("../../../test/domain/research/projection/ResearchRosterTest.jl")
include("../../../test/domain/research/projection/ResearchExplorerTest.jl")
include("../../../test/domain/research/assistant/ResearchAssistantApiTest.jl")

include("../../../test/domain/research/ResearchSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_research)

end # module ProjecturedResearchTest

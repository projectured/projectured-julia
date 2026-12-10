"""
    ProjecturedWorkflowTest

The Workflow tier of the test-package DAG: the suites whose fixtures are
workflow documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_workflow()`.
"""
module ProjecturedWorkflowTest

using Test
import Dates
import ProjecturedWorkflow
import ProjecturedKernel
import ProjecturedPlatform
using ProjecturedWorkflowExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/workflow/document/WorkflowDocumentTest.jl")
include("../../../test/domain/workflow/document/WorkflowEditsTest.jl")
include("../../../test/domain/workflow/document/WorkflowStageExampleTest.jl")
include("../../../test/domain/workflow/document/WorkflowListTest.jl")
include("../../../test/domain/workflow/projection/WorkflowToWidgetTest.jl")
include("../../../test/domain/workflow/projection/WorkflowJournalToWidgetTest.jl")
include("../../../test/domain/workflow/projection/WorkflowWalkthroughTest.jl")
include("../../../test/domain/workflow/assistant/WorkflowAssistantApiTest.jl")
include("../../../test/domain/workflow/assistant/WorkflowConversationTest.jl")

include("../../../test/domain/workflow/WorkflowSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_workflow)

end # module ProjecturedWorkflowTest

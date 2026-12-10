"""
    ProjecturedGitTest

The Git tier of the test-package DAG: the suites whose fixtures are git
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_git()`.
"""
module ProjecturedGitTest

using Test
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedGit
using ProjecturedGitExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/git/GitParseTest.jl")
include("../../../test/domain/git/GitReadTest.jl")
include("../../../test/domain/git/GitRangeTest.jl")
include("../../../test/domain/git/GitViewTest.jl")
include("../../../test/domain/git/GitGestureTest.jl")
include("../../../test/domain/git/GitVerbTest.jl")

include("../../../test/domain/git/GitSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_git)

end # module ProjecturedGitTest

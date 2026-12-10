"""
    ProjecturedMarkdownTest

The Markdown tier of the test-package DAG: the suites whose fixtures are markdown
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_markdown()`.
"""
module ProjecturedMarkdownTest

using Test
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedMarkdown
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedMarkdownExample
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/markdown/MarkdownParserTest.jl")
include("../../../test/domain/markdown/MarkdownWrapTest.jl")
include("../../../test/domain/markdown/MarkdownEmbedCardTest.jl")
include("../../../test/domain/markdown/MarkdownTableTest.jl")
include("../../../test/domain/markdown/MarkdownImageLeafTest.jl")
include("../../../test/domain/markdown/MarkdownImagePictureTest.jl")
include("../../../test/domain/markdown/MarkdownLinkTargetTest.jl")
include("../../../test/domain/markdown/MarkdownCodeBlockEditTest.jl")
include("../../../test/domain/markdown/projection/MarkdownThemeTest.jl")
include("../../../test/domain/markdown/projection/MarkdownToSyntaxTest.jl")
include("../../../test/domain/markdown/projection/MarkdownViewTest.jl")
include("../../../test/domain/markdown/MarkdownSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_markdown)

end # module ProjecturedMarkdownTest

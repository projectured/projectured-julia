"""
    ProjecturedJuliaTest

The Julia tier of the test-package DAG: the suites whose fixtures are julia
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_julia()`.
"""
module ProjecturedJuliaTest

using Test
import ProjecturedJulia
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedJuliaExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/julia/document/JuliaParserTest.jl")
include("../../../test/domain/julia/document/JuliaFileNoteTest.jl")
include("../../../test/domain/julia/document/JuliaExpressionTest.jl")
include("../../../test/domain/julia/document/JuliaDefinitionTest.jl")
include("../../../test/domain/julia/document/JuliaDuplicateTest.jl")
include("../../../test/domain/julia/document/JuliaRosterTest.jl")
include("../../../test/domain/julia/document/JuliaWorkloadFileTest.jl")
include("../../../test/domain/julia/projection/JuliaToSyntaxTest.jl")
include("../../../test/domain/julia/projection/JuliaThemeTest.jl")
include("../../../test/domain/julia/projection/JuliaCodePiecesTest.jl")
include("../../../test/domain/julia/projection/JuliaFileViewTest.jl")
include("../../../test/domain/julia/editor/JuliaTypeinTest.jl")
include("../../../test/domain/julia/editor/ConversationEditorTest.jl")
include("../../../test/domain/julia/editor/JuliaTooltipTest.jl")
include("../../../test/domain/julia/editor/TooltipWindowTest.jl")

include("../../../test/domain/julia/JuliaSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_julia)

end # module ProjecturedJuliaTest

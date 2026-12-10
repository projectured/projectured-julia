"""
    ProjecturedMathTest

The Math tier of the test-package DAG: the suites whose fixtures are math
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_math()`.
"""
module ProjecturedMathTest

using Test
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedMath
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedMathExample
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/math/projection/MathToSyntaxTest.jl")
include("../../../test/domain/math/projection/MathToGraphicsTest.jl")
include("../../../test/domain/math/projection/MathThemeTest.jl")
include("../../../test/domain/math/document/MathParserTest.jl")

include("../../../test/domain/math/MathSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_math)

end # module ProjecturedMathTest

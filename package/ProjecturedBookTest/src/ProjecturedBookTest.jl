"""
    ProjecturedBookTest

The Book tier of the test-package DAG: the suites whose fixtures are book
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_book()`.
"""
module ProjecturedBookTest

using Test
import ProjecturedBook
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedBookExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/book/projection/BookToSyntaxTest.jl")
include("../../../test/domain/book/projection/BookThemeTest.jl")

include("../../../test/domain/book/BookSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_book)

end # module ProjecturedBookTest

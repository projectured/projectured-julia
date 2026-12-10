"""
    ProjecturedSQLTest

The Sql tier of the test-package DAG: the suites whose fixtures are sql
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_sql()`.
"""
module ProjecturedSQLTest

using Test
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedSQL
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedSQLExample
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/sql/document/SqlDocumentTest.jl")
include("../../../test/domain/sql/document/SqlParserTest.jl")
include("../../../test/domain/sql/projection/SqlToSyntaxTest.jl")
include("../../../test/domain/sql/projection/SqlThemeTest.jl")

include("../../../test/domain/sql/SqlSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_sql)

end # module ProjecturedSQLTest

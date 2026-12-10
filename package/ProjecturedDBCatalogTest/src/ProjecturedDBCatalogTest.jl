"""
    ProjecturedDBCatalogTest

The DbCatalog tier of the test-package DAG: the suites whose fixtures are dbcatalog
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_dbcatalog()`.
"""
module ProjecturedDBCatalogTest

using Test
import ProjecturedDBCatalog
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedSQL
using ProjecturedDBCatalogExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/dbcatalog/external/DbCatalogSqlTest.jl")
include("../../../test/domain/dbcatalog/projection/DbCatalogThemeTest.jl")

include("../../../test/domain/dbcatalog/DbCatalogSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_dbcatalog)

end # module ProjecturedDBCatalogTest

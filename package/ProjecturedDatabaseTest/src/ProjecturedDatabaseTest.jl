"""
    ProjecturedDatabaseTest

The Database tier of the test-package DAG: the suites whose fixtures are database
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_database_domain()`.
"""
module ProjecturedDatabaseTest

using Test
import ProjecturedDatabase
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedDatabaseExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/database/document/DatabaseDocumentTest.jl")

include("../../../test/domain/database/DatabaseSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_database)

end # module ProjecturedDatabaseTest

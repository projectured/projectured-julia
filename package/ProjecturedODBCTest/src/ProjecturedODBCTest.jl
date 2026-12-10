"""
    ProjecturedODBCTest

Test package for the opt-in `ProjecturedODBC` adapter. Hosts the live-database
suites moved down from the umbrella:

- `DatabaseTest` — the ODBC adapter, raw execute/insert, and DDL round-trips;
- `DbCatalogTest` — the catalog introspection + DbCatalog projections.

Most tests skip when no database is reachable (`skip_if_no_db`), so the suite is
inert without a live DB. Needs the ODBC driver, so it precompiles and runs only
where that is installed.
"""
module ProjecturedODBCTest

using Test
import ProjecturedConsole
import ProjecturedDatabase
import ProjecturedDBCatalog
import ProjecturedKernel
import ProjecturedODBC
import ProjecturedPDF
import ProjecturedPlatform
import ProjecturedSQL
using ProjecturedKernelTest

# Live-DB fixture helpers shared by the two suites (moved down with them from the
# umbrella). `execute_db_raw` / `insert_into_db!` / `RawDatabaseResult` come from
# `using ProjecturedODBC`.
include("../../../test/adapter/odbc/OdbcSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_odbc)

end # module ProjecturedODBCTest

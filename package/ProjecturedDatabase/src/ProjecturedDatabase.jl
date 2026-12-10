"""
    ProjecturedDatabase

The database connection domain.

The database and instance documents, and the `make_database_adapter` seam.
The seam is owned here because a database adapter is a database concept; the
ODBC driver that implements it lives in the opt-in `ProjecturedODBC`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedDatabase

using ProjecturedKernel

using ProjecturedKernel: DocumentModule, OperationModule, ReferenceModule

include("../../../source/domain/database/DatabaseModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedDatabase`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .DatabaseModule

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedDatabase

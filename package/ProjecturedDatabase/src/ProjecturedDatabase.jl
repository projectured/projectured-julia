"""
    ProjecturedDatabase

The database connection domain.

The database and instance documents, and the `make_database_adapter` seam.
The seam is owned here because a database adapter is a database concept; the
ODBC driver that implements it lives in the opt-in `ProjecturedODBC`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedDatabase

using ProjecturedKernel

using ProjecturedKernel: DocumentModule, OperationModule, ReferenceModule

include("../../../source/domain/database/DatabaseModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedDatabase`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .DatabaseModule
export ACDatabaseCredentials, ACDatabaseInstance, ACDatabaseTable, ADatabaseCredentials,
       ADatabaseInstance, ADatabaseTable, DCDatabaseCredentials, DCDatabaseInstance,
       DCDatabaseTable, DatabaseAdapter, DatabaseCredentials, DatabaseDocument,
       DatabaseInstance, DatabaseInstanceDocument, DatabaseTable, ICDatabaseCredentials,
       ICDatabaseInstance, ICDatabaseTable, InsertDatabaseRowOperation,
       MCDatabaseCredentials, MCDatabaseInstance, MCDatabaseTable, MDatabaseCredentials,
       MDatabaseInstance, MDatabaseTable, RCDatabaseCredentials, RCDatabaseInstance,
       RCDatabaseTable, RawDatabaseResult, UpdateDatabaseCellOperation, close_db!,
       connect_db!, delete_from_db!, execute_db_raw, get_db_catalog_columns,
       get_db_catalog_databases, get_db_catalog_foreign_keys, get_db_catalog_schemas,
       get_db_catalog_tables, get_db_rowid_column, insert_into_db!, is_db_alive,
       make_database_adapter, query_db, update_db!

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedDatabase

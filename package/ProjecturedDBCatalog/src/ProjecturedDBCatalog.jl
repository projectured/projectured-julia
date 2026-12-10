"""
    ProjecturedDBCatalog

The database catalog domain.

The schema, table and column documents, the projection that turns a catalog
query into SQL, and the syntax projection. It depends on `ProjecturedSQL`
because its output is a SQL statement.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedDBCatalog

using ProjecturedKernel
using ProjecturedPlatform
using ProjecturedSQL

using ProjecturedKernel: CellModule, DocumentModule, GestureBindingModule, IoMapModule,
    ProjectionModule, ReferenceModule
using ProjecturedPlatform: CollectionModule, ProjectionAlgebraModule, StyleModule,
    SyntaxModule, TextModule
using ProjecturedSQL: SqlModule

include("../../../source/domain/dbcatalog/DbCatalogModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedDBCatalog`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .DbCatalogModule
export ACDbCatalogColumn, ACDbCatalogDatabase, ACDbCatalogRdbms, ACDbCatalogSchema,
       ACDbCatalogTable, ACDbCatalogTheme, ADbCatalogColumn, ADbCatalogDatabase,
       ADbCatalogRdbms, ADbCatalogSchema, ADbCatalogTable, ADbCatalogTheme,
       DCDbCatalogColumn, DCDbCatalogDatabase, DCDbCatalogRdbms, DCDbCatalogSchema,
       DCDbCatalogTable, DCDbCatalogTheme, DbCatalogColumn, DbCatalogColumnToSql,
       DbCatalogColumnToSyntaxLeaf, DbCatalogDatabase, DbCatalogDatabaseToSql,
       DbCatalogDatabaseToSyntaxNode, DbCatalogDocument, DbCatalogRdbms,
       DbCatalogRdbmsToSql, DbCatalogRdbmsToSyntaxNode, DbCatalogSchema,
       DbCatalogSchemaToSql, DbCatalogSchemaToSyntaxNode, DbCatalogTable,
       DbCatalogTableToSql, DbCatalogTableToSyntaxNode, DbCatalogTheme, DbCatalogToSql,
       DbCatalogToSyntax, ICDbCatalogColumn, ICDbCatalogDatabase, ICDbCatalogRdbms,
       ICDbCatalogSchema, ICDbCatalogTable, ICDbCatalogTheme, MCDbCatalogColumn,
       MCDbCatalogDatabase, MCDbCatalogRdbms, MCDbCatalogSchema, MCDbCatalogTable,
       MCDbCatalogTheme, MDbCatalogColumn, MDbCatalogDatabase, MDbCatalogRdbms,
       MDbCatalogSchema, MDbCatalogTable, MDbCatalogTheme, RCDbCatalogColumn,
       RCDbCatalogDatabase, RCDbCatalogRdbms, RCDbCatalogSchema, RCDbCatalogTable,
       RCDbCatalogTheme, ScaledDbCatalogTheme, get_db_catalog_style,
       is_dbcatalog_marker_eligible

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedDBCatalog

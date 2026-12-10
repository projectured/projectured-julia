"""
    DbCatalogModule

PostgreSQL catalog documents: a database system, its databases, schemas, tables and
columns, in one tree:
`DbCatalogRdbms → DbCatalogDatabase → DbCatalogSchema → DbCatalogTable → DbCatalogColumn`

No global state — constructors are plain wrappers with no side effects.
"""
module DbCatalogModule

using ..SqlModule

# Imported to extend: this module adds a method to each of these.
import ..ProjectionModule: print_document, map_reference_forward, map_reference_backward
import ..ProjectionModule: map_operation_backward
import ..GestureBindingModule: read_gesture

using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..IoMapModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..StyleModule
using ..SyntaxModule
using ..TextModule

export DbCatalogDocument
export DbCatalogRdbmsToSql, DbCatalogDatabaseToSql, DbCatalogSchemaToSql,
       DbCatalogTableToSql, DbCatalogColumnToSql, DbCatalogToSql
export DbCatalogTheme, ScaledDbCatalogTheme
export DbCatalogColumnToSyntaxLeaf, DbCatalogTableToSyntaxNode, DbCatalogSchemaToSyntaxNode,
       DbCatalogDatabaseToSyntaxNode, DbCatalogRdbmsToSyntaxNode, DbCatalogToSyntax,
       is_dbcatalog_marker_eligible
export DbCatalogRdbms, DbCatalogDatabase


include("DbCatalogDocument.jl")
include("DbCatalogToSql.jl")
include("DbCatalogTheme.jl")
include("DbCatalogToSyntax.jl")

end # module

"""
    ProjecturedDBCatalogExample

The DbCatalog tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedDBCatalogExample

import ProjecturedDBCatalog
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedSQL
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/dbcatalog/DbCatalogDocumentExample.jl")

export make_db_catalog_column_document_example, make_db_catalog_table_document_example, make_db_catalog_schema_document_example
export make_db_catalog_database_document_example, make_db_catalog_rdbms_document_example

end # module ProjecturedDBCatalogExample

"""
    ProjecturedPivotExample

The Pivot tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedPivotExample

import ProjecturedPivot
import ProjecturedChart
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample

include("../../../example/domain/pivot/PivotDocumentExample.jl")
include("../../../example/domain/pivot/PivotProjectionExample.jl")

export make_pivot_sales_rows, make_pivot_document_example, make_pivot_pane_document_example,
       make_pivot_part_table_document_example, make_pivot_chart_cell_document_example,
       make_pivot_projection_example

end # module ProjecturedPivotExample

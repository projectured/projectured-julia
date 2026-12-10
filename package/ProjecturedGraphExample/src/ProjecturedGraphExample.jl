"""
    ProjecturedGraphExample

The Graph tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedGraphExample

import ProjecturedGraph
import ProjecturedJSON
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedXML
using ProjecturedKernelExample
using ProjecturedPlatformExample
using ProjecturedXMLExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/graph/GraphDocumentExample.jl")
include("../../../example/domain/graph/GraphProjectionExample.jl")

export make_graph_document_example, make_graph_graph_document_example, make_graph_layout_document_example
export make_graph_projection_example
export make_graph_services_document_example, make_graph_services_projection_example

end # module ProjecturedGraphExample

"""
    ProjecturedProcessExample

The Process tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedProcessExample

import ProjecturedGraph
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedProcess
import ProjecturedJulia
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/process/ProcessDocumentExample.jl")
include("../../../example/domain/process/ProcessProjectionExample.jl")

export make_process_step_document_example, make_process_sequence_document_example, make_process_decision_document_example
export make_process_while_document_example, make_process_foreach_document_example, make_process_return_document_example
export make_process_insertion_document_example, make_process_transmit_document_example, make_process_drain_document_example
export make_process_break_document_example, make_process_continue_document_example
export make_process_terminal_document_example, make_process_edge_label_document_example
export make_process_document_example, make_process_model_document_example, make_process_diagram_document_example
export make_process_projection_example, make_process_diagram_projection_example

end # module ProjecturedProcessExample

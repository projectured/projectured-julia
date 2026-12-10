"""
    ProjecturedFSMExample

The Fsm tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedFSMExample

import ProjecturedFSM
import ProjecturedGraph
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedJulia
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/fsm/FsmDocumentExample.jl")
include("../../../example/domain/fsm/FsmProjectionExample.jl")

export make_fsm_variable_document_example, make_fsm_timer_document_example, make_fsm_event_document_example
export make_fsm_state_document_example, make_fsm_transition_document_example, make_fsm_insertion_document_example
export make_fsm_machine_document_example, make_fsm_component_document_example, make_fsm_toggle_document_example
export make_fsm_crossing_document_example, make_fsm_alternating_bit_document_example
export make_fsm_alternating_bit_diagram_document_example
export make_fsm_tcp_document_example, make_fsm_document_example, make_fsm_diagram_document_example
export make_fsm_projection_example, make_fsm_diagram_projection_example

end # module ProjecturedFSMExample

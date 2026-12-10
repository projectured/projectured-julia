"""
    ProjecturedMermaidExample

The Mermaid tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The loop below rebuilds the flat `Projectured` namespace over this package's
sources.
"""
module ProjecturedMermaidExample

import ProjecturedMermaid
import ProjecturedChart
import ProjecturedGraph
import ProjecturedKernel
import ProjecturedPlatform
import ProjecturedSequenceChart
using ProjecturedKernelExample
using ProjecturedPlatformExample

include("../../../example/domain/mermaid/MermaidDocumentExample.jl")
include("../../../example/domain/mermaid/MermaidProjectionExample.jl")

export make_mermaid_sequence_diagram_document_example, make_mermaid_flowchart_document_example,
       make_mermaid_state_diagram_document_example, make_mermaid_pie_chart_document_example
export make_mermaid_participant_document_example, make_mermaid_message_document_example,
       make_mermaid_note_document_example, make_mermaid_frame_document_example,
       make_mermaid_node_document_example, make_mermaid_link_document_example,
       make_mermaid_link_chain_document_example, make_mermaid_subgraph_document_example,
       make_mermaid_state_document_example, make_mermaid_transition_document_example,
       make_mermaid_state_note_document_example, make_mermaid_pie_slice_document_example
export make_mermaid_projection_example

end # module ProjecturedMermaidExample

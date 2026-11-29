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

const _SOURCES = (ProjecturedPlatform, ProjecturedMermaid, ProjecturedChart, ProjecturedGraph, ProjecturedKernel,
                  ProjecturedSequenceChart)

for _src in _SOURCES
    _srcname = nameof(_src)
    for _n in names(_src; all = true)
        isdefined(_src, _n) || continue
        _m = getfield(_src, _n)
        # Every submodule of a Projectured package this source binds: the ones it
        # defines, and the ones it re-aliases from a package below it.
        (_m isa Module && _m !== _src && parentmodule(_m) !== Main) || continue
        # An aggregate repeats the modules and the names that this loop binds.
        nameof(_m) in (:KernelModule, :PlatformModule) && continue
        Core.eval(@__MODULE__, Expr(:const, Expr(:(=), _n, _m)))
        _syms = [s for s in names(_m) if s !== nameof(_m) && isdefined(_m, s)]
        isempty(_syms) && continue
        Core.eval(@__MODULE__, Expr(:using, Expr(:(:),
            Expr(:., _srcname, _n), (Expr(:., s) for s in _syms)...)))
    end
end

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

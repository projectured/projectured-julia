"""
    ProjecturedWorkflowExample

The Workflow tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The loop below binds the namespace of this package's sources, as the other
example packages do.
"""
module ProjecturedWorkflowExample

import ProjecturedWorkflow
import ProjecturedKernel
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample

include("../../../example/domain/workflow/WorkflowDocumentExample.jl")

export make_workflow_step_document_example, make_workflow_decision_document_example,
       make_workflow_entry_document_example, make_workflow_element_document_example,
       make_workflow_document_example, make_workflow_projection_example,
       make_workflow_journal_document_example, make_workflow_list_document_example
export make_workflow_goal_document_example, make_workflow_steps_document_example,
       make_workflow_substeps_document_example, make_workflow_open_decision_document_example,
       make_workflow_explored_document_example, make_workflow_recorded_document_example,
       make_workflow_elements_document_example

end # module ProjecturedWorkflowExample

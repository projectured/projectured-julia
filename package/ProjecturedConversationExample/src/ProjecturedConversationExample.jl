"""
    ProjecturedConversationExample

The Conversation tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedConversationExample

import ProjecturedPlatform
import ProjecturedJulia
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedMarkdown
using ProjecturedJuliaExample
using ProjecturedMarkdownExample
import ProjecturedJSON
import ProjecturedXML
import ProjecturedYAML
using ProjecturedJSONExample
using ProjecturedKernelExample
using ProjecturedPlatformExample
using ProjecturedXMLExample
using ProjecturedYAMLExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/platform/conversation/ConversationDocumentExample.jl")
include("../../../example/platform/conversation/ConversationProjectionExample.jl")
include("../../../example/platform/conversation/AssistantDocumentExample.jl")
include("../../../example/platform/conversation/AssistantProjectionExample.jl")
include("../../../example/platform/conversation/AssistantWorkDocumentExample.jl")

export _conversation_widget_graphics
export make_conversation_document_example, make_conversation_editor_document_example, make_conversation_part_document_example
export make_assistant_conversation_document_example
export make_conversation_turn_document_example, make_conversation_conversation_document_example, make_conversation_draft_document_example
export make_conversation_widget_projection_example, make_conversation_editor_projection_example
export make_assistant_document_example, make_assistant_projection_example
export make_assistant_work_document_example, make_agent_work_document_example,
       make_agent_terminal_command_document_example
export make_evaluator_form_document_example, make_evaluator_toplevel_document_example
export make_assistant_atom_document_example, make_assistant_list_document_example

end # module ProjecturedConversationExample

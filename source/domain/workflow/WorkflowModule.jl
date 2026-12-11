"""
    WorkflowModule

Workflow documents: the record of a piece of human work, as a tree of steps and
decisions. A workflow is an AND/OR tree. A step holds its sub-steps, which all
belong to it; a decision holds its options, of which one is chosen. Each node keeps
a dated journal and the documents of any domain that the work needs, as its
elements.

The domain includes:
- **The tree**: `WorkflowStep`, `WorkflowDecision`, `WorkflowOption`
- **The record**: `WorkflowEntry`
- **The views**: `WorkflowJournal`, the entries of a whole tree as a table, and
  `WorkflowList`, the workflows of the open files of an editor, which the
  explorer holds
"""
module WorkflowModule

import Dates

# Imported to extend: this module adds a method to each of these.
import ..ProjectionModule: print_document, map_operation_backward, map_reference_forward, map_reference_backward
import ..EditorModule: make_change, wrap_editor!, get_wrapper_layers, is_wrapper_default
import ..GestureBindingModule: read_gesture
import ..DocumentModule: get_document_title, get_view_state_fields, has_document_duplicate, is_walk_opaque
import ..DomainModule: make_pasted_document_operation, get_insertion_aliases, make_insertion_document,
                       get_document_decoration, accepts_pasted_document, accepts_opened_file,
                       make_document_view
import ..SerializationModule: pred_arguments, make_pred_document
import ..RosterModule: get_item_facets, compute_item_facet, collect_roster_parts, collect_roster_items,
                       get_roster_item_type, describe_roster_source, make_roster_source
import ..TreeModule: get_tree_children_steps, is_explorer_entry_type, is_session_explorer_entry_type
import ..DisplayModule: make_workload_file
import ..AssistantModule: get_assistant_api_description
import ..NaturalModule: make_natural_graphics_rows

using ..AgentModule
using ..ArrangementModule
using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..EditorModule
using ..FileFormatModule
using ..GestureBindingModule
using ..GestureModule
using ..ImmutableModule
using ..IoMapModule
using ..LayoutModule
using ..NaturalModule
using ..OperationModule
using ..OutlineModule
using ..PaneModule
using ..PrimitiveModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..RosterModule
using ..SelectionModule
using ..SerializationModule
using ..StyleModule
using ..ToolModule
using ..TooltipModule
using ..WidgetModule

export WorkflowDocument, WorkflowStep, WorkflowDecision, WorkflowOption, WorkflowEntry,
       WorkflowJournal, WORKFLOW_STEP_STATES, WORKFLOW_OPTION_STATES,
       WORKFLOW_ENTRY_KINDS, WORKFLOW_ENTRY_AUTHORS, format_workflow_time, get_workflow_time,
       find_workflow_time, get_workflow_states, is_workflow_node, get_workflow_node_title,
       get_workflow_node_children
export make_add_workflow_entry_operation, make_workflow_entry, make_workflow_state_operation,
       get_next_workflow_state, make_insert_workflow_node_operation, make_delete_workflow_node_operation,
       make_workflow_decision,
       make_choose_workflow_option_operation, start_workflow!,
       record_workflow_decision!,
       choose_workflow_option!, reject_workflow_option!, add_workflow_entry!, add_workflow_step!,
       change_workflow_state!, collect_workflow_entries
export WorkflowTheme, ScaledWorkflowTheme
export WorkflowNodeToWidget, WorkflowEntryToWidget, make_workflow_projections,
       make_workflow_graphics_entries, WorkflowToWidgetIoMap
export WorkflowJournalToWidget
export WorkflowList, get_session_workflow_list, WorkflowListToWidget

include("WorkflowDocument.jl")
include("WorkflowEdits.jl")
include("WorkflowTheme.jl")
include("WorkflowToWidget.jl")
include("WorkflowJournalToWidget.jl")
include("WorkflowList.jl")
include("WorkflowListToWidget.jl")

# The rows that let the renderer draw a workflow, and a node or an entry of one
# inside any other document.
make_natural_graphics_rows(::Val{:workflow}; measure, appearance) =
    make_workflow_graphics_entries(; measure, appearance)

# The workflows of the open files, as a source of a roster.
make_roster_source(::Val{:workflows}, link) = _OpenWorkflows(get_session_workflow_list())
describe_roster_source(::Val{:workflows}) =
    "the workflows of the open files of the session, each with its file as within"

# The sentence that the system text of a window says about a workflow: what a
# workflow records.
get_assistant_api_description(::Val{:workflow}) =
    "A workflow records the work as steps, decisions and elements."

# The file that a workload of the window opens (`run_file_workload`).
make_workload_file(::Type{WorkflowStep}) =
    (; name = "a.pred",
     text = print_pred_text(WorkflowStep(title = PrimitiveString("Survey the literature"), state = :done,
                                         journal = [WorkflowEntry(time = "2026-10-27T10:00:00",
                                             author = :person, kind = :comment,
                                             text = PrimitiveString("Keep the records readable."))])),
     shown = r"Survey the literature")

end # module

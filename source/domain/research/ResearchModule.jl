"""
    ResearchModule

Research documents: the record of a study of one problem, from the question to the
answer, by the scientific approach. A study holds nine kinds of item: questions,
sources, hypotheses, experiments, analyses, results, evidence, decisions and
answers. Each item records who made it, the person or the assistant, and when. An
item holds the items that it links to, and only a decision changes the status of an
item.

The domain includes:
- **The study**: `ResearchStudy`, which owns each item in the list of its kind
- **The items**: `ResearchQuestion`, `ResearchSource`, `ResearchHypothesis`,
  `ResearchExperiment`, `ResearchAnalysis`, `ResearchResult`, `ResearchEvidence`,
  `ResearchDecision`, `ResearchAnswer`
- **The prediction that a check tests**: `ResearchExpectation`
- **The views**: the outline of a study and the card of an item, and
  `ResearchMap`, the items of a study as a graph
"""
module ResearchModule

import Dates

using ..FormulaModule
using ..GraphModule
using ..ImmutableModule
using ..MarkdownModule
using ..MathModule

# Imported to extend: this module adds a method to each of these.
import ..EditorModule: make_change
import ..GestureBindingModule: read_gesture
import ..DocumentModule: get_document_title, get_view_state_fields
import ..ProjectionModule: print_document, map_operation_backward, map_reference_forward, map_reference_backward
import ..RosterModule: collect_roster_parts, collect_roster_items, get_roster_item_type,
                       get_item_facets, compute_item_facet
import ..TreeModule: get_tree_children_steps, format_tree_node_label, is_explorer_entry_type
import ..DomainModule: acquire_document!, release_document!, get_document_decoration, get_insertion_aliases, make_insertion_document,
                       make_pasted_document_operation, insertable
import ..DisplayModule: make_workload_file
import ..AssistantModule: get_assistant_api_description
import ..NaturalModule: make_natural_graphics_rows

using ..AgentModule
using ..AssistantModule
using ..CellModule
using ..ClipboardModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..EditorModule
using ..GestureBindingModule
using ..GestureModule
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

export ResearchDocument, ResearchItem, ResearchStudy, ResearchQuestion, ResearchSource,
       ResearchHypothesis, ResearchEvidence, ResearchDecision, ResearchAnswer, ResearchExperiment,
       ResearchAnalysis, ResearchResult, ResearchExpectation, ResearchDecisionDraft, RESEARCH_KINDS, RESEARCH_STATUSES,
       RESEARCH_AUTHORS, get_research_kind, has_research_status, collect_study_items,
       format_research_time, get_research_time, find_research_time, get_research_item_text
export find_study_item, collect_research_links, make_research_id, make_research_item,
       make_add_research_item_operation, collect_research_item_holders,
       make_delete_research_item_operation, make_record_decision_operation
export ResearchItemToWidget, ResearchStudyToWidget, make_research_projections, make_research_graphics_entries,
       ResearchToWidgetIoMap, describe_research_link, describe_research_expectation
export ResearchMap, ResearchMapToGraph, ResearchMapToGraphIoMap,
       make_research_map_projection
export StudyItems
export start_study!, add_question!, add_source!, add_hypothesis!,
       add_experiment!, add_analysis!, add_result!, add_evidence!, add_answer!, record_decision!,
       get_expectation_bounds, check_predictions!, add_study_section!, add_study_prose!,
       embed_in_study!, add_study_formula!, describe_study
export RESEARCH_STUDY_FILE_NAME, RESEARCH_REPORT_FILE_NAME, RESEARCH_CONVERSATION_FILE_NAME, collect_study_blocks,
       save_study_folder!, load_study_folder

include("ResearchDocument.jl")
include("ResearchEdits.jl")
include("ResearchToWidget.jl")
include("ResearchMapToGraph.jl")
include("ResearchRoster.jl")
include("ResearchExplorer.jl")
include("ResearchVerbs.jl")
include("ResearchFolder.jl")

# The rows that let the renderer draw a study as its outline, and an item of
# one as its card inside any other document.
make_natural_graphics_rows(::Val{:research}; measure, appearance) =
    make_research_graphics_entries(; measure, appearance)

# The sentence that the system text of a window says about a study: what a
# study records, and the one rule of the decisions, which are the person's.
get_assistant_api_description(::Val{:research}) =
    "A study records the work on one problem by the scientific approach: " *
    "questions, sources, hypotheses, experiments, analyses, results, evidence, " *
    "decisions and answers. Accept or reject an item only when the person asks."

# The file that a workload of the window opens (`run_file_workload`).
make_workload_file(::Type{ResearchQuestion}) =
    (; name = "a.pred",
     text = print_pred_text(ResearchQuestion(id = "Q1",
         statement = PrimitiveString("Which queue capacity keeps the drop rate low?"),
         criterion = PrimitiveString("the drop rate"), purpose = PrimitiveString("the capacity"),
         author = :person, time = "2026-10-27T10:00:00Z")),
     shown = r"queue capacity")

end # module

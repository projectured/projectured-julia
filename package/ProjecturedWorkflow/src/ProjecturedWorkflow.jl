"""
    ProjecturedWorkflow

The workflow domain.

The record of a piece of human work: steps, decisions and their options, a
dated journal on each of them, and cards that show documents of any domain.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedWorkflow

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: AgentModule, CellModule, DocumentModule, EditorModule,
    GestureBindingModule, GestureModule, ImmutableModule, IoMapModule, OperationModule, ProjectionModule,
    ReferenceModule, SelectionModule, ToolModule
using ProjecturedPlatform: ArrangementModule, AssistantModule, CollectionModule,
    DisplayModule, DomainModule, FileFormatModule, LayoutModule, NaturalModule,
    OutlineModule, PaneModule, PrimitiveModule, ProjectionAlgebraModule, RosterModule,
    SerializationModule, StyleModule, TooltipModule, TreeModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/workflow/WorkflowModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedWorkflow`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .WorkflowModule
export ACWorkflowDecision, ACWorkflowEntry, ACWorkflowJournal, ACWorkflowList,
       ACWorkflowOption, ACWorkflowStep, ACWorkflowTheme, AWorkflowDecision, AWorkflowEntry,
       AWorkflowJournal, AWorkflowList, AWorkflowOption, AWorkflowStep, AWorkflowTheme,
       DCWorkflowDecision, DCWorkflowEntry, DCWorkflowJournal, DCWorkflowList,
       DCWorkflowOption, DCWorkflowStep, DCWorkflowTheme, ICWorkflowDecision,
       ICWorkflowEntry, ICWorkflowJournal, ICWorkflowList, ICWorkflowOption, ICWorkflowStep,
       ICWorkflowTheme, MCWorkflowDecision, MCWorkflowEntry, MCWorkflowJournal,
       MCWorkflowList, MCWorkflowOption, MCWorkflowStep, MCWorkflowTheme, MWorkflowDecision,
       MWorkflowEntry, MWorkflowJournal, MWorkflowList, MWorkflowOption, MWorkflowStep,
       MWorkflowTheme, RCWorkflowDecision, RCWorkflowEntry, RCWorkflowJournal,
       RCWorkflowList, RCWorkflowOption, RCWorkflowStep, RCWorkflowTheme,
       ScaledWorkflowTheme, WORKFLOW_ENTRY_AUTHORS, WORKFLOW_ENTRY_KINDS,
       WORKFLOW_OPTION_STATES, WORKFLOW_STEP_STATES, WorkflowDecision, WorkflowDocument,
       WorkflowEntry, WorkflowEntryToWidget, WorkflowJournal, WorkflowJournalToWidget,
       WorkflowList, WorkflowListToWidget, WorkflowNodeToWidget, WorkflowOption,
       WorkflowStep, WorkflowTheme, WorkflowToWidgetIoMap, add_workflow_entry!,
       add_workflow_step!, change_workflow_state!, choose_workflow_option!,
       collect_workflow_entries, find_workflow_time, format_workflow_time,
       get_next_workflow_state, get_session_workflow_list, get_workflow_node_children,
       get_workflow_node_title, get_workflow_states, get_workflow_style, get_workflow_time,
       is_workflow_node, make_add_workflow_entry_operation,
       make_choose_workflow_option_operation, make_delete_workflow_node_operation,
       make_insert_workflow_node_operation, make_workflow_decision, make_workflow_entry,
       make_workflow_graphics_entries, make_workflow_projections,
       make_workflow_state_operation, record_workflow_decision!, reject_workflow_option!,
       start_workflow!

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(WorkflowModule)
    run_file_workload(WorkflowModule.WorkflowStep)
end

end # module ProjecturedWorkflow

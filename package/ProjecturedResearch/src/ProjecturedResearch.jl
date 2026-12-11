"""
    ProjecturedResearch

The research domain.

The record of a study: the work on one problem by the scientific approach, from
the question to the answer. Questions, sources, hypotheses, experiments,
analyses, results, evidence, decisions and answers, each with who made it and
when.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedResearch

using ProjecturedFormula
using ProjecturedGraph
using ProjecturedKernel
using ProjecturedMarkdown
using ProjecturedMath
using ProjecturedPlatform

using ProjecturedFormula: FormulaModule
using ProjecturedGraph: GraphModule
using ProjecturedKernel: AgentModule, CellModule, DocumentModule, EditorModule,
    GestureBindingModule, GestureModule, ImmutableModule, IoMapModule, OperationModule, ProjectionModule,
    ReferenceModule, SelectionModule, ToolModule
using ProjecturedMarkdown: MarkdownModule
using ProjecturedMath: MathModule
using ProjecturedPlatform: AssistantModule, ClipboardModule, CollectionModule,
    DisplayModule, DomainModule, LayoutModule, NaturalModule, OutlineModule, PaneModule,
    PrimitiveModule, ProjectionAlgebraModule, RosterModule, SerializationModule,
    StyleModule, TooltipModule, TreeModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/research/ResearchModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedResearch`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .ResearchModule
export ACResearchAnalysis, ACResearchAnswer, ACResearchDecision, ACResearchDecisionDraft,
       ACResearchEvidence, ACResearchExpectation, ACResearchExperiment,
       ACResearchHypothesis, ACResearchMap, ACResearchQuestion, ACResearchResult,
       ACResearchSource, ACResearchStudy, AResearchAnalysis, AResearchAnswer,
       AResearchDecision, AResearchDecisionDraft, AResearchEvidence, AResearchExpectation,
       AResearchExperiment, AResearchHypothesis, AResearchMap, AResearchQuestion,
       AResearchResult, AResearchSource, AResearchStudy, DCResearchAnalysis,
       DCResearchAnswer, DCResearchDecision, DCResearchDecisionDraft, DCResearchEvidence,
       DCResearchExpectation, DCResearchExperiment, DCResearchHypothesis, DCResearchMap,
       DCResearchQuestion, DCResearchResult, DCResearchSource, DCResearchStudy,
       ICResearchAnalysis, ICResearchAnswer, ICResearchDecision, ICResearchDecisionDraft,
       ICResearchEvidence, ICResearchExpectation, ICResearchExperiment,
       ICResearchHypothesis, ICResearchMap, ICResearchQuestion, ICResearchResult,
       ICResearchSource, ICResearchStudy, MCResearchAnalysis, MCResearchAnswer,
       MCResearchDecision, MCResearchDecisionDraft, MCResearchEvidence,
       MCResearchExpectation, MCResearchExperiment, MCResearchHypothesis, MCResearchMap,
       MCResearchQuestion, MCResearchResult, MCResearchSource, MCResearchStudy,
       MResearchAnalysis, MResearchAnswer, MResearchDecision, MResearchDecisionDraft,
       MResearchEvidence, MResearchExpectation, MResearchExperiment, MResearchHypothesis,
       MResearchMap, MResearchQuestion, MResearchResult, MResearchSource, MResearchStudy,
       RCResearchAnalysis, RCResearchAnswer, RCResearchDecision, RCResearchDecisionDraft,
       RCResearchEvidence, RCResearchExpectation, RCResearchExperiment,
       RCResearchHypothesis, RCResearchMap, RCResearchQuestion, RCResearchResult,
       RCResearchSource, RCResearchStudy, RESEARCH_AUTHORS, RESEARCH_CONVERSATION_FILE_NAME,
       RESEARCH_KINDS, RESEARCH_REPORT_FILE_NAME, RESEARCH_STATUSES,
       RESEARCH_STUDY_FILE_NAME, ResearchAnalysis, ResearchAnswer, ResearchDecision,
       ResearchDecisionDraft, ResearchDocument, ResearchEvidence, ResearchExpectation,
       ResearchExperiment, ResearchHypothesis, ResearchItem, ResearchItemToWidget,
       ResearchMap, ResearchMapToGraph, ResearchMapToGraphIoMap, ResearchQuestion,
       ResearchResult, ResearchSource, ResearchStudy, ResearchStudyToWidget,
       ResearchToWidgetIoMap, StudyItems, add_analysis!, add_answer!, add_evidence!,
       add_experiment!, add_hypothesis!, add_question!, add_result!, add_source!,
       add_study_formula!, add_study_prose!, add_study_section!, check_predictions!,
       collect_research_item_holders, collect_research_links, collect_study_blocks,
       collect_study_items, describe_research_expectation, describe_research_link,
       describe_study, embed_in_study!, find_research_time, find_study_item,
       format_research_time, get_expectation_bounds, get_research_item_text,
       get_research_kind, get_research_time, has_research_status, load_study_folder,
       make_add_research_item_operation, make_delete_research_item_operation,
       make_record_decision_operation, make_research_graphics_entries, make_research_id,
       make_research_item, make_research_map_projection, make_research_projections,
       record_decision!, save_study_folder!, start_study!

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(ResearchModule)
    run_file_workload(ResearchModule.ResearchQuestion)
end

end # module ProjecturedResearch

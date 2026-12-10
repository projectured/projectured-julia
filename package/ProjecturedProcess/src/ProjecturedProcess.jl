"""
    ProjecturedProcess

The process domain.

A flowchart language: the step documents, the runtime that walks them, the
diagram, the notation printer, the two stages that draw the flowchart as a
graph, the code generator, and the debug session.

Actions and conditions are Julia expressions, and the flowchart prints into a
graph, so this depends on `ProjecturedJulia` and `ProjecturedGraph`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedProcess

using ProjecturedGraph
using ProjecturedJulia
using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedGraph: GraphModule
using ProjecturedJulia: JuliaModule
using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    IoMapModule, ProjectionModule, ReferenceModule, SelectionModule
using ProjecturedPlatform: CollectionModule, DomainModule, NaturalModule,
    ProjectionAlgebraModule, StyleModule, SyntaxModule, TextModule

include("../../../source/domain/process/ProcessModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedProcess`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .ProcessModule
export ACProcessBreak, ACProcessContinue, ACProcessDebugSession, ACProcessDecision,
       ACProcessDiagram, ACProcessEdgeLabel, ACProcessForeach, ACProcessInsertion,
       ACProcessModel, ACProcessNothing, ACProcessReturn, ACProcessSequence, ACProcessStep,
       ACProcessTerminal, ACProcessTheme, ACProcessWhile, AProcessBreak, AProcessContinue,
       AProcessDebugSession, AProcessDecision, AProcessDiagram, AProcessEdgeLabel,
       AProcessForeach, AProcessInsertion, AProcessModel, AProcessNothing, AProcessReturn,
       AProcessSequence, AProcessStep, AProcessTerminal, AProcessTheme, AProcessWhile,
       DCProcessBreak, DCProcessContinue, DCProcessDebugSession, DCProcessDecision,
       DCProcessDiagram, DCProcessEdgeLabel, DCProcessForeach, DCProcessInsertion,
       DCProcessModel, DCProcessNothing, DCProcessReturn, DCProcessSequence, DCProcessStep,
       DCProcessTerminal, DCProcessTheme, DCProcessWhile, ICProcessBreak, ICProcessContinue,
       ICProcessDebugSession, ICProcessDecision, ICProcessDiagram, ICProcessEdgeLabel,
       ICProcessForeach, ICProcessInsertion, ICProcessModel, ICProcessNothing,
       ICProcessReturn, ICProcessSequence, ICProcessStep, ICProcessTerminal, ICProcessTheme,
       ICProcessWhile, MCProcessBreak, MCProcessContinue, MCProcessDebugSession,
       MCProcessDecision, MCProcessDiagram, MCProcessEdgeLabel, MCProcessForeach,
       MCProcessInsertion, MCProcessModel, MCProcessNothing, MCProcessReturn,
       MCProcessSequence, MCProcessStep, MCProcessTerminal, MCProcessTheme, MCProcessWhile,
       MProcessBreak, MProcessContinue, MProcessDebugSession, MProcessDecision,
       MProcessDiagram, MProcessEdgeLabel, MProcessForeach, MProcessInsertion,
       MProcessModel, MProcessNothing, MProcessReturn, MProcessSequence, MProcessStep,
       MProcessTerminal, MProcessTheme, MProcessWhile, PROCESS_INSTRUMENTATION_LEVELS,
       ProcessBreak, ProcessBreakToSyntaxLeaf, ProcessContinue, ProcessContinueToSyntaxLeaf,
       ProcessDebugSession, ProcessDecision, ProcessDecisionToSyntaxLabel,
       ProcessDecisionToSyntaxNode, ProcessDiagram, ProcessDiagramToGraph,
       ProcessDiagramToGraphIoMap, ProcessDocument, ProcessEdgeLabel,
       ProcessEdgeLabelToSyntaxLeaf, ProcessForeach, ProcessForeachToSyntaxLabel,
       ProcessForeachToSyntaxNode, ProcessInsertion, ProcessInsertionToSyntaxLeaf,
       ProcessModel, ProcessModelToSyntaxNode, ProcessNothing, ProcessReturn,
       ProcessReturnToSyntaxNode, ProcessRun, ProcessSequence, ProcessSequenceToSyntaxNode,
       ProcessStep, ProcessStepToSyntaxLabel, ProcessStepToSyntaxNode,
       ProcessStoppedException, ProcessTerminal, ProcessTerminalToSyntaxLabel, ProcessTheme,
       ProcessToProcessDiagram, ProcessToProcessDiagramIoMap, ProcessToSyntax,
       ProcessToSyntaxLabel, ProcessTrace, ProcessWhile, ProcessWhileToSyntaxLabel,
       ProcessWhileToSyntaxNode, RCProcessBreak, RCProcessContinue, RCProcessDebugSession,
       RCProcessDecision, RCProcessDiagram, RCProcessEdgeLabel, RCProcessForeach,
       RCProcessInsertion, RCProcessModel, RCProcessNothing, RCProcessReturn,
       RCProcessSequence, RCProcessStep, RCProcessTerminal, RCProcessTheme, RCProcessWhile,
       ScaledProcessTheme, TRACE_PARAMETER_NAME, detach_process_debug!, export_process,
       find_node_at_index, get_body_steps, get_node_index, get_process_style,
       get_unrefined_nodes, has_breakpoint, is_executable, is_process_finished,
       is_process_paused, is_stale, pause_process!, process_at!, process_children,
       process_nodes, realize_into, realize_process, realize_process_text, resume_process!,
       set_process_breakpoints!, set_process_position!, start_process, stop_process!,
       sync_process_debug!, toggle_breakpoint!

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedProcess

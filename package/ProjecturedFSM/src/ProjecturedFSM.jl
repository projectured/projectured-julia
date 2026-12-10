"""
    ProjecturedFSM

The finite state machine domain.

The state and transition documents, the diagram document, the notation printer,
the two stages that draw the diagram as a graph, and the code generator.

Guards, actions and entry code are Julia expressions, and the diagram prints
into a graph, so this depends on `ProjecturedJulia` and `ProjecturedGraph`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedFSM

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

include("../../../source/domain/fsm/FsmModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedFSM`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .FsmModule
export ACFsmComponent, ACFsmDiagram, ACFsmEvent, ACFsmInsertion, ACFsmMachine, ACFsmNothing,
       ACFsmState, ACFsmTheme, ACFsmTimer, ACFsmTransition, ACFsmVariable, AFsmComponent,
       AFsmDiagram, AFsmEvent, AFsmInsertion, AFsmMachine, AFsmNothing, AFsmState,
       AFsmTheme, AFsmTimer, AFsmTransition, AFsmVariable, DCFsmComponent, DCFsmDiagram,
       DCFsmEvent, DCFsmInsertion, DCFsmMachine, DCFsmNothing, DCFsmState, DCFsmTheme,
       DCFsmTimer, DCFsmTransition, DCFsmVariable, FsmComponent, FsmComponentToSyntaxNode,
       FsmDiagram, FsmDiagramToGraph, FsmDiagramToGraphIoMap, FsmDocument, FsmEvent,
       FsmEventToSyntaxLeaf, FsmInsertion, FsmInsertionToSyntaxLeaf, FsmMachine,
       FsmMachineToSyntaxNode, FsmNothing, FsmState, FsmStateToSyntaxLabel,
       FsmStateToSyntaxNode, FsmTheme, FsmTimer, FsmTimerToSyntaxLeaf, FsmToFsmDiagram,
       FsmToFsmDiagramIoMap, FsmToSyntax, FsmToSyntaxLabel, FsmTransition,
       FsmTransitionToSyntaxLabel, FsmTransitionToSyntaxNode, FsmVariable,
       FsmVariableToSyntaxNode, ICFsmComponent, ICFsmDiagram, ICFsmEvent, ICFsmInsertion,
       ICFsmMachine, ICFsmNothing, ICFsmState, ICFsmTheme, ICFsmTimer, ICFsmTransition,
       ICFsmVariable, MCFsmComponent, MCFsmDiagram, MCFsmEvent, MCFsmInsertion,
       MCFsmMachine, MCFsmNothing, MCFsmState, MCFsmTheme, MCFsmTimer, MCFsmTransition,
       MCFsmVariable, MFsmComponent, MFsmDiagram, MFsmEvent, MFsmInsertion, MFsmMachine,
       MFsmNothing, MFsmState, MFsmTheme, MFsmTimer, MFsmTransition, MFsmVariable,
       RCFsmComponent, RCFsmDiagram, RCFsmEvent, RCFsmInsertion, RCFsmMachine, RCFsmNothing,
       RCFsmState, RCFsmTheme, RCFsmTimer, RCFsmTransition, RCFsmVariable, ScaledFsmTheme,
       dispatch_function_name, export_component, find_event, find_fsm, find_state,
       find_timer, generate_component, generate_component_text, get_fsm_event_constant_name,
       get_fsm_field_name, get_fsm_state_constant_name, get_fsm_states, get_fsm_style,
       get_fsm_transition_index, get_fsm_transitions

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedFSM

"""
    ProjecturedMermaid

The Mermaid diagram domain.

The documents of a sequence diagram, a flowchart, a state diagram and a pie chart,
the reader of their text, the text form that writes them back, and the format of a
`.mmd` file.

The diagrams draw through the sequence chart, the graph and the chart, so this
depends on `ProjecturedSequenceChart`, `ProjecturedGraph` and `ProjecturedChart`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedMermaid

using ProjecturedChart
using ProjecturedGraph
using ProjecturedKernel
using ProjecturedPlatform
using ProjecturedSequenceChart

using ProjecturedChart: ChartModule
using ProjecturedGraph: GraphModule
using ProjecturedKernel: CellModule, DocumentModule, ImmutableModule, IoMapModule, ProjectionModule,
    ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, NaturalModule,
    ProjectionAlgebraModule, SerializationModule, StyleModule, SyntaxModule, TextModule,
    WidgetModule
using ProjecturedSequenceChart: SequenceChartModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/mermaid/MermaidModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedMermaid`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .MermaidModule
export ACMermaidFlowchart, ACMermaidFrame, ACMermaidFrameSection, ACMermaidLink,
       ACMermaidLinkChain, ACMermaidMessage, ACMermaidNode, ACMermaidNote,
       ACMermaidParticipant, ACMermaidPieChart, ACMermaidPieSlice, ACMermaidSequenceDiagram,
       ACMermaidState, ACMermaidStateDiagram, ACMermaidStateNote, ACMermaidSubgraph,
       ACMermaidTheme, ACMermaidTransition, AMermaidFlowchart, AMermaidFrame,
       AMermaidFrameSection, AMermaidLink, AMermaidLinkChain, AMermaidMessage, AMermaidNode,
       AMermaidNote, AMermaidParticipant, AMermaidPieChart, AMermaidPieSlice,
       AMermaidSequenceDiagram, AMermaidState, AMermaidStateDiagram, AMermaidStateNote,
       AMermaidSubgraph, AMermaidTheme, AMermaidTransition, DCMermaidFlowchart,
       DCMermaidFrame, DCMermaidFrameSection, DCMermaidLink, DCMermaidLinkChain,
       DCMermaidMessage, DCMermaidNode, DCMermaidNote, DCMermaidParticipant,
       DCMermaidPieChart, DCMermaidPieSlice, DCMermaidSequenceDiagram, DCMermaidState,
       DCMermaidStateDiagram, DCMermaidStateNote, DCMermaidSubgraph, DCMermaidTheme,
       DCMermaidTransition, ICMermaidFlowchart, ICMermaidFrame, ICMermaidFrameSection,
       ICMermaidLink, ICMermaidLinkChain, ICMermaidMessage, ICMermaidNode, ICMermaidNote,
       ICMermaidParticipant, ICMermaidPieChart, ICMermaidPieSlice, ICMermaidSequenceDiagram,
       ICMermaidState, ICMermaidStateDiagram, ICMermaidStateNote, ICMermaidSubgraph,
       ICMermaidTheme, ICMermaidTransition, MCMermaidFlowchart, MCMermaidFrame,
       MCMermaidFrameSection, MCMermaidLink, MCMermaidLinkChain, MCMermaidMessage,
       MCMermaidNode, MCMermaidNote, MCMermaidParticipant, MCMermaidPieChart,
       MCMermaidPieSlice, MCMermaidSequenceDiagram, MCMermaidState, MCMermaidStateDiagram,
       MCMermaidStateNote, MCMermaidSubgraph, MCMermaidTheme, MCMermaidTransition,
       MMermaidFlowchart, MMermaidFrame, MMermaidFrameSection, MMermaidLink,
       MMermaidLinkChain, MMermaidMessage, MMermaidNode, MMermaidNote, MMermaidParticipant,
       MMermaidPieChart, MMermaidPieSlice, MMermaidSequenceDiagram, MMermaidState,
       MMermaidStateDiagram, MMermaidStateNote, MMermaidSubgraph, MMermaidTheme,
       MMermaidTransition, MermaidDiagramToGraphIoMap, MermaidDocument, MermaidFile,
       MermaidFileFormat, MermaidFlowchart, MermaidFlowchartToGraph,
       MermaidFlowchartToSyntaxNode, MermaidFrame, MermaidFrameSection,
       MermaidFrameToSyntaxNode, MermaidLink, MermaidLinkChain,
       MermaidLinkChainToSyntaxNode, MermaidLinkToSyntaxLabel, MermaidLinkToSyntaxLeaf,
       MermaidMessage, MermaidMessageToSyntaxNode, MermaidNode, MermaidNodeToSyntaxLabel,
       MermaidNodeToSyntaxNode, MermaidNote, MermaidNoteToSyntaxNode, MermaidParticipant,
       MermaidParticipantToSyntaxNode, MermaidPieChart, MermaidPieChartToChart,
       MermaidPieChartToChartIoMap, MermaidPieChartToSyntaxNode, MermaidPieSlice,
       MermaidPieSliceToSyntaxNode, MermaidSequenceDiagram,
       MermaidSequenceDiagramToSequenceChart, MermaidSequenceDiagramToSequenceChartIoMap,
       MermaidSequenceDiagramToSyntaxNode, MermaidState, MermaidStateDiagram,
       MermaidStateDiagramToGraph, MermaidStateDiagramToSyntaxNode, MermaidStateNote,
       MermaidStateNoteToSyntaxLabel, MermaidStateNoteToSyntaxNode,
       MermaidStateToSyntaxLabel, MermaidStateToSyntaxNode, MermaidSubgraph,
       MermaidSubgraphToSyntaxLabel, MermaidSubgraphToSyntaxNode, MermaidTheme,
       MermaidToSyntax, MermaidToSyntaxLabel, MermaidTransition,
       MermaidTransitionToSyntaxLabel, MermaidTransitionToSyntaxNode, RCMermaidFlowchart,
       RCMermaidFrame, RCMermaidFrameSection, RCMermaidLink, RCMermaidLinkChain,
       RCMermaidMessage, RCMermaidNode, RCMermaidNote, RCMermaidParticipant,
       RCMermaidPieChart, RCMermaidPieSlice, RCMermaidSequenceDiagram, RCMermaidState,
       RCMermaidStateDiagram, RCMermaidStateNote, RCMermaidSubgraph, RCMermaidTheme,
       RCMermaidTransition, ScaledMermaidTheme, get_mermaid_style,
       make_mermaid_graphics_entries, parse_mermaid

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(MermaidModule)
    run_file_workload(MermaidModule.MermaidFile)
end

end # module ProjecturedMermaid

"""
    ProjecturedGraph

The graph diagram domain.

The vertex and edge documents, the layout document that holds their geometry,
the layout-engine seam, and the two stages that size and place a graph and then
draw it.

A vertex's content re-enters the surrounding renderer, so a diagram node may be
a widget, prose or a table. The native layout engine lives in the opt-in
`ProjecturedAdaptagrams`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedGraph

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    GestureModule, ImmutableModule, IntentModule, IoMapModule, OperationModule, ProjectionModule,
    ReferenceModule, ToolModule
using ProjecturedPlatform: AssistantModule, CollectionModule, DisplayModule, GraphicsModule,
    LayoutModule, NaturalModule, PrimitiveModule, ProjectionAlgebraModule, ScreenModule,
    SerializationModule, StyleModule, TooltipModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/graph/GraphModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedGraph`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .GraphModule
export ACEdgeLayout, ACGraphConstraint, ACGraphEdge, ACGraphGraph, ACGraphGroup,
       ACGraphInsertion, ACGraphLayout, ACGraphTheme, ACGraphVertex, ACGroupLayout,
       ACVertexLayout, AEdgeLayout, AGraphConstraint, AGraphEdge, AGraphGraph, AGraphGroup,
       AGraphInsertion, AGraphLayout, AGraphTheme, AGraphVertex, AGroupLayout,
       AVertexLayout, DCEdgeLayout, DCGraphConstraint, DCGraphEdge, DCGraphGraph,
       DCGraphGroup, DCGraphInsertion, DCGraphLayout, DCGraphTheme, DCGraphVertex,
       DCGroupLayout, DCVertexLayout, DeferredLayout, EdgeLayout, FruchtermanReingoldLayout,
       GRAPH_CONSTRAINT_KINDS, GraphConstraint, GraphDocument, GraphEdge, GraphGraph,
       GraphGraphToGraphLayout, GraphGraphToGraphLayoutIoMap, GraphGraphToWidgetScrollPane,
       GraphGraphToWidgetScrollPaneIoMap, GraphGroup, GraphInsertion, GraphLayout,
       GraphLayoutDocument, GraphLayoutEngine, GraphLayoutToGraphicsCanvas,
       GraphLayoutToGraphicsCanvasIoMap, GraphTheme, GraphToGraphLayout, GraphToGraphics,
       GraphVertex, GridEmbedding, GroupLayout, ICEdgeLayout, ICGraphConstraint,
       ICGraphEdge, ICGraphGraph, ICGraphGroup, ICGraphInsertion, ICGraphLayout,
       ICGraphTheme, ICGraphVertex, ICGroupLayout, ICVertexLayout, LayeredLayout,
       MCEdgeLayout, MCGraphConstraint, MCGraphEdge, MCGraphGraph, MCGraphGroup,
       MCGraphInsertion, MCGraphLayout, MCGraphTheme, MCGraphVertex, MCGroupLayout,
       MCVertexLayout, MEdgeLayout, MGraphConstraint, MGraphEdge, MGraphGraph, MGraphGroup,
       MGraphInsertion, MGraphLayout, MGraphTheme, MGraphVertex, MGroupLayout,
       MVertexLayout, RCEdgeLayout, RCGraphConstraint, RCGraphEdge, RCGraphGraph,
       RCGraphGroup, RCGraphInsertion, RCGraphLayout, RCGraphTheme, RCGraphVertex,
       RCGroupLayout, RCVertexLayout, ScaledGraphTheme, VertexLayout, check_constraints,
       fit_into_extent!, get_constraint_clusters, get_constraint_fixed_sizes,
       get_constraint_pins, get_constraint_starts, get_extent_transform, get_graph_style,
       get_straight_routes, get_supported_constraint_kinds, get_vertex_sizes,
       layout_engine_name, layout_graph, layout_vertices, make_deferred_layout_engine,
       make_preferred_layout_engine, make_pure_julia_layout_engine,
       make_scrolling_graph_projection, resolve_layout_engine
# The two layouters the C++ original draws a network with, ported file for file
# from its layout folder. Each keeps the C++ file's name and the order of its
# definitions, so a later fix over there can be read across.

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(GraphModule)
    run_file_workload(GraphModule.GraphGraph)
end

end # module ProjecturedGraph

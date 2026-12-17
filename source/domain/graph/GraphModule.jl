"""
    GraphModule

Graph documents: vertices and edges, the layout that places them, the engines and
the registry that make a layout, and the projections that draw it.

`GraphDocument.jl` holds the document — vertices with a content `Document` (any
domain: a table, JSON, another graph), edges connecting vertices by identity, and
groups of vertices, which is pure semantic structure. `GraphLayout.jl` holds
positions, routes and group boxes; `FruchtermanReingoldLayout.jl` holds the
force-directed engine of this package, and `LayeredLayout.jl` its layered engine;
`GraphVertexShape.jl` holds the shapes of a vertex that the two stages size and
draw.
"""
module GraphModule

# Imported to extend: this module adds a method to each of these.
import ..ProjectionModule: print_document, read_intent, map_reference_forward, map_reference_backward,
    get_child_iomaps, read_child_by_route
import ..GestureBindingModule: get_document_gesture_bindings_own
import ..DisplayModule: make_workload_file
import ..AssistantModule: get_assistant_api_description
import ..NaturalModule: make_natural_graphics_rows

using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..EventModule
using ..GestureBindingModule
using ..GestureModule
using ..GraphicsModule
using ..ImmutableModule
using ..IntentModule
using ..IoMapModule
using ..LayoutModule
using ..OperationModule
using ..PrimitiveModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..ScreenModule
using ..SerializationModule
using ..StyleModule
using ..ToolModule
using ..TooltipModule
using ..WidgetModule

export GraphDocument
export GraphLayoutDocument
export GraphLayoutEngine, GridEmbedding, layout_graph, layout_engine_name,
       get_supported_constraint_kinds, check_constraints, GRAPH_CONSTRAINT_KINDS,
       get_constraint_pins, get_constraint_starts, get_constraint_fixed_sizes,
       get_constraint_clusters,
       layout_vertices, get_vertex_sizes,
       get_straight_routes, get_extent_transform, fit_into_extent!
export FruchtermanReingoldLayout
export LayeredLayout
export DeferredLayout, make_deferred_layout_engine, make_preferred_layout_engine,
       resolve_layout_engine, make_pure_julia_layout_engine
export GraphGraphToGraphLayout, GraphToGraphLayout, GraphGraphToGraphLayoutIoMap
export GraphTheme, ScaledGraphTheme
export GraphLayoutToGraphicsCanvas, GraphToGraphics,
       GraphLayoutToGraphicsCanvasIoMap
export GraphGraphToWidgetScrollPane, GraphGraphToWidgetScrollPaneIoMap,
       make_scrolling_graph_projection
export GraphGraph, GraphVertex, GraphEdge, GraphConstraint, GraphLayout, VertexLayout, EdgeLayout


include("GraphDocument.jl")
include("GraphLayout.jl")
include("GraphLayoutEngine.jl")
include("FruchtermanReingoldLayout.jl")
include("LayeredLayout.jl")
include("GraphLayoutChoice.jl")
include("GraphVertexShape.jl")
include("GraphToGraphLayout.jl")
include("GraphTheme.jl")
include("GraphLayoutToGraphics.jl")
include("GraphToWidgetScrollPane.jl")

# The file that a workload of the window opens (`run_file_workload`).
function make_workload_file(::Type{GraphGraph})
    first, second = GraphVertex(PrimitiveString("alpha")), GraphVertex(PrimitiveString("beta"))
    (; name = "a.pred",
     text = print_pred_text(GraphGraph([first, second], [GraphEdge(first, second; directed = true)])),
     shown = r"alpha")
end

end # module

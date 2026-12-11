# Fragment of `GraphModule` — the graph document types: the abstract
# `GraphDocument`, its insertion cursor, and the vertex, edge and group nodes a
# graph holds.

"""
    GraphDocument

The abstract supertype of the documents of a graph. Its main members are `GraphGraph`, `GraphVertex`, `GraphEdge`, `GraphGroup`.

Use it to recognise the documents of a graph when you walk a document: a part is one of them when `part isa GraphDocument`.

# Example

    parts_1 = search_documents(get_edited_document(find_pane("graph")), part -> part isa GraphDocument)
    found_1 = search_documents(get_edited_document(find_pane("graph")), part -> part isa GraphVertex)

See also `search_documents`, `find_pane`, `describe_document` and `GraphVertex`.

For the assistant.
"""
abstract type GraphDocument <: Document end

"""
A placeholder for graph content being entered (the insert-by-typing cursor).
"""
@document struct GraphInsertion <: GraphDocument
    value::Any = nothing
end

"""
A vertex whose `content` is an arbitrary `Document`. Identity = the object
itself, so an edge can point at it (same identity model as `TableCell.content`).

`shape` is the outline that the drawing paints around the content: `:rounded`, a
box with round corners; `:rectangle`; `:stadium`, a box with round ends;
`:circle`; `:diamond`; `:note`, a box with a folded corner; `:start`, a small
filled dot; and `:end`, a dot in a ring. A `:start` and an `:end` vertex show no
content.

Use it to draw one node of a graph: a box that shows its content, such as a name.

# Example

    vertex_1 = GraphVertex(PrimitiveString("Paris"))
    vertex_2 = GraphVertex(PrimitiveString("Lyon?"), :diamond)
    open_pane!(GraphGraph([vertex_1, vertex_2], [GraphEdge(vertex_1, vertex_2)]); title = "Roads")

See also `GraphGraph`, which holds it, and `GraphEdge`.

For the assistant.
"""
@document struct GraphVertex <: GraphDocument
    content::Any          # required: keeps the 1-arg `GraphVertex(content)` ctor
                          # (macro Rule Y needs req≥1; all-defaulted would drop it)
    shape::Symbol = :rounded
end

"""
An edge from `source` to `target` (both `GraphVertex`, held by identity).
`directed` draws an end arrowhead, and `source_head` draws a head at the source
too; `label` is an optional content document. `line_style` is `:solid`,
`:dashed`, `:dotted` or `:thick`. An edge whose source is its target draws as a
loop on one side of its box. An edge that is not `visible` draws no line and no
label, and still joins its vertices in the layout and in the light of the vertex
under the pointer, as the items that a decision accepts light with the decision.

Use it to draw a link between two nodes of a graph, with an arrow or a label.

# Example

    vertex_1 = GraphVertex(PrimitiveString("Paris"))
    vertex_2 = GraphVertex(PrimitiveString("Lyon"))
    edge_1 = GraphEdge(vertex_1, vertex_2; directed = false, line_style = :dashed)
    open_pane!(GraphGraph([vertex_1, vertex_2], [edge_1]); title = "Roads")

See also `GraphGraph`, which holds it, and `GraphVertex`.

For the assistant.
"""
@document struct GraphEdge <: GraphDocument
    source::Document
    target::Document
    directed::Bool = true
    label::Any = nothing
    visible::Bool = true
    line_style::Symbol = :solid
    source_head::Bool = false
end

# Mixed positional+keyword form the macro can't generate (source/target are
# positional; the rest are keywords). Typed args keep it distinct from the
# macro's Rule Y `GraphEdge(source, target)`.
function GraphEdge(source::GraphVertex, target::GraphVertex;
                   directed::Bool=true, label=nothing, visible::Bool=true,
                   line_style::Symbol=:solid, source_head::Bool=false)
    GraphEdge(Cell(source), Cell(target), Cell(directed), Cell(label), Cell(visible),
              Cell(line_style), Cell(source_head), Cell(nothing))
end

"""
A group of vertices of a graph, drawn as a box around them with its `title` at
the top. `title` is a document of any domain, or `nothing`. `vertices` holds
vertices of the graph, by identity, as an edge holds its ends, and `groups`
holds the groups inside this one, whose boxes the box of this group holds too.

Use it to draw a part of a graph as one box: a subsystem, a stage or a cluster.

# Example

    vertex_1 = GraphVertex(PrimitiveString("Paris"))
    vertex_2 = GraphVertex(PrimitiveString("Lyon"))
    group_1 = GraphGroup(PrimitiveString("France"), [vertex_1, vertex_2], GraphGroup[])
    open_pane!(GraphGraph([vertex_1, vertex_2], [GraphEdge(vertex_1, vertex_2)]; groups = [group_1]); title = "Roads")

See also `GraphGraph`, which holds it, and `GraphVertex`.

For the assistant.
"""
@document struct GraphGroup <: GraphDocument
    title::Any
    vertices::CellVector = CellVector()
    groups::CellVector = CellVector()
end

# Two-CellVector convenience, as `GraphGraph(vertices, edges)` has.
GraphGroup(title, vertices::Vector, groups::Vector) =
    GraphGroup(title, CellVector(Cell[v isa Cell ? v : Cell(v) for v in vertices]),
               CellVector(Cell[g isa Cell ? g : Cell(g) for g in groups]))

"""
A graph: `CellVector` of `GraphVertex` + `CellVector` of `GraphEdge`. Because a
vertex's `content` is arbitrary, a vertex may hold another `GraphGraph` for free.

`highlight_vertex` / `highlight_edge` name one vertex and one edge to draw
emphasized — a ring around the node, a thickened stroke on the edge. They are
**presentation state, not content**: a producer wires them as derived cells over
whatever it is tracking (a running state machine's current state, a search hit),
and they flow through `GraphLayout` to the renderer without touching a vertex's
`content` — which is what keeps a highlight change from invalidating the
measured sizes and re-running the whole layout. Both hold the referent by
identity, like an edge's endpoints; a `VertexLayout` is rebuilt on every layout
recompute and must never be held here.

`constraints` is a `Vector` of `GraphConstraint` that the graph gives every
layout of it: the places that the person gave its vertices. A drop of a dragged
vertex writes a `:pin` for that vertex and a `:start` for each other vertex at
the place where it is drawn, so the next layout begins from what the person saw.
Each write replaces the whole vector, which makes a drop one edit. A layout
gives the engine these constraints after the ones of its projection, so a pin
here wins over a pin of the projection.

`direction` is the direction in which the edges of a layered layout point:
`:tb`, from the top to the bottom, `:bt`, `:lr` or `:rl`; or `nothing`, which
names none. `groups` holds the `GraphGroup`s of the graph that no other group
holds.

Use it to draw nodes and the links between them: a map, a network or a state machine.

# Example

    vertex_1 = GraphVertex(PrimitiveString("Paris"))
    vertex_2 = GraphVertex(PrimitiveString("Lyon"))
    open_pane!(GraphGraph([vertex_1, vertex_2], [GraphEdge(vertex_1, vertex_2)]); title = "Roads")

See also `GraphVertex` and `GraphEdge`.

For the assistant.
"""
@document struct GraphGraph <: GraphDocument
    vertices::CellVector = CellVector()
    edges::CellVector = CellVector()
    highlight_vertex::Any = nothing
    highlight_edge::Any = nothing
    constraints::Any = GraphConstraint[]
    direction::Union{Nothing,Symbol} = nothing
    groups::CellVector = CellVector()
end

# Two-CellVector convenience: Rule C only covers a single CellVector, so this
# Vector→CellVector form is not macro-generated.
function GraphGraph(vertices::Vector, edges::Vector; direction::Union{Nothing,Symbol} = nothing,
                    groups::Vector = GraphGroup[])
    GraphGraph(CellVector(Cell[v isa Cell ? v : Cell(v) for v in vertices]),
               CellVector(Cell[e isa Cell ? e : Cell(e) for e in edges]),
               Cell(nothing), Cell(nothing), Cell(GraphConstraint[]), Cell(direction),
               CellVector(Cell[g isa Cell ? g : Cell(g) for g in groups]), Cell(nothing))
end

# The graph says what the pointer is on, for a vertex that says nothing of its own:
# how many edges leave it and how many arrive, and its label when its content is a
# text. With no pointer on the graph, it says the selected vertex.
function _make_graph_vertex_note(graph::GraphGraph)
    found = find_pointed_part(graph)
    found === nothing && return nothing
    place = findlast(document -> document isa GraphVertex, found.documents)
    place === nothing && return nothing
    vertex = found.documents[place]
    edges = collect(graph.edges)
    facts = Pair{String,Any}["Edges out" => string(count(edge -> edge.source === vertex, edges)),
                             "Edges in" => string(count(edge -> edge.target === vertex, edges))]
    content = vertex.content
    content isa PrimitiveString && content.value !== nothing && !isempty(content.value) &&
        push!(facts, "Label" => content.value)
    TooltipNote(; title = "Vertex", facts)
end

# The table of the graph: a dwell answers the note of the vertex under the pointer.
const _GRAPH_GRAPH_BINDINGS = ImmutableList{GestureBinding}([
    make_tooltip_binding(_make_graph_vertex_note; description = "Show the edges of the vertex")])

@gestures GraphGraph begin
    splice(_GRAPH_GRAPH_BINDINGS)
end

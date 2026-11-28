# Fragment of `MermaidModule`.
#
# MermaidFlowchart → GraphGraph: the drawing of a flowchart as a graph, which the
# stock graph stages lay out and draw.
#
# - Each name of a node is one vertex, in the order that the text first names it.
#   The content of the vertex is the node statement itself, held by identity: the
#   last statement of the name that gives it a shape, or else the first that names
#   it. So a click on a box selects that statement through the routing of the
#   graph, `vertices[i].content.…`, as `FsmDiagramToGraph` does for a state.
# - Each link of a chain is one edge, directed when it has a head. A link with a
#   text holds itself as the label of its edge, so a click on the label selects
#   the link.
# - A subgraph draws nothing, and its statements draw as the others do.
#
# The two graph stages of this file and of `MermaidStateDiagramToGraph` share the
# IO map below: it keeps the path of the statement of each vertex and each edge.

"""
    MermaidFlowchartToGraph()

The flowchart → graph stage of the drawing of a flowchart. The graph that it prints
draws through the graph stages, `GraphToGraphics`, with `MermaidToSyntaxLabel` as
the recursion of the content of a vertex and of the label of an edge.
"""
struct MermaidFlowchartToGraph <: Projection end

"""
    MermaidDiagramToGraphIoMap

The IO map of `MermaidFlowchartToGraph` and of `MermaidStateDiagramToGraph`.
`places` holds the vertices and the edges of the graph, the path of the statement of
each, whether the content of each vertex is that statement, whether each edge has a
label, and the path of each other statement that names a vertex.
"""
@iomap struct MermaidDiagramToGraphIoMap
    projection::Any
    input::Any
    output::Any
    places::Any
end

# The vertices and the edges of `chart`, with the path of the statement of each.
function _collect_mermaid_flowchart_parts(chart)
    names = String[]
    nodes = Any[]                    # the content of each vertex
    vertex_paths = Vector{ReferenceStep}[]
    mention_paths = Pair{Vector{ReferenceStep},Int}[]
    chains = Pair{Any,Vector{ReferenceStep}}[]
    function visit_node!(node, path)
        index = findfirst(==(node.name), names)
        if index === nothing
            push!(names, node.name); push!(nodes, node); push!(vertex_paths, path)
            index = length(names)
        elseif node.shape !== :none
            nodes[index], vertex_paths[index] = node, path
        end
        push!(mention_paths, path => index)
    end
    if chart isa MermaidFlowchart
        _visit_mermaid_statements(chart.statements) do statement, path
            if statement isa MermaidNode
                visit_node!(statement, path)
            elseif statement isa MermaidLinkChain
                for (index, part) in enumerate(statement.parts)
                    part isa MermaidNode && visit_node!(part, _extend_mermaid_path(path, "parts", index))
                end
                push!(chains, statement => path)
            end
        end
    end
    vertices = Any[GraphVertex(node) for node in nodes]
    edges = Any[]; edge_paths = Vector{ReferenceStep}[]; edge_labelled = Bool[]
    for (chain, path) in chains
        parts = collect(chain.parts)
        for index in 2:2:(length(parts) - 1)
            link, source, target = parts[index], parts[index - 1], parts[index + 1]
            (link isa MermaidLink && source isa MermaidNode && target isa MermaidNode) || continue
            labelled = !isempty(link.text)
            push!(edges, GraphEdge(vertices[findfirst(==(source.name), names)],
                                   vertices[findfirst(==(target.name), names)];
                                   directed = link.heads !== :none, label = labelled ? link : nothing))
            push!(edge_paths, _extend_mermaid_path(path, "parts", index))
            push!(edge_labelled, labelled)
        end
    end
    (; vertices, edges, vertex_paths, vertex_owned = fill(true, length(vertices)), edge_paths, edge_labelled,
       mention_paths)
end

function print_document(p::MermaidFlowchartToGraph, recursion,
                        chart::MermaidFlowchart, ctx)
    _print_mermaid_graph(p, chart, Cell(@computation _collect_mermaid_flowchart_parts(chart)))
end

map_reference_forward(::MermaidFlowchartToGraph, iomap, reference) =
    _map_mermaid_graph_reference_forward(iomap, reference)

map_reference_backward(::MermaidFlowchartToGraph, iomap, reference) =
    _map_mermaid_graph_reference_backward(iomap, reference)

# ── The graph and its IO map, which the state diagram shares ─────────────

# The graph of the parts that `places` computes, and its IO map.
function _print_mermaid_graph(p, diagram, places)
    iomap_cell = Cell(nothing)
    paths = make_output_path_cells(diagram, path -> begin
        iomap = iomap_cell[]
        iomap === nothing ? nothing : map_reference_forward(p, iomap, path)
    end)
    graph = GraphGraph(CellVector(@computation Any[vertex for vertex in places[].vertices]),
                       CellVector(@computation Any[edge for edge in places[].edges]),
                       Cell(nothing), Cell(nothing), Cell(GraphConstraint[]),
                       paths.selection, paths.mouse_target)
    iomap = MermaidDiagramToGraphIoMap(p, diagram, graph, places)
    iomap_cell[] = iomap
    iomap
end

# A statement whose content a vertex is ↔ vertices[i].content…, a link or a
# transition with a label ↔ edges[j].label…, and one without ↔ edges[j]; any other
# statement that names a vertex ↔ vertices[i].
function _map_mermaid_graph_reference_forward(iomap, reference)
    reference === nothing && return nothing
    reference isa EmptyReference && return @reference ::GraphGraph
    steps = _get_mermaid_reference_steps(reference)
    places = iomap.places
    for (k, path) in enumerate(places.vertex_paths)
        places.vertex_owned[k] || continue
        rest = _find_mermaid_path_rest(path, steps)
        rest === nothing && continue
        rest = annotate_reference_types(places.vertices[k].content, Reference(rest...))
        return @reference ::GraphGraph.vertices::CellVector[k]::GraphVertex.content.^(rest)
    end
    for (k, path) in enumerate(places.edge_paths)
        rest = _find_mermaid_path_rest(path, steps)
        rest === nothing && continue
        places.edge_labelled[k] || return @reference ::GraphGraph.edges::CellVector[k]::GraphEdge
        rest = annotate_reference_types(places.edges[k].label, Reference(rest...))
        return @reference ::GraphGraph.edges::CellVector[k]::GraphEdge.label.^(rest)
    end
    for (path, k) in places.mention_paths
        _find_mermaid_path_rest(path, steps) === nothing ||
            return @reference ::GraphGraph.vertices::CellVector[k]::GraphVertex
    end
    nothing
end

function _map_mermaid_graph_reference_backward(iomap, reference)
    reference === nothing && return nothing
    places, diagram = iomap.places, iomap.input
    function statement(paths, index, rest)
        1 <= index <= length(paths) || return nothing
        _make_mermaid_reference(diagram, paths[index], rest)
    end
    @reference_case reference begin
        ∅ => _make_mermaid_reference(diagram, ReferenceStep[])
        ::GraphGraph.vertices[i].content.rest... =>
            statement(places.vertex_paths, i,
                      1 <= i <= length(places.vertex_owned) && places.vertex_owned[i] ? rest : EmptyReference())
        ::GraphGraph.vertices[i].rest... => statement(places.vertex_paths, i, EmptyReference())
        ::GraphGraph.edges[j].label.rest... =>
            (1 <= j <= length(places.edge_paths) ? statement(places.edge_paths, j, rest) : nothing)
        ::GraphGraph.edges[j].rest... => statement(places.edge_paths, j, EmptyReference())
        __ => nothing
    end
end

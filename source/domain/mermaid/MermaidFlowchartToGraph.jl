# Fragment of `MermaidModule`.
#
# MermaidFlowchart → GraphGraph: the drawing of a flowchart as a graph in the
# direction of the flowchart, which the graph stages lay out with `LayeredLayout`
# and draw.
#
# - Each name of a node is one vertex, in the order that the text first names it.
#   The content of the vertex is the node statement itself, held by identity: the
#   last statement of the name that gives it a shape, or else the first that names
#   it. So a click on a box selects that statement through the routing of the
#   graph, `vertices[i].content.…`, as `FsmDiagramToGraph` does for a state. The
#   shape of the vertex is the nearest graph shape to the shape of the node, and
#   a bare name is a rectangle, as Mermaid draws it.
# - Each link of a chain is one edge, directed when it has a head, with a head at
#   its source too for `<-->`, and the line of the link. A link with a text holds
#   itself as the label of its edge, so a click on the label selects the link.
# - Each subgraph is a group, with the subgraph statement as its title and the
#   groups of the subgraphs inside it. A node belongs to the first subgraph that
#   ends after it names the node, as in Mermaid: an inner subgraph before the one
#   around it.
#
# The two graph stages of this file and of `MermaidStateDiagramToGraph` share the
# IO map below: it keeps the path of the statement of each vertex, each edge and
# each group.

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
`places` holds the vertices, the edges and the groups of the graph, the path of the
statement of each, whether the content of each vertex is that statement, the field
of that statement that holds the name of a vertex whose content the stage made,
whether each edge has a label, the path of each other statement that names a
vertex, and the steps to each group and its title.
"""
@iomap struct MermaidDiagramToGraphIoMap
    projection::Any
    input::Any
    output::Any
    places::Any
end

# The shape of the vertex of a node, by the shape of the node.
const _MERMAID_NODE_SHAPES = ImmutableTable(:none => :rectangle, :rectangle => :rectangle, :round => :rounded,
                                            :diamond => :diamond)

# The line style of the edge of a link, by the line of the link.
const _MERMAID_LINK_LINE_STYLES = ImmutableTable(:solid => :solid, :dotted => :dotted, :thick => :thick)

# The vertices, the edges and the groups of `chart`, with the path of the statement
# of each, and the title of each group.
function _collect_mermaid_flowchart_parts(chart)
    names = String[]
    nodes = Any[]                    # the content of each vertex
    vertex_paths = Vector{ReferenceStep}[]
    mention_paths = Pair{Vector{ReferenceStep},Int}[]
    chains = Pair{Any,Vector{ReferenceStep}}[]
    subgraphs = Pair{Any,Vector{ReferenceStep}}[]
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
            elseif statement isa MermaidSubgraph && length(path) == 2
                push!(subgraphs, statement => path)
            end
        end
    end
    vertices = Any[GraphVertex(node, _MERMAID_NODE_SHAPES[node.shape]) for node in nodes]
    edges = Any[]; edge_paths = Vector{ReferenceStep}[]; edge_labelled = Bool[]
    for (chain, path) in chains
        parts = collect(chain.parts)
        for index in 2:2:(length(parts) - 1)
            link, source, target = parts[index], parts[index - 1], parts[index + 1]
            (link isa MermaidLink && source isa MermaidNode && target isa MermaidNode) || continue
            labelled = !isempty(link.text)
            push!(edges, GraphEdge(vertices[findfirst(==(source.name), names)],
                                   vertices[findfirst(==(target.name), names)];
                                   directed = link.heads !== :none, source_head = link.heads === :both,
                                   line_style = _MERMAID_LINK_LINE_STYLES[link.line],
                                   label = labelled ? link : nothing))
            push!(edge_paths, _extend_mermaid_path(path, "parts", index))
            push!(edge_labelled, labelled)
        end
    end
    (; vertices, edges, vertex_paths, vertex_owned = fill(true, length(vertices)),
       vertex_name_fields = Union{Nothing,String}[nothing for _ in vertices], edge_paths, edge_labelled,
       mention_paths, _collect_mermaid_flowchart_groups(subgraphs, vertices, mention_paths)...)
end

# The groups of the subgraphs `subgraphs`, which no subgraph holds, with the path of
# the statement of each group and the steps from the graph to it: the outer
# groups first, and each group before the groups inside it. A subgraph claims each
# node that it names and no subgraph claimed before it, after the subgraphs inside
# it, as a subgraph of Mermaid takes its nodes when its `end` closes it.
function _collect_mermaid_flowchart_groups(subgraphs, vertices, mention_paths)
    claimed = falses(length(vertices))
    group_paths = Vector{ReferenceStep}[]
    group_steps = Vector{ReferenceStep}[]
    group_titles = Any[]
    function make_group(subgraph, path, steps)
        push!(group_paths, path); push!(group_steps, steps); push!(group_titles, subgraph)
        inner = Any[]
        for (index, statement) in enumerate(subgraph.statements)
            statement isa MermaidSubgraph || continue
            push!(inner, make_group(statement, _extend_mermaid_path(path, "statements", index),
                                    _extend_mermaid_path(steps, "groups", length(inner) + 1)))
        end
        members = Any[]
        for (mention, k) in mention_paths
            (claimed[k] || _find_mermaid_path_rest(path, mention) === nothing) && continue
            claimed[k] = true
            push!(members, vertices[k])
        end
        GraphGroup(subgraph, members, inner)
    end
    groups = Any[make_group(subgraph, path, _extend_mermaid_path(ReferenceStep[], "groups", index))
                 for (index, (subgraph, path)) in enumerate(subgraphs)]
    (; groups, group_paths, group_steps, group_titles)
end

function print_document(p::MermaidFlowchartToGraph, recursion,
                        chart::MermaidFlowchart, ctx::PrinterContext)
    _print_mermaid_graph(p, chart, Cell(@computation _collect_mermaid_flowchart_parts(chart)),
                         Cell(@computation chart.direction))
end

map_reference_forward(::MermaidFlowchartToGraph, iomap, reference) =
    _map_mermaid_graph_reference_forward(iomap, reference)

map_reference_backward(::MermaidFlowchartToGraph, iomap, reference) =
    _map_mermaid_graph_reference_backward(iomap, reference)

# ── The graph and its IO map, which the state diagram shares ─────────────

# The graph of the parts that `places` computes, in the direction that the cell
# `direction` holds, and its IO map.
function _print_mermaid_graph(p, diagram, places, direction)
    iomap_cell = Cell(nothing)
    paths = make_output_path_cells(diagram, path -> begin
        iomap = iomap_cell[]
        iomap === nothing ? nothing : map_reference_forward(p, iomap, path)
    end)
    # Positional: vertices, edges, highlight_vertex, highlight_edge, constraints,
    # direction, groups, selection, mouse_target.
    graph = GraphGraph(CellVector(@computation Any[vertex for vertex in places[].vertices]),
                       CellVector(@computation Any[edge for edge in places[].edges]),
                       Cell(nothing), Cell(nothing), Cell(GraphConstraint[]), direction,
                       CellVector(@computation Any[group for group in places[].groups]),
                       paths.selection, paths.mouse_target)
    iomap = MermaidDiagramToGraphIoMap(p, diagram, graph, places)
    iomap_cell[] = iomap
    iomap
end

# A statement whose content a vertex is ↔ vertices[i].content…, the field that
# holds the name of a vertex whose content the stage made ↔ vertices[i].content.name…,
# a link or a transition with a label ↔ edges[j].label…, and one without ↔
# edges[j]; any other statement that names a vertex ↔ vertices[i]; a subgraph ↔ its
# group, and a place in it ↔ the same place in the title of the group.
function _map_mermaid_graph_reference_forward(iomap, reference)
    reference === nothing && return nothing
    reference isa EmptyReference && return @reference ::GraphGraph
    steps = _get_mermaid_reference_steps(reference)
    places = iomap.places
    for (k, path) in enumerate(places.vertex_paths)
        field = places.vertex_name_fields[k]
        if field !== nothing
            rest = _find_mermaid_path_rest(ReferenceStep[path..., FieldReferenceStep(field)], steps)
            rest === nothing && continue
            rest = annotate_reference_types(places.vertices[k].content,
                                            Reference(FieldReferenceStep("name"), rest...))
            return @reference ::GraphGraph.vertices::CellVector[k]::GraphVertex.content.^(rest)
        end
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
    # A group comes after the groups around it, so the last group that holds the
    # statement is the innermost one.
    for k in reverse(eachindex(places.group_paths))
        rest = _find_mermaid_path_rest(places.group_paths[k], steps)
        rest === nothing && continue
        group = annotate_reference_types(iomap.output, Reference(places.group_steps[k]...))
        isempty(rest) && return group
        rest = annotate_reference_types(places.group_titles[k], Reference(rest...))
        return concat_references(group, @reference ::GraphGroup.title.^(rest))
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
        ::GraphGraph.vertices[i].content.rest... => _map_mermaid_vertex_content_backward(places, diagram, i, rest)
        ::GraphGraph.vertices[i].rest... => statement(places.vertex_paths, i, EmptyReference())
        ::GraphGraph.edges[j].label.rest... =>
            (1 <= j <= length(places.edge_paths) ? statement(places.edge_paths, j, rest) : nothing)
        ::GraphGraph.edges[j].rest... => statement(places.edge_paths, j, EmptyReference())
        __ => _map_mermaid_group_reference_backward(places, diagram, reference)
    end
end

# A place `rest` in the content of the vertex `i`: in a statement that the vertex
# holds, the same place in the statement; in the name of a vertex whose content the
# stage made, the same place in the field of its statement that holds the name; and
# any other place in that content, the statement.
function _map_mermaid_vertex_content_backward(places, diagram, i, rest)
    1 <= i <= length(places.vertex_paths) || return nothing
    path = places.vertex_paths[i]
    places.vertex_owned[i] && return _make_mermaid_reference(diagram, path, rest)
    field, steps = places.vertex_name_fields[i], _get_mermaid_reference_steps(rest)
    (field === nothing || isempty(steps) || steps[1] != FieldReferenceStep("name")) &&
        return _make_mermaid_reference(diagram, path)
    _make_mermaid_reference(diagram, ReferenceStep[path..., FieldReferenceStep(field)],
                            annotate_reference_types(places.vertices[i].content.name, Reference(steps[2:end]...)))
end

# A reference to a group, `groups[i].groups[j]…`, to the subgraph of the group, and
# a reference into the title of a group to the same place in its subgraph.
function _map_mermaid_group_reference_backward(places, diagram, reference)
    steps = _get_mermaid_reference_steps(reference)
    for k in reverse(eachindex(places.group_steps))
        rest = _find_mermaid_path_rest(places.group_steps[k], steps)
        rest === nothing && continue
        title = !isempty(rest) && rest[1] == FieldReferenceStep("title")
        return _make_mermaid_reference(diagram, places.group_paths[k],
                   title ? annotate_reference_types(places.group_titles[k], Reference(rest[2:end]...)) :
                           EmptyReference())
    end
    nothing
end

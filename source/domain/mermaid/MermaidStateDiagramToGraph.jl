# Fragment of `MermaidModule`.
#
# MermaidStateDiagram → GraphGraph: the drawing of a state diagram as a graph,
# which the stock graph stages lay out and draw.
#
# - Each name of a state is one vertex, in the order that the text first names it.
#   A state that a `state "text" as name` statement declares holds that statement
#   as its content, by identity. A state that only transitions name holds a
#   `MermaidState` of its name that this stage makes, and a click on it selects the
#   first transition that names it.
# - `[*]` as a source is one start vertex, and as a target one end vertex. Each
#   shows `[*]`, and a click on it selects the first transition that names it.
# - Each transition is one directed edge. A transition with a text holds itself as
#   the label of its edge, so a click on the label selects the transition.
# - Each note is a vertex that holds the note statement, joined to its state by an
#   edge that draws no line, so the layout puts it near the state.
#
# The IO map is `MermaidDiagramToGraphIoMap`, which `MermaidFlowchartToGraph` shares.

"""
    MermaidStateDiagramToGraph()

The diagram → graph stage of the drawing of a state diagram. The graph that it
prints draws through the graph stages, `GraphToGraphics`, with `MermaidToSyntaxLabel`
as the recursion of the content of a vertex and of the label of an edge.
"""
struct MermaidStateDiagramToGraph <: Projection end

# The name of the start and of the end of a state diagram.
const _MERMAID_TERMINAL_STATE = "[*]"

# The vertices and the edges of `diagram`, with the path of the statement of each.
function _collect_mermaid_state_parts(diagram)
    vertex_keys = Tuple{Symbol,String}[]    # (:state, name), (:start, ""), (:end, "") or (:note, "")
    contents = Any[]
    vertex_paths = Vector{ReferenceStep}[]
    vertex_owned = Bool[]
    transitions = Pair{Any,Vector{ReferenceStep}}[]
    notes = Pair{Any,Vector{ReferenceStep}}[]
    function find_vertex!(key, path)
        index = findfirst(==(key), vertex_keys)
        index === nothing || return index
        push!(vertex_keys, key)
        push!(contents, MermaidState(key[1] === :state ? key[2] : _MERMAID_TERMINAL_STATE, ""))
        push!(vertex_paths, path); push!(vertex_owned, false)
        length(vertex_keys)
    end
    state_key(name, role) = name == _MERMAID_TERMINAL_STATE ? (role, "") : (:state, name)
    if diagram isa MermaidStateDiagram
        _visit_mermaid_statements(diagram.statements) do statement, path
            if statement isa MermaidState
                index = find_vertex!((:state, statement.name), path)
                contents[index], vertex_paths[index], vertex_owned[index] = statement, path, true
            elseif statement isa MermaidTransition
                find_vertex!(state_key(statement.source, :start), path)
                find_vertex!(state_key(statement.target, :end), path)
                push!(transitions, statement => path)
            elseif statement isa MermaidStateNote
                find_vertex!((:state, statement.state), path)
                push!(notes, statement => path)
            end
        end
    end
    for (note, path) in notes
        push!(vertex_keys, (:note, "")); push!(contents, note); push!(vertex_paths, path); push!(vertex_owned, true)
    end
    vertices = Any[GraphVertex(content) for content in contents]
    edges = Any[]; edge_paths = Vector{ReferenceStep}[]; edge_labelled = Bool[]
    for (transition, path) in transitions
        labelled = !isempty(transition.text)
        source = vertices[findfirst(==(state_key(transition.source, :start)), vertex_keys)]
        target = vertices[findfirst(==(state_key(transition.target, :end)), vertex_keys)]
        push!(edges, GraphEdge(source, target; directed = true, label = labelled ? transition : nothing))
        push!(edge_paths, path); push!(edge_labelled, labelled)
    end
    # The edges of the notes come last: they have no statement of their own.
    for (index, (note, _)) in enumerate(notes)
        state = vertices[findfirst(==((:state, note.state)), vertex_keys)]
        push!(edges, GraphEdge(vertices[length(vertices) - length(notes) + index], state;
                               directed = false, visible = false))
    end
    (; vertices, edges, vertex_paths, vertex_owned, edge_paths, edge_labelled,
       mention_paths = Pair{Vector{ReferenceStep},Int}[])
end

function print_document(p::MermaidStateDiagramToGraph, recursion,
                        diagram::MermaidStateDiagram, ctx)
    _print_mermaid_graph(p, diagram, Cell(@computation _collect_mermaid_state_parts(diagram)))
end

map_reference_forward(::MermaidStateDiagramToGraph, iomap, reference) =
    _map_mermaid_graph_reference_forward(iomap, reference)

map_reference_backward(::MermaidStateDiagramToGraph, iomap, reference) =
    _map_mermaid_graph_reference_backward(iomap, reference)

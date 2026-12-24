# Fragment of `MermaidModule`.
#
# MermaidStateDiagram → GraphGraph: the drawing of a state diagram as a graph,
# which the graph stages lay out with `LayeredLayout` and draw.
#
# - Each name of a state is one vertex, in the order that the text first names it.
#   A state that a `state "text" as name` statement declares holds that statement
#   as its content, by identity. A state that only transitions and notes name holds
#   a `MermaidState` of its name that this stage makes. Its name is the field of the
#   first statement that names it, `source` or `target` of a transition or `state`
#   of a note, so a click on the name puts the caret in that field, and a click
#   elsewhere on the state selects that statement.
# - `[*]` as a source is one start vertex, a filled dot, and as a target one end
#   vertex, a dot in a ring. A click on one selects the first transition that
#   names it.
# - Each transition is one directed edge, and a transition of a state to itself a
#   loop. A transition with a text holds itself as the label of its edge, so a
#   click on the label selects the transition.
# - Each note is a vertex of the shape `:note` that holds the note statement,
#   joined to its state by a dashed edge with no head, from the state to the note.
# - The graph runs from the top to the bottom, as Mermaid draws a state diagram.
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

# The shape of a vertex of a state, of the start, of the end and of a note.
const _MERMAID_STATE_SHAPES = ImmutableTable(:state => :rounded, :start => :start, :end => :end, :note => :note)

# The selection and the part under the pointer of `state`, a state that this stage
# made, are those of the field `field` of `statement`, the statement that names it,
# so a selection of that field shows on the name.
_set_mermaid_name_paths!(state, statement, field::String) =
    set_output_path_computations!(state, statement, path -> begin
        steps = _get_mermaid_reference_steps(path)
        isempty(steps) || steps[1] != FieldReferenceStep(field) ? nothing :
            Reference(FieldReferenceStep("name"), steps[2:end]...)
    end)

# The vertices and the edges of `diagram`, with the path of the statement of each.
function _collect_mermaid_state_parts(diagram)
    vertex_keys = Tuple{Symbol,String}[]    # (:state, name), (:start, ""), (:end, "") or (:note, "")
    contents = Any[]
    vertex_paths = Vector{ReferenceStep}[]
    vertex_owned = Bool[]
    vertex_name_fields = Union{Nothing,String}[]
    transitions = Pair{Any,Vector{ReferenceStep}}[]
    notes = Pair{Any,Vector{ReferenceStep}}[]
    function find_vertex!(key, path, statement, field)
        index = findfirst(==(key), vertex_keys)
        index === nothing || return index
        push!(vertex_keys, key)
        state = MermaidState(key[1] === :state ? key[2] : _MERMAID_TERMINAL_STATE, "")
        named = key[1] === :state && field !== nothing
        named && _set_mermaid_name_paths!(state, statement, field)
        push!(contents, state)
        push!(vertex_paths, path); push!(vertex_owned, false)
        push!(vertex_name_fields, named ? field : nothing)
        length(vertex_keys)
    end
    state_key(name, role) = name == _MERMAID_TERMINAL_STATE ? (role, "") : (:state, name)
    if diagram isa MermaidStateDiagram
        _visit_mermaid_statements(diagram.statements) do statement, path
            if statement isa MermaidState
                index = find_vertex!((:state, statement.name), path, statement, nothing)
                contents[index], vertex_paths[index], vertex_owned[index] = statement, path, true
                vertex_name_fields[index] = nothing
            elseif statement isa MermaidTransition
                find_vertex!(state_key(statement.source, :start), path, statement, "source")
                find_vertex!(state_key(statement.target, :end), path, statement, "target")
                push!(transitions, statement => path)
            elseif statement isa MermaidStateNote
                find_vertex!((:state, statement.state), path, statement, "state")
                push!(notes, statement => path)
            end
        end
    end
    for (note, path) in notes
        push!(vertex_keys, (:note, "")); push!(contents, note); push!(vertex_paths, path); push!(vertex_owned, true)
        push!(vertex_name_fields, nothing)
    end
    vertices = Any[GraphVertex(content, _MERMAID_STATE_SHAPES[key[1]])
                   for (key, content) in zip(vertex_keys, contents)]
    edges = Any[]; edge_paths = Vector{ReferenceStep}[]; edge_labelled = Bool[]
    for (transition, path) in transitions
        labelled = !isempty(transition.text)
        source = vertices[findfirst(==(state_key(transition.source, :start)), vertex_keys)]
        target = vertices[findfirst(==(state_key(transition.target, :end)), vertex_keys)]
        push!(edges, GraphEdge(source, target; directed = true, label = labelled ? transition : nothing))
        push!(edge_paths, path); push!(edge_labelled, labelled)
    end
    # The edges of the notes come last: they have no statement of their own. Each
    # goes from the state to its note, so the note stands on the rank after its
    # state, next to it, and not on the first rank.
    for (index, (note, _)) in enumerate(notes)
        state = vertices[findfirst(==((:state, note.state)), vertex_keys)]
        push!(edges, GraphEdge(state, vertices[length(vertices) - length(notes) + index];
                               directed = false, line_style = :dashed))
    end
    (; vertices, edges, vertex_paths, vertex_owned, vertex_name_fields, edge_paths, edge_labelled,
       mention_paths = Pair{Vector{ReferenceStep},Int}[], groups = Any[],
       group_paths = Vector{ReferenceStep}[], group_steps = Vector{ReferenceStep}[], group_titles = Any[])
end

function print_document(p::MermaidStateDiagramToGraph, recursion,
                        diagram::MermaidStateDiagram, ctx::PrinterContext)
    _print_mermaid_graph(p, diagram, Cell(@computation _collect_mermaid_state_parts(diagram)), Cell(:tb))
end

map_reference_forward(::MermaidStateDiagramToGraph, iomap, reference) =
    _map_mermaid_graph_reference_forward(iomap, reference)

map_reference_backward(::MermaidStateDiagramToGraph, iomap, reference) =
    _map_mermaid_graph_reference_backward(iomap, reference)

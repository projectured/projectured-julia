# Fragment of `MermaidModule` — the documents of a Mermaid diagram: the four
# kinds of diagram and the statements that each kind holds.
#
# Every type below subtypes `MermaidDocument`. The domain edits the text of a
# statement in place and adds no statement, so it has no placeholder, no
# insertion and no table of gestures.
#
# A statement names a participant, a node or a state by its name, as the text
# does. A text holds a line break where the text of the diagram has `<br/>`.

"""
    MermaidDocument

The abstract supertype of the documents of a Mermaid diagram: the four kinds of
diagram and their statements. The diagrams are `MermaidSequenceDiagram`,
`MermaidFlowchart`, `MermaidStateDiagram` and `MermaidPieChart`. Their main
statements are `MermaidParticipant`, `MermaidMessage`, `MermaidNode`, `MermaidLink`,
`MermaidState`, `MermaidTransition` and `MermaidPieSlice`.

Use it to recognise the documents of a Mermaid diagram when you walk a document: a
part is one of them when `part isa MermaidDocument`. A `.mmd` file holds one
diagram, and a `mermaid` fence of a Markdown page holds one too. Write a new diagram
as its text with `parse_natural_text`.

# Example

    diagrams_1 = search_documents(get_edited_document(find_pane("notes.md")), part -> part isa MermaidDocument)
    nodes_1 = search_documents(get_edited_document(find_pane("flow.mmd")), part -> part isa MermaidNode)
    flow_1 = parse_natural_text(:mermaid, "flowchart LR\\n  A --> B")

See also `search_documents`, `find_pane`, `parse_natural_text`, `describe_document`
and `MermaidNode`.

For the assistant.
"""
abstract type MermaidDocument <: Document end

# ── The sequence diagram ─────────────────────────────────────────────────

"""
    MermaidSequenceDiagram(statements)

A sequence diagram: the participants, the messages between them, the notes and the
frames, in the order of the text. Its text starts with `sequenceDiagram`.
"""
@document struct MermaidSequenceDiagram <: MermaidDocument
    statements::CellVector = CellVector()
end

"""
    MermaidParticipant(name, text = "")

The statement `participant name as text`: a participant and the text that its lane
shows. An empty `text` shows the name.
"""
@document struct MermaidParticipant <: MermaidDocument
    name::String
    text::String = ""
end

"""
    MermaidMessage(source, target, text = "", line = :solid, head = :filled)

The statement `source->>target: text`: a message from one participant to another.
`line` is `:solid` or `:dashed`, and `head` is `:filled`, `:open`, `:cross` or
`:none`. The eight arrows of Mermaid are the eight pairs: `->>` is solid and
filled, `-->>` dashed and filled, `->` and `-->` have no head, `-x` and `--x` a
cross, and `-)` and `--)` an open head.
"""
@document struct MermaidMessage <: MermaidDocument
    source::String
    target::String
    text::String = ""
    line::Symbol = :solid
    head::Symbol = :filled
end

"""
    MermaidNote(placement, participants, text)

The statement `Note over A,B: text`: a note over one or two participants, or
beside one. `placement` is `:over`, `:left` or `:right`, and `participants` is a
vector of one name, or of two names for `:over`.
"""
@document struct MermaidNote <: MermaidDocument
    placement::Symbol
    participants::Any
    text::String
end

"""
    MermaidFrame(kind, sections)

A frame around statements: `alt`, `opt`, `loop`, `par`, `critical` or `break`,
which ends at `end`. The first of `sections` starts at the keyword of the kind, and
each other section at `else` for `alt`, `and` for `par` and `option` for
`critical`. The other kinds have one section.
"""
@document struct MermaidFrame <: MermaidDocument
    kind::Symbol
    sections::CellVector = CellVector()
end

"""
    MermaidFrameSection(text, statements)

One section of a `MermaidFrame`: the text after its keyword, and the statements
up to the next section or to `end`.
"""
@document struct MermaidFrameSection <: MermaidDocument
    text::String
    statements::CellVector = CellVector()
end

# ── The flowchart ────────────────────────────────────────────────────────

"""
    MermaidFlowchart(direction, statements)

A flowchart: the nodes, the links between them and the subgraphs, in the order of
the text. Its text starts with `flowchart` and the direction: `direction` is `:tb`
(`TD` or `TB`), `:bt`, `:lr` or `:rl`.
"""
@document struct MermaidFlowchart <: MermaidDocument
    direction::Symbol
    statements::CellVector = CellVector()
end

"""
    MermaidNode(name, shape = :none, text = "")

A node of a flowchart: `name["text"]`, `name("text")` or `name{"text"}`, where
`shape` is `:rectangle`, `:round` or `:diamond`. A node of `shape` `:none` is the
bare name, which names a node that another statement gives a shape. A node stands
as a statement of its own, or in a `MermaidLinkChain`.
"""
@document struct MermaidNode <: MermaidDocument
    name::String
    shape::Symbol = :none
    text::String = ""
end

"""
    MermaidLink(line, heads = :target, text = "")

A link between two nodes of a `MermaidLinkChain`. `line` is `:solid`, `:dotted` or
`:thick`, and `heads` is `:none`, `:target` or `:both`: `-->` is solid with a head
at the target, `---` has no head, `-.->` is dotted and `<-->` has two heads. The
`text` stands on the link, as `-->|text|` writes it.
"""
@document struct MermaidLink <: MermaidDocument
    line::Symbol
    heads::Symbol = :target
    text::String = ""
end

"""
    MermaidLinkChain(parts)

The statement `A --> B --- C`: the `parts` alternate between a `MermaidNode` and a
`MermaidLink`, and start and end with a node, so a chain of `n` links holds `n + 1`
nodes.
"""
@document struct MermaidLinkChain <: MermaidDocument
    parts::CellVector = CellVector()
end

"""
    MermaidSubgraph(name, text, statements)

The statement `subgraph name["text"]` and the statements up to its `end`. An empty
`text` shows the name.
"""
@document struct MermaidSubgraph <: MermaidDocument
    name::String
    text::String
    statements::CellVector = CellVector()
end

# ── The state diagram ────────────────────────────────────────────────────

"""
    MermaidStateDiagram(statements)

A state diagram: the states, the transitions between them and the notes, in the
order of the text. Its text starts with `stateDiagram-v2`.
"""
@document struct MermaidStateDiagram <: MermaidDocument
    statements::CellVector = CellVector()
end

"""
    MermaidState(name, text)

The statement `state "text" as name`: a state and the text that its box shows.
"""
@document struct MermaidState <: MermaidDocument
    name::String
    text::String
end

"""
    MermaidTransition(source, target, text = "")

The statement `source --> target: text`. The name `[*]` is the start as a source
and the end as a target.
"""
@document struct MermaidTransition <: MermaidDocument
    source::String
    target::String
    text::String = ""
end

"""
    MermaidStateNote(placement, state, text)

The statement `note right of state: text`, where `placement` is `:left` or
`:right`.
"""
@document struct MermaidStateNote <: MermaidDocument
    placement::Symbol
    state::String
    text::String
end

# ── The pie chart ────────────────────────────────────────────────────────

"""
    MermaidPieChart(show_data, title, slices)

A pie chart: its title and its slices. Its text starts with `pie`, and with
`pie showData` when `show_data` is true, which shows the value of each slice
beside its label.
"""
@document struct MermaidPieChart <: MermaidDocument
    show_data::Bool
    title::String = ""
    slices::CellVector = CellVector()
end

"""
    MermaidPieSlice(label, value)

The statement `"label" : value`: one slice of a `MermaidPieChart`.
"""
@document struct MermaidPieSlice <: MermaidDocument
    label::String
    value::Float64
end

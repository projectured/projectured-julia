# Fragment of `MermaidModule`.
#
# Mermaid → Syntax: the text form of a diagram, which a save and a fence print.
# Each statement is one line, the statements of a frame and of a subgraph stand
# one level in, and a level is four spaces.
#
# Each statement prints in the form that most of the measured diagrams use:
#
# ```
# sequenceDiagram
#     participant A as text
#     A->>B: text
#     Note over A,B: text
#     alt text
#         B-->>A: text
#     else text
#     end
#
# flowchart TD
#     A["text"] -->|text| B{"text"}
#     subgraph S["text"]
#         C["text"] --- D["text"]
#     end
#
# stateDiagram-v2
#     state "text" as S
#     [*] --> S: text
#     note right of S: text
#
# pie showData
#     title text
#     "label" : 42
# ```
#
# A message has no space around its arrow, and a link and a transition have one
# on each side. The text of a node stands in quotes. The text of a link stands
# between bars, in quotes only when it holds a bracket, a bar or a quote. A line
# break in a text prints as `<br/>`.
#
# The rules are `@projection_template` builders, so printing, reference mapping
# and the readers are generic. Each keyword and each arrow is a part that a rule
# printed, and the rule names a caret on it by its own introduced step.

# A text of the tree as the text of the diagram writes it.
_format_mermaid_text(text::AbstractString) = replace(text, '\n' => "<br/>")

# The words of a direction, `TD` for `:tb`.
const _MERMAID_DIRECTION_WORDS = ImmutableTable(:tb => "TD", :bt => "BT", :lr => "LR", :rl => "RL")

_format_mermaid_direction(direction::Symbol) = get(_MERMAID_DIRECTION_WORDS, direction, "TD")

# The arrow of a message of `line` and `head`.
function _format_mermaid_message_arrow(line::Symbol, head::Symbol)
    index = findfirst(arrow -> arrow[2] === line && arrow[3] === head, _MERMAID_MESSAGE_ARROWS)
    index === nothing ? "->>" : _MERMAID_MESSAGE_ARROWS[index][1]
end

# The operator of a link of `line` and `heads`.
function _format_mermaid_link_operator(line::Symbol, heads::Symbol)
    index = findfirst(link -> link[2] === line && link[3] === heads, _MERMAID_LINKS)
    index === nothing ? "-->" : _MERMAID_LINKS[index][1]
end

# Whether the text of a link needs quotes between its bars.
_is_mermaid_link_text_quoted(text::AbstractString) = occursin(r"[\"\[\](){}|]", text)

# The brackets of a node of `shape`, with the quotes of its text.
const _MERMAID_SHAPE_BRACKETS = ImmutableTable(:rectangle => ("[\"", "\"]"), :round => ("(\"", "\")"),
                                               :diamond => ("{\"", "\"}"))

# The words of a placement of a note of a sequence diagram.
_format_mermaid_note_placement(placement::Symbol) =
    placement === :over ? "over" : placement === :left ? "left of" : "right of"

# The keyword of `section` of `frame`: the kind for the first section, and the
# keyword of a later section for each other.
function _format_mermaid_section_keyword(frame, section)
    index = findfirst(other -> other === section, collect(frame.sections))
    keyword = index == 1 ? string(frame.kind) : get(_MERMAID_SECTION_KEYWORDS, frame.kind, "else")
    isempty(section.text) ? keyword : keyword * " "
end

# A value of a slice, with no fraction for a whole number.
_format_mermaid_value(value::Real) = isinteger(value) ? string(Int(value)) : string(value)

# ── The sequence diagram ─────────────────────────────────────────────────

@projection UntrackedCell struct MermaidSequenceDiagramToSyntaxNode
    keyword::StyleText     = get_mermaid_style(nothing, :keyword_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
end

@projection_template MermaidSequenceDiagramToSyntaxNode MermaidSequenceDiagram (p, doc) ->
    SyntaxNode(collection(:statements);
               open = TextString("sequenceDiagram\n", p.keyword),
               sep = TextString("\n", p.punctuation),
               indentation = 2)

@projection UntrackedCell struct MermaidParticipantToSyntaxNode
    keyword::StyleText = get_mermaid_style(nothing, :keyword_text)
    name::StyleText    = get_mermaid_style(nothing, :name_text)
    text::StyleText    = get_mermaid_style(nothing, :string_text)
end

@projection_template MermaidParticipantToSyntaxNode MermaidParticipant (p, doc) ->
    SyntaxConcatenation(() -> begin
        children = Any[SyntaxLeaf(bound(:name, String, TextString(() -> doc.name, p.name));
                                  open = TextString("participant ", p.keyword))]
        isempty(doc.text) ||
            push!(children, SyntaxLeaf(bound(:text, String,
                                             TextString(() -> _format_mermaid_text(doc.text), p.text));
                                       open = TextString(" as ", p.keyword)))
        children
    end)

@projection UntrackedCell struct MermaidMessageToSyntaxNode
    name::StyleText        = get_mermaid_style(nothing, :name_text)
    arrow::StyleText       = get_mermaid_style(nothing, :arrow_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
end

@projection_template MermaidMessageToSyntaxNode MermaidMessage (p, doc) ->
    SyntaxConcatenation([
        SyntaxLeaf(bound(:source, String, TextString(() -> doc.source, p.name))),
        SyntaxLeaf(bound(:target, String, TextString(() -> doc.target, p.name));
                   open = TextString(() -> _format_mermaid_message_arrow(doc.line, doc.head), p.arrow)),
        SyntaxLeaf(bound(:text, String, TextString(() -> _format_mermaid_text(doc.text), p.text));
                   open = TextString(() -> isempty(doc.text) ? ":" : ": ", p.punctuation))])

@projection UntrackedCell struct MermaidNoteToSyntaxNode
    keyword::StyleText     = get_mermaid_style(nothing, :keyword_text)
    name::StyleText        = get_mermaid_style(nothing, :name_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
end

@projection_template MermaidNoteToSyntaxNode MermaidNote (p, doc) ->
    SyntaxConcatenation([
        SyntaxLeaf(TextString(() -> "Note " * _format_mermaid_note_placement(doc.placement) * " ", p.keyword)),
        SyntaxLeaf(TextString(() -> join(doc.participants, ","), p.name)),
        SyntaxLeaf(bound(:text, String, TextString(() -> _format_mermaid_text(doc.text), p.text));
                   open = TextString(() -> isempty(doc.text) ? ":" : ": ", p.punctuation))])

@projection UntrackedCell struct MermaidFrameToSyntaxNode
    keyword::StyleText     = get_mermaid_style(nothing, :keyword_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
end

# Each section prints its keyword and its text, and its statements one level in;
# the frame prints `end` after its last section.
@projection_template MermaidFrameToSyntaxNode MermaidFrame (p, doc) ->
    SyntaxNode(collection(:sections) do section
                   SyntaxConcatenation([
                       SyntaxLeaf(bound(:text, String,
                                        TextString(() -> _format_mermaid_text(section.text), p.text));
                                  open = TextString(() -> _format_mermaid_section_keyword(doc, section),
                                                    p.keyword)),
                       SyntaxNode(collection(:statements);
                                  open = TextString("\n", p.punctuation),
                                  sep = TextString("\n", p.punctuation),
                                  indentation = 2)])
               end;
               sep = TextString("\n", p.punctuation),
               close = TextString("\nend", p.keyword))

# ── The flowchart ────────────────────────────────────────────────────────

@projection UntrackedCell struct MermaidFlowchartToSyntaxNode
    keyword::StyleText     = get_mermaid_style(nothing, :keyword_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
end

@projection_template MermaidFlowchartToSyntaxNode MermaidFlowchart (p, doc) ->
    SyntaxNode(collection(:statements);
               open = make_text_block(() -> "flowchart " * _format_mermaid_direction(doc.direction) * "\n",
                                      p.keyword),
               sep = TextString("\n", p.punctuation),
               indentation = 2)

@projection UntrackedCell struct MermaidNodeToSyntaxNode
    name::StyleText        = get_mermaid_style(nothing, :name_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
end

@projection_template MermaidNodeToSyntaxNode MermaidNode (p, doc) ->
    SyntaxConcatenation(() -> begin
        children = Any[SyntaxLeaf(bound(:name, String, TextString(() -> doc.name, p.name)))]
        brackets = get(_MERMAID_SHAPE_BRACKETS, doc.shape, nothing)
        brackets === nothing ||
            push!(children, SyntaxLeaf(bound(:text, String,
                                             TextString(() -> _format_mermaid_text(doc.text), p.text));
                                       open = TextString(brackets[1], p.punctuation),
                                       close = TextString(brackets[2], p.punctuation)))
        children
    end)

@projection UntrackedCell struct MermaidLinkToSyntaxLeaf
    arrow::StyleText  = get_mermaid_style(nothing, :arrow_text)
    text::StyleText   = get_mermaid_style(nothing, :string_text)
end

# The operator of the link, and its text between bars when it has one.
@projection_template MermaidLinkToSyntaxLeaf MermaidLink (p, doc) ->
    SyntaxLeaf(bound(:text, String, TextString(() -> _format_mermaid_text(doc.text), p.text));
               open = TextString(() -> begin
                   operator = _format_mermaid_link_operator(doc.line, doc.heads)
                   isempty(doc.text) ? operator :
                       operator * (_is_mermaid_link_text_quoted(doc.text) ? "|\"" : "|")
               end, p.arrow),
               close = TextString(() -> isempty(doc.text) ? "" :
                                        _is_mermaid_link_text_quoted(doc.text) ? "\"|" : "|", p.arrow))

@projection UntrackedCell struct MermaidLinkChainToSyntaxNode
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
end

@projection_template MermaidLinkChainToSyntaxNode MermaidLinkChain (p, doc) ->
    SyntaxNode(collection(:parts); sep = TextString(" ", p.punctuation))

@projection UntrackedCell struct MermaidSubgraphToSyntaxNode
    keyword::StyleText     = get_mermaid_style(nothing, :keyword_text)
    name::StyleText        = get_mermaid_style(nothing, :name_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
end

@projection_template MermaidSubgraphToSyntaxNode MermaidSubgraph (p, doc) ->
    SyntaxConcatenation(() -> begin
        children = Any[SyntaxLeaf(bound(:name, String, TextString(() -> doc.name, p.name));
                                  open = TextString("subgraph ", p.keyword))]
        isempty(doc.text) ||
            push!(children, SyntaxLeaf(bound(:text, String,
                                             TextString(() -> _format_mermaid_text(doc.text), p.text));
                                       open = TextString("[\"", p.punctuation),
                                       close = TextString("\"]", p.punctuation)))
        push!(children, SyntaxNode(collection(:statements);
                                   open = TextString("\n", p.punctuation),
                                   sep = TextString("\n", p.punctuation),
                                   indentation = 2))
        push!(children, SyntaxLeaf(TextString("end", p.keyword); open = TextString("\n", p.punctuation)))
        children
    end)

# ── The state diagram ────────────────────────────────────────────────────

@projection UntrackedCell struct MermaidStateDiagramToSyntaxNode
    keyword::StyleText     = get_mermaid_style(nothing, :keyword_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
end

@projection_template MermaidStateDiagramToSyntaxNode MermaidStateDiagram (p, doc) ->
    SyntaxNode(collection(:statements);
               open = TextString("stateDiagram-v2\n", p.keyword),
               sep = TextString("\n", p.punctuation),
               indentation = 2)

@projection UntrackedCell struct MermaidStateToSyntaxNode
    keyword::StyleText     = get_mermaid_style(nothing, :keyword_text)
    name::StyleText        = get_mermaid_style(nothing, :name_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
end

@projection_template MermaidStateToSyntaxNode MermaidState (p, doc) ->
    SyntaxConcatenation([
        SyntaxLeaf(TextString("state ", p.keyword)),
        SyntaxLeaf(bound(:text, String, TextString(() -> _format_mermaid_text(doc.text), p.text));
                   open = TextString("\"", p.punctuation), close = TextString("\"", p.punctuation)),
        SyntaxLeaf(bound(:name, String, TextString(() -> doc.name, p.name));
                   open = TextString(" as ", p.keyword))])

@projection UntrackedCell struct MermaidTransitionToSyntaxNode
    name::StyleText        = get_mermaid_style(nothing, :name_text)
    arrow::StyleText       = get_mermaid_style(nothing, :arrow_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
end

@projection_template MermaidTransitionToSyntaxNode MermaidTransition (p, doc) ->
    SyntaxConcatenation(() -> begin
        children = Any[SyntaxLeaf(bound(:source, String, TextString(() -> doc.source, p.name))),
                       SyntaxLeaf(bound(:target, String, TextString(() -> doc.target, p.name));
                                  open = TextString(" --> ", p.arrow))]
        isempty(doc.text) ||
            push!(children, SyntaxLeaf(bound(:text, String,
                                             TextString(() -> _format_mermaid_text(doc.text), p.text));
                                       open = TextString(": ", p.punctuation)))
        children
    end)

@projection UntrackedCell struct MermaidStateNoteToSyntaxNode
    keyword::StyleText     = get_mermaid_style(nothing, :keyword_text)
    name::StyleText        = get_mermaid_style(nothing, :name_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
end

@projection_template MermaidStateNoteToSyntaxNode MermaidStateNote (p, doc) ->
    SyntaxConcatenation([
        SyntaxLeaf(TextString(() -> "note " * string(doc.placement) * " of ", p.keyword)),
        SyntaxLeaf(bound(:state, String, TextString(() -> doc.state, p.name))),
        SyntaxLeaf(bound(:text, String, TextString(() -> _format_mermaid_text(doc.text), p.text));
                   open = TextString(() -> isempty(doc.text) ? ":" : ": ", p.punctuation))])

# ── The pie chart ────────────────────────────────────────────────────────

@projection UntrackedCell struct MermaidPieChartToSyntaxNode
    keyword::StyleText     = get_mermaid_style(nothing, :keyword_text)
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
end

@projection_template MermaidPieChartToSyntaxNode MermaidPieChart (p, doc) ->
    SyntaxNode(Any[SyntaxLeaf(bound(:title, String, TextString(() -> _format_mermaid_text(doc.title), p.text));
                              open = TextString(() -> isempty(doc.title) ? "title" : "title ", p.keyword)),
                   collection(:slices)];
               open = make_text_block(() -> (doc.show_data ? "pie showData" : "pie") * "\n", p.keyword),
               sep = TextString("\n", p.punctuation),
               indentation = 2)

@projection UntrackedCell struct MermaidPieSliceToSyntaxNode
    punctuation::StyleText = get_mermaid_style(nothing, :punctuation_text)
    text::StyleText        = get_mermaid_style(nothing, :string_text)
    number::StyleText      = get_mermaid_style(nothing, :number_text)
end

@projection_template MermaidPieSliceToSyntaxNode MermaidPieSlice (p, doc) ->
    SyntaxConcatenation([
        SyntaxLeaf(bound(:label, String, TextString(() -> _format_mermaid_text(doc.label), p.text));
                   open = TextString("\"", p.punctuation), close = TextString("\"", p.punctuation)),
        SyntaxLeaf(TextString(() -> _format_mermaid_value(doc.value), p.number);
                   open = TextString(" : ", p.punctuation))])

# ── Compound convenience constructor ─────────────────────────────────────

"""
    MermaidToSyntax(; theme = nothing)

The text form of a Mermaid diagram: one rule for each document type. The builder
gives each projection the style of its role with `get_mermaid_style`, from `theme`, a
`MermaidTheme` scaled or not, or the default styles for `nothing`.
"""
function MermaidToSyntax(; theme = nothing)
    get_style(name) = get_mermaid_style(theme, name)
    keyword = get_style(:keyword_text)
    name = get_style(:name_text)
    text = get_style(:string_text)
    arrow = get_style(:arrow_text)
    punctuation = get_style(:punctuation_text)
    TypeDispatchingProjection(
        MermaidSequenceDiagram => MermaidSequenceDiagramToSyntaxNode(; keyword, punctuation),
        MermaidParticipant     => MermaidParticipantToSyntaxNode(; keyword, name, text),
        MermaidMessage         => MermaidMessageToSyntaxNode(; name, arrow, punctuation, text),
        MermaidNote            => MermaidNoteToSyntaxNode(; keyword, name, punctuation, text),
        MermaidFrame           => MermaidFrameToSyntaxNode(; keyword, punctuation, text),
        MermaidFlowchart       => MermaidFlowchartToSyntaxNode(; keyword, punctuation),
        MermaidNode            => MermaidNodeToSyntaxNode(; name, punctuation, text),
        MermaidLink            => MermaidLinkToSyntaxLeaf(; arrow, text),
        MermaidLinkChain       => MermaidLinkChainToSyntaxNode(; punctuation),
        MermaidSubgraph        => MermaidSubgraphToSyntaxNode(; keyword, name, punctuation, text),
        MermaidStateDiagram    => MermaidStateDiagramToSyntaxNode(; keyword, punctuation),
        MermaidState           => MermaidStateToSyntaxNode(; keyword, name, punctuation, text),
        MermaidTransition      => MermaidTransitionToSyntaxNode(; name, arrow, punctuation, text),
        MermaidStateNote       => MermaidStateNoteToSyntaxNode(; keyword, name, punctuation, text),
        MermaidPieChart        => MermaidPieChartToSyntaxNode(; keyword, punctuation, text),
        MermaidPieSlice        => MermaidPieSliceToSyntaxNode(; punctuation, text,
                                                              number = get_style(:number_text)),
    )
end

# ── What this domain's natural notation is ──────────────────────────────────
make_syntax_projection(::Type{<:MermaidDocument}; appearance) =
    MermaidToSyntax(; theme = get_scaled_theme!(appearance, MermaidTheme))

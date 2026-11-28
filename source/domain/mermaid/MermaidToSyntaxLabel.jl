# Fragment of `MermaidModule`.
#
# The labels of a drawing of a flowchart and of a state diagram: the text of a box,
# of a note, of a link and of a subgraph, as the graph stages print the content of
# a vertex, the label of an edge and the title of a group. A text of two lines draws
# as two lines. A node, a state or a subgraph with no text shows its name, as
# Mermaid draws it.

@projection UntrackedCell struct MermaidNodeToSyntaxLabel
    label::StyleText = get_mermaid_style(nothing, :label_text)
end

@projection_template MermaidNodeToSyntaxLabel MermaidNode (p, doc) ->
    SyntaxConcatenation(() -> isempty(doc.text) ?
        [SyntaxLeaf(bound(:name, String, make_text_block(() -> doc.name, p.label)))] :
        [SyntaxLeaf(bound(:text, String, make_text_block(() -> doc.text, p.label)))])

@projection UntrackedCell struct MermaidStateToSyntaxLabel
    label::StyleText = get_mermaid_style(nothing, :label_text)
end

@projection_template MermaidStateToSyntaxLabel MermaidState (p, doc) ->
    SyntaxConcatenation(() -> isempty(doc.text) ?
        [SyntaxLeaf(bound(:name, String, make_text_block(() -> doc.name, p.label)))] :
        [SyntaxLeaf(bound(:text, String, make_text_block(() -> doc.text, p.label)))])

@projection UntrackedCell struct MermaidSubgraphToSyntaxLabel
    label::StyleText = get_mermaid_style(nothing, :label_text)
end

@projection_template MermaidSubgraphToSyntaxLabel MermaidSubgraph (p, doc) ->
    SyntaxConcatenation(() -> isempty(doc.text) ?
        [SyntaxLeaf(bound(:name, String, make_text_block(() -> doc.name, p.label)))] :
        [SyntaxLeaf(bound(:text, String, make_text_block(() -> doc.text, p.label)))])

@projection UntrackedCell struct MermaidLinkToSyntaxLabel
    label::StyleText = get_mermaid_style(nothing, :label_text)
end

@projection_template MermaidLinkToSyntaxLabel MermaidLink (p, doc) ->
    SyntaxLeaf(bound(:text, String, make_text_block(() -> doc.text, p.label)))

@projection UntrackedCell struct MermaidTransitionToSyntaxLabel
    label::StyleText = get_mermaid_style(nothing, :label_text)
end

@projection_template MermaidTransitionToSyntaxLabel MermaidTransition (p, doc) ->
    SyntaxLeaf(bound(:text, String, make_text_block(() -> doc.text, p.label)))

@projection UntrackedCell struct MermaidStateNoteToSyntaxLabel
    label::StyleText = get_mermaid_style(nothing, :label_text)
end

@projection_template MermaidStateNoteToSyntaxLabel MermaidStateNote (p, doc) ->
    SyntaxLeaf(bound(:text, String, make_text_block(() -> doc.text, p.label)))

"""
    MermaidToSyntaxLabel(; theme = nothing)

The label table of a drawing: the text of a node, a state and a note of a state, the
title of a subgraph, and the text on a link and on a transition. The builder gives each projection the style
of `label_text` with `get_mermaid_style`, from `theme`, a `MermaidTheme` scaled or
not, or the default style for `nothing`.
"""
function MermaidToSyntaxLabel(; theme = nothing)
    label = get_mermaid_style(theme, :label_text)
    TypeDispatchingProjection(
        MermaidNode       => MermaidNodeToSyntaxLabel(; label),
        MermaidState      => MermaidStateToSyntaxLabel(; label),
        MermaidLink       => MermaidLinkToSyntaxLabel(; label),
        MermaidTransition => MermaidTransitionToSyntaxLabel(; label),
        MermaidStateNote  => MermaidStateNoteToSyntaxLabel(; label),
        MermaidSubgraph   => MermaidSubgraphToSyntaxLabel(; label),
    )
end

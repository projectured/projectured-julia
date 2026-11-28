# Fragment of `MermaidModule` — the drawing of each kind of diagram, as the rows
# that the natural renderer draws a diagram with: a page draws a Mermaid fence so,
# and so does a tab of a `.mmd` file.

# The width at which the text of a box, of a label and of a title of a flowchart and
# of a state diagram breaks its lines, as the wrapping width of a Mermaid flowchart.
const _MERMAID_LABEL_WIDTH = 200

"""
    make_mermaid_graphics_entries(; measure, appearance) -> Vector{Pair{Type,Any}}

The drawing of each kind of Mermaid diagram, as a row of the natural renderer: a
chain of the stage of the kind and the drawing of its target. A sequence diagram
draws as a sequence chart at the size that it needs, a flowchart and a state
diagram as a graph in a scroll pane, laid out by `LayeredLayout`, with the labels
of `MermaidToSyntaxLabel` broken into lines at 200 pixels, as Mermaid wraps the
text of a node, and a pie chart as a chart. Each stage takes the scaled
theme of its domain from `appearance`.
"""
function make_mermaid_graphics_entries(; measure, appearance)
    widget_theme = get_scaled_theme!(appearance, WidgetTheme)
    theme = get_scaled_theme!(appearance, MermaidTheme)
    label = ChainingProjection(RecursiveProjection(MermaidToSyntaxLabel(; theme)),
                               RecursiveProjection(make_syntax_to_text_projection(; appearance)),
                               WordWrapping(; max_width = _MERMAID_LABEL_WIDTH, measure),
                               TextToGraphics(; measure))
    graph = NestingProjection(make_scrolling_graph_projection(
                                  GraphToGraphics(LayeredLayout();
                                                  theme = get_scaled_theme!(appearance, GraphTheme));
                                  measure, widget_theme);
                              recursion = label)
    Pair{Type,Any}[
        MermaidSequenceDiagram => ChainingProjection(MermaidSequenceDiagramToSequenceChart(;
                                                         arrow_color = get_mermaid_style(theme, :arrow_color)),
            make_sequence_chart_projection(; measure, widget_theme, width = nothing, height = nothing,
                                           theme = get_scaled_theme!(appearance, SequenceChartTheme))),
        MermaidFlowchart => ChainingProjection(MermaidFlowchartToGraph(), graph),
        MermaidStateDiagram => ChainingProjection(MermaidStateDiagramToGraph(), graph),
        MermaidPieChart => ChainingProjection(MermaidPieChartToChart(),
            make_chart_projection(; measure, widget_theme, theme = get_scaled_theme!(appearance, ChartTheme))),
    ]
end

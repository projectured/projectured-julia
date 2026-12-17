"""
    MermaidModule

Mermaid diagrams: sequence diagrams, flowcharts, state diagrams and pie charts, read
from the text of a `.mmd` file or of a `mermaid` fence and written back as text.

Eleven fragments share the namespace:

- [`MermaidDocument.jl`](MermaidDocument.jl) — `MermaidDocument`, the four kinds of
  diagram and the statements that each kind holds.
- [`MermaidParser.jl`](MermaidParser.jl) — `parse_mermaid`, which reads the kind on
  the first line and one statement on each other line.
- [`MermaidTheme.jl`](MermaidTheme.jl) — the fonts and the colors of the text form.
- [`MermaidToSyntax.jl`](MermaidToSyntax.jl) — the text form, one rule for each
  document type.
- [`MermaidFile.jl`](MermaidFile.jl) — `MermaidFileFormat`, the format of a `.mmd`
  file, and `MermaidFile`, its file.
- [`MermaidStatementPath.jl`](MermaidStatementPath.jl) — the path of a statement,
  which the IO map of a drawing keeps for each part that it draws.
- [`MermaidToSyntaxLabel.jl`](MermaidToSyntaxLabel.jl) — the labels of the boxes,
  the notes and the links of a drawing.
- [`MermaidSequenceDiagramToSequenceChart.jl`](MermaidSequenceDiagramToSequenceChart.jl),
  [`MermaidFlowchartToGraph.jl`](MermaidFlowchartToGraph.jl),
  [`MermaidStateDiagramToGraph.jl`](MermaidStateDiagramToGraph.jl) and
  [`MermaidPieChartToChart.jl`](MermaidPieChartToChart.jl) — the drawing of each
  kind, as a document of the sequence chart, the graph or the chart.
- [`MermaidGraphicsEntries.jl`](MermaidGraphicsEntries.jl) — the rows of the natural
  renderer that draw each kind.

The slice depends on the sequence chart, the graph and the chart, which draw the
diagrams. The module gives the rows that draw them.
"""
module MermaidModule

using ..ChartModule
using ..GraphModule
using ..ImmutableModule
using ..SequenceChartModule

# Imported to extend: this module adds a method to each of these.
import ..ProjectionModule: print_document, map_reference_forward, map_reference_backward
import ..SerializationModule: make_document_seed, get_file_format_extensions, get_file_format_languages,
                              get_file_format_domain, parse_document_string
import ..NaturalModule: make_syntax_projection, find_natural_file_format, make_natural_graphics_rows
import ..DisplayModule: make_workload_file

using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..IoMapModule
using ..NaturalModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..SerializationModule
using ..StyleModule
using ..SyntaxModule
using ..TextModule
using ..WidgetModule

export MermaidDocument
export parse_mermaid
export MermaidTheme, ScaledMermaidTheme
export MermaidToSyntax
export MermaidFileFormat, MermaidFile
export MermaidToSyntaxLabel
export MermaidSequenceDiagramToSequenceChartIoMap
export MermaidFlowchartToGraph, MermaidDiagramToGraphIoMap
export MermaidStateDiagramToGraph
export MermaidPieChartToChart, MermaidPieChartToChartIoMap
export make_mermaid_graphics_entries


include("MermaidDocument.jl")
include("MermaidParser.jl")
include("MermaidTheme.jl")
include("MermaidToSyntax.jl")
include("MermaidFile.jl")
include("MermaidStatementPath.jl")
include("MermaidToSyntaxLabel.jl")
include("MermaidSequenceDiagramToSequenceChart.jl")
include("MermaidFlowchartToGraph.jl")
include("MermaidStateDiagramToGraph.jl")
include("MermaidPieChartToChart.jl")
include("MermaidGraphicsEntries.jl")

# The rows that draw a diagram, in a tab and on a rendered page.
make_natural_graphics_rows(::Val{:mermaid}; measure, appearance) =
    make_mermaid_graphics_entries(; measure, appearance)

# The file that a workload of the window opens (`run_file_workload`).
make_workload_file(::Type{MermaidFile}) =
    (; name = "a.mmd", text = "sequenceDiagram\n    Alice->>Bob: hello\n", shown = r"Alice")

end # module

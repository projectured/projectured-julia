"""
    MermaidModule

Mermaid diagrams: sequence diagrams, flowcharts, state diagrams and pie charts, read
from the text of a `.mmd` file or of a `mermaid` fence and written back as text.

Five fragments share the namespace:

- [`MermaidDocument.jl`](MermaidDocument.jl) — `MermaidDocument`, the four kinds of
  diagram and the statements that each kind holds.
- [`MermaidParser.jl`](MermaidParser.jl) — `parse_mermaid`, which reads the kind on
  the first line and one statement on each other line.
- [`MermaidTheme.jl`](MermaidTheme.jl) — the fonts and the colors of the text form.
- [`MermaidToSyntax.jl`](MermaidToSyntax.jl) — the text form, one rule for each
  document type.
- [`MermaidFile.jl`](MermaidFile.jl) — `MermaidFileFormat`, the format of a `.mmd`
  file, and `MermaidFile`, its file.

The slice depends on the sequence chart, the graph and the chart, which draw the
diagrams.
"""
module MermaidModule

using ..KernelModule
using ..PlatformModule

# Imported to extend: this module adds a method to each of these.
import ..SerializationModule: make_document_seed, get_file_format_extensions, get_file_format_domain,
                              parse_document_string
import ..NaturalModule: make_syntax_projection, find_natural_file_format

export MermaidDocument
export parse_mermaid
export MermaidTheme, ScaledMermaidTheme
export MermaidToSyntax
export MermaidFileFormat, MermaidFile


include("MermaidDocument.jl")
include("MermaidParser.jl")
include("MermaidTheme.jl")
include("MermaidToSyntax.jl")
include("MermaidFile.jl")

end # module

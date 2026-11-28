# Fragment of `MermaidModule` — `MermaidFile`, the `.mmd` (and `.mermaid`) file on
# disk, and `MermaidFileFormat`, its format.
#
# The string of a file is the text form of its diagram, which `MermaidToSyntax`
# prints, so the format declares no string of its own. A diagram holds no
# reference to another file.

"""
    MermaidFileFormat()

The format of a `.mmd` or `.mermaid` file: its string is the text of one Mermaid
diagram, and its file is a `MermaidFile`. A new file takes `.mmd`. A fence of a
Markdown page names the format `mermaid` or `mmd`, and a save writes `mermaid`.
"""
struct MermaidFileFormat <: FileFormat end

get_file_format_extensions(::MermaidFileFormat) = (".mmd", ".mermaid")
# A fence names the format `mermaid`, as GitHub reads it, or by its extension.
get_file_format_languages(::MermaidFileFormat) = ("mermaid", "mmd")
get_file_format_domain(::MermaidFileFormat) = MermaidDocument
parse_document_string(::MermaidFileFormat, string::AbstractString) = parse_mermaid(string)
find_natural_file_format(::MermaidDocument) = MermaidFileFormat()
# A new file starts as a sequence diagram with no statement, the kind of most
# measured diagrams.
make_document_seed(::Type{MermaidDocument}) = MermaidSequenceDiagram()

"""
    MermaidFile(filename, content)

A file of [`MermaidFileFormat`](@ref), whose `content` is a `MermaidDocument`.
"""
const MermaidFile = File{MermaidFileFormat}

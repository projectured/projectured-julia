"""
    ProjecturedMarkdownExample

The Markdown tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedMarkdownExample

import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedMarkdown
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/markdown/MarkdownDocumentExample.jl")
include("../../../example/domain/markdown/MarkdownProjectionExample.jl")

export make_markdown_text_document_example, make_markdown_code_document_example, make_markdown_thematic_break_document_example
export make_markdown_insertion_document_example, make_markdown_heading_document_example, make_markdown_paragraph_document_example
export make_markdown_list_document_example, make_markdown_emphasis_document_example, make_markdown_link_document_example
export make_markdown_strong_document_example, make_markdown_code_block_document_example
export make_markdown_fenced_document_example, make_markdown_image_document_example
export make_markdown_list_item_document_example, make_markdown_quote_document_example, make_markdown_root_document_example
export make_markdown_table_row_document_example, make_markdown_table_document_example
export make_markdown_document_example, make_markdown_projection_example, make_markdown_rendered_projection_example

end # module ProjecturedMarkdownExample

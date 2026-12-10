"""
    ProjecturedBookExample

The Book tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedBookExample

import ProjecturedBook
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/book/BookDocumentExample.jl")
include("../../../example/domain/book/BookProjectionExample.jl")

export make_book_paragraph_document_example, make_book_picture_document_example, make_book_insertion_document_example
export make_book_chapter_document_example, make_book_list_document_example, make_book_book_document_example
export make_book_document_example, make_book_projection_example

end # module ProjecturedBookExample

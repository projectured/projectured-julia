"""
    BookModule

Book documents: structured prose in books, chapters, paragraphs, lists and pictures.

The domain includes:
- **Structure**: `BookBook`, `BookChapter`
- **Content**: `BookParagraph`, `BookList`, `BookPicture`
- **Utility types**: `BookInsertion` for cursor positioning
"""
module BookModule

# Imported to extend: this module adds a method to each of these.
import ..ProjectionModule: print_document, map_operation_backward, map_reference_forward, map_reference_backward
import ..DisplayModule: make_workload_file
import ..SerializationModule: splice_named_file!
import ..DocumentModule: get_view_state_fields
import ..DomainModule: acquire_document!, release_document!
import ..NaturalModule: make_natural_syntax_rows

using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..FileFormatModule
using ..GraphicsModule
using ..IoMapModule
using ..LinkModule
using ..PrimitiveModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..SerializationModule
using ..StyleModule
using ..SyntaxModule
using ..TextModule

export BookDocument
export BookTheme, ScaledBookTheme
export BookInsertionToSyntaxLeaf, BookBookToSyntaxNode, BookChapterToSyntaxNode, BookParagraphToSyntaxLeaf,
       BookListToSyntaxNode, BookPictureToSyntaxLeaf, BookToSyntax
export BookInsertion, BookBook, BookChapter, BookParagraph, BookList, BookPicture


include("BookDocument.jl")
include("BookTheme.jl")
include("BookToSyntax.jl")

# The file that a workload of the window opens (`run_file_workload`).
function make_workload_file(::Type{BookDocument})
    paragraph = BookParagraph(TextBlock(TextLine(TextString("Alice writes a book.",
                                                            StyleFont("Ubuntu Mono", 20), color_default))))
    (; name = "a.pred", text = print_pred_text(BookChapter("Introduction", "1", [paragraph])),
     shown = r"Introduction")
end

end # module

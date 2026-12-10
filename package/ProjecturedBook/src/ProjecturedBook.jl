"""
    ProjecturedBook

The book domain.

A small structured-prose document — chapters, sections, paragraphs — and its
syntax projection.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedBook

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, IoMapModule, ProjectionModule,
    ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, FileFormatModule,
    GraphicsModule, LinkModule, NaturalModule, PrimitiveModule, ProjectionAlgebraModule,
    SerializationModule, StyleModule, SyntaxModule, TextModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/book/BookModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedBook`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .BookModule
export ABookBook, ABookChapter, ABookInsertion, ABookList, ABookParagraph, ABookPicture,
       ABookTheme, ACBookBook, ACBookChapter, ACBookInsertion, ACBookList, ACBookParagraph,
       ACBookPicture, ACBookTheme, BookBook, BookBookToSyntaxNode, BookChapter,
       BookChapterToSyntaxNode, BookDocument, BookInsertion, BookInsertionToSyntaxLeaf,
       BookList, BookListToSyntaxNode, BookParagraph, BookParagraphToSyntaxLeaf,
       BookPicture, BookPictureToSyntaxLeaf, BookTheme, BookToSyntax, DCBookBook,
       DCBookChapter, DCBookInsertion, DCBookList, DCBookParagraph, DCBookPicture,
       DCBookTheme, ICBookBook, ICBookChapter, ICBookInsertion, ICBookList, ICBookParagraph,
       ICBookPicture, ICBookTheme, MBookBook, MBookChapter, MBookInsertion, MBookList,
       MBookParagraph, MBookPicture, MBookTheme, MCBookBook, MCBookChapter, MCBookInsertion,
       MCBookList, MCBookParagraph, MCBookPicture, MCBookTheme, RCBookBook, RCBookChapter,
       RCBookInsertion, RCBookList, RCBookParagraph, RCBookPicture, RCBookTheme,
       ScaledBookTheme, get_book_style

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(BookModule)
    run_file_workload(BookModule.BookDocument)
end

end # module ProjecturedBook

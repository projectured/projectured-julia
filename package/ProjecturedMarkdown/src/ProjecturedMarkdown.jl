"""
    ProjecturedMarkdown

The Markdown source domain.

The block and inline documents, the text parser, the syntax projection, the
file wrapper, and the layout projection that renders a page as a stack of
blocks rather than as one syntax tree.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedMarkdown

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, FaultModule, GestureBindingModule,
    GestureModule, ImmutableModule, IoMapModule, OperationModule, ProjectionModule, ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, FileFormatModule,
    LayoutModule, LinkModule, NaturalModule, NavigatorModule, PrimitiveModule,
    ProjectionAlgebraModule, SerializationModule, StyleModule, SyntaxModule, TextModule,
    TooltipModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/markdown/MarkdownModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedMarkdown`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .MarkdownModule
export ACMarkdownCode, ACMarkdownCodeBlock, ACMarkdownEmphasis, ACMarkdownFencedDocument,
       ACMarkdownHeading, ACMarkdownHeadingView, ACMarkdownImage, ACMarkdownInsertion,
       ACMarkdownLink, ACMarkdownList, ACMarkdownListItem, ACMarkdownParagraph,
       ACMarkdownParagraphView, ACMarkdownQuote, ACMarkdownRoot, ACMarkdownRootView,
       ACMarkdownStrong, ACMarkdownTable, ACMarkdownTableRow, ACMarkdownText,
       ACMarkdownTextView, ACMarkdownThematicBreak, ACMarkdownTheme, AMarkdownCode,
       AMarkdownCodeBlock, AMarkdownEmphasis, AMarkdownFencedDocument, AMarkdownHeading,
       AMarkdownHeadingView, AMarkdownImage, AMarkdownInsertion, AMarkdownLink,
       AMarkdownList, AMarkdownListItem, AMarkdownParagraph, AMarkdownParagraphView,
       AMarkdownQuote, AMarkdownRoot, AMarkdownRootView, AMarkdownStrong, AMarkdownTable,
       AMarkdownTableRow, AMarkdownText, AMarkdownTextView, AMarkdownThematicBreak,
       AMarkdownTheme, DCMarkdownCode, DCMarkdownCodeBlock, DCMarkdownEmphasis,
       DCMarkdownFencedDocument, DCMarkdownHeading, DCMarkdownHeadingView, DCMarkdownImage,
       DCMarkdownInsertion, DCMarkdownLink, DCMarkdownList, DCMarkdownListItem,
       DCMarkdownParagraph, DCMarkdownParagraphView, DCMarkdownQuote, DCMarkdownRoot,
       DCMarkdownRootView, DCMarkdownStrong, DCMarkdownTable, DCMarkdownTableRow,
       DCMarkdownText, DCMarkdownTextView, DCMarkdownThematicBreak, DCMarkdownTheme,
       ICMarkdownCode, ICMarkdownCodeBlock, ICMarkdownEmphasis, ICMarkdownFencedDocument,
       ICMarkdownHeading, ICMarkdownHeadingView, ICMarkdownImage, ICMarkdownInsertion,
       ICMarkdownLink, ICMarkdownList, ICMarkdownListItem, ICMarkdownParagraph,
       ICMarkdownParagraphView, ICMarkdownQuote, ICMarkdownRoot, ICMarkdownRootView,
       ICMarkdownStrong, ICMarkdownTable, ICMarkdownTableRow, ICMarkdownText,
       ICMarkdownTextView, ICMarkdownThematicBreak, ICMarkdownTheme, MCMarkdownCode,
       MCMarkdownCodeBlock, MCMarkdownEmphasis, MCMarkdownFencedDocument, MCMarkdownHeading,
       MCMarkdownHeadingView, MCMarkdownImage, MCMarkdownInsertion, MCMarkdownLink,
       MCMarkdownList, MCMarkdownListItem, MCMarkdownParagraph, MCMarkdownParagraphView,
       MCMarkdownQuote, MCMarkdownRoot, MCMarkdownRootView, MCMarkdownStrong,
       MCMarkdownTable, MCMarkdownTableRow, MCMarkdownText, MCMarkdownTextView,
       MCMarkdownThematicBreak, MCMarkdownTheme, MMarkdownCode, MMarkdownCodeBlock,
       MMarkdownEmphasis, MMarkdownFencedDocument, MMarkdownHeading, MMarkdownHeadingView,
       MMarkdownImage, MMarkdownInsertion, MMarkdownLink, MMarkdownList, MMarkdownListItem,
       MMarkdownParagraph, MMarkdownParagraphView, MMarkdownQuote, MMarkdownRoot,
       MMarkdownRootView, MMarkdownStrong, MMarkdownTable, MMarkdownTableRow, MMarkdownText,
       MMarkdownTextView, MMarkdownThematicBreak, MMarkdownTheme, MarkdownCode,
       MarkdownCodeBlock, MarkdownCodeBlockToSyntaxNode, MarkdownCodeToSyntaxLeaf,
       MarkdownDocument, MarkdownEmphasis, MarkdownEmphasisToStyledNode,
       MarkdownEmphasisToSyntaxNode, MarkdownFencedDocument,
       MarkdownFencedDocumentToSyntaxNode, MarkdownFile, MarkdownFileFormat,
       MarkdownHeading, MarkdownHeadingToStyledNode, MarkdownHeadingToSyntaxNode,
       MarkdownHeadingView, MarkdownImage, MarkdownImageToStyledNode,
       MarkdownImageToSyntaxNode, MarkdownInsertion, MarkdownInsertionToSyntaxLeaf,
       MarkdownLink, MarkdownLinkToStyledNode, MarkdownLinkToSyntaxNode, MarkdownList,
       MarkdownListItem, MarkdownListItemToSyntaxNode, MarkdownListToStyledNode,
       MarkdownListToSyntaxNode, MarkdownParagraph, MarkdownParagraphToSyntaxNode,
       MarkdownParagraphView, MarkdownQuote, MarkdownQuoteToSyntaxNode, MarkdownRoot,
       MarkdownRootToSyntaxNode, MarkdownRootToVerticalLayout, MarkdownRootView,
       MarkdownStrong, MarkdownStrongToStyledNode, MarkdownStrongToSyntaxNode,
       MarkdownStyledInline, MarkdownStyledTextToSyntaxLeaf, MarkdownTable,
       MarkdownTableRow, MarkdownTableRowToSyntaxNode, MarkdownTableToSyntaxNode,
       MarkdownText, MarkdownTextToSyntaxLeaf, MarkdownTextView, MarkdownThematicBreak,
       MarkdownThematicBreakToSyntaxLeaf, MarkdownTheme, MarkdownToSyntax, MarkdownView,
       PRED_REF_LANGUAGE, RCMarkdownCode, RCMarkdownCodeBlock, RCMarkdownEmphasis,
       RCMarkdownFencedDocument, RCMarkdownHeading, RCMarkdownHeadingView, RCMarkdownImage,
       RCMarkdownInsertion, RCMarkdownLink, RCMarkdownList, RCMarkdownListItem,
       RCMarkdownParagraph, RCMarkdownParagraphView, RCMarkdownQuote, RCMarkdownRoot,
       RCMarkdownRootView, RCMarkdownStrong, RCMarkdownTable, RCMarkdownTableRow,
       RCMarkdownText, RCMarkdownTextView, RCMarkdownThematicBreak, RCMarkdownTheme,
       ScaledMarkdownTheme, compute_markdown_heading_slug, get_markdown_section,
       get_markdown_style, parse_markdown, parse_markdown_file, set_cell_computation!

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(MarkdownModule)
    run_file_workload(MarkdownModule.MarkdownFile)
end

end # module ProjecturedMarkdown

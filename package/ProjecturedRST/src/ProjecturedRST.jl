"""
    ProjecturedRST

The reStructuredText source domain.

The section and directive documents, the text parser, the syntax projection,
the file wrapper, and the layout projection that renders a page as a stack of
blocks. An RST section owns its blocks, so the layout takes two rules where
markdown takes one.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedRST

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, GestureBindingModule, GestureModule,
    ImmutableModule, IntentModule, IoMapModule, OperationModule, ProjectionModule, ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, FileFormatModule,
    LayoutModule, LinkModule, NaturalModule, NavigatorModule, PrimitiveModule,
    ProjectionAlgebraModule, SerializationModule, StyleModule, SyntaxModule, TextModule,
    TooltipModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/rst/RstModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedRST`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .RstModule
export ACRstAdmonition, ACRstAudio, ACRstBlockQuote, ACRstBulletList, ACRstCodeBlock,
       ACRstComment, ACRstDefinitionItem, ACRstDefinitionList, ACRstDirective,
       ACRstDirectiveOption, ACRstEmphasis, ACRstEnumeratedList, ACRstField, ACRstFieldList,
       ACRstFigure, ACRstFootnote, ACRstFootnoteReference, ACRstGridTable, ACRstImage,
       ACRstInsertion, ACRstLineBlock, ACRstListItem, ACRstLiteral, ACRstLiteralBlock,
       ACRstLiteralInclude, ACRstMathBlock, ACRstParagraph, ACRstRawBlock, ACRstReference,
       ACRstRole, ACRstRoleDefinition, ACRstRoot, ACRstSection, ACRstStrong,
       ACRstSubstitutionDefinition, ACRstSubstitutionReference, ACRstTableCell,
       ACRstTableRow, ACRstTarget, ACRstText, ACRstTheme, ACRstToctree, ACRstTransition,
       ACRstVideo, ARstAdmonition, ARstAudio, ARstBlockQuote, ARstBulletList, ARstCodeBlock,
       ARstComment, ARstDefinitionItem, ARstDefinitionList, ARstDirective,
       ARstDirectiveOption, ARstEmphasis, ARstEnumeratedList, ARstField, ARstFieldList,
       ARstFigure, ARstFootnote, ARstFootnoteReference, ARstGridTable, ARstImage,
       ARstInsertion, ARstLineBlock, ARstListItem, ARstLiteral, ARstLiteralBlock,
       ARstLiteralInclude, ARstMathBlock, ARstParagraph, ARstRawBlock, ARstReference,
       ARstRole, ARstRoleDefinition, ARstRoot, ARstSection, ARstStrong,
       ARstSubstitutionDefinition, ARstSubstitutionReference, ARstTableCell, ARstTableRow,
       ARstTarget, ARstText, ARstTheme, ARstToctree, ARstTransition, ARstVideo,
       DCRstAdmonition, DCRstAudio, DCRstBlockQuote, DCRstBulletList, DCRstCodeBlock,
       DCRstComment, DCRstDefinitionItem, DCRstDefinitionList, DCRstDirective,
       DCRstDirectiveOption, DCRstEmphasis, DCRstEnumeratedList, DCRstField, DCRstFieldList,
       DCRstFigure, DCRstFootnote, DCRstFootnoteReference, DCRstGridTable, DCRstImage,
       DCRstInsertion, DCRstLineBlock, DCRstListItem, DCRstLiteral, DCRstLiteralBlock,
       DCRstLiteralInclude, DCRstMathBlock, DCRstParagraph, DCRstRawBlock, DCRstReference,
       DCRstRole, DCRstRoleDefinition, DCRstRoot, DCRstSection, DCRstStrong,
       DCRstSubstitutionDefinition, DCRstSubstitutionReference, DCRstTableCell,
       DCRstTableRow, DCRstTarget, DCRstText, DCRstTheme, DCRstToctree, DCRstTransition,
       DCRstVideo, ICRstAdmonition, ICRstAudio, ICRstBlockQuote, ICRstBulletList,
       ICRstCodeBlock, ICRstComment, ICRstDefinitionItem, ICRstDefinitionList,
       ICRstDirective, ICRstDirectiveOption, ICRstEmphasis, ICRstEnumeratedList, ICRstField,
       ICRstFieldList, ICRstFigure, ICRstFootnote, ICRstFootnoteReference, ICRstGridTable,
       ICRstImage, ICRstInsertion, ICRstLineBlock, ICRstListItem, ICRstLiteral,
       ICRstLiteralBlock, ICRstLiteralInclude, ICRstMathBlock, ICRstParagraph,
       ICRstRawBlock, ICRstReference, ICRstRole, ICRstRoleDefinition, ICRstRoot,
       ICRstSection, ICRstStrong, ICRstSubstitutionDefinition, ICRstSubstitutionReference,
       ICRstTableCell, ICRstTableRow, ICRstTarget, ICRstText, ICRstTheme, ICRstToctree,
       ICRstTransition, ICRstVideo, MCRstAdmonition, MCRstAudio, MCRstBlockQuote,
       MCRstBulletList, MCRstCodeBlock, MCRstComment, MCRstDefinitionItem,
       MCRstDefinitionList, MCRstDirective, MCRstDirectiveOption, MCRstEmphasis,
       MCRstEnumeratedList, MCRstField, MCRstFieldList, MCRstFigure, MCRstFootnote,
       MCRstFootnoteReference, MCRstGridTable, MCRstImage, MCRstInsertion, MCRstLineBlock,
       MCRstListItem, MCRstLiteral, MCRstLiteralBlock, MCRstLiteralInclude, MCRstMathBlock,
       MCRstParagraph, MCRstRawBlock, MCRstReference, MCRstRole, MCRstRoleDefinition,
       MCRstRoot, MCRstSection, MCRstStrong, MCRstSubstitutionDefinition,
       MCRstSubstitutionReference, MCRstTableCell, MCRstTableRow, MCRstTarget, MCRstText,
       MCRstTheme, MCRstToctree, MCRstTransition, MCRstVideo, MRstAdmonition, MRstAudio,
       MRstBlockQuote, MRstBulletList, MRstCodeBlock, MRstComment, MRstDefinitionItem,
       MRstDefinitionList, MRstDirective, MRstDirectiveOption, MRstEmphasis,
       MRstEnumeratedList, MRstField, MRstFieldList, MRstFigure, MRstFootnote,
       MRstFootnoteReference, MRstGridTable, MRstImage, MRstInsertion, MRstLineBlock,
       MRstListItem, MRstLiteral, MRstLiteralBlock, MRstLiteralInclude, MRstMathBlock,
       MRstParagraph, MRstRawBlock, MRstReference, MRstRole, MRstRoleDefinition, MRstRoot,
       MRstSection, MRstStrong, MRstSubstitutionDefinition, MRstSubstitutionReference,
       MRstTableCell, MRstTableRow, MRstTarget, MRstText, MRstTheme, MRstToctree,
       MRstTransition, MRstVideo, PRED_REF_DIRECTIVE, RCRstAdmonition, RCRstAudio,
       RCRstBlockQuote, RCRstBulletList, RCRstCodeBlock, RCRstComment, RCRstDefinitionItem,
       RCRstDefinitionList, RCRstDirective, RCRstDirectiveOption, RCRstEmphasis,
       RCRstEnumeratedList, RCRstField, RCRstFieldList, RCRstFigure, RCRstFootnote,
       RCRstFootnoteReference, RCRstGridTable, RCRstImage, RCRstInsertion, RCRstLineBlock,
       RCRstListItem, RCRstLiteral, RCRstLiteralBlock, RCRstLiteralInclude, RCRstMathBlock,
       RCRstParagraph, RCRstRawBlock, RCRstReference, RCRstRole, RCRstRoleDefinition,
       RCRstRoot, RCRstSection, RCRstStrong, RCRstSubstitutionDefinition,
       RCRstSubstitutionReference, RCRstTableCell, RCRstTableRow, RCRstTarget, RCRstText,
       RCRstTheme, RCRstToctree, RCRstTransition, RCRstVideo, RstAdmonition,
       RstAdmonitionToSyntaxNode, RstAudio, RstAudioToSyntaxNode, RstBlockQuote,
       RstBlockQuoteToSyntaxNode, RstBulletList, RstBulletListToSyntaxNode, RstCodeBlock,
       RstCodeBlockToSyntaxNode, RstComment, RstCommentToSyntaxLeaf, RstDefinitionItem,
       RstDefinitionItemToSyntaxNode, RstDefinitionList, RstDefinitionListToSyntaxNode,
       RstDirective, RstDirectiveOption, RstDirectiveOptionToSyntaxNode,
       RstDirectiveToSyntaxNode, RstDocument, RstEmphasis, RstEmphasisToStyledNode,
       RstEmphasisToSyntaxNode, RstEnumeratedList, RstEnumeratedListToStyledNode,
       RstEnumeratedListToSyntaxNode, RstField, RstFieldList, RstFieldListToSyntaxNode,
       RstFieldToSyntaxNode, RstFigure, RstFigureToStyledNode, RstFigureToSyntaxNode,
       RstFile, RstFileFormat, RstFootnote, RstFootnoteReference,
       RstFootnoteReferenceToSyntaxLeaf, RstFootnoteToSyntaxNode, RstGridTable,
       RstGridTableToSyntaxNode, RstImage, RstImageToStyledNode, RstImageToSyntaxNode,
       RstInsertion, RstInsertionToSyntaxLeaf, RstLineBlock, RstLineBlockToSyntaxNode,
       RstListItem, RstListItemToSyntaxNode, RstLiteral, RstLiteralBlock,
       RstLiteralBlockToSyntaxLeaf, RstLiteralInclude, RstLiteralIncludeToStyledLeaf,
       RstLiteralIncludeToSyntaxNode, RstLiteralToSyntaxLeaf, RstMathBlock,
       RstMathBlockToSyntaxLeaf, RstParagraph, RstParagraphToSyntaxNode, RstRawBlock,
       RstRawBlockToSyntaxLeaf, RstReference, RstReferenceToSyntaxNode, RstRole,
       RstRoleDefinition, RstRoleDefinitionToSyntaxNode, RstRoleToStyledLeaf,
       RstRoleToSyntaxNode, RstRoot, RstRootToSyntaxNode, RstRootToVerticalLayout,
       RstSection, RstSectionToStyledNode, RstSectionToSyntaxNode,
       RstSectionToVerticalLayout, RstStrong, RstStrongToStyledNode, RstStrongToSyntaxNode,
       RstStyledInline, RstStyledTextToSyntaxLeaf, RstSubstitutionDefinition,
       RstSubstitutionDefinitionToSyntaxNode, RstSubstitutionReference,
       RstSubstitutionReferenceToSyntaxLeaf, RstTableCell, RstTableCellToSyntaxNode,
       RstTableRow, RstTableRowToSyntaxNode, RstTarget, RstTargetToSyntaxLeaf, RstText,
       RstTextToSyntaxLeaf, RstTheme, RstToSyntax, RstToctree, RstToctreeToSyntaxNode,
       RstTransition, RstTransitionToSyntaxLeaf, RstVideo, RstVideoToSyntaxNode,
       ScaledRstTheme, find_rst_section, get_rst_style, get_rst_title_text, parse_rst,
       parse_rst_file, set_cell_computation!

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(RstModule)
    run_file_workload(RstModule.RstFile)
end

end # module ProjecturedRST

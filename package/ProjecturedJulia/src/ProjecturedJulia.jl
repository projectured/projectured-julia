"""
    ProjecturedJulia

The Julia source domain.

The Julia abstract syntax documents, the parser that reads Julia source into
them, the syntax projection, the file wrapper, and the source hole with its
keyword scaffolds.

Several domains embed Julia expressions — a state machine guard, a process
action, a spreadsheet formula — so they depend on this package.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedJulia

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    ImmutableModule, IoMapModule, OperationModule, ProjectionModule, ReferenceModule, SelectionModule
using ProjecturedPlatform: ArrangementModule, CollectionModule, DisplayModule, DomainModule,
    FileFormatModule, GraphicsModule, NaturalModule, ProjectionAlgebraModule,
    SerializationModule, StyleModule, SyntaxModule, TextModule, TooltipModule, UndoModule,
    WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/julia/JuliaModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedJulia`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .JuliaModule
export ACJuliaAbstractType, ACJuliaAnonymousTypeAnnotation, ACJuliaArray, ACJuliaAssignment,
       ACJuliaBegin, ACJuliaBinaryOperation, ACJuliaBlock, ACJuliaBool, ACJuliaBreak,
       ACJuliaBroadcast, ACJuliaCall, ACJuliaChar, ACJuliaComment, ACJuliaComprehension,
       ACJuliaConst, ACJuliaContinue, ACJuliaCurly, ACJuliaDo, ACJuliaDocstring,
       ACJuliaEmpty, ACJuliaEndOfLineComment, ACJuliaFieldAccess, ACJuliaFloat, ACJuliaFor,
       ACJuliaForIterator, ACJuliaFunction, ACJuliaFunctionDeclaration, ACJuliaIdentifier,
       ACJuliaIf, ACJuliaIndex, ACJuliaInsertion, ACJuliaInteger, ACJuliaInterpolation,
       ACJuliaLambda, ACJuliaLet, ACJuliaMacroCall, ACJuliaMacroLiteral,
       ACJuliaModuleDefinition, ACJuliaMultilineComment, ACJuliaNamedTuple, ACJuliaNothing,
       ACJuliaObject, ACJuliaRange, ACJuliaReturn, ACJuliaSplat, ACJuliaString,
       ACJuliaStringChunk, ACJuliaStringInterpolation, ACJuliaStruct, ACJuliaSubtype,
       ACJuliaSymbol, ACJuliaTernary, ACJuliaTheme, ACJuliaToplevel, ACJuliaTry,
       ACJuliaTuple, ACJuliaTypeAnnotation, ACJuliaUnaryOperation, ACJuliaUsing,
       ACJuliaWhere, ACJuliaWhereParameters, ACJuliaWhile, AJuliaAbstractType,
       AJuliaAnonymousTypeAnnotation, AJuliaArray, AJuliaAssignment, AJuliaBegin,
       AJuliaBinaryOperation, AJuliaBlock, AJuliaBool, AJuliaBreak, AJuliaBroadcast,
       AJuliaCall, AJuliaChar, AJuliaComment, AJuliaComprehension, AJuliaConst,
       AJuliaContinue, AJuliaCurly, AJuliaDo, AJuliaDocstring, AJuliaEmpty,
       AJuliaEndOfLineComment, AJuliaFieldAccess, AJuliaFloat, AJuliaFor, AJuliaForIterator,
       AJuliaFunction, AJuliaFunctionDeclaration, AJuliaIdentifier, AJuliaIf, AJuliaIndex,
       AJuliaInsertion, AJuliaInteger, AJuliaInterpolation, AJuliaLambda, AJuliaLet,
       AJuliaMacroCall, AJuliaMacroLiteral, AJuliaModuleDefinition, AJuliaMultilineComment,
       AJuliaNamedTuple, AJuliaNothing, AJuliaObject, AJuliaRange, AJuliaReturn,
       AJuliaSplat, AJuliaString, AJuliaStringChunk, AJuliaStringInterpolation,
       AJuliaStruct, AJuliaSubtype, AJuliaSymbol, AJuliaTernary, AJuliaTheme,
       AJuliaToplevel, AJuliaTry, AJuliaTuple, AJuliaTypeAnnotation, AJuliaUnaryOperation,
       AJuliaUsing, AJuliaWhere, AJuliaWhereParameters, AJuliaWhile, DCJuliaAbstractType,
       DCJuliaAnonymousTypeAnnotation, DCJuliaArray, DCJuliaAssignment, DCJuliaBegin,
       DCJuliaBinaryOperation, DCJuliaBlock, DCJuliaBool, DCJuliaBreak, DCJuliaBroadcast,
       DCJuliaCall, DCJuliaChar, DCJuliaComment, DCJuliaComprehension, DCJuliaConst,
       DCJuliaContinue, DCJuliaCurly, DCJuliaDo, DCJuliaDocstring, DCJuliaEmpty,
       DCJuliaEndOfLineComment, DCJuliaFieldAccess, DCJuliaFloat, DCJuliaFor,
       DCJuliaForIterator, DCJuliaFunction, DCJuliaFunctionDeclaration, DCJuliaIdentifier,
       DCJuliaIf, DCJuliaIndex, DCJuliaInsertion, DCJuliaInteger, DCJuliaInterpolation,
       DCJuliaLambda, DCJuliaLet, DCJuliaMacroCall, DCJuliaMacroLiteral,
       DCJuliaModuleDefinition, DCJuliaMultilineComment, DCJuliaNamedTuple, DCJuliaNothing,
       DCJuliaObject, DCJuliaRange, DCJuliaReturn, DCJuliaSplat, DCJuliaString,
       DCJuliaStringChunk, DCJuliaStringInterpolation, DCJuliaStruct, DCJuliaSubtype,
       DCJuliaSymbol, DCJuliaTernary, DCJuliaTheme, DCJuliaToplevel, DCJuliaTry,
       DCJuliaTuple, DCJuliaTypeAnnotation, DCJuliaUnaryOperation, DCJuliaUsing,
       DCJuliaWhere, DCJuliaWhereParameters, DCJuliaWhile, ICJuliaAbstractType,
       ICJuliaAnonymousTypeAnnotation, ICJuliaArray, ICJuliaAssignment, ICJuliaBegin,
       ICJuliaBinaryOperation, ICJuliaBlock, ICJuliaBool, ICJuliaBreak, ICJuliaBroadcast,
       ICJuliaCall, ICJuliaChar, ICJuliaComment, ICJuliaComprehension, ICJuliaConst,
       ICJuliaContinue, ICJuliaCurly, ICJuliaDo, ICJuliaDocstring, ICJuliaEmpty,
       ICJuliaEndOfLineComment, ICJuliaFieldAccess, ICJuliaFloat, ICJuliaFor,
       ICJuliaForIterator, ICJuliaFunction, ICJuliaFunctionDeclaration, ICJuliaIdentifier,
       ICJuliaIf, ICJuliaIndex, ICJuliaInsertion, ICJuliaInteger, ICJuliaInterpolation,
       ICJuliaLambda, ICJuliaLet, ICJuliaMacroCall, ICJuliaMacroLiteral,
       ICJuliaModuleDefinition, ICJuliaMultilineComment, ICJuliaNamedTuple, ICJuliaNothing,
       ICJuliaObject, ICJuliaRange, ICJuliaReturn, ICJuliaSplat, ICJuliaString,
       ICJuliaStringChunk, ICJuliaStringInterpolation, ICJuliaStruct, ICJuliaSubtype,
       ICJuliaSymbol, ICJuliaTernary, ICJuliaTheme, ICJuliaToplevel, ICJuliaTry,
       ICJuliaTuple, ICJuliaTypeAnnotation, ICJuliaUnaryOperation, ICJuliaUsing,
       ICJuliaWhere, ICJuliaWhereParameters, ICJuliaWhile, JuliaAbstractType,
       JuliaAbstractTypeToSyntaxNode, JuliaAnonymousTypeAnnotation,
       JuliaAnonymousTypeAnnotationToSyntaxNode, JuliaArray, JuliaArrayToSyntaxNode,
       JuliaAssignment, JuliaAssignmentToSyntaxNode, JuliaBegin, JuliaBeginToSyntaxNode,
       JuliaBinaryOperation, JuliaBinaryOperationToSyntaxNode, JuliaBlock,
       JuliaBlockToSyntaxNode, JuliaBool, JuliaBoolToSyntaxLeaf, JuliaBreak,
       JuliaBreakToSyntaxLeaf, JuliaBroadcast, JuliaBroadcastToSyntaxNode, JuliaCall,
       JuliaCallToSyntaxNode, JuliaChar, JuliaCharToSyntaxLeaf, JuliaComment,
       JuliaCommentToSyntaxLeaf, JuliaComprehension, JuliaComprehensionToSyntaxNode,
       JuliaConst, JuliaConstToSyntaxNode, JuliaContinue, JuliaContinueToSyntaxLeaf,
       JuliaCurly, JuliaCurlyToSyntaxNode, JuliaDo, JuliaDoToSyntaxNode, JuliaDocstring,
       JuliaDocstringToSyntaxNode, JuliaDocument, JuliaEmpty, JuliaEmptyToSyntaxLeaf,
       JuliaEndOfLineComment, JuliaEndOfLineCommentToSyntaxNode, JuliaFieldAccess,
       JuliaFieldAccessToSyntaxNode, JuliaFile, JuliaFileFormat, JuliaFloat,
       JuliaFloatToSyntaxLeaf, JuliaFor, JuliaForIterator, JuliaForIteratorToSyntaxNode,
       JuliaForToSyntaxNode, JuliaFunction, JuliaFunctionDeclaration,
       JuliaFunctionDeclarationToSyntaxNode, JuliaFunctionToSyntaxNode, JuliaIdentifier,
       JuliaIdentifierToSyntaxLeaf, JuliaIf, JuliaIfToSyntaxNode, JuliaIndex,
       JuliaIndexToSyntaxNode, JuliaInsertion, JuliaInsertionToSyntaxLeaf, JuliaInteger,
       JuliaIntegerToSyntaxLeaf, JuliaInterpolation, JuliaInterpolationToSyntaxNode,
       JuliaLambda, JuliaLambdaToSyntaxNode, JuliaLet, JuliaLetToSyntaxNode, JuliaMacroCall,
       JuliaMacroCallToCallFormSyntaxNode, JuliaMacroCallToSyntaxNode, JuliaMacroLiteral,
       JuliaMacroLiteralToSyntaxNode, JuliaModuleDefinition,
       JuliaModuleDefinitionToSyntaxNode, JuliaMultilineComment,
       JuliaMultilineCommentToSyntaxLeaf, JuliaNamedTuple, JuliaNamedTupleToSyntaxNode,
       JuliaNothing, JuliaNothingToSyntaxLeaf, JuliaObject, JuliaObjectToSyntaxLeaf,
       JuliaRange, JuliaRangeToSyntaxNode, JuliaReturn, JuliaReturnToSyntaxNode, JuliaSplat,
       JuliaSplatToSyntaxNode, JuliaString, JuliaStringChunk, JuliaStringChunkToSyntaxLeaf,
       JuliaStringInterpolation, JuliaStringInterpolationToSyntaxNode,
       JuliaStringToSyntaxLeaf, JuliaStruct, JuliaStructToSyntaxNode, JuliaSubtype,
       JuliaSubtypeToSyntaxNode, JuliaSymbol, JuliaSymbolToSyntaxLeaf, JuliaTernary,
       JuliaTernaryToSyntaxNode, JuliaTheme, JuliaToSyntax, JuliaToplevel,
       JuliaToplevelToSyntaxNode, JuliaTry, JuliaTryToSyntaxNode, JuliaTuple,
       JuliaTupleToSyntaxNode, JuliaTypeAnnotation, JuliaTypeAnnotationToSyntaxNode,
       JuliaUnaryOperation, JuliaUnaryOperationToSyntaxNode, JuliaUsing,
       JuliaUsingToSyntaxNode, JuliaWhere, JuliaWhereParameters,
       JuliaWhereParametersToSyntaxNode, JuliaWhereToSyntaxNode, JuliaWhile,
       JuliaWhileToSyntaxNode, MCJuliaAbstractType, MCJuliaAnonymousTypeAnnotation,
       MCJuliaArray, MCJuliaAssignment, MCJuliaBegin, MCJuliaBinaryOperation, MCJuliaBlock,
       MCJuliaBool, MCJuliaBreak, MCJuliaBroadcast, MCJuliaCall, MCJuliaChar,
       MCJuliaComment, MCJuliaComprehension, MCJuliaConst, MCJuliaContinue, MCJuliaCurly,
       MCJuliaDo, MCJuliaDocstring, MCJuliaEmpty, MCJuliaEndOfLineComment,
       MCJuliaFieldAccess, MCJuliaFloat, MCJuliaFor, MCJuliaForIterator, MCJuliaFunction,
       MCJuliaFunctionDeclaration, MCJuliaIdentifier, MCJuliaIf, MCJuliaIndex,
       MCJuliaInsertion, MCJuliaInteger, MCJuliaInterpolation, MCJuliaLambda, MCJuliaLet,
       MCJuliaMacroCall, MCJuliaMacroLiteral, MCJuliaModuleDefinition,
       MCJuliaMultilineComment, MCJuliaNamedTuple, MCJuliaNothing, MCJuliaObject,
       MCJuliaRange, MCJuliaReturn, MCJuliaSplat, MCJuliaString, MCJuliaStringChunk,
       MCJuliaStringInterpolation, MCJuliaStruct, MCJuliaSubtype, MCJuliaSymbol,
       MCJuliaTernary, MCJuliaTheme, MCJuliaToplevel, MCJuliaTry, MCJuliaTuple,
       MCJuliaTypeAnnotation, MCJuliaUnaryOperation, MCJuliaUsing, MCJuliaWhere,
       MCJuliaWhereParameters, MCJuliaWhile, MJuliaAbstractType,
       MJuliaAnonymousTypeAnnotation, MJuliaArray, MJuliaAssignment, MJuliaBegin,
       MJuliaBinaryOperation, MJuliaBlock, MJuliaBool, MJuliaBreak, MJuliaBroadcast,
       MJuliaCall, MJuliaChar, MJuliaComment, MJuliaComprehension, MJuliaConst,
       MJuliaContinue, MJuliaCurly, MJuliaDo, MJuliaDocstring, MJuliaEmpty,
       MJuliaEndOfLineComment, MJuliaFieldAccess, MJuliaFloat, MJuliaFor, MJuliaForIterator,
       MJuliaFunction, MJuliaFunctionDeclaration, MJuliaIdentifier, MJuliaIf, MJuliaIndex,
       MJuliaInsertion, MJuliaInteger, MJuliaInterpolation, MJuliaLambda, MJuliaLet,
       MJuliaMacroCall, MJuliaMacroLiteral, MJuliaModuleDefinition, MJuliaMultilineComment,
       MJuliaNamedTuple, MJuliaNothing, MJuliaObject, MJuliaRange, MJuliaReturn,
       MJuliaSplat, MJuliaString, MJuliaStringChunk, MJuliaStringInterpolation,
       MJuliaStruct, MJuliaSubtype, MJuliaSymbol, MJuliaTernary, MJuliaTheme,
       MJuliaToplevel, MJuliaTry, MJuliaTuple, MJuliaTypeAnnotation, MJuliaUnaryOperation,
       MJuliaUsing, MJuliaWhere, MJuliaWhereParameters, MJuliaWhile, PRED_REF_FUNCTION_NAME,
       RCJuliaAbstractType, RCJuliaAnonymousTypeAnnotation, RCJuliaArray, RCJuliaAssignment,
       RCJuliaBegin, RCJuliaBinaryOperation, RCJuliaBlock, RCJuliaBool, RCJuliaBreak,
       RCJuliaBroadcast, RCJuliaCall, RCJuliaChar, RCJuliaComment, RCJuliaComprehension,
       RCJuliaConst, RCJuliaContinue, RCJuliaCurly, RCJuliaDo, RCJuliaDocstring,
       RCJuliaEmpty, RCJuliaEndOfLineComment, RCJuliaFieldAccess, RCJuliaFloat, RCJuliaFor,
       RCJuliaForIterator, RCJuliaFunction, RCJuliaFunctionDeclaration, RCJuliaIdentifier,
       RCJuliaIf, RCJuliaIndex, RCJuliaInsertion, RCJuliaInteger, RCJuliaInterpolation,
       RCJuliaLambda, RCJuliaLet, RCJuliaMacroCall, RCJuliaMacroLiteral,
       RCJuliaModuleDefinition, RCJuliaMultilineComment, RCJuliaNamedTuple, RCJuliaNothing,
       RCJuliaObject, RCJuliaRange, RCJuliaReturn, RCJuliaSplat, RCJuliaString,
       RCJuliaStringChunk, RCJuliaStringInterpolation, RCJuliaStruct, RCJuliaSubtype,
       RCJuliaSymbol, RCJuliaTernary, RCJuliaTheme, RCJuliaToplevel, RCJuliaTry,
       RCJuliaTuple, RCJuliaTypeAnnotation, RCJuliaUnaryOperation, RCJuliaUsing,
       RCJuliaWhere, RCJuliaWhereParameters, RCJuliaWhile, ScaledJuliaTheme,
       _julia_operator_string, compute_julia_signature, find_julia_definition,
       get_julia_completion, get_julia_definition_name,
       get_julia_expression_without_comments, get_julia_style, make_julia_expression,
       make_julia_file_code_projection, make_julia_scaffold, parse_julia, parse_julia_file

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(JuliaModule)
    run_file_workload(JuliaModule.JuliaFile)
end

end # module ProjecturedJulia

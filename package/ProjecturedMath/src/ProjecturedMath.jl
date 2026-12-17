"""
    ProjecturedMath

The mathematical notation domain.

The formula documents and their two printers: a linear one through syntax, and
a two-dimensional typesetter that places real boxes and draws them directly.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedMath

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, CellStructModule, DocumentModule, EventModule,
    GestureBindingModule, GestureModule, ImmutableModule, IntentModule, IoMapModule, OperationModule,
    ProjectionModule, ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, GraphicsModule, NaturalModule,
    PrimitiveModule, ProjectionAlgebraModule, SerializationModule, StyleModule,
    SyntaxModule, TextModule, TooltipModule, WidgetModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/math/MathModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedMath`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .MathModule
export ACMathAccent, ACMathAssignment, ACMathBigOperator, ACMathBinaryOperation, ACMathCase,
       ACMathCases, ACMathDerivative, ACMathDifferential, ACMathFraction, ACMathFunction,
       ACMathInsertion, ACMathMatrix, ACMathParenthesized, ACMathRadical, ACMathRow,
       ACMathScript, ACMathSpace, ACMathSymbol, ACMathText, ACMathTheme,
       ACMathUnaryOperation, ACMathVariable, AMathAccent, AMathAssignment, AMathBigOperator,
       AMathBinaryOperation, AMathCase, AMathCases, AMathDerivative, AMathDifferential,
       AMathFraction, AMathFunction, AMathInsertion, AMathMatrix, AMathParenthesized,
       AMathRadical, AMathRow, AMathScript, AMathSpace, AMathSymbol, AMathText, AMathTheme,
       AMathUnaryOperation, AMathVariable, DCMathAccent, DCMathAssignment,
       DCMathBigOperator, DCMathBinaryOperation, DCMathCase, DCMathCases, DCMathDerivative,
       DCMathDifferential, DCMathFraction, DCMathFunction, DCMathInsertion, DCMathMatrix,
       DCMathParenthesized, DCMathRadical, DCMathRow, DCMathScript, DCMathSpace,
       DCMathSymbol, DCMathText, DCMathTheme, DCMathUnaryOperation, DCMathVariable,
       ICMathAccent, ICMathAssignment, ICMathBigOperator, ICMathBinaryOperation, ICMathCase,
       ICMathCases, ICMathDerivative, ICMathDifferential, ICMathFraction, ICMathFunction,
       ICMathInsertion, ICMathMatrix, ICMathParenthesized, ICMathRadical, ICMathRow,
       ICMathScript, ICMathSpace, ICMathSymbol, ICMathText, ICMathTheme,
       ICMathUnaryOperation, ICMathVariable, MCMathAccent, MCMathAssignment,
       MCMathBigOperator, MCMathBinaryOperation, MCMathCase, MCMathCases, MCMathDerivative,
       MCMathDifferential, MCMathFraction, MCMathFunction, MCMathInsertion, MCMathMatrix,
       MCMathParenthesized, MCMathRadical, MCMathRow, MCMathScript, MCMathSpace,
       MCMathSymbol, MCMathText, MCMathTheme, MCMathUnaryOperation, MCMathVariable,
       MMathAccent, MMathAssignment, MMathBigOperator, MMathBinaryOperation, MMathCase,
       MMathCases, MMathDerivative, MMathDifferential, MMathFraction, MMathFunction,
       MMathInsertion, MMathMatrix, MMathParenthesized, MMathRadical, MMathRow, MMathScript,
       MMathSpace, MMathSymbol, MMathText, MMathTheme, MMathUnaryOperation, MMathVariable,
       MathAccent, MathAccentToGraphics, MathAccentToSyntaxNode, MathAssignment,
       MathAssignmentToGraphics, MathAssignmentToSyntaxNode, MathBigOperator,
       MathBigOperatorToGraphics, MathBigOperatorToSyntaxNode, MathBinaryOperation,
       MathBinaryOperationToGraphics, MathBinaryOperationToSyntaxNode, MathCase,
       MathCaseToGraphics, MathCaseToSyntaxNode, MathCases, MathCasesToGraphics,
       MathCasesToSyntaxNode, MathConfig, MathDerivative, MathDerivativeToGraphics,
       MathDerivativeToSyntaxNode, MathDifferential, MathDifferentialToGraphics,
       MathDifferentialToSyntaxNode, MathDocument, MathFile, MathFileFormat, MathFraction,
       MathFractionToGraphics, MathFractionToSyntaxNode, MathFunction,
       MathFunctionToGraphics, MathFunctionToSyntaxNode, MathInsertion,
       MathInsertionToGraphics, MathInsertionToSyntaxLeaf, MathIoMap, MathMatrix,
       MathMatrixToGraphics, MathMatrixToSyntaxNode, MathMetrics, MathNumberToGraphics,
       MathParenthesized, MathParenthesizedToGraphics, MathParenthesizedToSyntaxNode,
       MathRadical, MathRadicalToGraphics, MathRadicalToSyntaxNode, MathRow,
       MathRowToGraphics, MathRowToSyntaxNode, MathScript, MathScriptToGraphics,
       MathScriptToSyntaxNode, MathSpace, MathSpaceToGraphics, MathSpaceToSyntaxLeaf,
       MathSubscript, MathSuperscript, MathSymbol, MathSymbolToGraphics,
       MathSymbolToSyntaxLeaf, MathText, MathTextToGraphics, MathTextToSyntaxLeaf,
       MathTheme, MathToGraphics, MathToSyntax, MathUnaryOperation,
       MathUnaryOperationToGraphics, MathUnaryOperationToSyntaxNode, MathVariable,
       MathVariableToGraphics, MathVariableToSyntaxLeaf, RCMathAccent, RCMathAssignment,
       RCMathBigOperator, RCMathBinaryOperation, RCMathCase, RCMathCases, RCMathDerivative,
       RCMathDifferential, RCMathFraction, RCMathFunction, RCMathInsertion, RCMathMatrix,
       RCMathParenthesized, RCMathRadical, RCMathRow, RCMathScript, RCMathSpace,
       RCMathSymbol, RCMathText, RCMathTheme, RCMathUnaryOperation, RCMathVariable,
       ScaledMathTheme, _operator_string, compute_math_metrics, find_math_symbol_name,
       get_math_big_operator_glyph, get_math_big_operator_name, get_math_delimiter_strings,
       get_math_operator_class, get_math_operator_glyph, get_math_style,
       get_math_symbol_glyph, is_math_accent_wide, is_math_big_operator_text,
       make_math_to_graphics_dispatch, parse_math

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(MathModule)
    run_file_workload(MathModule.MathFile)
end

end # module ProjecturedMath

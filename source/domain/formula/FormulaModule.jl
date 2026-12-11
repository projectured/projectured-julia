"""
    FormulaModule

Formula documents: named formulas whose code is a Julia expression and that refer to
each other by name, as in a spreadsheet. Each formula stores the value that its code
last computed, which the formula task of the editor computes off the loop; a formula
refers to another by its name.
"""
module FormulaModule

using ..ImmutableModule
using ..JuliaModule
using ..MathModule
import ..SerializationModule: pred_arguments, make_pred_document

# Imported to extend: this module adds a method to each of these.
import ..ProjectionModule: print_document, read_intent, map_reference_forward,
                           map_reference_backward
import ..OperationModule: evaluate_operation, make_inverse_operation, describe_operation,
                          is_self_contained_operation
import ..DomainModule: acquire_document!
import ..EditorModule: wrap_editor!, get_wrapper_layers, is_wrapper_default
import ..AssistantModule: get_assistant_api_description
import ..NaturalModule: make_natural_graphics_rows

using ..AgentModule
using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..EditorModule
using ..EventModule
using ..GestureBindingModule
using ..GestureModule
using ..IntentModule
using ..IoMapModule
using ..LayoutModule
using ..NaturalModule
using ..OperationModule
using ..PrimitiveModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..StyleModule
using ..SyntaxModule
using ..TextModule
using ..ToolModule
using ..TooltipModule
using ..WidgetModule

export FormulaDocument, FormulaError, wire_result!, resolve, get_column_letter, get_cell_name,
       get_formula_dependencies, get_formula_names, would_create_cycle, compute_topological_order,
       convert_formula_to_expr, evaluate_formula, get_formula_value, get_formula_result,
       convert_math_to_julia, MathReadingException, get_formula_key, is_math_code
export compute_formula_key, ComputeFormulasOperation, ReplaceFormulaResultOperation
export BeginFormulaEditOperation, CancelFormulaEditOperation, CommitFormulaOperation
export FormulaTheme, ScaledFormulaTheme
export FormulaInsertionToSyntaxLeaf, FormulaIdentifierToSyntaxLeaf, FormulaFormulaToSyntaxNode,
       FormulaEnvironmentToSyntaxNode, FormulaToSyntax
export FormulaInsertion
export FormulaFormulaToLayout, FormulaEnvironmentToLayout, make_formula_graphics_entry
export FormulaEnvironmentToTable


include("MathToJulia.jl")
include("FormulaDocument.jl")
include("FormulaComputation.jl")
include("FormulaEdit.jl")
include("FormulaTheme.jl")
include("FormulaToSyntax.jl")
include("FormulaToGraphics.jl")
include("FormulaToTable.jl")

# The row that lets the natural renderer draw a formula, and the sentence that the
# system text of a window says about a formula.
make_natural_graphics_rows(::Val{:formula}; measure, appearance) =
    make_formula_graphics_entry(; measure, appearance)

get_assistant_api_description(::Val{:formula}) =
    "A formula is a cell of a sheet that computes its value from other cells."

end # module

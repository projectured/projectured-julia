using ProjecturedJulia.JuliaModule: JuliaAbstractType, JuliaAnonymousTypeAnnotation,
    JuliaArray, JuliaAssignment, JuliaBegin, JuliaBinaryOperation, JuliaBlock, JuliaBool,
    JuliaBreak, JuliaBroadcast, JuliaCall, JuliaChar, JuliaComment, JuliaComprehension,
    JuliaConst, JuliaContinue, JuliaCurly, JuliaDo, JuliaDocstring, JuliaEmpty,
    JuliaEndOfLineComment, JuliaFieldAccess, JuliaFloat, JuliaFor, JuliaForIterator,
    JuliaFunction, JuliaFunctionDeclaration, JuliaIdentifier, JuliaIf, JuliaIndex,
    JuliaInsertion, JuliaInteger, JuliaInterpolation, JuliaLambda, JuliaLet, JuliaMacroCall,
    JuliaMacroLiteral, JuliaModuleDefinition, JuliaMultilineComment, JuliaNamedTuple,
    JuliaNothing, JuliaRange, JuliaReturn, JuliaSplat, JuliaString, JuliaStringChunk,
    JuliaStringInterpolation, JuliaStruct, JuliaSubtype, JuliaSymbol, JuliaTernary,
    JuliaToplevel, JuliaTry, JuliaTuple, JuliaTypeAnnotation, JuliaUnaryOperation,
    JuliaUsing, JuliaWhere, JuliaWhereParameters, JuliaWhile, parse_julia
using ProjecturedPlatform.StyleModule: Point2D
using ProjecturedPlatform.WidgetModule: WidgetScrollPane

# ── Atomic Julia leaves — one meaningful instance each, for the catalog. ──
make_julia_bool_document_example()       = JuliaBool(true)
make_julia_break_document_example()      = JuliaBreak()
make_julia_char_document_example()       = JuliaChar('x')
make_julia_continue_document_example()   = JuliaContinue()
make_julia_float_document_example()      = JuliaFloat(3.14)
make_julia_identifier_document_example() = JuliaIdentifier("factorial")
make_julia_integer_document_example()    = JuliaInteger(42)
make_julia_string_document_example()     = JuliaString("hello")
make_julia_symbol_document_example()     = JuliaSymbol("foo")
make_julia_nothing_document_example()    = JuliaNothing()
make_julia_insertion_document_example()  = JuliaInsertion()

# Minimal non-empty compound (node) documents — one child each, for the catalog.
make_julia_binary_op_document_example()  = JuliaBinaryOperation(:+, JuliaIdentifier("a"), JuliaIdentifier("b"))
make_julia_call_document_example()       = JuliaCall(JuliaIdentifier("f"), [JuliaIdentifier("x")])
make_julia_assignment_document_example() = JuliaAssignment(JuliaIdentifier("x"), JuliaInteger(1))
make_julia_block_document_example()      = JuliaBlock([JuliaInteger(1)])
make_julia_toplevel_document_example()   = JuliaToplevel([JuliaAssignment(JuliaIdentifier("x"), JuliaInteger(1)), JuliaIdentifier("x")])
make_julia_function_document_example()   = JuliaFunction(JuliaIdentifier("f"), [JuliaIdentifier("x")], JuliaBlock([JuliaIdentifier("x")]))
make_julia_array_document_example()      = JuliaArray([JuliaInteger(1)])
make_julia_begin_document_example()      = JuliaBegin(JuliaBlock([JuliaInteger(1)]))
make_julia_field_access_document_example() = JuliaFieldAccess(JuliaIdentifier("obj"), JuliaIdentifier("field"))
make_julia_for_iterator_document_example() = JuliaForIterator(JuliaIdentifier("i"), JuliaRange(JuliaInteger(1), JuliaInteger(10)))
make_julia_for_document_example()        = JuliaFor([make_julia_for_iterator_document_example()], JuliaBlock([JuliaIdentifier("i")]))
make_julia_if_document_example()         = JuliaIf(JuliaBool(true), JuliaBlock([JuliaInteger(1)]), JuliaBlock([JuliaInteger(2)]))
make_julia_index_document_example()      = JuliaIndex(JuliaIdentifier("a"), [JuliaInteger(1)])
make_julia_lambda_document_example()     = JuliaLambda([JuliaIdentifier("x")], JuliaIdentifier("x"))
make_julia_range_document_example()      = JuliaRange(JuliaInteger(1), JuliaInteger(10))
make_julia_return_document_example()     = JuliaReturn(JuliaInteger(1))
make_julia_ternary_document_example()    = JuliaTernary(JuliaBool(true), JuliaInteger(1), JuliaInteger(2))
make_julia_try_document_example()        = JuliaTry(JuliaBlock([JuliaInteger(1)]), nothing, JuliaBlock([JuliaInteger(2)]), nothing)
make_julia_tuple_document_example()      = JuliaTuple([JuliaInteger(1)])
make_julia_type_annotation_document_example() = JuliaTypeAnnotation(JuliaIdentifier("x"), JuliaIdentifier("Int"))
make_julia_unary_op_document_example()   = JuliaUnaryOperation(:-, JuliaIdentifier("x"))
make_julia_using_document_example()      = JuliaUsing(:using, "Base")
make_julia_while_document_example()      = JuliaWhile(JuliaBool(true), JuliaBlock([JuliaInteger(1)]))
make_julia_abstract_type_document_example() = JuliaAbstractType(JuliaIdentifier("Shape"))
make_julia_anonymous_type_annotation_document_example() = JuliaAnonymousTypeAnnotation(JuliaIdentifier("Int"))
make_julia_broadcast_document_example()  = JuliaBroadcast(JuliaIdentifier("f"), [JuliaIdentifier("a")])
make_julia_comprehension_document_example() = JuliaComprehension(JuliaIdentifier("i"), [JuliaForIterator(JuliaIdentifier("i"), JuliaRange(JuliaInteger(1), JuliaInteger(10)))])
make_julia_const_document_example()      = JuliaConst(JuliaAssignment(JuliaIdentifier("X"), JuliaInteger(1)))
make_julia_curly_document_example()      = JuliaCurly(JuliaIdentifier("Vector"), [JuliaIdentifier("Int")])
make_julia_do_document_example()         = JuliaDo(JuliaCall(JuliaIdentifier("map"), [JuliaIdentifier("xs")]), [JuliaIdentifier("x")], JuliaBlock([JuliaIdentifier("x")]))
make_julia_docstring_document_example()  = JuliaDocstring("A value.", JuliaAssignment(JuliaIdentifier("x"), JuliaInteger(1)))
make_julia_comment_document_example()    = JuliaComment(" A note.")
make_julia_multiline_comment_document_example() = JuliaMultilineComment(" A note\non two lines. ")
make_julia_end_of_line_comment_document_example() = JuliaEndOfLineComment(JuliaAssignment(JuliaIdentifier("x"), JuliaInteger(1)), " meters")
make_julia_empty_document_example()      = JuliaEmpty()
make_julia_function_declaration_document_example() = JuliaFunctionDeclaration(JuliaIdentifier("f"))
make_julia_interpolation_document_example() = JuliaInterpolation(JuliaIdentifier("x"))
make_julia_let_document_example()        = JuliaLet([JuliaAssignment(JuliaIdentifier("x"), JuliaInteger(1))], JuliaBlock([JuliaIdentifier("x")]))
make_julia_macro_call_document_example() = JuliaMacroCall("@show", [JuliaIdentifier("x")])
make_julia_macro_literal_document_example() = JuliaMacroLiteral("r", "a+", "\"")
make_julia_module_def_document_example() = JuliaModuleDefinition("M", JuliaBlock([JuliaInteger(1)]))
make_julia_named_tuple_document_example() = JuliaNamedTuple([JuliaAssignment(JuliaIdentifier("a"), JuliaInteger(1))])
make_julia_splat_document_example()      = JuliaSplat(JuliaIdentifier("xs"))
make_julia_string_chunk_document_example() = JuliaStringChunk("hello")
make_julia_string_interpolation_document_example() = JuliaStringInterpolation([JuliaStringChunk("a "), JuliaInterpolation(JuliaIdentifier("x"))])
make_julia_struct_document_example()     = JuliaStruct(false, JuliaIdentifier("Point"), JuliaBlock([JuliaIdentifier("x")]))
make_julia_subtype_document_example()    = JuliaSubtype(JuliaIdentifier("Dog"), JuliaIdentifier("Animal"))
make_julia_where_document_example()      = JuliaWhere(JuliaCurly(JuliaIdentifier("Vector"), [JuliaIdentifier("T")]), [JuliaIdentifier("T")])
make_julia_where_parameters_document_example() = JuliaWhereParameters([JuliaIdentifier("T")])

function make_julia_document_example()
    # function factorial(n)
    #     if n == 0
    #         1
    #     else
    #         n * factorial(n - 1)
    #     end
    # end
    JuliaFunction(
        JuliaIdentifier("factorial"),
        [JuliaIdentifier("n")],
        JuliaBlock([
            JuliaIf(
                JuliaBinaryOperation(:(==), JuliaIdentifier("n"), JuliaInteger(0)),
                JuliaBlock([JuliaInteger(1)]),
                JuliaBlock([
                    JuliaBinaryOperation(:*, JuliaIdentifier("n"),
                        JuliaCall(JuliaIdentifier("factorial"), [
                            JuliaBinaryOperation(:-, JuliaIdentifier("n"), JuliaInteger(1))]))]))]))
end

# A short Julia program read from its source, in a scroll pane smaller than the
# code: a struct, two functions and a loop, so each definition, the branch and the
# loop fold as a region of lines, and the gutter numbers every line. A comment on
# a line of its own, an end-of-line comment and a docstring show the comments.
const _JULIA_CODE_EXAMPLE_SOURCE = """
# Points in the plane.
struct Point
    x::Float64  # meters
    y::Float64
end

\"\"\"
The distance between two points.
\"\"\"
function distance(a::Point, b::Point)
    dx = a.x - b.x
    dy = a.y - b.y
    return sqrt(dx^2 + dy^2)
end

function factorial(n)
    if n <= 1
        return 1
    else
        return n * factorial(n - 1)
    end
end

for n in 1:5
    println(n, "! = ", factorial(n))
end
"""

make_julia_code_document_example() =
    WidgetScrollPane(parse_julia(_JULIA_CODE_EXAMPLE_SOURCE); size = Point2D(560, 300))

# The linear form of a formula: its text, and the caret at the end of each name.

using ProjecturedKernel.EventModule: KeyPress
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.ProjectionModule: map_reference_backward, map_reference_forward,
    print_document, read_intent
using ProjecturedKernel.ReferenceModule: FieldReferenceStep, annotate_reference_types,
    get_reference_steps, is_reference_equal, strip_reference_types
using ProjecturedKernel.SelectionModule: clear_selection!, set_selection!
using ProjecturedMath.MathModule: MathAccent, MathAssignment, MathBigOperator,
    MathBinaryOperation, MathCase, MathDerivative, MathFraction, MathFunction,
    MathParenthesized, MathRadical, MathScript, MathToSyntax, MathUnaryOperation,
    MathVariable
using ProjecturedPlatform.PrimitiveModule: ReplaceStringRangeOperation
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: get_flat_string

function test_math_to_syntax()
@testset "MathToSyntax" begin
let
projection = ChainingProjection(RecursiveProjection(MathToSyntax()), RecursiveProjection(SyntaxToText()))
a() = MathVariable("a")
b() = MathVariable("b")
c() = MathVariable("c")
sum_of_two() = MathBinaryOperation(:+, a(), b())

# Each formula with its text and the number of its names.
formulas = [
    (MathUnaryOperation(:-, a()), "-a", 1),
    (MathUnaryOperation(:-, sum_of_two()), "-(a + b)", 2),
    (MathUnaryOperation(:!, a(), true), "a!", 1),
    (MathUnaryOperation(:!, sum_of_two(), true), "(a + b)!", 2),
    (MathFraction(a(), b()), "a/b", 2),
    (MathFraction(sum_of_two(), c()), "(a + b)/c", 3),
    (MathScript(a(); subscript = b(), superscript = c()), "a_{b}^{c}", 3),
    (MathScript(sum_of_two(); superscript = c()), "(a + b)^{c}", 3),
    (MathRadical(a()), "\\sqrt{a}", 1),
    (MathRadical(a(), b()), "\\sqrt[b]{a}", 2),
    (MathBigOperator(:sum, a(); lower = b(), upper = c()), "\\sum_{b}^{c} a", 3),
    (MathDerivative(a(), b()), "d(a)/d(b)", 2),
    (MathFunction("sin", a()), "sin(a)", 2),
    (MathFunction("log", a(); base = b()), "log_{b}(a)", 3),
    (MathFunction("sin", a(); parenthesized = false), "sin a", 2),
    (MathAccent(a(), :hat), "\\hat{a}", 1),
    (MathParenthesized(a()), "(a)", 1),
    (MathAssignment(a(), b()), "a = b", 2),
    (MathCase(a(), b()), "a if b", 2),
    (MathCase(a()), "a otherwise", 1),
]

# The last caret of each name in `document`.
find_name_ends = function (document)
    ends = Dict{Any,Any}()
    for path in collect_position_selections(document)
        steps = collect(get_reference_steps(strip_reference_types(path)))
        (length(steps) >= 2 && steps[end - 1] == FieldReferenceStep("name")) || continue
        ends[string(steps[1:(end - 1)])] = annotate_reference_types(document, path)   # the carets of a name are in order
    end
    collect(values(ends))
end

for (document, text, name_count) in formulas
    @testset "$text" begin
        iomap = print_document(projection, document)
        @test get_flat_string(iomap.output) == text
        # The caret at the end of a name is on the name, whatever text follows it, and
        # a character typed there goes into the name.
        ends = find_name_ends(document)
        @test length(ends) == name_count
        for path in ends
            caret = map_reference_backward(projection, iomap, map_reference_forward(projection, iomap, path))
            @test is_reference_equal(caret, path)
            clear_selection!(document)
            set_selection!(document, caret)
            edit = read_intent(projection, nothing, Intent(KeyPress('x'; time = 0.0)),
                               print_document(projection, document)).operation
            @test edit isa ReplaceStringRangeOperation &&
                  strip_reference_types(edit.reference) == strip_reference_types(path)
        end
    end
end
end # let
end # @testset "MathToSyntax"
end

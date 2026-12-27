
using ProjecturedKernel.EventModule: KeyPress
using ProjecturedKernel.ProjectionModule: PrinterContext
using ProjecturedKernel.SelectionModule: set_selection!
using ProjecturedPlatform: TextModule
using ProjecturedPlatform.PrimitiveModule: PrimitiveBool, PrimitiveInsertion,
    PrimitiveNumber
using ProjecturedPlatform.StyleModule: Appearance, ColorRole, FontFileMeasure, StyleFont,
    resolve_theme_color
using ProjecturedPlatform.TextModule: PrimitiveBoolToText, PrimitiveInsertionToText,
    PrimitiveNumberToText, PrimitiveStringToTextBlock, PrimitiveToText,
    ReplaceTextRangeOperation, TextBlock, TextRangeReferenceStep, TextToGraphics

_value_range(start::Int, stop::Int) =
    ConcreteReference(FieldReferenceStep("value"),
        ConcreteReference(RangeReferenceStep(start, stop), EmptyReference()))

# The structural place `.elements[1].elements[1].content{k}`: character `k` of the
# one run of the one line.
_line_content_pos(char_idx::Int) =
    ConcreteReference(FieldReferenceStep("elements"),
        ConcreteReference(ElementReferenceStep(1),
            ConcreteReference(FieldReferenceStep("elements"),
                ConcreteReference(ElementReferenceStep(1),
                    ConcreteReference(FieldReferenceStep("content"),
                        ConcreteReference(PositionReferenceStep(char_idx), EmptyReference()))))))

# The one run of the one line of a printed primitive.
_run(out::TextBlock) = out.elements[1].elements[1]

function test_primitive_to_text()
@testset "PrimitiveToText" begin

# ── PrimitiveBoolToText ──────────────────────────────────────────────────────

@testset "bool prints one line of one run" begin
    b = PrimitiveBool(true)
    p = PrimitiveBoolToText()
    out = print_document(p, nothing, b, PrinterContext()).output
    @test out isa TextBlock
    @test length(out.elements) == 1
    @test _run(out).content == "true"
    @test _run(out).font == StyleFont("Ubuntu Mono", 14)
    @test _run(out).font_color == resolve_theme_color(ColorRole(:boolean_literal), Appearance())
end

@testset "bool reacts to value change" begin
    b = PrimitiveBool(true)
    p = PrimitiveBoolToText()
    out = print_document(p, nothing, b, PrinterContext()).output
    @test _run(out).content == "true"
    b.value = false
    @test _run(out).content == "false"
end

# ── PrimitiveNumberToText ────────────────────────────────────────────────────

@testset "number prints one line of one run" begin
    n = PrimitiveNumber(42)
    p = PrimitiveNumberToText()
    out = print_document(p, nothing, n, PrinterContext()).output
    @test length(out.elements) == 1
    @test _run(out).content == "42"
    @test _run(out).font_color == resolve_theme_color(ColorRole(:number_literal), Appearance())
end

@testset "number nothing prints empty" begin
    n = PrimitiveNumber(nothing)
    p = PrimitiveNumberToText()
    out = print_document(p, nothing, n, PrinterContext()).output
    @test _run(out).content == ""
end

# ── PrimitiveStringToTextBlock ────────────────────────────────────────────────────

@testset "string prints one line of one run (no quotes)" begin
    s = PrimitiveString("hi")
    p = PrimitiveStringToTextBlock()
    out = print_document(p, nothing, s, PrinterContext()).output
    @test length(out.elements) == 1
    @test _run(out).content == "hi"
    @test _run(out).font_color == resolve_theme_color(ColorRole(:string_literal), Appearance())
end

@testset "each place in the placeholder of an empty string is the start of the string" begin
    s = PrimitiveString("")
    p = PrimitiveStringToTextBlock(; placeholder = "a name")
    iomap = print_document(p, nothing, s, PrinterContext())
    get_flat(range...) = Reference(RangeReferenceStep(range...))
    get_place(range...) = Reference(FieldReferenceStep("value"), RangeReferenceStep(range...))
    get_back(range...) = strip_reference_types(map_reference_backward(p, iomap, get_flat(range...)))
    @test get_back(0, 6) == get_place(0, 0)
    @test get_back(4, 4) == get_place(0, 0)
    s.value = "name"
    @test get_back(0, 4) == get_place(0, 4)
    @test get_back(4, 4) == get_place(4, 4)
end

@testset "string reacts to value change" begin
    s = PrimitiveString("hi")
    p = PrimitiveStringToTextBlock()
    out = print_document(p, nothing, s, PrinterContext()).output
    @test _run(out).content == "hi"
    s.value = "world"
    @test _run(out).content == "world"
end

@testset "a string with a break prints a line for each line, and no run holds the break" begin
    s = PrimitiveString("x = 1\nx + 1")
    p = PrimitiveStringToTextBlock()
    out = print_document(p, nothing, s, PrinterContext()).output
    @test [line.elements[1].content for line in out.elements] == ["x = 1", "x + 1"]
    s.value = "x = 1"
    @test [line.elements[1].content for line in out.elements] == ["x = 1"]
end

# ── Selection forward ────────────────────────────────────────────────────────

@testset "selection forward .value[k] → the flat caret {k}" begin
    s = PrimitiveString("abc")
    set_selection!(s, _value_range(2, 2))
    p = PrimitiveStringToTextBlock()
    out = print_document(p, nothing, s, PrinterContext()).output
    sel = strip_reference_types(out.selection)
    @test sel isa ConcreteReference
    @test sel.head isa TextRangeReferenceStep
    @test (sel.head.start, sel.head.stop) == (2, 2)
end

# ── Reference mapping ────────────────────────────────────────────────────────

@testset "map_reference_forward .value[k]" begin
    s = PrimitiveString("abc")
    p = PrimitiveStringToTextBlock()
    iomap = print_document(p, nothing, s, PrinterContext())
    out = map_reference_forward(p, iomap, _value_range(2, 2))
    @test out isa ConcreteReference
    @test out.head isa TextRangeReferenceStep && (out.head.start, out.head.stop) == (2, 2)
end

@testset "map_reference_backward .elements[1].elements[1].content[k]" begin
    s = PrimitiveString("abc")
    p = PrimitiveStringToTextBlock()
    iomap = print_document(p, nothing, s, PrinterContext())
    inp = map_reference_backward(p, iomap, _line_content_pos(2))
    @test inp isa ConcreteReference
    @test inp.head isa FieldReferenceStep && inp.head.name == "value"
    @test inp.tail.head isa RangeReferenceStep
    @test inp.tail.head.start == 2 && inp.tail.head.stop == 2
end

@testset "a range maps both ways" begin
    s = PrimitiveString("hello")
    p = PrimitiveStringToTextBlock()
    iomap = print_document(p, nothing, s, PrinterContext())
    # The block has one line of one run, so the value's range is the flat range.
    forward = map_reference_forward(p, iomap, _value_range(1, 4))
    @test forward.head isa TextRangeReferenceStep
    @test (forward.head.start, forward.head.stop) == (1, 4)
    backward = map_reference_backward(p, iomap, TextModule.make_flat_range_reference(1, 4))
    @test backward.head == FieldReferenceStep("value")
    @test (backward.tail.head.start, backward.tail.head.stop) == (1, 4)
    # A flat caret still maps to a caret.
    caret = map_reference_backward(p, iomap, TextModule.make_flat_caret_reference(2))
    @test (caret.tail.head.start, caret.tail.head.stop) == (2, 2)
end

@testset "a backward range keeps its direction both ways" begin
    s = PrimitiveString("hello")
    p = PrimitiveStringToTextBlock()
    iomap = print_document(p, nothing, s, PrinterContext())
    value = ConcreteReference(FieldReferenceStep("value"),
                              ConcreteReference(RangeReferenceStep(1, 4, :backward), EmptyReference()))
    forward = map_reference_forward(p, iomap, value)
    @test forward.head == TextRangeReferenceStep(1, 4, :backward)
    backward = map_reference_backward(p, iomap, forward)
    @test backward.tail.head == RangeReferenceStep(1, 4, :backward)
    @test get_range_direction(backward) === :backward
end

@testset "an edit that holds a break is no edit of a value" begin
    # The value of a primitive is one line: Enter, which the text domain reads as a
    # break, goes on to the bindings around the text.
    caret = TextModule.make_flat_caret_reference(1)
    for (p, d) in ((PrimitiveStringToTextBlock(), PrimitiveString("ab")),
                   (PrimitiveNumberToText(), PrimitiveNumber(12)),
                   (PrimitiveInsertionToText(), PrimitiveInsertion(; value = "ab")))
        iomap = print_document(p, nothing, d, PrinterContext())
        @test read_intent(p, nothing, Intent(ReplaceTextRangeOperation(caret, "\n")), iomap).operation === nothing
        typed = read_intent(p, nothing, Intent(ReplaceTextRangeOperation(caret, "x")), iomap).operation
        @test typed !== nothing
    end
end

# ── A key in a string ────────────────────────────────────────────────────────

# A key in a string goes to the text domain, as in every text: `TextToGraphics`
# reads it, and `PrimitiveStringToTextBlock` maps its edit back to `value{s:e}`.
function _press_string_text(value, caret, key)
    chain = ChainingProjection(PrimitiveStringToTextBlock(), TextToGraphics(measure = FontFileMeasure()))
    s = PrimitiveString(value)
    set_selection!(s, _value_range(caret, caret))
    op = read_intent(chain, nothing, Intent(key), print_document(chain, s)).operation
    op === nothing || evaluate_operation((document = s,), op)
    (op, s)
end

@testset "a key in a string edits it through the text domain" begin
    op, s = _press_string_text("ab", 0, KeyPress('x'; time = 0.0))
    @test op isa ReplaceStringRangeOperation && op.replacement == "x"
    @test s.value == "xab"
    @test _press_string_text("ab", 2, KeyDown(:backspace, ModifierKeys(); time = 0.0))[2].value == "a"
    @test _press_string_text("ab", 0, KeyDown(:delete, ModifierKeys(); time = 0.0))[2].value == "b"
end

@testset "a key at the edge of a string makes no edit" begin
    @test _press_string_text("ab", 0, KeyDown(:backspace, ModifierKeys(); time = 0.0))[2].value == "ab"
    @test _press_string_text("ab", 2, KeyDown(:delete, ModifierKeys(); time = 0.0))[2].value == "ab"
end

# ── Composite constructor ────────────────────────────────────────────────────

@testset "PrimitiveToText composite dispatches per type" begin
    p = PrimitiveToText()
    @test print_document(p, nothing, PrimitiveBool(true), PrinterContext()).output isa TextBlock
    @test print_document(p, nothing, PrimitiveNumber(7), PrinterContext()).output isa TextBlock
    @test print_document(p, nothing, PrimitiveString("x"), PrinterContext()).output isa TextBlock
end

end # @testset
end # function

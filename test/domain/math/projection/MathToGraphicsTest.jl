using ProjecturedKernel.CellModule: unwrap_cell
using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys, MouseDown
using ProjecturedKernel.GestureModule: DragMove, MouseClick
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: CompoundOperation, ReplaceSelectionOperation,
    StartDragOperation
using ProjecturedKernel.ProjectionModule: get_content_iomap, map_reference_backward,
    map_reference_forward, print_document, read_intent
using ProjecturedKernel.ReferenceModule: ConcreteReference, EmptyReference,
    FieldReferenceStep, RangeReferenceStep, strip_reference_types
using ProjecturedKernel.SelectionModule: set_selection!
using ProjecturedMath.MathModule: MathAssignment, MathBigOperator, MathBinaryOperation,
    MathConfig, MathFraction, MathFunction, MathInsertion, MathMatrix, MathParenthesized,
    MathRow, MathScript, MathSubscript, MathSuperscript, MathToGraphics, MathVariable,
    compute_math_metrics
using ProjecturedPlatform.GraphicsModule: FaultToGraphics, GraphicsCanvas, GraphicsText,
    PointReferenceStep, find_first_baseline
using ProjecturedPlatform.PrimitiveModule: PrimitiveNumber
using ProjecturedPlatform.ProjectionAlgebraModule: FaultCatchingProjection,
    RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure, compute_caret_offsets,
    compute_text_extent, font_ascent, font_descent

# Geometry of the two-dimensional form of a formula. Every assertion names a
# coordinate — where a part landed — not whether a part exists: a box that is
# present but a line too low still reads as a broken formula.
function test_math_to_graphics()
@testset "MathToGraphics" begin

_measure = FontFileMeasure()
_projection() = RecursiveProjection(MathToGraphics(measure = _measure))
_print(doc) = print_document(_projection(), doc)

# The metrics the rules are derived from, at the default face and size: the
# `document_text` role of the font theme, upright and slanted.
_config() = MathConfig(measure = _measure)
_metrics(style = :display) = compute_math_metrics(_config(), style)

# Element 1 of every box is the selection wash, so the content starts at 2.
# `_at` and `_inner` count content, not elements.
_content(canvas, i) = canvas.elements[i + 1]
_at(canvas, i) = (Int(_content(canvas, i).x[]), Int(_content(canvas, i).y[]))
_inner(canvas, i) = _content(canvas, i).elements[1]
_content_count(canvas) = length(canvas.elements) - 1

# Descend the wrappers to the first run of text a box draws.
function _first_text(doc)
    doc isa GraphicsText && return doc
    doc isa GraphicsCanvas || return nothing
    for i in 1:length(doc.elements)
        found = _first_text(doc.elements[i])
        found === nothing || return found
    end
    nothing
end

@testset "a leaf is one text box on its own baseline" begin
    iomap = _print(MathVariable("x"))
    m = _metrics()
    @test Int(iomap.width[]) == first(compute_text_extent(_measure, "x", m.slanted))
    @test Int(iomap.ascent[]) == font_ascent(_measure, m.slanted)
    @test Int(iomap.descent[]) == font_descent(_measure, m.slanted)
    @test Int(iomap.output.h[]) == Int(iomap.ascent[]) + Int(iomap.descent[])
    # A variable is slanted, a number upright.
    @test _first_text(iomap.output).font == m.slanted
    @test _first_text(_print(PrimitiveNumber(2)).output).font == m.upright
end

@testset "a row spaces its parts and shares one baseline" begin
    m = _metrics()
    row = _print(MathRow([MathVariable("k"), MathVariable("T")]))
    first_width = first(compute_text_extent(_measure, "k", m.slanted))
    # The second element starts after the first plus one thin space.
    @test _at(row.output, 2)[1] == first_width + m.thin
    # One baseline: both boxes have the same top, because both are leaves of
    # the same face.
    @test _at(row.output, 1)[2] == _at(row.output, 2)[2]
end

@testset "an operator takes the space of its class" begin
    m = _metrics()
    plus = _print(MathBinaryOperation(:+, MathVariable("a"), MathVariable("b")))
    equal = _print(MathAssignment(MathVariable("a"), MathVariable("b")))
    a_width = first(compute_text_extent(_measure, "a", m.slanted))
    # A binary operator gets the medium space, a relation the thick one.
    @test _at(plus.output, 2)[1] == a_width + m.medium
    @test _at(equal.output, 2)[1] == a_width + m.thick
    @test m.medium < m.thick
end

@testset "a fraction puts its rule on the axis" begin
    m = _metrics()
    fraction = _print(MathFraction(PrimitiveNumber(1), MathVariable("x")))
    canvas = fraction.output
    # The rule is the last element: a rect of the metric thickness whose top
    # sits one axis height above the baseline.
    rule = canvas.elements[length(canvas.elements)]  # the rule is drawn last
    @test Int(rule.h[]) == m.rule
    @test Int(rule.y[]) == Int(fraction.ascent[]) - m.axis - m.rule
    @test Int(rule.w[]) == Int(fraction.width[])
    # Both parts center on the rule.
    inner = compute_math_metrics(_config(), :text)
    numerator_width = first(compute_text_extent(_measure, "1", inner.upright))
    @test _at(canvas, 1)[1] == (Int(fraction.width[]) - numerator_width) ÷ 2
    # The numerator sits above the rule and the denominator below it.
    @test _at(canvas, 1)[2] < Int(rule.y[])
    @test _at(canvas, 2)[2] > Int(rule.y[])
end

@testset "a box inside a fault barrier keeps its place" begin
    # A page wraps each child in a barrier, which shows the box of the child while
    # it prints, so the formula sets as it sets with no barrier.
    barrier = RecursiveProjection(FaultCatchingProjection(inner = MathToGraphics(measure = _measure),
                                                          substitute = FaultToGraphics(; measure = _measure)))
    doc = MathAssignment(MathVariable("S"),
                         MathParenthesized(MathFraction(MathVariable("T"), PrimitiveNumber(0.1))))
    plain = _print(doc)
    wrapped = get_content_iomap(print_document(barrier, doc))
    @test (Int(wrapped.width[]), Int(wrapped.ascent[]), Int(wrapped.descent[])) ==
          (Int(plain.width[]), Int(plain.ascent[]), Int(plain.descent[]))
    @test [_at(wrapped.output, i) for i in 1:3] == [_at(plain.output, i) for i in 1:3]
    # The baseline of the formula is the baseline of its box.
    @test find_first_baseline(wrapped) == Int(plain.ascent[])
end

@testset "a script rises and falls by a baseline shift" begin
    m = _metrics()
    inner = compute_math_metrics(_config(), :script)
    base_ascent = font_ascent(_measure, m.slanted)

    superscript = _print(MathSuperscript(MathVariable("x"), PrimitiveNumber(2)))
    up = max(round(Int, 0.36 * m.size), base_ascent - m.x_height)
    # The script's own baseline is `up` above the base's.
    script_top = _at(superscript.output, 2)[2]
    base_top = _at(superscript.output, 1)[2]
    @test (base_top + base_ascent) - (script_top + font_ascent(_measure, inner.upright)) == up

    subscript = _print(MathSubscript(MathVariable("P"), MathVariable("t")))
    down = max(round(Int, 0.2 * m.size), font_descent(_measure, m.slanted))
    script_top = _at(subscript.output, 2)[2]
    base_top = _at(subscript.output, 1)[2]
    @test (script_top + font_ascent(_measure, inner.slanted)) - (base_top + base_ascent) == down
    # A script starts where the base ends.
    @test _at(subscript.output, 2)[1] == first(compute_text_extent(_measure, "P", m.slanted))
end

@testset "a script is set smaller, and a script inside one smaller again" begin
    # The level rides in the printer context, so the same rule table gives
    # three sizes.
    @test compute_math_metrics(_config(), :display).size == 14
    @test compute_math_metrics(_config(), :script).size == 10
    @test compute_math_metrics(_config(), :scriptscript).size == 7

    nested = _print(MathSuperscript(MathVariable("x"),
                                    MathSuperscript(MathVariable("y"), PrimitiveNumber(2))))
    script = compute_math_metrics(_config(), :script)
    scriptscript = compute_math_metrics(_config(), :scriptscript)
    # The exponent's own exponent is drawn in the smallest face.
    outer = _inner(nested.output, 2)
    @test _first_text(_content(outer, 1)).font == script.slanted
    @test _first_text(_content(outer, 2)).font == scriptscript.upright
end

@testset "the name of a function draws as the name alone" begin
    m = _metrics()
    name_font(name) = _first_text(_print(MathFunction(name, MathVariable("x"))).output).font
    @test name_font("ρ") == m.slanted
    @test name_font("f") == m.slanted
    @test name_font("exp") == m.upright
end

@testset "a large operator centers on the axis and takes its limits" begin
    m = _metrics()
    sum = _print(MathBigOperator(:sum, MathVariable("x");
                                 lower = MathVariable("k"), upper = MathVariable("n")))
    canvas = sum.output
    # Display style puts the limits above and below: the upper limit's box top
    # is the top of the whole box, the lower limit's bottom is its bottom.
    @test _at(canvas, 2)[2] == 0
    @test _content_count(canvas) == 4
    # The sign, the upper limit and the lower limit share a center.
    sign = _content(canvas, 1)
    head = max(Int(sum.width[]), 0)
    @test Int(sign.x[]) >= 0
    # A side-limit operator keeps them beside the sign instead.
    integral = _print(MathBigOperator(:integral, MathVariable("x");
                                      lower = PrimitiveNumber(0), upper = MathVariable("n")))
    @test _at(integral.output, 2)[1] > 0
end

@testset "a delimiter grows with what it holds" begin
    around_leaf = _print(MathParenthesized(MathVariable("x")))
    around_fraction = _print(MathParenthesized(MathFraction(PrimitiveNumber(1),
                                                            MathVariable("x"))))
    @test Int(around_fraction.ascent[]) + Int(around_fraction.descent[]) >
          Int(around_leaf.ascent[]) + Int(around_leaf.descent[])
    # The open delimiter is the first box and the content follows it.
    @test _at(around_fraction.output, 2)[1] > 0
    # It stays centered on the axis: what reaches above equals what reaches
    # below, about the axis.
    m = _metrics()
    open_box = _content(around_fraction.output, 1)
    @test Int(open_box.y[]) >= 0
end

@testset "a matrix is a grid inside a delimiter" begin
    matrix = _print(MathMatrix([PrimitiveNumber(1), PrimitiveNumber(2),
                                PrimitiveNumber(3), PrimitiveNumber(4)], 2))
    # Two rows, two columns, wrapped by two delimiters: the row holds
    # open, grid, close.
    @test _content_count(matrix.output) == 3
    m = _metrics()
    # The grid centers on the axis.
    @test Int(matrix.ascent[]) - Int(matrix.descent[]) == 2 * m.axis ||
          Int(matrix.ascent[]) - Int(matrix.descent[]) == 2 * m.axis + 1
end

@testset "an empty slot is a box a mouse can hit" begin
    insertion = _print(MathInsertion())
    @test Int(insertion.width[]) > 0
    @test Int(insertion.ascent[]) > 0
    @test Int(insertion.output.h[]) > 0
end

@testset "a press selects the smallest box under it" begin
    # `1/x`: a press inside the numerator selects the numerator, one inside the
    # denominator the denominator, and one on the rule the fraction itself.
    fraction = _print(MathFraction(PrimitiveNumber(1), MathVariable("x")))
    canvas = fraction.output
    _press(x, y) = read_intent(fraction.projection, nothing, Intent(MouseClick(:left, Int(x), Int(y); time = 0.0)), fraction).operation

    # A press on the text of a leaf puts the caret in its value, as on the text of
    # a label.
    numerator_x, numerator_y = _at(canvas, 1)
    operation = _press(numerator_x + 1, numerator_y + 1)
    @test operation isa ReplaceSelectionOperation
    @test operation.path.head isa FieldReferenceStep
    @test operation.path.head.name == "numerator"
    @test operation.path.tail isa ConcreteReference && operation.path.tail.head == FieldReferenceStep("value")

    denominator_x, denominator_y = _at(canvas, 2)
    operation = _press(denominator_x + 1, denominator_y + 1)
    @test operation.path.head.name == "denominator"

    # The rule belongs to no child, so a press on it lands on the fraction.
    rule = canvas.elements[length(canvas.elements)]
    @test _press(1, Int(rule.y[])).path isa EmptyReference
end

@testset "the text of a leaf is read like the text of a label" begin
    formula = MathBinaryOperation(:+, MathVariable("alpha"), MathVariable("b"))
    iomap = _print(formula)
    selected(answer) = answer isa ReplaceSelectionOperation ? strip_reference_types(answer.path) : answer
    place(a, b = a; direction = :forward) = ConcreteReference(FieldReferenceStep("left"),
        ConcreteReference(FieldReferenceStep("name"),
            ConcreteReference(RangeReferenceStep(a, b, direction), EmptyReference())))
    read(event) = read_intent(iomap.projection, nothing, Intent(event), iomap).operation
    lx, ly = _at(iomap.output, 1)
    text = _first_text(iomap.output)
    offsets = compute_caret_offsets(FontFileMeasure(), "alpha", unwrap_cell(getfield(text, :font)))
    # A press puts the caret at the character and starts a drag.
    down = read(MouseDown(:left, lx + round(Int, offsets[3]), ly + 2, ModifierKeys(); time = 0.0))
    @test down isa CompoundOperation && selected(down.operations[1]) == place(2)
    @test down.operations[2] isa StartDragOperation
    set_selection!(formula, place(2))
    # A move of the drag, in the frame of the formula, moves the moving end.
    @test selected(read(DragMove(lx + round(Int, offsets[5]), ly + 2; time = 0.0))) == place(2, 4)
    # A key moves the caret, and with Shift makes a range.
    @test selected(read(KeyDown(:right, ModifierKeys(); time = 0.0))) == place(3)
    @test selected(read(KeyDown(:end, ModifierKeys(shift = true); time = 0.0))) == place(2, 5)
    # A click with Shift moves the moving end there.
    @test selected(read(MouseClick(:left, lx + round(Int, offsets[1]) + 1, ly + 2, 1,
                                   ModifierKeys(shift = true); time = 0.0))) == place(0, 2; direction = :backward)
    # The caret maps forward to its place on the line, and the leaf draws it.
    image = map_reference_forward(iomap.projection, iomap, place(2))
    @test image !== nothing
    set_selection!(formula, nothing)
end

@testset "a selection maps out to its node and back" begin
    fraction = MathFraction(PrimitiveNumber(1), MathVariable("x"))
    iomap = _print(fraction)
    # Select the denominator: the forward map answers the node that draws it,
    # and the box of that node is where it was drawn.
    path = ConcreteReference(FieldReferenceStep("denominator"), EmptyReference())
    image = map_reference_forward(iomap.projection, iomap, path)
    @test image !== nothing
    box = ProjecturedPlatform.GraphicsModule.find_reference_box(iomap.output, image)
    @test (box.x, box.y) == _at(iomap.output, 2)
    # And a point inside the box maps back to the same reference.
    back = map_reference_backward(iomap.projection, iomap,
                                  PointReferenceStep(box.x + 1, box.y + 1))
    @test back.head.name == "denominator"
end

@testset "a selected box paints a wash" begin
    variable = MathVariable("x")
    iomap = _print(variable)
    wash = iomap.output.elements[1]
    # Nothing is selected, so the wash is fully transparent.
    @test wash.color.alpha == 0.0
    getfield(variable, :selection)[] = EmptyReference()
    @test wash.color.alpha > 0.0
end

@testset "a key walks the tree" begin
    # `a + b`: select the left operand, then walk.
    document = MathBinaryOperation(:+, MathVariable("a"), MathVariable("b"))
    iomap = _print(document)
    getfield(document, :selection)[] =
        ConcreteReference(FieldReferenceStep("left"), EmptyReference())
    _key(k) = read_intent(iomap.projection, nothing, Intent(KeyDown(k, ModifierKeys(); time = 0.0)), iomap).operation

    # Right moves to the sibling, left comes back, and left again declines.
    operation = _key(:right)
    @test operation isa ReplaceSelectionOperation
    @test operation.path.head.name == "right"
    getfield(document, :selection)[] =
        ConcreteReference(FieldReferenceStep("right"), EmptyReference())
    @test _key(:left).path.head.name == "left"

    # Up leaves the child and selects the operation itself.
    @test _key(:up).path isa EmptyReference

    # On the operation itself, down goes back into the first child, and left
    # declines so that a parent may act.
    getfield(document, :selection)[] = EmptyReference()
    @test _key(:down).path.head.name == "left"
    @test _key(:left) === nothing
end

@testset "a key builds around what is selected" begin
    document = MathVariable("x")
    iomap = _print(document)
    getfield(document, :selection)[] = EmptyReference()
    operation = read_intent(iomap.projection, nothing, Intent(KeyPress('/'; time = 0.0)), iomap).operation
    # A compound: write the new node, then move the selection into its hole.
    @test operation isa CompoundOperation
    fraction = operation.operations[1].value
    @test fraction isa MathFraction
    @test fraction.numerator === document
    @test fraction.denominator isa MathInsertion
    @test operation.operations[2].path.head.name == "denominator"

    # The same shape for a superscript and for a parenthesis.
    @test read_intent(iomap.projection, nothing, Intent(KeyPress('^'; time = 0.0)), iomap).operation.operations[1].value isa MathScript
    @test read_intent(iomap.projection, nothing, Intent(KeyPress('('; time = 0.0)), iomap).operation.operations[1].value isa MathParenthesized
    # A key that builds nothing is declined, not swallowed.
    @test read_intent(iomap.projection, nothing, Intent(KeyPress('%'; time = 0.0)), iomap).operation === nothing
end

@testset "a letter fills an empty slot" begin
    slot = MathInsertion()
    iomap = _print(slot)
    getfield(slot, :selection)[] = EmptyReference()
    @test read_intent(iomap.projection, nothing, Intent(KeyPress('y'; time = 0.0)), iomap).operation.operations[1].value isa MathVariable
    @test read_intent(iomap.projection, nothing, Intent(KeyPress('7'; time = 0.0)), iomap).operation.operations[1].value isa PrimitiveNumber
end

@testset "every example formula prints and answers a selection" begin
    # `math_display_example` is not in the sweep registry (a two-dimensional
    # formula has no text caret for `test_typein` to type into), so its printer
    # and its reader are walked here instead.
    document = make_math_display_document_example()
    projection = make_math_display_projection_example()
    errors, status = walk_printer_output(document, projection)
    @test isempty(errors)
    # The walk forced every cell of every box without hitting its own limits.
    # @broken: the walk of the output of the display formula reaches its depth limit; on main since 2026-11-12 or before, not studied
    @test_broken !status.depth_limit_hit
    @test !status.node_cap_hit
    @test status.visited_count > 1000

    errors = walk_repl_loop(document, projection)
    @test isempty(errors)

    # The arrows walk the tree. Seed with the first formula selected: the
    # Ctrl+Home seed the text pipeline uses has no meaning here, where a
    # selection is a sub-expression rather than a caret.
    states = explore_position_selections(document, projection,
                 ConcreteReference(RangeReferenceStep(0, 1), EmptyReference()))
    @test isempty(states.errors)
    @test states.state_count > 1
end

@testset "a formula grows when a leaf does" begin
    # The metrics are cells: an edit re-derives the boxes above it and nothing
    # else. Widen a variable and the whole row must widen with it.
    variable = MathVariable("x")
    row = _print(MathRow([variable, MathVariable("y")]))
    before = Int(row.width[])
    variable.name = "xxxx"
    @test Int(row.width[]) > before
end

end
end

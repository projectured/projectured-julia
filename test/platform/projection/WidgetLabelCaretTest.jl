using ProjecturedKernel.EventModule: KeyPress, MouseButtons, MouseDown, MouseMove
using ProjecturedKernel.GestureBindingModule: GestureBinding
using ProjecturedKernel.GestureModule: DragEnd, DragMove, MouseClick, MouseClickPattern
using ProjecturedKernel.OperationModule: CompoundOperation, StartDragOperation
using ProjecturedKernel.SelectionModule: set_selection!
using ProjecturedPlatform.DomainModule: accepts_pasted_text
using ProjecturedPlatform.GraphicsModule: GraphicsRect, PointReferenceStep,
    find_reference_box
using ProjecturedPlatform.StyleModule: FixedMeasure, is_color_equal
using ProjecturedPlatform.WidgetModule: Action, InvokeActionOperation, WidgetAlert,
    WidgetAlertToGraphicsCanvas, WidgetAvatar, WidgetAvatarToGraphicsCanvas, WidgetBadge,
    WidgetBadgeToGraphicsCanvas, WidgetButton, WidgetButtonToGraphicsCanvas, WidgetLabel,
    WidgetLabelToGraphicsCanvas, WidgetLink, WidgetLinkToGraphicsCanvas, WidgetTheme,
    WidgetToggleGroup, WidgetToggleGroupToGraphicsCanvas, WidgetToolbarItem,
    WidgetToolbarItemToGraphicsCanvas

# `WidgetLabelToGraphicsCanvas` — the caret in the text of a label, from the lines
# that the label records (`DrawnTextLine`).
#
# Covers:
# - a plain click on the text puts the caret at the character under the pointer,
#   an Alt+click answers the same caret, which the container makes the text as a
#   whole, and a right click and a double click answer nothing,
# - a point there maps back to the same caret, and the caret maps forward to its
#   place on the line, which has a box,
# - the label draws the caret once its selection is that caret, and no caret before,
#   and a band behind its text while the selection is the text as a whole,
# - a move names the caret as the part under the pointer,
# - a label of a number records its line too, as every value that it draws as a text,
# - a badge takes the caret, the band and the move as a label does, and so do the
#   initials of an avatar and the title and the description of an alert,
# - a press that is bound to a label, as to a chip, acts before the caret.

const _LABEL_CARET_MEASURE = FixedMeasure(10, 18, 6, 0)
_label_caret_printer() = WidgetLabelToGraphicsCanvas(WidgetTheme(); measure = _LABEL_CARET_MEASURE)

# The point on the label at `dx` from the start of its text, in the middle of the label.
function _label_caret_point(iomap, dx::Int)
    line = only(iomap.drawn)
    (Int(unwrap_cell(getfield(line.text, :x))) + dx, Int(iomap.output.h) ÷ 2)
end

# The checks that every control that draws a text as a read-only text passes:
# `caret_at(k)` is the caret after `k` characters and `whole` the text as a whole. An
# Alt+click and an Alt+double click give the caret and never act, a plain click acts,
# a press with Alt starts the drag of a range, a key moves the caret, the caret has a
# box and is drawn, the text selected as a whole is banded, and `refused` is true.
function _check_control_text(p, iomap, document, caret_at, whole, refused; line = 1)
    text = iomap.drawn[line]
    x, y = Int(unwrap_cell(getfield(text.text, :x))) + 22, Int(iomap.output.h) ÷ 2
    @test !(read_intent(p, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation isa ReplaceSelectionOperation)
    @test map_reference_backward(p, iomap, PointReferenceStep(x, y)) === nothing
    for count in (1, 2)
        alt_answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, count, ModifierKeys(alt = true); time = 0.0)), iomap).operation
        @test alt_answer isa ReplaceSelectionOperation && strip_reference_types(alt_answer.path) == caret_at(2)
    end
    plain_down = read_intent(p, nothing, Intent(MouseDown(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation
    @test !(plain_down isa CompoundOperation && any(op -> op isa StartDragOperation, plain_down.operations))
    alt_down = read_intent(p, nothing, Intent(MouseDown(:left, x, y, ModifierKeys(alt = true); time = 0.0)), iomap).operation
    @test alt_down isa CompoundOperation && any(op -> op isa StartDragOperation, alt_down.operations) &&
          strip_reference_types(alt_down.operations[1].path) == caret_at(2)
    set_selection!(document, caret_at(2))
    moved = read_intent(p, nothing, Intent(KeyDown(:right, ModifierKeys(); time = 0.0)), iomap).operation
    @test moved isa ReplaceSelectionOperation && strip_reference_types(moved.path) == caret_at(3)
    set_selection!(document, nothing)
    place = map_reference_forward(p, iomap, caret_at(2))
    @test place !== nothing && find_reference_box(iomap.output, place; measure = _LABEL_CARET_MEASURE) !== nothing
    mark() = [e for e in iomap.output.elements if e isa GraphicsRect && Int(e.w) == 2]
    bands() = [e for e in iomap.output.elements if e isa GraphicsRect && is_color_equal(e.color, p.selected_color)]
    @test isempty(mark()) && isempty(bands())
    evaluate_operation((document = document,), ReplaceSelectionOperation(caret_at(2)))
    @test length(mark()) == 1
    evaluate_operation((document = document,), ReplaceSelectionOperation(whole))
    @test length(bands()) == 1 && isempty(mark())
    @test refused
end

function test_widget_label_caret()
    @testset "a plain click on the text of a label puts the caret at the character" begin
        p = _label_caret_printer()
        label = WidgetLabel("Details")
        iomap = print_document(p, nothing, label, PrinterContext())
        caret = ConcreteReference(FieldReferenceStep("content"),
                    ConcreteReference(RangeReferenceStep(3, 3), EmptyReference()))
        # Each character of the stub measure is 10 wide, so 32 is nearest the place after "Det".
        x, y = _label_caret_point(iomap, 32)
        answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation
        @test answer isa ReplaceSelectionOperation && strip_reference_types(answer.path) == caret
        for count in (1, 2)
            alt_answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, count, ModifierKeys(alt = true); time = 0.0)), iomap).operation
            @test alt_answer isa ReplaceSelectionOperation && strip_reference_types(alt_answer.path) == caret
        end
        @test read_intent(p, nothing, Intent(MouseClick(:right, x, y, ModifierKeys(); time = 0.0)), iomap).operation === nothing
        # A double click is left to the widget around the label.
        @test read_intent(p, nothing, Intent(MouseClick(:left, x, y, 2, ModifierKeys(); time = 0.0)), iomap).operation === nothing

        # A point there maps back to the same caret, and the caret maps forward to its
        # place on the line, which has a box.
        @test strip_reference_types(map_reference_backward(p, iomap, PointReferenceStep(x, y))) == caret
        place = map_reference_forward(p, iomap, caret)
        @test place !== nothing && find_reference_box(iomap.output, place; measure = _LABEL_CARET_MEASURE) !== nothing

        # The label draws the caret, and no caret before.
        mark() = [e for e in iomap.output.elements if e isa GraphicsRect && Int(e.w) == 2]
        @test isempty(mark())
        evaluate_operation((document = label,), answer)
        @test length(mark()) == 1 && Int(only(mark()).x) == x - 2

        # The text selected as a whole draws a band behind its line, and no caret.
        bands() = [e for e in iomap.output.elements if e isa GraphicsRect && is_color_equal(e.color, p.selected_color)]
        @test isempty(bands())
        evaluate_operation((document = label,), ReplaceSelectionOperation(
            ConcreteReference(FieldReferenceStep("content"), EmptyReference())))
        @test length(bands()) == 1 && isempty(mark())
        set_selection!(label, nothing)
        @test isempty(bands())

        # A move names the caret as the part under the pointer.
        moved = read_intent(p, nothing, Intent(MouseMove(x, y, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation
        @test moved isa ReplaceMouseTargetOperation && strip_reference_types(moved.path) == caret
    end

    @testset "a label of a number records its line, as a label of a String does" begin
        p = _label_caret_printer()
        iomap = print_document(p, nothing, WidgetLabel(42), PrinterContext())
        @test length(iomap.drawn) == 1
        x, y = _label_caret_point(iomap, 8)
        answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation
        @test answer isa ReplaceSelectionOperation && strip_reference_types(answer.path) ==
              ConcreteReference(FieldReferenceStep("content"), ConcreteReference(RangeReferenceStep(1, 1), EmptyReference()))
    end

    @testset "a badge takes the caret as a label does" begin
        p = WidgetBadgeToGraphicsCanvas(WidgetTheme(); measure = _LABEL_CARET_MEASURE)
        badge = WidgetBadge("running")
        iomap = print_document(p, nothing, badge, PrinterContext())
        caret = ConcreteReference(FieldReferenceStep("content"),
                    ConcreteReference(RangeReferenceStep(3, 3), EmptyReference()))
        x, y = _label_caret_point(iomap, 32)
        answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation
        @test answer isa ReplaceSelectionOperation && strip_reference_types(answer.path) == caret
        for count in (1, 2)
            alt_answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, count, ModifierKeys(alt = true); time = 0.0)), iomap).operation
            @test alt_answer isa ReplaceSelectionOperation && strip_reference_types(alt_answer.path) == caret
        end
        @test read_intent(p, nothing, Intent(MouseClick(:left, x, y, 2, ModifierKeys(); time = 0.0)), iomap).operation === nothing
        moved = read_intent(p, nothing, Intent(MouseMove(x, y, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation
        @test moved isa ReplaceMouseTargetOperation && strip_reference_types(moved.path) == caret
        @test strip_reference_types(map_reference_backward(p, iomap, PointReferenceStep(x, y))) == caret
        # The badge draws the caret, and the band of its text selected as a whole.
        mark() = [e for e in iomap.output.elements if e isa GraphicsRect && Int(e.w) == 2]
        bands() = [e for e in iomap.output.elements if e isa GraphicsRect && is_color_equal(e.color, p.selected_color)]
        @test isempty(mark()) && isempty(bands())
        evaluate_operation((document = badge,), answer)
        @test length(mark()) == 1 && Int(only(mark()).x) == x - 2
        evaluate_operation((document = badge,), ReplaceSelectionOperation(
            ConcreteReference(FieldReferenceStep("content"), EmptyReference())))
        @test length(bands()) == 1 && isempty(mark())
        set_selection!(badge, nothing)
        @test isempty(mark()) && isempty(bands())
    end

    @testset "the initials of an avatar take the caret as a label does" begin
        p = WidgetAvatarToGraphicsCanvas(WidgetTheme(); measure = _LABEL_CARET_MEASURE)
        avatar = WidgetAvatar("Q1")
        iomap = print_document(p, nothing, avatar, PrinterContext())
        x, y = _label_caret_point(iomap, 6)
        caret = ConcreteReference(FieldReferenceStep("initials"),
                    ConcreteReference(RangeReferenceStep(1, 1), EmptyReference()))
        answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation
        @test answer isa ReplaceSelectionOperation && strip_reference_types(answer.path) == caret
        # An avatar that shows an icon has no text, and a click on it answers nothing.
        icon = print_document(p, nothing, WidgetAvatar(:user), PrinterContext())
        @test isempty(icon.drawn)
    end

    @testset "the title and the description of an alert take the caret" begin
        p = WidgetAlertToGraphicsCanvas(WidgetTheme(); measure = _LABEL_CARET_MEASURE)
        alert = WidgetAlert("Saved"; description = "All files are written")
        iomap = print_document(p, nothing, alert, PrinterContext())
        @test [strip_reference_types(line.part) for line in iomap.drawn] ==
              [ConcreteReference(FieldReferenceStep("title"), EmptyReference()),
               ConcreteReference(FieldReferenceStep("description"), EmptyReference())]
        for (line, field) in zip(iomap.drawn, ("title", "description"))
            x = Int(unwrap_cell(getfield(line.text, :x))) + 22
            y = Int(unwrap_cell(getfield(line.text, :y))) + 4
            answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation
            @test answer isa ReplaceSelectionOperation
            @test strip_reference_types(answer.path) ==
                  ConcreteReference(FieldReferenceStep(field), ConcreteReference(RangeReferenceStep(2, 2), EmptyReference()))
        end
    end

    @testset "a press that is bound to a label acts before the caret, as for a chip" begin
        p = _label_caret_printer()
        chosen = ReplaceSelectionOperation(EmptyReference())
        binding = GestureBinding(MouseClickPattern(:left; modifiers = Symbol[]), (_, _, _) -> chosen;
                                 description = "Choose the chip", domain = "test")
        label = WidgetLabel("open"; gestures = GestureBinding[binding])
        iomap = print_document(p, nothing, label, PrinterContext())
        x, y = _label_caret_point(iomap, 12)
        @test read_intent(p, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation === chosen
        # The chip is a control: a move names it as a whole, so its text gives no caret.
        # An Alt+click and an Alt+double click read no binding and answer the caret.
        @test read_intent(p, nothing, Intent(MouseMove(x, y, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation === nothing
        caret = ConcreteReference(FieldReferenceStep("content"),
                    ConcreteReference(RangeReferenceStep(1, 1), EmptyReference()))
        for count in (1, 2)
            alt_answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, count, ModifierKeys(alt = true); time = 0.0)), iomap).operation
            @test alt_answer isa ReplaceSelectionOperation && strip_reference_types(alt_answer.path) == caret
        end
        @test map_reference_backward(p, iomap, PointReferenceStep(x, y)) === nothing
    end

    @testset "a key moves the caret or the range in the text of a label, which stays read-only" begin
        p = _label_caret_printer()
        label = WidgetLabel("alpha beta")
        iomap = print_document(p, nothing, label, PrinterContext())
        place(a, b = a; direction = :forward) = ConcreteReference(FieldReferenceStep("content"),
            ConcreteReference(RangeReferenceStep(a, b, direction), EmptyReference()))
        # The answer to `key` from the selection `at`: the path that it selects, or what it answers.
        function press(widget, io, at, key; modifiers...)
            set_selection!(widget, at)
            answer = read_intent(p, nothing, Intent(KeyDown(key, ModifierKeys(; modifiers...); time = 0.0)), io).operation
            answer isa ReplaceSelectionOperation ? strip_reference_types(answer.path) : answer
        end
        press(at, key; modifiers...) = press(label, iomap, at, key; modifiers...)
        @test press(place(2), :right) == place(3)
        @test press(place(2), :left) == place(1)
        @test press(place(2), :right; ctrl = true) == place(6)
        @test press(place(2), :right; shift = true) == place(2, 3)
        @test press(place(2), :left; shift = true) == place(1, 2; direction = :backward)
        @test press(place(1, 2; direction = :backward), :left; shift = true) == place(0, 2; direction = :backward)
        @test press(place(2, 4), :left) == place(2)
        @test press(place(2), :home) == place(0)
        @test press(place(2), :end) == place(10)
        @test press(place(2), :end; shift = true) == place(2, 10)
        @test press(place(2), :a; ctrl = true) == place(0, 10)
        # The text as a whole: Left and Right give the caret at its start and its end,
        # and Down goes on to the container.
        whole = ConcreteReference(FieldReferenceStep("content"), EmptyReference())
        @test press(whole, :left) == place(0)
        @test press(whole, :right) == place(10)
        @test press(whole, :down) === nothing
        # A typed letter and a removal change nothing, and go on to the container.
        set_selection!(label, place(2))
        @test read_intent(p, nothing, Intent(KeyPress('x'; time = 0.0)), iomap).operation === nothing
        @test press(place(2), :backspace) === nothing
        @test label.content == "alpha beta"

        # Up and Down go to the nearest character of the line above or below, and past
        # the first or the last line the key goes on to the container.
        two = WidgetLabel("alpha\nbeta")
        lines = print_document(p, nothing, two, PrinterContext())
        @test length(lines.drawn) == 2
        @test press(two, lines, place(8), :up) == place(2)
        @test press(two, lines, place(2), :down) == place(8)
        @test press(two, lines, place(2), :down; shift = true) == place(2, 8)
        @test press(two, lines, place(8), :down) === nothing
        @test press(two, lines, place(2), :up) === nothing

        # A badge takes the keys from the same helper.
        badge_printer = WidgetBadgeToGraphicsCanvas(WidgetTheme(); measure = _LABEL_CARET_MEASURE)
        badge = WidgetBadge("running")
        badge_io = print_document(badge_printer, nothing, badge, PrinterContext())
        set_selection!(badge, place(1))
        answer = read_intent(badge_printer, nothing, Intent(KeyDown(:right, ModifierKeys(); time = 0.0)), badge_io).operation
        @test answer isa ReplaceSelectionOperation && strip_reference_types(answer.path) == place(2)
    end

    @testset "a range draws a band behind its characters on each line, and no caret" begin
        p = _label_caret_printer()
        place(a, b) = ConcreteReference(FieldReferenceStep("content"),
            ConcreteReference(RangeReferenceStep(a, b), EmptyReference()))
        bands(io) = [(Int(e.x), Int(e.w)) for e in io.output.elements
                     if e isa GraphicsRect && is_color_equal(e.color, p.selected_color)]
        marks(io) = [e for e in io.output.elements if e isa GraphicsRect && Int(e.w) == 2]
        x0(io, k) = Int(unwrap_cell(getfield(io.drawn[k].text, :x)))
        label = WidgetLabel("alpha beta")
        iomap = print_document(p, nothing, label, PrinterContext())
        set_selection!(label, place(2, 5))
        @test bands(iomap) == [(x0(iomap, 1) + 20, 30)] && isempty(marks(iomap))
        # A range over two lines: the end of the first and the start of the second.
        two = WidgetLabel("alpha\nbeta")
        lines = print_document(p, nothing, two, PrinterContext())
        set_selection!(two, place(3, 8))
        @test bands(lines) == [(x0(lines, 1) + 30, 20), (x0(lines, 2), 20)]
    end

    @testset "a press and a drag over the text of a label select a range" begin
        p = _label_caret_printer()
        place(a, b = a; direction = :forward) = ConcreteReference(FieldReferenceStep("content"),
            ConcreteReference(RangeReferenceStep(a, b, direction), EmptyReference()))
        selected(answer) = answer isa ReplaceSelectionOperation ? strip_reference_types(answer.path) : answer
        label = WidgetLabel("alpha beta")
        iomap = print_document(p, nothing, label, PrinterContext())
        x0 = Int(unwrap_cell(getfield(only(iomap.drawn).text, :x)))
        y = Int(iomap.output.h) ÷ 2
        none, shift, alt = ModifierKeys(), ModifierKeys(shift = true), ModifierKeys(alt = true)
        # A press puts the caret at the character and starts a drag.
        down = read_intent(p, nothing, Intent(MouseDown(:left, x0 + 22, y, none; time = 0.0)), iomap).operation
        @test down isa CompoundOperation && length(down.operations) == 2
        @test selected(down.operations[1]) == place(2) && down.operations[2] isa StartDragOperation
        set_selection!(label, place(2))
        # Each move of the drag moves the moving end, also off the text, and the anchor stays.
        @test selected(read_intent(p, nothing, Intent(DragMove(x0 + 52, y; time = 0.0)), iomap).operation) == place(2, 5)
        @test selected(read_intent(p, nothing, Intent(DragMove(x0 - 40, y + 100; time = 0.0)), iomap).operation) ==
              place(0, 2; direction = :backward)
        @test selected(read_intent(p, nothing, Intent(DragEnd(x0 + 500, y; time = 0.0)), iomap).operation) == place(2, 10)
        # With Shift a press and a click move the moving end of the selection there.
        set_selection!(label, place(2))
        @test selected(read_intent(p, nothing, Intent(MouseDown(:left, x0 + 72, y, shift; time = 0.0)), iomap).operation.operations[1]) ==
              place(2, 7)
        @test selected(read_intent(p, nothing, Intent(MouseClick(:left, x0 + 72, y, 1, shift; time = 0.0)), iomap).operation) == place(2, 7)
        # A press with Ctrl answers nothing.
        @test read_intent(p, nothing, Intent(MouseDown(:left, x0 + 22, y, ModifierKeys(ctrl = true); time = 0.0)), iomap).operation === nothing

        # On a chip a plain press acts by its binding and starts no drag; a press with Alt does.
        chosen = ReplaceSelectionOperation(EmptyReference())
        binding = GestureBinding(MouseClickPattern(:left; modifiers = Symbol[]), (_, _, _) -> chosen;
                                 description = "Choose the chip", domain = "test")
        chip = WidgetLabel("open"; gestures = GestureBinding[binding])
        chip_io = print_document(p, nothing, chip, PrinterContext())
        cx = Int(unwrap_cell(getfield(only(chip_io.drawn).text, :x)))
        cy = Int(chip_io.output.h) ÷ 2
        @test read_intent(p, nothing, Intent(MouseDown(:left, cx + 12, cy, none; time = 0.0)), chip_io).operation === nothing
        alt_down = read_intent(p, nothing, Intent(MouseDown(:left, cx + 12, cy, alt; time = 0.0)), chip_io).operation
        @test alt_down isa CompoundOperation && selected(alt_down.operations[1]) == place(1)
    end

    @testset "an Alt+click puts the caret in the label of a button, and a plain click acts" begin
        p = WidgetButtonToGraphicsCanvas(WidgetTheme(); measure = _LABEL_CARET_MEASURE)
        pressed = Ref(0)
        button = WidgetButton("Save"; action = _ -> (pressed[] += 1))
        iomap = print_document(p, nothing, button, PrinterContext())
        caret = ConcreteReference(FieldReferenceStep("action"), ConcreteReference(FieldReferenceStep("label"),
                    ConcreteReference(RangeReferenceStep(2, 2), EmptyReference())))
        x, y = _label_caret_point(iomap, 22)
        # A plain click acts, and a move names the button as a whole.
        @test !(read_intent(p, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation isa ReplaceSelectionOperation)
        @test map_reference_backward(p, iomap, PointReferenceStep(x, y)) === nothing
        # An Alt+click and an Alt+double click answer the caret, and neither acts.
        for count in (1, 2)
            alt_answer = read_intent(p, nothing, Intent(MouseClick(:left, x, y, count, ModifierKeys(alt = true); time = 0.0)), iomap).operation
            @test alt_answer isa ReplaceSelectionOperation && strip_reference_types(alt_answer.path) == caret
        end
        # A plain press does not start a range, and a press with Alt does.
        plain_down = read_intent(p, nothing, Intent(MouseDown(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation
        @test !(plain_down isa CompoundOperation && any(op -> op isa StartDragOperation, plain_down.operations))
        alt_down = read_intent(p, nothing, Intent(MouseDown(:left, x, y, ModifierKeys(alt = true); time = 0.0)), iomap).operation
        @test alt_down isa CompoundOperation && strip_reference_types(alt_down.operations[1].path) == caret
        # A key moves the caret in the label, and a paste leaves the label.
        set_selection!(button, caret)
        moved = read_intent(p, nothing, Intent(KeyDown(:right, ModifierKeys(); time = 0.0)), iomap).operation
        @test moved isa ReplaceSelectionOperation && strip_reference_types(moved.path) ==
              ConcreteReference(FieldReferenceStep("action"), ConcreteReference(FieldReferenceStep("label"),
                  ConcreteReference(RangeReferenceStep(3, 3), EmptyReference())))
        @test !accepts_pasted_text(button.action)
        set_selection!(button, nothing)
        # The caret maps forward to its line, and the button draws it, and the band
        # of its label selected as a whole.
        place = map_reference_forward(p, iomap, caret)
        @test place !== nothing && find_reference_box(iomap.output, place; measure = _LABEL_CARET_MEASURE) !== nothing
        mark() = [e for e in iomap.output.elements if e isa GraphicsRect && Int(e.w) == 2]
        bands() = [e for e in iomap.output.elements if e isa GraphicsRect && is_color_equal(e.color, p.selected_color)]
        @test isempty(mark()) && isempty(bands())
        evaluate_operation((document = button,), ReplaceSelectionOperation(caret))
        @test length(mark()) == 1 && Int(only(mark()).x) == x - 2
        evaluate_operation((document = button,), ReplaceSelectionOperation(
            ConcreteReference(FieldReferenceStep("action"), ConcreteReference(FieldReferenceStep("label"), EmptyReference()))))
        @test length(bands()) == 1 && isempty(mark())
        # A button that shows only an icon records no line.
        @test isempty(print_document(p, nothing, WidgetButton(""; icon = :plus), PrinterContext()).drawn)
    end
    @testset "an Alt+click puts the caret in the label of a toolbar item, and a plain click acts" begin
        p = WidgetToolbarItemToGraphicsCanvas(WidgetTheme(); measure = _LABEL_CARET_MEASURE)
        item = WidgetToolbarItem(Action("Refresh"; callback = () -> nothing))
        iomap = print_document(p, nothing, item, PrinterContext())
        label = ConcreteReference(FieldReferenceStep("action"), ConcreteReference(FieldReferenceStep("label"), EmptyReference()))
        caret_at(k) = ConcreteReference(FieldReferenceStep("action"), ConcreteReference(FieldReferenceStep("label"),
                          ConcreteReference(RangeReferenceStep(k, k), EmptyReference())))
        @test read_intent(p, nothing, Intent(MouseClick(:left, 5, 5, ModifierKeys(); time = 0.0)), iomap).operation isa InvokeActionOperation
        _check_control_text(p, iomap, item, caret_at, label, !accepts_pasted_text(item.action))
        # An item that shows an icon records no line.
        @test isempty(print_document(p, nothing, WidgetToolbarItem(Action("Add"; icon = :plus)), PrinterContext()).drawn)
    end
    @testset "an Alt+click puts the caret in the text of an option of a toggle group, and a plain click picks" begin
        p = WidgetToggleGroupToGraphicsCanvas(WidgetTheme(); measure = _LABEL_CARET_MEASURE)
        group = WidgetToggleGroup(["By time", "By kind"])
        iomap = print_document(p, nothing, group, PrinterContext())
        @test length(iomap.drawn) == 2
        option(i) = ConcreteReference(FieldReferenceStep("options"), ConcreteReference(RangeReferenceStep(i - 1, i), EmptyReference()))
        caret_at(k) = ConcreteReference(FieldReferenceStep("options"), ConcreteReference(RangeReferenceStep(0, 1),
                          ConcreteReference(RangeReferenceStep(k, k), EmptyReference())))
        # The first option is the selected one, so a plain click on it picks nothing.
        _check_control_text(p, iomap, group, caret_at, option(1), !accepts_pasted_text(group, :options); line = 1)
        # The second option: a plain click picks it, and an Alt+click puts the caret in its text.
        x2, y2 = Int(unwrap_cell(getfield(iomap.drawn[2].text, :x))) + 12, Int(iomap.output.h) ÷ 2
        @test read_intent(p, nothing, Intent(MouseClick(:left, x2, y2, ModifierKeys(); time = 0.0)), iomap).operation isa ReplaceReferencedValueOperation
        second = read_intent(p, nothing, Intent(MouseClick(:left, x2, y2, ModifierKeys(alt = true); time = 0.0)), iomap).operation
        @test second isa ReplaceSelectionOperation && strip_reference_types(second.path) ==
              ConcreteReference(FieldReferenceStep("options"), ConcreteReference(RangeReferenceStep(1, 2),
                  ConcreteReference(RangeReferenceStep(1, 1), EmptyReference())))
        # The stepping look shows the selected option alone, and records it as that option.
        stepper = WidgetToggleGroup(["a", "b", "c"]; selected = 2, look = :step)
        step_iomap = print_document(p, nothing, stepper, PrinterContext())
        @test length(step_iomap.drawn) == 1 && strip_reference_types(only(step_iomap.drawn).part) == option(2)
    end
    @testset "an Alt+click puts the caret in the text of a link, and a plain click opens it" begin
        p = WidgetLinkToGraphicsCanvas(WidgetTheme(); measure = _LABEL_CARET_MEASURE)
        link = WidgetLink("notes.txt", EmptyReference())
        iomap = print_document(p, nothing, link, PrinterContext())
        content = ConcreteReference(FieldReferenceStep("content"), EmptyReference())
        caret_at(k) = ConcreteReference(FieldReferenceStep("content"),
                          ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))
        x, y = _label_caret_point(iomap, 22)
        @test !isnothing(read_intent(p, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation)
        _check_control_text(p, iomap, link, caret_at, content, !accepts_pasted_text(link, :content))
    end
end

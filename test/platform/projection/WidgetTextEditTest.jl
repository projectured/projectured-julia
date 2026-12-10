using ProjecturedKernel.EventModule: KeyPress, MouseScroll
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.SelectionModule: get_selection, set_selection!
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, GraphicsViewport,
    find_reference_box
using ProjecturedPlatform.StyleModule: FixedMeasure, Inset, Point2D, StyleFont,
    color_default, color_red, make_scaled_theme
using ProjecturedPlatform.TextModule: ReplaceTextRangeOperation, TextBlock, TextLine,
    TextRangeReferenceStep, TextString, TextToGraphics, get_flat_string
using ProjecturedPlatform.WidgetModule: WidgetText, WidgetTextarea, WidgetTheme,
    WidgetToGraphics, make_numeric_validator

mutable struct _WidgetTextMockEditor
    document::Any
end

# A language of the tests: its first character is red.
ProjecturedPlatform.WidgetModule.compute_code_pieces(::Val{:widget_text_test_code}, text::AbstractString, appearance) =
    isempty(text) ? Tuple{Int,Any}[(0, nothing)] : Tuple{Int,Any}[(1, color_red), (length(text) - 1, nothing)]

# `place`, a path in the output that ends in a range of the text of a
# `GraphicsText`, without the range and the field `text`: the path of the text.
function _drop_steps_after_text(place)
    steps = collect(get_reference_steps(strip_reference_types(place)))
    foldr(ConcreteReference, steps[1:(end - 2)]; init = EmptyReference())
end

function test_widget_text_editing()

_font = StyleFont("Ubuntu Mono", 20)
_stub = FixedMeasure(10, 18, 6, 0)

# An editable WidgetText: content is a TextBlock recursed through the Text domain.
function _doc()
    content = TextBlock(TextLine(TextString("edit me", _font, color_default)))
    WidgetText(content)
end

# Combined renderer: widget nodes via WidgetToGraphics, the recursed TextBlock via
# TextToGraphics.
function _proj()
    w2g = WidgetToGraphics(; measure=_stub)
    RecursiveProjection(TypeDispatchingProjection(vcat(
        w2g.dispatch,
        Pair{Type,Any}[TextBlock => TextToGraphics(measure=_stub)],
    )))
end

# `content` + flat text caret at offset n — a cursor at char n inside the widget's
# single-span text (flat offset == char index for one span).
_cursor(n) = ConcreteReference(FieldReferenceStep("content"),
    ConcreteReference(TextRangeReferenceStep(n, n), EmptyReference()))

@testset "WidgetText recurses Document content and renders to graphics" begin
    doc = _doc()
    iomap = print_document(_proj(), nothing, doc, PrinterContext())
    @test iomap.output isa GraphicsCanvas
end

@testset "a WidgetText has the control padding of the theme, unless it gives its own" begin
    # The same text with the default padding and with none: the default adds the
    # room of the theme's control padding, left and right at the sides and top
    # and bottom above and below, and a padding the document gives is kept.
    padding = make_scaled_theme(WidgetTheme()).control_padding
    extent(document) = (output = print_document(_proj(), nothing, document, PrinterContext()).output;
                        (Int(output.w), Int(output.h)))
    padded, bare = extent(WidgetText("edit me")), extent(WidgetText("edit me"; padding = Inset(0, 0, 0, 0)))
    @test padded .- bare == (padding.left[] + padding.right[], padding.top[] + padding.bottom[])
end

@testset "typing into a WidgetText edits via the Text domain, re-rooted at content" begin
    doc = _doc()
    set_selection!(doc, _cursor(3))            # cursor after "edi"
    iomap = print_document(_proj(), nothing, doc, PrinterContext())

    op = read_intent(_proj(), nothing, Intent(KeyPress('X', "X", ModifierKeys(); time = 0.0)), iomap).operation
    @test op isa ReplaceStringRangeOperation
    # The widget prepended `content` to the Text-domain reference.
    @test op.reference.head == FieldReferenceStep("content")

    evaluate_operation(_WidgetTextMockEditor(doc), op)
    @test doc.content.elements[1].elements[1].content == "ediXt me"
end

@testset "a field of code draws a run for each piece on its lines, and its edits stay ranges of its content" begin
    doc = WidgetText("abc"; language = :widget_text_test_code)
    set_selection!(doc, ConcreteReference(FieldReferenceStep("content"),
                                          ConcreteReference(RangeReferenceStep(2, 2), EmptyReference())))
    iomap = print_document(_proj(), nothing, doc, PrinterContext())
    runs = collect(only(iomap.content_iomap.input.viewed.elements).elements)
    @test [run.content for run in runs] == ["a", "bc"]
    @test runs[1].font_color == color_red
    op = read_intent(_proj(), nothing, Intent(KeyPress('X', "X", ModifierKeys(); time = 0.0)), iomap).operation
    @test op isa ReplaceStringRangeOperation
    @test strip_reference_types(op.reference) == ConcreteReference(FieldReferenceStep("content"),
        ConcreteReference(RangeReferenceStep(2, 2), EmptyReference()))
    # A piece that holds a break ends a line: "a" and "b" on the first line, "cd" on
    # the second, and a key on the second line edits the range of the content.
    lines_doc = WidgetText("ab\ncd"; language = :widget_text_test_code)
    set_selection!(lines_doc, ConcreteReference(FieldReferenceStep("content"),
                                                ConcreteReference(RangeReferenceStep(4, 4), EmptyReference())))
    lines_iomap = print_document(_proj(), nothing, lines_doc, PrinterContext())
    @test [[run.content for run in line.elements] for line in lines_iomap.content_iomap.input.viewed.elements] ==
          [["a", "b"], ["cd"]]
    typed = read_intent(_proj(), nothing, Intent(KeyPress('X', "X", ModifierKeys(); time = 0.0)), lines_iomap).operation
    @test strip_reference_types(typed.reference) == ConcreteReference(FieldReferenceStep("content"),
        ConcreteReference(RangeReferenceStep(4, 4), EmptyReference()))
    # An empty field of code is one line with one empty run.
    empty = print_document(_proj(), nothing, WidgetText(""; language = :widget_text_test_code), PrinterContext())
    @test [run.content for run in only(empty.content_iomap.input.viewed.elements).elements] == [""]
end

@testset "an empty field shows its placeholder below its caret, and a press puts the caret at its start" begin
    doc = WidgetText(""; placeholder = "age > 30")
    iomap = print_document(_proj(), nothing, doc, PrinterContext())
    find_placeholder() = findfirst(e -> e isa GraphicsText && e.text == "age > 30", collect(iomap.output.elements))
    k = find_placeholder()
    @test k !== nothing
    @test iomap.output.elements[k].color != color_default
    # The content, which holds the caret, draws after it, and the box is as wide as it.
    @test findfirst(e -> e isa GraphicsCanvas, collect(iomap.output.elements)) > k
    @test iomap.output.w >= 8 * 10
    op = read_intent(_proj(), nothing, Intent(MouseClick(:left, 60, 5, 1, ModifierKeys(); time = 0.0)), iomap).operation
    @test op isa ReplaceSelectionOperation
    @test strip_reference_types(op.path) == ConcreteReference(FieldReferenceStep("content"),
        ConcreteReference(RangeReferenceStep(0, 0), EmptyReference()))
    # A field with a text shows no placeholder.
    doc.content = "a"
    @test find_placeholder() === nothing
    doc.content = ""
    @test find_placeholder() !== nothing
end

@testset "a disabled WidgetText accepts no edits" begin
    content = TextBlock(TextLine(TextString("edit me", _font, color_default)))
    doc = WidgetText(content; enabled=false)
    set_selection!(doc, _cursor(3))
    iomap = print_document(_proj(), nothing, doc, PrinterContext())
    @test iomap.output isa GraphicsCanvas                      # still renders
    @test read_intent(_proj(), nothing, Intent(KeyPress('X', "X", ModifierKeys(); time = 0.0)), iomap).operation === nothing
    @test doc.content.elements[1].elements[1].content == "edit me"         # value unchanged
end

@testset "backspace and arrow navigation are re-rooted at content too" begin
    doc = _doc()
    set_selection!(doc, _cursor(4))            # cursor after "edit"
    iomap = print_document(_proj(), nothing, doc, PrinterContext())

    bs = read_intent(_proj(), nothing, Intent(KeyDown(:backspace, ModifierKeys(); time = 0.0)), iomap).operation
    @test bs isa ReplaceStringRangeOperation
    @test bs.reference.head == FieldReferenceStep("content")
    evaluate_operation(_WidgetTextMockEditor(doc), bs)
    @test doc.content.elements[1].elements[1].content == "edi me"

    iomap2 = print_document(_proj(), nothing, doc, PrinterContext())
    arrow = read_intent(_proj(), nothing, Intent(KeyDown(:left, ModifierKeys(); time = 0.0)), iomap2).operation
    @test arrow isa ReplaceSelectionOperation
    @test arrow.path.head == FieldReferenceStep("content")
end

# Each drawn text and where it starts, in the frame the widget is placed in.
function _drawn_texts(canvas, ox = 0, oy = 0, found = Tuple{String,Int,Int}[])
    x = ox + Int(canvas.x); y = oy + Int(canvas.y)
    for element in canvas.elements
        if element isa GraphicsText
            push!(found, (String(element.text), x + Int(element.x), y + Int(element.y)))
        elseif element isa GraphicsCanvas
            _drawn_texts(element, x, y, found)
        end
    end
    found
end

@testset "a WidgetTextarea edits its text, and Return breaks the line" begin
    content = TextBlock(TextLine(TextString("one two", _font, color_default)))
    doc = WidgetTextarea(content; position = Point2D(40, 40), rows = 3)
    set_selection!(doc, _cursor(3))            # cursor after "one"
    iomap = print_document(_proj(), nothing, doc, PrinterContext())

    typed = read_intent(_proj(), nothing, Intent(KeyPress('X', "X", ModifierKeys(); time = 0.0)), iomap).operation
    @test typed isa ReplaceStringRangeOperation
    @test typed.reference.head == FieldReferenceStep("content")
    broken = read_intent(_proj(), nothing, Intent(KeyPress('\n'; time = 0.0)), iomap).operation
    @test broken isa ReplaceTextRangeOperation
    @test broken.replacement == "\n"
    @test broken.reference.head == FieldReferenceStep("content")
    # A textarea holds many lines, so Tab indents its line: spaces up to the next
    # stop of 4 columns, an edit of the lines that stays flat.
    tab = read_intent(_proj(), nothing, Intent(KeyPress('\t'; time = 0.0)), iomap).operation
    @test tab isa ReplaceTextRangeOperation && tab.changes_indentation && tab.replacement == " "
    @test tab.reference.head == FieldReferenceStep("content")

    evaluate_operation(_WidgetTextMockEditor(doc), broken)
    @test [get_flat_string(line) for line in doc.content.elements] == ["one", " two"]
    # The two lines are drawn one below the other.
    lines = [(text, y) for (text, _, y) in _drawn_texts(iomap.output) if !isempty(strip(text))]
    @test any(line -> occursin("one", line[1]), lines)
    @test any(line -> occursin("two", line[1]), lines)
    one_y = first(y for (text, y) in lines if occursin("one", text))
    two_y = first(y for (text, y) in lines if occursin("two", text))
    @test two_y > one_y

    # A press on the drawn second line puts the caret into that line. The test is
    # the window: the press is in the frame of the textarea's own canvas.
    _, x, y = first(t for t in _drawn_texts(iomap.output) if occursin("two", t[1]))
    click = read_intent(_proj(), nothing, Intent(MouseClick(:left, x + 25 - Int(iomap.output.x), y + 4 - Int(iomap.output.y),
                                                   ModifierKeys(); time = 0.0)), iomap).operation
    @test click isa ReplaceSelectionOperation
    @test click.path.head == FieldReferenceStep("content")
    @test click.path.tail.head isa TextRangeReferenceStep
    @test click.path.tail.head.start > 4       # past "one" and the line break
end

# A caret in a plain string is a range of the `content` field itself.
_plain_cursor(n) = ConcreteReference(FieldReferenceStep("content"),
    ConcreteReference(RangeReferenceStep(n, n), EmptyReference()))

# The caret a widget holds, with the node types of the path left out.
_held_caret(widget) = strip_reference_types(widget.selection)

@testset "a disabled WidgetTextarea takes no edit" begin
    content = TextBlock(TextLine(TextString("one", _font, color_default)))
    off = WidgetTextarea(content; enabled = false)
    set_selection!(off, _cursor(1))
    iomap = print_document(_proj(), nothing, off, PrinterContext())
    @test read_intent(_proj(), nothing, Intent(KeyPress('X', "X", ModifierKeys(); time = 0.0)), iomap).operation === nothing
    @test read_intent(_proj(), nothing, Intent(KeyPress('\n'; time = 0.0)), iomap).operation === nothing
    @test read_intent(_proj(), nothing, Intent(MouseClick(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation === nothing
    @test off.content.elements[1].elements[1].content == "one"

    plain = WidgetTextarea("one\ntwo"; enabled = false)
    set_selection!(plain, _plain_cursor(1))
    plain_iomap = print_document(_proj(), nothing, plain, PrinterContext())
    @test read_intent(_proj(), nothing, Intent(KeyPress('X', "X", ModifierKeys(); time = 0.0)), plain_iomap).operation === nothing
    @test plain.content == "one\ntwo"
end

@testset "a WidgetText of a plain string edits the string" begin
    doc = WidgetText("edit me")
    iomap = print_document(_proj(), nothing, doc, PrinterContext())
    # With no caret the string is drawn whole, and a key has nowhere to go.
    @test occursin("edit me", join(text for (text, _, _) in _drawn_texts(iomap.output)))
    @test read_intent(_proj(), nothing, Intent(KeyPress('X', "X", ModifierKeys(); time = 0.0)), iomap).operation === nothing

    # A press puts the caret into the string, under the pointer.
    _, x, y = first(t for t in _drawn_texts(iomap.output) if startswith(t[1], "edit"))
    click = read_intent(_proj(), nothing, Intent(MouseClick(:left, x + 32, y + 4, ModifierKeys(); time = 0.0)), iomap).operation
    @test click isa ReplaceSelectionOperation
    @test click.path == _plain_cursor(3)
    evaluate_operation(_WidgetTextMockEditor(doc), click)
    @test _held_caret(doc) == _plain_cursor(3)

    # A typed letter is a string edit of the field, and the caret moves past it.
    typed = read_intent(_proj(), nothing, Intent(KeyPress('X', "X", ModifierKeys(); time = 0.0)), iomap).operation
    @test typed isa ReplaceStringRangeOperation
    @test typed.reference == _plain_cursor(3)
    evaluate_operation(_WidgetTextMockEditor(doc), typed)
    @test doc.content == "ediXt me"
    @test _held_caret(doc) == _plain_cursor(4)
    @test occursin("ediXt me", join(text for (text, _, _) in _drawn_texts(iomap.output)))

    # Backspace and an arrow go through the text domain too.
    erased = read_intent(_proj(), nothing, Intent(KeyDown(:backspace, ModifierKeys(); time = 0.0)), iomap).operation
    evaluate_operation(_WidgetTextMockEditor(doc), erased)
    @test doc.content == "edit me"
    moved = read_intent(_proj(), nothing, Intent(KeyDown(:left, ModifierKeys(); time = 0.0)), iomap).operation
    @test moved isa ReplaceSelectionOperation && moved.path == _plain_cursor(2)

    # A field is one line: Return breaks no line, and goes on to the bindings
    # around the field.
    @test read_intent(_proj(), nothing, Intent(KeyPress('\n'; time = 0.0)), iomap).operation === nothing
    @test doc.content == "edit me"

    # A validator sees the edit of a plain string as it sees any other.
    digits = WidgetText("12"; validator = make_numeric_validator())
    set_selection!(digits, _plain_cursor(2))
    digits_iomap = print_document(_proj(), nothing, digits, PrinterContext())
    @test read_intent(_proj(), nothing, Intent(KeyPress('a', "a", ModifierKeys(); time = 0.0)), digits_iomap).operation === nothing
    @test read_intent(_proj(), nothing, Intent(KeyPress('3', "3", ModifierKeys(); time = 0.0)), digits_iomap).operation isa
          ReplaceStringRangeOperation
end

@testset "a WidgetTextarea of a plain string edits the string, and Return breaks the line" begin
    doc = WidgetTextarea("one two"; rows = 3)
    set_selection!(doc, _plain_cursor(3))
    iomap = print_document(_proj(), nothing, doc, PrinterContext())
    broken = read_intent(_proj(), nothing, Intent(KeyPress('\n'; time = 0.0)), iomap).operation
    @test broken isa ReplaceStringRangeOperation
    @test broken.replacement == "\n"
    evaluate_operation(_WidgetTextMockEditor(doc), broken)
    @test doc.content == "one\n two"
    lines = [(text, y) for (text, _, y) in _drawn_texts(iomap.output) if !isempty(strip(text))]
    one_y = first(y for (text, y) in lines if occursin("one", text))
    two_y = first(y for (text, y) in lines if occursin("two", text))
    @test two_y > one_y
end

@testset "a caret in a plain value maps forward to its character, and the value as a whole to its text" begin
    proj = _proj()
    field = WidgetText("Survey")
    iomap = print_document(proj, proj, field, PrinterContext())
    content = ConcreteReference(FieldReferenceStep("content"), EmptyReference())
    caret = ConcreteReference(FieldReferenceStep("content"), ConcreteReference(RangeReferenceStep(3, 3), EmptyReference()))
    place = map_reference_forward(iomap.projection, iomap, annotate_reference_types(field, caret))
    @test place !== nothing
    # The place is the caret before the fourth character of the line of the text.
    @test last(get_reference_steps(strip_reference_types(place))) == RangeReferenceStep(3, 3)
    @test evaluate_reference(iomap.output, _drop_steps_after_text(place)) isa GraphicsText
    whole = map_reference_forward(iomap.projection, iomap, annotate_reference_types(field, content))
    @test whole !== nothing && find_reference_box(iomap.output, whole; measure = _stub) !== nothing
end

# The viewport that cuts the text of `widget`, as the rect `(x, y, width, height)`
# in the frame of the widget, and the IO map of the print.
function _print_cut_text(proj, widget)
    iomap = print_document(proj, proj, widget, PrinterContext())
    view = only(element for element in iomap.output.elements if element isa GraphicsViewport)
    (iomap, (Int(view.x), Int(view.y), Int(view.w), Int(view.h)))
end

# The box of the caret of `widget` in the frame of the widget, as it is drawn.
function _find_drawn_caret(iomap, widget)
    place = map_reference_forward(iomap.projection, iomap, annotate_reference_types(widget, get_selection(widget)))
    find_reference_box(iomap.output, place; measure = _stub)
end

# Each drawn text and where it starts in the frame of `canvas`, also inside a
# viewport, whose content canvas moves its text by its own place.
function _drawn_texts_in_views(node, ox = 0, oy = 0, found = Tuple{String,Int,Int}[])
    if node isa GraphicsViewport
        _drawn_texts_in_views(node.content, ox + Int(node.x), oy + Int(node.y), found)
    elseif node isa GraphicsCanvas
        x = ox + Int(node.x); y = oy + Int(node.y)
        for element in node.elements
            element isa GraphicsText ? push!(found, (String(element.text), x + Int(element.x), y + Int(element.y))) :
                                       _drawn_texts_in_views(element, x, y, found)
        end
    end
    found
end

@testset "a field narrower than its text cuts the text and keeps the caret in view" begin
    proj = _proj()
    # Thirty characters of 10 pixels in a field of 60.
    doc = WidgetText("abcdefghijklmnopqrstuvwxyz0123"; width = 60)
    editor = _WidgetTextMockEditor(doc)
    set_selection!(doc, _plain_cursor(30))
    iomap, (left, _, width, _) = _print_cut_text(proj, doc)
    caret = _find_drawn_caret(iomap, doc)
    # The caret at the end of the text shows at the right edge of the field.
    @test left + width - 10 <= caret.x <= left + width
    # A step to the left moves the caret one character, and the text stays.
    evaluate_operation(editor, read_intent(proj, nothing, Intent(KeyDown(:left, ModifierKeys(); time = 0.0)), iomap).operation)
    iomap, _ = _print_cut_text(proj, doc)
    @test _find_drawn_caret(iomap, doc).x == caret.x - 10
    # Home shows the start of the text, with the caret at the left edge.
    evaluate_operation(editor, read_intent(proj, nothing, Intent(KeyDown(:home, ModifierKeys(); time = 0.0)), iomap).operation)
    iomap, _ = _print_cut_text(proj, doc)
    @test _find_drawn_caret(iomap, doc).x == left
end

@testset "a text area of two rows cuts its other lines and shows the line of its caret" begin
    proj = _proj()
    lines = ["line $i" for i in 1:10]
    text = join(lines, "\n")
    doc = WidgetTextarea(text; rows = 2)
    set_selection!(doc, _plain_cursor(length(text)))
    iomap, (_, top, _, height) = _print_cut_text(proj, doc)
    # The area is two lines tall, and the last line, which holds the caret, is
    # drawn inside it.
    @test height == 2 * 24
    _, _, y = only(t for t in _drawn_texts_in_views(iomap.output) if t[1] == "line 10")
    @test top <= y < top + height
end

# The turns of the wheel at `(x, y)` that move the text of `widget`, one by one, until
# a turn moves nothing; the IO map of the last print.
function _turn_wheel_to_end!(proj, editor, widget, iomap, dx, dy, x, y)
    for second in 1:20
        operation = read_intent(proj, nothing, Intent(MouseScroll(dx, dy, x, y; time = Float64(second))), iomap).operation
        operation === nothing && return iomap
        evaluate_operation(editor, operation)
        iomap, _ = _print_cut_text(proj, widget)
    end
    iomap
end

@testset "a horizontal turn of the wheel scrolls a cut field and leaves its caret, and a key shows the caret again" begin
    proj = _proj()
    doc = WidgetText("abcdefghijklmnopqrstuvwxyz0123"; width = 60)
    editor = _WidgetTextMockEditor(doc)
    set_selection!(doc, _plain_cursor(30))
    iomap, (left, top, width, _) = _print_cut_text(proj, doc)
    x, y = left + 5, top + 5
    # A vertical turn goes on to the pane around the field, and Ctrl and the wheel zoom.
    @test read_intent(proj, nothing, Intent(MouseScroll(0, 1, x, y; time = 0.0)), iomap).operation === nothing
    @test read_intent(proj, nothing, Intent(MouseScroll(1, 0, x, y, ModifierKeys(; ctrl = true); time = 0.0)), iomap).operation === nothing
    # A turn toward the start moves the text, and the caret at the end stays there,
    # out of the view.
    start = iomap.scroll.offset[1]
    evaluate_operation(editor, read_intent(proj, nothing, Intent(MouseScroll(1, 0, x, y; time = 0.0)), iomap).operation)
    iomap, _ = _print_cut_text(proj, doc)
    @test iomap.scroll.offset[1] < start
    @test strip_reference_types(get_selection(doc)) == _plain_cursor(30)
    @test _find_drawn_caret(iomap, doc).x > left + width
    # At the start of the text a turn moves nothing, and goes on.
    iomap = _turn_wheel_to_end!(proj, editor, doc, iomap, 1, 0, x, y)
    @test iomap.scroll.offset[1] == 0
    # A step to the left moves the caret, and the text moves to show it again.
    evaluate_operation(editor, read_intent(proj, nothing, Intent(KeyDown(:left, ModifierKeys(); time = 30.0)), iomap).operation)
    iomap, _ = _print_cut_text(proj, doc)
    @test left <= _find_drawn_caret(iomap, doc).x <= left + width
    # A turn is no edit, so a disabled field scrolls too.
    disabled = WidgetText("abcdefghijklmnopqrstuvwxyz0123"; width = 60, enabled = false)
    iomap, _ = _print_cut_text(proj, disabled)
    @test read_intent(proj, nothing, Intent(MouseScroll(-1, 0, x, y; time = 0.0)), iomap).operation !== nothing
end

@testset "after a turn of the wheel a key shows the caret again, also in a text document and at a caret that stays" begin
    proj = _proj()
    text = "abcdefghijklmnopqrstuvwxyz0123"
    # The editor changes the path of the caret of a text document in place.
    doc = WidgetText(TextBlock(TextLine(TextString(text, _font, color_default))); width = 60)
    editor = _WidgetTextMockEditor(doc)
    set_selection!(doc, _cursor(30))
    iomap, (left, top, _, _) = _print_cut_text(proj, doc)
    iomap = _turn_wheel_to_end!(proj, editor, doc, iomap, 1, 0, left + 5, top + 5)
    @test iomap.scroll.offset[1] == 0
    evaluate_operation(editor, read_intent(proj, nothing, Intent(KeyDown(:left, ModifierKeys(); time = 30.0)), iomap).operation)
    iomap, _ = _print_cut_text(proj, doc)
    @test iomap.scroll.offset[1] >= 290 - 60
    # A Delete keeps the caret where it is, and shows it.
    plain = WidgetText(text; width = 60)
    editor = _WidgetTextMockEditor(plain)
    set_selection!(plain, _plain_cursor(25))
    iomap, _ = _print_cut_text(proj, plain)
    iomap = _turn_wheel_to_end!(proj, editor, plain, iomap, 1, 0, left + 5, top + 5)
    @test iomap.scroll.offset[1] == 0
    evaluate_operation(editor, read_intent(proj, nothing, Intent(KeyDown(:delete, ModifierKeys(); time = 30.0)), iomap).operation)
    iomap, _ = _print_cut_text(proj, plain)
    @test plain.content == "abcdefghijklmnopqrstuvwxy0123"
    @test iomap.scroll.offset[1] >= 250 - 60
end

@testset "a turn of the wheel scrolls the lines of a cut text area, and goes on at its end" begin
    proj = _proj()
    doc = WidgetTextarea(join(["line $i" for i in 1:10], "\n"); rows = 2)
    editor = _WidgetTextMockEditor(doc)
    set_selection!(doc, _plain_cursor(0))
    iomap, (left, top, _, height) = _print_cut_text(proj, doc)
    x, y = left + 5, top + 5
    shown_lines(iomap) = [t[1] for t in _drawn_texts_in_views(iomap.output) if top <= t[3] < top + height]
    # At the start a turn up goes on to the pane around the area.
    @test read_intent(proj, nothing, Intent(MouseScroll(0, 1, x, y; time = 0.0)), iomap).operation === nothing
    # A turn down shows the next lines, and the caret on the first line stays there.
    evaluate_operation(editor, read_intent(proj, nothing, Intent(MouseScroll(0, -1, x, y; time = 0.0)), iomap).operation)
    iomap, _ = _print_cut_text(proj, doc)
    @test iomap.scroll.offset[2] > 0
    @test !("line 1" in shown_lines(iomap))
    @test strip_reference_types(get_selection(doc)) == _plain_cursor(0)
    # The turns stop at the last line.
    iomap = _turn_wheel_to_end!(proj, editor, doc, iomap, 0, -1, x, y)
    @test iomap.scroll.offset[2] == iomap.scroll.room[2] > 0
    @test "line 10" in shown_lines(iomap)
end

end # test_widget_text_editing

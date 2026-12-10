
using ProjecturedKernel.EventModule: KeyPress
using ProjecturedKernel.GestureBindingModule: read_bound_gesture
using ProjecturedKernel.OperationModule: operation_reference, reroot_reference
using ProjecturedKernel.SelectionModule: set_selection!
using ProjecturedPlatform: TextModule
using ProjecturedPlatform.StyleModule: ImageMemory, StyleFont, StyleText, color_blue,
    color_default, color_red, color_solarized_gray, color_white
using ProjecturedPlatform.TextModule: ReplaceTextRangeOperation, TextBlock,
    TextColumnReferenceStep, TextGraphics, TextLine, TextRangeReferenceStep,
    TextSpanReferenceStep, TextString, append_text!, changes_lines, get_flat_caret,
    get_flat_length, get_flat_offsets, get_flat_range, get_flat_selection, get_flat_string,
    make_text_block

function test_text()
@testset "ReactiveText" begin

s1 = TextString("hello", StyleFont("Ubuntu Mono", 20; weight = 700), color_red)
@test s1.content == "hello"
@test s1.font == StyleFont("Ubuntu Mono", 20; weight = 700)
@test s1.font_color == color_red

s1.content = "hi"
@test s1.content == "hi"

st = TextLine(
    TextString("aaa", StyleFont("Ubuntu Mono", 20; weight = 700), color_red),
    TextString("bbb", StyleFont("Ubuntu Mono", 20), color_blue),
)
@test length(st.elements) == 2
@test st.elements[1].content == "aaa"

push!(st.elements, TextString("ccc", StyleFont("Ubuntu Mono", 20), color_default))
@test length(st.elements) == 3

deleteat!(st.elements, 2)
@test length(st.elements) == 2
@test st.elements[2].content == "ccc"

# computed text
counter = Cell(0)
dyn_span = TextString(() -> "n=$(counter[])", StyleFont("Ubuntu Mono", 20), color_white)
@test dyn_span.content == "n=0"
counter[] = 5
@test dyn_span.content == "n=5"

end # @testset "ReactiveText"

@testset "TextGraphics inline image span" begin

img = ImageMemory(nothing)
g = TextGraphics(img, 64, 48)
@test g.content === img
@test g.width == 64
@test g.height == 48

# Mixes cleanly with TextStrings inside a TextLine; length / getindex hold.
st = TextLine(
    TextString("ab", StyleFont("Ubuntu Mono", 20), color_red),
    TextGraphics(ImageMemory(nothing), 24, 24),
    TextString("cd", StyleFont("Ubuntu Mono", 20), color_blue),
)
@test length(st.elements) == 3
@test st.elements[1].content == "ab"
@test st.elements[2] isa TextGraphics
@test st.elements[2].width == 24
@test st.elements[3].content == "cd"

end # @testset "TextGraphics inline image span"

@testset "TextLine: line-structured blocks" begin

# A block of lines. The break a line implies is a *separator*, so two lines carry
# one break: line 2 starts at 11 ("hello world") + 1.
mkblock() = TextBlock(TextLine(TextString("hello"), TextString(" world")),
                      TextLine(TextString("second"); indentation = 2))

block = mkblock()
@test length(block.elements) == 2
@test block.elements[2].indentation == 2
@test get_flat_length(block.elements[1]) == 11        # the line's own spans, no break
@test get_flat_length(block.elements[2]) == 8         # 2 indent + "second"
@test get_flat_offsets(block) == [0, 12]

# The flat offsets must agree with the characters the renderers actually emit —
# indentation included, one break between lines. Anything mapping the character
# stream back to a span (the console highlight, SelectionInverting) relies on it.
@test get_flat_offsets(block)[2] + block.elements[2].indentation ==
      length("hello world\n  ")

# The caret is a flat offset in the break/indentation-aware stream. `fb(path, k)`
# is the flat offset of char `k` in the span at the structural `path` — the shape
# the old `content{c}` cursor named; the selection is now a flat `TextRangeReferenceStep`.
fb(path, k) = TextModule.get_flat_base(mkblock(), path) + k
caret(f)    = set_selection!(mkblock(), TextModule.make_flat_caret_reference(f))
# flat offset carried by a caret op / ref
cflat(x)    = (r = strip_reference_types(x isa ReplaceSelectionOperation ? x.path : x);
               (r.head::TextRangeReferenceStep).start)

# The caret at the start of the indented line sits after the indent, not before.
@test fb(Int[2, 1], 0) == 14
@test get_flat_selection(caret(fb(Int[2, 1], 0))) == (14, 14, true)

# The flat offset of span 2 of line 1 is the length of span 1; a boundary offset
# resolves canonically to the earlier span's end (direction-independent).
b = caret(fb(Int[1, 2], 0))
@test get_flat_selection(b) == (5, 5, true)
@test TextModule.get_flat_cursor_coordinate(b) == (span = [1, 1], char = 5)

# Character motion is `± 1` in the flat stream. Every offset — including the break
# and the indentation gap between the lines — is now a valid caret rest (those
# positions are deletable), so motion no longer skips them.
motion(f, key) = cflat(read_bound_gesture(caret(f), KeyDown(key, ModifierKeys(); time = 0.0)))
@test motion(fb(Int[1, 1], 2), :right) == fb(Int[1, 1], 3)   # 2 → 3
@test motion(fb(Int[1, 1], 5), :right) == fb(Int[1, 2], 1)   # 5 → 6, into span 2
@test motion(fb(Int[1, 2], 6), :right) == 12                 # 11 → 12, onto the break gap
@test motion(fb(Int[2, 1], 0), :left)  == 13                 # 14 → 13, into the indent gap

# Bare End is geometry — TextToGraphics owns it, the domain table has no binding.
@test read_bound_gesture(caret(fb(Int[1, 1], 0)), KeyDown(:end, ModifierKeys(); time = 0.0)) === nothing
# Ctrl+End reaches the flat end; Ctrl+Left is word-wise.
@test cflat(read_bound_gesture(caret(fb(Int[1, 1], 0)), KeyDown(:end, ModifierKeys(; ctrl = true); time = 0.0))) ==
      fb(Int[2, 1], 6)
@test cflat(read_bound_gesture(caret(fb(Int[1, 2], 6)), KeyDown(:left, ModifierKeys(; ctrl = true); time = 0.0))) ==
      fb(Int[1, 2], 1)

# Typing edits that line's own span (a flat ReplaceTextRangeOperation, lowered to a
# span edit as it threads up), and the caret advances past the insert.
b = caret(fb(Int[2, 1], 6))
op = read_bound_gesture(b, KeyPress('!'; time = 0.0))
@test op isa ReplaceTextRangeOperation
# The pair registers the flat edit, so the catch-all of the kernel reroots it.
outer = (FieldReferenceStep("outer"),)
@test operation_reference(op) === op.reference
@test reroot_operation(op, outer).reference == reroot_reference(op.reference, outer)
@test reroot_operation(op, outer).replacement == op.replacement
evaluate_operation((document = b,), op)
@test b.elements[2].elements[1].content == "second!"
@test get_flat_selection(b) == (21, 21, true)

# Backspace at the start of the text of a line removes the break and the
# indentation before it, so the two lines join, and the caret stands at the seam.
bb  = caret(fb(Int[2, 1], 0))
bop = read_bound_gesture(bb, KeyDown(:backspace, ModifierKeys(); time = 0.0))
@test bop isa ReplaceTextRangeOperation
@test strip_reference_types(bop.reference).head == TextRangeReferenceStep(11, 14)
evaluate_operation((document = bb,), bop)
@test length(bb.elements) == 1
@test get_flat_string(bb) == "hello worldsecond"
@test get_flat_selection(bb) == (11, 11, true)

# Enter splits the line at the caret; the new line takes the indentation of the
# line, and the text after the caret.
be  = caret(fb(Int[1, 1], 3))
eop = read_bound_gesture(be, KeyPress('\n'; time = 0.0))
@test eop isa ReplaceTextRangeOperation && eop.replacement == "\n"
evaluate_operation((document = be,), eop)
@test [get_flat_length(line) for line in be.elements] == [3, 8, 8]
@test get_flat_string(be) == "hel\nlo world\n  second"
@test get_flat_selection(be) == (4, 4, true)

# A block of two lines: the break before the second counts one flat char.
flat = set_selection!(TextBlock(TextLine(TextString("ab")), TextLine(TextString("cd"))),
                      TextModule.make_flat_caret_reference(4))   # char 1 of "cd" → flat 4
@test get_flat_offsets(flat) == [0, 3]
@test get_flat_selection(flat) == (4, 4, true)
@test TextModule.get_flat_cursor_coordinate(flat) == (span = [2, 1], char = 1)
@test cflat(read_bound_gesture(flat, KeyDown(:left, ModifierKeys(); time = 0.0))) == 3

end # @testset "TextLine: line-structured blocks"

@testset "make_text_block gives a line for each line of a string" begin

style = StyleText(StyleFont("Ubuntu Mono", 20), color_red)
runs(block) = [[span.content for span in line.elements] for line in block.elements]
objects(block) = [line for line in block.elements]

# Each line holds one run in the style, an empty line an empty run, and the flat
# string is the string.
for content in ("ab\n\ncd", "", "a\n", "\nb", "one")
    block = make_text_block(content, style)
    @test all(line -> line isa TextLine, block.elements)
    @test runs(block) == [[String(text)] for text in split(content, '\n')]
    @test get_flat_string(block) == content
    @test get_flat_length(block) == length(content)
end
block = make_text_block("ab\ncd", style)
@test block.elements[2].elements[1].font == style.font
@test block.elements[2].elements[1].font_color == style.color

# From a function, a line whose text did not change keeps its object: the head and
# the tail; the lines between are new.
source = Cell("one\ntwo\nthree")
block = make_text_block(() -> source[], style)
before = objects(block)
source[] = "one\nTWO\nthree"
after = objects(block)
@test runs(block) == [["one"], ["TWO"], ["three"]]
@test after[1] === before[1] && after[3] === before[3]
@test after[2] !== before[2]

source[] = "one\nTWO\nnew\nthree"
inserted = objects(block)
@test runs(block) == [["one"], ["TWO"], ["new"], ["three"]]
@test inserted[1] === after[1] && inserted[2] === after[2] && inserted[4] === after[3]

source[] = "one\nthree"
removed = objects(block)
@test runs(block) == [["one"], ["three"]]
@test removed[1] === inserted[1] && removed[2] === inserted[4]
@test get_flat_string(block) == "one\nthree"

# Equal texts: a shorter text keeps the lines of its head.
source[] = "x\nx\nx"
three = objects(block)
source[] = "x\nx"
@test all(map(===, objects(block), three[1:2]))

# With a placeholder: one muted line while the text is empty, the same object each
# time, and the lines of the text otherwise.
code = Cell("")
block = make_text_block(() -> code[], style; placeholder = "code", empty_thunk = () -> isempty(code[]))
@test runs(block) == [["code"]]
hint = block.elements[1]
@test hint.elements[1].font_color == color_solarized_gray
@test hint.elements[1].font == style.font
code[] = "a\nb"
@test runs(block) == [["a"], ["b"]]
@test block.elements[1].elements[1].font_color == style.color
code[] = ""
@test runs(block) == [["code"]]
@test block.elements[1] === hint

end # @testset "make_text_block gives a line for each line of a string"

@testset "append_text! adds a text at the end of a block and keeps its lines" begin

style = StyleText(StyleFont("Ubuntu Mono", 20), color_red)
runs(block) = [[span.content for span in line.elements] for line in block.elements]

# The text up to the first newline goes into the last run; each line after a
# newline is a new line in the style of that run.
block = make_text_block("Hello", style)
first_line = block.elements[1]
@test append_text!(block, ", world\nand\n") === block
@test runs(block) == [["Hello, world"], ["and"], [""]]
@test get_flat_string(block) == "Hello, world\nand\n"
@test block.elements[1] === first_line
@test block.elements[2].elements[1].font == style.font
@test block.elements[2].elements[1].font_color == style.color

# An empty text changes nothing, and a block of an empty string grows as a stream
# of deltas grows the string.
@test runs(append_text!(block, "")) == [["Hello, world"], ["and"], [""]]
streamed = make_text_block("")
foreach(delta -> append_text!(streamed, delta), ["one ", "two\nthr", "ee", "\n", "four"])
@test get_flat_string(streamed) == "one two\nthree\nfour"
@test runs(streamed) == [["one two"], ["three"], ["four"]]
end # @testset "append_text! adds a text at the end of a block and keeps its lines"

@testset "get_flat_caret and get_flat_range read the flat and the structural form" begin
    # "ab" and "cd" on two lines: "cd" starts at flat offset 3.
    block = TextBlock(TextLine(TextString("ab")), TextLine(TextString("cd")))
    structural(line, s, e) = ConcreteReference(FieldReferenceStep("elements"),
        ConcreteReference(RangeReferenceStep(line - 1, line), ConcreteReference(FieldReferenceStep("elements"),
            ConcreteReference(RangeReferenceStep(0, 1), ConcreteReference(FieldReferenceStep("content"),
                ConcreteReference(RangeReferenceStep(s, e), EmptyReference()))))))
    @test get_flat_range(block, TextModule.make_flat_range_reference(1, 4)) == (1, 4)
    @test get_flat_range(block, TextModule.make_flat_caret_reference(2)) == (2, 2)
    @test get_flat_range(block, structural(2, 0, 2)) == (3, 5)
    @test get_flat_range(block, structural(2, 1, 1)) == (4, 4)
    # A place right on the block, as a document whose field holds the block hands
    # a caret down, is a place of the flat text.
    @test get_flat_range(block, ConcreteReference(RangeReferenceStep(4, 4), EmptyReference())) == (4, 4)
    @test get_flat_range(block, ConcreteReference(RangeReferenceStep(1, 4), EmptyReference())) == (1, 4)
    @test get_flat_caret(block, structural(2, 1, 1)) == 4
    @test get_flat_caret(block, structural(2, 0, 2)) === nothing
    @test get_flat_range(block, EmptyReference()) === nothing
    @test get_flat_range(block, nothing) === nothing
end # @testset "get_flat_caret and get_flat_range read the flat and the structural form"

@testset "Shift and a motion key select a range" begin
    shift = ModifierKeys(; shift = true)
    ctrl_shift = ModifierKeys(; ctrl = true, shift = true)
    at(selection) = set_selection!(TextBlock(TextLine(TextString("hello world"))), selection)
    pair(op) = (op.path.head.start, op.path.head.stop)
    caret = TextModule.make_flat_caret_reference(5)
    range = TextModule.make_flat_range_reference(3, 5)

    # From a caret, the key's direction makes the range.
    @test pair(read_bound_gesture(at(caret), KeyDown(:left, shift; time = 0.0))) == (4, 5)
    @test pair(read_bound_gesture(at(caret), KeyDown(:right, shift; time = 0.0))) == (5, 6)
    @test pair(read_bound_gesture(at(caret), KeyDown(:left, ctrl_shift; time = 0.0))) == (0, 5)
    @test pair(read_bound_gesture(at(caret), KeyDown(:right, ctrl_shift; time = 0.0))) == (5, 6)
    @test pair(read_bound_gesture(at(caret), KeyDown(:home, ctrl_shift; time = 0.0))) == (0, 5)
    @test pair(read_bound_gesture(at(caret), KeyDown(:end, ctrl_shift; time = 0.0))) == (5, 11)

    direction(op) = op.path.head.direction
    @test direction(read_bound_gesture(at(caret), KeyDown(:left, shift; time = 0.0))) === :backward
    @test direction(read_bound_gesture(at(caret), KeyDown(:right, shift; time = 0.0))) === :forward

    # A key moves the moving end and keeps the anchor: a forward range grows and
    # shrinks at its stop, and a backward range at its start.
    @test pair(read_bound_gesture(at(range), KeyDown(:right, shift; time = 0.0))) == (3, 6)
    @test pair(read_bound_gesture(at(range), KeyDown(:left, shift; time = 0.0))) == (3, 4)
    backward = TextModule.make_flat_range_reference(3, 5; direction = :backward)
    @test pair(read_bound_gesture(at(backward), KeyDown(:left, shift; time = 0.0))) == (2, 5)
    @test pair(read_bound_gesture(at(backward), KeyDown(:right, shift; time = 0.0))) == (4, 5)
    @test direction(read_bound_gesture(at(backward), KeyDown(:right, shift; time = 0.0))) === :backward
    # A range of one character that shrinks is a caret again.
    shrunk = read_bound_gesture(at(TextModule.make_flat_range_reference(3, 4)), KeyDown(:left, shift; time = 0.0))
    @test shrunk.path == TextModule.make_flat_caret_reference(3)
    # When the moving end passes the anchor, the direction turns.
    turned = read_bound_gesture(at(range), KeyDown(:home, ctrl_shift; time = 0.0))
    @test (pair(turned), direction(turned)) == ((0, 3), :backward)
    # The moving end stops at the ends of the text.
    @test pair(read_bound_gesture(at(TextModule.make_flat_range_reference(0, 11; direction = :backward)),
                                  KeyDown(:left, shift; time = 0.0))) == (0, 11)
    # A plain arrow collapses the range to its near end, as before.
    @test read_bound_gesture(at(range), KeyDown(:left, ModifierKeys(); time = 0.0)).path.head.start == 3
    # A whole element is not a character selection, and the key declines.
    @test read_bound_gesture(at(ConcreteReference(TextSpanReferenceStep(0, 5), EmptyReference())),
                             KeyDown(:left, shift; time = 0.0)) === nothing
end # @testset "Shift and a motion key select a range"

@testset "Ctrl+Backspace and Ctrl+Delete remove a word" begin
    ctrl = ModifierKeys(; ctrl = true)
    lines(texts...; indentation = 0) =
        TextBlock(TextLine(TextString(texts[1])),
                  (TextLine(TextString(text); indentation) for text in texts[2:end])...)
    # Press the key at `selection` and answer the flat string and the caret after it.
    function press(block, selection, key)
        set_selection!(block, selection)
        operation = read_bound_gesture(block, KeyDown(key, ctrl; time = 0.0))
        operation === nothing && return nothing
        evaluate_operation((document = block,), operation)
        (get_flat_string(block), get_flat_selection(block)[1])
    end
    at(k) = TextModule.make_flat_caret_reference(k)
    over(s, e) = TextModule.make_flat_range_reference(s, e)
    one_line(text) = TextBlock(TextLine(TextString(text)))

    # The key removes what Ctrl+Shift+Left or Ctrl+Shift+Right selects.
    @test press(one_line("foo bar baz"), at(8), :backspace) == ("foo baz", 4)
    @test press(one_line("foo bar baz"), at(7), :backspace) == ("foo  baz", 4)
    @test press(one_line("foo bar baz"), at(4), :delete) == ("foo baz", 4)
    @test press(one_line("foo bar baz"), at(7), :delete) == ("foo barbaz", 7)
    # A range is removed as it is.
    @test press(one_line("foo bar baz"), over(4, 7), :backspace) == ("foo  baz", 4)
    @test press(one_line("foo bar baz"), over(4, 7), :delete) == ("foo  baz", 4)
    # At the start of the text of a line and at the end of a line, the lines join.
    @test press(lines("first", "second"; indentation = 2), at(8), :backspace) == ("firstsecond", 5)
    @test press(lines("first", "second"), at(5), :delete) == ("firstsecond", 5)
    # A removal stays in the line of the caret: spaces at the start of a line are
    # a word of their own, and the word of the line above stays.
    @test press(lines("first", "  x"), at(8), :backspace) == ("first\nx", 6)
    @test press(lines("first", "second"), at(0), :backspace) === nothing
    @test press(lines("first x", "second"), at(6), :delete) == ("first \nsecond", 6)
    # At the ends of the text, there is nothing to remove.
    @test press(one_line("foo"), at(3), :delete) === nothing
end # @testset "Ctrl+Backspace and Ctrl+Delete remove a word"

@testset "Ctrl+A selects the whole text" begin
    block = set_selection!(TextBlock(TextLine(TextString("foo")), TextLine(TextString("bar"))),
                           TextModule.make_flat_caret_reference(2))
    operation = read_bound_gesture(block, KeyDown(:a, ModifierKeys(; ctrl = true); time = 0.0))
    @test operation isa ReplaceSelectionOperation
    @test operation.path == TextModule.make_flat_range_reference(0, 7)
end # @testset "Ctrl+A selects the whole text"

@testset "Tab and Shift+Tab change the indentation of the lines" begin
    shift = ModifierKeys(; shift = true)
    # Press the key at `selection` and answer the flat string and the selection after it.
    function press(content, selection, modifiers = ModifierKeys())
        block = set_selection!(make_text_block(content), selection)
        operation = read_bound_gesture(block, KeyPress('\t', modifiers; time = 0.0))
        operation === nothing && return nothing
        # The edit is an edit of the lines, which a producer of one line declines.
        @test changes_lines(operation)
        evaluate_operation((document = block,), operation)
        selected = get_flat_selection(block)
        (get_flat_string(block), selected[1], selected[2])
    end
    at(k) = TextModule.make_flat_caret_reference(k)
    over(s, e) = TextModule.make_flat_range_reference(s, e)
    # With a caret, Tab inserts spaces up to the next stop of 4 columns.
    @test press("foobar", at(3)) == ("foo bar", 4, 4)
    @test press("x", at(0)) == ("    x", 4, 4)
    # The spaces to the next stop replace a range in one line.
    @test press("foo", over(1, 3)) == ("f   ", 4, 4)
    # Over more lines, each line takes 4 spaces at its start, and the range stays on
    # the lines; a range that ends at the start of a line leaves that line as it is.
    @test press("a\nb", over(0, 3)) == ("    a\n    b", 4, 11)
    @test press("a\nb", over(0, 2)) == ("    a\nb", 4, 6)
    # Shift+Tab removes up to 4 spaces at the start of the line of the caret, or of
    # each line of the range.
    @test press("    x", at(4), shift) == ("x", 0, 0)
    @test press("      x", at(7), shift) == ("  x", 3, 3)
    @test press("    a\n  b", over(5, 9), shift) == ("a\nb", 1, 3)
    # With no space to remove, the key goes on.
    @test press("x", at(1), shift) === nothing
end # @testset "Tab and Shift+Tab change the indentation of the lines"

@testset "a text step hashes as it compares" begin
    for make_step in (TextRangeReferenceStep, TextSpanReferenceStep,
                      TextColumnReferenceStep)
        first_path = Reference(FieldReferenceStep("content"), make_step(2, 4))
        second_path = Reference(FieldReferenceStep("content"), make_step(2, 4))
        @test first_path == second_path
        @test hash(first_path) == hash(second_path)
        @test length(Set([first_path, second_path])) == 1
    end
end # @testset "a text step hashes as it compares"
end # test_text

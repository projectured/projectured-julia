using ProjecturedKernel.EventModule: KeyPress, MouseMove, find_typed_character
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.IoMapModule: get_iomap_output
using ProjecturedKernel.SelectionModule: set_selection!
using ProjecturedPlatform: TextModule
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsImage, GraphicsRect,
    GraphicsText, PointReferenceStep, RegionReferenceStep, find_reference_box,
    get_graphics_size, layout_vertical
using ProjecturedPlatform.LayoutModule: KeepPointOperation, with_visible_size
using ProjecturedPlatform.StyleModule: FixedMeasure, FontMetrics, ImageMemory, StyleColor,
    StyleFont, StyleText, color_black, color_blue, color_default, color_red, color_white
using ProjecturedPlatform.TextModule: TextBlock, TextColumnReferenceStep, TextDocument,
    TextGraphics, TextLine, TextRangeReferenceStep, TextString, TextToGraphics,
    WordWrapping, get_flat_range, make_flat_caret_reference, make_flat_range_reference,
    make_text_block

# The event that a key gives its meaning by: the KeyPress of the character it
# types, or its KeyDown.
function _ttg_key_event(key, modifiers)
    character = find_typed_character(key)
    character === nothing ? KeyDown(key, modifiers; time = 0.0) :
                            KeyPress(character, modifiers; time = 0.0)
end

# A text of `size` lines, `line 1` to `line size`, in one font.
_ttg_make_long_text(size::Int) =
    TextBlock((TextLine(TextString("line $i", StyleFont("Ubuntu Mono", 20), color_white)) for i in 1:size)...)

# The caret that `iomap` draws: the third element of the canvas of the text.
_ttg_get_caret(iomap) = unwrap_cell(unwrap_cell(getfield(iomap.output, :elements))[3])

# The place and the size of `caret`, read as the renderer reads them.
_ttg_read_caret(caret) = (Int(caret.x), Int(caret.y), Int(caret.w), Int(caret.h))

# The bytes that four gestures cost in a text of `size` lines: the caret after a
# move from the third line to the fourth, and the read of the key Down, of a typed
# character and of a click on the fourth line. Each gesture runs three times before
# it is measured, so the measure counts no compilation.
function _ttg_measure_gesture_bytes(size::Int)
    block = _ttg_make_long_text(size)
    projection = TextToGraphics(measure = FixedMeasure(10, 15, 5, 0))
    iomap = print_document(projection, block)
    caret = _ttg_get_caret(iomap)
    third, fourth = (TextModule.make_flat_caret_reference(TextModule.get_flat_base(block, Int[line, 1]) + 2)
                     for line in (3, 4))
    down = KeyDown(:down, ModifierKeys(); time = 0.0)
    typed = KeyPress('x', ModifierKeys(); time = 0.0)
    click = MouseClick(:left, 25, 65; time = 0.0)
    for place in (third, fourth, third)
        set_selection!(block, place)
        _ttg_read_caret(caret)
        read_intent(projection, nothing, Intent(down), iomap).operation
        read_intent(projection, nothing, Intent(typed), iomap).operation
        read_intent(projection, nothing, Intent(click), iomap).operation
    end
    set_selection!(block, fourth)
    caret_bytes = @allocated _ttg_read_caret(caret)
    key_bytes = @allocated read_intent(projection, nothing, Intent(down), iomap).operation
    type_bytes = @allocated read_intent(projection, nothing, Intent(typed), iomap).operation
    click_bytes = @allocated read_intent(projection, nothing, Intent(click), iomap).operation
    (caret = caret_bytes, key = key_bytes, type = type_bytes, click = click_bytes)
end

# Whether `large` bytes are flat against `small` bytes, as the frame guards bound
# them: at most `FLAT_ALLOCATION_RATIO` times, and a count under 4 kB counts as 4 kB.
_ttg_is_flat(small::Integer, large::Integer) = large <= FLAT_ALLOCATION_RATIO * max(small, 4096)

function test_text_to_graphics()
_test_measure(cw, lh) = FixedMeasure(cw, lh - lh÷4, lh÷4, 0)

# The TextToGraphics canvas carries a persistent highlight rect (behind the text)
# and cursor rect (in front) so that moving the caret never regenerates the spans;
# both are zero-width/invisible when no selection is set. The content is laid out
# as one sub-canvas per visual line (line at `y`, segments at `y` relative to it),
# so these helpers recursively flatten the tree into entries with ABSOLUTE
# coordinates, exposing the same `.x/.y/.text/.color/.w/.h` fields the assertions
# read regardless of nesting depth.
function _flat(c, ox::Int=0, oy::Int=0, acc=Tuple{Any,Int,Int}[])
    for i in 1:length(c.elements)
        e = c.elements[i]
        if e isa GraphicsCanvas
            _flat(e, ox + Int(e.x), oy + Int(e.y), acc)
        else
            push!(acc, (e, ox + Int(e.x), oy + Int(e.y)))
        end
    end
    acc
end
_all(c) = _flat(c)
_texts(c) = [(text = e.text, color = e.color, x = ax, y = ay) for (e, ax, ay) in _flat(c) if e isa GraphicsText]
_imgs(c)  = [(x = ax, y = ay, w = Int(e.w), h = Int(e.h)) for (e, ax, ay) in _flat(c) if e isa GraphicsImage]
_rects(c) = [(x = ax, y = ay, w = Int(e.w), h = Int(e.h), color = e.color) for (e, ax, ay) in _flat(c) if e isa GraphicsRect && Int(e.w) > 0]

@testset "TextToGraphics" begin

# basic layout (wrapping is now done by WordWrapping upstream)
st_wrap = TextBlock(TextLine(
    TextString("Hello world this is a long text", StyleFont("Ubuntu Mono", 20), color_red),
))
m = _test_measure(10, 18)
chain = ChainingProjection(WordWrapping(max_width=200, measure=m), TextToGraphics(measure=m))
sdl_cell = print_document(chain, st_wrap).output
texts = _texts(sdl_cell)
@test length(texts) >= 2  # should wrap
@test texts[1].y == 0
@test texts[2].y == 18  # second line

# newline handling
st_nl = make_text_block("line1\nline2\nline3", StyleText(StyleFont("Ubuntu Mono", 20), color_white))
sdl_nl = print_document(TextToGraphics(measure=_test_measure(10, 20)), st_nl).output
items_nl = _texts(sdl_nl)
@test length(items_nl) == 3
@test items_nl[1].text == "line1"
@test items_nl[2].text == "line2"
@test items_nl[3].text == "line3"
@test items_nl[1].y == 0
@test items_nl[2].y == 20
@test items_nl[3].y == 40

# An empty line takes the height of its own empty run (L2): after a heading in a
# larger font, an empty line in the body font is one body line high.
heading_font = StyleFont("Ubuntu Mono", 40)
body_font = StyleFont("Ubuntu Mono", 20)
heading_measure = FixedMeasure(10, 15, 5, 0; fonts = Dict(heading_font => FontMetrics(30, 10, 0)))
st_heading = TextBlock(TextLine(TextString("Title", heading_font, color_white)),
                       TextLine(TextString("", body_font, color_white)),
                       TextLine(TextString("body", body_font, color_white)))
items_heading = _texts(print_document(TextToGraphics(measure=heading_measure), st_heading).output)
@test [item.text for item in items_heading] == ["Title", "body"]
@test items_heading[2].y == 60

# color preservation
st_color = TextBlock(TextLine(
    TextString("red text", StyleFont("Ubuntu Mono", 20), color_red),
    TextString(" blue text", StyleFont("Ubuntu Mono", 20), color_blue),
))
sdl_color = print_document(TextToGraphics(measure=_test_measure(10, 48)), st_color).output
items_c = _texts(sdl_color)
@test items_c[1].color == color_red    # red
@test items_c[2].color == color_blue   # blue

# continuation on same line
@test items_c[2].y == items_c[1].y  # same line
@test items_c[2].x > items_c[1].x   # to the right

# reactivity: a text change invalidates that line's segment vector (but, by
# per-line locality, NOT the top-level line list — see the locality testset).
st_react = TextBlock(TextLine(
    TextString("short", StyleFont("Ubuntu Mono", 20), color_white),
))
sdl_react = print_document(TextToGraphics(measure=_test_measure(10, 48)), st_react).output
line1 = sdl_react.elements[2].elements[1]   # top[2]=line stack, [1]=first line sub-canvas
_ = length(line1.elements)
@test is_cell_valid(getfield(line1.elements, :elements))
st_react.elements[1].elements[1].content = "changed"
@test !is_cell_valid(getfield(line1.elements, :elements))
items_r = _texts(sdl_react)
@test items_r[1].text == "changed"

# hex color parsing
st_hex = TextBlock(TextLine(TextString("hex", StyleFont("Ubuntu Mono", 20), StyleColor(1.0, 0.53, 0.0, 1.0))))
sdl_hex = print_document(TextToGraphics(measure=_test_measure(10, 48)), st_hex).output
h = _texts(sdl_hex)[1]
# StyleColor is now carried through unchanged (no byte round-trip).
@test h.color == StyleColor(1.0, 0.53, 0.0, 1.0)

end # @testset "TextToGraphics"

@testset "TextToGraphics ListNode path" begin

# Build a TextBlock with ListNode elements: two lines
node = ListNode(TextLine(TextString("Hello world", StyleFont("Ubuntu Mono", 20), color_red)))
push!(node, TextLine(TextString("Second paragraph", StyleFont("Ubuntu Mono", 20), color_blue)))

tt = TextBlock()
tt.elements = node

p = TextToGraphics(measure=_test_measure(10, 20))
iomap = print_document(p, IdentityProjection(), tt, PrinterContext())
canvas = iomap.output

# Top-level canvas has ListNode elements, layout_vertical, non-overlapping
@test canvas.elements isa ListNode
@test canvas.layout == layout_vertical
@test canvas.overlapping_elements == false

# First line sub-canvas
para1 = canvas.elements.value
@test para1 isa GraphicsCanvas
@test para1.y == 0
@test para1.elements isa CellVector
@test length(para1.elements) >= 1
@test para1.elements[1].text == "Hello world"

# Second line is lazily computed via .next
next_node = canvas.elements.next
@test next_node !== nothing
para2 = next_node.value
@test para2 isa GraphicsCanvas
@test para2.y == 20  # one line_height below first paragraph
@test para2.elements[1].text == "Second paragraph"

# No third line
@test next_node.next === nothing

end # @testset "TextToGraphics ListNode path"

@testset "TextToGraphics ListNode lazy evaluation" begin

# Verify laziness: next lines are not computed until forced
counter = Ref(0)
node = ListNode(TextLine(TextString("Line 1", StyleFont("Ubuntu Mono", 20), color_white)))

# Build a lazy chain of lines
node2 = ListNode(TextLine(TextString("Line 2", StyleFont("Ubuntu Mono", 20), color_white)))
set_cell_computation!(getfield(node, :next), () -> begin
    counter[] += 1
    node2.prev = node
    node2
end)

tt = TextBlock()
tt.elements = node

p = TextToGraphics(measure=_test_measure(10, 20))
iomap = print_document(p, IdentityProjection(), tt, PrinterContext())

# The first line is laid out without reading the link to the second.
@test counter[] == 0

# The second line's sub-canvas is built when the output .next thunk is forced,
# and that reads the input link once.
next_node = iomap.output.elements.next
@test next_node !== nothing
@test counter[] == 1

end # @testset "TextToGraphics ListNode lazy evaluation"

@testset "TextToGraphics reads a key on a list of text without walking it" begin

# Ten thousand lines, each link computed when it is first read. The printer
# reads the first line; a key must read no more, because a list can be
# endless and a list block keeps no line geometry for a key to move along.
font = StyleFont("Ubuntu Mono", 20)
computed = Ref(0)
function make_line(i)
    line = ListNode(TextLine(TextString("line $i", font, color_white)))
    i < 10_000 && set_cell_computation!(getfield(line, :next), () -> begin
        computed[] += 1
        following = make_line(i + 1)
        following.prev = line
        following
    end)
    line
end
block = TextBlock()
block.elements = make_line(1)
p = TextToGraphics(measure = _test_measure(10, 20))
iomap = print_document(p, IdentityProjection(), block, PrinterContext())
printed = computed[]
@test printed <= 1
for key in (:up, :down, :home, :end, :return)
    @test read_intent(p, nothing, Intent(_ttg_key_event(key, ModifierKeys())), iomap).operation === nothing
end
@test computed[] == printed

end # @testset "TextToGraphics reads a key on a list of text without walking it"

@testset "TextToGraphics inline image" begin

m = _test_measure(10, 18)
st = TextBlock(TextLine(
    TextString("ab", StyleFont("Ubuntu Mono", 20), color_white),
    TextGraphics(ImageMemory(nothing), 64, 64),
    TextString("cd", StyleFont("Ubuntu Mono", 20), color_white),
))
canvas = print_document(TextToGraphics(measure=m), st).output

# Exactly one GraphicsImage, at the expected box (after "ab" = 20px).
imgs = _imgs(canvas)
@test length(imgs) == 1
gi = imgs[1]
@test gi.x == 20
@test gi.y == 0
@test gi.w == 64
@test gi.h == 64

# Line height follows the image height.
@test canvas.h >= 64

# Surrounding text flows before/after the image on the same line.
texts = _texts(canvas)
@test length(texts) == 2
@test texts[1].text == "ab" && texts[1].x == 0
@test texts[2].text == "cd" && texts[2].x == 20 + 64

end # @testset "TextToGraphics inline image"

@testset "TextToGraphics inline image hit-test" begin

m = _test_measure(10, 18)
p = TextToGraphics(measure=m)
st = TextBlock(TextLine(
    TextString("ab", StyleFont("Ubuntu Mono", 20), color_white),
    TextGraphics(ImageMemory(nothing), 64, 64),
    TextString("cd", StyleFont("Ubuntu Mono", 20), color_white),
))
iomap = print_document(p, st)

# A click path encodes (element-index → pixel offset). The persistent highlight
# rect is element 1, so the image (2nd text segment) is element index 2 (0-based);
# rx<32 is its left half, rx>=32 its right half.
click(rx) = ReplaceSelectionOperation(
    ConcreteReference(RangeReferenceStep(2, 3),
        ConcreteReference(PointReferenceStep(rx, 0), EmptyReference())))
left  = read_intent(p, nothing, Intent(click(10)), iomap).operation
right = read_intent(p, nothing, Intent(click(50)), iomap).operation
@test left isa ReplaceSelectionOperation
@test right isa ReplaceSelectionOperation
# Left half → the caret before the image (flat 2, the end of "ab"); right half →
# the caret after it (flat 3, the start of "cd"). The image is one position of the
# caret stream.
@test is_reference_equal(left.path,  TextModule.make_flat_caret_reference(2))
@test is_reference_equal(right.path, TextModule.make_flat_caret_reference(3))
# The reader of that path reads the backward mapping of the element path.
@test is_reference_equal(map_reference_backward(p, iomap, click(10).path), left.path)

end # @testset "TextToGraphics inline image hit-test"

@testset "TextToGraphics maps a point back to the caret at it" begin

m = _test_measure(10, 18)
p = TextToGraphics(measure=m)
st = TextBlock(TextLine(TextString("abc", StyleFont("Ubuntu Mono", 20), color_white)))
iomap = print_document(p, st)
# Ten pixels to a character, from where the segment starts: a point 12 pixels in
# is nearest the boundary after "a", and one 28 pixels in the end of "abc".
segment = first(iomap.char_to_coord)
at(dx) = PointReferenceStep(segment.x + dx, segment.y + 5)
caret = map_reference_backward(p, iomap, at(12))
@test is_reference_equal(caret, TextModule.make_flat_caret_reference(1))
@test is_reference_equal(map_reference_backward(p, iomap, ConcreteReference(at(28))),
                         TextModule.make_flat_caret_reference(3))
# The reader of a click reads the same map.
click = read_intent(p, nothing, Intent(MouseClick(:left, segment.x + 12, segment.y + 5; time = 0.0)), iomap).operation
@test is_reference_equal(click.path, caret)
# A reference that names neither a point nor an element maps to nothing.
@test map_reference_backward(p, iomap, EmptyReference()) === nothing

end # @testset "TextToGraphics maps a point back to the caret at it"

@testset "TextToGraphics names the character under the point to an Alt+double click and a move" begin

m = _test_measure(10, 18)
p = TextToGraphics(measure=m)
st = TextBlock(TextLine(TextString("abc", StyleFont("Ubuntu Mono", 20), color_white)))
iomap = print_document(p, st)
segment = first(iomap.char_to_coord)
alt_double(dx) = MouseClick(:left, segment.x + dx, segment.y + 5, 2, ModifierKeys(alt = true); time = 0.0)
move(dx) = MouseMove(segment.x + dx, segment.y + 5; time = 0.0)
# Eight pixels in is the right half of "a": the caret nearest to the point is
# after "a", and the character under the point is "a".
@test is_reference_equal(map_reference_backward(p, iomap, PointReferenceStep(segment.x + 8, segment.y + 5)),
                         TextModule.make_flat_caret_reference(1))
@test is_reference_equal(read_intent(p, nothing, Intent(alt_double(8)), iomap).operation.path, TextModule.make_flat_range_reference(0, 1))
target = read_intent(p, nothing, Intent(move(8)), iomap).operation
@test target isa ReplaceMouseTargetOperation
@test is_reference_equal(target.path, TextModule.make_flat_range_reference(0, 1))
# Past the end of the text no character is under the point: an Alt+double click
# is the caret there, and a move names nothing here.
@test is_reference_equal(read_intent(p, nothing, Intent(alt_double(45)), iomap).operation.path, TextModule.make_flat_caret_reference(3))
@test read_intent(p, nothing, Intent(move(45)), iomap).operation === nothing

end # @testset "TextToGraphics names the character under the point to an Alt+double click and a move"

@testset "TextToGraphics renders fill_color as a background rect" begin

m = _test_measure(10, 18)
hl = TextString("hi", StyleFont("Ubuntu Mono", 20), color_red)
hl.fill_color = color_blue              # a highlighted span opts into a swatch
plain = TextString("xy", StyleFont("Ubuntu Mono", 20), color_red)
st = TextBlock(TextLine(hl, plain))
canvas = print_document(TextToGraphics(measure=m), st).output

# Exactly one *visible* rect — the filled span; the default-`nothing` span gets
# none. The always-present highlight/cursor overlay rects are zero-width here.
rects = _rects(canvas)
@test length(rects) == 1
rect = rects[1]
@test rect.x == 0 && rect.y == 0
@test rect.w == 20 && rect.h == 18      # tight measured box of "hi"
@test rect.color == color_blue   # blue fill

# The fill rect is drawn before its text, so it paints behind.
flat = _flat(canvas)
rect_idx = findfirst(t -> t[1] isa GraphicsRect && Int(t[1].w) > 0, flat)
hi_idx   = findfirst(t -> t[1] isa GraphicsText && t[1].text == "hi", flat)
@test rect_idx !== nothing && hi_idx !== nothing
@test rect_idx < hi_idx

end # @testset "TextToGraphics fill_color rect"

@testset "TextToGraphics per-line dirty-rect locality" begin

# The lines of a block become independent reactive sub-canvases.
# Editing one line must invalidate only that line's segment vector — never the
# top-level line list (so the backend dirty-walk descends and repaints just the
# edited line) and never an earlier line.
m = _test_measure(10, 20)
st = TextBlock(
    TextLine(TextString("alpha", StyleFont("Ubuntu Mono", 20), color_white)),
    TextLine(TextString("beta",  StyleFont("Ubuntu Mono", 20), color_white)),
    TextLine(TextString("gamma", StyleFont("Ubuntu Mono", 20), color_white)),
)
canvas = print_document(TextToGraphics(measure=m), st).output

# Top canvas: [highlight, vertical line stack, cursor].
stack = canvas.elements[2]
@test stack isa GraphicsCanvas
@test stack.layout == layout_vertical
@test length(stack.elements) == 3
lines = [stack.elements[i] for i in 1:3]
@test all(l -> l isa GraphicsCanvas, lines)
@test [Int(l.y) for l in lines] == [0, 20, 40]      # cumulative line heights
@test [_texts(l)[1].text for l in lines] == ["alpha", "beta", "gamma"]

# Force every line's segment vector + text, then snapshot validity.
for l in lines
    _ = length(l.elements)
    for i in 1:length(l.elements); _ = l.elements[i].text; end
end
topback   = getfield(canvas.elements, :elements)
stackback = getfield(stack.elements, :elements)
lineback(L) = getfield(lines[L].elements, :elements)
@test is_cell_valid(topback) && is_cell_valid(stackback)
@test all(L -> is_cell_valid(lineback(L)), 1:3)

# Edit the LAST line. Only its segment vector goes stale.
st.elements[3].elements[1].content = "gamma!"          # the run of the 3rd line
@test is_cell_valid(topback)                  # line list is structural — untouched
@test is_cell_valid(stackback)
@test is_cell_valid(lineback(1))
@test is_cell_valid(lineback(2))
@test !is_cell_valid(lineback(3))
@test _texts(lines[3])[1].text == "gamma!"

end # @testset "TextToGraphics per-line locality"

@testset "TextToGraphics gives the size of a long text before it reads a line" begin
    # The first read of the size reads the place of the last line, before any line
    # above it is laid out, as a pane that measures its page does.
    m = _test_measure(10, 20)
    font = StyleFont("Ubuntu Mono", 20)
    st = TextBlock((TextLine(TextString("line $i", font, color_white)) for i in 1:10_000)...)
    canvas = print_document(TextToGraphics(measure = m), st).output
    # The size holds the last line, and less than one more.
    @test 10_000 * 20 <= get_graphics_size(canvas)[2] < 10_001 * 20
    stack = canvas.elements[2]
    @test [Int(stack.elements[L].y) for L in (1, 2, 3, 4097, 10_000)] == [0, 20, 40, 81_920, 199_980]
end

@testset "TextToGraphics lays out TextLine blocks" begin

m = _test_measure(10, 18)
p = TextToGraphics(measure=m)
_span(s) = TextString(s, StyleFont("Ubuntu Mono", 20), color_white)
mkblock() = TextBlock(TextLine(_span("hello"); indentation = 2), TextLine(_span("world")))

# One row per line, the break between them implied by the second line. The indent
# shifts its line and belongs to no span — two spaces at 10px each.
canvas = print_document(p, mkblock()).output
@test [(t.text, t.x, t.y) for t in _texts(canvas)] == [("hello", 20, 0), ("world", 0, 18)]
@test Int(canvas.h) == 36

# The coordinate table addresses a span inside a line by its index path.
@test [sc.span_path for sc in print_document(p, mkblock()).char_to_coord] == [[1, 1], [2, 1]]

# The caret lands on the character it was placed against: past the indent on an
# indented line, and on the right row for the line below. The selection is a flat
# offset; `get_flat_base` names it from the structural (line, span) coordinate.
fb(path, k)  = TextModule.get_flat_base(mkblock(), path) + k
cflat(op)    = (r = strip_reference_types(op isa ReplaceSelectionOperation ? op.path : op);
                (r.head::TextRangeReferenceStep).start)
coord(op)    = TextModule._flat_to_span(mkblock(), cflat(op))   # (span_path, char)
caret(block) = [(r.x, r.y, r.h) for r in _rects(print_document(p, block).output) if r.w == 2]
@test caret(set_selection!(mkblock(), TextModule.make_flat_caret_reference(fb(Int[1, 1], 0)))) == [(20, 0, 18)]
@test caret(set_selection!(mkblock(), TextModule.make_flat_caret_reference(fb(Int[2, 1], 3)))) == [(30, 18, 18)]

# A click on the second row selects inside *that line's* span; Down crosses into
# it; End goes to the end of the line the caret is already on.
iomap = print_document(p, set_selection!(mkblock(), TextModule.make_flat_caret_reference(fb(Int[1, 1], 0))))
click = read_intent(p, nothing, Intent(MouseClick(:left, 31, 20; time = 0.0)), iomap).operation
@test click isa ReplaceSelectionOperation
@test coord(click) == ([2, 1], 3)
@test coord(read_intent(p, nothing, Intent(KeyDown(:down, ModifierKeys(); time = 0.0)), iomap).operation)[1] == [2, 1]
@test coord(read_intent(p, nothing, Intent(KeyDown(:end, ModifierKeys(); time = 0.0)), iomap).operation) == ([1, 1], 5)

# A blank line keeps its row. It has neither a glyph nor a
# run to take a height from, so the block's prevailing font sizes it.
blank = print_document(p, TextBlock(TextLine(_span("a")), TextLine(), TextLine(_span("b")))).output
@test Int(blank.h) == 54
@test [t.y for t in _texts(blank)] == [0, 36]

# The break is a separator, so a block of one line grows no phantom blank row; a
# line after it, with an empty run, is a row of its own.
single = print_document(p, TextBlock(TextLine(_span("a")))).output
@test Int(single.h) == 18
trailing = print_document(p, TextBlock(TextLine(_span("a")), TextLine(_span("")))).output
@test Int(trailing.h) == 36

end # @testset "TextToGraphics lays out TextLine blocks"

@testset "TextColumnReferenceStep reserves the column-box geometry (variant 2)" begin

# Variant 2 (`TextColumnReferenceStep`) is reserved but has no producer yet; assert its
# geometry function directly on a hand-built two-row coord map (monospace, 10px/glyph).
_font = StyleFont("Ubuntu Mono", 20)
measure = FixedMeasure(10, 14, 4, 0)
p = TextToGraphics(measure = measure)
SC = TextModule.SegmentCoordinate
coord_map = [SC([1], 0, 6, 0,  0, _font, "abcdef", 60, 18),
             SC([3], 0, 6, 0, 20, _font, "ghijkl", 60, 18)]
# Flat space: row 1 chars 0..6, an implicit break at 6, row 2 chars 7..13.
span_flat_offsets = Dict([1] => 0, [3] => 7)

# A column from flat 1 (row 1 col x=10) to flat 11 (row 2 char 4, col x=40): the
# rectangle [10 … 40] painted on both rows, regardless of the glyphs on each.
rects = TextModule._compute_column_geo(coord_map, span_flat_offsets, 1, 11, p)
@test length(rects) == 2                          # one rect per spanned row
@test all(r -> r[1] == 10 && r[3] == 30, rects)   # same [col10 … col40] box on every row
@test [r[2] for r in rects] == [0, 20]            # top row then bottom row

# Coinciding columns (zero width) or an unresolvable endpoint yield no box.
@test TextModule._compute_column_geo(coord_map, span_flat_offsets, 2, 9, p) == []

# A `TextColumnReferenceStep` selection is structural — not a character cursor, so char
# motion / flat edits decline (block editing is future work).
sel = ConcreteReference(TextColumnReferenceStep(1, 11), EmptyReference())
@test TextModule.is_structural_selection(sel)
@test TextModule._text_flat_selection(
          set_selection!(TextBlock(TextLine(TextString("abcdef", _font, color_default))), sel)) === nothing

end # @testset "TextColumnReferenceStep column-box geometry"

@testset "TextSpanReferenceStep draws content-hugging per-row rects (variant 3)" begin

# A structural (whole-node) selection maps to a single contiguous TextSpanReferenceStep
# flat range that crosses the interior lines' indent/newline chrome. It must be drawn
# as one rect per row hugging that row's *content* — not a bounding box. Model the
# JSON `address` shape (monospace, 10px/glyph): a first line at indent 0, an interior
# line whose leading indent is a separate whitespace span, and a close line.
_font = StyleFont("Ubuntu Mono", 20)
measure = FixedMeasure(10, 14, 4, 0)
p = TextToGraphics(measure = measure)
SC = TextModule.SegmentCoordinate
# Each coordinate carries the line box of its row: the rows are 20 apart.
line = 20
#   row y=0 : "AB{"          flat 0..3   (node's first line, starts at x=0)
#   break                    flat 3
#   row y=20: "    " indent  flat 4..8   (blank — must NOT anchor the row)
#   row y=20: "CD"           flat 8..10  (content at x=40, the indentation level)
#   break                    flat 10
#   row y=40: "  " indent    flat 11..13 (blank)
#   row y=40: "}"            flat 13..14 (the close, at x=20)
coord_map = [SC([1], 0, 3,  0,  0, _font, "AB{",  30, line),
             SC([2], 0, 4,  0, 20, _font, "    ", 40, line),
             SC([3], 0, 2, 40, 20, _font, "CD",   20, line),
             SC([4], 0, 2,  0, 40, _font, "  ",   20, line),
             SC([5], 0, 1, 20, 40, _font, "}",    10, line)]
span_flat_offsets = Dict([1] => 0, [2] => 4, [3] => 8, [4] => 11, [5] => 13)

rects = TextModule._compute_span_rows(coord_map, span_flat_offsets, 0, 14, p)
@test length(rects) == 3                              # one rect per visual row
@test [r[2] for r in rects] == [0, 20, 40]            # top to bottom
@test all(r -> r[4] == line, rects)                   # each the line box of its row
# Row 1 hugs "AB{" — starts at the node's first char, ends at "{", NOT extended to
# the wider interior line's right edge (x=60).
@test (rects[1][1], rects[1][3]) == (0, 30)
# Interior line starts at its indentation level (x=40), not the highlighted indent's
# x=0, and ends at "CD"'s right edge.
@test (rects[2][1], rects[2][3]) == (40, 20)
# Close line starts at "}" (x=20), skipping its 2-space indent, and ends at x=30.
@test (rects[3][1], rects[3][3]) == (20, 10)

# A row whose only in-range content is whitespace yields no rect: select just the
# interior indent (flat 4..8) — blank, so no highlight.
@test TextModule._compute_span_rows(coord_map, span_flat_offsets, 4, 8, p) == []

end # @testset "TextSpanReferenceStep content-hugging per-row rects"

@testset "TextToGraphics draws a caret in an empty span, one line high" begin

m = _test_measure(10, 18)
for projection in (TextToGraphics(measure=m),
                   ChainingProjection(WordWrapping(max_width=200, measure=m), TextToGraphics(measure=m)))
    block = TextBlock(TextLine(TextString("", StyleFont("Ubuntu Mono", 20), color_red)))
    canvas = print_document(projection, set_selection!(block, TextModule.make_flat_caret_reference(0))).output
    @test [(r.x, r.y, r.w, r.h) for r in _rects(canvas)] == [(0, 0, 2, 18)]
    @test Int(canvas.h) == 18
end

# A caret on the empty line after "ab" stands on a line with no glyph yet,
# and it is as tall as a line all the same.
block = make_text_block("ab\n", StyleText(StyleFont("Ubuntu Mono", 20), color_red))
canvas = print_document(TextToGraphics(measure=m), set_selection!(block, TextModule.make_flat_caret_reference(3))).output
@test [(r.x, r.y, r.w, r.h) for r in _rects(canvas)] == [(0, 18, 2, 18)]

end # @testset "TextToGraphics empty span"

@testset "TextToGraphics moves the caret onto an empty line and off it" begin

m = _test_measure(10, 18)
p = TextToGraphics(measure=m)
block(text, k) = set_selection!(make_text_block(text, StyleText(StyleFont("Ubuntu Mono", 20), color_red)),
                                TextModule.make_flat_caret_reference(k))
flat(op) = (strip_reference_types(op.path).head::TextRangeReferenceStep).start
press(text, k, key) = (op = read_intent(p, nothing, Intent(KeyDown(key, ModifierKeys(); time = 0.0)), print_document(p, block(text, k))).operation;
                       op === nothing ? nothing : flat(op))
# "a", an empty line, then "b": Up goes from "b" onto the empty line, then onto
# "a", and Down comes back the same way.
@test press("a\n\nb", 3, :up) == 2
@test press("a\n\nb", 2, :up) == 0
@test press("a\n\nb", 0, :down) == 2
@test press("a\n\nb", 2, :down) == 3
# The line after a line break at the end of the text.
@test press("ab\n", 3, :up) == 0
@test press("ab\n", 0, :down) == 3
# An empty text has no line above and none below, so the key goes to the caller.
@test press("", 0, :up) === nothing
@test press("", 0, :down) === nothing
# A text with no glyph keeps its one line of height.
@test Int(print_document(p, block("", 0)).output.h) == 18
# A caret at the start of a line whose first span is empty stands on that span,
# which draws no place, because the glyph of "b" gives the places of its line.
# The keys move it from the place of its flat offset.
text_run(text) = TextString(text, StyleFont("Ubuntu Mono", 20), color_red)
spans_block(k) = set_selection!(TextBlock(TextLine(text_run("a")), TextLine(text_run("")), TextLine(text_run(""), text_run("b"))),
                                TextModule.make_flat_caret_reference(k))
press_spans(k, key) = (op = read_intent(p, nothing, Intent(KeyDown(key, ModifierKeys(); time = 0.0)), print_document(p, spans_block(k))).operation;
                       op === nothing ? nothing : flat(op))
@test TextModule.get_flat_cursor_coordinate(spans_block(3)) == (span = [3, 1], char = 0)
@test press_spans(3, :up) == 2
@test press_spans(3, :end) == 4
@test press_spans(4, :home) == 3
@test press_spans(2, :down) == 3
@test press_spans(3, :down) === nothing

end # @testset "TextToGraphics empty line"

@testset "TextToGraphics draws the caret of a range at its moving end, and the keys move it" begin

m = _test_measure(10, 18)
p = TextToGraphics(measure=m)
style = StyleText(StyleFont("Ubuntu Mono", 20), color_red)
block(text, selection) = set_selection!(make_text_block(text, style), selection)
forward(s, e) = TextModule.make_flat_range_reference(s, e)
backward(s, e) = TextModule.make_flat_range_reference(s, e; direction = :backward)
# The caret is the rect of the width of a caret; the highlight is wider.
carets(canvas) = [(r.x, r.y) for r in _rects(canvas) if r.w == 2]
@test carets(print_document(p, block("abcd", forward(1, 3))).output) == [(30, 0)]
@test carets(print_document(p, block("abcd", backward(1, 3))).output) == [(10, 0)]

# "ab", a break, then "cd": "c" is at 3 and the end is 5.
ends(op) = (h = strip_reference_types(op.path).head::TextRangeReferenceStep; (h.start, h.stop, h.direction))
press(selection, key, modifiers) =
    (op = read_intent(p, nothing, Intent(KeyDown(key, modifiers; time = 0.0)), print_document(p, block("ab\ncd", selection))).operation;
     op === nothing ? nothing : ends(op))
shift = ModifierKeys(; shift = true)
# Shift moves the moving end and keeps the anchor.
@test press(backward(4, 5), :up, shift) == (1, 5, :backward)
@test press(forward(3, 4), :up, shift) == (1, 3, :backward)
@test press(backward(3, 4), :end, shift) == (4, 5, :forward)
@test press(forward(0, 1), :down, shift) == (0, 4, :forward)
# A plain key moves from the moving end, and the range becomes a caret.
@test press(backward(0, 2), :down, ModifierKeys()) == (3, 3, :forward)
@test press(forward(0, 2), :down, ModifierKeys()) == (5, 5, :forward)
@test press(backward(3, 5), :home, ModifierKeys()) == (3, 3, :forward)

end # @testset "TextToGraphics caret of a range"

@testset "TextToGraphics Home goes to the first character that is not a space" begin

m = _test_measure(10, 18)
p = TextToGraphics(measure=m)
style = StyleText(StyleFont("Ubuntu Mono", 20), color_red)
block(text, selection) = set_selection!(make_text_block(text, style), selection)
caret(k) = TextModule.make_flat_caret_reference(k)
backward(s, e) = TextModule.make_flat_range_reference(s, e; direction = :backward)
ends(op) = (h = strip_reference_types(op.path).head::TextRangeReferenceStep; (h.start, h.stop, h.direction))
press(text, selection, modifiers = ModifierKeys()) =
    ends(read_intent(p, nothing, Intent(KeyDown(:home, modifiers; time = 0.0)), print_document(p, block(text, selection))).operation)
shift = ModifierKeys(; shift = true)
# The first press skips the spaces at the start of the line, and a press there goes
# to the start of the row.
@test press("    foo", caret(7)) == (4, 4, :forward)
@test press("    foo", caret(4)) == (0, 0, :forward)
@test press("    foo", caret(2)) == (4, 4, :forward)
@test press("foo", caret(2)) == (0, 0, :forward)
@test press("x\n  ab", caret(6)) == (4, 4, :forward)
# A line of spaces only: the first place after its spaces is its end.
@test press("   ", caret(1)) == (3, 3, :forward)
# Shift moves the moving end in the same way.
@test press("    foo", caret(6), shift) == (4, 6, :backward)
@test press("    foo", backward(4, 6), shift) == (0, 6, :backward)
# On a later row of a wrapped line, Home goes to the start of the row.
wrapped = ChainingProjection(WordWrapping(measure = m, max_width = 80), TextToGraphics(measure = m))
press_wrapped(k) = (text = block("  aaaa bbbb", caret(k));
                    get_flat_range(text, read_intent(wrapped, nothing, Intent(KeyDown(:home, ModifierKeys(); time = 0.0)), print_document(wrapped, text)).operation.path))
@test press_wrapped(4) == (2, 2)
@test press_wrapped(9) == (7, 7)

end # @testset "TextToGraphics Home goes to the first character that is not a space"

@testset "TextToGraphics Page Up and Page Down move the caret by the height that shows" begin

m = _test_measure(10, 18)
p = TextToGraphics(measure=m)
style = StyleText(StyleFont("Ubuntu Mono", 20), color_red)
# Ten lines of two characters: line `k` starts at the flat offset `3k`, and each
# line is 18 pixels high.
block(selection) = set_selection!(make_text_block(join(("a$k" for k in 0:9), "\n"), style), selection)
caret(k) = TextModule.make_flat_caret_reference(k)
three_lines = with_visible_size(PrinterContext(); height = Cell(54))
press(selection, key, modifiers = ModifierKeys(); context = three_lines) =
    read_intent(p, nothing, Intent(KeyDown(key, modifiers; time = 0.0)), print_document(p, nothing, block(selection), context)).operation
ends(op) = (h = strip_reference_types(op.operation.path).head::TextRangeReferenceStep; (h.start, h.stop, h.direction))
# The caret goes three lines down at its x, and the answer asks a scroll pane to
# scroll as far, so the caret keeps its row on the screen.
down = press(caret(4), :page_down)
@test down isa KeepPointOperation
@test (ends(down), down.move) == ((13, 13, :forward), (0, 54))
up = press(caret(13), :page_up)
@test (ends(up), up.move) == ((4, 4, :forward), (0, -54))
# The caret stops at the first and at the last line, and where it can not move,
# the key goes on.
first_line = press(caret(4), :page_up)
@test (ends(first_line), first_line.move) == ((1, 1, :forward), (0, -18))
@test ends(press(caret(25), :page_down)) == (28, 28, :forward)
@test press(caret(28), :page_down) === nothing
# Shift moves the moving end and keeps the anchor.
@test ends(press(caret(4), :page_down, ModifierKeys(; shift = true))) == (4, 13, :forward)
@test ends(press(caret(13), :page_up, ModifierKeys(; shift = true))) == (4, 13, :backward)
# With Ctrl the key goes on, as it does where no height shows.
@test press(caret(4), :page_down, ModifierKeys(; ctrl = true)) === nothing
@test press(caret(4), :page_down; context = PrinterContext()) === nothing

end # @testset "TextToGraphics Page Up and Page Down move the caret by the height that shows"

# A text reference maps forward to the characters of the text node that draws it,
# so the box of a part of a text is exact: here each character is 10 pixels wide.
@testset "TextToGraphics maps a text reference to the characters that draw it" begin
    measure = _test_measure(10, 18)
    projection = TextToGraphics(measure = measure)
    text_block = TextBlock(TextLine(TextString("hello world", StyleFont("Ubuntu Mono", 20), color_black)))
    iomap = print_document(projection, text_block)
    output = iomap.output
    box_of(reference) = find_reference_box(output, map_reference_forward(projection, iomap, reference);
                                           measure = measure)
    # The caret before `world`, a range of no width.
    caret = box_of(make_flat_caret_reference(6))
    @test (caret.x, caret.width) == (60, 0)
    # The characters of `world`.
    world = box_of(make_flat_range_reference(6, 11))
    @test (world.x, world.width) == (60, 50)
    @test world.height > 0
    # The text itself is its own canvas.
    @test map_reference_forward(projection, iomap, EmptyReference()) == EmptyReference()
    # A range across two visual lines maps to the region of its rows, after the
    # canvas of its line group: 50 pixels wide, and as high as both rows.
    two_lines = make_text_block("hello\nworld", StyleText(StyleFont("Ubuntu Mono", 20), color_black))
    two_iomap = print_document(projection, two_lines)
    both = map_reference_forward(projection, two_iomap, make_flat_range_reference(0, 11))
    @test last(collect(get_reference_steps(both))) isa RegionReferenceStep
    box = find_reference_box(two_iomap.output, both; measure = measure)
    @test (box.x, box.width) == (0, 50)
    line = box_of(make_flat_range_reference(0, 5))
    @test box.height == 2 * line.height
end

# A part of a lazy list of numbers maps forward through the whole chain, to the
# text that draws it, also a part that the printer did not reach yet and a part
# before the head.
@testset "a part of a lazy list maps forward to the text that draws it" begin
    measure = FixedMeasure(10, 18, 6, 0)
    element(k, rest = EmptyReference()) = ConcreteReference(ElementReferenceStep(k), rest)
    function box_of(document, projection, reference)
        iomap = print_document(projection, document)
        image = map_reference_forward(projection, iomap, annotate_reference_types(document, reference))
        image === nothing && return nothing
        find_reference_box(unwrap_cell(get_iomap_output(iomap)), image; measure = measure)
    end
    primes = make_lazy_document_example()
    projection = make_lazy_projection_example(measure = measure)
    first = box_of(primes, projection, element(1))
    @test (first.x, first.y, first.width) == (0, 0, 10)
    # The 40th prime, 173, is three characters wide, 39 lines below the first.
    fortieth = box_of(primes, projection, element(40))
    @test (fortieth.y, fortieth.width) == (39 * first.height, 30)
    # The caret after the first digit of the fifth prime, 11.
    caret = box_of(primes, projection,
                   element(5, ConcreteReference(FieldReferenceStep("value"),
                                                ConcreteReference(PositionReferenceStep(1), EmptyReference()))))
    @test (caret.x, caret.y, caret.width) == (10, 4 * first.height, 0)
    # Before the head: element 0 is -2 and element -2 is -5.
    both_ways = make_lazy_bidirectional_document_example()
    projection = make_lazy_bidirectional_projection_example(measure = measure)
    @test box_of(both_ways, projection, element(0)).y == -first.height
    @test box_of(both_ways, projection, element(-2)).y == -3 * first.height
end

# A lazy list of lines is drawn as a canvas for each line. A part of a line maps
# to the text node that draws it; lines and canvases count from their heads.
@testset "TextToGraphics draws a lazy list of lines" begin
    measure = FixedMeasure(10, 18, 6, 0)
    projection = TextToGraphics(measure = measure)
    font = StyleFont("Ubuntu Mono", 20)
    head = ListNode(TextLine(TextString("one", font, color_black), TextString("two", font, color_black)))
    push!(head, TextLine(TextString("three", font, color_black); indentation = 2))
    pushfirst!(head, TextLine(TextString("zero", font, color_black)))
    text_block = TextBlock()
    text_block.elements = head
    iomap = print_document(projection, IdentityProjection(), text_block, PrinterContext())
    range_of(start, stop, rest = EmptyReference()) =
        ConcreteReference(FieldReferenceStep("elements"), ConcreteReference(RangeReferenceStep(start, stop), rest))
    content(start, stop) = ConcreteReference(FieldReferenceStep("content"),
                                             ConcreteReference(RangeReferenceStep(start, stop), EmptyReference()))
    image(reference) = map_reference_forward(projection, iomap, reference)
    box_of(reference) = find_reference_box(iomap.output, image(reference); measure = measure)
    # `two` is the second span of the head line.
    two = box_of(range_of(0, 1, range_of(1, 2)))
    @test (two.x, two.y, two.width) == (30, 0, 30)
    # The next line is one line lower, and starts at its indentation; a whole line
    # with one text maps to that text.
    three = box_of(range_of(1, 2))
    @test (three.x, three.y, three.width) == (20, two.height, 50)
    # The characters `hr` of `three`.
    characters = box_of(range_of(1, 2, range_of(0, 1, content(1, 3))))
    @test (characters.x, characters.y, characters.width) == (30, three.y, 20)
    # `zero`, the line before the head, is one line above it.
    zero = box_of(range_of(-1, 0))
    @test (zero.x, zero.y, zero.width) == (0, -two.height, 40)
    # The head line, with its two spans, is a region of its canvas.
    both = image(range_of(0, 1))
    @test last(collect(get_reference_steps(both))) isa RegionReferenceStep
    box = find_reference_box(iomap.output, both; measure = measure)
    @test (box.x, box.y, box.width) == (0, 0, 60)
    # From the head line to `three` is a region of the canvas of the text, two lines high.
    across = box_of(range_of(0, 2))
    @test (across.x, across.y, across.width, across.height) == (0, 0, 70, 2 * two.height)
end

@testset "TextToGraphics starts a row at each soft break of a line" begin

m = _test_measure(10, 18)
p = TextToGraphics(measure = m)
font = StyleFont("Ubuntu Mono", 20)
make_block() = (line = TextLine(TextString("alpha beta gamma", font, color_white); indentation = 2);
                getfield(line, :soft_breaks)[] = [6, 11];
                TextBlock(TextDocument[line, TextLine(TextString("next", font, color_white))]))

# Each row starts at the indentation of the line; the next line follows the rows.
canvas = print_document(p, make_block()).output
@test [(t.text, t.x, t.y) for t in _texts(canvas)] ==
      [("alpha ", 20, 0), ("beta ", 20, 18), ("gamma", 20, 36), ("next", 0, 54)]

# A caret at a soft break stands at the start of the lower row, where a typed
# character goes; a caret inside a row stands in it.
caret(block) = [(r.x, r.y) for r in _rects(print_document(p, block).output) if r.w == 2]
@test caret(set_selection!(make_block(), TextModule.make_flat_caret_reference(8))) == [(20, 18)]
@test caret(set_selection!(make_block(), TextModule.make_flat_caret_reference(9))) == [(30, 18)]
@test caret(set_selection!(make_block(), TextModule.make_flat_caret_reference(4))) == [(40, 0)]

# A click on the second row puts the caret in that row.
iomap = print_document(p, make_block())
click = read_intent(p, nothing, Intent(MouseClick(:left, 41, 20; time = 0.0)), iomap).operation
@test click isa ReplaceSelectionOperation
@test is_reference_equal(click.path, TextModule.make_flat_caret_reference(10))

end # @testset "TextToGraphics starts a row at each soft break of a line"

# A gesture costs the lines that it touches: a caret move, the key Down, a typed
# character and a click cost the same bytes in a text of 100 lines and in a text of
# 10_000 lines.
@testset "TextToGraphics costs a gesture the lines that it touches" begin
    small = _ttg_measure_gesture_bytes(100)
    large = _ttg_measure_gesture_bytes(10_000)
    @test _ttg_is_flat(small.caret, large.caret)
    @test _ttg_is_flat(small.key, large.key)
    @test _ttg_is_flat(small.type, large.type)
    @test _ttg_is_flat(small.click, large.click)
end

# A move of the pointer lights the delimiters around the part under it in a new
# colour. A new colour reaches only the text that draws it: the caret and the
# layout of the line stay valid.
@testset "TextToGraphics draws a new colour of a span with no new layout" begin
    # The first line has a colour that changes, as the colour of a delimiter does.
    font = StyleFont("Ubuntu Mono", 20)
    lit = TextString(Cell("line 1"), font, Cell(color_white), Cell(nothing), Cell(nothing), Cell(nothing),
                     Cell(nothing))
    block = TextBlock(TextLine(lit), TextLine(TextString("line 2", font, color_white)),
                      TextLine(TextString("line 3", font, color_white)))
    projection = TextToGraphics(measure = FixedMeasure(10, 15, 5, 0))
    iomap = print_document(projection, set_selection!(block, TextModule.make_flat_caret_reference(2)))
    caret = _ttg_get_caret(iomap)
    @test _ttg_read_caret(caret) == (20, 0, 2, 20)
    @test [text.color for text in _texts(iomap.output)] == [color_white, color_white, color_white]
    layout = iomap.line_cells(1).layout
    @test is_cell_valid(layout)
    block.elements[1].elements[1].font_color = color_red
    @test is_cell_valid(getfield(caret, :x))
    @test is_cell_valid(layout)
    @test [text.color for text in _texts(iomap.output)] == [color_red, color_white, color_white]
    @test _ttg_read_caret(caret) == (20, 0, 2, 20)
end

end # test_text_to_graphics

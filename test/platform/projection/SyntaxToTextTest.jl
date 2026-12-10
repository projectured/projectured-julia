using ProjecturedKernel: ProjectionModule
using ProjecturedKernel.EventModule: KeyPress, MouseMove
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.ProjectionModule: ProjectionReferenceStep
using ProjecturedKernel.SelectionModule: clear_selection!, set_selection!
using ProjecturedPlatform: SyntaxModule
using ProjecturedPlatform.StyleModule: StyleFont, StyleText, color_red
using ProjecturedPlatform.SyntaxModule: SyntaxCollapsible, SyntaxCompound,
    SyntaxConcatenation, SyntaxDelimitation, SyntaxDocument, SyntaxIndentation, SyntaxLeaf,
    SyntaxNavigation, SyntaxNode, SyntaxSeparation, SyntaxSequence, SyntaxToText,
    SyntaxWrapper, get_closing_delimiter, get_indentation, get_opening_delimiter,
    get_separator, get_syntax_children, is_syntax_collapsed, is_syntax_collapsible, render
using ProjecturedPlatform.TextModule: TextBlock, TextFold, TextFolding, TextLine,
    TextString, get_flat_length, get_flat_string, make_flat_range_reference

# The text of each span of each line of `block`, in order.
_s2t_span_texts(block) = [span.content for line in block.elements for span in line.elements]

# A recursion that records the path of the context of each child that a node
# printer prints through it, and prints that child with `inner`.
struct _SyntaxChildPathRecorder
    inner::Any
    paths::Vector{Any}
end

function ProjectionModule.print_document(recorder::_SyntaxChildPathRecorder,
                                         ::_SyntaxChildPathRecorder, input, ctx)
    push!(recorder.paths, ctx.reference[])
    print_document(recorder.inner, recorder.inner, input, ctx)
end

# The type that each node of `path` records, the terminal last.
_s2t_path_types(path::EmptyReference) = Any[path.type]
_s2t_path_types(path::ConcreteReference) = Any[path.type; _s2t_path_types(path.tail)]

function test_syntax_to_text()
@testset "SyntaxToText" begin

s2st = RecursiveProjection(SyntaxToText())
stree = SyntaxLeaf("val"; open="[", close="]")
sst = print_document(s2st, stree).output
@test length(sst.elements) == 1
line = sst.elements[1]
@test line isa TextLine
@test _s2t_span_texts(sst) == ["[", "val", "]"]
@test line.elements[1].font == StyleFont("Ubuntu Mono", 14)   # style comes from tree node (plain string = no style)
@test line.elements[2].font == StyleFont("Ubuntu Mono", 14)   # style comes from tree node

# node flattening
sn = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; open="(", close=")", sep=", ")
sst2 = print_document(s2st, sn).output
@test get_flat_string(sst2) == "(a, b)"

# value-level incrementality
lv = Cell("X")
sl = SyntaxLeaf(() -> lv[]; open="[", close="]")
sst3 = print_document(s2st, sl).output
@test sst3.elements[1].elements[2].content == "X"
@test is_cell_valid(getfield(sst3.elements, :elements))  # spans structure still valid
lv[] = "Y"
@test is_cell_valid(getfield(sst3.elements, :elements))  # still valid! only the text cell changed
@test sst3.elements[1].elements[2].content == "Y"

# structural incrementality
src2 = Cell(2)
sn2 = SyntaxNode(() -> SyntaxDocument[SyntaxLeaf(string(i)) for i in 1:src2[]]; open="<", close=">", sep=",")
sst4 = print_document(s2st, sn2).output
_ = get_flat_string(sst4)  # force eval
@test is_cell_valid(getfield(sst4.elements, :elements))
src2[] = 3
@test !is_cell_valid(getfield(sst4.elements, :elements))  # children changed → spans rebuild

end # @testset "SyntaxToText"

@testset "SyntaxToText lines" begin
let
_S2T = SyntaxModule
pipe = RecursiveProjection(SyntaxToText())
p = _S2T.SyntaxCompoundToText()
_pos_to_selection(iomap, k::Int) = map_reference_backward(iomap.projection, iomap,
    ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))
# The flat offset that the forward map of the IO map gives `selection`.
_selection_to_pos(iomap, selection) =
    _S2T._text_side_flat(map_reference_forward(iomap.projection, iomap, selection))
_line_texts(block) = [" " ^ line.indentation * join(span.content for span in line.elements)
                      for line in block.elements]

@testset "a node that indents puts each child on a line of its own" begin
    node = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")];
                      open="[\n", close="\n]", sep=",\n", indentation=1)
    output = print_document(pipe, node).output
    @test all(element -> element isa TextLine, output.elements)
    @test _line_texts(output) == ["[", "  a,", "  b", "]"]
    @test get_flat_string(output) == "[\n  a,\n  b\n]"
end

@testset "an ancestor widens the lines of the chrome of its children" begin
    inner = SyntaxNode(SyntaxDocument[SyntaxLeaf("x")]; open="(\n", close="\n)", indentation=1)
    outer = SyntaxNode(SyntaxDocument[inner]; open="[\n", close="\n]", indentation=1)
    @test _line_texts(print_document(pipe, outer).output) == ["[", "  (", "    x", "  )", "]"]
end

@testset "the band of a delimiter of a child covers its characters in the widened lines" begin
    inner = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; open="[\n", close="\n]", sep=",\n",
                       indentation=1)
    outer = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), inner]; open="[\n", close="\n]", sep=",\n", indentation=1)
    iomap = print_document(pipe, outer)
    text = get_flat_string(iomap.output)
    band(path) = (b = map_reference_forward(iomap.projection, iomap, path).head; text[(b.start + 1):b.stop])
    # The closing delimiter of the child is on a line of its own, which the parent
    # indents, so its band reaches the `]` past the wider indentation.
    @test band(@reference(outer, children[2].close)) == "\n  ]"
    @test band(@reference(outer, children[2].open)) == "[\n"
    @test band(@reference(outer, close)) == "\n]"
end

@testset "an Alt+double click on a delimiter of only whitespace selects the leaf or the node that holds it" begin
    operator = SyntaxLeaf("=="; open = "  ", close = "  ")
    node = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), operator, SyntaxLeaf("y")]; open = "(", close = ")")
    iomap = print_document(pipe, node)
    @test get_flat_string(iomap.output) == "(x  ==  y)"
    alt = MouseClick(:left, 0, 0, 2, ModifierKeys(alt = true); time = 0.0)
    whole(k) = strip_reference_types(read_intent(iomap.projection, pipe,
        Intent(alt, ReplaceSelectionOperation(_S2T._flat_text_path(k))), iomap).operation.path)
    # Between the two spaces before `==`: the space draws nothing, so the leaf of the
    # operator is the part.
    @test whole(3) == strip_reference_types(@reference(node, children[2]))
    # A delimiter that draws a character stays the part.
    @test whole(0) == strip_reference_types(@reference(node, open))
    # Inside the value of the operator, the value stays the part.
    @test whole(5) == strip_reference_types(@reference(node, children[2].value))
end

@testset "an Alt+double click and a move name the part that holds the character under the pointer" begin
    quoted = SyntaxLeaf("ab"; open = "\"", close = "\"")
    node = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), quoted]; open = "(", close = ")", sep = ", ")
    iomap = print_document(pipe, node)
    @test get_flat_string(iomap.output) == "(x, \"ab\")"
    character(k) = make_flat_range_reference(k, k + 1)
    alt = MouseClick(:left, 0, 0, 2, ModifierKeys(alt = true); time = 0.0)
    whole(k) = strip_reference_types(read_intent(iomap.projection, pipe,
        Intent(alt, ReplaceSelectionOperation(character(k))), iomap).operation.path)
    # Each quote is a part of its own, also on the inner half, where the caret of
    # the edge belongs to the value.
    @test whole(4) == strip_reference_types(@reference(node, children[2].open))
    @test whole(5) == strip_reference_types(@reference(node, children[2].value))
    @test whole(6) == strip_reference_types(@reference(node, children[2].value))
    @test whole(7) == strip_reference_types(@reference(node, children[2].close))
    @test whole(0) == strip_reference_types(@reference(node, open))
    @test whole(8) == strip_reference_types(@reference(node, close))
    # No field holds a character of the separator, so the node is the part.
    @test whole(2) isa EmptyReference
    @test whole(3) isa EmptyReference
    # A move names the same parts.
    move = MouseMove(0, 0; time = 0.0)
    target(k) = read_intent(iomap.projection, pipe, Intent(move, ReplaceMouseTargetOperation(character(k))),
                            iomap).operation
    @test target(7) isa ReplaceMouseTargetOperation
    for k in (0, 2, 4, 5, 7)
        @test strip_reference_types(target(k).path) == whole(k)
    end
    # A range in one delimiter maps to that range of the field, and back.
    for (k, field) in ((7, "close"), (4, "open"), (0, "open"))
        path = map_reference_backward(iomap.projection, iomap, character(k))
        steps = collect(get_reference_steps(strip_reference_types(path)))
        @test steps[end - 1] == FieldReferenceStep(field)
        @test (steps[end].start, steps[end].stop) == (0, 1)
        image = strip_reference_types(map_reference_forward(iomap.projection, iomap, path))
        @test (image.head.start, image.head.stop) == (k, k + 1)
    end
    # A range in the separator has no field, so it maps to nothing.
    @test map_reference_backward(iomap.projection, iomap, character(2)) === nothing
end

@testset "a value with a break is lines, which follow the code around them" begin
    leaf = SyntaxLeaf("one\ntwo"; open="<", close=">")
    @test leaf.value isa TextBlock
    node = SyntaxNode(SyntaxDocument[leaf]; open="[\n", close="\n]", indentation=1)
    iomap = print_document(pipe, node)
    @test _line_texts(iomap.output) == ["[", "  <one", "  two>", "]"]
    @test get_flat_string(iomap.output) == "[\n  <one\n  two>\n]"
    for k in 0:get_flat_length(iomap.output)
        @test _selection_to_pos(iomap, _pos_to_selection(iomap, k)) == k
    end
    # The caret before the break is the caret before the '\n' of the value.
    @test strip_reference_types(_pos_to_selection(iomap, 8)) ==
          strip_reference_types(@reference(node, children[1].value{3}))
end

@testset "an edit of a span of a leaf edits its field" begin
    leaf = SyntaxLeaf("one\ntwo"; open="<", close=">")
    iomap = print_document(pipe, leaf)
    value_range(start, stop) = ConcreteReference(FieldReferenceStep("value"),
        ConcreteReference(RangeReferenceStep(start, stop), EmptyReference()))
    # The run "two" is on line 2, at offset 4 of the value.
    edit = ReplaceStringRangeOperation(_S2T._make_span_range_path([2, 1], 1, 2), "W")
    result = read_intent(iomap.projection, nothing, Intent(edit), iomap).operation
    @test result isa ReplaceStringRangeOperation
    @test strip_reference_types(result.reference) == value_range(5, 6)
    @test result.reference.tail.head isa RangeReferenceStep
    @test result.reference.tail.type === TextBlock
    edit = ReplaceStringRangeOperation(_S2T._make_span_range_path([2, 1], 3, 3), "!")
    result = read_intent(iomap.projection, nothing, Intent(edit), iomap).operation
    @test strip_reference_types(result.reference) == value_range(7, 7)
end

@testset "a separator with a break is on lines" begin
    node = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; sep=";\n")
    iomap = print_document(pipe, node)
    @test _line_texts(iomap.output) == ["a;", "b"]
    for k in 0:get_flat_length(iomap.output)
        @test _selection_to_pos(iomap, _pos_to_selection(iomap, k)) == k
    end
end

@testset "a string with a break is a text of lines" begin
    node = SyntaxNode(SyntaxDocument[SyntaxLeaf("a")]; open="[\n", sep=",", close="\n]")
    @test node.open isa TextBlock && node.close isa TextBlock && node.sep isa TextString
    @test get_flat_string(node.open) == "[\n"
    style = StyleText(StyleFont("Ubuntu Mono", 20), color_red)
    leaf = SyntaxLeaf(TextString("x\ny", style); open=TextString("<\n", style))
    @test leaf.value isa TextBlock && leaf.open isa TextBlock
    @test leaf.value.elements[2].elements[1].font_color == color_red
    # A computed content is kept: only its value now could be read.
    computed = SyntaxLeaf(TextString(() -> "p\nq", style))
    @test computed.value isa TextString
end

@testset "a break in a text starts a line of the chrome" begin
    leaves() = SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]
    node = SyntaxNode(leaves(); open="[\n", sep=",\n", close="\n]", indentation=1)
    iomap = print_document(pipe, node)
    @test _line_texts(iomap.output) == ["[", "  a,", "  b", "]"]
    @test get_flat_string(iomap.output) == "[\n  a,\n  b\n]"
    for k in 0:get_flat_length(iomap.output)
        @test _selection_to_pos(iomap, _pos_to_selection(iomap, k)) == k
    end
    # Just after a break, a caret stands after the indentation of the line.
    @test _selection_to_pos(iomap, @reference(node, open{1})) == 1
    @test _selection_to_pos(iomap, @reference(node, open{2})) == 4
    @test _selection_to_pos(iomap, @reference(node, sep{2})) == 9
    @test _selection_to_pos(iomap, @reference(node, close{0})) == 10
    @test _selection_to_pos(iomap, @reference(node, close{2})) == 12
    # `indentation` counts levels.
    deeper = SyntaxNode(leaves(); open="[\n", sep=",\n", close="\n]", indentation=2)
    @test _line_texts(print_document(pipe, deeper).output) == ["[", "    a,", "    b", "]"]
end

@testset "a node that shows no child prints its delimiters on one line" begin
    texts = (open="[\n", sep=",\n", close="\n]", indentation=1)
    empty_node = SyntaxNode(SyntaxDocument[]; texts...)
    iomap = print_document(pipe, empty_node)
    @test _line_texts(iomap.output) == ["[]"]
    for k in 0:get_flat_length(iomap.output)
        @test _selection_to_pos(iomap, _pos_to_selection(iomap, k)) == k
    end
    # An offset in a line that the node does not print stands at the nearest end.
    @test _selection_to_pos(iomap, @reference(empty_node, open{2})) == 1
    @test _selection_to_pos(iomap, @reference(empty_node, close{0})) == 1
    # A node that the syntax folds.
    folded = SyntaxNode(SyntaxDocument[SyntaxLeaf("a")]; texts...)
    folded.collapsed = true
    iomap = print_document(pipe, folded)
    @test _line_texts(iomap.output) == ["[…]"]
    for k in 0:get_flat_length(iomap.output)
        @test _selection_to_pos(iomap, _pos_to_selection(iomap, k)) == k
    end
end

@testset "a child is widened by the line it starts on" begin
    inner = SyntaxNode(SyntaxDocument[SyntaxLeaf("x")]; open="(\n", close="\n)", indentation=1)
    outer = SyntaxNode(SyntaxDocument[SyntaxLeaf("y"), inner]; open="[\n", sep=",\n", close="\n]",
                       indentation=1)
    iomap = print_document(pipe, outer)
    @test _line_texts(iomap.output) == ["[", "  y,", "  (", "    x", "  )", "]"]
    for k in 0:get_flat_length(iomap.output)
        @test _selection_to_pos(iomap, _pos_to_selection(iomap, k)) == k
    end
end

@testset "a node with no break in its closing delimiter keeps it on its last line" begin
    # A Lisp call: the head inline, the body one level in, and the `)` after the
    # last form.
    body = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; open="\n", sep="\n", indentation=1)
    call = SyntaxNode(SyntaxDocument[SyntaxLeaf("defun"), body]; open="(", sep=" ", close=")")
    @test _line_texts(print_document(pipe, call).output) == ["(defun ", "  a", "  b)"]
    # A YAML mapping under a key: no empty last line.
    mapping = SyntaxNode(SyntaxDocument[SyntaxLeaf("x: 1"), SyntaxLeaf("y: 2")]; open="\n", sep="\n",
                         indentation=1)
    entry = SyntaxNode(SyntaxDocument[SyntaxLeaf("a:"), mapping])
    @test _line_texts(print_document(pipe, entry).output) == ["a:", "  x: 1", "  y: 2"]
end

@testset "a structural edit keeps the lines that it does not change" begin
    src = Cell(2)
    leaves = SyntaxDocument[SyntaxLeaf(string(i)) for i in 1:3]
    node = SyntaxNode(() -> leaves[1:src[]]; open="[\n", close="\n]", sep=",\n", indentation=1)
    output = print_document(pipe, node).output
    before = collect(output.elements)
    src[] = 3
    after = collect(output.elements)
    @test length(after) == 5
    @test after[1] === before[1]
    @test after[2] === before[2]
end

@testset "each empty line is a line of its own" begin
    # A separator of two breaks leaves an empty line between the children, at one
    # indentation, so the empty lines have the same spans and the same indentation.
    node = SyntaxNode(SyntaxDocument[SyntaxLeaf(string(i)) for i in 1:3];
                      open="[\n", close="\n]", sep=",\n\n", indentation=1)
    output = print_document(pipe, node).output
    lines = collect(output.elements)
    @test _line_texts(output) == ["[", "  1,", "  ", "  2,", "  ", "  3", "]"]
    @test lines[3] !== lines[5]
    @test length(Base.IdSet{Any}(lines)) == length(lines)
end
end # let
end # @testset "SyntaxToText lines"

@testset "SyntaxToText text folds" begin
let
    fold_line_texts(block) = [" " ^ line.indentation * join(span.content for span in line.elements)
                              for line in block.elements]
    inner = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), SyntaxLeaf("y")];
                       open="[\n", close="\n]", sep=",\n", indentation=1)
    entry = SyntaxNode(SyntaxDocument[SyntaxLeaf("k"), inner]; sep=": ")
    outer = SyntaxNode(SyntaxDocument[entry]; open="{\n", close="\n}", indentation=1)
    iomap = print_document(RecursiveProjection(SyntaxToText(text_folds = true)), outer)
    lines = iomap.output.elements
    @test fold_line_texts(iomap.output) == ["{", "  k: [", "    x,", "    y", "  ]", "}"]
    # A node that indents holds the lines after its first; its fold shares its
    # `collapsed` cell. The inline entry has no fold, so its line holds the fold of
    # its value.
    @test lines[1].fold isa TextFold && lines[1].fold.line_count == 5
    @test getfield(lines[1].fold, :collapsed) === getfield(outer, :collapsed)
    @test lines[2].fold isa TextFold && lines[2].fold.line_count == 3
    @test getfield(lines[2].fold, :collapsed) === getfield(inner, :collapsed)
    @test all(k -> lines[k].fold === nothing, 3:length(lines))
    # A closed node still prints its children, and its fold is closed.
    inner.collapsed = true
    @test length(iomap.output.elements) == 6
    @test iomap.output.elements[2].fold.collapsed
    # Through `TextFolding` the closed node shows the ellipsis and its closing
    # delimiter on its first line.
    chain = ChainingProjection(RecursiveProjection(SyntaxToText(text_folds = true)), TextFolding())
    @test fold_line_texts(print_document(chain, outer).output) == ["{", "  k: […]", "}"]
    inner.collapsed = false
    # Without text folds a closed node prints no children, as before.
    outer.collapsed = true
    @test get_flat_string(print_document(RecursiveProjection(SyntaxToText()), outer).output) == "{…}"
end # let
end # @testset "SyntaxToText text folds"

@testset "SyntaxToText flat-position round-trip" begin

# Walk every flat character offset of a hand-built SyntaxNode and verify that
# mapping the corresponding text-domain flat reference back through
# `map_reference_backward` yields a selection whose forward map lands back on the
# same character. This guarantees that clicking on any character of the rendered
# text resolves to a selection whose forward map lands back on the same character.
let
_S2T = SyntaxModule

_pos_to_selection(iomap, k::Int) = map_reference_backward(iomap.projection, iomap,
    ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))

_check_roundtrip = function (label, node, p)
    iomap = print_document(RecursiveProjection(SyntaxToText()), node)
    @testset "$label" begin
        for k in 0:get_flat_length(iomap.output)
            sel = _pos_to_selection(iomap, k)
            flat_back = _S2T._text_side_flat(map_reference_forward(iomap.projection, iomap, sel))
            @test flat_back == k
        end
    end
end

# A two-leaf array with separator and indented children, mirroring the
# `syntax` example.
node = SyntaxNode(
    SyntaxDocument[
        SyntaxLeaf("hello"; open="\"", close="\""),
        SyntaxLeaf("world"; open="\"", close="\""),
    ]; open="[\n", close="\n]", sep=",\n", indentation=1)
_check_roundtrip("indented array", node, _S2T.SyntaxCompoundToText())

# An inline (non-indented) node: child₁ sep child₂.
inline_node = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b"), SyntaxLeaf("c")]; sep=" | ")
_check_roundtrip("inline node", inline_node, _S2T.SyntaxCompoundToText())

# Nested: an outer array whose child is itself an inline pair node.
inner_pair = SyntaxNode(
    SyntaxDocument[SyntaxLeaf("key"; open="\"", close="\""),
                    SyntaxLeaf("value"; open="\"", close="\"")]; sep=": ")
outer = SyntaxNode(SyntaxDocument[inner_pair]; open="{\n", close="\n}", sep=",\n", indentation=1)
_check_roundtrip("nested key/value", outer, _S2T.SyntaxCompoundToText())
end # let

end # @testset "SyntaxToText flat-position round-trip"

@testset "SyntaxToText caret at the edge of a value" begin
let
pipe = RecursiveProjection(SyntaxToText())
caret_at(iomap, k) = map_reference_backward(iomap.projection, iomap, make_flat_range_reference(k, k))
# The operation of `key` with the selection `path` in `node`.
press = function (node, path, key)
    clear_selection!(node)
    set_selection!(node, path)
    read_intent(pipe, nothing, Intent(key), print_document(pipe, node)).operation
end
right = KeyDown(:right, ModifierKeys(); time = 0.0)
typed = KeyPress('x'; time = 0.0)

# The end of the value at `value_path` in `node` is the flat offset `k`, where a printed
# text starts. The caret there is on the value, an arrow reaches it, and a typed
# character goes into the value.
check_value_end = function (label, node, text, k, value_path)
    @testset "$label" begin
        iomap = print_document(pipe, node)
        @test get_flat_string(iomap.output) == text
        stop = value_path(node, 1)
        @test is_reference_equal(caret_at(iomap, k), stop)
        moved = press(node, value_path(node, 0), right)
        @test moved isa ReplaceSelectionOperation && is_reference_equal(moved.path, stop)
        edit = press(node, stop, typed)
        @test edit isa ReplaceStringRangeOperation && is_reference_equal(edit.reference, stop)
    end
end

first_child(node, k) = @reference(node, children[1].value{k})
check_value_end("before a closing delimiter",
    SyntaxNode(SyntaxDocument[SyntaxLeaf("a")]; open = "(", close = ")"), "(a)", 2, first_child)
check_value_end("before a break in a closing delimiter",
    SyntaxNode(SyntaxDocument[SyntaxLeaf("a")]; open = "[\n", close = "\n]", indentation = 1),
    "[\n  a\n]", 5, first_child)
check_value_end("before a separator",
    SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; sep = ", "), "a, b", 1, first_child)
check_value_end("before a separator with a break",
    SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; sep = ",\n"), "a,\nb", 1, first_child)
check_value_end("before the opening delimiter of the next leaf",
    SyntaxConcatenation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b"; open = "<", close = ">")]),
    "a<b>", 1, first_child)
check_value_end("before the opening delimiter of the next node",
    SyntaxConcatenation(SyntaxDocument[SyntaxLeaf("a"), SyntaxNode(SyntaxDocument[SyntaxLeaf("b")]; open = "(", close = ")")]),
    "a(b)", 1, first_child)
check_value_end("before the closing delimiter of an outer node",
    SyntaxNode(SyntaxDocument[SyntaxConcatenation(SyntaxDocument[SyntaxLeaf("a")])]; open = "(", close = ")"),
    "(a)", 2, (node, k) -> @reference(node, children[1].children[1].value{k}))

@testset "where two values meet, the caret is at the start of the second one" begin
    node = SyntaxConcatenation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")])
    @test is_reference_equal(caret_at(print_document(pipe, node), 1), @reference(node, children[2].value{0}))
end

@testset "an empty value between two printed texts takes the caret" begin
    node = SyntaxNode(SyntaxDocument[SyntaxLeaf("")]; open = "(", close = ")")
    @test is_reference_equal(caret_at(print_document(pipe, node), 1), @reference(node, children[1].value{0}))
    leaf = SyntaxLeaf(""; open = "<")
    @test is_reference_equal(caret_at(print_document(pipe, leaf), 1), @reference(leaf, value{0}))
end

@testset "a caret that no value touches is in the printed text" begin
    node = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"; open = "<", close = ">")]; open = "(", close = ")")
    iomap = print_document(pipe, node)
    @test get_flat_string(iomap.output) == "(<a>)"
    @test is_reference_equal(caret_at(iomap, 0), @reference(node, open{0}))
    @test is_reference_equal(caret_at(iomap, 1), @reference(node, children[1].open{0}))
    @test is_reference_equal(caret_at(iomap, 3), @reference(node, children[1].value{1}))
    @test is_reference_equal(caret_at(iomap, 4), @reference(node, close{0}))
end

@testset "a character after a value belongs to the node that drew it" begin
    # The separator of an inner compound, after a value that ends where it starts.
    node = SyntaxNode(SyntaxDocument[SyntaxSeparation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; separator = "|")];
                      open = "(", close = ")")
    iomap = print_document(pipe, node)
    alt = MouseClick(:left, 0, 0, 2, ModifierKeys(alt = true); time = 0.0)
    whole = read_intent(iomap.projection, pipe,
                        Intent(alt, ReplaceSelectionOperation(make_flat_range_reference(2, 3))), iomap).operation
    @test is_reference_equal(whole.path, @reference(node, children[1]))
end
end # let

end # @testset "SyntaxToText caret at the edge of a value"

@testset "SyntaxToText collapse/expand marker" begin

# The inline expand/collapse marker is an optional projection-introduced span
# rendered before the open delimiter in both states. Which glyph shows depends
# on `node.collapsed`; an empty configured marker (the default) emits nothing.
let
_S2T = SyntaxModule
mk(s) = TextString(s)

node = SyntaxNode(SyntaxDocument[SyntaxLeaf("1"), SyntaxLeaf("2"), SyntaxLeaf("3")]; open="[", close="]", sep=", ")

p_off = _S2T.SyntaxCompoundToText()
p_on  = _S2T.SyntaxCompoundToText(expanded_marker=mk("▾"), collapsed_marker=mk("▸"))

pipe_off = RecursiveProjection(SyntaxToText())
pipe_on  = RecursiveProjection(SyntaxToText(expanded_marker=mk("▾"), collapsed_marker=mk("▸")))

# Marker off (default): byte-for-byte unchanged, no marker recorded.
iomap_off = print_document(pipe_off, node)
@test get_flat_string(iomap_off.output) == "[1, 2, 3]"
@test iomap_off.marker_index == 0

# Marker on, expanded: leading ▾ as element 1.
node.collapsed = false
iomap_x = print_document(pipe_on, node)
spans_x = _s2t_span_texts(iomap_x.output)
@test spans_x[1] == "▾"
@test join(spans_x) == "▾[1, 2, 3]"
@test iomap_x.marker_index == 1

# Marker on, collapsed: the glyph swaps to ▸ and the body folds to a single
# ellipsis between the delimiters — the children are not laid out.
node.collapsed = true
iomap_c = print_document(pipe_on, node)
spans_c = _s2t_span_texts(iomap_c.output)
@test spans_c[1] == "▸"
@test join(spans_c) == "▸[…]"
@test iomap_c.marker_index == 1
node.collapsed = false

# Empty node: no marker even when configured (nothing to fold).
empty_node = SyntaxNode(SyntaxDocument[]; open="[", close="]", sep=", ")
iomap_e = print_document(pipe_on, empty_node)
@test get_flat_string(iomap_e.output) == "[]"
@test iomap_e.marker_index == 0

# Offset shift: the marker adds exactly its length to the subtree, the marker
# range maps to a projection-introduced position, and the round trip of the
# backward and the forward map still holds with the marker on.
@test get_flat_length(print_document(pipe_on, node).output) ==
      get_flat_length(print_document(pipe_off, node).output) + 1

_pos_to_selection(iomap, k::Int) = map_reference_backward(iomap.projection, iomap,
    ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))

iomap_pon = print_document(pipe_on, node)

sel0 = _pos_to_selection(iomap_pon, 0)
@test sel0.head isa ProjectionReferenceStep

# Position 1 (just past the one-char marker) is the open delimiter.
sel1 = _pos_to_selection(iomap_pon, 1)
@test sel1.head isa FieldReferenceStep && sel1.head.name == "open"

for k in 0:get_flat_length(iomap_pon.output)
    sel = _pos_to_selection(iomap_pon, k)
    @test _S2T._text_side_flat(map_reference_forward(iomap_pon.projection, iomap_pon, sel)) == k
end
end # let

end # @testset "SyntaxToText collapse/expand marker"

@testset "SyntaxToText collapsed body" begin

# A collapsed SyntaxNode renders <marker?><open><ellipsis><close> with its
# children pruned. The flat-position round-trip must still hold in the
# collapsed state, and toggling back must restore the expanded output exactly.
let
_S2T = SyntaxModule
mk(s) = TextString(s)

node = SyntaxNode(SyntaxDocument[SyntaxLeaf("1"), SyntaxLeaf("2"), SyntaxLeaf("3")]; open="[", close="]", sep=", ")
pipe = RecursiveProjection(SyntaxToText())
p    = _S2T.SyntaxCompoundToText()

# Expanded output, captured for the restoration check below.
expanded = get_flat_string(print_document(pipe, node).output)
@test expanded == "[1, 2, 3]"

# Collapsed (no marker configured): open + ellipsis + close.
node.collapsed = true
collapsed = get_flat_string(print_document(pipe, node).output)
@test collapsed == "[…]"

# Flat-position round-trip holds while collapsed.
_pos_to_selection(iomap, k::Int) = map_reference_backward(iomap.projection, iomap,
    ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))

iomap_c = print_document(pipe, node)   # node.collapsed = true above
for k in 0:get_flat_length(iomap_c.output)
    sel = _pos_to_selection(iomap_c, k)
    @test _S2T._text_side_flat(map_reference_forward(iomap_c.projection, iomap_c, sel)) == k
end
# The ellipsis (position after the open delimiter) has no source coordinate.
@test _pos_to_selection(iomap_c, 1).head isa ProjectionReferenceStep
# `.children[i]…` input references have no image while collapsed.
@test map_reference_forward(iomap_c.projection, iomap_c, @reference(node, children[1].value{0})) === nothing

# Toggling back restores the expanded output byte-for-byte.
node.collapsed = false
@test get_flat_string(print_document(pipe, node).output) == expanded

# Empty node: collapsing adds no ellipsis (nothing to fold).
empty_node = SyntaxNode(SyntaxDocument[]; open="[", close="]", sep=", ")
empty_node.collapsed = true
@test get_flat_string(print_document(pipe, empty_node).output) == "[]"

# Reactivity: toggling `collapsed` invalidates the output spans cell.
react_node = SyntaxNode(SyntaxDocument[SyntaxLeaf("x")]; open="[", close="]", sep=", ")
out = print_document(pipe, react_node).output
_ = get_flat_string(out)                                    # force the spans cell
@test is_cell_valid(getfield(out.elements, :elements))
react_node.collapsed = true
@test !is_cell_valid(getfield(out.elements, :elements))
@test get_flat_string(out) == "[…]"
end # let

end # @testset "SyntaxToText collapsed body"

@testset "SyntaxToText plain-arrow navigation & Ctrl+Space toggle" begin
let
s2st = RecursiveProjection(SyntaxToText())
# Two leaves under an indented array, mirroring the `syntax` example.
node = SyntaxNode(
    SyntaxDocument[
        SyntaxLeaf("hello"; open="\"", close="\""),
        SyntaxLeaf("world"; open="\"", close="\""),
    ]; open="[\n", close="\n]", sep=",\n", indentation=1)

# Drive the SyntaxCompoundToText reader with `sel` as the current selection.
read_key(sel, key, mods=ModifierKeys()) = begin
    clear_selection!(node)
    set_selection!(node, sel)
    io = print_document(s2st, node)
    read_intent(s2st, nothing, Intent(KeyDown(key, mods; time = 0.0)), io).operation
end
op_path(sel, key, mods=ModifierKeys()) = begin
    op = read_key(sel, key, mods)
    op isa ReplaceSelectionOperation ? op.path : op
end

root   = EmptyReference()
child1 = @reference(node, children[1])            # .children[1]∅
child2 = @reference(node, children[2])            # .children[2]∅

@testset "plain Up and Down drive the tree once a whole element is selected" begin
    @test is_reference_equal(op_path(root,   :down),  child1)   # root → first child
    @test is_reference_equal(op_path(child1, :up),    root)     # child → parent
end

@testset "plain Up and Down match their Alt counterparts in structural mode" begin
    alt = ModifierKeys(alt=true)
    for (sel, key) in ((root, :down), (child1, :up))
        @test is_reference_equal(op_path(sel, key), op_path(sel, key, alt))
    end
end

@testset "a plain Left or Right puts the caret at the start or the end of a whole element" begin
    # Before the opening quote of the first leaf, and after the closing quote of
    # the second, as on a range of their characters. The end of the last leaf is
    # the start of the closing delimiter of the node, which the backward map names.
    @test is_reference_equal(op_path(child1, :left),  @reference(node, children[1].open{0}))
    @test is_reference_equal(op_path(child2, :right), @reference(node, close{0}))
end

@testset "a plain Left or Right on a whole element with no character moves to its sibling" begin
    bare = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf(""), SyntaxLeaf("b")]; sep=",")
    clear_selection!(bare)
    set_selection!(bare, @reference(bare, children[2]))
    op = read_intent(s2st, nothing, Intent(KeyDown(:right, ModifierKeys(); time = 0.0)), print_document(s2st, bare)).operation
    @test op isa ReplaceSelectionOperation
    @test is_reference_equal(op.path, @reference(bare, children[3]))
end

@testset "edges no-op" begin
    alt = ModifierKeys(alt=true)
    # :up at the root has no parent → the reader declines (nothing).
    @test read_key(root, :up) === nothing
    # Alt+Left at the first sibling / Alt+Right at the last stay put (same path).
    @test is_reference_equal(op_path(child1, :left, alt),  child1)
    @test is_reference_equal(op_path(child2, :right, alt), child2)
end

@testset "plain arrows with a character cursor are not tree navigation" begin
    # A character cursor inside a leaf must not do tree navigation.
    # :down has no text-domain meaning at console level → declines.
    # :right is handled by the console fallback (read_gesture on output TextBlock)
    # and returns a character-level cursor move, not a tree step.
    cursor = @reference(node, children[1].value{2})
    @test read_key(cursor, :down) === nothing
    right_op = read_key(cursor, :right)
    @test right_op isa ReplaceSelectionOperation
    @test is_reference_equal(right_op.path, (@reference(node, children[1].value{3})))
end

@testset "Ctrl+Space toggles structural ⇄ text" begin
    ctrl = ModifierKeys(ctrl=true)
    # text → structural: promote a leaf cursor to the whole leaf.
    cursor = @reference(node, children[1].value{2})
    promoted = op_path(cursor, :space, ctrl)
    @test is_reference_equal(strip_reference_types(promoted), strip_reference_types(child1))
    # structural → text: descend to the first leaf's value start.
    descended = op_path(child1, :space, ctrl)
    @test is_reference_equal(strip_reference_types(descended),
                             strip_reference_types(@reference(node, children[1].value{0})))
    # round-trip lands back in the same leaf (at its start — stateless).
    @test is_reference_equal(op_path(promoted, :space, ctrl), descended)
end

@testset "Ctrl+Space toggles a bare leaf (no compound above it)" begin
    # A `SyntaxLeaf` is not a compound, so the SyntaxCompound gesture table does not
    # reach it; the `@gestures SyntaxLeaf` table (fired by `SyntaxLeafToText`) gives a
    # lone leaf the same text⇄structural toggle. This is what makes Ctrl+Space work on
    # a bare `JsonNothing` / any single-leaf document, with every domain inheriting it
    # through the backward selection map.
    ctrl = ModifierKeys(ctrl=true)
    leaf = SyntaxLeaf("hi"; open="\"", close="\"")
    l2t  = RecursiveProjection(SyntaxToText())
    leaf_path(sel, key, mods=ModifierKeys()) = begin
        clear_selection!(leaf); set_selection!(leaf, sel)
        io = print_document(l2t, leaf)
        op = read_intent(l2t, nothing, Intent(KeyDown(key, mods; time = 0.0)), io).operation
        op isa ReplaceSelectionOperation ? op.path : op
    end
    # text cursor → the whole leaf (∅)
    promoted = leaf_path(@reference(leaf, value{1}), :space, ctrl)
    @test strip_reference_types(promoted) isa EmptyReference
    # whole leaf (∅) → a character cursor at the value start
    descended = leaf_path(EmptyReference(), :space, ctrl)
    @test is_reference_equal(strip_reference_types(descended),
                             strip_reference_types(@reference(leaf, value{0})))
    # Ctrl+Alt+Home selects the whole leaf from a character cursor
    whole = leaf_path(@reference(leaf, value{1}), :home, ModifierKeys(ctrl=true, alt=true))
    @test strip_reference_types(whole) isa EmptyReference
end
end # let
end # @testset "SyntaxToText plain-arrow navigation & Ctrl+Space toggle"

@testset "SyntaxConcatenation" begin

# A concatenation sequences its children and emits nothing of its own: no
# delimiters, no separator, no indent chrome, no fold marker — and so no caret
# that is not one of its children's.
let
_S2T = SyntaxModule
s2st = RecursiveProjection(SyntaxToText())

@testset "renders as its children, end to end" begin
    c = SyntaxConcatenation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")])
    out = print_document(s2st, c).output
    @test _s2t_span_texts(out) == ["a", "b"]   # exactly two spans: no chrome
    @test render(c) == "ab"

    # An empty concatenation renders nothing at all.
    @test isempty(_s2t_span_texts(print_document(s2st, SyntaxConcatenation()).output))
end

@testset "a concatenation is a compound, a leaf is not" begin
    c = SyntaxConcatenation(SyntaxDocument[SyntaxLeaf("a")])
    @test c isa SyntaxCompound
    @test !(SyntaxLeaf("a") isa SyntaxCompound)
    # It answers the compound contract with the defaults throughout.
    @test get_opening_delimiter(c) === nothing
    @test get_closing_delimiter(c) === nothing
    @test get_separator(c) === nothing
    @test get_indentation(c) == 0
    @test is_syntax_collapsed(c) == false
    @test is_syntax_collapsible(c) == false     # so it is never given a (dead) fold marker
end

@testset "a marker is never emitted for a concatenation" begin
    # Markers are configured on the projection, so a concatenation would be handed
    # one too if collapsibility were not part of the contract — a glyph that does
    # nothing when clicked.
    p_on = _S2T.SyntaxCompoundToText(expanded_marker=TextString("▾"),
                                     collapsed_marker=TextString("▸"))
    @test _S2T._active_marker(p_on, SyntaxConcatenation(SyntaxDocument[SyntaxLeaf("a")])) === nothing
    @test _S2T._active_marker(p_on, SyntaxNode(SyntaxDocument[SyntaxLeaf("a")])) !== nothing
end

@testset "nested in a node: every caret round-trips" begin
    # The flat round-trip harness, but with a concatenation between the node and
    # its leaves — every character offset must still map back to a selection that
    # forward-maps onto the same character.
    inner = SyntaxConcatenation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")])
    node = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), inner]; open="(", close=")", sep=",")
    p = _S2T.SyntaxCompoundToText()
    iomap = print_document(s2st, node)
    @test get_flat_string(iomap.output) == "(x,ab)"
    for k in 0:get_flat_length(iomap.output)
        sel = map_reference_backward(iomap.projection, iomap,
                  ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))
        @test _S2T._text_side_flat(map_reference_forward(iomap.projection, iomap, sel)) == k
    end
end

@testset "indentation is widened through a concatenation" begin
    # The parent widens every line-start indent its child reported, reading them
    # off the child's IoMap. A concatenation in between must still report them, or
    # everything beneath it silently stops being re-indented on splice.
    leaf   = SyntaxLeaf("k")
    inner  = SyntaxNode(SyntaxDocument[leaf]; open="[\n", close="\n]", indentation=1)
    outer  = SyntaxNode(SyntaxDocument[SyntaxConcatenation(SyntaxDocument[inner])];
                        open="{\n", close="\n}", indentation=1)
    through = get_flat_string(print_document(s2st, outer).output)
    # The same tree with the concatenation removed must render identically —
    # a concatenation contributes no characters of its own.
    direct = SyntaxNode(SyntaxDocument[inner]; open="{\n", close="\n}", indentation=1)
    @test through == get_flat_string(print_document(s2st, direct).output)
    @test occursin("\n    k", through)   # k is indented twice: once per indenting node
end

@testset "tree navigation walks into and out of a concatenation" begin
    # Tree navigation is registered on SyntaxCompound, so a concatenation is an
    # ordinary interior node: it can be selected, entered, and stepped past.
    inner = SyntaxConcatenation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")])
    node  = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), inner]; open="(", close=")", sep=",")

    read_key(sel, key, mods=ModifierKeys()) = begin
        clear_selection!(node)
        set_selection!(node, sel)
        read_intent(s2st, nothing, Intent(KeyDown(key, mods; time = 0.0)), print_document(s2st, node)).operation
    end
    op_path(sel, key, mods=ModifierKeys()) = begin
        op = read_key(sel, key, mods)
        op isa ReplaceSelectionOperation ? op.path : op
    end

    root   = EmptyReference()
    child1 = @reference(node, children[1])                 # the leaf "x"
    concat = @reference(node, children[2])                 # the concatenation
    inner1 = @reference(node, children[2].children[1])     # the leaf "a" inside it

    alt = ModifierKeys(alt=true)
    @test is_reference_equal(op_path(root,   :down),  child1)        # root → first child
    @test is_reference_equal(op_path(child1, :right, alt), concat)   # step onto the concatenation
    @test is_reference_equal(op_path(concat, :down),  inner1)        # descend INTO it
    @test is_reference_equal(op_path(inner1, :up),    concat)        # and back out
    @test is_reference_equal(op_path(concat, :left, alt),  child1)   # step back off it
end
end # let

end # @testset "SyntaxConcatenation"

@testset "SyntaxSeparation" begin

# A separation is a concatenation that also puts something between the children.
let
_S2T = SyntaxModule
s2st = RecursiveProjection(SyntaxToText())

@testset "joins its children with the separator" begin
    s = SyntaxSeparation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b"), SyntaxLeaf("c")];
                         separator=", ")
    out = print_document(s2st, s).output
    @test get_flat_string(out) == "a, b, c"
    @test render(s) == "a, b, c"
    # n children, n-1 separators, and nothing else.
    @test length(_s2t_span_texts(out)) == 5
    @test get_separator(s).first === :separator      # its own field name, not `sep`
end

@testset "an absent separator is a concatenation" begin
    # The separator is the whole difference between the two types, so without one
    # they must render identically.
    kids() = SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]
    bare = SyntaxSeparation(kids())
    @test get_separator(bare) === nothing
    @test render(bare) == render(SyntaxConcatenation(kids()))
    @test _s2t_span_texts(print_document(s2st, bare).output) == ["a", "b"]
    # An empty separator string means the same thing as none.
    @test get_separator(SyntaxSeparation(kids(); separator="")) === nothing
end

@testset "a cursor maps onto the separator, an edit does not map back to it" begin
    # One `separator` field renders n-1 spans. Forward, `.separator{k}` is placed on
    # the FIRST occurrence. Backward, no span maps to `.separator` at all — no single
    # one of them *is* the separator, and an edit there would change them all.
    s = SyntaxSeparation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b"), SyntaxLeaf("c")];
                         separator=", ")
    iomap = print_document(s2st, s)

    fwd = map_reference_forward(iomap.projection, iomap,
              @reference(s, separator{0}))
    # The forward image is a flat TextRangeReferenceStep; resolve it back to the span
    # it lands on to assert it is the first separator (element 2).
    flat = _S2T._text_side_flat(fwd)
    span_idx, _ = _S2T._flat_to_span_char(iomap.flat_elements, flat)
    @test span_idx == 2                       # the first separator, right after child 1

    # Backward from inside that first separator: projection-introduced chrome, NOT
    # `.separator{k}` — the same treatment SyntaxNode's `sep` already gets.
    back = map_reference_backward(iomap.projection, iomap,
                                  _S2T._make_span_range_path([1, 2], 1, 1))
    @test back !== nothing
    @test strip_reference_types(back).head isa ProjectionReferenceStep
end

@testset "nested in a node: every caret round-trips" begin
    inner = SyntaxSeparation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; separator="|")
    node  = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), inner]; open="(", close=")", sep=",")
    p = _S2T.SyntaxCompoundToText()
    iomap = print_document(s2st, node)
    @test get_flat_string(iomap.output) == "(x,a|b)"
    for k in 0:get_flat_length(iomap.output)
        sel = map_reference_backward(iomap.projection, iomap,
                  ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))
        @test _S2T._text_side_flat(map_reference_forward(iomap.projection, iomap, sel)) == k
    end
end

@testset "separation inside an indentation-bearing node" begin
    # SQL's `_comma_body` shape: a separated list laid out on indented lines.
    body = SyntaxSeparation(SyntaxDocument[SyntaxLeaf("1"), SyntaxLeaf("2")]; separator=",")
    node = SyntaxNode(SyntaxDocument[body]; open="[\n", close="\n]", indentation=1)
    @test occursin("\n  1,2", get_flat_string(print_document(s2st, node).output))
end

@testset "tree navigation walks into and out of a separation" begin
    inner = SyntaxSeparation(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; separator="|")
    node  = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), inner]; open="(", close=")", sep=",")
    op_path(sel, key) = begin
        clear_selection!(node)
        set_selection!(node, sel)
        op = read_intent(s2st, nothing, Intent(KeyDown(key, ModifierKeys(); time = 0.0)), print_document(s2st, node)).operation
        op isa ReplaceSelectionOperation ? op.path : op
    end
    sep_el = @reference(node, children[2])
    inner1 = @reference(node, children[2].children[1])
    @test is_reference_equal(op_path(sep_el, :down), inner1)   # descend into it
    @test is_reference_equal(op_path(inner1, :up),   sep_el)   # and back out
end
end # let

end # @testset "SyntaxSeparation"

@testset "Syntax wrappers" begin

# The four single-child wrappers are compounds like any other: they have a child, they
# lay out their own spans around it, and they are a level of the tree. The only thing
# that distinguishes them is how they address that child — `.content`, not `.children[i]`.
let
_S2T = SyntaxModule
s2st = RecursiveProjection(SyntaxToText())

@testset "a wrapper is a compound with exactly one child" begin
    d = SyntaxDelimitation(SyntaxLeaf("x"); opening_delimiter="(", closing_delimiter=")")
    @test d isa SyntaxWrapper
    @test d isa SyntaxCompound
    @test !(d isa SyntaxSequence)
    @test length(get_syntax_children(d)) == 1
    @test get_opening_delimiter(d).first === :opening_delimiter   # its own field name
    @test get_closing_delimiter(d).first === :closing_delimiter
end

@testset "each wrapper lays out the one job it owns" begin
    leaf = SyntaxLeaf("x")
    @test render(SyntaxDelimitation(leaf; opening_delimiter="(", closing_delimiter=")")) == "(x)"
    @test render(SyntaxNavigation(leaf)) == "x"          # an anchor, no spans of its own
    @test render(SyntaxCollapsible(leaf)) == "x"
    @test render(SyntaxIndentation(leaf; indentation=1)) == "x"   # chrome is not in `render`

    # Delimiters are independently optional — an opener with no closer is a real thing.
    @test render(SyntaxDelimitation(leaf; opening_delimiter="#")) == "#x"
    @test render(SyntaxDelimitation(leaf; closing_delimiter=";")) == "x;"
    # And an absent delimiter emits NO span, so it offers no caret.
    bare = print_document(s2st, SyntaxDelimitation(leaf)).output
    @test _s2t_span_texts(bare) == ["x"]

    # The indentation wrapper moves the lines that a break inside it starts, and
    # makes no break of its own.
    @test get_flat_string(print_document(s2st, SyntaxIndentation(leaf; indentation=1)).output) == "x"
    lines = SyntaxSeparation(SyntaxDocument[SyntaxLeaf("x"), SyntaxLeaf("y")]; separator="\n")
    ind = print_document(s2st, SyntaxIndentation(lines; indentation=1)).output
    @test get_flat_string(ind) == "x\n  y"
end

@testset "only a collapsible wrapper can collapse" begin
    leaf = SyntaxLeaf("x")
    @test is_syntax_collapsible(SyntaxCollapsible(leaf))
    @test !is_syntax_collapsible(SyntaxDelimitation(leaf))
    @test !is_syntax_collapsible(SyntaxIndentation(leaf))
    # A non-collapsible wrapper is never handed a fold marker (it would be a dead glyph).
    p_on = _S2T.SyntaxCompoundToText(expanded_marker=TextString("▾"),
                                     collapsed_marker=TextString("▸"))
    @test _S2T._active_marker(p_on, SyntaxIndentation(leaf)) === nothing
    @test _S2T._active_marker(p_on, SyntaxCollapsible(leaf)) !== nothing
    # Collapsed, the child is replaced by the ellipsis.
    folded = print_document(s2st, SyntaxCollapsible(leaf; collapsed=true)).output
    @test !occursin("x", get_flat_string(folded))
end

@testset "a caret round-trips through a .content hop" begin
    # The whole point: a wrapper adds a `.content` step to every path beneath it, and
    # every caret must still map back to a selection that forward-maps onto the same
    # character. This is what would break if the mappers still matched `.children[i]`.
    inner = SyntaxDelimitation(SyntaxLeaf("ab"); opening_delimiter="(", closing_delimiter=")")
    node  = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), inner]; open="[", close="]", sep=",")
    p = _S2T.SyntaxCompoundToText()
    iomap = print_document(s2st, node)
    @test get_flat_string(iomap.output) == "[x,(ab)]"
    for k in 0:get_flat_length(iomap.output)
        sel = map_reference_backward(iomap.projection, iomap,
                  ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))
        @test _S2T._text_side_flat(map_reference_forward(iomap.projection, iomap, sel)) == k
    end
end

@testset "the print gives a child the path that its compound gives it" begin
    # The context of a child holds its path, typed at each node: `.content` below a
    # wrapper, `.children[i]` below a sequence.
    wrapper = SyntaxDelimitation(SyntaxLeaf("x"); opening_delimiter="(", closing_delimiter=")")
    sequence = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; open="[", close="]", sep=",")
    for (node, steps) in ((wrapper, [Any[FieldReferenceStep("content")]]),
                          (sequence, [Any[FieldReferenceStep("children"), RangeReferenceStep(0, 1)],
                                      Any[FieldReferenceStep("children"), RangeReferenceStep(1, 2)]]))
        recorder = _SyntaxChildPathRecorder(s2st, Any[])
        get_flat_string(print_document(s2st.child, recorder, node, PrinterContext()).output)
        @test [collect(Any, get_reference_steps(path)) for path in recorder.paths] == steps
        @test all(path -> all(!isnothing, _s2t_path_types(path)), recorder.paths)
    end
end

@testset "wrappers stack" begin
    text(d) = get_flat_string(print_document(s2st, d).output)
    kids() = SyntaxDocument[SyntaxLeaf("1"), SyntaxLeaf("2")]

    # A delimited, indented, separated list, stacked out of wrappers. The breaks
    # are text, and the indentation moves the lines that the breaks inside it
    # start, so the break after `[` is inside the indentation.
    stacked(separator) = SyntaxDelimitation(
                  SyntaxIndentation(
                      SyntaxDelimitation(SyntaxSeparation(kids(); separator); opening_delimiter = "\n"),
                      indentation = 1);
                  opening_delimiter = "[", closing_delimiter = "\n]")
    @test text(stacked(",")) == "[\n  1,2\n]"

    # With a break in the separator, the stack lays out what the combined node does.
    combined = SyntaxNode(kids(); open="[\n", close="\n]", sep=",\n", indentation=1)
    @test text(combined) == "[\n  1,\n  2\n]"
    @test text(stacked(",\n")) == text(combined)

    # An indentation around each child indents nothing: each child starts on the
    # line that the break before it made, and holds no break of its own.
    other = SyntaxDelimitation(
                SyntaxSeparation(SyntaxDocument[SyntaxIndentation(SyntaxLeaf("1"); indentation=1),
                                                SyntaxIndentation(SyntaxLeaf("2"); indentation=1)];
                                 separator=",");
                opening_delimiter="[", closing_delimiter="]")
    @test text(other) == "[1,2]"
end

@testset "tree navigation walks into and out of a wrapper" begin
    # A wrapper IS a level of the tree: selecting a SyntaxDelimitation means "the
    # parenthesised thing, including its parens", which is a different selection from
    # selecting its content.
    inner = SyntaxDelimitation(SyntaxLeaf("a"); opening_delimiter="(", closing_delimiter=")")
    node  = SyntaxNode(SyntaxDocument[SyntaxLeaf("x"), inner]; open="[", close="]", sep=",")
    op_path(sel, key) = begin
        clear_selection!(node)
        set_selection!(node, sel)
        op = read_intent(s2st, nothing, Intent(KeyDown(key, ModifierKeys(); time = 0.0)), print_document(s2st, node)).operation
        op isa ReplaceSelectionOperation ? op.path : op
    end
    wrapper = @reference(node, children[2])            # the delimitation
    content = @reference(node, children[2].content)    # the leaf inside it

    @test is_reference_equal(op_path(wrapper, :down), content)   # descend through .content
    @test is_reference_equal(op_path(content, :up),   wrapper)   # and back out
    @test SyntaxModule._is_tree_selection(content)               # a .content step is a tree step
end
end # let

end # @testset "Syntax wrappers"

@testset "the key of an output line has one type for every count of spans" begin
    line(spans) = SyntaxModule._LineRecord(spans, 0, false, nothing)
    key(record) = SyntaxModule._make_output_line_key(record)
    five = line([TextString(string(k)) for k in 1:5])
    @test isconcretetype(typeof(key(five)))
    @test typeof(key(line([TextString("a")]))) === typeof(key(five))
    # The same spans in the same order give the same key, so the line is reused.
    @test isequal(key(line(copy(five.spans))), key(five))
    @test hash(key(line(copy(five.spans)))) == hash(key(five))
    @test !isequal(key(line(reverse(five.spans))), key(five))
end

end # test_syntax_to_text

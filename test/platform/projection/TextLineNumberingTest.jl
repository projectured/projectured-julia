using ProjecturedKernel.EventModule: KeyPress
using ProjecturedKernel.SelectionModule: set_selection!
using ProjecturedPlatform: TextModule
using ProjecturedPlatform.StyleModule: FixedMeasure, StyleFont, StyleText, color_default
using ProjecturedPlatform.TextModule: ReplaceTextRangeOperation, TextBlock, TextLine,
    TextLineNumbering, TextString, TextToGraphics, get_flat_string,
    make_flat_caret_reference, make_flat_range_reference, make_text_block

function test_text_line_numbering()

_font = StyleFont("Ubuntu Mono", 20)
_span(text) = TextString(text, _font, color_default)
_caret(k) = make_flat_caret_reference(k)

@testset "TextLineNumbering puts the number of each line in its gutter" begin
    input = TextBlock(TextLine(_span("abc")), TextLine(_span("def")))
    iomap = print_document(TextLineNumbering(), input)
    @test [get_flat_string(line.gutter.number) for line in iomap.output.elements] == ["1", "2"]
    @test [get_flat_string(line) for line in iomap.output.elements] == ["abc", "def"]
end

@testset "TextLineNumbering maps every caret to itself" begin
    # A number is in the gutter of its line, so it is no character: "abc" is 0:3,
    # the break 3:4, "def" 4:7.
    proj = TextLineNumbering()
    input = TextBlock(TextLine(_span("abc")), TextLine(_span("def")))
    iomap = print_document(proj, input)

    for k in 0:7
        @test map_reference_forward(proj, iomap, _caret(k)) == _caret(k)
        @test map_reference_backward(proj, iomap, _caret(k)) == _caret(k)
    end
    @test map_reference_forward(proj, iomap, make_flat_range_reference(1, 5)) ==
          make_flat_range_reference(1, 5)

    # The output selection follows the input selection, so a caret shows.
    set_selection!(input, _caret(5))
    @test strip_reference_types(iomap.output.selection) == _caret(5)

    op = read_intent(proj, nothing, Intent(ReplaceSelectionOperation(_caret(5))), iomap).operation
    @test op isa ReplaceSelectionOperation && op.path == _caret(5)
end

@testset "TextLineNumbering maps a caret in a text made of a string with line breaks" begin
    proj = TextLineNumbering()
    input = make_text_block("ab\ncd", StyleText(_font, color_default))
    iomap = print_document(proj, input)
    @test [get_flat_string(line.gutter.number) for line in iomap.output.elements] == ["1", "2"]
    for k in 2:4
        @test map_reference_forward(proj, iomap, _caret(k)) == _caret(k)
        @test map_reference_backward(proj, iomap, _caret(k)) == _caret(k)
    end
end

@testset "TextLineNumbering reads a key against its input, or returns nothing" begin
    proj = TextLineNumbering()
    input = TextBlock(TextLine(_span("abc")), TextLine(_span("def")))
    iomap = print_document(proj, input)
    set_selection!(input, _caret(5))
    # A key with a rule of the text is an edit at the caret of the input, lowered
    # to the run that holds it: "def", character 0.
    op = read_intent(proj, nothing, Intent(KeyDown(:backspace, ModifierKeys(); time = 0.0)), iomap).operation
    @test op isa ReplaceStringRangeOperation
    @test op isa ReplaceStringRangeOperation && op.replacement == "" &&
          is_reference_equal(strip_reference_types(op.reference), TextModule._text_replace_path(Int[2, 1], 0, 1))
    # A key with no rule gets no operation, and the gesture is never the answer.
    @test read_intent(proj, nothing, Intent(KeyDown(:escape, ModifierKeys(); time = 0.0)), iomap).operation === nothing
    # In a chain, the stage before the numbering then gets the key.
    measure = FixedMeasure(10, 18, 6, 0)
    chain = ChainingProjection(TextLineNumbering(), TextToGraphics(measure = measure))
    chain_iomap = print_document(chain, input)
    @test read_intent(chain, nothing, Intent(KeyDown(:escape, ModifierKeys(); time = 0.0)), chain_iomap).operation === nothing
    # Tab is an edit of the lines of the input, which stays flat: spaces from
    # column 1 of "def" up to the stop at column 4.
    tab = read_intent(chain, nothing, Intent(KeyPress('\t'; time = 0.0)), chain_iomap).operation
    @test tab isa ReplaceTextRangeOperation && tab.changes_indentation && tab.replacement == "   "
    # A line break is an edit of the lines of the input, which stays flat.
    enter = read_intent(chain, nothing, Intent(KeyPress('\n'; time = 0.0)), chain_iomap).operation
    @test enter isa ReplaceTextRangeOperation && enter.replacement == "\n"
    # A typed key: the string edit of the numbered output is declined, and the key
    # is read again against the input, so it types into "def" at character 1.
    op = read_intent(chain, nothing, Intent(KeyPress('x'; time = 0.0)), chain_iomap).operation
    @test op isa ReplaceStringRangeOperation &&
          is_reference_equal(strip_reference_types(op.reference), TextModule._text_replace_path(Int[2, 1], 1, 1))
end

end # test_text_line_numbering

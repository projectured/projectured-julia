# An edit of a break in a code block goes to its code: Enter inserts a `'\n'`, and
# Backspace at the start of a line or Delete at the end of one deletes a `'\n'`.

using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys, find_typed_character
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ProjectionModule: print_document, read_intent
using ProjecturedKernel.ReferenceModule: @reference
using ProjecturedKernel.SelectionModule: clear_selection!, set_selection!
using ProjecturedMarkdown.MarkdownModule: MarkdownCodeBlock, MarkdownRoot, MarkdownToSyntax
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsViewport
using ProjecturedPlatform.PrimitiveModule: ReplaceStringRangeOperation
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

function test_markdown_code_block_edit()
@testset "Enter, Backspace and Delete edit the breaks of a code block" begin

projection = ChainingProjection(RecursiveProjection(MarkdownToSyntax()),
                                RecursiveProjection(SyntaxToText()),
                                TextToGraphics(; measure = FixedMeasure(8, 12, 4, 0)))
document = MarkdownRoot([MarkdownCodeBlock("julia", "ab\ncd")])

# Every canvas of a graphics output, so the printer computes the layout.
# The event that a key gives its meaning by: the KeyPress of the character it
# types, or its KeyDown.
function _code_block_key_event(key, modifiers)
    character = find_typed_character(key)
    character === nothing ? KeyDown(key, modifiers; time = 0.0) :
                            KeyPress(character, modifiers; time = 0.0)
end

function _force_layout(node)
    if node isa GraphicsCanvas
        foreach(_force_layout, node.elements)
    elseif node isa GraphicsViewport
        _force_layout(node.content)
    end
end

# Put the caret at `selection`, press `key`, and evaluate what the key reads to.
function press!(selection, key)
    clear_selection!(document)
    set_selection!(document, selection)
    iomap = print_document(projection, document)
    _force_layout(iomap.output)
    op = read_intent(projection, nothing, Intent(_code_block_key_event(key, ModifierKeys())), iomap).operation
    op === nothing || evaluate_operation((document = document,), op)
    op
end

@test press!(@reference(document, elements[1].code{2}), :return) isa ReplaceStringRangeOperation
@test document.elements[1].code == "ab\n\ncd"
@test press!(@reference(document, elements[1].code{3}), :backspace) isa ReplaceStringRangeOperation
@test document.elements[1].code == "ab\ncd"
@test press!(@reference(document, elements[1].code{2}), :delete) isa ReplaceStringRangeOperation
@test document.elements[1].code == "abcd"

end # @testset
end

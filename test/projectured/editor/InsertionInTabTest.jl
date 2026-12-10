# A person opens an empty tab and makes a document in it with the keyboard only.
#
# `Ctrl+T` opens a tab that holds a `DocumentInsertion`, the name buffer, and puts
# the caret in its text. Escape leaves a `DocumentNothing`, and the Insert key
# turns it back into the name buffer. The buffer draws its prompt, narrows as the
# person types, and Enter commits the typed name to a fresh document.
#
# The whole sequence runs through **one standing iomap**, as a live editor keeps
# it. A fresh print for each step would hide the case this test is for: a row
# that the renderer resolves once and then reuses.

using Test

using ProjecturedExample: make_pane_json_projection_example
using ProjecturedJSON.JsonModule: JsonInsertion
using ProjecturedKernel.CellModule: Cell
using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.IoMapModule: get_iomap_output
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ProjectionModule: PrinterContext, print_document, read_intent
using ProjecturedKernel.ReferenceModule: EmptyReference, strip_reference_types
using ProjecturedKernel.SelectionModule: get_selection
using ProjecturedPlatform.DomainModule: DOCUMENT_INSERTION_PLACEHOLDER, DocumentInsertion,
    DocumentNothing
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, GraphicsViewport
using ProjecturedPlatform.PaneModule: PaneGroup, PaneTab, PaneTree, get_pane_focus,
    get_pane_groups
using ProjecturedPlatform.PrimitiveModule: PrimitiveString
using ProjecturedPlatform.StyleModule: FixedMeasure

# `evaluate_operation` reads the `document` field of an editor.
mutable struct _InsertTabMockEditor; document::Any; end

function test_insertion_in_tab()
@testset "A tab makes a document from a typed kind" begin

_stub = FixedMeasure(10, 18, 6, 0)

# The layout starts with one tab, not with an empty group. A group that was
# printed with no tab does not draw the first tab that arrives — the standing
# iomap keeps the empty pane it printed — so the key would reach nothing. That is
# a defect of its own, older than this test, and it is reproduced on `main`.
tree = PaneTree(PaneGroup(PaneTab[PaneTab("first", PrimitiveString("x"))]))
editor = _InsertTabMockEditor(tree)
projection = make_pane_json_projection_example(measure = _stub)
iomap = print_document(projection, nothing, tree,
                       PrinterContext(EmptyReference(), Cell(800), Cell(600),
                                      Dict{Symbol,Any}()))

# One gesture, read through the standing iomap and applied.
#
# The four-argument `Intent` form, which is what the editor loop runs. The
# three-argument form carries the gesture alone, and a text edit needs both: the
# layer that owns the caret answers an operation, and every stage above it
# translates that operation rather than the key. A harness that passes the raw
# event reaches the pane's own gestures and never the caret.
#
# The intent carries the bare gesture. `WindowInput` is what a window layer
# unwraps, and this chain has no window.
function press!(event)
    change = read_intent(projection, nothing, Intent(event), iomap)
    operation = change isa Intent ? change.operation : change
    operation === nothing || evaluate_operation(editor, operation)
    operation
end

type!(text) = for c in text; press!(KeyPress(c, ModifierKeys(); time = 0.0)); end

# What the tab that has the focus holds.
function content()
    focus = get_pane_focus(tree)
    focus === nothing && return nothing
    group, index = focus
    index == 0 ? nothing : group.tabs[index].content
end

# Every word the canvas draws, joined. A `show` of the canvas elides the nested
# elements, so it can not answer what a leaf deep in the tree says.
function drawn(node = get_iomap_output(iomap), depth = 0)
    depth > 40 && return ""
    node isa GraphicsText && return String(node.text) * " "
    node isa GraphicsCanvas &&
        return join([drawn(node.elements[i], depth + 1) for i in 1:length(node.elements)])
    node isa GraphicsViewport && return drawn(node.content, depth + 1)
    ""
end

@testset "Ctrl+T opens a tab on an empty name buffer" begin
    # Ctrl+Tab gives the first tab the focus, as opening a window does.
    press!(KeyPress('\t', ModifierKeys(ctrl = true); time = 0.0))
    press!(KeyDown(:t, ModifierKeys(ctrl = true); time = 0.0))
    @test length(get_pane_groups(tree)[1].tabs) == 2
    @test content() isa DocumentInsertion
    # The caret is in the text of the buffer, not on the tab. Without this the
    # first key reaches the tab strip and nothing happens.
    @test endswith(string(strip_reference_types(get_selection(tree))), ".content.value{0}")
end

@testset "Escape leaves the empty place, and Insert brings the name buffer back" begin
    press!(KeyDown(:escape, ModifierKeys(); time = 0.0))
    @test content() isa DocumentNothing
    press!(KeyDown(:insert, ModifierKeys(); time = 0.0))
    @test content() isa DocumentInsertion
end

@testset "The name buffer draws its prompt" begin
    # The row this test was written for. Without it the buffer reflects as a
    # struct with a `value` field, and a person sees no prompt at all.
    @test occursin(DOCUMENT_INSERTION_PLACEHOLDER, drawn())
end

@testset "Backspace and Delete edit the name buffer" begin
    # Each key reaches the buffer as an edit of the one character it removes, a
    # range and not a caret, through every stage of the standing iomap.
    type!("jsonx")
    press!(KeyDown(:backspace, ModifierKeys(); time = 0.0))
    @test content().value == "json"
    press!(KeyDown(:left, ModifierKeys(); time = 0.0))
    press!(KeyDown(:left, ModifierKeys(); time = 0.0))
    type!("x")
    @test content().value == "jsxon"
    press!(KeyDown(:left, ModifierKeys(); time = 0.0))
    press!(KeyDown(:delete, ModifierKeys(); time = 0.0))
    @test content().value == "json"
    # The caret is between "js" and "on", so two keys each way empty the buffer.
    press!(KeyDown(:backspace, ModifierKeys(); time = 0.0))
    press!(KeyDown(:backspace, ModifierKeys(); time = 0.0))
    press!(KeyDown(:delete, ModifierKeys(); time = 0.0))
    press!(KeyDown(:delete, ModifierKeys(); time = 0.0))
    @test content().value == ""
end

@testset "A typed name narrows and commits" begin
    type!("json")
    @test occursin("json", drawn())
    # Return types the character '\n'; every binding in the tree reads that `KeyPress`.
    press!(KeyPress('\n'; time = 0.0))
    # "json" is the alias `@domain Json` gives its own insertion, and an exact
    # name wins over every prefix, so the commit is unambiguous.
    @test content() isa JsonInsertion
end

end
end

using ProjecturedKernel.EventModule: KeyPress, find_typed_character
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.SelectionModule: get_selection
using ProjecturedPlatform: PaneModule
using ProjecturedPlatform.DomainModule: DocumentInsertion
using ProjecturedPlatform.PaneModule: PaneGroup, PaneSplit, PaneTab, PaneTree,
    default_new_pane_tab, find_pane_maximized_group, get_pane_content_path, get_pane_focus,
    get_pane_focus_title, get_pane_focused_group, get_pane_tab_reference,
    get_pane_tab_title_string, make_pane_focus_operation, make_pane_open_tab_operation,
    make_pane_split_operation
using ProjecturedPlatform.SerializationModule: pred_arguments
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.WidgetModule: WidgetLabel

# The keyboard: every chord of the pane table, driven through the whole chain so
# the test sees what a real keystroke sees — the widget layers get their say
# first, and the pane table answers what they declined.
mutable struct _PaneGestureMockEditor
    document::Any
end

# A document that has a title of its own.
@document struct _PaneTitledContent <: Document
    name::Any
end
PaneModule.get_document_title(content::_PaneTitledContent) = String(content.name)

function test_pane_gestures()
@testset "PaneTree gestures" begin

_stub = FixedMeasure(10, 18, 6, 0)
_tab(name) = PaneTab(name, WidgetLabel(name))
# The example projection, so a fresh tab's own content (an empty text document)
# renders like it does in the real layout.
_chain() = make_pane_projection_example(measure = _stub)

# Press a chord and apply whatever it produced, then re-print: a structural edit
# changes the tree the next keystroke is read against.
function _press!(editor, chord)
    proj = _chain()
    iomap = print_document(proj, editor.document)
    op = read_intent(proj, nothing, Intent(chord), iomap).operation
    op === nothing || evaluate_operation(editor, op)
    op
end

# The event that a key gives its meaning by: the KeyPress of the character it
# types, or its KeyDown.
function _pane_gesture_key(key, modifiers)
    character = find_typed_character(key)
    character === nothing ? KeyDown(key, modifiers; time = 0.0) :
                            KeyPress(character, modifiers; time = 0.0)
end
_ctrl(key) = _pane_gesture_key(key, ModifierKeys(ctrl = true))
_ctrl_shift(key) = _pane_gesture_key(key, ModifierKeys(ctrl = true, shift = true))
_ctrl_alt(key) = _pane_gesture_key(key, ModifierKeys(ctrl = true, alt = true))

# A tree of one group with two tabs, the first focused.
function _seeded()
    group = PaneGroup(PaneTab[_tab("a"), _tab("b")])
    tree = PaneTree(group)
    editor = _PaneGestureMockEditor(tree)
    evaluate_operation(editor, make_pane_focus_operation(tree, group, 1))
    (tree, group, editor)
end

@testset "Ctrl+T opens a tab in the focused group" begin
    tree, group, editor = _seeded()
    @test _press!(editor, _ctrl(:t)) !== nothing
    @test length(group.tabs) == 3
    @test get_pane_focus(tree) == (group, 3)
    @test get_pane_tab_title_string(group.tabs[3]) == "untitled"
    # The new tab holds an empty insertion, and the caret is in its text, so the
    # first key types the kind of its document.
    @test group.tabs[3].content isa DocumentInsertion
    @test string(strip_reference_types(get_selection(tree))) ==
          string(strip_reference_types(get_pane_content_path(tree, group, 3))) * ".value{0}"
    # The tab's own keys still work from there.
    @test _press!(editor, KeyDown(:f2, ModifierKeys(); time = 0.0)) !== nothing
    @test get_pane_focus_title(tree) == (group, 3)
    _press!(editor, KeyDown(:escape, ModifierKeys(); time = 0.0))
    _press!(editor, _ctrl(:w))
    @test length(group.tabs) == 2
end

@testset "a tab with an empty name is called after what it holds" begin
    tab = default_new_pane_tab()
    @test get_pane_tab_title_string(tab) == "untitled"
    tab.content = _PaneTitledContent("results")
    @test get_pane_tab_title_string(tab) == "results"
    tab.title.name.value = "mine"
    @test get_pane_tab_title_string(tab) == "mine"
    tab.title.name.value = ""
    @test get_pane_tab_title_string(tab) == "results"
    tab.content = _PaneTitledContent("   ")
    @test get_pane_tab_title_string(tab) == "untitled"
end

@testset "a split puts the caret in the insertion of its new tab" begin
    tree, group, editor = _seeded()
    _press!(editor, _ctrl(:backslash))
    right = tree.root.elements[2]
    @test get_pane_focus(tree) == (right, 1)
    @test right.tabs[1].content isa DocumentInsertion
    @test string(strip_reference_types(get_selection(tree))) ==
          string(strip_reference_types(get_pane_content_path(tree, right, 1))) * ".value{0}"
end

@testset "Ctrl+W closes the focused tab" begin
    tree, group, editor = _seeded()
    kept = group.tabs[2]
    _press!(editor, _ctrl(:w))
    @test length(group.tabs) == 1
    @test group.tabs[1] === kept
end

@testset "Ctrl+Shift+D duplicates the focused tab" begin
    tree, group, editor = _seeded()
    original = group.tabs[1]
    @test _press!(editor, _ctrl_shift(:d)) !== nothing
    @test length(group.tabs) == 3
    @test get_pane_focus(tree) == (group, 2)
    @test get_pane_tab_title_string(group.tabs[2]) == "a (2)"
    @test group.tabs[2].content !== original.content
    @test group.tabs[2].content.content == "a"
    # The plain chord is not the duplicate.
    @test _press!(editor, _ctrl(:d)) === nothing
    @test length(group.tabs) == 3
end

@testset "Ctrl+backslash splits vertically, the new pane on the right" begin
    tree, group, editor = _seeded()
    _press!(editor, _ctrl(:backslash))
    @test tree.root isa PaneSplit
    @test tree.root.orientation === :vertical
    @test tree.root.elements[1] === group
    @test get_pane_focus(tree)[1] === tree.root.elements[2]
end

@testset "Ctrl+Shift+backslash splits horizontally, the new pane below" begin
    tree, group, editor = _seeded()
    _press!(editor, _ctrl_shift(:backslash))
    @test tree.root isa PaneSplit
    @test tree.root.orientation === :horizontal
    @test tree.root.elements[1] === group
end

@testset "Ctrl+Alt and an arrow move the focus in that direction" begin
    tree, group, editor = _seeded()
    _press!(editor, _ctrl(:backslash))             # a second group, on the right
    right = tree.root.elements[2]
    @test get_pane_focus(tree)[1] === right

    _press!(editor, _ctrl_alt(:left))
    @test get_pane_focus(tree)[1] === group
    _press!(editor, _ctrl_alt(:right))
    @test get_pane_focus(tree)[1] === right
    # Nothing lies further right, so the focus stays.
    _press!(editor, _ctrl_alt(:right))
    @test get_pane_focus(tree)[1] === right
    # Nothing lies above or below a side-by-side pair either.
    _press!(editor, _ctrl_alt(:up))
    @test get_pane_focus(tree)[1] === right
end

@testset "Ctrl+Tab traverses the groups and wraps around" begin
    tree, group, editor = _seeded()
    _press!(editor, _ctrl(:backslash))
    right = tree.root.elements[2]
    @test get_pane_focus(tree)[1] === right

    _press!(editor, _ctrl(:tab))
    @test get_pane_focus(tree)[1] === group            # wrapped past the end
    _press!(editor, _ctrl(:tab))
    @test get_pane_focus(tree)[1] === right
    _press!(editor, _ctrl_shift(:tab))
    @test get_pane_focus(tree)[1] === group
end

@testset "Ctrl+PageDown and Ctrl+PageUp walk the tabs of the focused group" begin
    tree, group, editor = _seeded()
    @test get_pane_focus(tree) == (group, 1)
    _press!(editor, _ctrl(:page_down))
    @test get_pane_focus(tree) == (group, 2)
    _press!(editor, _ctrl(:page_down))
    @test get_pane_focus(tree) == (group, 1)           # wrapped
    _press!(editor, _ctrl(:page_up))
    @test get_pane_focus(tree) == (group, 2)
end

@testset "the chords still reach the pane with the caret inside a text document" begin
    # The reason the table needs modifiers at all: the plain keys belong to the
    # content. Put the caret *in* a text document and press each chord — the text
    # layer must decline every one of them, and the pane must act.
    group = PaneGroup(PaneTab[PaneTab("a", PrimitiveString("hello")),
                              PaneTab("b", PrimitiveString("world"))])
    tree = PaneTree(group)
    editor = _PaneGestureMockEditor(tree)
    caret = @reference ::PaneTree.root::PaneGroup.tabs::CellVector[1]::PaneTab.content::PrimitiveString.value::String{2}::Position
    evaluate_operation(editor, ReplaceSelectionOperation(caret))

    @test _press!(editor, _ctrl(:t)) !== nothing
    @test length(group.tabs) == 3

    _seed!() = evaluate_operation(editor, ReplaceSelectionOperation(caret))
    _seed!(); @test _press!(editor, _ctrl(:page_down)) !== nothing
    _seed!(); @test _press!(editor, _ctrl(:backslash)) !== nothing
    @test tree.root isa PaneSplit
    # With two groups there is somewhere to traverse to; with one there is not,
    # and Ctrl+Tab rightly does nothing.
    @test _press!(editor, _ctrl(:tab)) !== nothing
end

@testset "an unfocused tree declines every chord" begin
    tree = PaneTree(PaneGroup(PaneTab[_tab("a")]))
    editor = _PaneGestureMockEditor(tree)
    # Nothing is selected, so there is no focused group to act on. The one
    # exception is the traversal, which starts the focus at the first group.
    @test _press!(editor, _ctrl(:t)) === nothing
    @test _press!(editor, _ctrl(:w)) === nothing
    @test _press!(editor, _ctrl(:backslash)) === nothing
    @test _press!(editor, _ctrl_alt(:right)) === nothing
    @test _press!(editor, _ctrl(:tab)) !== nothing
    @test get_pane_focus(tree)[1] === tree.root
end

@testset "an empty group takes a new tab but has none to close" begin
    group = PaneGroup(PaneTab[])
    tree = PaneTree(group)
    editor = _PaneGestureMockEditor(tree)
    evaluate_operation(editor, make_pane_focus_operation(tree, group, 0))
    @test _press!(editor, _ctrl(:w)) === nothing
    @test _press!(editor, _ctrl(:t)) !== nothing
    @test length(group.tabs) == 1
    @test get_pane_focus(tree) == (group, 1)
end

@testset "Alt and an arrow walk from a whole tab, and stay inside its content" begin
    tree, group, editor = _seeded()
    _alt(key) = _pane_gesture_key(key, ModifierKeys(alt = true))
    whole_tab(i) = strip_reference_types(get_selection(tree)) ==
                   strip_reference_types(get_pane_tab_reference(tree, group, i))
    whole_content(i) = strip_reference_types(get_selection(tree)) ==
                       strip_reference_types(get_pane_content_path(tree, group, i))
    @test whole_tab(1)
    # Sideways from a whole tab: its neighbour, and the ends stay.
    _press!(editor, _alt(:right))
    @test whole_tab(2)
    _press!(editor, _alt(:right))
    @test whole_tab(2)
    _press!(editor, _alt(:left))
    @test whole_tab(1)
    _press!(editor, _alt(:left))
    @test whole_tab(1)
    # A whole tab is the top of the walk.
    _press!(editor, _alt(:up))
    @test whole_tab(1)
    # Down is the tab's content, as a whole, and not its title.
    _press!(editor, _alt(:down))
    @test whole_content(1)
    @test evaluate_reference(tree, get_selection(tree)) === group.tabs[1].content
    # The content has no sibling: the title is not an object of the content.
    _press!(editor, _alt(:right))
    @test whole_content(1)
    _press!(editor, _alt(:left))
    @test whole_content(1)
end

@testset "Escape from the content of a tab selects the whole tab" begin
    group = PaneGroup(PaneTab[PaneTab("a", PrimitiveString("hello")),
                              PaneTab("b", PrimitiveString("world"))])
    tree = PaneTree(group)
    editor = _PaneGestureMockEditor(tree)
    escape = KeyDown(:escape, ModifierKeys(); time = 0.0)
    whole_tab(i) = strip_reference_types(get_selection(tree)) ==
                   strip_reference_types(get_pane_tab_reference(tree, group, i))
    caret = @reference ::PaneTree.root::PaneGroup.tabs::CellVector[2]::PaneTab.content::PrimitiveString.value::String{2}::Position
    evaluate_operation(editor, ReplaceSelectionOperation(caret))
    @test _press!(editor, escape) !== nothing
    @test whole_tab(2)
    # A whole tab is the top of the walk, so a second Escape answers nothing.
    @test _press!(editor, escape) === nothing
    @test whole_tab(2)
    # The content as a whole goes to its tab too.
    evaluate_operation(editor, ReplaceSelectionOperation(get_pane_content_path(tree, group, 1)))
    @test _press!(editor, escape) !== nothing
    @test whole_tab(1)
    # With the caret in the name of the tab, Escape leaves the name.
    _press!(editor, KeyDown(:f2, ModifierKeys(); time = 0.0))
    @test get_pane_focus_title(tree) == (group, 1)
    @test _press!(editor, escape) !== nothing
    @test get_pane_focus_title(tree) === nothing
    @test whole_tab(1)
    # A modified Escape is not the rule.
    evaluate_operation(editor, ReplaceSelectionOperation(caret))
    _press!(editor, KeyDown(:escape, ModifierKeys(shift = true); time = 0.0))
    @test !whole_tab(2)
end

@testset "Ctrl+M maximizes the focused group, and Ctrl+M again gives back the layout" begin
    tree, group, editor = _seeded()
    _press!(editor, _ctrl(:backslash))             # a second group, on the right
    right = tree.root.elements[2]
    split = tree.root
    @test _press!(editor, _ctrl(:m)) !== nothing
    @test tree.maximized === right
    @test find_pane_maximized_group(tree) === right
    # The layout stays as it is.
    @test tree.root === split
    @test split.elements[1] === group && split.elements[2] === right
    # A new tab and a tab switch stay inside the group, and keep the maximize.
    _press!(editor, _ctrl(:t))
    _press!(editor, _ctrl(:page_down))
    @test get_pane_focus(tree) == (right, 1)
    @test find_pane_maximized_group(tree) === right
    @test _press!(editor, _ctrl(:m)) !== nothing
    @test tree.maximized === nothing
    @test find_pane_maximized_group(tree) === nothing
end

@testset "Ctrl+M does nothing with one group, or with no focus" begin
    tree, group, editor = _seeded()
    @test _press!(editor, _ctrl(:m)) === nothing
    @test tree.maximized === nothing
    tree = PaneTree(PaneSplit(:vertical, Any[PaneGroup(PaneTab[_tab("a")]),
                                             PaneGroup(PaneTab[_tab("b")])]))
    editor = _PaneGestureMockEditor(tree)
    @test _press!(editor, _ctrl(:m)) === nothing
    @test tree.maximized === nothing
end

@testset "a double click on a tab header only chooses the tab with one group" begin
    tree, group, editor = _seeded()
    proj = _chain()
    iomap = print_document(proj, tree)
    wanted = get_pane_tab_reference(tree, group, 1)
    target = nothing
    for y in 0:2:40, x in 0:2:400
        op = read_intent(proj, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation
        if op isa ReplaceSelectionOperation && op.path == wanted
            target = (x, y)
            break
        end
    end
    @test target !== nothing
    _mtt_move!(MttDriver(proj, tree, iomap), target..., 1.0)
    op = read_intent(proj, nothing, Intent(MouseClick(:left, target..., 2, ModifierKeys(); time = 1.0)), iomap).operation
    @test op isa ReplaceSelectionOperation && op.path == wanted
    @test tree.maximized === nothing
end

@testset "a focus move to a different group ends the maximize" begin
    # Two groups side by side, the right one maximized.
    function maximized()
        tree, group, editor = _seeded()
        _press!(editor, _ctrl(:backslash))
        right = tree.root.elements[2]
        _press!(editor, _ctrl(:m))
        @test find_pane_maximized_group(tree) === right
        (tree, group, right, editor)
    end
    # Ctrl+Tab, and the way back does not maximize again.
    tree, group, right, editor = maximized()
    _press!(editor, _ctrl(:tab))
    @test get_pane_focus(tree)[1] === group
    @test tree.maximized === nothing
    _press!(editor, _ctrl(:tab))
    @test get_pane_focus(tree)[1] === right
    @test find_pane_maximized_group(tree) === nothing
    # Ctrl+Alt and an arrow, to the neighbour in the layout.
    tree, group, right, editor = maximized()
    _press!(editor, _ctrl_alt(:left))
    @test get_pane_focus(tree)[1] === group
    @test tree.maximized === nothing
    # A split of the maximized group gives the focus to the new group.
    tree, group, right, editor = maximized()
    _press!(editor, _ctrl(:backslash))
    @test get_pane_focus(tree)[1] !== right
    @test tree.maximized === nothing
    # A close of its last tab removes the group.
    tree, group, right, editor = maximized()
    _press!(editor, _ctrl(:w))
    @test tree.root === group
    @test tree.maximized === nothing
    # A program that focuses a tab, or opens one with the focus, in the other group.
    tree, group, right, editor = maximized()
    evaluate_operation(editor, make_pane_focus_operation(tree, group, 2))
    @test tree.maximized === nothing
    tree, group, right, editor = maximized()
    evaluate_operation(editor, make_pane_open_tab_operation(tree, group, _tab("c")))
    @test get_pane_focus(tree) == (group, 3)
    @test tree.maximized === nothing
    # A program that opens a tab without the focus, or a split beside the
    # maximized group, leaves the focus and the maximize.
    tree, group, right, editor = maximized()
    evaluate_operation(editor, make_pane_open_tab_operation(tree, group, _tab("c"); focus = false))
    evaluate_operation(editor, make_pane_split_operation(tree, right; orientation = :horizontal,
                                                         side = :below, tab = _tab("d"), focus = false))
    @test get_pane_focused_group(tree) === right
    @test find_pane_maximized_group(tree) === right
    # A selection that goes to the other group by another way shows the layout,
    # because the window never hides the group that has the focus.
    tree, group, right, editor = maximized()
    evaluate_operation(editor, ReplaceSelectionOperation(get_pane_tab_reference(tree, group, 1)))
    @test tree.maximized === right
    @test find_pane_maximized_group(tree) === nothing
    # A selection outside the layout keeps the maximize.
    tree, group, right, editor = maximized()
    evaluate_operation(editor, ReplaceSelectionOperation(EmptyReference(PaneTree)))
    @test find_pane_maximized_group(tree) === right
end

@testset "a search finds a maximized group once, and a save drops the maximize" begin
    tree, group, editor = _seeded()
    _press!(editor, _ctrl(:backslash))
    right = tree.root.elements[2]
    _press!(editor, _ctrl(:m))
    @test tree.maximized === right
    @test length(search_references(tree, node -> node === right)) == 1
    @test first.(last(pred_arguments(tree))) == [:root]
end

end # testset
end # function

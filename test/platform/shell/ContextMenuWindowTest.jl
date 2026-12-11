# The context menu window, through the loop of a real editor.
#
# The tracking screen recognizes the right click, the screen gives it to the part
# at its point, the part and the parts around it answer from their own gesture
# tables, and the wrapper that keeps the context menu window opens the window. A
# menu is a window of its own on every backend — PAR-MANY-WINDOWS — so the proof is
# the window that appears, not the operation that comes back.

_cm_measure() = FixedMeasure(10, 18, 6, 0)

_cm_menu(labels...) = WidgetMenu(Any[WidgetMenuItem(label) for label in labels])

# A label with a menu of its own, and below it a label with none.
_cm_parts(; menu = _cm_menu("Cut", "Copy")) = WidgetComposite(Any[
    WidgetContextMenu(WidgetLabel("has a menu"), menu),
    WidgetLabel("has none"; position = Point2D(0, 40)),
])

# The window `W` at (100, 100) holds `document`, drawn with `projection`. A bare
# Escape that nothing took quits, as in an example window, so a test sees whether
# the window takes the Escape.
function _cm_editor(document = _cm_parts();
                    projection = make_widget_projection_example(measure = _cm_measure()))
    scene = make_window_scene(document, "W"; width = 400, height = 300)
    opened = make_opened_window_projections(; measure = _cm_measure())
    composed = make_window_scene_projection(projection;
                                            opened_window_projections = opened)
    document, projection = make_tracking_screen(scene, composed;
        inner_wrappers = [wrap_context_menu_window])
    backend = HeadlessBackend()
    editor = Editor(document, EscapeQuittingProjection(inner = projection); backend = backend,
                    devices = Device[Keyboard(), Mouse()], parts = Any[ProjecturedPlatform.DomainModule.DocumentHolders()])
    run_frame!(editor)
    (editor, backend, scene)
end

# One event in the window `window`, and one frame.
_cm_send!(editor, backend, event; window = :W) =
    (push_event!(backend, WindowInput(window, event)); run_frame!(editor))

# A press and a release of `button` in place: the gesture tracker makes a click of
# them, in the frame of the release.
function _cm_click!(editor, backend, button::Symbol, x, y, time; window = :W)
    none = ModifierKeys()
    _cm_send!(editor, backend, MouseDown(button, x, y, none; time = time); window)
    _cm_send!(editor, backend, MouseUp(button, x, y, none; time = time + 0.05); window)
end

_cm_menus(scene) = [window for window in scene.windows if window.style === :popup]

# The labels of the items of a menu, the marks of the layers among them.
_cm_labels(menu) = [string(item.action.label) for item in menu.elements
                    if item isa WidgetMenuItem]

_cm_force(value) = value isa Cell ? _cm_force(value[]) : value

# The state of the context menu wrapper: one `.content` below the drag tracker,
# which is one below the gesture tracker at the root of the editor's document.
_cm_state(editor) = editor.document.content.content

# The drawn content of the window `id`, as the editor printed it.
function _cm_drawn_window(editor, scene, id::Symbol)
    windows = _cm_force(_cm_force(get_iomap_output(editor.iomap)).windows)
    index = findfirst(window -> window.id === id, collect(scene.windows))
    _cm_force(windows[index].content)
end

# The output window `id`, as the editor printed it, with the place that a
# placement computes.
function _cm_output_window(editor, scene, id::Symbol)
    windows = _cm_force(_cm_force(get_iomap_output(editor.iomap)).windows)
    index = findfirst(window -> window.id === id, collect(scene.windows))
    _cm_force(windows[index])
end

# Where the window `window` of `scene` stands on the screen.
_cm_shown_place(editor, scene, window) =
    (shown = _cm_output_window(editor, scene, window.id); (Int(shown.x), Int(shown.y)))

# Where `text` is drawn in `node`, in the frame of `node`, or `nothing`.
function _cm_place_of(node, text, ox = 0, oy = 0)
    node = _cm_force(node)
    node === nothing && return nothing
    x = hasproperty(node, :x) ? ox + Int(_cm_force(node.x)) : ox
    y = hasproperty(node, :y) ? oy + Int(_cm_force(node.y)) : oy
    hasproperty(node, :text) && _cm_force(node.text) == text && return (x, y)
    if hasproperty(node, :elements)
        for element in _cm_force(node.elements)
            found = _cm_place_of(element, text, x, y)
            found === nothing || return found
        end
    end
    # A viewport, such as the pane of the rows of a list, holds its canvas.
    node isa GraphicsViewport && return _cm_place_of(node.content, text, x, y)
    nothing
end

# The innermost canvas of `node` that draws every one of `texts`, or `nothing`.
function _cm_canvas_holding(node, texts)
    node = _cm_force(node)
    hasproperty(node, :elements) || return nothing
    for element in _cm_force(node.elements)
        inner = _cm_canvas_holding(element, texts)
        inner === nothing || return inner
    end
    all(text -> _cm_place_of(node, text) !== nothing, texts) ? node : nothing
end

function test_context_menu_window()
@testset "the context menu window" begin

@testset "a right click on a part with a menu opens the menu at the pointer" begin
    editor, backend, scene = _cm_editor()
    _cm_click!(editor, backend, :right, 20, 10, 1.0)
    window = only(_cm_menus(scene))
    # At the point of the click, in the coordinates of the screen: the window is
    # at (100, 100).
    @test _cm_shown_place(editor, scene, window) == (100 + 20, 100 + 10)
    @test window.auto_dismiss
    @test _cm_labels(window.content) == ["Cut", "Copy"]
    # The state of the wrapper keeps what the window shows.
    state = _cm_state(editor)
    @test state isa ContextMenuWindowState
    @test state.shown == 1
    @test [title for (title, _) in state.layers] == ["WidgetContextMenu"]
end

# A menu has no position of its own, so a composite places it by the position of
# its part, and the menu stands where the part stands.
@testset "a part that has its own position lights, and a right click on it opens its menu" begin
    menu = WidgetContextMenu(WidgetLabel("placed"; position = Point2D(40, 60)), _cm_menu("Cut", "Copy"))
    editor, backend, scene = _cm_editor(WidgetComposite(Any[menu]))
    (x, y) = _cm_place_of(_cm_drawn_window(editor, scene, :W), "placed")
    @test (x, y) == (40, 60)
    _cm_send!(editor, backend, MouseMove(x + 2, y + 2; time = 0.9))
    @test get_mouse_target(menu) !== nothing
    _cm_click!(editor, backend, :right, x + 2, y + 2, 1.0)
    @test _cm_labels(only(_cm_menus(scene)).content) == ["Cut", "Copy"]
    # Before the part, where nothing is drawn, the menu is not under the pointer.
    _cm_send!(editor, backend, KeyDown(:escape, ModifierKeys(); time = 1.5))
    _cm_send!(editor, backend, MouseMove(5, 5; time = 2.0))
    @test get_mouse_target(menu) === nothing
    _cm_click!(editor, backend, :right, 5, 5, 2.1)
    @test isempty(_cm_menus(scene))
end

@testset "a right click on a part with no menu opens none" begin
    editor, backend, scene = _cm_editor()
    _cm_click!(editor, backend, :right, 20, 50, 1.0)
    @test isempty(_cm_menus(scene))
end

@testset "a left click opens no menu" begin
    editor, backend, scene = _cm_editor()
    _cm_click!(editor, backend, :left, 20, 10, 1.0)
    @test isempty(_cm_menus(scene))
end

# The window menu of the shell is the outermost layer, so F2 reaches it from any
# part of the window.
@testset "the window menu is the outermost layer; F2 shows more, Shift+F2 fewer" begin
    shell = WidgetShell(_cm_parts(); size = Point2D(400, 300),
                        context_menu = _cm_menu("Close window"))
    editor, backend, scene = _cm_editor(shell)
    (x, y) = _cm_place_of(_cm_drawn_window(editor, scene, :W), "has a menu")
    _cm_click!(editor, backend, :right, x + 2, y + 2, 1.0)
    state = _cm_state(editor)
    @test [title for (title, _) in state.layers] == ["WidgetContextMenu", "WidgetShell"]
    # The nearest menu shows first, alone and with no mark.
    @test _cm_labels(only(_cm_menus(scene)).content) == ["Cut", "Copy"]
    _cm_send!(editor, backend, KeyDown(:f2, ModifierKeys(); time = 1.2))
    window = only(_cm_menus(scene))
    @test state.shown == 2
    # Each layer starts with the mark of its part, and a separator stands between
    # the two.
    @test _cm_labels(window.content) ==
          ["WidgetContextMenu", "Cut", "Copy", "WidgetShell", "Close window"]
    elements = collect(window.content.elements)
    @test count(element -> element isa WidgetSeparator, elements) == 1
    @test !first(item for item in elements if item isa WidgetMenuItem).enabled
    # The window stays where it opened.
    @test _cm_shown_place(editor, scene, window) == (100 + x + 2, 100 + y + 2)
    # With every layer shown, F2 changes nothing.
    _cm_send!(editor, backend, KeyDown(:f2, ModifierKeys(); time = 1.3))
    @test state.shown == 2
    _cm_send!(editor, backend, KeyDown(:f2, ModifierKeys(shift = true); time = 1.4))
    @test state.shown == 1
    @test _cm_labels(only(_cm_menus(scene)).content) == ["Cut", "Copy"]
end

@testset "the window menu opens where no part has a menu" begin
    shell = WidgetShell(_cm_parts(); size = Point2D(400, 300),
                        context_menu = _cm_menu("Close window"))
    editor, backend, scene = _cm_editor(shell)
    (x, y) = _cm_place_of(_cm_drawn_window(editor, scene, :W), "has none")
    _cm_click!(editor, backend, :right, x + 2, y + 2, 1.0)
    @test [title for (title, _) in _cm_state(editor).layers] == ["WidgetShell"]
    @test _cm_labels(only(_cm_menus(scene)).content) == ["Close window"]
end

# A right click moves no selection: the row under the pointer is lit, and the
# binding of the part computes the menu from that part, so the menu needs no
# selection.
@testset "a right click on a row selects no row, and the menu around it opens" begin
    list = WidgetList(["one", "two", "three"]; width = 200)
    editor, backend, scene = _cm_editor(WidgetComposite(Any[
        WidgetContextMenu(list, _cm_menu("Remove"))]))
    @test get_widget_list_selected(list) == 0
    (x, y) = _cm_place_of(_cm_drawn_window(editor, scene, :W), "two")
    _cm_click!(editor, backend, :right, x + 2, y + 2, 1.0)
    @test get_widget_list_selected(list) == 0
    @test _cm_labels(only(_cm_menus(scene)).content) == ["Remove"]
    # A left click on the same row selects it, and its press closes the menu.
    _cm_click!(editor, backend, :left, x + 2, y + 2, 2.0)
    @test isempty(_cm_menus(scene))
    @test get_widget_list_selected(list) == 2
end

@testset "Escape closes the window and nothing else" begin
    editor, backend, scene = _cm_editor()
    _cm_click!(editor, backend, :right, 20, 10, 1.0)
    @test length(_cm_menus(scene)) == 1
    _cm_send!(editor, backend, KeyDown(:escape, ModifierKeys(); time = 1.2))
    @test isempty(_cm_menus(scene))
    # The Escape closes the popup, so the editor does not quit.
    @test !(editor.operation isa QuitEditorOperation)
    # The state forgets the window that is gone.
    @test _cm_state(editor).shown == 0
end

@testset "a choice runs the item and closes the window" begin
    chosen = Ref(0)
    menu = WidgetMenu(Any[WidgetMenuItem("Count"; action = editor -> (chosen[] += 1))])
    editor, backend, scene = _cm_editor(_cm_parts(; menu))
    _cm_click!(editor, backend, :right, 20, 10, 1.0)
    window = only(_cm_menus(scene))
    (x, y) = _cm_place_of(_cm_drawn_window(editor, scene, window.id), "Count")
    _cm_click!(editor, backend, :left, x + 2, y + 2, 2.0; window = window.id)
    @test chosen[] == 1
    @test isempty(_cm_menus(scene))
    @test _cm_state(editor).shown == 0
end

@testset "an item with an operation edits its part, and the window closes" begin
    label = WidgetLabel("has a menu")
    menu = WidgetMenu(Any[WidgetMenuItem("Rename";
                                         operation = ReplaceReferencedValueOperation(label, "content", "renamed"))])
    parts = WidgetComposite(Any[WidgetContextMenu(label, menu),
                                WidgetLabel("has none"; position = Point2D(0, 40))])
    editor, backend, scene = _cm_editor(parts)
    _cm_click!(editor, backend, :right, 20, 10, 1.0)
    window = only(_cm_menus(scene))
    (x, y) = _cm_place_of(_cm_drawn_window(editor, scene, window.id), "Rename")
    _cm_click!(editor, backend, :left, x + 2, y + 2, 2.0; window = window.id)
    @test label.content == "renamed"
    @test isempty(_cm_menus(scene))
    @test _cm_state(editor).shown == 0
end

@testset "Close in the menu of a tab closes that tab, and Ctrl+W closes the focused tab" begin
    # The window shows a tree of one group with `people.json` and `notes.md`, and
    # the caret is in `people.json`. The item names its command, and the window
    # routes the command to the tab of the menu when the menu opens.
    group = PaneGroup(PaneTab[PaneTab("people.json", WidgetLabel("people")),
                              PaneTab("notes.md", WidgetLabel("notes"))])
    tree = PaneTree(group)
    projection = ChainingProjection(RecursiveProjection(PaneToWidget()),
                                    make_widget_projection_example(measure = _cm_measure()))
    editor, backend, scene = _cm_editor(tree; projection)
    place = extend_reference(EmptyReference(),
                             FieldReferenceStep("content"), FieldReferenceStep("content"),
                             FieldReferenceStep("content"),
                             FieldReferenceStep("windows"), ElementReferenceStep(1),
                             FieldReferenceStep("content"))
    @test evaluate_reference(editor.document, place) === tree
    evaluate_operation(editor, read_rooted_operation(editor, place, make_pane_focus_operation(tree, group, 1)))
    run_frame!(editor)
    @test get_pane_focus(tree) == (group, 1)
    # The tree finds the header under the pointer, so the pointer moves there first.
    (x, y) = _cm_place_of(_cm_drawn_window(editor, scene, :W), "notes.md")
    _cm_send!(editor, backend, MouseMove(x + 2, y + 2; time = 0.9))
    _cm_click!(editor, backend, :right, x + 2, y + 2, 1.0)
    window = only(_cm_menus(scene))
    close = only(item for item in window.content.elements
                 if item isa WidgetMenuItem && item.action.label == "Close")
    @test close.command == ClosePaneTabCommand()
    @test close.enabled
    @test !isempty(close.keys) && close.keys == collect_command_keys(PaneTree, ClosePaneTabCommand())
    (cx, cy) = _cm_place_of(_cm_drawn_window(editor, scene, window.id), "Close")
    _cm_click!(editor, backend, :left, cx + 2, cy + 2, 2.0; window = window.id)
    @test [get_pane_tab_title_string(tab) for tab in group.tabs] == ["people.json"]
    @test get_pane_focus(tree) == (group, 1)
    @test isempty(_cm_menus(scene))
    # Ctrl+W goes along the selection, so it closes the focused tab.
    _cm_send!(editor, backend, KeyDown(:w, ModifierKeys(ctrl = true); time = 3.0))
    @test isempty(group.tabs)
end

@testset "a command runs the binding with no pointer, and the menu opens below" begin
    menu = _cm_menu("Cut", "Copy")
    wrap = WidgetContextMenu(WidgetButton("Run"; size = Point2D(80, 24)), menu)
    # The wrapper is as tall as what it draws, at the top left of the window.
    twin = WidgetContextMenu(WidgetButton("Run"; size = Point2D(80, 24)), menu)
    alone = print_document(make_widget_projection_example(measure = _cm_measure()), twin)
    height = Int(unwrap_cell(get_iomap_output(alone)).h[])
    editor, backend, scene = _cm_editor(WidgetComposite(Any[wrap]))
    # The path of the wrapper from the root of the editor: through the gesture
    # tracker, the drag tracker and the context menu wrapper to the screen.
    place = extend_reference(EmptyReference(),
                             FieldReferenceStep("content"), FieldReferenceStep("content"),
                             FieldReferenceStep("content"),
                             FieldReferenceStep("windows"), ElementReferenceStep(1),
                             FieldReferenceStep("content"),
                             FieldReferenceStep("elements"), ElementReferenceStep(1))
    @test evaluate_reference(editor.document, place) === wrap
    binding = only(filter(binding -> binding.domain == "context menu",
                          collect_document_gesture_bindings(WidgetContextMenu)))
    operation = read_rooted_operation(editor, place, binding.operation(wrap, nothing, nothing))
    @test operation !== nothing
    evaluate_operation(editor, operation)
    window = only(_cm_menus(scene))
    @test _cm_labels(window.content) == ["Cut", "Copy"]
    # With no point, the window stands below the wrapper, with the left edges
    # aligned and a gap of 2 pixels.
    @test _cm_shown_place(editor, scene, window) == (100, 100 + height + 2)
end

@testset "a menu with no room below the pointer opens above it" begin
    editor, backend, scene = _cm_editor()
    _cm_click!(editor, backend, :right, 20, 10, 1.0)
    window = only(_cm_menus(scene))
    # The backend fits the size, and writes the areas of the displays. The point
    # is at (120, 110) on the screen.
    window.width, window.height = 80, 60
    scene.display_areas = [(0, 0, 500, 150)]
    @test _cm_shown_place(editor, scene, window) == (120, 110 - 60)
    # No room on the right: it slides left.
    scene.display_areas = [(0, 0, 150, 150)]
    @test _cm_shown_place(editor, scene, window) == (70, 50)
end

@testset "a list with the top placement opens at the top center of its part, and keeps its width" begin
    button = WidgetButton("Run"; size = Point2D(300, 24))
    twin = WidgetButton("Run"; size = Point2D(300, 24))
    alone = print_document(make_widget_projection_example(measure = _cm_measure()), twin)
    width = Int(unwrap_cell(get_iomap_output(alone)).w[])
    editor, backend, scene = _cm_editor(WidgetComposite(Any[button]))
    place = extend_reference(EmptyReference(),
                             FieldReferenceStep("content"), FieldReferenceStep("content"),
                             FieldReferenceStep("content"),
                             FieldReferenceStep("windows"), ElementReferenceStep(1),
                             FieldReferenceStep("content"),
                             FieldReferenceStep("elements"), ElementReferenceStep(1))
    @test evaluate_reference(editor.document, place) === button
    names = ["alpha", "beta", "gamma"]
    list = WidgetChoiceList(; find = query -> WidgetChoice[WidgetChoice(name) for name in names
                                                           if occursin(query, name)],
                            choose = value -> nothing)
    placement = part -> make_part_top_placement(part; width_share = 0.5, minimum_width = 100,
                                                maximum_height = 200, gap = 8)
    operation = read_rooted_operation(editor, place, make_choice_list_operation("Find", list; placement))
    @test operation !== nothing
    evaluate_operation(editor, operation)
    run_frame!(editor)
    window = _cm_output_window(editor, scene, :widget_popup)
    @test is_window_placed(window)
    # The button is at the top left of the window at (100, 100): the list is half
    # as wide as it, in its middle, 8 below its top edge.
    listed = max(100, round(Int, width * 0.5))
    @test window.minimum_size == (listed, 0)
    @test window.maximum_size == (listed, 200)
    @test (window.x, window.y) == (100 + (width - listed) ÷ 2, 108)
    # A typed letter narrows the list, and the width stays.
    _cm_send!(editor, backend, KeyPress('a'; time = 1.0))
    @test list.query == "a"
    window = _cm_output_window(editor, scene, :widget_popup)
    @test window.maximum_size == (listed, 200)
    @test (window.x, window.y) == (100 + (width - listed) ÷ 2, 108)
end

@testset "a list that fills its offer is as wide as the minimum width that its placement sets" begin
    editor, backend, scene = _cm_editor(WidgetComposite(Any[WidgetButton("Run"; size = Point2D(300, 24))]))
    place = extend_reference(EmptyReference(),
                             FieldReferenceStep("content"), FieldReferenceStep("content"),
                             FieldReferenceStep("content"),
                             FieldReferenceStep("windows"), ElementReferenceStep(1),
                             FieldReferenceStep("content"),
                             FieldReferenceStep("elements"), ElementReferenceStep(1))
    list = WidgetChoiceList(; find = query -> WidgetChoice[WidgetChoice(name) for name in ("alpha", "beta")],
                            choose = value -> nothing, fills_offer = true)
    # The window fits its content, so its minimum width reaches the list as the
    # minimum of a range, and not as a slot.
    placement = part -> make_part_top_placement(part; width_share = 0.5, minimum_width = 250,
                                                maximum_height = 200, gap = 8)
    evaluate_operation(editor, read_rooted_operation(editor, place, make_choice_list_operation("Find", list; placement)))
    run_frame!(editor)
    @test _cm_output_window(editor, scene, :widget_popup).minimum_size == (250, 0)
    menu = _cm_canvas_holding(_cm_drawn_window(editor, scene, :widget_popup), ("alpha", "beta"))
    @test Int(_cm_force(menu.w)) == 250
end

@testset "the first key of an insertion opens its kinds under it, the next keys type into the field, and Return makes one" begin
    insertion = with_value_caret(DocumentInsertion(""), 0)
    editor, backend, scene = _cm_editor(insertion; projection = NaturalToGraphics(; measure = _cm_measure()))
    _cm_send!(editor, backend, KeyPress('t'; time = 1.0))
    @test insertion.value == "t"
    list = only(_cm_menus(scene)).content
    @test list isa WidgetChoiceList && list.query == "t"
    # The next key goes to the field, which keeps the selection, and its edit
    # opens the list again with the text of the field.
    _cm_send!(editor, backend, KeyPress('e'; time = 1.1))
    @test insertion.value == "te"
    list = only(_cm_menus(scene)).content
    @test list.query == "te"
    @test !occursin("query", string(strip_reference_types(editor.document.selection)))
    expected = list.find("te")
    @test !isempty(expected)
    _cm_send!(editor, backend, KeyPress('\n'; time = 1.2))
    @test isempty(_cm_menus(scene))
    @test scene.windows[1].content isa expected[1].value
end

@testset "Escape closes the kinds of an insertion and keeps its text" begin
    insertion = with_value_caret(DocumentInsertion(""), 0)
    editor, backend, scene = _cm_editor(insertion; projection = NaturalToGraphics(; measure = _cm_measure()))
    _cm_send!(editor, backend, KeyPress('t'; time = 1.0))
    @test length(_cm_menus(scene)) == 1
    _cm_send!(editor, backend, KeyDown(:escape, ModifierKeys(); time = 1.1))
    @test isempty(_cm_menus(scene))
    @test scene.windows[1].content === insertion && insertion.value == "t"
end

# The undo buffer of an editor records the key as one step, with the list inside
# the record: the window takes the list out of it, and the step keeps the text.
@testset "the kinds of an insertion in an undo buffer open, and the buffer records the text" begin
    insertion = with_value_caret(DocumentInsertion(""), 0)
    buffer = UndoBuffer(insertion)
    set_selection!(buffer, annotate_reference_types(buffer,
        ConcreteReference(FieldReferenceStep("content"), strip_reference_types(get_selection(insertion)))))
    projection = RecursiveProjection(TypeDispatchingProjection(
        UndoBuffer => UndoBufferToAnyProjection(), Any => NaturalToGraphics(; measure = _cm_measure())))
    editor, backend, scene = _cm_editor(buffer; projection)
    _cm_send!(editor, backend, KeyPress('t'; time = 1.0))
    @test insertion.value == "t"
    @test length(buffer.undo_entries) == 1
    list = only(_cm_menus(scene)).content
    @test list isa WidgetChoiceList && list.query == "t"
    _cm_send!(editor, backend, KeyPress('e'; time = 1.1))
    list = only(_cm_menus(scene)).content
    @test list.query == "te" && insertion.value == "te"
    expected = list.find("te")
    _cm_send!(editor, backend, KeyPress('\n'; time = 1.2))
    @test isempty(_cm_menus(scene))
    @test buffer.content isa expected[1].value
end

end # @testset
end # function

# The chrome a window is drawn in, and the rule that keeps it honest.

# A fake editor that holds its parts in a list, as an `Editor` does. It has the
# parts that the tools of the window read: the explorer section, the logs and the
# statistics of the frames.
mutable struct _ShellFakeEditor
    document::Any
    parts::Vector{Any}
end
_ShellFakeEditor(document) =
    _ShellFakeEditor(document, Any[ProjecturedPlatform.ExplorerModule.ExplorerSection("Explorer"),
                                   MessageLog(), GestureLog(), FaultLog(), FrameStatistics(),
                                   FrameTimeSeries()])

function ProjecturedKernel.EditorModule.get_editor_part(editor::_ShellFakeEditor, type::Type)
    index = findfirst(part -> part isa type, editor.parts)
    index === nothing && error("The fake editor has no part of type $(type).")
    editor.parts[index]
end

# Whether the tab at `index` of `group` has the focus. The group is compared by
# identity, because two groups can hold equal tabs.
_is_focused_at(tree, group, index) = begin
    focus = get_pane_focus(tree)
    focus !== nothing && focus[1] === group && focus[2] == index
end

# Every item of the menu bar, at any depth.
function _menu_items()
    found = WidgetMenuItem[]
    walk(node) = begin
        node isa WidgetMenuItem && (push!(found, node);
                                    node.submenu isa WidgetDocument && walk(node.submenu))
        node isa WidgetMenu && foreach(walk, collect(node.elements))
    end
    walk(make_window_menu_bar())
    found
end

# The command of a menu item or a button, done by the pane tree at its selection,
# as a press does it along the selection.
function _run_window_command(editor, tree, command)
    operation = make_command_operation(command, tree, get_selection(tree))
    operation === nothing || evaluate_operation(editor, operation)
    operation
end

# A backend that declares no output, so the window wrapper of `build_editor` puts
# the root in a window.
struct _ShellProbeBackend <: ProjecturedKernel.BackendModule.Backend end
ProjecturedKernel.BackendModule.initialize_backend!(::_ShellProbeBackend) = nothing
ProjecturedKernel.BackendModule.quit_backend!(::_ShellProbeBackend) = nothing
ProjecturedKernel.BackendModule.take_from_devices!(::_ShellProbeBackend, devices) =
    nothing
ProjecturedKernel.BackendModule.write_to_devices!(::_ShellProbeBackend, devices, output) = nothing

# Every text that `node` draws, read through its cells.
function _shell_texts(node, found = String[])
    node isa AbstractCell && return _shell_texts(node[], found)
    node isa GraphicsText && push!(found, string(node.text))
    node isa GraphicsCanvas && foreach(element -> _shell_texts(element, found), node.elements)
    node isa GraphicsViewport && _shell_texts(node.content, found)
    found
end

function test_window_shell()
@testset "the window shell" begin

# The items of `menu`, and not its separators.
_items(menu) = [item for item in menu.elements if item isa WidgetMenuItem]
_labels(menu) = [String(string(item.action.label)) for item in _items(menu)]
_submenu(menu, name) = begin
    found = [item for item in _items(menu) if string(item.action.label) == name]
    isempty(found) ? nothing : first(found).submenu
end

@testset "a menu item names the command of a part" begin
    # Each item of the window names a command, which a part does with its method;
    # the keys come from the table of that part, so no item carries a shortcut of
    # its own that takes a key from the part that answers it.
    leaves = [item for item in _menu_items() if item.submenu === nothing]
    @test !isempty(leaves)
    @test all(item -> item.command isa Command, leaves)
    @test all(item -> item.action.shortcut === nothing && item.action.callback === nothing, leaves)
end

@testset "the bar holds one menu of each make function, in order" begin
    file, view, help = make_window_file_menu(), make_window_view_menu(), make_window_help_menu()
    @test string(file.action.label) == "File"
    @test _labels(file.submenu) == ["New tab", "Open file…", "Go to file…", "Close tab", "Exit"]
    @test file.submenu.elements[5] isa WidgetSeparator
    commands = Dict(string(item.action.label) => item.command for item in file.submenu.elements
                    if item isa WidgetMenuItem)
    @test commands["Open file…"] == OpenFileWithDialogCommand()
    @test commands["Close tab"] == ClosePaneTabCommand()
    @test describe_gesture_pattern(only(collect_command_keys(PaneTree, OpenFileWithDialogCommand()))) ==
          describe_gesture_pattern(Shortcut(:o; ctrl = true))
    @test describe_gesture_pattern(only(collect_command_keys(PaneTree, GoToFileCommand()))) ==
          describe_gesture_pattern(Shortcut(:p; ctrl = true))
    @test string(view.action.label) == "View"
    @test _labels(view.submenu) ==
          ["Split vertically", "Split horizontally", "Gesture log", "Appearance", "Settings"]
    @test string(help.action.label) == "Help"
    @test _labels(help.submenu) == ["Documents", "Projections", "About"]
    @test _labels(make_window_menu_bar()) == ["File", "View", "Help"]
    # A host's own menus come after File and View, and Help is the last menu.
    extra = WidgetMenuItem("Run"; submenu = WidgetMenu(Any[make_window_command("Go", _ -> nothing)]))
    bar = make_window_menu_bar(; extra = [extra])
    @test _labels(bar) == ["File", "View", "Run", "Help"]
    @test bar.elements[3] === extra
end

@testset "the Help menu offers the tool of a wrapper only when the wrapper is on" begin
    @test _labels(make_window_help_menu(; gesture_help = true).submenu) ==
          ["Gestures", "Documents", "Projections", "About"]
    @test _labels(make_window_help_menu(; command_palette = true).submenu) ==
          ["Command palette", "Documents", "Projections", "About"]
    help = make_window_help_menu(; gesture_help = true, command_palette = true)
    @test _labels(help.submenu) == ["Gestures", "Command palette", "Documents", "Projections", "About"]
    # The key reaches the wrapper itself, so the item carries none, and its
    # tooltip names the key that the wrapper binds.
    for (item, key) in zip(collect(help.submenu.elements)[1:2], (HELP_GESTURE, COMMAND_PALETTE_GESTURE))
        @test item.action.shortcut === nothing
        @test item.tooltip.keys == Any[key]
    end
    bar = make_window_menu_bar(; gesture_help = true, command_palette = true)
    @test _labels(_submenu(bar, "Help"))[1:2] == ["Gestures", "Command palette"]
end

@testset "each Help item opens its tab, and a second use opens no other" begin
    tree = PaneTree(PaneGroup(PaneTab[PaneTab("a", PrimitiveString("x"))]))
    group = first(get_pane_groups(tree))
    first_tab() = apply_pane_operation!(tree, make_pane_focus_operation(tree, group, 1))
    first_tab()
    editor = _ShellFakeEditor(tree)
    # A host gives the page of its own program.
    page = AboutPage(; name = "Host", version = "2.0")
    help = make_window_help_menu(; about = _ -> page)
    # A tree opens in a navigator, which shows one group or one type at a time;
    # the page about the program is short and opens bare.
    shown(tab) = (document = get_wrapped_document(tab.content);
                  document isa Navigator ? document.content : document)
    holding(type) = [shown(tab) for tab in group.tabs if shown(tab) isa type]
    for (item, type) in zip(help.submenu.elements, [DocumentTypeList, ProjectionList, AboutPage])
        _run_window_command(editor, tree, item.command)
        @test length(holding(type)) == 1
        first_tab()
        _run_window_command(editor, tree, item.command)
        @test length(holding(type)) == 1
        @test _is_focused_at(tree, group, findfirst(tab -> shown(tab) isa type, collect(group.tabs)))
    end
    @test only(holding(AboutPage)) === page
    @test length(group.tabs) == 4
    tab(type) = only(tab for tab in group.tabs if shown(tab) isa type)
    @test get_wrapped_document(tab(DocumentTypeList).content) isa Navigator
    @test get_wrapped_document(tab(ProjectionList).content) isa Navigator
    @test get_wrapped_document(tab(AboutPage).content) === page
    # The tab of a navigator is titled by its page, here the root of the tree.
    @test get_pane_tab_title_string(tab(DocumentTypeList)) == "Documents"
    @test get_pane_tab_title_string(tab(ProjectionList)) == "Projections"
    # A saved window keeps the tree and the address of the page as a path, and the
    # acquire after the load builds the groups that the path reaches.
    navigator = get_wrapped_document(tab(DocumentTypeList).content)
    update_help_groups!(navigator.content)
    navigator.address = extend_reference(EmptyReference(), FieldReferenceStep("children"), ElementReferenceStep(2))
    text = print_pred_text(navigator)
    again = parse_pred_text(text)
    @test again isa Navigator && again.content isa DocumentTypeList
    @test isempty(again.content.children)
    update_help_groups!(again.content)
    @test get_navigator_page(again) === again.content.children[2]
end

@testset "the shell prints what it holds with the step of its field" begin
    seen = String[]
    recording = ReferenceDispatchingProjection(reference -> begin
        push!(seen, repr(strip_reference_types(reference)))
        IdentityProjection()
    end)
    shell = WidgetShell(PrimitiveString("x"); size = Point2D(200, 100))
    iomap = print_document(make_window_shell_projection(recording; measure = FontFileMeasure()), shell)
    collect(iomap.output.elements)     # the shell prints its bands when it draws
    @test seen == [".content"]
end

@testset "a menu command does what the key does" begin
    tree = PaneTree(PaneGroup(PaneTab[PaneTab("a", PrimitiveString("x"))]))
    apply_pane_operation!(tree, make_pane_focus_operation(tree, first(get_pane_groups(tree)), 1))
    editor = _ShellFakeEditor(tree)
    before = sum(length(group.tabs) for group in get_pane_groups(tree))

    new_tab = only(item for item in _menu_items() if string(item.action.label) == "New tab")
    _run_window_command(editor, tree, new_tab.command)
    @test sum(length(group.tabs) for group in get_pane_groups(tree)) == before + 1

    split = only(item for item in _menu_items() if string(item.action.label) == "Split vertically")
    groups = length(get_pane_groups(tree))
    _run_window_command(editor, tree, split.command)
    @test length(get_pane_groups(tree)) == groups + 1
end

@testset "View opens a gesture log, and only once" begin
    tree = PaneTree(PaneGroup(PaneTab[PaneTab("a", PrimitiveString("x"))]))
    first_tab() = apply_pane_operation!(tree,
        make_pane_focus_operation(tree, first(get_pane_groups(tree)), 1))
    first_tab()
    editor = _ShellFakeEditor(tree)
    holding() = [(group, index) for group in get_pane_groups(tree)
                 for (index, tab) in enumerate(group.tabs) if tab.content isa GestureLog]
    open_log = only(item for item in _menu_items() if string(item.action.label) == "Gesture log")

    _run_window_command(editor, tree, open_log.command)
    @test length(holding()) == 1
    # A second press gives the focus back to that tab and opens no other.
    first_tab()
    _run_window_command(editor, tree, open_log.command)
    @test length(holding()) == 1
    (group, index) = only(holding())
    focus = get_pane_focus(tree)
    @test focus[1] === group && focus[2] == index
end

@testset "a tool button reaches its tool, and opens one only when there is none" begin
    # Two groups, and the focus in the first one.
    left = PaneGroup(PaneTab[PaneTab("a", PrimitiveString("x"))])
    right = PaneGroup(PaneTab[PaneTab("b", PrimitiveString("y"))])
    tree = PaneTree(PaneSplit(:vertical, Any[left, right]))
    focus(group, index) = apply_pane_operation!(tree, make_pane_focus_operation(tree, group, index))
    focus(left, 1)
    editor = _ShellFakeEditor(tree)
    given = Any[]
    make = editor_seen -> (push!(given, editor_seen); GestureLog())
    button = make_window_tool_command("Gesture log", GestureLog; icon = :keyboard, make = make)
    @test button isa WidgetToolbarItem
    @test button.command isa ReachPaneToolCommand
    press() = _run_window_command(editor, tree, button.command)
    holding() = [(group, index) for group in get_pane_groups(tree)
                 for (index, tab) in enumerate(group.tabs)
                 if get_wrapped_document(tab.content) isa GestureLog]
    tabs() = sum(length(group.tabs) for group in get_pane_groups(tree))

    # The first press makes one, with the editor, and gives it the focus.
    before = tabs()
    press()
    @test tabs() == before + 1
    @test length(holding()) == 1
    @test only(given) === editor
    (group, index) = only(holding())
    @test _is_focused_at(tree, group, index)

    # A second press, from elsewhere, makes none and reaches the same tab.
    focus(left, 1)
    press()
    @test tabs() == before + 1
    @test length(given) == 1
    @test _is_focused_at(tree, group, index)

    # The focused group is searched first: with a log in each group, the press
    # reaches the one beside the person.
    other = group === left ? right : left
    apply_pane_operation!(tree, make_pane_open_tab_operation(tree, other,
                                                             PaneTab("log", GestureLog())))
    focus(other, 1)
    press()
    @test get_pane_focus(tree)[1] === other
    @test get_wrapped_document(other.tabs[get_pane_focus(tree)[2]].content) isa GestureLog
end

@testset "a tool inside a wrapper counts as the tool" begin
    wrapped = ClipboardSlice(GestureLog(), EmptyReference())
    tree = PaneTree(PaneGroup(PaneTab[PaneTab("a", PrimitiveString("x")),
                                      PaneTab("log", wrapped)]))
    group = first(get_pane_groups(tree))
    apply_pane_operation!(tree, make_pane_focus_operation(tree, group, 1))
    editor = _ShellFakeEditor(tree)
    button = make_window_tool_command("Gesture log", GestureLog)
    _run_window_command(editor, tree, button.command)
    @test length(group.tabs) == 2
    @test _is_focused_at(tree, group, 2)
end

@testset "the toolbar holds the tools of the window, as pictures" begin
    labels(bar) = [String(string(item.action.label)) for item in bar.elements]
    tools = ["Explorer", "Files", "Evaluator", "Message log", "Gesture log", "Fault log",
             "Frame statistics", "Frame times", "Selection", "Appearance", "Settings"]
    # With no assistant the window has none, and no button for one.
    @test labels(make_window_toolbar()) == tools
    bar = make_window_toolbar(; assistant = _ -> Assistant())
    @test labels(bar) == insert!(copy(tools), 3, "Assistant")
    @test all(item -> item isa WidgetToolbarItem, bar.elements)
    @test [item.action.icon for item in bar.elements] ==
          [:folder_tree, :folder, :chat, :terminal, :scroll_text, :keyboard, :warning, :chart, :chart_line, :crosshair,
           :palette, :settings]
    # The tooltip names the tool as its title, because the picture does not, and
    # its text does not say the name again.
    note(item) = only(get_wrapped_operation(read_gesture(item, MouseDwell(0, 0; time = 0.0))).layers)[2]
    @test all(item -> note(item).title == item.action.label &&
                      !startswith(note(item).text, item.action.label), bar.elements)
    # What the band draws is pictures and no word.
    texts = Any[]
    walk(canvas) = for element in canvas.elements
        element = element isa Cell ? element[] : element
        element isa GraphicsText && push!(texts, element)
        element isa GraphicsCanvas && walk(element)
    end
    walk(print_document(make_widget_projection_example(), bar).output)
    # Every text is a glyph of the icon font, one for each tool, in the order of
    # the band.
    value(v) = v isa Cell ? v[] : v
    @test all(t -> compute_font_path(value(t.font)) == compute_font_path(StyleFont("Lucide", 20)), texts)
    @test [string(value(t.text)) for t in texts] ==
          [string(find_icon_character(item.action.icon)) for item in bar.elements]
    # A host's own buttons come after the tools.
    extra = make_window_command("Run", _ -> nothing)
    @test last(make_window_toolbar(; extra = [extra]).elements) === extra
end

@testset "each tool button opens its tool, and a second press opens no other" begin
    tree = PaneTree(PaneGroup(PaneTab[PaneTab("a", PrimitiveString("x"))]))
    group = first(get_pane_groups(tree))
    first_tab() = apply_pane_operation!(tree, make_pane_focus_operation(tree, group, 1))
    first_tab()
    editor = _ShellFakeEditor(tree)
    bar = make_window_toolbar(; assistant = _ -> Assistant())
    types = [Explorer, WorkspaceExplorer, Assistant, EvaluatorToplevel, MessageLog, GestureLog, FaultLog,
             FrameStatistics, FrameTimeSeries, SelectionInspector]
    holding(type) = count(tab -> get_wrapped_document(tab.content) isa type, group.tabs)
    for (item, type) in zip(bar.elements, types)
        _run_window_command(editor, tree, item.command)
        @test holding(type) == 1
        first_tab()
        _run_window_command(editor, tree, item.command)
        @test holding(type) == 1
    end
    @test length(group.tabs) == 1 + length(types)
end

@testset "the Files tool opens the folder the window names, else the working directory" begin
    folders(tree) = [get_wrapped_document(tab.content).workspace.folders[1].pathname
                     for group in get_pane_groups(tree) for tab in group.tabs
                     if get_wrapped_document(tab.content) isa WorkspaceExplorer]
    press_files(bar) = begin
        tree = PaneTree(PaneGroup(PaneTab[PaneTab("a", PrimitiveString("x"))]))
        apply_pane_operation!(tree, make_pane_focus_operation(tree, first(get_pane_groups(tree)), 1))
        files = only(filter(item -> string(item.action.label) == "Files", bar.elements))
        _run_window_command(_ShellFakeEditor(tree), tree, files.command)
        folders(tree)
    end
    @test press_files(make_window_toolbar()) == [pwd()]
    folder = mktempdir()
    named = make_window_toolbar(; files = _ -> WorkspaceExplorer(Workspace([WorkspaceFolder("here", folder)])))
    @test press_files(named) == [folder]
end

@testset "the pointer lights what it is over, in the bands and in the content" begin
    # A window with a toolbar of its own and the tooltip window, because the moves
    # that the screen gives on must reach the bands, and the tooltip must not take
    # them. The wrappers of the window go around the shell.
    press = WidgetButton("Press"; size = Point2D(120, 40))
    command = make_window_command("Run", editor -> nothing)
    parts = make_editor_parts(make_window_shell_document(VerticalLayout(Any[press]);
                                                         toolbar = WidgetToolbar(Any[command])),
                              make_window_shell_projection(make_layout_projection_example(); measure = FontFileMeasure());
                              tabs = false, appearance = false, gesture_log = true)
    document, projection = parts.document, parts.projection
    scene = make_window_scene(document, "shell"; width = 400, height = 300)
    composed = make_window_scene_projection(projection;
        opened_window_projections = make_opened_window_projections(; measure = FontFileMeasure()))
    tracked, tracking = make_tracking_screen(scene, composed;
                                             inner_wrappers = [wrap_tooltip_window])
    backend = HeadlessBackend()
    editor = Editor(tracked, tracking; backend = backend, devices = Device[Keyboard(), Mouse()])
    run_frame!(editor)
    time = Ref(0.0)
    move!(x, y) = (push_event!(backend, WindowInput(:shell, MouseMove(x, y; time = time[] += 0.01)));
                   run_frame!(editor))
    value(v) = v isa Cell ? value(v[]) : v
    function place_of(text, node = print_document(composed, scene).output.windows[1].content,
                      ox = 0, oy = 0)
        node = value(node)
        node === nothing && return nothing
        x = hasproperty(node, :x) ? ox + Int(value(node.x)) : ox
        y = hasproperty(node, :y) ? oy + Int(value(node.y)) : oy
        hasproperty(node, :text) && value(node.text) == text && return (x, y)
        if hasproperty(node, :elements)
            for element in value(node.elements)
                found = place_of(text, element, x, y)
                found === nothing || return found
            end
        end
        nothing
    end
    (rx, ry) = place_of("Run")
    (px, py) = place_of("Press")
    move!(rx + 2, ry + 2)
    @test get_mouse_target(command) !== nothing
    move!(px + 2, py + 2)
    @test get_mouse_target(command) === nothing
    @test get_mouse_target(press) !== nothing
    move!(390, 290)
    @test get_mouse_target(press) === nothing
end

@testset "the status bar says where the person is" begin
    tree = PaneTree(PaneGroup(PaneTab[PaneTab("a.json", PrimitiveString("x"))]))
    apply_pane_operation!(tree, make_pane_focus_operation(tree, first(get_pane_groups(tree)), 1))
    bar = make_window_status_bar(tree; extra = String["Ready"])
    segments = [string(bar.elements[i]) for i in 1:length(bar.elements)]
    @test segments[1] == "a.json"        # the focused tab
    @test last(segments) == "Ready"      # what the host appended

    # And it FOLLOWS the window: a second tab taking the focus changes what the
    # band says, without the band being rebuilt.
    apply_pane_operation!(tree, make_pane_open_tab_operation(
        tree, first(get_pane_groups(tree)), PaneTab("b.json", PrimitiveString("y"))))
    apply_pane_operation!(tree, make_pane_focus_operation(tree, first(get_pane_groups(tree)), 2))
    @test string(bar.elements[1]) == "b.json"
end

@testset "a window with no tree still has a status bar" begin
    bar = make_window_status_bar(PrimitiveString("x"))
    @test string(bar.elements[1]) == ""
end

@testset "the status line keeps its text off the edges" begin
    measure = FontFileMeasure()
    recursion = RecursiveProjection(TypeDispatchingProjection(
        WidgetToGraphics(; measure = measure).dispatch))
    bar = make_window_status_bar(PrimitiveString("x"); extra = ["ready"])
    output = print_document(recursion, nothing, bar, PrinterContext()).output
    value(v) = v isa Cell ? v[] : v
    texts = [value(e) for e in output.elements if value(e) isa GraphicsText]
    ready = only(t for t in texts if value(t.text) == "ready")
    # The line is the line box of the text in the font the bar draws it with.
    line = compute_line_box(measure, "ready", value(ready.font)).height
    # Four pixels above and below the text, and eight before it.
    @test Int(value(ready.y)) == 4
    @test Int(value(ready.x)) >= 8
    @test Int(value(output.h)) == line + 8
end

@testset "a window that records nothing offers no tool and no item that stay empty" begin
    labels(bar) = [String(string(item.action.label)) for item in bar.elements]
    @test labels(make_window_toolbar(; recorded = ())) ==
          ["Explorer", "Files", "Evaluator", "Selection", "Appearance", "Settings"]
    @test "Gesture log" ∉ _labels(_submenu(make_window_menu_bar(; recorded = ()), "View"))
    @test "Gesture log" in _labels(_submenu(make_window_menu_bar(), "View"))
end

@testset "the status bar names the place in the document of the focused tab, and nothing above it" begin
    tree = PaneTree(PaneGroup(PaneTab[PaneTab("a", WidgetLabel("x"))]))
    bar = make_window_status_bar(tree)
    shown() = string(bar.elements[2])
    set_selection!(tree, @reference(tree, root.tabs[1].content.content))
    found = find_pane_content_selection(tree)
    @test strip_reference_types(found) == ConcreteReference(FieldReferenceStep("content"), EmptyReference())
    @test shown() == sprint(show, found; context = :compact => true)
    @test !occursin("tabs", shown()) && !occursin("root", shown())
    # The whole document of the tab says nothing more than the title, and the
    # tab and the group name no place in a document.
    set_selection!(tree, @reference(tree, root.tabs[1].content))
    @test shown() == ""
    set_selection!(tree, @reference(tree, root.tabs[1]))
    @test find_pane_content_selection(tree) === nothing
    @test shown() == ""
end

@testset "the shell wrapper puts the tabs in the chrome of a window" begin
    labels(bar) = [String(string(item.action.label)) for item in bar.elements]
    editor = build_editor(WidgetLabel("hi"), NaturalToGraphics(measure = FontFileMeasure());
                          backend = _ShellProbeBackend(), devices = ProjecturedKernel.DeviceModule.Device[],
                          shell = true)
    shell = get_wrapped_document(editor.document).windows[1].content
    @test shell isa WidgetShell
    @test shell.content isa PaneTree
    @test shell.menu_bar isa WidgetMenu
    @test shell.status_bar isa WidgetStatusBar
    # It records nothing, so the toolbar has the tools that need nothing more.
    @test labels(shell.toolbar) == ["Explorer", "Files", "Evaluator", "Selection", "Appearance", "Settings"]
    # A command of a band finds the tree in the content of the shell.
    @test find_pane_tree_reference(; editor) !== nothing
    # The window draws the bands and the tab.
    texts = _shell_texts(get_iomap_output(editor.iomap).windows[1].content)
    @test "File" in texts && "hi" in texts
    @test string(find_icon_character(:folder)) in texts
    # A window that records its gestures has the gesture log.
    recorded = build_editor(WidgetLabel("hi"), NaturalToGraphics(measure = FontFileMeasure());
                            backend = _ShellProbeBackend(), devices = ProjecturedKernel.DeviceModule.Device[],
                            shell = true, gesture_log = true)
    @test "Gesture log" in labels(get_wrapped_document(recorded.document).windows[1].content.toolbar)
    # The menus of the host go on the bar after File and View, and Help stays last.
    run_menu = WidgetMenuItem("Run"; submenu = WidgetMenu(Any[make_window_command("Go", _ -> nothing)]))
    hosted = build_editor(WidgetLabel("hi"), NaturalToGraphics(measure = FontFileMeasure());
                          backend = _ShellProbeBackend(), devices = ProjecturedKernel.DeviceModule.Device[],
                          shell = (; menus = [run_menu]))
    hosted_bar = get_wrapped_document(hosted.document).windows[1].content.menu_bar
    @test labels(hosted_bar) == ["File", "View", "Run", "Help"]
    # Each window gets a copy of the menu of the host, because no two windows can
    # hold one widget.
    @test hosted_bar.elements[3] !== run_menu
    @test _labels(hosted_bar.elements[3].submenu) == ["Go"]
    @test labels(shell.menu_bar) == ["File", "View", "Help"]
    # The shell is off by default.
    plain = build_editor(WidgetLabel("hi"), NaturalToGraphics(measure = FontFileMeasure());
                         backend = _ShellProbeBackend(), devices = ProjecturedKernel.DeviceModule.Device[])
    @test get_wrapped_document(plain.document).windows[1].content isa PaneTree
end

@testset "Ctrl+Q reaches Exit, and Exit quits the editor" begin
    editor = build_editor(WidgetLabel("hi"), NaturalToGraphics(measure = FontFileMeasure());
                          backend = HeadlessBackend(),
                          devices = ProjecturedKernel.DeviceModule.Device[Keyboard(), Mouse()],
                          shell = true)
    run_frame!(editor)
    window = get_wrapped_document(editor.document).windows[1].id
    push_event!(editor.backend, WindowInput(window, KeyDown(:q, ModifierKeys(ctrl = true); time = 0.0)))
    @test EditorModule.run_read_stage!(editor)
    @test editor.operation isa QuitEditorOperation
    @test_throws QuitEditorException EditorModule.run_evaluate_stage!(editor)
    # The item Exit names the command that Ctrl+Q starts in the shell.
    exit = only(item for item in _menu_items() if string(item.action.label) == "Exit")
    @test exit.command == QuitEditorCommand()
    @test describe_gesture_pattern(only(collect_command_keys(WidgetShell, QuitEditorCommand()))) ==
          describe_gesture_pattern(Shortcut(:q; ctrl = true))
end

@testset "File → Close tab closes the focused tab and is greyed with no tab; Ctrl+O opens the dialog" begin
    # The menu of the bar is a menu of the selected part: the context menu window
    # routes the command of each item along the selection when the menu opens.
    backend = HeadlessBackend()
    editor = build_editor(WidgetLabel("hi"), NaturalToGraphics(measure = FontFileMeasure());
                          backend, devices = ProjecturedKernel.DeviceModule.Device[Keyboard(), Mouse()],
                          shell = true)
    run_frame!(editor)
    screen = get_wrapped_document(editor.document)
    window = screen.windows[1].id
    tree = evaluate_reference(editor.document, find_pane_tree_reference(; editor))
    tabs() = sum(length(group.tabs) for group in get_pane_groups(tree))
    time = Ref(1.0)
    send!(id, event) = (push_event!(backend, WindowInput(id, event)); run_frame!(editor))
    function click!(id, x, y)
        send!(id, MouseMove(x, y; time = time[] += 0.1))
        send!(id, MouseDown(:left, x, y, ModifierKeys(); time = time[] += 0.1))
        send!(id, MouseUp(:left, x, y, ModifierKeys(); time = time[] += 0.05))
    end
    place_of(id, text) = _cm_place_of(_cm_drawn_window(editor, screen, id), text)
    popups() = [w for w in screen.windows if w.style === :popup]
    function open_file_menu!()
        (x, y) = place_of(window, "File")
        click!(window, x + 2, y + 2)
        only(popups())
    end
    item(menu, label) = only(i for i in menu.elements if i isa WidgetMenuItem && i.action.label == label)
    @test tabs() == 1
    # With no selection, the menu routes its commands to the content of the shell:
    # Exit works, and Close tab, which needs a tab of the place, is greyed.
    popup = open_file_menu!()
    @test item(popup.content, "Exit").enabled
    @test !item(popup.content, "Close tab").enabled
    send!(window, KeyDown(:escape, ModifierKeys(); time = time[] += 0.1))
    @test isempty(popups())
    # A press in the tab selects it, as a person starts.
    (x, y) = place_of(window, "hi")
    click!(window, x + 2, y + 2)
    @test get_selection(tree) !== nothing
    popup = open_file_menu!()
    close = item(popup.content, "Close tab")
    @test close.command == ClosePaneTabCommand() && close.enabled
    @test describe_gesture_pattern(only(close.keys)) == describe_gesture_pattern(Shortcut(:w; ctrl = true))
    @test item(popup.content, "Exit").enabled
    (x, y) = place_of(popup.id, "Close tab")
    click!(popup.id, x + 2, y + 2)
    @test tabs() == 0
    @test isempty(popups())
    # The group has no tab now, so the item is greyed, and New tab is not.
    popup = open_file_menu!()
    @test !item(popup.content, "Close tab").enabled
    @test item(popup.content, "New tab").enabled
    send!(window, KeyDown(:escape, ModifierKeys(); time = time[] += 0.1))
    @test isempty(popups())
    # Ctrl+O reaches the command of the tree, which opens the Open dialog.
    send!(window, KeyDown(:o, ModifierKeys(ctrl = true); time = time[] += 0.1))
    @test any(w -> w.id === :file_dialog, screen.windows)
end

@testset "the File menu of a window that has no selection reaches the tabs of the window (undo = $undo)" for undo in (false, true)
    # No press reached the window yet, so nothing is selected: the menu routes its
    # commands to the document that the content of the shell stands for, which
    # holds the tabs, inside the undo history of the window when it has one. Open
    # file… needs no tab, so only a route that reaches the pane tree enables it.
    backend = HeadlessBackend()
    editor = build_editor(WidgetLabel("hi"), NaturalToGraphics(measure = FontFileMeasure());
                          backend, devices = ProjecturedKernel.DeviceModule.Device[Keyboard(), Mouse()],
                          shell = true, undo)
    run_frame!(editor)
    @test get_selection(editor.document) === nothing
    screen = get_wrapped_document(editor.document)
    window = screen.windows[1].id
    time = Ref(1.0)
    send!(event) = (push_event!(backend, WindowInput(window, event)); run_frame!(editor))
    (x, y) = _cm_place_of(_cm_drawn_window(editor, screen, window), "File")
    send!(MouseMove(x + 2, y + 2; time = time[] += 0.1))
    send!(MouseDown(:left, x + 2, y + 2, ModifierKeys(); time = time[] += 0.1))
    send!(MouseUp(:left, x + 2, y + 2, ModifierKeys(); time = time[] += 0.05))
    popup = only(w for w in screen.windows if w.style === :popup)
    @test only(i for i in popup.content.elements
               if i isa WidgetMenuItem && i.action.label == "Open file…").enabled
end

@testset "a tool button of a window that has no selection opens its tool in the tabs of the window (undo = $undo)" for undo in (false, true)
    # No press reached the window yet, so nothing is selected: the command of the
    # button goes to the document that the content of the shell stands for, which
    # holds the tabs, inside the undo history of the window when it has one.
    editor = build_editor(WidgetLabel("hi"), NaturalToGraphics(measure = FontFileMeasure());
                          backend = HeadlessBackend(),
                          devices = ProjecturedKernel.DeviceModule.Device[Keyboard(), Mouse()],
                          shell = true, undo)
    run_frame!(editor)
    @test get_selection(editor.document) === nothing
    tree = evaluate_reference(editor.document, find_pane_tree_reference(; editor))
    shell = only(search_documents(editor.document, node -> node isa WidgetShell))
    button = only(item for item in shell.toolbar.elements if string(item.action.label) == "Selection")
    evaluate_operation(editor, RunCommandOperation(button.command))
    drain_operations!(editor)
    @test count(tab -> get_wrapped_document(tab.content) isa SelectionInspector,
                [tab for group in get_pane_groups(tree) for tab in group.tabs]) == 1
end

@testset "the shell is a document, and the wrapper puts the window inside it" begin
    parts = make_editor_parts(PrimitiveString("x"), make_layout_projection_example();
                              tabs = false, appearance = false, settings = false,
                              focus_cycling = false, shell = true)
    document, projection = parts.document, parts.projection
    # The chrome is structured data, so it can be reached like anything else.
    @test document isa WidgetShell
    @test document.content isa PrimitiveString
    @test document.menu_bar isa WidgetMenu
    @test !isempty(search_documents(document, node -> node isa WidgetToolbar))
    @test print_document(projection, document).output !== nothing
end

@testset "a window read back from a file is not wrapped twice" begin
    once = make_window_shell_document(PrimitiveString("x");
                                      menu_bar = make_window_menu_bar())
    twice = make_window_shell_document(once; toolbar = make_window_toolbar())
    @test twice === once
    @test twice.content isa PrimitiveString
    @test twice.menu_bar isa WidgetMenu     # what it was given first, kept
    @test twice.toolbar isa WidgetToolbar   # and what it was given after
end

@testset "a saved user interface holds the window, and the binary its bands" begin
    shell = make_window_shell_document(PrimitiveString("x");
                                       menu_bar = make_window_menu_bar(),
                                       toolbar = make_window_toolbar(),
                                       size = Point2D(400, 300))
    shell.margin = Inset(1, 2, 3, 4)
    directory = mktempdir()
    save_user_interface(joinpath(directory, "session.pred"); editor = _ShellFakeEditor(shell))
    @test isfile(joinpath(directory, "session.pred"))
    again = load_user_interface(joinpath(directory, "session.pred"))
    @test again isa WidgetShell
    @test again.content isa PrimitiveString
    # The window keeps the size and the margins that it had.
    @test (again.size.x[], again.size.y[]) == (400, 300)
    @test (again.margin.top[], again.margin.bottom[], again.margin.left[], again.margin.right[]) ==
          (1, 2, 3, 4)
    # The bands are the binary's, built fresh at every start, so the file holds
    # none of them. The fold fills them into the shell that comes back, and the
    # wrapper is idempotent so nothing is wrapped twice.
    @test again.menu_bar === nothing
    @test again.toolbar === nothing
    filled = make_window_shell_document(again; menu_bar = make_window_menu_bar())
    @test filled === again
    @test filled.menu_bar isa WidgetMenu
end

end # @testset
end # function

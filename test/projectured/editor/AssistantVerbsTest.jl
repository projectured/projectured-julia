# The verbs that the assistant of a window shares with every other window, in the
# application: what the person selected and points at, what changed, the logs and
# the text of any part.

using Test
import ProjecturedKernel, ProjecturedPlatform

using ProjecturedChart.ChartModule: Chart, ChartLineSeries
using ProjecturedExample: paths
using ProjecturedGitExample: make_git_example_repository
using ProjecturedGraph.GraphModule: GraphEdge, GraphGraph, GraphVertex
using ProjecturedKernel: ToolModule
using ProjecturedKernel.CellModule: ReactiveCell, is_cell_valid
using ProjecturedKernel.ClockModule: get_reactive_clock_time, set_clock_time!
using ProjecturedKernel.DocumentModule: Document, get_document
using ProjecturedKernel.EditorModule: build_editor, drain_operations!, run_frame!
using ProjecturedKernel.OperationModule: ReplaceMouseTargetOperation,
    ReplaceSelectionOperation, evaluate_operation
using ProjecturedKernel.ReferenceModule: ConcreteReference, FieldReferenceStep,
    ReferencedDocument, annotate_reference_types, evaluate_reference, extend_reference,
    get_edited_document, get_reference, get_reference_steps, search_documents,
    strip_reference_types
using ProjecturedKernel.SelectionModule: get_selection, get_stored_selection
using ProjecturedKernel.ToolModule: ToolSet, call_tool, declare_api!, execute_julia_code!,
    get_api_entry_bindings, get_api_entry_names, list_tools, register_default_tools!
using ProjecturedKernelExample: HeadlessBackend, rendered_output
using ProjecturedPlatform.ApplicationModule: APPLICATION_SYSTEM,
    make_application_content_projections, make_application_document,
    make_application_projection, make_application_wrappers, make_domain_system,
    make_editor_api, register_editor_tools!, start_application!
using ProjecturedPlatform.CollectionModule: ListNode
using ProjecturedPlatform.DomainModule: is_document_held
using ProjecturedPlatform.ExplorerModule: MoveExplorerEntryLaterCommand,
    RemoveExplorerEntryCommand, find_explorer_content, get_session_explorer_content,
    open_explorer_page!
using ProjecturedPlatform.FaultViewModule: get_session_fault_log
using ProjecturedPlatform.FileFormatModule: find_open_file_document, has_unsaved_edits
using ProjecturedPlatform.FileSystemModule: open_file!
using ProjecturedPlatform.FocusModule: find_part_under_pointer, find_selected_part,
    find_view_path, select_part!
using ProjecturedPlatform.GestureHelpModule: describe_commands, run_command!
using ProjecturedPlatform.GestureLogModule: get_session_gesture_log
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsCircle, GraphicsRect,
    GraphicsText, GraphicsViewport
using ProjecturedPlatform.MemoryModule: compute_held_memory
using ProjecturedPlatform.MessageLogModule: get_session_message_log
using ProjecturedPlatform.NaturalModule: describe_natural_formats, parse_natural_text,
    print_natural_text
using ProjecturedPlatform.NavigatorModule: Navigator, get_navigator_page, open_page!
using ProjecturedPlatform.PaneModule: ClosePaneTabCommand, PaneTab, close_pane!,
    find_focused_pane, find_pane, focus_pane!, get_pane_groups, get_pane_shown_tab_index,
    get_pane_tab_title_string, get_window_tree, open_pane!, replace_referenced_value!,
    show_pane!
using ProjecturedPlatform.PrimitiveModule: PrimitiveString
using ProjecturedPlatform.ProjectionAlgebraModule: ContentView
using ProjecturedPlatform.RosterModule: RecordTable
using ProjecturedPlatform.SerializationModule: get_file_disk_state, print_pred_text
using ProjecturedPlatform.SettingsManagingModule: change_setting!, describe_settings
using ProjecturedPlatform.SettingsModule: make_settings
using ProjecturedPlatform.ShellModule: make_opened_window_projections
using ProjecturedPlatform.StyleModule: FontFileMeasure, Image, ImageFile, StyleFont,
    color_blue, color_red
using ProjecturedPlatform.TreeModule: collect_open_tree_documents, format_tree_node_label
using ProjecturedPlatform.UndoModule: describe_undo_history
using ProjecturedPlatform.WidgetModule: WidgetCard, WidgetCheckbox, WidgetLabel,
    WidgetTransformPane

# The names that only the person calls, each in the module that defines it. The
# assistant acts at the person's request, so it never selects, clears the undo
# history, opens a file dialog or answers a request that an agent made.
const _PERSON_OWN_NAMES = [
    (ProjecturedKernel.SelectionModule, :set_selection!),
    (ProjecturedKernel.SelectionModule, :replace_selection!),
    (ProjecturedKernel.SelectionModule, :clear_selection!),
    (ProjecturedPlatform.UndoModule, :clear_undo_history!),
    (ProjecturedPlatform.ShellModule, :make_file_dialog),
    (ProjecturedPlatform.ShellModule, :open_file_dialog!),
    (ProjecturedPlatform.ShellModule, :save_file_dialog!),
    (ProjecturedPlatform.ConversationModule, :answer_permission_request!),
    (ProjecturedPlatform.ConversationModule, :answer_question_request!),
]

function _make_assistant_verbs_application(directory)
    write(joinpath(directory, "people.json"),
          "[{\"name\": \"Cleo\", \"age\": 29}, {\"name\": \"Ada\", \"age\": 36}]")
    write(joinpath(directory, "notes.md"), "# Notes\n\nThe first line.\n")
    paths = [joinpath(directory, "people.json"), joinpath(directory, "notes.md")]
    settings = make_settings()
    document = make_application_document(paths; root = directory, settings)
    measure = FontFileMeasure()
    editor = build_editor(document, make_application_projection(; measure); backend = HeadlessBackend(),
                          settings, tabs = false,
                          window = (; title = "ProjecturEd", width = 1280, height = 720,
                                    opened_window_projections = make_opened_window_projections(; measure,
                                        content = make_application_content_projections(; measure))),
                          make_application_wrappers(; measure, root = directory, document)...)
    start_application!(editor)
    run_frame!(editor)
    editor
end

# What `execute_julia_code` answers for `code` in the window of `editor`.
_run_assistant_code(editor, code) = execute_julia_code!(editor.tools, editor, code)

function test_assistant_verbs()
@testset "the verbs of the assistant of every window" begin
    directory = mktempdir()
    editor = _make_assistant_verbs_application(directory)
    people = get_edited_document(find_pane("people.json"; editor))
    ada_name = people[2]["name"]

    @testset "read: the part that the person selected, and its tab" begin
        evaluate_operation(editor, ReplaceSelectionOperation(get_reference(ada_name)))
        run_frame!(editor)
        part = find_selected_part(; editor)
        @test part isa ReferencedDocument
        @test get_document(part) === get_document(ada_name)
        @test print_natural_text(part) == "\"Ada\""
        tab = find_focused_pane(; editor)
        @test get_pane_tab_title_string(get_document(tab)) == "people.json"
        @test occursin("Ada", _run_assistant_code(editor, "print_natural_text(find_selected_part())"))
        # The caret of a person is in the views of the tab. The part is the content
        # that the view of the caret shows, with its reference through the content.
        through_views = find_view_path(editor.document, get_reference(ada_name))
        @test through_views != strip_reference_types(get_reference(ada_name))
        @test evaluate_reference(editor.document, through_views) isa ContentView
        evaluate_operation(editor, ReplaceSelectionOperation(annotate_reference_types(editor.document, through_views)))
        run_frame!(editor)
        part = find_selected_part(; editor)
        @test get_document(part) === get_document(ada_name)
        # Its reference goes through the file, and it names the same document.
        @test FieldReferenceStep("file") in get_reference_steps(strip_reference_types(get_reference(part)))
        @test evaluate_reference(editor.document, get_reference(part)) === get_document(ada_name)
    end

    @testset "read: the part under the pointer" begin
        cleo_age = people[1]["age"]
        evaluate_operation(editor, ReplaceMouseTargetOperation(get_reference(cleo_age)))
        part = find_part_under_pointer(; editor)
        @test part isa ReferencedDocument
        @test get_document(part) === get_document(cleo_age)
        # The pointer of a person is on a view of the tab, and the part is its content.
        through_views = find_view_path(editor.document, get_reference(cleo_age))
        @test evaluate_reference(editor.document, through_views) isa ContentView
        evaluate_operation(editor, ReplaceMouseTargetOperation(annotate_reference_types(editor.document, through_views)))
        part = find_part_under_pointer(; editor)
        @test get_document(part) === get_document(cleo_age)
        @test FieldReferenceStep("file") in get_reference_steps(strip_reference_types(get_reference(part)))
        @test evaluate_reference(editor.document, get_reference(part)) === get_document(cleo_age)
    end

    @testset "read: what changed last" begin
        @test occursin("Nothing to take back", string(describe_undo_history(; editor)))
        replace_referenced_value!(people[1]["age"], parse_natural_text(:json, "30"); editor)
        run_frame!(editor)
        history = string(describe_undo_history(; editor))
        @test startswith(history, "To take back, newest last:")
        @test length(split(history, '\n')) == 2
        # The history of the file of a part: the tab, the file and a part of the
        # content each give it, and the file counts as edited. The acquire of the
        # tabs, which puts the file in the open files, applies at the first drain.
        drain_operations!(editor)
        path = joinpath(directory, "people.json")
        file = find_open_file_document(path; editor)
        for part in (find_pane("people.json"; editor), file, people[1])
            lines = split(string(describe_undo_history(part; editor)), '\n')
            @test lines[1] == "To take back, newest last:" && length(lines) == 2
        end
        @test describe_undo_history(PrimitiveString("x"); editor) == "That part keeps no history."
        @test has_unsaved_edits(file) === true
        @test get_file_disk_state(file).band === nothing
        # The assistant writes each name by itself.
        for code in ("has_unsaved_edits(find_open_file_document($(repr(path))))",
                     "get_file_disk_state(find_open_file_document($(repr(path)))).read_count",
                     "describe_undo_history(find_pane(\"people.json\"))", "Explorer")
            @test !occursin("UndefVarError", _run_assistant_code(editor, code))
        end
        @test occursin("true", _run_assistant_code(editor, "has_unsaved_edits(find_open_file_document($(repr(path))))"))
        @test occursin("To take back", _run_assistant_code(editor, "describe_undo_history()"))
    end

    @testset "read: the logs of the session print as text" begin
        for log in (get_session_gesture_log(; editor), get_session_message_log(; editor),
                    get_session_fault_log(; editor))
            @test print_natural_text(log) isa String
        end
    end

    @testset "read: a part with no text of its own prints as its constructor" begin
        @test startswith(print_pred_text(WidgetLabel("hello")), "WidgetLabel(")
        @test startswith(print_pred_text(people[1]), "JsonObject(")
    end

    @testset "read: the formats that a model writes a document in" begin
        formats = string(describe_natural_formats())
        @test occursin(":json", formats) && occursin(":md", formats)
        @test occursin(":json", _run_assistant_code(editor, "describe_natural_formats()"))
    end

    @testset "read: what holds the memory of the window" begin
        report = compute_held_memory(editor)
        @test report.total_bytes > 0 && !isempty(report.holders)
        # Each holder keeps a part of the total, and the largest comes first.
        @test all(holder -> holder.bytes <= report.total_bytes, report.holders)
        @test issorted(report.holders; by = holder -> -holder.bytes)
        text = _run_assistant_code(editor, "describe_held_memory()")
        @test occursin(" reaches ", text) && occursin("The holders that keep the most", text)
    end

    @testset "control: a part is selected to show it to the person" begin
        cleo = people[1]
        @test select_part!(cleo; editor) === cleo
        run_frame!(editor)
        @test get_document(find_selected_part(; editor)) === get_document(cleo)
        # The selection is written at the root. The tab shows the file through its
        # views, so the selection names the view of the part, and each view on the way
        # keeps its part of the path.
        selection = strip_reference_types(get_selection(editor.document))
        @test selection == find_view_path(editor.document, get_reference(cleo))
        @test selection != strip_reference_types(get_reference(cleo))
        view = evaluate_reference(editor.document, selection)
        @test view isa ContentView && view.viewed === get_document(cleo)
        file_view = get_document(find_pane("people.json"; editor)).content
        @test get_stored_selection(file_view) isa ConcreteReference
        # A part of a part, which the assistant names with an index and a key.
        @test select_part!(cleo["name"]; editor) isa ReferencedDocument
        run_frame!(editor)
        @test get_document(find_selected_part(; editor)) === get_document(cleo["name"])
        @test evaluate_reference(editor.document, get_selection(editor.document)) isa ContentView
        select_part!(cleo; editor)
        run_frame!(editor)
    end

    @testset "control: a setting of the window changes and applies" begin
        settings = string(describe_settings(; editor))
        @test occursin("render.partial_render = ", settings)
        before = occursin("render.partial_render = true", settings)
        @test change_setting!(:partial_render, !before; editor) == !before
        @test occursin("render.partial_render = " * string(!before), string(describe_settings(; editor)))
        @test change_setting!(:partial_render, before; editor) == before
        @test_throws ArgumentError change_setting!(:no_such_setting, 1; editor)
        # Each group has the fields of a document too, and those are no setting.
        @test_throws ArgumentError change_setting!(:selection, nothing; editor)
        @test_throws ArgumentError change_setting!(:partial_render, "sometimes"; editor)
    end

    @testset "change: the commands of a part, and the selection stays" begin
        select_part!(people[2]["name"]; editor)
        run_frame!(editor)
        selected = get_selection(editor.document)
        @test occursin("Insert a new element", string(describe_commands(people; editor)))
        @test occursin("Sort the entries by key", string(describe_commands(people[1]; editor)))
        @test occursin("has no command", string(describe_commands(people[1]["name"]; editor)))
        @test get_selection(editor.document) == selected
        count = length(people)
        @test run_command!(people, "Insert a new element"; editor) isa String
        run_frame!(editor)
        @test length(people) == count + 1
        # The part is read again at each call, so a second call sees the first.
        @test run_command!(people, "Insert a new element"; editor) isa String
        run_frame!(editor)
        @test length(people) == count + 2
        for _ in 1:2
            call_tool(editor.tools, "undo"; args = Dict{String,Any}(), target = editor)
            run_frame!(editor)
        end
        @test length(people) == count
        @test_throws ArgumentError run_command!(people, "No such command"; editor)
        @test occursin("Insert a new element",
                       _run_assistant_code(editor, "describe_commands(get_edited_document(find_pane(\"people.json\")))"))
    end

    @testset "change: the pane tree closes the tab of a part, and the selection stays" begin
        open_pane!(PrimitiveString("notes"); title = "Notes", editor)
        run_frame!(editor)
        tree = get_window_tree(; editor)
        holding() = count(tab -> get_pane_tab_title_string(tab) == "Notes",
                          [tab for group in get_pane_groups(tree) for tab in group.tabs])
        @test holding() == 1
        notes = get_edited_document(find_pane("Notes"; editor))
        selected = get_selection(editor.document)
        @test occursin("ClosePaneTabCommand() — Close the tab", string(describe_commands(notes; editor)))
        @test run_command!(notes, ClosePaneTabCommand(); editor) isa String
        run_frame!(editor)
        @test holding() == 0
        @test get_selection(editor.document) == selected
        @test_throws ArgumentError run_command!(get_edited_document(find_pane("people.json"; editor)),
                                                RemoveExplorerEntryCommand(); editor)
    end

    @testset "change: a plain field of a part, also one that holds nothing" begin
        open_pane!(WidgetCheckbox(true); title = "Box", editor)
        run_frame!(editor)
        box = get_edited_document(find_pane("Box"; editor))
        @test get_document(box).label === nothing
        @test replace_referenced_value!(box, :enabled, false; editor) === box
        @test replace_referenced_value!(box, :label, "Record vectors"; editor) === box
        run_frame!(editor)
        @test !get_document(box).enabled && get_document(box).label == "Record vectors"
        for _ in 1:2
            call_tool(editor.tools, "undo"; args = Dict{String,Any}(), target = editor)
            run_frame!(editor)
        end
        @test get_document(box).enabled && get_document(box).label === nothing
        @test_throws ArgumentError replace_referenced_value!(box, :colour, 1; editor)
        @test occursin("Record", _run_assistant_code(editor,
            "box_1 = get_edited_document(find_pane(\"Box\")); replace_referenced_value!(box_1, :label, \"Record\"); get_document(box_1).label"))
        close_pane!(find_pane("Box"; editor); editor)
    end

    @testset "change: a dashboard joins the explorer, and the selection stays" begin
        content = find_explorer_content(; editor)
        @test content isa ReferencedDocument
        @test get_document(content) === get_session_explorer_content(; editor)
        selected = get_selection(editor.document)
        count = length(content.entries)
        _run_assistant_code(editor, "content_1 = find_explorer_content(); " *
            "insert_elements!(content_1.entries, length(content_1.entries) + 1, " *
            "[Dashboard(\"Study\", [DashboardCard(\"Notes\", ExplorerSection(\"Notes\"))])])")
        run_frame!(editor)
        @test length(content.entries) == count + 1
        @test get_document(content.entries[count + 1]).title == "Study"
        @test get_selection(editor.document) == selected
        call_tool(editor.tools, "undo"; args = Dict{String,Any}(), target = editor)
        run_frame!(editor)
        @test length(content.entries) == count
    end

    @testset "change: the commands of a row of the explorer, and the selection stays" begin
        content = find_explorer_content(; editor)
        title_at(k) = format_tree_node_label(get_document(content.entries[k]))
        k = findfirst(==("Dashboards"), [title_at(index) for index in 1:length(content.entries)])
        selected = get_selection(editor.document)
        # The commands of the explorer that holds the entry follow those of the entry.
        described = split(string(describe_commands(content.entries[k]; editor)), '\n')
        at = findfirst(line -> startswith(line, "The commands of the Explorer"), described)
        @test at !== nothing
        explorer_lines = described[(at + 1):end]
        explorer_lines = explorer_lines[1:something(findfirst(line -> startswith(line, "The commands of"),
                                                              explorer_lines), length(explorer_lines) + 1) - 1]
        calls = [first(split(line, " — ")) for line in explorer_lines]
        wanted = ["RemoveExplorerEntryCommand()", "MoveExplorerEntryEarlierCommand()", "MoveExplorerEntryLaterCommand()",
                  "NewExplorerSectionCommand()", "OpenExplorerRowInTabCommand()"]
        @test filter(in(wanted), calls) == wanted
        # A command that only moves the selection, or opens a menu, is none for the assistant.
        @test !("FocusExplorerFilterCommand()" in calls) && !("AddExplorerEntryCommand()" in calls)
        @test run_command!(content.entries[k], MoveExplorerEntryLaterCommand(); editor) isa String
        run_frame!(editor)
        @test title_at(k + 1) == "Dashboards"
        @test get_selection(editor.document) == selected
        call_tool(editor.tools, "undo"; args = Dict{String,Any}(), target = editor)
        run_frame!(editor)
        @test title_at(k) == "Dashboards"
        count = length(content.entries)
        _run_assistant_code(editor, "run_command!(find_explorer_content().entries[$k], RemoveExplorerEntryCommand())")
        run_frame!(editor)
        @test length(content.entries) == count - 1
        @test get_selection(editor.document) == selected
        call_tool(editor.tools, "undo"; args = Dict{String,Any}(), target = editor)
        run_frame!(editor)
        @test title_at(k) == "Dashboards" && length(content.entries) == count
    end

    @testset "tell: a part opens as a page in a new tab with a navigator, and the focus stays" begin
        is_page(node) = node isa Navigator
        before = length(search_documents(editor.document, is_page))
        selected = repr(get_selection(editor.document))
        page_tab = open_page!(people[2]; editor)
        tab = get_document(page_tab)
        @test tab isa PaneTab
        @test get_navigator_page(tab.content) === get_document(people[2])
        @test length(search_documents(editor.document, is_page)) == before + 1
        run_frame!(editor)
        @test repr(get_selection(editor.document)) == selected
        # The page goes behind the tab that its group shows, and `show_pane!` shows it.
        group = only(g for g in get_pane_groups(get_window_tree(editor.document))
                     if any(t -> t === tab, g.tabs))
        @test group.tabs[get_pane_shown_tab_index(group)] !== tab
        show_pane!(page_tab; editor)
        run_frame!(editor)
        @test group.tabs[get_pane_shown_tab_index(group)] === tab
        nowhere = extend_reference(get_reference(people[2]), FieldReferenceStep("missing"))
        @test_throws ArgumentError open_page!(ReferencedDocument(nothing, nowhere); editor)
    end

    @testset "tell: a page shows in the explorer, its row shows, and the selection stays" begin
        content = find_explorer_content(; editor)
        explorer = get_document(get_edited_document(find_pane("Explorer"; editor)))
        navigator = getfield(explorer, :navigator)[]
        selected = get_selection(editor.document)
        titles = [format_tree_node_label(get_document(entry)) for entry in content.entries]
        section = content.entries[findfirst(==("Editor"), titles)]
        @test open_explorer_page!(section; editor) isa String
        run_frame!(editor)
        @test get_navigator_page(navigator) === get_document(section)
        # A node below an entry: the row of its section opens, so its row shows.
        below = section.entries[1]
        open_explorer_page!(below; editor)
        run_frame!(editor)
        @test get_navigator_page(navigator) === get_document(below)
        @test any(document -> document === get_document(section),
                  collect_open_tree_documents(getfield(explorer, :tree)[]))
        @test get_selection(editor.document) == selected
        # A part of a document that an entry holds, reached through another tab.
        open_pane!(get_document(section); title = "Editor section", editor)
        run_frame!(editor)
        held = get_edited_document(find_pane("Editor section"; editor)).entries[1]
        open_explorer_page!(section; editor)
        run_frame!(editor)
        open_explorer_page!(held; editor)
        run_frame!(editor)
        @test get_navigator_page(navigator) === get_document(below)
        @test get_selection(editor.document) == selected
        close_pane!(find_pane("Editor section"; editor); editor)
        # A document that the explorer does not hold is refused.
        open_pane!(WidgetCheckbox(true); title = "Box", editor)
        run_frame!(editor)
        @test_throws ArgumentError open_explorer_page!(get_edited_document(find_pane("Box"; editor)); editor)
        close_pane!(find_pane("Box"; editor); editor)
        @test occursin("The explorer shows", _run_assistant_code(editor,
            "open_explorer_page!(find_explorer_content().entries[1])"))
    end

    @testset "tell: a shape that reads the clock moves with it" begin
        circle = GraphicsCircle(() -> 50 + 30 * cos(get_reactive_clock_time(editor.clock)), 50, 5)
        set_clock_time!(editor.clock, 0.0)
        @test circle.cx == 80
        set_clock_time!(editor.clock, Float64(pi))
        @test circle.cx == 20
        @test occursin("() -> 100 * get_reactive_clock_time(editor.clock)",
                       _run_assistant_code(editor, "read_function_documentation(\"ClockModule\", \"get_reactive_clock_time\")"))
    end

    @testset "tell: a drawing, a chart and a graph draw in a tab" begin
        for (title, document) in (
                ("Sketch", GraphicsCanvas([GraphicsRect(10, 10, 120, 40; color = color_red),
                                           GraphicsText("drawn by hand", 20, 34;
                                                        font = StyleFont("DejaVu Sans", 14), measure = FontFileMeasure())];
                                          w = 200, h = 80)),
                ("Card", WidgetCard(; content = GraphicsCanvas([GraphicsCircle(40, 40, 30; color = color_blue),
                                                    GraphicsText("in a card", 10, 90;
                                                                 font = StyleFont("DejaVu Sans", 14), measure = FontFileMeasure())];
                                                   w = 120, h = 100))),
                ("Sales", Chart("sold in a month", [ChartLineSeries("lamps", collect(1.0:12.0),
                                                                    collect(2.0:2.0:24.0))])),
                ("Roads", let a = GraphVertex(PrimitiveString("Paris")), b = GraphVertex(PrimitiveString("Lyon"))
                     GraphGraph([a, b], [GraphEdge(a, b)])
                 end))
            open_pane!(document; title, editor)
            run_frame!(editor)
            focus_pane!(find_pane(title; editor); editor)
            run_frame!(editor)
            texts = _drawn_texts_of(editor)
            expected = Dict("Sketch" => "drawn by hand", "Card" => "in a card",
                            "Sales" => "sold in a month", "Roads" => "Lyon")[title]
            @test any(text -> occursin(expected, text), texts)
        end
    end

    @testset "tell: a picture file shows in a card and in a zoom tab, and both hold one file document" begin
        write(joinpath(directory, "throughput.png"), "not decoded")
        answer = _run_assistant_code(editor, """
            throughput_1 = open_file_document!("$(joinpath(directory, "throughput.png"))")
            charts_1 = Dashboard("Charts", Any[DashboardCard("Throughput", throughput_1)])
            open_pane!(charts_1; title = "Charts")
            zoom_tab_1 = open_pane!(WidgetTransformPane(throughput_1); title = "Zoom")
            show_pane!(zoom_tab_1)
            throughput_1
            """)
        run_frame!(editor)
        @test !occursin("rror", answer)
        picture_file = find_open_file_document(joinpath(directory, "throughput.png"); editor)
        @test picture_file isa ImageFile
        zoom = get_document(find_pane("Zoom"; editor))
        @test zoom.content isa WidgetTransformPane && zoom.content.content === picture_file
        charts = get_document(find_pane("Charts"; editor)).content
        @test charts.cards[1].content === picture_file
        @test is_document_held(editor, picture_file)
        # The draw of the zoom tab, a place with no view of the file, asks for the read.
        deadline = time() + 30
        while time() < deadline && !(get_edited_document(picture_file) isa Image)
            drain_operations!(editor)
            run_frame!(editor)
            sleep(0.02)
        end
        @test get_edited_document(picture_file) isa Image
    end

    @testset "tell: code reads the commits of a range and a commit of it, which opens as a page" begin
        repository = make_git_example_repository(joinpath(directory, "repository"))
        answer = _run_assistant_code(editor, """
            range_1 = read_git_document!(GitCommitRange("$repository", "main"))
            commit_1 = read_git_document!(range_1.commits[3])
            println(commit_1.header.subject)
            println(occursin("+LINE 19", commit_1.diff.text))
            tab_1 = open_pane!(commit_1; title = "Commit")
            show_pane!(tab_1)
            """)
        run_frame!(editor)
        @test !occursin("rror", answer)
        @test occursin("second subject continues here", answer) && occursin("true", answer)
        # The page draws the diff that the code read.
        focus_pane!(find_pane("Commit"; editor); editor)
        run_frame!(editor)
        @test any(text -> occursin("+LINE 19", text), _drawn_texts_of(editor))
    end

    @testset "tell: a table of records grows, changes a value and keeps its rows in its file" begin
        path = joinpath(directory, "ledger.pred")
        answer = _run_assistant_code(editor, """
            path_1 = "$path"
            write_document_file!(RecordTable("Ledger"; columns = ["number", "commit", "state"]), path_1)
            tab_1 = open_file!(path_1)
            show_pane!(tab_1)
            ledger_1 = get_edited_document(tab_1)
            insert_elements!(ledger_1.records, 1, [(number = 1, commit = "fd436d7", state = "waiting"),
                                                   (number = 2, commit = "0f21330", state = "waiting"),
                                                   (number = 3, commit = "9427234", state = "waiting")])
            replace_referenced_value!(ledger_1.records[2], :state, "equal")
            save_file_to_disk!(tab_1)
            length(ledger_1.records)
            """)
        run_frame!(editor)
        @test !occursin("rror", answer)
        @test occursin("3", answer)
        texts = _drawn_texts_of(editor)
        @test "3 records" in texts && "equal" in texts
        # A second window opens the file and shows the three rows, with the changed state.
        second = _make_assistant_verbs_application(mktempdir())
        tab_2 = open_file!(path; editor = second)
        show_pane!(tab_2; editor = second)
        run_frame!(second)
        ledger_2 = get_document(get_edited_document(tab_2))
        @test ledger_2 isa RecordTable
        @test [record.state for record in ledger_2.records] == ["waiting", "equal", "waiting"]
        @test "3 records" in _drawn_texts_of(second) && "equal" in _drawn_texts_of(second)
    end
end
end

# Every text that the last frame of `editor` drew, in the order of the walk. A list
# builds a node when its layout reads the link to it, so the walk follows only the
# links that the layout built, from the head in both directions.
function _drawn_texts_of(editor)
    texts = String[]
    walk(node, depth) = begin
        depth > 200 && return
        node isa GraphicsText && push!(texts, String(node.text))
        if node isa GraphicsCanvas
            elements = node.elements
            if elements isa ListNode
                for direction in (:next, :prev)
                    item = direction === :next ? elements : _find_drawn_list_link(elements, :prev)
                    while item !== nothing
                        walk(item.value, depth + 1)
                        item = _find_drawn_list_link(item, direction)
                    end
                end
            else
                foreach(i -> walk(elements[i], depth + 1), 1:length(elements))
            end
        end
        node isa GraphicsViewport && walk(node.content, depth + 1)
        hasproperty(node, :windows) && foreach(window -> walk(window.content, depth + 1), node.windows)
    end
    walk(last(rendered_output(editor.backend)), 0)
    texts
end

# The neighbour of the list node `node` on the side `direction` when the layout
# built it, else `nothing`.
function _find_drawn_list_link(node::ListNode, direction::Symbol)
    link = getfield(node, direction)
    link isa ReactiveCell && !is_cell_valid(link) && return nothing
    link[]
end

# Whether `m` belongs to the editor, whose documentation this repository writes. A
# package such as DataFrames keeps its own.
_is_documented_module(m::Module) = startswith(String(nameof(Base.moduleroot(m))), "Projectured")

# The example of a docstring: every indented line under `# Example`, up to the
# next paragraph of prose.
function _documented_example(doc)
    lines = split(doc, '\n')
    start = findfirst(==("# Example"), lines)
    start === nothing && return ""
    code = String[]
    for line in lines[start + 1:end]
        if startswith(line, "    ")
            push!(code, strip(line))
        elseif !isempty(strip(line)) && !isempty(code)
            break
        end
    end
    join(code, '\n')
end

_has_example_parse_error(expression) =
    expression isa Expr && (expression.head in (:error, :incomplete) ||
                            any(_has_example_parse_error, expression.args))

# The names of a guide: each name in backticks in its prose, and each function that
# its code calls.
function _collect_guide_names(guide::AbstractString)
    names = String[]
    fenced = false
    for line in split(guide, '\n')
        if startswith(strip(line), "```")
            fenced = !fenced
        elseif fenced
            for found in eachmatch(r"(?<![\w.:])(@?[A-Za-z_][A-Za-z0-9_]*!?)\(", line)
                push!(names, String(found.captures[1]))
            end
        else
            for found in eachmatch(r"`([^`]+)`", line)
                head = match(r"^(@?[A-Za-z_][A-Za-z0-9_]*!?)(\(.*\))?$", found.captures[1])
                head === nothing || push!(names, String(head.captures[1]))
            end
        end
    end
    unique(names)
end

"""
    test_assistant_documentation(api = make_editor_api())

Every name of `api` from a package of the editor carries what a model reads to use
it: a "Use it to" line, an example that parses, and a "See also" line, which names
only what the model can write. Every name that `APPLICATION_SYSTEM` and the paragraph of
the loaded domains write in backticks is a name that the model can write, or a tool
or an argument of a tool, and so is every name of the orientation guide, which the
text names. The names
that only the person calls are not offered, and a function of `api` that takes a
document takes a part of that document too.
"""

# The verbs of main whose documentation lacks a "Use it to" line, a "See also" line
# or an example that parses, on main 2026-11-20, not studied yet.
# Whether a model writes `name` after the `using` of a standard library of the
# list, as it writes `Date` after `using Dates`.
_is_assistant_library_name(name::AbstractString) =
    any(id -> Base.root_module_exists(id) && Base.isexported(Base.root_module(id), Symbol(name)),
        values(ProjecturedKernel.DocumentModule.LOADABLE_STANDARD_LIBRARIES))

const _VERB_FORM_KNOWN_INCOMPLETE = Set{String}([
    "ReferenceModule.get_range_direction", "ReferenceModule.get_range_ends",
    "ReferenceModule.make_range_reference_step",
])

# The examples of main that call a function that no model can write, as (verb,
# function), on main 2026-11-20, not studied yet.
const _VERB_EXAMPLE_KNOWN_CALLS = Set{Tuple{String,String}}([
    ("SerializationModule.read_file_content", "find_file_format"),
    ("TaskModule.describe_task", "get_task_document_result"),
])

function test_assistant_documentation(api = make_editor_api())
@testset "the names that only the person calls carry no mark and are not offered" begin
    set = declare_api!(ToolSet(), api)
    offered = Set{String}()
    for entry in set.api
        union!(offered, String.(get_api_entry_names(entry)))
    end
    for (module_, name) in _PERSON_OWN_NAMES
        @test isdefined(module_, name)
        @test !ToolModule.has_assistant_mark(ToolModule._binding_doc(module_, name)) ||
              error(string(nameof(module_), ".", name, " carries the mark, but only the person calls it"))
        @test !(String(name) in offered) ||
              error(string(nameof(module_), ".", name, " is offered, but only the person calls it"))
    end
end
@testset "a function that the assistant calls takes each document also as a part" begin
    # A read of the window answers a part, a document with its place, so each
    # parameter of a document type takes a part of that type too.
    set = declare_api!(ToolSet(), api)
    checked = Set{Any}()
    for entry in set.api, (name, _) in get_api_entry_bindings(entry)
        value = getfield(entry.module_, name)
        (value isa Function && !(value isa Type)) || continue
        value in checked && continue
        push!(checked, value)
        for method in methods(value)
            parameters = Any[parameter isa TypeVar ? parameter.ub : parameter
                             for parameter in Base.unwrap_unionall(method.sig).parameters[2:end]]
            # A method with a trailing Vararg takes the call that gives it no value.
            !isempty(parameters) && last(parameters) isa Core.TypeofVararg && pop!(parameters)
            all(parameter -> parameter isa Type, parameters) || continue
            for (position, parameter) in enumerate(parameters)
                parameter !== Union{} && parameter <: Document || continue
                types = copy(parameters)
                types[position] = ReferencedDocument{parameter}
                # A parameter can hold a type variable of the method, as `CellVector{T}`, so the
                # question is the tuple type under the type variables of the method.
                @test hasmethod(value, Base.rewrap_unionall(Tuple{types...}, method.sig)) ||
                      error(string(nameof(entry.module_), ".", name, " takes a ", parameter, " as argument ",
                                   position, " and no part: ", method))
            end
        end
    end
end
@testset "every declared name carries its use, an example and its neighbours" begin
    set = register_editor_tools!(register_default_tools!(declare_api!(ToolSet(), api)))
    writable = Set{String}(["editor"])
    for entry in set.api
        push!(writable, String(nameof(entry.module_)))
        union!(writable, String.(get_api_entry_names(entry)))
    end
    union!(writable, [tool.name for tool in list_tools(set)])
    words = union(writable, [String(parameter.name) for tool in list_tools(set)
                                                    for parameter in tool.parameters])
    for entry in set.api, (name, _) in get_api_entry_bindings(entry)
        _is_documented_module(entry.module_) || continue
        doc = ToolModule._binding_doc(entry.module_, name)
        # A type that a mark on its supertype offers needs no form of its own.
        ToolModule.has_assistant_mark(doc) || continue
        example = _documented_example(doc)
        complete = occursin("\nUse it to ", doc) && occursin("\nSee also ", doc) &&
                   !isempty(example) && !_has_example_parse_error(Meta.parseall(example))
        if string(nameof(entry.module_), ".", name) in _VERB_FORM_KNOWN_INCOMPLETE
            # @broken: a verb of main on _VERB_FORM_KNOWN_INCOMPLETE, whose documentation lacks a part of the form
            @test_broken complete
        else
            @test complete || error(string(nameof(entry.module_), ".", name,
                                           " lacks a \"Use it to\" line, a \"See also\" line or an example that parses"))
        end
        # The example is what a model copies, so each function that it calls is one
        # that the model can write, a function of Base, or one that the example defines.
        for found in eachmatch(r"(?<![\w.])(@?[A-Za-z_][A-Za-z0-9_]*!?)\(", example)
            called = String(found.captures[1])
            is_binding = any(entry -> isdefined(entry.module_, Symbol(called)), set.api)
            if (string(nameof(entry.module_), ".", name), called) in _VERB_EXAMPLE_KNOWN_CALLS
                # @broken: an example of main on _VERB_EXAMPLE_KNOWN_CALLS, which calls a function that no model can write
                @test_broken called in writable || isdefined(Base, Symbol(called)) || !is_binding
            else
                @test called in writable || isdefined(Base, Symbol(called)) || !is_binding ||
                      _is_assistant_library_name(called) ||
                      error(string(nameof(entry.module_), ".", name, " calls `", called,
                                   "` in its example, which no model can write"))
            end
        end
        for paragraph in split(doc, "\n\n"), found in eachmatch(r"`(@?[A-Za-z_][A-Za-z0-9_]*!?)", paragraph)
            startswith(paragraph, "See also ") || continue
            neighbour = String(found.captures[1])
            # A word in backticks that no module of the editor defines, such as a
            # keyword argument, names nothing to call.
            is_binding = any(entry -> isdefined(entry.module_, Symbol(neighbour)), set.api)
            @test neighbour in writable || isdefined(Base, Symbol(neighbour)) || !is_binding ||
                  error(string(nameof(entry.module_), ".", name, " names `", neighbour,
                               "` in its \"See also\" line, which no model can write"))
        end
        # A function that the assistant calls carries its docstring on the generic
        # function, which the search answers. A macro has no generic form.
        value = getfield(entry.module_, name)
        (value isa Function && !(value isa Type) && !startswith(String(name), "@")) || continue
        generic = any(doc -> first(doc) === Union{}, ToolModule._collect_binding_docs(entry.module_, name))
        @test generic || error(string(nameof(entry.module_), ".", name,
                                      " has no docstring on its generic function"))
    end
    for found in eachmatch(r"`([^`]+)`", APPLICATION_SYSTEM * make_domain_system())
        head = match(r"^(@?[A-Za-z_][A-Za-z0-9_]*!?)(\(.*\))?$", found.captures[1])
        head === nothing && continue
        name = String(head.captures[1])
        @test name in words || error("the system text names `" * name * "`, which no model can write")
    end
    # The guide that the text names. A name that no declared module defines, such as
    # a variable of an example or a keyword, is no name of the editor.
    for name in _collect_guide_names(ToolModule.read_guide("guide/orientation"))
        is_binding = any(entry -> isdefined(entry.module_, Symbol(name)), set.api)
        @test name in words || isdefined(Base, Symbol(name)) || !is_binding ||
              error("the orientation guide names `" * name * "`, which no model can write")
    end
end
end

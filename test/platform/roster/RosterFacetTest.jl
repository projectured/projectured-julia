# The facets of the first examples: the type of a document, a field that wins over
# a facet of a supertype, the name, the folder and the edits of a file, the facets
# of an assistant, and in an editor a key press that makes the row of its file show
# the edits, and a save that clears them. And the name and the status of a task,
# with the kind of its group, through the records of the tasks of the session of
# an editor, and the result, the expected and the reason of a task that ended.

using ProjecturedKernel.DeviceModule: Device, Display, Keyboard, Mouse
using ProjecturedKernel.EditorModule: Editor, build_editor, drain_operations!, run_frame!
using ProjecturedKernel.EventModule: KeyPress, MouseMove
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.ToolModule: run_with_evaluation_editor
using ProjecturedKernelExample: HeadlessBackend
using ProjecturedPlatform: TaskModule
using ProjecturedPlatform.AssistantModule: Assistant
using ProjecturedPlatform.FileFormatModule: SaveFileOperation
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.PaneModule: TabDocuments
using ProjecturedPlatform.PrimitiveModule: PrimitiveNumber
using ProjecturedPlatform.RosterModule: CollectionItems, Roster, StoreRecords,
    collect_item_facets, compute_item_facet, link_roster!
using ProjecturedPlatform.SerializationModule: FileBand, FileDocument, TextFile,
    get_file_disk_state
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.UndoModule: UndoBuffer, UndoBufferToAnyProjection, UndoEntry,
    clear_undo_history!, push_undo_entry!

# A record whose own field has the name of a facet that every document has.
@document struct _RosterTyped
    type::String
end

# A kind of task that a roster of tasks lists by its line.
struct _RosterFacetTask <: ProjecturedPlatform.TaskModule.AbstractTask
    name::String
end
ProjecturedPlatform.TaskModule.format_task_parameters(task::_RosterFacetTask) = task.name
ProjecturedPlatform.TaskModule.get_result_codes(::_RosterFacetTask) = ProjecturedPlatform.TaskModule.RUN_RESULT_CODES

function test_roster_facets()
@testset "the facets of the first examples" begin
    @testset "the type of a document, and a field that wins over a facet" begin
        documents = CellVector(Cell[Cell(PrimitiveString("a")), Cell(PrimitiveNumber(1)), Cell(_RosterTyped("own"))])
        roster = link_roster!(Roster(CollectionItems(documents); columns = ["type"]), documents)
        @test [row.values[1] for row in roster.rows] == ["PrimitiveString", "PrimitiveNumber", "own"]
        @test !any(facet -> first(facet) == "type", collect_item_facets(_RosterTyped))
        @test first.(collect_item_facets(PrimitiveString)) == ["type"]
        @test first.(collect_item_facets(Assistant)) ==
              ["title", "turn", "tokens", "plan", "subagents", "background_tasks", "type"]
        @test first.(collect_item_facets(TextFile)) == ["name", "folder", "has_edits", "state", "type"]
    end

    @testset "the name, the folder and the edits of a file" begin
        folder = mktempdir()
        buffer = UndoBuffer(PrimitiveString("text"))
        file = TextFile(joinpath(folder, "notes.txt"), buffer)
        files = CellVector(Cell[Cell(file)])
        roster = link_roster!(Roster(CollectionItems(files); columns = ["name", "folder", "has_edits"]), files)
        row = roster.rows[1]
        @test row.values[1] == "notes.txt" && row.values[2] == folder
        @test row.values[3] == false
        push_undo_entry!(buffer, UndoEntry("an edit", nothing, nothing))
        @test row.values[3] == true
        evaluate_operation(nothing, SaveFileOperation(file))
        @test read(joinpath(folder, "notes.txt"), String) == "text\n"
        @test row.values[3] == false
        push_undo_entry!(buffer, UndoEntry("another edit", nothing, nothing))
        @test row.values[3] == true
        clear_undo_history!(buffer)
        @test row.values[3] == false
        # A file that keeps no history can not say.
        plain = CellVector(Cell[Cell(TextFile("plain.txt", "x"))])
        @test link_roster!(Roster(CollectionItems(plain); columns = ["has_edits"]), plain).rows[1].values[1] === nothing
    end

    @testset "the state of a file, and the band that says that its file changed on disk" begin
        folder = mktempdir()
        buffer = UndoBuffer(PrimitiveString("text"))
        file = TextFile(joinpath(folder, "page.txt"), buffer)
        items = CellVector(Cell[Cell(file)])
        roster = link_roster!(Roster(CollectionItems(items); columns = ["name", "folder", "has_edits", "state"]), items)
        @test [collect(row.values) for row in roster.rows] == [Any["page.txt", folder, false, ""]]
        push_undo_entry!(buffer, UndoEntry("an edit", nothing, nothing))
        @test roster.rows[1].values[4] == "unsaved edits"
        # The band of the file says that the file changed on disk.
        get_file_disk_state(file).band = FileBand(; message = "page.txt changed on disk.")
        @test roster.rows[1].values[4] == "unsaved edits, and the file changed on disk"
        clear_undo_history!(buffer)
        @test roster.rows[1].values[4] == "changed on disk"
    end

    @testset "in an editor, a key press shows the edits of its file, and a save clears them" begin
        folder = mktempdir()
        file = TextFile(joinpath(folder, "typed.txt"), UndoBuffer(PrimitiveString("text")))
        natural = NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0),
                                    extra = Pair{Type,Any}[UndoBuffer => UndoBufferToAnyProjection()])
        backend = HeadlessBackend()
        editor = build_editor(file, natural; backend, devices = Device[Keyboard(), Mouse(), Display()],
                              window = false, tabs = true, appearance = false, settings = false)
        run_frame!(editor)
        frame!() = (drain_operations!(editor); run_frame!(editor))
        roster = link_roster!(Roster(TabDocuments(FileDocument); columns = ["name", "has_edits"]), editor.document)
        @test [(row.values[1], row.values[2]) for row in roster.rows] == [("typed.txt", false)]
        (x, y) = _arrangement_place(backend, "text")
        _arrangement_press!(editor, backend, MouseMove(x, y; time = 0.0),
                            MouseClick(:left, x, y, 1, ModifierKeys(); time = 0.0))
        frame!()
        _arrangement_press!(editor, backend, KeyPress('x'; time = 0.0))
        frame!()
        @test occursin("x", get_wrapped_document(file.content).value)
        @test roster.rows[1].values[2] == true
        evaluate_operation(editor, SaveFileOperation(file))
        @test roster.rows[1].values[2] == false
    end

    @testset "the name and the status of a task, and the kind of its group" begin
        TaskModule = ProjecturedPlatform.TaskModule
        fingerprint = TaskModule.wrap_task_group_document(
            TaskModule.TaskGroup([_RosterFacetTask("run one"), _RosterFacetTask("run two")]; name = "fingerprint test");
            title = "queue study")
        smoke = TaskModule.wrap_task_group_document(TaskModule.TaskGroup([_RosterFacetTask("run three")]; name = "smoke test"))
        # The records of the tasks are those of the session of the editor of the
        # evaluation, as in a frame of that editor.
        editor = Editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                        backend = HeadlessBackend(), devices = Device[],
                        parts = Any[TaskModule.TaskGroupList()])
        list = TaskModule.get_session_task_group_list(; editor)
        TaskModule.add_task_group!(list, fingerprint)
        TaskModule.add_task_group!(list, smoke)
        run_with_evaluation_editor(editor) do
            roster = link_roster!(Roster(StoreRecords(:tasks); columns = ["name", "status", "within.title", "within.kind"]),
                                  list)
            @test [Tuple(row.values[k] for k in 1:4) for row in roster.rows] ==
                  [("run one", :pending, "queue study", "fingerprint test"),
                   ("run two", :pending, "queue study", "fingerprint test"),
                   ("run three", :pending, "smoke test", "smoke test")]
            # A closed group has no records.
            TaskModule.remove_task_group!(list, fingerprint)
            @test [row.values[1] for row in roster.rows] == ["run three"]
        end
        @test first.(collect_item_facets(TaskModule.TaskDocument))[1:5] ==
              ["name", "status", "result", "expected", "reason"]
        @test first.(collect_item_facets(TaskModule.TaskGroupDocument))[1] == "kind"
        # A task that did not end has no result, and so no expected and no reason.
        pending = first(getfield(smoke, :tasks)[])
        @test all(name -> compute_item_facet(pending, Val(name)) === nothing, (:result, :expected, :reason))
    end
end
end

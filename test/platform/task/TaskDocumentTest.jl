# The documents of tasks, with plain shell commands as the work: a document
# follows its execution only through a drain, a feed syncs at most once in an
# interval, and a group document keeps its counts, its summary and its status
# through a run, a run again and a stop. The probe task is the one of
# `TaskGroupTest.jl`.

using ProjecturedKernel.DeviceModule: Device
using ProjecturedKernel.EditorModule: Editor, build_editor, drain_feeds!, drain_operations!,
    run_frame!
using ProjecturedKernel.ToolModule: run_with_evaluation_editor
using ProjecturedKernelExample: HeadlessBackend
using ProjecturedPlatform: TaskModule
using ProjecturedPlatform.DomainModule: find_decoration_tint, get_document_decoration
using ProjecturedPlatform.ExplorerModule: ExplorerSection
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.NavigatorModule: Navigator
using ProjecturedPlatform.RosterModule: CollectionItems, ItemsWithin, Roster,
    compute_item_facet, link_roster!
using ProjecturedPlatform.SerializationModule: parse_pred_text, print_pred_text
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.TaskModule: ClosedTaskGroup, ProgramTask, TaskDocument,
    TaskExecution, TaskFeed, TaskFeedStore, TaskGroup, TaskGroupDocument, TaskGroupList,
    add_task_group!, build_task_group_document_counts, build_task_group_summary,
    collect_task_document_lines, describe_task_execution, describe_task_group_preparation,
    drain_task_feed!, find_task_group_document, finish_task_execution!,
    get_current_task_execution, get_earlier_task_executions, get_session_task_feed_store,
    get_session_task_group_list,
    get_task_document_result, get_task_document_status, get_task_group,
    get_task_group_document_counts, get_task_group_document_status,
    get_task_group_document_summary, get_task_group_preparation, has_task_feed_entries,
    is_task_search_field, measure_task_group_document_progress, register_task_execution!,
    rerun_task_group_document!, start_task!, start_task_group_document!,
    stop_task_group_document!, update_task_execution!, wait_task_document,
    wait_task_execution, wait_task_group_document, wrap_task_group_document
using ProjecturedPlatform.TreeModule: format_tree_node_label, get_tree_children_steps

const _TaskDocumentFeed = ProjecturedKernel.FeedModule

# An owner of an execution that keeps what each sync told it.
struct _TaskDocumentFeedOwner
    syncs::Vector{Tuple{Symbol,Bool}}
end
TaskModule.record_task_execution_sync!(owner::_TaskDocumentFeedOwner, execution, shadow,
                                       before::Symbol, made::Bool) =
    (push!(owner.syncs, (before, made)); nothing)

# An operation that notes that it ran, as the end of a group posts it.
struct _TaskEndProbe <: ProjecturedKernel.OperationModule.Operation
    ran::Vector{Int}
end
ProjecturedKernel.OperationModule.evaluate_operation(editor, operation::_TaskEndProbe) =
    (push!(operation.ran, 1); nothing)

# A content that holds the list of groups in a field, as a workspace does.
@document struct TaskTestListHolder
    groups::Any
end

function test_task_document()
    @testset "task document" begin
        @testset "a document follows its execution through a drain" begin
            # The task lives a moment, so its process has an identifier to ask for.
            document = TaskDocument(_TaskGroupProbeTask("echo",
                "sleep 0.2; echo one; echo two >&2; exit 0"))
            @test get_task_document_status(document) === :pending
            @test isempty(getfield(document, :executions)[])
            @test get_current_task_execution(document) === nothing
            start_task!(document)
            @test get_task_document_status(document) === :running
            wait_task_execution(getfield(document, :running)[])
            # Until a drain, the shadow says what the execution said when it started.
            @test isempty(collect_task_document_lines(document))
            wait_task_document(document)
            current = get_current_task_execution(document)
            @test get_task_document_status(document) === :done
            @test collect_task_document_lines(document) == ["one"]
            @test collect_task_document_lines(document, :error_output) == ["two"]
            @test get_task_document_result(document).result == "DONE"
            @test current.process_id !== nothing
            @test current.end_time >= current.start_time

            failed = TaskDocument(_TaskGroupProbeTask("fail", "exit 3"))
            wait_task_document(start_task!(failed))
            @test get_task_document_status(failed) === :error
            @test get_task_document_result(failed).reason == "Non-zero exit code: 3"
            # The tooltip of a row says the reason, or no text.
            @test TaskModule._make_task_note(failed).text == "Non-zero exit code: 3"
            @test TaskModule._make_task_note(document).text === nothing

            # A start again begins from nothing, and keeps the first execution
            # with its result: the document holds both, the newest last.
            start_task!(failed)
            @test get_task_document_status(failed) === :running
            @test get_task_document_result(failed) === nothing
            wait_task_document(failed)
            executions = getfield(failed, :executions)[]
            @test length(executions) == 2
            @test get_current_task_execution(failed) === executions[2]
            @test get_earlier_task_executions(failed) == executions[1:1]
            (text, result) = describe_task_execution(executions[1])
            @test result.reason == "Non-zero exit code: 3"
            @test occursin(r"^started \d\d:\d\d:\d\d — ERROR", text)
        end

        @testset "a feed syncs at most once in an interval" begin
            task = _TaskGroupProbeTask("one", "exit 0")
            store = TaskFeedStore()
            clock = Ref(10.0)
            feed = TaskFeed(; store = store, flush_interval = 0.25, now = () -> clock[])
            @test _TaskDocumentFeed.compute_wake_deadline(feed, nothing) === nothing
            execution = TaskExecution(task)
            owner = _TaskDocumentFeedOwner(Tuple{Symbol,Bool}[])
            register_task_execution!(store, execution, owner)
            @test _TaskDocumentFeed.compute_wake_deadline(feed, nothing) == 0.25
            @test _TaskDocumentFeed.drain_changes!(feed, nothing) == 1
            update_task_execution!(e -> (e.progress = 0.5), execution)
            @test _TaskDocumentFeed.drain_changes!(feed, nothing) == 0     # the same moment
            clock[] += 0.25
            @test _TaskDocumentFeed.drain_changes!(feed, nothing) == 1
            clock[] += 0.25
            @test _TaskDocumentFeed.drain_changes!(feed, nothing) == 0     # nothing changed
            # The first drain made the shadow, the second synced it.
            @test owner.syncs == [(:pending, true), (:pending, false)]
            finish_task_execution!(execution,
                _TaskGroupProbeResult(task, "DONE", "DONE", nothing, 0.1))
            clock[] += 0.25
            @test _TaskDocumentFeed.drain_changes!(feed, nothing) == 1
            # The end is synced, so the execution is let go and no frame is asked for.
            @test !has_task_feed_entries(store)
            @test _TaskDocumentFeed.compute_wake_deadline(feed, nothing) === nothing
        end

        @testset "a drain syncs only the executions that changed" begin
            store = TaskFeedStore()
            first_execution = TaskExecution(_TaskGroupProbeTask("one", "exit 0"))
            second_execution = TaskExecution(_TaskGroupProbeTask("two", "exit 0"))
            first_owner = _TaskDocumentFeedOwner(Tuple{Symbol,Bool}[])
            second_owner = _TaskDocumentFeedOwner(Tuple{Symbol,Bool}[])
            register_task_execution!(store, first_execution, first_owner)
            register_task_execution!(store, second_execution, second_owner)
            @test drain_task_feed!(store) == 2
            update_task_execution!(e -> (e.progress = 0.5), second_execution)
            @test drain_task_feed!(store) == 1
            @test length(first_owner.syncs) == 1 && length(second_owner.syncs) == 2
            @test drain_task_feed!(store) == 0
        end

        @testset "each editor has a store of its own, which its feed drains" begin
            function make_editor_of(text)
                feed = TaskFeed(; flush_interval = 0.0)
                (Editor(PrimitiveString(text), IdentityProjection(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed], parts = Any[feed.store]), feed)
            end
            (first_editor, first_feed) = make_editor_of("a")
            (second_editor, second_feed) = make_editor_of("b")
            (first_store, second_store) = (get_session_task_feed_store(; editor = first_editor),
                                           get_session_task_feed_store(; editor = second_editor))
            @test first_store === first_feed.store && first_store !== second_store
            execution = TaskExecution(_TaskGroupProbeTask("one", "exit 0"))
            owner = _TaskDocumentFeedOwner(Tuple{Symbol,Bool}[])
            register_task_execution!(first_store, execution, owner)
            # An editor with no execution asks for no frame.
            @test !has_task_feed_entries(second_store)
            @test _TaskDocumentFeed.compute_wake_deadline(second_feed, second_editor) === nothing
            @test _TaskDocumentFeed.drain_changes!(second_feed, second_editor) == 0
            @test isempty(owner.syncs)
            @test _TaskDocumentFeed.drain_changes!(first_feed, first_editor) == 1
            @test owner.syncs == [(:pending, true)]
            # The evaluation of an editor finds the store of that editor. With no
            # editor, each start gets a new store.
            @test run_with_evaluation_editor(() -> get_session_task_feed_store(), first_editor) === first_store
            @test get_session_task_feed_store() !== get_session_task_feed_store()
        end

        @testset "a window gets its feeds when it is made, and a group follows its tasks there" begin
            window = build_editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                  backend = HeadlessBackend(), devices = Device[], window = false,
                                  appearance = false, settings = false)
            @test count(feed -> feed isa TaskFeed, window.feeds) == 1
            @test count(feed -> feed isa ProjecturedPlatform.SystemProcessModule.SystemProcessFeed,
                        window.feeds) == 1
            @test count(feed -> feed isa ProjecturedPlatform.AssistantModule.AgentEventFeed,
                        window.feeds) == 1
            # A verb starts a group in the window, which has no assistant: the
            # frames of the window bring what the tasks say into their documents.
            document = wrap_task_group_document(TaskGroup(_make_task_group_probe_tasks(0.0); jobs = 2))
            start_task_group_document!(document; editor = window)
            deadline = time() + 20
            while get_task_group_document_status(document) !== :finished && time() < deadline
                drain_feeds!(window)
                run_frame!(window)
                sleep(0.05)
            end
            @test get_task_group_document_status(document) === :finished
            @test build_task_group_document_counts(document)[:done] == 4
        end

        @testset "a group document keeps its counts and its summary" begin
            document = wrap_task_group_document(
                TaskGroup(_make_task_group_probe_tasks(0.0); name = "probe", jobs = 2))
            @test getfield(document, :identifier)[] == ""
            @test get_task_group_document_status(document) === :pending
            @test build_task_group_document_counts(document)[:pending] == 5
            # A group that starts in an evaluation of an editor joins the end of the
            # list of its session; a group that starts outside every editor joins
            # no list.
            editor = Editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                            backend = HeadlessBackend(), devices = Device[],
                            parts = Any[TaskFeedStore(), TaskGroupList()])
            earlier = wrap_task_group_document(TaskGroup(_make_task_group_probe_tasks(0.0); name = "earlier"))
            add_task_group!(get_session_task_group_list(; editor), earlier)
            run_with_evaluation_editor(() -> start_task_group_document!(document), editor)
            @test collect(get_session_task_group_list(; editor).groups) == [earlier, document]
            # The list names each group when it joins.
            @test getfield(earlier, :identifier)[] == "T1" && getfield(document, :identifier)[] == "T2"
            other = wrap_task_group_document(TaskGroup(_make_task_group_probe_tasks(0.0)))
            start_task_group_document!(other)
            @test !any(g -> g === other, get_session_task_group_list(; editor).groups)
            wait_task_group_document(other)
            # A start that names its editor, as a verb does, joins the list of that
            # editor also outside an evaluation.
            named = wrap_task_group_document(TaskGroup(_make_task_group_probe_tasks(0.0); name = "named"))
            start_task_group_document!(named; editor)
            @test last(get_session_task_group_list(; editor).groups) === named
            wait_task_group_document(named)
            # The end of a group posts its end operation to its editor.
            ended = wrap_task_group_document(TaskGroup(_make_task_group_probe_tasks(0.0); name = "ended"))
            probe = _TaskEndProbe(Int[])
            start_task_group_document!(ended; editor, end_operation = probe)
            wait_task_group_document(ended)
            deadline = time() + 10
            while isempty(probe.ran) && time() < deadline
                drain_operations!(editor)
                sleep(0.02)
            end
            @test probe.ran == [1]
            # The editor of a window takes the list that a tab shows, or that the
            # content of a tab holds a few documents down, such as a navigator.
            for wrap in (list -> list, list -> Navigator(TaskTestListHolder(list)))
                shown = TaskGroupList()
                window = build_editor(wrap(shown), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                      backend = HeadlessBackend(), devices = Device[], window = false,
                                      tabs = true, appearance = false, settings = false)
                @test get_session_task_group_list(; editor = window) === shown
            end
            # The group started in an evaluation of `editor`, so its tasks report
            # through the store of that editor, which the wait drains.
            @test get_task_group(document).runtime.feed_store === get_session_task_feed_store(; editor)
            wait_task_group_document(document)
            @test get_task_group_document_status(document) === :finished
            counts = build_task_group_document_counts(document)
            @test counts[:done] == 4 && counts[:error] == 1 && counts[:total] == 5
            # The facets of a task that ended: its code, and whether it was expected.
            failed = only(d for d in getfield(document, :tasks)[] if get_task_document_result(d).result == "ERROR")
            @test compute_item_facet(failed, Val(:result)) == "ERROR"
            @test compute_item_facet(failed, Val(:expected)) === false
            done = first(d for d in getfield(document, :tasks)[] if get_task_document_result(d).result == "DONE")
            @test compute_item_facet(done, Val(:expected)) === true
            # The counts of the shadow, which the tally of the scheduler makes,
            # agree with a count of the documents.
            synced = get_task_group_document_counts(document)
            @test synced.finished == counts[:done] + counts[:error]
            @test synced.running == counts[:running] && synced.pending == counts[:pending]
            @test measure_task_group_document_progress(document) == 1.0
            summary = get_task_group_document_summary(document)
            @test summary.finished == 5
            @test ("DONE", 4, 0) in summary.counts && ("ERROR", 0, 1) in summary.counts
            @test get_task_group_document_counts(document).result == "ERROR"

            documents = collect(getfield(document, :tasks)[])
            failed = only(i for (i, d) in enumerate(documents) if get_task_document_status(d) === :error)
            kept = first(i for i in eachindex(documents) if i != failed)
            before = get_task_document_result(documents[kept])
            rerun_task_group_document!(document, :failed)
            # The task waits to start again: it has no current execution, and its
            # first one is earlier.
            @test getfield(documents[failed], :running)[] === nothing
            @test length(get_earlier_task_executions(documents[failed])) == 1
            wait_task_group_document(document)
            @test get_task_document_result(documents[kept]) === before
            @test get_task_document_status(documents[failed]) === :error
            # The run again added an execution and kept the first; the task that
            # did not run again has its one execution.
            @test length(getfield(documents[failed], :executions)[]) == 2
            @test only(get_earlier_task_executions(documents[failed])).result.result == "ERROR"
            @test length(getfield(documents[kept], :executions)[]) == 1
            @test build_task_group_document_counts(document)[:done] == 4
            @test get_task_group_document_status(document) === :finished
        end

        @testset "a document of a group of groups holds a document for each inner group" begin
            phases = [TaskGroup(_make_task_group_probe_tasks(0.0); name = "phase $i", jobs = 2)
                      for i in 1:2]
            document = wrap_task_group_document(TaskGroup(phases; name = "build", jobs = 1))
            inner = find_task_group_document(document, 1)
            @test inner isa TaskGroupDocument && get_task_group(inner) === phases[1]
            @test getfield(inner, :identifier)[] == "" && format_tree_node_label(inner) == "phase 1"
            # The task of an inner group holds it, so it has a path under the outer
            # group.
            @test evaluate_reference(document, Reference(FieldReferenceStep("tasks"), RangeReferenceStep(0, 1),
                                                         FieldReferenceStep("inner_group"))) === inner
            @test find_task_group_document(document, 3) === nothing && find_task_group_document(document, 0) === nothing
            editor = Editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                            backend = HeadlessBackend(), devices = Device[],
                            parts = Any[TaskFeedStore(), TaskGroupList()])
            run_with_evaluation_editor(() -> start_task_group_document!(document), editor)
            wait_task_group_document(document)
            @test get_task_group_document_status(document) === :finished
            @test get_task_group_document_summary(document).total == 10
            @test get_task_group_document_counts(document).finished == 10
            for index in 1:2
                counts = build_task_group_document_counts(find_task_group_document(document, index))
                @test counts[:done] == 4 && counts[:error] == 1
                @test get_task_group_document_status(find_task_group_document(document, index)) === :finished
            end
            # Only the outer group has a row in the Tasks pane.
            groups = collect(get_session_task_group_list(; editor).groups)
            @test any(g -> g === document, groups) && !any(g -> g === inner, groups)
            # The list names the outer group, and an inner group by its place in it.
            @test [getfield(group, :identifier)[] for group in (document, inner, find_task_group_document(document, 2))] ==
                  ["T1", "T1.1", "T1.2"]
            # In a tree, the group has its tasks under its node, and a task that is a
            # group the tasks of its inner group; the text of the group is its name,
            # and its decoration says what came back unexpected.
            @test get_tree_children_steps(document) == ((FieldReferenceStep("tasks"),),)
            phase = getfield(document, :tasks)[][1]
            @test get_tree_children_steps(phase) == ((FieldReferenceStep("inner_group"), FieldReferenceStep("tasks")),)
            @test get_tree_children_steps(first(getfield(inner, :tasks)[])) == ()
            @test format_tree_node_label(inner) == "T1.1 phase 1"
            # A roster of the tasks of the group finds the tasks of its inner groups,
            # and its searches read no kind document of a task.
            groups = CellVector(Any[document])
            roster = link_roster!(Roster(ItemsWithin(CollectionItems(groups), TaskDocument;
                                                     enter_field = is_task_search_field); columns = ["name"]), groups)
            rows = collect(roster.rows)
            @test length(rows) == 12 && rows[2].item === first(getfield(inner, :tasks)[])
            @test !any(row -> is_cell_valid(getfield(row.item, :kind_document)), rows)
            decoration = get_document_decoration(inner)
            @test decoration.icon === :x && [count.text for count in decoration.counts] == ["1 ERROR"]
            @test find_decoration_tint(decoration) === :error
            list = get_session_task_group_list(; editor)
            @test get_tree_children_steps(list) == ((FieldReferenceStep("groups"),),)
            closed = ClosedTaskGroup(Cell("T9"), Cell("gone"), Cell("smoke test"), Cell("group"))
            @test format_tree_node_label(closed) == "T9 gone"
            @test get_document_decoration(closed).icon === :minus && get_document_decoration(closed).detail == "closed"
            # A run again of a phase puts its tasks back to waiting, and they
            # report again.
            rerun_task_group_document!(document, [1])
            wait_task_group_document(document)
            counts = build_task_group_document_counts(inner)
            @test counts[:done] == 4 && counts[:error] == 1 && counts[:pending] == 0
        end

        @testset "a document of a group follows its preparation, which it does not count" begin
            tasks = [_TaskGroupProbeTask("a", "exit 0"), _TaskGroupProbeTask("b", "exit 0")]
            build(code) = TaskGroup([_TaskGroupProbeTask("compile", "exit $code")]; name = "stub",
                                    action = "Building")
            document = wrap_task_group_document(TaskGroup(tasks; jobs = 1, preparation = build(0)))
            preparation = get_task_group_preparation(document)
            @test preparation isa TaskGroupDocument
            add_task_group!(TaskGroupList(), document)
            @test getfield(document, :identifier)[] == "T1" && getfield(preparation, :identifier)[] == "T1.0"
            @test describe_task_group_preparation(document) == ("Before the tasks: building stub — waiting", :waiting, true)
            wait_task_group_document(start_task_group_document!(document))
            @test get_task_group_document_summary(document).total == 2
            @test build_task_group_document_counts(document)[:done] == 2
            @test build_task_group_document_counts(preparation)[:done] == 1
            @test describe_task_group_preparation(document) == ("Before the tasks: building stub — DONE", "DONE", true)

            failing = wrap_task_group_document(TaskGroup(tasks; jobs = 1, preparation = build(2)))
            wait_task_group_document(start_task_group_document!(failing))
            (text, state, expected) = describe_task_group_preparation(failing)
            @test startswith(text, "Before the tasks: building stub — ERROR") && state == "ERROR" && !expected
            @test build_task_group_document_counts(failing)[:cancelled] == 2
            @test get_task_group_document_status(failing) === :finished
            @test occursin(text, string(TaskModule._describe_task_group(failing, :all, 20)))

            # A preparation that is one task has the document of a task.
            single = wrap_task_group_document(TaskGroup(tasks; jobs = 1,
                                                        preparation = _TaskGroupProbeTask("prepare", "exit 0")))
            @test get_task_group_preparation(single) isa TaskDocument
            wait_task_group_document(start_task_group_document!(single))
            @test describe_task_group_preparation(single) == ("Before the tasks: prepare — DONE", "DONE", true)
            # A run again runs the preparation again, and its document keeps the
            # first execution.
            wait_task_group_document(rerun_task_group_document!(single, :all))
            prepare = get_task_group_preparation(single)
            @test length(getfield(prepare, :executions)[]) == 2
            @test length(get_earlier_task_executions(prepare)) == 1
            @test describe_task_group_preparation(single) == ("Before the tasks: prepare — DONE", "DONE", true)
        end

        @testset "a walk of a running group stops at what the group needs to run" begin
            # The scheduler of the group and the processes of its tasks are no
            # document. A walk that went into them, as the search of a roster
            # does, would reach whatever their closures hold, up to the window.
            document = wrap_task_group_document(
                TaskGroup(_make_task_group_probe_tasks(2.0); jobs = 2))
            start_task_group_document!(document)
            group = get_task_group(document)
            deadline = time() + 10
            while build_task_group_summary(group).running < 2 && time() < deadline
                sleep(0.02)
            end
            drain_task_feed!(document)
            @test group.runtime.scheduler isa Task
            @test isempty(search_references(document, node -> node isa Task; maxdepth = 24))
            stop_task_group_document!(document)
            wait_task_group_document(document)
        end

        @testset "a stop finishes the group" begin
            document = wrap_task_group_document(
                TaskGroup(_make_task_group_probe_tasks(30); jobs = 5))
            @test drain_task_feed!(document) == 0
            start_task_group_document!(document)
            group = get_task_group(document)
            deadline = time() + 10
            while build_task_group_summary(group).running < 5 && time() < deadline
                sleep(0.02)
            end
            # The status of a group follows its documents, so they must say that
            # the tasks run before the stop. A drain of a task of the group drains the
            # store of the group, before and after the document of the task started.
            first_task = first(getfield(document, :tasks)[])
            @test getfield(first_task, :running)[] === nothing
            @test drain_task_feed!(first_task) >= 4 && get_task_document_status(first_task) === :running
            drain_task_feed!(first_task)
            stop_task_group_document!(document)
            @test get_task_group_document_status(document) === :stopping
            wait_task_group_document(document)
            @test get_task_group_document_status(document) === :finished
            @test build_task_group_document_counts(document)[:cancelled] == 5
            @test get_task_group_document_counts(document).result == "CANCEL"
        end

        @testset "a file keeps what a group runs, and a load gives the group, not started" begin
            folder = mktempdir()
            program = (name, script) -> ProgramTask(["sh", "-c", script]; working_directory = folder, name,
                                                    environment = Dict("TASK_WORD" => name))
            group = TaskGroup([program("first", "echo \$TASK_WORD"), program("second", "echo two")];
                              name = "walk", action = "Walking", jobs = 1, stop_at_failure = true,
                              preparation = program("prepare", "true"))
            document = wrap_task_group_document(group; title = "Walk log", description = "the log of the walk")
            alone = TaskDocument(program("alone", "echo alone"); title = "Alone")
            editor = Editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                            backend = HeadlessBackend(), devices = Device[],
                            parts = Any[TaskFeedStore(), TaskGroupList()])
            start_task_group_document!(document; editor)
            wait_task_group_document(document)
            @test build_task_group_document_counts(document)[:done] == 2
            # The file holds the commands of the group, and nothing of its run.
            text = print_pred_text(ExplorerSection("Saved", Any[document, alone]))
            @test occursin("echo two", text) && !occursin("TaskExecution", text)
            # The file names the group as its code does, not by its native layout.
            @test occursin("TaskGroup([ProgramTask(", text) && !occursin("MTaskGroup", text)
            loaded = parse_pred_text(text)
            loaded_group, loaded_alone = loaded.entries[1], loaded.entries[2]
            @test loaded_group isa TaskGroupDocument
            @test getfield(loaded_group, :title)[] == "Walk log"
            @test getfield(loaded_group, :description)[] == "the log of the walk"
            @test getfield(document, :identifier)[] == "T1" && getfield(loaded_group, :identifier)[] == ""
            @test get_task_group_document_status(loaded_group) === :pending
            native = get_task_group(loaded_group)
            @test [task.arguments for task in native.tasks] == [task.arguments for task in group.tasks]
            @test [task.environment for task in native.tasks] == [task.environment for task in group.tasks]
            @test all(task -> task.working_directory == folder, native.tasks)
            @test (native.name, native.action, native.jobs, native.stop_at_failure) == ("walk", "Walking", 1, true)
            @test (native.codes.codes, native.codes.roles, native.codes.expected) ==
                  (group.codes.codes, group.codes.roles, group.codes.expected)
            @test native.preparation.arguments == ["sh", "-c", "true"]
            @test getfield(loaded_group, :preparation)[] isa TaskDocument
            @test all(run -> run === nothing, native.runs)
            # A task of no group keeps its task and its title.
            @test loaded_alone isa TaskDocument
            @test get_task_document_status(loaded_alone) === :pending
            @test getfield(loaded_alone, :title)[] == "Alone"
            @test getfield(loaded_alone, :task)[].arguments == ["sh", "-c", "echo alone"]
            # An inner group is a group of its own in the file too.
            nested = wrap_task_group_document(TaskGroup([TaskGroup([program("inner", "true")]; name = "phase")];
                                                        name = "outer"))
            inner = find_task_group_document(parse_pred_text(print_pred_text(nested)), 1)
            @test inner isa TaskGroupDocument
            @test only(get_task_group(inner).tasks).arguments == ["sh", "-c", "true"]
            # The group of the file runs, and its start puts it in the task list.
            start_task_group_document!(loaded_group; editor)
            @test any(item -> item === loaded_group, get_session_task_group_list(; editor).groups)
            wait_task_group_document(loaded_group)
            @test build_task_group_document_counts(loaded_group)[:done] == 2
        end
    end
end

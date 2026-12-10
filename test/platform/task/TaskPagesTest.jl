# The pages of a task, of an execution and of a stream, with a plain shell
# command as the work: the page of a task shows its facts, its acts and its
# executions, each a link, and its group; the page of an execution links to its
# streams; and the page of a stream shows the lines of the file of the stream that
# fit, follows the end, keeps the lines that hold a text, finds a text, goes to the
# first error and scrolls. The drawing helpers are those of
# `TaskGroupToWidgetTest.jl`, and the holder of an operation that of
# `NavigatorVisitsTest.jl`.

using ProjecturedKernel.EditorModule: drain_operations!, run_frame!, wait_for_cell!
using ProjecturedKernel.EventModule: KeyPress, MouseScroll
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.OperationModule: CompoundOperation, Operation,
    ToggleCollapseOperation
using ProjecturedKernel.ProjectionModule: Projection, map_operation_backward,
    with_exact_size
using ProjecturedPlatform: TaskModule
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.NavigatorModule: Navigator, get_navigator_page
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.TaskModule: AbstractTask, RUN_RESULT_CODES, TaskDocument,
    TaskExecution, TaskGroup, TaskResult, TaskStream, TaskStreamLinesToWidget,
    find_task_document_group, finish_task_execution!, get_earlier_task_executions,
    get_task_stream_output, make_task_stream_find_operation,
    make_task_stream_first_error_operation, start_process_task!, start_task!,
    start_task_group_document!, wait_task_document, wait_task_group_document,
    wrap_task_group_document
using ProjecturedPlatform.WidgetModule: InvokeActionOperation, OpenPageOperation,
    WidgetButton, WidgetCard

# A kind of task that shows its name in a column and marks its lines: an error
# line and a progress line.
struct _TaskPageProbeTask <: AbstractTask
    name::String
    script::String
end

struct _TaskPageProbeResult <: TaskResult
    task::_TaskPageProbeTask
    result::String
    expected_result::String
    reason::Union{String,Nothing}
    elapsed_wall_time::Union{Float64,Nothing}
end

TaskModule.get_result_codes(::_TaskPageProbeTask) = RUN_RESULT_CODES
TaskModule.format_task_parameters(task::_TaskPageProbeTask) = task.name
TaskModule.get_task_columns(::_TaskPageProbeTask) = ["name" => 2]
TaskModule.format_task_column(task::_TaskPageProbeTask, column::AbstractString) = column == "name" ? task.name : ""

# A part that the kind of the probe links to among its facts.
const _TASK_PAGE_LINKED = PrimitiveString("the linked part")
TaskModule.get_task_links(task::_TaskPageProbeTask) =
    [(label = "linked", text = "the part of " * task.name, document = _TASK_PAGE_LINKED, reference = EmptyReference())]
TaskModule.find_task_output_mark(::_TaskPageProbeTask, stream::Symbol, line::AbstractString) =
    startswith(line, "error") ? :error : startswith(line, "progress") ? :progress : nothing

function TaskModule.start_task(task::_TaskPageProbeTask; on_finish = nothing)
    execution = TaskExecution(task)
    finish = function (process, cancelled, elapsed)
        code = cancelled ? "CANCEL" : process.exitcode == 0 ? "DONE" : "ERROR"
        finish_task_execution!(execution, _TaskPageProbeResult(task, code, "DONE", nothing, elapsed);
                               finish = on_finish)
    end
    start_process_task!(execution, `sh -c $(task.script)`; finish)
end

# A kind of task whose document, from the start of the task, is a button.
struct _TaskPageKindProbeTask <: AbstractTask
    name::String
    script::String
end
TaskModule.get_result_codes(::_TaskPageKindProbeTask) = RUN_RESULT_CODES
TaskModule.format_task_parameters(task::_TaskPageKindProbeTask) = task.name
TaskModule.get_task_kind_name(::_TaskPageKindProbeTask) = "page kind"
const _TASK_PAGE_KIND_PRESSES = String[]
TaskModule.make_task_kind_document(task::_TaskPageKindProbeTask, result) =
    WidgetButton("kind " * (result === nothing ? "waits" : result.result);
                 action = _ -> push!(_TASK_PAGE_KIND_PRESSES, task.name))
# Its executions belong to the kind itself, so the page of an execution finds the
# page of the kind in its task.
function TaskModule.start_task(task::_TaskPageKindProbeTask; on_finish = nothing)
    execution = TaskExecution(task)
    finish = function (process, cancelled, elapsed)
        code = cancelled ? "CANCEL" : process.exitcode == 0 ? "DONE" : "ERROR"
        finish_task_execution!(execution, _TaskPageProbeResult(_TaskPageProbeTask(task.name, task.script), code,
                                                               "DONE", nothing, elapsed); finish = on_finish)
    end
    start_process_task!(execution, `sh -c $(task.script)`; finish)
end

# A group of two tasks, run to the end: the first prints 300 lines, an error line
# and a progress line.
function _make_task_page_group()
    tasks = [_TaskPageProbeTask("printer", "seq 1 300 | sed 's/^/line /'; echo 'error here'; echo 'progress 5'"),
             _TaskPageProbeTask("quiet", "exit 0")]
    document = wrap_task_group_document(TaskGroup(tasks; name = "pages", jobs = 2); title = "page tasks")
    wait_task_group_document(start_task_group_document!(document))
    document
end

_press_task_page(projection, iomap, t; ctrl = false) = read_intent(projection, nothing, Intent(MouseClick(:left, t[1] + 2, t[2] + 2, 1, ModifierKeys(ctrl = ctrl); time = 0.0)), iomap).operation

_find_task_page_text(iomap, text) = only(t for t in _collect_task_view_texts(iomap.output) if t[3] == text)

# The final answers of the background cells of a stream page, read with no editor.
_wait_stream_window(lines) = wait_for_cell!(getfield(lines, :window); editor = nothing)
_wait_stream_search(lines) = wait_for_cell!(getfield(lines, :search); editor = nothing)

# The byte at which each line of a file starts.
_collect_stream_line_starts(path) = cumsum([0; sizeof.(readlines(path)) .+ 1])[1:(end - 1)]

# Run frames of `editor` until `done()` holds, at most `seconds`.
function _run_task_page_frames_until(editor, done; seconds::Real = 30)
    deadline = time() + seconds
    while time() < deadline
        drain_operations!(editor)
        run_frame!(editor)
        done() && return true
        sleep(0.02)
    end
    false
end

_collect_stream_page_words(stream; height = 600) =
    [t[3] for t in _collect_task_view_texts(last(_print_task_view(stream; height)).output)]

function test_task_pages()
    @testset "task pages" begin
        group = _make_task_page_group()
        document = getfield(group, :tasks)[][1]

        @testset "a task knows its group and has a title" begin
            @test find_task_document_group(document) == (group, 1)
            @test get_document_title(document) == "printer"
            @test get_document_title(group) == "page tasks"
            @test find_task_document_group(TaskDocument(_TaskPageProbeTask("alone", "exit 0"))) === nothing
        end

        @testset "the page of a task links to its group, its executions and its streams" begin
            projection, iomap = _print_task_view(document)
            words = [t[3] for t in _collect_task_view_texts(iomap.output)]
            @test "printer" in words && "Stop" in words && "Run again" in words && "Executions" in words
            @test "stdout · 302 lines" in words && "line 300" in words && "progress 5" in words
            opened = _press_task_page(projection, iomap, _find_task_page_text(iomap, "in page tasks"))
            @test opened isa OpenPageOperation && opened.document === group
            opened = _press_task_page(projection, iomap, _find_task_page_text(iomap, "1"))
            @test opened isa OpenPageOperation && opened.document === document
            @test evaluate_reference(document, opened.reference) === only(getfield(document, :executions)[])
            opened = _press_task_page(projection, iomap, _find_task_page_text(iomap, "Open stdout"); ctrl = true)
            @test opened.place === :new_tab
            @test evaluate_reference(document, opened.reference) isa TaskStream
            # The kind links to a part among the facts.
            @test "linked" in words && "the part of printer" in words
            opened = _press_task_page(projection, iomap, _find_task_page_text(iomap, "the part of printer"))
            @test opened isa OpenPageOperation && opened.document === _TASK_PAGE_LINKED
        end

        @testset "the page is a column in a scroll area, and its cards keep their own state" begin
            projection, iomap = _print_task_view(document; height = 300)
            texts = _collect_task_view_texts(iomap.output)
            words = [t[3] for t in texts]
            # The column is taller than the window and the first parts stand at its top.
            @test maximum(t[2] for t in texts) > 300
            @test any(v -> v[4] <= 300 && v[3] >= 1000, _collect_task_view_viewports(iomap.output))
            # The preview of a stream shows its last eight lines, over the link to its page.
            @test "line 300" in words && "line 295" in words && !("line 294" in words)
            # A card of a page that has no group around it folds by its own state.
            cards = search_documents(iomap.step_iomaps[1][].output, node -> node isa WidgetCard && node.collapsible)
            @test length(cards) == 4
            @test Set(card.title for card in cards if card.title isa AbstractString) == Set(["Links", "Process", "Executions"])
            executions = only(card for card in cards if card.title == "Executions")
            @test executions.collapsible && !executions.collapsed
            evaluate_operation(nothing, read_intent(projection, nothing, Intent(ToggleCollapseOperation(executions)), iomap).operation)
            @test executions.collapsed
        end

        @testset "the page shows the header, the document of the kind, the process and the streams in order" begin
            kind_group = wrap_task_group_document(
                TaskGroup([_TaskPageKindProbeTask("kinded", "echo hi")]; name = "kinds", jobs = 1); title = "kind tasks")
            kinded = only(getfield(kind_group, :tasks)[])
            projection, iomap = _print_task_view(kinded)
            words = [t[3] for t in _collect_task_view_texts(iomap.output)]
            @test "kind waits" in words && "pending" in words && "page kind" in words
            @test !("Process" in words)
            wait_task_group_document(start_task_group_document!(kind_group))
            projection, iomap = _print_task_view(kinded)
            texts = _collect_task_view_texts(iomap.output)
            words = [t[3] for t in texts]
            @test !("kind waits" in words) && "kind DONE" in words && count(==("DONE"), words) == 1
            @test !any(w -> occursin("kinded — ", w), words)
            y(text) = _find_task_page_text(iomap, text)[2]
            badge, name, note, link = (_find_task_page_text(iomap, w) for w in ("DONE", "kinded", "page kind", "in kind tasks"))
            @test badge[2] == name[2] == note[2] == link[2] && badge[1] < name[1] < note[1] < link[1]
            @test y("Stop") > badge[2]
            @test y("Stop") < y("kind DONE") < y("Process") < y("Executions") < y("stdout · 1 line")
            @test "stderr · empty" in words && !("Open stderr" in words) && "Open stdout" in words
            @test y("stdout · 1 line") < y("hi") < y("stderr · empty")
            # A press on the button of the kind document reaches its action.
            empty!(_TASK_PAGE_KIND_PRESSES)
            operation = _press_task_page(projection, iomap, _find_task_page_text(iomap, "kind DONE"))
            @test operation isa InvokeActionOperation
            operation.action.callback(nothing)
            @test _TASK_PAGE_KIND_PRESSES == ["kinded"]
            # The page of an earlier execution shows the page of the kind for the
            # result of that execution.
            wait_task_document(start_task!(kinded))
            earlier = first(get_earlier_task_executions(kinded))
            words = [t[3] for t in _collect_task_view_texts(last(_print_task_view(earlier)).output)]
            @test "kind DONE" in words && !("kind waits" in words)
        end

        @testset "the page of an execution links to its streams" begin
            shadow = only(getfield(document, :executions)[])
            @test startswith(get_document_title(shadow), "execution ")
            projection, iomap = _print_task_view(shadow)
            words = [t[3] for t in _collect_task_view_texts(iomap.output)]
            @test "printer" in words && "stderr · empty" in words && "the part of printer" in words
            @test !("Open stderr" in words)
            opened = _press_task_page(projection, iomap, _find_task_page_text(iomap, "Open stdout"))
            @test opened isa OpenPageOperation && opened.document === shadow
            @test evaluate_reference(shadow, opened.reference) === shadow.stdout_page
        end

        @testset "the page of a stream shows the lines that fit, and follows the end" begin
            shadow = only(getfield(document, :executions)[])
            stream = shadow.stdout_page
            @test get_document_title(stream) == "stdout"
            lines = stream.lines
            # The page follows the end: the window holds the last lines, and the count
            # of the lines of the file gives the number of its first line.
            window = _wait_stream_window(lines)
            @test length(window.texts) == 200 && last(window.texts) == "progress 5" && window.number == 103
            words = _collect_stream_page_words(stream)
            @test "302 lines · 1 error · 1 progress" in words
            @test "progress 5" in words && "302" in words && !("line 1" in words)
            # The lines that hold a text, and the count of them.
            lines.filter_text = "error"
            @test _wait_stream_window(lines).texts == ["error here"]
            @test _wait_stream_search(lines).shown == 1
            words = _collect_stream_page_words(stream)
            @test "error here" in words && "301" in words && !("line 300" in words)
            @test any(w -> endswith(w, "1 shown"), words)
            lines.filter_text = ""
        end

        # The natural renderer draws the lines of a stream alone, such as the atom of
        # the catalog, as the page draws them, and does not reflect their fields.
        @testset "the lines of a stream alone draw as the page draws them" begin
            lines = only(getfield(document, :executions)[]).stdout_page.lines
            _wait_stream_window(lines)
            natural = NaturalToGraphics(; measure = FixedMeasure(10, 18, 6, 0))
            context = with_exact_size(PrinterContext(); width = Cell(Int32(1200)), height = Cell(Int32(600)))
            texts = _collect_task_view_texts(print_document(natural, nothing, lines, context).output)
            find_text(text) = only(t for t in texts if t[3] == text)
            counts = find_text("302 lines · 1 error · 1 progress")
            (number, line) = (find_text("302"), find_text("progress 5"))
            @test counts[2] < number[2] && number[2] == line[2] && number[1] < line[1]
            @test !any(t -> t[3] == "line 1" || t[3] == "TaskStreamLines", texts)
        end

        # A compound answer of a part, such as the caret and the show of a click on
        # a line, writes no value into the scroll bar, so it maps as through any view.
        @testset "a compound answer that moves no scroll bar maps as through any view" begin
            lines = only(getfield(document, :executions)[]).stdout_page.lines
            projection = TaskStreamLinesToWidget()
            context = with_exact_size(PrinterContext(); width = Cell(Int32(1200)), height = Cell(Int32(600)))
            iomap = print_document(projection, nothing, lines, context)
            answer = CompoundOperation(Any[ReplaceSelectionOperation(EmptyReference()),
                                           ReplaceSelectionOperation(EmptyReference())])
            expected = invoke(map_operation_backward, Tuple{Projection, Any, Any}, projection, iomap, answer)
            @test repr(map_operation_backward(projection, iomap, answer)) == repr(expected)
        end

        @testset "find, the first error and the wheel move the line at the top" begin
            stream = only(getfield(document, :executions)[]).stdout_page
            lines = stream.lines
            holder = _NavHolder(lines)
            starts = _collect_stream_line_starts(get_task_stream_output(lines).path)
            lines.find_text = "line 25"
            search = _wait_stream_search(lines)
            @test search.count == 11 && search.place == 0
            @test search.next == starts[25] && search.previous == starts[259]
            # A move to a match shows its line three lines below the top.
            _nav_apply!(holder, make_task_stream_find_operation(lines, 1))
            @test lines.found_offset == starts[25] && lines.top_offset == starts[25] && !lines.follow
            @test first(_wait_stream_window(lines).texts) == "line 22"
            @test _wait_stream_search(lines).place == 1
            _nav_apply!(holder, make_task_stream_find_operation(lines, 1))
            @test lines.found_offset == starts[250]
            @test _wait_stream_search(lines).place == 2
            _nav_apply!(holder, make_task_stream_find_operation(lines, -1))
            @test lines.found_offset == starts[25]
            # The stream knows where its first error starts and its number.
            _nav_apply!(holder, make_task_stream_first_error_operation(lines))
            @test lines.found_offset == starts[301] && lines.known_offset == starts[301] && lines.known_line == 301
            window = _wait_stream_window(lines)
            @test window.texts[window.top] == "line 298"
            lines.find_text = "absent"
            _wait_stream_search(lines)
            @test make_task_stream_find_operation(lines, 1) === nothing
            # A notch of the wheel down moves the top by three lines, and at the last
            # lines the page follows the end again.
            projection, iomap = _print_task_view(stream; height = 600)
            point = _find_task_page_text(iomap, "302")
            answer = read_intent(projection, nothing, Intent(MouseScroll(0, -1, point[1], point[2], ModifierKeys(), 0.0)), iomap).operation
            @test answer isa Operation
            _nav_apply!(holder, answer)
            @test lines.follow
            _nav_apply!(holder, read_intent(projection, nothing, Intent(MouseScroll(0, 5, point[1], point[2], ModifierKeys(), 0.0)), iomap).operation)
            @test !lines.follow && lines.top_offset < starts[298]
            # The window knew the number of its first line, so the new top keeps its number.
            @test lines.known_offset == lines.top_offset && starts[lines.known_line] == lines.top_offset
            # Two notches before the new window comes move the top by six lines: the
            # second move starts at the top that the first one wrote.
            moved = lines.known_line
            for _ in 1:2
                _nav_apply!(holder, read_intent(projection, nothing, Intent(MouseScroll(0, 1, point[1], point[2], ModifierKeys(), 0.0)), iomap).operation)
            end
            @test lines.top_offset == starts[moved - 6] && lines.known_line == moved - 6
            # Ctrl and the wheel zoom, and move no line.
            top = lines.top_offset
            answer = read_intent(projection, nothing, Intent(MouseScroll(0, 5, point[1], point[2], ModifierKeys(ctrl=true), 0.0)), iomap).operation
            answer === nothing || _nav_apply!(holder, answer)
            @test lines.top_offset == top
        end

        # The page reads its file only through its background cells. With the file
        # moved away, the page still prints the lines that its cells read, and the
        # wheel, Find and First error still answer: a read of the file in the print
        # or in a reader would find no file.
        @testset "the page reads no file in a print or a reader" begin
            stream = only(getfield(document, :executions)[]).stdout_page
            lines = stream.lines
            (lines.follow, lines.filter_text, lines.find_text) = (true, "", "line 25")
            _wait_stream_window(lines)
            _wait_stream_search(lines)
            path = get_task_stream_output(lines).path
            moved = path * ".moved"
            mv(path, moved)
            try
                projection, iomap = _print_task_view(stream; height = 600)
                words = [t[3] for t in _collect_task_view_texts(iomap.output)]
                @test "progress 5" in words && "302" in words
                point = _find_task_page_text(iomap, "302")
                @test read_intent(projection, nothing, Intent(MouseScroll(0, 1, point[1], point[2], ModifierKeys(), 0.0)), iomap).operation isa Operation
                @test make_task_stream_find_operation(lines, 1) isa Operation
                @test make_task_stream_first_error_operation(lines) isa Operation
            finally
                mv(moved, path)
            end
        end

        # The pages in a window, as a person reaches them: the page of the group in
        # a navigator, a double press on the row of a task, the link to its stdout,
        # and a key in the field of Find.
        @testset "in a window, a group opens a task, the task its stream, and a key reaches Find" begin
            navigator = Navigator(group)
            editor, backend = _nav_editor(navigator)
            row = _nav_click(backend, "printer")
            @test row !== nothing
            _nav_press!(editor, backend, MouseClick(:left, row.x, row.y, 1, ModifierKeys(); time = 0.0))
            @test getfield(group, :selected)[] == 1
            _nav_press!(editor, backend, MouseClick(:left, row.x, row.y, 2, ModifierKeys(); time = 0.0))
            @test get_navigator_page(navigator) === document
            link = _nav_click(backend, "Open stdout")
            @test link !== nothing
            _nav_press!(editor, backend, link)
            stream = only(getfield(document, :executions)[]).stdout_page
            @test get_navigator_page(navigator) === stream
            @test _nav_has_text(backend, "302 lines · 1 error · 1 progress")
            lines = stream.lines
            lines.find_text = "lin"
            run_frame!(editor)
            field = _nav_click(backend, "lin")
            @test field !== nothing
            _nav_press!(editor, backend, field)
            _nav_press!(editor, backend, KeyDown(:end, ModifierKeys(); time = 0.0))
            for character in "e 25"
                _nav_press!(editor, backend, KeyPress(character, string(character), ModifierKeys(); time = 0.0))
            end
            @test lines.find_text == "line 25"
            # The search runs on a background task, and a later frame shows its count.
            @test _run_task_page_frames_until(editor, () -> _nav_has_text(backend, "11 matches"))
        end
    end
end

# The reads of the file of a stream around a byte offset, which the background
# source of a stream page runs: a window of lines and the lines before it, a
# filter, a count, a search round the end, and the edges of a file.
function test_task_stream_reads()
    @testset "task stream reads" begin
        folder = mktempdir()
        path = joinpath(folder, "stream.txt")
        texts = ["line $i" for i in 1:100]
        texts[50] = "error fifty"
        texts[80] = "error eighty"
        # The last line has no end yet, so it is not in the flushed bytes.
        write(path, join(texts, "\n") * "\n" * "a line with no end yet")
        flushed = sum(sizeof, texts) + length(texts)
        start_of(k) = sum((sizeof(texts[j]) + 1 for j in 1:(k - 1)); init = 0)
        window(offset, count; keywords...) = TaskModule.read_stream_window(path, flushed, offset, count; keywords...)

        @testset "a window at the start, in the middle and at the end" begin
            w = window(0, 10)
            @test w.texts == texts[1:10] && w.offsets == start_of.(1:10) && w.steps == 0:9
            @test isempty(w.before) && !TaskModule.is_stream_window_at_end(w) && w.top == 1
            w = window(start_of(40), 10)
            @test w.texts == texts[40:49]
            @test w.before == start_of.(39:-1:30) && w.before_steps == 1:10
            # An offset inside a line names the next line.
            @test first(window(start_of(40) + 2, 10).texts) == "line 41"
            # Near the end the window holds the last lines, and the line that has no
            # end stays out.
            w = window(start_of(95), 10)
            @test w.texts == texts[91:100] && w.to_end == 10 && w.offsets[w.top] == start_of(95)
            w = window(flushed, 10)
            @test w.texts == texts[91:100] && w.top == 11
            # The read knows the number of the first line from the start of the file,
            # or from the count of the lines for a window of the last lines.
            @test window(0, 10).number == 1 && window(start_of(40), 10).number == 0
            @test window(start_of(95), 10; flushed_count = 100).number == 91
            # A lead of three lines shows the line three lines below the top.
            w = window(start_of(50), 10; lead = 3)
            @test first(w.texts) == "line 47" && w.texts[4] == "error fifty"
        end

        @testset "a filter shows the lines that hold its text" begin
            w = window(0, 10; filter = "error")
            @test w.texts == ["error fifty", "error eighty"] && w.steps == [0, 30] && w.to_end == 51
            @test window(0, 10; filter = "error", flushed_count = 100).number == 50
            @test window(0, 1; filter = "error").number == 50
            w = window(start_of(60), 1; filter = "error")
            @test w.texts == ["error eighty"] && w.before == [start_of(50)] && w.before_steps == [30]
            @test !TaskModule.is_stream_window_at_end(w)
            @test isempty(window(0, 10; filter = "absent").texts)
        end

        @testset "a count of the lines, and a search round the end" begin
            count_lines(from, to; keywords...) = TaskModule.count_stream_lines(path, from, to; keywords...)
            @test count_lines(0, flushed) == 100
            @test count_lines(start_of(10), start_of(20)) == 10
            @test count_lines(0, flushed; filter = "error") == 2
            @test count_lines(start_of(51), flushed; filter = "error") == 1
            @test count_lines(0, flushed; text = "error", filter = "eighty") == 1
            find(offset, step; keywords...) = TaskModule.find_stream_match(path, flushed, offset, "error", step; keywords...)
            @test find(-1, 1) == start_of(50) && find(-1, -1) == start_of(80)
            @test find(start_of(50), 1) == start_of(80) && find(start_of(80), 1) == start_of(50)
            @test find(start_of(80), -1) == start_of(50) && find(start_of(50), -1) == start_of(80)
            @test find(start_of(10), 1) == start_of(50) && find(start_of(60), -1) == start_of(50)
            @test find(-1, 1; filter = "eighty") == start_of(80)
            @test TaskModule.find_stream_match(path, flushed, -1, "absent", 1) === nothing
        end

        @testset "a read before an offset crosses the blocks of the read" begin
            big = joinpath(folder, "big.txt")
            rows = ["row $i" for i in 1:20000]
            write(big, join(rows, "\n") * "\n")
            big_size = filesize(big)
            row_start(k) = sum((sizeof(rows[j]) + 1 for j in 1:(k - 1)); init = 0)
            w = TaskModule.read_stream_window(big, big_size, big_size, 5)
            @test w.texts == rows[19996:20000] && w.to_end == 5
            w = TaskModule.read_stream_window(big, big_size, row_start(15000), 3)
            @test w.texts == rows[15000:15002] && w.before == row_start.(14999:-1:14997)
            @test TaskModule.count_stream_lines(big, 0, big_size) == 20000
            @test TaskModule.find_stream_match(big, big_size, -1, "row 3", -1) == row_start(3999)
        end

        @testset "a long line, a carriage return, an empty file and no file" begin
            long = joinpath(folder, "long.txt")
            write(long, "a"^10000 * "\nshort\r\n")
            w = TaskModule.read_stream_window(long, filesize(long), 0, 5)
            @test w.texts[1] == "a"^TaskModule._STREAM_LINE_LIMIT * "…" && w.texts[2] == "short"
            @test w.offsets == [0, 10001]
            empty_path = joinpath(folder, "empty.txt")
            touch(empty_path)
            @test TaskModule.read_stream_window(empty_path, 0, 0, 5) === TaskModule.EMPTY_STREAM_WINDOW
            missing_file = joinpath(folder, "none.txt")
            @test TaskModule.read_stream_window(missing_file, 10, 0, 5) === TaskModule.EMPTY_STREAM_WINDOW
            @test TaskModule.count_stream_lines(missing_file, 0, 10) == 0
            @test TaskModule.find_stream_match(missing_file, 10, -1, "a", 1) === nothing
            # A file that is shorter than its flushed size, such as a file that a
            # person saved, ends each read at its end.
            short = joinpath(folder, "short.txt")
            write(short, "a\n")
            @test TaskModule.count_stream_lines(short, 0, 10; text = "b") == 0
            @test isempty(TaskModule.read_stream_window(short, 10, 0, 5; filter = "b").texts)
            @test TaskModule.find_stream_match(short, 10, -1, "b", 1) === nothing
        end

        # A search reads only the bytes that came since the last search: the counts,
        # the next match and the match before stay what it found, and the next match
        # is searched in the new bytes.
        @testset "a search of a file that grows reads the new bytes" begin
            memory = TaskModule._StreamSearchMemory()
            part = start_of(61)
            search = TaskModule._search_stream!(memory, path, part, "error", "", start_of(50))
            @test (search.count, search.place, search.next, search.previous) == (1, 1, start_of(50), start_of(50))
            search = TaskModule._search_stream!(memory, path, flushed, "error", "", start_of(50))
            @test (search.count, search.place, search.next, search.previous) == (2, 1, start_of(80), start_of(80))
            @test memory.counts[("error", "")].read_to == flushed
            search = TaskModule._search_stream!(memory, path, flushed, "error", "", start_of(80))
            @test (search.place, search.next, search.previous) == (2, start_of(50), start_of(50))
            # The filter alone counts the lines that show.
            @test TaskModule._search_stream!(memory, path, flushed, "", "line 1", -1).shown == 12
        end
    end
end

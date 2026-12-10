# The frame statistics feed — the loop records for free, the feed flushes on
# a deadline, and only while a view subscribes to a document. Its data arrives
# only with frames, so it never wakes: a wake would make frames feed
# themselves. The table summarizes the recent frames, and the plot draws them.

using ProjecturedChart.ChartModule: FrameTimeSeriesToChart
using ProjecturedKernel: EditorModule
using ProjecturedKernel.CellModule: @computation, AbstractCell, Cell
using ProjecturedKernel.DeviceModule: Device, Display, Keyboard, Mouse
using ProjecturedKernel.EditorModule: Editor, FRAME_PARTS, build_editor, drain_feeds!,
    get_frame_part_measurement_name, run_frame!
using ProjecturedKernel.EventModule: ModifierKeys, MouseDown, MouseScroll, MouseUp,
    WindowInput
using ProjecturedKernel.FeedModule: Feed, compute_wake_deadline
using ProjecturedKernel.GestureBindingModule: read_gesture
using ProjecturedKernel.GestureModule: DragEnd, DragMove, MouseClick, MouseDwell
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.IoMapModule: get_iomap_output
using ProjecturedKernel.OperationModule: CompoundOperation, DoNothingOperation,
    ReplaceReferencedValueOperation, ReplaceViewStateOperation, StartDragOperation,
    evaluate_operation, get_wrapped_operation
using ProjecturedKernel.PerformanceModule: FrameMeasurementStore,
    compute_frame_measurement_summary, get_frame_measurement_names,
    record_frame_measurements!
using ProjecturedKernel.ProjectionModule: PrinterContext, print_document, read_intent,
    with_exact_size
using ProjecturedKernel.ReferenceModule: EmptyReference
using ProjecturedKernelExample: HeadlessBackend
using ProjecturedPlatform.CollectionModule: ListNode
using ProjecturedPlatform.FrameStatisticsModule: FrameStatistics, FrameStatisticsFeed,
    FrameStatisticsRow, FrameStatisticsToWidget, FrameTimeSeries, flush_frame_statistics!,
    flush_frame_time_series!
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, GraphicsViewport
using ProjecturedPlatform.LayoutModule: Fixed
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.ProjectionAlgebraModule: RecursiveProjection
using ProjecturedPlatform.StyleModule: FixedMeasure, Point2D, is_color_equal
using ProjecturedPlatform.WidgetModule: WidgetLabel, WidgetToggle,
    make_owned_scroll_bar_drag

# The parts that the widget projection draws: the head line, the title and the
# table of the parts of a frame, the title and the table of the other
# measurements, and the title and the table of the frames, which is the last.
function _print_frame_statistics(statistics)
    p = FrameStatisticsToWidget()
    iomap = print_document(p, p, statistics, PrinterContext())
    (p, iomap, iomap.output)
end

_get_frame_statistics_head(root) = root.children[1].children[1].content
_get_frame_table(root) = root.children[end].child
# The choice beside a title, and its options.
_get_title_choice(line) = line.children[2]
_get_choice_texts(choice) = [choice.options[index] for index in 1:length(choice.options)]
_get_frame_scroll_bar(root) = _get_frame_table(root).vertical_scroll_bar
_get_row_texts(row) = [row[index].content for index in 1:length(row)]
_get_header_texts(table) = [table.column_headers[index].content for index in 1:length(table.column_headers)]

# A table with three measurements over three frames: the time and the cell reads
# of the whole frame, and a count of no part, which did not measure the first
# frame.
# The names that the frames of `editor` record, and those of them that are times:
# a table shows a row for each name, and a plot a line for each time.
function _get_recorded_names(editor)
    store = editor.frame_measurements
    names = get_frame_measurement_names(store)
    times = [name for name in names if compute_frame_measurement_summary(store, name).unit === :second]
    (; names, times)
end

function _make_frame_statistics_example()
    statistics = FrameStatistics()
    push!(statistics.rows,
          FrameStatisticsRow("frame_time", :second, 3, 0.01, 0.03, 0.02, 0.01, 0.06))
    push!(statistics.rows,
          FrameStatisticsRow("frame_cell_reads", :count, 3, 3.0, 5.0, 4.0, 1.0, 12.0))
    push!(statistics.rows,
          FrameStatisticsRow("reads", :count, 2, 120.0, 5000.0, 812.3, 900.14, 2436.7))
    statistics.frame_count = 3
    statistics.frames = [1, 2, 3]
    statistics.columns = [[0.01, 0.02, 0.03], [3.0, 4.0, 5.0], [NaN, 120.0, 5000.0]]
    statistics
end

# Every text that a canvas draws, as `(x, y, text)`. A list of elements is
# walked at most `limit` nodes each way from its head.
function _get_drawn_texts(node, ox = 0, oy = 0, found = Tuple{Int,Int,String}[]; limit = 50)
    if node isa GraphicsCanvas
        elements = node.elements
        if elements isa ListNode
            for link in (:next, :prev)
                current = link === :next ? elements : elements.prev
                seen = 0
                while current !== nothing && seen < limit
                    _get_drawn_texts(current.value, ox + Int(node.x), oy + Int(node.y), found; limit)
                    current = getproperty(current, link)
                    seen += 1
                end
            end
        else
            for element in elements
                _get_drawn_texts(element, ox + Int(node.x), oy + Int(node.y), found; limit)
            end
        end
    elseif node isa GraphicsViewport
        _get_drawn_texts(node.content, ox + Int(node.x), oy + Int(node.y), found; limit)
    elseif node isa GraphicsText
        push!(found, (ox + Int(node.x), oy + Int(node.y), string(node.text)))
    end
    found
end

# Each text that a canvas draws, as the text and its graphic, walking a list at
# most `limit` nodes each way from its head, as `_get_drawn_texts` does.
function _get_drawn_text_graphics(node, found = Dict{String,Any}(); limit = 50)
    if node isa GraphicsCanvas
        elements = node.elements
        if elements isa ListNode
            for link in (:next, :prev)
                current = link === :next ? elements : elements.prev
                seen = 0
                while current !== nothing && seen < limit
                    _get_drawn_text_graphics(current.value, found; limit)
                    current = getproperty(current, link)
                    seen += 1
                end
            end
        else
            foreach(element -> _get_drawn_text_graphics(element, found; limit), elements)
        end
    elseif node isa GraphicsViewport
        _get_drawn_text_graphics(node.content, found; limit)
    elseif node isa GraphicsText
        found[string(node.text)] = node
    end
    found
end

# A backend that takes the events that a test queues, and draws nothing.
mutable struct _FrameStatisticsBackend <: ProjecturedAll.BackendModule.Backend
    events::Vector{Any}
end
_FrameStatisticsBackend() = _FrameStatisticsBackend(Any[])
ProjecturedAll.BackendModule.initialize_backend!(::_FrameStatisticsBackend) = nothing
ProjecturedAll.BackendModule.quit_backend!(::_FrameStatisticsBackend) = nothing
ProjecturedAll.BackendModule.take_from_devices!(backend::_FrameStatisticsBackend, devices) =
    isempty(backend.events) ? nothing : popfirst!(backend.events)
ProjecturedAll.BackendModule.write_to_devices!(::_FrameStatisticsBackend, devices, output) = nothing

function test_frame_statistics_feed()
@testset "the frame statistics feed" begin
    @testset "unwatched, the feed neither flushes nor asks for a deadline" begin
        statistics = FrameStatistics()
        feed = FrameStatisticsFeed(statistics = statistics, plot = FrameTimeSeries())
        editor = Editor(statistics, FrameStatisticsToWidget(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed])
        EditorModule.record_frame_performance!(editor, 0.016)
        @test compute_wake_deadline(feed, editor) === nothing
        @test drain_feeds!(editor) == 0
        @test length(statistics.rows) == 0
    end

    @testset "a subscribed view turns the flush on, and off once flushed" begin
        statistics = FrameStatistics()
        clock = Ref(0.0)
        feed = FrameStatisticsFeed(statistics = statistics, plot = FrameTimeSeries(),
                                   now = () -> clock[])
        editor = Editor(statistics, FrameStatisticsToWidget(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed])
        # Subscribe the way a view does: read `frame_count` in a computation.
        view = Cell(@computation statistics.frame_count)
        view[]
        EditorModule.record_frame_performance!(editor, 0.016)
        @test compute_wake_deadline(feed, editor) == 0.25
        @test drain_feeds!(editor) >= 1
        @test statistics.frame_count == 1
        @test statistics.rows[1].name == "frame_time"
        @test statistics.rows[1].count == 1
        # Flushed means flushed: no deadline and no work until the next fold.
        @test compute_wake_deadline(feed, editor) === nothing
        @test drain_feeds!(editor) == 0
        # A second fold updates the row in place, once the interval has passed.
        EditorModule.record_frame_performance!(editor, 0.020)
        clock[] += 0.25
        drain_feeds!(editor)
        @test statistics.rows[1].count == 2
        @test statistics.rows[1].maximum >= 0.020
        # Keep the subscription alive across every assertion above.
        @test view[] == 2
    end

    @testset "a document flushes at most once per interval" begin
        # A flush changes the display, and the frame that the display event makes
        # must not flush again, or the frames would feed themselves.
        statistics = FrameStatistics()
        clock = Ref(10.0)
        feed = FrameStatisticsFeed(statistics = statistics, plot = FrameTimeSeries(),
                                   now = () -> clock[])
        editor = Editor(statistics, FrameStatisticsToWidget(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed])
        view = Cell(@computation statistics.frame_count)
        view[]
        EditorModule.record_frame_performance!(editor, 0.016)
        @test drain_feeds!(editor) >= 1
        EditorModule.record_frame_performance!(editor, 0.016)
        clock[] += 0.1
        # Due, but flushed less than an interval ago: nothing now, and a deadline.
        @test drain_feeds!(editor) == 0
        @test statistics.frame_count == 1
        @test compute_wake_deadline(feed, editor) == 0.25
        clock[] += 0.2
        @test drain_feeds!(editor) >= 1
        @test statistics.frame_count == 2
        @test view[] == 2
    end

    @testset "a paused table neither flushes nor asks for a deadline, and the plot goes on" begin
        statistics = FrameStatistics()
        plot = FrameTimeSeries()
        clock = Ref(0.0)
        feed = FrameStatisticsFeed(statistics = statistics, plot = plot, now = () -> clock[])
        editor = Editor(statistics, FrameStatisticsToWidget(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed])
        table_view = Cell(@computation statistics.frame_count)
        plot_view = Cell(@computation length(plot.names))
        (table_view[], plot_view[])
        EditorModule.record_frame_performance!(editor, 0.016)
        drain_feeds!(editor)
        @test statistics.frame_count == 1
        statistics.paused = true
        EditorModule.record_frame_performance!(editor, 0.020)
        clock[] += 0.25
        recorded = _get_recorded_names(editor)
        # Only the plot is due, and it flushes a line for each time.
        @test compute_wake_deadline(feed, editor) == 0.25
        @test drain_feeds!(editor) == length(recorded.times)
        @test plot.frames == [1.0, 2.0]
        @test statistics.frame_count == 1
        @test statistics.frames == [1]
        # Nothing is due now: the paused table asks for no deadline.
        @test compute_wake_deadline(feed, editor) === nothing
        # Unpaused, the table is due again at once, with no new frame.
        statistics.paused = false
        @test compute_wake_deadline(feed, editor) == 0.25
        clock[] += 0.25
        @test drain_feeds!(editor) == length(recorded.names)
        @test statistics.frame_count == 2
        @test statistics.frames == [1, 2]
        @test (table_view[], plot_view[]) == (2, length(recorded.times))
    end

    @testset "the printer shows the parts of a frame, the other measurements and the frames, newest first" begin
        statistics = _make_frame_statistics_example()
        p, iomap, root = _print_frame_statistics(statistics)
        @test _get_frame_statistics_head(root) == "3 frames"
        @test root.children[1].children[2] isa WidgetToggle
        pause = only(get_wrapped_operation(read_gesture(root.children[1].children[2],
                                                        MouseDwell(0, 0; time = 0.0))).layers)[2]
        @test pause.title == "Pause" && occursin("tables keep their rows", pause.text)
        # The parts: a row for each part that the frames measured, a column for
        # each measure, and a choice of the statistic.
        @test root.children[2].children[1].content == "Parts of a frame"
        statistic = _get_title_choice(root.children[2])
        @test _get_choice_texts(statistic) == ["mean", "minimum", "maximum", "deviation", "total"]
        @test statistic.selected == 1
        parts = root.children[3]
        @test _get_header_texts(parts) == ["part", "time (ms)", "reads"]
        @test _get_row_texts(parts.cells[1]) == ["whole frame", "20.00", "4.0"]
        # A pick of a statistic is view state, and the cells follow it.
        pick = ReplaceReferencedValueOperation(statistics, "summary_statistic", :maximum)
        answer = read_intent(p, nothing, Intent(pick), iomap).operation
        @test answer isa ReplaceViewStateOperation && get_wrapped_operation(answer) === pick
        statistics.summary_statistic = :maximum
        @test statistic.selected == 3
        @test _get_row_texts(parts.cells[1]) == ["whole frame", "30.00", "5"]
        @test root.children[3] === parts
        # The measurements of no part.
        @test root.children[4].content == "Other measurements"
        other = root.children[5]
        @test _get_header_texts(other) ==
              ["measurement", "unit", "frames", "minimum", "maximum", "mean", "deviation", "total"]
        @test _get_row_texts(other.cells[1]) ==
              ["reads", "", "2", "120", "5000", "812.3", "900.1", "2437"]
        # The frames: a column for each part of the chosen measure, the time first.
        @test root.children[6].children[1].content == "Frames, newest first"
        measure = _get_title_choice(root.children[6])
        @test _get_choice_texts(measure) == ["time", "reads", "other"]
        frames = _get_frame_table(root)
        @test _get_header_texts(frames) == ["whole frame (ms)"]
        @test frames.corner.content == "frame"
        @test _get_row_texts(frames.cells.value) == ["30.00"]
        @test frames.row_headers.value.content == "3"
        # A pick of a measure is view state, and it builds the table of the frames again.
        pick = ReplaceReferencedValueOperation(statistics, "frame_measure", :other)
        @test get_wrapped_operation(read_intent(p, nothing, Intent(pick), iomap).operation) === pick
        statistics.frame_measure = :other
        frames = _get_frame_table(root)
        @test _get_title_choice(root.children[6]).selected == 3
        @test _get_header_texts(frames) == ["reads"]
        @test _get_row_texts(frames.cells.value) == ["5000"]
        # The oldest frame did not measure the counter, and it ends the list.
        oldest = frames.cells.next.next
        @test _get_row_texts(oldest.value) == ["-"]
        @test oldest.next === nothing
        @test frames.row_headers.next.next.value.content == "1"
        # A measure that the store does not hold shows the first one.
        statistics.frame_measure = :cell_writes
        @test _get_header_texts(_get_frame_table(root)) == ["whole frame (ms)"]
    end

    @testset "with the counters, a frame shows each part of a frame in the order of the loop" begin
        store = FrameMeasurementStore()
        for frame in 1:3
            times = [get_frame_part_measurement_name(part, :time) => frame / 1e3
                     for part in FRAME_PARTS]
            counts = [get_frame_part_measurement_name(part, :cell_computes) => frame
                      for part in FRAME_PARTS]
            record_frame_measurements!(store; times = [times; :held_time => 0.0], counts)
        end
        statistics = FrameStatistics()
        flush_frame_statistics!(statistics, store)
        _, _, root = _print_frame_statistics(statistics)
        parts = root.children[3]
        @test [parts.cells[k][1].content for k in 1:length(parts.cells)] ==
              ["feed", "report", "input", "reader", "evaluate", "print", "paint", "whole frame"]
        @test _get_header_texts(parts) == ["part", "time (ms)", "computes"]
        @test root.children[4].content == "Other measurements"
        @test _get_row_texts(root.children[5].cells[1])[1] == "held_time"
        statistics.frame_measure = :cell_computes
        @test _get_header_texts(_get_frame_table(root)) ==
              ["whole frame", "feed", "report", "input", "reader", "evaluate", "print", "paint"]
    end

    @testset "a store with no part shows one summary and no choice" begin
        store = FrameMeasurementStore()
        record_frame_measurements!(store; times = [:probe_time => 0.001], counts = [:probe => 2])
        statistics = FrameStatistics()
        flush_frame_statistics!(statistics, store)
        _, _, root = _print_frame_statistics(statistics)
        @test root.children[2].content == "Summary"
        @test root.children[4] isa WidgetLabel && root.children[4].content == "Frames, newest first"
        @test _get_header_texts(_get_frame_table(root)) == ["probe_time (ms)", "probe"]
    end

    @testset "a slow frame draws in the slow color, and the others do not" begin
        statistics = _make_frame_statistics_example()
        # The median is 20 ms, so the frame of 50 ms is slow, and 20 ms is not.
        statistics.columns = [[0.01, 0.02, 0.05], [3.0, 4.0, 5.0], [NaN, 120.0, 5000.0]]
        p, _, root = _print_frame_statistics(statistics)
        frames = _get_frame_table(root)
        slow_color = p.slow_text.color
        is_slow(label) = is_color_equal(label.text_style.color, slow_color)
        newest = frames.cells.value
        @test all(is_slow(newest[index]) for index in 1:length(newest))
        @test is_slow(frames.row_headers.value)
        middle = frames.cells.next.value
        @test !any(is_slow(middle[index]) for index in 1:length(middle))
        @test !is_slow(frames.row_headers.next.value)
        @test !is_color_equal(p.row_text.color, slow_color)
        # A slow row says how slow, and a row that is not says nothing.
        note = only(get_wrapped_operation(read_gesture(newest[1], MouseDwell(0, 0; time = 0.0))).layers)[2]
        @test note.title == "Frame 3" && occursin("Slow: 50.0 ms", note.text)
        @test read_gesture(middle[1], MouseDwell(0, 0; time = 0.0)) === nothing
        # A frame at two times the median is not slow: the limit is strict.
        statistics.columns = [[0.01, 0.02, 0.04], [3.0, 4.0, 5.0], [NaN, 120.0, 5000.0]]
        @test !is_slow(frames.cells.value[1])
    end

    @testset "the scroll bar follows the top row, and a write of its value jumps there" begin
        store = FrameMeasurementStore()
        for frame in 1:1000
            record_frame_measurements!(store; times = [:frame_time => frame / 1e6])
        end
        statistics = FrameStatistics()
        flush_frame_statistics!(statistics, store)
        p, iomap, root = _print_frame_statistics(statistics)
        bar = _get_frame_scroll_bar(root)
        # With no measure, the table counts one row as shown.
        @test bar.value == 0.0
        @test bar.thumb_size == 1 / 1000
        statistics.anchor = 301
        statistics.top_row = 4
        @test bar.value == (301 + 4 - 2) / 999
        # A press in the middle of the bar is a jump to the middle of the frames.
        press = ReplaceViewStateOperation(ReplaceReferencedValueOperation(bar, "value", 0.5))
        jump = read_intent(p, nothing, Intent(press), iomap).operation
        @test jump isa CompoundOperation
        anchor, offset, top = [get_wrapped_operation(o) for o in jump.operations]
        @test all(w.document === statistics for w in (anchor, offset, top))
        @test (anchor.value, top.value) == (1 + round(Int, 0.5 * 999), 1)
        @test (offset.value.x[], offset.value.y[]) == (0, 0)
        # The same write without view state, as a drag of the thumb gives it.
        drag = read_intent(p, nothing, Intent(ReplaceReferencedValueOperation(bar, "value", 1.0)), iomap).operation
        @test get_wrapped_operation(drag.operations[1]).value == 1000
        # The statistics keep the drag of the thumb: the start of the drag names
        # them, the press is kept in their frame, and a move there is a jump.
        statistics.anchor = 1
        statistics.top_row = 1
        start = CompoundOperation(Any[
            ReplaceViewStateOperation(ReplaceReferencedValueOperation(bar, "thumb_drag",
                                                                     (along = 0, value = 0.0, travel = 100))),
            StartDragOperation(EmptyReference(), nothing)])
        kept = read_intent(p, nothing, Intent(start), iomap).operation
        @test only(o for o in kept.operations if o isa StartDragOperation).path isa EmptyReference
        press = MouseDown(:left, 5, 40, ModifierKeys(); time = 0.0)
        owned = make_owned_scroll_bar_drag(kept, bar, press)
        foreach(o -> o isa ReplaceViewStateOperation && evaluate_operation(nothing, o), owned.operations)
        @test bar.thumb_drag == (along = 40, value = 0.0, travel = 100, owned = true)
        moved = read_intent(p, nothing, Intent(DragMove(5, 90, ModifierKeys(); time = 0.0)), iomap).operation
        @test get_wrapped_operation(moved.operations[1]).value == 1 + round(Int, 0.5 * 999)
        ended = read_intent(p, nothing, Intent(DragEnd(5, 90, ModifierKeys(); time = 0.0)), iomap).operation
        foreach(o -> o isa ReplaceViewStateOperation && get_wrapped_operation(o) isa ReplaceReferencedValueOperation &&
                     evaluate_operation(nothing, o), ended.operations)
        @test bar.thumb_drag === nothing
    end

    @testset "a flush changes the numbers and keeps the parts" begin
        statistics = _make_frame_statistics_example()
        statistics.frame_measure = :other
        _, _, root = _print_frame_statistics(statistics)
        parts = root.children[3]
        other = root.children[5]
        frames = _get_frame_table(root)
        statistics.rows[1].count = 4
        statistics.rows[1].mean = 0.03
        statistics.rows[3].count = 3
        statistics.frame_count = 4
        statistics.frames = [2, 3, 4]
        statistics.columns = [[0.02, 0.03, 0.04], [4.0, 5.0, 6.0], [120.0, 5000.0, 7.0]]
        @test root.children[3] === parts
        @test root.children[5] === other
        @test _get_frame_table(root) === frames
        @test parts.cells[1][2].content == "30.00"
        @test other.cells[1][3].content == "3"
        @test _get_frame_statistics_head(root) == "4 frames"
        @test _get_row_texts(frames.cells.value) == ["7"]
        @test frames.row_headers.value.content == "4"
    end

    @testset "a flush keeps the rows of the frames that stay, and makes rows for the new frames" begin
        statistics = _make_frame_statistics_example()
        statistics.frame_measure = :other
        _, _, root = _print_frame_statistics(statistics)
        frames = _get_frame_table(root)
        # Frames 3, 2 and 1, newest first.
        rows = [frames.cells.value, frames.cells.next.value, frames.cells.next.next.value]
        headers = [frames.row_headers.value, frames.row_headers.next.value]
        statistics.rows[1].count = 3
        statistics.frame_count = 4
        statistics.frames = [2, 3, 4]
        statistics.columns = [[0.02, 0.03, 0.04], [4.0, 5.0, 6.0], [120.0, 5000.0, 7.0]]
        newest = frames.cells
        @test _get_row_texts(newest.value) == ["7"]
        # Frames 3 and 2 keep their rows and their row headers; frame 1 left.
        @test newest.next.value === rows[1]
        @test newest.next.next.value === rows[2]
        @test newest.next.next.next === nothing
        @test frames.row_headers.next.value === headers[1]
        @test frames.row_headers.next.next.value === headers[2]
        @test _get_row_texts(newest.next.next.value) == ["120"]
    end

    @testset "a flush prints only the rows of the new frames, and keeps the prints of the others" begin
        # Frame `k` takes `k / 100` ms, so the texts of frames 97 and 98, as row
        # headers and as values, appear once.
        store = FrameMeasurementStore()
        for frame in 1:100
            record_frame_measurements!(store; times = [:frame_time => frame / 1e5])
        end
        statistics = FrameStatistics()
        flush_frame_statistics!(statistics, store)
        context = with_exact_size(PrinterContext(); width = Cell(Int32(600)), height = Cell(Int32(400)))
        natural = RecursiveProjection(NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0)))
        output = print_document(natural, nothing, statistics, context).output
        before = _get_drawn_text_graphics(output; limit = 10)
        record_frame_measurements!(store; times = [:frame_time => 101 / 1e5])
        flush_frame_statistics!(statistics, store)
        after = _get_drawn_text_graphics(output; limit = 10)
        @test haskey(after, "1.01") && !haskey(before, "1.01")
        # The row headers and the cells of the frames that stay are the same graphics.
        @test after["98"] === before["98"] && after["97"] === before["97"]
        @test after["0.98"] === before["0.98"] && after["0.97"] === before["0.97"]
    end

    @testset "an empty table shows its head line and no table" begin
        _, _, root = _print_frame_statistics(FrameStatistics())
        @test _get_frame_statistics_head(root) == "0 frames"
        @test length(root.children) == 2
        @test root.children[2].content == "no frame yet"
    end

    @testset "a move of the head of the frames moves the anchor, and Pause is view state" begin
        statistics = _make_frame_statistics_example()
        p, iomap, root = _print_frame_statistics(statistics)
        frames = _get_frame_table(root)
        # The answer of a table that moves the head of its list to its second row.
        move = CompoundOperation(Any[
            ReplaceViewStateOperation(ReplaceReferencedValueOperation(frames, "cells", frames.cells.next)),
            ReplaceViewStateOperation(ReplaceReferencedValueOperation(frames, "scroll_position", Point2D(0, 4))),
            ReplaceViewStateOperation(ReplaceReferencedValueOperation(frames, "top_row", 1)),
            ReplaceViewStateOperation(ReplaceReferencedValueOperation(frames, "row_headers",
                                                                      frames.row_headers.next))])
        answer = read_intent(p, nothing, Intent(move), iomap).operation
        @test answer isa CompoundOperation
        @test length(answer.operations) == 4
        anchor = answer.operations[1]
        @test anchor isa ReplaceViewStateOperation
        @test get_wrapped_operation(anchor).document === statistics
        @test get_wrapped_operation(anchor).value == 2
        # The scroll writes the cells that the table shares with the document.
        @test get_wrapped_operation(answer.operations[2]).document === frames
        @test answer.operations[4] isa DoNothingOperation
        # The list starts again from the anchor.
        statistics.anchor = 2
        @test _get_row_texts(frames.cells.value) == ["20.00"]
        @test frames.row_headers.value.content == "2"
        @test getfield(frames, :top_row) === getfield(statistics, :top_row)
        # A press on Pause writes the document, and the undo does not record it.
        toggle = root.children[1].children[2]
        press = ReplaceReferencedValueOperation(toggle, "pressed", true)
        answer = read_intent(p, nothing, Intent(press), iomap).operation
        @test answer isa ReplaceViewStateOperation
        @test get_wrapped_operation(answer) === press
        @test getfield(toggle, :pressed) === getfield(statistics, :paused)
        # An anchor beyond the frames names the oldest frame, and a move counts
        # from that head.
        statistics.anchor = 9
        @test frames.row_headers.value.content == "1"
        move = ReplaceViewStateOperation(ReplaceReferencedValueOperation(frames, "cells", frames.cells.prev))
        @test get_wrapped_operation(read_intent(p, nothing, Intent(move), iomap).operation).value == 2
    end

    @testset "a column of the frames is as wide as its widest text, at any offered width" begin
        statistics = _make_frame_statistics_example()
        statistics.frame_measure = :other
        # The newest count, seven digits, is wider than its header, five letters.
        statistics.columns = [[0.01, 0.02, 0.03], [3.0, 4.0, 5.0], [NaN, 120.0, 5_000_000.0]]
        projection = NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0))
        # The x of each text of the table of the frames, which is under its title.
        function frame_texts(width)
            context = with_exact_size(PrinterContext(); width = Cell(Int32(width)),
                                      height = Cell(Int32(400)))
            texts = _get_drawn_texts(print_document(projection, nothing, statistics, context).output)
            top = only(t[2] for t in texts if t[3] == "Frames, newest first")
            Dict(t[3] => t[1] for t in texts if t[2] > top)
        end
        narrow, wide = frame_texts(800), frame_texts(1600)
        @test narrow == wide
        # A character is 8 wide. The column of the counts is as wide as its widest
        # value, 7 digits, which is wider than its header; the column of the time
        # of the whole frame is as wide as its header, 16 characters.
        p = FrameStatisticsToWidget(; measure = FixedMeasure(8, 12, 4, 0))
        output = print_document(p, p, statistics, PrinterContext()).output
        @test Any[column.policy for column in _get_frame_table(output).columns] == Any[Fixed(7 * 8)]
        statistics.frame_measure = :time
        @test Any[column.policy for column in _get_frame_table(output).columns] == Any[Fixed(16 * 8)]
        # A header and a value align right in their column, so both end at its
        # right edge.
        @test narrow["5000000"] + 7 * 8 == narrow["reads"] + 5 * 8
    end

    @testset "in a tab, a turn far down moves the anchor, the rows stay, and Pause pauses" begin
        store = FrameMeasurementStore()
        for frame in 1:1000
            record_frame_measurements!(store; times = [:frame_time => frame / 1e6])
        end
        statistics = FrameStatistics()
        flush_frame_statistics!(statistics, store)
        projection = NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0))
        context = with_exact_size(PrinterContext(); width = Cell(Int32(800)),
                                  height = Cell(Int32(400)))
        io = print_document(projection, nothing, statistics, context)
        # A row header is a frame number at the left edge; the summary shows its
        # numbers further right.
        y_of(frame; limit = 50) = only(t[2] for t in _get_drawn_texts(io.output; limit)
                                       if t[3] == string(frame) && t[1] < 80)
        # The table is as wide as its columns: the wheel turns over its body.
        body_x = only(t[1] for t in _get_drawn_texts(io.output) if t[3] == "whole frame (ms)") + 8
        # Each turn comes a second after the last, so no two make a fast run.
        wheel_time = Ref(0.0)
        wheel(dy) = read_intent(projection, nothing,
                                Intent(MouseScroll(0, dy, body_x, 300; time = (wheel_time[] += 1.0)),
                                       nothing), io).operation
        @test y_of(999) > y_of(1000)
        step = y_of(999) - y_of(1000)
        # A turn near the head moves the rows by one turn of the wheel.
        near = y_of(999)
        evaluate_operation(nothing, wheel(-1))
        turn = near - y_of(999)
        @test turn > 0
        @test statistics.anchor == 1
        # Three hundred rows down, a turn moves the anchor to the row at the top,
        # and every row moves by one turn as before. The turn ends one line, 16
        # pixels, past three hundred rows.
        getfield(statistics, :scroll_position)[] = Point2D(0, 300 * step + 16 - turn)
        before = y_of(696; limit = 400)       # the row 305 from the head
        evaluate_operation(nothing, wheel(-1))
        @test statistics.anchor == 301
        @test y_of(696) == before - turn
        # A press on Pause pauses the table.
        x, y, _ = only(t for t in _get_drawn_texts(io.output) if t[3] == "Pause")
        press = read_intent(projection, nothing,
                            Intent(MouseClick(:left, x + 2, y + 2, ModifierKeys(); time = 0.0), nothing), io)
        evaluate_operation(nothing, press.operation)
        @test statistics.paused
    end

    @testset "an editor draws the frames that it records, and a press on Pause holds them" begin
        statistics = FrameStatistics()
        clock = Ref(0.0)
        feed = FrameStatisticsFeed(statistics = statistics, plot = FrameTimeSeries(),
                                   now = () -> clock[])
        backend = _FrameStatisticsBackend()
        editor = build_editor(statistics, NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                              backend, devices = Device[Keyboard(), Mouse(), Display()],
                              tabs = false, feeds = Feed[feed],
                              window = (; title = "Statistics", width = 800, height = 400))
        force(value) = value isa AbstractCell ? force(value[]) : value
        window() = first(force(force(get_iomap_output(editor.iomap)).windows))
        drawn() = _get_drawn_texts(force(window().content))
        # The row headers: the texts at the left edge. The summary shows its
        # numbers further right.
        frame_numbers() = [t[3] for t in drawn() if t[1] < 80]
        # One turn of the loop of `run_editor!`: drain the feeds, run the frame,
        # and record it, so the next turn flushes it.
        function frames!(count)
            for _ in 1:count
                clock[] += 0.25
                drain_feeds!(editor)
                run_frame!(editor)
                EditorModule.record_frame_performance!(editor, 0.01)
            end
        end
        frames!(1)
        @test "no frame yet" in [t[3] for t in drawn()]
        frames!(3)
        @test statistics.frame_count == 3
        @test "3 frames" in [t[3] for t in drawn()]
        # The frame numbers are the row headers of the table of the frames.
        @test all(string(frame) in frame_numbers() for frame in 1:3)
        # A press on Pause, as the window sends it.
        x, y, _ = only(t for t in drawn() if t[3] == "Pause")
        for event in (MouseDown(:left, x + 2, y + 2, ModifierKeys(); time = 1.0),
                      MouseUp(:left, x + 2, y + 2, ModifierKeys(); time = 1.05))
            push!(backend.events, WindowInput(window().id, event))
            run_frame!(editor)
        end
        @test statistics.paused
        held = statistics.frame_count
        frames!(3)
        @test statistics.frame_count == held
        @test "$(held) frames" in [t[3] for t in drawn()]
        @test string(held) in frame_numbers()
        @test string(held + 1) ∉ frame_numbers()
    end

    @testset "a long session keeps only the readers of the frames of the store" begin
        # Each flush writes `frames`, and the write visits every reader of it, so a
        # reader of a frame that left the store would make each flush slower.
        statistics = FrameStatistics()
        clock = Ref(0.0)
        feed = FrameStatisticsFeed(statistics = statistics, plot = FrameTimeSeries(),
                                   now = () -> clock[])
        editor = build_editor(statistics, NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                              backend = _FrameStatisticsBackend(),
                              devices = Device[Keyboard(), Mouse(), Display()],
                              tabs = false, feeds = Feed[feed],
                              window = (; title = "Statistics", width = 800, height = 400))
        capacity = 20
        editor.frame_measurements = FrameMeasurementStore(; capacity)
        force(value) = value isa AbstractCell ? force(value[]) : value
        window() = first(force(force(get_iomap_output(editor.iomap)).windows))
        function count_readers()
            GC.gc(true)
            readers = getfield(getfield(statistics, :frames), :dependents)
            readers === nothing ? 0 : count(reader -> reader.value !== nothing, readers)
        end
        for _ in 1:200
            clock[] += 0.25
            drain_feeds!(editor)
            run_frame!(editor)
            _get_drawn_texts(force(window().content))
            EditorModule.record_frame_performance!(editor, 0.01)
        end
        @test statistics.frame_count == 199
        # A frame of the store has a row of 8 labels and a flag of a slow frame. The
        # walk of the output keeps the rows of a few lists, so a frame that left the
        # store a few flushes ago can still have readers.
        @test count_readers() <= 2 * 9 * capacity
    end

    @testset "the table summarizes the recent frames" begin
        store = FrameMeasurementStore(capacity = 2)
        for seconds in (0.010, 0.020, 0.030)
            record_frame_measurements!(store; times = [:frame_time => seconds])
        end
        statistics = FrameStatistics()
        flush_frame_statistics!(statistics, store)
        @test statistics.frame_count == 3
        @test statistics.rows[1].count == 2
        @test statistics.rows[1].minimum == 0.020
        _, _, root = _print_frame_statistics(statistics)
        @test _get_frame_statistics_head(root) == "3 frames, the tables cover the last 2"
    end

    @testset "the table holds the recent frames, one column for each row" begin
        store = FrameMeasurementStore(capacity = 3)
        record_frame_measurements!(store; times = [:frame_time => 0.010])
        record_frame_measurements!(store; times = [:frame_time => 0.020], counts = [:reads => 7])
        record_frame_measurements!(store; times = [:frame_time => 0.030], counts = [:reads => 9])
        statistics = FrameStatistics()
        flush_frame_statistics!(statistics, store)
        @test statistics.frames == [1, 2, 3]
        @test [statistics.rows[index].name for index in 1:length(statistics.rows)] ==
              ["frame_time", "reads"]
        @test statistics.columns[1] ≈ [0.010, 0.020, 0.030]
        # The counter starts at the second frame: the first holds no value of it.
        @test isnan(statistics.columns[2][1])
        @test statistics.columns[2][2:3] == [7.0, 9.0]
        # The ring keeps the last three frames, oldest first.
        record_frame_measurements!(store; times = [:frame_time => 0.040], counts = [:reads => 11])
        flush_frame_statistics!(statistics, store)
        @test statistics.frames == [2, 3, 4]
        @test statistics.columns[2] == [7.0, 9.0, 11.0]
    end

    @testset "the plot follows the recent frames" begin
        plot = FrameTimeSeries()
        p = FrameTimeSeriesToChart()
        chart = print_document(p, p, plot, PrinterContext()).output
        @test length(chart.series) == 0
        store = FrameMeasurementStore(capacity = 3)
        record_frame_measurements!(store; times = [:frame_time => 0.010],
                                   counts = [:reads => 5])
        record_frame_measurements!(store; times = [:frame_time => 0.020],
                                   counts = [:reads => 7])
        @test flush_frame_time_series!(plot, store) == 1
        @test length(chart.series) == 1
        series = chart.series[1]
        @test series.label == "frame_time"
        @test series.x == [1.0, 2.0]
        @test series.y ≈ [10.0, 20.0]
        # A new frame gives the line new columns, and the line stays one object.
        record_frame_measurements!(store; times = [:frame_time => 0.030],
                                   counts = [:reads => 9])
        flush_frame_time_series!(plot, store)
        @test chart.series[1] === series
        @test series.y ≈ [10.0, 20.0, 30.0]
    end

    @testset "a watched plot turns the flush on, and the table stays alone" begin
        statistics = FrameStatistics()
        plot = FrameTimeSeries()
        feed = FrameStatisticsFeed(statistics = statistics, plot = plot)
        editor = Editor(statistics, FrameStatisticsToWidget(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed])
        # Subscribe the way a plot view does: read `names` in a computation.
        view = Cell(@computation length(plot.names))
        view[]
        EditorModule.record_frame_performance!(editor, 0.016)
        recorded = _get_recorded_names(editor)
        @test compute_wake_deadline(feed, editor) == 0.25
        @test drain_feeds!(editor) == length(recorded.times)
        @test plot.names == String.(recorded.times)
        @test first(plot.names) == "frame_time"
        @test plot.frames == [1.0]
        @test isempty(statistics.rows)
        @test view[] == length(recorded.times)
    end

    @testset "a plot opened after the table flushed shows the frames at once" begin
        statistics = FrameStatistics()
        plot = FrameTimeSeries()
        feed = FrameStatisticsFeed(statistics = statistics, plot = plot)
        editor = Editor(statistics, FrameStatisticsToWidget(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed])
        table_view = Cell(@computation statistics.frame_count)
        table_view[]
        EditorModule.record_frame_performance!(editor, 0.016)
        recorded = _get_recorded_names(editor)
        @test drain_feeds!(editor) == length(recorded.names)
        # The plot opens now, and no frame comes after it: the plot keeps its own
        # count, so it is due all the same.
        plot_view = Cell(@computation length(plot.names))
        plot_view[]
        @test compute_wake_deadline(feed, editor) == 0.25
        @test drain_feeds!(editor) == length(recorded.times)
        @test plot.frames == [1.0]
        @test compute_wake_deadline(feed, editor) === nothing
        @test (table_view[], plot_view[]) == (1, length(recorded.times))
    end
end
end

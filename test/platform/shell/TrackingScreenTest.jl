# A press and a release on a button, through the loop of a real editor. The
# tracking screen of the screen package recognizes the click; the editor itself
# recognizes none, so a screen with no tracker gets no click.

using ProjecturedKernel.FaultModule: FaultPolicy

function _ts_editor(tracking::Bool)
    count = Ref(0)
    button = WidgetButton("Go"; size = Point2D(120, 40), action = (_editor) -> (count[] += 1))
    editor, backend = _ts_widget_editor(button, tracking)
    (editor, backend, count)
end

function _ts_widget_editor(widget, tracking::Bool; options...)
    scene = make_window_scene(widget, "W"; width = 400, height = 300)
    composed = make_window_scene_projection(
        make_widget_projection_example(measure = FixedMeasure(10, 18, 6, 0)))
    document, projection = make_tracking_screen(scene, composed; gesture_tracking = tracking,
                                                     drag_tracking = tracking)
    backend = HeadlessBackend()
    editor = Editor(document, projection; backend = backend,
                    devices = Device[Keyboard(), Mouse()], options...)
    run_frame!(editor)
    (editor, backend)
end

_ts_press!(editor, backend, event) =
    (push_event!(backend, WindowInput(:W, event)); run_frame!(editor))

function test_tracking_screen()
@testset "the tracking screen recognizes a click through the editor's loop" begin
    @testset "with the tracker, a press and a release in place click the button once" begin
        editor, backend, count = _ts_editor(true)
        # The state of the gesture tracker is around the state of the drag
        # tracker, and that is around the screen.
        @test editor.document isa GestureTrackingState
        @test editor.document.content isa DragTrackingState
        @test editor.document.content.content isa ScreenDocument
        @test get_wrapped_document(editor.document) === editor.document.content.content
        _ts_press!(editor, backend, MouseDown(:left, 10, 10, ModifierKeys(); time = 1.0))
        @test count[] == 0
        # The click waits for the operation of the release, and the same frame
        # reads it.
        _ts_press!(editor, backend, MouseUp(:left, 10, 10, ModifierKeys(); time = 1.1))
        @test count[] == 1
        @test isempty(editor.timers)
    end

    @testset "an action that fails runs once, and the next click runs the button under it" begin
        failed_count, good_count = Ref(0), Ref(0)
        failing = WidgetButton("Failing"; size = Point2D(120, 40),
                               action = (_editor) -> (failed_count[] += 1; error("the action fails")))
        good = WidgetButton("Good"; position = Point2D(0, 100), size = Point2D(120, 40),
                            action = (_editor) -> (good_count[] += 1; nothing))
        editor, backend = _ts_widget_editor(WidgetComposite(Any[failing, good]), true;
            fault_policy = FaultPolicy(is_console_enabled = false, is_sound_enabled = false))
        click(y, time) = for event in (MouseDown(:left, 10, y, ModifierKeys(); time),
                                       MouseUp(:left, 10, y, ModifierKeys(); time = time + 0.1))
            _ts_press!(editor, backend, event)
        end
        click(10, 1.0)
        @test (failed_count[], good_count[]) == (1, 0)
        @test isempty(editor.document.waiting)
        click(110, 3.0)
        @test (failed_count[], good_count[]) == (1, 1)
        click(110, 5.0)
        @test (failed_count[], good_count[]) == (1, 2)
        click(10, 7.0)
        @test (failed_count[], good_count[]) == (2, 2)
    end

    @testset "with no tracker, the editor recognizes no click" begin
        editor, backend, count = _ts_editor(false)
        @test editor.document isa ScreenDocument
        _ts_press!(editor, backend, MouseDown(:left, 10, 10, ModifierKeys(); time = 1.0))
        _ts_press!(editor, backend, MouseUp(:left, 10, 10, ModifierKeys(); time = 1.1))
        @test count[] == 0
    end
end

@testset "build_editor keeps the tooltip window and the context menu window inside the trackers" begin
    # The types of the documents from the root of the editor down to the screen.
    function levels(editor)
        found = Symbol[]
        document = editor.document
        while true
            push!(found, nameof(typeof(document)))
            document isa ScreenDocument && break
            hasproperty(document, :content) || break
            document = document.content
        end
        found
    end
    make(; keywords...) = build_editor(WidgetLabel("Name"),
        NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
        backend = HeadlessBackend(), devices = Device[Keyboard(), Mouse()],
        tabs = false, keywords...)
    # Only the order matters: the wrappers of the screen layer go around it.
    order = [:GestureTrackingState, :DragTrackingState, :ContextMenuWindowState,
             :TooltipWindowState, :ScreenDocument]
    found = levels(make())
    @test filter(in(order), found) == order
    @test !(:TooltipWindowState in levels(make(; tooltip = false)))
    @test :ContextMenuWindowState in levels(make(; tooltip = false))
    @test !(:ContextMenuWindowState in levels(make(; context_menu = false)))
    @test :TooltipWindowState in levels(make(; context_menu = false))
end
end # test_tracking_screen

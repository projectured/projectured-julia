# The draft of an assistant takes a press anywhere on its field: a press on its
# text places the caret there, and a press on the field beside the text places the
# caret at the end of what is written.

function _draft_press_editor(document, projection)
    backend = HeadlessBackend()
    scene = make_window_scene(document, "W"; width = 1200, height = 800)
    editor = Editor(scene, make_window_scene_projection(projection);
                    backend, devices = Device[Keyboard(), Mouse()])
    run_frame!(editor)
    (editor, backend)
end

# The assistant alone, its transcript and its draft each through its chain of
# widgets to graphics.
function _make_draft_press_projection(; measure = FontFileMeasure())
    widget_graphics = WidgetToGraphics(; measure)
    rows = RecursiveProjection(TypeDispatchingProjection(vcat(widget_graphics.dispatch,
        Pair{Type,Any}[make_conversation_draft_row(; measure), make_conversation_row(; measure)])))
    ChainingProjection(RecursiveProjection(AssistantToWidgetSplitPane()), rows)
end

function _press_draft!(editor, backend, event)
    push_event!(backend, WindowInput(:W, event))
    run_frame!(editor)
end

# Every text that the window drew, with its place.
function _collect_draft_texts(node, ox = 0, oy = 0, found = Tuple{Int,Int,String}[])
    node isa Cell && return _collect_draft_texts(node[], ox, oy, found)
    if node isa GraphicsCanvas
        for element in node.elements
            _collect_draft_texts(element, ox + Int(node.x), oy + Int(node.y), found)
        end
    elseif node isa GraphicsViewport
        _collect_draft_texts(node.content, ox + Int(node.x), oy + Int(node.y), found)
    elseif node isa GraphicsText
        push!(found, (ox + Int(node.x), oy + Int(node.y), node.text))
    end
    found
end

# The count of the rectangles with a size that the window drew over the point
# `(x, y)`.
function _count_drawn_rects(node, x, y, ox = 0, oy = 0)
    node isa Cell && return _count_drawn_rects(node[], x, y, ox, oy)
    if node isa GraphicsCanvas
        return sum((_count_drawn_rects(element, x, y, ox + Int(node.x), oy + Int(node.y))
                    for element in node.elements); init = 0)
    elseif node isa GraphicsViewport
        return _count_drawn_rects(node.content, x, y, ox + Int(node.x), oy + Int(node.y))
    elseif node isa GraphicsRect
        (left, top) = (ox + Int(node.x), oy + Int(node.y))
        return Int(left <= x < left + Int(node.w) && top <= y < top + Int(node.h))
    end
    0
end

"""
    test_draft_press()

A press on the text of the draft of an assistant places the caret where it was
aimed, and a press on the field of the draft beside its text places the caret at
the end of what is written.
"""
function test_draft_press()
    @testset "a press on the draft of an assistant" begin
        a = Assistant(; llm = FakeLlm("ok"))
        (editor, backend) = _draft_press_editor(a, _make_draft_press_projection())
        press(event) = _press_draft!(editor, backend, event)
        none = ModifierKeys()
        texts() = _collect_draft_texts(last(rendered_output(backend)).windows[1].content)
        function caret()
            steps = get_reference_steps(strip_reference_types(editor.document.selection))
            (last(steps).start, last(steps).stop)
        end
        drawn = texts()
        (x, y, _) = drawn[findfirst(t -> occursin("type here", t[3]), drawn)]
        press(MouseClick(:left, x + 30, y + 8, none; time = 0.0))
        foreach(c -> press(KeyPress(c; time = 0.0)), "hello")
        press(KeyDown(:left, none; time = 0.0))
        press(KeyDown(:left, none; time = 0.0))
        @test caret() == (3, 3)

        # A press on the field, far to the right of the text.
        drawn = texts()
        (x, y, _) = drawn[findfirst(t -> t[3] == "hello", drawn)]
        press(MouseClick(:left, x + 400, y + 8, none; time = 0.0))
        @test a.draft.parts[end].content.value == "hello"
        @test caret() == (5, 5)
    end
end

"""
    test_control_bar_light()

A control of the row under the composer of an assistant lights while the pointer
is on it, and the light goes off when the pointer leaves it.
"""
function test_control_bar_light()
    @testset "a control of the row under the composer lights under the pointer" begin
        a = Assistant(; llm = FakeLlm("ok"))
        (editor, backend) = _draft_press_editor(a, _make_draft_press_projection())
        content() = last(rendered_output(backend)).windows[1].content
        clock = Ref(0.0)
        move(x, y) = _press_draft!(editor, backend, MouseMove(x, y; time = (clock[] += 1.0)))
        drawn = _collect_draft_texts(content())
        (label_x, label_y, _) = drawn[findfirst(t -> t[3] == "Wakes left:", drawn)]
        # The glyphs of the stop and the camera button are on the line of the label,
        # to its left; each button also draws its empty label. The camera is the
        # nearer one.
        icons = filter(t -> t[1] < label_x && abs(t[2] - label_y) < 12 && !isempty(t[3]), drawn)
        @test length(icons) == 2
        (x, y, _) = icons[argmax([t[1] for t in icons])]
        (x, y) = (x + 4, y + 6)
        at_rest = _count_drawn_rects(content(), x, y)
        move(x, y)
        @test _count_drawn_rects(content(), x, y) == at_rest + 1
        # Onto the transcript: the light goes off.
        move(x, 40)
        @test _count_drawn_rects(content(), x, y) == at_rest
    end
end

"""
    test_assistant_round_trip()

The reference maps of an assistant, in its split pane and in its card, of its
conversation, of each turn and of its draft agree, also for a whole one: a whole turn is
the whole card that shows it.
"""
function test_assistant_round_trip()
    @testset "the reference maps of an assistant agree" begin
        a = Assistant(; llm = FakeLlm("ok"))
        push!(a.conversation.turns, ConversationTurn(:user, [ConversationPart("hi")]))
        push!(a.conversation.turns, ConversationTurn(:assistant, [ConversationPart("there")]))
        iomaps = ProjecturedPlatformTest._collect_iomaps(print_document(_make_draft_press_projection(), a))
        for projection_type in (AssistantToWidgetSplitPane, ConversationConversationToWidgetComposite,
                                ConversationTurnToWidgetComposite, ConversationComposerToWidget)
            found = filter(iomap -> iomap.projection isa projection_type, iomaps)
            @test !isempty(found)
            @test all(iomap -> map_reference_forward(iomap.projection, iomap, EmptyReference()) isa EmptyReference, found)
        end
        test_reference_round_trip("an assistant with two turns", a, _make_draft_press_projection())
        card = print_document(AssistantToWidgetCard(), a)
        @test map_reference_forward(card.projection, card, EmptyReference()) isa EmptyReference
        test_reference_round_trip("an assistant in a card", a, AssistantToWidgetCard())
    end
end

# A menu that a button opens under itself, and that the keys of a list drive.

using ProjecturedKernel.EventModule: KeyPress, MouseScroll
using ProjecturedKernel.GestureBindingModule: GestureBinding
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.OperationModule: CompoundOperation, ReplaceViewStateOperation
using ProjecturedKernel.ProjectionModule: ProjectionReferenceStep
using ProjecturedKernel.SelectionModule: set_selection!
using ProjecturedPlatform: WidgetModule
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsRect, GraphicsText,
    find_reference_box
using ProjecturedPlatform.LayoutModule: GridLayoutToGraphicsCanvas, LayoutToGraphics,
    VerticalLayout
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.TextModule: TextBlock, TextToGraphics
using ProjecturedPlatform.WidgetModule: EditMenuPartOperation, OpenContextMenuOperation,
    WidgetChoice, WidgetChoiceList, WidgetChoiceListToWidget, WidgetMenu, WidgetMenuItem,
    WidgetSeparator, WidgetToGraphics, WidgetToolbarItem, make_menu_button_binding

# The choices of a long list, each made when it is read, with the count of the
# reads, so a test sees how many rows a list builds.
struct _MenuKeysCountedChoices <: AbstractVector{WidgetChoice}
    count::Int
    reads::Base.RefValue{Int}
end
Base.size(choices::_MenuKeysCountedChoices) = (choices.count,)
Base.getindex(choices::_MenuKeysCountedChoices, index::Int) =
    (choices.reads[] += 1; WidgetChoice("row $index"))

# Each rectangle that `canvas` draws, at any depth.
function _menu_keys_rects(canvas, found = Any[])
    for element in canvas.elements
        element isa GraphicsRect && push!(found, element)
        element isa GraphicsCanvas && _menu_keys_rects(element, found)
    end
    found
end

# Each text that `canvas` draws, at any depth, with its left edge in the frame of
# `canvas`.
function _menu_keys_texts(canvas, ox = 0, found = Tuple{String,Int}[])
    x = ox + Int(canvas.x)
    for element in canvas.elements
        element isa GraphicsText && push!(found, (String(element.text), x + Int(element.x)))
        element isa GraphicsCanvas && _menu_keys_texts(element, x, found)
    end
    found
end

# The top left corner of the first text `text` that `canvas` draws, at any depth,
# in the frame of `canvas`, or `nothing`.
function _menu_keys_text_point(canvas, text, ox = 0, oy = 0)
    x, y = ox + Int(canvas.x), oy + Int(canvas.y)
    for element in canvas.elements
        element isa GraphicsText && String(element.text) == text && return (x + Int(element.x), y + Int(element.y))
        if element isa GraphicsCanvas
            found = _menu_keys_text_point(element, text, x, y)
            found === nothing || return found
        end
    end
    nothing
end

function test_widget_menu_keys()
@testset "a menu that the keys drive" begin
    measure = FixedMeasure(8, 12, 4, 0)
    projection = RecursiveProjection(TypeDispatchingProjection(
        WidgetToGraphics(; measure).dispatch))
    key(name) = KeyDown(name, ModifierKeys(); time = 0.0)
    make_menu() = WidgetMenu(Any[WidgetMenuItem("Accept"; operation = DoNothingOperation()),
                                 WidgetMenuItem("Reject"; enabled = false),
                                 WidgetSeparator(),
                                 WidgetMenuItem("Delete"; operation = DoNothingOperation(), keys = Any["Delete"])])

    @testset "Down, Up, Home and End light the enabled items, and Return chooses" begin
        menu = make_menu()
        lit(operation) = operation isa ReplaceViewStateOperation ? operation.operation.value : nothing
        iomap = print_document(projection, nothing, menu, PrinterContext())
        @test lit(read_intent(projection, nothing, Intent(key(:down)), iomap).operation) == 1
        menu.highlighted = 1
        # The disabled item and the separator are passed over.
        @test lit(read_intent(projection, nothing, Intent(key(:down)), iomap).operation) == 4
        @test lit(read_intent(projection, nothing, Intent(key(:up)), iomap).operation) == 1
        @test lit(read_intent(projection, nothing, Intent(key(:end)), iomap).operation) == 4
        @test lit(read_intent(projection, nothing, Intent(key(:home)), iomap).operation) == 1
        chosen = read_intent(projection, nothing, Intent(key(:return)), iomap).operation
        @test chosen isa CompoundOperation
        @test chosen.operations[1] isa EditMenuPartOperation
        @test chosen.operations[1].description == "Accept"
        # A key with a modifier is not a key of the list.
        @test read_intent(projection, nothing, Intent(KeyDown(:down, ModifierKeys(ctrl = true); time = 0.0)), iomap).operation === nothing
    end

    @testset "the lit item draws the selection band, and a menu with none draws no band" begin
        band = WidgetModule._make_selected_row_color(nothing)
        unlit = make_menu()
        plain = _menu_keys_rects(print_document(projection, nothing, unlit, PrinterContext()).output)
        lit = make_menu()
        lit.highlighted = 4
        rects = _menu_keys_rects(print_document(projection, nothing, lit, PrinterContext()).output)
        @test length(rects) == length(plain) + 1
        @test count(rect -> rect.color == band, rects) == 1
        @test count(rect -> rect.color == band, plain) == 0
    end

    @testset "an item draws its keys at its right edge" begin
        texts = _menu_keys_texts(print_document(projection, nothing, make_menu(), PrinterContext()).output)
        keys = [text for text in texts if text[1] == "Delete"]
        @test length(keys) == 2
        @test keys[2][2] > keys[1][2] + 8 * length("Delete")
    end

    @testset "a list that a person types into narrows its rows, and Return chooses" begin
        names = ["Chart", "Sequence chart", "Code"]
        list = WidgetChoiceList(; prompt = "Add",
                                find = query -> WidgetChoice[WidgetChoice(name; note = "a kind")
                                                             for name in names
                                                             if occursin(lowercase(query), lowercase(name))],
                                choose = value -> ReplaceReferencedValueOperation(nothing, EmptyReference(), value))
        # The typed text is a text of the text domain: the list holds the caret in
        # it, and a key reaches it through the field that draws it.
        set_selection!(list, Reference(FieldReferenceStep("query"), RangeReferenceStep(0, 0)))
        list_projection = RecursiveProjection(TypeDispatchingProjection(vcat(
            Pair{Type,Any}[WidgetChoiceList => ChainingProjection(WidgetChoiceListToWidget(), GridLayoutToGraphicsCanvas())],
            LayoutToGraphics().dispatch, WidgetToGraphics(; measure).dispatch,
            Pair{Type,Any}[TextBlock => TextToGraphics(measure = measure)])))
        read(gesture) = read_intent(list_projection, nothing, Intent(gesture), print_document(list_projection, list)).operation
        press!(gesture) = evaluate_operation((document = list,), read(gesture))
        press!(KeyPress('c'; time = 0.0))
        @test list.query == "c"
        press!(KeyPress('h'; time = 0.0))
        @test [choice.label for choice in list.find(list.query)] == ["Chart", "Sequence chart"]
        press!(key(:down))
        @test list.row == 2
        press!(key(:backspace))
        @test list.query == "c" && list.row == 1
        # The caret moves in the typed text, and Ctrl+Backspace removes a word.
        press!(key(:left))
        press!(KeyPress('o'; time = 0.0))
        @test list.query == "oc"
        press!(KeyDown(:backspace, ModifierKeys(ctrl = true); time = 0.0))
        @test list.query == "c"
        # A list that edits a part leaves a key of the text to that part.
        edited = WidgetChoiceList(; find = query -> WidgetChoice[], edit = query -> DoNothingOperation())
        @test read_intent(list_projection, nothing, Intent(KeyPress('a'; time = 0.0)), print_document(list_projection, edited)).operation === nothing
        returned = read(KeyPress('\n'; time = 0.0))
        @test returned isa CompoundOperation
        @test returned.operations[1] isa EditMenuPartOperation
        @test returned.operations[1].description == "Chart"
        @test returned.operations[1].operation.value == "Chart"
        # A key with Ctrl goes on to the window under the list.
        @test read(KeyDown(:down, ModifierKeys(ctrl = true); time = 0.0)) === nothing
    end

    @testset "the prompt of the list takes the caret by the step of the list, and a row keeps its click" begin
        list = WidgetChoiceList(; prompt = "Add", find = query -> WidgetChoice[WidgetChoice("Chart")],
                                choose = value -> ReplaceReferencedValueOperation(nothing, EmptyReference(), value))
        list_projection = RecursiveProjection(TypeDispatchingProjection(vcat(
            Pair{Type,Any}[WidgetChoiceList => ChainingProjection(WidgetChoiceListToWidget(), GridLayoutToGraphicsCanvas())],
            LayoutToGraphics().dispatch, WidgetToGraphics(; measure).dispatch,
            Pair{Type,Any}[TextBlock => TextToGraphics(measure = measure)])))
        iomap = print_document(list_projection, list)
        alt = ModifierKeys(alt = true)
        # An Alt+click after the first character of the prompt puts the caret there.
        x, y = _menu_keys_text_point(iomap.output, "Add: ")
        caret = read_intent(list_projection, nothing, Intent(MouseClick(:left, x + 8 + 1, y + 2, alt; time = 0.0)), iomap).operation
        @test caret isa ReplaceSelectionOperation
        step = get_reference_head(strip_reference_types(caret.path))
        @test step isa ProjectionReferenceStep && step.projection isa WidgetChoiceListToWidget
        @test last(get_reference_steps(step.output_path)) == RangeReferenceStep(1, 1)
        # The caret maps forward to the place that the list drew.
        box = find_reference_box(iomap.output, map_reference_forward(list_projection, iomap, caret.path); measure)
        @test box !== nothing && (Int(box.x), Int(box.y)) == (x + 8, y)
        # A row is an item of a menu, which takes no caret: an Alt+click on it gives
        # nothing, and a plain click chooses it.
        x, y = _menu_keys_text_point(iomap.output, "Chart")
        @test read_intent(list_projection, nothing, Intent(MouseClick(:left, x + 8 + 1, y + 2, alt; time = 0.0)), iomap).operation === nothing
        chosen = read_intent(list_projection, nothing, Intent(MouseClick(:left, x + 8 + 1, y + 2, ModifierKeys(); time = 0.0)), iomap).operation
        @test chosen isa CompoundOperation && chosen.operations[1] isa EditMenuPartOperation
        @test chosen.operations[1].description == "Chart"
        # The typed text as a whole is the text of its field as a whole, both ways.
        own = WidgetChoiceListToWidget()
        own_iomap = print_document(own, nothing, list, PrinterContext())
        field = Reference(WidgetModule._CHOICE_QUERY_FIELD_STEPS..., FieldReferenceStep("content"))
        @test map_reference_backward(own, own_iomap, field) == Reference(FieldReferenceStep("query"))
        @test map_reference_forward(own, own_iomap, Reference(FieldReferenceStep("query"))) == field
    end

    @testset "each widget of a choice list takes its paths from the widget that holds it, after the rows change" begin
        list = WidgetChoiceList(; prompt = "Add", footer = "2 kinds",
                                find = query -> WidgetChoice[WidgetChoice(name) for name in ["Chart", "Code"]
                                                             if occursin(lowercase(query), lowercase(name))],
                                choose = value -> ReplaceReferencedValueOperation(nothing, EmptyReference(), value))
        set_selection!(list, Reference(FieldReferenceStep("query"), RangeReferenceStep(0, 0)))
        own = WidgetChoiceListToWidget()
        output = print_document(own, nothing, list, PrinterContext()).output
        @test isempty(collect_unwired_output_documents(output))
        for query in ("c", "ch", "zzz")
            list.query = query
            @test isempty(collect_unwired_output_documents(output))
        end
    end

    @testset "a long list builds only the rows that it shows, and they follow the row" begin
        reads = Ref(0)
        choices = _MenuKeysCountedChoices(10_000, reads)
        list = WidgetChoiceList(; shown_rows = 12, find = query -> choices, choose = value -> nothing)
        query_line = WidgetModule._make_choice_query_line(list)
        column = VerticalLayout(Any[])
        shown() = [item.action.label for item in WidgetModule._make_choice_widgets(list, query_line, nothing, column)[2].elements]
        # The index of the lit row among the rows that show, and its icon.
        lit() = WidgetModule._make_choice_widgets(list, query_line, nothing, column)[2].highlighted
        lit_icon() = WidgetModule._make_choice_widgets(list, query_line, nothing, column)[2].elements[lit()].action.icon
        @test shown() == ["row $index" for index in 1:12]
        # The lazy list builds the rows that show, and the link after the last one.
        @test reads[] <= 13
        @test lit() == 1
        # The row that Return chooses keeps the icon of its choice.
        @test lit_icon() === nothing
        choice_projection = WidgetChoiceListToWidget()
        iomap = print_document(choice_projection, nothing, list, PrinterContext())
        read(gesture) = read_intent(choice_projection, nothing, Intent(gesture), iomap).operation
        for _ in 1:12
            evaluate_operation(nothing, read(key(:down)))
        end
        @test (list.row, list.top) == (13, 2)
        @test first(shown()) == "row 2" && last(shown()) == "row 13"
        @test lit() == 12
        evaluate_operation(nothing, read(key(:page_down)))
        @test (list.row, list.top) == (25, 14)
        evaluate_operation(nothing, read(key(:up)))
        @test (list.row, list.top) == (24, 14)
        @test lit() == 11
        # A turn of the wheel scrolls the rows that show, and keeps the row; a
        # positive turn scrolls up.
        evaluate_operation(nothing, read(MouseScroll(0, 1, 5, 5, ModifierKeys(), 0.0)))
        @test (list.row, list.top) == (24, 11)
        # The row is below the rows that show, so no row lights.
        @test lit() == 0
        evaluate_operation(nothing, read(MouseScroll(0, -10, 5, 5, ModifierKeys(), 0.0)))
        @test list.top == 41
        # The top stops at the last rows of the list.
        list.top = 20_000
        @test last(shown()) == "row 10000"
        # A typed text narrows the list to its first row, at the top.
        evaluate_operation(nothing, WidgetModule._type_choice_list(list, "r"))
        @test (list.row, list.top) == (1, 1)
    end

    @testset "a button opens its menu under itself" begin
        menu = make_menu()
        button = WidgetToolbarItem("More"; icon = :ellipsis,
                                   gestures = GestureBinding[make_menu_button_binding(_ -> menu)])
        iomap = print_document(projection, nothing, button, PrinterContext())
        answer = read_intent(projection, nothing, Intent(MouseClick(:left, 2, 2, 1, ModifierKeys(); time = 0.0)), iomap).operation
        @test answer isa ReplaceViewStateOperation
        opened = answer.operation
        @test opened isa OpenContextMenuOperation
        @test opened.point === nothing
        @test opened.layers[1][2] === menu
    end
end
end

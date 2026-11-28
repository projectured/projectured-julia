# The widget containers read their children by the one reader of a container
# (`read_placed_children`): a pointer gesture goes to the child at its point, and a
# key to the child that the selection names. Each event that a container keeps is a
# rule of that container. These checks hold the events that reach a child through a
# container that kept them before, and one event that a container keeps by its rule.

# The renderer of the widgets, and a read of one change.
_container_events_projection() = RecursiveProjection(TypeDispatchingProjection(
    WidgetToGraphics(; measure = FixedMeasure(10, 18, 6, 0)).dispatch))

_read_container_event(projection, iomap, gesture) =
    read_intent(projection, nothing, Intent(gesture), iomap).operation

# The path `field[i]` in a container, or `field` with no index.
_container_child_path(field, i = nothing) =
    i === nothing ? ConcreteReference(FieldReferenceStep(field), EmptyReference()) :
    ConcreteReference(FieldReferenceStep(field), ConcreteReference(RangeReferenceStep(i - 1, i), EmptyReference()))

# The (x, y) of the text `target` that a canvas draws, through its nested canvases.
function _container_text_place(canvas, target)
    value(v) = Int(v isa AbstractCell ? v[] : v)
    for element in canvas.elements
        element = element isa AbstractCell ? element[] : element
        if element isa GraphicsText
            string(element.text) == target && return (value(element.x), value(element.y))
        elseif element isa GraphicsCanvas
            inner = _container_text_place(element, target)
            inner === nothing || return (inner[1] + value(element.x), inner[2] + value(element.y))
        end
    end
    nothing
end

function test_container_events()
    @testset "the events that a container gives to its children" begin
        projection = _container_events_projection()
        context() = with_exact_size(PrinterContext(); width = Cell(Int32(800)), height = Cell(Int32(600)))

        @testset "a key reaches the selected part of the content of a dialog" begin
            fired = Ref(0)
            dialog = WidgetDialog("Confirm", WidgetButton("Go"; action = _ -> (fired[] += 1)), Any[])
            iomap = print_document(projection, nothing, dialog, context())
            getfield(dialog, :selection)[] = _container_child_path("content")
            @test _read_container_event(projection, iomap, KeyPress(' '; time = 0.0)) isa InvokeActionOperation
        end

        @testset "a click reaches the content of a title pane" begin
            pane = WidgetTitlePane("Title", WidgetButton("Go"; action = _ -> nothing))
            iomap = print_document(projection, nothing, pane, context())
            (x, y) = _container_text_place(iomap.output, "Go")
            @test _read_container_event(projection, iomap, MouseClick(:left, x + 2, y + 2, ModifierKeys(); time = 0.0)) isa Operation
        end

        @testset "a key reaches the selected item of a toolbar" begin
            toolbar = WidgetToolbar(Any[WidgetButton("Go"; action = _ -> nothing)])
            iomap = print_document(projection, nothing, toolbar, context())
            getfield(toolbar, :selection)[] = _container_child_path("elements", 1)
            @test _read_container_event(projection, iomap, KeyPress(' '; time = 0.0)) isa InvokeActionOperation
        end

        # A menu item takes the focus, so the menu keeps the press as its rule: a
        # press on an item leaves the focus where it is.
        @testset "a press on a menu item leaves the focus where it is" begin
            menu = WidgetMenu(Any[WidgetMenuItem("Documents"), WidgetMenuItem("About")])
            iomap = print_document(projection, nothing, menu, context())
            (x, y) = _container_text_place(iomap.output, "About")
            answer = _read_container_event(projection, iomap, MouseDown(:left, x + 2, y + 2, ModifierKeys(); time = 0.0))
            @test !(answer isa ReplaceSelectionOperation)
        end
    end
end

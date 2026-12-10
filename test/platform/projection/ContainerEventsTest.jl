# The widget containers read their children by the one reader of a container
# (`read_placed_children`): a pointer gesture goes to the child at its point, and a
# key to the child that the selection names. Each event that a container keeps is a
# rule of that container. These checks hold the events that reach a child through a
# container that kept them before, and one event that a container keeps by its rule.

using ProjecturedKernel.EventModule: KeyPress, MouseDown
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.OperationModule: CompoundOperation, Operation
using ProjecturedKernel.ProjectionModule: with_exact_size
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText
using ProjecturedPlatform.ScreenModule: CloseWindowOperation
using ProjecturedPlatform.StyleModule: FixedMeasure, Point2D
using ProjecturedPlatform.WidgetModule: InvokeActionOperation, WidgetButton,
    WidgetComposite, WidgetDialog, WidgetLabel, WidgetMenu, WidgetMenuItem, WidgetTitlePane,
    WidgetToGraphics, WidgetToolbar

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

        # The answer of a button of a dialog closes the window, to a key as to a click.
        @testset "a key on the selected button of a dialog runs it and closes the window" begin
            dialog = WidgetDialog("Confirm", WidgetLabel("Proceed?"), Any[WidgetButton("OK"; action = _ -> nothing)])
            iomap = print_document(projection, nothing, dialog, context())
            getfield(dialog, :selection)[] = _container_child_path("buttons", 1)
            answer = _read_container_event(projection, iomap, KeyPress(' '; time = 0.0))
            @test answer isa CompoundOperation && any(o -> o isa CloseWindowOperation, answer.operations)
        end

        # A dialog draws its content above its buttons, and Tab walks them so.
        @testset "Tab goes from the content of a dialog to its first button" begin
            dialog = WidgetDialog("Name", WidgetButton("Inside"; action = _ -> nothing),
                                  Any[WidgetButton("Cancel"; action = _ -> nothing), WidgetButton("OK"; action = _ -> nothing)])
            iomap = print_document(projection, nothing, dialog, context())
            getfield(dialog, :selection)[] = _container_child_path("content")
            answer = _read_container_event(projection, iomap, KeyPress('\t'; time = 0.0))
            @test answer isa ReplaceSelectionOperation
            path = strip_reference_types(answer.path)
            @test path.head == FieldReferenceStep("buttons") && path.tail.head == RangeReferenceStep(0, 1)
        end

        # A composite draws only its widgets, layouts and constraints, and its slot
        # `i` is its `i`-th drawn element.
        @testset "Tab in a composite moves past an element that it does not draw" begin
            composite = WidgetComposite(Any["not drawn", WidgetButton("A"; size = Point2D(60, 20)),
                                            WidgetButton("B"; size = Point2D(60, 20))])
            iomap = print_document(projection, nothing, composite, context())
            getfield(composite, :selection)[] = _container_child_path("elements", 2)
            answer = _read_container_event(projection, iomap, KeyPress('\t'; time = 0.0))
            @test answer isa ReplaceSelectionOperation
            @test strip_reference_types(answer.path).tail.head == RangeReferenceStep(2, 3)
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

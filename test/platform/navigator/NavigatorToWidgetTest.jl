# The view of a navigator: the grid of the bar and the page, the maps between a
# path in the content and a path in the grid, and an editor that a person drives
# with the keys and the buttons of the navigator. The content is the shelf of
# `NavigatorVisitsTest.jl`.

import ProjecturedKernelExample: HeadlessBackend, rendered_output, push_event!
import ProjecturedKernel.EditorModule: build_editor, run_frame!
import ProjecturedKernel.DeviceModule: Device, Keyboard, Mouse, Display

using ProjecturedKernel.EditorModule: drain_operations!
using ProjecturedKernel.EventModule: KeyPress, find_typed_character
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.ProjectionModule: PrinterContext, ProjectionReferenceStep,
    make_introduced_reference
using ProjecturedKernel.SelectionModule: get_selection
using ProjecturedPlatform.DomainModule: AcquireDocumentOperation, follow_content_selection!,
    is_following_content_selection
using ProjecturedPlatform.FileFormatModule: make_file_tab
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, GraphicsViewport
using ProjecturedPlatform.LayoutModule: GridLayout
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.NavigatorModule: Navigator, NavigatorViewSlot, ReferenceInsertion,
    find_navigator_selected_address, get_navigator_address_steps, get_navigator_page,
    make_navigator_open_operation, make_navigator_projection
using ProjecturedPlatform.SerializationModule: FileDocument
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.UndoModule: UndoBuffer
using ProjecturedPlatform.WidgetModule: WidgetIcon, WidgetLabel

_nav_natural() = NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0))

# An editor whose document is `document`, after its first frame.
# The event that a key gives its meaning by: the KeyPress of the character it
# types, or its KeyDown.
function _nav_widget_key_event(key, modifiers)
    character = find_typed_character(key)
    character === nothing ? KeyDown(key, modifiers; time = 0.0) :
                            KeyPress(character, modifiers; time = 0.0)
end

function _nav_editor(document; tabs = false, keywords...)
    backend = HeadlessBackend()
    editor = build_editor(document, _nav_natural(); backend,
                          devices = Device[Keyboard(), Mouse(), Display()],
                          window = false, tabs, appearance = false, settings = false,
                          keywords...)
    run_frame!(editor)
    (editor, backend)
end

# Each text of a canvas, at its place, also inside the viewport of a pane.
function _nav_drawn(canvas, ox = 0, oy = 0, found = Tuple{String,Int,Int}[])
    x = ox + Int(canvas.x)
    y = oy + Int(canvas.y)
    for element in canvas.elements
        element = element isa Cell ? element[] : element
        # A list yields its nodes, and a node holds its graphic.
        element isa ListNode && (element = element.value)
        if element isa GraphicsText
            push!(found, (String(element.text), x + Int(element.x), y + Int(element.y)))
        elseif element isa GraphicsCanvas
            _nav_drawn(element, x, y, found)
        elseif element isa GraphicsViewport
            _nav_drawn(element.content, x + Int(element.x) + round(Int, element.transform.e),
                       y + Int(element.y) + round(Int, element.transform.f), found)
        end
    end
    found
end

# The frame of an editor with a window is the screen, whose first window holds the page.
_nav_texts(backend) = (frame = last(rendered_output(backend));
                       _nav_drawn(hasproperty(frame, :windows) ? frame.windows[1].content : frame))
_nav_has_text(backend, text) = any(entry -> occursin(text, entry[1]), _nav_texts(backend))

# Whether the frame draws `texts` one after the other, as the items of an address.
function _nav_has_texts(backend, texts...)
    drawn = first.(_nav_texts(backend))
    any(start -> drawn[start:(start + length(texts) - 1)] == collect(texts),
        1:(length(drawn) - length(texts) + 1))
end

# How many times the frame draws `text`.
_nav_count(backend, text) = count(entry -> entry[1] == text, _nav_texts(backend))

# The glyphs of the icons of the buttons of the bar.
const _NAV_BACK = string(Char(0xe048))
const _NAV_PARENT = string(Char(0xe04a))
const _NAV_NEXT = string(Char(0xe06d))

_nav_press!(editor, backend, events...) =
    (foreach(event -> push_event!(backend, event), events); run_frame!(editor))

_nav_key(key) = _nav_widget_key_event(key, ModifierKeys(ctrl = true))

# A click on the first text `text` that the frame draws.
function _nav_click(backend, text)
    index = findfirst(entry -> entry[1] == text, _nav_texts(backend))
    index === nothing && return nothing
    (_, x, y) = _nav_texts(backend)[index]
    MouseClick(:left, x + 2, y + 2, 1, ModifierKeys(); time = 0.0)
end

function test_navigator_to_widget()
@testset "NavigatorToWidget" begin

    @testset "a JSON file as the page of a navigator keeps its caret in the view of the page, and a key edits it" begin
        root = mktempdir()
        path = joinpath(root, "data.json")
        write(path, "{\"name\": \"abc\"}")
        navigator = Navigator(make_file_tab(path))
        editor, backend = _nav_editor(navigator)
        frame!() = (drain_operations!(editor); run_frame!(editor))
        # The editor holds the navigator, so the navigator makes the view of its page.
        evaluate_operation(editor, AcquireDocumentOperation(navigator))
        frame!()
        @test navigator.page_view !== nothing && !is_following_content_selection(navigator.page_view.view)
        texts = filter(entry -> occursin("abc", entry[1]), _nav_texts(backend))
        @test !isempty(texts)
        (_, x, y) = first(texts)
        _nav_press!(editor, backend, MouseClick(:left, x + 2, y + 2, 1, ModifierKeys(); time = 1.0))
        frame!()
        selected() = string(strip_reference_types(get_selection(editor.document)))
        # The page shows the file through its views, so the caret is in the view of the page.
        @test occursin(r"\.page_view\.view\.content(\.content)?\.entries\[1\]\.value\.value\{0\}$", selected())
        # The same place through the content of the navigator.
        through_content = string(find_content_path(editor.document, get_selection(editor.document)))
        @test occursin(r"\.content\.content(\.content)?\.entries\[1\]\.value\.value\{0\}$", through_content)
        @test !occursin("page_view", through_content)
        # The address of the part that holds the caret is an address in the content.
        address = find_navigator_selected_address(navigator)
        @test address isa ConcreteReference && evaluate_reference(navigator.content, address) isa Document
        # A key at the caret edits the file, and the caret goes on by one character.
        _nav_press!(editor, backend, KeyPress('x'; time = 2.0))
        frame!()
        @test _nav_has_text(backend, "xabc")
        @test occursin(r"\.page_view\.view\..*\.value\.value\{1\}$", selected())
        # A visit to the part that holds the caret shows the page of the part. Back
        # shows the file again, with the caret where it was, in the view of the page.
        before = selected()
        evaluate_operation(editor, make_navigator_open_operation(navigator, address))
        frame!()
        @test !(get_navigator_page(navigator) isa FileDocument)
        @test !occursin("page_view", selected())
        _nav_press!(editor, backend, _nav_click(backend, _NAV_BACK))
        frame!()
        @test get_navigator_page(navigator) === navigator.content
        @test selected() == before
    end

    @testset "the grid holds the bar and the page" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf, @reference(shelf, books[2]))
        iomap = print_document(make_navigator_projection(), nothing, navigator, PrinterContext())
        output = iomap.output
        @test output isa GridLayout
        @test output.children[2].children[1] === shelf.books[2]
        # The page follows the address, and the IO map stays.
        navigator.address = @reference(shelf, books[1].chapters[2])
        @test output.children[2].children[1] === shelf.books[1].chapters[2]
    end

    @testset "the maps put the address before a path in the page" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf, @reference(shelf, books[1]))
        p = make_navigator_projection()
        iomap = print_document(p, nothing, navigator, PrinterContext())
        forward(path) = map_reference_forward(p, iomap, path)
        backward(path) = map_reference_backward(p, iomap, path)
        @test _nav_is(forward(@reference(navigator, content.books[1].chapters[2].title)),
                      @reference(iomap.output, children[2].children[1].chapters[2].title))
        @test _nav_is(forward(@reference(navigator, content.books[1])),
                      @reference(iomap.output, children[2].children[1]))
        # A path outside the page has no image.
        @test forward(@reference(navigator, content.books[2].title)) === nothing
        @test forward(@reference(navigator, content)) === nothing
        @test forward(EmptyReference()) isa EmptyReference
        # A container that splices the image into its own path, as a tab does,
        # needs a type on every node.
        @test is_fully_typed_reference(forward(@reference(navigator, content.books[1].chapters[2].title)))
        @test is_fully_typed_reference(forward(strip_reference_types(@reference(navigator, content.books[1].title))))
        @test is_fully_typed_reference(forward(EmptyReference()))
        @test _nav_is(backward(@reference(iomap.output, children[2].children[1].chapters[2].title)),
                      @reference(navigator, content.books[1].chapters[2].title))
        @test _nav_is(backward(@reference(iomap.output, children[2].children[1])),
                      @reference(navigator, content.books[1]))
        # A path into the bar names nothing; the grid itself is the navigator.
        @test backward(@reference(iomap.output, children[1].children[1])) === nothing
        @test backward(EmptyReference()) isa EmptyReference
        for path in (@reference(navigator, content.books[1].title), @reference(navigator, content.books[1].chapters[1]))
            @test _nav_is(backward(forward(path)), path)
        end
        # The maps follow the address.
        navigator.address = @reference(shelf, books[2])
        @test _nav_is(backward(@reference(iomap.output, children[2].children[1].title)),
                      @reference(navigator, content.books[2].title))
    end

    @testset "a view of the page draws in its place, and the maps go through the field that holds the page" begin
        runs = NavigatorTestRuns("R", nothing)
        shelf = NavigatorTestShelf("Shelf", _nav_vector([NavigatorTestBook("A", _nav_vector([runs]), nothing)]), nothing)
        navigator = Navigator(shelf, @reference(shelf, books[1].chapters[1]))
        view = follow_content_selection!(NavigatorTestRunsView(runs))
        navigator.page_view = NavigatorViewSlot(view)
        p = make_navigator_projection()
        iomap = print_document(p, nothing, navigator, PrinterContext())
        forward(path) = map_reference_forward(p, iomap, path)
        backward(path) = map_reference_backward(p, iomap, path)
        @test iomap.output.children[2].children[1] === view
        page_title = @reference(navigator, content.books[1].chapters[1].title)
        @test _nav_is(forward(page_title), @reference(iomap.output, children[2].children[1].page.title))
        @test is_fully_typed_reference(forward(page_title))
        @test _nav_is(backward(forward(page_title)), page_title)
        # The view itself is the page; a field that only the view keeps names nothing.
        @test _nav_is(backward(@reference(iomap.output, children[2].children[1])),
                      @reference(navigator, content.books[1].chapters[1]))
        @test backward(@reference(iomap.output, children[2].children[1].anchor)) === nothing
        # A part that the view introduced, such as a link, keeps its path after the
        # page, with no field.
        introduced = make_introduced_reference(IdentityProjection(), view, EmptyReference())
        drawn = concat_references(@reference(iomap.output, children[2].children[1]), introduced)
        found = backward(drawn)
        page_steps = get_reference_steps(strip_reference_types(@reference(navigator, content.books[1].chapters[1])))
        steps = get_reference_steps(strip_reference_types(found))
        @test steps[1:length(page_steps)] == page_steps && steps[length(page_steps) + 1] isa ProjectionReferenceStep
        again = get_reference_steps(strip_reference_types(forward(found)))
        @test again[5] isa ProjectionReferenceStep
        # A page with no view of its own draws as itself again.
        navigator.address = @reference(shelf, books[1])
        @test iomap.output.children[2].children[1] === shelf.books[1]
        @test _nav_is(forward(@reference(navigator, content.books[1].title)),
                      @reference(iomap.output, children[2].children[1].title))
    end

    @testset "an editor: keys, buttons and the address" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf)
        editor, backend = _nav_editor(navigator)
        root_iomap = editor.iomap
        @test _nav_has_text(backend, _NAV_BACK)
        @test _nav_has_text(backend, _NAV_PARENT)
        @test _nav_has_texts(backend, "Shelf")
        @test _nav_count(backend, "Shelf") == 2

        # Ctrl+Return opens the selected part.
        evaluate_operation(editor, ReplaceSelectionOperation(@reference(navigator, content.books[2].title)))
        _nav_press!(editor, backend, _nav_key(:return))
        @test _nav_is(navigator.address, @reference(shelf, books[2]))
        # The page area shows the book, and no longer the shelf: "Shelf" stays in
        # the address only, and "B" stands in the address and in the page.
        @test _nav_count(backend, "Shelf") == 1
        @test _nav_count(backend, "B") == 2
        @test _nav_has_texts(backend, "Shelf", _NAV_CHOICES, "B")

        # Ctrl+Up opens the parent, with the book selected.
        _nav_press!(editor, backend, _nav_key(:up))
        @test navigator.address isa EmptyReference
        @test _nav_is(navigator.selection, @reference(navigator, content.books[2]))

        # Ctrl+[ and Ctrl+] go back and forward.
        _nav_press!(editor, backend, _nav_key(:left_bracket))
        @test _nav_is(navigator.address, @reference(shelf, books[2]))
        _nav_press!(editor, backend, _nav_key(:right_bracket))
        @test navigator.address isa EmptyReference

        # A press on the Back button goes back.
        click = _nav_click(backend, _NAV_BACK)
        @test click !== nothing
        _nav_press!(editor, backend, click)
        @test _nav_is(navigator.address, @reference(shelf, books[2]))
        @test _nav_has_texts(backend, "Shelf", _NAV_CHOICES, "B")

        # A press on an item of the address opens its page, with the page that
        # the person leaves selected.
        click = _nav_click(backend, "Shelf")
        @test click !== nothing
        _nav_press!(editor, backend, click)
        @test navigator.address isa EmptyReference
        @test _nav_is(navigator.selection, @reference(navigator, content.books[2]))
        @test !_nav_has_texts(backend, "Shelf", _NAV_CHOICES, "B")

        # The side buttons of the mouse go back and forward, wherever the pointer is.
        side(button) = MouseClick(button, 200, 200, 1, ModifierKeys(); time = 0.0)
        _nav_press!(editor, backend, side(:back))
        @test _nav_is(navigator.address, @reference(shelf, books[2]))
        _nav_press!(editor, backend, side(:forward))
        @test navigator.address isa EmptyReference

        # No visit printed the navigator again.
        @test editor.iomap === root_iomap
    end

    @testset "Ctrl+Shift+Page Down and Up, and the Next button, open the next and the previous item" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf, @reference(shelf, books[1]))
        editor, backend = _nav_editor(navigator)
        evaluate_operation(editor, ReplaceSelectionOperation(@reference(navigator, content.books[1].title)))
        page(key) = KeyDown(key, ModifierKeys(ctrl = true, shift = true); time = 0.0)
        _nav_press!(editor, backend, page(:page_down))
        @test _nav_is(navigator.address, @reference(shelf, books[2]))
        _nav_press!(editor, backend, page(:page_up))
        @test _nav_is(navigator.address, @reference(shelf, books[1]))
        click = _nav_click(backend, _NAV_NEXT)
        @test click !== nothing
        _nav_press!(editor, backend, click)
        @test _nav_is(navigator.address, @reference(shelf, books[2]))
    end

    @testset "the address shows names, a path, or a path with types" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf, @reference(shelf, books[2]))
        editor, backend = _nav_editor(navigator; undo = true)
        buffer = editor.document
        @test _nav_has_texts(backend, "Shelf", _NAV_CHOICES, "B")
        # The control shows the current view, and a press shows the next.
        _nav_press!(editor, backend, _nav_click(backend, "Names"))
        @test navigator.address_draft.view === :path
        @test _nav_has_texts(backend, ".books[2]")
        _nav_press!(editor, backend, _nav_click(backend, "Path"))
        @test navigator.address_draft.view === :types
        @test any(entry -> occursin("::NavigatorTestShelf.books", entry[1]), _nav_texts(backend))
        _nav_press!(editor, backend, _nav_click(backend, "Types"))
        @test navigator.address_draft.view === :titles
        # A switch of the view is no edit.
        @test length(buffer.undo_entries) == 0
    end

    @testset "a visit gives an edited address copy back to the address" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf)
        draft = navigator.address_draft
        draft.edited = true
        push!(draft.steps, ReferenceInsertion("bo", nothing))
        @test get_navigator_address_steps(navigator)[1] isa ReferenceInsertion
        _nav_apply!(_NavHolder(navigator), make_navigator_open_operation(navigator, @reference(shelf, books[2])))
        @test !draft.edited && isempty(draft.steps)
        @test _nav_steps(Reference(get_navigator_address_steps(navigator)...)) ==
              _nav_steps(@reference(shelf, books[2]))
    end

    @testset "the types view marks the part of an address that an edit cut" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf, @reference(shelf, books[2].chapters[1]))
        navigator.address_draft.view = :types
        shelf.books[2].chapters = _nav_vector(NavigatorTestChapter[])
        iomap = print_document(make_navigator_projection(), nothing, navigator, PrinterContext())
        (address, mark, cut) = iomap.output.children[1].children[8:10]
        @test address isa WidgetLabel
        @test occursin("::NavigatorTestBook.chapters", address.content)
        @test mark isa WidgetIcon && mark.name === :x && mark.role === :error
        @test cut isa WidgetLabel && cut.content == "[1]"
    end

    @testset "undo records no visit in an editor" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf)
        editor, backend = _nav_editor(navigator; undo = true)
        buffer = editor.document
        @test buffer isa UndoBuffer
        evaluate_operation(editor, ReplaceSelectionOperation(@reference(buffer, content.content.books[1].title)))
        _nav_press!(editor, backend, _nav_key(:return))
        @test _nav_is(navigator.address, @reference(shelf, books[1]))
        _nav_press!(editor, backend, _nav_key(:left_bracket))
        @test navigator.address isa EmptyReference
        @test length(buffer.undo_entries) == 0
    end
end
end

"""
    test_navigator()

The navigator: its visits, the choices of its address, the edit of its address, its view, the open of a page, its gestures, and its
save, its duplicate and its tab.
"""
function test_navigator()
    test_navigator_visits()
    test_navigator_choices()
    test_navigator_to_widget()
    test_open_page_operation()
    test_navigator_gestures()
    test_navigator_document()
    test_navigator_address()
end

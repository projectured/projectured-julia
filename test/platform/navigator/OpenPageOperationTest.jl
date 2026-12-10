# The open of a page: the operation that a link answers, the navigator that takes
# it from its page, and the tab that opens for one that no navigator takes. The
# content is the shelf of `NavigatorVisitsTest.jl`, and the editor is the one of
# `NavigatorToWidgetTest.jl`.

using ProjecturedKernel.DeviceModule: Device, Display, Keyboard, Mouse
using ProjecturedKernel.EditorModule: build_editor, drain_operations!,
    read_rooted_operation, run_frame!
using ProjecturedKernel.GestureBindingModule: GestureBinding, make_command_operation
using ProjecturedKernel.GestureModule: MouseClick, MouseClickPattern
using ProjecturedKernel.OperationModule: is_self_contained_operation, retarget_operation
using ProjecturedKernel.SelectionModule: get_selection
using ProjecturedKernelExample: HeadlessBackend
using ProjecturedPlatform.LayoutModule: VerticalLayout
using ProjecturedPlatform.LinkModule: OpenUrlOperation, Url, decode_url_text,
    find_url_document
using ProjecturedPlatform.NavigatorModule: Navigator, OpenPartAsPageCommand,
    find_navigator_address, find_navigator_parent_address, find_navigator_selected_address,
    find_navigator_target, get_navigator_page, make_navigator_back_operation,
    make_navigator_open_operation
using ProjecturedPlatform.PaneModule: get_pane_tab_title_string
using ProjecturedPlatform.SerializationModule: FileDiskState, FileDocument, TextFile
using ProjecturedPlatform.SettingsModule: make_settings
using ProjecturedPlatform.UndoModule: UndoBuffer
using ProjecturedPlatform.WidgetModule: OpenFileOperation, OpenPageOperation, WidgetButton

# A page with a link above the shelf: a press on "Open B" opens the second book,
# and Ctrl+press opens it in a new tab. The link names the book from the root of
# the page, which carries it.
function _nav_make_linked_page(shelf)
    page = Ref{Any}(nothing)
    path = Reference(FieldReferenceStep("children"), ElementReferenceStep(2),
                     FieldReferenceStep("books"), ElementReferenceStep(2))
    open(place) = (_, _, _) -> OpenPageOperation(page[], path, place)
    link = WidgetButton("Open B"; gestures = GestureBinding[
        GestureBinding(MouseClickPattern(:left; modifiers = Symbol[]), open(:here);
                       description = "Open", domain = "test"),
        GestureBinding(MouseClickPattern(:left; modifiers = [:ctrl]), open(:new_tab);
                       description = "Open in a new tab", domain = "test")])
    page[] = VerticalLayout(Any[link, shelf])
    page[]
end

_nav_ctrl_click(click) = MouseClick(click.button, click.x, click.y, 1, ModifierKeys(ctrl = true); time = 0.0)

# A content of two parts, a home page and the shelf, whose domain resolves the
# target `#title` of a link to the book of that title, and the name of a file in
# `folder` to the path of that file.
@document struct NavigatorTestSite
    home::Any
    shelf::Any
    folder::String = ""
end

function ProjecturedPlatform.NavigatorModule.find_navigator_target(site::NavigatorTestSite, target::AbstractString)
    file = joinpath(site.folder, target)
    !isempty(site.folder) && isfile(file) && return file
    startswith(target, "#") || return nothing
    index = findfirst(book -> book.title == target[2:end], collect(site.shelf.books))
    index === nothing ? nothing :
        Reference(FieldReferenceStep("shelf"), FieldReferenceStep("books"), RangeReferenceStep(index - 1, index))
end

# The site knows where its books are, so a link that names a book opens it on the
# shelf of the site, with the shelf as its parent.
function ProjecturedPlatform.NavigatorModule.find_navigator_address(site::NavigatorTestSite, document)
    index = findfirst(book -> book === document, collect(site.shelf.books))
    index === nothing ? nothing :
        Reference(FieldReferenceStep("shelf"), FieldReferenceStep("books"), RangeReferenceStep(index - 1, index))
end

_nav_make_site(shelf; folder = "") = NavigatorTestSite(_nav_make_linked_page(_nav_make_shelf()), shelf, folder, nothing)

# A scheme that the test reads, as a package reads the documents of its scheme:
# `test-book:///<title>` names a new book of that title, with no chapter.
ProjecturedPlatform.LinkModule.find_url_document(::Val{Symbol("test-book")}, url::Url) =
    NavigatorTestBook(decode_url_text(url.path[2:end]), _nav_vector(NavigatorTestChapter[]), nothing)

# The glyph of the icon of Open in a tab.
const _NAV_OPEN_TAB = string(Char(0xe0b9))

# Whether the strip of tabs, the texts above the bar of the first navigator, draws
# `text`.
function _nav_strip_has_text(backend, text)
    drawn = _nav_texts(backend)
    bar = minimum(entry -> entry[3], filter(entry -> entry[1] == _NAV_BACK, drawn))
    any(entry -> entry[1] == text && entry[3] < bar, drawn)
end

# A file of the test domain around a document, as a file tab holds one.
@document struct NavigatorTestFile <: FileDocument
    filename::String
    content::Any
    disk::FileDiskState = FileDiskState()
end

# A content of a tab that holds a navigator in a field, as an explorer holds the
# navigator beside its tree.
@document struct NavigatorTestFrame
    navigator::Any
end

_nav_link(target; place = :here) = OpenPageOperation(nothing, EmptyReference(), place; target)

_nav_tabs(editor) = editor.document.root.tabs

function test_open_page_operation()
@testset "OpenPageOperation" begin

    @testset "the path form goes up as a path, the other form as it is" begin
        shelf = _nav_make_shelf()
        steps = (FieldReferenceStep("content"),)
        path = OpenPageOperation(nothing, Reference(FieldReferenceStep("books"), ElementReferenceStep(2)))
        @test path.place === :here
        @test !is_self_contained_operation(path)
        rerooted = reroot_operation(path, steps)
        @test rerooted isa OpenPageOperation && rerooted.place === :here
        @test _nav_is(rerooted.reference,
                      Reference(FieldReferenceStep("content"), FieldReferenceStep("books"), ElementReferenceStep(2)))
        own = OpenPageOperation(shelf, @reference(shelf, books[2]), :new_tab)
        @test is_self_contained_operation(own)
        @test reroot_operation(own, steps) === own
    end

    @testset "an object on the address, or elsewhere" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf, @reference(shelf, books[1]))
        holder = _NavHolder(navigator)
        # A document on the address: the page is a path from the content.
        _nav_apply!(holder, make_navigator_open_operation(navigator, shelf.books[1],
                                                          @reference(shelf.books[1], chapters[2])))
        @test navigator.content === shelf
        @test _nav_is(navigator.address, @reference(shelf, books[1].chapters[2]))
        # Any other document becomes the content of the visit, and Back returns.
        other = NavigatorTestChapter("Elsewhere", nothing)
        _nav_apply!(holder, make_navigator_open_operation(navigator, other, EmptyReference()))
        @test navigator.content === other
        @test navigator.address isa EmptyReference
        @test find_navigator_parent_address(navigator) === nothing
        _nav_apply!(holder, make_navigator_back_operation(navigator))
        @test navigator.content === shelf
        @test _nav_is(navigator.address, @reference(shelf, books[1].chapters[2]))
        # A path that reaches no node opens nothing.
        @test make_navigator_open_operation(navigator, other, @reference(shelf, books[9])) === nothing
    end

    # An open that a part answers at its own place, as a verb of the assistant
    # does: the route ends at the shelf, which the layout of the page holds.
    @testset "a navigator takes an open from its page" begin
        shelf = _nav_make_shelf()
        page = _nav_make_linked_page(shelf)
        navigator = Navigator(page)
        editor, backend = _nav_editor(navigator)
        answer = read_rooted_operation(editor, @reference(navigator, content.children[2]),
                                       OpenPageOperation(nothing, EmptyReference()))
        @test !(answer isa OpenPageOperation)
        before = navigator.selection
        evaluate_operation(editor, answer)
        run_frame!(editor)
        @test get_navigator_page(navigator) === shelf
        # The open shows the page and moves no selection.
        @test navigator.selection == before
        @test _nav_has_texts(backend, "VerticalLayout", _NAV_CHOICES, "Shelf")
    end

    @testset "a press on a link opens its page, and Ctrl+press a new tab" begin
        shelf = _nav_make_shelf()
        page = _nav_make_linked_page(shelf)
        navigator = Navigator(page)
        editor, backend = _nav_editor(navigator; tabs = true)
        click = _nav_click(backend, "Open B")
        @test click !== nothing
        _nav_press!(editor, backend, _nav_ctrl_click(click))
        drain_operations!(editor)
        run_frame!(editor)
        tabs = _nav_tabs(editor)
        @test length(tabs) == 2
        opened = tabs[2].content
        @test opened isa Navigator
        @test opened.content === page
        @test get_navigator_page(opened) === shelf.books[2]
        @test navigator.address isa EmptyReference

        # The new tab took the focus. The press of the link in the first tab opens
        # the book there.
        evaluate_operation(editor, ReplaceSelectionOperation(@reference(editor.document, root.tabs[1])))
        run_frame!(editor)
        click = _nav_click(backend, "Open B")
        @test click !== nothing
        before = string(strip_reference_types(get_selection(editor.document)))
        _nav_press!(editor, backend, click)
        @test get_navigator_page(navigator) === shelf.books[2]
        @test length(_nav_tabs(editor)) == 2
        # The open shows the book and moves no selection.
        @test string(strip_reference_types(get_selection(editor.document))) == before
    end

    @testset "an open that no navigator takes opens a navigator tab" begin
        shelf = _nav_make_shelf()
        page = _nav_make_linked_page(shelf)
        editor, backend = _nav_editor(page; tabs = true)
        answer = read_rooted_operation(editor, @reference(editor.document, root.tabs[1].content.children[2]),
                                       OpenPageOperation(nothing, EmptyReference()))
        @test answer isa OpenPageOperation
        evaluate_operation(editor, answer)
        drain_operations!(editor)
        run_frame!(editor)
        tabs = _nav_tabs(editor)
        @test length(tabs) == 2
        opened = tabs[2].content
        @test opened isa Navigator
        # The content is the document of the tab, so Parent reaches the page.
        @test opened.content === page
        @test get_navigator_page(opened) === shelf
        @test _nav_is(find_navigator_parent_address(opened), EmptyReference())
        @test _nav_has_texts(backend, "VerticalLayout", _NAV_CHOICES, "Shelf")
    end

    @testset "a link to a target: the domain of the content resolves it" begin
        @test find_navigator_target(_nav_make_shelf(), "#B") === nothing
        @test _nav_link("#B").target == "#B"
        @test retarget_operation(_nav_link("#B"), Reference(FieldReferenceStep("home"))).target == "#B"
        @test describe_operation(_nav_link("#B")) == "Follow the link to #B"
        shelf = _nav_make_shelf()
        site = _nav_make_site(shelf)
        navigator = Navigator(site, @reference(site, home))
        editor, backend = _nav_editor(navigator)
        place = @reference(navigator, content.home.children[2])
        evaluate_operation(editor, read_rooted_operation(editor, place, _nav_link("#B")))
        run_frame!(editor)
        @test get_navigator_page(navigator) === shelf.books[2]
        @test length(navigator.back) == 1
        # A target that names nothing here is answered, and opens nothing.
        _nav_apply!(_NavHolder(navigator), make_navigator_back_operation(navigator))
        answer = read_rooted_operation(editor, place, _nav_link("https://example.org"))
        @test answer !== nothing
        evaluate_operation(editor, answer)
        @test get_navigator_page(navigator) === site.home
    end

    @testset "a link to a target in a new tab, and with no navigator" begin
        shelf = _nav_make_shelf()
        site = _nav_make_site(shelf)
        navigator = Navigator(site, @reference(site, home))
        editor, backend = _nav_editor(navigator; tabs = true)
        place = @reference(editor.document, root.tabs[1].content.content.home.children[2])
        evaluate_operation(editor, read_rooted_operation(editor, place, _nav_link("#A"; place = :new_tab)))
        drain_operations!(editor)
        run_frame!(editor)
        tabs = _nav_tabs(editor)
        @test length(tabs) == 2
        @test tabs[2].content.content === site
        @test get_navigator_page(tabs[2].content) === shelf.books[1]
        @test get_navigator_page(navigator) === site.home
        # With no navigator, the editor resolves the target against the document of
        # the tab that holds the link.
        shelf = _nav_make_shelf()
        site = _nav_make_site(shelf)
        editor, backend = _nav_editor(site; tabs = true)
        link = OpenPageOperation(nothing, @reference(editor.document, root.tabs[1].content.home); target = "#B")
        evaluate_operation(editor, link)
        drain_operations!(editor)
        run_frame!(editor)
        tabs = _nav_tabs(editor)
        @test length(tabs) == 2
        @test tabs[2].content.content === site
        @test get_navigator_page(tabs[2].content) === shelf.books[2]
    end

    @testset "a link to an address whose document a package reads opens the document as a page" begin
        @test find_url_document(Url("TEST-BOOK:///Z")).title == "Z"
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf)
        editor, backend = _nav_editor(navigator; tabs = true)
        place = @reference(editor.document, root.tabs[1].content.content)
        # With Ctrl, the link opens the document in a new tab.
        before = length(_nav_tabs(editor))
        evaluate_operation(editor, read_rooted_operation(editor, place, _nav_link("test-book:///Y"; place = :new_tab)))
        drain_operations!(editor)
        run_frame!(editor)
        @test length(_nav_tabs(editor)) == before + 1
        @test get_navigator_page(last(_nav_tabs(editor)).content).title == "Y"
        # An open of the address itself, as a link of a widget answers, opens a new tab.
        evaluate_operation(editor, OpenUrlOperation(Url("test-book:///X")))
        drain_operations!(editor)
        run_frame!(editor)
        @test length(_nav_tabs(editor)) == before + 2
        @test get_navigator_page(last(_nav_tabs(editor)).content).title == "X"
        # The link visits the document, and the visit before it is the way back.
        evaluate_operation(editor, read_rooted_operation(editor, place, _nav_link("test-book:///Z")))
        run_frame!(editor)
        page = get_navigator_page(navigator)
        @test page isa NavigatorTestBook && page.title == "Z"
        @test length(navigator.back) == 1
        # Any other scheme still opens in the program of the system.
        @test_logs (:warn, "No program of the system opened the address.") match_mode = :any evaluate_operation(
            editor, OpenUrlOperation(Url("other-scheme:///X")))
    end

    @testset "a new tab of a document opens over the content of the navigator that holds it" begin
        shelf = _nav_make_shelf()
        site = _nav_make_site(shelf)
        navigator = Navigator(site, @reference(site, home))
        editor, backend = _nav_editor(navigator; tabs = true)
        book = shelf.books[2]
        evaluate_operation(editor, OpenPageOperation(book, @reference(book, chapters[1]), :new_tab))
        drain_operations!(editor)
        run_frame!(editor)
        tabs = _nav_tabs(editor)
        @test length(tabs) == 2
        # The content of the new tab is the site, so the page has its parent there.
        @test tabs[2].content.content === site
        @test get_navigator_page(tabs[2].content) === book.chapters[1]
        @test evaluate_reference(site, find_navigator_parent_address(tabs[2].content)) === book
        @test get_navigator_page(navigator) === site.home
        # A navigator that the content of a tab holds in a field holds the document
        # too, as the navigator of an explorer beside its tree does.
        shelf = _nav_make_shelf()
        site = _nav_make_site(shelf)
        frame = NavigatorTestFrame(Navigator(site, @reference(site, home)))
        editor, backend = _nav_editor(frame; tabs = true)
        evaluate_operation(editor, OpenPageOperation(shelf.books[1], EmptyReference(), :new_tab))
        drain_operations!(editor)
        run_frame!(editor)
        tabs = _nav_tabs(editor)
        @test length(tabs) == 2 && tabs[2].content.content === site
        @test get_navigator_page(tabs[2].content) === shelf.books[1]
        # A document that no navigator of the window holds is the content of its tab.
        other = NavigatorTestChapter("Elsewhere", nothing)
        evaluate_operation(editor, OpenPageOperation(other, EmptyReference(), :new_tab))
        drain_operations!(editor)
        run_frame!(editor)
        @test _nav_tabs(editor)[3].content.content === other
    end

    @testset "a target that names a file opens it with a navigator, in a history" begin
        folder = mktempdir()
        path = joinpath(folder, "notes.txt")
        write(path, "hello")
        site = _nav_make_site(_nav_make_shelf(); folder)
        navigator = Navigator(site, @reference(site, home))
        editor, backend = _nav_editor(navigator)
        answer = read_rooted_operation(editor, @reference(navigator, content.home.children[2]), _nav_link("notes.txt"))
        @test answer isa OpenFileOperation && answer.path == path
        @test answer.file_wrap(PrimitiveString("x")) isa Navigator
        # The navigator holds the file, and the editor puts a history inside the file,
        # around its content, so it records the edits of the file; an editor with no
        # settings gives the history of the default settings.
        for settings in (make_settings(), false)
            editor = build_editor(_nav_make_shelf(), _nav_natural(); backend = HeadlessBackend(),
                                  devices = Device[Keyboard(), Mouse(), Display()], window = false, tabs = true,
                                  appearance = false, settings)
            run_frame!(editor)
            evaluate_operation(editor, answer)
            drain_operations!(editor)
            run_frame!(editor)
            found = only(search_documents(editor.document, node -> node isa Navigator && node.content isa TextFile))
            @test found.content.filename == path
            @test found.content.content isa UndoBuffer
            @test isempty(search_documents(editor.document, node -> node isa UndoBuffer && node.content === found))
        end
    end

    @testset "a navigator that an open makes from a file tab keeps the file as its content" begin
        shelf = _nav_make_shelf()
        file = NavigatorTestFile("shelf.txt", shelf)
        editor, backend = _nav_editor(file; tabs = true)
        open = OpenPageOperation(nothing, @reference(editor.document, root.tabs[1].content.content.books[2]))
        evaluate_operation(editor, open)
        drain_operations!(editor)
        run_frame!(editor)
        opened = _nav_tabs(editor)[2].content
        @test opened.content === file
        @test get_navigator_page(opened) === shelf.books[2]
    end

    @testset "Open in a tab opens the page in a new tab, whose name follows its page" begin
        shelf = _nav_make_shelf()
        navigator = Navigator(shelf, @reference(shelf, books[2]))
        editor, backend = _nav_editor(navigator; tabs = true)
        @test _nav_count(backend, _NAV_OPEN_TAB) == 1
        click = _nav_click(backend, _NAV_OPEN_TAB)
        @test click !== nothing
        _nav_press!(editor, backend, click)
        drain_operations!(editor)
        run_frame!(editor)
        tabs = _nav_tabs(editor)
        @test length(tabs) == 2
        opened = tabs[2].content
        @test opened isa Navigator && opened !== navigator
        @test opened.content === shelf
        @test get_navigator_page(opened) === shelf.books[2]
        @test isempty(opened.back)
        @test get_navigator_page(navigator) === shelf.books[2]
        # The new tab is called by its page, and its name follows a visit.
        @test get_pane_tab_title_string(tabs[2]) == "B"
        @test _nav_strip_has_text(backend, "B")
        _nav_apply!(_NavHolder(opened), make_navigator_open_operation(opened, @reference(shelf, books[1])))
        run_frame!(editor)
        @test get_pane_tab_title_string(tabs[2]) == "A"
        @test _nav_strip_has_text(backend, "A")
    end

    @testset "a link to a document that the content holds opens at its place" begin
        shelf = _nav_make_shelf()
        site = _nav_make_site(shelf)
        navigator = Navigator(site, @reference(site, home))
        _nav_apply!(_NavHolder(navigator), make_navigator_open_operation(navigator, shelf.books[2], EmptyReference()))
        @test navigator.content === site
        @test get_navigator_page(navigator) === shelf.books[2]
        @test evaluate_reference(site, find_navigator_parent_address(navigator)) === shelf
        @test find_navigator_address(shelf, shelf.books[1]) === nothing
    end

    @testset "Ctrl+Return opens a part where the content holds it" begin
        # The home page shows the shelf of the site, so the site holds a book of the
        # home page on its shelf.
        shelf = _nav_make_shelf()
        site = NavigatorTestSite(_nav_make_linked_page(shelf), shelf, "", nothing)
        navigator = Navigator(site, @reference(site, home))
        holder = _NavHolder(navigator)
        _nav_apply!(holder, ReplaceSelectionOperation(@reference(navigator, content.home.children[2].books[2])))
        @test _nav_is(find_navigator_selected_address(navigator), @reference(site, home.children[2].books[2]))
        _nav_apply!(holder, make_command_operation(OpenPartAsPageCommand(), navigator, get_selection(navigator)))
        @test get_navigator_page(navigator) === shelf.books[2]
        @test evaluate_reference(site, find_navigator_parent_address(navigator)) === shelf
    end
end
end

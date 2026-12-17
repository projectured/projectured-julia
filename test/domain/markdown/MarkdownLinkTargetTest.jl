# What the target of a markdown link names, for a navigator: a heading by its
# slug, a file beside the file of the page, and a place outside the editor for an
# address of the web or of mail. A markdown link is a link.

using ProjecturedKernel.DeviceModule: Device, Display, Keyboard, Mouse
using ProjecturedKernel.EditorModule: build_editor, drain_operations!, run_frame!
using ProjecturedKernel.EventModule: ModifierKeys, WindowInput
using ProjecturedKernel.GestureBindingModule: read_gesture
using ProjecturedKernel.GestureModule: MouseClick, MouseDwell
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: CompoundOperation, WrappingOperation,
    get_wrapped_operation
using ProjecturedKernel.ProjectionModule: read_intent
using ProjecturedKernel.ReferenceModule: EmptyReference, evaluate_reference
using ProjecturedKernel.ToolModule: run_with_evaluation_editor
using ProjecturedMarkdown.MarkdownModule: MarkdownFile, MarkdownHeading, MarkdownLink,
    compute_markdown_heading_slug, get_markdown_section, parse_markdown
using ProjecturedPlatform: UndoModule
using ProjecturedPlatform.FileFormatModule: find_open_file_document, find_shown_file_path,
    has_unsaved_edits
using ProjecturedPlatform.FileSystemModule: open_file!
using ProjecturedPlatform.GraphicsModule: find_pointer_shape
using ProjecturedPlatform.LinkModule: OpenUrlOperation, Url, format_url, get_link_content,
    get_link_target, is_link
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.NavigatorModule: Navigator, find_navigator_target,
    get_navigator_page
using ProjecturedPlatform.PaneModule: PaneGroup, PaneTab, PaneTree, get_pane_groups,
    get_window_tree, make_tabs_projection, show_pane!
using ProjecturedPlatform.PrimitiveModule: PrimitiveString
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.TooltipModule: TooltipNote
using ProjecturedPlatform.WidgetModule: OpenFileOperation, OpenPageOperation

function test_markdown_link_target()
@testset "markdown link targets" begin
    source = "# Projectured\n\nIntro.\n\n## Install the editor\n\nSteps.\n\n## Use it_now!\n"
    root = parse_markdown(source)
    headings = [element for element in root.elements if element isa MarkdownHeading]
    @test compute_markdown_heading_slug(headings[2]) == "install-the-editor"
    # A section is the heading with the words and the blocks below it, the page's own.
    section = get_markdown_section(root, "Install the editor")
    @test length(section.elements) == 2 && section.elements[1] === headings[2]
    @test_throws ErrorException get_markdown_section(root, "Remove the editor")
    @test compute_markdown_heading_slug(headings[3]) == "use-it_now"
    found = find_navigator_target(root, "#install-the-editor")
    @test evaluate_reference(root, found) === headings[2]
    @test find_navigator_target(root, "#nothing-here") === nothing
    @test find_navigator_target(root, "guide.md") === nothing
    # A file names its headings, and a file beside it that exists.
    folder = mktempdir()
    write(joinpath(folder, "guide.md"), "# Guide\n")
    file = MarkdownFile(joinpath(folder, "readme.md"), root)
    @test evaluate_reference(file, find_navigator_target(file, "#use-it_now")) === headings[3]
    # A file with a history names its headings past the history.
    held_root = parse_markdown(source)
    held = MarkdownFile(joinpath(folder, "held.md"), UndoModule.UndoBuffer(held_root))
    found = find_navigator_target(held, "#use-it_now")
    @test repr(found) == ".content.content.elements[5]"
    @test evaluate_reference(held, found) === held_root.elements[5]
    @test find_navigator_target(held, "#nothing-here") === nothing
    @test find_navigator_target(file, "guide.md") == joinpath(folder, "guide.md")
    @test find_navigator_target(file, "guide.md#guide") == joinpath(folder, "guide.md")
    @test find_navigator_target(file, "missing.md") === nothing
    web = find_navigator_target(file, "https://example.org/guide.md")
    @test web isa Url && format_url(web) == "https://example.org/guide.md"
    @test find_navigator_target(file, "mailto:someone@example.org") isa Url
    @test find_navigator_target(root, "https://example.org") isa Url
    # A link of Markdown answers the functions of a link.
    link = only(element for element in _make_markdown_root_with_link().elements[1].content
                if element isa MarkdownLink)
    @test is_link(link) && get_link_target(link) isa Url && format_url(get_link_target(link)) == "#install-it"
    @test get_link_content(link) === link.content
end
end

# A page with one paragraph that holds a link.
_make_markdown_root_with_link() = parse_markdown("Read the [setup](#install-it) part.\n")

# A page with a link to a heading below it.
const _MARKDOWN_LINK_SOURCE = "# Guide\n\nRead the [setup](#install-it) part.\n\n## Install it\n\nSteps.\n"

# The open in an answer, inside a compound or a wrapper, or `nothing`.
_find_markdown_open(operation::OpenPageOperation) = operation
_find_markdown_open(operation::WrappingOperation) = _find_markdown_open(get_wrapped_operation(operation))
_find_markdown_open(operation::CompoundOperation) =
    something((_find_markdown_open(member) for member in operation.operations)..., nothing)
_find_markdown_open(::Any) = nothing

# The open of an address in an answer, inside a compound or a wrapper, or `nothing`.
_find_markdown_url_open(operation::OpenUrlOperation) = operation
_find_markdown_url_open(operation::WrappingOperation) = _find_markdown_url_open(get_wrapped_operation(operation))
_find_markdown_url_open(operation::CompoundOperation) =
    something((_find_markdown_url_open(member) for member in operation.operations)..., nothing)
_find_markdown_url_open(::Any) = nothing

function test_markdown_link_gestures()
@testset "markdown link gestures" begin
    platform = ProjecturedPlatformTest

    @testset "the rendered page of a navigator follows a link on a click" begin
        root = parse_markdown(_MARKDOWN_LINK_SOURCE)
        navigator = Navigator(root)
        editor, backend = platform._nav_editor(navigator)
        platform._nav_press!(editor, backend, platform._nav_click(backend, "setup"))
        @test get_navigator_page(navigator) === root.elements[3]
        @test length(navigator.back) == 1
    end

    @testset "a click on a web link of the rendered page answers the open of the address outside the editor" begin
        root = parse_markdown("Read [Julia](https://julialang.org) now.\n")
        navigator = Navigator(root)
        editor, backend = platform._nav_editor(navigator)
        click = platform._nav_click(backend, "Julia")
        answer = read_intent(editor.projection, nothing, Intent(click), editor.iomap).operation
        opened = _find_markdown_url_open(answer)
        @test opened isa OpenUrlOperation && format_url(opened.url) == "https://julialang.org"
        @test get_navigator_page(navigator) === root
    end

    @testset "the rendered page shows the hand over a link, and the I-beam over its text" begin
        root = parse_markdown(_MARKDOWN_LINK_SOURCE)
        editor, backend = platform._nav_editor(Navigator(root))
        canvas = last(rendered_output(backend))
        link = platform._nav_click(backend, "setup")
        text = platform._nav_click(backend, "Read the ")
        @test find_pointer_shape(canvas, link.x, link.y) === :pointing_hand
        @test find_pointer_shape(canvas, text.x, text.y) === :ibeam
    end

    @testset "Ctrl+click on the rendered page opens the target in a new tab" begin
        root = parse_markdown(_MARKDOWN_LINK_SOURCE)
        navigator = Navigator(root)
        editor, backend = platform._nav_editor(navigator; tabs = true)
        platform._nav_press!(editor, backend, platform._nav_ctrl_click(platform._nav_click(backend, "setup")))
        drain_operations!(editor)
        run_frame!(editor)
        tabs = editor.document.root.tabs
        @test length(tabs) == 2
        @test get_navigator_page(tabs[2].content) === root.elements[3]
        @test navigator.address isa EmptyReference
    end

    @testset "the source view follows on Ctrl+click and Ctrl+Shift+click, and a click puts the caret" begin
        root = parse_markdown(_MARKDOWN_LINK_SOURCE)
        backend = HeadlessBackend()
        editor = build_editor(root, make_markdown_projection_example(; measure = FixedMeasure(8, 12, 4, 0));
                              backend, devices = Device[Keyboard(), Mouse(), Display()],
                              window = false, tabs = false, appearance = false, settings = false)
        run_frame!(editor)
        click = platform._nav_click(backend, "setup")
        @test click !== nothing
        answer(event) = read_intent(editor.projection, nothing, Intent(event), editor.iomap).operation
        followed = _find_markdown_open(answer(platform._nav_ctrl_click(click)))
        @test followed !== nothing && followed.target == "#install-it" && followed.place === :here
        both = MouseClick(:left, click.x, click.y, 1, ModifierKeys(ctrl = true, shift = true); time = 0.0)
        @test _find_markdown_open(answer(both)).place === :new_tab
        @test _find_markdown_open(answer(click)) === nothing
    end

    @testset "a link to a file beside the page answers the open of that file with a navigator" begin
        folder = mktempdir()
        write(joinpath(folder, "guide.md"), "# Guide\n")
        file = MarkdownFile(joinpath(folder, "readme.md"), parse_markdown("Read the [guide](guide.md) first.\n"))
        navigator = Navigator(file)
        editor, backend = platform._nav_editor(navigator)
        click = platform._nav_click(backend, "guide")
        @test click !== nothing
        answer = read_intent(editor.projection, nothing, Intent(click), editor.iomap).operation
        opened = answer isa OpenFileOperation ? answer :
                 answer isa CompoundOperation ? only(o for o in answer.operations if o isa OpenFileOperation) : nothing
        @test opened isa OpenFileOperation && opened.path == joinpath(folder, "guide.md")
        @test opened.file_wrap(file) isa Navigator
    end

    @testset "a double click on a link to a file opens one tab of it, and the page of the link keeps no edit" begin
        folder = mktempdir()
        guide = joinpath(folder, "guide.md")
        write(guide, "# Guide\n")
        page = joinpath(folder, "page.pred")
        write(page, "Dashboard(\n    title = \"Walk\",\n    cards = [\n        DashboardCard(\n" *
                    "            title = \"Progress\",\n            content = md\"\"\"\n" *
                    "            Read the [guide](guide.md) first.\"\"\",\n        ),\n    ],\n)\n")
        backend = HeadlessBackend()
        measure = FixedMeasure(8, 12, 4, 0)
        start = PaneGroup(PaneTab[PaneTab("start", PrimitiveString("x"))])
        editor = build_editor(PaneTree(start), make_tabs_projection(NaturalToGraphics(; measure); measure);
                              backend, devices = Device[Keyboard(), Mouse(), Display()],
                              window = (; title = "W", width = 1200, height = 800), tabs = false,
                              appearance = false, settings = false)
        run_frame!(editor)
        run_with_evaluation_editor(editor) do
            show_pane!(open_file!(page))
        end
        frame!() = (drain_operations!(editor); run_frame!(editor))
        foreach(_ -> frame!(), 1:3)
        click = platform._nav_click(backend, "guide")
        @test click !== nothing
        # Both clicks of the double click come in one frame, as when the frame before
        # them is slow.
        window = first(editor.iomap.output.windows)
        push_event!(backend, WindowInput(window.id, click))
        push_event!(backend, WindowInput(window.id, MouseClick(:left, click.x, click.y, 2, ModifierKeys(); time = 0.0)))
        foreach(_ -> frame!(), 1:3)
        tabs = [tab for group in get_pane_groups(get_window_tree(; editor)) for tab in group.tabs]
        @test count(tab -> find_shown_file_path(tab.content) == abspath(guide), tabs) == 1
        # The open of the guide is no edit of the page.
        @test has_unsaved_edits(find_open_file_document(page; editor).content) == false
    end

    @testset "the tooltip of a link shows its target" begin
        root = parse_markdown(_MARKDOWN_LINK_SOURCE)
        link = only(child for child in root.elements[2].content if child isa MarkdownLink)
        opened = get_wrapped_operation(read_gesture(link, MouseDwell(0, 0; time = 0.0)))
        (_, content) = only(opened.layers)
        @test content isa TooltipNote && content.facts == ["Target" => "#install-it"]
    end

    @testset "the tooltip of a heading shows its anchor and its level" begin
        root = parse_markdown(_MARKDOWN_LINK_SOURCE)
        opened = get_wrapped_operation(read_gesture(root.elements[3], MouseDwell(0, 0; time = 0.0)))
        (_, content) = only(opened.layers)
        @test content isa TooltipNote && content.facts == ["Anchor" => "#install-it", "Level" => "2"]
    end
end
end

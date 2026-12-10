# A tab that holds a `FileDocument` draws the file's content, and Ctrl+S /
# F5 save and reload it.
#
# `FileToContent` is the row that lets a `JsonFile` (or an `XmlFile`, a
# `JuliaFile`, …) draw through the render-anything projection, the same way
# `ToolViewTest.jl` checks a tool's own row. The save/reload pair is a real
# round trip through a file on disk, in a `mktempdir`, because the whole point
# of a `FileDocument` is that it is a file.

using Test

using ProjecturedJSON.JsonModule: JsonFile, JsonNull, parse_json
using ProjecturedKernel: OperationModule
using ProjecturedKernel.CellModule: Cell
using ProjecturedKernel.DocumentModule: get_document_title
using ProjecturedKernel.EventModule: KeyDown, ModifierKeys
using ProjecturedKernel.GestureBindingModule: read_gesture
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.IoMapModule: get_iomap_output
using ProjecturedKernel.OperationModule: CompoundOperation, Operation,
    ReplaceSelectionOperation, evaluate_operation
using ProjecturedKernel.ProjectionModule: PrinterContext, print_document, read_intent
using ProjecturedKernel.ReferenceModule: EmptyReference, strip_reference_types
using ProjecturedKernel.SelectionModule: replace_selection!
using ProjecturedPlatform.FileFormatModule: ReloadFileOperation, SaveFileOperation,
    make_file_tab, make_file_tab_content, make_file_view
using ProjecturedPlatform.FocusModule: get_content_path
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, GraphicsViewport
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.SerializationModule: FileBand, find_file_format,
    get_file_disk_state, make_file
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.SyntaxModule: render
using ProjecturedPlatform.UndoModule: UndoBuffer

# The operation of a choice of a band, which names no place.
struct _FileBandChoiceProbe <: Operation end
OperationModule.is_self_contained_operation(::_FileBandChoiceProbe) = true

function test_file_tab()
@testset "a file tab draws its content and saves/reloads it" begin

_stub = FixedMeasure(10, 18, 6, 0)

# Every word the canvas draws, joined. Copied from
# `test/projectured/projection/ToolViewTest.jl` rather than imported.
function drawn(node, depth = 0)
    depth > 40 && return ""
    node isa GraphicsText && return String(node.text) * " "
    node isa GraphicsCanvas &&
        return join([drawn(node.elements[i], depth + 1) for i in 1:length(node.elements)])
    node isa GraphicsViewport && return drawn(node.content, depth + 1)
    ""
end

function render(document)
    iomap = print_document(NaturalToGraphics(measure = _stub), nothing, document,
                           PrinterContext(EmptyReference(), Cell(600), Cell(400),
                                          Dict{Symbol,Any}()))
    drawn(get_iomap_output(iomap))
end

mktempdir() do dir
    # `mktempdir` hands back an absolute directory, so a file built under it —
    # exactly as a standalone tab opens one, `filename = abspath(path)` — has an
    # absolute name of its own with no project base directory to be relative to.
    path = joinpath(dir, "a.json")
    write(path, "{\"greeting\": \"hello\"}")

    @testset "the file's content draws through NaturalToGraphics" begin
        file = make_file(find_file_format(path), path, read(path, String))
        @test file isa JsonFile
        text = render(file)
        @test !occursin("no natural rendering", text)
        @test occursin("hello", text)
    end

    @testset "Ctrl+S writes the changed content to disk" begin
        file = make_file(find_file_format(path), path, read(path, String))
        file.content = parse_json("{\"greeting\": \"goodbye\"}")
        op = read_gesture(file, KeyDown(:s, ModifierKeys(ctrl = true); time = 0.0))
        @test op isa Operation
        evaluate_operation(nothing, op)
        @test occursin("goodbye", read(path, String))
    end

    # F5 answers the reload and a selection of the whole file. The selection
    # needs an editor, so the case evaluates the reload alone.
    @testset "F5 reads the file back, and selects the whole file" begin
        file = make_file(find_file_format(path), path, read(path, String))
        write(path, "{\"greeting\": \"reloaded\"}")
        op = read_gesture(file, KeyDown(:f5, ModifierKeys(); time = 0.0))
        @test op isa CompoundOperation
        @test any(o -> o isa ReplaceSelectionOperation && o.path isa EmptyReference, op.operations)
        evaluate_operation(nothing, only(o for o in op.operations if o isa ReloadFileOperation))
        @test occursin("reloaded", render(file))
    end

    # A print of a file in a history, with no view: the reload replaces the document
    # inside the history, and the print that was made before shows the new text.
    @testset "F5 shows the new text in a print made before it, with no view" begin
        write(path, "{\"greeting\": \"hello\"}")
        file = make_file_tab(path, UndoBuffer)
        iomap = print_document(NaturalToGraphics(measure = _stub), nothing, file,
                               PrinterContext(EmptyReference(), Cell(600), Cell(400),
                                              Dict{Symbol,Any}()))
        @test occursin("hello", drawn(get_iomap_output(iomap)))
        write(path, "{\"greeting\": \"again\"}")
        evaluate_operation(nothing, ReloadFileOperation(file))
        @test occursin("again", drawn(get_iomap_output(iomap)))
        @test !occursin("hello", drawn(get_iomap_output(iomap)))
    end

    # A press inside the file goes to the file's content, and its answer names
    # the content; the file's own keys still answer.
    @testset "a press inside the file reaches its content" begin
        write(path, "{\"greeting\": \"hello\"}")
        file = make_file(find_file_format(path), path, read(path, String))
        renderer = NaturalToGraphics(measure = _stub)
        iomap = print_document(renderer, nothing, file,
                               PrinterContext(EmptyReference(), Cell(600), Cell(400),
                                              Dict{Symbol,Any}()))
        (x, y) = only((x, y) for (text, x, y) in _app_drawn_at(get_iomap_output(iomap))
                      if occursin("hello", text))
        answer = read_intent(renderer, nothing, Intent(MouseClick(:left, x + 3, y + 3, 1, ModifierKeys(); time = 0.0)), iomap).operation
        @test answer isa ReplaceSelectionOperation
        @test occursin(r"^\.content\.entries\[1\]\.value\.value\{\d+\}$",
                       repr(strip_reference_types(answer.path)))
        @test read_intent(renderer, nothing, Intent(KeyDown(:s, ModifierKeys(ctrl = true); time = 0.0)), iomap).operation isa SaveFileOperation
    end

    # The view of a file draws the band of the file above the file, a click on a
    # button of the band answers the operation of its choice, and a press in the file
    # reaches the content of the file through the view.
    @testset "a view draws the band of its file above it, and the file still takes a press" begin
        write(path, "{\"greeting\": \"hello\"}")
        file = make_file(find_file_format(path), path, read(path, String))
        get_file_disk_state(file).band = FileBand(; message = "a.json changed on disk.",
                                                    choices = ["Load it" => _FileBandChoiceProbe()])
        view = make_file_view(file)
        @test get_document_title(file) == "a.json" && get_document_title(view) == "a.json"
        renderer = NaturalToGraphics(measure = _stub)
        print_view() = print_document(renderer, nothing, view,
                                      PrinterContext(EmptyReference(), Cell(600), Cell(400),
                                                     Dict{Symbol,Any}()))
        iomap = print_view()
        texts = _app_drawn_at(get_iomap_output(iomap))
        band_y = only(y for (text, x, y) in texts if occursin("changed on disk", text))
        (hello_x, hello_y) = only((x, y) for (text, x, y) in texts if occursin("hello", text))
        @test band_y < hello_y
        (load_x, load_y) = only((x, y) for (text, x, y) in texts if strip(text) == "Load it")
        click(x, y) = read_intent(renderer, nothing, Intent(MouseClick(:left, x + 3, y + 3, 1, ModifierKeys(); time = 0.0)), iomap).operation
        @test click(load_x, load_y) isa _FileBandChoiceProbe
        answer = click(hello_x, hello_y)
        @test answer isa ReplaceSelectionOperation
        # The view shows a JSON file through its views, so the path of the press goes
        # through the view of what the file holds, at the field `content` of the view.
        @test occursin(r"^\.content\.entries\[1\]\.value\.value\{\d+\}$",
                       repr(strip_reference_types(answer.path)))
        @test get_content_path(view, answer.path) == strip_reference_types(answer.path)
        # With no band, the view draws the file alone.
        get_file_disk_state(file).band = nothing
        texts = _app_drawn_at(get_iomap_output(print_view()))
        @test !any(entry -> occursin("changed on disk", entry[1]), texts)
        @test any(entry -> occursin("hello", entry[1]), texts)
    end

    # Ctrl+S and F5 in a view answer the save and the reload of the file, so the
    # save checks the disk first, and both keep the hash of the text of the file.
    @testset "Ctrl+S and F5 in a view answer the save and the reload of the file" begin
        write(path, "{\"greeting\": \"hello\"}")
        view = make_file_tab_content(path)
        file = view.file
        state = get_file_disk_state(file)
        @test state.file_hash == hash(read(path, String))
        renderer = NaturalToGraphics(measure = _stub)
        print_view() = print_document(renderer, nothing, view,
                                      PrinterContext(EmptyReference(), Cell(600), Cell(400), Dict{Symbol,Any}()))
        iomap = print_view()
        # A key reaches the file where the caret is: a click puts it in the file.
        (x, y) = only((x, y) for (text, x, y) in _app_drawn_at(get_iomap_output(iomap))
                      if occursin("hello", text))
        click = read_intent(renderer, nothing, Intent(MouseClick(:left, x + 3, y + 3, 1, ModifierKeys(); time = 0.0)), iomap).operation
        replace_selection!(view, click.path)
        iomap = print_view()
        save = read_intent(renderer, nothing, Intent(KeyDown(:s, ModifierKeys(ctrl = true); time = 0.0)), iomap).operation
        @test save isa SaveFileOperation && save.file === file && !save.force
        load = read_intent(renderer, nothing, Intent(KeyDown(:f5, ModifierKeys(); time = 0.0)), iomap).operation
        @test load isa CompoundOperation
        @test any(o -> o isa ReloadFileOperation && o.file === file, load.operations)
        # Another program writes the file: the save shows the band and writes nothing.
        write(path, "{\"greeting\": \"theirs\"}")
        @test evaluate_operation(nothing, save) === false
        @test occursin("theirs", read(path, String))
        @test state.band isa FileBand
        texts = _app_drawn_at(get_iomap_output(print_view()))
        @test any(entry -> occursin("a.json changed on disk.", entry[1]), texts)
        evaluate_operation(nothing, only(o for o in load.operations if o isa ReloadFileOperation))
        @test state.band === nothing
        @test state.file_hash == hash(read(path, String))
        @test occursin("theirs", render(file))
    end

    @testset "a file with an empty name declines both" begin
        file = JsonFile("", JsonNull())
        @test read_gesture(file, KeyDown(:s, ModifierKeys(ctrl = true); time = 0.0)) === nothing
        @test read_gesture(file, KeyDown(:f5, ModifierKeys(); time = 0.0)) === nothing
    end
end

end
end

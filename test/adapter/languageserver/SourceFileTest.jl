# A source file: its extension opens it as a `SourceFile` whose content is a
# marked text, and a save writes the text. In an editor, the acquire takes the
# server of the editor, the print shows the answer of the server, a key moves the
# colours of the text around it until the next answer, a server that is not
# installed leaves the text plain, and the release and the stop end the work of
# the server. One test opens a file with `clangd` when it is installed.

using ProjecturedKernel.CellModule: AbstractCell, is_cell_provisional
using ProjecturedKernel.DeviceModule: Display, Keyboard, Mouse
using ProjecturedKernel.DocumentModule: get_wrapped_document
using ProjecturedKernel.EditorModule: build_editor, get_editor_part, run_frame!
using ProjecturedKernel.EventModule: KeyPress
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ReferenceModule: FieldReferenceStep, RangeReferenceStep, Reference,
    annotate_reference_types, search_documents
using ProjecturedKernel.SelectionModule: set_selection!
using ProjecturedLanguageServer.LanguageServerModule: LanguageServerConnection,
    LanguageServers, SourceFile, StoreLanguageServerAnswerOperation,
    compute_language_server_marks, find_source_file_language, get_language_server!,
    is_language_server_running, make_language_server_text, stop_language_server!,
    stop_language_servers!
using ProjecturedPlatform.DomainModule: AcquireDocumentOperation, acquire_document!,
    release_document!
using ProjecturedPlatform.FileFormatModule: ReloadFileOperation, SaveFileOperation,
    make_file_tab, make_file_tab_content
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, GraphicsViewport
using ProjecturedPlatform.LayoutModule: SCROLL_LAYOUT_PARTS, ScrollLayout
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.SerializationModule: find_file_format, get_file_content,
    get_file_format, get_file_type, make_document_string
using ProjecturedPlatform.StyleModule: Appearance, ColorRole, FontFileMeasure,
    resolve_theme_color
using ProjecturedPlatform.TextModule: MarkedText
using ProjecturedPlatform.UndoModule: UndoBuffer

const _SF_SOURCE = "int main() {\n    int count = 0;\n    return count;\n}"

_sf_spans(marks) = [(mark.start, mark.stop, mark.text) for mark in marks]

const _SF_FUNCTION = ColorRole(:function_name)
const _SF_VARIABLE = ColorRole(:variable)

# The tokens of a text, as a server of C gives them: `main` is a function and
# `count` a variable, wherever they stand.
function _sf_tokens(text)
    found = Tuple{Int,Int,Int,Int}[]
    for (line, content) in enumerate(split(text, '\n'))
        for (word, kind) in (("main", 1), ("count", 0))
            for match in eachmatch(Regex("\\b$word\\b"), content)
                column = length(SubString(content, 1, prevind(content, match.offset)))
                push!(found, (line - 1, column, length(word), kind))
            end
        end
    end
    data = Int[]
    previous_line, previous_column = 0, 0
    for (line, column, token_length, kind) in sort!(found)
        delta_line = line - previous_line
        append!(data, (delta_line, delta_line == 0 ? column - previous_column : column, token_length, kind, 0))
        previous_line, previous_column = line, column
    end
    data
end

function _sf_editor(file)
    backend = HeadlessBackend()
    editor = build_editor(file, NaturalToGraphics(; measure = FontFileMeasure());
                          backend, devices = Device[Keyboard(), Mouse(), Display()],
                          window = false, appearance = false, settings = false, tabs = false,
                          focus_cycling = false)
    _sf_frame!(editor, backend)
    (editor, backend)
end

# Apply what tasks posted to the editor, as its loop does, run a frame, and give
# the texts that it drew. The headless backend keeps the output and walks
# nothing, so this walk computes the cells of the output, as a paint does, and as
# the evaluation of the editor, so that a background cell that it reads asks the
# editor.
function _sf_frame!(editor, backend)
    drain_operations!(editor)
    run_frame!(editor)
    run_with_evaluation_editor(editor) do
        _sf_drawn_texts(last(rendered_output(backend)))
    end
end

# Run frames until `condition()` holds, at most `timeout` seconds.
function _sf_wait(condition, editor, backend; timeout = 20.0)
    deadline = time() + timeout
    while time() < deadline
        _sf_frame!(editor, backend)
        condition() && return true
        sleep(0.01)
    end
    false
end

# Every text that a frame drew, with its colour.
function _sf_drawn_texts(node, found = Tuple{String,Any}[])
    node = node isa AbstractCell ? node[] : node
    if node isa GraphicsCanvas
        foreach(element -> _sf_drawn_texts(element, found), node.elements)
    elseif node isa GraphicsViewport
        _sf_drawn_texts(node.content, found)
    elseif node isa ScrollLayout
        for part in SCROLL_LAYOUT_PARTS
            content = getproperty(node, part)
            content === nothing || _sf_drawn_texts(content, found)
        end
    elseif node isa GraphicsText
        push!(found, (String(node.text), node.color))
    end
    found
end

# Give the editor the server of the command of `path` before the acquire takes it.
function _sf_give_server!(editor, path, connection)
    servers = get_editor_part(editor, LanguageServers)
    servers.connections[find_source_file_language(path).command] = connection
end

function test_source_file()
@testset "SourceFile" begin

@testset "a C or C++ extension opens as a source file whose content is a marked text" begin
    for extension in (".c", ".h", ".cc", ".cpp", ".cxx", ".hh", ".hpp", ".hxx", ".CC")
        @test get_file_type(find_file_format("a" * extension)) === SourceFile
    end
    directory = mktempdir()
    path = joinpath(directory, "hello.cc")
    write(path, _SF_SOURCE)
    file = make_file_tab(path)
    @test file isa SourceFile
    @test file.content isa MarkedText
    @test file.content.text == _SF_SOURCE
    file.content.text = replace(_SF_SOURCE, "count" => "total")
    @test make_document_string(get_file_format(file), get_file_content(file)) ==
          replace(_SF_SOURCE, "count" => "total")
end

@testset "a file that no tab acquired has no server and no marks" begin
    file = SourceFile("/projectured/hello.c", MarkedText(text = _SF_SOURCE))
    @test file.server_text.server === nothing
    @test isempty(file.content.marks)
end

@testset "in an editor, the names take the colours of the answer of the server" begin
    server, connection = start_fake_language_server(token_types = ["variable", "function"], tokens = _sf_tokens)
    path = "/projectured/hello.c"
    file = SourceFile(path, MarkedText(text = _SF_SOURCE))
    editor, backend = _sf_editor(file)
    _sf_give_server!(editor, path, connection)
    acquire_document!(editor, file)
    @test file.server_text.server === connection
    # The marks are final while the answer is to come: a provisional value that
    # asks again would compute again at each read, once for each line of the view.
    _sf_frame!(editor, backend)
    @test !is_cell_provisional(getfield(file.content, :marks))
    expected = [(4, 8, _SF_FUNCTION), (21, 26, _SF_VARIABLE), (43, 48, _SF_VARIABLE)]
    @test _sf_wait(() -> _sf_spans(file.content.marks) == expected, editor, backend)
    opened = only(get_fake_messages(server, "textDocument/didOpen"))
    @test opened["params"]["textDocument"]["languageId"] == "c"
    drawn = _sf_frame!(editor, backend)
    @test ("main", resolve_theme_color(_SF_FUNCTION, Appearance())) in drawn

    # A key moves the marks after it at once, and the answer for the new text
    # comes in a later frame.
    set_selection!(editor.document, annotate_reference_types(editor.document,
        Reference(FieldReferenceStep("content"), FieldReferenceStep("text"), RangeReferenceStep(29, 29))))
    _sf_frame!(editor, backend)
    push_event!(backend, KeyPress('1'; time = 0.0))
    _sf_frame!(editor, backend)
    @test file.content.text == replace(_SF_SOURCE, "= 0" => "= 10")
    moved = [(4, 8, _SF_FUNCTION), (21, 26, _SF_VARIABLE), (44, 49, _SF_VARIABLE)]
    @test _sf_spans(file.content.marks) == moved
    @test !is_cell_provisional(getfield(file.content, :marks))
    @test _sf_wait(() -> !isempty(get_fake_messages(server, "textDocument/didChange")), editor, backend)
    changed = last(get_fake_messages(server, "textDocument/didChange"))
    @test changed["params"]["textDocument"]["version"] == 2
    @test _sf_wait(() -> _sf_spans(file.content.marks) == moved, editor, backend)

    # The release closes the file in the server, and the stop of the editor stops it.
    release_document!(editor, file)
    @test file.server_text.server === nothing
    @test timedwait(() -> !isempty(get_fake_messages(server, "textDocument/didClose")), 5.0) === :ok
    # The stop steps of the editor stop the server, as the end of its loop does.
    foreach(step -> step(editor), editor.stop_steps)
    @test length(get_fake_messages(server, "shutdown")) == 1
    @test !is_language_server_running(connection)
end

@testset "a reload of a file in a history keeps its text object, and the colours follow" begin
    server, connection = start_fake_language_server(token_types = ["variable", "function"], tokens = _sf_tokens)
    path = "/projectured/reload.c"
    marked = MarkedText(text = _SF_SOURCE)
    file = SourceFile(path, UndoBuffer(marked))
    editor, backend = _sf_editor(file)
    _sf_give_server!(editor, path, connection)
    acquire_document!(editor, file)
    @test _sf_wait(() -> length(file.content.content.marks) == 3, editor, backend)
    # The file on disk got a line before the code.
    evaluate_operation(editor, ReloadFileOperation(file; content = MarkedText(text = "// x\n" * _SF_SOURCE)))
    @test file.content.content === marked
    @test marked.text == "// x\n" * _SF_SOURCE
    @test _sf_wait(() -> _sf_spans(marked.marks) ==
                   [(9, 13, _SF_FUNCTION), (26, 31, _SF_VARIABLE), (48, 53, _SF_VARIABLE)], editor, backend)
    stop_language_servers!(editor)
end

@testset "a save writes the text to the file, and the text keeps its colours" begin
    # The text of a tab, and the same text in a history, as an application holds it.
    for (name, wrap) in ("saved.cc" => identity, "saved_history.cc" => UndoBuffer)
        server, connection = start_fake_language_server(token_types = ["variable", "function"], tokens = _sf_tokens)
        path = joinpath(mktempdir(), name)
        write(path, _SF_SOURCE * "\n")
        file = make_file_tab(path, wrap)
        marked = get_wrapped_document(file.content)
        editor, backend = _sf_editor(file)
        _sf_give_server!(editor, path, connection)
        acquire_document!(editor, file)
        @test _sf_wait(() -> length(marked.marks) == 3, editor, backend)
        marked.text = replace(marked.text, "= 0" => "= 10")
        @test evaluate_operation(editor, SaveFileOperation(file)) === true
        @test read(path, String) == replace(_SF_SOURCE, "= 0" => "= 10") * "\n"
        # The marks still come from the server of the tab.
        @test _sf_wait(() -> _sf_spans(marked.marks) ==
                       [(4, 8, _SF_FUNCTION), (21, 26, _SF_VARIABLE), (44, 49, _SF_VARIABLE)], editor, backend)
        stop_language_servers!(editor)
    end
end

@testset "a walk of the documents before the print leaves the colours to come" begin
    # A search reads the request and the marks where the request can not ask; the
    # next print asks the server, and the colours come.
    server, connection = start_fake_language_server(token_types = ["variable", "function"], tokens = _sf_tokens)
    path = "/projectured/walked.c"
    file = SourceFile(path, MarkedText(text = _SF_SOURCE))
    editor, backend = _sf_editor(file)
    _sf_give_server!(editor, path, connection)
    acquire_document!(editor, file)
    run_with_evaluation_editor(() -> search_documents(file, x -> x isa MarkedText), editor)
    @test is_cell_provisional(getfield(file.content, :marks))
    expected = [(4, 8, _SF_FUNCTION), (21, 26, _SF_VARIABLE), (43, 48, _SF_VARIABLE)]
    @test _sf_wait(() -> _sf_spans(file.content.marks) == expected, editor, backend)
    @test !is_cell_provisional(getfield(file.content, :marks))
    stop_language_servers!(editor)
end

@testset "a server that is not installed leaves the text plain" begin
    path = "/projectured/plain.c"
    file = SourceFile(path, MarkedText(text = _SF_SOURCE))
    editor, backend = _sf_editor(file)
    connection = LanguageServerConnection(["projectured-no-such-language-server"])
    _sf_give_server!(editor, path, connection)
    acquire_document!(editor, file)
    @test _sf_wait(() -> connection.failure !== nothing, editor, backend)
    drawn = nothing
    for _ in 1:5
        drawn = _sf_frame!(editor, backend)
    end
    @test isempty(file.content.marks)
    @test any(entry -> entry[1] == "int main() {", drawn)
end

@testset "a view that only its holder acquires gives the source file of its page the server" begin
    # The navigator of an explorer holds the view of a file, and nothing acquires the
    # file itself: the view holds it.
    server, connection = start_fake_language_server(token_types = ["variable", "function"], tokens = _sf_tokens)
    directory = mktempdir()
    path = joinpath(directory, "shown.c")
    write(path, _SF_SOURCE)
    view = make_file_tab_content(path)
    file = view.file
    @test file isa SourceFile
    editor, backend = _sf_editor(view)
    _sf_give_server!(editor, path, connection)
    evaluate_operation(editor, AcquireDocumentOperation(view))
    @test file.server_text.server === connection
    expected = [(4, 8, _SF_FUNCTION), (21, 26, _SF_VARIABLE), (43, 48, _SF_VARIABLE)]
    @test _sf_wait(() -> _sf_spans(file.content.marks) == expected, editor, backend)
    stop_language_servers!(editor)
end

@testset "two language server texts on one connection get their own marks" begin
    server, connection = start_fake_language_server(token_types = ["variable", "function"], tokens = _sf_tokens)
    first = make_language_server_text("/projectured/one.c", () -> "int main() {}")
    second = make_language_server_text("/projectured/two.c", () -> "int count = 0;")
    first.server = connection
    second.server = connection
    editor, _ = _sf_editor(SourceFile("/projectured/other.c", MarkedText(text = "")))
    # The work of the background cell, then the store, as the editor does them.
    for text in (first, second)
        answer = ProjecturedLanguageServer.LanguageServerModule._compute_source_file_answer(
            connection, text.path, text.text)
        evaluate_operation(editor, StoreLanguageServerAnswerOperation(text, answer))
    end
    run_with_evaluation_editor(editor) do
        @test _sf_spans(compute_language_server_marks(first)) == [(4, 8, _SF_FUNCTION)]
        @test _sf_spans(compute_language_server_marks(second)) == [(4, 9, _SF_VARIABLE)]
    end
    @test length(get_fake_messages(server, "textDocument/didOpen")) == 2
    stop_language_server!(connection)
end

@testset "the wrapper language_server gives its compile command to the connections" begin
    f = path -> nothing
    path = "/projectured/hello.c"
    file = SourceFile(path, MarkedText(text = _SF_SOURCE))
    backend = HeadlessBackend()
    editor = build_editor(file, NaturalToGraphics(; measure = FontFileMeasure());
                          backend, devices = Device[Keyboard(), Mouse(), Display()],
                          window = false, appearance = false, settings = false, tabs = false,
                          focus_cycling = false, language_server = (; compile_command = f))
    connection = get_language_server!(editor, ["clangd"])
    @test connection.compile_command === f
    plain, _ = _sf_editor(file)
    @test get_language_server!(plain, ["clangd"]).compile_command === nothing
end

@testset "clangd colours a C file in an editor" begin
    if Sys.which("clangd") === nothing
        @test_skip "clangd is not installed"
    else
        directory = mktempdir()
        path = joinpath(directory, "hello.c")
        write(path, _SF_SOURCE)
        file = make_file_tab(path)
        editor, backend = _sf_editor(file)
        acquire_document!(editor, file)
        expected = [(4, 8, _SF_FUNCTION), (21, 26, _SF_VARIABLE), (43, 48, _SF_VARIABLE)]
        try
            @test _sf_wait(() -> issubset(expected, _sf_spans(file.content.marks)), editor, backend)
        finally
            stop_language_servers!(editor)
        end
        @test !is_language_server_running(file.server_text.server)
    end
end

end # @testset
end

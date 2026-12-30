# The question before the editor quits while an open file has edits that no save
# wrote. The wrapper `shell` of `build_editor` puts it around everything.

# An editor with the chrome of a window and a tab for each file of `names`, which
# holds the line "one". The answer has the editor, the backend and the paths.
function _qa_editor(names...; keywords...)
    folder = mktempdir()
    paths = [joinpath(folder, name) for name in names]
    foreach(path -> write(path, "one\n"), paths)
    backend = HeadlessBackend()
    measure = FixedMeasure(8, 12, 4, 0)
    editor = build_editor(PrimitiveString("x"), NaturalToGraphics(; measure); backend,
                          devices = Device[Keyboard(), Mouse(), Display()], shell = (; measure),
                          window = (; width = 800, height = 600), settings = false, undo = true, keywords...)
    run_frame!(editor)
    for path in paths
        open_file!(path; editor)
        run_frame!(editor)
        file = find_open_file_document(path; editor)
        _run_frames_until(editor, () -> _is_file_read(file))
    end
    (editor, backend, paths)
end

_qa_windows(editor) = get_wrapped_document(editor.document).windows

# The operation that the editor reads from `event` in the window `id`, by default the
# first window.
function _qa_read!(editor, backend, event; id = _qa_windows(editor)[1].id)
    push_event!(backend, WindowInput(id, event))
    EditorModule.run_read_stage!(editor)
    editor.operation
end

_qa_is_quit(operation) = operation isa QuitEditorOperation ||
    operation isa CompoundOperation && any(_qa_is_quit, operation.operations)

_qa_close() = WindowClose(; time = 0.0)
_qa_key(name; modifiers...) = KeyDown(name, ModifierKeys(; modifiers...); time = 0.0)

# The dialog of the question, after the close of the first window.
function _qa_ask!(editor, backend)
    evaluate_operation(editor, _qa_read!(editor, backend, _qa_close()))
    run_frame!(editor)
    only(window for window in _qa_windows(editor) if window.id === :quit_question)
end

function test_quit_asking()
@testset "a window with edits that no save wrote asks before it closes" begin
    @testset "with no such edits, each way to quit quits" begin
        editor, backend, _ = _qa_editor("a.txt"; quit_on_escape = true)
        @test editor.projection isa QuitAskingProjection
        @test _qa_is_quit(_qa_read!(editor, backend, _qa_key(:q; ctrl = true)))
        @test _qa_is_quit(_qa_read!(editor, backend, _qa_key(:escape)))
        @test _qa_is_quit(_qa_read!(editor, backend, _qa_close()))
    end

    @testset "with such edits, each way to quit asks, and the window stays" begin
        editor, backend, paths = _qa_editor("a.txt", "b.txt"; quit_on_escape = true)
        _edit_watched_text!(find_open_file_document(paths[1]; editor), "two")
        for event in (_qa_key(:q; ctrl = true), _qa_key(:escape), _qa_close())
            operation = _qa_read!(editor, backend, event)
            @test !_qa_is_quit(operation)
            question = operation isa CompoundOperation ? last(operation.operations) : operation
            @test question isa OpenWindowOperation && question.id === :quit_question && question.modal
            @test length(_qa_windows(editor)) == 1
        end
        dialog = _qa_ask!(editor, backend).content
        @test dialog.content.content == "a.txt has edits that are not saved."
        @test [string(button.action.label) for button in dialog.buttons] == ["Cancel", "Discard", "Save all"]
        # The dialog takes the input: a second close of the window does nothing.
        @test _qa_read!(editor, backend, _qa_close()) === nothing
        @test length(_qa_windows(editor)) == 2
        # Escape is Cancel.
        evaluate_operation(editor, _qa_read!(editor, backend, _qa_key(:escape); id = :quit_question))
        @test length(_qa_windows(editor)) == 1
        @test read(paths[1], String) == "one\n"
    end

    @testset "Return in the question saves the files and quits" begin
        editor, backend, paths = _qa_editor("a.txt", "b.txt", "c.txt")
        for path in paths[1:2]
            _edit_watched_text!(find_open_file_document(path; editor), "two")
        end
        dialog = _qa_ask!(editor, backend).content
        @test occursin("a.txt\nb.txt", dialog.content.content) && !occursin("c.txt", dialog.content.content)
        save = _qa_read!(editor, backend, KeyPress('\n'; time = 0.0); id = :quit_question)
        @test_throws QuitEditorException evaluate_operation(editor, save)
        @test [read(path, String) for path in paths] == ["two\n", "two\n", "one\n"]
    end

    @testset "Discard quits and writes nothing" begin
        editor, backend, paths = _qa_editor("a.txt")
        _edit_watched_text!(find_open_file_document(paths[1]; editor), "two")
        discard = collect(_qa_ask!(editor, backend).content.buttons)[2]
        @test_throws QuitEditorException evaluate_operation(editor, InvokeActionOperation(discard.action))
        @test read(paths[1], String) == "one\n"
    end

    @testset "a save that is refused keeps the editor open, and the file says why" begin
        editor, backend, paths = _qa_editor("a.txt", "b.txt")
        file = find_open_file_document(paths[1]; editor)
        _edit_watched_text!(file, "two")
        write(paths[1], "three\n")
        _qa_ask!(editor, backend)
        evaluate_operation(editor, _qa_read!(editor, backend, KeyPress('\n'; time = 0.0); id = :quit_question))
        run_frame!(editor)
        @test length(_qa_windows(editor)) == 1
        @test get_file_disk_state(file).band isa FileBand
        @test read(paths[1], String) == "three\n"
    end

    @testset "the close of one of two windows asks nothing" begin
        editor, backend, paths = _qa_editor("a.txt")
        _edit_watched_text!(find_open_file_document(paths[1]; editor), "two")
        evaluate_operation(editor, OpenWindowOperation(; id = :second, title = "second", style = :normal,
                                                         width = 200, height = 100, content = PrimitiveString("y")))
        run_frame!(editor)
        @test !(_qa_read!(editor, backend, _qa_close(); id = :second) isa OpenWindowOperation)
        @test length(_qa_windows(editor)) == 1
    end
end
end # test_quit_asking

# The question before the editor quits while an open file has edits that no save
# wrote. The wrapper `shell` of `build_editor` puts it around everything.

using ..ProjecturedPlatformTest: _explorer_edit_file_text!, _explorer_is_file_read, _explorer_run_frames_until,
                                _nav_has_text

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
    # The operations of the start hold the tabs, as in a program before its first frame.
    drain_operations!(editor)
    run_frame!(editor)
    for path in paths
        open_file!(path; editor)
        run_frame!(editor)
        file = find_open_file_document(path; editor)
        _explorer_run_frames_until(editor, () -> _explorer_is_file_read(file))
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

# Give the focus to the tab `name`, as a press on its title does.
_qa_focus_tab!(editor, name) = focus_pane!(find_pane_reference(name; editor); editor)

# Close the tab that has the focus with Ctrl+W, and run the frame after it.
function _qa_close_tab!(editor, backend)
    evaluate_operation(editor, _qa_read!(editor, backend, _qa_key(:w; ctrl = true)))
    drain_operations!(editor)
    run_frame!(editor)
end

# The file documents that the tabs of the first window show, in their order.
_qa_shown_files(editor) =
    [tab.content.file for group in get_pane_groups(get_window_tree(_qa_windows(editor)[1].content))
     for tab in group.tabs if tab.content isa FileView]

# The command `command` at the selection of `editor`, as an item of a menu starts it,
# and the frame after it.
function _qa_command!(editor, command)
    place = strip_reference_types(get_selection(editor.document))
    evaluate_operation(editor, EditorModule.read_rooted_command(editor, place, command))
    drain_operations!(editor)
    run_frame!(editor)
end

# The names and the states in the table of the open files.
_qa_open_file_rows(editor) =
    [(row.values[1], row.values[3]) for row in get_session_open_file_list(; editor).table.document.rows]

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
        _explorer_edit_file_text!(find_open_file_document(paths[1]; editor), "two")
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
            _explorer_edit_file_text!(find_open_file_document(path; editor), "two")
        end
        dialog = _qa_ask!(editor, backend).content
        @test occursin("a.txt\nb.txt", dialog.content.content) && !occursin("c.txt", dialog.content.content)
        save = _qa_read!(editor, backend, KeyPress('\n'; time = 0.0); id = :quit_question)
        @test_throws QuitEditorException evaluate_operation(editor, save)
        @test [read(path, String) for path in paths] == ["two\n", "two\n", "one\n"]
    end

    @testset "Discard quits and writes nothing" begin
        editor, backend, paths = _qa_editor("a.txt")
        _explorer_edit_file_text!(find_open_file_document(paths[1]; editor), "two")
        discard = collect(_qa_ask!(editor, backend).content.buttons)[2]
        @test_throws QuitEditorException evaluate_operation(editor, InvokeActionOperation(discard.action))
        @test read(paths[1], String) == "one\n"
    end

    @testset "a save that is refused keeps the editor open, and the file says why" begin
        editor, backend, paths = _qa_editor("a.txt", "b.txt")
        file = find_open_file_document(paths[1]; editor)
        _explorer_edit_file_text!(file, "two")
        write(paths[1], "three\n")
        _qa_ask!(editor, backend)
        evaluate_operation(editor, _qa_read!(editor, backend, KeyPress('\n'; time = 0.0); id = :quit_question))
        run_frame!(editor)
        @test length(_qa_windows(editor)) == 1
        @test get_file_disk_state(file).band isa FileBand
        @test read(paths[1], String) == "three\n"
    end

    @testset "the close of a tab keeps the edits, and the question names the file" begin
        editor, backend, paths = _qa_editor("a.txt", "b.txt")
        files = [find_open_file_document(path; editor) for path in paths]
        _explorer_edit_file_text!(files[2], "two")
        # Ctrl+W closes the tab at once and asks nothing. The tab before it takes the focus.
        _qa_focus_tab!(editor, "b.txt")
        for _ in 1:2
            _qa_close_tab!(editor, backend)
            @test length(_qa_windows(editor)) == 1
        end
        @test isempty(_qa_shown_files(editor))
        # The file with no edits leaves the open files, and the other one stays with its state.
        @test _qa_open_file_rows(editor) == [("b.txt", "unsaved edits")]
        # An open shows the edits, and not the text of the disk.
        open_file!(paths[2]; editor)
        run_frame!(editor)
        @test only(_qa_shown_files(editor)) === files[2]
        _qa_focus_tab!(editor, "b.txt")
        run_frame!(editor)
        @test _nav_has_text(backend, "two") && !_nav_has_text(backend, "one")
        _qa_close_tab!(editor, backend)
        # The quit asks, and Return saves the file that no tab shows.
        @test _qa_ask!(editor, backend).content.content.content == "b.txt has edits that are not saved."
        save = _qa_read!(editor, backend, KeyPress('\n'; time = 0.0); id = :quit_question)
        @test_throws QuitEditorException evaluate_operation(editor, save)
        @test read(paths[2], String) == "two\n"
        @test isempty(_qa_open_file_rows(editor))
    end

    @testset "Close others keeps the edits of each file that it closes" begin
        editor, backend, paths = _qa_editor("a.txt", "b.txt", "c.txt")
        files = [find_open_file_document(path; editor) for path in paths]
        foreach(file -> _explorer_edit_file_text!(file, "two"), files[1:2])
        _qa_focus_tab!(editor, "c.txt")
        _qa_command!(editor, ClosePaneOtherTabsCommand())
        @test only(_qa_shown_files(editor)) === files[3]
        @test _qa_open_file_rows(editor) == [("a.txt", "unsaved edits"), ("b.txt", "unsaved edits"), ("c.txt", "")]
        @test occursin("a.txt\nb.txt", _qa_ask!(editor, backend).content.content.content)
        evaluate_operation(editor, _qa_read!(editor, backend, _qa_key(:escape); id = :quit_question))
        # A reload from disk discards the edits of the one file, and a save writes those of the
        # other one. Neither has a tab, so both leave the open files.
        evaluate_operation(editor, ReloadFileOperation(files[1]))
        evaluate_operation(editor, SaveFileOperation(files[2]))
        run_frame!(editor)
        @test _qa_open_file_rows(editor) == [("c.txt", "")]
        @test [read(path, String) for path in paths] == ["one\n", "two\n", "one\n"]
        @test _qa_is_quit(_qa_read!(editor, backend, _qa_close()))
    end

    @testset "a refused save of a file with no tab opens its tab, which says why" begin
        editor, backend, paths = _qa_editor("a.txt")
        file = find_open_file_document(paths[1]; editor)
        _explorer_edit_file_text!(file, "two")
        _qa_focus_tab!(editor, "a.txt")
        _qa_close_tab!(editor, backend)
        @test isempty(_qa_shown_files(editor))
        write(paths[1], "three\n")
        _qa_ask!(editor, backend)
        evaluate_operation(editor, _qa_read!(editor, backend, KeyPress('\n'; time = 0.0); id = :quit_question))
        drain_operations!(editor)
        run_frame!(editor)
        @test only(_qa_shown_files(editor)) === file && get_file_disk_state(file).band isa FileBand
        @test read(paths[1], String) == "three\n"
    end

    @testset "the close of one of two windows asks nothing" begin
        editor, backend, paths = _qa_editor("a.txt")
        _explorer_edit_file_text!(find_open_file_document(paths[1]; editor), "two")
        evaluate_operation(editor, OpenWindowOperation(; id = :second, title = "second", style = :normal,
                                                         width = 200, height = 100, content = PrimitiveString("y")))
        run_frame!(editor)
        @test !(_qa_read!(editor, backend, _qa_close(); id = :second) isa OpenWindowOperation)
        @test length(_qa_windows(editor)) == 1
    end
end
end # test_quit_asking

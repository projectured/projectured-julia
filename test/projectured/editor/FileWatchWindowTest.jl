# The application window watches the files that its tabs show. A change of a file
# on disk reaches its tab; a change under edits that are not saved keeps them, and
# the page of the file shows its band; "Keep mine" lets the next save write over
# the file, and "Load it" takes the file. The window is built as `run_application`
# builds it, on a headless backend, and each gesture goes through its loop.

using Test

using ProjecturedExample: paths
using ProjecturedJSON.JsonModule: JsonFile
using ProjecturedKernel.EditorModule: build_editor, drain_feeds!, drain_operations!,
    run_frame!
using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys, MouseDown, MouseUp,
    WindowInput
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.IoMapModule: get_iomap_output
using ProjecturedKernel.ReferenceModule: is_valid_reference, search_documents
using ProjecturedKernel.SelectionModule: get_selection
using ProjecturedKernelExample: HeadlessBackend, push_event!
using ProjecturedPlatform.ApplicationModule: make_application_document,
    make_application_projection, make_application_wrappers, start_application!
using ProjecturedPlatform.FileChangeModule: get_session_file_change_store,
    is_document_file_watched
using ProjecturedPlatform.FileFormatModule: compute_file_text, compute_file_text_hash,
    has_unsaved_edits
using ProjecturedPlatform.SerializationModule: get_file_content, get_file_disk_state
using ProjecturedPlatform.SettingsModule: make_settings
using ProjecturedPlatform.ShellModule: make_opened_window_projections
using ProjecturedPlatform.StyleModule: FontFileMeasure

# The window of `run_application` over `paths`, on a headless backend, with the
# first file in front, as a press on its tab puts it.
function _fw_make_window(paths, root)
    settings = make_settings()
    document = _app_focus_first_file!(make_application_document(paths; root, settings))
    backend = HeadlessBackend()
    measure = FontFileMeasure()
    editor = build_editor(document, make_application_projection(; measure); backend, settings,
                          window = (; title = "ProjecturEd", width = 1600, height = 1000,
                                    opened_window_projections = make_opened_window_projections(; measure)),
                          make_application_wrappers(; measure, root, document)...)
    # The tabs enter the window at the first drain, as in `run_application`. The
    # loop does not run, so the test drains what the start posted.
    start_application!(editor)
    drain_operations!(editor)
    run_frame!(editor)
    (editor, backend)
end

# Each text that the window draws, at its place.
_fw_drawn(editor) = _app_drawn_at(get_iomap_output(editor.iomap).windows[1].content)

# Press `events` in the window, in one frame.
_fw_press!(editor, backend, events...) =
    (foreach(event -> push_event!(backend, WindowInput(:ProjecturEd, event)), events); run_frame!(editor))

function _fw_click!(editor, backend, (x, y), time)
    none = ModifierKeys()
    _fw_press!(editor, backend, MouseDown(:left, x + 3, y + 3, none; time),
               MouseUp(:left, x + 3, y + 3, none; time), MouseClick(:left, x + 3, y + 3, 1, none; time))
end

# Run frames until `holds()`, for at most `seconds`: a watcher reads a change on its
# own task. Each frame drains the feeds first, as a frame of the loop does.
function _fw_wait_until(holds, editor; seconds::Real = 10.0)
    deadline = time() + seconds
    while time() < deadline
        drain_feeds!(editor)
        run_frame!(editor)
        holds() && return true
        sleep(0.05)
    end
    false
end

function test_file_watch_window()
@testset "the window watches the files of its tabs" begin
    mktempdir() do dir
        path = joinpath(dir, "a.json")
        write(path, "{\"name\": \"Alice\"}")
        (editor, backend) = _fw_make_window([path], dir)
        file = only(search_documents(editor.document, node -> node isa JsonFile))
        state = get_file_disk_state(file)
        @test is_document_file_watched(file; store = get_session_file_change_store(; editor))
        @test only(get_session_file_change_store(; editor).files).receiver === file
        shows(text) = any(entry -> occursin(text, entry[1]), _fw_drawn(editor))
        # A text of the file: below the tab strip, whose first tab is
        # the Explorer.
        strip_y = only(y for (t, x, y) in _fw_drawn(editor) if t == "Explorer")
        place(text) = only((x, y) for (t, x, y) in _fw_drawn(editor) if occursin(text, t) && y > strip_y)
        @test shows("Alice")

        # Another program writes the file: a file with no edits takes it.
        write(path, "{\"name\": \"Bob\"}")
        @test _fw_wait_until(() -> shows("Bob"), editor)
        @test state.band === nothing && state.file_hash == compute_file_text_hash(path)

        # The file on disk gets shorter while the caret is in the part that goes: the
        # selection of the window names a part of the new document after the load.
        write(path, "{\"name\": \"Bob\", \"city\": \"Rome\"}")
        @test _fw_wait_until(() -> shows("Rome"), editor)
        _fw_click!(editor, backend, place("Rome"), 0.5)
        @test is_valid_reference(editor.document, get_selection(editor.document))
        write(path, "{\"name\": \"Bob\"}")
        @test _fw_wait_until(() -> !shows("Rome"), editor)
        @test is_valid_reference(editor.document, get_selection(editor.document))

        # A typed character is an edit that is not saved. A change on disk keeps it,
        # and the file shows its band.
        _fw_click!(editor, backend, place("Bob"), 1.0)
        _fw_press!(editor, backend, KeyPress('x'; time = 2.0))
        @test shows("x")
        @test has_unsaved_edits(get_file_content(file)) === true
        edited = compute_file_text(file)
        write(path, "{\"name\": \"Carol\"}")
        @test _fw_wait_until(() -> shows("a.json changed on disk."), editor)
        @test !shows("Carol") && compute_file_text(file) == edited

        # Keep mine: the band goes, and the next save writes over the file.
        _fw_click!(editor, backend, place("Keep mine"), 3.0)
        @test state.band === nothing && !shows("changed on disk")
        _fw_press!(editor, backend, KeyDown(:s, ModifierKeys(ctrl = true); time = 4.0))
        @test read(path, String) == edited
        @test state.file_hash == hash(edited)

        # Load it: the file takes the file on disk, and the edit goes.
        _fw_click!(editor, backend, place("x"), 5.0)
        _fw_press!(editor, backend, KeyPress('y'; time = 6.0))
        @test has_unsaved_edits(get_file_content(file)) === true
        write(path, "{\"name\": \"Dave\"}")
        @test _fw_wait_until(() -> shows("a.json changed on disk."), editor)
        _fw_click!(editor, backend, place("Load it"), 7.0)
        @test shows("Dave") && state.band === nothing
        @test state.file_hash == compute_file_text_hash(path)
        # After the load, the selection names a part of the new document, and a key
        # at the caret edits it.
        @test is_valid_reference(editor.document, get_selection(editor.document))
        _fw_click!(editor, backend, place("Dave"), 8.0)
        _fw_press!(editor, backend, KeyPress('z'; time = 9.0))
        @test shows("z") && has_unsaved_edits(get_file_content(file)) === true
        foreach(step -> step(editor), editor.stop_steps)
    end
end
end

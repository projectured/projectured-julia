# Tests of the store of the watched files: the watcher reports a change of a file
# to the receiver of the file, and the receiver decides what it means. The file
# document is the receiver: a change reaches a file that has no edits, a save of the
# file is no change, and a file that has edits keeps them and shows its band. A file
# that a person does not edit is read again by the time and the size of its file. A
# file that a person edits keeps a history in its content, as the application keeps
# one, and the history tells its edits.

using ProjecturedKernel.ProjectionModule: PrinterContext

# A text file in a folder of its own, whose content keeps a history.
function _make_watched_text_file(text::AbstractString; wrap = UndoBuffer)
    folder = mktempdir()
    path = joinpath(folder, "watched.txt")
    write(path, text)
    (path, make_file_tab(path, wrap))
end

_get_watched_text(file) = getfield(get_wrapped_document(get_file_content(file)), :value)[]

# An edit through the history, as the projection of the history records one. An
# entry is a value, so each edit takes its text as its label: two equal entries
# would be one step.
function _edit_watched_text!(file, text)
    buffer = get_file_content(file)
    set_cell_value!(getfield(get_wrapped_document(buffer), :value), text)
    push_undo_entry!(buffer, UndoEntry(text, DoNothingOperation(), nothing))
end

# The read that a draw of a file asks for when a change is counted, run to its end with
# no editor: the work reads and parses the file, and the answer is stored.
function _read_file_text!(file)
    ensure_file_text_cell!(file)
    state = get_file_disk_state(file)
    state.read_count > state.loaded_count && wait_for_cell!(state.text.cell; editor = nothing)
    file
end

# Run frames of `editor` until `done()` holds, at most `seconds`.
function _run_frames_until(editor, done; seconds::Real = 30)
    deadline = time() + seconds
    while time() < deadline
        drain_operations!(editor)
        run_frame!(editor)
        done() && return true
        sleep(0.02)
    end
    false
end

# Draw the view as the frame of a window draws it: the print of a view demands the text
# of its file, in the evaluation of the editor.
_draw_file_view(editor, view) =
    run_with_evaluation_editor(editor) do
        length(print_document(FileViewToWidget(), nothing, view, PrinterContext()).output.children)
    end

# Whether `file` holds the text of every change that was reported.
_is_file_read(file) = get_file_disk_state(file).loaded_count >= get_file_disk_state(file).read_count

# The labels of the choices of the band of a file.
_get_band_labels(file) = String[first(choice) for choice in get_file_disk_state(file).band.choices]
_find_band_choice(file, label) = last(only(c for c in get_file_disk_state(file).band.choices if first(c) == label))

# A format that no extension names: an opener chooses it, as a store in a `.json`
# file is chosen. It holds its text in capitals and writes it in small letters.
struct _ShoutedFileFormat <: FileFormat end
const _ShoutedFile = File{_ShoutedFileFormat}
SerializationModule.get_file_format_extensions(::_ShoutedFileFormat) = ()
SerializationModule.get_file_format_domain(::_ShoutedFileFormat) = Document
SerializationModule.parse_document_string(::_ShoutedFileFormat, string::AbstractString) =
    PrimitiveString(uppercase(String(string)))
SerializationModule.make_document_string(::_ShoutedFileFormat, document) =
    lowercase(something(getfield(document, :value)[], ""))

# A format that a person does not edit, as a result file of a run is: it reads its
# file itself and says only its size, and it notes the task of each read, so a test
# sees that the drain reads none of it.
struct _ReadOnlyProbeFileFormat <: FileFormat end
const _ReadOnlyProbeFile = File{_ReadOnlyProbeFileFormat}
const _READ_ONLY_PROBE_READERS = Task[]
const _READ_ONLY_PROBE_LOCK = ReentrantLock()
SerializationModule.get_file_format_extensions(::_ReadOnlyProbeFileFormat) = ()
SerializationModule.get_file_format_domain(::_ReadOnlyProbeFileFormat) = Document
SerializationModule.is_editable_file_format(::_ReadOnlyProbeFileFormat) = false
function SerializationModule.read_file_content(::_ReadOnlyProbeFileFormat, path::AbstractString)
    lock(() -> push!(_READ_ONLY_PROBE_READERS, current_task()), _READ_ONLY_PROBE_LOCK)
    PrimitiveString(string(filesize(path), " bytes"))
end

# Wait until the store holds a change, for at most `seconds`.
# The watcher has taken the last stamp of each watched file, so a further event of the
# same write marks nothing.
function _wait_for_file_change(store::FileChangeStore; seconds::Real = 10.0)
    deadline = time() + seconds
    while time() < deadline
        if lock(() -> !isempty(store.changed) &&
                      all(w -> w.stamp == compute_file_stamp(w.path), store.files), store.lock)
            return true
        end
        sleep(0.05)
    end
    false
end

# A receiver that watches folders, and notes each folder that a drain reports.
struct _FolderChangeProbe
    folders::Vector{String}
end
ProjecturedPlatform.FileChangeModule.receive_folder_change!(editor, probe::_FolderChangeProbe, folder) =
    (push!(probe.folders, folder); true)

# Wait until the store holds a change of a watched folder, for at most `seconds`.
function _wait_for_folder_change(store::FileChangeStore; seconds::Real = 10.0)
    deadline = time() + seconds
    while time() < deadline
        lock(() -> !isempty(store.changed_folders), store.lock) && return true
        sleep(0.05)
    end
    false
end

function test_file_change_store()
    @testset "file change store" begin
        @testset "a receiver that watches a folder learns that an entry came or went" begin
            store = FileChangeStore()
            try
                folder = mktempdir()
                receiver = _FolderChangeProbe(String[])
                @test watch_folder!(folder; store, receiver)
                @test is_folder_watched(folder; store) && is_folder_watched(folder * "/"; store, receiver)
                write(joinpath(folder, "new.txt"), "x")
                @test _wait_for_folder_change(store)
                @test drain_file_changes!(; store) == 1
                @test receiver.folders == [folder]
                # A second receiver shares the watcher of the folder.
                other = _FolderChangeProbe(String[])
                @test watch_folder!(folder; store, receiver = other)
                @test length(store.watchers) == 1
                unwatch_folder!(folder; store, receiver)
                @test !is_folder_watched(folder; store, receiver) && is_folder_watched(folder; store)
                rm(joinpath(folder, "new.txt"))
                @test _wait_for_folder_change(store)
                @test drain_file_changes!(; store) == 1
                @test other.folders == [folder] && receiver.folders == [folder]
                # The watcher stops when nothing watches the folder.
                unwatch_folder!(folder; store, receiver = other)
                @test isempty(store.watchers)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "a store starts no more watchers of folders than its limit" begin
            store = FileChangeStore(; watch_limit = 1)
            (first_folder, second_folder) = (mktempdir(), mktempdir())
            receiver = _FolderChangeProbe(String[])
            @test watch_folder!(first_folder; store, receiver)
            @test !watch_folder!(second_folder; store, receiver)
            # A folder that is watched already costs no new watcher.
            @test watch_folder!(first_folder; store, receiver = _FolderChangeProbe(String[]))
            @test !watch_folder!(joinpath(first_folder, "missing"); store, receiver)
            close_file_change_store!(store)
            @test isempty(store.watchers) && isempty(store.folders)
        end

        @testset "a change of a file reaches a file that has no edits" begin
            store = FileChangeStore()
            try
                (path, file) = _make_watched_text_file("one\n")
                @test get_file_disk_state(file).file_hash == hash("one\n")
                watch_document_file!(file; store)
                @test is_document_file_watched(file; store)
                write(path, "two\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                # The watch read nothing: the file counts the change, and reads the file when a
                # view of it is drawn.
                @test get_file_disk_state(file).read_count == 1 && _get_watched_text(file) == "one"
                _read_file_text!(file)
                @test _get_watched_text(file) == "two"
                @test get_file_disk_state(file).file_hash == hash("two\n") && get_file_disk_state(file).band === nothing
                # A file written at once, by a rename over it, is seen too.
                temporary = joinpath(dirname(path), "watched.tmp")
                write(temporary, "three\n")
                mv(temporary, path; force = true)
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                _read_file_text!(file)
                @test _get_watched_text(file) == "three"
                unwatch_document_file!(file; store)
                @test !is_document_file_watched(file; store)
                @test isempty(store.watchers)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "a save of the file is no change" begin
            store = FileChangeStore()
            try
                (path, file) = _make_watched_text_file("one\n")
                watch_document_file!(file; store)
                _edit_watched_text!(file, "saved\n")
                @test evaluate_operation(nothing, SaveFileOperation(file)) === true
                @test read(path, String) == "saved\n\n"
                @test get_file_disk_state(file).file_hash == hash("saved\n\n")
                @test _wait_for_file_change(store)
                # The file on disk has the time and the size of the save, so the file counts no
                # change and reads nothing: a count prints the page of the file again.
                read_count = get_file_disk_state(file).read_count
                @test (@test_logs drain_file_changes!(; store)) == 0
                @test get_file_disk_state(file).read_count == read_count
                @test _get_watched_text(file) == "saved\n" && get_file_disk_state(file).band === nothing
                # Another program writes the same text: the file counts it, and the read finds the
                # hash of the file, so nothing changes and nothing is logged.
                write(path, "saved\n\n")
                @test _wait_for_file_change(store)
                @test (@test_logs drain_file_changes!(; store)) == 1
                @test (@test_logs _read_file_text!(file)) === file
                @test _get_watched_text(file) == "saved\n" && get_file_disk_state(file).band === nothing
                @test get_file_disk_state(file).file_hash == hash("saved\n\n") && _is_file_read(file)
                # After the save, a change of another program reaches it again.
                write(path, "theirs\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                _read_file_text!(file)
                @test _get_watched_text(file) == "theirs"
                unwatch_document_file!(file; store)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "a file that has edits keeps them, and its band offers the file" begin
            store = FileChangeStore()
            try
                (path, file) = _make_watched_text_file("one\n")
                watch_document_file!(file; store)
                _edit_watched_text!(file, "mine\n")
                write(path, "theirs\n")
                @test _wait_for_file_change(store)
                @test (@test_logs drain_file_changes!(; store)) == 1
                _read_file_text!(file)
                @test _get_watched_text(file) == "mine\n"
                @test get_file_disk_state(file).band.message == "watched.txt changed on disk."
                @test _get_band_labels(file) == ["Load it", "Keep mine"]
                # The same time and size is no change.
                get_file_disk_state(file).band = nothing
                FileChangeModule._mark_changed_files!(store, dirname(path))
                @test isempty(store.changed) && drain_file_changes!(; store) == 0
                @test get_file_disk_state(file).band === nothing
                # Keep mine: the file takes the file on disk as its own, so a save writes.
                write(path, "theirs again\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                _read_file_text!(file)
                keep = _find_band_choice(file, "Keep mine")
                @test keep isa KeepFileEditsOperation
                evaluate_operation(nothing, keep)
                @test get_file_disk_state(file).band === nothing && get_file_disk_state(file).file_hash == hash("theirs again\n")
                # A report of the file that the file knows already is no change and logs nothing.
                lock(() -> push!(store.changed, abspath(path)), store.lock)
                @test (@test_logs drain_file_changes!(; store)) == 0
                @test (@test_logs _read_file_text!(file)) === file
                @test get_file_disk_state(file).band === nothing && _get_watched_text(file) == "mine\n"
                @test evaluate_operation(nothing, SaveFileOperation(file)) === true
                @test read(path, String) == "mine\n\n"
                # Load it: the file takes the document that the read found.
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                @test (@test_logs _read_file_text!(file)) === file
                @test get_file_disk_state(file).band === nothing
                _edit_watched_text!(file, "mine again\n")
                write(path, "last\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                _read_file_text!(file)
                evaluate_operation(nothing, _find_band_choice(file, "Load it"))
                @test _get_watched_text(file) == "last"
                @test get_file_disk_state(file).band === nothing && get_file_disk_state(file).file_hash == hash("last\n")
                unwatch_document_file!(file; store)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "a file that keeps no history shows its band" begin
            store = FileChangeStore()
            try
                (path, file) = _make_watched_text_file("one\n"; wrap = identity)
                watch_document_file!(file; store)
                write(path, "theirs\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                _read_file_text!(file)
                @test _get_watched_text(file) == "one"
                @test _get_band_labels(file) == ["Load it", "Keep mine"]
                unwatch_document_file!(file; store)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "the file is the receiver of its own watch" begin
            store = FileChangeStore()
            try
                (path, file) = _make_watched_text_file("one\n")
                watch_document_file!(file; store)
                @test only(store.files).receiver === file
                write(path, "theirs\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                _read_file_text!(file)
                @test _get_watched_text(file) == "theirs"
                unwatch_document_file!(file; store)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "the save of a file checks the disk first" begin
            (path, file) = _make_watched_text_file("one\n")
            _edit_watched_text!(file, "mine\n")
            write(path, "theirs\n")
            # A newer file on disk: the file shows its band and writes nothing.
            @test evaluate_operation(nothing, SaveFileOperation(file)) === false
            @test read(path, String) == "theirs\n"
            @test _get_band_labels(file) == ["Load it", "Keep mine"]
            # Keep mine writes over it.
            evaluate_operation(nothing, _find_band_choice(file, "Keep mine"))
            @test read(path, String) == "mine\n\n"
            @test get_file_disk_state(file).band === nothing && get_file_disk_state(file).file_hash == hash("mine\n\n")
            # Load it reads the file on disk now.
            write(path, "newer\n")
            @test evaluate_operation(nothing, SaveFileOperation(file)) === false
            evaluate_operation(nothing, _find_band_choice(file, "Load it"))
            @test _get_watched_text(file) == "newer"
            @test get_file_disk_state(file).band === nothing && get_file_disk_state(file).file_hash == hash("newer\n")
            # A history in the file adds no step for a save and a keep.
            @test make_inverse_operation(nothing, SaveFileOperation(file)) isa DoNothingOperation
            @test make_inverse_operation(nothing, KeepFileEditsOperation(file, hash(""))) isa DoNothingOperation
        end

        @testset "a save of a holder writes only the holder, and a held file keeps its hash, its band and its edits" begin
            (held_path, held) = _make_watched_text_file("one\n")
            _edit_watched_text!(held, "mine\n")
            held_state = get_file_disk_state(held)
            held_state.band = FileBand(message = "watched.txt changed on disk.")
            held_hash = held_state.file_hash
            folder = dirname(held_path)
            holder_path = joinpath(folder, "work.pred")
            @test save_file!(PredFile(holder_path, Dashboard("work")), folder)
            holder = make_file_tab(holder_path, UndoBuffer)
            dashboard = get_wrapped_document(get_file_content(holder))
            push!(dashboard.cards, DashboardCard("notes", held))
            @test evaluate_operation(nothing, SaveFileOperation(holder)) === true
            @test occursin("content = file(\"watched.txt\")", read(holder_path, String))
            @test sort(readdir(folder)) == ["watched.txt", "work.pred"]
            @test read(held_path, String) == "one\n"
            @test held_state.file_hash == held_hash && held_state.band !== nothing
            @test _get_watched_text(held) == "mine\n"
        end

        @testset "the feed drains the store, and a change wakes the editor" begin
            store = FileChangeStore()
            try
                feed = FileChangeFeed(; store)
                woken = Threads.Atomic{Int}(0)
                attach_wake_callback!(feed, () -> Threads.atomic_add!(woken, 1))
                (path, file) = _make_watched_text_file("one\n")
                watch_document_file!(file; store)
                write(path, "two\n")
                @test _wait_for_file_change(store)
                # The watcher wakes the editor after it marks the change.
                deadline = time() + 10.0
                while woken[] < 1 && time() < deadline
                    sleep(0.01)
                end
                @test woken[] >= 1
                @test drain_changes!(feed, nothing) == 1
                _read_file_text!(file)
                @test _get_watched_text(file) == "two"
                @test drain_changes!(feed, nothing) == 0
                unwatch_document_file!(file; store)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "a file type that an opener chose reads its own text again" begin
            store = FileChangeStore()
            try
                folder = mktempdir()
                path = joinpath(folder, "note.txt")
                write(path, "hello\n")
                file = _ShoutedFile(path, UndoBuffer(PrimitiveString("HELLO\n")))
                @test compute_file_text(file) == "hello\n\n"
                watch_document_file!(file; store)
                write(path, "bye\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                _read_file_text!(file)
                # Read by its own type, not by the text file that `.txt` names.
                @test get_wrapped_document(get_file_content(file)) isa PrimitiveString
                @test getfield(get_wrapped_document(get_file_content(file)), :value)[] == "BYE"
                unwatch_document_file!(file; store)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "a file that a person does not edit is read again by its stamp" begin
            store = FileChangeStore()
            try
                path = joinpath(mktempdir(), "results.vec")
                write(path, "12345")
                file = _ReadOnlyProbeFile(path, read_file_content(_ReadOnlyProbeFileFormat(), path))
                watch_document_file!(file; store)
                lock(() -> empty!(_READ_ONLY_PROBE_READERS), _READ_ONLY_PROBE_LOCK)
                write(path, "1234567890")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                # The watch and the drain read nothing; the file reads by its own type.
                @test isempty(lock(() -> copy(_READ_ONLY_PROBE_READERS), _READ_ONLY_PROBE_LOCK))
                @test getfield(get_file_content(file), :value)[] == "5 bytes"
                _read_file_text!(file)
                @test getfield(get_file_content(file), :value)[] == "10 bytes"
                @test !isempty(lock(() -> copy(_READ_ONLY_PROBE_READERS), _READ_ONLY_PROBE_LOCK))
                # The same time and size is no change.
                FileChangeModule._mark_changed_files!(store, dirname(path))
                @test drain_file_changes!(; store) == 0
                # A save writes nothing of it.
                evaluate_operation(nothing, SaveFileOperation(file))
                @test read(path, String) == "1234567890"
                # A new file of the type reads no text for a hash.
                @test get_file_disk_state(_ReadOnlyProbeFile(path, read_file_content(_ReadOnlyProbeFileFormat(), path))).file_hash === nothing
                unwatch_document_file!(file; store)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "F5 on a file that a person does not edit takes the hash of its time and size" begin
            path = joinpath(mktempdir(), "results.vec")
            write(path, "12345")
            file = _ReadOnlyProbeFile(path, read_file_content(_ReadOnlyProbeFileFormat(), path))
            write(path, "1234567890")
            evaluate_operation(nothing, ReloadFileOperation(file))
            @test getfield(get_file_content(file), :value)[] == "10 bytes"
            state = get_file_disk_state(file)
            @test state.file_hash == hash(compute_file_stamp(path)) && state.file_stamp == compute_file_stamp(path)
            @test state.file_hash != compute_file_text_hash(path)
            # A file that a person edits takes the hash of its text.
            text_path = joinpath(mktempdir(), "edited.txt")
            write(text_path, "one\n")
            text_file = make_file_tab(text_path)
            evaluate_operation(nothing, ReloadFileOperation(text_file))
            @test get_file_disk_state(text_file).file_hash == compute_file_text_hash(text_path)
        end

        @testset "a folder with no notification is polled" begin
            store = FileChangeStore(; poll_interval = 0.05)
            try
                (path, file) = _make_watched_text_file("one\n")
                folder = dirname(path)
                # The folder is marked as polled before the watch, as a folder of a
                # file system with no notification is.
                lock(() -> store.watchers[folder] = :poll, store.lock)
                watch_document_file!(file; store)
                errormonitor(Threads.@spawn FileChangeModule._poll_folder(store, folder))
                sleep(0.3)
                write(path, "a longer text\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                _read_file_text!(file)
                @test _get_watched_text(file) == "a longer text"
                unwatch_document_file!(file; store)
                @test isempty(store.watchers)
            finally
                close_file_change_store!(store)
            end
        end

        @testset "each editor watches in the store of its own feed, and no editor watches nothing" begin
            make_watching_editor() = Editor(PrimitiveString("x"), IdentityProjection(); backend = HeadlessBackend(),
                                            devices = Device[], feeds = Feed[FileChangeFeed()])
            first_editor, second_editor = make_watching_editor(), make_watching_editor()
            try
                first_store = get_session_file_change_store(; editor = first_editor)
                @test first_store === only(first_editor.feeds[k] for k in eachindex(first_editor.feeds)
                                           if first_editor.feeds[k] isa FileChangeFeed).store
                @test get_session_file_change_store(; editor = second_editor) !== first_store
                # With no editor, a new store that nothing keeps.
                @test get_session_file_change_store(; editor = nothing) !== get_session_file_change_store(; editor = nothing)
                (path, file) = _make_watched_text_file("one\n")
                tab = file
                # A watch with no editor of the evaluation does nothing.
                @test watch_document_file!(tab) === tab
                @test !is_document_file_watched(tab; store = first_store)
                # In the evaluation of an editor, the store of its feed.
                run_with_evaluation_editor(first_editor) do
                    watch_document_file!(tab)
                    @test is_document_file_watched(tab)
                end
                @test is_document_file_watched(tab; store = first_store)
                @test !is_document_file_watched(tab; store = get_session_file_change_store(; editor = second_editor))
                # The close of a store stops its watchers and forgets its files.
                close_file_change_store!(first_store)
                @test isempty(first_store.watchers) && !is_document_file_watched(tab; store = first_store)
            finally
                close_file_change_store!(get_session_file_change_store(; editor = first_editor))
                close_file_change_store!(get_session_file_change_store(; editor = second_editor))
            end
        end

        @testset "a file that a tab shows watches its file while the tab is open" begin
            editor = Editor(PrimitiveString("x"), IdentityProjection(); backend = HeadlessBackend(),
                            devices = Device[], feeds = Feed[FileChangeFeed()],
                            parts = Any[ProjecturedPlatform.DomainModule.DocumentHolders(),
                                        FileFormatModule._make_open_file_list()])
            try
                store = get_session_file_change_store(; editor)
                (path, file) = _make_watched_text_file("one\n")
                tab = PaneTab("watched.txt", WidgetScrollPane(file))
                evaluate_operation(editor, AcquireDocumentOperation(tab))
                @test is_document_file_watched(file; store)
                @test only(store.files).receiver === file
                evaluate_operation(editor, ReleaseDocumentOperation(tab))
                @test !is_document_file_watched(file; store)
                # The view of a file watches the file as its receiver.
                view_tab = PaneTab("watched.txt", make_file_view(file))
                evaluate_operation(editor, AcquireDocumentOperation(view_tab))
                @test only(store.files).receiver === file
                evaluate_operation(editor, ReleaseDocumentOperation(view_tab))
                @test !is_document_file_watched(file; store)
                # An editor with no file change feed watches nothing.
                plain = Editor(PrimitiveString("x"), IdentityProjection(); backend = HeadlessBackend(), devices = Device[],
                               parts = Any[ProjecturedPlatform.DomainModule.DocumentHolders(),
                                           FileFormatModule._make_open_file_list()])
                evaluate_operation(plain, AcquireDocumentOperation(tab))
                @test !is_document_file_watched(file; store)
            finally
                close_file_change_store!(get_session_file_change_store(; editor))
            end
        end

        @testset "a view holds the file that it shows, where nothing else acquires the file" begin
            editor = Editor(PrimitiveString("x"), IdentityProjection(); backend = HeadlessBackend(),
                            devices = Device[], feeds = Feed[FileChangeFeed()],
                            parts = Any[ProjecturedPlatform.DomainModule.DocumentHolders(),
                                        FileFormatModule._make_open_file_list()])
            try
                store = get_session_file_change_store(; editor)
                (path, file) = _make_watched_text_file("one\n")
                # A holder of the view alone, as the navigator of an explorer is.
                view = make_file_view(file)
                evaluate_operation(editor, AcquireDocumentOperation(view))
                @test is_document_held(editor, file)
                @test only(store.files).receiver === file
                evaluate_operation(editor, ReleaseDocumentOperation(view))
                @test !is_document_held(editor, file)
                @test !is_document_file_watched(file; store)
            finally
                close_file_change_store!(get_session_file_change_store(; editor))
            end
        end

        @testset "a tab and a card show one file, each with a view of its own" begin
            folder = mktempdir()
            path = joinpath(folder, "shared.txt")
            write(path, "one\n")
            dashboard = Dashboard("Study")
            editor = build_editor(dashboard, NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                  backend = HeadlessBackend(), devices = Device[], window = false, tabs = true,
                                  appearance = false, settings = Settings(), file_change = true)
            try
                run_frame!(editor)
                store = get_session_file_change_store(; editor)
                evaluate_operation(editor, AcquireDocumentOperation(dashboard))
                tab = open_file!(path; editor)
                run_frame!(editor)
                file = find_open_file_document(path; editor)
                tab_view = get_document(tab).content
                @test file isa FileDocument && tab_view isa FileView && tab_view.file === file
                cards = ReferencedDocument(dashboard.cards, annotate_reference_types(
                    editor.document, extend_reference(strip_reference_types(find_document_path(editor.document, dashboard)),
                                                      FieldReferenceStep("cards"))))
                insert_elements!(cards, 1, Any[DashboardCard("Shared", file)]; editor)
                card_view = dashboard.cards[1].content_view.view
                @test card_view isa FileView && card_view !== tab_view && card_view.file === file
                # One file has one watch, and each place has a scroll pane of its own over
                # the one file.
                @test only(store.files).receiver === file
                @test card_view.scroll !== tab_view.scroll
                @test card_view.scroll.content === file && tab_view.scroll.content === file
                tab_view.scroll.scroll_position = Point2D(0, -40)
                @test tab_view.scroll.scroll_position.y[] == -40
                @test card_view.scroll.scroll_position.y[] == 0
                # An open of the file finds the tab that shows it through its view.
                @test get_document(open_file!(path; editor)) === get_document(tab)
                # A rewrite loads the file once, and both views show it.
                shown_children(view) = length(print_document(FileViewToWidget(), nothing, view, PrinterContext()).output.children)
                write(path, "two\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                @test _run_frames_until(editor, () -> _is_file_read(file))
                @test _get_watched_text(file) == "two" && get_file_disk_state(file).band === nothing
                @test shown_children(tab_view) == 1 && shown_children(card_view) == 1
                # After an edit the next rewrite shows the band above the file, in both views.
                _edit_watched_text!(file, "mine\n")
                write(path, "three\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; store) == 1
                @test _run_frames_until(editor, () -> _is_file_read(file))
                @test get_file_disk_state(file).band isa FileBand && _get_watched_text(file) == "mine\n"
                @test shown_children(tab_view) == 2 && shown_children(card_view) == 2
            finally
                foreach(step -> step(editor), editor.stop_steps)
            end
        end

        @testset "a tab pane with no explorer shows a file that a program rewrites" begin
            folder = mktempdir()
            path = joinpath(folder, "rewritten.txt")
            write(path, "one\n")
            editor = build_editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                  backend = HeadlessBackend(), devices = Device[], window = false, tabs = true,
                                  appearance = false, settings = Settings(), file_change = true)
            try
                run_frame!(editor)
                store = get_session_file_change_store(; editor)
                tab = open_file!(path; editor)
                run_frame!(editor)
                view = get_document(tab).content
                file = find_open_file_document(path; editor)
                @test view isa FileView && view.file === file
                # The file document is the receiver of the watch, and nothing else is.
                @test only(store.files).receiver === file
                @test get_file_disk_state(file).file_hash == hash("one\n")
                # A rewrite reaches the file, and the tab shows the new text with no band.
                write(path, "two\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; editor) == 1
                # A draw of the view demands the text, and a task reads the file after the frame.
                _draw_file_view(editor, view)
                @test _run_frames_until(editor, () -> _is_file_read(file))
                @test _get_watched_text(file) == "two" && get_file_disk_state(file).band === nothing
                @test length(print_document(FileViewToWidget(), nothing, view, PrinterContext()).output.children) == 1
                # The person types a letter, and the next rewrite shows the band.
                _edit_watched_text!(file, "two x\n")
                @test has_unsaved_edits(get_file_content(file)) === true
                write(path, "three\n")
                @test _wait_for_file_change(store)
                @test drain_file_changes!(; editor) == 1
                _draw_file_view(editor, view)
                @test _run_frames_until(editor, () -> _is_file_read(file))
                @test get_file_disk_state(file).band isa FileBand && _get_watched_text(file) == "two x\n"
                @test length(print_document(FileViewToWidget(), nothing, view, PrinterContext()).output.children) == 2
                @test any(condition -> condition.name === :conflict,
                        ProjecturedPlatform.DomainModule.get_document_decoration(file).conditions)
            finally
                foreach(step -> step(editor), editor.stop_steps)
            end
        end

        @testset "each file that an editor with no settings makes keeps a history" begin
            folder = mktempdir()
            tab_path = joinpath(folder, "tab.txt")
            card_path = joinpath(folder, "card.txt")
            write(tab_path, "one\n")
            write(card_path, "one\n")
            editor = build_editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                  backend = HeadlessBackend(), devices = Device[], window = false, tabs = true,
                                  appearance = false, settings = false, file_change = true)
            try
                run_frame!(editor)
                @test ProjecturedPlatform.SettingsManagingModule.find_editor_settings(; editor) === nothing
                # The open of a tab and the document that a card gets each have a history of
                # the default length, so each says whether the person edited the file.
                open_file!(tab_path; editor)
                run_frame!(editor)
                tab_file = find_open_file_document(tab_path; editor)
                card_file = open_file_document!(card_path; editor)
                for file in (tab_file, card_file)
                    history = get_file_content(file)
                    @test history isa UndoBuffer
                    @test history.capacity == ProjecturedPlatform.UndoModule.HistorySettings().undo_capacity
                    @test has_unsaved_edits(history) === false
                end
            finally
                foreach(step -> step(editor), editor.stop_steps)
            end
        end

        @testset "a file that is released and held again reads the change at its next draw" begin
            path = joinpath(mktempdir(), "shared.txt")
            write(path, "one\n")
            file = make_file_tab(path, UndoBuffer)
            view = make_file_view(file)
            editor = build_editor(view, NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                  backend = HeadlessBackend(), devices = Device[], window = false, tabs = false,
                                  appearance = false, settings = false, file_change = true)
            try
                store = get_session_file_change_store(; editor)
                state = get_file_disk_state(file)
                run_frame!(editor)
                evaluate_operation(editor, AcquireDocumentOperation(view))
                # A file that was read when it was made asks for no read when it is drawn.
                _run_frames_until(editor, () -> false; seconds = 0.5)
                @test state.read_count == 0 && isempty(get_background_work_store(editor).records)
                evaluate_operation(editor, ReleaseDocumentOperation(view))
                @test !is_document_file_watched(file; store)
                write(path, "two\n")
                # The file changed while no one held it, so it counts the change when it is
                # held again, and reads it when it is drawn.
                evaluate_operation(editor, AcquireDocumentOperation(view))
                @test state.read_count == 1 && state.loaded_count == 0 && _get_watched_text(file) == "one"
                @test _run_frames_until(editor, () -> state.loaded_count == 1)
                @test _get_watched_text(file) == "two" && state.file_hash == hash("two\n")
                @test any(record -> record.description == "the text of a file", get_background_work_store(editor).records)
                evaluate_operation(editor, ReleaseDocumentOperation(view))
            finally
                foreach(step -> step(editor), editor.stop_steps)
            end
        end

        @testset "a file that a dashboard holds and nothing draws reads nothing until a view of it is drawn" begin
            folder = mktempdir()
            files = FileDocument[]
            for k in 1:40
                path = joinpath(folder, "page$k.txt")
                write(path, "one $k\n")
                push!(files, make_file_tab(path, UndoBuffer))
            end
            dashboard = Dashboard("Study", Any[DashboardCard("Page $k", files[k]) for k in 1:40])
            # The root of the editor shows no card, as the part of a dashboard below the
            # screen shows none: the cards are held and not drawn.
            editor = build_editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                  backend = HeadlessBackend(), devices = Device[], window = false, tabs = false,
                                  appearance = false, settings = false, file_change = true)
            try
                store = get_session_file_change_store(; editor)
                run_frame!(editor)
                evaluate_operation(editor, AcquireDocumentOperation(dashboard))
                @test all(file -> is_document_file_watched(file; store), files)
                for k in 1:40
                    write(joinpath(folder, "page$k.txt"), "two $k\n")
                end
                deadline = time() + 20.0
                taken = 0
                while taken < 40 && time() < deadline
                    taken += drain_file_changes!(; editor, store)
                    sleep(0.05)
                end
                @test all(file -> get_file_disk_state(file).read_count == 1, files)
                _run_frames_until(editor, () -> false; seconds = 1.0)
                @test isempty(get_background_work_store(editor).records)
                @test all(k -> _get_watched_text(files[k]) == "one $k", 1:40)
                # A draw of the views of two cards reads those two files, and no other.
                for k in (3, 17)
                    _draw_file_view(editor, dashboard.cards[k].content_view.view)
                end
                @test _run_frames_until(editor, () -> _is_file_read(files[3]) && _is_file_read(files[17]))
                @test _get_watched_text(files[3]) == "two 3" && _get_watched_text(files[17]) == "two 17"
                @test count(_is_file_read, files) == 2
                @test all(k -> _get_watched_text(files[k]) == "one $k", setdiff(1:40, (3, 17)))
                evaluate_operation(editor, ReleaseDocumentOperation(dashboard))
            finally
                foreach(step -> step(editor), editor.stop_steps)
            end
        end

        @testset "a file that is not read yet refuses a save, and reads at its first draw" begin
            path = joinpath(mktempdir(), "later.txt")
            write(path, "on disk\n")
            file = make_unread_file(path, UndoBuffer)
            state = get_file_disk_state(file)
            @test state.loaded_count < 0 && state.file_hash === nothing && _get_watched_text(file) == ""
            @test evaluate_operation(nothing, SaveFileOperation(file)) === false
            @test read(path, String) == "on disk\n"
            view = make_file_view(file)
            editor = build_editor(view, NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                  backend = HeadlessBackend(), devices = Device[], window = false, tabs = false,
                                  appearance = false, settings = false, file_change = true)
            try
                run_frame!(editor)
                evaluate_operation(editor, AcquireDocumentOperation(view))
                @test _run_frames_until(editor, () -> state.loaded_count >= 0)
                @test _get_watched_text(file) == "on disk" && state.file_hash == hash("on disk\n")
                _edit_watched_text!(file, "mine\n")
                @test evaluate_operation(nothing, SaveFileOperation(file)) === true
                @test read(path, String) == "mine\n\n"
                evaluate_operation(editor, ReleaseDocumentOperation(view))
            finally
                foreach(step -> step(editor), editor.stop_steps)
            end
        end

        @testset "a reload of a holder gives each file(…) the file document of the editor, and reads no held file" begin
            # The test finds the read of a file by its name in the record of the work, which
            # keeps each input as a text of at most 80 characters, the path first. So the files
            # lie in a folder of a short path, and not in the temporary folder of the run,
            # which can be long enough to cut the name.
            root = mktempdir(Sys.iswindows() ? tempdir() : "/tmp")
            try
                paths = Dict(name => joinpath(root, name) for name in ("a.txt", "b.txt", "h.pred"))
                write(paths["a.txt"], "a on disk\n")
                write(paths["b.txt"], "b on disk\n")
                make_card(title, name) = DashboardCard(title, TextFile(name, "x"))
                @test save_file!(PredFile(paths["h.pred"], Dashboard("one", Any[make_card("A", "a.txt")])), root)
                holder = make_file_tab(paths["h.pred"], UndoBuffer)
                view = make_file_view(holder)
                editor = build_editor(view, NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                      backend = HeadlessBackend(), devices = Device[], window = false, tabs = false,
                                      appearance = false, settings = false, file_change = true)
                try
                    store = get_session_file_change_store(; editor)
                    run_frame!(editor)
                    get_dashboard() = get_wrapped_document(get_file_content(holder))
                    is_leaf(node) = node isa SerializationModule.PredReference
                    find_leaves() = search_documents(get_dashboard(), is_leaf)
                    # The first load is an open of the editor.
                    evaluate_operation(editor, ReloadFileOperation(holder))
                    evaluate_operation(editor, AcquireDocumentOperation(view))
                    a_file = get_dashboard().cards[1].content
                    @test a_file isa TextFile && get_file_disk_state(a_file).loaded_count < 0 && isempty(find_leaves())
                    @test find_open_file_document(paths["a.txt"]; editor) === a_file
                    # Another program rewrites the holder: another title, the held path of before and a new one.
                    @test save_file!(PredFile(paths["h.pred"], Dashboard("two", Any[make_card("A", "a.txt"),
                                                                                  make_card("B", "b.txt")])), root)
                    @test _wait_for_file_change(store)
                    @test drain_file_changes!(; editor) == 1
                    _draw_file_view(editor, view)
                    @test _run_frames_until(editor, () -> _is_file_read(holder))
                    @test get_dashboard().title == "two" && length(get_dashboard().cards) == 2
                    @test get_dashboard().cards[1].content === a_file
                    b_file = get_dashboard().cards[2].content
                    @test b_file isa TextFile && get_filename(b_file) == paths["b.txt"]
                    @test get_file_disk_state(b_file).loaded_count < 0 && isempty(find_leaves())
                    @test find_open_file_document(paths["b.txt"]; editor) === b_file
                    # The card of b.txt has no view yet, so the first draw of the file asks for its read
                    # (D14). The reload of the holder adds no read of it.
                    @test _run_frames_until(editor, () -> get_file_disk_state(b_file).loaded_count >= 0)
                    count_reads() = count(record -> occursin("b.txt", string(record)),
                                          get_background_work_store(editor).records)
                    reads = count_reads()
                    @test reads == 1
                    @test get_file_disk_state(b_file).read_count == 0
                    # The load moves the hold of the holder to its new dashboard, so the new card
                    # holds the file of b.txt and its file is watched.
                    @test is_document_held(editor, b_file) && is_document_file_watched(b_file; store)
                    # F5 gives the same.
                    @test save_file!(PredFile(paths["h.pred"], Dashboard("three", Any[make_card("B", "b.txt"),
                                                                                    make_card("A", "a.txt")])), root)
                    evaluate_operation(editor, ReloadFileOperation(holder))
                    @test count_reads() == reads
                    @test get_dashboard().title == "three" && isempty(find_leaves())
                    @test get_dashboard().cards[1].content === b_file && get_dashboard().cards[2].content === a_file
                    evaluate_operation(editor, ReleaseDocumentOperation(view))
                    # With no editor, a reload keeps each reference.
                    alone = make_file_tab(paths["h.pred"], UndoBuffer)
                    evaluate_operation(nothing, ReloadFileOperation(alone))
                    @test all(card -> is_leaf(card.content), get_wrapped_document(get_file_content(alone)).cards)
                finally
                    foreach(step -> step(editor), editor.stop_steps)
                end
            finally
                rm(root; recursive = true, force = true)
            end
        end

        @testset "two files that hold each other get each other's file document" begin
            root = mktempdir()
            try
                first_path, second_path = joinpath(root, "first.pred"), joinpath(root, "second.pred")
                first_dashboard, second_dashboard = Dashboard("first", Any[]), Dashboard("second", Any[])
                first_file, second_file = PredFile(first_path, first_dashboard), PredFile(second_path, second_dashboard)
                push!(first_dashboard.cards, DashboardCard("to second", second_file))
                push!(second_dashboard.cards, DashboardCard("to first", first_file))
                @test save_file!(first_file, root) && save_file!(second_file, root)
                tab_file = make_file_tab(first_path, UndoBuffer)
                view = make_file_view(tab_file)
                # The window shows neither file: a cycle of files that hold each other has no end to print.
                editor = build_editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                      backend = HeadlessBackend(), devices = Device[], window = false, tabs = false,
                                      appearance = false, settings = false, file_change = true)
                try
                    run_frame!(editor)
                    evaluate_operation(editor, ReloadFileOperation(tab_file))
                    evaluate_operation(editor, AcquireDocumentOperation(view))
                    # The open of the first reads the first only.
                    held_second = get_wrapped_document(get_file_content(tab_file)).cards[1].content
                    @test held_second isa PredFile && get_file_disk_state(held_second).loaded_count < 0
                    # A view draws the card of the second, and its read gives the slot of the first the tab.
                    second_view = make_file_view(held_second)
                    evaluate_operation(editor, AcquireDocumentOperation(second_view))
                    _draw_file_view(editor, second_view)
                    @test _run_frames_until(editor, () -> _is_file_read(held_second))
                    @test get_wrapped_document(get_file_content(held_second)).cards[1].content === tab_file
                    evaluate_operation(editor, ReleaseDocumentOperation(second_view))
                    evaluate_operation(editor, ReleaseDocumentOperation(view))
                finally
                    foreach(step -> step(editor), editor.stop_steps)
                end
            finally
                rm(root; recursive = true, force = true)
            end
        end

        @testset "a load keeps the selection where it can, and makes the editor no fault" begin
            folder = mktempdir()
            path = joinpath(folder, "work.pred")
            card(title) = DashboardCard(title, PrimitiveString(title))
            @test save_file!(PredFile(path, Dashboard("work", Any[card("one"), card("two"), card("three")])), folder)
            file = make_file_tab(path, UndoBuffer)
            view = make_file_view(file)
            editor = build_editor(view, NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                  backend = HeadlessBackend(), devices = Device[], window = false, tabs = false,
                                  appearance = false, settings = false, file_change = true,
                                  fault_log = true)
            try
                store = get_session_file_change_store(; editor)
                run_frame!(editor)
                evaluate_operation(editor, AcquireDocumentOperation(view))
                get_dashboard() = get_wrapped_document(get_file_content(file))
                # The caret is in the third card.
                caret = extend_reference(find_document_path(editor.document, get_dashboard().cards[3]),
                                         FieldReferenceStep("title"), PositionReferenceStep(2))
                replace_selection!(editor.document, annotate_reference_types(editor.document, caret))
                run_frame!(editor)
                before = length(get_session_fault_log(; editor).entries)
                length_before = length(get_reference_steps(strip_reference_types(get_selection(editor.document))))
                # The file loses two cards.
                @test save_file!(PredFile(path, Dashboard("work", Any[card("one")])), folder)
                deadline = time() + 10.0
                while get_file_disk_state(file).read_count == 0 && time() < deadline
                    drain_file_changes!(; editor, store)
                    sleep(0.05)
                end
                _draw_file_view(editor, view)
                @test _run_frames_until(editor, () -> _is_file_read(file))
                @test length(get_dashboard().cards) == 1
                selection = get_selection(editor.document)
                @test is_valid_reference(editor.document, selection)
                @test length(get_reference_steps(strip_reference_types(selection))) < length_before
                run_frame!(editor)
                @test length(get_session_fault_log(; editor).entries) == before
                # A selection that the new document still has stays where it is.
                keep = annotate_reference_types(editor.document, extend_reference(
                    find_document_path(editor.document, get_dashboard().cards[1]),
                    FieldReferenceStep("title"), PositionReferenceStep(1)))
                replace_selection!(editor.document, keep)
                evaluate_operation(editor, ReloadFileOperation(file))
                @test string(strip_reference_types(get_selection(editor.document))) == string(strip_reference_types(keep))
                # The new document holds its part of the path.
                stored = get_stored_selection(get_dashboard().cards[1])
                @test stored !== nothing && string.(get_reference_steps(strip_reference_types(stored))) ==
                                            string.([FieldReferenceStep("title"), PositionReferenceStep(1)])
                evaluate_operation(editor, ReleaseDocumentOperation(view))
            finally
                foreach(step -> step(editor), editor.stop_steps)
            end
        end

        @testset "after a load, the caret takes keys" begin
            folder = mktempdir()
            path = joinpath(folder, "notes.txt")
            write(path, "First line of the notes.\nSecond line.\n")
            file = make_file_tab(path, UndoBuffer)
            view = make_file_view(file)
            backend = HeadlessBackend()
            editor = build_editor(view, NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                                  backend, devices = Device[Keyboard(), Mouse(), Display()], window = false,
                                  tabs = false, appearance = false, settings = false, file_change = true)
            try
                run_frame!(editor)
                evaluate_operation(editor, AcquireDocumentOperation(view))
                get_text() = get_wrapped_document(get_file_content(file))
                # The caret is at the end of the first line.
                replace_selection!(editor.document, annotate_reference_types(editor.document, extend_reference(
                    find_document_path(editor.document, get_text()), FieldReferenceStep("value"), PositionReferenceStep(24))))
                run_frame!(editor)
                write(path, "First line of the notes.\nSecond line, rewritten.\n")
                evaluate_operation(editor, ReloadFileOperation(file))
                run_frame!(editor)
                stored = get_stored_selection(get_text())
                @test stored !== nothing && string.(get_reference_steps(strip_reference_types(stored))) ==
                                            string.([FieldReferenceStep("value"), PositionReferenceStep(24)])
                push_event!(backend, KeyPress('w'; time = 0.0))
                run_frame!(editor)
                # @broken: the reload drops the last line break of the file, so the text ends with "rewritten."; on main since 2026-11-17 or before, not studied
                @test_broken get_text().value == "First line of the notes.w\nSecond line, rewritten.\n"
                evaluate_operation(editor, ReleaseDocumentOperation(view))
            finally
                foreach(step -> step(editor), editor.stop_steps)
            end
        end

        @testset "two new files get two states of their own" begin
            first_file, second_file = TextFile("first.txt", "a"), TextFile("second.txt", "b")
            @test get_file_disk_state(first_file) isa FileDiskState
            @test get_file_disk_state(first_file) !== get_file_disk_state(second_file)
            get_file_disk_state(first_file).file_hash = hash("a")
            @test get_file_disk_state(second_file).file_hash === nothing
            @test get_file_disk_state(TextFile("third.txt")) !== get_file_disk_state(first_file)
            # The state is view state: a walk does not enter it.
            @test is_view_state_field(typeof(first_file), :disk) && !is_field_walked(first_file, :disk)
        end

        @testset "the wrapper file_change adds a feed, and the end of the loop stops its watchers" begin
            editor = build_editor(PrimitiveString("x"), IdentityProjection(); backend = HeadlessBackend(),
                                  devices = Device[], window = false, tabs = false, appearance = false,
                                  settings = false, file_change = true)
            try
                @test count(feed -> feed isa FileChangeFeed, editor.feeds) == 1
                store = get_session_file_change_store(; editor)
                (path, file) = _make_watched_text_file("one\n")
                evaluate_operation(editor, AcquireDocumentOperation(file))
                @test is_document_file_watched(file; store) && !isempty(store.watchers)
                foreach(step -> step(editor), editor.stop_steps)
                @test isempty(store.watchers) && !is_document_file_watched(file; store)
            finally
                foreach(step -> step(editor), editor.stop_steps)
            end
        end
    end
end

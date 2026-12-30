# Fragment of `ShellModule` — the question before the editor quits while an open
# file has edits that no save wrote.
#
# Each way to quit reaches the outermost reader: the close button of the last
# window as a `WindowClose`, and Exit, Ctrl+Q and the Escape of `quit_on_escape`
# as a `QuitEditorOperation`. So one wrapper around everything asks for all of them.
# A `WindowQuit`, such as the end of the session of the person, quits with no
# question, because nobody can answer one.

"""
    QuitAskingProjection(; inner, files)

Wrap `inner`, and ask what to do with the edits that no save wrote before the
editor quits. `files` is the `OpenFileList` of the editor.

While a file of the list has such edits, the close of the last window and a
`QuitEditorOperation` that `inner` answers open a dialog in its place, with three
buttons: Save all saves the files and quits, Discard quits, and Cancel closes the
dialog. The window that the person closes stays open under the dialog. With no such
edits the wrapper changes no answer.

Put it around everything else, so no reader outside it can quit the editor. The
wrapper is transparent: it prints as `inner`, and it maps references as `inner`
does.
"""
struct QuitAskingProjection <: Projection
    inner::Projection
    files::OpenFileList
end

QuitAskingProjection(; inner::Projection, files::OpenFileList) = QuitAskingProjection(inner, files)

@iomap struct QuitAskingIoMap
    projection::Any
    input::Any
    output::Any
    child_iomap::Any
end

function print_document(p::QuitAskingProjection, recursion, input, ctx::PrinterContext)
    child_iomap = print_document(p.inner, recursion, input, ctx)
    QuitAskingIoMap(p, input, Cell(@computation child_iomap.output), child_iomap)
end

function read_intent(p::QuitAskingProjection, recursion, change::Intent, iomap::QuitAskingIoMap)
    # The window manager closes a window when it reads the event, so the question
    # about the last window comes before that. A dialog that is open takes no close of
    # the window under it, so the question does not open two times.
    if _is_last_window_close(get_wrapped_document(iomap.input), change.gesture)
        isempty(_find_unsaved_files(p.files)) ||
            return Intent(change.gesture, _make_quit_question(p.files))
    end
    answer = read_child_intent(p, recursion, change, iomap, iomap.child_iomap)
    _has_quit(answer.operation) || return answer
    isempty(_find_unsaved_files(p.files)) && return answer
    Intent(answer.gesture, _replace_quit(answer.operation, _make_quit_question(p.files)),
           answer.description, answer.domain)
end

map_reference_forward(::QuitAskingProjection, iomap::QuitAskingIoMap, reference) =
    map_reference_forward(iomap.child_iomap.projection, iomap.child_iomap, reference)
map_reference_backward(::QuitAskingProjection, iomap::QuitAskingIoMap, reference) =
    map_reference_backward(iomap.child_iomap.projection, iomap.child_iomap, reference)

# Whether `gesture` closes the one window of `screen` that is no popup, tooltip or
# dialog. While a modal window is open, no other window closes.
function _is_last_window_close(screen, gesture)
    (screen isa ScreenDocument && gesture isa WindowInput && gesture.event isa WindowClose) || return false
    any(window -> window.modal, screen.windows) && return false
    normal_windows = filter(window -> window.style === :normal, collect(screen.windows))
    length(normal_windows) == 1 && only(normal_windows).id === gesture.window_id
end

# Whether `operation` quits the editor, alone or as a member of a compound.
_has_quit(operation) = false
_has_quit(::QuitEditorOperation) = true
_has_quit(operation::CompoundOperation) = any(_has_quit, operation.operations)

# `operation` with `question` in the place of each quit.
_replace_quit(operation, question) = operation
_replace_quit(::QuitEditorOperation, question) = question
_replace_quit(operation::CompoundOperation, question) =
    CompoundOperation(Any[_replace_quit(member, question) for member in operation.operations])

# The open files with edits that a save would write. A file with no name, and a file
# that a person does not edit, have nothing that Ctrl+S writes.
_find_unsaved_files(files::OpenFileList) =
    Any[file for file in files.files
        if has_unsaved_edits(file) === true && !isempty(get_filename(file)) &&
           is_editable_file_format(get_file_format(file))]

# The most names of files that the question shows.
const _QUIT_QUESTION_NAME_COUNT = 8

"""
    make_quit_dialog(files::OpenFileList) -> WidgetDialog

The dialog that asks what to do with the edits of `files` that no save wrote. It
names the files, and its buttons are Cancel, Discard and Save all.
"""
function make_quit_dialog(files::OpenFileList)
    names = [get_document_title(file) for file in _find_unsaved_files(files)]
    shown = first(names, _QUIT_QUESTION_NAME_COUNT)
    length(names) > length(shown) && push!(shown, string("and ", length(names) - length(shown), " more"))
    message = length(names) == 1 ? string(only(names), " has edits that are not saved.") :
              string("These files have edits that are not saved:\n", join(shown, "\n"))
    WidgetDialog("Save before you quit?", WidgetLabel(message),
                 Any[WidgetButton("Cancel"),
                     WidgetButton("Discard"; action = editor -> evaluate_operation(editor, QuitEditorOperation())),
                     WidgetButton("Save all"; action = editor -> evaluate_operation(editor, SaveFilesAndQuitOperation(files)))];
                 popup_id = :quit_question)
end

# The open of the question. Its last button has the focus, so Return saves and quits.
_make_quit_question(files::OpenFileList) =
    OpenWindowOperation(; id = :quit_question, title = "Save before you quit?", modal = true, style = :dialog,
                          width = 480, height = 320, content = make_quit_dialog(files),
                          selection = extend_reference(EmptyReference(), FieldReferenceStep("buttons"), RangeReferenceStep(2, 3)))

"""
    SaveFilesAndQuitOperation(files::OpenFileList)

Save each file of `files` with edits that no save wrote, and quit the editor. A save
can refuse, such as for a file that another program changed. The editor then goes on,
and the tab of the first such file gets the focus, where its view says why.
"""
struct SaveFilesAndQuitOperation <: Operation
    files::OpenFileList
end

is_self_contained_operation(::SaveFilesAndQuitOperation) = true

function evaluate_operation(editor, operation::SaveFilesAndQuitOperation)
    for file in _find_unsaved_files(operation.files)
        evaluate_operation(editor, SaveFileOperation(file))
    end
    refused = _find_unsaved_files(operation.files)
    isempty(refused) && evaluate_operation(editor, QuitEditorOperation())
    evaluate_operation(editor, OpenFileOperation(abspath(get_filename(first(refused)))))
    nothing
end

# The wrapper `shell` in the layer `:screen`: the question around everything. An editor
# with no screen, or with no list of its open files, has nothing that shows or fills it.
function _wrap_quit_question!(parts::EditorParts)
    files = find_editor_part(parts, OpenFileList)
    (files === nothing || !(get_wrapped_document(parts.document) isa ScreenDocument)) && return parts
    parts.projection = QuitAskingProjection(parts.projection, files)
    parts
end

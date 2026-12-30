# Fragment of `FileFormatModule` — the open files of an editor: the file document
# of each file that a tab or a page shows, once each, and of each file with edits
# that no save wrote. An open of a file that the list holds reaches that document, so
# one file is one document in an editor, and the explorer lists the files that are open.

"""
    OpenFileList()

The files that an editor holds open: for each file, the file document that a tab
or a page shows. The acquire of a file document adds it, and the release of its
last holder takes it away. A file with edits that no save wrote stays in the list
after that release, so the close of its tab loses no edit: an open of the file shows
the edits again. It leaves the list when a save writes the edits, or when a reload
from disk discards them. Each editor has its own list
([`get_session_open_file_list`](@ref)).

`table` is the table of the files, which the page of the list shows: an
arrangement with no entry around a roster of `files`, with the columns `name`,
`folder` and `state`. A person filters and sorts it in its bar. The list of a
session has it; a list that `OpenFileList()` makes has `nothing`.

Use it to know which files are open and whether they have unsaved edits.

# Example

    [get_document_title(file) for file in get_session_open_file_list().files]

See also `find_open_file_document` and `get_session_open_file_list`.
"""
@document struct OpenFileList <: Document
    files::CellVector = CellVector(Any[])
    table::Any = nothing
end

get_document_title(::OpenFileList) = "Open files"
accepts_pasted_document(::OpenFileList) = false
has_document_duplicate(::OpenFileList) = false

# The open files that have edits that no save wrote.
_count_unsaved_files(list::OpenFileList) =
    count(file -> any(condition -> condition.name in (:unsaved, :conflict), get_document_decoration(file).conditions),
          list.files)

# The list counts its files that have edits that no save wrote.
function get_document_decoration(list::OpenFileList)
    unsaved = _count_unsaved_files(list)
    DocumentDecoration(; icon = :file_stack,
                       counts = unsaved == 0 ? DocumentCount[] : [DocumentCount(string(unsaved, " unsaved"))],
                       tooltip = () -> TooltipNote(; title = "Open files", text = "The files that this editor holds open.",
                                                   facts = ["Open" => string(length(list.files)),
                                                            "Unsaved" => string(unsaved)]))
end

get_tree_children_steps(::OpenFileList) = ((FieldReferenceStep("files"),),)

# A file keeps that a tab shows the list, not the files, which belong to a session.
pred_arguments(::OpenFileList) = (), Pair{Symbol,Any}[]
make_pred_document(::Type{<:OpenFileList}, positional, keywords) = get_session_open_file_list()

"""
    get_session_open_file_list(; editor = find_evaluation_editor()) -> OpenFileList

The open files of the session of `editor`: by default the editor of the
evaluation, or of the loop that runs the calling code. Each editor has its own,
with its table, a part of the editor that the wrapper `open_files` makes. With no
editor, a new list, which nothing fills. An editor with no such list is an error.

The answer is a document, and its field `files` holds the file documents:
iterate `files`, not the list itself.

Use it to read the files that a window shows, as the explorer does.

# Example

    files_1 = get_session_open_file_list().files
    unsaved_1 = count(file -> has_unsaved_edits(file) === true, files_1)

See also `find_open_file_document` and `has_unsaved_edits`.

For the assistant.
"""
function get_session_open_file_list end

function get_session_open_file_list(; editor = find_evaluation_editor())
    editor === nothing ? _make_open_file_list() : get_editor_part(editor, OpenFileList)
end

"""
    open_files = true

The wrapper of `build_editor` that gives the editor the list of its open files as
a part ([`get_session_open_file_list`](@ref)): the open of a file document adds
it, and its release takes it out, unless it has edits that no save wrote. It is on by
default.
"""
function wrap_editor!(::Val{:open_files}, layer::Symbol, argument, parts::EditorParts)
    add_editor_part!(parts, _make_open_file_list())
    parts
end

get_wrapper_layers(::Val{:open_files}) = (:screen => 20,)
is_wrapper_default(::Val{:open_files}) = true

# A list with its table: an arrangement of a roster of the files, whose source is
# the collection at `files` of the list.
function _make_open_file_list()
    list = OpenFileList()
    roster = Roster(CollectionItems(extend_reference(EmptyReference(), FieldReferenceStep("files")));
                    columns = ["name", "folder", "state"], title = "Open files")
    link_roster!(roster, list)
    list.table = ArrangementDocument(roster, ArrangementEntry[])
    list
end

"""
    find_unsaved_files(list::OpenFileList) -> Vector

The files of `list` that have edits, and that a save writes to the disk. A file with
no name, and a file that a person does not edit, are not in the answer, because no
save writes them.

Use it to ask before the editor quits, or to save all the files.

# Example

    find_unsaved_files(get_session_open_file_list())

See also `has_unsaved_edits` and `get_session_open_file_list`.

For the assistant.
"""
find_unsaved_files(list::OpenFileList) =
    Any[file for file in list.files
        if has_unsaved_edits(file) === true && !isempty(get_filename(file)) &&
           is_editable_file_format(get_file_format(file))]

"""
    find_open_file_document(path; editor = find_evaluation_editor()) -> FileDocument or nothing

The file document at `path` in the open files of `editor`, or `nothing` when they do not
hold that file: no tab and no page shows it, and it has no edits that a save must write.
An open of a file asks it first, so a file that is open is not read a second time.

Use it to reach the document of a file that is open.

# Example

    find_open_file_document("notes.json")

See also `get_session_open_file_list`.

For the assistant.
"""
function find_open_file_document end

function find_open_file_document(path::AbstractString; editor = find_evaluation_editor())
    editor isa Editor || return nothing
    target = abspath(path)
    for file in get_session_open_file_list(; editor).files
        abspath(String(get_filename(file))) == target && return file
    end
    nothing
end

"""
    open_file_document!(path; editor = find_evaluation_editor()) -> FileDocument or nothing

The file document that a held file at `path` gets in `editor`: the one that `editor`
holds open for that file, else a new one that reads nothing and reads the file when a
view of it is drawn, with a history around its content, as many steps long as the
settings of the editor say. A new one is in the open files of the editor at once. It
is not shown: the view of a file draws it, and the call places it in no tab. `nothing`
when no editor opens it, so a load with no editor keeps each reference to a file as it
is.

Each place that holds the document shows the same file, a tab of `open_file!` too.
When another program writes the file again, each of them shows the new text while the
file has no edits that are not saved; else they keep the edits and show a band that
says the file changed on disk.

`open_file_document!(editor, path)` is the method that a load calls with the editor
that loads, and that a slice extends (the file-system slice does); the default method
opens nothing and answers `nothing`.

Use it to get the editor's one document of a file, to hold it in a card or a record
and to show it without a tab.

# Example

    file_1 = open_file_document!("notes.md")
    content_1 = find_explorer_content()
    insert_elements!(content_1.entries, length(content_1.entries) + 1,
                     [Dashboard("Notes", [DashboardCard("notes.md", file_1)])])

See also `open_file!`, `find_open_file_document`, `find_explorer_content`.

For the assistant.
"""
function open_file_document! end

open_file_document!(path::AbstractString; editor = find_evaluation_editor()) = open_file_document!(editor, path)

# The default opens nothing; a slice that opens files adds a method.
open_file_document!(editor, path::AbstractString) = nothing

"""
    collect_open_file_paths(; editor = find_evaluation_editor()) -> Vector{String}

The absolute paths of the files that `editor` holds open, in the order of its
list of open files.
"""
function collect_open_file_paths end

function collect_open_file_paths(; editor = find_evaluation_editor())
    editor isa Editor || return String[]
    paths = String[]
    for file in get_session_open_file_list(; editor).files
        push!(paths, abspath(String(get_filename(file))))
    end
    paths
end

"""
    find_shown_file_path(content) -> String | Nothing

The absolute path of the file that `content`, the content of a tab, shows,
through the layers that hold it, such as a view, a navigator and a scroll pane, or
`nothing` when it shows no file or a file with no name.
"""
function find_shown_file_path(content)
    file = _find_shown_file(content)
    file === nothing && return nothing
    name = String(get_filename(file))
    isempty(name) ? nothing : abspath(name)
end

# The list takes `file`, unless it holds it already.
function add_open_file!(editor, file)
    editor isa Editor || return nothing
    list = get_session_open_file_list(; editor)
    any(listed -> listed === file, list.files) || push!(list.files, file)
    nothing
end

# The list lets `file` go, once nothing holds it and it has no edits that wait for a
# save. The release of the last holder calls this, and so do a save and a reload, which
# end the wait.
function remove_open_file!(editor, file)
    list = find_editor_part(editor, OpenFileList)
    list === nothing && return nothing
    index = findfirst(listed -> listed === file, collect(list.files))
    (index === nothing || is_document_held(editor, file) || has_unsaved_edits(file) === true) &&
        return nothing
    deleteat!(list.files, index)
    nothing
end

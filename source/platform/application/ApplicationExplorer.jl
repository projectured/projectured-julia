# Fragment of `ApplicationModule` — the first content of the explorer of a window:
# what the host gives, such as the folder of the window, then the work of the
# session, and the tools of the editor in sections. A person changes it from there.

"""
    make_editor_explorer_content(; editor, entries = Any[], mcp_log = false) -> ExplorerSection

The first content of the explorer of a window of `editor`: `entries`, which the
host gives, such as the folder of the window or the projects of a simulator; the
open files, the task list and the assistant list of the editor; the part of the
editor of each other kind for which `is_session_explorer_entry_type` answers `true`,
in the order of the names of their types; a section of evaluators with one
evaluator, which has an empty form to type into; a section of dashboards with one
empty dashboard; a section of what the editor does now,
with its logs, its statistics, the selection and the processes of the system; the
settings and the appearance of the editor; and a section of the help. `mcp_log` adds the log of the
calls of a client to the section of the editor, for a window that serves MCP.

Each document of a session is the one of `editor`, so a Tasks tab and the
explorer show the same list. A document of the session that `editor` does not
have, because the wrapper that makes it is off, is not in the content, and no
error is given. A list of the session that `entries` holds already,
such as the task list that a host puts after its projects, is not added again. The
host calls it once the editor exists, and puts its entries in the root section of
the editor ([`get_session_explorer_content`](@ref)).

Use it to give a new window its explorer.

# Example

    content_1 = make_editor_explorer_content(; editor = get_evaluation_editor(),
                                             entries = Any[Workspace([WorkspaceFolder("work", pwd())])])

See also `Explorer` and `ExplorerSection`.
"""
function make_editor_explorer_content end

function make_editor_explorer_content(; editor, entries::AbstractVector = Any[], mcp_log::Bool = false)
    logs = _collect_editor_parts(editor, mcp_log ? (MessageLog, GestureLog, FaultLog, McpLog) :
                                                   (MessageLog, GestureLog, FaultLog))
    settings = Any[document for document in (find_editor_settings(; editor), find_editor_appearance(; editor))
                   if document !== nothing]
    # The lists of the platform come first, in this order.
    lists = _collect_editor_parts(editor, unique!(Type[OpenFileList, TaskGroupList, AssistantList,
                                                       _collect_session_explorer_entry_types()...]))
    ExplorerSection("Explorer", Any[
        entries...,
        (list for list in lists if !any(entry -> entry === list, entries))...,
        ExplorerSection("Evaluators", Any[make_insertion_document(EvaluatorToplevel)]),
        ExplorerSection("Dashboards", Any[Dashboard("Dashboard")]),
        ExplorerSection("Editor", Any[logs...,
                                      _collect_editor_parts(editor, (FrameStatistics, FrameTimeSeries,
                                                                     BackgroundWorkLog))...,
                                      SelectionInspector(),
                                      SystemProcessTree([getpid()]; title = "System processes")]),
        settings...,
        ExplorerSection("Help", Any[DocumentTypeList(), ProjectionList(), AboutPage()])])
end

# The part of `editor` of each of `types` that the editor has, in the order of
# `types`: a wrapper that is off makes no part, and the explorer shows none of its
# kind.
_collect_editor_parts(editor, types) =
    Any[part for part in (find_editor_part(editor, type) for type in types) if part !== nothing]

# The kinds whose part of the editor the first content holds: each type with a
# method of `is_session_explorer_entry_type` that answers `true`, in the order of
# their names. The method table is the list, so a package that loads adds its kind,
# and the call reads the newest methods, as the table does.
function _collect_session_explorer_entry_types()
    types = Type[]
    for method in methods(is_session_explorer_entry_type)
        argument = Base.unwrap_unionall(method.sig).parameters[2]
        Base.isType(argument) || continue
        type = argument.parameters[1]
        type isa Type && Base.invokelatest(is_session_explorer_entry_type, type) && push!(types, type)
    end
    sort!(unique!(types); by = type -> String(nameof(type)))
end

# The first content of the explorer of the window of `editor`: the entries that
# the window brought, such as its folder, then the work of the session and the
# tools of the editor.
function _fill_explorer_content!(editor)
    content = get_session_explorer_content(; editor)
    filled = make_editor_explorer_content(; editor, entries = Any[entry for entry in content.entries])
    content.entries = filled.entries
    nothing
end

"""
    RestoreExplorerContentOperation(path; folder)

Put the content that the file `path` keeps for the work folder `folder` in the place
of the content of the explorer of the editor, when the file reads. The content stays
when there is no file or it does not read. The start of a window posts it after the
acquire of the documents of the window, so a card of a file that a tab shows holds
the file document of that tab.
"""
struct RestoreExplorerContentOperation <: Operation
    path::String
    folder::String
    RestoreExplorerContentOperation(path::AbstractString; folder::AbstractString) = new(path, folder)
end

function evaluate_operation(editor, operation::RestoreExplorerContentOperation)
    loaded = load_explorer_content(operation.path; folder = operation.folder, editor)
    loaded === nothing && return nothing
    content = get_session_explorer_content(; editor)
    content.title = loaded.title
    content.entries = loaded.entries
    nothing
end

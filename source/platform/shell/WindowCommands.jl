# Fragment of `ShellModule` — the commands of a window that need what only the
# editor knows: open a file with the Open dialog, go to a file of the folders of
# the Explorer, and show a tool of the window. The pane tree does them at its
# place, as a key, a menu item and a button of the toolbar start them, and the
# evaluation of each operation does the work of the editor: the read of the
# folders of the Explorer, the dialog and the tool.

"""
    ReachPaneToolCommand(type, make)

Show the tool of the window that is a tab that holds a `type`: give the focus to
the first such tab of the group of the place, else of the window. When no tab
holds one, open `make(editor)` in a new tab. So a second press never shows the
same tool twice. A button of the toolbar and an item of the View and Help menus
start it, each with its own tool.
"""
@command ReachPaneToolCommand(type::Type, make::Function) "Show the tool"

function make_command_operation(command::ReachPaneToolCommand, tree::PaneTree, place)
    tool = _find_tool_tab(tree, command.type, place)
    tool === nothing && return OpenPaneToolOperation(command.make)
    make_pane_focus_operation(tree, tool...)
end

# The tab that holds a `type`: the first one in the group of the place, which is
# the one nearest to the person, else the first one in the window.
function _find_tool_tab(tree, type::Type, place)
    focused = get_pane_focused_group(tree, place)
    groups = get_pane_groups(tree)
    ordered = focused === nothing ? groups :
              Any[focused, (group for group in groups if group !== focused)...]
    for group in ordered
        for (index, tab) in enumerate(group.tabs)
            _get_tool_document(get_wrapped_document(tab.content)) isa type && return (group, index)
        end
    end
    nothing
end

"""
    OpenPaneToolOperation(make)

Open the tool that `make(editor)` makes in a new tab of the focused group, with
the focus, when the operation runs. The tool is made then, so a menu that shows
the command and is not chosen makes nothing.
"""
struct OpenPaneToolOperation <: Operation
    make::Function
end

is_self_contained_operation(::OpenPaneToolOperation) = true

evaluate_operation(editor, operation::OpenPaneToolOperation) =
    post_pane_operation!(editor, make_open_pane_operation(operation.make(editor); focus = true, editor))

# The two commands of files of the pane tree, whose keys its table gives: the
# dialog starts in the folder of the file of the tab of the place.
make_command_operation(::OpenFileWithDialogCommand, tree::PaneTree, place) =
    OpenFileDialogOperation(_find_place_file_folder(tree, place))
make_command_operation(::GoToFileCommand, tree::PaneTree, place) = OpenFileSearchOperation()

# The folder of the file of the tab of the place, or `nothing`.
function _find_place_file_folder(tree::PaneTree, place)
    focus = get_pane_focus(tree, place)
    (focus === nothing || last(focus) == 0) && return nothing
    group, index = focus
    path = find_shown_file_path(group.tabs[index].content)
    path === nothing ? nothing : dirname(path)
end

"""
    OpenFileDialogOperation(folder)

Open a file with the Open dialog, when the operation runs: the dialog starts in
`folder`, the folder of the file of the tab of the place, or with `nothing` in
the first folder of the Explorer, else in the current folder.
"""
struct OpenFileDialogOperation <: Operation
    folder::Union{Nothing,String}
end

is_self_contained_operation(::OpenFileDialogOperation) = true

function evaluate_operation(editor, operation::OpenFileDialogOperation)
    folder = operation.folder
    if folder === nothing
        folders = _collect_explorer_folders(editor)
        folder = isempty(folders) ? pwd() : first(folders)
    end
    open_file_dialog!(; directory = folder, editor)
end

"""
    OpenFileSearchOperation()

Open the search of a file of the folders of the Explorer by its name, when the
operation runs, as [`open_file_search!`](@ref) does.
"""
struct OpenFileSearchOperation <: Operation end

is_self_contained_operation(::OpenFileSearchOperation) = true

evaluate_operation(editor, ::OpenFileSearchOperation) = _open_file_search!(editor)

# Fragment of `PaneModule`.
#
# The keyboard, as a reified [`@gestures`](@ref) table on `PaneTree`.
#
# Every chord carries a modifier, because the plain keys belong to the content of
# the focused tab. Two of them need more than that:
#
#   * **`Ctrl+Alt` and the arrows** move the focus between groups. Plain
#     `Alt`+arrow is the structural navigation of a document — a syntax tree binds
#     it — so the pane layer takes the next chord out rather than fighting it.
#   * **`Ctrl+Tab`** traverses the groups, and is declared `override` because the
#     widget split pane answers every `Tab` with its own focus traversal. Plain
#     `Tab` can not do this work at all: a text document takes it.
#
# Nothing here builds an operation of its own — each rule calls a surgery builder,
# which answers with a generic operation.
#
# Most rules are commands (`Command`): the menu of a tab, the menus of the window
# and the assistant start them too. A command acts at its place, a reference from
# the tree: the selection for a key, and the tab under the pointer for the menu of
# a tab. So each body reads the focus from `place`, and not from the selection.

# ── The rules' bodies ──────────────────────────────────────────────────────

function _open_tab(tree::PaneTree, place)
    group = get_pane_focused_group(tree, place)
    group === nothing && return nothing
    make_pane_open_tab_operation(tree, group, default_new_pane_tab())
end

function _close_tab(tree::PaneTree, place)
    focus = get_pane_focus(tree, place)
    focus === nothing && return nothing
    group, index = focus
    index == 0 && return nothing            # an empty group has no tab to close
    make_pane_close_tab_operation(tree, group, index)
end

# The copy of the content is made when the operation runs, so a menu that shows
# the command and is not chosen copies nothing. A content of a kind with no
# duplicate has no command.
function _duplicate_tab(tree::PaneTree, place)
    focus = get_pane_focus(tree, place)
    focus === nothing && return nothing
    group, index = focus
    index == 0 && return nothing            # an empty group has no tab to duplicate
    tab = group.tabs[index]
    has_document_duplicate(tab.content) || return nothing
    DuplicatePaneTabOperation(tree, group, tab)
end

function _split(tree::PaneTree, place, orientation::Symbol, side::Symbol)
    group = get_pane_focused_group(tree, place)
    group === nothing && return nothing
    make_pane_split_operation(tree, group; orientation, side, tab = default_new_pane_tab())
end

function _move_focus(tree::PaneTree, place, direction::Symbol)
    group = get_pane_focused_group(tree, place)
    group === nothing && return nothing
    target = get_pane_neighbour_group(tree, group, direction)
    target === nothing && return nothing
    make_pane_focus_operation(tree, target, get_pane_shown_tab_index(target))
end

function _traverse(tree::PaneTree, place, backward::Bool)
    group = get_pane_focused_group(tree, place)
    target = get_pane_next_group(tree, group; backward)
    (target === nothing || target === group) && return nothing
    make_pane_focus_operation(tree, target, get_pane_shown_tab_index(target))
end

# The next or previous tab of the focused group, wrapping around.
function _sibling_tab(tree::PaneTree, place, step::Int)
    focus = get_pane_focus(tree, place)
    focus === nothing && return nothing
    group, index = focus
    n = length(group.tabs)
    n == 0 && return nothing
    index == 0 && (index = 1)
    make_pane_focus_operation(tree, group, mod1(index + step, n))
end

# The group of the place fills the window, and the next press gives back the
# layout. A window of one group has nothing to maximize, also when a split holds
# it.
function _toggle_maximize(tree::PaneTree, place)
    find_pane_maximized_group(tree) === nothing || return make_pane_restore_operation(tree)
    length(get_pane_groups(tree)) < 2 && return nothing
    group = get_pane_focused_group(tree, place)
    group === nothing && return nothing
    make_pane_maximize_operation(tree, group)
end

# A double click on the header of a tab chooses the tab, as one click does, and then
# does what Ctrl+M does for the group of that tab. `answer` is the answer of the tab
# strip to the click. A click in the page of a tab is no click on its header, also
# when the content claims nothing there and the answer names the tab. An answer that
# chooses no whole tab, such as a click in a name that holds the caret, stays as it
# is.
function _toggle_maximize_at(tree::PaneTree, answer)
    header = _find_pointed_tab_header(tree)
    chosen = _find_chosen_tab(tree, answer)
    (header !== nothing && chosen !== nothing && chosen[1] === header[1] && chosen[2] == header[2]) ||
        return nothing
    toggle = find_pane_maximized_group(tree) !== nothing ? make_pane_restore_operation(tree) :
             tree.root isa PaneGroup ? nothing : make_pane_maximize_operation(tree, header[1])
    toggle === nothing ? nothing : CompoundOperation(Any[answer, toggle])
end

# Whether `answer` is a selection, or a compound that holds one: the kind of answer
# that a click on a tab gives.
_is_selection_answer(answer) =
    answer isa ReplaceSelectionOperation ||
    (answer isa CompoundOperation && any(_is_selection_answer, answer.operations))

# The group and the index of the tab that `answer` selects whole, or `nothing`.
function _find_chosen_tab(tree::PaneTree, answer)
    if answer isa CompoundOperation
        for operation in answer.operations
            found = _find_chosen_tab(tree, operation)
            found === nothing || return found
        end
        return nothing
    end
    answer isa ReplaceSelectionOperation || return nothing
    rest = _after_field(strip_reference_types(answer.path), "root")
    found = rest === nothing ? nothing : _focus_walk(tree.root, rest)
    (found === nothing || found[2] == 0 || !(found[3] isa EmptyReference)) && return nothing
    (found[1], found[2])
end

# ── The tab title ──────────────────────────────────────────────────────────
#
# A rename is not a mode. The title is a text document, so putting the caret in it
# *is* the editing state. The tab bar draws the name through a text view and gives
# a key in the name to it, so the text domain edits the name as it edits every
# text, and its answer comes back as a path in the name. This slice writes no
# editing code: F2 puts the caret in the name, and Escape takes it out.

# Put the caret at the end of the name of the tab of the place.
function _rename(tree::PaneTree, place)
    focus = get_pane_focus(tree, place)
    focus === nothing && return nothing
    group, index = focus
    index == 0 && return nothing
    make_pane_title_caret_operation(tree, group, index)
end

# Leave the content of the focused tab: the selection goes to the tab as a whole,
# the top of the walk. A selection that is not in the content, such as a whole tab
# or its name, answers `nothing`.
function _leave_content(tree::PaneTree)
    focus = get_pane_focus(tree)
    focus === nothing && return nothing
    group, index = focus
    index == 0 && return nothing
    content = get_pane_content_path(tree, group, index)
    content === nothing && return nothing
    _find_path_after(strip_reference_types(get_selection(tree)), strip_reference_types(content)) === nothing &&
        return nothing
    make_pane_focus_operation(tree, group, index)
end

# Leave the title: the selection goes back to the tab it names.
function _leave_title(tree::PaneTree)
    found = get_pane_focus_title(tree)
    found === nothing && return nothing
    make_pane_focus_operation(tree, found[1], found[2])
end

# ── The walk at a tab ──────────────────────────────────────────────────────
#
# The generic walk (`SelectionWalkingProjection`) steps between the fields of a
# document. At a tab that is wrong twice: the field next to a tab's content is
# the tab's title, which is not an object of the content, and the object above
# a tab is the split that holds its group. So the pane answers the Alt + arrow
# keys at a tab itself. A whole tab steps sideways to its neighbour, steps down
# into its content, and is the top of the walk. The root of a tab's content has
# no sibling.

# Which of the two the selection names as a whole — `:tab` or `:content` — with
# the group and the tab's index, or `nothing` for any other selection.
function _find_walk_tab(tree::PaneTree)
    focus = get_pane_focus(tree)
    focus === nothing && return nothing
    group, index = focus
    index == 0 && return nothing
    selection = strip_reference_types(get_selection(tree))
    tab = get_pane_tab_reference(tree, group, index)
    tab !== nothing && selection == strip_reference_types(tab) && return (group, index, :tab)
    content = get_pane_content_path(tree, group, index)
    content !== nothing && selection == strip_reference_types(content) && return (group, index, :content)
    nothing
end

function _walk_tab(tree::PaneTree, key::Symbol)
    found = _find_walk_tab(tree)
    found === nothing && return nothing
    group, index, part = found
    if part === :content
        key in (:left, :right) || return nothing
        return ReplaceSelectionOperation(get_pane_content_path(tree, group, index))
    end
    key === :down && return ReplaceSelectionOperation(get_pane_content_path(tree, group, index))
    key === :up && return make_pane_focus_operation(tree, group, index)
    step = key === :left ? -1 : 1
    make_pane_focus_operation(tree, group, clamp(index + step, 1, length(group.tabs)))
end

# ── The table ──────────────────────────────────────────────────────────────

# The document that a tab shows, through the layers that only record its edits,
# such as its history. The document of a file is the document, and not the data
# in it.
function _get_tab_document(tab::PaneTab)
    document = tab.content
    for _ in 1:_TAB_DOCUMENT_LAYERS
        is_file_document(document) && return document
        field = get_edited_field(document)
        field === nothing && return document
        document = getproperty(document, field)
    end
    document
end

const _TAB_DOCUMENT_LAYERS = 8

# The document of the tab of the place, as a new entry of the explorer of the
# editor.
function _make_add_tab_operation(tree::PaneTree, place)
    focus = get_pane_focus(tree, place)
    focus === nothing && return nothing
    (group, index) = focus
    index == 0 && return nothing
    AddExplorerEntryOperation(_get_tab_document(group.tabs[index]))
end

# Two commands of the tree whose operations the shell makes, because the shell
# holds the dialog and the search of the files: the shell writes their methods,
# and the table gives their keys.
@command OpenFileWithDialogCommand "Open a file with the Open dialog"
@command GoToFileCommand "Find a file of the folders of the Explorer by its name, and open it"

@gestures PaneTree begin
    KeyDown(:t; ctrl) => OpenPaneTabCommand => "Open a new tab" => _open_tab(doc, place)
    KeyDown(:o; ctrl) => OpenFileWithDialogCommand
    KeyDown(:p; ctrl) => GoToFileCommand
    KeyDown(:w; ctrl) => ClosePaneTabCommand => "Close the tab" => _close_tab(doc, place)
    KeyDown(:d; ctrl, shift) => DuplicatePaneTabCommand => "Duplicate the tab" =>
        _duplicate_tab(doc, place)
    KeyDown(:backslash; ctrl) => SplitPaneRightCommand =>
        "Split vertically — the new pane on the right" => _split(doc, place, :vertical, :right)
    KeyDown(:backslash; ctrl, shift) => SplitPaneDownCommand =>
        "Split horizontally — the new pane below" => _split(doc, place, :horizontal, :below)
    when(KeyDown(k; ctrl, alt), k in (:left, :right, :up, :down)) =>
        MoveFocusToGroupCommand(direction::Symbol = k) =>
        "Move the focus to the group in that direction" =>
            _move_focus(doc, place, command.direction)
    override(KeyPress('\t'; ctrl)) => FocusNextGroupCommand => "Focus the next group" =>
        _traverse(doc, place, false)
    override(KeyPress('\t'; ctrl, shift)) => FocusPreviousGroupCommand => "Focus the previous group" =>
        _traverse(doc, place, true)
    KeyDown(:page_down; ctrl) => FocusNextTabCommand => "Focus the next tab" => _sibling_tab(doc, place, 1)
    KeyDown(:page_up; ctrl) => FocusPreviousTabCommand => "Focus the previous tab" =>
        _sibling_tab(doc, place, -1)
    KeyDown(:m; ctrl) => ToggleMaximizedGroupCommand => "Maximize the group, or give back the layout" =>
        _toggle_maximize(doc, place)
    override(MouseClick(:left, _, _, 2;), _is_selection_answer(answer)) =>
        "Maximize the group of the tab, or give back the layout" => _toggle_maximize_at(doc, answer)
    when(KeyDown(k; alt), k in (:left, :right, :up, :down)) =>
        "Walk from a whole tab to its neighbour or into its content" =>
            _walk_tab(doc, k)
    KeyDown(:f2;) => RenamePaneTabCommand => "Put the caret in the tab name" => _rename(doc, place)
    KeyDown(:f; ctrl) => "Find in the collection that holds the selection" => _make_first_find(doc)
    nothing => AddPaneTabToExplorerCommand => "Add the tab to the explorer" =>
        _make_add_tab_operation(doc, place)
    nothing => MovePaneTabToWindowCommand => "Move the tab to a new window" =>
        _make_move_to_window_operation(doc, place)
    nothing => ClosePaneOtherTabsCommand => "Close the other tabs of the group" =>
        _close_other_tabs(doc, place)
    nothing => ClosePaneTabsToTheRightCommand => "Close the tabs to the right" =>
        _close_tabs_to_the_right(doc, place)
    splice(_PANE_TAB_MENU_BINDINGS)
    # The two rules of Escape answer `nothing` unless the caret is in a name or the
    # selection is in the content of a tab: the rule body is the guard, because a
    # `when(…)` guard sees only the event's own fields. They are plain rules, so a
    # part inside that takes Escape, such as a popup, a find bar or a type-in,
    # answers first.
    KeyDown(:escape;) => "Leave the tab name" => _leave_title(doc)
    KeyDown(:escape;) => "Select the whole tab" => _leave_content(doc)
end

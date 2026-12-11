# Fragment of `PaneModule` — the menu of a tab: a right click on the header of a
# tab opens the commands of that tab, each with the keys that start the same
# command on the focused tab.

# The group and the index of the tab whose header the pointer is on, or `nothing`.
# The header is the view of the title of the tab, so the mouse target of the tree
# then goes into the title, or to the close button in the header. A part of the
# page that its content does not claim names the tab itself, and is no header.
function _find_pointed_tab_header(tree::PaneTree)
    path = get_mouse_target(tree)
    path isa ConcreteReference || return nothing
    group = nothing
    node = tree
    for step in get_reference_steps(path)
        if node isa PaneTab
            ((step isa FieldReferenceStep && step.name == "title") || _is_close_button_step(step)) &&
                group !== nothing || return nothing
            index = findfirst(tab -> tab === node, group.tabs)
            return index === nothing ? nothing : (group, index)
        end
        node = evaluate_reference(node, extend_reference(EmptyReference(), step), nothing)
        node === nothing && return nothing
        node isa PaneGroup && (group = node)
    end
    nothing
end

"""
    DuplicatePaneTabOperation(tree, group, tab)

Put a duplicate of `tab` of `group` right after it, and focus it, when the
operation runs. The copy of the content is made then, by
[`make_pane_duplicate_tab_operation`](@ref), so an operation that is made and
never runs, such as the item of a menu that a person does not choose, copies
nothing. `tab` names the tab itself, so the operation finds the tab where it is
when it runs. A tab that left `group`, and a content whose copy fails, give no
duplicate, and the refusal of a copy is logged.

The operation names the place of `tree`, so the readers carry it to the root of
the editor as they carry an edit of the tree, and a history on the way records
it. An undo takes the duplicate away again.
"""
struct DuplicatePaneTabOperation <: Operation
    tree::PaneTree
    group::PaneGroup
    tab::PaneTab
    place::Reference
end

DuplicatePaneTabOperation(tree::PaneTree, group::PaneGroup, tab::PaneTab) =
    DuplicatePaneTabOperation(tree, group, tab, EmptyReference(PaneTree))

OperationModule.operation_reference(operation::DuplicatePaneTabOperation) = operation.place
OperationModule.retarget_operation(operation::DuplicatePaneTabOperation, reference::Reference) =
    DuplicatePaneTabOperation(operation.tree, operation.group, operation.tab, reference)
OperationModule.describe_operation(::DuplicatePaneTabOperation) = "Duplicate the tab"

# The edit that puts the duplicate in the tree as the tree is now, with the paths
# from the place of the tree, or `nothing`.
function _make_placed_duplicate(operation::DuplicatePaneTabOperation)
    index = findfirst(tab -> tab === operation.tab, operation.group.tabs)
    index === nothing && return nothing
    duplicate = make_pane_duplicate_tab_operation(operation.tree, operation.group, index)
    duplicate === nothing && return nothing
    reroot_operation(duplicate, Tuple(get_reference_steps(strip_reference_types(operation.place))))
end

function OperationModule.evaluate_operation(editor, operation::DuplicatePaneTabOperation)
    duplicate = _make_placed_duplicate(operation)
    duplicate === nothing || evaluate_operation(editor, duplicate)
    nothing
end

# The way back is the way back of the edit that the operation makes when it runs.
# An operation that makes no edit changes no document.
function OperationModule.evaluate_invertible_operation!(editor, operation::DuplicatePaneTabOperation)
    duplicate = _make_placed_duplicate(operation)
    duplicate === nothing ? DoNothingOperation() : evaluate_invertible_operation!(editor, duplicate)
end

# The menu of a tab. Each item names a command of the tree, and the menu belongs to
# the tab, so the context menu window routes each command to that tab, also when
# another tab has the focus: the item shows the keys of the command, and an item
# that the tree can not do now is greyed. The label of the maximize says what the
# command does now.
function _make_tab_menu(tree::PaneTree)
    maximized = find_pane_maximized_group(tree) !== nothing
    WidgetMenu(Any[
        WidgetMenuItem("Duplicate"; command = DuplicatePaneTabCommand()),
        WidgetMenuItem("Rename"; command = RenamePaneTabCommand()),
        WidgetSeparator(),
        WidgetMenuItem("Split right"; command = SplitPaneRightCommand()),
        WidgetMenuItem("Split down"; command = SplitPaneDownCommand()),
        WidgetMenuItem(maximized ? "Restore layout" : "Maximize group";
                       command = ToggleMaximizedGroupCommand()),
        WidgetMenuItem("Move to new window"; command = MovePaneTabToWindowCommand()),
        WidgetSeparator(),
        WidgetMenuItem("Add to explorer"; command = AddPaneTabToExplorerCommand()),
        WidgetSeparator(),
        WidgetMenuItem("Close"; command = ClosePaneTabCommand()),
        WidgetMenuItem("Close others"; command = ClosePaneOtherTabsCommand()),
        WidgetMenuItem("Close to the right"; command = ClosePaneTabsToTheRightCommand())])
end

# The menu of the tab under the pointer, as a layer named by the tab, whose source
# is the tab.
function _make_tab_menu_operation(tree::PaneTree, gesture, _)
    found = _find_pointed_tab_header(tree)
    found === nothing && return nothing
    group, index = found
    make_context_menu_operation(tree, _make_tab_menu(tree), gesture;
                                title = get_pane_tab_title_string(group.tabs[index]),
                                source = get_pane_tab_reference(tree, group, index))
end

# The bodies of the commands of the menu of a tab that no key starts.

# The tab of the place, moved to a new window of its own.
function _make_move_to_window_operation(tree::PaneTree, place)
    focus = get_pane_focus(tree, place)
    (focus === nothing || focus[2] == 0 || !can_move_pane_tab_out(tree)) && return nothing
    group, index = focus
    ReplaceViewStateOperation(MovePaneTabToWindowOperation(tree, group, group.tabs[index]))
end

# Close each tab of the group of the place but the tab of the place.
function _close_other_tabs(tree::PaneTree, place)
    focus = get_pane_focus(tree, place)
    (focus === nothing || focus[2] == 0) && return nothing
    make_pane_close_other_tabs_operation(tree, focus...)
end

# Close each tab of the group of the place to the right of the tab of the place.
function _close_tabs_to_the_right(tree::PaneTree, place)
    focus = get_pane_focus(tree, place)
    (focus === nothing || focus[2] == 0) && return nothing
    make_pane_close_tabs_to_the_right_operation(tree, focus...)
end

# A right click on the header of a tab opens its menu. The tree holds the rule,
# because the tree holds the commands of a tab.
const _PANE_TAB_MENU_BINDINGS = ImmutableList{GestureBinding}([
    GestureBinding(MouseClickPattern(:right), _make_tab_menu_operation;
                   applicable = (tree, selection) -> _find_pointed_tab_header(tree) !== nothing,
                   description = "Show the menu of the tab", domain = "context menu",
                   name = "Show the menu of the tab")])

# Fragment of `ExplorerModule` — the menu of a row of an explorer: open it in a new
# tab, add it to the explorer or remove it, rename a section and add to it, open
# a long list of children as a page, and the commands of the document of the row
# from its own gesture table.

# The count of children past which a node offers its children as a page.
const _LIST_CHILD_COUNT = 50

# The menu of the row under the pointer, or of the selected row for a command with
# no pointer, as one layer named by the row, whose part is the row: the commands of
# the explorer for the row, then the commands of the document of the row from its
# own gesture table. The context menu window routes the command of each item to the
# row, so it acts on the row, also from a row of the matches. A part that the tree
# drew in a row, as a character of its label, is the path of the row and then the
# step of the tree, so the row is the path without that step.
function _make_row_menu_operation(explorer::Explorer, gesture)
    path = gesture isa MouseClick ? get_mouse_target(explorer) : get_selection(explorer)
    steps = _find_shown_node_steps(explorer, _remove_last_drawn_step(path))
    steps === nothing && return nothing
    document = evaluate_reference(getfield(explorer, :tree)[].root, _make_steps(steps...), nothing)
    document === nothing && return nothing
    items = Any[WidgetMenuItem(label; command,
                               tooltip = TooltipNote(; keys = collect_command_keys(Explorer, command), text))
                for (label, command, text) in _collect_row_items(explorer, steps)]
    commands = _make_command_items(document)
    isempty(commands) || append!(push!(items, WidgetSeparator()), commands)
    point = gesture isa MouseClick ? (gesture.x, gesture.y) : nothing
    row = _make_steps(FieldReferenceStep("tree"), FieldReferenceStep("root"), steps...)
    ReplaceViewStateOperation(OpenContextMenuOperation(
        Tuple{String,Document,Int}[(format_tree_node_label(document), WidgetMenu(items), 0)],
        annotate_reference_types(explorer, row), point))
end

# `path` without its last step when that step is a step of a view, as the step of
# the tree at the end of the path of a character of a label; `path` itself else.
function _remove_last_drawn_step(path)
    path isa ConcreteReference || return path
    steps = collect(get_reference_steps(strip_reference_types(path)))
    last(steps) isa ProjectionReferenceStep ? _make_steps(steps[1:(end - 1)]...) : path
end

# The items of the menu of the row of the node at `steps` from the root section, in
# the order of the menu: each a label, the command of the explorer that it names,
# and the text of its tooltip. The items are those that the row can have: Remove,
# the moves and Rename for an entry, Add to explorer for a node below an entry, New
# section and Add… for a section, and Open as a list for a row of many children.
function _collect_row_items(explorer::Explorer, steps)
    tree = getfield(explorer, :tree)[]
    document = evaluate_reference(tree.root, _make_steps(steps...), nothing)
    items = Tuple{String,Command,Union{Nothing,String}}[]
    document === nothing && return items
    place = _find_entry_place(tree.root, steps)
    is_entry = place !== nothing && place.is_entry
    push!(items, ("Open in a new tab", OpenExplorerRowInTabCommand(), nothing))
    if is_entry && place.index !== nothing
        push!(items, ("Remove from explorer", RemoveExplorerEntryCommand(),
                      "Take the entry out of the explorer; its document stays as it is."))
        place.index > 1 &&
            push!(items, ("Move the entry earlier", MoveExplorerEntryEarlierCommand(),
                          "Move the entry one place up in its section."))
        place.index < length(place.section.entries) &&
            push!(items, ("Move the entry later", MoveExplorerEntryLaterCommand(),
                          "Move the entry one place down in its section."))
    elseif place !== nothing && !is_entry
        push!(items, ("Add to explorer", AddExplorerRowEntryCommand(), "Keep this document as an entry of the explorer."))
    end
    is_entry && _has_title_field(document) &&
        push!(items, ("Rename", RenameExplorerEntryCommand(), "Edit the title of the entry."))
    if document isa ExplorerSection && is_entry
        push!(items, ("New section", NewExplorerSectionCommand(), "Add an empty section at the end of this section."))
        push!(items, ("Add…", AddExplorerEntryCommand(), "Choose the kind of document to add at the end of this section."))
    end
    _find_long_children_steps(document) === nothing ||
        push!(items, ("Open as a list", OpenExplorerRowAsListCommand(),
                      "Show the children of this row as a page, for a row with many children."))
    items
end

# The document of the row that `place`, a path from `explorer`, names, and the steps
# from the root section to it, or `nothing`.
function _find_place_row(explorer::Explorer, place)
    steps = _find_shown_node_steps(explorer, place)
    steps === nothing && return nothing
    document = evaluate_reference(getfield(explorer, :tree)[].root, _make_steps(steps...), nothing)
    document === nothing ? nothing : (document, steps)
end

# Open in a new tab: the page of the row, in a tab of its own.
function _make_open_row_operation(explorer::Explorer, place)
    row = _find_place_row(explorer, place)
    row === nothing && return nothing
    OpenPageOperation(getfield(explorer, :navigator)[].content, _make_steps(last(row)...), :new_tab)
end

# Add to explorer: the document of a row below an entry, as an entry of its own.
function _make_add_row_entry_operation(explorer::Explorer, place)
    row = _find_place_row(explorer, place)
    row === nothing && return nothing
    (document, steps) = row
    entry = _find_entry_place(getfield(explorer, :tree)[].root, steps)
    (entry === nothing || entry.is_entry) && return nothing
    AddExplorerEntryOperation(document)
end

# Open as a list: the navigator beside the tree shows the children of the row as a
# page, as a press on a row shows a page, for a row with many children.
function _make_open_row_list_operation(explorer::Explorer, place)
    row = _find_place_row(explorer, place)
    row === nothing && return nothing
    (document, steps) = row
    list = _find_long_children_steps(document)
    list === nothing && return nothing
    visit = make_navigator_open_operation(getfield(explorer, :navigator)[],
                                          concat_references(_make_steps(steps...), list))
    visit === nothing ? nothing : _get_visit_writes(visit)
end

# The path from `document` to its collection of children that is a lazy list, or
# that holds more than `_LIST_CHILD_COUNT` children, or `nothing`. A path that
# reaches one document, which is one child, is no such collection.
function _find_long_children_steps(document)
    for steps in get_tree_children_steps(document)
        reference = _make_steps(steps...)
        collection = evaluate_reference(document, reference, nothing)
        collection isa ListNode && return reference
        (collection isa AbstractVector || is_element_collection(collection)) &&
            length(collection) > _LIST_CHILD_COUNT && return reference
    end
    nothing
end

# The commands of `document` that its gesture table names and that apply to it
# now, as items of a menu whose part is the row of the document. A command of the
# table is an item that names it, which the window routes to the row; any other rule
# that runs with no gesture is an item that holds its operation, relative to the
# document.
function _make_command_items(document)
    bindings = compute_applicable_gesture_bindings(document, collect_document_gesture_bindings(typeof(document)))
    items = Any[]
    for binding in bindings
        binding.name === nothing && continue
        pattern = binding.pattern
        # A rule of the pointer, such as a menu or a tooltip, is no command.
        (pattern === nothing || pattern isa GesturePattern{KeyDown} || pattern isa GesturePattern{KeyPress}) || continue
        command = get_binding_command(binding)
        if command !== nothing
            any(item -> item.command == command, items) ||
                push!(items, WidgetMenuItem(binding.description; command))
            continue
        end
        operation = binding.operation(document, nothing, nothing)
        operation isa Operation || continue
        push!(items, WidgetMenuItem(binding.description; operation))
    end
    items
end

# A right click on a row opens its menu, wherever the selection is.
const _EXPLORER_POINTER_BINDINGS = ImmutableList{GestureBinding}([
    GestureBinding(MouseClickPattern(:right), (explorer, gesture, _) -> _make_row_menu_operation(explorer, gesture);
                   description = "Show the menu of the row", domain = "context menu",
                   name = "Show the menu of the row")])

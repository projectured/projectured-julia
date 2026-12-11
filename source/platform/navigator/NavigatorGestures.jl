# Fragment of `NavigatorModule` — the commands of a navigator and their keys. Each
# key of the table is an `override`: it claims its chord also after the page answered it, as Back in a
# browser works on every page. A table of rows answers Return with any modifier,
# for one. No other table of the repository binds these seven chords. Alt and an
# arrow walk the structure of a document, so the navigator takes Ctrl. Ctrl+Page
# Down goes to the next tab, so Ctrl+Shift+Page Down goes to the next item of the
# list that holds the page.

# The menu of a part on a page, on a right click: open the part as a page, or in
# a new tab, and add a document to the explorer of the editor. The part is the one
# under the pointer, or the selected one for a command with no pointer. The menu belongs to that part, so the context menu
# window lifts an item from the part through the reader of the navigator. Each
# item names the content of the navigator as its root, so it opens the same page
# also from the menu of a part inside the page, which F2 shows.
#
# The side buttons of the mouse go back and forward, wherever the pointer is on
# the navigator, as in a browser.
const _NAVIGATOR_POINTER_BINDINGS = ImmutableList{GestureBinding}([
    GestureBinding(MouseClickPattern(:right),
                   (navigator, gesture, _) -> _make_part_menu_operation(navigator, gesture);
                   description = "Show the menu of the part as a page", domain = "context menu",
                   name = "Show the menu of the part as a page"),
    GestureBinding(MouseClickPattern(:back), (navigator, gesture, _) -> make_navigator_back_operation(navigator);
                   description = "Go back", domain = "navigator"),
    GestureBinding(MouseClickPattern(:forward), (navigator, gesture, _) -> make_navigator_forward_operation(navigator);
                   description = "Go forward", domain = "navigator")])

@gestures Navigator begin
    override(KeyDown(:left_bracket; ctrl)) => GoToPreviousPageCommand => "Go back" =>
        make_navigator_back_operation(doc)
    override(KeyDown(:right_bracket; ctrl)) => GoToNextPageCommand => "Go forward" =>
        make_navigator_forward_operation(doc)
    override(KeyDown(:up; ctrl)) => GoToParentPageCommand => "Go to the parent page" =>
        make_navigator_parent_operation(doc)
    override(KeyDown(:page_down; ctrl, shift)) => GoToNextItemCommand => "Go to the next item" =>
        make_navigator_sibling_operation(doc, 1)
    override(KeyDown(:page_up; ctrl, shift)) => GoToPreviousItemCommand => "Go to the previous item" =>
        make_navigator_sibling_operation(doc, -1)
    override(KeyPress('\n'; ctrl)) => OpenPartAsPageCommand => "Open as a page" => _open_place_page(doc, place)
    override(KeyDown(:l; ctrl)) => EditNavigatorAddressCommand => "Edit the address" =>
        make_navigator_address_edit_operation(doc)
    splice(_NAVIGATOR_POINTER_BINDINGS)
end

# The part at `place`, a path from the navigator, as the page of the navigator.
function _open_place_page(navigator::Navigator, place)
    address = _find_part_address(navigator, place)
    address === nothing ? nothing : make_navigator_open_operation(navigator, _find_part_page(navigator, address))
end

# The address that a part at `address` opens at: where the content holds it, when
# the domain of the content answers that ([`find_navigator_address`](@ref)), such
# as an item that a list on the page shows; else its path on the page.
function _find_part_page(navigator::Navigator, address::Reference)
    content = navigator.content
    held = find_navigator_address(content, evaluate_reference(content, address))
    held === nothing ? address : annotate_reference_types(content, strip_reference_types(held))
end

function _make_part_menu_operation(navigator::Navigator, gesture)
    path = gesture isa MouseClick ? get_mouse_target(navigator) : navigator.selection
    address = _find_part_address(navigator, path)
    address === nothing && return nothing
    content = navigator.content
    page = _find_part_page(navigator, address)
    part = evaluate_reference(content, address)
    items = Any[WidgetMenuItem("Open as a page"; operation = OpenPageOperation(content, page)),
                WidgetMenuItem("Open in a new tab"; operation = OpenPageOperation(content, page, :new_tab))]
    # A widget is a part of a view, and no document to explore.
    part isa Document && !(part isa WidgetDocument) &&
        push!(items, WidgetMenuItem("Add to explorer"; operation = AddExplorerEntryOperation(part)))
    menu = WidgetMenu(items)
    # The part of the menu is the part under the pointer, with the types of its
    # nodes, as a place that a reader can follow down.
    source = annotate_reference_types(navigator, ConcreteReference(_CONTENT_STEP, address))
    opened = make_context_menu_operation(part, menu, gesture)
    rewrap_operation(opened, retarget_operation(get_wrapped_operation(opened), source))
end

# Fragment of `PaneModule`.
#
# PaneDocument → WidgetDocument. The layout tree becomes split panes and tabbed
# panes:
#
#     PaneTree  → the widget of its root (transparent)
#     PaneSplit → WidgetSplitPane, one slot per element
#     PaneGroup → WidgetTabbedPane, one tab per tab
#
# **The two orientation vocabularies meet here.** A `:vertical` `PaneSplit` — one
# with a vertical divider, so its children sit side by side — prints a
# `WidgetSplitPane(:horizontal, …)`, because the widget's symbol names the axis its
# children lay out along. `get_pane_split_axis` is the translation, and this module is
# the only place that applies it.
#
# **Weights become layout weights.** Each slot is wrapped in a `LayoutConstraint`
# whose weight on the split axis is the element's share. Where the parent seeded an
# available extent the slot also takes a preferred extent of 0, so the allocator
# hands out the whole extent in proportion to the weights and nothing else. Where
# it did not — an unconstrained print, which has no total to divide — the slots
# fall back to their intrinsic sizes.
#
# **The selection is forwarded** onto both widgets, so a tabbed pane shows the tab
# the pane tree's selection names and a split pane routes a keystroke to the slot
# it names. Only the *routing prefix* is forwarded, not the deep suffix: every
# consumer reads the index alone, and forwarding less keeps a caret move inside a
# tab from regenerating the strip.
# ── Projection structs ─────────────────────────────────────────────────────

"""
    PaneTreeToWidget([new_tab])

The pane tree's own projection. `new_tab` is the thunk the new-tab button calls
to build a tab; pass one to decide what an empty tab holds in your application.
"""
struct PaneTreeToWidget <: Projection
    new_tab::Any
end

PaneTreeToWidget() = PaneTreeToWidget(default_new_pane_tab)
struct PaneSplitToWidgetSplitPane <: Projection end
struct PaneGroupToWidgetTabbedPane <: Projection end

# ── IoMap structs ──────────────────────────────────────────────────────────

@iomap struct PaneTreeToWidgetIoMap
    projection::Any
    input::Any
    output::Any
    root_iomap::Any            # reconciling cell: the root node's IoMap
    available::Any             # (width, height) cells, or nothing — what a drag
                               # resolves the pointer against
end

@iomap struct PaneSplitToWidgetSplitPaneIoMap
    projection::Any
    input::Any
    output::Any
    element_iomaps::Any        # reconciling cell: one IoMap per element
end

@iomap struct PaneGroupToWidgetTabbedPaneIoMap
    projection::Any
    input::Any
    output::Any
    content_iomaps::Any        # reconciling cell: one IoMap per tab content
end

# ── Helpers ────────────────────────────────────────────────────────────────

# What a selection cell holds, past the live/dormant wrapper.
_get_stored_selection_value(value) = value
_get_stored_selection_value(value::SelectionDocument) = value.primary

# The junction type. A tab's content passes through this projection untouched, and
# the mapper that handed it back names the step but not the node it descends from
# — that node is the content document, which only this projection knows. Fill it
# in here, so the path is typed all the way down and `@reference` accepts it.
_typed_head(reference::ConcreteReference, document) =
    reference.type === nothing ?
        ConcreteReference(get_reference_node_type(document), reference.head, reference.tail) :
        reference
_typed_head(reference, ::Any) = reference

# The tail after a tab page's own `element` step, or the reference unchanged when
# it does not start with one.
#
# `selector_element_pairs[i]` names a `WidgetTabPage`, and the tab's content is
# that page's `element`. The tabbed pane adds the step only for a page whose
# element is a foreign document — a page holding a widget keeps its own path — so
# a reference that comes back from below carries it or does not, and both name the
# same place.
function _after_element_step(reference)
    reference isa ConcreteReference || return reference
    head = reference.head
    (head isa FieldReferenceStep && head.name == "element") || return reference
    reference.tail
end

# A tab's content belongs to a foreign domain, so it is not this projection's to
# print: it passes through unchanged and the renderer below reads it. Only pane
# nodes recurse.
_recurse(recursion, document, ctx) =
    (recursion !== nothing && document isa PaneDocument) ?
        print_child(recursion, document, ctx) : SimpleIoMap(nothing, document, document)

# The forward image of a reference through a child IoMap, empty when the child
# says nothing. A pass-through IoMap (`projection === nothing`) carries a foreign
# document, whose own reference vocabulary the widget tree keeps unchanged.
function _child_forward(child_iomap, reference)
    child_iomap.projection === nothing && return reference
    image = map_reference_forward(child_iomap.projection, child_iomap, reference)
    # A typed terminal, because `@reference` refuses an under-typed path: the
    # child said nothing, so the image ends on the widget the child printed.
    image === nothing ? EmptyReference(WidgetDocument) : image
end

function _child_backward(child_iomap, reference)
    child_iomap.projection === nothing && return reference
    map_reference_backward(child_iomap.projection, child_iomap, reference)
end

# The routing prefix of a selection: the field step and the index step, with any
# deeper suffix dropped. Two nodes, not one — with the node types folded in,
# `elements` and `[i]` are separate path nodes, and truncating to the head alone
# would drop the index the routing needs.
function _index_prefix(selection)
    selection isa ConcreteReference || return selection
    tail = selection.tail
    if tail isa ConcreteReference && tail.head isa RangeReferenceStep
        return ConcreteReference(selection.type, selection.head,
                   ConcreteReference(tail.type, tail.head, EmptyReference(tail.tail.type)))
    end
    ConcreteReference(selection.type, selection.head, EmptyReference())
end

# Wire a widget's selection cell to the forward image of `source`'s selection,
# and its mouse target cell to the image of the mouse target of `source`.
# `get_routing` answers the part of the selection that the widget needs, which is
# the routing prefix unless the caller says more, and `get_target_routing` the
# part of the mouse target.
function _forward_selection!(widget, source, projection, iomap, get_routing = _index_prefix;
                             get_target_routing = get_routing)
    source_selection = getfield(source, :selection)
    map_forward(path) = map_reference_forward(projection, iomap, get_routing(path))
    map_target_forward(path) = map_reference_forward(projection, iomap, get_target_routing(path))
    set_cell_computation!(getfield(widget, :selection), () -> begin
        # The stored path, live or dormant: a group that lost the focus still shows
        # the tab it was showing, so its widget image must name that tab.
        selection = _get_stored_selection_value(source_selection[])
        selection === nothing && return nothing
        map_forward(selection)
    end)
    hasfield(typeof(widget), :mouse_target) &&
        set_cell_computation!(getfield(widget, :mouse_target),
                              () -> map_mouse_target_forward(source, map_target_forward))
end

# ── PaneTree ───────────────────────────────────────────────────────────────

# The tree is transparent: it prints as its root, and adds one field step to the
# paths that pass through it.
function print_document(p::PaneTreeToWidget, recursion, tree::PaneTree,
                        ctx::PrinterContext)
    # The splits read the tree, for the group that fills the window.
    root_ctx = with_property(ctx, :pane_tree, tree)
    root_iomap = make_reconciled_child_iomap_cell(
        () -> tree.root,
        root -> _recurse(recursion, root,
                         make_child_context(root_ctx, tree, (@reference_step root))))
    available = (get_exact_width(ctx) === nothing || get_exact_height(ctx) === nothing) ?
                nothing : (get_exact_width(ctx), get_exact_height(ctx))

    # The layout, and one layer over it. A `WidgetComposite` is what can carry the
    # overlay: its children fill it (`Fill` on both axes), so the panes divide the
    # whole window, and it places each child at its own position, so the indicator
    # can sit anywhere over them; the indicator authors its size, which wins over
    # the fill. (A `StackLayout` clears the available size for its children, which
    # would collapse the split panes to their intrinsic sizes.)
    indicator = _drop_indicator(tree, available)
    composite = WidgetComposite(Any[]; child_width = Fill, child_height = Fill)
    set_cell_computation!(getfield(composite.elements, :elements),
                       () -> Cell[Cell(root_iomap[].output), Cell(indicator)])
    iomap = PaneTreeToWidgetIoMap(p, tree, composite, root_iomap, available)
    # The pane layer is slot 1, and the indicator never takes a keystroke. A key
    # reaches the pane layer whenever the focus is in the tree, and the pane
    # widgets route it on by their own selections. The composite names the layer
    # as a whole — and rings it — only when the tree's root is selected whole;
    # otherwise its selection is the image of the step the root takes, which is
    # all the routing reads and all the forward maps below take.
    map_forward(path) = begin
        path isa ConcreteReference || return nothing
        rest = _after_field(path, "root")
        rest === nothing && return nothing
        rest isa EmptyReference && return _make_pane_layer_path()
        map_reference_forward(p, iomap, ConcreteReference(path.type, path.head, _index_prefix(rest)))
    end
    set_cell_computation!(getfield(composite, :selection), () -> map_forward(get_selection(tree)))
    set_cell_computation!(getfield(composite, :mouse_target),
                          () -> map_mouse_target_forward(tree, map_forward))
    iomap
end

_make_pane_layer_path() = @reference ::WidgetComposite.elements::CellVector[1]::WidgetDocument

# ── The drop indicator ─────────────────────────────────────────────────────
#
# While a tab is held, one muted rectangle shows where it would land: the whole
# of the target group for a drop that moves the tab into it, and the half a new
# pane would take for a drop on an edge band. It is a single widget whose cells
# read the drag, so showing and moving it costs no re-print — and it is always in
# the tree, just invisible, so the widget tree keeps its shape.
function _drop_indicator(tree::PaneTree, available)
    indicator = WidgetHighlight(; visible = false)
    rectangle() = _drop_indicator_rectangle(tree, available)
    set_cell_computation!(getfield(indicator, :position), () -> begin
        r = rectangle()
        r === nothing ? Point2D(0, 0) : Point2D(r[1], r[2])
    end)
    set_cell_computation!(getfield(indicator, :width),
                       () -> (r = rectangle(); r === nothing ? 0 : r[3]))
    set_cell_computation!(getfield(indicator, :height),
                       () -> (r = rectangle(); r === nothing ? 0 : r[4]))
    set_cell_computation!(getfield(indicator, :visible), () -> rectangle() !== nothing)
    indicator
end

# The pixel rectangle the indicator marks, or `nothing` when no drag is over a
# group. An edge band shows the half the new pane would take; the strip and the
# middle show the whole group, because that is where the tab would go.
function _drop_indicator_rectangle(tree::PaneTree, available)
    available === nothing && return nothing
    state = getfield(tree, :drop)[]
    state === nothing && return nothing
    target = state.target
    target === nothing && return nothing
    # A place in a strip shows as the line that the strip draws, not as a rectangle.
    (state.zone === :strip && state.place !== nothing) && return nothing
    r = get_pane_rectangle(tree, target)
    r === nothing && return nothing
    width, height = Int(available[1][]), Int(available[2][])
    (width <= 0 || height <= 0) && return nothing
    x, y, w, h = state.zone === :left  ? (r.x,             r.y,             r.w / 2, r.h) :
                 state.zone === :right ? (r.x + r.w / 2,   r.y,             r.w / 2, r.h) :
                 state.zone === :above ? (r.x,             r.y,             r.w,     r.h / 2) :
                 state.zone === :below ? (r.x,             r.y + r.h / 2,   r.w,     r.h / 2) :
                                         (r.x,             r.y,             r.w,     r.h)
    (round(Int, x * width), round(Int, y * height),
     round(Int, w * width), round(Int, h * height))
end

# The layout sits in slot 1 of the overlay composite, so every path through this
# projection gains that hop.
function map_reference_forward(::PaneTreeToWidget, iomap::PaneTreeToWidgetIoMap, reference)
    @reference_case reference begin
        ::PaneTree.root.rest... => begin
            inner = _child_forward(iomap.root_iomap, rest)
            @reference ::WidgetComposite.elements::CellVector[1].^(inner)
        end
    end
end

function map_reference_backward(::PaneTreeToWidget, iomap::PaneTreeToWidgetIoMap, reference)
    # The composite that holds the layout is the view of the tree, whole.
    reference isa EmptyReference && return EmptyReference(PaneTree)
    @reference_case reference begin
        ::WidgetComposite.elements{s:e}.rest... => begin
            s == 0 || return nothing        # slot 2 is the indicator: nothing to map
            inner = _child_backward(iomap.root_iomap, rest)
            inner === nothing && return nothing
            concat_references(
                ConcreteReference(PaneTree, FieldReferenceStep("root"), EmptyReference()),
                inner)
        end
    end
end

# ── PaneSplit ──────────────────────────────────────────────────────────────

function print_document(p::PaneSplitToWidgetSplitPane, recursion, split::PaneSplit,
                        ctx::PrinterContext)
    element_iomaps = make_reconciled_child_iomaps_cell(
        () -> split.elements,
        (index, element) -> _recurse(recursion, element,
            make_element_context(ctx, split, index, i -> ((@reference_step elements), (@reference_step [i])))))

    axis = get_pane_split_axis(split)
    # `axis` is what the widget calls its orientation: a vertical split lays its
    # children out horizontally.
    horizontal = axis === :horizontal
    available = horizontal ? get_exact_width(ctx) : get_exact_height(ctx)
    # With an allocation to divide, a slot prefers nothing of its own and takes
    # its weighted share of the whole. Without one there is no total to divide,
    # so the slots keep their intrinsic sizes.
    preferred = available === nothing ? nothing : 0

    # The slots follow the elements and nothing else. The weight and the maximum of
    # a slot are cells of its constraint, so a drag of a divider of the tree changes
    # the shares, a maximize closes the slots of the other groups, and the split pane
    # prints no slot again: the view state of each group, such as the place of a
    # divider inside it, stays.
    tree = get_property(ctx, :pane_tree, nothing)
    pane = WidgetSplitPane(axis, Any[])
    set_cell_computation!(pane, () -> begin
        iomaps = element_iomaps[]
        Any[_constrain(iomaps[i].output, horizontal, () -> _get_pane_slot_weight(split, i),
                       () -> _get_pane_slot_maximum(tree, split, i), preferred)
            for i in eachindex(iomaps)]
    end)

    iomap = PaneSplitToWidgetSplitPaneIoMap(p, split, pane, element_iomaps)
    _forward_selection!(pane, split, p, iomap)
    iomap
end

# The share of the element `index` of `split`.
function _get_pane_slot_weight(split::PaneSplit, index::Int)
    weights = get_pane_normalized_weights(get_pane_weights(split))
    index <= length(weights) ? weights[index] : 1.0
end

# The maximum extent of the element `index` of `split`: 0 while a group that the
# element does not hold fills the window, which closes its slot, and none otherwise.
function _get_pane_slot_maximum(tree, split::PaneSplit, index::Int)
    tree isa PaneTree || return nothing
    group = find_pane_maximized_group(tree)
    (group === nothing || index > length(split.elements)) && return nothing
    any(member -> member === group, get_pane_groups(split.elements[index])) ? nothing : 0
end

# `child` in a constraint whose weight and maximum on the axis of the split
# `weight` and `maximum` compute. Neither is read here, so the list of slots reads
# neither.
function _constrain(child, horizontal::Bool, weight::Function, maximum::Function, preferred)
    constraint = horizontal ? LayoutConstraint(child; preferred_width = preferred) :
                              LayoutConstraint(child; preferred_height = preferred)
    set_cell_computation!(getfield(constraint, horizontal ? :weight_width : :weight_height), weight)
    set_cell_computation!(getfield(constraint, horizontal ? :max_width : :max_height), maximum)
    constraint
end

function map_reference_forward(::PaneSplitToWidgetSplitPane,
                               iomap::PaneSplitToWidgetSplitPaneIoMap, reference)
    @reference_case reference begin
        ::PaneSplit.elements[i].rest... => begin
            iomaps = iomap.element_iomaps
            (1 <= i <= length(iomaps)) || return nothing
            inner = _child_forward(iomaps[i], rest)
            @reference ::WidgetSplitPane.elements::CellVector[i]::LayoutConstraint.child.^(inner)
        end
    end
end

function map_reference_backward(::PaneSplitToWidgetSplitPane,
                                iomap::PaneSplitToWidgetSplitPaneIoMap, reference)
    # The split pane is the view of the split, whole: a part that names the pane
    # itself, as a divider that starts a drag does, names the split.
    reference isa EmptyReference && return EmptyReference(PaneSplit)
    # Each slot is wrapped in a `LayoutConstraint`, so the split pane's reader
    # prepends `elements[i].child` to whatever the slot answered.
    @reference_case reference begin
        ::WidgetSplitPane.elements{s:e}.child.rest... => begin
            i = s + 1
            iomaps = iomap.element_iomaps
            i <= length(iomaps) || return nothing
            inner = _child_backward(iomaps[i], rest)
            inner === nothing && return nothing
            concat_references(
                ConcreteReference(PaneSplit, FieldReferenceStep("elements"),
                    ConcreteReference(CellVector, RangeReferenceStep(i - 1, i),
                                      EmptyReference())),
                inner)
        end
    end
end

# ── PaneGroup ──────────────────────────────────────────────────────────────

function print_document(p::PaneGroupToWidgetTabbedPane, recursion, group::PaneGroup,
                        ctx::PrinterContext)
    # One entry per tab: the content's IoMap, and the widget it draws as.
    #
    # Nothing is wrapped around it. Keeping a tab inside its own pane is the tabbed
    # pane's own work — it bounds the page, so it clips the page (see §3b of
    # layout-rules.md). A scroll pane here would clip too, but it would also take
    # the scroll: a content that manages its own panes, such as a transcript above
    # a composer, would scroll as one block.
    content_iomaps = make_reconciled_child_iomaps_cell(
        () -> Any[tab.content for tab in group.tabs],
        (index, content) -> begin
            child = _recurse(recursion, content,
                make_element_context(ctx, group, index,
                                     i -> ((@reference_step tabs), (@reference_step [i]), (@reference_step content))))
            (iomap = child, pane = child.output)
        end)

    # Every group offers the whole vocabulary of the strip: close a tab, open one,
    # and grab one. The other commands of a tab are in the menu of its header.
    pane = WidgetTabbedPane(Any[]; closable = true, new_tab = true, draggable = true)
    set_cell_computation!(pane, () -> begin
        entries = content_iomaps[]
        tabs = group.tabs
        Any[_make_tab_page(pane, i, tabs[i], entries[i].pane) for i in eachindex(entries)]
    end)

    # The line at the place in the strip where the held tab would land: a cell of
    # the drag of the tree, so a move of the line prints no page again.
    tree = get_property(ctx, :pane_tree, nothing)
    tree isa PaneTree &&
        set_cell_computation!(getfield(pane, :drop_place), () -> _get_shown_drop_place(tree, group))

    iomap = PaneGroupToWidgetTabbedPaneIoMap(p, group, pane, content_iomaps)
    _forward_selection!(pane, group, p, iomap, selection -> _get_group_routing(group, selection);
                        get_target_routing = _get_group_target_routing)
    iomap
end

# The place in the strip of `group` where a tab that a drag carries over `tree`
# would land, or `nothing`. A place on either side of the held tab in its own group
# moves nothing, so it shows no line.
function _get_shown_drop_place(tree::PaneTree, group::PaneGroup)
    drop = getfield(tree, :drop)[]
    (drop === nothing || drop.target !== group || drop.zone !== :strip) && return nothing
    place = drop.place
    place === nothing && return nothing
    dragged = drop.dragged
    _is_drop_in_place(dragged.group, dragged.index, group, place) ? nothing : place
end

# Whether a drop of tab `index` of `source` at `place` of the strip of `target`
# leaves the tab where it is: the target is its own group, and the place is on
# either side of it.
_is_drop_in_place(source, index::Int, target, place::Int) =
    target === source && (place == index || place == index + 1)

# The label of a tab in the strip: its name, and the icon, the role of the icon,
# the badges and the tooltip of its title. The five are cells of their own that
# read the title, so a title that follows a state redraws the strip and does not
# rebuild the pages. A title with no name shows the title of its document, which
# can follow a state too, such as the page of a navigator.
function _make_tab_label(tab::PaneTab)
    title = tab.title
    WidgetTabLabel(() -> get_pane_tab_title_string(tab);
                   icon = () -> title.icon, icon_role = () -> title.icon_role,
                   badges = () -> title.badges, tooltip = () -> title.tooltip)
end

# The part of a group's selection that its tabbed pane needs. A live caret or range
# in the name of a tab, and the name as a whole, pass whole, because the tab bar
# draws them and reads the keys in the name; everything else is the routing prefix.
# A group that lost the focus shows no caret in a name.
_get_group_routing(group::PaneGroup, selection) =
    (is_live_selection(group) && (_is_place_in_tab_name(selection) || _is_tab_name(selection))) ? selection :
    _index_prefix(selection)

# Whether `selection` names the name of a tab as a whole.
_is_tab_name(selection) = (@reference_case selection begin
    ::PaneGroup.tabs[i].rest... => _is_title_name_path(rest)
end) === true

# The page of tab `i` of the strip `pane`, which shows `content`. The strip is the
# output of this projection, so the close button of the page holds the part of the
# mouse target of the strip that names it, as each output path does: the button
# shows its surface under the pointer by its own mouse target.
function _make_tab_page(pane::WidgetTabbedPane, i::Int, tab::PaneTab, content)
    page = WidgetTabPage(_make_tab_label(tab), content)
    set_output_path_computations!(page.close, pane, path -> _get_close_button_path(path, i))
    page
end

# The part of `path`, a path of the strip, below the close button of tab `i`, or
# `nothing` when `path` does not name that button.
function _get_close_button_path(path, i::Int)
    path isa ConcreteReference || return nothing
    steps = collect(get_reference_steps(strip_reference_types(path)))
    (length(steps) >= 3 && steps[1] == FieldReferenceStep("selector_element_pairs") &&
     steps[2] isa RangeReferenceStep && steps[2].start + 1 == i &&
     steps[3] == FieldReferenceStep("close")) || return nothing
    foldr(ConcreteReference, steps[4:end]; init = EmptyReference())
end

# The part of a group's mouse target that its tabbed pane needs. A path into the
# title of a tab passes whole, because the strip draws the title as the header of
# the tab, and shows the close button of the header under the pointer, and so does
# a path to the close button, which shows its surface under the pointer;
# everything else is the routing prefix.
_get_group_target_routing(path) =
    (_is_tab_title_path(path) || _is_tab_close_path(path)) ? path : _index_prefix(path)

_is_tab_title_path(path) = (@reference_case path begin
    ::PaneGroup.tabs[i].rest... => _is_title_path(rest)
end) === true

_is_tab_close_path(path) = (@reference_case path begin
    ::PaneGroup.tabs[i].rest... => _is_close_button_reference(rest)
end) === true

# The close button of a tab is a part that this projection puts in the strip, and
# it has no place in the group. A path names it as the tab and a step that this
# projection introduced, whose output path is the field of the button in the page.
_make_close_button_path() = Reference(FieldReferenceStep("close"))

# Whether `rest`, a path below a tab, names its close button.
_is_close_button_reference(rest) =
    rest isa ConcreteReference && _is_close_button_step(rest.head)

_is_close_button_step(step) =
    step isa ProjectionReferenceStep && step.projection isa PaneGroupToWidgetTabbedPane &&
    collect(get_reference_steps(strip_reference_types(step.output_path))) == [FieldReferenceStep("close")]

# Whether `rest`, a path below a tab page of the widget, goes into its close
# button.
_is_close_path(rest) = (@reference_case rest begin
    ::WidgetTabPage.close.inner... => true
end) === true

_is_place_in_tab_name(selection) = (@reference_case selection begin
    ::PaneGroup.tabs[i].rest... => _find_title_range(rest) !== nothing
end) === true

# The place in the name of a tab, a caret or a range, as its range step, or
# `nothing` when the path below the tab is no place in its name.
_find_title_range(rest) = @reference_case rest begin
    ::PaneTab.title.name.value{s:e} => _get_last_range_step(rest)
end

# Whether `rest`, a path below a tab, goes into its title.
_is_title_path(rest) = (@reference_case rest begin
    ::PaneTab.title.inner... => true
end) === true

# Whether `rest`, a path below a tab, names the name of its title as a whole: the
# name, or its text.
function _is_title_name_path(rest)
    steps = collect(get_reference_steps(strip_reference_types(rest)))
    steps == [FieldReferenceStep("title"), FieldReferenceStep("name")] ||
        steps == [FieldReferenceStep("title"), FieldReferenceStep("name"), FieldReferenceStep("value")]
end

# Whether `rest`, a path below a tab page of the widget, names the text of its
# label as a whole.
_is_selector_text_path(rest) =
    collect(get_reference_steps(strip_reference_types(rest))) == [FieldReferenceStep("selector"), FieldReferenceStep("text")]

# The place in the name that a tab page of the widget holds, as its range step.
_find_selector_range(rest) = @reference_case rest begin
    ::WidgetTabPage.selector.text{s:e} => _get_last_range_step(rest)
end

# Whether `rest`, a path below a tab page of the widget, goes into its selector,
# the header of the tab.
_is_selector_path(rest) = (@reference_case rest begin
    ::WidgetTabPage.selector.inner... => true
end) === true

_get_last_range_step(reference) = last(get_reference_steps(strip_reference_types(reference)))

# A range in the name of a tab, or in the text of its label, in the direction of
# the range.
_make_name_range_step(range) = RangeReferenceStep(range.start, range.stop, get_range_direction(range))

function map_reference_forward(::PaneGroupToWidgetTabbedPane,
                               iomap::PaneGroupToWidgetTabbedPaneIoMap, reference)
    @reference_case reference begin
        ::PaneGroup.tabs[i].rest... => begin
            entries = iomap.content_iomaps
            (1 <= i <= length(entries)) || return nothing
            # A place in the name is the place in the name the tab page holds.
            range = _find_title_range(rest)
            range === nothing ||
                return concat_references(
                    @reference(::WidgetTabbedPane.selector_element_pairs::CellVector[i]::WidgetTabPage.selector::WidgetTabLabel.text::String),
                    ConcreteReference(String, _make_name_range_step(range), EmptyReference(Position)))
            # The name as a whole is the text of the label as a whole.
            _is_title_name_path(rest) &&
                return @reference ::WidgetTabbedPane.selector_element_pairs::CellVector[i]::WidgetTabPage.selector::WidgetTabLabel.text::String
            # The header is the view of the title, so any other part of the title is
            # the header, as the pointer on the header is the title.
            _is_title_path(rest) &&
                return @reference ::WidgetTabbedPane.selector_element_pairs::CellVector[i]::WidgetTabPage.selector::WidgetTabLabel
            _is_close_button_reference(rest) &&
                return @reference ::WidgetTabbedPane.selector_element_pairs::CellVector[i]::WidgetTabPage.close::WidgetToolbarItem
            # The node at `[i]` is the tab page, and the content is its `element`. A
            # selection that names the tab whole names the page.
            inside = _get_tab_content_path(rest)
            inside === nothing &&
                return @reference ::WidgetTabbedPane.selector_element_pairs::CellVector[i]::WidgetTabPage
            inner = _child_forward(entries[i].iomap, inside)
            # The content's type differs from tab to tab, so the checkpoints of the
            # element are read off the document the tab prints. A content whose
            # image is a path of several steps without types, such as the view of
            # a data frame in a chain of a view and a layout, gets every one, as
            # the splice below needs.
            image = inner isa EmptyReference ?
                    EmptyReference(get_reference_node_type(entries[i].pane)) :
                    is_fully_typed_reference(_typed_head(inner, entries[i].pane)) ?
                    _typed_head(inner, entries[i].pane) :
                    annotate_reference_types(entries[i].pane, strip_reference_types(inner))
            @reference ::WidgetTabbedPane.selector_element_pairs::CellVector[i]::WidgetTabPage.element.^(image)
        end
    end
end

# The path inside the content of a tab, or `nothing` when `rest` does not enter the
# content: a selection of the tab whole, or of its title.
function _get_tab_content_path(rest)
    @reference_case rest begin
        ::PaneTab.content.inner... => inner
    end
end

function map_reference_backward(p::PaneGroupToWidgetTabbedPane,
                                iomap::PaneGroupToWidgetTabbedPaneIoMap, reference)
    # The tabbed pane is the view of the group, whole.
    reference isa EmptyReference && return EmptyReference(PaneGroup)
    @reference_case reference begin
        ::WidgetTabbedPane.selector_element_pairs{s:e}.rest... => begin
            i = s + 1
            entries = iomap.content_iomaps
            i <= length(entries) || return nothing
            # A bare `selector_element_pairs[i]` is a tab-strip click: it names the
            # tab and nothing in it.
            tab = @reference ::PaneGroup.tabs::CellVector[i]::PaneTab
            rest isa EmptyReference && return tab
            # A place in the text of the label is the place in the name, while it
            # is inside the name: a name with no text shows a stand-in, which no
            # edit reaches.
            range = _find_selector_range(rest)
            if range !== nothing
                name = something(iomap.input.tabs[i].title.name.value, "")
                range.stop <= length(name) || return nothing
                return concat_references(
                    @reference(::PaneGroup.tabs::CellVector[i]::PaneTab.title::PaneTabTitle.name::PrimitiveString.value::String),
                    ConcreteReference(String, _make_name_range_step(range), EmptyReference(Position)))
            end
            # The text of the label as a whole is the name as a whole.
            _is_selector_text_path(rest) &&
                return @reference ::PaneGroup.tabs::CellVector[i]::PaneTab.title::PaneTabTitle.name::PrimitiveString.value::String
            # The header of a tab is the view of its title, so any other part of
            # the header names the title whole, as the pointer on it does.
            _is_selector_path(rest) &&
                return @reference ::PaneGroup.tabs::CellVector[i]::PaneTab.title::PaneTabTitle
            # The close button of a tab is a part that this projection put there.
            _is_close_path(rest) &&
                return concat_references(tab, make_introduced_reference(p, PaneTab, _make_close_button_path()))
            # `concat_references`, not the `^` splice of `@reference`: the splice
            # hoists the spliced path's leading type onto the node before it, so a
            # content path that starts at its own checkpoint would overwrite
            # `::PaneTab` and leave every node below untyped. A selection whose
            # checkpoints moved matches no document.
            content = concat_references(tab,
                ConcreteReference(FieldReferenceStep("content"), EmptyReference()))
            inside = _after_element_step(rest)
            # `.element` and nothing after it names the tab's CONTENT, whole — not
            # the tab. An Alt+double click on a pane answers this, and so does a
            # document-replace that swaps the whole content, such as the one the
            # Insert key makes on an empty tab. Answering the tab there would write
            # the new document over the `PaneTab` itself and take the layout with
            # it.
            inside isa EmptyReference && return concat_references(content,
                EmptyReference(get_reference_node_type(entries[i].iomap.input)))
            # Anything deeper is a click INSIDE the tab, and it must reach the
            # document the tab holds. A caret is the case that shows it: a click in
            # a form field of a pane's content answers a path into that field, and
            # an answer truncated to the tab leaves the field with no caret and the
            # next key with nowhere to go.
            inner = _child_backward(entries[i].iomap, inside)
            # A content that claims nothing still says which pane was pointed at.
            inner === nothing && return tab
            concat_references(content, _typed_head(inner, entries[i].iomap.input))
        end
    end
end

# ── The reader ─────────────────────────────────────────────────────────────
#
# Everything the strip and the splitter *report* is answered here, at the tree,
# for one reason: an edit needs the whole tree to name its target, and the tree
# projection is the only one that holds it. Each report carries the widget it came
# from, so the answer starts by finding the pane node that printed that widget.
#
# Every other payload — a reference-carrying operation, or a raw gesture — falls
# through to the generic reader, which re-targets references through
# `map_reference_backward` and hands a raw gesture to the tree's own
# `@gestures` table.
#
# **One method per report**, rather than one method that takes any payload and
# forwards the rest. Each names the operation it answers, so what this projection
# claims is the list below and nothing else — every other payload, a text edit or
# a raw gesture included, reaches the generic reader by ordinary dispatch.

# A tab click arrives as a ReplaceSelectionOperation, which the generic reader
# re-targets through `map_reference_backward`: its bare
# `selector_element_pairs[i]` case answers `tabs[i]::PaneTab`.
#
# An Alt+double click inside a page names a part of the tab's document: the innermost
# whole part that the answer of the content reaches (`find_whole_part`), a
# document, a value that a field or one element holds, or a part that the
# content's projection drew. An answer that reaches no such part names the
# innermost document on its path, and any other answer — the tab, because the
# content maps nothing back — names the tab's content, as a whole.
function _select_page_content(tree::PaneTree, widget_operation, answer)
    (widget_operation isa ReplaceSelectionOperation && _is_inside_page(widget_operation.path)) ||
        return answer
    answer isa ReplaceSelectionOperation || return answer
    whole = find_whole_part(tree, answer.path)
    selected = whole === answer.path ? answer : ReplaceSelectionOperation(whole)
    has_introduced_step(whole) && return selected
    target = evaluate_reference(tree, whole, nothing)
    (is_whole_selection(tree, whole) && !(target isa PaneDocument)) && return selected
    innermost = _find_innermost_document_path(tree, whole)
    innermost === nothing || return ReplaceSelectionOperation(innermost)
    rest = _after_field(answer.path, "root")
    rest === nothing && return answer
    found = _focus_walk(tree.root, rest)
    found === nothing && return answer
    group, index = found[1], found[2]
    index == 0 && return answer
    content = get_pane_content_path(tree, group, index)
    content === nothing ? answer : ReplaceSelectionOperation(content)
end

# The longest prefix of `path` that names a document inside a tab, or `nothing`.
# The walk skips a collection, and gives up at a pane.
function _find_innermost_document_path(tree::PaneTree, path)
    steps = collect(get_reference_steps(strip_reference_types(path)))
    for n in (length(steps) - 1):-1:1
        prefix = foldr(ConcreteReference, steps[1:n]; init = EmptyReference())
        node = evaluate_reference(tree, prefix, nothing)
        node isa PaneDocument && return nothing
        (node isa Document && !(node isa CollectionDocument)) &&
            return annotate_reference_types(tree, prefix)
    end
    nothing
end

# Whether a widget path goes into a tab's page: past `selector_element_pairs[i]`
# into its `element`.
function _is_inside_page(path)
    steps = get_reference_steps(strip_reference_types(path))
    for k in (length(steps) - 2):-1:1
        step = steps[k]
        (step isa FieldReferenceStep && step.name == "selector_element_pairs") || continue
        next = steps[k + 2]
        return next isa FieldReferenceStep && next.name == "element"
    end
    false
end

function map_operation_backward(p::PaneTreeToWidget, iomap::PaneTreeToWidgetIoMap,
                     operation::CloseTabOperation)
    group = _pane_node_for(iomap, operation.widget)
    group isa PaneGroup || return nothing
    make_pane_close_tab_operation(iomap.input, group, operation.tab_index)
end

function map_operation_backward(p::PaneTreeToWidget, iomap::PaneTreeToWidgetIoMap,
                     operation::OpenTabOperation)
    group = _pane_node_for(iomap, operation.widget)
    group isa PaneGroup || return nothing
    make_pane_open_tab_operation(iomap.input, group, p.new_tab())
end

map_operation_backward(p::PaneTreeToWidget, iomap::PaneTreeToWidgetIoMap, operation::DragTabOperation) =
    _press_tab(iomap, operation, nothing)

map_operation_backward(p::PaneTreeToWidget, iomap::PaneTreeToWidgetIoMap,
            operation::ResizeSplitPaneOperation) =
    _read_resize(iomap.input, iomap, operation)

# The two ends of a splitter drag are the widget's own transient state — which
# splitter is held, and where it was grabbed. They carry the split pane itself, so
# the pane layer has nothing to add, and dropping them would leave the drag unable
# to start at all.
#
# The grab does need one thing: **its measurements cleared first**. The widget
# anchors a drag on its `sizes`, and materializes them only when they are empty —
# but this projection answers every resize with a *weight* write and never lets
# `sizes` be written, so they still hold what was measured at the first grab. A
# second drag would anchor on those, and the splitter would jump back to where the
# first one started. Clearing them makes the widget re-measure what is on screen.
map_operation_backward(::PaneTreeToWidget, iomap::PaneTreeToWidgetIoMap,
            operation::StartSplitterDragOperation) =
    _pane_node_for(iomap, operation.split) isa PaneSplit ?
        CompoundOperation(Any[
            ReplaceReferencedValueOperation(operation.split, "sizes", CellVector()),
            operation]) :
        operation      # a split a tab's content built: it keeps its own sizes
map_operation_backward(::PaneTreeToWidget, ::PaneTreeToWidgetIoMap,
            operation::EndSplitterDragOperation) = operation
map_operation_backward(::PaneTreeToWidget, ::PaneTreeToWidgetIoMap,
            operation::SetSplitterUnderPointerOperation) = operation

# The drag of a tab needs the raw gesture beside the operation that the layers
# below made of it: the press keeps its point, and a move with a button held
# starts the drag after the small move. The four-arg reader is where both are in
# hand. The parts of a drag that has started come by the path of the tree. Every
# other change reads exactly as the default reader of a stage does.
function read_intent(p::PaneTreeToWidget, recursion, change::Intent,
                     iomap::PaneTreeToWidgetIoMap)
    tree = iomap.input
    # An operation that code made at a node of the tree, such as an item of the
    # menu of a tab: this reader holds the place, so the operation comes back
    # rerooted by the route, as an operation from the tree.
    change.route isa ConcreteReference && change.operation !== nothing && change.gesture === nothing &&
        return Intent(nothing, reroot_operation(change.operation, Tuple(get_reference_steps(change.route))),
                      change.description, change.domain)
    # A command, or a listing, that a route carries to a part of the tree, such as
    # the command of an item of the menu of a tab: the tree does it at the rest of
    # the route, as the default reader of a stage does.
    change.route === nothing || change.operation !== nothing ||
        !(change.gesture isa Union{Command, CollectIntents}) ||
        return invoke(read_intent, Tuple{Projection,Any,Intent,Any}, p, recursion, change, iomap)
    state = getfield(tree, :drag)[]
    gesture = change.gesture
    state !== nothing && gesture isa Union{DragMove, DragEnd, DragCancel} &&
        return Intent(gesture, _read_tab_drag(iomap, state, gesture))
    gesture isa DragOver && return Intent(gesture, _read_tab_drag_over(iomap, gesture, change.operation))
    gesture isa DragDrop && return Intent(gesture, _read_tab_drop(iomap, gesture, change.operation))
    # The window of the tree closes: its tabs are released.
    gesture isa WindowClose && return Intent(gesture, _release_pane_tree_tabs(tree))
    state === nothing && is_outward_gesture(gesture) &&
        return Intent(gesture, _read_pane_outward(p, iomap, change))
    payload = change.operation === nothing ? gesture : change.operation
    answer = payload isa Operation ? map_operation_backward(p, iomap, payload) :
             read_gesture(p, iomap, payload)
    payload isa DragTabOperation && gesture isa MouseDown &&
        (answer = _press_tab(iomap, payload, (gesture.x, gesture.y)))
    (state === nothing || state.started) ||
        (answer = _join_tab_operations(_read_tab_press(iomap, state, gesture), answer))
    is_whole_selection_press(change.gesture) &&
        (answer = _select_page_content(tree, change.operation, answer))
    # A left press that nothing claimed still says which pane the user pointed at.
    # A pane is mostly empty space — its content is a document that ends where its
    # text ends — so without this a click beside the text would focus nothing.
    press = change.gesture
    answer === nothing && press isa MouseClick && press.button === :left &&
        (answer = _focus_from_press(iomap, press))
    gesture isa MouseMove && (answer = _join_tab_operations(answer, _read_drop_leave(iomap, gesture)))
    change.operation === nothing || (answer = _read_tree_rules(p, iomap, gesture, answer))
    Intent(change.gesture, answer)
end

# The rules of the tree read the answer of the child, as the rules of each level do
# in the generic reader: a rule replaces the answer only when its `override`
# condition holds for it, such as the double click on the header of a tab, which
# adds the maximize to the choice of the tab. An answer that collects, such as the
# layers of a menu, is no answer for the rules.
function _read_tree_rules(p::PaneTreeToWidget, iomap::PaneTreeToWidgetIoMap, gesture, answer)
    (gesture === nothing || gesture isa CollectIntents || !(answer isa Operation) ||
     is_collecting_operation(answer)) && return answer
    own = read_gesture(p, iomap, gesture; answer)
    own isa Operation ? own : answer
end

# A move at a point where the tree has no group, such as the move to `(-1, -1)` that
# a container gives the part that the pointer left: a tab that a drag carries is no
# longer over the tree, so the tree puts away where it would land, and no group
# takes the tab there.
function _read_drop_leave(iomap::PaneTreeToWidgetIoMap, move::MouseMove)
    tree = iomap.input
    getfield(tree, :drop)[] === nothing && return nothing
    _drop_target(iomap, move.x, move.y) === nothing || return nothing
    CompoundOperation(Any[_drop_write(tree, nothing),
                          make_screen_pointer_shape_operation(_get_tab_drop_shape(nothing))])
end

# A right click and a dwell go out from the part under the pointer. The stage
# below reads the documents of the content of a tab, and the pane documents on
# the path to the part, such as the tab, its group and the tree, read the gesture
# here by the rule of `read_gesture_outward`. The path is the mouse target of the
# tree.
function _read_pane_outward(p::PaneTreeToWidget, iomap::PaneTreeToWidgetIoMap, change::Intent)
    tree = iomap.input
    answer = change.operation === nothing ? nothing : map_operation_backward(p, iomap, change.operation)
    (steps, tab) = _walk_pane_path(tree, get_mouse_target(tree))
    read_gesture_outward(answer, change.gesture, tree; steps, with_part = tab === nothing)
end

# The steps of `path`, a path from the tree, that stay in the pane tree, and the
# tab whose content the last of them goes into, or `nothing` when the part at
# their end belongs to the pane tree. The content of a tab is the one place where
# a document of another domain enters the tree, and the stage below reads it.
function _walk_pane_path(tree::PaneTree, path)
    steps = ReferenceStep[]
    path isa ConcreteReference || return (steps, nothing)
    node = tree
    for step in get_reference_steps(path)
        parent = node
        node = evaluate_reference_step(step, node, _NOT_REACHED)
        node === _NOT_REACHED && break
        push!(steps, step)
        parent isa PaneTab && step isa FieldReferenceStep && step.name == "content" &&
            return (steps, parent)
    end
    (steps, nothing)
end

function _focus_from_press(iomap::PaneTreeToWidgetIoMap, press)
    landing = _drop_target(iomap, press.x, press.y)
    landing === nothing && return nothing
    group = landing[1]
    tree = iomap.input
    focus = get_pane_focus(tree)
    (focus !== nothing && focus[1] === group) && return nothing
    make_pane_focus_operation(tree, group, get_pane_shown_tab_index(group))
end

# ── The drag ───────────────────────────────────────────────────────────────
#
# A drag of a tab has two sides, and each keeps its own transient state on its tree:
#
#   * `PaneTree.drag` holds `(group, index, origin, started, outside)` while a tab of
#     this tree is held: where it came from, the point of the press, whether the drag
#     has started, and whether the pointer is outside every window, where the label
#     of the tab follows it. The tree is the part whose drag is on: it starts the drag after the
#     small move, so a press that does not move is still a click, and the drag
#     wrapper then sends it `DragMove`, `DragEnd` and `DragCancel` by its path.
#   * `PaneTree.drop` holds `(target, zone, place, dragged)` while a drag that carries
#     a tab is over this tree: where the tab would land. The drag wrapper sends the
#     tree `DragOver` and `DragDrop` by position, so the tree under the pointer reads
#     them, whichever tree the tab came from. `place` is the place in the strip of the
#     target when the zone is `:strip`: the strip of the group reports it
#     (`DropTabOperation`), because only the strip knows where its tabs are; it is
#     `nothing` in any other zone.
#
# Each write carries the tree itself and re-roots nowhere.
#
# The pointer is resolved against the **layout tree**, not against the printed
# canvas: the groups divide the available extent in proportion to their weights,
# so the unit-square rectangle of a group *is* where it is drawn. The tab strip
# is the one part that has a fixed height rather than a share, so its band is
# converted from pixels here.

const _PANE_STRIP_PIXELS = 32

# A drag in progress is the pointer's state and not the layout's, so the write is
# marked and no history records it; the drop is the edit.
_drag_write(tree, state) =
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(tree, "drag", state))
_drop_write(tree, state) =
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(tree, "drop", state))

# The pixels that a press on a tab moves before it drags the tab.
const _TAB_DRAG_START = 5

# A press on a tab of a pane that can be dragged: the tree keeps the tab and the
# point of the press, and no drag is on yet.
function _press_tab(iomap::PaneTreeToWidgetIoMap, operation::DragTabOperation, origin)
    group = _pane_node_for(iomap, operation.widget)
    group isa PaneGroup || return nothing
    (1 <= operation.tab_index <= length(group.tabs)) || return nothing
    _drag_write(iomap.input, (group = group, index = operation.tab_index, origin = origin,
                              started = false, outside = false))
end

# The thing that the drag of tab `index` of `group` of `tree` carries.
_make_tab_dragged(tree::PaneTree, group::PaneGroup, index::Integer) =
    (tree = tree, group = group, index = Int(index))

# Whether `dragged`, the thing that a drag carries, is a tab of a tree.
_is_tab_dragged(dragged) =
    dragged isa NamedTuple && haskey(dragged, :tree) && dragged.tree isa PaneTree &&
    haskey(dragged, :group) && haskey(dragged, :index)

# Before the drag of a tab starts: a move with a button held past the small move
# starts it, and the tree is the part whose drag is on; a release ends the press,
# which was a click, so the click selects the tab. A grab with no point of a
# press, which code makes, starts at the first move with a button held.
function _read_tab_press(iomap::PaneTreeToWidgetIoMap, state, gesture)
    tree = iomap.input
    gesture isa MouseUp && return _drag_write(tree, nothing)
    (gesture isa MouseMove && !is_move_without_button(gesture)) || return nothing
    if state.origin !== nothing
        ox, oy = state.origin
        hypot(gesture.x - ox, gesture.y - oy) >= _TAB_DRAG_START || return nothing
    end
    CompoundOperation(Any[
        _drag_write(tree, merge(state::NamedTuple, (started = true,))),
        StartDragOperation(EmptyReference(), _make_tab_dragged(tree, state.group, state.index)),
        make_screen_pointer_shape_operation(_get_tab_drop_shape(state.group))])
end

# The shape of the pointer during the drag of a tab: the closed hand where a group
# takes the tab, the crossed circle where none does.
_get_tab_drop_shape(target) = target === nothing ? :crossed_circle : :closed_hand

# The parts of the drag of a held tab, which come by the path of the tree. Where the
# tab lands in a window is the work of the tree under the pointer, which reads
# `DragOver` and `DragDrop`. Outside every window the label of the tab follows the
# pointer, and a release there moves the tab to a new window. The release and a
# cancel end the drag.
function _read_tab_drag(iomap::PaneTreeToWidgetIoMap, state, gesture)
    tree = iomap.input
    gesture isa DragMove && return _read_tab_outside(iomap, state, gesture)
    ends = Any[_drag_write(tree, nothing), make_screen_pointer_shape_operation(nothing)]
    state.outside && push!(ends, ReplaceViewStateOperation(PaneTabLabelOperation(nothing)))
    if gesture isa DragEnd && gesture.outside && can_move_pane_tab_out(tree) &&
       1 <= state.index <= length(state.group.tabs)
        width, height = _get_group_pixel_size(iomap, state.group)
        move = MovePaneTabToWindowOperation(tree, state.group, state.group.tabs[state.index];
                                            x = gesture.x, y = gesture.y, width, height)
        pushfirst!(ends, ReplaceViewStateOperation(move))
    end
    CompoundOperation(ends)
end

# A move of a held tab: outside every window its label follows the pointer, and back
# over a window the label goes. The only tab of a window shows no label, because a
# release outside moves it nowhere.
function _read_tab_outside(iomap::PaneTreeToWidgetIoMap, state, move::DragMove)
    tree = iomap.input
    if move.outside && can_move_pane_tab_out(tree) && 1 <= state.index <= length(state.group.tabs)
        label = ReplaceViewStateOperation(PaneTabLabelOperation(move.x, move.y, state.group.tabs[state.index]))
        state.outside && return label
        return CompoundOperation(Any[_drag_write(tree, merge(state::NamedTuple, (outside = true,))), label,
                                     make_screen_pointer_shape_operation(_get_tab_drop_shape(state.group))])
    end
    state.outside || return nothing
    CompoundOperation(Any[_drag_write(tree, merge(state::NamedTuple, (outside = false,))),
                          ReplaceViewStateOperation(PaneTabLabelOperation(nothing))])
end

# The size in pixels of the pane of `group`, at least the least size of a window, for
# a window that a tab of it goes out to.
function _get_group_pixel_size(iomap::PaneTreeToWidgetIoMap, group::PaneGroup)
    point = _get_view_point(iomap, 0, 0)
    r = get_pane_rectangle(iomap.input, group)
    (point === nothing || r === nothing) && return (800, 600)
    (max(_PANE_WINDOW_MINIMUM[1], round(Int, r.w * point.width)),
     max(_PANE_WINDOW_MINIMUM[2], round(Int, r.h * point.height)))
end

# A drag that carries a tab is over the tree at the point of `gesture`: the tree
# keeps where the tab would land, and a leave puts that away. `strip_answer` is what
# the widgets under the pointer answered to the same gesture: a `DropTabOperation`
# when the pointer is over the strip of a group.
function _read_tab_drag_over(iomap::PaneTreeToWidgetIoMap, gesture::DragOver, strip_answer)
    dragged = gesture.dragged
    _is_tab_dragged(dragged) || return nothing
    tree = iomap.input
    drop = getfield(tree, :drop)[]
    if is_drag_leave(gesture)
        drop === nothing && return nothing
        return _drop_write(tree, nothing)
    end
    target, zone, place = _find_tab_landing(iomap, dragged, gesture.x, gesture.y, strip_answer)
    _is_held_tab(dragged) || (target = nothing)
    new = target === nothing ? nothing : (target = target, zone = zone, place = place, dragged = dragged)
    # Only write when the landing moved, so a drag across a pane is not one write
    # per pixel. A landing that stays is still an answer: with none, the chain would
    # read the gesture again without the place that the strip reported.
    old_target = drop === nothing ? nothing : drop.target
    (old_target === target && (new === nothing || (drop.zone === zone && drop.place == place))) &&
        return new === nothing ? nothing : DoNothingOperation()
    write = _drop_write(tree, new)
    shape = _get_tab_drop_shape(target)
    (drop !== nothing && shape === _get_tab_drop_shape(old_target)) && return write
    CompoundOperation(Any[write, make_screen_pointer_shape_operation(shape)])
end

# The release of a drag that carries a tab, at the point of `gesture`: the tab moves
# where it lands, and the tree puts away where it would land. A tab of the tree of
# another window moves across, and no history records that move.
function _read_tab_drop(iomap::PaneTreeToWidgetIoMap, gesture::DragDrop, strip_answer)
    dragged = gesture.dragged
    _is_tab_dragged(dragged) || return nothing
    tree = iomap.input
    clear = getfield(tree, :drop)[] === nothing ? nothing : _drop_write(tree, nothing)
    _is_held_tab(dragged) || return clear
    target, zone, place = _find_tab_landing(iomap, dragged, gesture.x, gesture.y, strip_answer)
    target === nothing && return clear
    if dragged.tree !== tree
        move = MovePaneTabAcrossOperation(dragged.tree, dragged.group, dragged.group.tabs[dragged.index],
                                          tree, target, zone, place)
        return _join_tab_operations(ReplaceViewStateOperation(move), clear)
    end
    drop = _drop_operation(tree, (group = dragged.group, index = dragged.index,
                                  target = target, zone = zone, place = place))
    _join_tab_operations(drop, clear)
end

# Whether the tab that `dragged` carries is still where the drag took it.
_is_held_tab(dragged) =
    dragged.group isa PaneGroup && 1 <= dragged.index <= length(dragged.group.tabs)

# Where the tab that `dragged` carries, at `(x, y)` of the view, would land: the
# group, the zone and the place in the strip, or `(nothing, :none, nothing)`. Over
# the strip of a group, `strip_answer` names the group and the place; elsewhere the
# layout of the tree gives the group and the zone.
function _find_tab_landing(iomap::PaneTreeToWidgetIoMap, dragged, x::Integer, y::Integer,
                           strip_answer = nothing)
    landing = _read_strip_landing(iomap, strip_answer)
    landing === nothing || return (landing[1], :strip, landing[2])
    point = _get_view_point(iomap, x, y)
    landing = point === nothing ? nothing : find_drop_zone(iomap.input, dragged, point)
    landing === nothing ? (nothing, :none, nothing) : (landing[1], landing[2], nothing)
end

# The group and the place that a strip reported, `(group, place)`, or `nothing` when
# `answer` is not the report of the strip of a group of this tree.
function _read_strip_landing(iomap::PaneTreeToWidgetIoMap, answer)
    answer isa DropTabOperation || return nothing
    group = _pane_node_for(iomap, answer.widget)
    group isa PaneGroup || return nothing
    (group, answer.place)
end

_join_tab_operations(first, second) =
    first === nothing ? second : second === nothing ? first :
    CompoundOperation(Any[first, second])

# The drop of tab `state.index` of `state.group` at `state.target`, `state.zone`
# and `state.place`, or `nothing` when it moves nothing.
function _drop_operation(tree::PaneTree, state)
    target = state.target
    target === nothing && return nothing
    source, index, zone = state.group, state.index, state.zone
    orientation = get_pane_zone_orientation(zone)
    place = state.place
    if zone === :strip && place !== nothing
        # A place in the strip: the tab moves there, also inside its own group.
        _is_drop_in_place(source, index, target, place) && return nothing
        return make_pane_move_tab_operation(tree, source; source_index = index, target,
                                            target_index = place)
    end
    if orientation === nothing
        # The middle, or the strip with no place: the tab moves into the group, at
        # its end.
        source === target && return nothing
        return make_pane_move_tab_operation(tree, source; source_index = index, target,
                                            target_index = length(target.tabs) + 1)
    end
    # The zone names the side the new pane lands on.
    make_pane_drop_split_operation(tree, source; source_index = index, target,
                                   orientation, side = zone)
end

# The point `(x, y)` of the view with the size of the view, or `nothing` when the
# layout has no allocation to resolve against (an unconstrained print divides
# nothing).
function _get_view_point(iomap::PaneTreeToWidgetIoMap, x::Integer, y::Integer)
    available = iomap.available
    available === nothing && return nothing
    width, height = available
    (width === nothing || height === nothing) && return nothing
    w, h = Int(width[]), Int(height[])
    (w <= 0 || h <= 0) && return nothing
    (x = x, y = y, width = w, height = h)
end

# The group and zone under a pointer, or `nothing`.
function _drop_target(iomap::PaneTreeToWidgetIoMap, x::Integer, y::Integer)
    point = _get_view_point(iomap, x, y)
    point === nothing ? nothing : _find_pane_landing(iomap.input, point)
end

_find_pane_landing(tree::PaneTree, point) =
    get_pane_drop_zone(tree, point.x / point.width, point.y / point.height;
                       strip = _PANE_STRIP_PIXELS / point.height)

# A tree takes a tab of its own at the group and the zone under the point, which
# holds the point and the size of the view of the tree in pixels.
find_drop_zone(tree::PaneTree, dragged, point) = _find_pane_landing(tree, point)

# A splitter drag is a weight change. The widget computed two new pixel extents;
# they are put back among the other slots' extents and the lot is normalized, so
# the drag survives the next print and the next window resize — a pixel size
# would not.
function _read_resize(tree::PaneTree, iomap::PaneTreeToWidgetIoMap,
                      operation::ResizeSplitPaneOperation)
    split = _pane_node_for(iomap, operation.split)
    # Not one of the tree's own splits: it is a split a tab's content built, and
    # the widget layer answers it itself. Pass it on unchanged. Dropping it here
    # killed every drag of a splitter inside a pane — the grab started and the
    # first motion went nowhere.
    split isa PaneSplit || return operation
    widget = operation.split
    k = operation.splitter_index
    n = length(split.elements)
    (1 <= k < n) || return nothing
    # The widget materializes `sizes` when the drag starts, so this is the extent
    # of every slot as drawn. Without it there is nothing to scale against and the
    # current weights stand.
    length(widget.sizes) == n || return nothing
    extents = Float64[Float64(widget.sizes[i]) for i in 1:n]
    extents[k] = Float64(operation.new_size_a)
    extents[k + 1] = Float64(operation.new_size_b)
    # The weights that the split holds are not written again: a move to the point
    # of the last move writes no cell.
    get_pane_normalized_weights(extents) == get_pane_weights(split) && return nothing
    make_pane_resize_operation(tree, split, extents)
end

# The pane node whose widget is `widget`. Only pane nodes are searched — a tab's
# content is a foreign document and prints its own widgets, which are never the
# target of a report this projection answers.
function _pane_node_for(iomap, widget)
    iomap === nothing && return nothing
    iomap = get_content_iomap(iomap)
    # The children first, then this node. A tree prints *as* its root, so it
    # shares that widget — asking the tree first would answer every group's
    # report with the tree.
    if iomap isa PaneTreeToWidgetIoMap
        found = _pane_node_for(iomap.root_iomap, widget)
        found === nothing || return found
    elseif iomap isa PaneSplitToWidgetSplitPaneIoMap
        for child in iomap.element_iomaps
            found = _pane_node_for(child, widget)
            found === nothing || return found
        end
    end
    iomap.output === widget ? iomap.input : nothing
end

# ── The factory ────────────────────────────────────────────────────────────

"""
    PaneToWidget() -> TypeDispatchingProjection

The pane-tree stage: wrap it in a `RecursiveProjection` and chain a widget
renderer after it —

    ChainingProjection(RecursiveProjection(PaneToWidget()), renderer)

A tab's content passes through this stage unchanged, so `renderer` is what
decides how each content document is drawn. A tab's content is read through
`print_child`, not through a fresh top-level `print_document`, so a document
whose own natural row produces a widget (rather than final graphics) is not
reduced to a fixpoint the way a top-level print reduces one: give such a
document its own `extra` entry that chains its widget-producing projection
into a fresh `renderer` instance, rather than relying on the row alone.
"""
PaneToWidget(; new_tab = default_new_pane_tab) = TypeDispatchingProjection(
    PaneTree  => PaneTreeToWidget(new_tab),
    PaneSplit => PaneSplitToWidgetSplitPane(),
    PaneGroup => PaneGroupToWidgetTabbedPane(),
)

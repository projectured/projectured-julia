# Fragment of `NavigatorModule` — a navigator as a grid of one column: the bar,
# then the page.
#
#     children[1]                       the bar: Back, Forward, Parent and the items of the address
#     children[2].children[1].<rest>    the page; <rest> is a path in the page
#
# The printer prints no child. The page itself stands in a vertical layout of one
# child, whose list of children is computed from the address. The layout stage
# that follows prints it through the recursion, with the row of its own type, and
# a vertical layout prints its children again when its list changes, where a grid
# prints them once.
# The maps put the address before a path in the page and take it off, as
# `FocusingProjection` does with its part, behind the field `content`.

"""
    NavigatorToWidget(; gap, section_gap)

The projection of a [`Navigator`](@ref): a bar above the page. The bar holds the
Back, Forward and Parent buttons, which show an arrow, the Previous and Next
buttons, which open the item before and after the page in the list that holds it,
the Open in a tab button,
and the address as a breadcrumb: the name of each document from the content to the
page. A press on a name opens that page. `gap` is the space between the parts of
the bar, `section_gap` the space between the bar and the page, and `crumb_padding`
the padding of an item of the address.

The buttons stand first, so a narrow bar keeps each of them in view. The bar never
grows past the width of the navigator: when the address does not fit, its first
items fold into one item `…`, whose press lists them, and the name of the page is
cut with `…` where it is still too wide.

A press on a button answers the operation of the button, a key that the page
does not answer reaches the `@gestures` table of the navigator, and a path in the
page goes back with the field `content` and the address before it.
"""
@projection UntrackedCell struct NavigatorToWidget
    gap::Int = get_widget_style(nothing, :label_gap)
    section_gap::Int = get_widget_style(nothing, :section_gap)
    syntax_theme::Any = nothing
    crumb_padding::Any = _make_crumb_padding(nothing)
end

"""
    make_navigator_projection(; widget_theme = nothing, syntax_theme = nothing) -> NavigatorToWidget

The projection of a navigator, with the gaps of `widget_theme`: a `WidgetTheme`,
scaled or not, or the default values for `nothing`. `syntax_theme`, a
`SyntaxTheme` scaled or not, styles the path view of the address.
"""
make_navigator_projection(; widget_theme = nothing, syntax_theme = nothing) =
    NavigatorToWidget(; gap = get_widget_style(widget_theme, :label_gap),
                      section_gap = get_widget_style(widget_theme, :section_gap), syntax_theme,
                      crumb_padding = _make_crumb_padding(widget_theme))

# The padding of an item of the address: the padding of a toolbar item above and
# below, so an item is as high as a button, and half of it at the sides, so the
# names of the address stand close together.
function _make_crumb_padding(widget_theme)
    padding = unwrap_cell(get_widget_style(widget_theme, :toolbar_item_padding))
    Inset(padding.top[], padding.bottom[], div(padding.left[], 2), div(padding.right[], 2))
end

# `actions` holds the action of each button of the bar, and `crumbs` each item of
# the address, so the reader knows the press of which part an
# `InvokeActionOperation` reports. `crumbs` follows the address. The path view
# prints the address copy with `address_projection`, which holds the navigator,
# and `address_iomap` is its IO map: the reader and the maps pass a path in the
# path view through the projection of that IO map, with `address_projection` as
# the recursion.
@iomap struct NavigatorToWidgetIoMap
    projection::Any
    input::Any
    output::Any
    actions::Any
    crumbs::Any
    folded::Any
    address_projection::Any
    address_iomap::Any
end

const _BAR_STEPS = (ICFieldReferenceStep("children"), ICRangeReferenceStep(0, 1))
const _PAGE_STEPS = (ICFieldReferenceStep("children"), ICRangeReferenceStep(1, 2),
                     ICFieldReferenceStep("children"), ICRangeReferenceStep(0, 1))
# The path view while a person edits the address: after the six buttons and the
# control of the views.
const _ADDRESS_PART_STEPS = (_BAR_STEPS..., ICFieldReferenceStep("children"), ICRangeReferenceStep(7, 8))

function print_document(p::NavigatorToWidget, recursion, navigator::Navigator,
                        ctx::PrinterContext)
    actions = (back = _make_action("Back", :arrow_left, () -> !isempty(navigator.back)),
               forward = _make_action("Forward", :arrow_right, () -> !isempty(navigator.forward)),
               parent = _make_action("Parent", :arrow_up,
                                     () -> find_navigator_parent_address(navigator) !== nothing),
               previous = _make_action("Previous", :chevron_up, () -> find_navigator_sibling(navigator, -1) !== nothing),
               next = _make_action("Next", :chevron_down, () -> find_navigator_sibling(navigator, 1) !== nothing),
               open_tab = _make_action("Open in a tab", :external_link, () -> true),
               fold = Action("…"))
    # Each button names the keys of the command of the navigator that it does.
    note(title, command, text) = TooltipNote(; title, keys = collect_command_keys(Navigator, command), text)
    # The buttons stand first, so a narrow bar keeps each of them in view. The label
    # of Open in a tab says what it does.
    buttons = Any[WidgetToolbarItem(actions.back; tooltip = note("Back", GoToPreviousPageCommand(), "Go to the page before.")),
                  WidgetToolbarItem(actions.forward; tooltip = note("Forward", GoToNextPageCommand(), "Go to the next page.")),
                  WidgetToolbarItem(actions.parent;
                                    tooltip = note("Parent", GoToParentPageCommand(), "Go to the page that holds this page.")),
                  _make_sibling_button(navigator, actions.previous, -1, note),
                  _make_sibling_button(navigator, actions.next, 1, note),
                  WidgetToolbarItem(actions.open_tab)]
    crumbs = Cell(@computation _make_address_crumbs(navigator, p.crumb_padding))
    switch = _make_view_switch(navigator.address_draft)
    fold = WidgetToolbarItem(actions.fold; padding = p.crumb_padding,
                             tooltip = TooltipNote(; title = "The parts before",
                                                   text = "The parts of the address that the bar has no room for.",
                                                   hint = "A press lists them."))
    address_projection = make_navigator_address_projection(navigator; p.syntax_theme)
    # The address is a part of the bar, which the view draws, so its offer gives no
    # space: the space of the slot goes to the grid of the view.
    address_ctx = ctx === nothing ? nothing : with_size_range(ctx)
    address_iomap = print_document(address_projection, recursion, navigator.address_draft, address_ctx)
    path = _make_path_action(navigator)
    # A part prints for its width with no range offered, so it is as wide as it draws.
    widths = _make_bar_widths(recursion, ctx === nothing ? nothing :
                                         with_size_range(ctx; width = (nothing, nothing), height = (nothing, nothing)))
    edge = ctx === nothing ? nothing : ctx.maximum_width
    folded = Cell(@computation _count_folded_crumbs(navigator, crumbs[], Any[buttons..., switch], fold, widths, edge,
                                                    p.gap))
    bar = HorizontalLayout(CellVector(Computation(() -> Any[buttons..., switch,
                                                            _make_address_part(navigator, crumbs[], folded[], fold,
                                                                               address_iomap.output, path)...])),
                           Cell(:center), Cell(p.gap), Cell(Content), Cell(nothing), Cell(nothing))
    page = VerticalLayout(CellVector(@computation Any[get_navigator_page_view(navigator)]),
                          Cell(:left), Cell(0), Cell(Fill), Cell(Fill), Cell(nothing))
    output = GridLayout(Any[bar, page], 1; vertical_gap = p.section_gap,
                        column_policy = Fill, row_policies = Any[Content, Fill])
    iomap = NavigatorToWidgetIoMap(p, navigator, output, (; actions..., path), crumbs, folded, address_projection,
                                   address_iomap)
    # The grid passes a key to the part that its selection names, so it maps only a
    # live selection. A layout passes a key by its own selection too, so the bar and
    # the holder of the page carry the part of the path of the grid below them; the
    # page is a document of the content, which holds its own.
    set_output_path_computations!(output, navigator, path -> map_reference_forward(p, iomap, path);
                                  dormant = false)
    set_output_path_computations!(bar, output, path -> _get_path_below(path, _BAR_STEPS))
    set_output_path_computations!(page, output, path -> _get_path_below(path, _PAGE_STEPS[1:2]))
    iomap
end

# The button of Previous (`step = -1`) or Next (`1`), whose tooltip names the item
# that it opens.
function _make_sibling_button(navigator::Navigator, action::Action, step::Int, note::Function)
    command, title = step > 0 ? (GoToNextItemCommand(), "Next") : (GoToPreviousItemCommand(), "Previous")
    where = step > 0 ? "after" : "before"
    button = WidgetToolbarItem(action)
    set_cell_computation!(getfield(button, :tooltip), function ()
        label = _find_sibling_label(navigator, step)
        note(title, command, label === nothing ? "No item stands $(where) this page in its list." :
                                                 "Go to $(label), the item $(where) this page in its list.")
    end)
    button
end

# A button of the bar, which shows `icon` and says `label`. Its press is the
# operation that the reader makes for it, and `is_enabled` turns it off where that
# operation does nothing. The action has no callback: the press always comes back
# through the reader of this view, and a callback at the editor could not root the
# selection, whose path starts at the navigator.
function _make_action(label::AbstractString, icon::Symbol, is_enabled::Function)
    action = Action(label; icon)
    set_cell_computation!(getfield(action, :enabled), is_enabled)
    action
end

# ── The views of the address ──────────────────────────────────────────────────
#
# The bar shows the address in one of three views, which the address copy names:
# the names of the documents on it, the path, or the path with the type of each
# node. One control steps through them.

const _ADDRESS_VIEWS = ImmutableList([:titles, :path, :types])

# The control that steps through the views: it shows the current one, and a press
# writes the next into the address copy, which the reader marks as view state.
function _make_view_switch(draft::NavigatorAddress)
    switch = WidgetToggleGroup(["Names", "Path", "Types"]; look = :step, values = _ADDRESS_VIEWS,
                               target = draft, field = "view",
                               tooltip = TooltipNote(; title = "View of the address",
                                   text = "Show the address as names, as a path, or as a path with types.",
                                   hint = "A press shows the next view, and a Shift+press the one before."))
    set_cell_computation!(getfield(switch, :selected),
                          () -> something(findfirst(==(draft.view), _ADDRESS_VIEWS), 1))
    switch
end

# The widgets of the address in the view that the address copy names. The path
# view is a press that starts an edit, and while an edit is on, the syntax of the
# address copy, with a mark when Enter read a path that reaches no node. The types
# view puts the same mark before the steps that an edit cut. The names view is a row
# of its items with no gap between them, where `fold` stands for the first `folded`
# items.
function _make_address_part(navigator::Navigator, crumbs, folded::Int, fold, address_output, path)
    draft = navigator.address_draft
    view = draft.view
    if view === :path
        draft.edited || return Any[WidgetToolbarItem(path; tooltip = TooltipNote(; title = "Path",
                                       keys = collect_command_keys(Navigator, EditNavigatorAddressCommand()),
                                       text = "Edit the path."))]
        draft.unreached_step == 0 && return Any[address_output]
        return Any[address_output, _make_unreached_icon(), WidgetLabel("step $(draft.unreached_step) reaches no part")]
    end
    if view === :types
        types = WidgetLabel(_get_types_text(navigator))
        cut = _find_cut_steps_text(navigator)
        return cut === nothing ? Any[types] : Any[types, _make_unreached_icon(), WidgetLabel(cut)]
    end
    shown = _get_crumb_widgets(crumbs[(folded + 1):end])
    Any[HorizontalLayout(folded == 0 ? shown : Any[fold, shown...]; vertical_align = :center)]
end

# ── The width of the bar ──────────────────────────────────────────────────────
#
# The bar folds the first items of the address when the bar is wider than the
# navigator. Each part of the bar is printed once more for its width, with no
# space offered, as the layout prints it where it stands, so the fold uses the
# widths that the parts draw at. A print stays while its part is in the bar.

struct _BarWidths
    recursion::Any
    ctx::Any
    printed::IdDict{Any,Any}
end

_make_bar_widths(recursion, ctx) =
    recursion === nothing || ctx === nothing ? nothing : _BarWidths(recursion, ctx, IdDict{Any,Any}())

_get_part_width(widths::_BarWidths, part) =
    get_printed_width(get!(() -> print_child(widths.recursion, part, widths.ctx), widths.printed, part))

# Keep the prints of `parts` only.
function _keep_printed_parts!(widths::_BarWidths, parts)
    live = IdDict{Any,Bool}(part => true for part in parts)
    foreach(part -> haskey(live, part) || delete!(widths.printed, part), collect(keys(widths.printed)))
    nothing
end

# How many of the first items of the address fold into `fold`: none when the bar
# fits within `edge`, the width of the navigator; else the fewest that make the
# rest fit, and at most all but the page, whose name its label cuts. Only the
# names view folds, and a bar with no width given does not.
function _count_folded_crumbs(navigator::Navigator, crumbs, fixed::Vector, fold, widths, edge, gap::Int)
    (widths === nothing || edge === nothing || navigator.address_draft.view !== :titles ||
     length(crumbs) <= 1) && return 0
    parts = Any[fixed..., fold]
    for crumb in crumbs
        crumb.arrow === nothing || push!(parts, crumb.arrow)
        push!(parts, crumb.widget)
    end
    _keep_printed_parts!(widths, parts)
    width(part) = _get_part_width(widths, part)
    room = Int(edge[]) - sum(width, fixed) - gap * length(fixed)
    items = [(crumb.arrow === nothing ? 0 : width(crumb.arrow)) + width(crumb.widget) for crumb in crumbs]
    sum(items) <= room && return 0
    room -= width(fold)
    something(findfirst(k -> sum(items[(k + 1):end]) <= room, 1:(length(crumbs) - 1)), length(crumbs) - 1)
end

# The mark before the part of an address that reaches no node: a cross in the
# color of a fault.
_make_unreached_icon() = WidgetIcon(:x; role = :error)

# The press on the path, which starts an edit: its label is the path.
function _make_path_action(navigator::Navigator)
    action = Action("")
    set_cell_computation!(getfield(action, :label), () -> _get_path_text(navigator))
    action
end

# The path of the steps that the bar shows, or a word for the whole content.
function _get_path_text(navigator::Navigator)
    steps = get_navigator_address_steps(navigator)
    isempty(steps) && return "(the whole content)"
    join(_get_step_text(step) for step in steps)
end

_get_step_text(step::FieldReferenceStep) = "." * step.name
_get_step_text(step::RangeReferenceStep) = "[" * string(step.stop) * "]"
_get_step_text(step::ReferenceInsertion) = step.value

# The path of the page with the type of each node.
_get_types_text(navigator::Navigator) =
    string(annotate_reference_types(navigator.content, get_navigator_page_address(navigator)))

# The steps of the address that no longer reach a node after an edit cut it, or
# `nothing` when every step reaches one.
function _find_cut_steps_text(navigator::Navigator)
    stored = get_reference_steps(navigator.address)
    reached = length(get_reference_steps(get_navigator_page_address(navigator)))
    reached < length(stored) || return nothing
    join(_get_step_text(step) for step in stored[(reached + 1):end])
end

# ── The address ───────────────────────────────────────────────────────────────
#
# One item for each document from the content to the page at which a navigator
# stops (`is_navigator_stop`), and the page last. An item names its document by its
# title, or by the steps that reach it, or at the root by the name of its type; its
# tooltip is its path from the content. A press on an item opens its page, and the
# page itself is a plain name.

# One item of the address: its name, what it draws, the action of its press, the
# arrow before it and the action of the arrow, and the address that the press
# opens. The page has no action, and the root has no arrow.
struct _AddressCrumb
    label::String
    widget::Any
    action::Any
    arrow::Any
    choices::Any
    address::Reference
end

function _make_address_crumbs(navigator::Navigator, padding)
    parts = _get_address_parts(navigator)
    crumbs = _AddressCrumb[]
    for (index, (label, tooltip, address)) in enumerate(parts)
        # The name of the page is one line, cut with "…" where the bar has no room.
        widget, action = if index == length(parts)
            WidgetLabel(label; tooltip, max_lines = 1, padding), nothing
        else
            action = Action(label)
            WidgetToolbarItem(action; tooltip, padding), action
        end
        arrow, choices = if index == 1
            nothing, nothing
        else
            choices = Action("Choose another part"; icon = :chevron_right)
            WidgetToolbarItem(choices; tooltip = "The other parts in the place of $(label).", padding), choices
        end
        push!(crumbs, _AddressCrumb(label, widget, action, arrow, choices, address))
    end
    crumbs
end

# The name, the tooltip and the address of each document from the content to the
# page, past the collections, and of the page last. The tooltip of a part names
# its path as a fact.
function _get_address_parts(navigator::Navigator)
    content = navigator.content
    steps = get_reference_steps(get_navigator_page_address(navigator))
    prefix(stop) = extend_reference(EmptyReference(), steps[1:stop]...)
    stops = Int[0]
    for stop in eachindex(steps)
        (stop == length(steps) || is_navigator_stop(evaluate_reference(content, prefix(stop)))) &&
            push!(stops, stop)
    end
    parts = Tuple{String,Any,Reference}[]
    for (index, stop) in enumerate(stops)
        address = prefix(stop)
        label = _get_address_label(evaluate_reference(content, address),
                                   steps[(index == 1 ? 1 : stops[index - 1] + 1):stop])
        tooltip = stop == 0 ? "The whole content." :
                  TooltipNote(; title = label, facts = ["Path" => print_path_text(address)])
        push!(parts, (label, tooltip, address))
    end
    parts
end

# The widgets of the address: each item, with the arrow of its choices before it.
function _get_crumb_widgets(crumbs::Vector{_AddressCrumb})
    widgets = Any[]
    for crumb in crumbs
        crumb.arrow === nothing || push!(widgets, crumb.arrow)
        push!(widgets, crumb.widget)
    end
    widgets
end

# The list of the choices at the last step of `crumb`, as the menu of the
# navigator, at the point of the press. Each choice opens with the rest of the
# address kept where it still reaches.
function _make_choice_menu_operation(navigator::Navigator, crumb::_AddressCrumb, gesture)
    steps = get_reference_steps(crumb.address)
    index = length(steps)
    node = evaluate_reference(navigator.content, extend_reference(EmptyReference(), steps[1:(index - 1)]...))
    current = steps[index]
    find = query -> WidgetChoice[WidgetChoice(label; value = step)
                                 for (label, step) in find_navigator_choices(node, current; query)]
    row = something(findfirst(choice -> choice.value == current, find("")), 1)
    list = WidgetChoiceList(; row, current, placeholder = "type a name or a number", empty = "No part matches",
                            find, choose = step -> make_navigator_choice_operation(navigator, index, step))
    point = gesture isa MouseClick ? (gesture.x, gesture.y) : nothing
    ReplaceViewStateOperation(OpenContextMenuOperation(Tuple{String,Document,Int}[(crumb.label, list, 0)],
                                                       annotate_reference_types(navigator, EmptyReference()),
                                                       point))
end

# The list of the items of the address that the bar folds, as the menu of the
# navigator, at the point of the press. A choice opens the page of its item, with
# the page that the person leaves selected, as a press on an item does.
function _make_fold_menu_operation(iomap::NavigatorToWidgetIoMap, gesture)
    navigator = iomap.input
    folded = iomap.crumbs[1:iomap.folded]
    page = get_navigator_page_address(navigator)
    find = query -> WidgetChoice[WidgetChoice(crumb.label; value = index)
                                 for (index, crumb) in enumerate(folded)
                                 if all(word -> occursin(word, lowercase(crumb.label)), split(lowercase(query)))]
    list = WidgetChoiceList(; row = length(folded), placeholder = "type a name", empty = "No part matches", find,
                            choose = index -> something(make_navigator_open_operation(navigator, folded[index].address;
                                                                                      selection = page),
                                                        DoNothingOperation()))
    point = gesture isa MouseClick ? (gesture.x, gesture.y) : nothing
    ReplaceViewStateOperation(OpenContextMenuOperation(Tuple{String,Document,Int}[("The parts before", list, 0)],
                                                       annotate_reference_types(navigator, EmptyReference()),
                                                       point))
end

# The title of a document on the address; the steps that reach it from the item
# before, when it has no title; the name of its type at the root.
function _get_address_label(node, steps)
    title = get_document_title(node)
    title === nothing || return String(title)
    isempty(steps) && return string(nameof(typeof(node)))
    lstrip(join(sprint(show, step) for step in steps), '.')
end

# ── Reader ────────────────────────────────────────────────────────────────────
#
# The default reader of a stage reads first: it maps a path of the page back, and
# then the `@gestures` table of the navigator reads the answer of the page, as a
# level reads the answer of its child: a key that the page does not answer, and a
# key that the page answered for an `override` rule. Then the reader takes two kinds
# of answer for itself:
#
# - a press on a button or on an item of the address answers
#   `InvokeActionOperation`, which travels up as it is, and becomes the operation
#   of the button or the open of the page of the item;
# - an `OpenPageOperation` from the page becomes a visit, or, for a new tab, an
#   open with the content of the navigator as its root, which goes on up.
#
# After an answer of the page that collects, such as the menu of a part, the
# navigator adds the answer of its own table, as a document around a part does;
# the keys of its table join the keys of the page for the gesture help.
function read_intent(p::NavigatorToWidget, recursion, change::Intent, iomap::NavigatorToWidgetIoMap)
    navigator = iomap.input
    gesture = change.gesture
    # While a person edits the address, Return opens the path and Escape ends the
    # edit, whatever the part of the path view answered.
    if change.route === nothing && gesture isa Union{KeyDown, KeyPress} &&
       is_navigator_address_selected(navigator) &&
       !(gesture.modifiers.ctrl || gesture.modifiers.alt || gesture.modifiers.meta || gesture.modifiers.shift)
        gesture isa KeyPress && gesture.char == '\n' &&
            return Intent(gesture, something(make_navigator_address_commit_operation(navigator), DoNothingOperation()))
        gesture isa KeyDown && gesture.key === :escape &&
            return Intent(gesture, something(make_navigator_address_reset_operation(navigator), DoNothingOperation()))
    end
    # An answer of the path view is read by the projection of the address, as an
    # edit of the address copy; the rest of the answer by the default reader.
    address, rest = _split_address_answer(iomap, change.operation)
    if address !== nothing
        rest === nothing && return Intent(gesture, address, change.description, change.domain)
        change = Intent(gesture, rest, change.description, change.domain)
        others = invoke(read_intent, Tuple{Projection, Any, Intent, Any}, p, recursion, change, iomap).operation
        others === nothing && return Intent(gesture, address, change.description, change.domain)
        return Intent(gesture, CompoundOperation(Any[address, _translate_answer(iomap, others, gesture)]),
                      change.description, change.domain)
    end
    # A key that no part of the path view turned into an edit, such as Tab, goes
    # to the projection of the address, along the selection of the address copy.
    if change.operation === nothing && change.route === nothing && gesture isa Union{KeyDown, KeyPress} &&
       is_navigator_address_selected(navigator)
        address_iomap = iomap.address_iomap
        read = read_intent(get_iomap_projection(address_iomap), iomap.address_projection, Intent(gesture),
                           address_iomap)
        read isa Intent && read.operation !== nothing &&
            return Intent(gesture, reroot_operation(read.operation, (_DRAFT_STEP,)), read.description, read.domain)
    end
    answer = invoke(read_intent, Tuple{Projection, Any, Intent, Any}, p, recursion, change, iomap)
    operation = answer.operation
    operation === nothing && return answer
    if change.operation !== nothing && change.gesture !== nothing
        operation = _add_own_answer(iomap.input, change.gesture, operation)
    end
    Intent(answer.gesture, _translate_answer(iomap, operation, change.gesture), answer.description,
           answer.domain)
end

# The part of `operation`, an answer in the terms of the grid, whose path is in the
# path view, read by the projection of the address as an edit of the address copy,
# and the rest of `operation`, as it is. Each is `nothing` when it is empty.
_split_address_answer(iomap::NavigatorToWidgetIoMap, ::Nothing) = (nothing, nothing)

function _split_address_answer(iomap::NavigatorToWidgetIoMap, operation::CompoundOperation)
    taken, left = Any[], Any[]
    for member in operation.operations
        member_taken, member_left = _split_address_answer(iomap, member)
        member_taken === nothing || push!(taken, member_taken)
        member_left === nothing || push!(left, member_left)
    end
    _join_answers(taken), _join_answers(left)
end

function _split_address_answer(iomap::NavigatorToWidgetIoMap, operation::WrappingOperation)
    taken, left = _split_address_answer(iomap, get_wrapped_operation(operation))
    (taken === nothing ? nothing : rewrap_operation(operation, taken),
     left === nothing ? nothing : rewrap_operation(operation, left))
end

function _split_address_answer(iomap::NavigatorToWidgetIoMap, operation)
    rest = _find_address_rest(iomap, operation_reference(operation))
    rest === nothing && return (nothing, operation)
    address_iomap = iomap.address_iomap
    answer = read_intent(get_iomap_projection(address_iomap), iomap.address_projection,
                         Intent(retarget_operation(operation, rest)), address_iomap)
    read = answer isa Intent ? answer.operation : answer
    read === nothing && return (DoNothingOperation(), nothing)
    (reroot_operation(read, (_DRAFT_STEP,)), nothing)
end

_join_answers(operations) =
    isempty(operations) ? nothing : length(operations) == 1 ? operations[1] : CompoundOperation(operations)

# The path in the syntax of the address copy that `reference`, a path in the grid,
# names, or `nothing` when it names no place in the path view.
function _find_address_rest(iomap::NavigatorToWidgetIoMap, reference)
    reference isa ConcreteReference || return nothing
    draft = iomap.input.address_draft
    (draft.view === :path && draft.edited) || return nothing
    _starts_with(get_reference_steps(strip_reference_types(reference)), _ADDRESS_PART_STEPS) || return nothing
    rest = reference
    for _ in _ADDRESS_PART_STEPS
        rest = get_reference_tail(rest)
    end
    rest
end

# The answer of the page reaches the table of the navigator, and the default reader
# of a stage reads it there: a key that the page answered only an `override` rule
# replaces. An answer that collects, such as the menu of a part, gets the answer of
# the table joined after it here, and the collection of the gesture help gets the
# keys of the navigator, because the default reader leaves both to a stage.
function _add_own_answer(navigator::Navigator, gesture::CollectIntents, operation)
    operation isa CollectedIntentsOperation || return operation
    own = read_gesture(navigator, gesture)
    own isa CollectedIntentsOperation ? merge_collected_intents(operation, own) : operation
end

_add_own_answer(navigator::Navigator, gesture, operation) =
    is_collecting_operation(operation) ?
        read_gesture_outward(operation, gesture, navigator; steps = ReferenceStep[], with_part = true) : operation

function _translate_answer(iomap::NavigatorToWidgetIoMap, operation::InvokeActionOperation, gesture)
    navigator, actions = iomap.input, iomap.actions
    make = operation.action === actions.back ? make_navigator_back_operation :
           operation.action === actions.forward ? make_navigator_forward_operation :
           operation.action === actions.parent ? make_navigator_parent_operation :
           operation.action === actions.previous ? (n -> make_navigator_sibling_operation(n, -1)) :
           operation.action === actions.next ? (n -> make_navigator_sibling_operation(n, 1)) : nothing
    make === nothing || return something(make(navigator), DoNothingOperation())
    # Open in a tab: an open of the page in a new tab, rooted at the content, which
    # goes on up to the editor.
    operation.action === actions.open_tab &&
        return OpenPageOperation(navigator.content, get_navigator_page_address(navigator), :new_tab)
    operation.action === actions.path &&
        return something(make_navigator_address_edit_operation(navigator), DoNothingOperation())
    # A press on an item of the address opens its page, with the page that the
    # person leaves selected, as Parent does.
    # A press on the item of the folded items lists them.
    operation.action === actions.fold && return _make_fold_menu_operation(iomap, gesture)
    # A press on the arrow before an item opens the list of its choices.
    index = findfirst(crumb -> crumb.choices === operation.action, iomap.crumbs)
    index === nothing || return _make_choice_menu_operation(navigator, iomap.crumbs[index], gesture)
    index = findfirst(crumb -> crumb.action === operation.action, iomap.crumbs)
    index === nothing && return operation
    something(make_navigator_open_operation(navigator, iomap.crumbs[index].address;
                                            selection = get_navigator_page_address(navigator)),
              DoNothingOperation())
end

# An open that the page answers, such as a click on a link, shows the page and
# moves no selection: the selection stays where the person put it, as a click on a
# link of a browser selects nothing.
function _translate_answer(iomap::NavigatorToWidgetIoMap, operation::OpenPageOperation, gesture)
    navigator = iomap.input
    operation.target === nothing || return _follow_navigator_target(navigator, operation)
    if operation.document === nothing
        # The path of an open from the page starts at the field `content`; any
        # other path names no part of the content, and the open goes on up.
        reference = operation.reference
        (reference isa ConcreteReference && get_reference_head(reference) == _CONTENT_STEP) ||
            return operation
        address = get_reference_tail(reference)
        operation.place === :here ||
            return OpenPageOperation(navigator.content, address, operation.place)
        return something(make_navigator_open_operation(navigator, address; selects = false), DoNothingOperation())
    end
    operation.place === :here || return operation
    something(make_navigator_open_operation(navigator, operation.document, operation.reference; selects = false),
              DoNothingOperation())
end

# A link to a target: the domain of the content resolves it. A part of the
# content opens as a visit, or, for a new tab, as an open rooted at the content,
# which goes on up. A file opens in a new tab with a navigator of its own, as the
# open of a file does. An address whose document a package reads
# (`find_url_document`) opens that document as a visit, or as an open of it in a
# new tab. A target that names nothing here is answered, and does nothing.
function _follow_navigator_target(navigator::Navigator, operation::OpenPageOperation)
    found = find_navigator_target(navigator.content, operation.target)
    found isa AbstractString && return OpenFileOperation(found; file_wrap = Navigator)
    if found isa Url
        document = find_url_document(found)
        document === nothing && return OpenUrlOperation(found, operation.place)
        operation.place === :here || return OpenPageOperation(document, EmptyReference(), operation.place)
        return something(make_navigator_open_operation(navigator, document, EmptyReference(); selects = false),
                         DoNothingOperation())
    end
    found isa Reference || return DoNothingOperation()
    operation.place === :here || return OpenPageOperation(navigator.content, found, operation.place)
    something(make_navigator_open_operation(navigator, found; selects = false), DoNothingOperation())
end

# A write of the address copy, such as the view that the control picks, is view
# state.
function _translate_answer(iomap::NavigatorToWidgetIoMap, operation::ReplaceReferencedValueOperation, gesture)
    operation.document === iomap.input.address_draft || return operation
    ReplaceViewStateOperation(operation)
end

_translate_answer(iomap::NavigatorToWidgetIoMap, operation::CompoundOperation, gesture) =
    CompoundOperation(Any[_translate_answer(iomap, member, gesture) for member in operation.operations])
_translate_answer(iomap::NavigatorToWidgetIoMap, operation::WrappingOperation, gesture) =
    rewrap_operation(operation, _translate_answer(iomap, get_wrapped_operation(operation), gesture))
_translate_answer(::NavigatorToWidgetIoMap, operation, gesture) = operation

# ── Maps ──────────────────────────────────────────────────────────────────────
#
# `content.<address>.<rest>` ↔ `children[2].children[1].<rest>`. A path in the content that is
# not on the page has no image. A path into the bar names nothing, so a press on a
# button leaves the selection where it is; any other path names the whole
# navigator. When the navigator draws a view of its page, the rest goes through the
# field of the view that holds the page: `children[2].children[1].<field>.<rest>`.
# A part that the view introduced, such as a link, keeps its path after the page,
# with no field, and a field that only the view keeps names nothing.

function map_reference_forward(::NavigatorToWidget, iomap::NavigatorToWidgetIoMap, reference)
    output = iomap.output
    reference isa EmptyReference && return EmptyReference(get_reference_node_type(output))
    steps = get_reference_steps(reference)
    steps[1] == _DRAFT_STEP && return _map_address_forward(iomap, get_reference_tail(reference))
    # A path through the view of the page is a path of what the page draws.
    if length(steps) >= 2 && steps[1] == _PAGE_VIEW_STEPS[1] && steps[2] == _PAGE_VIEW_STEPS[2]
        own = _get_page_own_view(iomap.input)
        own === nothing && return nothing
        rest = get_reference_tail(get_reference_tail(reference))
        is_fully_typed_reference(rest) || (rest = annotate_reference_types(own, strip_reference_types(rest)))
        return _attach_rest(annotate_reference_types(output, extend_reference(EmptyReference(), _PAGE_STEPS...)), rest)
    end
    steps[1] == _CONTENT_STEP || return nothing
    page = get_reference_steps(get_navigator_page_address(iomap.input))
    _starts_with(steps[2:end], page) || return nothing
    # The rest is a path in the page, which the layout holds itself, so it keeps the
    # checkpoints that it came with; the steps of the grid and the layout take their
    # types. A container that splices the image into its own path needs every one.
    rest = reference
    for _ in 0:length(page)
        rest = get_reference_tail(rest)
    end
    is_fully_typed_reference(rest) ||
        (rest = annotate_reference_types(get_navigator_page(iomap.input), strip_reference_types(rest)))
    view = get_navigator_page_view(iomap.input)
    field = _find_view_field_step(view, iomap.input)
    # The view draws a place of the page at its own path for it (`get_view_path`).
    field === nothing || is_introduced_reference(rest) ||
        (rest = annotate_reference_types(view, get_view_path(view, rest)))
    _attach_rest(annotate_reference_types(output, extend_reference(EmptyReference(), _PAGE_STEPS...)), rest)
end

# The step of the field of `view` that holds the page of `navigator`, or `nothing`
# when the navigator draws the page itself.
_find_view_field_step(view, navigator::Navigator) =
    view === get_navigator_page(navigator) ? nothing : FieldReferenceStep(String(get_edited_field(view)))

# A path in the address copy goes through the projection of the address into the
# path view, while an edit is on.
function _map_address_forward(iomap::NavigatorToWidgetIoMap, rest)
    draft = iomap.input.address_draft
    (draft.view === :path && draft.edited) || return nothing
    inner = map_reference_forward(get_iomap_projection(iomap.address_iomap), iomap.address_iomap, rest)
    inner === nothing && return nothing
    _attach_rest(annotate_reference_types(iomap.output, extend_reference(EmptyReference(), _ADDRESS_PART_STEPS...)),
                 inner)
end

# The part of `path` below `steps`, with its types, or `nothing` when `path` does
# not start with `steps`.
function _get_path_below(path, steps)
    for step in steps
        (path isa ConcreteReference && path.head == step) || return nothing
        path = path.tail
    end
    path
end

function map_reference_backward(::NavigatorToWidget, iomap::NavigatorToWidgetIoMap, reference)
    rest = _find_address_rest(iomap, reference)
    if rest !== nothing
        inner = map_reference_backward(get_iomap_projection(iomap.address_iomap), iomap.address_iomap, rest)
        return inner === nothing ? nothing : ConcreteReference(_DRAFT_STEP, inner)
    end
    steps = get_reference_steps(strip_reference_types(reference))
    _starts_with(steps, _BAR_STEPS) && return nothing
    _starts_with(steps, _PAGE_STEPS) || return EmptyReference()
    # The rest keeps the checkpoints that the page wrote; the steps before it
    # carry none.
    rest = reference
    for _ in _PAGE_STEPS
        rest = get_reference_tail(rest)
    end
    # A path that goes through the field of a view that holds the page is a path in
    # the page, and a part that the view introduced keeps its path after the page. A
    # field that only the view keeps has no path in the content, so it names
    # nothing, as a path into the bar does.
    # A view that keeps a selection of its own takes the path through its slot, so
    # each navigator has a caret of its own in the page.
    _get_page_own_view(iomap.input) !== nothing && rest isa ConcreteReference && !is_introduced_reference(rest) &&
        return concat_references(extend_reference(EmptyReference(), _PAGE_VIEW_STEPS...), rest)
    field = _find_view_field_step(get_navigator_page_view(iomap.input), iomap.input)
    if field !== nothing && rest isa ConcreteReference && !is_introduced_reference(rest)
        get_reference_head(rest) == field || return nothing
        rest = get_reference_tail(rest)
    end
    page = get_navigator_page_address(iomap.input)
    concat_references(extend_reference(EmptyReference(), _CONTENT_STEP, get_reference_steps(page)...), rest)
end

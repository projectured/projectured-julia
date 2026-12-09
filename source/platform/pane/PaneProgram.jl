# Fragment of `PaneModule`.
#
# **The window's layout, as something a language model can read and change.**
#
# [`show_layout`](@ref) prints the layout as a tree of reference steps: one line
# for each window, pane tree, split, group and tab, with the type of the node it
# reaches and a note on what it is. The path of a part is the steps of the lines
# on its branch, from the root of the editor's document.
#
# **A verb for each common change.** [`focus_pane!`](@ref), [`open_pane!`](@ref),
# [`duplicate_pane!`](@ref), [`close_pane!`](@ref) and [`move_pane!`](@ref) each
# do what a person does with a pane, and [`find_pane_reference`](@ref) names the
# pane by its title, so a model writes no path for them. A change that has no
# verb — the weights of a split, what a pane holds, a new arrangement of the
# whole window — is [`replace_referenced_value!`](@ref) at a path read off the
# tree, and [`get_referenced_value`](@ref) reads the node at one.
#
# **Every reference is complete.** It starts at the root of the editor's
# document. A verb finds its pane tree from the reference it gets, so no verb
# assumes one window or one tree. A verb reads its edit through the readers of the
# editor (`read_rooted_operation`) and evaluates it at once, so every document on
# the path of the selection holds its part of one path. Each verb has a
# `make_…_operation` that reads the edit and evaluates nothing, for a caller that
# posts it with [`post_pane_operation!`](@ref), and a method of
# [`make_change`](@ref), which the verb applies with [`apply_change!`](@ref) and
# which `combine_changes` joins with other changes into one step of the undo.
#
# **The editor is a keyword.** Each verb takes `editor = get_evaluation_editor()`,
# so the code of the evaluator or of a model names no editor. Code that has an
# editor passes it as `editor`, and code that holds a pane tree and no editor
# passes the tree.
#
# **A pane has two names.** Its reference names any part of any document; its
# title is what a person says. `find_pane_reference` turns a title into a
# reference, and when two tabs have one title it says so rather than choose.
#
# # The numbering
#
# `[…]` counts elements, from 1: `root.elements[1].tabs[2]` is the second tab of
# the first group, and `tabs[2, 3]` is the second and third tabs together. That is
# the whole of what a caller needs to know.
#
# # What else the model may write
#
# A layout is written with `PaneSplit`, `PaneGroup`, `GridLayout` and `@reference`.
# `PaneSplit` and `PaneGroup` are this module's own types; `GridLayout` and
# `@reference` belong to `LayoutModule` and `ReferenceModule`. Each of the four
# names carries the mark `For the assistant.` in its docstring, so the model is
# offered those names and not their modules whole. A mark is not an export, so each
# of those names still has exactly one owning module.
#
# Their modules are not declared, and that is the point. `@document` exports about
# thirty generated schema variants per document type — `APaneSplit`, `ACPaneSplit`,
# `DCPaneSplit`, each with no documentation of its own. Declared whole,
# `PaneModule` and `ReferenceModule` take the surface from 10 names to 122, and a
# search for "what panes are open" then answers with those variants instead of
# `show_layout`. Measured, not feared.
#
# `GridLayout` is what one pane holds several documents with: `GridLayout(cells, 2)`
# written at a tab's `.content` puts four plots in a pane in two rows, with one tab
# strip over them rather than four.
#
# # Adding a description
#
# [`describe_document`](@ref) is the note that a line of the layout carries for
# what a pane holds. Write a method for each document this window can show,
# beside the ones below.
# The pane package binds it, so a layout costs this package no dependency of its
# own and the window's closure is what it was.

# ── The window a verb acts on ───────────────────────────────────────────────

"""
    get_window_tree(; editor = get_evaluation_editor()) -> PaneTree
    get_window_tree(document::Document) -> PaneTree

The pane tree of the editor's first window, or the pane tree that `document`
holds: a tree, a screen, or a wrapper such as a clipboard around one of them.

Use it where code holds one window and needs its tree object. A reference that a
verb takes starts at the root of the editor's document, not at this tree:
[`find_pane_tree_reference`](@ref) answers the reference of the tree that holds
the focus, and [`show_layout`](@ref) prints the path of every part.

# Example

    tree = get_window_tree()
    println(length(get_pane_groups(tree)), " groups")

A running editor draws a screen of windows, and a headless caller — a test, a
workload — holds the tree itself. Both arrive at a verb, so both are read. A
window whose content a clipboard wraps holds the tree inside the clipboard.
`document.windows`, not `getfield`: the field holds a cell and the property is
what reads through it.
"""
get_window_tree(document::Document) = _get_window_tree(document)

get_window_tree(; editor = get_evaluation_editor()) =
    run_on_editor_task!(() -> _get_window_tree(editor), editor; description = "get_window_tree")

_get_window_tree(tree::PaneTree) = tree

function _get_window_tree(editor)
    hasfield(typeof(editor), :document) || return _get_wrapped_window_tree(editor)
    document = getfield(editor, :document)
    document isa PaneTree && return document
    # The screen can be inside wrappers, such as the state of a tracker.
    screen = get_wrapped_document(document)
    hasproperty(screen, :windows) || return _get_wrapped_window_tree(document)
    _get_screen_window_tree(screen)
end

# A screen holds the tree in the content of its first window.
function _get_screen_window_tree(screen)
    windows = screen.windows
    isempty(windows) && error("The editor shows no window.")
    _get_window_tree(first(windows).content)
end

# A content that is wrapped — a history, say — holds the tree inside the wrapper.
# A node that wraps nothing holds no tree at all, and that is what to say.
function _get_wrapped_window_tree(node)
    hasproperty(node, :windows) && return _get_screen_window_tree(node)
    wrapped = get_wrapped_document(node)
    wrapped === node &&
        error("A " * String(nameof(typeof(node))) * " holds no pane tree.")
    _get_window_tree(wrapped)
end

# ── What a pane holds ───────────────────────────────────────────────────────

"""
    describe_document(document) -> String

One short line saying what a document is.

Use it to ask what a value is or how far it has come — how many runs a set holds
and how many are done, what a study holds, what a table shows — in one sentence,
without opening anything.

# Example

    println(describe_document(batch))

See also `show_layout`, which says it for every pane.

It is the comment `show_layout` writes beside each pane, and it is the sentence a
caller asks for about a value it holds: `describe_document(batch)` says how far a
set of runs has got, whether that set is in a pane or in a hand.

**Say what changes.** "18 runs: 12 done, 6 running" tells a reader the set is not
finished, which is the fact they need next; "a SimulationBatchDocument" tells
them nothing.

The default answers the type's name, so a document with no method of its own
still says something. **Each application writes the methods for the documents it
holds**, beside those documents — this package can only describe what it knows,
which is a layout and an empty pane.

For the assistant.
"""
function describe_document end

describe_document(content) = String(get_document_schema_name(content))
describe_document(x::ReferencedDocument) = describe_document(get_document(x))
describe_document(::Nothing) = "empty"

# A pane that holds a layout holds several documents at once, and how many is the
# fact a reader needs first.
describe_document(layout::LayoutDocument) =
    "a layout of " * string(length(layout.children))
describe_document(row::LayoutModule.HorizontalLayout) =
    "a row of " * string(length(row.children))
describe_document(column::LayoutModule.VerticalLayout) =
    "a column of " * string(length(column.children))
describe_document(flow::LayoutModule.FlowLayout) =
    "a wrapped row of " * string(length(flow.children))
describe_document(stack::LayoutModule.StackLayout) =
    "a stack of " * string(length(stack.children))
function describe_document(grid::LayoutModule.GridLayout)
    columns = Int(grid.columns)
    "a grid of " * string(length(grid.children)) * " in " * string(columns) *
        (columns == 1 ? " column" : " columns")
end
# ── Opening a pane ──────────────────────────────────────────────────────────

"""
    avoids_new_panes(document) -> Bool

Whether a new pane must not open in a group that holds a tab of `document`, such
as a conversation. `false` by default; a slice adds a method for its document.
"""
avoids_new_panes(document) = false

"""
    pane_group_to_avoid(tree) -> PaneGroup or nothing

The group [`open_pane!`](@ref) should not open in: the first group that holds a
tab whose content answers `true` to [`avoids_new_panes`](@ref), or `nothing`.

**An answer must not cover the question.** A window whose conversation sits in a
group of its own wants a new pane anywhere else, or the thing the person asked
for replaces the asking. This package holds no idea of a conversation, so the
document says it with `avoids_new_panes`, and an application with another rule
writes a method of this function.

**The default takes an untyped argument on purpose.** An application writes
`pane_group_to_avoid(tree::PaneTree)`, and a default of that same signature would
be overwritten rather than added to — which Julia refuses outright while it
precompiles.
"""
function pane_group_to_avoid(tree)
    tree isa PaneTree || return nothing
    for group in get_pane_groups(tree)
        any(tab -> avoids_new_panes(tab.content), group.tabs) && return group
    end
    nothing
end

"""
    open_pane!(document; title = nothing, target = nothing, side = nothing, group = nothing,
               editor = get_evaluation_editor()) -> ReferencedDocument

Put `document` in a new tab, and answer the tab it made, as a `ReferencedDocument`.
The tab goes behind the tab that its group shows, and the focus stays where it
is; [`show_pane!`](@ref) brings the tab to the front.

Use it to place a value on the screen: a table, a plot, a set of runs, a layout
of widgets, any document, in a tab of its own: in the group of the documents, in
the group of another tab, or in a new pane beside or under one group. It answers
the new tab with its reference, which the other pane verbs take.

The tab holds what the caller gives, and a document that has a page of its own
shows through that page. Open a file with `open_file!`, which gives it its file
view: the band of a change on disk and a scroll pane. For another document, pass
its page, `make_document_view(document)`, such as a workflow in a scroll pane.
`open_pane!(document)` puts the document itself in the tab, with no page.

# Example

    delay_tab_1 = open_pane!(make_result_plot(frame); title = "Delay")
    runs_tab_1 = open_pane!(runs; title = "Runs", target = delay_tab_1)
    show_pane!(delay_tab_1)

See also `show_pane!`, `focus_pane!`, `replace_referenced_value!` to close or
change a pane, `show_layout`.

**This is the placement verb of a new document, and it only places.** The other
verbs change a layout that exists: [`show_pane!`](@ref) brings a pane to the
front, [`focus_pane!`](@ref) also moves the focus, [`move_pane!`](@ref) and
[`close_pane!`](@ref) move and close, and [`replace_referenced_value!`](@ref)
writes at a reference what no verb says, such as the weights of a split. What
they cannot say without naming a group by hand is *where a new pane goes*, and
that policy is this verb: a group of documents, one that is empty or holds a tab
that [`accepts_opened_file`](@ref), the focused one first; never the one
[`pane_group_to_avoid`](@ref) names, and never a side area, such as an explorer
or a plan of work, while a group of documents exists. A split happens only when
the caller gives `side`. [`duplicate_pane!`](@ref) places a duplicate beside its
original, by the same policy when the original is in that group.

**It answers the tab and its reference, not a title.** A reference names any part
of any document and a title names a tab, so the referenced tab is what the next
call takes, and `get_reference` gives its reference:

```julia
chart_tab_1 = open_pane!(chart)
show_pane!(chart_tab_1)
replace_referenced_value!(chart_tab_1, PaneTab("something else", other))
```

`title` is what the tab is called: a string, or a [`PaneTabTitle`](@ref) whose
icon, badges and tooltip the tab shows beside the name. Left out, or a title with
an empty name, the document's own [`get_document_title`](@ref) answers, and a
document that carries no name falls back to [`describe_document`](@ref). A name
already taken gets a number, so two panes are never one name, and the name is for
a person to read rather than for a caller to address the pane by. A string, or no
title, gives the title that [`make_pane_tab_title`](@ref) makes for the document,
so a document whose slice gives its tab an icon and badges has them here too.

`target` is where the tab goes, as [`move_pane!`](@ref) places a pane: a group,
and the tab goes to its end; or a tab, and the new tab goes before it, in the same
group. It is a `Reference` or a `ReferencedDocument`, such as a tab that
`find_pane` found or the group that `get_parent` answers for it. Left out, the
policy above chooses a group in the pane tree that holds the focus.

`side` — `:left`, `:right`, `:above` or `:below` — puts the tab in a new group next
to the one group that `target` is or holds. A new split takes the place of that
group and holds the two groups, each with half of its place; when the split that
holds the group already runs in that direction, the new group joins that split
next to the group instead, and takes half of the group's place. The new group is
always next to one group: a pane beside or under several groups at once is not a
placement `open_pane!` makes. A new group shows its one tab.

`group` is a group of the window to open the tab in, as a value and not as a
reference. An application uses it when it knows better than the focus, for
example to put a file that the Files pane opens beside the other files. `group` and
`target` together are refused.

The answer holds the new tab and its complete reference, from the root of the
editor's document.

For the assistant.
"""
function open_pane! end

function open_pane!(document; title = nothing, group = nothing, target = nothing,
                    side = nothing, editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "open_pane!") do
        change, route, tree, tab = _make_open_pane(editor, document; title, group, target, side,
                                                   focus = false)
        apply_change!(change; editor)
        reference = _reference_of_tab(tree, tab)
        reference === nothing &&
            error("The pane was opened and then could not be found again.")
        ReferencedDocument(tab, concat_references(route, reference))
    end
end

open_pane!(document::ReferencedDocument; keywords...) =
    open_pane!(get_document(document); keywords...)

make_change(::typeof(open_pane!), document; title = nothing, group = nothing, target = nothing,
            side = nothing, editor = get_evaluation_editor()) =
    run_on_editor_task!(() -> first(_make_open_pane(editor, document; title, group, target, side, focus = false)),
                        editor; description = "make_change")

make_change(::typeof(open_pane!), document::ReferencedDocument; keywords...) =
    make_change(open_pane!, get_document(document); keywords...)

"""
    make_open_pane_operation(document; title = nothing, group = nothing, target = nothing,
                             side = nothing, focus = false,
                             editor = get_evaluation_editor()) -> Operation

The operation that puts `document` in a new tab, as [`open_pane!`](@ref) places
it, from the root of the editor's document. With `focus` the new tab also takes
the focus, as a person who opens a file or a page expects. It evaluates nothing:
a caller that runs inside another evaluation posts it with `post_operation!`.
"""
make_open_pane_operation(document; title = nothing, group = nothing, target = nothing,
                         side = nothing, focus::Bool = false, editor = get_evaluation_editor()) =
    run_on_editor_task!(() -> first(_make_open_pane(editor, document; title, group, target, side, focus)).operation,
                        editor; description = "make_open_pane_operation")

# A title like `title` with the name `name`: the same cells for its other parts,
# so the tab follows what they follow.
_make_named_title(title::PaneTabTitle, name::AbstractString) =
    PaneTabTitle(name; icon = getfield(title, :icon), icon_role = getfield(title, :icon_role),
                 badges = getfield(title, :badges), tooltip = getfield(title, :tooltip))

function _make_open_pane(editor, document; title, group, target, side, focus::Bool)
    (group === nothing || target === nothing) ||
        throw(ArgumentError("open_pane!: give `group` or `target`, not both."))
    (side === nothing || side in (:left, :right, :above, :below)) ||
        throw(ArgumentError("open_pane!: `side` is :left, :right, :above or :below."))
    root = _get_root_document(editor)
    index = nothing
    if target !== nothing
        route, tree, group, index = _find_open_target(root, convert(Reference, target))
    else
        found = group === nothing ? _find_focused_tree_route(editor) :
                                    _find_group_tree_route(root, group)
        found === nothing &&
            error("open_pane!: no pane tree has the focus, so name the group to open in.")
        route, tree = found
        group === nothing && (group = _find_placement_group(tree))
    end
    any(g -> g === group, get_pane_groups(tree)) ||
        error("open_pane!: the group is not a group of this window.")

    # What the pane is called: what the caller said, else the name the document
    # carries, else what it is. A description is the last resort, because it
    # names the document's state and a tab must not rename itself.
    given = title isa PaneTabTitle ? something(title.name.value, "") : title
    (title isa PaneTabTitle && isempty(given)) && (given = nothing)
    wanted = given !== nothing ? String(given) :
             let own = get_document_title(document)
                 own !== nothing && !isempty(strip(String(own))) ? String(own) :
                     describe_document(document)
             end
    name = _unique_pane_title(tree, wanted)
    tab = PaneTab(title isa PaneTabTitle ? _make_named_title(title, name) :
                                           make_pane_tab_title(document, name), document)
    placement = side === nothing ? make_pane_open_tab_operation(tree, group, tab; index, focus) :
                make_pane_split_operation(tree, group; tab, side, focus,
                                          orientation = side in (:left, :right) ? :vertical : :horizontal)
    change = _make_rooted_pane_change(editor, route, tree, placement, "Open the pane " * name)
    change === nothing && error("The window has no group to open a pane in.")
    (change, route, tree, tab)
end

# The pane tree, the group and the index in it that `target` names: a group, at
# its end, or a tab, at its place.
function _find_open_target(root, target::Reference)
    found = _find_pane_tree_route(root, target)
    found === nothing &&
        throw(ArgumentError("open_pane!: the target names nothing inside a pane tree."))
    route, tree = found
    destination = evaluate_reference(root, target, nothing)
    destination isa PaneTab && return (route, tree, _find_pane_position(tree, destination)...)
    (destination isa PaneGroup && any(g -> g === destination, get_pane_groups(tree))) ||
        throw(ArgumentError("open_pane!: the target names no group or tab of the pane's tree."))
    (route, tree, destination, nothing)
end

# The group a new pane goes to: a group of documents, never the one
# `pane_group_to_avoid` names while another group exists. A group of documents
# is empty, or holds a tab that `accepts_opened_file`; a side area, such as an
# explorer or a plan of work, holds none. Of these, the focused group, else the
# first in the order of the tree, so a pane that a program opens while the focus
# is in a side area goes to the documents. With no group of documents, the
# focused group, and only a group every tab of which `accepts_opened_file`
# while one exists, so a pane opened with the focus in an explorer goes beside
# the files, as a file does.
function _find_placement_group(tree::PaneTree)
    groups = get_pane_groups(tree)
    isempty(groups) && error("The window has no group to open a pane in.")
    avoid = pane_group_to_avoid(tree)
    elsewhere = avoid === nothing ? groups : [g for g in groups if g !== avoid]
    isempty(elsewhere) && (elsewhere = groups)
    focused = get_pane_focused_group(tree)
    documents = [g for g in elsewhere if _holds_documents(g)]
    if !isempty(documents)
        return any(g -> g === focused, documents) ? focused : first(documents)
    end
    free = [g for g in elsewhere if _is_free_group(g)]
    isempty(free) || (elsewhere = free)
    group = focused
    (group === nothing || !any(g -> g === group, elsewhere)) && (group = first(elsewhere))
    group
end

# Whether `group` is a group of documents: it is empty, or one of its tabs
# `accepts_opened_file`.
_holds_documents(group::PaneGroup) = isempty(group.tabs) || any(tab -> accepts_opened_file(tab.content), group.tabs)

"""
    _reference_of_tab(tree, tab) -> Reference or nothing

Where `tab` sits in `tree`, as a typed path from the tree; a verb puts the
route to the tree in front of it to answer a complete reference.

Built by identity and then annotated against the tree, which is what
`@reference(tree, path)` does at its call site: every node records the type of
what it stands on, and a bare path is refused by [`get_referenced_value`](@ref).
"""
function _reference_of_tab(tree::PaneTree, tab)
    steps = _tab_steps(tree.root, tab, Any[FieldReferenceStep("root")])
    steps === nothing && return nothing
    annotate_reference_types(tree, Reference(steps...))
end

# The steps from `node` down to `tab`, or nothing when it is not under `node`.
# `[i]` counts elements from 1 and `RangeReferenceStep` counts gaps from 0, so
# the element `i` is the range `i-1` to `i`.
function _tab_steps(node, tab, prefix::Vector{Any})
    if node isa PaneGroup
        for index in 1:length(node.tabs)
            node.tabs[index] === tab || continue
            return vcat(prefix, Any[FieldReferenceStep("tabs"),
                                    RangeReferenceStep(index - 1, index)])
        end
    elseif node isa PaneSplit
        for index in 1:length(node.elements)
            found = _tab_steps(node.elements[index], tab,
                               vcat(prefix, Any[FieldReferenceStep("elements"),
                                                RangeReferenceStep(index - 1, index)]))
            found === nothing || return found
        end
    end
    nothing
end

# ── Reading one node ────────────────────────────────────────────────────────

"""
    get_referenced_value(reference; editor = get_evaluation_editor()) -> ReferencedDocument

The node `reference` names, resolved from the root of the editor's document, as a
part: the node with its place, so a verb that needs the place, such as
`replace_referenced_value!` or `focus_pane!`, takes it as it is. It reads like the
node; code that checks the type of the node asks `get_document` of it.

Use it to read what a pane holds — a set of runs, a plot, a table, a card — by
the reference `show_layout` printed, `open_pane!` answered or
`find_pane_reference` found, so that you can act on it: stop the set, add a
series to the plot, ask the table how many rows it has.

`reference` can also be a `ReferencedDocument`, such as the tab that
[`find_pane`](@ref) answers.

# Example

    plot = get_referenced_value(find_pane_reference("Delay"))
    println(describe_document(plot.content))

See also `show_layout`, `find_pane_reference`, `replace_referenced_value!`.

The reference is complete: it starts at the root of the editor's document. A
caller that holds a tree and no editor passes the tree as `editor`, and a
reference from the tree.

Throws when the path reaches nothing, naming the path, because a path that no
longer resolves is a layout that moved under the caller.

For the assistant.
"""
function get_referenced_value end

# What a reference walk gives for a place that it does not reach, apart from every
# value a node can hold.
struct _NotReached end
const _NOT_REACHED = _NotReached()

function get_referenced_value(reference::Reference; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "get_referenced_value") do
        root = _get_root_document(editor)
        _refuse_stale(reference)
        path = strip_reference_types(reference)
        node = evaluate_reference(root, path, _NOT_REACHED)
        (node === _NOT_REACHED || node === nothing) && throw(ArgumentError("No node at " * _path_text(path) * "."))
        ReferencedDocument(node, reference)
    end
end

get_referenced_value(reference::ReferencedDocument; keywords...) =
    get_referenced_value(get_reference(reference); keywords...)

# ── Writing ─────────────────────────────────────────────────────────────────

"""
    replace_referenced_value!(reference, value; editor = get_evaluation_editor()) -> String
    replace_referenced_value!(part, field, value; editor = get_evaluation_editor()) -> ReferencedDocument

Put `value` where `reference` points, and answer the new layout, as
[`show_layout`](@ref) prints it.

Use it to change the layout: move a pane beside another in a split, resize a
split by its weights, or replace what a pane holds, by writing a value at a
reference `show_layout` printed. One call, one undo. To close a pane, use
[`close_pane!`](@ref).

`reference` can also be a `ReferencedDocument`, such as the tab that
[`find_pane`](@ref) answers, and `value` can be one too, or a list of them: their documents are written.

With a `field`, put `value` in the field `field` of `part`, a `ReferencedDocument`,
and answer `part`. It is the edit that the menu of a part makes when it changes
a setting, so the tool `undo` takes it back in one step. Use it for a field that
holds a plain value, such as a `Bool`, a `Symbol`, a number or `nothing`: a read
of such a field answers the value, not a part that a write can name.

# Example

    tree_reference = find_pane_tree_reference()
    tree = evaluate_reference(editor.document, tree_reference)
    replace_referenced_value!(concat_references(tree_reference, @reference(tree, root.weights)),
                              [0.3, 0.7])
    checkbox_1 = find_selected_part()
    replace_referenced_value!(checkbox_1, :enabled, false)

See also `open_pane!` to add a pane, `focus_pane!`, `PaneSplit`, `PaneGroup`,
`PaneTab`.

The reference is complete: it starts at the root of the editor's document. A
path written by hand is typed against the tree with `@reference(tree, …)`, and
put after the path to the tree with `concat_references`.

This is one `ReplaceReferencedValueOperation`, so the person undoes it with one
press. A reference whose last step is a range **splices**: replacing
`root.elements[1].tabs[2, 3]` with a vector of tabs writes those two tabs, and
with `[]` removes them.

```julia
replace_referenced_value!(concat_references(tree_reference, @reference(tree, root)),
                          PaneSplit(:vertical, [a, b], weights = [0.3, 0.7]))
replace_referenced_value!(concat_references(tree_reference,
                                            @reference(tree, root.elements[1].tabs[1].content)),
                          GridLayout(cells, 2))
```

Two things it repairs, which the caller never has to think about: the pane that
had the focus keeps it wherever it landed, and a group that was showing its
second tab goes on showing that tab.

It refuses a write it can see is wrong — an empty reference, a range outside its
collection, or a value of a type that slot can not hold — rather than leaving the
window in a shape nothing can draw.

For the assistant.
"""
function replace_referenced_value! end

function replace_referenced_value!(reference::Reference, value; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "replace_referenced_value!") do
        apply_change!(make_change(replace_referenced_value!, reference, value; editor); editor)
        show_layout(; editor)
    end
end

replace_referenced_value!(reference::ReferencedDocument, value; keywords...) =
    replace_referenced_value!(get_reference(reference), value; keywords...)

# The write, and after it the operations that keep the tab that each group shows
# and the tab that has the focus where the write moves them.
function make_change(::typeof(replace_referenced_value!), reference::Reference, value;
                     editor = get_evaluation_editor())
    value = get_stored_value(value)
    run_on_editor_task!(editor; description = "make_change") do
        _refuse_stale(reference)
        root = _get_root_document(editor)
        found = _find_pane_tree_route(root, reference; below = true)
        found === nothing &&
            throw(ArgumentError("The path " * _path_text(strip_reference_types(reference)) *
                                " names nothing inside a pane tree."))
        route, tree = found
        path = _get_path_in_tree(reference, route)
        _refuse_bad_write(tree, path, value)
        description = "Replace " * describe_reference(reference, root)
        write = _make_deepest_pane_write(editor, reference, route, tree, path, value, description)
        write === nothing && throw(ArgumentError("The window did not take the write."))
        kept = _make_rooted_pane_operation(editor, route, tree, _make_kept_view_operation(tree, path, value),
                                           "Keep the shown panes and the focus")
        RootedOperation(kept === nothing ? write : CompoundOperation(write, kept), description)
    end
end

make_change(::typeof(replace_referenced_value!), reference::ReferencedDocument, value; keywords...) =
    make_change(replace_referenced_value!, get_reference(reference), value; keywords...)

function replace_referenced_value!(part::ReferencedDocument, field::Union{Symbol,AbstractString}, value;
                                   editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "replace_referenced_value!") do
        apply_change!(make_change(replace_referenced_value!, part, field, value; editor); editor)
        part
    end
end

function make_change(::typeof(replace_referenced_value!), part::ReferencedDocument,
                     field::Union{Symbol,AbstractString}, value; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "make_change") do
        document = get_document(part)
        name = Symbol(field)
        hasproperty(document, name) ||
            throw(ArgumentError("A " * string(nameof(typeof(document))) * " has no field :" * string(name) *
                                ". Its fields: " * join((":" * string(n) for n in propertynames(document)), ", ") * "."))
        stored = get_stored_value(value)
        reference = extend_reference(strip_reference_types(get_reference(part)), FieldReferenceStep(String(name)))
        description = "Replace " * describe_reference(reference, _get_root_document(editor))
        operation = find_rooted_operation(editor, reference,
            relative -> ReplaceReferencedValueOperation(nothing, relative, stored); description)
        operation === nothing &&
            throw(ArgumentError("No reader of the window takes a write of " * _path_text(reference) * "."))
        RootedOperation(operation, description)
    end
end

# The steps of `reference` after the route to its tree, as a path from the tree.
# The write rooted at the deepest place the readers carry it from, so a history
# inside a tab records an edit of the tab's content as it records an edit of the
# person; at the tree, when no place below it takes the write, as for a write into
# the layout, and for a root that has no readers.
function _make_deepest_pane_write(editor, reference, route, tree, path, value, description)
    if editor isa Editor && editor.iomap !== nothing
        deep = find_rooted_operation(editor, reference,
                                     relative -> ReplaceReferencedValueOperation(nothing, relative, value);
                                     description)
        deep === nothing || return deep
    end
    _make_rooted_pane_operation(editor, route, tree, ReplaceReferencedValueOperation(nothing, path, value),
                                description)
end

function _get_path_in_tree(reference::Reference, route::Reference)
    steps = collect(get_reference_steps(strip_reference_types(reference)))
    skip = length(get_reference_steps(strip_reference_types(route)))
    foldr(ConcreteReference, steps[(skip + 1):end]; init = EmptyReference())
end

# What the tree can not accept, said before anything is written. The three cases
# are the ones a caller reaches by editing a path by hand: a reference that names
# no slot, a range past the end of its collection, and a node put where its kind
# does not belong.
# A reference typed against the tree — `@reference(tree, …)` — takes the type
# of every node from the tree it is written against. A node the tree does not
# have takes none, so a path that is not fully typed is a path that named
# something the window no longer holds. Saying that is better than following it
# to whatever the slot now is.
function _refuse_stale(reference::Reference)
    is_fully_typed_reference(reference) && return reference
    throw(ArgumentError("The path " * _path_text(strip_reference_types(reference)) *
                        " names nothing in this window. `show_layout` prints what it holds."))
end

function _refuse_bad_write(tree::PaneTree, path::Reference, value)
    steps = get_reference_steps(path)
    isempty(steps) &&
        throw(ArgumentError("An empty reference names no slot. The layout is at `root`."))

    parent = length(steps) == 1 ? tree : evaluate_reference(tree, Reference(steps[1:end-1]...))
    parent === nothing && throw(ArgumentError("No node at " * _path_text(path) * "."))

    terminal = steps[end]
    if terminal isa RangeReferenceStep
        n = length(parent)
        (0 <= terminal.start <= terminal.stop <= n) ||
            throw(ArgumentError("The range " * _step_text(terminal) * " is outside a collection of " *
                                string(n) * "."))
    end
    _refuse_bad_kind(steps, value)
end

# Which kind a slot holds is said by the field the path went through last:
# `tabs` holds tabs, `elements` and `root` hold groups and splits. Nothing else
# in a pane tree is a slot a caller writes.
function _refuse_bad_kind(steps, value)
    field = nothing
    for step in steps
        step isa FieldReferenceStep && (field = step.name)
    end
    expected = field == "tabs" ? (PaneTab,) :
               field in ("elements", "root") ? (PaneGroup, PaneSplit) : nothing
    expected === nothing && return
    for one in (value isa AbstractVector ? value : (value,))
        any(t -> one isa t, expected) && continue
        throw(ArgumentError("A " * String(nameof(typeof(one))) * " can not go in `" * field *
                            "`, which holds " * join(String.(nameof.(expected)), " or ") * "."))
    end
end

# ── The focus, and the tab each group shows ────────────────────────────────
#
# Focus is the selection, and the selection is a path into the tree that a write
# can change. A fresh `PaneGroup` carries no selection at all, so it would show its
# first tab. Both are kept by object identity: a tab that is still in the tree
# after the write is the same object it was, whatever path reaches it then. The
# operations that keep them are made with the write, from the tree as the write
# leaves it: a walk that reads the node or the list that the write replaces as
# its new value.

_focused_tab(tree::PaneTree) = begin
    focus = get_pane_focus(tree)
    (focus === nothing || focus[2] == 0) ? nothing : focus[1].tabs[focus[2]]
end

_shown_tabs(tree::PaneTree) =
    Any[group.tabs[get_pane_shown_tab_index(group)]
        for group in get_pane_groups(tree) if length(group.tabs) > 0]

# The operations that keep, after the write of `value` at `path` of `tree`, the tab
# that each group shows and the tab that has the focus. `nothing` when the write
# moves no tab.
function _make_kept_view_operation(tree::PaneTree, path::Reference, value)
    swap = _find_layout_swap(tree, path, value)
    swap === nothing ? nothing : _make_kept_view_operation(tree, Any[first(swap) => last(swap)])
end

# The operations that keep the tab that each group shows and the tab that has the
# focus, after a change that replaces each list of `swaps`, `owner => list`, and
# puts each node of `subs` in the place of another, `old => new`: a write of the
# dormant selection of each group that would show another tab, and a move of the
# focus, with the rest of the selection inside its tab, when its tab gets another
# path. `nothing` when the change moves no tab.
function _make_kept_view_operation(tree::PaneTree, swaps; subs = _NO_SUBSTITUTIONS)
    focused = _focused_tab(tree)
    shown = _shown_tabs(tree)
    focus_path = focused === nothing ? nothing : get_pane_path(tree, focused)
    live = get_selection(tree)
    inside = (focus_path === nothing || live === nothing) ? nothing :
        _find_path_after(strip_reference_types(live), strip_reference_types(focus_path))
    operations = Any[]
    focus = nothing
    _visit_groups_after(tree, swaps; subs) do group, pairs, tabs
        # The group of the focused tab shows that tab; any other group the first
        # tab that a group showed before.
        index = focused === nothing ? nothing : findfirst(tab -> tab === focused, tabs)
        if index !== nothing
            moved = _reference_from(vcat(pairs, Any[(group, FieldReferenceStep("tabs")),
                                                    (tabs, ElementReferenceStep(index))]), focused)
            _has_same_steps(moved, focus_path) ||
                (focus = ReplaceSelectionOperation(inside isa ConcreteReference ?
                                                   concat_references(moved, copy_reference(inside)) : moved))
        else
            index = findfirst(tab -> any(other -> other === tab, shown), tabs)
        end
        (index === nothing || index == get_pane_shown_tab_index(group)) && return
        push!(operations, _make_dormant_selection_write(tree, group,
                              Reference(FieldReferenceStep("tabs"), ElementReferenceStep(index));
                              node_path = _reference_from(pairs, group)))
    end
    focus === nothing || push!(operations, focus)
    isempty(operations) ? nothing : CompoundOperation(operations)
end

_has_same_steps(a::Reference, b::Reference) =
    collect(get_reference_steps(strip_reference_types(a))) == collect(get_reference_steps(strip_reference_types(b)))
_has_same_steps(a, b) = false

# What the write of `value` at `path` of `tree` replaces in the layout, as
# `(owner, replacement)`: the root of the tree and its new node, or a split or a
# group and the list of elements or of tabs it has after the write. `nothing` for
# a write that changes no list of the layout, such as the weights of a split or
# the content of a tab.
function _find_layout_swap(tree::PaneTree, path::Reference, value)
    steps = collect(get_reference_steps(strip_reference_types(path)))
    isempty(steps) && return nothing
    steps == Any[FieldReferenceStep("root")] && return (tree, value)
    last_step = steps[end]
    range = last_step isa RangeReferenceStep ? last_step : nothing
    field_index = range === nothing ? length(steps) : length(steps) - 1
    field_index >= 1 && steps[field_index] isa FieldReferenceStep || return nothing
    owner = evaluate_reference(tree, foldr(ConcreteReference, steps[1:(field_index - 1)];
                                               init = EmptyReference()), nothing)
    field = steps[field_index].name
    (owner isa PaneSplit && field == "elements") || (owner isa PaneGroup && field == "tabs") || return nothing
    range === nothing && return (owner, collect(Any, value))
    old = getproperty(owner, Symbol(field))
    items = value isa AbstractVector ? collect(Any, value) : Any[value]
    (owner, vcat(Any[old[1:range.start]...], items, Any[old[(range.stop + 1):end]...]))
end

# Calls `visit(group, pairs, tabs)` for each group of `tree` as a change leaves it,
# with the pairs from the tree down to the group and the tabs the group has then.
# The change replaces each list of `swaps`, `owner => list`, where an owner of the
# tree itself names its root, and puts each node of `subs` in the place of
# another, `old => new`.
function _visit_groups_after(visit, tree::PaneTree, swaps; subs = _NO_SUBSTITUTIONS)
    lists = Pair{Any,Any}[swaps...]
    nodes = Pair{Any,Any}[subs...]
    root = _take_after!(lists, tree, tree.root)
    _visit_groups_after!(visit, root, Any[(tree, FieldReferenceStep("root"))], lists, nodes)
end

# What `owner` holds after the change: the replacement of its entry in `pending`,
# which is then gone, or `current`. Each replacement fires once, because a
# replacement can hold the node that it replaces, as a split holds the group that
# it splits.
function _take_after!(pending, owner, current)
    index = findfirst(pair -> first(pair) === owner, pending)
    index === nothing ? current : last(popat!(pending, index))
end

function _visit_groups_after!(visit, node, pairs, lists, nodes)
    node = _take_after!(nodes, node, node)
    if node isa PaneGroup
        visit(node, pairs, _take_after!(lists, node, node.tabs))
    elseif node isa PaneSplit
        elements = _take_after!(lists, node, node.elements)
        for index in eachindex(elements)
            push!(pairs, (node, FieldReferenceStep("elements")), (elements, ElementReferenceStep(index)))
            _visit_groups_after!(visit, elements[index], pairs, lists, nodes)
            pop!(pairs)
            pop!(pairs)
        end
    end
    nothing
end

# ── The focus ───────────────────────────────────────────────────────────────
#
# Focus is the selection and not a value in the tree, so it is a verb of its
# own and not a write at a reference.

"""
    focus_pane!(reference::Reference; editor = get_evaluation_editor()) -> String

Show the pane `reference` names and give it the focus, and answer the new
layout, as [`show_layout`](@ref) prints it.

Use it to move the focus of the person to a pane, as a person moves it: where
the keys go next. To show a pane and leave the focus where it is, use
[`show_pane!`](@ref); a program shows, and leaves the focus to the person.

`reference` can also be a `ReferencedDocument`, such as the tab that
[`find_pane`](@ref) answers.

# Example

    focus_pane!(find_pane_reference("Files"))

See also `show_pane!`, `find_pane_reference`, `open_pane!`, `show_layout`.

**Focus is a thing a replace cannot say.** A change to a layout is a value
written at a reference — a pane moved, a split resized, a tab closed, what a
pane holds — and [`replace_referenced_value!`](@ref) is that verb. Focus is not
a value in the tree; it is the selection, which is why it keeps a word of its
own. [`duplicate_pane!`](@ref) is the other word.

The reference is complete: it starts at the root of the editor's document, and
[`find_pane_reference`](@ref) answers one. The focus is made through the readers
of the editor and evaluated at once, so every document from the root down holds
its part of the new selection. A caller that holds a tree and no editor passes
the tree as `editor`, and a reference from the tree.

For the assistant.
"""
function focus_pane! end

function focus_pane!(reference::Reference; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "focus_pane!") do
        apply_change!(make_change(focus_pane!, reference; editor); editor)
        show_layout(; editor)
    end
end

focus_pane!(pane::ReferencedDocument; keywords...) = focus_pane!(get_reference(pane); keywords...)

focus_pane!(::Nothing; keywords...) =
    throw(ArgumentError("No pane has that name, so there is no pane to focus."))

function make_change(::typeof(focus_pane!), reference::Reference; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "make_change") do
        _refuse_stale(reference)
        change = _make_focus_pane_change(editor, reference)
        change === nothing && throw(ArgumentError("The window can not focus that pane."))
        change
    end
end

make_change(::typeof(focus_pane!), pane::ReferencedDocument; keywords...) =
    make_change(focus_pane!, get_reference(pane); keywords...)

# A pane that is not there is refused as the verb refuses it.
make_change(::typeof(focus_pane!), ::Nothing; keywords...) = focus_pane!(nothing)

"""
    make_focus_pane_operation(reference::Reference; editor = get_evaluation_editor()) -> Operation | Nothing

The operation that gives the focus to the pane `reference` names, from the root
of the editor's document: made at the pane tree, and carried to the root by the
readers of the editor ([`read_rooted_operation`](@ref)). It evaluates nothing.
`nothing` when the window can not focus that pane.

See also `focus_pane!`, which makes it and evaluates it at once.
"""
make_focus_pane_operation(reference::Reference; editor = get_evaluation_editor()) =
    run_on_editor_task!(() -> _get_change_operation(_make_focus_pane_change(editor, reference)),
                        editor; description = "make_focus_pane_operation")

function _make_focus_pane_change(editor, reference::Reference)
    root = _get_root_document(editor)
    found = _find_pane_tree_route(root, reference)
    found === nothing &&
        throw(ArgumentError("That reference names nothing inside a pane tree."))
    route, tree = found
    group, index = _find_pane_position(tree, evaluate_reference(root, reference, nothing))
    _make_rooted_pane_change(editor, route, tree, make_pane_focus_operation(tree, group, index),
                             "Focus the pane " * get_pane_tab_title_string(group.tabs[index]))
end

"""
    show_pane!(reference; editor = get_evaluation_editor()) -> String

Bring the pane `reference` names to the front of its group, and answer the new
layout, as [`show_layout`](@ref) prints it. The focus of the person stays where
it is: the person goes on typing where they type, and sees the pane. Only when
the focus is in the same group does it move to the pane, because a group shows
the pane that the focus names there.

Use it to show the person a pane: a plot that you made, the report after you
wrote to it, a table that answers the question. A pane that [`open_pane!`](@ref)
placed stays behind the pane that its group shows until something shows it.

`reference` can also be a `ReferencedDocument`, such as the tab that
[`open_pane!`](@ref) or [`find_pane`](@ref) answers.

# Example

    plot_tab_1 = open_pane!(make_result_plot(frame); title = "Delay")
    show_pane!(plot_tab_1)

See also `open_pane!`, `focus_pane!`, `find_pane`, `show_layout`.

**Showing is a step of its own.** A verb that places or changes a pane shows
nothing, because what the person looks at is theirs; a program shows a pane
when it wants the person to look. [`focus_pane!`](@ref) also moves the focus,
which is a step for a person, never for a program.

For the assistant.
"""
function show_pane! end

function show_pane!(reference::Reference; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "show_pane!") do
        apply_change!(make_change(show_pane!, reference; editor); editor)
        show_layout(; editor)
    end
end

show_pane!(pane::ReferencedDocument; keywords...) = show_pane!(get_reference(pane); keywords...)

show_pane!(::Nothing; keywords...) =
    throw(ArgumentError("No pane has that name, so there is no pane to show."))

function make_change(::typeof(show_pane!), reference::Reference; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "make_change") do
        _refuse_stale(reference)
        change = _make_show_pane_change(editor, reference)
        change === nothing && throw(ArgumentError("The window can not show that pane."))
        change
    end
end

make_change(::typeof(show_pane!), pane::ReferencedDocument; keywords...) =
    make_change(show_pane!, get_reference(pane); keywords...)

# A pane that is not there is refused as the verb refuses it.
make_change(::typeof(show_pane!), ::Nothing; keywords...) = show_pane!(nothing)

"""
    make_show_pane_operation(reference::Reference; editor = get_evaluation_editor()) -> Operation | Nothing

The operation that brings the pane `reference` names to the front of its group,
from the root of the editor's document, as [`show_pane!`](@ref) does. It
evaluates nothing. `nothing` when the window can not show that pane.
"""
make_show_pane_operation(reference::Reference; editor = get_evaluation_editor()) =
    run_on_editor_task!(() -> _get_change_operation(_make_show_pane_change(editor, reference)),
                        editor; description = "make_show_pane_operation")

function _make_show_pane_change(editor, reference::Reference)
    root = _get_root_document(editor)
    found = _find_pane_tree_route(root, reference)
    found === nothing &&
        throw(ArgumentError("That reference names nothing inside a pane tree."))
    route, tree = found
    group, index = _find_pane_position(tree, evaluate_reference(root, reference, nothing))
    _make_rooted_pane_change(editor, route, tree, make_pane_show_operation(tree, group, index),
                             "Show the pane " * get_pane_tab_title_string(group.tabs[index]))
end

"""
    find_pane_tree_reference(; editor = get_evaluation_editor()) -> Reference | Nothing

The complete reference, from the root of the editor's document, of the pane
tree that holds the focus: the nearest tree on the path of the root's
selection. When the focus is in no tree, the one tree of the window; `nothing`
when the window holds none, or more than one and the focus is in none.

Use it to write a path by hand: evaluate it for the tree, type the path against
the tree, and put the two together.

# Example

    tree_reference = find_pane_tree_reference()
    tree = evaluate_reference(editor.document, tree_reference)
    groups = concat_references(tree_reference, @reference(tree, root.elements))

See also `find_pane_reference` and `show_layout`.

For the assistant.
"""
function find_pane_tree_reference end

function find_pane_tree_reference(; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "find_pane_tree_reference") do
        found = _find_focused_tree_route(editor)
        found === nothing ? nothing : first(found)
    end
end

# The document that a complete reference starts at: the editor's document, or
# the tree itself for a caller that holds a tree.
_get_root_document(tree::PaneTree) = tree
_get_root_document(editor) = getfield(editor, :document)

# The route to the pane tree that holds what `reference` names, and that tree:
# the longest prefix of `reference` that ends at a `PaneTree`, so the nearest
# tree when one tree holds another in a tab. With `below`, the reference itself
# is not a candidate, so a write at a tree goes to the tree that holds it.
# `nothing` when no tree is on the path. It follows only the path it is given.
function _find_pane_tree_route(root, reference::Reference; below::Bool = false)
    steps = collect(get_reference_steps(strip_reference_types(reference)))
    for n in (length(steps) - (below ? 1 : 0)):-1:0
        prefix = foldr(ConcreteReference, steps[1:n]; init = EmptyReference())
        node = evaluate_reference(root, prefix, nothing)
        node isa PaneTree && return (annotate_reference_types(root, prefix), node)
    end
    nothing
end

# The route to the pane tree that holds the focus, and that tree; see
# `find_pane_tree_reference`.
function _find_focused_tree_route(editor)
    root = _get_root_document(editor)
    selection = get_selection(root)
    if selection !== nothing
        found = _find_pane_tree_route(root, selection)
        found === nothing || return found
    end
    trees = search_references(root, node -> node isa PaneTree;
                              walk = DocumentWalk(; descend = is_pane_search_step))
    length(trees) == 1 || return nothing
    _find_pane_tree_route(root, only(trees))
end

# The route to the pane tree that holds `group`, and that tree.
function _find_group_tree_route(root, group::PaneGroup)
    found = search_references(root, node -> node === group;
                              walk = DocumentWalk(; descend = is_pane_search_step))
    isempty(found) && error("The group is not a group of this window.")
    _find_pane_tree_route(root, first(found))
end

# A pane edit made at `tree`, as an operation from the root: carried there by the
# readers of the editor, or as it is when the tree is the root.
function _make_rooted_pane_operation(editor, route, tree, operation, description)
    (operation === nothing || tree === _get_root_document(editor)) && return operation
    read_rooted_operation(editor, route, operation; description)
end

# The same pane edit as a change with its description, or `nothing`.
function _make_rooted_pane_change(editor, route, tree, operation, description)
    rooted = _make_rooted_pane_operation(editor, route, tree, operation, description)
    rooted === nothing ? nothing : RootedOperation(rooted, description)
end

_get_change_operation(change::RootedOperation) = change.operation
_get_change_operation(::Nothing) = nothing

# A change that a caller holding a pane tree and no editor applies to the tree.
OperationModule.evaluate_operation(tree::PaneTree, change::RootedOperation) =
    apply_pane_operation!(tree, change.operation)

# A pane edit, evaluated where its path starts: on the tree for a caller that
# holds the tree, else by the editor at the root.
_evaluate_pane_operation!(tree::PaneTree, operation) = apply_pane_operation!(tree, operation)
_evaluate_pane_operation!(editor, operation) = evaluate_operation(editor, operation)

"""
    post_pane_operation!(editor, operation) -> Nothing

Hand a pane edit from the root to the loop of `editor`, which evaluates it at
the top of its next frame. Code that runs while the editor evaluates another
operation, such as a menu command or the open of a file, uses it, so that one
evaluation does not run inside another. A caller that has no loop, such as a
test that holds the tree, gets the edit applied at once.
"""
post_pane_operation!(editor::Editor, operation) = (post_operation!(editor, operation); nothing)
post_pane_operation!(editor, operation) = (_evaluate_pane_operation!(editor, operation); nothing)

# Which group holds `tab`, and where in it. By identity: a reference resolves to
# the tab object, and the tab object is in exactly one group however the tree was
# rearranged since.
function _find_pane_position(tree::PaneTree, tab)
    tab isa PaneTab ||
        throw(ArgumentError("That reference names " *
                            (tab === nothing ? "nothing" :
                             "a " * String(nameof(typeof(tab)))) *
                            " and not a pane."))
    for group in get_pane_groups(tree), index in 1:length(group.tabs)
        group.tabs[index] === tab && return (group, index)
    end
    throw(ArgumentError("That pane is no longer in the window."))
end

# ── Closing a pane ──────────────────────────────────────────────────────────

"""
    close_pane!(reference::Reference; editor = get_evaluation_editor()) -> String

Close the pane `reference` names, and answer the new layout, as
[`show_layout`](@ref) prints it.

Use it to close, remove or dismiss a pane, a tab or a document that is open.

`reference` can also be a `ReferencedDocument`, such as the tab that
[`find_pane`](@ref) answers.

# Example

    close_pane!(find_pane_reference("Files"))

See also `find_pane_reference`, `open_pane!`, `show_layout`.

The reference is complete: it starts at the root of the editor's document. The
close is made through the readers of the editor and evaluated at once, as the
close button of the tab does it, so the person undoes it with one press. The
focus moves only when the closed tab has it; otherwise it stays on its tab.

For the assistant.
"""
function close_pane! end

function close_pane!(reference::Reference; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "close_pane!") do
        apply_change!(make_change(close_pane!, reference; editor); editor)
        show_layout(; editor)
    end
end

close_pane!(pane::ReferencedDocument; keywords...) = close_pane!(get_reference(pane); keywords...)

close_pane!(::Nothing; keywords...) =
    throw(ArgumentError("No pane has that name, so there is no pane to close."))

function make_change(::typeof(close_pane!), reference::Reference; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "make_change") do
        _refuse_stale(reference)
        change = _make_close_pane_change(editor, reference)
        change === nothing && throw(ArgumentError("The window can not close that pane."))
        change
    end
end

make_change(::typeof(close_pane!), pane::ReferencedDocument; keywords...) =
    make_change(close_pane!, get_reference(pane); keywords...)

# A pane that is not there is refused as the verb refuses it.
make_change(::typeof(close_pane!), ::Nothing; keywords...) = close_pane!(nothing)

"""
    make_close_pane_operation(reference::Reference; editor = get_evaluation_editor()) -> Operation | Nothing

The operation that closes the pane `reference` names, from the root of the
editor's document: made at the pane tree, and carried to the root by the
readers of the editor. It evaluates nothing. `nothing` when the window can not
close that pane.

See also `close_pane!`, which makes it and evaluates it at once.
"""
make_close_pane_operation(reference::Reference; editor = get_evaluation_editor()) =
    run_on_editor_task!(() -> _get_change_operation(_make_close_pane_change(editor, reference)),
                        editor; description = "make_close_pane_operation")

function _make_close_pane_change(editor, reference::Reference)
    root = _get_root_document(editor)
    found = _find_pane_tree_route(root, reference)
    found === nothing &&
        throw(ArgumentError("That reference names nothing inside a pane tree."))
    route, tree = found
    group, index = _find_pane_position(tree, evaluate_reference(root, reference, nothing))
    _make_rooted_pane_change(editor, route, tree, make_pane_close_tab_operation(tree, group, index),
                             "Close the pane " * get_pane_tab_title_string(group.tabs[index]))
end

# ── Finding a pane ──────────────────────────────────────────────────────────

"""
    find_pane_reference(title; descend = is_pane_search_step,
                        editor = get_evaluation_editor()) -> Reference | Nothing

The complete reference, from the root of the editor's document, of the pane
whose title is `title`, in any window. `nothing` when no pane has that title.
When two panes have it, an `ArgumentError` names both, so the caller can choose.

Use it to name a pane for a verb.

# Example

    files = find_pane_reference("Files")
    focus_pane!(files)

The search goes down only into the documents that can hold a pane
([`is_pane_search_step`](@ref)); `descend` names another rule.

See also `find_pane` and `focus_pane!`.

For the assistant.
"""
function find_pane_reference end

function find_pane_reference(title::AbstractString; descend = is_pane_search_step,
                             editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "find_pane_reference") do
        found = search_references(_get_root_document(editor),
                                  node -> node isa PaneTab && get_pane_tab_title_string(node) == title;
                                  walk = DocumentWalk(; descend))
        isempty(found) && return nothing
        length(found) == 1 && return only(found)
        throw(ArgumentError(string(length(found), " panes are called \"", title, "\": ",
                                   join(string.(found), ", "), ". Name one of them by its reference.")))
    end
end

"""
    find_pane(title; editor = get_evaluation_editor()) -> ReferencedDocument or nothing

The pane whose tab has the title `title`, in any window: the tab, together with its
complete reference from the root of the editor's document, as a
`ReferencedDocument` that acts like the tab. `nothing` when no tab has that title;
when two tabs have it, an `ArgumentError` names both.

Use it to find a pane by its title.

Then read the data that it shows with [`get_edited_document`](@ref), reach the
group that holds it with [`get_parent`](@ref), open a new tab beside it with
[`open_pane!`](@ref) and its `target`, or hand it to a verb that moves, focuses or
closes it.

# Example

    items_tab_1 = find_pane("items.json")
    items_1 = get_edited_document(items_tab_1)       # the data the tab shows
    items_group_1 = get_parent(editor, items_tab_1)  # the group that holds the tab

See also `get_edited_document`, `find_pane_reference` and `open_pane!`.

For the assistant.
"""
function find_pane end

function find_pane(title::AbstractString; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "find_pane") do
        reference = find_pane_reference(title; editor)
        reference === nothing && return nothing
        get_referenced_value(reference; editor)
    end
end

"""
    find_focused_pane(; editor = get_evaluation_editor()) -> ReferencedDocument or nothing

The tab that has the focus, which is the tab where the person works: the deepest
tab on the path of the selection, or the tab that the group shows when the
selection names the group itself, together with its complete reference from the
root of the editor's document. `nothing` when the selection is in no tab and no
group.

Use it to find the tab that the person looks at: to read the data it shows with
[`get_edited_document`](@ref), to say its title, or to open a new tab beside it
with [`open_pane!`](@ref) and its `target`.

# Example

    tab_1 = find_focused_pane()
    data_1 = get_edited_document(tab_1)
    println(print_natural_text(data_1))

See also `find_pane`, `find_selected_part`, `show_layout`.

For the assistant.
"""
function find_focused_pane end

function find_focused_pane(; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "find_focused_pane") do
        root = _get_root_document(editor)
        found = _find_focused_tab(root, get_selection(root))
        found === nothing || return found
        # A window whose root holds no selection yet, before the first click,
        # works in the tab that its tree has the focus on.
        tree_reference = find_pane_tree_reference(; editor)
        tree_reference === nothing && return nothing
        tree = evaluate_reference(root, tree_reference)
        inner = _find_focused_tab(tree, something(get_selection(tree), get_stored_selection(tree), Some(nothing)))
        inner === nothing ? nothing :
            ReferencedDocument(get_document(inner),
                               annotate_reference_types(root, concat_references(tree_reference, get_reference(inner))))
    end
end

# The tab on the path `selection` from `root`: the deepest tab on it, or the tab
# that a group shows when the path ends at the group. `nothing` when the path
# reaches no tab and no group.
function _find_focused_tab(root, selection)
    selection isa Reference || return nothing
    steps = collect(get_reference_steps(strip_reference_types(selection)))
    for count in length(steps):-1:1
        prefix = foldr(ConcreteReference, steps[1:count]; init = EmptyReference())
        node = evaluate_reference(root, prefix, nothing)
        node isa PaneTab && return ReferencedDocument(node, annotate_reference_types(root, prefix))
        if node isa PaneGroup && !isempty(node.tabs)
            index = get_pane_shown_tab_index(node)
            shown = concat_references(prefix, Reference(FieldReferenceStep("tabs"),
                                                        ElementReferenceStep(index)))
            return ReferencedDocument(node.tabs[index], annotate_reference_types(root, shown))
        end
    end
    nothing
end

"""
    is_pane_search_step(parent, child) -> Bool

Whether a search for a pane goes from `parent` into `child`. It goes into a
document that can hold a pane, and into nothing else:

- from a wrapper (a history, a clipboard, a shell), only towards the document it
  wraps, and never into its history, its stored copy or its bars;
- from a pane tab or a widget, only into a pane, a widget, a collection or a
  wrapper, and never into the title of a tab, which holds no pane;
- from any other document, into a document.

So it does not walk the content of a file, or the actions and the types that a
widget holds.
"""
function is_pane_search_step(parent, child)
    child isa Document || return false
    child isa PaneTabTitle && return false
    wrapped = get_wrapped_document(parent)
    if wrapped !== parent
        get_wrapped_document(child) === wrapped || return false
        return child !== wrapped || _can_hold_pane(child)
    end
    parent isa Union{PaneTab,WidgetDocument} && return _can_hold_pane(child)
    true
end

# A screen holds its panes in its windows, as `get_window_tree` reads it.
_can_hold_pane(document) =
    document isa Union{PaneDocument,WidgetDocument,CellVector} ||
    hasproperty(document, :windows) ||
    get_wrapped_document(document) !== document

# ── The duplicate ───────────────────────────────────────────────────────────

"""
    duplicate_pane!(reference::Reference; editor = get_evaluation_editor()) -> ReferencedDocument

Make a second pane like the one `reference` names, and answer the new pane, as a
`ReferencedDocument`.

Use it to duplicate, copy or clone a pane: another plot like this one, a second
runner, or another assistant that knows this conversation. The duplicate is a
pane the person controls on its own. It owns what they can change in it, and it
reads what the original reads.

`reference` can also be a `ReferencedDocument`, such as the tab that
[`find_pane`](@ref) answers.

# Example

    delay_tab_2 = duplicate_pane!(find_pane("Delay"))
    show_pane!(delay_tab_2)

See also `open_pane!`, `show_pane!`, `find_pane_reference`, `show_layout`.

The reference it takes and the reference of the pane it answers are complete:
they start at the root of the editor's document.

**A duplicate is a thing a replace cannot say.** A replace writes a value the
caller made, and a correct duplicate is not a value a caller can make: a copy of
a pane can share an action with the original and act on it. The kind of the
content decides what its duplicate owns.

The duplicate is the next tab of the original's group, behind the tab that the
group shows, and the focus of the person stays where it is. When that
group is the one [`pane_group_to_avoid`](@ref) names, the duplicate goes where
[`open_pane!`](@ref) puts a pane, so the conversation stays in view. A pane
whose content has no duplicate, such as a set of runs that goes on, raises an
`ArgumentError` that says why.

For the assistant.
"""
function duplicate_pane! end

function duplicate_pane!(reference::Reference; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "duplicate_pane!") do
        _refuse_stale(reference)
        change, route, tree, duplicate = _make_duplicate_pane(editor, reference)
        apply_change!(change; editor)
        found = _reference_of_tab(tree, duplicate)
        found === nothing &&
            error("The duplicate was opened and then could not be found again.")
        ReferencedDocument(duplicate, concat_references(route, found))
    end
end

duplicate_pane!(pane::ReferencedDocument; keywords...) = duplicate_pane!(get_reference(pane); keywords...)

function make_change(::typeof(duplicate_pane!), reference::Reference; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "make_change") do
        _refuse_stale(reference)
        first(_make_duplicate_pane(editor, reference))
    end
end

make_change(::typeof(duplicate_pane!), pane::ReferencedDocument; keywords...) =
    make_change(duplicate_pane!, get_reference(pane); keywords...)

"""
    make_duplicate_pane_operation(reference::Reference; editor = get_evaluation_editor()) -> Operation

The operation that opens a duplicate of the pane `reference` names, as
[`duplicate_pane!`](@ref) places it, from the root of the editor's document. It
evaluates nothing.
"""
make_duplicate_pane_operation(reference::Reference; editor = get_evaluation_editor()) =
    run_on_editor_task!(() -> first(_make_duplicate_pane(editor, reference)).operation, editor;
                        description = "make_duplicate_pane_operation")

function _make_duplicate_pane(editor, reference::Reference)
    root = _get_root_document(editor)
    found = _find_pane_tree_route(root, reference)
    found === nothing &&
        throw(ArgumentError("That reference names nothing inside a pane tree."))
    route, tree = found
    group, index = _find_pane_position(tree, evaluate_reference(root, reference, nothing))
    source = group.tabs[index]
    duplicate = try
        _make_pane_tab_duplicate(tree, source)
    catch e
        e isa DocumentCopyException || rethrow()
        throw(ArgumentError("A $(get_document_schema_name(source.content)) pane has no duplicate: " *
                            _format_duplicate_refusal(source.content, e) * "."))
    end
    target = group === pane_group_to_avoid(tree) ? _find_placement_group(tree) : group
    operation = target === group ?
        make_pane_open_tab_operation(tree, group, duplicate; index = index + 1, focus = false) :
        make_pane_open_tab_operation(tree, target, duplicate; focus = false)
    change = _make_rooted_pane_change(editor, route, tree, operation,
                                      "Duplicate the pane " * get_pane_tab_title_string(source))
    change === nothing && error("The window has no group to open the duplicate in.")
    (change, route, tree, duplicate)
end


# ── Moving a pane ───────────────────────────────────────────────────────────

"""
    move_pane!(reference::Reference, target::Reference; side = nothing,
               editor = get_evaluation_editor()) -> String

Move the pane `reference` names to `target`, and answer the window's new layout.

Use it to move a tab to another group, to put it before another tab, or to put
it beside a group in a split of its own.

`reference` and `target` can also be a `ReferencedDocument`, such as the tab that
[`find_pane`](@ref) answers.

# Example

    move_pane!(find_pane_reference("notes.txt"), find_pane_reference("Files"))

See also `show_layout`, `find_pane_reference`, `close_pane!`.

`target` names a group, and the pane goes to its end; or it names a tab, and the
pane goes before that tab. With `side` — `:left`, `:right`, `:above` or `:below`
— the pane goes beside the target's group, in a new split. Both references are
complete, and both name parts of one pane tree. The move is made through the
readers of the editor and evaluated at once, so the person undoes it with one
press. The focus of the person stays on its tab, and each group shows the tab
that it showed; a tab with the focus takes the focus with it.

For the assistant.
"""
function move_pane! end

function move_pane!(reference::Reference, target::Reference; side = nothing,
                    editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "move_pane!") do
        apply_change!(make_change(move_pane!, reference, target; side, editor); editor)
        show_layout(; editor)
    end
end

move_pane!(pane::Union{Reference, ReferencedDocument},
           target::Union{Reference, ReferencedDocument}; keywords...) =
    move_pane!(convert(Reference, pane), convert(Reference, target); keywords...)

function make_change(::typeof(move_pane!), reference::Reference, target::Reference; side = nothing,
                     editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "make_change") do
        _refuse_stale(reference)
        _refuse_stale(target)
        change = _make_move_pane_change(editor, reference, target, side)
        change === nothing && throw(ArgumentError("The window can not move that pane there."))
        change
    end
end

make_change(::typeof(move_pane!), pane::Union{Reference, ReferencedDocument},
            target::Union{Reference, ReferencedDocument}; keywords...) =
    make_change(move_pane!, convert(Reference, pane), convert(Reference, target); keywords...)

"""
    make_move_pane_operation(reference, target; side = nothing,
                             editor = get_evaluation_editor()) -> Operation | Nothing

The operation that moves the pane `reference` names, as [`move_pane!`](@ref)
moves it, from the root of the editor's document. It evaluates nothing.
`nothing` when the window can not make that move.
"""
make_move_pane_operation(reference::Reference, target::Reference; side = nothing,
                         editor = get_evaluation_editor()) =
    run_on_editor_task!(() -> _get_change_operation(_make_move_pane_change(editor, reference, target, side)),
                        editor; description = "make_move_pane_operation")

function _make_move_pane_change(editor, reference::Reference, target::Reference, side)
    root = _get_root_document(editor)
    found = _find_pane_tree_route(root, reference)
    found === nothing &&
        throw(ArgumentError("That reference names nothing inside a pane tree."))
    route, tree = found
    source, source_index = _find_pane_position(tree, evaluate_reference(root, reference, nothing))
    destination = evaluate_reference(root, target, nothing)
    if destination isa PaneTab
        group, index = _find_pane_position(tree, destination)
    elseif destination isa PaneGroup && any(g -> g === destination, get_pane_groups(tree))
        group, index = destination, length(destination.tabs) + 1
    else
        throw(ArgumentError("The target names no group or tab of the pane's tree."))
    end
    operation = if side === nothing
        make_pane_move_tab_operation(tree, source; source_index, target = group, target_index = index,
                                     focus = false)
    else
        side in (:left, :right, :above, :below) ||
            throw(ArgumentError("`side` is :left, :right, :above or :below."))
        make_pane_drop_split_operation(tree, source; source_index, target = group,
                                       orientation = side in (:left, :right) ? :vertical : :horizontal,
                                       side, focus = false)
    end
    _make_rooted_pane_change(editor, route, tree, operation,
                             "Move the pane " * get_pane_tab_title_string(source.tabs[source_index]))
end

# ── The layout ──────────────────────────────────────────────────────────────

"""
    show_layout(; include = is_layout_line, descend = is_pane_search_step,
                editor = get_evaluation_editor()) -> String

What is where in the windows of the editor: a tree of reference steps, one line
for each window, pane tree, split, group and tab, with the type of the node it
reaches and a note on what it is.

Use it to see the layout — which panes are open, where each one sits, what it
holds and which one has the focus — and to read the path of a part before you
change it.

# Example

    show_layout()

```
(root)                                  ::GestureTrackingState  # the editor's document
  .content                              ::ScreenDocument
    .windows[1]                         ::WindowDocument        # title "ProjecturEd"
      .content.content.content.content  ::PaneTree              # inside ClipboardSlice › WidgetShell › UndoBuffer
        .root                           ::PaneSplit             # side by side: 20% | 80%
          .elements[1]                  ::PaneGroup             # 1 tab
            .tabs[1]                    ::PaneTab               # title "Files", shows Workspace (focused)
          .elements[2]                  ::PaneGroup             # 1 tab
            .tabs[1]                    ::PaneTab               # title "a.json", shows JsonFile
```

See also `find_pane_reference`, `focus_pane!`, `close_pane!`, `move_pane!`,
`replace_referenced_value!`.

**A line is the steps from its parent line.** The path of a part is the steps of
the lines on its branch, joined in order. Write it as
`@reference(editor.document, content.windows[1].content.content.content.content.root.elements[2].tabs[1])`:
the first argument is the root, and the path starts after it. To name a pane
there is a shorter way: [`find_pane_reference`](@ref) answers the reference of
a pane by its title.

The type is the type of the node the line reaches. The note says the node's
title after `title`, quoted as `find_pane` takes it (`get_document_title`), what
it shows after `shows` (`describe_document`), and which tab has the focus. A line
whose steps go through wrappers, such as a history, names them.

`include(node)` says which nodes get a line, and `descend(parent, child)` where
the walk goes. The defaults show the windows, the pane trees, the splits, the
groups and the tabs, and a pane tree inside a tab below that tab.

It answers a `String` with one line per node. The code tool shows a string with
line breaks as its lines.

For the assistant.
"""
function show_layout end

function show_layout(; include = is_layout_line, descend = is_pane_search_step,
                     editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "show_layout") do
        root = _get_root_document(editor)
        paths = search_references(root, node -> node === root || include(node);
                                  walk = DocumentWalk(; descend), limit = nothing)
        focused = _find_focused_pane_tab(root)
        lines = Tuple{String,String,String}[]
        printed = Tuple{Vector{Any},Int}[]           # the steps of each line, and its depth
        for path in paths
            steps = collect(get_reference_steps(strip_reference_types(path)))
            node = evaluate_reference(root, path, nothing)
            node === nothing && continue
            parent = findlast(entry -> _is_proper_prefix(entry[1], steps), printed)
            from, depth = parent === nothing ? (0, 0) : (length(printed[parent][1]), printed[parent][2] + 1)
            push!(printed, (steps, depth))
            text = isempty(steps) ? "(root)" :
                   repr(foldr(ConcreteReference, steps[(from + 1):end]; init = EmptyReference()))
            push!(lines, ("  " ^ depth * text, "::" * String(nameof(typeof(node))),
                          _format_layout_note(root, node, steps, from, focused)))
        end
        width = maximum(line -> length(line[1]), lines; init = 0)
        kind = maximum(line -> length(line[2]), lines; init = 0)
        join((rpad(step, width + 2) * rpad(type, kind + 2) *
               (isempty(note) ? "" : "# " * note) for (step, type, note) in lines), "\n") * "\n"
    end
end

"""
    is_layout_line(node) -> Bool

Whether [`show_layout`](@ref) gives `node` a line by default: a document that is
not a collection, not a widget and not a wrapper — so the screen, a window, a
pane tree, a split, a group and a tab.
"""
is_layout_line(node) =
    node isa Document && !(node isa CellVector) && !(node isa WidgetDocument) &&
    get_wrapped_document(node) === node

_is_proper_prefix(prefix, steps) =
    length(prefix) < length(steps) && all(i -> prefix[i] == steps[i], eachindex(prefix))

# The tab that has the focus: the deepest tab on the path of the root's selection.
function _find_focused_pane_tab(root)
    selection = get_selection(root)
    selection === nothing && return nothing
    steps = collect(get_reference_steps(strip_reference_types(selection)))
    focused = nothing
    for n in eachindex(steps)
        node = evaluate_reference(root, foldr(ConcreteReference, steps[1:n]; init = EmptyReference()), nothing)
        node isa PaneTab && (focused = node)
    end
    focused
end

# The note of a line: the root says what it is; any other node says its title,
# quoted after `title` so that a reader does not take the rest of the note for
# a part of it, what it shows when that says more than its type, the wrappers its
# steps go through, and whether it is the tab with the focus. A node with no
# title, such as a group or a split, says only what it is.
function _format_layout_note(root, node, steps, from, focused)
    node === root && return "the editor's document"
    name = get_document_title(node)
    what = describe_document(node)::String
    what == String(nameof(typeof(node))) && (what = "")
    has_title = !(name === nothing || isempty(String(name)))
    note = has_title && !isempty(what) ? "title " * repr(String(name)) * ", shows " * what :
           has_title                   ? "title " * repr(String(name)) : what
    wrappers = String[]
    for n in (from + 1):(length(steps) - 1)
        passed = evaluate_reference(root, foldr(ConcreteReference, steps[1:n]; init = EmptyReference()), nothing)
        (passed isa Document && get_wrapped_document(passed) !== passed) &&
            push!(wrappers, String(nameof(typeof(passed))))
    end
    isempty(wrappers) || (note = strip(note * " inside " * join(wrappers, " › ")))
    node === focused && (note = strip(note * " (focused)"))
    String(note)
end

# What a tab, a group and a split are, for the note of a line.
get_document_title(tab::PaneTab) = get_pane_tab_title_string(tab)
describe_document(tab::PaneTab) = describe_document(tab.content)
describe_document(group::PaneGroup) =
    length(group.tabs) == 1 ? "1 tab" : string(length(group.tabs), " tabs")
describe_document(split::PaneSplit) =
    (split.orientation === :vertical ? "side by side: " : "stacked: ") *
    join((string(round(Int, 100 * weight), "%") for weight in get_pane_normalized_weights(get_pane_weights(split))), " | ")

# ── Saying a path back ──────────────────────────────────────────────────────

_path_text(path::Reference) = _path_text(get_reference_steps(path))
_path_text(steps::AbstractVector) =
    isempty(steps) ? "the whole tree" : rstrip(join(map(_step_text, steps), ""), '.')

_step_text(step::FieldReferenceStep) = "." * step.name
_step_text(step::RangeReferenceStep) =
    step.stop == step.start + 1 ? "[" * string(step.stop) * "]" :
    "[" * string(step.start + 1) * ", " * string(step.stop) * "]"
_step_text(step) = "." * string(step)

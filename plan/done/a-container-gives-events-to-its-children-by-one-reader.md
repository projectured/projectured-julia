# A container gives events to its children by one reader

Status: DONE. Approved by the owner on 2026-11-28 ("Yes"), landed on main `c093e4848` and pushed
with the approval of the owner on 2026-11-28.

Theme T3 of the review of the architecture
([architecture-review/README.md](architecture-review/README.md), findings WS-1 in
[widget-set.md](architecture-review/widget-set.md) and LS-2 in
[layout-style.md](architecture-review/layout-style.md)).

## 1. The goal

Every container that draws children gives an event to a child by one rule, in one reader. A
widget works the same in each container. A container keeps only what is its own: its own parts,
such as a divider or a tab strip, and the rules that read the answer of its child.

## 2. The decision of the owner, 2026-11-28

The question: "Do all widget containers use the one reader of the layouts, with each event that a
container keeps written as a rule of that container?" The owner: "Yes".

The rule of the reader is the rule that the layouts follow today
([LayoutToGraphics.jl:490](../../source/platform/layout/LayoutToGraphics.jl#L490)):

- a change with a route goes to the child that the route names;
- a pointer gesture goes to the child that drew at its point, in the frame of that child;
- a move also goes to the child that the pointer leaves;
- a key, a gesture with no point and an operation go to the child that the selection of the
  container names, and to no child when the selection is not inside the container;
- Tab goes to the selected child first; when the child declines it, the selection moves to the
  next child that takes the focus.

By O4 of `plan/done/a-reader-is-split-by-its-jobs.md`, the child answers first, and then the rules
of the container read its answer. A rule replaces the answer only when its condition holds for the
answer; an unconditional rule takes the event and the child is not asked.

## 3. Today

An inventory of 2026-11-28 on main `bbe7a71ca`:

- **The layouts are joined already.** The row, the column, the grid, the flow, the stack and the
  constraint layout read their children with `_read_layout_children`
  ([LayoutToGraphics.jl:505](../../source/platform/layout/LayoutToGraphics.jl#L505)). The anchored
  layout and the scroll layout use its helpers with code of their own.
- **The layouts that differ:** the two list layouts (`LayoutList.jl:332`, `GridList.jl:438`) give
  no move to the child that the pointer leaves and have no Tab walk. The scroll layout has no Tab
  walk.
- **The widget containers each decide alone:**

  | Container | What does not reach its content today |
  | --- | --- |
  | tooltip, title pane | a click, a press, a release, a key |
  | menu | a press and a release |
  | menu item | everything but a dwell and the wheel, which go to its label |
  | toolbar | a key |
  | dialog | a key, the wheel, a press, a release, a right click |
  | fact group | a key and every change with no point |
  | transform pane | the wheel |
  | card | a key, when the card has no selection |
  | shell | nothing, but a key goes to each band in turn, the first band first |

- **The hit test differs:** the composite, the split pane, the shell, the menu, the toolbar and
  the dialog take the topmost child that drew at the point; the card takes the first child for a
  move and the topmost child for a click.
- **No Tab walk** in the shell, the card, the tabbed pane, the scroll pane, the transform pane, the
  accordion, the menu, the toolbar and the dialog.
- **Copies:** `_route_composite_event` and `_route_split_event` are the same function, and so are
  `_read_composite_move` and `_read_split_slot_move`, and `_selected_composite_slot` and
  `_selected_split_slot`. 24 places build a copy of an event for the frame of a child kind by kind
  (11 moves, 9 clicks, 2 presses, 2 releases), where `map_event_position` moves any pointer event.

The table and the tree read their children by a grid protocol of their own, and are not in this
plan (§6).

## 4. The design

Each item is a proposed decision. The approval of the plan approves them.

- **D1. One reader in the layout slice:** `read_placed_children(projection, recursion, change,
  iomap, children)`, in place of `_read_layout_children`. `children` describes the children of the
  container:
  - `entries`, the `(x, y, child_iomap)` triples, with the coordinates as cells or as numbers;
  - `get_steps(slot)`, the steps from the input of the container to the child at `slot`;
  - `find_slot(path)`, the slot that a path in the input of the container names, for the
    selection and the mouse target;
  - `order`, the order of the hit test: `:first`, the first child in order that drew at the point
    inside its own box, or `:topmost`, the last child first;
  - `walk`, the documents among which Tab moves, or `nothing` for a container whose children take
    no Tab walk of their own.

  The widget slice may depend on the layout slice, so each widget container calls it.
- **D2. The Tab walk is a rule of the reader.** A container that calls the reader gets the Tab walk
  of the layouts: the selected child first, then the next child that takes the focus. A list walks
  only the children that it built.
- **D3. Each event that a container keeps is a rule of the container**, which reads the answer of
  the child:

  | Container | Its rule |
  | --- | --- |
  | dialog | Escape closes it when the content does not answer Escape; a click outside its card closes it; a click on one of its buttons adds the close to the answer |
  | transform pane | the wheel zooms when the content does not answer the wheel, as a scroll pane lets a nested pane scroll first |
  | split pane | the drag of a divider; a press that hits no child goes to each child in turn, for the divider of a nested pane |
  | card | the chevron folds it; a plain left click that nothing in it answers ends at the card |
  | shell | a shortcut of its menu bar or toolbar wins over the answer of the child |
  | menu | the keys of its highlight |
  | tabbed pane | its strip, read before its open page, because the strip is no child |
  | scroll pane | its bars, read before its content, because the bars are no child |
  | accordion | the header of a section, because a header is no child |

  Every other kept event goes. So a click, a press and a key reach the content of a tooltip and of
  a title pane, which makes their text selectable as a widget text is; a press reaches the item of
  a menu, and the menu item still gives no caret, as its own rule; and a key reaches the selected
  part of a dialog, a toolbar and a fact group.
- **D4. The shell gives a key to its selected band**, by the rule. When the selection is in no
  band, the key goes to the content. Today the key goes to each band in turn, but the menu bar and
  the toolbar answer no key (a horizontal menu reads no key, `_read_menu_key`), so the content gets
  it in practice, and nothing changes.
- **D5. One hit test for a container:** the card takes the topmost child for a move and for a
  click.
- **D6. One copy of an event for a frame:** each copy goes through `map_event_position`, and the
  24 hand-made copies go.
- **D7. The composite and the split pane share the reader**, and their copies go.
- **D8. The panes with one child in a frame** (the scroll pane, the transform pane, the tabbed
  pane, the accordion) keep `read_child_in_frame`, because they have one child and no hit test.
  They pass every kind of event by the rule, and their own parts are rules (D3). The tabbed pane
  gives a press, a release and a move to its open page with no hit test, so a drag that started on
  the page keeps moving; that stays and gets its reason in the docstring.

## 5. The steps

Each step is one commit on the branch, in a worktree of `workspace/bin/julia-worktree`. The test of
each step is the layout and the widget parts of `test_platform` that it reaches, and a new test of
the gestures that start to reach a child.

- [x] **Step 1. The reader in the layout slice** (D1, D2). `read_placed_children` takes the place
  of `_read_layout_children`. The layouts, the anchored layout, the scroll layout and the two list
  layouts call it. The list layouts get the leave of a move and the Tab walk; the scroll layout
  gets the Tab walk.
- [x] **Step 2. The composite and the split pane** (D7). They call the reader, and their copies
  go.
- [x] **Step 3. The containers that passed a part of the events** (D3, D4, D5): the tooltip, the
  title pane, the menu, the toolbar, the dialog, the fact group, the card, the context menu and the
  shell.
- [x] **Step 4. The panes with one child** (D8): every kind of event, and their rules.
- [x] **Step 5. The copies of events** (D6), and the helpers that no reader uses any more.
- [x] **Step 6. The guides**: `layout.md` and `widget.md` state the one rule and each rule of a
  container. Then the run before the land, the land with the approval of the owner, and the record
  of the compile lists of the packages that the land changes.
  - [x] The second run before the land, 2026-11-28, on `6ac812d75` over main `435fd3f1e`, with no
    network: 786 parts, all done; 3,522,160 pass, 0 fail, 0 error, 3823 broken, the count of the
    record of main. The branch adds and removes no marker. `test_window_frame_guards` went over
    8 GiB in a worker that had run other parts, ran again in a new worker, and passed at 7.37 GB
    (main: 7.35 GB).
  - [x] The fast parts of omnet-julia against the branch, on its main `4ba5785e6`, with no
    network: 265 parts, all done; 42,898 pass, 0 fail, 0 error, 266 broken. The same check for
    the stream page on the same commit gave 42,897 pass and 265 broken: one more check passes and
    one more marked check runs. The run stored its record over the record of that commit, so the
    part can not be named; no marker of omnet-julia changed.
  - [x] Main moved by 9 commits after the run, one of them in `WidgetToGraphics.jl` (two icons).
    After the rebase, the assistant test of that commit and the new parts pass: 5 parts, 943 pass,
    0 fail, 0 error.
  - [x] The land, with the approval of the owner: main moved by fast-forward to `c093e4848`.
  - [x] The compile lists: `tool/record-test-calls.jl --changed d26aaf4cb --list` names no test
    package, so no list records again.

## 6. Not in this plan

- The table and the tree: they read their children by a grid protocol, with their own keys, their
  own wheel and a move that names a part. A later plan can join them.
- The questions that the Tab plan defers (`tab-and-the-arrows-reach-every-part-that-takes-the-keyboard.md`,
  §4): which parts are stops, and the move in the plane. This plan gives each container the walk
  of N7 of that plan, and no more.
- The keys outside the gesture tables: theme T4.

## 7. What the work found

**Steps 2 to 5 are one commit**: they change the same file, `WidgetToGraphics.jl`, and I tested
them together. The fast parts of `test_platform` that reach the changed lines (95 parts) gave
7640 pass, 0 fail, 2 error, 7 broken; the two errors were in the new tests of the list, which used
a helper before its definition and drew no list before a Tab, and both pass now.

**The shape of the reader (D1).** A list layout finds a child by a walk from its head, and its
index can be below 1; a grid list names a cell by a row and a column. So `PlacedChildren` holds
functions, not a vector of entries, and a slot is any value that `isless` orders:
`find_at(x, y)`, `find_entry(slot)`, `get_steps(slot)`, `find_slot(path)` and `slots`. The hit
tests `find_first_child_at` (the first child, inside its box) and `find_topmost_child_at` (the
last child first, also past its box) serve the layouts and the widgets; `_find_child_point` takes
the coordinates of an entry as cells or as numbers. The Tab rule is `read_placed_tab`, which a
container calls from its `read_gesture` of a `KeyPress`.

**The widget containers do not annotate** the paths of their answers (`annotate = false`), as
they did not before; the layouts do, as before.

**A widget container finds the slot that a path names** by the values that the path reaches
(`_find_target_entry`, at most three steps), as its move found the child that the pointer leaves.
The composite and the split pane name a slot by `elements[i]`, as before.

**Rules that stay before the reader**, each a rule of its container:
- the composite and the split pane: a pointer gesture off the container answers nothing, and a
  press over no child goes to each child in turn;
- the split pane: the drag of a divider, and the divider under the pointer, which joins the move;
- the card: a drag in its own texts; a move on no slot names the caret in its texts; a key and an
  operation go to no child while nothing projects onto the card (`selection === nothing`), and to
  the content while its selection names no slot;
- the fact group: a drag in its texts, and the caret of a move;
- the dialog and the fact group: a pointer gesture off the widget answers nothing;
- the shell: a key and an operation go to the content when the selection is in no band;
- **the menu gives no press and no release to its items.** A menu item takes the focus, and a
  press that a focusable child does not answer moves the focus to it (`read_child_event`). So a
  press passed to an item would move the focus into the menu, and `widget.md` says: "`WidgetMenu`
  gives no down to its items, so a menu item leaves the focus in the content". D3 was wrong to say
  that a press reaches the item of a menu; the press stays a rule of the menu.

**The dialog** gives a point in its card that is on no button to its content, as before, and its
rule adds the close of the window to the answer of a button.

**No change:** the context menu already gives every kind of event to its one child; the scroll
pane, the tabbed pane and the accordion already pass every kind of event, and their own parts are
read as before. The panes with one child get no Tab walk: a walk among one child only declines,
and the start into the first focusable part with no selection would walk the pages that a tabbed
pane does not show, a question that the Tab plan defers (§4 of that plan).

**The copies of events (D6)** go in the containers of this plan: the moves of the single child,
of the tabbed pane, of the transform pane and of the drawn children of a chart, the click of a
text field, and the accordion's `_translate_pointer_event`. The table keeps `_wt_translate_event`,
which also chooses which kinds pass to a cell: that is the grid protocol of the table (§6).

**The first run of all parts** (2026-11-28, before the review fixes): 786 parts, 3,522,134 pass,
2 fail, 2 error, 3823 broken. Two causes:
- **The workflow lost its Tab.** The row of an outline is a `WidgetCard` whose gesture table binds
  Tab to the indent of the node. The new Tab rule of the card answered before the table of the
  card. So `read_placed_tab` now asks the gesture table of the container first, and walks only
  when the table declines Tab: a part that takes Tab keeps it (N4 of the Tab plan). The layouts
  and the composite walked before their table on main; no table of theirs binds Tab.
- **An Alt+double click on a button of a dialog selected nothing.** The rule of the dialog joined
  the close of the window to every answer of a button, also to the selection of an Alt gesture.
  The compound answer is no `ReplaceSelectionOperation`, so the conversion of the press to a whole
  selection, after the rules of the level, made it empty. By D10, Alt means "select, do not act":
  an answer that only moves the selection closes nothing now.

**The review of the diff** (a code reviewer, 2026-11-28) found 10 points, and each held:
1. A key that a button of a dialog takes ran the action and left the dialog open: the rule joined
   the close only to a click. It joins it to a key on the selected button too.
2. Tab in a list selected as a whole walked the whole list, which can be endless: with no child
   selected, the walk took `get_first_focusable_path` of the whole document. With no child
   selected, the walk now goes through the drawn children (`get_slots()`) in their order.
3. Tab in a dialog went from the buttons to the content, against the order in which the dialog
   draws them. The slot 1 of a dialog is its content now, and the buttons follow.
4. Tab in a folded card went into its hidden content, by the same walk as point 2; the same fix
   holds, because a folded card draws no content.
5. A point anywhere in the card of a dialog reached the content, also for a move and a dwell.
   The content now gets a point where it drew something, and the dialog keeps its rule that a left
   click in the card that reaches no child goes to the content, as before.
6. The Tab walk of a composite used the index of a drawn child as the index of its element. The
   composite draws only widgets, layouts and constraints (`_is_composite_drawn`, which its printer
   uses too), and its slot `i` is its `i`-th drawn element.
7. The lists sorted their built children at each event. `get_slots` is a function now, which only
   the walk of Tab calls.
8. `slots = nothing` had no caller, and `find_first_child_at` no caller outside the layout slice:
   the default and the export go.
9. `widget.md` and a comment named `get_next_focusable_index`, which no container calls now.
10. Names: `_get_toolbar_children` is `_get_element_children` (the toolbar and the menu), the shell
    reads its selection plainly, and `_find_entry_slot` gives `nothing` for no slot.

New tests: a key on the selected button of a dialog closes the window; Tab goes from the content
of a dialog to its first button; Tab in a list of ten million children selected as a whole answers
at once; Tab in a composite moves past an element that it does not draw.

**Helpers that go:** `_read_layout_children`, `_read_layout_move`, `_read_layout_entry`,
`_find_layout_slot_at`, `_route_to_children`, `_route_to_children_reverse`, `_route_move`,
`_route_move_reverse`, `_selected_layout_slot`, `_get_target_layout_slot`, `_reroot_into_child`,
`_reroot_into_anchored_child`, `_reroot_into_scroll_part`, `_read_layout_key`,
`_advance_layout_tab`, `_find_selected_layout_list_index`, `_find_grid_list_cell`,
`_route_composite_event`, `_read_composite_move`, `_reroot_composite`, `_selected_composite_slot`,
`_advance_composite_tab`, `_route_split_event`, `_read_split_slot_move`, `_selected_split_slot`,
`_advance_split_tab`, `_read_children_move`, `_read_card_move`, `_card_reroot`, `_find_child_hit`,
`_translate_pointer_event`, `_get_dialog_slot_steps` and `_get_dialog_entries`. `_read_widget_child_at` stays for the menu item.

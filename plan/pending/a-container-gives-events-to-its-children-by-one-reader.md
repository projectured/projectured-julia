# A container gives events to its children by one reader

Status: PROPOSED, waits for the approval of the owner.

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

- [ ] **Step 1. The reader in the layout slice** (D1, D2). `read_placed_children` takes the place
  of `_read_layout_children`. The layouts, the anchored layout, the scroll layout and the two list
  layouts call it. The list layouts get the leave of a move and the Tab walk; the scroll layout
  gets the Tab walk.
- [ ] **Step 2. The composite and the split pane** (D7). They call the reader, and their copies
  go.
- [ ] **Step 3. The containers that passed a part of the events** (D3, D4, D5): the tooltip, the
  title pane, the menu, the toolbar, the dialog, the fact group, the card, the context menu and the
  shell.
- [ ] **Step 4. The panes with one child** (D8): every kind of event, and their rules.
- [ ] **Step 5. The copies of events** (D6), and the helpers that no reader uses any more.
- [ ] **Step 6. The guides**: `layout.md` and `widget.md` state the one rule and each rule of a
  container. Then the run before the land, the land with the approval of the owner, and the record
  of the compile lists of the packages that the land changes.

## 6. Not in this plan

- The table and the tree: they read their children by a grid protocol, with their own keys, their
  own wheel and a move that names a part. A later plan can join them.
- The questions that the Tab plan defers (`tab-and-the-arrows-reach-every-part-that-takes-the-keyboard.md`,
  §4): which parts are stops, and the move in the plane. This plan gives each container the walk
  of N7 of that plan, and no more.
- The keys outside the gesture tables: theme T4.

## 7. What the work found

(Empty until the work starts.)

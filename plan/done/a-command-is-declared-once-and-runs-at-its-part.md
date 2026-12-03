# A command is declared once and runs at its part

Status: IN PROGRESS. The owner approved the plan on 2026-11-29 ("yes, implement plan 1"). The work is
on the branch `commands`, in the worktree `projectured-julia-commands`.

Theme T4 of the review of the architecture
([architecture-review/README.md](architecture-review/README.md)), plan 1 of 3. Findings II-1 and
DD-6, and the part of II-2 and WS-2 that the menus need, in
[input-interaction.md](architecture-review/input-interaction.md),
[widget-set.md](architecture-review/widget-set.md) and
[diagram-data-domains.md](architecture-review/diagram-data-domains.md).

## 1. The goal

A person asks for a command: by a key, by a menu, by a button, by the command palette, or through
the assistant. The command is declared once, with its text and its keys, and the part that the
person means does it. A menu names its command by a durable identity, never by a text, and an
item that the part can not do now is grey.

## 2. The decisions of the owner, 2026-11-29

The design came from questions, one at a time, on the example of §3.

1. Each command gets the part that it acts on, so that the key, the menu and the assistant run the
   same command ("yes").
2. `collect_part_commands` goes. A document gives commands to its parts only through its table.
   This reverses the decision of 2026-10-21 ("agreed").
3. Each command of the menu bar and the toolbar of the window becomes a command with an
   operation, in place of a callback that takes the editor ("yes").
4. A menu item can give its own short label. With no label, it shows the text of the command
   ("yes"). The owner then rejected the lookup of a command by its text: "finding an operation by
   its text is weird, it could be renamed only at one place. The menu should be built by identity
   that is unique and durable."
5. The route of an `Intent` carries the request to the part: "the route generally overrides where
   an intent goes down for read". A part that the route passes reads the rest of the route as its
   place. The "no" of the owner to an earlier proposal was about the lookup by text only.
6. The route carries the identity of the command, not its key ("the identity").
7. The identity is a type: "Is this new type the command type like ClosePaneTabCommand?" A key
   belongs to a command, and a command belongs to a kind of part: "Of course a key can mean
   different commands in different parts, a key just belongs to a command. The user would see all
   the commands as they belong to parts with their bindings and could override the bindings."
8. The line between a command and a gesture binding: a command is what a person can ask for
   without the gesture. A binding that needs data from the hand, such as a typed character, a
   point or a drag, stays a gesture binding with its own operation ("yes, that's the line"). "It's
   not necessary to force Command where it doesn't fit."
9. The form of the tables: the `@gestures` table of today, with the command between the gesture
   and the text ("yes, looks good otherwise"). The owner asked for macros that remove the
   boilerplate when commands are methods.
10. The key settings of a person are a separate plan: "we can defer that but being prepared to
    some degree is good".
11. The File menu opens as a menu of the selected part of its window, through the context menu
    window, as a context menu is a menu of the part under the pointer ("A, the selected part").
12. A menu makes one walk when it opens. Each item keeps the operation and the keys of its
    command, and an item with no operation is grey ("A, one walk when it opens").
13. One command can belong to several kinds of part, with one method for each kind ("yes, A, one
    command with a method per part"). The nearest part on the path answers.
14. The split: plan 1 is this plan. Plan 2 takes the keys that 48 readers give a meaning in code,
    one slice at a time. A later plan takes the key settings of a person ("write plan 1").
15. On 2026-12-01, after main took the three commits of TÖRÖK Attila for the menus of the bar
    (§7, Step 7): "keep the intended behavior from Attila's commits and rework what is needed". The
    menus of the bar stay in the context menu window (11), and the keys, the arrows, the move of
    the pointer and the click on the open name work there as on main.

## 3. Today

The example, on main `1bb9fa0ab`. A window shows a pane tree with two groups. Group 1 holds the
tabs `people.json` and `notes.md`, and the caret is in `people.json`. The command "close a tab" has
four ways in, each with its own code:

1. **Ctrl+W.** The row `KeyDown(:w; ctrl) => "Close the focused tab" => _close_tab(doc)` of the
   pane tree answers. Its helper reads the focus, which the tree finds from its selection
   (`get_pane_focus`, [PaneSurgery.jl:174](../../source/platform/pane/PaneSurgery.jl#L174)). Then
   the shell replaces that answer with `InvokeActionOperation` of its own "Close tab"
   ([WidgetToGraphics.jl:4711](../../source/platform/widget/WidgetToGraphics.jl#L4711)), whose
   callback `_close_tab!(editor)` finds the tree again and makes the same operation.
2. **File → Close tab.** The submenu opens with `OpenPopupOperation`, as a window of its own that
   keeps no owner. Its item runs the same callback. The menu is made once, so the item is never
   grey.
3. **A right click on `notes.md`, then Close.** A right click does not move the selection, so the
   row would close `people.json`. The tab menu makes its own operation for tab 2, and it finds the
   key Ctrl+W by the text "Close the focused tab" (`find_bound_keys`,
   [PaneTabMenu.jl:84](../../source/platform/pane/PaneTabMenu.jl#L84)).
4. **The assistant closes `notes.md`.** `describe_commands(notes)` lists no command for it, so the
   assistant uses its own verb `close_pane!`.

The rest of the inventory (Sonnet, checked by samples):

- **The copies of commands.** The tab menu repeats 6 rows of the pane tree, and the row menu of the
  Explorer repeats 5 rows of the Explorer (`_collect_row_commands`,
  [ExplorerRowMenu.jl:40](../../source/platform/explorer/ExplorerRowMenu.jl#L40)). The menu and
  the buttons of a chart repeat its zoom keys, which are code in a reader (`_key_intent`,
  [ChartPlotToGraphics.jl:2853](../../source/domain/chart/ChartPlotToGraphics.jl#L2853)).
  `find_bound_keys` looks up a row by its text at 9 places: the Explorer, the navigator, the pane
  tab menu, the filter row of a data frame and the pivot table.
- **The commands of the window.** `make_window_command` makes 15 items and
  `make_window_tool_command` about 14 buttons, each with a callback that takes the editor
  ([WindowChrome.jl](../../source/platform/shell/WindowChrome.jl)). Five of them repeat a row:
  Ctrl+T, Ctrl+W, the two splits and Ctrl+,. Ctrl+O, Ctrl+P and Ctrl+Q have no row.
- **The commands of the assistant.** `_collect_part_commands`
  ([PartCommands.jl](../../source/platform/gesturehelp/PartCommands.jl)) walks the documents from
  the root to the part, reads the table of the part and `collect_part_commands` of each document
  above it, and finds a command by its text. It runs a row as `binding.operation(document, nothing,
  nothing)`, so a row acts at the stored selection of that document, not at the part that the
  assistant names.
- **The route.** A gesture can carry a route to one part. The containers pass it down by the
  route, and where the route ends inside a document, the documents that the walk passed read the
  gesture with their own tables, the deepest first (`read_routed_child` and `_read_outward`,
  [ProjectionDefaults.jl:313](../../source/kernel/projection/ProjectionDefaults.jl#L313)). No
  table gets the rest of the route. The reader of the pane tree
  ([PaneToWidget.jl:796](../../source/platform/pane/PaneToWidget.jl#L796)) passes no route on to
  a tab.
- **The context menu window** keeps `source`, the path to the part that its menu belongs to, and
  sends the edit of an item down that path (`_lift_menu_part_edit`,
  [ContextMenuWindow.jl:206](../../source/platform/widget/ContextMenuWindow.jl#L206)).
- **The tables.** 57 `@gestures` tables hold 275 rows. 173 rows read the selection, in 31 tables.

## 4. The design

Each item is a proposed decision. The approval of the plan approves them.

- **D1. The command in the binding layer of the kernel.** `abstract type Command end`. A command
  is a value, and its type is its identity. Its functions:
  - `describe_command(command) -> String`: the text for a person.
  - `get_command_domain(command) -> String`: the heading of a listing.
  - `make_command_operation(command, document, place) -> Operation | Nothing`: what a kind of
    document does for the command at `place`, a reference from the document. The default answers
    `nothing`, so a document with no method declines.
  - `make_command_operation(command, projection, iomap, place)`: the same for a stage.
  - `@command ZoomInCommand "Zoom in"` declares a command that several kinds of part share, and
    `@command MoveFocusToGroupCommand(direction::Symbol) "…"` one with fields.
  - A command type is `<Verb><Noun>Command`. `naming-rules.md` gets this family.
- **D2. A command binding.** `GestureBinding` gets a field `command`. For a gesture binding with its
  own operation, the field is `nothing`. A command binding makes the command from the gesture,
  which fills its fields from the variables of the pattern, and fires `make_command_operation`
  with the place. The operation closure of a gesture binding keeps its three arguments, so the 51
  bindings that are built by hand outside `@gestures` do not change in this plan.
- **D3. The tables** (decisions 9 and 13):

  ```julia
  @gestures PaneTree begin
      KeyDown(:w; ctrl) => ClosePaneTabCommand => "Close the tab" =>
          make_pane_close_tab_operation(doc, place)
      (KeyDown(:y; ctrl), KeyDown(:z; ctrl, shift)) => RedoChangeCommand => "Redo …" => …   # two keys
      nothing => ClosePaneOtherTabsCommand => "Close the other tabs" => …                    # no key
      when(KeyDown(k; ctrl, alt), k in (:left, :right, :up, :down)) =>
          MoveFocusToGroupCommand(direction::Symbol = k) => "Move the focus to the group in that direction" =>
          make_pane_move_focus_operation(doc, place, command.direction)
      KeyDown(:equals; ctrl) => ZoomInCommand => …          # a shared command: no text here
      MouseClick(:left, x, y) => "Put the caret here" => …  # no command: a gesture binding
  end
  ```

  - An entry with a text declares its command: the macro writes the type, `describe_command`,
    `get_command_domain`, which is the name of the type of the table, the method of
    `make_command_operation` and the binding.
  - An entry with no text names a command that `@command` declared: the macro writes the method
    and the binding.
  - The body sees `doc`, `place` and `command`. For a projection type, the body sees `p` and
    `iomap` too, and the macro writes the method of a stage and `get_projection_gesture_bindings`.
  - `override(...)` stays on the binding, because it says which level takes a key. A command that
    a route carries meets no inner answer.
  - A `when(...)` of a whole block becomes a condition of each command of the block, read with the
    place.
- **D4. The place** (decision 5):
  - A key goes along the selection, so its place is the selection of the document whose table
    answers, as `read_bound_gesture` reads it today.
  - A gesture with a route: `_read_outward` gives each document that the walk passed the steps
    below it as its place. This is the one change of the walk.
  - A command is a payload of the readers beside `Event`, `Gesture` and `CollectIntents`
    ([ProjectionDefaults.jl:238](../../source/kernel/projection/ProjectionDefaults.jl#L238)).
    `read_gesture(document, command)` calls `make_command_operation`, so the method table is the
    table of a command. The nearest part on the path that has a method answers.
  - `read_rooted_command(editor, place, command) -> Operation | Nothing` routes a command from the
    root of the editor, as `read_rooted_operation` routes an operation. With `place = nothing`, the
    command goes along the selection.
- **D5. The listing.** `Intent` and `GestureRow` carry the command. `CollectIntents` lists each
  command once, with all its keys. F1 and the command palette work as today, and the palette runs
  the operation of the entry that the person chooses. `collect_command_keys(type, command)` gives
  the patterns that start a command in a kind of part. A button that shows its key uses it.
- **D6. The menus** (decisions 11 and 12):
  - `WidgetMenuItem(label; command)` gets the field `command`. With no label, the item shows
    `describe_command(command)`.
  - When the context menu window opens a menu that holds items with commands, it sends
    `CollectIntents` down `source` once. Each item takes the entry of its command by identity,
    the nearest first: the operation, rooted at the state, and the keys. An item with no entry is
    grey. The choice of an item answers the kept operation.
  - A menu of the menu bar opens its submenu through the context menu window, at the place under
    its item, with the selection of the window as `source`.
  - The tab menu has the tab under the pointer as its `source`, and the row menu of the Explorer
    has the row.
- **D7. The buttons.**
  - A button of the window toolbar holds a command. A press answers `RunCommandOperation(command)`.
    Its evaluation routes the command at the selection with `read_rooted_command` and posts the
    answer.
  - A button that a part draws over itself, such as the zoom buttons of a chart, calls the method
    of its part and shows the keys from `collect_command_keys`.
- **D8. The commands of the window and their parts:**

  | Command | Kind of part | Operation |
  | --- | --- | --- |
  | open a tab, close the tab, the splits, the other commands of the tab menu | `PaneTree` | the pane surgery of today, at the place |
  | open a file (Ctrl+O), go to a file (Ctrl+P) | `PaneTree` | `OpenFileDialogOperation()`, `OpenFileSearchOperation()`. The evaluation does what the callback does now, such as the read of the folders of the Explorer |
  | reach a tool (the toolbar, Documents, Projections, About) | `PaneTree` | `ReachPaneToolCommand(type, make)`: the focus of the tab that holds a `type`, else `OpenPaneToolOperation(make)`, whose evaluation calls `make(editor)` |
  | quit (Ctrl+Q) | `ScreenDocument` | `QuitEditorOperation()` |
  | show the appearance (Ctrl+,) | `AppearanceDocument` | an operation whose evaluation shows the document. Today the row holds a callback |
  | open the gesture help, open the command palette | the two decorators | read in their own readers, as F1 and Ctrl+Shift+P are |

- **D9. The assistant** (decision 2). `describe_commands(part)` sends `CollectIntents` with a route
  to the part, and lists each command with the name of its type and its keys.
  `run_command!(part, command)` routes the command to the part with `read_rooted_command`. The
  assistant removes the moves of the selection from the answer, so a command acts the same for a
  person and for the assistant, and the selection of the person stays.
- **D10. What goes:** `collect_part_commands` (the generic and the method of the Explorer),
  `_collect_row_commands`, `_collect_part_commands`, `find_bound_keys`, the shortcut rule of the
  shell, the callbacks of `make_window_command` and `make_window_tool_command`, and the copies of
  the commands in the tab menu, the row menu of the Explorer and the menu and the buttons of the
  charts.
- **D11. Prepared for the key settings of a person** (decision 10). A key binding is data apart
  from the method of its command. It names the command by its type, which a file of settings can
  name too. A key finds its commands through `collect_document_gesture_bindings`, the one place
  where the later plan puts the keys of the person.

The plan removes exports (`collect_part_commands`, `find_bound_keys`) and changes the argument of
`run_command!` from a text to a command. So the next release takes a minor step.

## 5. The steps

Each step is one commit on the branch, in a worktree of `workspace/bin/julia-worktree`. The test of
each step is the narrowest suite that it reaches, by a request to the test session of the
worktree.

- [x] **Step 1. The command in the kernel** (D1 to D5). Done: `Command.jl` in the binding layer,
  the command binding, the entries of `@gestures`, the place of a routed walk, a command as a
  payload, the listing, `collect_command_keys`, `read_rooted_command`, `with_intent_operation`,
  and the rows of `GestureRow`. Tests: `test_command` (39), `test_gesture_binding` (99),
  `test_intent` (31), `test_routed_change` (29), `test_projection_defaults` (57), and the static
  guards of `test/suite/`. See §7. The types and the functions of D1, the
  command binding, the entries of `@gestures` with a command, `@command`, the place in
  `_read_outward`, a command as a payload of the default reader, the listing, `collect_command_keys`
  and `read_rooted_command`. Test: `test_gesture_binding`, `test_projection_defaults`, and a new
  `CommandTest.jl` in `test/kernel/binding/` for a shared command, a command with a field, two
  keys, a route that gives the place, and a block `when`.
- [x] **Step 2. The pane tree and its tab menu** (D6). Done: 16 commands of the pane tree, the tab
  menu with commands and the tab as its source, the reader of the tree that passes a routed command
  on, `WidgetMenuItem(; command)`, and the menu window that routes the command of each item when it
  opens. Tests: `test_pane_gestures`, `test_pane_reader` (163), `test_context_menu_window` (83,
  with the test of the example), `test_widget_context_menu`, `test_explorer` (543). See §7. The table of the pane tree with commands,
  each helper with the place in place of the focus, the reader of the pane tree that passes a route
  to the tab, `WidgetMenuItem(; command)`, the one walk of the context menu window, and the tab
  menu with commands, also for "Move to new window", "Close others" and "Close to the right". A new
  test of the example: Ctrl+W closes `people.json`, and Close in the menu of `notes.md` closes
  `notes.md` while the selection stays. Test: `test_pane_gestures`, `test_context_menu_window`,
  `test_widget_context_menu`, `test_pane_reader`.
- [x] **Step 3. The menu bar and the window toolbar** (D6, D7, D8). Done: the menus of the bar
  through the context menu window as menus of the selected part, the commands of the window, the
  toolbar with `RunCommandOperation`, and the shell that reads a routed command. Tests:
  `test_window_shell` (165, with File → Close tab, its grey state and Ctrl+O), `test_window_wrappers`
  (74), `test_tab_window`, `test_context_menu_window`, `test_pane_reader`, `test_application`
  (425, 3 known broken), `test_history_sweep` (169: the marker of the palette passes now and is a
  `@test`), `test_gesture_map`, `test_command_palette`, `test_command_palette_decorator`,
  `test_gesture_help`. Also in this step: the kernel fixes that the first broad run found (a
  docstring before `@command`, and a bare `using` in the editor module). See §7. The menus of the bar through the
  context menu window with the selection as `source`, the commands of D8, `RunCommandOperation`,
  and the items and the buttons that hold commands. The shortcut rule of the shell goes. A test:
  File → Close tab closes the focused tab, the item is grey in a group with no tab, and Ctrl+O and
  Ctrl+Q reach their commands. Test: `test_window_shell`, `test_tab_window`, the application test.
- [x] **Step 4. The Explorer and the assistant** (D9, D10). Done: the ten commands of the Explorer,
  the row menu with commands, `describe_commands` and `run_command!` with commands, and
  `strip_selection_moves`. Tests: `test_explorer` (544), `test_navigator_gestures` (26),
  `test_context_menu_window` (83), `test_assistant_verbs` (with the close of a tab by the
  assistant), `test_application` (425, 3 known broken). See §7. The table of the Explorer with commands,
  also for the four commands of the row menu that have no row today, the row menu with commands,
  and `describe_commands` and `run_command!` with commands. `collect_part_commands`,
  `_collect_row_commands` and `_collect_part_commands` go. A test: the assistant closes `notes.md`
  with `run_command!(notes, ClosePaneTabCommand())` and the selection stays. Test:
  `test_explorer`, `test_assistant_verbs`.
- [x] **Step 5. The charts and the appearance** (D3, D7). Done: the three shared zoom commands,
  the tables of `ChartPlot` and `SequenceChartPlot`, their menus and buttons with commands, and the
  zoom of the appearance. Tests: `test_chart_projection` (591), `test_sequencechart_projection`
  (273), `test_chart_view_gestures` (17), `test_sequencechart_view_gestures` (9),
  `test_appearance_wrapper` (55), `test_window_shell` (165). See §7. `ZoomInCommand` and `ZoomOutCommand` are
  shared by the appearance, the chart and the sequence chart. `ShowAllDataCommand` is shared by
  the two charts, and the appearance keeps "Reset the zoom" on the same key. The keys of
  `_key_intent` become entries of the tables of `ChartPlot` and `SequenceChartPlot`, and the menus
  and the buttons of the charts name the commands. Test: `test_chart_projection`,
  `test_sequencechart_projection`, `test_appearance_wrapper`.
- [x] **Step 6. The undo and the other lookups by text** (D3, D7). Done: the commands of the
  navigator, of the refresh of a data frame, of the moves of a pivot table and of the undo, and
  `find_bound_keys` goes. Tests: `test_navigator_to_widget` (85), `test_navigator_gestures` (26),
  `test_tooltip_note` (44), `test_data_frame_refresh` (16), `test_dataframes` (629),
  `test_pivot_zone_edits` (59, 1 known broken), `test_undo_round_trip` (118),
  `test_assistant_verbs` (136), `test_gesture_map`, `test_command_palette_decorator`. See §7. The table of
  `UndoBufferToAnyProjection` with `UndoChangeCommand` and `RedoChangeCommand`. The navigator, the
  filter row of a data frame and the pivot table get commands for the rows that `find_bound_keys`
  looked up, and their buttons show the keys from `collect_command_keys`. `find_bound_keys` goes.
  Test: `test_undo_round_trip`, the navigator part, `test_dataframes` (the filter row), the pivot
  part, `test_tooltip_note`.
- [x] **Step 7. The guides and the land.** `gesture.md` of the kernel, `context-menu.md`,
  `widget.md`, `gesturehelp.md`, `explorer.md`, the pane and shell guides, the gestures guide and
  the keyboard guide, and `naming-rules.md`. Then the run of all the parts before the land, the
  fast parts of the repositories that develop this one, the land with the approval of the owner,
  and the record of the compile lists. Done: the guides, the run of all the parts on the branch
  rebased over main 56b217851 (798 parts, each `done`, 0 fail, 0 error, 3827 broken, in the record
  of `d98462c32e20`), and the fast parts of omnet-julia rebased over main fa364c804 (265 parts,
  each `done`, 0 fail, 0 error, in the record of `a874f01b3288`), the land with the approval of the
  owner (projectured-julia `40397f7b5`, omnet-julia `a874f01b3`, both pushed on 2026-12-02), and
  the record of the compile lists of the four test packages that the land changed (`ecc277666`).

## 6. Not in this plan

- **Plan 2:** the keys that 48 readers give a meaning in code, one slice at a time: the widget
  controls, the wrappers, the text, math, the transform pane, and the rest of the inventory. Plan 2
  also removes the field `name` of `GestureBinding` and `fire_named_gesture_binding` when each row
  that can run by itself is a command. Until then the rows of the other tables keep their name, so
  the palette still runs them.
- **The 51 bindings that are built by hand** outside `@gestures`, except the undo: plan 2.
- **The key settings of a person:** a later plan (decision 10, D11).
- **The verbs of a program for the panes** (`close_pane!`, `open_pane!` and the others) stay. They
  are the interface of a program, and the commands do not replace them.
- **A tab as the owner of its own commands.** The owner said: "let's not move the operation yet to
  the pane from the tree". The commands of a tab stay on the pane tree, with the tab as the place.

## 7. What the work found

### Step 1

- **No `get_command_domain`.** The domain of a command binding is the name of the type of its
  table, as for every other row. So a shared command, such as "Zoom in", shows under the heading of
  each kind of part that has it, and a command needs no domain of its own.
- **The text belongs to the type.** `describe_command(type)` holds the text, and
  `describe_command(command)` reads it from the type. So a listing describes a command whose fields
  come from a gesture, which it can not make with no gesture.
- **The method is the table of a command.** A command that a reader carries as its payload goes to
  `make_command_operation` of the kind of the document, and not through the bindings. The block
  `when(...)` of a table is a condition at the start of each method that the table writes, with the
  place as `sel`. A command binding has no `applicable` condition of its own, so a key whose method
  declines goes on to the next binding, and a listing greys the row.
- **A command binding** has the field `command`, a function of the gesture that makes the command,
  and its `operation` takes `(document, command, place)`. `get_binding_command(binding)` gives the
  command with no gesture, or `nothing` for a command whose fields come from the gesture. A command
  binding with a fixed command keeps a `name`, the text, so `fire_named_gesture_binding` runs it until
  plan 2. `GestureBinding(pattern, command; domain)` makes the binding of a fixed command, the form
  that a setting of the keys of a person can have.
- **Only a routed walk gives a place.** `read_routed_child` gives each document that it passed the
  steps below it and the rest of the route. A key keeps the selection, and so does a pointer gesture
  that a container gives to the child at its point: the steps of that walk end at the input of the
  child, so they are no whole place.
- **A command at the end of its route stays at its part.** When a route ends at a part,
  `read_routed_intent` reads a gesture again with no route, so a container that is the part passes
  it on along its selection. A command and a `CollectIntents` keep the empty route, so the part reads
  them at itself: the parts below the place are not on the path of the command.
- **A stage** reads a command with `make_command_operation(command, projection, iomap, place)` and
  then with the method of the kind of its input. `read_projection_gesture` reads only the method of
  the stage, because three platform methods of it take no place. A leaf that a route reaches reads
  the command, and a `CollectIntents`, with the rest of the route as the place of its input.
- **The macro has no form for a projection type.** No table of a projection uses `@gestures` today,
  and the macro can not tell a projection type from a document type at its expansion. Step 6 writes
  the methods and the bindings of the undo by hand, if it needs commands at all.
- **The export guard** (`test/suite/exports.jl`) reads `@command Name "text"`, and a rule
  `PATTERN => Name => "text" => body` of `@gestures`, as a definition of `Name`.

### Step 2

- **A menu routes the command of each item, once, when it opens.** This is decision 12 as the
  owner gave it: "the context menu window sends each command of its items down `source` once". The
  plan proposed one walk of `CollectIntents` for the whole menu, which does not work for two
  reasons. A chain reads `CollectIntents` with no route (`_collect_intents` of `ChainingProjection`),
  so the listing loses its route at the first chain, and the tree is behind one. And a listing can
  not hold a command whose fields the item gives, such as the tool of the toolbar of the window.
  The walk of a command follows the route through the chain: the deepest stage reads first, and
  the stage of the tree answers.
- **The keys of an item** come from the nearest document on the path of its part whose table binds
  the command (`collect_command_keys`). A document walk finds them, because the answer of a routed
  command is an operation and does not say which part answered.
- **`RunMenuCommandOperation(operation, description)`** is the choice of an item that names a
  command. It carries the operation that the window made when the menu opened, which is already an
  operation from the state, so the window answers it as it is and lifts nothing. An item that names
  a command and holds no operation is greyed, also in a menu that no window opened.
- **The menu of a tab belongs to the tab.** `make_context_menu_operation` takes `source`, the path
  from the document of the rule to the part of the menu, so the rule of the tree gives the tab as
  the source, and the window routes each command there.
- **The reader of the tree** (`PaneTreeToWidget`) gives a routed command and a routed
  `CollectIntents` to the default reader of a stage, so the tree reads them with the rest of the
  route as the place. `get_pane_focus(tree, place)` and `get_pane_focused_group(tree, place)` read
  the tab and the group of a place.
- **The texts say what the command does at its place:** "Close the tab", "Duplicate the tab" and
  "Maximize the group, or give back the layout", in place of "the focused tab" and "the focused
  group".
- **The key and the item now do the same.** Ctrl+M declines in a window of one group also when a
  split holds the group, as the item did. Ctrl+Shift+D copies the content when the operation runs,
  as the item did, and a content with no duplicate has no command.
- **Five rules stay gesture bindings:** Ctrl+F, the Alt walk, the two Escapes and the double
  click. They move the selection by the key, or read the answer of the child.

### Step 3

- **A menu of the bar is a menu of the selected part.** An item whose submenu names a command opens
  the submenu in the context menu window, `popup_gap` below its bottom left corner, as the popup
  did. `OpenContextMenuOperation` has the flag `selected`: the window routes the command of each
  item along the selection of its state, and along the path of the item of the bar while nothing
  is selected. A key with no selection reaches only the parts around it, such as the shell, so the
  menu does the same: Exit works, and Close tab is greyed.
- **The shell reads a routed command that its band does not answer.** The route reader of
  `WidgetShell` passes a change to its band and read no table of the shell, so Ctrl+Q of the shell
  never answered a menu. Now a command that no part of the band does goes to the table of the shell
  at the route.
- **The commands of the window, and where they are:**
  - the tabs and the splits: the commands of the pane tree of step 2;
  - Ctrl+O and Ctrl+P: `OpenFileWithDialogCommand` and `GoToFileCommand`, declared with `@command`
    in the pane slice, whose table gives their keys. The shell writes their methods on `PaneTree`,
    because the shell holds the dialog and the search, and their operations
    (`OpenFileDialogOperation`, `OpenFileSearchOperation`) do the work of the editor when they run;
  - Ctrl+Q: `QuitEditorCommand` of `WidgetShell`, not of `ScreenDocument`. The screen reads the
    input of its windows, which no key pattern matches, and the shell is the nearest part of the
    window on the path of every key;
  - the tools of the toolbar and of the View and Help menus: `ReachPaneToolCommand(type, make)`,
    declared in the shell, with its method on `PaneTree` and `OpenPaneToolOperation(make)`, which
    makes the tool when it runs;
  - Ctrl+,: `ShowAppearanceCommand` of `AppearanceDocument`. The appearance wraps the whole editor,
    outside the window, so no menu of the window reaches it: the item Appearance of the View menu
    starts `ReachPaneToolCommand(Appearance, …)`, as before, and shows the keys of
    `ShowAppearanceCommand`.
- **Gestures and Command palette of the Help menu keep a callback.** Each wrapper opens or closes its
  window while it reads its key, so a menu that routes a command when it opens would toggle the
  window at the open. The two items send their toggle operation into the content of the shell, as
  before, and name no command.
- **`make_window_command(label, command)`** makes an item that names a command; the form with a
  callback stays, because a host builds items that no part does, as the Project menu of the IDE of
  omnet-julia does.
- **A button of the toolbar** holds a command (`WidgetToolbarItem(; command)`), and a press answers
  `RunCommandOperation(command)`, whose evaluation routes the command along the selection of the
  editor and evaluates the answer.
- **The shortcut rule of the shell stays.** It fires the `Action` of an item that carries a
  shortcut, as Ctrl+S of the widget examples does. No item of the window carries a shortcut now, so
  the rule no longer doubles a row of a table, which was the reason of D10 to remove it.
- **Two kernel fixes from the first broad run.** A docstring before `@command` failed, because the
  macro gave a block: the macro marks the struct with `Base.@__doc__`. The layering guard of the
  kernel wants a bare `using ..GestureBindingModule` in the editor module, not a list of names.
- **The marker of the palette in the history sweep passes now:** the palette leaves no step in the
  undo of the window. It was marked on 2026-11-06 and not studied; it is a `@test` again.
- **The File menu draws the keys of its commands** beside their labels, as a context menu does.
- **The tests of the application** run a window item with `RunCommandOperation(item.command)`, and
  the four tests that open a menu of the bar build their scene inside the context menu window
  (`_app_make_scene(…; context_menu = true)`), as the window of the application is.

### Step 4

- **The Explorer has ten commands:** the seven rules of its table, which read the place in place of
  the selection, and the three items of the row menu with no rule: Open in a new tab, Add the
  document of the row to the explorer, and Open the children of the row as a list.
- **The row menu belongs to the row.** Its source is the path of the row from the explorer, and its
  items name the commands. The menu keeps the items that the row can have, as before: Remove and the
  moves for an entry, Add to explorer for a node below an entry, New section and Add… for a section.
  The rules of the document of the row stay items with their operations, relative to the row; a
  command of that table is an item that names it.
- **A chosen item that answers a menu opens it.** The context menu window took a menu from the
  answer of its content and not from the operation that it lifts for an item, so Add… of a row
  opened no menu of the kinds. Now the window takes the menu from the lifted answer too.
- **`describe_commands(part)` walks the documents of the path of the part,** as the plan of D9 says
  of a routed listing: a chain reads `CollectIntents` with no route (step 2), and the methods of the
  documents answer the same. It lists the commands of the part first, or says "This … has no
  command of its own now.", and then the commands of each document around it, under a heading.
  A line is the call, the text and the keys: `ClosePaneTabCommand() — Close the tab: Ctrl+W`. A
  command that only moves the selection or opens a menu is left out, as the old listing left out
  Rename and Add… for the assistant.
- **`run_command!(part, command)`** routes the command to the part with `read_rooted_command`, and
  `strip_selection_moves` takes the moves of the selection and of the page out of the answer: a
  move of the selection becomes nothing, and the add of an entry of the explorer keeps no selection
  and no page. A visit of the navigator that the remove of an entry makes still moves the page.
- **`run_command!(part, description)` stays for the rules of the part that are no command**, such as
  "Insert a new element" of JSON, until plan 2. It no longer finds a command by its text.
- **`collect_part_commands`, `_collect_row_commands` and the old `_collect_part_commands` go.**
- **The assistant names a command by its type.** The docstring of `Command` has the mark "For the
  assistant.", and a mark on a type offers each exported subtype, so the code of the assistant can
  write `run_command!(part, RemoveExplorerEntryCommand())`.

### Step 5

- **`ZoomInCommand`, `ZoomOutCommand` and `ShowAllDataCommand` are declared once** with `@command`,
  in the widget slice (`ZoomCommands.jl`), because the appearance, the chart and the sequence
  chart, which do them, have no common slice above the widgets. The appearance does Zoom in and
  Zoom out, and its Ctrl+0 is its own `ResetZoomCommand` "Reset the zoom".
- **The zoom keys of a chart are rules of the table of its plot**, `ChartPlot` and
  `SequenceChartPlot`: Ctrl+=, + and = zoom in, Ctrl+- and - zoom out, Ctrl+0 and 0 show all the
  data. The reader of the plot keeps the keys that read the drawn window, Page Up, Page Down and the
  pan with Shift, and gives every other key to the default reader, which reads the table. A key that
  changes nothing, such as Ctrl+0 on a chart that shows all its data, goes on to the zoom of the
  interface, as before. The sequence chart does a command with the window of its plot
  (`_compute_window_operation`), as its menu did.
- **The menu of a chart names the commands**, and the context menu window routes them to the plot.
  The items Fit the x axis and Fit the y axis keep their operations: their keys are double clicks on
  the axes, which are no command.
- **The buttons over a chart call the method of their part** and show the first key of the command.
- **A typed zoom key names its modifiers exactly** (`KeyPress('=';)`, and `+` with no modifier or
  with Shift), because the old reader declined a typed character with Ctrl, Alt or Meta.
- **The key of Ctrl+0 shows as "Ctrl+Zero"**, the text of the pattern, as the gesture help writes it;
  the old menu of the sequence chart wrote "Ctrl+0" by hand.

### Step 6

- **The navigator has seven commands**, one for each key of its table. "Open as a page" reads its
  place, and the six others act at the navigator. The side buttons of the mouse stay gesture
  bindings: a pointer pattern is no key of a note, and the notes of the bar show the keys of the
  commands.
- **The refresh of a data frame** (`RefreshDataFrameViewCommand`, F5) and **the four moves of a field
  of a pivot table** (`MovePivotField…Command`, Alt and an arrow) are commands. The moves read the
  field at the place. The glyph of the refresh does the command of its view. The two modules follow
  the export rule and nothing outside them names these commands, so they stay unexported.
- **The undo keys are commands of a stage.** `UndoChangeCommand` and `RedoChangeCommand` are declared
  with `@command`, the stage `UndoBufferToAnyProjection` does them with
  `make_command_operation(command, p, iomap, place)`, and its table holds three command bindings
  that call that method. The test of the keys of SDL finds the undo binding by its command.
- **`find_bound_keys` goes**, with its export from the tooltip slice. A note finds the keys of a
  command with `collect_command_keys(type, command)`.

### Step 7

- **A command of the window with no selection goes to the content of the shell.** The tests of the
  IDE of omnet-julia press a button of the toolbar in a window that no press reached yet, and a new
  window has no selection, so `RunCommandOperation` found no part, where the old callback found the
  tree. Now `RunCommandOperation` routes along the selection, else to the content of the only shell
  of the document, which holds the pane tree; and a menu of the bar routes along the selection, else
  to the content of the shell of its window (`_find_window_shell`). So a tool button and View →
  Gesture log work in a new window, and Close tab stays greyed there, because no tab is the place.
- **The place with no selection is the document that the content of the shell stands for.** The
  fast run of omnet-julia failed in the Assistants button of `test_ide_window_wrap`: the window has
  the undo history (`undo = true`, as the application of projectured has too), so the content of the
  shell is an `UndoBuffer` around the pane tree, the route ended at the buffer, and no part did the
  command. Now both fallbacks extend the place to `get_wrapped_document` of the content, by a search
  of that node inside the content (`_extend_to_wrapped_document`). The fallback of the menu never
  reached the tabs: `_find_window_shell` needs the screen, and the content of the menu state is the
  tooltip state, so the menu fell back to its source in the bar, where only the shell answers. The
  old test checked only Exit and the greyed Close tab, which both hold there. Now the menu takes
  the nearest shell on its source, which passes through the shell because the bar is a part of it.
  The shell tests press the tool button and open the File menu with no selection, with and without
  the undo history; Open file… needs no tab, so only a route that reaches the pane tree enables it.

- **The faults of the first land run, fixed in 7c203b232.** Four layering fails: the chart and the
  sequence chart imported `get_document_gesture_bindings_own`, which `@gestures` writes, and the
  shell had a `using` with a list of symbols, so its known entry of the platform guard goes. The
  test of the Duplicate item of the tab menu routes the command of the item along the source of the
  menu, because the item names a command now. The navigator test makes the operation of
  `OpenPartAsPageCommand` with `make_command_operation`. The docstring of `Command` has the lines
  that the guard of the assistant documentation asks for. In omnet-julia, 93f2fa087: two presses of
  the toolbar in the window tests of the IDE run `RunCommandOperation(button.command)`, and Ctrl+T
  records a key, no `InvokeActionOperation`.
- **The workers that ended by SIGTERM are not a fault of the branch.** Five workers ended so in each
  of the two full runs, at different parts, and each of those parts passed when it ran again. The
  second run ran under `strace` of the whole tree of the job: no process of the tree sent the
  signal, and each victim only raised SIGTERM again after it printed its stacks. The machine runs
  `earlyoom -m 10,5 -s 10,5`, and its swap is full, so earlyoom sends SIGTERM to the process with
  the highest OOM score when less than 10 % of the memory (6.1 GB of 61 GB) is available.
  bounded-run gives each job an OOM score adjustment of 500, so a worker of the job is the first
  choice. The cgroup of the job counted no OOM kill. A run of all the parts must so keep the memory
  of the machine below that limit, with the other programs on the machine.
- **The memory cycle fails in a full run on a line one level above the known line of store 3.** In
  both full runs, the growth of the files of the folder of the explorer went to
  `FileSystemDirectory].key.elements`, the list, and not to `…key.elements.elements`, the vector in
  it, which `_MC_KNOWN_GROWTH` names. The growth that does not change from run to run is the same
  in the run where the part passed: `Cell` 449000 bytes, `ConcreteReference` 40008,
  `Vector{WeakRef}` 77568 in the second half. What changes is the capacity of the lists of the
  readers of the cells: `Memory{WeakRef}` 535 KB in the pass, 685 KB and 1.5 MB in the two fails.
  That capacity depends on when the GC collects the dead readers. The test does not change.
- **The land run of 7c203b232.** The second full run gave 791 parts `done`, the five crashes of
  earlyoom and the fail of the memory cycle. The six parts ran again on a clean worktree with two
  workers, each `done` with 0 fail, and the supervisor put their rows in the record in place of the
  rows of the same parts. The stored record of `7c203b232e68` holds 796 parts, each `done`, 0 fail,
  0 error, 3827 broken. An earlier rerun with three workers lost the appearance part to SIGTERM
  again, and passed it with one worker.
- **The land run of 67ba4521d.** The full run gave 793 parts `done`. Three parts did not pass,
  and the branch changes none of what they check: `test_window_frame_guards` ended by SIGTERM,
  `test_editor_memory_cycle` found that the known growth of store 3 grew in one half only (the
  folder line gained 3696 bytes, then 19264), and `test_system_process` did not see a stopped
  `sleep` leave its tree in 10 s. The three ran again on the clean worktree with two workers, each
  `done` with 0 fail. The stored record of `67ba4521d81f` holds 796 parts, each `done`, 0 fail,
  0 error, 3826 broken: the memory cycle counts one known growth less than in the record of
  `7c203b232e68`.
- **The paste of the clipboard test of the IDE depended on the time of two tasks.** The fast run
  of omnet-julia gave an unexpected pass in `test_ide_text_clipboard`: Ctrl+V with "Q" on the
  clipboard replaced the copied range. In the 16 earlier records of the part, it did not. The copy
  writes the system clipboard on a task with no wait (`start_os_clipboard_write!`), and the paste
  reads it on a task with a wait of 50 ms (`start_document_read!`). The test put "Q" on the
  clipboard while the write of the copy could still be pending, so the paste took the copied
  "z!" in most runs. The two markers of 2026-11-21 had this cause. In omnet-julia, 031fa7e20: the
  test waits, with a bound of 30 s, for the write of the copy and for the paste, and the two
  markers are plain checks. The part passed in 4 of 4 runs.
- **The fast run of omnet-julia.** Against 93f2fa087: 265 parts, 261 `done`, 4 ended by SIGTERM
  (`test_ide_window_wrap`, `test_ide_atoms`, `test_ide_window_workload`, `test_legacy_page`), and
  the unexpected pass above. Against 031fa7e20, those 5 parts ran again, each `done` with 0 fail
  and 0 error. `test_ide_window_wrap` has 2 checks less than on main, because Ctrl+T records a
  key now: three checks of the action became one.
- **The rebase over main 49b6e82e1.** Main took 16 commits while the runs above went: the plan "a
  printer wires each widget where it makes it" and a change of the Mermaid domain; omnet main took
  b8e3fdfaa of the same plan. The branch rebased with no conflict: 67ba4521d is 55b05bf03,
  7c203b232 is b57289eb4, 72c661474 is 452d46cf3, and in omnet-julia 93f2fa087 is 360f1647a and
  031fa7e20 is a9dd57217. The 12 parts that the check of unwired widgets of main and the last fix
  reach passed first. The full run gave 794 parts `done` and 4 that ended by SIGTERM while they
  compiled, because the compile lists of the test packages no longer match after the rebase. Two
  of them passed with two workers, and two with one worker. The fast run of omnet-julia gave 265
  parts `done` and one fail of time in `test_simulator` (160 000 appends took 13.8 ms, more than
  64 times the 0.11 ms of 10 000), which passed when it ran again; it passed in the 16 records
  before. `test_task_group_pane` counts 65 pass and 9 broken, in the range of 64 to 68 and 8 to 12
  of the records before, because its check of a running group repeats each 50 ms while the group
  runs.
- **Main took three commits of the menus of the bar that use the popup of the bar.** After the two
  runs above, main moved to 381a70a48. Three of its commits, by TÖRÖK Attila, build on the popup
  that a name of the bar opens: 6c9b3684d sends the keys of a window to an open menu first and
  records the name as the opener of the popup (`RecordPopupOpenerOperation`), so Left and Right
  move to the next menu; 5d03809e0 switches the open menu when the pointer moves onto another name
  (`SwitchPopupOperation`); d770567e2 closes the open menu on a click on its name
  (`dismissed_opener` of the screen). The rebase stops in `_open_submenu_popup` of step 3, where
  this branch opens a menu of the bar in the context menu window. The window manager applies
  those features to an open that comes up through it, and the context menu window opens its
  window above it, so its window keeps no opener, and none of the three works for a menu of the
  bar of this branch. The rebase was aborted, and the owner chose (decision 15): keep the
  behavior of the three commits, with the menus of the bar in the context menu window.
- **The menus of the bar keep their name as the opener in the context menu window.** The branch
  is rebased over main 381a70a48, and then over main bf839dfae:
  - `_open_submenu_popup` keeps the signature of main, and the open of both kinds of menu, the
    popup and the menu of commands, names the item as its opener (`RecordPopupOpenerOperation`).
  - The window manager applies a record of an opener that holds a window open, as before. A record
    that holds no window open, such as the open of a context menu, goes up as it is, so the
    context menu window opens the window inside it, and the evaluation of the record writes the
    opener of the window. The click of the press that closed the popup of the same opener drops
    the record, so a click on the open name closes the menu.
  - `SwitchPopupOperation` is decided by the opener: `replaced` holds the other names of the bar,
    and the switch applies while the last popup that dismisses itself was opened by one of them.
    The rule of main compared the content of the window with the menus of the other names. That
    can not work here, because the context menu window shows a copy of the menu with the commands
    read. The window manager decides before the context menu window reads the commands, so a move
    along the bar with no menu open reads no command.
  - Up, Down, Home, End and Enter reach the menu through the key reader of the context menu
    window; Left and Right, which the menu does not answer, go on to the window manager, which
    sends them to the opener.
  - The four tests of the bar in `test_window_wrappers` check the name whose menu is open
    (`_ww_open_bar_menu`): the opener of the popup, and the labels of the items that it shows. The
    test of the keys reads the lit item in the menu that the window shows, and counts an item with
    a command and no operation as grey.
  - Found fact: the undo rule (`_is_no_edit`) did not know `SwitchPopupOperation` and
    `RecordPopupOpenerOperation`, the two wrappers of the three commits. So a move along a bar was a
    step of the history (`test_history_sweep`, the examples `widget` and `widget_shell`), and the
    buffer of the window wrapped the open of the menu of an option of the agent in
    `RecordUndoOperation`, where the window manager did not find it (`test_application`). Main had
    the two faults too, and main 165a6bdfe fixed them while this branch was in test: the mark of view
    state goes around each of the two wrappers, and the window drops it where it converts the open
    inside. The branch is rebased over main bf839dfae and follows that form: its own change of the
    undo rule is gone. The open of a menu of commands keeps the mark around its record too; the
    window drops it, because the move of the point of the menu into the screen changes the open.
- **The runs on main 6b59ace39.** The full run of `be2631ae2` gave 798 parts, and three of them did
  not pass. `test_editor_memory_cycle` named the known growth of store 3 one line up, as above:
  `Memory{WeakRef}` gained 766 KB in the second half. `test_catalog_clicks(julia, rst, xml, json,
  yaml, syntax)` and `test_part_clicks(fsm)` ran past their bound of 1800 s. Their stacks showed
  work in a click, not a wait. The test packages compiled more while they ran, because the compile
  lists of main do not resolve on the branch: 652 of the 3560 recorded calls of `ProjecturedJulia`.
  The three parts ran again on the clean worktree with two workers, each `done` with 0 fail. The
  stored record of `be2631ae2c4e` holds 798 parts, each `done`, 0 fail, 0 error, 3826 broken.
- **The fast run of omnet-julia against it.** The first try lost 4 processes to the cap of its job,
  9 GB beside two land runs of another session, in the precompile of `OmnetPresentationExample`. No
  image of the depot was broken. The second try with 14 GB gave 265 parts `done` and one fail of
  time in `test_simulator`: 160 000 appends took 14.6 ms, more than 64 times the 0.11 ms of 10 000.
  The part passed alone. The stored record of `a9dd57217d6d` holds 265 parts, each `done`, 0 fail,
  0 error, 265 broken.
- **The rebase over main 56b217851.** Main moved during those runs. Projectured main took a method
  for `Union{}` of each function that the document macro extends, and a change of the check of the
  functions of the assistant. Omnet main moved to fa364c804, with three changes for the master of
  Julia. Both branches rebased with no conflict: be2631ae2 is 5b77e0cb5, and in omnet-julia
  a9dd57217 is a874f01b3.
- **The runs on main 56b217851.** The full run of `d98462c32` gave 798 parts, each `done`, 0 fail,
  0 error, 3827 broken. The memory cycle counts one known growth more than the record of main,
  because the growth of store 3 moves between the root and the line of the folder. The fast run of
  omnet-julia a874f01b3 against it gave 265 parts, each `done`, 0 fail, 0 error, 265 broken. Then
  main took two plans and the compile list of `ProjecturedKernelTest`, with no change of the code.
  The branch rebased over main ca9328393 with no conflict, and d98462c32 is 172cbd6f4.
- **The land.** The owner approved the land and the push of both repositories on 2026-12-02.
  Between the last check and the fast-forward, another session landed two commits on the main
  checkout, a probe tool and a plan, so the fast-forward failed. That session pushed them in less
  than a minute. The branch rebased over main fe7872769 with no conflict, then main moved to
  `40397f7b5` and omnet main to `a874f01b3`, and both were pushed.
- **The record of the compile lists.** `tool/record-test-calls.jl --changed fe7872769` recorded
  `ProjecturedKernelTest` (4889 calls), `ProjecturedChartTest` (5147), `ProjecturedSDLTest` (9544)
  and `ProjecturedSequenceChartTest` (3682). The record run had a display, and in
  `test_sdl_pointer_shape` SDL made no system cursor for 7 shapes: "each shape has a cursor, made
  once" gave 7 fails. The land run uses the offscreen driver, where the test asserts no cursor. The
  plan does not change the SDL backend, so the fail comes from the cursors of the display of the
  record run, and the lists hold each call of the part.

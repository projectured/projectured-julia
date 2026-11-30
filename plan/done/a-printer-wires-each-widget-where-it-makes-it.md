# A printer wires each widget where it makes it

**Status:** done. Landed on `main` 23a349a16 of projectured-julia and b8e3fdfaa of
omnet-julia on 2026-11-30 (the owner: "yes, land both"), and pushed by the owner
the same day. Approved by the owner on 2026-11-28 ("yes"). The owner asked for it on 2026-11-28
("Yes", to the question: pause the plan "a print that no paint reaches can go" and
write a plan in which the printers that walk their output wire each widget where
they make it, so that the walk goes away). The work goes in a new worktree
`projectured-julia-wire-each-widget`, on the branch `wire-each-widget` from `main`,
and in a worktree of omnet-julia for its one call of the walk.

The plan lands nothing and pushes nothing. It ends with a request to land.

**If a step needs a change of a sealed file, or a mechanism that this plan does not
name, the work stops and the session asks.**

## The problem

Twelve printers build a tree of widgets by hand, wire the paths of its root, and
then call `set_output_tree_path_computations!(root)` (`OutputPaths.jl:86`). This
walk goes through every widget below the root at the print. It reads every field
cell of each widget through `child_reference_steps`, to find the documents among
them, and it gives each document that has a selection cell the part of the paths of
its parent below its step. The outline module has a copy of the walk
(`route_outline_paths!`, `OutlinePaths.jl:191`), with four callers.

The walk breaks the rules of the cells of the owner (2026-11-27): a print reads
cells that it does not use, only to find documents.

- With a tracked cell for the print of a child (the paused plan, step 5a), a write
  of such a cell prints the whole output again. A click on the arrow of a card
  writes `collapsed`, and the whole object widget prints again, with the card open.
  A turn of the wheel writes `scroll_position`, and the whole settings tab prints
  again, and the pane loses its place.
- So a caller that makes widgets in a computation runs the walk with
  `run_without_cell_tracking` (`AgentWorkToWidget.jl`, `AssistantWorkToWidget.jl`,
  `AppearanceToWidget.jl:351`, `OutlinePaths.jl:197`). The comment of the outline
  says why: "The walk reads the fields of the parts, such as the text of a field,
  and a build that called it must not follow them: a key would build the outline
  again."
- A widget that a computation makes again after the print gets no paths: the
  lines of a summary and the notices of a work page, and the rows of a choice list
  after a new query.

The owner (2026-11-28): "Walking the output path in a print sounds bad to me", and
"Read the rules of how selections are printed forward and don't reinvent something
new." The rule is in the selection guide (`documentation/package/kernel/selection.md`,
"Forward-projecting selection"): when a printer builds an output node, it wires the
selection cell of the node, and a projection that adds structure wires the
selection cells itself in `print_document`.

## The goal

1. No printer walks its output: `set_output_tree_path_computations!` and the walk of
   `route_outline_paths!` are gone.
2. Each printer wires each widget that it makes, at the place where it makes it,
   with the steps that it gives the widget. The wiring reads no cell.
3. A key, a caret, a click and the part under the pointer reach the same widgets as
   before, and also the widgets that a computation makes after the print.

## Proposed decisions

Each decision counts as approved when the owner approves the plan.

- **D1. The rule is that of the selection guide.** A printer wires the paths of each
  output document that it makes, at the place where it makes it, with
  `set_output_path_computations!`. A document that shows an input document gets the
  forward image of the paths of that input. A widget that the printer adds gets the
  part of the paths of the widget that holds it, below the steps that the printer
  gives it. `_make_tab_page` (`PaneToWidget.jl:462`) and `_follow_layout_part!`
  (`WorkPlanToWidget.jl:94`) do this now.
- **D2. One kernel function for an added widget:**
  `set_child_path_computations!(child, parent, steps...)` in `OutputPaths.jl`. It
  sets each kind of path of `child` to the part of the same kind of path of `parent`
  below `steps`: `set_output_path_computations!` with the map of `_find_path_below`
  (`WorkPlanToWidget.jl:80`), which moves into the kernel. *Rejected:* a constructor
  of a container that wires its children. A document type then decides a fact of a
  print, and a list of children that a computation gives changes after the
  constructor.
- **D3. A child of a layout or of a composite takes its paths from the container
  with two steps,** `children` (or `elements`) and `[i]`, as the layout gives a child
  its place (`_get_layout_child_steps`, `LayoutToGraphics.jl:592`) and as
  `_follow_layout_part!` wires it. The list document between them gets no paths: no
  printer prints it as a node. A child in a field, the `content` of a card or of a
  scroll pane, or the `child` of a `LayoutConstraint`, takes one step.
- **D4. A widget that a computation makes is wired in the same computation,** where
  it is made. The wiring reads no cell, so the `run_without_cell_tracking` around it
  goes.
- **D5. A widget that a hook makes,** such as `make_widget` of `ObjectToWidget`, gets
  its paths at its root from the printer that places it. A hook that makes a tree of
  widgets wires its own children by D1.
- **D6. A check in the tests:** `collect_unwired_output_documents(root)`, test code,
  walks an output tree after the print, as a test may, and lists each widget on a
  child step of D3 whose selection cell has no computation. Each step runs it on the
  outputs of its printers, so a widget that a step forgets fails a test.
- **D7. omnet-julia changes its one call** (`LegacyResultViewToDocument.jl:121`) by
  D1, in a worktree of its own, and lands with this plan.
- **D8. `ProjecturedKernel` loses the exported name
  `set_output_tree_path_computations!` and gains `set_child_path_computations!`.** Its
  next release is a minor step, 0.2.0: the generator of the release finds a lost
  name by itself (step B7 of `release-the-binary-and-the-packages.md`), and the
  release plan gets a line that names it. If step 7 changes the signature of
  `route_outline_paths!`, an exported name of `ProjecturedPlatform`, the work records
  it here.
- **D9. A plan keeps the document of its text** (the owner, 2026-11-29, option A
  of "Step 9, the land run"). The field `text` of `WorkPlan` holds the document that
  `make_prose_document` makes from the Markdown text, made once, when the plan gets
  its text, or `nothing` for a plan with no text, as a `ConversationPart` holds its
  prose. `WorkPlanToWidget` shows that document as it is and does not wire it: it is
  a document of the input, so a click on it gives a path of the plan
  (`.text.elements[1]...`), and `set_selection!` gives each of its nodes its part.
  The path maps of the view take `.text` to `.children[1]` and back. The file of a
  plan writes the text as Markdown, and an update of the agent makes a new document
  only when the text changes. *Rejected:* the printer wires each node of the new
  document (the walk, for one document); the text shows as plain text, without its
  Markdown look.

## Facts of the code

- The twelve calls of the walk (2026-11-28):

  | Printer | Call | Widgets made after the print |
  |---|---|---|
  | `SettingsToWidget` | `SettingsToWidget.jl:82` | none |
  | `SettingsGroupToWidget` | `SettingsGroupToWidget.jl:87` | none |
  | `AppearanceToWidget`, the tab | `AppearanceToWidget.jl:830` | the body of a theme card, when it opens |
  | `AppearanceToWidget`, a theme body | `AppearanceToWidget.jl:353` | the body itself |
  | `AppearancePartToWidget` | `AppearancePartToWidget.jl:120` | as the tab |
  | `ObjectToWidget` | `ObjectToWidget.jl:143` | none; a leaf comes from the hook `make_widget` |
  | `WidgetChoiceListToWidget` | `WidgetChoiceList.jl:153` | the line, the menu and its rows, at each query |
  | `UrlViewToWidget` | `UrlViewToWidget.jl:56` | none |
  | `AgentWorkToWidget` | `AgentWorkToWidget.jl:199` | the cards, in the computation of the column; the lines of a summary |
  | `AssistantWorkToWidget` | `AssistantWorkToWidget.jl:227` | the cards; the notices |
  | `WorkPlanToWidget` | `WorkPlanToWidget.jl:100` | a part of the layout |
  | `WorkPlanStepToWidget` | `WorkPlanStepToWidget.jl:37` | none |

  The outline walk `route_outline_paths!` is called by `WorkflowToWidget.jl:132`,
  `ResearchToWidget.jl:136` and two times by `ResearchMapToGraph.jl` (`:129`, `:135`).
- What the walk wires: the generic `child_reference_steps` gives a field step for
  each field whose value is a document (`Operations.jl:731`); a `CellVector` gives a
  range step for each element (`CellVector.jl:418`); an `ObjectField` gives none
  (`ObjectField.jl:50`). So the walk wires the list document of each layout too.
- The containers: `VerticalLayout`, `HorizontalLayout` and `GridLayout` hold
  `children`, a `CellVector` document (`LayoutDocument.jl:207`, `:258`, `:341`), and
  `WidgetComposite` holds `elements` (`WidgetDocument.jl:1049`). A constructor that
  takes a `Vector` wraps it in a `CellVector`. `WidgetCard` and `WidgetScrollPane`
  hold their `content` directly.
- `OutputPaths.jl`, `ProjectionModule.jl` and `Operations.jl` are not sealed
  (`SEALING.md:248`, `:243`, `:224`).
- `child_reference_steps` also serves `find_document_path` and the pre-order walk of
  the operations (`Operations.jl:241`, `:749`), which run in an operation and not in
  a print. They stay.

## Steps

Each step runs the tests of its printers and the check of D6 on their outputs, and
records here what it found.

1. ~~**The function and the check.**~~ **Done** (see "What the work found"). Write `set_child_path_computations!` (D2) and its
   tests in the kernel test package, and `collect_unwired_output_documents` (D6) in
   the platform test package. Run the check on the output of each of the twelve
   printers on `main`, and record here what it finds: it must find no widget that
   the walk wires, and it shows the widgets that a computation makes after the print.
2. ~~**The settings:**~~ **Done.** `SettingsToWidget` and `SettingsGroupToWidget`, which share
   `_make_group_grid`. Tests: `SettingsTest.jl`, `SettingsTabTest.jl`.
3. ~~**The appearance:**~~ **Done.** `AppearanceToWidget` (`_follow_tab_paths!`,
   `_follow_section_body_paths!`) and `AppearancePartToWidget`, which share the
   bodies and the controls. Tests: `AppearanceTabTest.jl`.
4. ~~**The object widget:**~~ **Done.** `ObjectToWidget`, with D5. Tests: `ObjectToWidgetTest.jl`,
   `ObjectFieldToWidgetTest.jl`, `ChartProjectionTest.jl`.
5. ~~**The choice list and the URL view:**~~ **Done.** `WidgetChoiceListToWidget`, whose column
   makes its children in a computation (D4), and `UrlViewToWidget`. Tests:
   `WidgetMenuKeysTest.jl`, `InsertionChoicesTest.jl`, `ContextMenuWindowTest.jl`,
   `LinkTest.jl`.
6. ~~**The work pages:**~~ **Done.** `AgentWorkToWidget` and `AssistantWorkToWidget`, with the
   cards, the lines of a summary and the notices (D4), and `WorkPlanToWidget` and
   `WorkPlanStepToWidget`. Tests: `AgentWorkTest.jl`, `AssistantWorkTest.jl`, the
   tests of the work plan.
7. ~~**The outline:**~~ **Done.** `route_outline_paths!` wires the root, and the outline wires each
   part where it makes it. Its four callers follow. If the outline needs a change
   outside the outline module and its four callers, the step records it here and
   asks. Tests: the tests of the outline, the workflow and the research.
8. ~~**The walk goes.**~~ **Done.** Remove `set_output_tree_path_computations!`, the walk
   `_set_child_path_computations!` and its export; change the call of omnet-julia
   (D7). Update the selection guide (the rule, with `set_child_path_computations!`),
   `mouse-target.md`, `settingsmanaging.md` and the guides of the changed printers,
   and add the line of D8 to the release plan.
9. ~~**The check before the land.**~~ **Done** (see "Step 9, the land run"). Run all the parts in the worktree, as "Main is
   green" in `CLAUDE.md` says, and the fast parts of omnet-julia against the branch.
   Record the calls of each test package whose files the land changes, after the
   land. Then ask the owner to land, with the list of the markers. After the land,
   the paused plan goes on.
   - ~~**The text of a plan (D9).**~~ **Done.** The land run found the fault of "Step 9, the land
     run". Change `WorkPlan`, its constructor, its file form, the update of the
     agent and `WorkPlanToWidget` by D9, and the tests and `workplan.md`. Tests:
     the tests of the work plan, `AgentWorkTest.jl`, `AssistantWorkTest.jl`, and the
     click tests of the assistant work page. Then run all the parts again.

## What the work found

**Step 1.**

- `set_child_path_computations!(child, parent, steps...)` follows the path step by
  step and gives the rest of it as it is, with the types that it holds, as the walk
  did with `path.tail`. `_find_path_below` of the work plan printer built a new
  reference from the steps and dropped those types.
- A range step names a place by its start and its stop. A step of a range compares
  its direction too (`ReferenceStep.jl:136`), and the walk compared with `==`; a
  selected range keeps its direction, but the place of a child has none.
- D2 has a list form, `set_children_path_computations!(children, parent, field)`,
  which gives the document at index `i` the paths below `field` and `[i]`. Each
  printer puts lists of children into layouts and composites, and the list form
  keeps that loop in one place.
- The check of D6 counts views (widgets, layouts and content views,
  `Viewing.jl:18`) and `LayoutConstraint`, and goes through the other documents
  without counting them. The walk also wires value documents, such as a `Point2D`
  position, which hold no caret and route no key.
- The check runs on the same steps as the walk (`child_reference_steps`), so a tree
  that the walk wired always passes it; `test_output_path_check` shows it. So the
  steps run the check only after their change, with no run on the walk first.
- Tests: `test_child_path_computations` 10 pass, `test_output_path_check` 5 pass.

**Steps 2 to 7, the code (2026-11-29; the tests run).** Sonnet agents wrote the code
of steps 3, 4, 5 and 7, each in its own files, and the session wrote steps 2 and 6;
the session read each diff.

- **The settings:** each container is wired where `print_document` and
  `_make_group_grid` make it; the label of a description takes the `child` step of
  its `LayoutConstraint`.
- **The appearance:** four private builders, `_make_wired_row`, `_make_wired_column`,
  `_make_wired_grid` and `_make_wired_card`, make a container and wire the list that
  they gave it. The body of a theme card took its paths from the list document of
  the layout of the card (`_get_path_below_first_element`); by D3 that list holds no
  paths, so the body takes them from the layout with `children` and `[1]`, and
  `_get_path_below_first_element` is gone. The `run_without_cell_tracking` around
  the body goes (D4).
- **The object widget:** the grid, the record and vector cards and their contents
  are wired where they are made, by the same steps that `controls` records
  (`_FORM_GRID_STEPS`).
- **The choice list:** the column makes its line, its menu and its footer in a
  computation, and wires them there; the menu wires its rows where they are made.
  `_make_choice_widgets` takes the column as a fourth argument. **The URL view:**
  its text line is the output of `UrlToSyntax`; it takes the part of the paths of
  the root below `_URL_LINE_STEPS`, as the walk gave it, and the nodes below it keep
  the paths that `UrlToSyntax` gives them.
- **The work pages:** `_make_page_column` wires the constraint, the scroll pane and
  the column where it makes them, so `_follow_page_column!`, which read them back
  from the tree, is gone. A card wires its lines where it makes them, and the lines
  of a summary and the notices are wired in the computation that makes them, which
  the walk never reached. The trees of the work and of the processes take the
  `content` step of their card where `_make_tree_card` makes it. The
  `run_without_cell_tracking` around the cards goes (D4).
- **The work plan:** each `LayoutConstraint` of a part is wired where the parts are
  made, and `_follow_layout_part!` wires only the part from its layout. The text of
  a plan is a prose document from `make_prose_document`; the walk went into it and
  wired each of its nodes, and now only its root takes its part. The land run of
  step 9 shows that this is wrong: see "Step 9, the land run".
- **The outline:** `route_outline_paths!` keeps its signature and wires only the
  root; `_route_outline_child_paths!` is gone. The builders of the outline and of
  the workflow and research views wire each container where they make it. A new
  exported helper, `set_outline_children_paths!(children, parent, field; embedded)`,
  wires a list but skips a document of the input in it, as the walk skipped the
  `embedded` documents; `make_outline_row` and `make_outline_field` take a keyword
  `embedded`. A menu of a row is built when it opens and is no part of the output,
  so it is not wired. The journal view of the workflow (`WorkflowJournalToWidget.jl`)
  never called the walk, and its own list of rows stays as it is.
- Steps 2, 3, 4, 5 and 7 added the check of D6 to the tests of their printers; step 6
  got it after the first run (below).

**Step 8, the code (2026-11-29; the tests run).**

- The kernel no longer has `set_output_tree_path_computations!`,
  `_set_child_path_computations!` nor the walk's `_get_path_below`; the export and
  the table of the projection module name `set_child_path_computations!` instead.
  The navigator keeps its own `_get_path_below`, with which it already wires its
  parts where it makes them.
- The check of D6 also counts an `ObjectField`, which holds the caret of a field
  wherever a printer puts it, as the filter of the result table of omnet-julia does.
- omnet-julia (worktree `omnet-julia-wire-each-widget`, branch `wire-each-widget`):
  the find bar of the result table wires its card, the title and the content of the
  card, the column of the card, the form and its label and field where it makes
  them, and the bar and the result frame from the find bar view. The result frame is
  the output of its own projection, so only its root takes its part, as the text of
  a work plan does.
- The selection guide, `mouse-target.md`, `settingsmanaging.md` and `outline.md`
  describe the wiring where a printer makes a widget, and the release plan has the
  line of D8.

**The check of D6, as the tests of steps 2 to 8 shaped it (2026-11-29).**

- It counts a view, a `LayoutConstraint` and an `ObjectField`. It does not count, and
  does not go into, a document in a field `style`, `icon` or `tooltip`: a style of a
  widget (`WidgetStyle`, `WidgetCardStyle`, …, each a `WidgetDocument` by type), an
  icon of an action and the note of a tooltip are values that their widget draws
  itself or that a tooltip shows apart, and no printer prints them as a child.
- It goes only into a widget, a layout, a `LayoutConstraint` and a list of children.
  It went into each document first; in the appearance tab it then went into a
  content view and a syntax tree, and its reads computed the lazy print of the whole
  syntax view (17 GB). Such a document prints through its own projection and holds
  its own paths.
- The object widget wires the `ObjectField` that a widget of the hook holds in its
  value slot, from that slot, which `_find_object_field_slot` already finds for the
  table of controls; a domain method of the hook needs no wiring of its own.
- The tests of the URL page and of the two work pages print the page directly: the
  finder of an IO map does not reach a page through the navigator.
- With these, 16 of the 17 parts of the changed printers pass: 3731 checks, 0 fail,
  0 error. `test_appearance_tab` goes past the memory of its worker (7 GB, where a
  record of main gives it a peak of 1.7 GiB).
- The cause is the testset: it printed `get_scaled_theme!(appearance, WidgetTheme)`,
  a `ScaledWidgetTheme`, as a part. A scaled theme is no `Theme`, so the natural
  renderer gives it its last row, `Any`, which draws the reflected syntax of the
  object: 543 MiB after the print and more than 9 GB at the draw, on `main` too. The
  check itself visits at most about 1,700 documents and adds no memory. The page of
  a theme takes the theme, `get_theme(appearance, WidgetTheme)`.
- Step 6 added no check to its tests. The tests of the assistant work, the agent
  work and the work plan now check their pages, and the work plan test also prints
  the page of one step, which no test printed.
- With these, the 17 parts pass, and `test_appearance_tab` takes 165 checks; the
  work page parts pass with their checks: `test_work_plan` 89, `test_agent_work`
  159, `test_assistant_work` 136. All have 0 fail and 0 error.

**Step 9, the land run (2026-11-29).**

- All the parts ran in 1 h 47 min: 788 parts done, 3,522,222 pass, 2 fail, 0 error,
  3,823 broken. Both fails are one fault, in `test_catalog_clicks` (assistant) and
  `test_part_clicks` (assistant_work): an Alt+double click on the text of a work
  plan selects `.children[1].elements[1].content[1].content` of the output of
  `WorkPlanToWidget`, and no ring or band holds the point.
- The cause: the printer parses the text of the plan at each compute of its parts
  (`make_prose_document(plan.text)`) and puts the new document into its output. A
  node of a document keeps its part of the selection in a plain cell, which
  `set_selection!` writes when a path of the domain goes through it. The path of the
  click stops at the plan, with the step of the projection, so no node of the new
  document gets its part. A Markdown printer reads the selection of each node
  (`make_output_path_cells(t, ...)`, `MarkdownToSyntax.jl:298`), so it shows none.
  The walk gave each node its part; the check of D6 does not go into a prose
  document, so the tests of step 6 did not find it.
- Each other producer of prose parses the text once and keeps the document in the
  domain, as the content of a `ConversationPart` (`AgentEventFeed.jl:512`,
  `ExternalAgentTurn.jl:1119`, `Application.jl:98`). The work plan is the only
  printer that parses at the print.
- The owner chose option A (2026-11-29): D9.
- **The fix by D9.** `set_work_plan_text!(plan, text)`, a new export of
  `ProjecturedPlatform`, gives a plan the document of its text, or `nothing`; the
  constructor and the update of the agent go through it, and it keeps the document
  when the text is the print of it already. The field `text` of `WorkPlan` changes
  its type from `String` to `Union{Nothing,Document}`, a change of the interface of
  `ProjecturedPlatform`. The generator of the release finds a lost name but not a
  changed field type, so the release plan has a line of its own for the next minor
  version of `ProjecturedPlatform`. The file of a plan writes
  `print_natural_text(plan.text)`. The test of the work plan checks the two path
  maps, that the view does not wire the document, the file form and
  `set_work_plan_text!`; its two markers for a session with Markdown become one,
  because the check of the shown document now holds with and without Markdown.
- The tests: `test_work_plan` 97, `test_agent_work` 159, `test_assistant_work` 136,
  each with and without Markdown, `test_part_clicks(other examples)` 220 pass and
  64 broken, and `test_catalog_clicks(research, assistant, conversation, task,
  workflow)` 72 pass and 30 broken; all with 0 fail and 0 error. In the first run the
  worker of the catalog part got a signal 15 from outside the supervisor while it
  compiled, with no memory kill in the log of the system; the part alone passes.
- The fast parts of omnet-julia against the branch: the first run stopped at the
  load, where the precompile of `OmnetPresentationExample` took the 9 GB of the job.
  With 16 GB: 265 parts, 264 done, 42,895 pass, 0 fail, 0 error, and one timeout,
  `OmnetIde/test_ide_window_workload`, which waited more than 600 s for a quiet
  window after many parts ran in the same worker (101 s on a record of `main`).
  The part alone passes in 190 s, and its record matches the record of `main`. The
  run before the land checks it again.
- The second land run, on d9987e424 over `main` 59c31c48a, in 1 h 36 min: 797
  parts, 794 done, 3,566,455 pass, 0 fail, 0 error, 3,820 broken. Three parts did
  not end: `test_window_frame_guards` and `test_file_workloads` crashed, and
  `test_application` timed out. The worker of each got a signal 15 from outside the
  supervisor; the worker of `test_application` then stopped in its exit
  (`jl_exit_thread0_cb`) until the limit of 600 s. Each of the three opens a window.
  The land runs of another branch on the same evening (`commands-land`,
  `commands-land2`) lost the same kind of parts to a signal 15, while jobs of other
  sessions held up to 33 GB of the 48 GB.
- The three parts again in fresh workers: all done, 492 pass, 0 fail, 0 error, 9
  broken. `test_window_frame_guards` 36 pass in 190 s, `test_application` 425 pass
  in 351 s, and `test_file_workloads` 31 pass in 252 s, after its first worker went
  past its memory limit; its new worker peaks at 4.1 GB, and the record of `main`
  at 7.7 GB.
- The fast parts of omnet-julia, on b8e3fdfaa over omnet `main` 22c3b2cc7, against
  the branch: 265 parts, all done, 43,035 pass, 0 fail, 0 error, 267 broken, in 51
  min. `OmnetIde/test_ide_window_workload` passes in 106 s. Each part has the
  broken count of the record of omnet `main` but `test_task_group_pane`, 11 against
  10, with one more pass: its loop counts one pass and one broken check each time it
  sees the group run, and other records give 8 to 12. The first try stopped at the
  load, because the manifest of `environment/all` of the omnet worktree, which git
  does not track, did not hold `ProjecturedMermaid` of `main`; the manifest of the
  main checkout of omnet-julia replaced it.
- The land (2026-11-30): the owner said "yes, land both". `main` of projectured-julia
  went from 59c31c48a to 23a349a16, and `main` of omnet-julia from 22c3b2cc7 to
  b8e3fdfaa, each by a fast-forward. The owner pushed both. Another session pushed
  49b6e82e1 on top six minutes later, which stopped the CI run of 23a349a16; the CI
  run of 49b6e82e1 holds this work.
- The calls after the land, recorded against 59c31c48a in 15 min on 8 cores:
  `ProjecturedKernelTest` 4,798 calls, `ProjecturedResearchTest` 4,247 and
  `ProjecturedWorkflowTest` 2,752, in a commit of their own. omnet-julia records no
  list for the change of one file of its result view.

## Risks

1. **A reader that routes a key by the selection of the list document of a layout**
   (D3). The tests of the keys show it; that list document then gets its paths by
   D1, and the step records it here.
2. **A widget that a step forgets.** The check of D6 finds it.
3. **The work can grow past the steps.** The twelve printers and their helpers make
   about 120 widgets. The steps change only these printers, their helpers, the
   outline module with its four callers and the one call of omnet-julia. Any other
   place stops the work with a question.
4. **A widget at two places.** The walk wired a widget once, from the first parent it
   met. A widget that a printer puts at two places gets the paths of the last
   wiring. The step that meets one records it here.

## Not in this plan

- The paused plan "a print that no paint reaches can go", which goes on after this
  plan lands.
- The other reads of a cell at the print that the rules of the owner forbid; the
  paused plan handles the ones that its measurement names.

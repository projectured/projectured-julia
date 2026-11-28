# A printer wires each widget where it makes it

**Status:** approved by the owner on 2026-11-28 ("yes"), in work. The owner asked for it on 2026-11-28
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
2. **The settings:** `SettingsToWidget` and `SettingsGroupToWidget`, which share
   `_make_group_grid`. Tests: `SettingsTest.jl`, `SettingsTabTest.jl`.
3. **The appearance:** `AppearanceToWidget` (`_follow_tab_paths!`,
   `_follow_section_body_paths!`) and `AppearancePartToWidget`, which share the
   bodies and the controls. Tests: `AppearanceTabTest.jl`.
4. **The object widget:** `ObjectToWidget`, with D5. Tests: `ObjectToWidgetTest.jl`,
   `ObjectFieldToWidgetTest.jl`, `ChartProjectionTest.jl`.
5. **The choice list and the URL view:** `WidgetChoiceListToWidget`, whose column
   makes its children in a computation (D4), and `UrlViewToWidget`. Tests:
   `WidgetMenuKeysTest.jl`, `InsertionChoicesTest.jl`, `ContextMenuWindowTest.jl`,
   `LinkTest.jl`.
6. **The work pages:** `AgentWorkToWidget` and `AssistantWorkToWidget`, with the
   cards, the lines of a summary and the notices (D4), and `WorkPlanToWidget` and
   `WorkPlanStepToWidget`. Tests: `AgentWorkTest.jl`, `AssistantWorkTest.jl`, the
   tests of the work plan.
7. **The outline:** `route_outline_paths!` wires the root, and the outline wires each
   part where it makes it. Its four callers follow. If the outline needs a change
   outside the outline module and its four callers, the step records it here and
   asks. Tests: the tests of the outline, the workflow and the research.
8. **The walk goes.** Remove `set_output_tree_path_computations!`, the walk
   `_set_child_path_computations!` and its export; change the call of omnet-julia
   (D7). Update the selection guide (the rule, with `set_child_path_computations!`),
   `mouse-target.md`, `settingsmanaging.md` and the guides of the changed printers,
   and add the line of D8 to the release plan.
9. **The check before the land.** Run all the parts in the worktree, as "Main is
   green" in `CLAUDE.md` says, and the fast parts of omnet-julia against the branch.
   Record the calls of each test package whose files the land changes, after the
   land. Then ask the owner to land, with the list of the markers. After the land,
   the paused plan goes on.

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

# A proof replaces what a sweep repeats

Status: PROPOSED, an outline, with approved parts. The owner made the decisions of §7.1. The
design of the template engine as rules (§11, step 5 of §8) is approved and done; it is on `main`
since 2026-12-07. The owner approved on 2026-12-08: step 1, the drop of step 3, and step 2 ("yes,
approved, drop step 3 and start step 2"), and the fix of fault 1 of §4.1 ("yes, fix fault 1 on this
branch"). Steps 1 and 2 are done, and fault 1 is fixed; they are on `main` since 2026-12-08. The owner
then approved the first part of step 6: "yes, write the check and report the list". It is done (§4.5).
The owner then approved the fix of cause A of §4.5 in its nine projections. It is done, and it is on
`main` since 2026-12-09. The owner then approved the fix of cause D: "yes, fix cause D on a new branch.
yes, elements should be mapped to elements if possible". It is done on the branch `element-to-element`.
The other proposed decisions, the other steps of §8 and the fix of each other cause of §4.5 wait for the
owner.

## 1. The purpose

The owner, 2026-12-01: "My goal with this is that the code behaves correctly and the tests
framework runs faster because the proof runs faster then the tests."

A sweep checks one law at each place of each example. Many of those checks run the same code
with other data. When the law is established once for that code, the sweep needs one check for
each place, or one check for each kind of place.

When this plan is done:

- Each law of §4 is established once: by a proof, or by a test of the one piece of code that
  makes the law true for each projection.
- Each sweep of §5 runs only the checks that the law does not cover.
- A run of the sweeps as they are today stays possible. It measures what the smaller sweeps miss.

This plan is an outline. It names the laws, the parts and the tools. It does not yet give the
exact statement of a law or the size of a step.

## 2. The words of this plan

- **Sweep.** A part that runs one driver over each example of a list, such as
  `test_position_navigations()` over `examples`.
- **Law.** A statement that holds for every document, every position or every event.
- **Proof.** A check by a program that a law holds for all values, and not only for the values of
  the examples. §6 lists the tools.
- **Generator.** One piece of code that makes both directions of each instance from one
  description. `@projection_template` is the generator of the template projections.
- **Local check.** A test of one projection alone, with stand-ins for its children that keep the
  law.
- **Model.** A copy of a function in the language of a proof tool, written by hand.
- **Combination.** A parent projection, a child projection of it, and the count of the children
  of the parent as one of three classes: none, one, more than one.
- **Cover.** A smallest set of examples that reaches each combination that the whole list
  reaches.

## 3. What exists

Read on 2026-12-01 in a cloud session that has no Julia. That session measured no time of a
part. Each time of this plan comes from the table of 2026-09-25 in
[testing-guide.md](../../documentation/guide/testing-guide.md), "The time and the memory of each
part".

- **The sweeps are a large share.** Nine sweeps over `examples` take 21 to 22 minutes of the 70
  to 72 minutes that the 82 parts take in sum. `test_catalog()` takes 9 to 11 minutes more.
- **The share of run time is not known.** The guide says that most of the time of a part was
  compile before the test packages recorded their calls. The table can be older than those
  records. The column `compile_seconds` of the record of `main` gives the share.
- **Most checks of navigation rest on one law.** It is the round trip of the reference maps
  (§4.1). The recursion contract of
  [projection-system.md](../../documentation/package/kernel/projection-system.md) gives the
  induction: each level maps its own step and gives the tail to the child.
- **The template is a generator, and its engine is not proved.** 217 projections are written
  with `@projection_template`. The engine, `source/kernel/projection/ProjectionTemplate.jl`, has
  seven kinds of wiring. Each kind has a `_map_forward` and a `_map_backward` method, and a
  person wrote the two apart. So the law of the 217 projections is the law of that one file, and
  nothing establishes it there.
- **Other pairs are written by hand.** A count by `grep` gives about 340 forward and about 310
  backward methods in `source/`. `source/platform/projection/generic/Reversing.jl` is a small
  one.
- **Two sweeps assert less than a third one.** `test_printers()`, `test_readers()` and
  `test_repls()` walk the same list, `examples`. The guide says that `test_repl` is strictly
  stronger than `test_reader`, and its cycle prints and walks the output. `test_repls()` skips
  the examples `focusing` and `xml`.
- **One semantics has two implementations.** `test/kernel/reference/ReferenceRulesTest.jl`
  (1192 lines) keeps the compiled matcher of `@reference_case` and the interpreted matcher of
  `ReferenceRules` in step.
- **The catalog and the examples run the same four drivers.** `CATALOG_TESTERS` of
  `test/platform/editor/CatalogRunner.jl` is `test_printer`, `test_reader`, `test_repl` and
  `test_position_navigation`. The sweeps of `examples` run the same four. So a projection of a
  plain example, such as `json`, runs under each driver in both lists.
- **The variants of an atom hold each other.** The printer, the reader and the repl driver run
  on each variant of an atom. The guide says that the catalog finds the single step projection,
  then one to `:text`, then one to `:graphics`. So the projection of the atom runs for each
  variant, and the later stages run once for each atom.
- **Neither list holds the other.** The catalog has an atom for each type that has a printer,
  and `test_catalog_coverage` guards that. A compound atom has one child, such as
  `JsonArray(JsonNumber(1))`, so its print has no separator. Only the examples reach a
  separator, a deeper nesting, and the generic projections such as `reversing`, `filtering`
  and `lazy`. Five drivers run only on `examples`.
- **Nothing measures the overlap.** Twelve names of `examples` start with `json`, eight with
  `chart` and six with `formula`. Their pipelines are not compared.
- **The time of 2026-12-03 (read on 2026-12-04).** The record of a run of all the parts with
  the recorded calls (`d04691e117c3`, before the fix "a reference that does not reach throws
  nothing"): 804 parts, 280 minutes in sum, 164 of them compile. The run of the checks, which
  alone a proof can remove, is the time less the compile:

  | Part | Minutes | Compile | Run of the checks |
  |---|---|---|---|
  | `test_catalog_clicks` (8 parts) | 86.4 | 31.9 | 54.5 |
  | `test_part_clicks` (5 parts) | 32.3 | 9.7 | 22.6 |
  | `test_export_collisions` | 29.5 | 29.4 | 0.0 |
  | `test_catalog` | 16.3 | 15.3 | 1.1 |
  | `test_history_sweep` | 5.7 | 0.4 | 5.3 |
  | `test_tree_navigations` | 4.8 | 0.5 | 4.3 |
  | `test_repls` | 3.2 | 2.3 | 0.9 |
  | `test_position_navigations` | 2.7 | 0.6 | 2.1 |
  | `test_printers` | 1.7 | 1.6 | 0.1 |

  So the click sweeps are the largest run of checks, 77 minutes, and the sweeps of the table of
  §5 take a few minutes each now. A click walk presses a plain click, an Alt+click, an Alt+double
  click and a move at the centre of each element that an atom draws, at most 200, and each press
  goes through the whole editor. Each answer rests on three pieces of code that are the same for
  each element: the hit test (a point gives an element), the backward map (§4.1: an element
  gives the part that printed it) and the rule of the gesture. The run of all the parts at
  `"none"` on 2026-12-03 gave the click sweeps 144 minutes, 55 of them compile.
- **The time of 2026-12-07 (step 1 of §8, read on 2026-12-08).** The full record of `main` on the
  Julia of the compiler server (`604fee1fe139`, 1.14.0-beta2.37): 805 parts, 13 801 s in sum,
  11 287 s of them compile (82 %) and 2 514 s run of the checks. The run was in a worktree, where
  the packages compile with no recorded calls; in the main checkout the share of the compile can
  be lower, and it is not measured. The sums are sums over the parts. The job ran several workers
  and took 53 min 38 s.

  | Part | Total (s) | Compile (s) | Run of the checks (s) |
  |---|---|---|---|
  | `test_catalog_clicks` (8 parts) | 1401 | 963 | 438 |
  | `test_part_clicks` (5 parts) | 634 | 222 | 412 |
  | `test_tree_navigations` | 307 | 30 | 276 |
  | `test_position_navigations` | 163 | 30 | 133 |
  | `test_text_navigation_invariants_all` | 76 | 13 | 64 |
  | `test_repls` | 66 | 23 | 44 |
  | `test_catalog` | 665 | 628 | 36 |
  | `test_click_roundtrips` | 82 | 49 | 33 |
  | `test_typeins` | 46 | 14 | 32 |
  | `test_application` | 282 | 253 | 28 |
  | `test_natural_renders_every_atom` | 291 | 268 | 24 |
  | `test_history_sweep` | 163 | 154 | 8 |
  | `test_domain_examples` | 289 | 280 | 8 |
  | `test_evaluator_toplevel` | 43 | 35 | 8 |
  | `test_printers` | 141 | 134 | 8 |
  | `test_mouse_clicks` | 22 | 17 | 5 |
  | `test_readers` | 24 | 22 | 2 |
  | `test_natural_round_trips_every_atom` | 116 | 115 | 1 |

  The part that compiles a method first pays for it, so the compile time of a part depends on the
  parts that ran before it in its worker. A part that a run drops gives back its run of the
  checks, and only the compile that no other part needs.
- **One experiment ran.** The appendix gives it. Z3 decided ten claims on the box functions of
  `source/backend/sdl/SdlBackend.jl` in 0.14 s. It proved nine and refuted one.

## 4. The laws

The statement of §4.1 is exact since 2026-12-08 (step 2 of §8). The three others are sketches.

### 4.1 The round trip of the reference maps

The first sketch was: the backward map of the forward image of `r` gives `r`, for each `r` that
has an image. The measure below shows that this is false for a stage that prints text, and that it
has no meaning for a stage that draws graphics. The exact statement:

**The words.**

- `F(r)` is `map_reference_forward(p, m, r)` and `B(o)` is `map_reference_backward(p, m, o)`, for
  one stage: a projection `p` and one IO map `m` of it. `r` is a reference in the input of the
  stage, and `o` is a reference in its output.
- `a ≅ b`: the two references have the same steps when the node types are dropped, also in the path
  inside an introduced step. The direction of a range counts. `strip_reference_types` alone does not
  drop the types inside an introduced step. The law assumes that `F` and `B` give equal answers for
  equal references.
- **An image** of `r` is an answer `F(r)` that is not `nothing`.
- **A drawing** is an image that says only where to paint: a band of a text
  (`TextSpanReferenceStep`, `▢(s:e)`), and each reference into a graphics document. No reader gives
  a drawing to `B`. From the screen, `B` gets a point. Each other image is **a place**.
- **A document stage** is a stage whose output is no graphics document. The law is for document
  stages. For a graphics stage, §4.3 takes its part: the point in, the part out, and the drawn node
  of that part holds the point.

**The law.** For each document stage:

1. **The image stays.** When `F(r)` is a place, `B(F(r))` has an answer `r′`, and `F(r′) ≅ F(r)`.
2. **An answer comes back.** When `B(o)` has an answer `r`, `r` has an image. When that image is a
   place, `B(F(r)) ≅ r`.

An image names a part of the output, and an answer names a part of the input, or an introduced part.
The words above say this, and the first measure did not check it. Two maps that give each reference
back unchanged keep both laws and break this condition (§4.5).

`r` is **canonical** in a stage when `B(F(r)) ≅ r`. So `B` gives only canonical references, or
references whose image is a drawing. A reference that is not canonical has the same image as a
canonical one: the same caret has two names. In a template each reference with an image is
canonical: that is the stronger statement of §11.5, and it follows from the pairs.

**The introduced step** has no rule of its own. A reference `x‹p, q›` that `B` gives is a canonical
reference. `F` maps the steps of `x`, takes the introduced step off, and puts `q` after them (law 2).

**The join of a chain.** The two laws of each stage do not give the laws of the chain. They do when
the join keeps one more condition, for each `r` that has an image in the chain and for each answer
`r` of the backward map of the chain:

3. **The join.** The image `F₁(r)` has an image in the next stage. When that image is a place,
   `F₁(r)` is canonical in the next stage.

The proof, for two stages. Law 1: let `s = F₁(r)` and `o = F₂(s)`. By the join, `B₂(o) ≅ s`, so
`B₁(B₂(o)) ≅ B₁(F₁(r)) = r′`, and by law 1 of the first stage `F₁(r′) ≅ s`, so `F₂(F₁(r′)) ≅ o`.
Law 2: let `r = B₁(B₂(o))` and `s = F₁(r)`, which is there by law 2 of the first stage. By the join,
`B₂(F₂(s)) ≅ s`, and `B₁(s) ≅ r` by law 2 of the first stage. A chain of more stages follows by
induction.

**The references with no image.** The law says nothing about them in the forward direction. The
measure gives these kinds:

- A list as a whole, such as `.entries`: the `CellVector` is no part that a gesture names.
- A field that the stage does not print, or prints in another form or at another node, and each
  place below it: the `.url` of a rendered link, or the name of the target state in a transition of
  a state machine.
- A long name of a place that has a shorter one: `.value.elements[1].elements[1].content{0}` of a
  text value, whose name is `.value{0}`.
- A part that is not shown: the separator of a node with no separator printed, or a child of a
  folded node.
- The whole input `∅` of some maps by hand. That is a gap of those maps and not a kind of reference
  (fault 3 below).

**The measure (2026-12-08).** A script printed each of the 142 examples and the 1,268 atoms of the
catalog, took each IO map with no graphics output, at most 6 for each projection type in an example
and 3 in an atom, and at most 40 carets and 40 whole nodes of its input and of its output (20 in an
atom), and put each answer of `F` and `B` in a class. The IO maps are of 259 projections. So this is
a sample, and it proves no law. Two projections, `FilteredTextToText` and `HighlightedTextToText`,
throw in their atoms, because an atom prints them with no recursion; the measure does not count that
as a fault.

| What | Count |
|---|---|
| input references with a place as image that come back as themselves | 56 527 |
| input references that come back as another name with the same image | 3 841 |
| input references that come back with another image (against law 1) | 46, in `PivotTableToWidget` |
| output references whose answer has the same output reference as image | 65 186 |
| output references whose answer has another output reference as image, and is stable | 40 668 |
| output references whose answer has no image (against law 2) | 391 |

In 229 of the 259 projections each image in the sample is canonical. The other names of one place
come from `SyntaxCompoundToText` and `SyntaxLeafToText`, from `DocumentTreeToWidgetTree`, from
`FilteredTextToText`, and from the conversation maps, which name a whole part for each place in it.
In the chains that end in a text, 1 882 carets of the documents are canonical and 136 are not, and
each of the 13 712 carets of the texts gives a stable answer.

**The faults that the measure found.** None of them comes from the template engine. Fault 1 and the
first half of fault 4 are fixed. The other fixes wait for the owner.

1. **The end of a token is not canonical, and typing there does nothing. Fixed 2026-12-08, see "The
   fix of fault 1" below.** When a printed delimiter
   follows a token with no closing quote, the caret at the end of the token and the caret at the
   start of the delimiter have one offset in the text. `SyntaxCompoundToText` gives the delimiter.
   `SyntaxLeafToText` gives the value in the same case, with a comment that says why. Checked with
   keys in the pipeline of the catalog, not in the running application: in `xml/element/graphics`,
   Right from `.tag{2}` gives `‹.children[2].close{0}›`, and a typed `x` there gives no operation.
   The same `x` at `.tag{3}`, which draws the same caret, gives an insert. Markdown, math and Julia
   atoms do the same. Of 39 such pairs of names in the catalog, a typed `x` gives another answer in
   24, and Backspace and Delete give the same answer in all 39. The sweep `test_typeins` does not
   find it, because it sets the caret by the name in the document.
2. **Eleven projections give an answer that has no image** (against law 2):
   `MarkdownStyledTextToSyntaxLeaf`, `RstStyledTextToSyntaxLeaf` and `MarkedTextToText`, whose `B`
   has an arm for the whole and whose `F` has none; `ConversationTurnToWidgetComposite`,
   `ConversationConversationToWidgetComposite`, `ConversationComposerToWidget`,
   `AssistantToWidgetSplitPane`, `AssistantWorkToWidget`, `WorkPlanToWidget`, `ObjectToWidget` and
   `PivotTableToWidget`. Nine more Markdown nodes lose a place only through the first one.
   `PivotTableToWidget` is also the one that breaks law 1.
3. **The whole input has no image in the maps by hand of the math and the book domain:** the
   assignment, the binary operation and the parentheses, and the book, the chapter and the list.
   `B` of the whole output gives the introduced step `‹∅›` there. The laws hold, but a selection
   `∅` of such a node draws nothing.
4. **Two maps throw** "under-typed @reference": the forward map of the example `formula_report` at
   `.elements[3].formulas[2].name{1}`, in its graphics stage, and the backward map of the example
   `files` at a whole span of a line, such as `.elements[3].elements[1]`. The first one is fixed with
   fault 1: the name of a formula now has the map of a math variable, which takes a path with no
   types. The second one is open.

**The fix of fault 1 (2026-12-08).** A caret at the edge of a value is on the value.

- **The text stage.** Where a value ends and a delimiter, a separator or a break starts,
  `SyntaxCompoundToText` asks the children that touch the caret, the nearest child first, and gives
  the caret on the value. Where two values meet, the caret stays at the start of the second one. The
  forward map did not change. An Alt+double click on a printed character must still select the node
  that drew it, so that click has a map of its own, `_map_character_backward`.
- **The domains.** The text stage can not tell a fixed text from a token when a domain prints both as
  the value of a leaf. So a domain prints a fixed text that can follow a token as a delimiter or a
  separator. Math changed in most of its templates, Mermaid in three (the arrow of a message, the
  arrow of a transition, the `end` of a subgraph) and the state machines in two (the default value
  of a variable, the initial state of a machine). The alternative was a mark on a leaf that the
  domain printed. It is a new mechanism, and the nodes with delimiters exist already.
- **Julia did not change.** It prints `.`, `::`, `:` and `...` as leaves after a name, but no name of
  Julia code takes a typed character, so no character is lost there.
- **The click test changed.** `test_part_click` asked that the caret of a click is inside the part
  that drew the character. On the left half of the `)` of `(a)` the caret is now at the end of `a`,
  so the test accepts a caret at an edge of the pressed text. A new part of the platform suite,
  `test_syntax_part_click`, presses each character of `f(a = b)`. Only the sweeps of the umbrella
  package found this.

| The measure over the examples and the catalog | Before | After |
|---|---|---|
| carets of the catalog with a second name, in a chain that ends in a text | 39 | 0 |
| of these, carets where a typed `x` is lost at the second name | 24 | 0 |
| carets of the documents in the sample that are not canonical in such a chain | 136 of 2 018 | 12 of 2 058 |

The 12 carets are places where two texts of a Markdown paragraph meet. Both names take a typed
character, so the join condition fails there with no harm. A proof of the join must state this case.

### 4.2 The splice of a text

An insert, a backspace and a delete at the boundary `k` of a string of length `n` give the
expected string and the expected caret, for each `k` and each `n`.

### 4.3 The hit test inverts the layout of a text

A click inside the cell of a character gives a caret in that cell or beside it. The statement
needs an assumption on the font: each glyph has a positive advance.

### 4.4 The carets of a text are a line

A step to the right and a step to the left are inverse, away from the two ends. The statement
must name the caret at a line boundary, where one logical caret has two places.

### 4.5 The check of the round trip, and what it found (step 6, 2026-12-08)

[ReferenceRoundTripTest.jl](../../test/platform/projection/ReferenceRoundTripTest.jl) holds the check,
`find_reference_round_trip_faults(iomap)`, and its tester, `test_reference_round_trip(example)`. It
takes the IO maps of one print, at most 20 of each projection type, and tries the laws of §4.1 on each
document stage: each caret, each text as a range in both directions, and each whole part, at most 100
of each kind. The form:

- **Real children, no stand-ins.** The check asks each IO map below a fault for the same fault at the
  rest of the path, and it reports only the IO map that makes the fault. So the nine Markdown nodes
  that only give the fault of a text are not in the list.
- **No suite runs it over the examples.** It would fail today. The test of the check,
  `test_reference_round_trip_check`, has maps that are wrong on purpose, and it is in the platform
  suite. The check replaces `walk_reference_roundtrip`, which no test ran.
- **The time.** The check itself, with its compile time, took 71 s over the 142 examples, 125 s over
  1 264 documents of the catalog, and 279 s over 416 app variants. One app variant, the appearance
  page, took 136 s of the last number. That job needed 8.2 GB.

**The faults.** The run was over the examples, the catalog and the app variants of the atoms. The check
reached 133 of the types with a map by hand as a document stage, and 357 projections with those of the
template. 31 projections break a law.

| Cause | Projections |
|---|---|
| A. The backward map gives the whole input, and the forward map has no image for it | `AssistantToWidgetSplitPane`, `ConversationComposerToWidget`, `ConversationConversationToWidgetComposite`, `ConversationTurnToWidgetComposite`, `MarkdownStyledTextToSyntaxLeaf`, `MarkedTextToText`, `RstStyledTextToSyntaxLeaf`, `SettingsToWidget`, `TerminalToWidget` |
| B. The forward map gives the whole output, and the backward map has no answer for it. For the two lists, the backward map has no answer for any reference | `CollectionListNodeToSyntax`, `SyntaxListToText`, `ResearchMapToGraph` |
| C. A map gives the rest of a path to a part that has no such field | `FileSystemFileToSyntaxLeaf` (it gives each reference back unchanged); by the template `JuliaDocstringToSyntaxNode`, `MarkdownCodeBlockToSyntaxNode`, `MermaidNodeToSyntaxLabel`, `MermaidStateToSyntaxLabel` (the long name of a place in a text of many lines, `.value.elements[1]…`); `ResearchItemToWidget`, `ResearchStudyToWidget`, `WorkflowEntryToWidget`, `WorkflowNodeToWidget` (the placeholder of a text field, `.title.placeholder{0}`) |
| D. The forward map writes a caret between two elements where the element belongs: `.children{0}` for `.children[1]` | `CollectionCellVectorToSyntax` |
| E. The forward map gives a place for a range in a separator, and the backward map declines it, as its comment says | `SyntaxCompoundToText` |
| F. The backward map gives a place of an embedded document that the forward map does not show | `AssistantWorkToWidget`, `WorkPlanToWidget`, `ObjectToWidget` |
| G. The forward map is finer than the backward map, so the image of the answer is another one | `PivotTableToWidget`, `RosterRowsToWidget`, `MermaidFlowchartToGraph`, `MermaidPieChartToChart`, `FileViewToWidget`, and `TerminalToWidget` for its input field |

Eleven of the 31 are fault 2 of §4.1: cause A without `SettingsToWidget` and `TerminalToWidget`, cause F,
and `PivotTableToWidget`. The open half of fault 4, the throw in
the example `files`, comes from `FileSystemFileToSyntaxLeaf` of cause C: the text stage gives the path of
a whole file with no type at its end, the map of the file gives it back unchanged, and the map of the
directory refuses it. The other 19 projections are new.

**Cause A is fixed** (2026-12-08, the owner approved the nine projections). The whole node maps to the
whole output, as in about 20 other views; the settings view takes the default maps of the kernel. Each
of the nine projections has a check in the suite of its package that fails with the old map. The facts:

- **What a person sees.** A whole run of rendered Markdown or RST text shows its mark, in blue while the
  selection is live and in grey after that. It showed nothing before. In 28 documents no other
  drawing, no answer to a key and no pointer target changed.
- **The click test skipped eight documents** with the line "the document has no forward image": the six
  below, and the Markdown text and the RST text, which pass now. It finds 99 lines of failure in the
  six: `assistant` (36), `conversation_widget` (37), `conversation_editor` (2), `settings/settings` (15),
  `terminal/terminal` (8), and `assistant/assistant` (1, it draws no element). The fix does not make
  them: 159 points with four gestures give the same answers with the old map. By the word of the owner,
  17 marks of what the test finds there replace the 8 marks of no image.
- **What the new marks name.** The buttons of the settings have nothing to do, because the atom has no
  group and no file. The caret on the placeholder of an empty draft is at its start. The whole text of a
  draft shows no mark, which is a defect: `ConversationComposerToWidget` takes only a caret or a range of
  it. The marks of the conversation and of the assistant are not studied in detail.
- **Two more views had the fault**, and the check did not reach them: `AssistantToWidgetCard` and
  `SettingsGroupToWidget`. The owner approved the same change there, and it is done.
- `TerminalToWidget` still breaks law 1 for its input field, which is cause G.

**Cause D is fixed** (2026-12-09, approved by the owner, with the rule "elements should be mapped to
elements if possible"). `CollectionCellVectorToSyntax` maps element `j` of an array to
`ElementReferenceStep(j)` of the children of the syntax node, which is the range `{j-1:j}`, as about
eight other views do for an element. The backward map reads `children{s:_}`, so it needs no change. The
facts:

- **The fault.** With the caret `{j-1}`, a part of an element of an inner array had an image that names
  no part: `[2][2] -> .children{1}.children{1}`. A new testset of `test_introduced_part_round_trip`
  fails with the old map (3 failures) and passes with the new map.
- **What a person sees: no change.** Five examples print through the view: `collection`, `reversing`,
  `filtering`, `searching` and `sorting`. No catalog atom does; five natural variants of text atoms do
  not print, also in an editor, and they hold no array. In each of the five examples, the marks, the
  answers to five keys, the answers to a click and an Alt+click, and the pointer targets are the same
  with both maps (2990 lines). A control shows that the old map was in use in that pass, and that the
  mark of a whole element is the same box with both maps.

**What the check does not reach.** 74 entries of the method table are in no print of the run: 28
projections that compose others or wrap the window, 3 that give graphics or an image file, 13 of the
databases and the data frames, and 30 others, such as the panes, the Git views, `TextFolding` and
`TextFirstLine`. 65 more types print only graphics, where the laws do not apply. 19 variants
of 12 atoms do not print alone, such as a text with no recursion, so the check can not run on them.

## 5. The parts and the estimate

**What the record of 2026-12-07 leaves of this table (step 1 of §8).** The estimate below
assumes that the run time of a part is most of its time. That is wrong for most parts (§3), so a
part can win at most its run of the checks:

- The parts that stay, with their run of the checks: the click sweeps `test_catalog_clicks` and
  `test_part_clicks` (850 s, no estimate below), the three navigation sweeps
  `test_tree_navigations`, `test_position_navigations` and
  `test_text_navigation_invariants_all` (473 s), and then `test_repls`, `test_catalog`,
  `test_click_roundtrips` and `test_typeins` (32 to 44 s each).
- The parts that go, because their run of the checks is 8 s or less: `test_printers`,
  `test_readers`, `test_domain_examples`, `test_mouse_clicks`, `test_evaluator_toplevel` and
  `test_natural_round_trips_every_atom`.

The table of 2026-12-01: the column "After" is a judgment from what each part asserts. It is not
a measurement.

| Part | Now (s) | Technique | After (s) | Confidence |
|---|---|---|---|---|
| `test_catalog` | 556–666 | A, B, H | 300–450 | low |
| `test_position_navigations` | 379–392 | A, H | 60–130 | medium |
| `test_platform` | 250–365 | case by case | no estimate | |
| `test_typeins` | 175–212 | C | 45–70 | medium |
| `test_application` | 158–174 | none | the same | |
| `test_text_navigation_invariants_all` | 128–150 | A, F | 20–40 | medium to low |
| `test_repls` | 129–149 | D, H | 50–80 | low |
| `test_natural_renders_every_atom` | 110–146 | none | the same | |
| `test_natural_round_trips_every_atom` | 80–117 | G | no estimate | |
| `test_evaluator_toplevel` | 58–101 | none | the same | |
| `test_kernel` | 91–99 | G | no estimate | |
| `test_click_roundtrips` | 90–99 | E, A | 25–40 | low to medium |
| `test_readers` | 88–95 | B | about 5 | medium to high |
| `test_tree_navigations` | 90–93 | A | 20–40 | low to medium |
| `test_domain_examples` | 83–93 | B, when the lists overlap | not checked | |
| `test_printers` | 83–86 | B | about 5 | medium to high |
| `test_sql`, `test_projections`, `test_chart`, `test_graph` | 34–82 each | not studied | | |
| `test_mouse_clicks` | 71–72 | E | 20–35 | low |

The ten parts with an estimate take about 32 minutes in sum now, and 9 to 15 minutes after.
The other 61 parts take less than 60 s each, and this plan did not study them. No estimate
counts technique H, because its step measures the overlap first.

The techniques:

- **A, the round trip.** Establish §4.1 for the engine of the templates, and for each pair by
  hand with a local check. A sweep then checks each position once. It does not try each key from
  each state with a new print.
- **B, implied.** Do not run a sweep that asserts less than another sweep of the same list. Run
  it when the stronger sweep fails, to name the fault. This needs no proof.
- **C, the splice.** Establish §4.2 once. A sweep then types only at the two ends of each
  string.
- **D, the classes of the events.** Group the events by the gesture bindings, and send one event
  of each group. This is a smaller test, not a proof that no event throws.
- **E, the geometry.** Establish §4.3. A sweep then clicks once in each run of a text.
- **F, the line of the carets.** Establish §4.4 on the text document. The walks to the right and
  to the left then run on the few examples that have a line boundary.
- **G, one description.** Make both sides from one description: the printer and the parser of a
  format from one grammar, and one of the two matchers from the other. The test of the two
  sides against each other is then not needed.
- **H, the cover.** Measure the overlap of the catalog and the examples in two ways. By lines:
  the coverage map gives each line that a sweep of `examples` executes and `test_catalog()`
  does not. Those lines are not redundant, so this is an upper bound of the overlap. By
  combinations: a walk of the IO map of each example collects its combinations, and a greedy
  choice gives a cover. The four drivers that both lists run then run on the catalog and on the
  cover. The same walk lists each combination that no example reaches. This needs no law, and
  it asserts less than today: a fault that needs three levels is outside the measure. D4
  measures what that costs.

## 6. The tools

- **A solver for integers**, such as Z3. It proves a claim on integers and boxes for all values.
  It reads a model. From Julia: the packages `Z3.jl` and `Satisfiability.jl`, not tried here.
- **A proof assistant**, such as Lean 4, Rocq or Isabelle, or the verifier Dafny. It proves a law
  by induction, such as §4.1. It reads a model, so a test must tie the model to the code.
- **The compiler of Julia**: `Base.infer_effects`, `@inferred`, and the package JET.jl. It proves
  that a call throws nothing, for given argument types. The vectors of `Any` and the closures of
  the cells can defeat it. Not tried here.
- **A generator.** It is no proof. It moves the law of each instance to the law of one piece of
  code. Three things stay open after it: the generator is right, each instance keeps the
  conditions of the generator, and no instance goes around it.

## 7. Decisions

### 7.1 Decisions of the owner

The owner, 2026-12-01, on the two questions that this plan asked: "Yes to both, add them as
decisions".

- **O1.** A compound atom has three forms where its type allows each count: no child, one
  child, two children. The catalog then reaches the separators, and the cover of the examples
  is smaller. The catalog has more examples after this, so `test_catalog()` takes longer until
  O2 and the cover make it smaller.
- **O2.** Each of the printer, the reader and the repl driver runs on one variant of an atom,
  when the measure by lines shows that the other variants reach no other line. A variant that
  reaches a line of its own keeps its run.
- **O3. A proof reads only the Julia code.** The owner, 2026-12-04, on question 1 of §9: "Only
  the Julia code". So no proof reads a copy of the code that a person wrote, and a solver or a
  proof assistant on such a model is not a tool of this plan. The tools are the compiler of
  Julia (types and effects), a run of the Julia code itself, and construction: one description
  that gives both directions, so that the law holds by how the code is built (technique G, and
  question 2 of §9).
- **O4. The template engine is designed again as rules of step pairs.** The owner, 2026-12-04, on
  question 2 of §9: "Yes, redesign". Each kind of wiring is a set of pairs of step patterns, an
  input side and an output side. One `match` and one `build` make both directions:
  `map_forward = build(output, match(input, reference))`, and the backward map the other way. So
  the round trip of each rule rests on one fact of those two functions,
  `match(p, build(p, rest)) == rest`, and a test can try each kind of step and each short path.
  Two answers of the owner came with it:
  - The introduced parts are a pair too, as the owner said: the backward map wraps an output
    place that no input printed in the step of the projection (`make_introduced_reference`), and
    the forward map takes the step off again. It is the last pair of a wiring: it takes each
    output place that no other pair takes.
  - The speed: the rules are read at run time, as the wirings of today are (the leaf map makes
    `String(w.bound_field)` at each call). One concrete type of pattern keeps the loop compiled
    one time for all projections. A rule in a type or generated code for each rule would compile
    once for each projection, and compile is 59 % of the time of the tests. The plan measures
    each map call of the examples before and after, with the bar "not slower than today".

### 7.2 Proposed decisions

- **D1.** Technique B is the first step. It needs no law and no tool. **Dropped** 2026-12-08 with
  step 3 of §8: the two sweeps that it removes have 10 s of run in sum.
- **D2.** The first law is §4.1, for the engine: all seven wirings by the rules of §11.
- **D3.** A sweep becomes smaller only after its law is established. Before that, the smaller
  sweep asserts less than the sweep of today.
- **D4.** The sweeps of today stay as parts that no land runs. A run of all of them, at times,
  lists each fault that a smaller sweep missed.
- **D5.** A static guard lists each pair of reference maps that no generator makes, so a new pair
  by hand gets a local check.
- **D6.** One composed example for each domain stays in each sweep. It shows that the macro uses
  the generator and that the model matches the code.
- **D7.** The measure of technique H comes before a change of a list. No example leaves a sweep
  on a guess.

## 8. Steps

1. Read the record of `main` and write the run time and the compile time of each part of §5 into
   this plan. Drop a part whose run time is small. **Done 2026-12-08** (§3, §5).
2. Write the law of §4.1 exactly, with the references that have no image. **Done 2026-12-08**: §4.1
   has two laws for a stage and a condition for the join of a chain, the kinds of references with no
   image, the measure, and the faults that it found.
3. ~~Apply technique B to `test_printers()` and `test_readers()`.~~ **Dropped 2026-12-08** by the
   word of the owner ("drop step 3"): the run of their checks is 8 s and 2 s.
4. Add the forms of O1 to the compound atoms. Then measure the overlap of the catalog and the
   examples, by lines and by combinations: technique H. Write the cover, and each combination
   that no example reaches, into this plan. Apply O2 to each variant that the measure by lines
   allows. Then run the four shared drivers on the catalog and on the cover.
5. Establish §4.1 for the engine by its design as rules: the steps of §11.6. The answers O3 and
   O4 replace the choice of a tool, and the rules cover the seven wirings at once.
6. Write the local check, and run it on each pair by hand. **The check is written, and it ran
   2026-12-08** (§4.5). Causes A and D are fixed. Three parts wait for the owner: the fix of each cause B, C, E, F and G, a small document
   for the projections that the check does not reach, and the parts of the suites that run it.
7. Make the three navigation sweeps smaller: technique A.
8. Establish §4.2 and make `test_typeins()` smaller: technique C.
9. Establish §4.3 and §4.4, and make the click sweeps and the walks smaller: techniques E and F.
10. Decide on D and G after the measurements of the steps before.

## 9. Questions for the owner

1. Is a proof of a model enough, with a test that ties the model to the code? Or must the proof
   read the Julia code? The first answer allows a proof assistant. The second allows only the
   compiler and a run of the code on symbolic values. **Answered** 2026-12-04: only the Julia
   code (O3).
2. Can the engine and the pairs by hand be written again as rules that work in both directions,
   with one `match` and one `build` function? Then the law of each rule follows from one lemma on
   those two functions. **Answered** 2026-12-04 for the engine: yes (O4). The pairs by hand are
   not decided.
3. Are some wirings not symmetric by nature? The candidates are the introduced steps and the
   removal of the type checkpoints. **What step 2 found** (2026-12-08): the two candidates are
   symmetric in the sense of §4.1. Of 33 541 introduced references of the sample, 3 have no image,
   all in `PivotTableToWidget`, and the law compares references without their types. Two kinds of
   stage are not symmetric by nature: a stage that prints text, where one offset has two names, and
   a graphics stage, where `F` gives a drawn node and `B` takes a point.
4. Does a proof count for the test check of the audit of [SEALING.md](../../SEALING.md)?
   `ProjectionTemplate.jl` is not sealed. A proof of a sealed file stays valid while the seal
   holds.
5. Where does a proof tool run: on each machine, or only on GitHub?
6. When a caret at the end of a token and a caret at the start of a printed delimiter have one
   offset, which one does `SyntaxCompoundToText` give (§4.1, fault 1)? **Answered by the owner
   2026-12-08: the token** ("yes, fix fault 1 on this branch"), as `SyntaxLeafToText` does. The join
   condition then holds at such a place, and a typed character goes into the token that the user
   sees at the caret.

## 10. Not in this plan

- The checks that no law of §4 covers: a stale output (`test_reactivity()`), the memory, a time,
  a pixel of a native backend, and a scenario of the application.
- The selection of the parts by a change. That is the plan
  [a-change-runs-only-the-tests-that-it-reaches.md](a-change-runs-only-the-tests-that-it-reaches.md).
  That plan runs fewer parts. This plan makes a part smaller. Only the measure by lines of
  technique H needs the map of that plan.
- A fix for the finding of the appendix.

## 11. The design of the template engine as rules (O4)

Written 2026-12-04 after a reading of `source/kernel/projection/ProjectionTemplate.jl` (1,743
lines, not sealed: ⬜ in `SEALING.md`). The names of this section are proposals; the
implementation checks each against `naming-rules.md`.

### 11.1 The problem

The engine maps the references of 217 projections with seven kinds of wiring: `AtomicWiring`,
`NodeWiring`, `FixedNodeWiring`, `ConditionalNodeWiring`, `MixedNodeWiring`, `InlineWiring` and
`SectionsWiring`. Each kind has a `_map_forward` and a `_map_backward` method, about 480 lines in
sum, and a person wrote the two apart. Each must be the mirror of the other, and only the sweeps
check that. The reading found two places where the two are not mirrors (§11.4).

### 11.2 The form

- **A step pattern** is one concrete struct: a kind (`:field`, `:element`, `:range`), a field
  name for `:field`, and an index term for the two others: a constant or a variable.
- **A pair** has an input side and an output side, each a short list of step patterns, and a
  kind of rest: `:whole` (the rest must be empty), `:place` (empty, or a range in a text value),
  `:any`, or `:child` (the rest goes through the map of the child that the pair names: the
  recursion contract of
  [projection-system.md](../../documentation/package/kernel/projection-system.md)).
- **A relation** ties the index variables of the two sides: the same value, a shift by a count
  (the prefix of a mixed node), or a table (a field and the index of its non-empty section). Each
  relation has a function and its inverse.
- **A wiring** is a list of pairs, and after them the introduced pair: the output side takes any
  place, and the input side is the step of the projection that holds that place
  (`make_introduced_reference` and `find_introduced_path`). The list of a conditional node and
  the sections come from a cell, as today; the pairs come from a constructor for each kind.
- **The maps.** `match_steps(patterns, reference)` gives the values of the variables and the
  rest, or `nothing`. `build_steps(patterns, values, rest)` gives a reference. The forward map
  tries the pairs in order, and the first pair whose input side matches builds its output side,
  after the relation and the map of the rest. The backward map does the same with the sides and
  the relation turned around. Type steps are in no pattern: the match steps over them, and the
  finished path gets its types from the document by `annotate_reference_types`, as
  `_typed_generic` does today.
- **The speed.** The pairs are values that the maps read at run time, as the wirings are today.
  The patterns have one concrete type, so the loop compiles one time for all projections.

### 11.3 The seven wirings as pairs

Each wiring starts with the pair of the whole (empty ↔ empty) and ends with the introduced pair.
Between them:

| Wiring | Pairs (input ↔ output, kind of rest) |
|---|---|
| `AtomicWiring`, bound | `.bound` ↔ `.value`, `:place` |
| `AtomicWiring`, opaque | none |
| `NodeWiring` | `.coll[i]` ↔ `.children[i]`, `:child`; `.coll{s:e}` ↔ `.children{s:e}`, `:whole` (P-R1) |
| `FixedNodeWiring`, `ConditionalNodeWiring` | for slot `k`: a key `.f` ↔ `.children[k]`, `:whole`, and `.f` ↔ `.children[k].value`, `:any`; a delegated `.f` ↔ `.children[k]`, `:child`; a sub-node: its own pairs with `.children[k]` before their output side; an introduced slot: none |
| `MixedNodeWiring` | the slots of its prefix as above; `.coll[i]` ↔ `.children[n + i]`, `:child`, by a shift of `n` |
| `InlineWiring` | `.bound` ↔ `.children[b]`, `:whole`; `.bound` ↔ `.children[b].value`, `:any` |
| `SectionsWiring` | `.f` ↔ `.children[σ(f)]`, `:whole`; `.f[e]` ↔ `.children[σ(f)].children[e]`, `:child`, by the table `σ` |

### 11.4 Where the maps of today are not mirrors

- **P-R1, a range of a collection (approved 2026-12-04: "Yes, approve P-R1 and P-R2").** A node, a mixed node and a section take only the
  start of a range step: `after.head.start + 1`. So the caret between two elements
  (`.coll{k:k}`) and a range of several elements (`.coll{s:e}`) both map to the one element
  after `s`, and the backward map gives that element. The round trip fails for both. The pairs
  map a range to the same range of the output children, shifted for a mixed node: a position
  stays a position, and a range of three elements stays a range of three. A hand mapper does
  this already, for example `::FileSystemDirectory.elements{s:e}` in
  `source/platform/filesystem/FileSystemToSyntax.jl`. The sweeps show each caller that used the
  old answer.
- **P-R2, the type steps (approved 2026-12-04).** The forward maps add type steps and the backward maps of
  the nodes remove them (`_strip_checkpoints`). The pairs hold no type step (§11.2), and the law
  compares paths without types (§4.1).

### 11.5 Why the round trip then holds

For an input reference `r` that has an image, `backward(forward(r)) == r` follows from four
facts:

1. **`match_steps(p, build_steps(p, values, rest))` gives `values` and `rest`**, for each pattern
   `p`. The patterns have three kinds of step and two kinds of index term, and a path of a pair
   is at most four steps long, so a test can try every pattern and every value of a short
   range: a proof by enumeration that runs the Julia code.
2. **Each relation is a bijection.** The same value and a shift are; the table of the sections
   is one when the fields of the sections are different, which a check at the make of the table
   asserts.
3. **The backward map chooses the pair that built the output.** No earlier pair in the list
   matches an output that a later pair builds. The pairs of a kind give this by their shapes,
   for example `:whole` before `:any` on the same steps, and a check over the list of a wiring
   asserts it when the list is made.
4. **Each child keeps the law** for a rest of kind `:child`: the induction of the recursion
   contract.

The other direction, `forward(backward(o))`, is not a law: two output places can name one input
place, such as a key leaf and its value field.

### 11.6 Steps of the redesign

1. Measure the map calls of today: the time of each `map_reference_forward` and
   `map_reference_backward` of the template on all positions of the examples, and their share of
   one click walk and one navigation sweep. **Done 2026-12-05** with
   `tool/measure-template-maps.jl` on `main` `b3afd8c12`, in a worktree (`"none"`), Julia
   `merged`, one process, 4 cores; each sweep runs once to compile, then once for the measure.
   A call is outermost when no other template map encloses it; its time holds the maps of its
   children.

   | Sweep, measured run | Direction | Calls | Outermost | Sum | Mean | Median | p90 | p99 |
   |---|---|---|---|---|---|---|---|---|
   | `test_position_navigations`, 110.4 s | forward | 77 278 | 25 901 | 4.06 s | 157 µs | 97 µs | 356 µs | 677 µs |
   | | backward | 120 566 | 50 291 | 5.86 s | 117 µs | 91 µs | 223 µs | 345 µs |
   | `test_part_clicks`, 342.7 s | forward | 89 187 | 19 710 | 4.67 s | 237 µs | 154 µs | 584 µs | 815 µs |
   | | backward | 95 614 | 29 963 | 5.01 s | 167 µs | 142 µs | 281 µs | 392 µs |

   The template maps are 9.0 % of the navigation sweep and 2.8 % of the click sweep. The first
   runs took 371.6 s and 708.7 s; the job had a peak of 3.0 GB.
2. Add the step patterns, the pairs, the relations, `match_steps` and `build_steps`, and the test
   of fact 1. **Done 2026-12-05**, in two commits on the branch `template-rules`: the build of a
   path from a pattern, then the pairs and the relations. The reference parts of
   `ProjecturedKernelTest` pass (1 951 pass, 0 fail, 0 error), and so do the kernel layering guard
   and the static guards of `test/suite/`.

   **The form of the patterns (2026-12-05).** The assistant asked: do the pairs use the
   `PatStep` patterns of `@reference_rules`, with a new build of a path from the bound values
   (A), or the new concrete pattern type of §11.2 (B)? The assistant recommended A, so that the
   kernel keeps one form of pattern. The owner answered "continue", and the work follows A:

   - The step patterns are `PatStepField`, `PatStepIndex`, `PatStepPosition` and
     `PatStepRange` of `ReferenceCase.jl`, with a `PatValueLiteral`, a `PatValueBind` or a
     `PatValueTypedBind` for each value. A position is its own kind, beside the element and the
     range of §11.2.
   - `match_steps` is `split_reference_by_pattern(mode, pattern, reference)` in
     `ReferenceRules.jl`. It answers the bindings and the rest after the matched steps, with
     the arm words of `@reference_rules`: `:at`, `:below` and `:within`.
   - `build_steps` is `build_reference_from_pattern(pattern, bindings; rest)` in
     `ReferenceRules.jl`. Another step or value throws an `ArgumentError`.
   - A built range is `:forward`, because a pattern holds no direction. So a range pair of
     step 3 loses the direction of a `:backward` range. Step 3 must solve this before a range
     pair lands, or report it. (Step 3 solved it with the keyword `direction`.)
   - Fact 1 holds by the test "a path built from a pattern splits back into its values and its
     rest" in `test/kernel/reference/ReferenceRulesTest.jl`: each of the 1 464 patterns of 0 to
     3 steps, from 11 choices for each step, with an empty rest and a rest of two steps. Commit
     of the build and the test: see the log of the branch.

   **The pairs and the relations (2026-12-05).** Decisions of the assistant:

   - They are in a new fragment of `ReferenceModule`, `source/kernel/reference/ReferencePair.jl`,
     and not in `ProjectionModule`. The reason: the layering guard of the kernel lets a module
     import only the names that another module exports, and the `PatStep` types are not
     exported. The pair, its checks and its maps need those types. The maps take the map of a
     child as the keyword `map_child`, so `ReferenceModule` needs nothing of `ProjectionModule`.
   - `@reference_pattern path` is a new exported macro in `ReferenceRules.jl`: the public
     spelling of a stored pattern, in the grammar of `@reference_rules`. `ProjectionModule`
     writes the pairs with it, for example `@reference_pattern field(^(coll))[i]`. It adds one
     macro to the public names of the kernel.
   - The names: `ReferencePair(input, output; rest, relation, find_child)`; the relations
     `SameValueRelation()`, `ShiftValueRelation(names, count, minimum)` and
     `TableValueRelation(input_name, output_name, get_keys)`, with `find_output_values` and
     `find_input_values`; the maps `find_output_reference(pairs, state, reference; map_child)`
     and `find_input_reference`. `state` is what a relation and `find_child` read: for a
     template, its IO map.
   - In a map, the first pair whose side matches the front of the reference, and whose kind of
     rest takes the rest after it, decides. When its relation does not accept the values, or
     its child is not there or maps the rest to nothing, the map answers nothing, as a node map
     does today when its child index is out of range. A first version went on to the next pair
     in these cases, and the test showed the fault: `.items[4]` of 3 items went past the element
     pair to the range pair of P-R1 and gave `.children[5]`.
   - A root `field(e)` is now the field step whose name is the value of `e`, as `.field(e)` is
     after a step (`ReferenceSyntax.jl`). Before, the grammar read a root `field(e)` as an
     extension step named `field`, which no package registers, so it had no use. The pairs need
     it, because the field of a pair is the first step and its name comes from the wiring.
   - `find_child(state, input_values)` finds the child from the values of the input side, in
     the two directions.
   - The constructor of a pair throws an `ArgumentError` for a kind of rest that is not one of
     `:whole`, `:place`, `:any`, `:child`; for a `find_child` without the rest `:child`, or the
     reverse; for a step that names more than one place; and when the relation does not give
     the names of the output side from the names of the input side.
   - A shift has a `minimum`: an output value under `minimum + count` has no input value. So a
     range of children that starts in the prefix of a mixed node maps back to nothing.
   - Fact 2 holds by the test "each relation is a bijection between the values that it
     accepts" in `test/kernel/reference/ReferencePairTest.jl`. The same file tests the round
     trip of the two maps on a toy node with a prefix, a shifted collection with a child, and a
     range (P-R1), and on a toy with a table of sections.

   **Open for step 3** (each one is answered in step 3):

   - Where the list of pairs of a wiring lives: made at each map call (allocations), kept in
     the wiring from the print (memory for each node), or made at the first map. Step 3
     measures and chooses.
   - The direction of a built range (see above).
   - A sub-node slot: its pairs come into the list of its parent with `.children[k]` before
     their output side, and its whole has no input place, so its backward map gives the
     introduced step, as today.
   - The speed: the matcher binds into a `Dict` for each pair that it tries. Step 4 measures.
3. Write each kind of wiring as its pairs, one commit for each kind, with the check of fact 3.
   The sweeps of today check that the behaviour stays the same, except P-R1. **Done
   2026-12-05.**

   **Decisions of the assistant before the first kind (2026-12-05):**

   - **The check of fact 3 is `find_shadowed_pair(pairs, state; names, numbers)`** in
     `ReferencePair.jl`. A static check of the patterns is not enough: in a node, the element
     pair `.coll[i]` and the range pair `.coll{s:e}` (P-R1) both match `.children{1:2}`, and
     only the order of the forward map shows that the range pair never builds that output. So
     the check builds inputs from each pair with sample values and three kinds of rest, keeps
     the inputs that the forward map gives to the pair, and finds the first pair that the
     backward map takes for the output. It runs in the tests of each kind, with wirings that
     hold each kind of slot, and not at each make of a list: it costs about 0.2 to 0.5 ms for a
     list, and a list is made for each node that a map reaches.
   - **The pairs of a node are a computed cell of its `TemplateIoMap`**, `reference_pairs`. A
     computed cell computes at its first read and keeps the value, so a node that no map
     reaches makes no pairs. The cell computes again when the slots of a conditional node
     change. A computed cell costs 64 bytes before its first read and 128 bytes at it (Julia
     `merged`, one process).
   - **The cost of the pair map**, measured on the toy node of `ReferencePairTest.jl` in one
     process, 200 000 calls after a warm-up: 2.1 µs forward and 2.3 µs backward for two
     levels, the node and its leaf, with about 4.3 KB of allocations. Step 1 measured a median
     outermost call of 97 µs to 154 µs over all its levels. Most of the allocations are the
     `Dict` of the bindings, which the matcher makes for each pair that it tries.

   **What step 3 did (2026-12-05).** One commit for each kind, in this order: the leaf, the
   node, the fixed and the conditional node, the mixed node, the inline node, the sections.
   Then one commit makes the pair map the one map of all kinds, and removes the maps of each
   wiring and their helpers (`_typed`, `_path`, `_prepend`, `_strip_checkpoints`).

   - The commits from the leaf to the fixed node are not each green. The test helper
     `_text_view_collect` of `TextViewTest.jl` reads each cell that it finds, also the cell of
     the pairs, and the cell of a kind that had no pairs yet threw a `MethodError`. The commit
     of the fixed node ends this.
   - A sub-node gives its pairs, without its whole, to the list of its parent, with
     `.children[k]` before their output side. Its relations and its `find_child` read the IO
     map of the sub-node, not the IO map of the parent.
   - A conditional node reads its slots from its state cell, so the cell of its pairs
     computes again when the slots change.
   - An introduced part keeps the introduced step: the forward map tries
     `find_introduced_path` first, and the backward map gives `make_introduced_reference` for
     a concrete reference that no pair matches.
   - The direction of a range matters only at the end of a selection. So when nothing
     follows the matched side, and its last step is an element, a position or a range, the
     last built step takes the direction of the matched range, through the keyword
     `direction` of `build_reference_from_pattern`. A rest keeps its own direction. The hand
     mappers do the same with `get_range_direction`. Before P-R1 the direction had no
     effect, because a node map took only the start of a range. A first rule, one range step
     on each side of a pair, missed a case that the test found: an element step is a range
     of width one, so `items[i]` also matches a `:backward` range of one element.
   - The tests: the template parts of `ProjecturedPlatformTest` (51 pass), the reference
     parts of `ProjecturedKernelTest` (1 962 pass), the kernel layering guard (83 pass), the
     static guards of `test/suite/`, and the navigation and click sweeps of `ProjecturedTest`
     (7 parts, 10 659 pass, 551 broken, the same markers as before), each with 0 fail and 0
     error. The JSON suite passed with 1 443 pass, and a second run in a new worker gave 5
     fails in `test_json_view_root_write` (see the next item).
   - **A test that depends on time (found 2026-12-05, not a fault of the branch).**
     `test_json_view_root_write` presses each key on a plain buffer, then on a buffer that
     a view shows, and compares the counts of undo entries. A typing run ends after a pause
     of `TYPING_PAUSE` (1.0 s) of real time, measured with `time()`, but the keys of the
     test carry the time 0.0. In a process where the first presses compile, the pause
     between the two presses of one side can be more than 1.0 s on one side and less on the
     other. A script with the keys `null`, three times in one process, on this branch: the
     first time gives the counts 1, 2, 2, 2 on the plain side and 1, 1, 1, 1 on the viewed
     side (the first press on the viewed side took 2.3 s); the second and the third time
     give 1, 1, 1, 1 on the two sides. The fix of the test, or of the typing run (for
     example: the run compares the times of the keys), waits for the owner.
4. Measure again, with the bar "not slower than step 1".

   **First measure (2026-12-05)**, with `tool/measure-template-maps.jl` on the branch at
   `e8c56d992`, in the same way as step 1: Julia `merged`, one process, 4 cores (17-20);
   another session ran builds on other cores, with a load average of 3 to 4. The count of
   outermost calls is the same as in step 1, so the maps reach the same places. The count of
   all forward calls is lower, because a sub-node is now part of the list of its parent.

   | Sweep, measured run | Direction | Calls | Outermost | Sum | Mean | Median | p90 | p99 |
   |---|---|---|---|---|---|---|---|---|
   | `test_position_navigations`, 108.3 s | forward | 53 498 | 25 901 | 3.28 s | 127 µs | 107 µs | 218 µs | 365 µs |
   | | backward | 120 566 | 50 291 | 6.15 s | 122 µs | 95 µs | 230 µs | 360 µs |
   | `test_part_clicks`, 348.7 s | forward | 51 563 | 19 710 | 3.39 s | 172 µs | 128 µs | 304 µs | 449 µs |
   | | backward | 95 614 | 29 963 | 5.14 s | 171 µs | 151 µs | 291 µs | 403 µs |

   Against step 1, the sum of the forward map is 19 % and 27 % lower, and its p90 and p99
   are about half. The backward map is 3 % to 6 % slower in its sum, its median, its p90 and
   its p99. The sum of the two maps is 5 % and 12 % lower. So the bar fails for the backward
   map. The two sweeps gave no fail and no error (9 410 pass and 284 pass).

   **The remedy (2026-12-05).** A pair builds its side without node types, so each template
   map typed its answer with `annotate_reference_types`, which reads the path again from its
   root: a path through d template nodes was typed d times. Now a template child of a
   template answers without types (`_map_template_forward`, `_map_template_backward`), and
   only the outermost template map types the path, once. A child that is not a template
   answers through its own map, as before.

   **Second measure, with the remedy (2026-12-05)**, in the same way, on cores 8-11. The load
   of the machine was higher than in the first measure (load average 9 to 17, against 3 to
   4): the measured runs of the sweeps took 125.4 s and 511.6 s, against 108.3 s and
   348.7 s. The counts of calls now hold only the outermost calls and the calls through a
   child that is not a template, because a template child no longer calls the public map.

   | Sweep, measured run | Direction | Calls | Outermost | Sum | Mean | Median | p90 | p99 |
   |---|---|---|---|---|---|---|---|---|
   | `test_position_navigations`, 125.4 s | forward | 28 015 | 25 901 | 2.46 s | 95 µs | 80 µs | 147 µs | 235 µs |
   | | backward | 52 373 | 50 291 | 4.04 s | 80 µs | 63 µs | 123 µs | 268 µs |
   | `test_part_clicks`, 511.6 s | forward | 26 620 | 19 710 | 2.52 s | 128 µs | 96 µs | 240 µs | 413 µs |
   | | backward | 40 928 | 29 963 | 3.37 s | 113 µs | 78 µs | 212 µs | 367 µs |

   Against step 1, under a higher load: the sum of the forward map is 39 % and 46 % lower,
   and the sum of the backward map is 31 % and 33 % lower. The medians are 17 % to 45 % lower,
   and each p90 and p99 is lower. So the bar "not slower than step 1" holds in the two
   directions. The template maps are 5.2 % of the navigation sweep and 1.2 % of the click
   sweep, against 9.0 % and 2.8 %. The two sweeps gave no fail and no error (9 410 pass and
   284 pass). **Done 2026-12-05.**

   **A fault that the run of all the parts found (2026-12-05).** The run of all the parts on
   `e421ddf2b` gave 882 fail in four parts: `test_typeins` 845, `test_catalog` 24,
   `test_repls` 12 and `test_editor_memory_cycle` 1. Each fail of the first three is the
   error "under-typed @reference" in the book, YAML and FSM diagram examples, for example
   Delete with the caret at `.elements[1].elements[3].elements[1].content{0}` of the book.
   The cause is in step 2: a pair stripped the node types of a rest that it copies. The
   leaf of a book paragraph prints the flat text of a `TextBlock`, so the backward map gives
   `.content{0:1}`. The typing from the root can not follow a range of the flat text of a
   block, so the end of the path had no type, and the `@reference` of the book that holds the
   path threw. The map of `main` kept the types of that rest.

   A first fix (`13f5c094f`) kept all the node types of a copied rest. The four parts then
   gave no fail and no error, with the counts of the other stored runs (`test_typeins`
   5 148 pass and 20 broken, `test_repls` 31 833 pass and 369 broken), but the next run of
   all the parts gave 4 fail in three walks of the clicks: an Alt+double click on a "," of
   the natural notation selected the parent part (`dragging`, `undo/buffer/natural`,
   `formula`). The first node of a rest stands on the end of the matched side, which is a
   node of one document only: the pair `∅ ↔ ∅` then answered the whole node with the type
   of the syntax node, and that answer is fully typed, so no map typed it again. So the
   rule is: the first node of a copied rest has no type, as the built side, and each node
   below it keeps its type, because the two sides hold the same value there; the typing
   from the root replaces each type that it can read. The check in `test_reference_pair`
   holds the two cases, and the walks of `formula` and `dragging` and the book case give
   no new fail. The fail of the memory test is noise of its measure: it passes alone, and
   it failed in the same way in two older runs. The fail of `test_semantic_tokens` (a
   clangd that ended starts again) is noise too: it failed in 5 of the 51 stored runs.

   The run of all the parts on `df6dec21f` gave 801 parts, all `done`: 3 571 379 pass,
   1 fail, 0 error and 3 825 broken. The fail is the time ratio of a move of the pointer over
   a JSON file in `test_window_frame_guards` (3.6 against the bound 3.0). It is noise: the
   part passed on `e421ddf2b` and `13f5c094f`, it failed in the same way on a commit of
   another branch, and a run of the part alone on `df6dec21f` gave 36 pass and 0 fail, with
   the frame at size 1 000 faster than at size 100 (1.2 ms against 1.9 ms). That run
   replaced the row of the part in the stored record of `df6dec21f`. The fast parts of
   omnet-julia `5878ae4fc` against `df6dec21f` gave 265 parts, all `done`: 43 036 pass,
   0 fail, 0 error and 261 broken. The broken count is 1 lower than on `13f5c094f`, in
   `test_task_group_pane`: its `@test_broken` is in a loop that runs until a time, and the
   stored records give it 8 to 12 broken.

   **Landed on `main` 2026-12-07** by the word of the owner ("ok, continue"), with a
   fast-forward after a rebase onto `main` `946a3c3fc`. That `main` changes no file of the
   branch, so the runs above stay the runs of the land.

## Appendix. The experiment of 2026-12-01

The script is a model in Python of four functions of `SdlBackend.jl`: `_intersect_boxes`,
`_is_empty_box`, `_is_rect_covered` and `_has_overlap`. A box is `(x0, y0, x1, y1)`, and it holds
the pixel `(x, y)` when `x0 <= x < x1` and `y0 <= y < y1`. Z3 gets the negation of each claim. An
answer `unsat` proves the claim for all integers. An answer `sat` gives values that refute it.

Proved, each in less than 4 ms:

1. A pixel is in `_intersect_boxes(a, b)` exactly when it is in `a` and in `b`.
2. A box that is not empty holds the pixel of its corner.
3. A box that holds a pixel is not empty.
4. When `_is_rect_covered(inner, outer)` is true, each pixel of `inner` is in `outer`.
5. For two boxes that are not empty, `_has_overlap(a, b)` is true exactly when their
   intersection is not empty.
6. A rectangle that `_compute_window_damage` keeps lies inside the window.
7. The cut of `_compute_window_damage` loses no pixel of the window.
8. A rectangle that `_add_dirty_rect!` drops, because another one covers it, adds no pixel.
9. The index map `n + 1 - i` of `ReversingProjection` stays in `1..n` and is its own inverse.

Refuted:

10. The comment of `_has_overlap` says "True when the rectangles `a` and `b` share a pixel".
    For the empty box `a = (0, 0, 1, 0)` and `b = (0, -1, 1, 1)` the function answers true, and
    `a` holds no pixel. Claim 5 shows that the comment is true when no box is empty. The callers
    in `_extend_over_scaled_viewports!` and `_merge_crossing_boxes!` take boxes that passed
    `_is_empty_box`, there or in `_add_dirty_rect!`. The four other callers are not traced.

Two limits of the experiment. The model is a transcription by hand of ten lines, so the proof
holds for the Julia code only as far as the transcription is right. The tests that these claims
can replace take milliseconds, so this experiment shows a gain in what is known, and no gain in
time.

```python
from z3 import Ints, And, Not, If, Implies, Solver, unsat

def box(n): return list(Ints(f"{n}1 {n}2 {n}3 {n}4"))
mx = lambda a, b: If(a >= b, a, b)
mn = lambda a, b: If(a <= b, a, b)

# The model of SdlBackend.jl.
intersect = lambda a, b: [mx(a[0], b[0]), mx(a[1], b[1]), mn(a[2], b[2]), mn(a[3], b[3])]
is_empty  = lambda b: Not(And(b[2] > b[0], b[3] > b[1]))
covered   = lambda i, o: And(o[0] <= i[0], o[1] <= i[1], o[2] >= i[2], o[3] >= i[3])
overlap   = lambda a, b: And(a[0] < b[2], b[0] < a[2], a[1] < b[3], b[1] < a[3])
# The meaning: the box b holds the pixel (x, y).
has = lambda x, y, b: And(b[0] <= x, x < b[2], b[1] <= y, y < b[3])

def is_proved(formula):
    solver = Solver()
    solver.add(Not(formula))
    return solver.check() == unsat

a, b, r = box("a"), box("b"), box("r")
x, y, W, H, n, i = Ints("x y W H n i")
c = intersect(a, b)
window = [0, 0, W, H]
d = intersect(r, window)
j = n + 1 - i
claims = [
    has(x, y, c) == And(has(x, y, a), has(x, y, b)),                                  # 1
    Implies(Not(is_empty(a)), has(a[0], a[1], a)),                                    # 2
    Implies(has(x, y, a), Not(is_empty(a))),                                          # 3
    Implies(And(covered(a, b), has(x, y, a)), has(x, y, b)),                          # 4
    Implies(And(Not(is_empty(a)), Not(is_empty(b))), overlap(a, b) == Not(is_empty(c))),  # 5
    Implies(And(W >= 0, H >= 0, Not(is_empty(d))),
            And(0 <= d[0], d[0] < d[2], d[2] <= W, 0 <= d[1], d[1] < d[3], d[3] <= H)),   # 6
    Implies(And(has(x, y, r), has(x, y, window)), And(has(x, y, d), Not(is_empty(d)))),   # 7
    Implies(And(covered(r, b), has(x, y, r)), has(x, y, b)),                          # 8
    Implies(And(1 <= i, i <= n), And(1 <= j, j <= n, n + 1 - j == i)),                # 9
    overlap(a, b) == Not(is_empty(c)),                                                # 10
]
print([is_proved(claim) for claim in claims])
```

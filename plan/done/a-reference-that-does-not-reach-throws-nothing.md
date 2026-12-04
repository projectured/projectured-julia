# A reference that does not reach throws nothing

Status (2026-12-03): APPROVED, not started. The owner, 2026-12-03: "I approve the plan". The
proposals of §6.2 are approved with it.

## 1. The purpose

A walk of a path that accepts a miss must answer with no throw. Today it throws and catches,
and a throw costs more in each process that has compiled more code. The owner, 2026-12-03,
about the slow click walks: "I think the test slowing down on throws is also wrong. It could
happen again."

## 2. The words of this plan

- **Miss.** A step of a path does not reach a place in a document.
- **Default.** The value that the caller of a walk gives for a miss. It is never `nothing` by
  rule, because `nothing` is a value of a document: a field can hold it.
- **Step method.** A method of `evaluate_reference_step` for one kind of step.

## 3. What was measured

The plan "a test session answers an edit fast", step 4, found the cost (2026-12-03, Julia
1.13.1, the worktree at `precompile_calls = "none"`, 4 cores):

- One click walk of the catalog example `json/object` catches 16 throws: each one a
  `getindex` on `TextString` or `TextBlock`, which have no element by number. `julia/for`
  catches 22, `syntax/leaf` 6.
- After the process compiled 30,000 more small functions, one throw through 200 different
  functions took 146 ms in place of 12 ms, and the warm walk of `json/object` took 2.35 s in
  place of 0.56 s. 16 times about 120 ms is the time that the walk gained.
- So the click group `test_catalog_clicks(julia, rst, xml, json, yaml, syntax)` takes 523 s in
  a new worker, and it passed its limit of 1800 s in a worker that ran 33 parts before it.
- In plain Julia 1.13.1, one throw through 222 frames takes 0.43 ms after 20 compiled
  functions, 15 ms after 10,000, 57 ms after 20,000, 118 ms after 40,000 and 260 ms after
  80,000. The cause is in libunwind: for each frame it searches its list of compiled code
  entry by entry. The fix of Julia is not in this plan (§8).

## 4. The cause in the code

`try_evaluate_reference`, `get_valid_reference_prefix` and `annotate_reference_types` ask
`has_reference_step_child(step, document)` before each step, and then call the step method.
`has_reference_step_child` has methods only for an element step on an array or a string, and
for a field step. For any other pair it answers `true`, and "the evaluation decides": the step
method throws, and the `catch` of the walk gives the default.

```julia
text = TextString("abc")                       # has no element by number
try_evaluate_reference(text, path"[2]", missing)
# now:      the check answers true → text[3] throws MethodError → caught → missing
# expected: missing, with no throw
```

## 5. What exists

The inventory of 2026-12-03 (the worktree of `worktree-compiles-none`, on `main` `7a04d3929`).
No file that this plan changes is sealed: each kernel file is `⬜` in `SEALING.md`.

- **Step methods with two arguments:** the element step (any document, and a string), the
  field step (any document, and `ContentView` in `Viewing.jl`), the projection step, the output
  step, the region step, the point step, the three text steps (range, span, column), the chart
  sample step, the sequence chart row step (four documents), and four toy steps of the tests.
- **`has_reference_step_child`:** 7 methods, 3 calls in the walks, 1 in `Viewing.jl`, 11 checks
  in `ReferenceEvaluationTest.jl`.
- **Other callers of the two-argument step:** 27 in `source/` and 4 in `test/`, as
  `PathChain.jl`, `ProjectionDefaults.jl`, `WidgetToGraphics.jl`. They keep the form that
  throws.
- **`try_evaluate_reference`:** about 185 calls in 82 files. About 45 of them pass no default,
  75 pass `nothing`, 32 `missing`, and the rest a sentinel of their own.
- **The types that index by number and are not an array or a string:** `CellVector`,
  `CellVectorView`, `ListNode`, `PrimitiveString`, `ReferencedDocument`, `WidgetTableRows`,
  `WidgetTableColumns`, `PivotCells`, `PivotCellRow`, `DataFrameViewRows`, `DataFrameViewRow`,
  `DataFrameViewColumns` and `_Repeated`. Six of them have no `length`, and `ListNode`, and
  the table lists with no count, have no end.
- **Plans that touch the same code:** "a projection step evaluates to what it names" decides
  what the projection step gives; with this plan its step method gives the default in place of
  a throw. The kernel audit `kernel-audit/11-reference.md` and the table of steps in
  `architecture-review/reference-selection.md` name `has_reference_step_child`.

## 6. Decisions

### 6.1 Decisions of the owner

- **O1. One step method with a default, and the walk takes the default.** The owner,
  2026-12-03: "I agree with the reference API change, much better". The owner had asked:
  "would having an additional argument for evaluate reference help instead? What to do when
  the reference doesn't match, throw or return nothing?" The API:

  ```julia
  evaluate_reference_step(step, document, default)   # the child, or `default` on a miss
  evaluate_reference(document, path, default)         # a miss gives `default`: no throw, no catch
  evaluate_reference(document, path)                  # a miss throws: a path that must resolve
  ```

  `has_reference_step_child` and the `catch` of the walks go away, and
  `evaluate_reference(document, path, default)` takes the place of `try_evaluate_reference`. A
  first proposal, a check of its own for each type with a guard test, was too complicated.
- **O2. The element step reads `get`.** The owner, 2026-12-03: "I agree with the get use in the
  reference API". `length` can not give the end of a list with no end:

  ```julia
  function evaluate_reference_step(step::ARangeReferenceStep, document, default)
      is_position_reference_step(step) && return Position(step.start)
      index = step.start + 1
      applicable(get, document, index, default) || return default
      unwrap_cell(get(document, index, default))
  end
  ```

  Arrays, tuples and dictionaries answer `get` in Base. A string keeps a method of its own,
  because it counts characters. Each projectured type of §5 that indexes by number gets
  `Base.get`, which gives the default where the type knows its end.

### 6.2 Decisions approved with the plan

The assistant proposed each of these. The owner approved them with the plan on 2026-12-03.


- **P1. A miss of a path that must resolve throws one exception of the kernel.**
  `evaluate_reference(document, path)` and `evaluate_reference_step(step, document)` call the
  form with a default and throw `ReferenceNotReachedException(step, document type)` on a miss.
  Today they throw what the document throws: `BoundsError`, `KeyError`, `MethodError`. No test
  expects one of those from a walk.
- **P2. A step kind with no step method still throws `MethodError`.** A missing method is a
  fault of the code, not a miss. `TypeReferenceTest.jl` checks this today, and it keeps its
  check.
- **P3. A dictionary under an element step reads the key `i`**, as `dict[i]` does today.
- **P4. The calls with no default get `nothing` written out.** They keep what they answer
  today. Each of them can choose a better default later; this plan does not choose for them.

## 7. Steps

Do the work in a worktree that `workspace/bin/julia-worktree` makes, on the branch
`reference-miss-throws-nothing`. Make one commit for each step. Each step passes its tests
before its commit.

- [x] 1. **Done 2026-12-04.** **`Base.get` for each type of §5 that indexes by number.** **Done when:** each of the
  13 types answers `get(document, i, default)`: the element for an index that it holds, and
  `default` past its end, with no throw; a test of the lowest test package of each type checks
  both.
- [x] 2. **Done 2026-12-04.** **The step methods and the walks (O1, O2, P1-P3).** Each step kind of §5 gets its
  method with a default in place of the one with two arguments. The kernel gives the
  two-argument form and `evaluate_reference(document, path, default)`. The three walks lose
  their `catch` and ask the step method with a private sentinel. `has_reference_step_child` and
  `_is_walk_passthrough` go. `try_evaluate_reference` stays as a forward to the new form, for
  step 3. **Done when:** `test_reference_evaluation` checks a miss of each kernel step kind with
  no throw: a toy document whose `getindex` counts its calls is not called;
  `test_kernel()`, `test_platform(only = "reference")`, `test_chart()` and
  `test_sequencechart()` pass.
- [x] 3. **Done 2026-12-04.** **The callers (P4).** Write `nothing` into each call of `try_evaluate_reference` with
  two arguments, then rename it to `evaluate_reference` with `workspace/bin/julia-rename.jl`
  (`--report` first), and remove the forward. Each caller that catches a miss of
  `evaluate_reference` or `evaluate_reference_step` gets the form with a default and loses its
  `catch` (found in step 2: 25 places in 19 files). **Done when:** no file names
  `try_evaluate_reference`, no `catch` around a reference walk remains for a miss, and
  `test_changed(level = :fast)` against `main` passes.
- [x] 4. **Done 2026-12-04.** **The texts.** `documentation/package/kernel/reference.md`, the docstrings and the
  comments of the reference files, and the package documents that show the step method: text,
  chart, sequence chart, architecture. **Done when:** no text names `has_reference_step_child`
  or "the evaluation decides", and each text shows the step method with a default.
- [x] 5. **Done 2026-12-04, with one part not run.** The walk and the click group pass (see
  below). The run of all the parts stopped after 1 h 06 min, when the owner shut the computer
  down, and the fast check of `omnet-julia` lost 4 workers to the memory limit of its job. The
  owner then approved the land without them: "you can land".
  **The measure and the run before the land.** In the worktree, at the packages of the
  branch: the warm click walk of `json/object` after 30,000 more compiled functions, beside the
  0.56 s and 2.35 s of §3; the click group of §3 in a worker after the same 33 parts. Then all
  the parts, as `CLAUDE.md` says. **Done when:** the walk takes no more than 1.2 times its time
  in a new process, the click group ends in its limit, and the run of all the parts has no
  unmarked `Fail` or `Error`.

### What the work found

- `ReferencedDocument` already had a `get(x, key, default)` that read `x[key]` after the probe, so
  the document read twice. It now probes once with a private sentinel and wraps the value in
  `_make_referenced_value`, which `getindex` shares. A document with no `get` method for the key
  (`applicable` is false) answers `default`.
- `ListNode.getindex` now reads `find_list_node`, which already counted as `getindex` did, so `get`
  and `getindex` share it. `ListNode` has no `length` and gets none.
- One `CellVector` method covers `ReactiveCellVector` too: it checks `1 <= i <= length(cv)`.
- The private predicates are `_has_table_place` (both widget table types), `_has_pivot_row`,
  `_has_pivot_column`, `_has_view_row`, and `_has_view_column` (one method for the row of a view,
  one for the columns of a view).
- A test of `get` on a `CellVectorView` needs its own view: a read of an element makes that
  element's view, and the shared view of `CellVectorViewTest.jl` checks that none exists.
- **The callers of the two-argument step catch a miss too (corrects §5).** 25 places in 19
  files wrap `evaluate_reference` or `evaluate_reference_step` in a `catch` of their own, to
  answer a miss: for example `read_routed_child` and `read_gesture_outward` of
  `ProjectionDefaults.jl`, which run on each click, `_find_path_child` of `PathChain.jl`, and
  `search_documents` of `ReferenceSearch.jl`. Each throw there has the cost of §3. They move to
  the form with a default in step 3. Until then they keep working: `is_fault_exception` is true
  for `ReferenceNotReachedException`, so their `catch` takes it as it took `BoundsError`.
- The chart sample step and the sequence chart row step answered `nothing` for a miss. A sample
  and a row are never `nothing`, so their step methods turn it into the default, and a document
  that is not a series or a table of rows gives the default. Two checks of
  `SequenceChartProjectionTest.jl` expected `nothing` from `evaluate_reference` with no default
  for a row out of range; they pass a default now, and one more checks the throw. No source
  relied on the old answer.
- **Step 2, the code.** The field step reaches a field that the type declares and that holds a
  value (`hasfield` and `isdefined`), and a key of a dictionary as a `String` or a `Symbol`. The
  output step gives the default from a document that is not its owner, in place of an
  `ArgumentError`. The sentinel `_NotReached` of `ReferencedDocument.jl` moved beside the step
  methods, and the walks share it. `annotate_reference_types` now types the rest of a path below
  a field that holds `nothing`: the old walk took a reached `nothing` for a miss. No code sorts a
  miss by the type of its exception, so `ReferenceNotReachedException` in place of
  `BoundsError`, `KeyError` or `ArgumentError` changes no caller.
- **Step 2, the tests (2026-12-04, the worktree at `"none"`, 4 workers, 7 GB each).** The
  reference parts of the kernel: 6 parts, 1,874 pass. `test_kernel`, `test_platform`,
  `test_chart` and `test_sequencechart`: 406 parts, 246,343 pass, 0 fail, 50 broken, as on
  `main`, and the 2 errors of the two sequence chart checks above, which pass after the change.

- **Step 3, the callers (2026-12-04).** 41 calls of `try_evaluate_reference(x, y)` got `nothing`
  as a third argument (22 files, found with the parser of Julia, not a regex); 140 calls had a
  default already. The parser-based rename then wrote `evaluate_reference` at 183 places in 81
  files (definition 113, call 68, import 2, other 0), and the forward, its docstring and its
  export are gone. No import list named both names. 23 sites that caught a miss of
  `evaluate_reference` or `evaluate_reference_step` now take the form with a default and have no
  `try`: a private `_NOT_REACHED` in each of 11 modules (Formula, Operation, Projection, Arrangement,
  Focus, Graphics, Pane, Screen, Text, Tooltip, Widget; the reference search reuses its `_UnreadPath`); Dragging and Layout pass `nothing` as default. No site was left with its `catch`: what
  the `catch` guarded besides the walk (`unwrap_cell`, `_box_value`, `_get_cell_value`) does not
  throw in normal use. A search of `source/` for a `try` whose block calls either function finds
  no other. `get_referenced_value` keeps its `ArgumentError` "No node at ..." and loses the
  `showerror` text of the old exception.
- **Step 3, the tests.** `test_kernel` and `test_platform`: 388 parts, 245,003 pass, 0 fail,
  0 error, 50 broken, in 18 min 29 s (4 workers, 7 GB each).
  The suites of the packages that the step renamed in (chart, sequence chart, JSON, data frames,
  FSM, formula, git, process, XML, YAML): 104 parts, 4,732 pass, 0 fail, 0 error, 4 broken. The
  static guards of `test/suite/` all pass. The umbrella tests of `test/projectured/` (two files
  renamed in) are not run in this step.
- **Step 3, the review.** Two of the new sentinels stood between a function and its text: in
  `OutputSelection.jl` the docstring of `map_held_node_backward` documented the sentinel, and in
  `ReferenceBox.jl` the comment of `_find_box_and_clip` described it. Both sentinels moved
  above that text, and the comment of each sentinel was wrapped to the line width of 90
  characters. The fix is part of the commit of step 3.
- **Step 3, the fast parts since `main` (2026-12-04, 4 workers, 7 GB each).** 700 parts,
  81,638 pass, 1 fail, 8 error, 621 broken, in 57 min. The fail and the errors are in 4 umbrella
  parts (`test_readers`, `test_text_runs_hold_no_break`, `test_text_blocks_hold_only_lines`,
  `test_referenced_document_editor`), and each has one cause: the element step reaches no
  element of a `JsonArray`. Step 1 missed a type: `@forward_vector_protocol` forwards
  `getindex` and not `get`, and 30 documents of JSON, YAML, Markdown and reStructuredText get
  the vector protocol from it. The fix adds `Base.get` to the forwarded functions, and
  `test_document_contract` checks `get` and an element step on a forwarded wrapper. A search of
  `source/` finds no other type with an integer `getindex` and no `get`: the 6 others are
  `AbstractVector`, which Base gives `get`. With the fix, the 4 parts and
  `test_document_contract` pass: 33,236 pass, 0 fail, 0 error.
- **The repositories that develop this one.** `omnet-julia` (3 files: 4 calls, 3 imports) names
  `try_evaluate_reference`, and its main checkout loads the main checkout of this repository.
  So it gets a branch `reference-miss-throws-nothing` with the rename, which lands with this
  one. The two-argument calls get `nothing`. `_find_drawn_widget` caught a miss of
  `evaluate_reference_step`; it takes the form with `nothing` and loses its `catch`. No step
  kind of omnet has an `evaluate_reference_step` method, and no type that a walk reaches
  indexes by number with no `get`. The field step reads a declared field with `getfield`, as
  on `main`, so no field of omnet changes its answer.
- **`inet-julia` is deferred.** The owner, 2026-12-04: "You should not work on the Inet project
  now that is deferred." It names `try_evaluate_reference` in one call
  (`source/common/lookup/FindModuleInterface.jl`) and one import (`source/common/lookup/Lookup.jl`),
  so its `main` stops loading `InetCommon` when this plan lands. This plan makes no change there.
- **Step 4, the texts.** The docstrings and comments of the reference files changed in steps 2
  and 3. `reference.md` describes the step method with a default, the two forms of
  `evaluate_reference`, `ReferenceNotReachedException`, the rules of the field and the element
  step, and the measured cost of a throw; `chart.md` and `sequencechart.md` say that the
  method gives the default for an index out of range. `architecture.md` and `text.md` name the
  method only, and they stay true.
- **The recorded calls name the removed functions.** 687 lines of 43 lists
  (`package/*/precompile/workload.txt`) name `try_evaluate_reference` or
  `has_reference_step_child`. `compile_recorded_calls` skips a call that no longer resolves
  and warns only when the skipped share of a list passes `PRECOMPILE_STALE_SHARE`, so they
  break no build. The recording after the land (`tool/record-test-calls.jl --changed`) records
  only the 5 test packages whose own files the land changed; 555 such lines stay in 38 lists,
  until the files of each package change and its list is recorded again.
- **Step 5, the walk (2026-12-04, the worktree at `"none"`, one process, 2 threads).** The warm
  click walk of `json/object` takes 0.17 s in a new process and 0.16 s after 30,000 more
  compiled functions (ratio 0.94), where §3 measured 0.56 s and 2.35 s. `syntax/leaf`: 0.15 s
  and 0.08 s. `julia/for` gave 0.20 s and 0.31 s in that run; three walks of each in a second
  process gave 0.23, 0.64, 0.21 s and 0.19, 0.20, 0.22 s, and a profile of the walk after the
  30,000 functions has 92 samples, none in a throw or in the search of libunwind. So a single
  walk of 0.2 s varies by more than the ratio of 1.2, and the growth of §3 is gone.
- **Step 5, the click group in a long worker (2026-12-04, `"none"`, 1 worker, 2 threads).** The
  34 parts of the worker of §3, in the same order: 2,090,962 pass, 0 fail, 0 error, 2,593
  broken, in 55 min. `test_catalog_clicks(julia, rst, xml, json, yaml, syntax)` ends in 231 s,
  where the same run on `main` passed its limit of 1,800 s and the worker stopped.

## 8. Not in this plan

- **The fix of Julia.** libunwind searches its list of compiled code entry by entry for each
  frame of a backtrace (`local_find_proc_info`), and Julia registers each compiled object as one
  entry (`_U_dyn_register` in `src/debuginfo.cpp`). The owner, 2026-12-03: "We can fix Julia and
  should file a bug report too." That is a plan of its own, with the bug report first. The
  owner filed it on 2026-12-04: https://github.com/JuliaLang/julia/issues/65482.
- **Other throws on a normal path.** This plan removes the throws of the reference walks. A
  throw elsewhere keeps its cost until Julia is fixed.
- **The plan "a test session answers an edit fast".** Its run before the land waits for this
  plan: its click group passed its limit because of these throws.
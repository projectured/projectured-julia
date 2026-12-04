# The click parts of CI end in time

> **Status (2026-12-04): done.** Steps 1, 2, 4 and 5 are done and landed;
> step 3 is left out, because `main` removed its cause for each document (section 5, Q2).
> The owner answered Q1 and Q2 on 2026-12-04: "yes to both, land the CI fix". The owner asked on
> 2026-12-03: "figure out why it takes so long and fix it. Ask me if something important
> needs to be decided."

## 1. The problem

The job `ProjecturedTest (integration 3 of 3)` of the CI of `main` stops at its limit of
180 minutes in each full run since 2026-12-02 (runs 46898215288, 46976100033,
47005707798, 47060833612), so GitHub cancels the whole run. The last green run,
45898549567 of `0b3175fe3` on 2026-11-26, took 1 h 32 min for this job.

The job runs the parts of `test_integration` that the other two jobs do not take. Commit
`5aeaf0090` (2026-11-27) added thirteen parts to it: eight of `test_catalog_clicks` and
five of `test_part_clicks`, each designed as "about ten minutes of a walk in a process
alone". In CI, with `--code-coverage=@.` on a runner of four cores, they take 190 s to
1,860 s each, about 3 h together (run 47005707798: the eleven parts that ended took
9,325 s), and the job had used 1 h 32 min before them. No part fails, and the job does not
hang: it is too long.

## 2. Where the time goes

All local numbers: this machine (AMD Ryzen AI MAX+ 395), Julia 1.13.1, one thread,
`--code-coverage=@.`, `SDL_VIDEODRIVER=offscreen`, a job of `bounded-run` with 3 or 4
cores, while other sessions ran their jobs.

- **CI and a local run differ by a factor of 1.2 to 2.8.** The CI command for four click
  parts in one process, on `f067d2a50`: `test_catalog_clicks(appearance)` 1,457 s (compile
  715 s; CI 1,171 s to 1,849 s), `test_catalog_clicks(widget, …)` 672 s (CI 780 s to
  1,863 s), `test_part_clicks(fsm)` 645 s (CI 1,148 s to 1,174 s),
  `test_part_clicks(formula)` 380 s (CI 1,038 s to 1,225 s). A local measure of the CI
  command is a fair stand-in for CI.
- **A point costs 0.1 s to 9 s, by the size of what the window draws.** A walk after a
  warm walk: `appearance/appearance/natural` 0.11 s for each point, `formula` 0.12 s,
  `fsm` 0.37 s, `research` 0.41 s, `appearance/document/natural` 8.6 s. The last one is
  most of the part of the appearance atoms: in CI it walked about 81 points in 12 minutes.
- **Most of a point reads the text layout of the window.** By a profile, 54 % of a point
  of `fsm` and 58 % of a point of `appearance/document/natural`. The walk reads it four
  times for each point (`_pc_get_text_layout`). It boxes each text with
  `find_reference_box(output, reference)`, which steps from the root of the output to the
  text, so n texts at depth d cost n × d steps; it also builds the reference of each
  element by concatenation (15 % of the profile of the appearance atom).
- **Three of the four frames after each event do nothing.** `_pc_send!` runs four frames
  after each event. Of 330 events of `fsm` and 110 of the appearance atom, only the first
  frame applied an operation; each of the others paints the whole window again with the
  headless backend, which reads every cell: 1.1 ms a frame for `fsm`, 40 ms for the
  appearance atom (16 % of its time).
- **A walk gets slower in a process that ran other parts, and most in CI.** The walk of
  `formula` (155 points, the branch after step 2, with coverage): 5.3 s to 6.5 s in a
  fresh process, 7.7 s after `test_part_clicks(fsm)`, 52 s to 53 s after
  `test_catalog_clicks(appearance)`, 68 s after the part of the widgets too, and 41 s
  after only `catalog(; terminal = :natural, natural = true)`, which makes the document of
  each of the 423 atoms. The live heap stays at 0.3 GB, the process uses no CPU while it
  sleeps, the walk compiles nothing, and a walk through `Base.invokelatest` is as slow, so
  neither the GC, nor a task left running, nor the world age of the task is the cause.
- **The added time is the throw of an exception.** By a profile of 40 points of `formula`
  after `catalog(…)`, 415 of 481 samples are in `evaluate_reference_step` of a
  `RangeReferenceStep` on a `TextString`, before it 18 of 75: the step indexes the run,
  which has no `getindex`, so it throws a `MethodError`, and `try_evaluate_reference`
  catches it. `find_whole_part` asks it at each Alt+double click on a text (the profile
  names this caller only). The throw records the
  backtrace of the whole stack, and that costs more the more code the process has
  compiled: with coverage, Julia compiles each method of this repository in the process,
  and a job of CI runs dozens of parts in one process. A throw at a depth of 50 of one
  function costs 6 µs fresh and 13 µs after the appearance part; the deep stack of a
  reader costs much more.
- **Not the cause:** the log of each operation to a pipe adds 4 % to 9 % to a walk; the
  live heap stays at 0.24 GB from walk to walk, so the walk keeps nothing.
- **The time stamps of the CI log do not tell where the time of a point goes**: the log
  lines come in bursts, and a local time line of the same walk puts the gaps elsewhere.

## 3. The steps

- [x] 1. **A place carried down a tree boxes each node.** `GraphicsModule` gets
  `BoxPlace`, `compute_child_box_place` and `compute_node_box`: the frame and the clip that
  `find_reference_box` carries from the root, as a value that a walk carries from a node to
  its children. `find_reference_box` is built on them, so the rules of a box stay in one
  place. Check: a test boxes each node of a tree with a viewport, a transform and a clip
  both ways and gets the same boxes; `test_graphics`.

  Done: `ReferenceBox.jl`; the testset "a place carried down a tree boxes each node as its
  reference from the root does" of `GraphicsDocumentTest.jl`; `graphics.md` ("The box of
  a part"). `test_graphics`: 96 pass, 0 fail, 0 error. The static guards of
  `test/suite` exit 0 and list only what main lists.
- [x] 2. **The click walk does each piece of its work once.** `_pc_collect_elements!`
  carries a `BoxPlace` instead of a reference; the layout after a point that moved no text
  is the layout before the next point, so the walk keeps it; `_pc_send!` stops after the
  first frame after which no wake, no timer and no input waits, at most four frames.
  Check: the walk gives the same lines and the same counts as before on 23 examples and
  atoms.

  Done: `PartClickTest.jl`. The 23 examples and atoms (`fsm_toggle`, `formula_queue`,
  `research`, `widget`, `widget_toggle_group`, `widget_split_pane`, `json`, `natural`,
  `xml`, `graph`, `syntax`, `pivot`, `filesystem`, and the atoms `appearance/appearance`,
  `appearance/document`, `widget/dialog`, `pane/split`, `task/group`, `graph/graph`,
  `json/object`, `rst/directive_option`, `math/fraction`, `filesystem/directory`) give
  the same lines in the same order, the same counts and the same number of new editors
  on `f067d2a50` and on the branch: 1,512 points, 77 new editors, 321 lines. A walk with
  no coverage, the first walk of each in one process: `appearance/document/natural` 445 s
  before, 185 s after; `research` 177 s, 96 s; `widget` 60 s, 39 s.
- [x] 3. **Left out of the land (2026-12-04).** The plan "a reference that does not reach
  throws nothing" landed on `main` first (`d1792bd16`): each step answers a place that it
  does not reach with the default of the caller, so no walk throws and no walk catches, for
  the text and for each other document. `main` has no `has_reference_step_child` and no
  `try_evaluate_reference`, so this step has nothing to add. The branch was rebuilt on `main`
  without its two commits, and the walk of `find_reference_box` in step 1 asks the step with a
  default, as `main` does. The text below is the step as it was measured on the branch.

  **A range of a run reaches no child with no exception.** The text slice answers
  `has_reference_step_child(range, ::TextString)`: a cursor reaches its `Position`, and a
  range of characters reaches no child. The three walkers of the kernel that ask it
  (`try_evaluate_reference`, `get_valid_reference_prefix`, `annotate_reference_types`)
  answered "no child" before too, through the caught `MethodError`, so no answer changes.
  Check: a test of the text documents; the walk gives the same lines on the 23 examples
  and atoms; the walk of `formula` after `catalog(…)`.

  Done: `TextDocument.jl`; the testset "a range of the characters of a run reaches no
  child, and a cursor reaches its place" of `TextDocumentTest.jl`. `test_text`: 176 pass,
  0 fail, 0 error. The 23 examples and atoms give the same lines, counts and new editors
  as on `f067d2a50`. The walk of `formula` with coverage: 4.1 s fresh and 4.9 s after
  `catalog(…)`, where it took 5.3 s and 41 s before this step.
- [x] 4. **Measure before and after**, as CI runs the parts: the four parts of section 2
  in one process with coverage.

  The command of CI (`julia --code-coverage=@. --project=environment/all -e 'using
  ProjecturedTest; test_integration(only = …)'`, `SDL_VIDEODRIVER=offscreen`), the four
  parts in one process, a job of 4 cores, on `f067d2a50` (before), on `e62f76156` (after
  step 2) and on `d2d846a83` (after step 3); the compile time in brackets:

  | Part | Before | After step 2 | After step 3 |
  |---|---|---|---|
  | `test_catalog_clicks(appearance)` | 1,457.3 s (715.0) | 814.5 s (610.9) | 846.6 s (646.0) |
  | `test_catalog_clicks(widget, …)` | 671.7 s (225.9) | 414.9 s (202.2) | 286.3 s (206.3) |
  | `test_part_clicks(fsm)` | 645.2 s (47.3) | 368.4 s (42.3) | 77.4 s (37.3) |
  | `test_part_clicks(formula)` | 380.4 s (39.5) | 360.7 s (41.0) | 53.6 s (33.1) |
  | the four | 3,154.6 s (1,027.7) | 1,958.5 s (896.4) | 1,263.9 s (922.7) |

  Each part gives the same counts in the three runs: 4, 150, 12 and 8 pass, 0 fail, 0
  error, 1, 30, 2 and 3 broken. The time that is no compile falls from 2,126.9 s to
  341.2 s, by 6.2 times; what is left of the four parts is mostly the compile with
  coverage, 923 s, most of it in the first part, which compiles the catalog and the
  editor.

  The whole command of the job, on `d2d846a83`, in one process of 4 cores and 12 GB
  (`cw-job3-after`): the parts before the click parts end after 12 minutes, the thirteen
  click parts take 3,069.7 s together (compile 1,594.0 s; the largest
  `test_catalog_clicks(appearance)` 637.4 s and `test_part_clicks(research, workflow)`
  421.7 s), and each gives 0 fail and 0 error. In CI they took about 11,300 s in run
  47005707798 (9,325 s for the eleven that ended). A local run of the CI command takes
  1/1.35 to 1/1.46 of the time of CI for the same parts (the four parts above, against
  runs 46976100033 and 47005707798), so the thirteen click parts would take about 70 to
  75 minutes in CI.
- [x] 5. **The click parts run in a job of their own** (Q1, the owner: yes). The CI of
  `test_integration` has four jobs in place of three: the job 3 of 4 skips the click parts
  too (`|^test_(catalog|part)_clicks\(` added to its `skip`), and the job 4 of 4 runs only
  them (`only = r"^test_(catalog|part)_clicks\("`). The suite matches `only` and `skip` with
  `occursin` on the name of a part, and the names of the thirteen click parts start with
  `test_catalog_clicks(` and `test_part_clicks(`. No rule of the repository and no branch
  protection names the jobs.
  Check: the four selections together give each part of `test_integration` once, and the
  job 4 of 4 gives the thirteen click parts.

  Done 2026-12-04: `list_parts(test_integration; …)` with the four selections of the CI file
  gives 1, 8, 94 and 13 parts, 116 together, each of the 116 parts of `test_integration`
  once; the job 4 of 4 gives the eight parts of `test_catalog_clicks` and the five of
  `test_part_clicks`. After the rebuild of the branch on `main` (`d1792bd16`), `test_graphics`
  passes with 96 checks, as before it. The run of all the parts did not run on the rebuilt
  branch: the owner approved the land and the push before it, and the CI of `main` runs each
  part after the push.

## 4. Facts found on the way: the parts after the click parts

- **A part after the click parts gets much slower.** The whole job locally took 2 h 09 min
  (107 parts, 1,209,503 pass, 0 fail, 0 error, 1,146 broken; 7,757.5 s in parts, compile
  2,856.3 s). In it, after the click parts, `test_referenced_document_editor` took
  1,207.7 s (compile 27.6 s) and `test_assistant_verbs` 1,514.9 s (compile 46.6 s). The
  same two parts in a fresh process with the same command (`cw-two-fresh`): 191.0 s
  (compile 185.7 s) and 316.8 s (compile 223.0 s). So the time that is no compile grows
  from 5.3 s to 1,180 s and from 94 s to 1,468 s when the click parts ran before them in
  the process. That is the same kind of growth as in step 3, but these parts are not
  studied: what in them costs more in such a process is not measured.
- **What this means for the job.** By the factor of 1.35 to 1.46, the whole job would take
  about 175 to 190 minutes in CI on the branch, with 1 to 33 minutes of setup on top, so
  it still ends near or past its limit, though the thirteen click parts alone fall from
  about 3 h to about 70 to 75 minutes. Run in a job of their own, the click parts would
  take about 75 minutes and setup, and the job 3 of 3 would run its other parts in a
  process with no click part, as in the green run of 1 h 32 min. That split is a decision
  of the owner (section 5).

## 5. Decisions

The owner answered both on 2026-12-04: "yes to both, land the CI fix". Q1: the click parts
get a job of their own (step 5). Q2: the fix of step 3 was to land; but by then the plan
"a reference that does not reach throws nothing" had landed on `main` and removed the same
cause for each document, so step 3 had no code left to add, as the text of Q2 below
foresaw ("otherwise leave it out, and steps 1 and 2 land alone").

- **Q1. Do the click parts run in a job of their own?** A fourth job of `ProjecturedTest`
  with `only = r"^test_(catalog|part)_clicks\("`, and the same pattern added to the `skip`
  of the job 3 of 3. Recommended (the assistant): yes. The fix of the steps above is
  needed in any case: without it, the click parts alone take about 3 h in CI. With it,
  they take about 75 minutes, and the split keeps the other parts out of the process that
  compiled them, where two of them took five and six times as long in all (15 and 220
  times as long in the time that is no compile).
- **Q2. Does step 3 land, or does the plan "a reference that does not reach throws
  nothing" take its place?** That plan came to `main` in `2937256cb` while this branch was
  measured, approved by the owner and not started. It removes the same cause for every
  document: one step method with a default in place of `has_reference_step_child`, so a
  walk throws nothing. Step 3 adds one method of `has_reference_step_child` for
  `TextString`, which that plan would replace. Recommended (the assistant): land step 3
  now only if the CI of `main` is to pass before that plan lands, as it makes the
  click parts of the fsm and the formula examples 4.8 and 6.7 times faster in the CI
  command; otherwise leave it out, and steps 1 and 2 land alone. Step 3 is one commit,
  `d2d846a83`, with its guide sentence in `1f294f7cd`.

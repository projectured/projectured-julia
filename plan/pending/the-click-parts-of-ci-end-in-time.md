# The click parts of CI end in time

> **Status:** in progress, on the branch `click-walk-ends-in-ci-time`. The owner asked on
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
- [ ] 3. **Measure before and after**, as CI runs the parts: the four parts of section 2
  in one process with coverage.

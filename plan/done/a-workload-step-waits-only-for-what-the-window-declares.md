# A workload step waits only for what the window declares

> **Status (2026-12-14): done on the branch `workload-waits`, with the new wait only.** F4
> stopped the work: the full change lost 5 lines of compiled code. A check of each half found the
> cause in the pointer limits, and a check with a dwell of 0.2 s still lost 2 lines. On the
> owner's word, the branch keeps only the new wait (decision 3 changed), and its F4 check loses
> no line. F2, F3 and F5 then hold each bar: in the tree, the last result of W1 and W2 comes 3.2
> to 3.7 s earlier. Nothing is landed or pushed.
>
> The owner said "yes, implement the plan" to the question "Do you approve the plan, so that I
> implement it from step F1?".
>
> The owner said "write the plan for test_file_workload" (2026-12-14). Before that, the report
> said that a share of the partitions of an image by cost can not make the large change of the
> tree of holders shorter, and that the part `test_file_workload` is the largest single item of
> its last result.

## 1. What this plan does, and why

The goals of the session, in the words of the owner: "more efficient use of resources and
shortening the development cycle" (2026-12-10), "we need to beat the stock method in every
measure" (2026-12-12), and "correctness is important" (2026-12-13). This plan is for the second
goal. It keeps the bars of the other two (section 6).

- **The problem.** In the tree of holders (the study `documentation/study/one-server/holder-tree`
  of CompilerServer.jl), the parts after the medium change (W1) and after the large change (W2)
  run 5.70 to 5.87 s. The part `test_file_workload` takes 5.57 to 5.68 s of it in each holder and
  ends last. The next longest part runs 1.65 to 1.77 s. So this one part decides about 4 s of the
  8.3 to 8.5 s of W1 and of the 14.6 to 15.1 s of W2.
- **The cause.** The part waits for about 90 % of its time. A warm run of its workload takes 5.27
  to 5.55 s of wall time and 0.64 to 0.95 s of processor time. Two waits make the difference:
  - Before each of its 12 steps, and after the last step, the workload waits until the window
    stays quiet for 0.25 s (`_QUIET_WINDOW_SECONDS`): 13 × 0.25 s = 3.3 s.
  - After each of its three clicks, the workload waits for the tooltip timer of the pointer (the
    dwell), which fires after 0.5 s: 1.5 s.
- **The flags of the window declare each effect that a step must wait for.** The window is busy
  when the last frame applied an input, a wake waits, a timer waits, or the backend holds an
  input. In 552 waits of 32 workload runs, no look saw the window busy again after the first look
  that saw it quiet. The quiet time let one effect run that no flag shows: the turn of the
  assistant, which runs on a task off the loop. The step after it names its target, so it waits
  for the answer anyway.
- **The same waits are in each workload of the window.** The package images of 14 domain packages
  and of the platform, the build of the binary, and six test parts run them. A warm run of the
  window workload takes 46.6 s, of which 45.1 s are waits.
- **This plan ends a wait at the first look that sees the window quiet, and gives the window of a
  workload the shortest pointer limits that its settings allow (0.1 s).** It does not change the
  steps. The dwell still fires after each click, so the same code runs. A check of the compiled
  code shows it (step F4).
- **Changed after F4: the plan keeps only the new wait.** The check of F4 showed that the pointer
  limits change the code that the workloads run (decision 3 has the facts).

## 2. The facts

### The part and its steps

- `test_file_workload` (`test/platform/application/ApplicationWorkloadTest.jl:122`) calls
  `run_file_workload(TextFile)` (`source/platform/application/ApplicationWorkload.jl:620`).
  The workload has 12 steps: a click on the tool Files, a click on the row "a.txt", Return, a
  wait for the text "four", a click on "four", the key "x", Ctrl+S, Ctrl+Z, Ctrl+T, the key "a",
  Escape and Ctrl+W.
- `run_application_workload` starts the window on a `WorkloadBackend`, in a temporary folder,
  with the settings of `make_application_settings(nothing; assistant = :none, mcp = false)`.
- `run_workload_steps!` calls `_wait_for_quiet_window` before each step and after the last step.
  A look is a call on the task of the loop, and the looks come every 5 ms. `_is_window_busy` gives
  the four flags: `editor.operation`, `editor.wake_pending`, `editor.timers`, and
  `has_workload_inputs(editor.backend)`. The wait ends when the looks see the window quiet for
  0.25 s.
- A step with a target (`WorkloadClick`, `WorkloadWait`) tries again every 0.05 s until the
  window draws its target, for at most `timeout` seconds.
- The plan `plan/done/a-gesture-compiles-nothing.md` gives the reason for the timers: the gesture
  tracking holds a click until its timer shows that no second click follows, and a key typed
  before that timer fires is lost. It gives no reason for the 0.25 s. The comment at the constant
  says that a gesture of several events, such as a click, ends in this time. But both backends
  declare the inputs that they hold: `WorkloadBackend` its queue, and `SdlBackend` its queue and
  the events of the keyboard and of the mouse in the queue of SDL.
- The timer of the dwell is `gesture_tracking_3`, the third standard recognition
  (`DwellRecognition`), with `dwell_delay` = 0.5 s of `PointerSettings`. Its range is 0.1 to 3.0 s.
  The double click time `multi_click_max_interval` is 0.3 s, with the range 0.1 to 1.0 s. The
  timer of the click recognition did not show in any look of the probes.
- A run of typed keys ends after `TYPING_PAUSE` = 1.0 s with no key. The chord recognition has no
  time limit.

### Where the time of the part goes (probe 1)

The probe `holder-tree/workload_probe.jl` of the study runs the steps of `run_file_workload(TextFile)`
three times in one process, on the copy-parent worktree (`8982cf753`), with 2 + 1 threads. It
records each look that changes the reasons of the busy window. Record:
`holder-tree/record/workload/steps-1.log`. The load average of the machine was about 7 on 32
cores.

| The measure | Run 2 | Run 3 |
| --- | --- | --- |
| The run, wall time | 5.27 s | 5.55 s |
| The run, processor time | 0.64 s | 0.95 s |
| The start of the editor | 0.23 s | 0.23 s |
| The quiet time at the end of the 13 waits | 3.35 s | 3.31 s |
| The 3 waits that hold the dwell timer, busy time | 1.52 s | 1.51 s |
| The busy time of the other 10 waits | 0.14 s | 0.39 s |
| The finds of the targets, 12 calls | 0.03 s | 0.11 s |

Run 1 compiles: 120.4 s, of which 51.1 s are compile. In run 1, the first find of the row
"a.txt" did not find the row, and the step found it at the next try.

The clicks on the tool Files, on the row "a.txt" and on the text "four" each start the dwell
timer. Each of the next three waits is busy for 0.50 to 0.52 s, until the timer fires.

### What the quiet time catches (probe 2)

The probe `holder-tree/quiet_probe.jl` puts a copy of `_wait_for_quiet_window` that counts into
the module, and runs the real workloads with `ProjecturedAll` loaded: the window workload and
the file workload of each of the 15 types of `collect_workload_file_types()`, two times each. The
first run of each compiles. Each look also reads the count of the frames of the editor
(`editor.frame_measurements.frame_count`). Record: `holder-tree/record/workload/quiet-1.log`.

| The measure | The count |
| --- | --- |
| The runs | 32 |
| The waits | 552 |
| The looks after the first quiet look of a wait | 11,094 |
| Of them, looks that see the window busy | 0 |
| Frames that no look made, after the first quiet look of a wait | 4, all in one wait |

- Each look makes one frame. Between two looks after the first quiet look, the count of frames
  grows by 1, with one exception.
- The exception is the wait before `WorkloadWait(DrawnText("The sum is two."))` in the window
  workload, after the Return that sends the turn of the assistant. Four frames come in the first
  five looks after the first quiet look, and no flag shows them. The turn of the model runs on a task off the
  loop, and its events come through a feed. The next step names its target, so it tries again
  until the window draws the answer.
- No frame that no look made follows a save. The watch of the files does not wake the editor in
  the quiet time.
- A warm run of the file workload takes 5.38 to 5.98 s for each type, with 4.96 to 5.06 s of
  waits. A warm run of the window workload takes 46.55 s, with 45.12 s of waits in 76 waits. It
  has 49 clicks.

### The part in the tree of holders

The records `level-4a` (empty store) and `level-4b` (full store) of `holder-tree/record/exit`:

| The measure | W1, `level-4a` / `level-4b` | W2, `level-4a` / `level-4b` |
| --- | --- | --- |
| The edit to the last result | 8.5 / 8.3 s | 15.1 / 14.6 s |
| The parts after the edit, from the first send to the last result | 5.76 / 5.70 s | 5.87 / 5.75 s |
| `test_file_workload`, its run in the fork | 5,656 / 5,609 ms | 5,683 / 5,569 ms |
| Of it, compile | 476 / 542 ms | 507 / 488 ms |
| The next longest part | `test_roster_table` 1,737 ms / `test_program_task` 1,707 ms | `test_roster_table` 1,766 ms / `test_program_task` 1,649 ms |

- The parts before the edit of W0, W1 and W2 also end with `test_file_workload`: 5.66 to 5.79 s.
  The time when a worktree is ready holds them.
- The stock records `stock-p1` and `stock-p2` hold no time of a part.

### The other users of the wait

- `run_file_workload` runs in the `@compile_ahead` block of 14 domain packages and of
  `PrecompilePackage`. `ProjecturedPlatform` runs `run_window_workload` in its own block, and
  `ProjecturedSDL` runs the window workload on its backend (`run_sdl_window_workload`).
  `warm_application` runs the window workload and the file workload of each type in the build of
  the binary.
- Six test parts run a workload: `test_application_workload`, `test_window_workload` and
  `test_file_workload` of `ProjecturedPlatformTest`, `test_sdl_workload` of `ProjecturedSDLTest`,
  `test_file_workloads` of the integration tests, and the test of `GestureCompileTest`.
- A land run of 2026-12-11 in a worktree (`/var/tmp/tls-land.tsv`, with much compile) gives
  `test_file_workload` 16.6 s, `test_application_workload` 27.8 s, `test_window_workload` 90.6 s,
  `test_sdl_workload` 174.9 s and `test_file_workloads` 141.2 s.

## 3. The alternatives

The quiet time of 3.3 s:

| Alternative | Correct? | Cost |
| --- | --- | --- |
| A1. Keep the 0.25 s | Yes | no gain |
| A2. A shorter fixed time, such as 0.02 s | Not sure: the time is a guess, and the plan can not name what it protects | gain about 3.0 s in the part |
| A3. The first look that sees the window quiet ends the wait | Yes for each effect that the editor and the backend declare. Probe 2 finds no busy look after a quiet look. The only frames that no flag shows come from a task off the loop, and the step after them names its target | gain about 3.3 s in the part, about 19 s in the window workload |
| A4. A quiet time for each backend | As A2: both backends declare the inputs that they hold | as A2 |
| A5. The editor declares the work of its tasks off the loop, and the wait includes it | Yes, and stricter than A3 | a new mechanism of the kernel; no step of a workload needs it today |

The dwell time of 1.5 s:

| Alternative | Correct? | Cost |
| --- | --- | --- |
| B1. Keep 0.5 s | Yes | no gain |
| B2. The window of a workload gets the lowest limits of `PointerSettings`: the dwell and the double click time 0.1 s each | Yes: the dwell still fires after each click, and the next click comes after the double click time | gain about 1.2 s in the part, about 19 s in the window workload |
| B3. The wait does not wait for a timer | No: a key typed before the timer of a click fires is lost, and the code of the tooltip does not run | |
| B4. A clock of the workload, which the editor reads, so that a timer fires at once | Yes | a change of the kernel: the editor, the feeds, and each reader of the time |

## 4. The decisions

1. **The plan is for the part `test_file_workload` (the owner's request).**

   The next decisions were proposed by the assistant, and are approved with the plan.
2. **Alternative A3.** The wait before a step, and the wait after the last step, end at the first
   look that sees the window quiet. `_QUIET_WINDOW_SECONDS` goes. The four flags stay as they
   are. They are what the editor and the backend declare. An effect that comes later from a task
   off the loop is not declared. A step that needs such an effect names its target, and tries
   again until the window draws it, as now. *Rejected:* A1, because it keeps the cost; A2 and A4,
   because their time is a guess; A5, because no step needs it.
3. **Alternative B2.** `run_application_workload` sets two values in the group `PointerSettings`
   of the settings that it makes: `dwell_delay` = 0.1 s and `multi_click_max_interval` = 0.1 s,
   the lowest values of their ranges. The dwell recognition still fires after each click, so the
   code of the dwell and of the tooltip runs. The dwell is at least as long as the double click
   time, so a click of the next step comes after the double click time of the click before, and
   two steps never make a double click. The defaults of the product do not change. *Rejected:*
   B1, because it keeps the cost; B3, because it loses keys and code; B4, because it changes the
   kernel for a gain that B2 gives.

   *Changed to B1 (2026-12-14).* The check of F4 showed that B2 changes the code that the
   workloads run: with a dwell of 0.1 s, 5 lines of compiled code are lost, and with a dwell of
   0.2 s and a double click time of 0.1 s, 2 lines are lost (F4 has the facts). The assistant
   asked: "Do you approve the check with a tooltip delay of 0.2 s and a double click time of
   0.1 s, so that I keep both halves if it loses no instance, and keep only the new wait if it
   loses instances?". The owner said "yes, run the check with 0.2 s". The check lost 2 lines, so
   the workload keeps the defaults of `PointerSettings`. The gain of B2, about 1.2 s in the part,
   goes, and the bars of section 6 that count on it change.
4. **The text.** The docstring of `run_workload_steps!`, the comments of
   `_wait_for_quiet_window` and of `_is_window_busy`, the docstring of `run_application_workload`,
   and the line of `documentation/package/platform/application/application.md` that names the
   0.25 s say the new rule, in the present tense.
5. **The branch.** The change goes on the branch `workload-waits`, in a worktree that
   `tool/julia-worktree new projectured-julia workload-waits` makes. No file of `SEALING.md`
   changes: `ApplicationWorkload.jl` and the document are not sealed. Nothing lands and nothing
   is pushed without the owner's word.
6. **The probes and the records.** The probes of steps F3 and F4 are scripts in
   `documentation/study/one-server/holder-tree/` of CompilerServer.jl (branch `one-server`). Their
   records go into `holder-tree/record/workload/`.
7. **The runs of the tree.** They are the runs of `level-4a` and `level-4b`, with the same Julia
   (branch `image-levels`, `42d934bcb5`, local), the same options (`--test-level 0`, `--stop`,
   `--infer-threads 16`, the level 1 of optimization), the same parts and the same points B0, B1
   and B2. They start from the worktree of the branch, so the holders load the changed
   platform. The first run starts with the empty store `/var/tmp/h8/store-workload`, and the
   second run uses the store of the first. The records are `workload-a` and `workload-b`.

## 5. The steps

Each Julia run is a job of `bounded-run`, through `julia-worktree run` of the worktree of the
branch, with no network. Each step ends with a commit, and the plan gets the facts of each step.

### F1 The change

1. ~~Make the branch and the worktree of decision 5.~~ Done.
2. ~~Write the changes of decisions 2, 3 and 4.~~ Done. `_set_lowest_pointer_limits!` takes the
   lowest value of each range from the declaration of `PointerSettings`
   (`find_setting_description(PointerSettings, name).values`), so a change of a range reaches
   the workload. `ApplicationModule` uses `GestureTrackingModule`, a slice that comes before it,
   for `PointerSettings`. The first run of F2 found that the table of the slice edges
   (`PLATFORM_SLICE_EDGES` in `test/platform/PlatformSuite.jl`) did not allow this edge, and
   that the guard of the imports wants a bare `using`. Decision 3 names `PointerSettings` in the
   slice `application`, and that slice already reaches `gesturetracking` through `screen`, so
   the row of `application` gets the edge `gesturetracking`, and `application.md` names it.
3. ~~Commit.~~ Done.
4. ~~Take the pointer limits out (decision 3, changed).~~ Done. `_set_lowest_pointer_limits!`,
   its call, the paragraph of the docstring of `run_application_workload` that names the limits,
   the `using ..GestureTrackingModule`, the edge `gesturetracking` of the table and of
   `application.md`, and the sentence of `application.md` about the limits go. The code of the
   branch is now the code of the side `wait` of the check of F4.

### F2 The tests

1. Run the suite `test_platform` of `ProjecturedPlatformTest`, as the land of a change of the
   platform runs it ("Main is green" of `CLAUDE.md`), with a record.

   *Blocked (2026-12-14):* the first run ended after 17 s, before a part ran. The new depot of
   the worktree must compile `Markdown`, and `Markdown` needs `StyledStrings`, whose link the
   default Julia (`julia-compiler-server-1.14`) lacks. The folder
   `usr/share/julia/stdlib/v1.14` of that tree has 47 entries, and each copy of the tree has 63.
   The 16 links of the external standard libraries went away on 2026-12-13 at 03:02. At the
   same time, each of their 16 source folders got a link with its own name that points into
   `julia-read-trace`. So a setup step of the copy `julia-read-trace` very probably wrote
   through a link into the original. A depot that compiled before that time still works, so
   the fault stayed hidden. The repair restores the 16 links as the copies hold them and
   removes the 16 wrong links. It changes the default Julia in place, so it waits for the
   owner's word.

   *Repaired (2026-12-14):* the owner said "yes, repair it and continue the plan". The folder has
   the 63 links of the copies again, each with the same target, and no wrong link is left.

   ~~Done~~ (`fb0c1ed7e`): the second run gives 306 parts, each `done`, with 239,627 pass, 0
   fail, 0 error and 45 broken. The first run, on `2079dfebc`, gave the same count of broken
   parts and two fails of the guards of the slices, which the F1 notes describe. The supervisor
   stored the record of `fb0c1ed7e`.
2. ~~In a test session of the worktree, run each of the parts `test_application_workload`,
   `test_window_workload` and `test_file_workload` five times.~~ Done: 15 runs, each passes.
   Under a load average of 30 to 45 from another session, the warm runs (requests 2 to 5) take
   0.9 to 1.9 s for `test_file_workload`, 4.6 to 5.6 s for `test_application_workload`, and
   16.2 to 18.8 s for `test_window_workload`.
3. ~~Run points 1 and 2 again on the code of F1 point 4, with only the new wait.~~ Done
   (`d52268c98`). The suite gives 306 parts, each `done`, with 239,627 pass, 0 fail, 0 error and
   45 broken, the counts of the first run. The supervisor stored the record of `d52268c98`. The
   15 runs of the three parts pass. With a load average of 1 to 8, the warm runs (requests 3 to
   5, and request 2 of a part whose worker did not change) take 2.1 s for `test_file_workload`,
   6.8 to 7.1 s for `test_application_workload`, and 36.4 to 42.6 s for `test_window_workload`.

### F3 The probes after the change

*Not run.* F3 measures times, and a load average of 30 to 45 from another session was on the
machine after F2, so F4 ran first. F4 stopped the work.

1. ~~Run probe 1 on the worktree of the branch, with the new wait: the record `steps-2.log`.~~
   Done (2026-12-14, `8a79048dd`, a load average of about 3). The probe found no
   `_QUIET_WINDOW_SECONDS` and no `_set_lowest_pointer_limits!`, so it ran the code of the branch
   as it is. The measures of the warm runs, from `steps-1.log` and `steps-2.log` by one script:

   | The measure | Before, run 2 / run 3 | After, run 2 / run 3 |
   | --- | --- | --- |
   | The run, wall time | 5.27 / 5.55 s | 2.02 / 2.06 s |
   | The run, processor time | 0.64 / 0.95 s | 0.46 / 0.41 s |
   | The start of the editor | 0.23 / 0.23 s | 0.20 / 0.19 s |
   | The quiet time at the end of the 12 waits before the steps | 3.10 / 3.07 s | 0.15 / 0.14 s |
   | The wait after the last step | 0.29 / 0.33 s | 0.04 / 0.04 s |
   | The 3 waits that hold the dwell timer, busy time | 1.52 / 1.51 s | 1.50 / 1.50 s |
   | The busy time of the other 9 waits before the steps | 0.10 / 0.29 s | 0.10 / 0.14 s |
   | The finds of the targets, 12 calls | 0.03 / 0.10 s | 0.04 / 0.04 s |

   A warm run is 3.25 and 3.49 s shorter. The quiet time of a wait is now one look, about 0.012
   s. The three dwell waits stay, as decision 3 (changed) says. Run 1 took 52.6 s with 25.1 s of
   compile, against 120.4 s with 51.1 s before, but the depot of the worktree held other compiled
   files, so run 1 is no measure of the change.
2. ~~Run probe 2 with no copy of the wait, so that each workload uses the new wait. The record
   `quiet-2.log` holds the time of each run, and shows that each run ends with no error.~~ Done
   (2026-12-14, `--plain`). The 32 runs end with no error (`failed runs 0`). The bars of
   section 6 hold:

   | The run | Before (`quiet-1.log`) | After (`quiet-2.log`) | The bar |
   | --- | --- | --- | --- |
   | A warm file workload, each of the 15 types | 5.38 to 5.98 s | 2.10 to 2.66 s | at most 3.0 s |
   | A warm window workload | 46.55 s | 28.14 s | at most 30 s |
   | The first window workload, with its compile | | 78.94 s | |

### F4 The check of the code that runs

1. A probe runs the window workload and the file workload of each type in a new process with
   `--trace-compile`. In each process it sets both functions that the change touches,
   `_wait_for_quiet_window` and `run_application_workload`: in two processes with their bodies of
   before the change, and in two with their bodies of after. So the four processes have the same
   images, and each compiles the two functions in the same way.
2. The stable list of before holds each line that both processes of before give. Each line of
   the stable list must be in a list of after, except the lines that name the two functions or
   their closures.
3. The record is `code-check-1/`, with the four lists and the lines that are only in one side.

*Done, and the bar does not hold* (2026-12-14, `holder-tree/code_check.jl`,
`holder-tree/code_check.py`, record `holder-tree/record/workload/code-check-1/` of the study,
commit of the branch `fb0c1ed7e`). The four processes ran one after the other in one job, each
with no failed run.

| The list | Lines |
| --- | --- |
| Before, process 1 / process 2 | 21,640 / 21,103 |
| The stable list of before | 21,103 |
| After, process 1 / process 2 / in either | 22,223 / 22,271 / 22,272 |
| Stable lines of before that no list of after holds | 5, and 0 that name a changed function |
| Lines of after that no list of before holds | 657 |

The 5 lines (`missing.txt`), each a method instance that a list of after does not hold:

- `ProjecturedPlatform.GestureTrackingModule._join_operations(::ReplaceViewStateOperation,
  ::ReplaceViewStateOperation)`;
- `ProjecturedPlatform.TooltipModule._join_operations(::ReplaceViewStateOperation, ::Nothing)`;
- `ProjecturedPlatform.WidgetModule._join_menu_operations(::ReplaceViewStateOperation,
  ::Nothing)`;
- `ProjecturedKernel.ReferenceModule.annotate_reference_types` for a `WidgetScrollPane` and for a
  `WidgetTabbedPane`, each with `ReactiveCell{Any}` in each field, and a `ConcreteReference`.

The lists of after hold the same functions with other argument types: `_join_operations` of
the gesture tracking 11 times (12 before), of the tooltip 16 times (15 to 16 before),
`_join_menu_operations` 16 times (16 before), and `annotate_reference_types` one time for each
of the two panes (one to two before). So the joins of the after runs see other combinations of
operations in a frame, and two panes are not built with these cell types. Two runs of the same bodies differ: before-1 holds 537
lines that before-2 lacks, and after-2 holds 49 lines that after-1 lacks. But each of the 5 lines
is in both runs of before and in no run of after, so the difference comes from the change, not
from the noise between runs. The first run of the window workload in these processes,
with its compile and under the load of the machine, took 100.7 and 155.7 s before, and 73.5 and
74.7 s after.

*The check of each half* (2026-12-14, on the owner's word "yes, run the two code checks"). The
probe takes two more sides: `wait` sets the new wait and the old body of
`run_application_workload`, and `pointer` sets the old wait with its 0.25 s and the pointer
limits. Four more processes ran in one job, wait and pointer two times each, each with no failed
run. Record: `wait-1`, `wait-2`, `pointer-1`, `pointer-2`, `missing-wait.txt`,
`missing-pointer.txt`, `only-wait.txt`, `only-pointer.txt.gz` and `halves.log` in `code-check-1/`.

| The side | Process 1 / process 2 / in either | Stable lines of before that it lacks | Its lines that no list of before holds |
| --- | --- | --- | --- |
| `wait` | 21,380 / 21,381 / 21,381 | 0 | 3, each a method of `Base` |
| `pointer` | 22,279 / 22,330 / 22,330 | 5, the 5 lines above | 715 |

- The new wait changes no code that the workloads run. Its 3 new lines are `in(::String,
  ::NTuple{4,String})` and two `isequal` of tuples.
- The pointer limits change the code that the workloads run. Of the 715 new lines, 381 are
  methods of `ProjectionModule`, 164 of `DocumentModule` and 113 of `GestureBindingModule`. 36
  name a function of the tooltip, such as `_find_widget_tooltip`, `make_tooltip_operation` and
  `_as_tooltip_document`. So with a dwell of 0.1 s, the window shows a tooltip in more places.
- The pointer side compiles the same functions as the 5 lines, with other argument types:
  `TooltipModule._join_operations(::ReplaceViewStateOperation, ::CompoundOperation)` in place of
  `(…, ::Nothing)`, a `_join_menu_operations` of four `ReplaceViewStateOperation` and an
`OpenWindowOperation` in place of `(…, ::Nothing)`, and
  `annotate_reference_types` for an `Assistant` and a `WorkspaceExplorer` in place of the two
  panes.
- One possible cause, not shown: with 0.1 s for each, the dwell timer and the double click timer
  fire in the same frame, and the joins get two operations where they got one before. With the
  defaults of 0.5 s and 0.3 s, the two timers fire in different frames.
- The times in `halves.log` are of first runs with their compile, and the two sides use different
  waits, so they are no measure of a half.

*The check of a dwell of 0.2 s* (2026-12-14, on the owner's word "yes, run the check with
0.2 s"). The side `apart` has the new wait, a dwell of 0.2 s and a double click time of 0.1 s, so
that the two timers fire in different frames. Two processes, each with no failed run. Record:
`apart-1`, `apart-2`, `missing-apart.txt`, `only-apart.txt.gz`, and the end of `halves.log`.

| The side | Process 1 / process 2 / in either | Stable lines of before that it lacks | Its lines that no list of before holds |
| --- | --- | --- | --- |
| `apart` | 21,770 / 21,927 / 21,927 | 2 | 306 |

- The 3 joins come back: both processes hold `_join_operations` of the gesture tracking and of
  the tooltip, and `_join_menu_operations`, with the argument types of before. So the two timers
  that fired in one frame caused their loss.
- The 2 lines of `annotate_reference_types` stay lost. Each list of before calls it on the
  `WidgetScrollPane` and on the `WidgetTabbedPane` with a `ConcreteReference`, and before-1 also
  with an `EmptyReference`. The side `apart` calls it on the two panes only with an
  `EmptyReference`. So a dwell of 0.5 s reaches a call that a dwell of 0.2 s does not reach. Its
  caller is not found.
- So the workload keeps the defaults of `PointerSettings` (decision 3, changed). The code of the
  branch is the code of the side `wait`, which loses no line. This is the result of F4.

### F5 The tree

1. Load `ProjecturedPlatformTest` one time with the Julia of decision 7 in the worktree, so that
   the depot gets the package files for that Julia before the runs that are measured.
2. Run the tree two times as decision 7 says: `workload-a` and `workload-b`.
3. Compare each measure with `level-4a` and `level-4b`, and the checks of the stop with those of
   `level-4a` and `level-4b`.
4. Remove the store `/var/tmp/h8/store-workload`.

*Done, and each bar holds* (2026-12-14, `26e10bc61`, a load average of 1 to 9). Point 1 compiled
12 packages in 34 s. The tree `julia-image-levels` is at `42d934bcb5`, with its system image of
2026-12-14 11:46, the image of `level-4a` and `level-4b`. Its version line still names
`161b4589bd`. The worktree differs from the worktree of `level-4a` (`8982cf753`) only in
`ApplicationWorkload.jl`. Records: `holder-tree/record/workload/workload-a` and `workload-b`.

| The measure | The stock way | `level-4a`, `level-4b` | `workload-a`, `workload-b` |
| --- | --- | --- | --- |
| The edit to the last result, W0 / W1 / W2, empty store | 56.4 / 26.1 / 113.9 s | 2.4 / 8.5 / 15.1 s | 2.3 / 5.3 / 11.4 s |
| The same, full store | | 2.4 / 8.3 / 14.6 s | 2.4 / 5.1 / 11.3 s |
| The three worktrees are ready, empty store and full store | 284.6 s | 61.9 and 14.2 s | 57.2 and 11.3 s |
| The peak of the sum of Pss after the edit | 12,033 MB | 2,868 and 2,997 MB | 2,732 and 3,215 MB |
| The processor time after the edit | 301 s | 37 and 35 s | 34 and 34 s |
| `test_file_workload` in a holder | | 5,564 to 5,683 ms | 2,420 to 2,568 ms |

- The last result of W1 comes 3.2 s earlier in both runs, and that of W2 3.7 and 3.3 s earlier.
  The bar is 2.5 s.
- `test_file_workload` stays the longest part after the edit, with 2.42 to 2.57 s. The next is
  `test_roster_table`, with 1.72 and 1.83 s.
- The peak of Pss after the edit of `workload-b` is 7.3 % above `level-4b`. The bar is 10 %. The
  peak of `workload-a` is 4.7 % below `level-4a`. Each other measure is better than in `level-4a`
  and `level-4b`, and each is better than the stock way.
- Each run has the 46 part runs of `level-4a` and `level-4b`, each `done`, with the same counts of
  pass, fail, error, broken and old code. No part made or compiled an old body.
- The checks of the stop give the results of `level-4a` and `level-4b`: `stop_failed`,
  `jump_failed` and `jump_other_form` are 0. The facts of the stop differ in times, in frozen
  bytes, in 1 to 7 pages of jumps, and in 1 to 7 leaf entries. The image of R holds 153,950 code
  instances, 2 more than before, because the platform changed.
- The store, 270 MB, and the folders of the two runs are removed.

### F6 The result goes into the study

1. ~~Write the facts into this plan, into a new section of the README of `holder-tree`, and into
   the README of `one-server`.~~ Done: the section "The waits of a workload" of
   `holder-tree/README.md`, a paragraph in "The stop of a change at an equal summary" of
   `one-server/README.md`, and the entry of the index `plan/pending/README.md` of
   CompilerServer.jl (branch `one-server`, `3ad03ee` and `2283f61`).
2. ~~Move this plan to `plan/done/`.~~ Done.

## 6. The measures and their bars

The bars of F2 and F3:

- The suite `test_platform` gives 0 unmarked `Fail`, 0 `Error`, and the result `done` for each
  part. The 15 runs of F2 point 2 pass.
- Each workload of probe 2 ends with no error. A warm run of the file workload of each type takes
  at most 3.0 s, against 5.38 to 5.98 s. A warm run of the window workload takes at most 30 s,
  against 46.55 s. These bars are for the new wait only (decision 3, changed). The estimates are
  2.1 to 2.7 s (5.38 to 5.98 s less 13 × 0.25 s) and about 27.5 s (46.55 s less 76 × 0.25 s).
  With the pointer limits, the bars were 1.5 s and 12 s.

The bar of F4: each line of the stable list of before is in a list of after, except the lines
that name the two functions or their closures.

The bars of F5, against the table of the records (1 MB = 1,024 kB):

| The measure | The stock way | `level-4a`, `level-4b` |
| --- | --- | --- |
| The edit to the last result, W0 / W1 / W2, empty store | 56.4 / 26.1 / 113.9 s | 2.4 / 8.5 / 15.1 s |
| The same, full store | | 2.4 / 8.3 / 14.6 s |
| The three worktrees are ready, empty store and full store | 284.6 s | 61.9 and 14.2 s |
| The peak of the sum of Pss after the edit | 12,033 MB | 2,868 and 2,997 MB |
| The processor time after the edit | 301 s | 37 and 35 s |

- `test_file_workload` takes at most 3.0 s in each holder. The estimate is about 2.3 s.
- The last result of W1 and of W2 comes at least 2.5 s earlier than in `level-4a` and
  `level-4b`. The estimate is about 3.3 s: `test_file_workload` stays the longest part, and ends
  about 2.3 s after its start in place of 5.6 s.
- These two bars are for the new wait only (decision 3, changed). With the pointer limits, they
  were 2.0 s and 3.0 s, with an estimate of about 4 s.
- The last result of W0, and each other measure of the table, is at most 10 % worse than in
  `level-4a` and `level-4b`.
- Each measure is better than the stock way.
- Each of the 46 part runs ends with `done`, with the counts of passes of `level-4a` and
  `level-4b`. The checks of the stop give the results of `level-4a` and `level-4b`.

## 7. What can stop the work

When one of these is true, the work stops at that step, and the plan gets the facts:

- A workload throws an error, or a test fails, in any run of F2, F3 or F5.
- The check of F4 finds a line of the stable list of before that no list of after holds, and that
  does not name the two functions.
- A bar of section 6 does not hold.

No step is added when the work stops.

## 8. Not in this plan

- The time of the package images of `ProjecturedPlatform` and of the domain packages, and of the
  build of the binary. They run the same workloads, so their waits become shorter, but this plan
  does not measure them.
- The suites of the packages above the platform: `ProjecturedSDLTest` with `test_sdl_workload`,
  and the integration tests with `test_file_workloads` and `GestureCompileTest`. The land runs
  only the suite of the changed package, and the CI runs the others after a push.
- The next longest parts of W1 and W2: `test_roster_table` and `test_program_task`.
- A clock of the workload that the editor reads (B4), and a declared count of the work of the
  tasks off the loop (A5).
- The land, the push, and the new record of the calls of the tests after a land.

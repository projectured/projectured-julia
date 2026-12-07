# A test session answers an edit fast

Status (2026-12-05): DONE. The owner, 2026-12-03: "I agree with the proposals, implement".
Landed on `main` `78fe68339` on 2026-12-04; step 2 after the land, with the two layers of the
seed that the owner agreed to.

## 1. The purpose

The owner, 2026-12-03: "Currently both test time and test peak memory usage are problems." And,
after the facts of the run before a land and of the sessions: "The test sessions slow down
development. We should reduce that first. Let's write a plan".

A test session is the tool of an agent in a worktree: edit, send a request, read the result.
When a request takes a minute, the agent tests each change. When it takes 25 or 50 minutes, the
agent waits, and the work of a day is a few changes.

## 2. The words of this plan

- **Session.** One run of `tool/run-tests.jl --stay` for one worktree. It keeps its workers.
- **Request.** One call of `tool/run-tests.jl --send`. It names parts, or it asks for the parts
  of the changes (`--changed main`).
- **Wait.** The time from the request to its result.
- **Worker.** One Julia process of a session. It loads one test package and runs its parts.
- **Load.** What a new worker does before its first part. Julia compiles again each package
  whose files changed, and each package above it.
- **Rule of the folders.** The selection for `--changed` when no map is stored: the tests of the
  package of a changed file and of each package that uses it.

## 3. What was measured

The source is the stored results of four sessions on this machine, from 2026-11-27 to
2026-12-03: the worktrees `json-no-selection` (156 requests), `print-in-a-cell` (23),
`content-print-no-view` (7) and `chart-ticks-and-markers` (6). The wait of a request is the time
in its name to the time of its end file. The machine has 32 cores and 61 GB, and other jobs ran
on it. The logs go away with the depots, so the numbers are here.

192 requests waited 39.4 hours in sum.

| Kind of request | Requests | Wait in sum | Middle wait | Longest |
|---|---|---|---|---|
| Few parts, under 5 minutes | 107 | 1.4 h (3 %) | 14 s | 4.8 min |
| Few parts, 5 minutes or more | 47 | 19.8 h (50 %) | 24.5 min | 69 min |
| About 700 of the 800 parts | 22 | 18.2 h (46 %) | 51 min | 96 min |
| No part | 16 | 0.1 h | 1 s | 3.5 min |

- **The fast case works.** A request for 1 part to a warm worker takes 14 s in the middle case.
- **The load.** The logs print 55 loads. 35 are loads of `ProjecturedTest`: 22 minutes in the
  middle case, 64 minutes at most, 11.6 hours in sum. 27 loads took more than 5 minutes.
- **The 47 slow requests of few parts.** Their parts are 4 in the middle case.
  - 18 hold a printed load of 5 minutes or more: 9.9 hours of wait, 7.4 hours of it load.
  - In 7, one slow part is half of the wait or more: 1.8 hours.
  - For 22, the log does not say what the request waited for: 8.0 hours. In 3 of them a worker
    stopped at its memory limit, and in 3 Revise did not apply a change. A new worker starts
    then, and the log prints no load for it. Two examples: 1 part of 2.1 minutes waited 26.8
    minutes after a memory stop, and 4 parts of 0.7 minutes waited 24.5 minutes.
- **The 22 requests of about 700 parts.** Each used the rule of the folders, because no map of
  a commit before the fork is stored. The stored map is of `7cd53ced0`, 390 commits behind
  `main`, and the lookup walks 200 commits. The parts took 22.7 hours in sum, and 79 % of that
  was compile. 7 of the requests also hold a load of 5 minutes or more.
- **Memory.** A worker stopped at its limit of 8 GB in 12 requests. The peak of the job of a
  session was 14.8, 25.0 and 25.3 GB (three sessions). All jobs of the machine share 48 GB.
- **Stale lists.** A branch that changes a package makes the recorded calls of the packages
  above it stale. The first request of `content-print-no-view` printed 104 warnings of the form
  "1699 of the 15397 recorded calls of ProjecturedPlatform no longer resolve".

### The load with no recorded calls (measured 2026-12-03)

A worktree of `main` `f067d2a50`, stock Julia 1.13.1, `precompile_calls = "none"` for each of
the 122 packages of the repository in `environment/all/LocalPreferences.toml`. The change of
the preference makes each package compile again, as an edit in the lowest package does. Other
jobs ran on the machine, a land run of 17 to 22 GB among them.

| What | Cores | Time | Peak of the job |
|---|---|---|---|
| `using ProjecturedTest`, all packages compile again | 8 | 272 s | 3.7 GB |
| The 23 parts of `test_json`, a new process, one worker | 4 | 197 s, 190 s of it compile | 1.6 GB |
| The 87 parts of `test_kernel`, a new process, one worker | 4 | 396 s, 268 s of it compile | 2.6 GB |

- Each part ended with the counts of `main`: 1,443 and 5,470 pass, 0 fail, 0 error.
- The same load with the recorded calls was not measured on that day: its job of 20 GB found
  no room on the machine in 15 minutes. The numbers to compare with are older or from other
  conditions: 22 minutes in the middle case for the loads of the sessions (this section), 9 min
  46 s and 16.8 GB for the test images alone (2026-11-22), 7.6 s for the parts of `test_json`
  with their list (2026-11-21), 133 s for the parts of the kernel with theirs (2026-11-22).
- So `"none"` moves the compile. A new worker is ready in about 4.5 minutes with 3.7 GB, in
  place of about 22 minutes and up to 17 GB. Each part that it runs then compiles what it
  uses: the parts of `test_json` take about 3 minutes in place of 8 s.

## 4. The causes

1. **A new worker waits for the compile of the packages.** After an edit in a low package, each
   package above it compiles again, with its recorded calls. A session starts a new worker at
   its start, for a test package that has no worker, after a memory stop, after a change that
   Revise can not apply, and when the session ended a worker to get room.
2. **A request for the parts of a change runs about 700 parts.** `CLAUDE.md` tells an agent to
   send `--changed main --level fast` after each change. With no usable map this is the rule of
   the folders, and a change of a low package selects almost all parts.
3. **Most of the time of those parts is compile**, 79 %.
4. **A worker grows to its limit**, stops, and the next worker pays cause 1.

## 5. What exists

- **The preference of a package** (`compile-ahead.md`, U3, U4, Decision 6). `precompile_calls`
  is `"recorded"` by default. With `"none"` a package loads fast and compiles later, as needed.
- **The lists of the test packages** (Decision 11, the answers of the owner of 2026-11-21). The
  image of a test package holds the compiled code of its parts. The decision names its cost: "a
  longer precompile of the test package after a change below it". Measured on 2026-11-22, for
  all the test images and not for the packages below them: 9 min 46 s and a peak of 16.8 GB
  with the lists, 232 s and a peak of 2.0 GB with `"none"`. CI uses `"none"`.
- **The gain of a list.** The parts of `test_json` in a new process: 118 s with no list, 7.6 s
  with the list (2026-11-21).
- **The plan of the tested commits**
  ([a-change-runs-only-the-tests-that-it-reaches.md](a-change-runs-only-the-tests-that-it-reaches.md),
  approved on 2026-12-01, in work in another session on the branch `tests-from-tested-commit`;
  no step is marked done there on 2026-12-03). It is the cure of cause 2. With a usable map,
  one changed line selects 6 of 782 parts in the middle case, 4 % of the time of all parts. A
  map made on this machine took 1 h 47 min with a peak of 19 GB (2026-11-21).
- **The design of an incremental and reactive system**
  ([an-agent-gets-a-cheap-cycle-and-a-user-gets-a-fast-application.md](an-agent-gets-a-cheap-cycle-and-a-user-gets-a-fast-application.md),
  §12, in work in another session). It is the way to a wait of seconds. Its proof P1
  (2026-12-01): a copy of a loaded test process, made by `fork` in 6 to 13 ms, runs each of 383
  fast parts with the right counts. But a copy compiles its part again, and 97 % of the time
  of a fast part of the platform is compile. So the copies pay off only when a process gets
  machine code from a store, which is its proof P4.
- **The compiler server today** (the answer of its session, 2026-12-03, from `STATUS.md` of
  `CompilerServer.jl-test-project`). A test worker can not use it today:
  - No image with the test packages was built. The image of the application holds 39 of the
    128 dependencies of `environment/all`.
  - A process that starts with the image and gets the edits of a worktree is checked on a small
    test project only. On projectured it is not measured.
  - It needs the master of Julia with a series of our commits (1.15.0-DEV). The tests run on
    stock 1.13.1 today. The fast parts are green on that Julia since 2026-12-02.
  - The first build of the application image takes 28 minutes with stored parts of an earlier
    build and 45 to 52 minutes with none, and its job needs a limit of 29 GB. An edit of a
    struct, a macro, a new module or an export takes the whole image: about 15 minutes, 16 GB.
  - A new body of a kernel function gives a new executable in 6.6 to 15.9 s. But one edit of
    two kernel functions ends the code of 41,164 callers (its proof P5, 2026-12-03), and a
    process compiles at the first call what the small file does not hold.
  - No plan of the whole system exists there. A step starts only on the word of the owner.
- **The peak memory of a compile is a requirement.** The owner, 2026-12-03, as that session
  reports it: "the compilation peak should be much smaller to be able to run multiple tests,
  ides, etc. on the same machine".
- **Who cures what.** Cause 2 has its plan and its session. The wait of seconds has its design
  and its session. No plan covers cause 1 and cause 4 for the sessions of today.

## 6. Decisions

### 6.1 Decisions of the owner

- **O1. The packages of a worktree session compile with `"none"`.** The owner, 2026-12-03: "yes,
  use none in the worktree sessions". The question was: in the test session of a worktree, can
  the packages compile with `precompile_calls = "none"`? The example of the question: after an
  edit of one kernel line, a new worker is ready in about 4.5 minutes in place of about 22, and
  the 23 parts of `test_json` then take 3 min 17 s in place of 8 s. A request to a warm worker
  stays at 14 s.
- **O2. After a change, an agent asks for the parts that it names.** The owner, 2026-12-03: "yes,
  agreed". The question was: `CLAUDE.md` tells an agent to send `--changed main --level fast`
  after each change; with no usable map this runs about 700 parts, 51 minutes in the middle
  case of the 22 requests of §3, and with O1 a new worker compiles more in such a request; does
  the rule change to a request for the parts that the agent names after a change, and one
  request `--changed main` before the land? The recommendation was: yes, until the plan of the
  tested commits gives a map. That plan then makes `--changed` the small request again.

### 6.2 Decisions approved with the plan

The assistant proposed each of these. The owner approved them with the plan on 2026-12-03.

- **P1. The unit is the worktree, not the session.** A probe and the run before a land are new
  processes of the same worktree. With the recorded calls, each of them compiles every package
  again with its lists after a low edit, also beside a session that uses `"none"`. So each
  Julia process that `julia-worktree run` starts for a worktree compiles the packages of the
  repository with `"none"`: a worker of the session, a probe, the recorder of the calls, and the
  run before a land. `main`, the seed, CI and the binary keep what they have today.
  - What this costs the run before a land is not measured. The nearest numbers are of
    2026-11-22, a run of all parts on `main` with new lists: the lists took 60 minutes from the
    sum of the times of the parts (12,396 s to 8,809 s), and the compile of the test images
    with the lists took 9 min 46 s with a peak of 16.8 GB. On a branch the lists are partly
    stale, so they save less. Step 4 measures the run.
  - Rejected: an option of the runner, for the session only. A probe and the run before a land
    then still compile the lists, about 22 minutes and up to 17 GB after each low edit.
- **P2. The preference comes from an environment in the load path.** The value must reach each
  process of a worktree, for each `--project`, and no process of `main`. So the repository
  holds one more environment folder, `environment/worktree`. Its `Project.toml` names each
  package of the repository under `[extras]` and gives it `precompile_calls = "none"` under
  `[preferences]`. `julia-worktree run` puts this folder first in `JULIA_LOAD_PATH`, for the
  worktree and for each worktree of `--with` that has the folder. Julia 1.13.1 reads the
  preferences of a package from each environment of the load path that names the package under
  `deps`, `extras` or `weakdeps`, and the first environment wins (`Base.collect_preferences`). A
  guard test checks that the file names each package of `package/`. Nobody tried this yet:
  step 1 checks it first.
  - Rejected: a `LocalPreferences.toml` that the tool writes into `environment/all`. It reaches
    only the processes of that project, the tool must know the names and the preference of
    each repository, and the file stays in the worktree with no mark in git.
- **P3. The seed holds the compiled files of both values.** With P1, a new worktree with no
  change compiles every package at its first load, because the seed holds only the files of
  `"recorded"`: about 4.5 minutes in place of 5 s. So `julia-worktree seed` compiles the main
  checkouts two times, with and without the environment of P2. The name of a compiled file
  holds the hash of the preferences of its package (`Base.compilecache_path`), so both files
  stay in one depot. Step 2 checks that.
- **P4. `compile-ahead.md` holds the decision.** It gets one more decision: in a worktree, each
  package compiles with `"none"`, with the numbers of §3. Decision 11 keeps its text for `main`.

## 7. Steps

Do the work in a worktree that `workspace/bin/julia-worktree` makes, on the branch
`worktree-compiles-none`. Make one commit for each step. `workspace/bin/julia-worktree` is not
in a repository: keep a copy of the file of before until the plan lands.

- [x] 1. **A process of a worktree compiles with `"none"` (O1, P1, P2).** Done 2026-12-03; the
  facts are under "What the work found". First check P2 with a
  folder that is not in git: the reader of `source/tool/precompile/` gives `"none"` for a
  package of the platform and for a test package, in a worker of a session, in a probe with
  `--project=package/ProjecturedKernelTest`, and in `tool/record-test-calls.jl --list`; and it
  gives `"recorded"` in the main checkout. Then add `environment/worktree`, its guard test, and
  the load path in `julia-worktree run`. **Done when:** in a new worktree with one changed line
  of the kernel, a new worker of a session loads `ProjecturedTest`, the log holds no warning of
  a stale list, and the plan holds the time and the peak of that load.
- [x] 2. **The seed holds both (P3).** Done 2026-12-05 with two layers of the seed ("What the
  work found", the last entry). **Done when:** after one run of `julia-worktree seed`, a
  new worktree with no change loads `ProjecturedJSONTest` in seconds through `julia-worktree
  run`, the main checkout loads it in seconds with no compile, and the plan holds the time and
  the peak of the seed run of before and of after.
- [x] 3. **The texts (O2, P4).** Done 2026-12-03: also the package document of the precompile
  tool, and the help text of `julia-worktree`. `compile-ahead.md`, the section "The compiled code of the tests"
  of the testing guide, "The cycle of a change" of `CLAUDE.md`, and the help text of
  `julia-worktree`. The rule of O2 goes into `CLAUDE.md` and into the testing guide in this
  step. **Done when:** each text says what a process of a worktree compiles, no text says that
  a worker of a worktree starts from the recorded calls, and "The cycle of a change" gives the
  request of O2.
- [x] 4. **The run before the land of this plan is the measure of P1.** Done 2026-12-04 with the
  third run, on `merged`: 89 minutes, 418 minutes, 357 minutes, 32.4 GB ("What the work found").
  The run of `326abbbb515e` ran on the stock 1.13.1, so the clock is not a like comparison: the
  fix of libunwind makes each throw cheap. The compile of the parts is 2.2 times as large. It runs all the parts in
  the worktree of this plan, so it runs with `"none"`. Write its time on the clock, the sum of
  the times of its parts, their compile, and the peak of its job into the plan, beside the run
  of `326abbbb515e`: 123 minutes, 352 minutes, 162 minutes, 26 GB. **Done when:** the plan
  holds the four numbers. If the time on the clock is more than 150 minutes, the report of the
  land says so and asks the owner about the run before a land.

### What the work found

- **Step 1, the check of P2 (2026-12-03, the worktree at `main` `f2957cebb`, 5 cores).** Three
  processes of the worktree printed the preference of a package and the name of its compiled
  file:
  - `--project=environment/all`, with the load path of the tool: the kernel, the platform and
    `ProjecturedJSONTest` read `"none"`. The load took 141 s.
  - `--project=package/ProjecturedKernelTest`: the kernel and its test package read `"none"`.
    A new worktree has no `package/*/Manifest.toml`, because git ignores it, so this project
    needs `Pkg.instantiate()` first. That is so before this plan too.
  - `--project=environment/all` with no `JULIA_LOAD_PATH`, as in the main checkout: the kernel
    and the platform read `"recorded"`, from other compiled files. The load took 270 s,
    because the seed is behind `main`.
- **Step 1, the measure (2026-12-03, 6 cores, three other jobs on the machine).** A session
  in the worktree, and one blank line added to `source/kernel/cell/CellInterface.jl`, which is
  not sealed. The first request asked for `test_worktree_environment` of `ProjecturedTest`. It
  waited 439 s: "Loaded ProjecturedTest in 402.6 s". The peak of the job of the session was
  2.8 GB, and the log held no warning of a stale list. With the recorded calls, the loads of
  `ProjecturedTest` in the sessions of §3 took 22 minutes in the middle case and 64 minutes at
  most, with jobs of up to 25 GB.
- **Step 1, the place on the load path (changes P2).** The environment comes last on the load
  path, after the default entries of Julia, and not first. Julia merges the preferences of each
  environment of the load path, and an environment before another one wins. So in the last
  place the environment gives `"none"` to each package that no other environment sets, and an
  explicit setting in the project of a worktree still wins. The builder needs that: it writes
  `precompile_calls` of each package of a build into the active project of the build, so a
  binary built in a worktree keeps the value of its build. In the first place, the environment
  would have given that binary `"none"` with no message. A person who wants `"recorded"` or
  `"live"` for one package in a worktree writes it into `environment/all/LocalPreferences.toml`.
  The default environment of the user, `~/.julia/environments/v1.13`, names three packages of
  the repository and sets no preference. `julia-worktree run` writes `JULIA_LOAD_PATH` as an
  empty entry, which Julia expands to its default load path, then the folder.
- **Step 1, the recording and the measures of compile ahead (keeps Decision 7 of
  `compile-ahead.md`).** A recording traces the workload of one package at `"none"`. It put its
  own environment first on the load path of its processes and then the load path that it
  inherits. In a worktree, the packages below the recorded one would then also get `"none"`, so
  the trace would see the calls that their images hold on `main`, and a list recorded in a
  worktree would hold more calls than one recorded in the main checkout. The recording after a
  land runs in a worktree, so this is the case of each recording. A measure of compile ahead
  has the same need: the first window, the gestures, the images of an environment and the
  session of the README measure what the recorded calls give. The gesture measure runs a
  written binary package, whose project sets the preference of each package, so it needs no
  change. So each of the other processes
  starts with the default load path of Julia, `DEFAULT_JULIA_LOAD_PATH` of
  `ProjecturedPrecompile`, and a recording puts its own environment before it. The review of
  the change found this: a first version left out only `environment/worktree` of its own
  repository, which kept the environment of a projectured-julia worktree that an omnet-julia
  worktree mounts. An empty `JULIA_LOAD_PATH` gives an empty load path, not the default; the
  value is one separator, which Julia expands to its default load path.
- **Step 1, the processes that set their own load path.** The checks of a built binary set
  `JULIA_LOAD_PATH` to an empty value, so the binary loads nothing from an environment. Three
  tests start a process with their own load path and so without the environment:
  `test_umbrella_loads_integrations` and `test_essential_names` (`"@:@stdlib"`),
  `test_standard_library` and a part of `test_code_execution` (`"@"`). In a worktree with an
  edit below a package, such a process compiles the package with its recorded calls, as before
  this plan.
- **Step 2, the check comes after the land.** `julia-worktree seed` compiles the main checkouts,
  and its second pass reads `environment/worktree` from the main checkout of the repository.
  The main checkout gets the folder with the land, so the check of step 2 runs right after the
  land: one run of `julia-worktree seed`, then a new worktree of `main`. Until that run, a new
  worktree compiles each package at `"none"` at its first load, about 4.5 minutes. The seed
  keeps both kinds of file: the name of a compiled file holds a hash of the active project and
  of the preferences that the package read, so the two files of a package do not replace each
  other, and Julia keeps up to 10 files of a package in a depot.
- **Step 1, the environment.** It names the 122 packages of `package/`, the two stand-ins of
  binary packages (`Cairo_jll`, `alsa_plugins_jll`) included. A package that does not read the
  preference does not compile again because of it: the hash of the preferences in the name of
  a compiled file covers only the preferences that the package read while it compiled. The
  static guards, `tree.jl` included, accept the new folder.
- **Step 4, the run of all the parts at `"none"` (2026-12-03, the branch at `f94aa1d4f3a2` on
  `main` `7a04d3929`).** The four numbers, beside the run of `326abbbb515e`:

  | | `326abbbb515e` | this run |
  | --- | --- | --- |
  | time on the clock | 123 min | 130 min |
  | sum of the times of the parts | 352 min | 494 min |
  | compile in the parts | 162 min | 344 min |
  | peak of the job | 26 GB | 33.6 GB |

  The run does not pass. Two parts went past the limits that the runner takes from the record
  of `main`: `test_acp_connection` went over 1536 MiB two times (646 MB on `main`), and
  `test_catalog_clicks(julia, rst, xml, json, yaml, syntax)` stopped at 1800 s with no output
  (452 s on `main`). On the 752 parts of both runs, the parts took 43 % more time: the compile
  moves from the images into the parts. One check of `test_editor_memory_cycle` failed: the
  known growth of store 3 showed at `FileSystemDirectory].key.elements`, one level above the
  path that `_MC_KNOWN_GROWTH` names.
- **Step 4, the limits of the parts at `"none"`.** The memory limit of a part comes from the
  record of `main` (`--memory-from auto`: 1.25 times the peak of the part, 1536 MiB at least).
  The record of `326abbbb515e` comes from a run with the recorded calls, so its limits are too
  small for a run at `"none"`. This happens one time: the run before the land of this plan
  stores a record at `"none"`, and each later run that reads it runs in a worktree, so at
  `"none"` too. The run before a land keeps `"none"` (P1 does not change). A proposal of an
  option of `julia-worktree run` for the recorded calls in the run before a land was withdrawn.
  The time limit of a part is in its entry of the suite, not in the record:
  `test_catalog_clicks(julia, rst, xml, json, yaml, syntax)` has 1800 s.
- **Step 4, `test_editor_memory_cycle` alone at `"none"` passes** (1 pass, 3 broken, 348 s, of
  which 233 s compile, job peak 2.6 GB). It showed the three known growths and no growth at
  `FileSystemDirectory].key.elements`. So the fail of the run of all the parts is a check that
  fails at some times: the growth of store 3 moved one level up from the path that
  `_MC_KNOWN_GROWTH` names.
- **Step 4, the click group that stopped at 1800 s has no endless walk.** In a process alone at
  `"none"` (4 cores), each of its 120 examples ends with no fail: 411 s of clicks in all,
  `syntax/leaf` 71 s the longest, 6,509 operations. The worker of the run of all the parts had
  logged 4,887 operations when it stopped, so it was about three quarters through, about five
  times slower than alone. That worker ran `test_catalog` first (1,245 s, a live heap of 2.6 GB
  at its end, 1.0 GB on `main`), beside nine other workers on 10 cores.
  - Not `test_catalog` before it: in one worker with the limits of the run of all the parts (4
    cores), `test_catalog` took 1,089 s and then the group 523 s, of which 293 s compile.
  - Not a full machine: the group ran from about 17:22 to 17:52, and in that half hour the job
    used 1 h 41 min of processor time, 3.4 of its 10 cores on average.
  - The cause is a worker that compiled much code before. One worker that ran the 34 parts of
    worker 12 in their order (4 cores, no other worker, 8 GB) stopped the group at 1800 s
    again, after 4,214 of its 6,509 operations; the 33 parts before took about the same times
    as in the run of all the parts. Its stacks show the main thread in a thrown `MethodError`:
    `find_whole_part` calls `try_evaluate_reference`, `evaluate_reference_step` of an
    `ARangeReferenceStep` indexes a document that has no `getindex`, and the catch answers
    `missing`. For a document that is not an array or a string, `has_reference_step_child`
    answers `true` and "the evaluation decides" by this throw. Julia records the backtrace of
    each throw, and for each frame libunwind searches its list of the code that the JIT
    compiled (`_ULx86_64_Ifind_dynamic_proc_info`). That list grows with each function that
    the process compiles, and at `"none"` a worker compiles far more. So each throw costs more
    in a worker that has run many parts. The same cost exists on `main`, smaller.
  - The measure (4 cores, the worktree): after the process compiled 30,000 more small
    functions, one throw through 200 different functions took 146 ms in place of 12 ms, and a
    warm click walk of `json/object` 2.35 s in place of 0.56 s. The walk catches 16 throws,
    each a `getindex` on `TextString` or `TextBlock`, which have no element by number; 16 times
    about 120 ms is the time that the walk gained. In a profile of the walk, each sample in a
    throw is in the search of libunwind, and each comes from `evaluate_reference_step`. The fix
    of the throw and of the cost of a throw is not in this plan.
- **Step 4, the second run (2026-12-04, the branch rebased on `main` `a08fa3a26` as
  `95aeb9146`).** `main` had the fixes of two faults of the first run since then: a reference
  that does not reach throws nothing (`2937256cb`), and the known growth of the memory cycle at
  the level of the list (`92bac4e76`). The limits of the parts came from the record of the first
  run at `"none"` (`--memory-from /var/tmp/worktree-compiles-none-land.tsv`), which gives the full
  8 GB to a part that stopped there. The four numbers:

  | | `326abbbb515e` | first run | second run |
  | --- | --- | --- | --- |
  | time on the clock | 123 min | 130 min | 101 min |
  | sum of the times of the parts | 352 min | 494 min | 438 min |
  | compile in the parts | 162 min | 344 min | 351 min |
  | peak of the job | 26 GB | 33.6 GB | 31.1 GB |

  The run does not pass: 797 of 799 parts ended, 1 fail, 0 error, 3,823 broken.
  - The click group of `julia`, `rst`, `xml`, `json`, `yaml` and `syntax` took 326 s (1,806 s
    and a stop in the first run, 452 s in `326abbbb515e`). `test_acp_connection` ended in 43 s
    with a peak of 1.85 GB.
  - `test_application` and `test_assistant_verbs` stopped at their limit of 600 s (339 s and
    438 s in `326abbbb515e`; 530 s and 148 s in the first run). The stacks of both at the stop
    are in a throw that searches the list of libunwind: `_zero_arg_constructible` of
    `source/platform/domain/Domain.jl` calls the constructor of each document type with no
    argument and catches the throw, to know if the type is insertable. A `@document` type with a
    field that has no default throws `UndefKeywordError` there (`FormulaFormula`,
    `WidgetTabPage`). The print of the explorer asks for the list of all candidates
    (`get_insertion_candidates(Document)`), whose cache holds only until the next definition of a
    method (`Base.get_world_counter()`), and the tests define methods often. So a print can probe
    all the types again, and each probe that fails throws. The worktree runs the release 1.13.1
    of Julia, which has no fix of the list of libunwind.
  - `test_editor_memory_cycle` failed one check: a growth at
    `….computation.rows_canvas.elements.elements`, which no known growth names.
- **The Julia of the worktrees changes (owner, 2026-12-04).** The owner: "we have to always use
  that fix in all our Julia code execution", so the code of `_zero_arg_constructible` does not
  change. Every local run uses `merged` now: `julia-worktree` has `DEFAULT_JULIA` =
  `julia-merged-next/usr/bin/julia` (1.13.4 with the fix), and the juliaup default is `merged`.
  Its seed is `~/.cache/julia-seed/1.13.4`. The next land run of step 4 runs on `merged`, so a land
  and the main checkout test the same Julia. CI runs stock Julia and has no fix.
- **Step 4, the third run (2026-12-04, `f37f2e82f`, on `merged`).** 799 parts, all done:
  3 568 306 pass, 0 fail, 1 error, 3 826 broken. 89 min on the clock, 418 min in the parts, of
  which 357 min compile, a peak of 32.4 GB. No part stopped at its limit.
  - `test_application` 393 s (327 s compile), `test_assistant_verbs` 297 s (289 s compile): the
    throws of `_zero_arg_constructible` cost nothing now. `test_editor_memory_cycle` passed.
  - The error came from the change of the Julia: `bundle_licence_texts!` read `LICENSE.md` only
    beside `bin`, where an installed Julia has it. `merged` runs from the `usr` folder of its
    source tree and has it one folder higher. `find_julia_licence` reads both places
    (`7b7bdd133` on `main`); the suite of the builder then gave 686 pass, 0 fail, 0 error.
- **The land, 2026-12-04.** `main` moved from `cf1e76810` to `78fe68339` and was pushed. The
  record of the calls after the land changed only the list of `ProjecturedPrecompileTest`.
- **Step 2, the check after the land: the seed does not hold both.** One run of `julia-worktree
  seed` on `78fe68339`: 58.5 minutes, a peak of 14.0 GB (projectured 1 955 s, projectured with
  `environment/worktree` 261 s, omnet 1 295 s). The run before the land, on `3754dab5d`: 54
  minutes, a peak of 14.0 GB (projectured 2 069 s, omnet 1 172 s).
  - A new worktree of `main` with no change loads `ProjecturedJSONTest` in 3.8 s, a peak of
    318 MB, with `precompile_calls = "none"`. That half holds.
  - The main checkout through `julia-worktree run`, in a copy of the seed, loads it in 160 s, a
    peak of 2.8 GB: it compiles `ProjecturedJSONTest` again. That half does not hold.
  - The cause: Julia names a compiled file by a hash of the active project, the Julia, the
    flags, the CPU target, and the preferences that **the package itself** reads
    (`compilecache_path` in `base/loading.jl`). A package that reads no `precompile_calls`, such
    as `ProjecturedKernelExample` (its `.reads` file is empty), gets one name for both values.
    The second pass of the seed compiles it again against the `"none"` file of
    `ProjecturedKernel` and writes it under that name, so the file of the first pass is gone.
    Then the omnet pass finds it stale and compiles it and each package above it again, 39
    projectured packages in place of 10 before the land. Each `"recorded"` file of the first
    pass that the omnet environment does not hold, such as `ProjecturedJSONTest`, stays stale.
  - So P3 is true only for a package that reads the preference. A worktree with no change is
    fast, the main checkout outside `julia-worktree` uses its own depot, and an omnet worktree
    uses the files of the omnet pass. What compiles again is the `"recorded"` form of a
    projectured package that the omnet environment does not hold, in each worktree that loads
    it with the default load path: a record of the calls, a measure of compile ahead, a run of
    the main checkout through `julia-worktree`.
  - **The remedy (owner, 2026-12-04: "Agreed" to two seed folders, in place of a read of the
    preference in each package).** The seed has two layers, and only `julia-worktree` changes:
    `seed/compiled` holds the files of the main checkouts; the pass with `environment/worktree`
    runs with the depot path `seed/worktree:seed`, so each file that it compiles goes into
    `seed/worktree/compiled` and no file of `seed/compiled` changes; the omnet pass sees only
    `seed`. The depot of a worktree copies `seed/worktree/compiled` to `compiled`, which takes
    each new compiled file, and `seed/compiled` to `main/compiled`; `run` gives the depot path
    `depot:depot/main:~/.julia:share`. A depot made before has no `main` layer and keeps its
    one entry. A process of a worktree with the default load path that compiles a package that
    reads no preference still writes it into the first depot under the name of the file of the
    `"none"` form, so a record of the calls in a worktree after an edit can replace one file of
    that worktree; the seed stays as it is. The copy of the tool of before is
    `julia-worktree.before-two-seeds` in the scratchpad of the session.
  - **The check, 2026-12-05.** One run of `julia-worktree seed` from an empty seed on `main`
    `b3afd8c12`: 62 minutes, a peak of 14.0 GB (projectured 2 381 s, the layer of a worktree
    270 s, omnet 1 079 s). `seed/compiled` holds 4.1 GB, `seed/worktree/compiled` 464 MB. The
    omnet pass compiles 10 projectured packages again, as before the land, not 39. A new
    worktree of `main` with no change loads `ProjecturedJSONTest` in 3.8 s, a peak of 463 MB,
    with `"none"`. The main checkout through `julia-worktree run` loads it in 8.1 s, a peak of
    620 MB, with `"recorded"`, where it took 160 s before. Neither load wrote a compiled file
    into its depot.

## 8. Not in this plan

- Why a worker grows to its limit of 8 GB. It needs a heap snapshot first. With O1, a stop of
  a worker costs about 4.5 minutes in place of about 22.
- The selection of the parts of a change: the plan of the tested commits.
- A wait of seconds for each request: the compiler server and its design.
- The packages of omnet-julia and of the other repositories.
- The time of the run before a land: the click sweeps, `test_export_collisions`, and the compile
  of the platform parts.
- The proofs of [a-proof-replaces-what-a-sweep-repeats.md](a-proof-replaces-what-a-sweep-repeats.md).

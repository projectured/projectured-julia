# The tests run on the Julia of the compiler server

> **Status (2026-12-08): done. Each of the 6 steps is done.** The owner answered the points
> 1 and 2 of section 9 on the same day, after the plan. The plan left open the compiled
> files of Julia 1.13 that step 6 names. The
> owner asked for the plan on 2026-12-07 ("yes, write the short plan for the tests first"),
> approved it on the same day with its proposed decisions ("yes, approved"; section 8), and
> started step 1 ("start step 1 of the plan of the tests"), step 2 ("yes, land and push,
> then start step 2"), step 3 ("yes, land and push, then start step 3"), step 4 ("yes,
> land and push, then start step 4"), step 5 ("yes, start step 5") and step 6 ("yes, land
> and push, then start step 6"). The plan is
> the first step toward the next first goal that the owner agreed on the same day: a test
> starts from the image of the compiler server. That goal gets a plan of its own.

## 1. The problem

The builds of projectured and of the omnet IDE use the Julia of the compiler server since
2026-12-07. The tests of a worktree do not: `workspace/bin/julia-worktree` starts the Julia of
before the switch, version 1.13.4. That Julia can not build a binary after the switch, and the
recorded lists of `main` do not fit it. So a test run checks the code on a Julia that no
product uses.

The owner decided the move in the plan of the switch (its D25): "I'm ok with using the compiler
server for running projectured, omnet IDE, and all tests. I would like to retire the merged
branch from these."

## 2. The goal

- Each test run of a worktree of projectured-julia and of omnet-julia uses the Julia of the
  compiler server, with no option.
- `main` is green on that Julia: a run of all the parts gives no unmarked `Fail` and no
  `Error`, and each part ends in its time and its memory.
- Nothing on this machine starts the Julia of before the switch, and its files are removed.

## 3. The facts

1. **The worktree tool names the old Julia in two lines:** its default
   (`workspace/julia-merged-next/usr/bin/julia`) and its help text. `JULIA_WORKTREE_JULIA`
   chooses another Julia. The folder `workspace/bin` is not under version control.
2. **The seed depot is one for each version of Julia.** Only the seed of 1.13.4 exists
   (4.5 GB, made 2026-12-05). No seed of the Julia of the compiler server exists, so a worktree
   on that Julia compiles each package from nothing. Since step 2 that seed exists.
3. **A depot that exists keeps its files.** Five worktrees of other sessions have a depot with
   files of Julia 1.13 only: four of projectured-julia (`content-print-no-view`,
   `json-no-selection`, `print-in-a-cell`, `tests-from-tested-commit`) and one of omnet-julia
   (`json-no-selection`).
4. **Each test part ran one time on the Julia of the compiler server** (step 17 of the plan of
   the switch, 2026-12-06). projectured-julia: 799 parts, 1 h 20 min on 10 cores, 22.7 GiB for
   the job at its peak. 7 parts passed the memory limit of their worker and pass with the
   default limit of 8 GiB. 1 check fails at some times: `test_editor_memory_cycle`, in 1 of 5
   runs. omnet-julia: 272 of 272 parts, and its three other suites.
5. **The stored records of `main` are of the old Julia.** The limit of a worker comes from them
   (1.25 times the peak there). A part needs 1.22 times the memory on the new Julia, at the
   median of 792 parts.
6. **The numbers of the cycle are of the old Julia:** a new worker after an edit in a low
   package is ready in 4.5 to 7 minutes (`CLAUDE.md`, `compile-ahead.md`; measured 2026-12-03).
   Since step 5 the documents hold the numbers of the new Julia.
7. **CI runs on the released Julia** (`version: '1'`) and does not change (P11 and D25 of the
   plan of the switch).
8. **The folder of the Julia of the compiler server has its old name,**
   `workspace/julia-linked-products-1.14`. The owner decided the name
   `workspace/julia-compiler-server-1.14` (D27). A built tree can not move: the new name needs
   a build in the new folder (380.6 s on 8 cores, 2026-12-07), and then each depot compiles
   its packages again. Since step 1 the Julia is in the new folder, and the juliaup channel
   `compiler-server` names it.
9. **No tracked document of the two repositories names the old Julia,** outside `plan/`.
10. **What belongs to the old Julia on this machine:** the tree `workspace/julia-merged-next`,
    the juliaup channel `merged`, the seed of 1.13.4, and the checkout
    `workspace/package-compiler-levy` of the fork of PackageCompiler.

## 4. Decisions of the assistant (proposed; approved with the plan on 2026-12-07)

- **P1. The folder gets its name first** (fact 8). The seed and each depot compile one time
  for a build of Julia, so the build in the new folder comes before the seed.
- **P2. The tool takes its Julia from the juliaup channel `compiler-server`,** not from a
  folder name. So one place names the Julia of this machine. `JULIA_WORKTREE_JULIA` stays.
- **P3. A worktree of before the change gets a new depot from the new seed,** by
  `julia-worktree depot WORKTREE --fresh`, when no job of it runs. Without it the worktree
  works and compiles each package one time.
- **P4. One run of all the parts on `main` gives the new records,** with the limit of 8 GiB
  for a worker. Later runs take their limits from it.
- **P5. The check that fails at some times gets no marker from this plan.** Step 3 measures it
  again. If it fails again, the report gives the runs to the owner, who decides.
- **P6. The numbers of the cycle are measured again,** and the two documents take them.
- **P7. The branches on GitHub stay:** `merged-next` of `levy/julia`, which holds the first
  plan of the compiler server, and the fork `projectured/PackageCompiler.jl`, which an old
  checkout of a colleague can still name.

## 5. The steps

- [x] **1. The Julia in its new folder** (P1): build the branch `compiler-server-1.14` in a
  checkout at `workspace/julia-compiler-server-1.14`, and point the juliaup channel
  `compiler-server` to it. Check: `julia --version` in each main checkout, and one
  start of `bin/projectured --help` and of `bin/omnet_ide --help`. The old folder stays until
  step 6.
  - **Done 2026-12-07.** No other job of `bounded-run` ran during the build and the checks.
  - **The checkout** is a worktree of the shared repository `workspace/julia`, as each other
    tree of Julia on this machine. It holds the branch `compiler-server-1.14` at
    `62c0006b64`. A branch has one worktree, so the old folder now has a detached HEAD at
    the same commit. No file of the old folder changed. A commit to our Julia is made in the
    new folder.
  - **The build:** `make -j8` on 8 cores, 7 min 38 s for the job with the downloads of the
    libraries, 7.6 GiB for the job at its peak, exit code 0. The tree takes 1.9 GB. The
    binary gives `1.14.0-beta2.37`, the commit `62c0006b64`, and it has the hooks.
  - **The channel:** `juliaup link` refuses a channel name that exists, and a remove of the
    channel needs a change of the default channel and of the two overrides first. So the one
    value `Command` of the channel changed in `~/.julia/juliaup/juliaup.json`, by a replace
    of the file in one move. The default channel and the overrides of the two main checkouts
    did not change. The way back is the old value,
    `workspace/julia-linked-products-1.14/usr/bin/julia`.
  - **The checks,** one job of 8 cores with 4 compile tasks, 10.3 GiB for the job at its
    peak. In each main checkout `julia --version` gives `julia version 1.14.0-beta2`, and
    `Sys.BINDIR` is in the new folder. `bin/projectured --help`: 194.5 s with the compile of
    the packages, then 8.8 s. `bin/omnet_ide --help`: 319.2 s, then 6.1 s. Each of the four
    starts ends with exit code 0. The warning "Some loaded packages differ from the active
    environment" (Preferences, PrecompileTools) shows at the first start of each program;
    the logs of the starts of before this step hold it too.
  - **One check more than the step names,** for a fact that the work found: the state of a
    build in place records the Julia by its version and its commit (`inputs.toml` of
    `<output>.build`), so a build does not see that the binary is another one. One build in
    place in each main checkout on the new binary: `bin/build_projectured` writes a file of
    changes in 6.8 s (14 s for the job), `bin/build_omnet_ide` in 7.5 s, and each program
    starts. So the state of the binary of the old folder serves the binary of the new
    folder, which is a build of the same commit. A built program carries its own libraries
    (`RUNPATH` `$ORIGIN/../lib`), and no file of the two outputs is a link into the old
    folder.
  - **What still names the old folder** (for step 6): the compiled files of the main depot
    that its binary wrote (`~/.julia/compiled/v1.14` takes 3.3 GB with the files of the two
    binaries), and 67 scripts and notes of the kept measures in `/var/tmp/ide-build-memory`.
    No tracked file outside `plan/` of projectured-julia, of omnet-julia and of
    CompilerServer.jl names it, and no tool of `workspace/bin`.
- [x] **2. The seed of that Julia:** `julia-worktree seed` for the two repositories. The
  record: the time and the size of the seed.
  - **Done 2026-12-07.** One job of 8 cores with 3 compile tasks, and no other job of
    `bounded-run`. `JULIA_WORKTREE_JULIA` names the binary of the new folder, because the
    default of the tool changes in step 4.
  - **The seed** is `~/.cache/julia-seed/1.14.0-beta2.37`, from projectured-julia
    `2b723a72a` and omnet-julia `6d933f027`. Its name is the version of the Julia, so a
    later commit to our Julia gets a seed of its own.
  - **The time:** 17 min 50 s for the job, and 15.7 GiB for the job at its peak. Each pass
    ends with exit code 0:

    | Pass | Time | Packages that compiled |
    | --- | --- | --- |
    | projectured-julia, the form of the main checkout | 661.2 s | 221 |
    | projectured-julia with `environment/worktree` | 77.0 s | 125 |
    | omnet-julia, the form of the main checkout | 331.4 s | 231 |

    The seed of the Julia of before the switch took 2,381.1 s, 269.8 s and 1,078.8 s
    (2026-12-05). The cause of the difference is not examined.
  - **The size:** 3.4 GB, of which 2.9 GB is the form of the main checkouts and 356 MB is
    the layer of the worktrees. The seed of 1.13.4 takes 4.5 GB.
  - **The check that the seed serves a worktree:** `julia-worktree status` gives "current"
    for each of the three passes. A depot that the tool makes from the seed for the plan
    worktree loads `ProjecturedJSONTest` in 1.4 s with no compile, on the new Julia.
  - **A fact that the seed log shows: the lists of the test packages of projectured-julia
    do not fit the new Julia.** They were recorded on the Julia of before the switch. 35
    test packages pass the limit of 10 % and warn at their compile in the main checkout:
    17,605 of their 78,000 recorded calls do not resolve (22.6 %), from 10.5 %
    (`ProjecturedDatabaseTest`) to 47.8 % (`ProjecturedYAMLTest`). No package of omnet-julia
    warns. A worktree compiles with no recorded calls, so the runs of step 3 do not use
    these lists. A test in the main checkout does, and it compiles more at its run. This
    plan records no list again (section 6): the owner decides when.
  - **Two warnings of Pkg in each pass:** the manifest of `environment/all` was resolved
    with another Julia (1.13.1 in projectured-julia, 1.13.4 in omnet-julia), and the
    project changed after the last resolve. Each pass compiled and ended with exit code 0.
- [x] **3. All the parts on that Julia** (P4, P5): in a new worktree at the commit of `main`,
  the run of "Main is green" for projectured-julia and for omnet-julia. The record: the counts,
  the time, the memory of the job, and each part that does not end. Then
  `test_editor_memory_cycle` alone, 10 runs.
  - **Done 2026-12-07.** Each run was one job of `bounded-run` with no other job, in a
    worktree at `main` with a depot from the seed of step 2. The supervisor stored the record
    of each run (P4).
  - **projectured-julia** (`604fee1fe`): 805 parts, each one `done`: 3,571,424 pass, 0 fail,
    0 error, 3,823 broken. The job took 53 min 38 s, and its memory peak was 23.1 GiB. The
    805 parts are each suite of a test package: 799 parts and the 6 parts of
    `ProjecturedPrecompileTest test_precompile`.
  - **omnet-julia** (`6d933f027`): 272 parts, each one `done`: 920,521 pass, 0 fail, 0 error,
    403 broken. The job took 31 min 33 s, and its memory peak was 25.0 GiB. The run needs
    `julia-worktree run --with <the worktree of projectured-julia>`: a first try without it
    did not start.
  - **`test_editor_memory_cycle` alone, 10 runs:** 7 runs pass and 3 runs fail, each at the
    check `@test isempty(unused)` of `EditorMemoryCycleTest.jl`. The 10 runs took 28 min
    14 s. Section 9, point 2, has the ways to treat it.
- [x] **4. The tool** (P2, P3): the default and the help text of `julia-worktree`. Then a new
  depot for each worktree of fact 3, at a time that the owner gives, because other sessions
  work in them.
  - **The tool: done 2026-12-08.** With no `JULIA_WORKTREE_JULIA`, the tool takes the binary
    that the juliaup channel `compiler-server` links. It reads it from the file
    `~/.julia/juliaup/juliaup.json`, where juliaup records its channels, and it starts no
    process for this. When the file or the link is missing, the tool stops with a message
    that names `JULIA_WORKTREE_JULIA`. The help text names the channel.
  - **The checks of the tool:** `julia-worktree status` names the Julia of the folder
    `julia-compiler-server-1.14` and the seed of 1.14.0-beta2.37. In the worktree of this
    plan, with no variable, `julia` is 1.14.0-beta2.37, and it loads `ProjecturedJSONTest`
    in 1.4 s with no compile. A wrong path in the variable, a channel that links no binary
    and a missing file each stop the tool with exit code 2.
  - **`workspace/bin` is not under version control** (fact 1), so the change of the tool has
    no commit.
  - **Since this change, each worktree starts the new Julia.** A worktree of fact 3 compiles
    each package one time at its next run, until its depot has the files of the new seed.
  - **The depots: done 2026-12-08, by another way than P3.** `julia-worktree depot WORKTREE
    --fresh` removes the whole folder of the depot, and three of the five depots also hold
    work files of their sessions (section 9, point 3). The owner chose the way that removes
    nothing. So each of the five depots got the compiled files of the new seed by the two
    copies by hard links that the tool makes for a new depot: the 424 package folders of the
    main checkouts in `main/compiled`, and the 125 package folders of the worktree layer in
    `compiled/v1.14`. The copies ran under the shared lock of the seed, and no job ran on
    the machine. Each file of before is in its place, the files of Julia 1.13 too.
  - **The check of the depots:** in each of the five worktrees, with no option, `julia` is
    1.14.0-beta2.37 and the layer `main` is on its depot path. A count with
    `Base.isprecompiled`, which compiles nothing: 192 of the 312 packages of the environment
    have a compiled file that loads in each of the four worktrees of projectured-julia, and
    330 of 399 in the worktree of omnet-julia. In the worktree `tests-from-tested-commit`,
    the 120 others are all packages of the repository: the branch is behind the commit of
    the seed, so they compile one time at its next run.
- [x] **5. The cycle, measured** (P6): a new worker after an edit in a low package, and one
  request of a part in an open test session. `CLAUDE.md` and `compile-ahead.md` take the
  numbers.
  - **Done 2026-12-08.** The conditions: Julia 1.14.0-beta2.37 by the default of the tool,
    the worktree of this plan at `3d2f889db`, 8 cores for each job, and no other job of
    `bounded-run`. The edit is one blank line at the end of
    `source/kernel/cell/CellInterface.jl`, which is not sealed, as in the measure of
    2026-12-03. The file has its text of `main` again after the measure.
  - **A new worker of a session:** the session of "The cycle of a change" of `CLAUDE.md`,
    with 8 GB. The first request asked for the part `test_worktree_environment` of
    `ProjecturedTest test_repository`. It waited 155.2 s: 104 packages of the repository
    compiled again, and the log says "Loaded ProjecturedTest in 133.2 s". The peak of the
    job of the session was 3.1 GB.
  - **A request to the open session:** the same request waited 4.7 s and 3.6 s with no
    edit. After one more blank line in the same file, which the workers applied with
    Revise, it waited 3.1 s.
  - **The load in a new process:** after one more blank line, `using ProjecturedTest` took
    128.1 s, of which the 104 packages compiled for 115 s. The peak of the job was 2.3 GB.
  - **Against the measure of 2026-12-03** (fact 6): 272 s and 3.7 GB for the load in a new
    process on 8 cores, and a wait of 439 s for the first request of a session on 6 cores.
    Other jobs ran on the machine on that day, and the Julia was 1.13. So the difference is
    not that of the Julia alone.
  - **The documents:** "The cycle of a change" of `CLAUDE.md`, Decision 12 of
    `compile-ahead.md`, and the testing guide, which holds the same sentence, have the new
    numbers. The static guard of the documentation finds no new violation. The numbers of
    the recorded calls in these texts (about 22 minutes, up to 17 GB, and the times of the
    parts of `test_json`) are of the Julia of before. The step does not measure them.
- [x] **6. The old Julia leaves this machine** (fact 10), on the word of the owner for each
  delete: the juliaup channel `merged`, the seed of 1.13.4, the tree
  `workspace/julia-merged-next`, the checkout `workspace/package-compiler-levy`, and the old
  folder `workspace/julia-linked-products-1.14`. Before each delete, the step lists what on
  this machine still names the thing.
  - **The lists, 2026-12-08. No delete is made.** The search read: the start files of the
    shell and of Julia, the settings of the editor and of the assistant, the timers and the
    units of the user, `workspace/bin`, the tracked files of each repository of the
    workspace outside `plan/`, each `Project.toml` and `Manifest.toml` of the environments,
    and the files that each process has open or mapped.
  - **No process uses a file of the five things.** The omnet IDE that runs since
    2026-12-05 is a bundle of Julia 1.13.4 in `omnet-julia/build/omnet_ide.old`, with its
    own libraries.
  - **The juliaup channel `merged`:** the three aliases `jp`, `jo` and `ji` in `~/.bashrc`
    start `julia +merged`. They are the REPL of projectured-julia, of omnet-julia and of
    inet-julia. So they start the old Julia today, and they fail when the channel is
    removed. Nothing else names the channel. The tests of step 3 did not run inet-julia.
  - **The seed of 1.13.4** (`~/.cache/julia-seed/1.13.4`, 4.5 GB): nothing names it. The
    tool reads it only when `JULIA_WORKTREE_JULIA` names a Julia 1.13.4. The five depots of
    step 4 hold links to its files, so the space comes back when their files of 1.13 go too.
  - **The tree `workspace/julia-merged-next`** (2.6 GB): a worktree of `workspace/julia` on
    the branch `merged-next`, with no changed file, and its commits are on `levy/julia`.
    Only the channel `merged` names it.
  - **The old folder `workspace/julia-linked-products-1.14`** (1.9 GB): a worktree of
    `workspace/julia` with a detached HEAD at `62c0006b64`, the commit of the new folder,
    with no changed file. Nothing names it. Its depot is
    `/var/tmp/julia-linked-products-1.14-depot` (1.4 GB).
  - **The checkout `workspace/package-compiler-levy`** (5.2 MB) is not free to delete.
    It is the main checkout of a repository with three more worktrees
    (`package-compiler-maturity`, `package-compiler-pr`, `package-compiler-upstream`), and
    four of its branches (`pr1131-kc`, `reactive-maturity`, `reactive-upstream`,
    `try-on-new`) hold 9 commits of September 2026 that are on no remote. No project file
    names it.
  - **More files of Julia 1.13 that the list of fact 10 does not name:**
    `~/.julia/compiled/v1.13` (4.6 GB) and the folder `compiled/v1.13` of each of the five
    depots of step 4.
  - **Done 2026-12-08, on the word of the owner for the five actions of section 9, point 4.**
    Before each action, no job of `bounded-run` ran and no process had a file of the thing
    open.
    1. The aliases `jp`, `jo` and `ji` of `~/.bashrc` name `+compiler-server`. No other line
       of the file changed. No REPL was started as a check, and inet-julia has no test run
       on the new Julia.
    2. `juliaup remove merged`. The channels that stay are `compiler-server`, the default,
       and `1.12`.
    3. `git worktree remove` of `workspace/julia-merged-next`. The branch `merged-next`
       stays in `workspace/julia` and on `levy/julia`. The one local setting of its build
       was the line `JULIA_PRECOMPILE=1` in `Make.user`.
    4. The seed `~/.cache/julia-seed/1.13.4` is removed. The seed of 1.14.0-beta2.37 stays.
    5. `git worktree remove` of `workspace/julia-linked-products-1.14`, and its depot
       `/var/tmp/julia-linked-products-1.14-depot` is removed. The depot held only data
       that Julia makes again.
  - **`workspace/package-compiler-levy` stays,** as the owner decided: it holds work that
    is only on this machine.
  - **What is left of Julia 1.13 on this machine:** the compiled files that the list above
    names, and the bundle `omnet-julia/build/omnet_ide.old` of the omnet IDE that runs
    since 2026-12-05. No command of this machine starts the Julia of before the switch.

## 6. What this plan does not do

- It does not change CI.
- It does not start a test from an image. That is the plan of the next first goal.
- It records no list again, and it does not change the offer of alsa-lib.
- It deletes no branch on GitHub.

## 7. How the work runs

- Each Julia run and each long run is a job of `workspace/bin/bounded-run`.
- No job starts from a tree of Julia while a build of that tree runs.
- A land on `main`, a push and each delete of step 6 need the word of the owner.

## 8. The answers of the owner

2026-12-07, to the question "Do you approve the short plan, with its proposed decisions?" and to
the list of the smaller things that the plan of the switch left open: "yes, approved, do 1 and
land the plan branches" and "I agree with all recommendations, including smaller things". The
recommendations of the assistant in that list were:

1. The offer of alsa-lib in the licence table of the builder changes to the source of the
   version that a new resolve takes. This is work outside this plan, on a branch of its own.
2. No list is recorded again now.
3. The folder name of the Julia is step 1 of this plan.
4. The plan updates of CompilerServer.jl land.
5. The juliaup channel `1.12` stays.
6. The fork of PackageCompiler on GitHub stays (P7).

2026-12-07, later: "start step 1 of the plan of the tests". The word starts step 1 only.

2026-12-07, to the question "Do I land the plan commit of step 1 on main of projectured-julia,
push it, and then start step 2?": "yes, land and push, then start step 2".

2026-12-08, to the question "Do I land and push the branch `tests-on-new-julia` of
projectured-julia (1 commit: the mark and the record of step 3 in the plan)?": "yes, land and
push, then start step 4".

2026-12-08, to the question "Do I add the compiled files of the new Julia now, with no delete,
to the depots of these five worktrees?" (section 9, point 3, way A): "yes, do it, then land and
push".

2026-12-08, to the question "Do I start step 5?": "yes, start step 5".

2026-12-08, to the question "Do I land and push the branch `tests-on-new-julia` of
projectured-julia (1 commit: the new numbers in the three documents, and the record of step 5
in the plan)?": "yes, land and push, then start step 6", and: "take care a lot of other stuff
is running".

2026-12-08, to the question "Do I do the five actions of this order, and keep
`package-compiler-levy`?" (section 9, point 4): "yes, do it, then land and push".

## 9. Open points for the owner

1. **The lists of the test packages of projectured-julia** (step 2): 35 lists pass the limit
   of 10 % on the new Julia. The recommendation of the assistant: record them again after
   step 3 shows that `main` is green on the new Julia, with the command of the rule "Main is
   green" (`tool/record-test-calls.jl`), as work outside this plan. **The owner, 2026-12-08:
   "record the lists again".** Done on the same day, outside this plan: each of the 39 test
   packages with a list recorded again on Julia 1.14.0-beta2.37, in 22 min 27 s on 8 cores
   with two recordings at a time and a peak of 6.8 GB. The lists hold 89,153 calls, where
   those of before held 79,208. A compile of the packages with the new lists, in the form of
   the main checkout, took 465 s with a peak of 11.5 GB on 3 tasks: no list gives a warning,
   and the slowest image takes 83 s. A fact that the recording shows: the part
   `test_sdl_pointer_shape` fails 7 checks in each recording, because a recording runs SDL
   on its dummy video driver and the part asserts a system cursor for each driver that is
   not "offscreen". The other parts of `ProjecturedSDLTest` run after it, so its list holds
   their calls.
2. **`test_editor_memory_cycle` fails in 3 of 10 runs on the new Julia** (step 3). So about 3
   of 10 runs of "Main is green" of projectured-julia show 1 `Fail` that no branch made. The
   ways:
   - **A.** Skip the one check `@test isempty(unused)` with `@test_skip` and a `# @broken:`
     reason. The rule of `CLAUDE.md` for a check that fails only at some times asks for
     this form, and a new marker needs the word of the owner.
   - **B.** Change the test, so that a known growth that shows in one half only still
     counts as that known growth. The holder grows in steps (141,560 bytes to 264,520
     bytes), and the half in which a step comes changes from run to run.
   - **C.** Leave it. Each session that sees the failure must know this note.

   The recommendation of the assistant: A now, and B as work of its own on the test. **The
   owner, 2026-12-08: "skip the memory cycle check".** Done on the same day, outside this
   plan: the check is `@test_skip` with its `# @broken:` reason, and the part ends with
   0 fail and 3 broken. B stays open.
3. **`--fresh` deletes work files of other sessions** (step 4). The command of P3 removes the
   whole folder of a depot and makes it again from the seed. Each of the five depots of
   fact 3 holds compiled files of Julia 1.13 only, with no `main` layer. Three of them hold
   more:
   - `projectured-julia-content-print-no-view`: 22 request logs, one note file, and the
     folder of a test session.
   - `projectured-julia-json-no-selection`: scripts and probes (`.py`, `.jl`, `.sh`), their
     outputs, 20 agent logs, 56 request logs, and the folder of a test session.
   - `projectured-julia-print-in-a-cell`: a folder `carry` with measure scripts and their
     outputs, and the folder of a test session. Its worktree has 5 changed files with no
     commit.

   The other two (`projectured-julia-tests-from-tested-commit`, `omnet-julia-json-no-selection`)
   hold only compiled files, logs of Pkg and scratch folders. The last commit of each of
   the five worktrees is of 2026-12-01 to 2026-12-03. The ways:
   - **A. Keep each file, and add the compiled files of the new seed.** For each depot: the
     two copies by hard links that the tool makes for a new depot, the files of the main
     checkouts into `main/compiled` and the files of the worktree layer into
     `compiled/v1.14`. Nothing is removed. The files of Julia 1.13 stay beside them until
     step 6.
   - **B. `--fresh` as P3 says,** after the owner or the session of each worktree saves its
     files.
   - **C. No new depot.** Each worktree compiles each package one time at its next run.

   The recommendation of the assistant: A for the five depots, at a time when no job of
   them runs. **The owner chose A on 2026-12-08** (section 8), and step 4 has its record.
4. **The deletes of step 6.** Each one needs the word of the owner. The recommendation of
   the assistant, in this order:
   1. The aliases `jp`, `jo` and `ji` of `~/.bashrc` name `+compiler-server` in place of
      `+merged`. Without it the three REPL commands fail after the next line.
   2. Remove the juliaup channel `merged`.
   3. Remove the tree `workspace/julia-merged-next` with `git worktree remove`. The branch
      `merged-next` stays in `workspace/julia` and on `levy/julia` (P7).
   4. Remove the seed of 1.13.4.
   5. Remove the old folder `workspace/julia-linked-products-1.14` with
      `git worktree remove`, and its depot.
   6. Keep `workspace/package-compiler-levy`: it holds work that is only on this machine.

   **The owner agreed on 2026-12-08** (section 8), and step 6 has its record.

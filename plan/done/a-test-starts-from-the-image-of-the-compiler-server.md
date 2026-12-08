# A test starts from the image of the compiler server

> **Status (2026-12-08): approved by the owner with its proposed decisions ("yes, approved,
> land and push, then start step 1"). The steps 1 and 2 are done. Step 1: with the
> corrections of two faults of CompilerServer.jl (its `main` at `a51affa`), the image of all
> the tests with their lists does not link: its code and its data are more than 2 GiB apart,
> and the code of an image of Julia names its data by offsets of 32 bits. Step 2, with the
> smaller image that the owner chose (the test packages with no compiled lists): the first
> build takes 32 min 20 s, a process starts from the image in 0.6 s, and a test part gives
> its result 103.5 s after an edit of one function of the kernel. That last number needs the
> correction of a third fault of CompilerServer.jl (its `main` at `d39b2d1`). A fourth fault
> is not corrected (section 9, point 4). The plan ends after its step 2 (2026-12-09): the
> tests get package files as their base, in the plan
> `the-tests-run-from-package-binaries-of-the-compiler-server.md`, and the end of this plan is
> the decision P1 there, approved with that plan. The steps 3 to 5 did not run.** The owner agreed the goal
> on 2026-12-07 ("yes", the answer to the question "Do you agree that the next first goal is
> 'a test starts from the image of the compiler server', with the move of the tests to our
> Julia as its first step?"), and asked for this plan on 2026-12-08 ("yes, write the short
> plan"). That first step is done: the tests run on the Julia of the compiler server. The
> decisions of section 4 were proposals of the assistant; the owner approved them with the
> plan. Each next step needs the word of the owner.

## 1. The problem

A test run of a worktree compiles for most of its time. In the record of all the parts on the
Julia of the compiler server, the parts take 13,801 s in sum, and 11,287 s of that is compile
(82 %). After an edit in a low package, a new worker waits about 2.5 minutes while 104 packages
compile again, and then each part compiles the code that it uses.

An open test session with Revise answers in 3 to 5 s. That holds only while Revise can apply
the edit and the worker lives. A new session, a worker after a memory stop, and the run before
a land start new workers.

The binary has a fast way after an edit: the compiler server keeps the image of the first
build and writes a small file with the edit, in 6.5 to 9.1 s for projectured. A test has no
such way.

```julia
# in a new worker, after an edit of one function of the kernel
using ProjecturedTest     # today: 104 packages compile again, about 2.5 minutes
test_json()               # today: its parts compile the code that they use

# with this plan: the worker starts with an image, so `using` loads nothing;
#                 the build before the start writes a small file with the edit
```

## 2. The goal

- A worker of `tool/run-tests.jl` in a worktree starts from an image that the compiler server
  builds for that worktree. The image holds each package of the repository, the test packages
  too, with the compiled code of their recorded lists.
- After an edit, the build writes a small file, and a new worker has the edit.
- Each part gives the counts of a run without the image.
- Two times get shorter, and the plan gives each one beside its number of today: the time
  from an edit of one function of the kernel to the result of one part in a new worker, and
  the time of a run of all the parts.

## 3. The facts

1. **The design exists.** It is Decision 5 of `documentation/design/architecture.md` of
   CompilerServer.jl, "a process that starts with the image has the project". The owner chose
   it on 2026-12-01. Its points: the image is that of an application whose dependencies are
   the packages of the project, the test packages too; a process starts with it by the option
   `--sysimage` of Julia; one command builds for the sources of now and starts the process;
   an edit is in a small file that the process loads at its start; a package that the image
   does not hold loads from its sources; Julia does not change.
2. **Its parts exist, for a small project.** The command is `project_run`, the verb `run` of
   the command line of CompilerServer.jl. Its gate passes on the small test project: a first
   build, then an edit, and each process prints what a session of the sources prints. An edit
   of a body costs 2.4 to 2.7 s there.
3. **On projectured, only the start of a plain process is measured** (2026-12-01): 0.5 s and
   0.86 GB of resident memory, from the image of the binary, which holds 39 of the 128
   dependencies of `environment/all` and no small file.
4. **What the design says it does not know:** a small file in a plain process of
   projectured; the code of the tests in the image; a run that counts the lines that run,
   because the compiled code of an image has no such counters; the memory that processes
   share; and the cost of a build when no source changed, which writes the small file again
   (6.8 s on projectured).
5. **The calls of the tests.** 39 test packages have a recorded list, 89,153 calls in sum,
   recorded on 2026-12-08 on the Julia of the compiler server. `ProjecturedPlatformTest` and
   `ProjecturedTest` have no list, because their package images did not build with stock
   Julia: 988 MB in about 20 minutes for the first, and no build in 24 GB for the second
   (2026-11-21). The parts of these two packages take about 10,000 s of the 13,801 s, and
   7,853 s of the 11,287 s of compile.
6. **A build by the compiler server compiles what the packages compile at their precompile.**
   Each package of a build has the preference `precompile_calls = "recorded"`, so it compiles
   its recorded lists (`compile-ahead.md`). The builder gives the compiler server no other
   source of calls, and it runs no workload.
7. **The first build of the binary of projectured** takes 513 to 525 s with 8.12 GiB for the
   job, on 8 cores (2026-12-07). The image of the tests holds more packages and more calls.
8. **The numbers of today** (2026-12-08, the Julia of the compiler server, 8 cores, no other
   job): a new worker after an edit in a kernel file is ready in about 2.5 minutes; a request
   for one part to an open session takes 3 to 5 s; a run of all the 805 parts takes 53 min
   38 s with 23.1 GiB for the job.
9. **The supervisor starts each worker** with the Julia of its own process and its flags
   (`test/kernel/runner/TestSupervisor.jl`). A run for the map of the tested lines starts its
   workers with `--code-coverage`.
10. **A worktree compiles each package with no recorded calls** (Decision 12 of
    `compile-ahead.md`). The main checkout compiles with the recorded lists.

## 4. Decisions of the assistant (proposed; approved with the plan on 2026-12-08)

- **P1. The measures come before the design questions.** The steps 1 and 2 measure on
  projectured. Step 3 gives the owner the facts and asks, one question at a time. The plan of
  the test images of 2026-11-21 worked in this order.
- **P2. The image is made with the parts that exist:** the application of a project and the
  build of a project of CompilerServer.jl, for the project `environment/all` of the worktree.
  When a part is missing, the step stops and the plan names it. No step adds a mechanism
  that this plan does not name.
- **P3. The calls come from the recorded lists only.** The packages of the image compile at
  `precompile_calls = "recorded"`. The build runs no test and no workload. Step 1 builds
  the image with the lists that exist. If the two large test packages get a list for this
  image is a question of step 3.
- **P4. The image is an option of the runner first.** A run without the option stays as
  today. The default changes only on the word of the owner, after step 5.
- **P5. A run for the map of the tested lines stays as today,** with no image (fact 4).
- **P6. A build has a memory bound.** A build that needs more than 32 GiB for its job stops
  its step, and the plan reports the number. The budget of `bounded-run` is 48 GiB for all
  the jobs of the machine.
- **P7. Julia does not change,** and CI does not change.

## 5. The steps

- [x] **1. The image of the tests, measured.** In a worktree at `main`: the first build of
  the image of `environment/all` with the recorded lists. The record: the time, the memory
  of the job, the size of the image, the count of the packages that it holds, and the time
  and the resident memory of a plain process that starts with it. **Done when** the plan
  holds these numbers, or the build passes the bound of P6 and the plan says where.
  - **2026-12-08: the build does not end. Two faults of CompilerServer.jl stop it, and no
    image exists.** The command, in the worktree of this plan at `397256970`, in a job with
    8 cores and a cap of 32 GiB, with no other job of `bounded-run`:
    `julia --project=environment/build-compiler-server -m CompilerServer run <store>
    --project=environment/all -- -e ...`. The child processes of a build have the project
    of the application first on their load path, and not `environment/worktree`, so each
    package reads `precompile_calls = "recorded"`.
  - **What ran before the first fault:** the libraries were bundled in 11 s; the 186
    packages that are not tracked got their package files in 1 min 37 s, of which 46 were
    made; the 127 tracked packages, which are the 126 path packages of the manifest and the
    application, loaded from their sources in 2 min 31 s. The peak of the job was 4.2 GiB.
  - **Fault 1, in the load of the sources.** The application of `environment/all` imports
    its 133 dependencies in the order of their names. Its line `import
    SimpleDirectMediaLayer` stops the load: "package ProjectImageApplication does not have
    SimpleDirectMediaLayer in its dependencies". The project file and the manifest of the
    application name that package, and the stock loader finds it in a plain process with
    the same project and the same load path, also after a load of each of the last
    packages. Two probe projects with the manifest of the application show the trigger:
    an application that imports only `SimpleDirectMediaLayer` and `alsa_plugins_jll` loads,
    and so do the 126 path packages; an application that imports `Revise` before them
    loads, and then the load of `ProjecturedBuilder` stops at `import TOML` with the same
    error, where the manifest names `TOML` for that package. So after `Revise` is loaded in
    the process that loads the sources, a later import in that process does not find a
    dependency that the environment names. The cause inside is not found.
  - **Fault 2, in the compile.** With the first probe project the build compiles the
    program: 167,076 functions, where the binary of projectured has 87,527. After 76,672
    functions in 6 min 2 s, with a peak of 6.8 GiB for the job, the process stops:
    `apart_hash_node` (`src/apart.jl` of CompilerServer.jl) calls `hash` on a value of the
    type `DecFP.Dec32` in the source of a method, and that `hash` calls the library of
    DecFP. The process did not load that library, because a process that writes an image
    runs no `__init__` function: "could not load symbol __bid32_isNaN".
  - **The folders of these runs are removed.** The second probe ran while a job of another
    session ran; it gives no time.
  - **The cause of fault 1, found 2026-12-08.** At the failed import, the active project of
    the process is a temporary project, and not the project of the application. Pkg has an
    extension `REPLExt`, which Julia loads when Pkg and REPL are loaded; `Revise` brings
    REPL. The build made a package file for each package of the manifest that is not
    tracked, and none for an extension. So the process that loads the sources evaluated the
    sources of the extension. That process is in the output mode of Julia, so the precompile
    workload of the extension ran there (`ext/REPLExt/precompile.jl` of Pkg runs it when
    `Base.generating_output()` holds). The workload calls `Pkg.activate` in a temporary
    folder and puts back the depot path and the load path, but not the active project.
  - **The two corrections, on the branch `image-faults` of CompilerServer.jl** (the owner,
    2026-12-08: way A of section 9, point 1), each with a unit test:
    - `bb13214`: the hash of a method source calls `hash` only for the value types of
      Base. A number of another type enters by its fields, or by its bytes when its type is
      primitive.
    - `b283e10`: an extension of a package that is not tracked gets its package file with
      the packages, when each package that triggers it is in the manifest and is no path
      package. The loaded process then loads the extension from its file, and its workload
      does not run there.
  - **The second run, 2026-12-08, with these two corrections** (a test session of another
    session ran on the machine, so the run gives no time): the application of
    `environment/all` loads, `Revise` too, and the program is 177,707 functions. The compile
    stops in a second place of the kind of fault 2: `apart_same` compares two parts of a
    record with `isequal`, which is a method of DecFP for two `Dec32` values. The correction
    is `a51affa` on the same branch, with its unit test; the 488 unit tests pass. A value of
    a bits type that is no value of Base compares by its bits, and an array by its elements.
  - **The third run, with the three corrections and a cap of 14 GiB, then 20 GiB:** the
    compile passes each place of the faults and ends. The system stops the process at the
    cap of 20 GiB in the write of the image.
  - **The fourth run, with a cap of 31 GiB** (8 cores; one test session of another session
    on the machine, which used 4 GiB, and a load of 18 to 26 at the start): the build goes
    to the link, and the link fails. The numbers:

    | stage | time |
    |---|---|
    | the libraries | 2.9 s |
    | the package files of the 186 packages and of their extensions, all made before | 0.4 s |
    | the load of the 127 tracked packages from their sources | 1 min 33 s |
    | the compile of the program, 177,745 functions | 33 min 35 s |
    | the write of the image | 2 min 1 s or more |
    | the job to the failed link | 37 min 20 s |

    The peak of the job is 28.6 GiB, 18.5 GiB of it in the compile. The object file of the
    image is 4.39 GB. The binary of projectured has 87,527 functions, a first build of 513
    to 525 s with 8.12 GiB, and an image of 0.94 GB; the image of the omnet IDE is 1.16 GB.
  - **The image of all the tests with their lists does not link.** The linker reports 20
    times "relocation R_X86_64_PC32 out of range": the code of the image names its data by
    an offset of 32 bits, and here the distance is 2.3 GiB, above the limit of 2 GiB. So
    one image that holds each package of `environment/all` with the compiled code of each
    recorded list is too large for the format of an image of Julia. Step 1 ends with this
    fact, and it has no image and no number of a process that starts from one. Which
    smaller image the plan builds is the first question of step 3 (section 9, point 2).
- [x] **2. One sample from the image, before and after an edit.** The 23 parts of
  `test_json` and the parts of `test_kernel` in a process that starts with the image: the
  time, the compile, and the counts beside those of a run without the image. Then an edit of
  the body of one function of the kernel, in a file that is not sealed: the time of the
  build, the proof that a new process has the edit, and the time from the edit to the result
  of one part. **Done when** the plan holds these numbers beside the numbers of today.
  - **2026-12-08: done. The numbers after an edit need the correction of fault 3 of
    CompilerServer.jl** (below, and section 9, point 3), which is on its `main` since
    2026-12-09 (`d39b2d1`).
  - **The image of way A** (section 9, point 2). Each of the 41 test packages reads
    `precompile_calls = "none"` in the build, from a `LocalPreferences.toml` in the folder of
    the application in the store. That file is put there by hand after
    `project_application!`: no part of CompilerServer.jl carries the preferences of a project
    into its application. The image links. It holds 141,881 functions, `sys.so` is 2.22 GB,
    and the store is 7.9 GB.
  - **The first build takes 32 min 20 s.** The worktree of this plan at `9b5ca56d8`,
    CompilerServer.jl at `a51affa`, a job with 8 cores and a cap of 31 GiB, no other job of
    `bounded-run`, a load of 1.2 at the start:

    | step of the first build | time |
    |---|---|
    | bundle the libraries | 2.8 s |
    | the package files of the packages that are not tracked | 0.4 s |
    | load the sources of 127 packages | 1 min 5 s |
    | compile 141,881 functions | 25 min 39 s |
    | write the image | 1 min 33 s |
    | link the image | 4.8 s |
    | prepare the next builds | 3 min 56 s |

    The compile has 127,296 functions after 8 min 31 s. The next 4,224 functions take 10
    minutes, on one core. A second first build, with the branch of fault 3 and a load of 6.9
    at its start, takes 34 min 4 s. The peak of the job is 27.7 GiB in the first run and
    24.7 GiB in the second; each job holds the first build and the builds after it.
  - **A process that starts with the image:** `julia -e nothing` takes 0.61 to 0.62 s, with
    1.56 GB of resident memory (3 starts). It holds 331 modules, and `using` of three test
    packages takes 2.1 ms. With the image of Julia the same command takes 0.06 s, with
    0.15 GB.
  - **A build with no edit takes 3.2 to 3.4 s** ("nothing changed"). The command with its
    process takes 4.7 to 5.0 s.
  - **The samples.** One worker with 2 threads, a quiet machine, the wall time of the command
    of the runner. "Without the image" is a process of the worktree of today: the packages
    are compiled with no recorded calls, and their files are in the depot.

    | sample | from the image | without the image |
    |---|---|---|
    | `test_json`, 23 parts: time | 20.0 to 21.2 s | 44.3 s |
    | `test_json`: compile in the parts | 8.5 s | 33.5 s |
    | `test_kernel`, 88 parts: time | 94.2 to 95.4 s | 106.4 s |
    | `test_kernel`: compile in the parts | 6.8 s | 36.2 s |
    | `test_kernel`: counts | 5585 pass, 2 fail, 6 broken | 5588 pass, 0 fail, 5 broken |

    The image holds the recorded code of each package that is no test package, and a
    worktree of today compiles those packages with none. So the image also removes most of
    the compile in the parts.
  - **Two parts of `test_kernel` give other counts from the image.** `test_supervised_runs`
    (`TestSupervisorTest.jl:87`): its fixture gives a worker 1024 MiB, and a worker from the
    image holds 1.56 GB at its start. `test_standard_library` (`StandardLibraryTest.jl:55`).
    Step 4 must answer both.
  - **The edit:** in `Base.show(io::IO, c::ReactiveCell{T})` of
    `source/kernel/cell/ReactiveCell.jl`, the text `"value"` becomes `"a value"`. The proof
    is `sprint(show, ProjecturedKernel.Cell(1))` in a new process from the image: it prints
    `Cell(value, 1)` before the edit and `Cell(a value, 1)` after it.
  - **Fault 3 of CompilerServer.jl: the build after the edit never ends.** The process of the
    changes applies the edit in 71.6 s, compiles 3 functions again in 14.1 s, and selects the
    code in 0.4 s. Then it exits, so that Julia writes the file of changes, and Julia waits:
    "Waiting for background task / IO / timer to finish: fs_event". The build stood there
    for 2 h 27 min, to the time bound of the job. **The cause:** the image holds `Revise`,
    because `environment/all` names it for the test sessions. The process of the changes
    starts as a normal process, so the `__init__` function of Revise starts a task that
    watches the manifest of the active project (`packagedef.jl:2998` of Revise 3.17.1). That
    task waits for all the time of the process. Julia waits for each open handle before it
    writes a file. A probe proves it: a plain process from the image has one open
    `FileWatching.FileMonitor`, on `ProjectImageApplication/Manifest.toml`, one second after
    its start. The process of the next image has no such fault with Revise: it is in the
    output mode of Julia from its start, and the `__init__` of Revise does nothing there.
  - **The correction (`d39b2d1` of CompilerServer.jl, one commit, measured on a branch and
    then landed and pushed on 2026-12-09).** `changes_release_start_handles!` runs at the start of
    `changes_build`: the tasks that are ready run to their first wait, and then each handle
    of the event loop loses its reference (`uv_unref`). The task keeps its wait, and no wait
    of the process counts the handle. A handle that the apply opens later keeps its
    reference. A new test set starts a process with such a task: with the release it ends,
    and without it it does not. The 491 unit tests pass (2 min 42 s), and so do the gates
    `project_run`, `changes` and `executable` (20 min 17 s, a peak of 8.6 GiB). The form of
    the correction was a proposal of the assistant, and the owner landed it (section 9,
    point 3).
  - **With the correction, the build after the edit takes 1 min 39 s** (98.8 s), by a file of
    changes:

    | step of the process of the changes | time |
    |---|---|
    | apply the edit | 75.4 s |
    | of it: the replay compares 3,724 of 3,766 candidates | 71.1 s |
    | compile 3 functions again | 3.6 s |
    | select the code | 0.4 s |
    | from the select to the end of the process: Julia writes the file | 17.5 s |
    | link the file | 0.02 s |

    The file of changes is 0.56 MB of data and 1.36 MB of code. A new process from the image
    prints `Cell(a value, 1)`. The part `test_cell_writer_check` then runs from the image in
    3.0 s (the command of the runner, one worker; 11 pass). **From the edit to the result of
    the part: 103.5 s.** The way back of the edit is a build of 3.2 s ("nothing changed"),
    and a new process prints `Cell(value, 1)` again.
  - **Fault 4 of CompilerServer.jl: the rule of the reach fails on this program, so the
    replay compares each candidate.** The log of the apply says "reach: each candidate,
    because the rule failed: Constant binding was imported from multiple modules". The rule
    calls `Base.binding_module` for a defined name (`src/reach.jl:266`), and that call
    throws for a name that a module gets from more than one used module. A probe in a
    process from the image: it throws for 2,814 names of the 298 modules of the Projectured
    packages, for example `ProjecturedMCP.McpModule.CellModule`. The result of the build is
    correct. The cost is the 71 s of the replay, in each build after an edit. Not corrected.
  - **Beside the numbers of today** (`CLAUDE.md`, "The cycle of a change"): an open test
    session applies an edit with Revise, and a request for one part takes 3 to 5 s. A new
    worker after a change in a low package is ready in 2 min 8 s to 2 min 35 s, and then
    each part compiles the code that it uses. From the image, a new process is ready 99 s
    after the edit, 0.6 s after its start, and its parts compile little.
- [ ] **3. The questions of the design, to the owner,** with the facts of the steps 1 and 2,
  one at a time. They are at least: if the two large test packages get a list for this
  image; if a session keeps its workers with Revise or starts a new worker from the image
  for each request; which command builds, and when; and which runs use the image. **Done
  when** the owner answered each question, and the answers are in this plan and in
  `compile-ahead.md`. If the owner stops the plan here, it moves to `plan/done` with the
  measures.
- [ ] **4. The runner starts its workers from the image,** as step 3 decides it. **Done
  when** a run of all the parts from the image gives the counts of a run without it.
- [ ] **5. The measure and the documents.** The two times of the goal, and the time and the
  memory of the build, beside the numbers of today. `CLAUDE.md`, `compile-ahead.md` and the
  testing guide take them, and so do the requirements and the overview plan of
  CompilerServer.jl.

**2026-12-09: the steps 3 to 5 did not run.** The plan ends after step 2 (the status). Its
measures are facts of the plan `the-tests-run-from-package-binaries-of-the-compiler-server.md`.

## 6. What this plan does not do

- It does not change the count of the workers, and it does not split the slow parts. That is
  step 5 of the plan `the-tests-start-from-a-compiled-image.md`.
- It does not move the tests of omnet-julia. They follow when projectured works, on a word of
  the owner.
- It does not share a store or an image between worktrees. That is the question of the
  probes of the shared compile.
- It records no list again without the word of the owner.
- It does not change the map of the tested lines.

## 7. How the work runs

- Read `compile-ahead.md`, Decision 5 of the architecture of CompilerServer.jl, and the
  testing guide before step 1.
- The work is in a worktree of its own, with one commit for each step.
- Each Julia run and each long run is a job of `workspace/bin/bounded-run`. A measure runs
  with no other job of `bounded-run`, and its record names the cores and the load.
- A land on `main` and a push need the word of the owner.

## 8. The answers of the owner

2026-12-07, to the question "Do you agree that the next first goal is 'a test starts from the
image of the compiler server', with the move of the tests to our Julia as its first step?":
"yes".

2026-12-08, to the question "Do I write the short plan for 'a test starts from the image of
the compiler server'?": "yes, write the short plan".

2026-12-08, to the question "Do you approve the plan with its proposed decisions, and do I land
and push it (1 commit, the plan file only)?": "yes, approved, land and push, then start step 1".

2026-12-08, to the question "Do I go the way A: find and correct the two faults in
CompilerServer.jl on a branch?": "yes, go the way A".

2026-12-08, to the question for the land and the push of the corrections of CompilerServer.jl
and of the record of step 1, and for the way to the smaller image (section 9, point 2): "yes,
land and push both, then go the way A".

2026-12-09, to the question "Do I land the correction of the third fault on main of
CompilerServer.jl and push it to its GitHub repository (one commit, d39b2d1)?": "Land it".

2026-12-09, after the report of step 2: "So what can we do about the tests? We should be
better than stock Julia and the merged branch was. We can run from package binaries too if
that helps." Then, to the question "Do I write a short plan for 'the tests run from package
binaries that the compiler server writes', with that measure as its first step?": "Yes".

## 9. Open points for the owner

1. **The two faults of CompilerServer.jl that stop step 1.** P2 says that a step stops when a
   part is missing. Here the parts exist and fail on the real project. The ways:
   - **A. Find the cause of fault 1 and correct both faults in CompilerServer.jl,** on a
     branch there, each with a test in its small test project; then step 1 again. Fault 2 has
     a known place. Fault 1 needs a search first.
   - **B. Measure around the faults first:** an image of `environment/all` without `Revise`
     and without the packages that use DecFP. It gives numbers sooner, it is another project
     than P2 names, and more faults can follow.
   - **C. Stop the plan here,** and move it to `plan/done` with these facts.

   The recommendation of the assistant: A. Each fault can also stop the build of a binary
   that imports `Revise` or that has a decimal constant in a method. **The owner chose A on
   2026-12-08** (section 8); step 1 has the record.

2. **The image of all the tests with their lists is too large to link** (step 1, the fourth
   run). The plan needs a smaller image for step 2. The ways:
   - **A. The test packages compile with no recorded calls in the image.** The image holds
     the code that the binary holds, and the sources of the tests with no compiled code.
     A new worker then loads nothing, and each part compiles the code that it uses, as
     today in a worktree. It is the size of the image of the binary, about 1 GB, plus the
     data of the tests.
   - **B. An image with the lists of some test packages,** chosen by the size that still
     links. It needs a rule for the choice and a measure for each try, about 40 minutes and
     29 GiB for a try of this size.
   - **C. More than one image,** for example one for each group of test packages. A worker
     starts from the image of its package. It is a new part of the design.

   The recommendation of the assistant: A for step 2, because it is the smallest image that
   serves the first half of the goal, the start of a new worker with no compile of the
   packages, and its build is that of the binary with more sources. Then step 3 asks about
   the code of the tests with the numbers of A. **The owner chose A on 2026-12-08**
   (section 8); step 2 has the record.

3. **Fault 3 of CompilerServer.jl: a task of the start of a package stops the write of a
   file of changes** (step 2). The assistant went on by the way that the owner chose for the
   faults 1 and 2: the cause found, a correction with a test on a branch of
   CompilerServer.jl, then the measure again. The owner did not see this fault before the
   correction, so the branch `changes-wait` (`d39b2d1`) is a proposal: it is not landed and
   not pushed. The ways:
   - **A. Land the correction as it is.** The process of the changes takes the reference
     from each handle that is open before its apply. The unit tests and the three gates
     pass on the branch.
   - **B. Another form of the correction.** For example: the process of the changes is in
     the output mode of Julia from its start, as the process of the next image is, so a
     package that looks at that mode starts no task. This changes what an evaluation of the
     apply sees, and Julia refuses an evaluation into a closed module in that mode.
   - **C. No correction: the image holds no package that starts such a task.** Then
     `environment/all` can not name `Revise` for an image, and each other package of that
     kind stops a build in the same way.

   The recommendation of the assistant: A. **The owner chose A on 2026-12-09** (section 8):
   the correction is on `main` of CompilerServer.jl and pushed (`d39b2d1`).

4. **Fault 4 of CompilerServer.jl: the rule of the reach fails on this program** (step 2).
   Each build after an edit then compares each candidate, which is 71 s of its 99 s. The
   correction has a known place (`src/reach.jl:266`). The assistant did not correct it. The
   recommendation of the assistant: correct it on a branch, with a test, and measure the
   build after the edit again. Not decided. The point is open in the plan
   `the-tests-run-from-package-binaries-of-the-compiler-server.md` (its section 9, point 1).

Step 3 holds the other questions of the design. The facts of step 2 add these to it: a
project image takes no preference of its project, so the preference of the test packages was
put by hand; the two parts of `test_kernel` that give other counts from the image; and the
slow part of the first compile, 4,224 functions in 10 minutes on one core.

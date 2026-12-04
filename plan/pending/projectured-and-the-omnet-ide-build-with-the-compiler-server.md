# Projectured and the omnet IDE build with the compiler server

**Status: pending, in work.** The owner and the assistant agreed the design by six questions
on 2026-12-04. The owner approved the plan on the same day and gave the word for the start of
step 1 ("Yes to both, continue").

## 1. The problem

The builds `bin/build_projectured` and `bin/build_omnet_ide` use the merged branch today. The
merged branch is a fork of Julia 1.13.4 with 11,743 new lines in the runtime and the standard
libraries, 31,202 lines of the reactive compiler beside them, and a fork of PackageCompiler.

- It can not follow upstream Julia at a low cost.
- A first build of the omnet IDE needs 29.9 GiB of memory for the executable (measured
  2026-12-03, 8 cores). That is too much for the machine of a colleague.

CompilerServer.jl does the same work as a separate package, on a Julia master with 1,991 new
lines. It is not as good as the merged branch on each measure yet, so the builds can not move
today.

## 2. The goal

The two builds use CompilerServer.jl on a minimally changed Julia master. The switch occurs
when the compiler server is not worse than the merged branch on each measure of section 5, and
a first build of the omnet IDE holds the two memory numbers.

## 3. The decisions of the owner (2026-12-04)

| | Decision | The words of the owner |
|---|---|---|
| D1 | Both builds move as soon as possible. The limit is: not worse than the merged branch. | "we should switch the projectured and omnet IDE build to the compiler server as soon as possible, all it needs is it should be not worse then the current merged compiler branch" |
| D2 | The compiler server stays a separate project. All complex code goes there. | "The compiler server is a separate project and it should stay like that, all fancy code goes there." |
| D3 | Our Julia holds only the necessary changes, on Julia master, so that a move to a newer upstream is easy. In the long term the changes go to stock Julia. | "We will keep a minimally modified Julia project with all the absolutely necessary changes. This should be minimal, so we can easily update to upstream changes." "Let's base this work on the Julia master branch" |
| D4 | The memory fix does not use fewer threads, and it does not make the build much slower. | "I don't want to make the build slower by reducing the number of threads" |
| D5 | The two known gaps block the switch: the start time, and the edit of an `export` line. | "A, both block" |
| D6 | The memory goal is a condition of the switch. | "B, it's a condition, there should be a reason why we switch and it would be a good reason to do so" |
| D7 | The numbers are fixed now. A first build of the omnet IDE on 8 cores stays under 8 GiB for the executable and under 3 GiB for each package binary. The build time is not longer than with the merged branch. The memory is that of all processes of one build together, without the file cache. If a measure shows that a number can not be reached, the report gives the cause and the owner decides. | "A, fix the numbers now" |
| D8 | The memory work has an order: four changes with no change of Julia come first, then a measure of the omnet IDE. The link work and the image data direct to a file follow only as far as the two numbers need them. | "A, do the four first, then measure the IDE" |
| D9 | The upstream image format is the limit for the start time. Our Julia carries no start change of its own. | "A, the upstream format is the limit" |
| D10 | Of the edit gap, an exported name that comes and an exported name that leaves block the switch. A new module and a new global variable stay on the whole image. The merged branch can give ideas. | "A, the first two rows block"; "you can take ideas from existing commits of the merged branch for the various cases if needed or if it helps" |

## 4. The facts

### 4.1 The builds of today

- `bin/build_projectured` runs `tool/build-binary.jl`, which calls
  `ProjecturedBuilder.run_build_command` (`source/tool/builder/`). `bin/build_omnet_ide` of
  omnet-julia calls a thin layer above the same builder.
- The builder chooses its way from the Julia that runs it. A Julia with the reactive compiler
  gives a reactive build (`has_reactive_julia`). A Julia with `--sysimage-prelink` gives a
  program that restores its image one time, in the build. Each other Julia gives a whole build
  and a program that restores its image at each start.
- A juliaup override gives the two repositories the channel `merged`
  (`/home/projectured/workspace/julia-merged-next`).
- The build environment (`environment/build`) holds the branch `reactive` of the fork of
  PackageCompiler.
- The tests run on stock Julia 1.13.1, and CI on the stock release.

### 4.2 The two systems on each measure (projectured, unless a row says other)

| Measure | Merged branch | Compiler server today |
|---|---|---|
| First build, wall time | 27 to 42 min | 28 to 40 min |
| First build, memory of the job | 26 to 28 GB | 29 to 32 GB; the largest process 14 to 16 GB |
| First build of the omnet IDE (2026-12-03, 8 cores) | executable 2,086 s and 29.9 GiB; package binaries 506 s and 8.7 GiB, the largest writer 7.3 GiB | never built |
| Edit of the body of a function | 9.0 s | 6.7 to 9.3 s |
| Edit of a `using` or `import` line | seconds | 7.6 to 9.0 s |
| An exported name comes | seconds | the whole image: 150 to 170 s |
| An exported name leaves | seconds | a load of the sources: about 15 min, in a job of 30 GB |
| A new module; a new global variable with no `const` | seconds | the whole image: 148 to 221 s |
| Start of the executable | 0.06 s | 0.44 to 0.94 s (a plain process with the image, machine load 14) |
| Code that compiles when the program runs; run speed | not measured | not measured |

### 4.3 The memory of a first build, by kind

Measured 2026-12-04: a first build of the executable of the generated test project (`medium`,
47,029 functions, image 282 MiB) with the one command of the compiler server, Julia master, a
job with 8 cores. Resident = the resident anonymous memory of one process. Job = the sum of
the proportional sizes of all processes of the build.

| Fact | Number |
|---|---|
| Peak of the job, in the save step (three builds) | 9.3, 9.6 and 10.7 GiB: the loaded process, its fork, and 0.5 GiB of the command |
| A writer process when inference ends | 4.1 GiB resident; 0.8 GiB live Julia data after a full collection; 3.8 GiB resident after it |
| Typed code of all functions | about 0.8 GiB of the 0.93 GiB live data of the loaded process |
| LLVM work for 41,669 functions on 8 threads | +0.6 GiB resident; 0.9 GiB then stays free inside the C allocator |
| The fork that writes the image | copies 4.2 GiB of the 4.7 GiB of its parent, 3.4 GiB of it in 3 s |
| Image data in the writer | about +0.7 GiB for the image of 282 MiB |
| The linker (GNU ld), which runs alone | 2.8 to 3.2 GiB for 47,029 object files |
| Inference of the whole program in one first build | 3 times; the first two take 185 to 189 s of 287 to 292 s |

The causes:

- The collector of Julia master sets its heap size from the allocation rate and the free
  memory of the machine, and it keeps freed pages for the next allocations. So the resident
  size of a build process is the heap that the collector chose, not the data of the build.
- The image writer runs a full collection, which writes a mark into each object. So each heap
  page of the parent becomes a private copy in the fork.
- A first build runs PackageCompiler with parts two times, and then the loaded process.

A heap limit for each Julia process of the build (`JULIA_HEAP_SIZE_HINT`; three builds one
after the other, machine load 2.1 to 2.5):

| | No limit | 3 GiB | 2 GiB |
|---|---|---|---|
| Wall time of the build | 287 s | 345 s | 488 s |
| Peak of the job | 10.7 GiB | 6.1 GiB | 5.6 GiB |
| Collector time, all processes | 46 s | 112 s | 252 s |
| Full collections in each process | 7 | 16 to 23 | 38 to 63 |

The added wall time is the added collector time. It grows with the live data, because each
full collection reads all live data. So less live data makes a limit cheap.

The reports, the memory marks as a diff and the script of this measure are in
`/var/tmp/ide-build-memory/compiler-server-test-project-2026-12-04`. Step 2 takes them into
the package.

### 4.4 The edits, by kind

From the last 400 commits of projectured that change a source file (2026-11-08 to
2026-11-30): an exported name comes in 121 commits (30 %), an exported name leaves in 23
(6 %), a new module comes in 4 (1 %), and a new global variable with no `const` in 0.

The design document of the compiler server (`docs/architecture.md`, section 11.6) holds two
designs that the owner approved on 2026-12-01 and that are not built: the check of the written
pages, and a name that leaves an `export` line.

### 4.5 The start

Julia master corrects each pointer of the image at each start. The merged branch does this one
time in the build (our prelink: 920 new lines on a master of 2026-09-07). The upstream pull
request JuliaLang/julia #64840 is a new image format that needs no correction for most
pointers. It is open, in review, and marked for a backport to 1.14. On a smaller program
(2026-11-12) the start took 243 ms on master, 26 ms with #64840 and 15 ms with our prelink.

### 4.6 Our Julia and upstream

- The checkout is `/home/projectured/workspace/julia-compiler-server`, branch
  `pr-linked-products`: 32 commits on the upstream master `2aa7c9fd5b` (2026-11-21), 1,991 new
  lines in 27 files. `docs/julia-changes.md` of the compiler server lists them.
- On 2026-12-04 another session added commit 33 by the word of the owner: `122a8d4d33`, a fix
  for JuliaLang/julia issue 65482 (a throw gets slower with each compiled function). It
  changes `src/debuginfo.cpp` (244 new lines with its test). `docs/julia-changes.md` does not
  list it yet; step 1 adds it. The branch is not pushed.
- The upstream master of 2026-12-04 (`d1e406a112`) is 251 commits after the base. 46 of them
  touch files that our commits change.
- The fast test parts pass on our Julia: 699 of 699 parts of projectured and 265 of 265 parts
  of omnet (2026-12-02). The slow parts did not run there.

## 5. The conditions of the switch

Each row compares one build of the compiler server with one build of the merged branch, in the
same job (8 cores) on the same day.

| | Measure | Limit |
|---|---|---|
| M1 | First build of projectured and of the omnet IDE: wall time | not longer than the merged branch |
| M2 | First build of the omnet IDE: memory | under 8 GiB for the executable, under 3 GiB for each package binary (D7) |
| M3 | Edit of the body of a function; of a `using` or `import` line | not longer than the merged branch |
| M4 | An exported name comes; an exported name leaves | a file of changes, and not longer than the merged branch |
| M5 | Start of the executable | the start that the upstream image format gives; the report compares it with the merged branch, and the owner decides if the difference is large (D9) |
| M6 | Code that compiles when the program runs; run speed | not more code, and not slower |
| M7 | The tests of projectured and of omnet on our Julia | each part passes one time |
| M8 | The checks of the compiler server | its unit tests and its gates pass; a rebuild gives the bytes of a whole build |

A known difference, accepted by D10: a new module or a new global variable gives the whole
image. The final report gives its measured time.

## 6. Proposed decisions

The assistant proposed these. The approval of the plan by the owner on 2026-12-04 approves
them.

| | Proposed decision | Reason |
|---|---|---|
| P1 | This file is the one plan. Each step names its repository. A step is done in a worktree and a branch of that repository. | The work is in four repositories; the plan folder of projectured-julia can name the omnet IDE. |
| P2 | The base of our Julia moves two times at most: at the start (step 1), and for the start time (step 14). | D3 asks for the newest master. Two small moves are safer than one large move that also brings a new image format. |
| P3 | The four memory changes go in this order: one inference run, no fork, typed code in groups, the heap limit. | Each one removes work or data that the next one must not pay for. The limit comes last, because its value follows the live data. |
| P4 | A first build has one loaded process and no run of PackageCompiler for an image. The app folder comes from the bundle functions of PackageCompiler. When the first prepare made a part, the provider runs one more time, and inference does not. | A first build must write the bytes of a rebuild, and only the provider depends on which parts are new. |
| P5 | A build process sets its own heap limit from its live data (`jl_gc_set_max_memory`, which stock Julia exports), and gives freed memory of the C allocator back after the LLVM work. A measure fixes the factor. | A fixed number is wrong for a small and for a large project. |
| P6 | The steps 9 and 10 run only when the measure of step 8 shows that a number of D7 does not hold. Step 10 is a change of Julia and needs the decision of the owner at that time. | D8. |
| P7 | The builder gets a third way, chosen from the Julia that runs it, as today: a Julia with the hooks of the compiler server builds with the compiler server. So the two systems build side by side, and the switch is a change of the juliaup override. | The owner can go back with one command until step 19. |
| P8 | Each option of the build command gets one of three states: it works as today, it works through the compiler server, or it stops with a message. No default build uses an option that stops. | The parser refuses an unknown option today. |
| P9 | The launcher of the builder stays, because it saves the compile of the parser at each start (about 90 ms). The prelink leaves with the merged way (D9). | |
| P10 | A distribution build (many processor families) is a whole build on our Julia with no parts, with the heap limit of P5. | The parts of the store are for one processor target today. |
| P11 | The tests stay on stock Julia, and CI does not change. Before the switch, each test part of projectured and of omnet runs one time on our Julia (M7). | The source must work for a user of stock Julia. The move of the tests is a later plan. |
| P12 | The build environment gets CompilerServer.jl and the released PackageCompiler. No package of the platform gets a new dependency: the builder loads the compiler server as it loads PackageCompiler today. | |
| P13 | After the switch, step 19 removes the merged way from the builder. The checkouts `julia-merged-next` and `package-compiler-levy` and the juliaup channel `merged` stay until the owner removes them. | |
| P14 | This plan takes three open parts of the plan `test-project-builds.md` of the merged branch: the two designs of its step SY, a first build that makes only the image, and the second measure on projectured. Its other open parts are no condition of the switch. | |

## 7. The steps

The repositories: **J** = our Julia (`julia-compiler-server`), **CS** = CompilerServer.jl,
**P** = projectured-julia, **O** = omnet-julia.

### The base

- [ ] **1 (J, CS). Our Julia moves to the upstream master of the day.** Rebase the series,
  one commit for each change, and update `docs/julia-changes.md`. Check: Julia builds; the
  Julia tests of the files that the series changes give the results of the plain master
  commit; the unit tests and the gates of the compiler server pass; the fast test parts of
  projectured and of omnet pass on the new build.

### The memory

Each of the steps 3 to 6 keeps the gates of the compiler server green, and records the time
and the peak of a first build of the test project `medium` in a job of 8 cores.

- [ ] **2 (CS). The memory of a build is a measure of the package.** The memory marks
  (resident, live, collector time, at each step of each process) become a log that is off by
  default. The script of section 4.3 goes to `bench/`, and its first record is the baseline.
- [ ] **3 (CS). One inference run in a first build** (P4). The normal build leaves the first
  build. Check: the three gates; the first build of `medium` takes less time than the baseline.
- [ ] **4 (CS). No fork for a build that ends after the save.** The loaded process of a first
  build, and the process that starts from the image of before, write the image themselves. A
  process that stays keeps its fork. Check: the job holds one large process in the save.
- [ ] **5 (CS). Typed code in groups.** The driver of the loaded process infers a group of
  functions, the provider takes or makes their parts, and the typed code of the group goes
  before the next group. Check: the live data of the loaded process stays near its value after
  the load; the image has the bytes of the image of step 4.
- [ ] **6 (CS). A heap limit from the live data** (P5). Check: the peak of the job and the
  largest process on `medium`; the build time is not longer than the baseline of step 2.
- [ ] **7 (CS, P). The measure on projectured.** A first build with the compiler server and
  one with the merged branch: time, peak of the job, largest process, and the memory by kind.
  The package of the binary comes from `bin/build_projectured --no-compile`.
- [ ] **8 (CS, O). The first build of the omnet IDE with the compiler server**, in the same
  way, against M1 and M2. The result says if the steps 9 and 10 run.
- [ ] **9 (CS). Less memory in the link**, only by P6: another linker, or fewer and larger
  object files. Check: step 8 again.
- [ ] **10 (J). Image data direct to a file**, only by P6 and with the decision of the owner.
  Check: step 8 again.

### The edit gap

- [ ] **11 (CS). An exported name that comes gives a file of changes:** the check of the
  written pages, as section 11.6 of the design document has it. Check: a new gate case on the
  test project, with the bytes of a whole build; the time of the edit on projectured (M4).
- [ ] **12 (CS). An exported name that leaves gives a file of changes,** as the same section
  has it. Check: as step 11.

### The builder, and the measures of the product

- [ ] **13 (P). The builder builds with the compiler server** (P7 to P10, P12). Check: the
  tests of the builder (`test_builder`); `bin/build_projectured` on our Julia gives a program
  that runs; an edit and a second build give a file of changes; the table of the options of
  P8 is in this plan.
- [ ] **14 (J, CS). The start.** If #64840 is in upstream master, the base moves as in step 1.
  If not, the series carries its commits. Then measure the start of the projectured program
  against the merged branch (M5), and report.
- [ ] **15 (CS, P). Code that compiles when the program runs, and run speed** (M6): the
  program of each system runs the same recorded workload. The measures are the count of
  functions that compile, the wall time, and the largest resident size.
- [ ] **16 (O). The omnet IDE builds with the compiler server** through `bin/build_omnet_ide`.
  Check: the program runs; M1 and M2 with the real build command.

### The switch

- [ ] **17 (P, O). Each test part runs one time on our Julia** (M7).
- [ ] **18. The report of the conditions M1 to M8,** with each number and what it measures.
  The owner says if the builds switch. The switch is the juliaup override of the two
  repositories.
- [ ] **19 (P, O). The merged way leaves the builder** (P13), and the build guide, the setup
  guide and the document of the builder describe the build as it is then.

## 8. What this plan does not do

- It does not move the tests or CI to our Julia.
- It makes no design for a new module or a new global variable.
- It makes no package binary for delivery, and no cycle of an agent. Those are goals of the
  document `an-agent-gets-a-cheap-cycle-and-a-user-gets-a-fast-application.md`.
- It does not build a distribution through the parts of the store.
- It sends nothing to upstream Julia, and it pushes no branch without the word of the owner.

## 9. What is not known

- The shares of section 4.3 on projectured and on the omnet IDE. The test project has 47,029
  functions, and projectured has 148,683.
- If the name of a part can be made before the typed code of each function that it calls
  exists. Step 5 depends on it.
- The start of projectured with the upstream image format, and if a file of changes works
  with that format.
- The time of the two `export` edits with a file of changes.
- If the omnet IDE builds with the compiler server at all: the image of the measure of
  projectured held 39 of the 128 dependencies of `environment/all`.

## 10. How the work runs

- Each Julia run and each long run is a job of `workspace/bin/bounded-run`.
- No job starts from the tree of our Julia while another session builds it.
- A land on `main` and a push need the word of the owner each time, in each repository.
- A new change of Julia needs the decision of the owner first. D9 decides the carry of
  #64840; step 10 is not decided.
- Each step ends with a commit in its repository and a mark in this file, with the facts that
  the work found.

# Projectured and the omnet IDE build with the compiler server

**Status: done.** The plan closed on 2026-12-07 by the word of the owner ("yes, close the
plan and push"). Section 11 names what stays open. The owner and the assistant agreed the
design by six questions on 2026-12-04. The owner approved the plan on the same day and gave the word for the start of
step 1 ("Yes to both, continue"). After the first try of step 1 on Julia master, the owner
changed the base of our Julia to `release-1.14` on the same day (D11).

## 1. The problem

The builds `bin/build_projectured` and `bin/build_omnet_ide` use the merged branch today. The
merged branch is a fork of Julia 1.13.4 with 11,743 new lines in the runtime and the standard
libraries, 31,202 lines of the reactive compiler beside them, and a fork of PackageCompiler.

- It can not follow upstream Julia at a low cost.
- A first build of the omnet IDE needs 29.9 GiB of memory for the executable (measured
  2026-12-03, 8 cores). That is too much for the machine of a colleague.

CompilerServer.jl does the same work as a separate package, on a Julia 1.14 with 2,231 new
lines. It is not as good as the merged branch on each measure yet, so the builds can not move
today.

## 2. The goal

The two builds use CompilerServer.jl on a minimally changed Julia 1.14 (D11). The switch occurs
when the compiler server is not worse than the merged branch on each measure of section 5, and
a first build of the omnet IDE holds the two memory numbers.

## 3. The decisions of the owner (2026-12-04)

| | Decision | The words of the owner |
|---|---|---|
| D1 | Both builds move as soon as possible. The limit is: not worse than the merged branch. | "we should switch the projectured and omnet IDE build to the compiler server as soon as possible, all it needs is it should be not worse then the current merged compiler branch" |
| D2 | The compiler server stays a separate project. All complex code goes there. | "The compiler server is a separate project and it should stay like that, all fancy code goes there." |
| D3 | Our Julia holds only the necessary changes, so that a move to a newer upstream is easy. D11 replaces its base, which was Julia master. In the long term the changes go to stock Julia. | "We will keep a minimally modified Julia project with all the absolutely necessary changes. This should be minimal, so we can easily update to upstream changes." "Let's base this work on the Julia master branch" |
| D4 | The memory fix does not use fewer threads, and it does not make the build much slower. | "I don't want to make the build slower by reducing the number of threads" |
| D5 | The two known gaps block the switch: the start time, and the edit of an `export` line. | "A, both block" |
| D6 | The memory goal is a condition of the switch. | "B, it's a condition, there should be a reason why we switch and it would be a good reason to do so" |
| D7 | The numbers are fixed now. A first build of the omnet IDE on 8 cores stays under 8 GiB for the executable and under 3 GiB for each package binary. The build time is not longer than with the merged branch. The memory is that of all processes of one build together, without the file cache. If a measure shows that a number can not be reached, the report gives the cause and the owner decides. | "A, fix the numbers now" |
| D8 | The memory work has an order: four changes with no change of Julia come first, then a measure of the omnet IDE. The link work and the image data direct to a file follow only as far as the two numbers need them. | "A, do the four first, then measure the IDE" |
| D9 | The upstream image format is the limit for the start time. Our Julia carries no start change of its own. | "A, the upstream format is the limit" |
| D10 | Of the edit gap, an exported name that comes and an exported name that leaves block the switch. A new module and a new global variable stay on the whole image. The merged branch can give ideas. | "A, the first two rows block"; "you can take ideas from existing commits of the merged branch for the various cases if needed or if it helps" |
| D11 | (2026-12-04, after the first try of step 1) The base of our Julia is the branch `release-1.14`, not master. The start speed comes when Julia 1.15 is a release. | "I also agree, let's switch to release-1.14, it's less fragile, we will get the startup speed with 1.15 when it becomes a release" |
| D12 | (2026-12-04, after step 1) Commit 34 of the series (`4a2d85356f`, 16 lines in `src/jitlayers.cpp`) stays in our Julia while the base is 1.14. The series does not take the upstream change JuliaLang/julia #64648 (123 lines added, 99 removed, 7 files). | "Agreed", the answer to the question with the two ways, where the assistant recommended to keep commit 34 |
| D13 | (2026-12-04, after the measure of step 6) The build sets no heap limit. This changes P5. | "Do all of that I agree", the answer to the report of the steps 2 to 6, where the assistant recommended the land "with no heap limit" |
| D14 | (2026-12-05, after the first run of step 8) The third fault of step 8 is corrected in our Julia: commit 35 of the series (`054687f6c2`, 10 lines in `src/aotcompile.cpp`, and its test). | "yes", the answer to the question "Do I correct this fault in our Julia?" |
| D15 | (2026-12-05, after step 8) The limit for the executable of the omnet IDE is 10 GiB, not the 8 GiB of D7. Step 9 runs to its end. Step 10 is no step of this plan. | "should we relax the limit perhaps? do you think it's worth the work?", and then "yes, do that", the answer to the question "Do I change the limit to 10 GiB, finish step 9, and leave step 10 out of this plan?" |
| D16 | (2026-12-06, in the session of the requirements of the compiler server) M8 is relaxed: a rebuild need not give the bytes of a whole build. A program from a rebuild does what a program from a whole build of the same sources does. The bytes of a whole build are the goal of the deterministic mode of the compiler server (R17 of `documentation/requirement/requirements.md` of CompilerServer.jl). | "relax M8" |
| D17 | (2026-12-06, after the measure of step 14) The measured start is acceptable for the switch: 313 ms for projectured, against 49 ms with the merged branch. Step 14 closes, and our Julia carries no commit of JuliaLang/julia #64840. This answers the question after D11. | "yes", the answer to the question "Is a start of 313 ms against 49 ms acceptable for the switch, so that step 14 closes and our Julia carries no commit of #64840?" |
| D18 | (2026-12-06, after the first measure of step 15) The fault of commit `6d5c1cdef6` is corrected in our Julia: commit 36 of the series, one more condition in `zero_unheld_bytes` of `src/staticdata.c`, and a test. The commit is not pushed. Then our Julia is built again and the work goes on. | "yes, correct the fault and continue", the answer to the question "Do I correct the fault in our Julia?" with the four actions: the condition, a test with the small package, commit 36 on the branch `linked-products-1.14` with no push, and a new build of that Julia. |
| D19 | (2026-12-06, after the second measure of step 15) P15 is approved. The builder of projectured-julia changes in the worktree of the plan: a first build with the compiler server traces the workload on our Julia and gives the statements to CompilerServer.jl. The change has tests, the document of the builder follows it, and the commits stay on the branch `builds-with-the-compiler-server`, with no land and no push. | "yes, build P15", the answer to the question "Do I build P15?" with these actions. |
| D20 | (2026-12-06, after P15 was built) A build runs no workload, unless the owner asks for it. A build compiles the recorded calls, as `documentation/design/compile-ahead.md` says. A list that is not exact is no problem until it is very wrong, and the owner decides when a list is recorded again. So P15 leaves the builder again, and P16 and P17 go with it. The owner names a new recording as the possible next work: record, commit the lists, and build with them. | "the compiler workload should work from the recorded signatures, it's in the documents. If they are too stale then we rerecord them. What are you trying to invent here?" and then "no, the build does not run the workload unless I explicitly ask for it. Running the workload takes a lot of time while compiling the recorded list is faster. Even if the recorded list is inaccurate, it doesn't really matter until it gets very inaccurate. It is written in the document. We decide when to re-record it. Maybe this is a good time to do so, and commit the recorded signatures and use the new recording for build." |
| D21 | (2026-12-06, after D20) The new recording of the lists runs on our Julia 1.14. Then the lists are committed on the branch, and a build with them is measured. | "record on Julia 1.14", the answer to the question on which Julia the new recording runs. |
| D22 | (2026-12-06, after the measure with the new lists) The lists that were recorded on our Julia stay on the branch `builds-with-the-compiler-server` until the builds switch. They do not land on `main` before that. | "yes, keep them on the branch until the switch", the answer to the question "Do the new lists stay on the branch until the builds switch to Julia 1.14?". |
| D23 | (2026-12-06, after step 16) The lists of omnet-julia are recorded again on our Julia 1.14 and are committed on the branch of omnet-julia, and the build and the drive of the omnet IDE are measured again. The assistant proposed in the same message that these lists stay on that branch until the switch, as D22 says for projectured. | "yes, record them on Julia 1.14", the answer to the question "Do I record the call lists of omnet-julia again on Julia 1.14, commit them on the omnet branch, and measure the build and the drive again?". |
| D24 | (2026-12-07, after the cause of the whole image was found) The repair takes the first way of point 4 of step 12: one more commit of our Julia makes the two variables of the table of the global roots visible, and the check of the written pages of the compiler server gets a class for the table. Both stay on their branches, with no land and no push. | "yes, repair it the first way", the answer to the question "Do I repair it the first way: one more commit of our Julia that makes the two variables of the table visible, and a class for the table in the check of the compiler server, both on their branches with no land and no push?" |
| D25 | (2026-12-07, in the verdicts of step 18) The compiler server builds and runs projectured, the omnet IDE and all the tests, and the merged Julia retires from these. This replaces P11 for the tests and closes open point 4 of step 18. The switch of the builds comes first, and the move of the tests and the retirement of the merged Julia get a short plan of their own. | "I'm ok with using the compiler server for running projectured, omnet IDE, and all tests. I would like to retire the merged branch from these." and then "yes, finish the switch first", the answer to the question "Do I finish the switch of the builds first, and write a separate short plan for the move of the tests and the retirement of the merged Julia?" |
| D26 | (2026-12-07, about the pinned post for the colleagues) A build stays possible with any Julia. Our Julia with the compiler server is the recommended setup, and it is not required. So the plain way of the builder stays: step 19 removes only the merged way. The assistant proposed one more check for the land, a build of the omnet IDE with a stock Julia. **The owner declined it:** each colleague chooses Julia 1.13, Julia 1.14 or the compiler server. | "No we should keep the option to build with any Julia, it should just describe the steps to set it up for the compiler server." and then "I think it should be possible to build with stock Julia. The Google Chat pinned post will recommend to use the compiler server but it's not required". The owner said it after the assistant wrote that our Julia replaces the standard Julia for the build. On the check: "no, the colleagues will use 1.13 or 1.14 or the compiler server it's up to them", the answer to the question "Do I install the standard Julia 1.13 on this machine with `juliaup add 1.13`, and run one check build of the omnet IDE with it, with the network on for its package downloads?" |
| D27 | (2026-12-07, after the switch) The branch of our Julia gets the name `compiler-server-1.14`, and its worktree the name `workspace/julia-compiler-server-1.14`. The old name `linked-products-1.14` names the method inside Julia and not the purpose, and other people will use the branch. | "it's a weird name as the official name for the branch and worktree we propose for others to use", and then "agreed", the answer to the proposal of the assistant: "`compiler-server-1.14` for the branch and `workspace/julia-compiler-server-1.14` for the worktree". |

**The question after D11, answered by D17.** D5 says that the start gap blocks the switch. D9
says that the upstream image format is the limit, and section 10 said that the series carries
the commits of JuliaLang/julia #64840 while upstream does not have them. D11 says that the
start speed comes with the 1.15 release. The assistant reads D11 so: the series carries no
commit of #64840, and the switch does not wait for the start speed. The owner did not say
this in these words. A fact for the answer: #64840 is open on 2026-12-04 and has the label
"backport 1.14", so the start speed can come to 1.14 too. Read again on 2026-12-06: it is
still open and not merged. Step 14 measured the gap on projectured on that day: the program
starts in 313 ms with our Julia and in 49 ms with the merged branch. The owner accepts this
start for the switch (D17).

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

Step 7 measured the first build of projectured again on 2026-12-05, after the steps 2 to 6:
1,548 s and 24.2 GiB for the merged branch, 585 s and 8.4 GiB for the compiler server (the
memory of all processes of the job, with no file cache). The record of step 7 has the
conditions. Step 8 measured the first build of the omnet IDE on the same day: 2,005 s and
30.1 GiB for the merged branch, 921 s and 9.6 GiB for the compiler server, on our Julia with
commit 35. The record of step 8 has the conditions. Step 11 measured "an exported name comes"
on the same day: the compiler server writes a file of changes in 25.1 s, and no whole image.
The record of step 11 has the conditions.
Step 15 measured the code that compiles when the program runs on 2026-12-06, as statements of
the compile trace in one run of a drive of 174 gestures: 296 for the merged branch, 6,052 for
the build of the compiler server, which compiles the recorded calls only. Code that the image
holds is not slower. The recorded lists were stale: 4,159 lines did not resolve on the merged
Julia and 7,494 on our Julia. A build that also traces the workload (P15) gave 309 to 310
statements; D20 took it out again, because a build runs no workload. The lists were then
recorded again on our Julia (D21), and the build of the compiler server with the new lists
gives 310 statements, against 296 for the merged branch. The record of step 15 has the
conditions.
Step 16 measured the first build of the omnet IDE with the build command `bin/build_omnet_ide`
on 2026-12-06: 2,005.6 s and 28.25 GiB for the merged branch, 697.8 s and 9.60 GiB for the
compiler server (the memory of all processes of the job, with no file cache). A drive of 287
gestures compiles 116 statements in the merged program and 2,015 in the program of the
compiler server, because the lists of omnet-julia were recorded on the merged Julia. The
record of step 16 has the conditions.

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

The design document of the compiler server (`documentation/design/architecture.md`, section 11.6) holds two
designs that the owner approved on 2026-12-01 and that are not built: the check of the written
pages, and a name that leaves an `export` line.

### 4.5 The start

Julia master corrects each pointer of the image at each start. The merged branch does this one
time in the build (our prelink: 920 new lines on a master of 2026-09-07). The upstream pull
request JuliaLang/julia #64840 is a new image format that needs no correction for most
pointers. It is open, in review, and marked for a backport to 1.14 (checked again on
2026-12-04: not in master, not in `release-1.14`). On a smaller program
(2026-11-12) the start took 243 ms on master, 26 ms with #64840 and 15 ms with our prelink.

Step 14 measured the start of projectured on 2026-12-06, the median of 20 starts of
`bin/projectured --build-info`: 49 ms with the merged branch and 313 ms with our Julia on
`release-1.14`. After one edit and a second build: 66 ms and 331 ms. The load of the image
takes about 250 ms of the 313 ms. The record of step 14 has the conditions.

### 4.6 Our Julia and upstream

- When the owner approved the plan, the checkout was
  `/home/projectured/workspace/julia-compiler-server`, branch `pr-linked-products`: 32
  commits on the upstream master `2aa7c9fd5b` (2026-11-21), 1,991 new lines in 27 files.
  `documentation/design/julia-changes.md` of the compiler server lists them. After D11 our Julia is the
  series on `v1.14.0-beta2` (step 1).
- On 2026-12-04 another session added commit 33 by the word of the owner: `122a8d4d33`, a fix
  for JuliaLang/julia issue 65482 (a throw gets slower with each compiled function). It
  changes `src/debuginfo.cpp` (244 new lines with its test). `documentation/design/julia-changes.md` lists it
  as row 27 after step 1. The branch `pr-linked-products` is on the fork `levy/julia` at
  that commit.
- The upstream master of 2026-12-04 (`d1e406a112`) is 251 commits after the base. 46 of them
  touch files that our commits change.
- The fast test parts passed on our Julia of the master base: 699 of 699 parts of projectured
  and 265 of 265 parts of omnet (2026-12-02). The slow parts did not run there.
- After step 1 our Julia is `1.14.0-beta2.34`: the branch `linked-products-1.14` at
  `4a2d85356f`, 34 commits on the tag `v1.14.0-beta2`, 2,242 new lines in 29 files. Commit 34
  is new and for this base only (step 1 gives the cause). The fast test parts on it
  (2026-12-04): 700 of 700 parts of projectured with no failure, and 265 parts of omnet with
  one failure of a check of a time, which stock Julia has also. The slow parts did not run.
- After step 8 our Julia is `1.14.0-beta2.35`: the branch at `054687f6c2`, 35 commits, 2,316
  new lines in 29 files (D14). The test parts of projectured and of omnet did not run on it.
- Step 15 found a fault in commit `6d5c1cdef6` of the series (2026-12-06): an image that a
  process writes with `--deterministic-object-ids=yes` holds zeros in place of each value of
  a primitive type in an inline union field. Each program of the compiler server before
  the correction has the fault. The record of step 15 has the demonstration and the cause.
- After step 15 our Julia is `1.14.0-beta2.36`: the branch at `b646603281`, 36 commits, 2,374
  new lines in 29 files (D18). Commit 36 corrects the fault and has a test. The unit tests
  and the gates of the compiler server pass on it. The test parts of projectured and of
  omnet did not run on it.

## 5. The conditions of the switch

Each row compares one build of the compiler server with one build of the merged branch, in the
same job (8 cores) on the same day.

| | Measure | Limit |
|---|---|---|
| M1 | First build of projectured and of the omnet IDE: wall time | not longer than the merged branch |
| M2 | First build of the omnet IDE: memory | under 10 GiB for the executable (D15; D7 said 8 GiB), under 3 GiB for each package binary (D7) |
| M3 | Edit of the body of a function; of a `using` or `import` line | not longer than the merged branch |
| M4 | An exported name comes; an exported name leaves | a file of changes, and not longer than the merged branch |
| M5 | Start of the executable | the start that the upstream image format gives; the report compares it with the merged branch, and the owner decides if the difference is large (D9). Decided by D17: the measured start of step 14 is accepted |
| M6 | Code that compiles when the program runs; run speed | not more code, and not slower |
| M7 | The tests of projectured and of omnet on our Julia | each part passes one time |
| M8 | The checks of the compiler server | its unit tests and its gates pass; a program from a rebuild does what a program from a whole build of the same sources does (D16) |

A known difference, accepted by D10: a new module or a new global variable gives the whole
image. The final report gives its measured time.

## 6. Proposed decisions

The assistant proposed these. The approval of the plan by the owner on 2026-12-04 approves
them.

| | Proposed decision | Reason |
|---|---|---|
| P1 | This file is the one plan. Each step names its repository. A step is done in a worktree and a branch of that repository. | The work is in four repositories; the plan folder of projectured-julia can name the omnet IDE. |
| P2 | (proposed again on 2026-12-04, after D11) The base of our Julia is the tag `v1.14.0-beta2`. It moves along the branch `release-1.14`, to a later beta, a release candidate or the release, when a step needs a fix of upstream, and one time before the switch. The move to 1.15 is a later plan. Master is the base of a pull request only. | D11. A tag is a point that stock Julia also has as a binary, so a measure can compare our Julia with stock. |
| P3 | The four memory changes go in this order: one inference run, no fork, typed code in groups, the heap limit. | Each one removes work or data that the next one must not pay for. The limit comes last, because its value follows the live data. |
| P4 | A first build has one loaded process and no run of PackageCompiler for an image. The app folder comes from the bundle functions of PackageCompiler. When the first prepare made a part, the provider runs one more time, and inference does not. | A first build must write the bytes of a rebuild, and only the provider depends on which parts are new. |
| P5 | A build process sets its own heap limit from its live data (`jl_gc_set_max_memory`, which stock Julia exports), and gives freed memory of the C allocator back after the LLVM work. A measure fixes the factor. **Changed in step 6 (proposed by the assistant on 2026-12-04, after the measure; the decision D13 of the owner): the build sets no heap limit.** After step 5 no factor lowers the peak of the job or the largest process, and each factor costs collector time. | A fixed number is wrong for a small and for a large project. |
| P6 | The steps 9 and 10 run only when the measure of step 8 shows that a number of D7 does not hold. Step 10 is a change of Julia and needs the decision of the owner at that time. **Changed by D15:** step 9 runs to its end, and step 10 is no step of this plan. | D8. |
| P7 | The builder gets a third way, chosen from the Julia that runs it, as today: a Julia with the hooks of the compiler server builds with the compiler server. So the two systems build side by side, and the switch is a change of the juliaup override. | The owner can go back with one command until step 19. |
| P8 | Each option of the build command gets one of three states: it works as today, it works through the compiler server, or it stops with a message. No default build uses an option that stops. | The parser refuses an unknown option today. |
| P9 | The launcher of the builder stays, because it saves the compile of the parser at each start (about 90 ms). The prelink leaves with the merged way (D9). | |
| P10 | A distribution build (many processor families) is a whole build on our Julia with no parts, with the heap limit of P5. | The parts of the store are for one processor target today. |
| P11 | (**replaced for the tests by D25:** the tests move to our Julia, in a plan of their own; CI does not change) The tests stay on stock Julia, and CI does not change. Before the switch, each test part of projectured and of omnet runs one time on our Julia (M7). | The source must work for a user of stock Julia. The move of the tests is a later plan. |
| P12 | The build environment gets CompilerServer.jl and the released PackageCompiler. No package of the platform gets a new dependency: the builder loads the compiler server as it loads PackageCompiler today. | |
| P13 | After the switch, step 19 removes the merged way from the builder. The plain way for each other Julia stays (D26). The checkouts `julia-merged-next` and `package-compiler-levy` and the juliaup channel `merged` stay until the owner removes them. | |
| P14 | This plan takes three open parts of the plan `test-project-builds.md` of the merged branch: the two designs of its step SY, a first build that makes only the image, and the second measure on projectured. Its other open parts are no condition of the switch. | |
| P15 | (proposed on 2026-12-06, after the measure of step 15; approved by D19 and built in step 15; **withdrawn by D20:** a build runs no workload, and the assistant proposed P15 before it read `compile-ahead.md`) A first build with the compiler server traces the workload of the binary on our Julia in a process of its own, as the merged build does, and gives the statements to `CompilerServer.executable_build`. The builder does it; CompilerServer.jl has the keyword `statements` already. | With no workload, the program compiles 6,052 statements in the drive of step 15, against 296 of the merged program; with the statements of a trace it compiles 309. The trace takes 640 s more for a first build only. Two other ways do not work today: the recorded lists do not all resolve on Julia 1.14, because a closure has another name there, and the tests keep the lists for stock Julia (P11); and a workload in the loaded process fails (`--precompile-calls=live`, the record of step 15). |
| P16 | (proposed on 2026-12-06, in the work of P15; **withdrawn by D20** with P15) The rules of the trace. It belongs to the output, in `<output>.trace/statements.jl`. A build makes it when the output has none, and with `found`. A first build that the command makes again by itself keeps the trace, and the build says so. `precompile_calls = "none"` and a binary with no package that compiles ahead make no trace. A trace that fails stops the build. | The statements are an input of `executable_build`, so a trace at each build gives a first build each time. Only the command compares the other inputs of a build, in part in its process of the changes, so the builder can not make the trace before a first build that the command makes by itself. A keyword of the command for the trace is a change of CompilerServer.jl, which D19 does not name. U4 of `compile-ahead.md` says that the step `none` compiles nothing. |
| P17 | (proposed on 2026-12-06, after the measure with one list in step 15; **withdrawn by D20:** the one list of a build is the recorded list) The image of a build with the compiler server gets the code of one list, the statements of the trace, and each package of such a build compiles no recorded call. In the words of `compile-ahead.md`, the trace is the step `live` of a build with the compiler server. | `compile-ahead.md` names one source for each step (Decision 1): the recorded list at `recorded`, and a run of the workload at the build at `live`. P15 as built compiles two lists at `recorded`, as the merged build does. With the trace as the one list, the first build takes 1,072.6 s and 11.8 GiB against 1,119.7 s and 13.8 GiB, no package warns at a start of the program (19 warn with the lists), and the drive compiles 320 to 321 statements against 309 to 310. |

## 7. The steps

The repositories: **J** = our Julia (`julia-linked-products-1.14`, a worktree of the
repository `julia`), **CS** = CompilerServer.jl,
**P** = projectured-julia, **O** = omnet-julia.

### The base

- [x] **1 (J, CS). Our Julia moves to `release-1.14` (D11).** Done on 2026-12-04 on the
  branches of the three worktrees, with one check of a time of omnet that fails at some
  times on stock Julia also (below). Landed and pushed on 2026-12-04 by the word of the
  owner ("Land and push all"): the Julia branch `linked-products-1.14` (`4a2d85356f`) is on
  the fork `levy/julia`; `main` of CompilerServer.jl is at `2317b86`, local and on GitHub;
  the plan commits are on `main` of projectured. So `main` of CompilerServer.jl needs the
  Julia build of that branch (the worktree `julia-linked-products-1.14`). The worktrees
  and the depots of the plan stay for the next steps.
  The task: Put the series on the tag
  `v1.14.0-beta2`, one commit for each change, and update `documentation/design/julia-changes.md`. Check:
  Julia builds; the Julia tests of the files that the series changes give the results of the
  plain tag; the unit tests and the gates of the compiler server pass; the fast test parts of
  projectured and of omnet pass on the new build.

  **The facts of the move (2026-12-04):**

  - The work is in three worktrees: `julia-linked-products-1.14` (branch
    `linked-products-1.14` of our Julia), `CompilerServer.jl-julia-release-1-14` (branch
    `julia-release-1-14`) and `projectured-julia-builds-with-the-compiler-server` (branch
    `builds-with-the-compiler-server`, for this file).
  - The base is the tag `v1.14.0-beta2` (`ae67d51790`, 2026-11-30). The branch `release-1.14`
    left master on 2026-10-17 (`08e5253dc0`). Its tip of 2026-12-01 (`16f9eb4bc9`) is the tag
    and one commit that changes only the CI. Julia 1.14 has no final release on 2026-12-04.
  - The 33 commits of the series stay 33 commits: 29 files, 2,231 lines added and 85 removed.
    30 of them applied with no conflict. Three had a conflict:
    - The commits 12 (`--deterministic-object-ids`) and 26 (`--trace-image-objects`) add an
      option after an option of master that 1.14 does not have (`coverage_exclude`). Commit
      26 also puts the log of the objects into the 1.14 form of `record_object_change`.
    - Commit 32 (the record of what code uses) leaves out its line in
      `jl_apply_generic_cached`, a function that 1.14 does not have. The other places of the
      record are the same as on master.
  - The branch `pr-linked-products` (the series on the master of 2026-11-21) is pushed to
    `levy/julia`. The series on 1.14 is a new local branch. The owner says how it lands.
  - **The lowering of Julia is Julia code by default in 1.14 also** (JuliaLang/julia #63890,
    2026-11-23; `JULIA_USE_FLISP_LOWERING=true` gives the lowering of before). It is the one
    upstream change that CompilerServer.jl must follow on 1.14. It needs no change of Julia.
    Three effects:
    - The generator of a generated function is a `Base.SyntaxGeneratedFunctionStub`, and its
      function takes the syntax context as its first argument. Before the change, an install
      gave the old code after an edit of the body of a generator. Now one function
      (`rc_generator_function`) gives the function of each kind of stub to the source hash of
      a part, to the oracle, to the delete of a method and to the print of a trial.
    - A variable of a macro expansion at the top level is no hidden global (`#1#count`). The
      lowering puts its value, or its box, into the code of the method that reads it. So the
      rule that a file of changes leaves out a hidden global has no case with the new
      lowering. The rule stays for the lowering of before. Its test now makes the hidden
      globals by their names, and checks the expansions with the facts that hold with each
      lowering.
    - The lowering is code of the image that each evaluation of a form runs. So the record of
      what a form used holds the code of the lowering. The test of the record replaced
      `basename`, which the lowering calls, so each form depended on the edit. The test now
      changes `cbrt` and `factorial_lookup`, which the lowering does not call. **A fact for
      the time of an edit (M4):** an edit that makes code of the lowering invalid touches
      each form of the record, so the trial then spares no candidate.

  - **The series was written on a master that is newer than the branch point of 1.14.**
    From the branch point (2026-10-17) to the base of the series (2026-11-21), master got
    882 commits. 65 of them are not in 1.14 and touch the files of the series or of the
    build of an image. The checks on 1.14 found three places where the series or
    CompilerServer.jl used such a commit, and one more place where 1.14 has a newer
    commit than the base of the series:
    - **The install of objects** (change 3). An object of a part gets the task of its
      thread through the three slots of an image (`jl_pgcstack_func_slot`,
      `jl_pgcstack_key_slot`, `jl_image_tls_offset`). On master the JIT defines these names
      for each JITDylib (JuliaLang/julia #64648, 2026-11-05). 1.14 does not have that
      change, so an install failed with "Symbols not found". Commit 34 of the series
      (`4a2d85356f`, 16 lines in `src/jitlayers.cpp`) defines the three names in the
      JITDylib of the install, as master does for its JIT. It is for the 1.14 base only,
      and the move to 1.15 drops it. The assistant made this commit as a part of the move
      of change 3, and the owner agreed to it after the step (D12). **A fact that holds on master also:** the
      object reads the slots with a relative address of 32 bits, so the install works only
      when the memory of the JIT is not more than 2 GiB from the slots. No test shows a
      fault. Not checked in a large process.
    - **The reader of a package file** (`src/link.jl`, which gives a package file its
      build id from its content). Master of 2026-11-21 has the format version 17 and seven
      special roots. 1.14 has the format version 18 (JuliaLang/julia #64064, 2026-11-25,
      also in master of 2026-12-04: the places of the type tags and of the pointers are two
      bitmaps, not two lists) and six special roots (the seventh, the supertypes that a
      package file leaves unset, is in master only). The reader now follows the layout of
      1.14. It gives an error for another format version, and when its walk does not end
      at the end of the data. **A fact for the move to 1.15:** on the branch
      `julia-master-of-the-day` the reader reads the two bitmaps as lists, so its positions
      are wrong there, and the unit tests passed with that.
    - **The image driver** (`src/image.jl`). It calls `Compiler.compile!` as the stock
      driver does. Master named a keyword of that function `trim` (JuliaLang/julia #64950,
      2026-11-19). In 1.14 the keyword is `enqueue_unprepared_invokes`, so the first build
      of each gate failed with a `MethodError`. The driver passed the default value, so it
      now passes no keyword, which is correct on each base. **A fact:** with the default
      value, 1.14 puts a call edge into the work list of an image only when its code
      instance has machine code, has source, or is in the cache of its method instance.
      Master puts each such edge into the list. So an image of 1.14 can hold fewer
      functions than an image of master for the same sources. The stock driver and the
      driver of CompilerServer.jl do the same on one base.
    - **A package file with no machine code has no native code file** (JuliaLang/julia
      #65190, 2026-11-23, in 1.14 and in master of 2026-12-04, not in the base of the
      series). Julia writes no objects for such a file, marks it, and loads it alone. An
      edit of the gate `changes` makes a file of changes with no machine code, and the
      link of its objects failed. Now a file of changes with no objects has no library,
      and the program restores its package file alone (`changes_link`, `changes_put`,
      `changes_restore`). The writer of a package file with parts gives a file with no
      native code file its build id from its content (`link_finish!`), with a unit test.
      **A fact for the move to 1.15:** the branch `julia-master-of-the-day` does not have
      this.
    - A scan of the sources of CompilerServer.jl (71 files) found no name of `Compiler`,
      `Base` or `Core` and no `jl_` symbol that 1.14 does not have. A scan does not find a
      changed keyword or a changed meaning.
  - With commit 34 the series is 34 commits: 29 files, 2,242 lines added and 85 removed.

  **The checks on Julia `1.14.0-beta2.34` (`4a2d85356f`), 2026-12-04.** Each run is a job
  of `bounded-run`; a time is the wall time of the job, and a peak is the memory of all the
  processes of the job.

  | check | result | cores | time | peak |
  |---|---|---|---|---|
  | Julia builds (`make`, the first build) | done | 3 | 8m38s | 5.2 GiB |
  | Julia suites `compile_apart`, `use_record`, `backtrace` | 93 pass, 8 broken with an upstream marker, 0 fail | 3 | 1m11s | 2.8 GiB |
  | Julia suites `stacktraces`, `cmdlineargs`, `precompile`, `gc`, `subtype`, `loading`, `errorshow` | 469,730 pass, 48 broken with an upstream marker, 0 fail | 4 | 3m57s | 6.7 GiB |
  | unit tests of CompilerServer.jl (`test/runtests.jl`) | 332 of 332 | 3 | 1m09s | 1.2 GiB |
  | gate `project_run` | pass | 4 | 6m54s | 10.7 GiB |
  | gate `changes` | pass | 4 | 9m49s | 9.7 GiB |
  | gate `executable` | pass | 4 | 16m09s | 11.0 GiB |
  | the packages of projectured compile (316 packages, one compile task) | no error | 4 | 22m21s | 7.4 GiB |
  | fast test parts of projectured (`1bd279b17`) | 700 parts: 81,896 pass, 0 fail, 0 error, 621 broken with a marker | 8 | 25m01s | 9.2 GiB |
  | the packages of omnet compile (238 packages, two compile tasks) | no error | 4 | 9m07s | 10.6 GiB |
  | fast test parts of omnet (`5878ae4fc`), with projectured `1bd279b17` | 265 parts: 43,038 pass, 1 fail, 0 error, 264 broken with a marker | 8 | 21m13s | 10.3 GiB |
  | the part of the failure again (`OmnetSimulatorTest test_simulator`) | 6,967 pass, 0 fail | 4 | 1m41s | 1.7 GiB |

  No Julia suite has a failure, so no run of the plain tag was needed to compare. The
  tests of projectured and of omnet ran with the lowering of 1.14, which is new for them:
  the run of 2026-12-02 was on the master of 2026-11-21 with the lowering of before.

  **The one failure of omnet is a check of a time, and stock Julia has it also.** The check
  is `large < small * 64` in the test set "Live statistic views + vector append cost" of
  `OmnetSimulatorTest`: 160,000 appends to a `VectorResult` must take less than 64 times
  the time of 10,000 appends. In the run it measured 20.0 ms against 0.108 ms. A script
  with the same loop, eight rounds in one new process, shows the cause: a pause of the
  collector in the long loop. On our 1.14 one round of eight had a pause (23.9 ms, ratio
  489), and the other seven had a ratio of 12.6 to 67.8. On stock 1.13.4 three rounds of
  eight broke the limit (ratios 177, 190 and 694, with a pause of 4.4 to 10.8 ms). With no
  collector time the ratio is 7 to 72 on each Julia. So the append is linear on 1.14, and
  the check can fail on each Julia. The second run of the part passed. The check has no
  marker in omnet; a marker there is a decision of the owner.

  **A fact for the memory of a build:** the compile of the package `ProjecturedPlatform`
  with its recorded calls needs much memory on 1.14. A job with four compile tasks reached
  a limit of 7 GiB, and a job with two tasks reached a limit of 9 GiB. A job with one task
  had a peak of 7.4 GiB. Stock 1.13.4 needs about the same: a job that compiled that
  package and the packages below it with one task stopped at a limit of 6 GiB, and had a
  peak of 7.7 GiB with a limit of 12 GiB.

  **The first try, on the upstream master of the day (2026-12-04), a record.** D3 named
  master before D11, so the step first moved the series to `d1e406a112`, 251 commits after
  the base of before (`2aa7c9fd5b`, 2026-11-21). The result stays as two branches, for the
  move to 1.15 and for a pull request: `linked-products-next` of our Julia (33 commits, 29
  files, 2,232 lines added and 85 removed; eleven commits had a conflict and three more
  needed a change by hand; it builds as `1.15.0-DEV.1165`), and `julia-master-of-the-day` of
  CompilerServer.jl (commit `384e43c`; its unit tests pass there with each lowering, 329 of
  329; its gates did not run after the last correction). Five upstream changes of the 251
  commits broke CompilerServer.jl. The lowering above is one. The other four are not in
  1.14, and each one comes with the move to 1.15:

  - **The image function is split** (JuliaLang/julia #65269, `ecd377e007`). The selection and
    the inference of the code of an image is `jl_collect_and_infer_code`, and
    `jl_create_native` takes the list of that step and only makes native code. The hook of
    change 4 and the provider of change 6 stay in `jl_create_native` and take the list as an
    argument. Upstream removed the list `jl_ci_order`, so change 16 gives a code instance
    with no function its place in the work list of the native step. CompilerServer.jl puts
    its driver in place under the new names (`jl_set_collect_and_infer_func`,
    `Compiler.collect_and_infer_code`). With the split, the serializer takes the code
    instances of an image from the first step, so change 16 and the list of the method
    caches of CompilerServer.jl can be simpler. Not tried.
  - **The memory of the machine code of the JIT is a shared file by default**
    (JuliaLang/julia #60915, 2026-11-24). A fork shares that file with its parent, so code
    that the child compiles goes into the parent. A process that starts with
    `JULIA_CGMEMMGR_MAP_TYPE=selfmem` has the form of before, and the fork of
    CompilerServer.jl works. The branch sets the variable for each process that it starts.
    **Open for 1.15:** a program that a person starts from an image needs the variable in
    its environment.
  - **A function compiles at its first call** (the deferred compile of upstream). The first
    call of a fork compiled in the fork through the handle of the parent, and the fork ended
    with a segmentation fault. On the branch the parent calls that function once before the
    fork. A hint to compile (`precompile`) is not enough: a process in the output mode of an
    image build only notes it.
  - **A second definition of a C entry point is an error** (JuliaLang/julia #65017,
    2026-12-01). The driver of CompilerServer.jl gave its selection to the pass of each
    world, so the alias of a `@ccallable` entry was in the list two times, and the save of
    the first image of each of the three gates failed. On the branch the driver keeps the
    alias of the first pass, as the stock driver does.
  - **A fact for the steps 3 and 5 on 1.15:** the upstream commit `c1eb34c13e`
    (JuliaLang/julia #65296, 2026-12-01) gives the passes of the two worlds of an image one
    cache of typed code, and the stock driver lists each code instance one time. The driver
    of CompilerServer.jl has a cache for each pass. Not in 1.14.

### The memory

Each of the steps 3 to 6 keeps the gates of the compiler server green, and records the time
and the peak of a first build of the test project `medium` in a job of 8 cores.

The owner asked for the steps 2 to 6 together on 2026-12-04 ("Agreed" to that proposal):
they go on the branch `julia-release-1-14` of the compiler server, one commit for each step,
and one report with the measured memory and one request for a land come after step 6.

The steps 2 to 6 are landed and pushed on 2026-12-04 by the word of the owner ("Do all of
that I agree"): `main` of the compiler server is `937fdf5`, and `main` of projectured-julia
is `c101fa8ed`.

- [x] **2 (CS). The memory of a build is a measure of the package.** The memory marks
  (resident, live, collector time, at each step of each process) become a log that is off by
  default. The script of section 4.3 goes to `bench/`, and its first record is the baseline.

  Done on 2026-12-04, commit `4c32be2` of the compiler server. The log is `src/memory.jl`:
  the option `memory_log` of `executable_build` names its file, and the command gives it to
  each process of the build. The script is `bench/build_memory.jl`; its modes are `natural`,
  `collected` (a full collection at each mark, so the log shows the data that a process
  needs) and `hint=SIZE`. The unit tests pass (332 of 332).

  **The baseline** is a first build of `medium` on our Julia `1.14.0-beta2.34`, in a job
  with 8 cores and a limit of 16 GiB, with the code of step 2
  (`bench/record/build-memory-medium.tsv`):

  | Measure | Value |
  |---|---|
  | Wall time of the build | 305 s: the normal build 208 s (two passes), the loaded process 89 s, the link 5 s, the results 2 s |
  | Processor time of the job | 581 s |
  | Peak of the job (the sum of the proportional sizes) | 9,722 MiB, in the save step |
  | Largest process (resident anonymous memory) | 4,955 MiB, the fork that writes the image |
  | Collector time in the processes of the build | 61 s |

  The build with a collection at each mark gives the data that the loaded process needs:
  117 MiB after the load, 926 MiB when the driver is done (the typed code of all
  functions), 1,068 MiB after the emission of its new parts. Its resident size is 4.2 to
  4.4 GiB from the end of the driver on. So about 3 GiB of the 4.4 GiB are heap that the
  collector keeps, as on master (section 4.3).

  A fact for a small machine: a first build of the test project `small` in a job with 4
  cores stopped at a limit of 8 GiB, in the save step.
- [x] **3 (CS). One inference run in a first build** (P4). The normal build leaves the first
  build. Check: the three gates; the first build of `medium` takes less time than the baseline.

  Done on 2026-12-04, commit `19a5639` of the compiler server. A first build makes the app
  folder with the bundle functions of PackageCompiler (`executable_app_folder!`): the
  libraries, the artifacts, the project, the certificates and the executables, and no image.
  Then the loaded process infers the program one time and takes or makes the part of each
  function. The unit tests pass (332 of 332), and the three gates pass.

  **The first build of `medium`** (the same job as the baseline: 8 cores, 16 GiB, our Julia
  `1.14.0-beta2.34`), with an empty store:

  | Measure | Baseline (step 2) | Step 3 |
  |---|---|---|
  | Wall time of the build | 305 s | 166 s: the app folder 4 s, the loaded process 154 s (load 15 s, prepare 123 s, save 14 s), the link 5 s, the results 2 s |
  | Processor time of the job | 581 s | 411 s |
  | Peak of the job | 9,722 MiB | 8,432 MiB, in the save step: the loaded process and its fork |
  | Largest process | 4,955 MiB | 4,782 MiB, the fork that writes the image |
  | Collector time | 61 s | 40 s |

  Of the 123 s of the prepare, the driver (inference) takes 40 s, the emission of the 46,127
  new parts 74 s, and the check of the new parts 8 s. A first build with a full store takes
  81 s (prepare 47 s). The linker is the third large process: 3,184 MiB.

  **A change of P4, by the assistant.** P4 said: when the first prepare made a part, the
  provider runs one more time. The problem behind it: a new part did not serve a build as it
  serves a later build. A build with an empty store served 26 functions of 46,127 from their
  new parts, and a build with a full store compiled these 26 in the writer, because the
  record of such a part holds for no build (a slot or an edge with no key). So the two images
  had other code. The fix is in the provider: a new part now serves by the check of its
  record in the pool, the check of each held part (`apart_version_holds`). The function of a
  new part that does not serve compiles in the writer in the build that made the part also
  (the count `new_reasons` of the manifest). The cost is 8 s for 46,127 parts, and no second
  run of the provider. Measured: the first build (each part new) and a first build after it
  (each part held) give images whose code sections have the same bytes (`.text` 23,052,895
  bytes, `.rodata`, `.eh_frame`, `.data.rel.ro`, `.data`, `.rela.dyn`).

  **What still differs between the two images** is the data of the image: 590,416 bytes
  more in the build that makes each part (228.5 MiB against 228.0 MiB). The run of a
  provider that makes parts calls other code than the run of a provider that takes parts,
  and the image saves the method instances of both. The normal build removed this
  difference with a second process (`apart_image_passes`); that process is gone from the
  first build. The data of two images of a full store differs also, in 80 bytes of size
  and in a few places: the identity of the image, and the name of the temporary folder of
  the warm-up of the apply. So a check of an image against another image compares the code
  sections and the parts of the manifests, and not all bytes.

  Two facts for later steps. The four extra precompile statements of
  `PackageCompiler.create_app` for the launcher (`julia_main`, `append!`, `empty!`,
  `popfirst!`) are not in the loaded process; that was so before this step also (step 14).
  The bundle functions of PackageCompiler are not exported, so the compat entry of
  PackageCompiler (2.4.5) fixes them.
- [x] **4 (CS). No fork for a build that ends after the save.** The loaded process of a first
  build, and the process that starts from the image of before, write the image themselves. A
  process that stays keeps its fork. Check: the job holds one large process in the save.

  Done on 2026-12-04, commit `6d3f40e` of the compiler server. The two processes of a build
  call the image writer of Julia themselves (`image_write`), and then they end. A process
  that stays (a server, the measure `bench/fork_image.jl`) saves with a fork as before
  (`image_save`), because the image writer changes the process that calls it. An error of
  the image writer is now the error of the process, with its message in the log of the
  process. The unit tests pass (330 of 330: the two checks of the text of a fork failure
  left with that text), and the three gates pass.

  **The first build of `medium`** (the same job: 8 cores, 16 GiB), with an empty store:

  | Measure | Step 3 | Step 4 |
  |---|---|---|
  | Wall time of the build | 166 s | 162 s: the app folder 4 s, the loaded process 150 s (load 14 s, prepare 122 s, save 11 s), the link 5 s, the results 2 s |
  | Processor time of the job | 411 s | 412 s |
  | Peak of the job | 8,432 MiB | 5,143 MiB, in the save step |
  | Largest process | 4,782 MiB, the fork | 4,764 MiB, the loaded process |
  | Collector time | 40 s | 21 s |

  The check: at the peak of the job, the job holds the loaded process (4,764 MiB) and the
  process of the command (283 MiB), and no other process. The next large process is the
  linker (3,185 MiB), which starts after the loaded process ends. The collector time of step
  3 held the time of the loaded process two times, because a fork starts with the count of
  its parent.
- [x] **5 (CS). Typed code in groups.** The driver of the loaded process infers a group of
  functions, the provider takes or makes their parts, and the typed code of the group goes
  before the next group. Check: the live data of the loaded process stays near its value after
  the load; the image has the bytes of the image of step 4.

  Done on 2026-12-04, commit `0c1a073` of the compiler server. The unit tests pass (330 of
  330), and the three gates pass.

  **The design, by the assistant.**

  - The driver (`image_driver_update`) gives the selected items to the compile queue of
    Julia 16 at a time. When the new pairs are 1,000 functions or more, the provider takes
    them as a group. On `medium` a first build has 48 groups.
  - The provider is a table that takes its code in groups (`ApartTable`:
    `apart_table_start`, `apart_table_add!` for each group, `apart_table_finish!`). It takes
    or makes the part of each function of the group, and it answers the functions that a
    part serves now.
  - Then the typed code of each such function goes: its source in the list of the driver,
    and the typed code that Julia 1.14 keeps in the code instance of each function of an
    image build. Each group has a new interpreter, because an interpreter holds the typed
    code of each function that it inferred.
  - The items go to the queue in the order of the world from which their code holds, the
    oldest first. Most functions that a function calls then come before it, so one item
    brings few new functions. The order of the selection has no relation to the calls.
  - A new part calls another function by the name of its part. The part of a function that
    calls a function with no name yet is made at the end. On `medium` no function waits.
  - A function with a constant answer keeps its source (one statement): the writer makes it.

  **The first build of `medium`** (8 cores, 16 GiB), with an empty store:

  | Measure | Step 4 | Step 5 |
  |---|---|---|
  | Wall time of the build | 162 s | 144 s: the app folder 5 s, the loaded process 131 s (load 14 s, prepare 104 s, save 10 s), the link 5 s, the results 2 s. A run on a machine with more load took 186 s. |
  | Processor time of the job | 412 s | 397 s |
  | Peak of the job | 5,143 MiB, in the save step | 3,740 MiB, in the link step: the linker and the process of the command |
  | Largest process | 4,764 MiB, the loaded process | 3,189 MiB, the linker. The loaded process has 2,530 and 2,857 MiB in two runs. |
  | Collector time | 21 s | 13 s |

  **The check of the live data** (the build with a full collection at each mark): the loaded
  process holds 117 MiB after the load, and 514 MiB when the driver and the provider are
  done with all groups. Before this step it held 926 MiB when the driver was done and 1,068
  MiB after the emission of the parts. The largest value after a group is 738 MiB. So the
  typed code of the program is gone from the live data, but the live data does not stay
  near its value after the load: about 400 MiB more stay. What is known of them:

  - The data of the image grows by 86 MiB at most (218 MiB of image data against 132 MiB
    of the system image of Julia).
  - The records that the provider keeps for the table of the 46,159 parts have 27 MiB.
  - 5,711 code instances that are in no list of the driver keep their typed code (250,000
    statements). Inference made them for a call that the compiled code does not make
    directly, for example the constructor of an error in a branch that throws.
  - The rest is not measured. A measure of the size of each object did not end in one
    hour.

  **The check of the bytes, and two differences from its text.** The image does not have
  the bytes of the image of step 4, for two reasons that the design gives:

  - The order of the functions in the image follows the order of the work of the driver,
    which is new. With one source of the compiler server, the code section has 22,920,383
    bytes with the groups and 22,920,184 bytes with one group.
  - The code of two functions has 55 other bytes (two specializations of
    `Compiler.reprocess_instruction!`, each with the same size as before). They differ
    when only the order of the items changes also, so the cause is the order.

  So the check compares the object file of each function. One source of the compiler
  server ran in two ways, one group with each source kept, and the groups of this step. Of
  the 46,159 functions of `medium`, 46,157 have object files with the same bytes, and both
  manifests name the same parts. On `small`: 36,983 of 36,985. A compare of the builds of
  the commits of step 4 and step 5 does not show this, because the image holds the code of
  the compiler server, which changed.

  A later group finds no typed code of a function of an earlier group that can not be
  inlined. Julia reads such code in three places (a nested constant evaluation, the inline
  of a finalizer, a forced inline). This is the rule of stock Julia for a function of
  another package file. On the two test projects it changes the code of no function.
- [x] **6 (CS). A heap limit from the live data** (P5). Check: the peak of the job and the
  largest process on `medium`; the build time is not longer than the baseline of step 2.

  Measured on 2026-12-04, commit `937fdf5` of the compiler server: the measure, in
  `documentation/design/architecture.md`, and the new record of the memory measure. **The build has no
  heap limit: a change of P5, proposed by the assistant, and the decision D13 of the
  owner.** The measure fixes the factor, as
  P5 says, and no factor gives a gain.

  The limit as P5 says it was built and measured: the loaded process sets
  `jl_gc_set_max_memory` to a factor times its live data (at least 768 MiB) at the start of
  the prepare and after each group, and it calls `malloc_trim`. A first build of `medium`
  with the code of step 5 (8 cores, 16 GiB):

  | Limit | Largest size of the loaded process | Collector time of the build | Full collections of the loaded process | Wall time of the build |
  |---|---|---|---|---|
  | None (three runs) | 2,530, 2,786 and 2,857 MiB | 13 to 15 s | 11 to 12 | 144 s, 154 s; 186 s on a machine with more load |
  | 4 times the live data | 2,616 MiB | 26 s | 46 | 164 s |
  | 3 times | 2,406 MiB | 45 s | 66 | 217 s, on a machine with more load |
  | 2 times | 2,161 MiB | 84 s | 124 | 244 s, on a machine with more load |

  **The check.** The peak of the job is 3,559 to 3,766 MiB in each run, in the link step,
  and the largest process is the linker (3,189 to 3,203 MiB) in each run. So the limit
  changes neither measure of the check. Each build time is under the baseline of step 2
  (305 s).

  **The cause.** After step 5 the largest size of the loaded process comes from the work on
  one group. The typed code of a group lives until its group is done. So the limit frees
  memory only with a full collection inside a group, and each one marks all the live
  data. The collector gives few freed pages back to the system: a full collection after
  each group leaves the process at 2,443 MiB before the save. `malloc_trim` alone shows no
  gain (2,786 MiB).

  **What the numbers say for the next steps.** The linker is the largest process of a
  first build now, so step 9 (less memory in the link) is the next lever for M1. The next
  lever for the loaded process is the size of a group. The measure on projectured (step 7)
  shows if the size of the loaded process follows the size of the program or the size of a
  group; if it follows the program, the limit is the tool for it.

  The code of the limit is not lost: the branch `heap-limit-from-live-data` of the compiler
  server holds it as one commit on step 5 (`a4e6618`, factor 3; its unit tests pass, its
  gates did not run). It lands only with the word of the owner.

  **The steps 3 to 6 together, a first build of `medium`** (8 cores, 16 GiB, our Julia
  `1.14.0-beta2.34`):

  | Measure | Baseline (step 2) | Now (step 5) |
  |---|---|---|
  | Wall time of the build | 305 s | 144 s |
  | Processor time of the job | 581 s | 397 s |
  | Peak of the job | 9,722 MiB | 3,740 MiB |
  | Largest process | 4,955 MiB, the fork that writes the image | 3,189 MiB, the linker |
  | Largest Julia process | 4,955 MiB | 2,530 to 2,857 MiB |
  | Collector time | 61 s | 13 s |
- [x] **7 (CS, P). The measure on projectured.** A first build with the compiler server and
  one with the merged branch: time, peak of the job, largest process, and the memory by kind.
  The package of the binary comes from `bin/build_projectured --no-compile`.
  Done on 2026-12-05 as a measure: no source file of a repository changed. The owner started
  the step with the words "Yes, continue".

  **The result.** With the same content in the image, the first build of projectured with
  the compiler server takes 585 s against 1,548 s, and the memory of the job is 8.4 GiB
  against 24.2 GiB. So M1 holds on projectured. The measure found two faults of the compiler
  server, which it went around. The two are corrected after the measure (below).

  **The conditions.** The sources are `main` of projectured (`c101fa8ed`), at the neutral
  path of `julia-worktree`. Each build is one job of `bounded-run` with 8 cores and no
  network, one after the other, on a machine with a load of 1 to 3. Each build starts from a
  depot that holds the compiled files of the build tool only, and no compiled file of a
  package of the program. A sampler in the job reads each process and the control group two
  times a second. The merged build is `bin/build_projectured` with no option, on the Julia
  `merged-next` (`fe67982d06`, 1.13.4). The build with the compiler server is
  `CompilerServer.executable_build` (`937fdf5`) on our Julia `1.14.0-beta2.34`, with
  `-O3 -g1` and 8 image threads, on the package that `bin/build_projectured --no-compile`
  wrote, with a manifest of Julia 1.14.

  The words of the table: GiB = 2^30 bytes. The memory of the job is the anonymous memory
  of all processes of the job (`memory.stat anon` of its control group), which counts a
  shared page one time. The largest process is the largest resident size of one process
  (`VmHWM`). A function of the image is a code instance with machine code in a process that
  starts from the image.

  | Measure | Merged branch | Compiler server, the build as it is | Compiler server, the content of the merged image |
  |---|---|---|---|
  | Wall time of the command | 1,548 s | 502 s | 585 s |
  | Of it, the workload trace | 635 s | no trace | no trace: it takes the statements of the merged trace |
  | Processor time of the job | 2,313 s | 1,023 s | 1,156 s |
  | Memory of the job, largest | 24.2 GiB | 7.6 GiB | 8.4 GiB |
  | The job with its file cache (`memory.peak`; the caps were 32, 24 and 28 GiB) | 25.1 GiB | 12.2 GiB | 13.5 GiB |
  | Largest process | 23.9 GiB, the image process | 7.8 GiB, the loaded process in the save | 8.4 GiB, the loaded process in the save |
  | The linker of the image | 1.5 GiB | 7.4 GiB | 8.2 GiB |
  | Functions in the image | 93,951 | 79,939 | 89,615 |
  | Of them, functions of the projectured packages | 47,690 | 37,439 | 46,234 |
  | Image file | 1,323 MiB | 857 MiB | 917 MiB |

  - **The build as it is** has the default lowering of Julia 1.14 and no statements file.
    Its image holds less code than the merged image, for the causes below.
  - **The content of the merged image** is a build with three differences: the lowering of
    before (`JULIA_USE_FLISP_LOWERING=true`), the statements file of the merged trace
    (22,785 statements), and a workload file that gives each loaded package its name in the
    main module. 22,727 of the statements compile then. Its image holds 97 % of the
    functions of the projectured packages of the merged image.
  - The merged build without its workload trace takes 913 s. The trace is also the list of
    the roots of the later rebuilds of the merged way.

  **The time by step.**

  | Merged branch | Time | Compiler server, the content of the merged image | Time |
  |---|---|---|---|
  | The builder: resolve, write the package | 15 s | The app folder | 2 s |
  | Package files, 95 processes, some at the same time | 213 s | 26 package files of the packages that are not tracked, one at a time | 30 s |
  | The workload trace, one process | 635 s | | |
  | The image process: the load | 46 s | The loaded process: the load from the sources | 56 s |
  | The statements of the trace | 15 s | The statements of the trace | 13 s |
  | Inference | 384 s | Inference and machine code, in 108 groups | 400 s |
  | LLVM code, image data, partition | 75 s | | |
  | Optimization and object files, 8 threads | 125 s | The save of the image | 38 s |
  | Link, prelink, start check | 15 s | The link | 13 s |
  | | | The results of the image for later edits | 28 s |

  **The memory by kind, the compiler server.**

  - The loaded process holds 1.0 GiB resident after the load, 5.6 GiB when all groups are
    done, and 8.4 GiB at its largest, in the save. So the save adds about 2.5 GiB (2.3 to
    2.7 GiB in four builds). The image data of the result is 0.7 GiB.
  - A build in the collect mode of the memory log (a build of its own, 713 s, with the
    content of the build with no names below) gives the live data after a full collection:
    0.21 GiB after the load, and 2.52 GiB when the 103 groups are done. It grows with each
    group. The C allocator holds 0.70 GiB in use and 0.76 GiB free then.
  - **The answer to the open point of step 6:** the size of the loaded process follows the
    size of the program, not the size of a group. On `medium` the live data grew from
    0.11 to 0.50 GiB. The resident size before the save is about two times the live data.
    About 1.8 GiB of the live data is no image data. What it is, is not measured.
  - The linker (GNU ld) holds 7.4 to 8.2 GiB for 94,043 to 103,900 object files, for 11 to
    13 s. It runs alone.
  - The process of the results of the image holds 2.4 to 3.0 GiB. No package file process
    holds more than 0.6 GiB.

  **The memory by kind, the merged branch.** The image process holds 5.3 GiB when inference
  ends, 11.8 GiB after the LLVM code, 13.9 GiB with the image data, 20.9 GiB in the
  optimization and 23.9 GiB in the write of the object files. The trace process holds
  3.0 GiB. The processes of the package files hold 7.1 GiB together, and the largest one
  2.1 GiB.

  **What the numbers say for the next steps.** The number of D7 for the executable of the
  omnet IDE is 8 GiB, and projectured is at 8.4 GiB already. Its two largest processes are
  the loaded process in the save and the linker, and they do not run at the same time. The
  omnet IDE is a larger program. So the measure of step 8 will probably ask for the steps 9
  and 10, and for less live data in the loaded process.

  **Two faults of the compiler server (found by the measure; corrected after it, see the
  next paragraph).**

  - **A tracked package that the project of the application does not name.** The load of
    the sources stops with "no package AgentClientProtocol in the environment". Three places
    look a tracked package up by its name alone (`rc_load_tracked` in `src/loader.jl`,
    `changes_program_modules` in `src/changes.jl`, `chain_modules` in `src/check.jl`), and
    a name finds only a direct dependency of the project. projectured has four such path
    packages: `AgentClientProtocol`, `ClaudeCodeACP`, `ModelContextProtocol` and
    `ProjecturedPrecompile`. The measure named them as direct dependencies in a copy of the
    package of the binary.
  - **A statement that names another package than the application.** The command evaluates
    each statement of a statements file in the main module, where only the package of the
    application has a name, and it hides each failure (`executable_cover` in
    `src/executable.jl`). So only 705 of the 22,785 statements of the merged trace compiled.
    PackageCompiler evaluates a statement in a module that has the name of each loaded
    package. A build with the lowering of before and the statements file, but with no
    names, shows the fault: 572 s, 7.8 GiB for the job, and 83,467 functions in the image,
    40,774 of them of the projectured packages.

  **The two faults are corrected (2026-12-05).** The owner started the work with the words
  "Yes, continue", the answer to the question "Do I correct the two faults next?". Two
  commits on the branch `julia-release-1-14` of the compiler server:

  - `84b8c31`: the project file of a tracked package names its identity (`rc_tracked_id` in
    `src/loader.jl`). `rc_tracked_packages` answers the identities, so `rc_load_tracked`
    and `changes_program_modules` look no package up by its name. `chain_modules` finds a
    package among the loaded ones. The design by the assistant.
  - `dac1a62`: `executable_cover` evaluates a statement in a module that has the name of
    each loaded package (`executable_statements_module`), as PackageCompiler does. A
    statement that compiles no code stops no build: the process writes the count of the
    statements and the count of those into its log (a line `ES`), and the command reports
    the second count when it is not zero. The design by the assistant.

  The checks, each a job of `bounded-run` on Julia `1.14.0-beta2.34` (`4a2d85356f`):

  | check | result |
  |---|---|
  | unit tests with the source of before and the new test of the first fault | 331 pass, 1 fail, 1 error ("no package IndirectLow in the environment") |
  | unit tests (`test/runtests.jl`) with the two corrections | 345 of 345 (13 new) |
  | gates `project_run`, `changes`, `executable` | each passes (3m12s, 7m41s, 8m11s on 8 cores) |
  | first build of projectured (8 cores), the project file as `bin/build_projectured --no-compile` writes it | done in 497 s; the executable starts. Before, the build stopped after 30 s |
  | a build of projectured with no edit, then one after a small edit of the application package | "nothing changed", 1.8 s; "a file of changes", 6.0 s |
  | 563 statements of functions of 36 projectured packages, in a process that starts from that image | 4 compile in the main module (the way of before); 563 compile with `executable_cover` |

  Not changed: the check of a chain (`chain_output`) does a `using` of each package of
  its digest in the main module, so a check names only packages that the project names.
  No build uses it. The logs of the checks are in
  `/var/tmp/ide-build-memory/projectured-2026-12-05/check-of-the-corrections`.

  **Landed and pushed on 2026-12-05** by the words of the owner "yes, land and push", the
  answer to the report of the corrections: `main` of the compiler server is `dac1a62` (a
  fast-forward of three commits), and `main` of projectured-julia is `36c093ffc` (the
  three plan commits of step 7, and one commit of another session that the owner named in
  the same answer).

  **Other facts.**

  - **The recorded lists and the lowering.** A recorded call names a closure by its number,
    and the default lowering of Julia 1.14 gives other numbers. On our Julia 1.14, 7,494 of
    35,659 recorded calls of 19 packages do not resolve (21.0 %). With the lowering of
    before, 4,262 of 30,973 calls of 12 packages do not resolve (13.8 %). On the merged
    branch it is 4,159 of 30,459 calls of 11 packages (13.7 %). So the lists of `main` are
    old by about 14 %, and the new lowering loses 7 % more. The program prints one warning
    for each such package at each start. A build on our Julia needs lists that are recorded
    on our Julia (steps 13 and 15).
  - **The merged build with no network** stops after 877 s, at its bundle step: it takes
    two lazy artifacts of `Libiconv_jll` that the depot of the owner does not hold. The
    measure installed them with network before the build, as the measure of 2026-12-03 did.
  - **What only one command does.** The merged build bundles the lazy artifacts, the fonts
    and the assets, links the image into the program with a prelink, and starts the program
    one time. The command of the compiler server computes the results of the image for
    later edits. Step 13 gives the builder the same end steps on each way.
  - The executable of each build of the compiler server starts and prints its build
    information.
  - The reports, the samples and the scripts of the measure are in
    `/var/tmp/ide-build-memory/projectured-2026-12-05`.
  - The design document of the compiler server has the measure, the two faults and their
    corrections (`documentation/design/architecture.md`, section 11.3; the commits `7c56c14`, `84b8c31`
    and `dac1a62`).
- [x] **8 (CS, O). The first build of the omnet IDE with the compiler server**, in the same
  way, against M1 and M2. The result says if the steps 9 and 10 run.
  Done on 2026-12-05, in two runs. The owner started the step with the words "then
  continue", after "yes, land and push". The first run found a third fault: the image did
  not load. The owner approved its correction in our Julia (D14). The second run is on the
  corrected Julia, and the numbers below are its numbers.

  **The result.** The omnet IDE builds with the compiler server, and its executable starts.
  With the same content in the image, the first build takes 921 s against 2,005 s, so M1
  holds on the omnet IDE. The memory of the job is 9.6 GiB against 30.1 GiB, so the number
  of D7 for the executable (8 GiB) does not hold. By P6, step 9 runs, and step 10 waits for
  the decision of the owner.

  **The conditions.** As in step 7. The sources are `main` of omnet-julia (`5878ae4fc`) and
  `main` of projectured (`36c093ffc`), at the neutral paths of `julia-worktree`. Each build
  is one job of `bounded-run` with 8 cores and no network, one after the other. The merged
  build is `bin/build_omnet_ide` with no option, on the Julia `merged-next` (`fe67982d06`,
  1.13.4), in the first run. The build with the compiler server is
  `CompilerServer.executable_build` (`dac1a62`) on our Julia `1.14.0-beta2.35`
  (`054687f6c2`), with `-O3 -g1` and 8 image threads, on the package that
  `bin/build_omnet_ide --no-compile` wrote, with a manifest of Julia 1.14. That manifest
  has 161 packages; 48 of them are path packages, and the project does not name 9 of the
  tracked ones. Each build of the compiler server starts from a depot that holds the
  compiled files of the build tool only. The words of the table are those of step 7.

  | Measure | Merged branch | Compiler server, the build as it is | Compiler server, the content of the merged image |
  |---|---|---|---|
  | Wall time of the command | 2,005 s | 710 s | 921 s |
  | Of it, the workload trace | 787 s | no trace | no trace: it takes the statements of the merged trace |
  | Processor time of the job | 3,010 s | 1,350 s | 1,698 s |
  | Memory of the job, largest | 30.1 GiB | 8.8 GiB | 9.6 GiB |
  | The job with its file cache (`memory.peak`; the caps were 34, 24 and 24 GiB) | 32.1 GiB | 12.4 GiB | 14.7 GiB |
  | Largest process | 29.8 GiB, the image process | 9.3 GiB, the loaded process in the save | 10.1 GiB, the linker |
  | The loaded process, largest, in the save | | 9.3 GiB | 9.5 GiB |
  | The linker of the image | 2.5 GiB | 9.1 GiB | 10.1 GiB |
  | The process of the results of the image | | 3.3 GiB | 2.8 GiB |
  | Largest process that writes a package file | 2.2 GiB (`OmnetIde`) | 0.6 GiB (`DataFrames`) | 0.7 GiB (`DataFrames`) |
  | Functions in the image | 117,209 | 96,743 | 108,833 |
  | Of them, functions of the projectured packages | 55,647 | 43,445 | 54,209 |
  | Of them, functions of the omnet packages | 3,003 | 2,773 | 2,913 |
  | Image file | 1,711 MiB | 1,054 MiB | 1,131 MiB |

  - **The build as it is** has the default lowering of Julia 1.14 and no statements file.
  - **The content of the merged image** is a build with the lowering of before
    (`JULIA_USE_FLISP_LOWERING=true`) and the statements file of the merged trace (28,344
    statements; 72 of them compile no code). It needs no workload file for the names, after
    the correction `dac1a62`. Its image holds 97 % of the functions of the projectured and
    of the omnet packages of the merged image.
  - **The two runs.** The first run, on the Julia of before (`4a2d85356f`): 632 s and
    8.8 GiB for the build as it is, 697 s and 9.6 GiB with the content of the merged image.
    Those two times have no step "results of the image", because the image did not load,
    and the second one has no package files, because the build started from the depot of
    the first one (an error of the assistant). The second run has each step.
  - **The builds of the second run had a loaded machine.** A job of another session (a run
    of all the test parts of projectured, 10 cores) started at 12:14. It ran beside the
    last 6 of the 12 minutes of the build as it is, and beside the whole build with the
    content of the merged image. The inference and machine code step of that build takes
    629 s, and 526 s in the first run, where no other job ran. That of the build as it is
    takes 492 s and 471 s. The merged build ran with no other job. So the times of the
    compiler server in the table are too long by up to 20 %, and M1 holds with them.

  **The time by step.** The second number in a cell is that of the build as it is.

  | Merged branch | Time | Compiler server, the content of the merged image | Time |
  |---|---|---|---|
  | The builder: resolve, write the package | 16 s | The app folder | 3 s; 5 s |
  | Package files, 114 processes, some at the same time | 303 s | 59 package files of the packages that are not tracked, one at a time | 66 s; 62 s |
  | The workload trace, one process | 787 s | | |
  | The compile check of the application package | 20 s | | |
  | The image process: the load | 73 s | The loaded process: the load from the sources | 80 s; 34 s |
  | The statements of the trace | 20 s | The statements of the trace | 18 s; none |
  | Inference | 505 s | Inference and machine code, in 139 groups; in 128 groups | 629 s; 492 s |
  | LLVM code, image data, partition | 93 s | | |
  | Optimization and object files, 8 threads | 157 s | The save of the image | 64 s; 60 s |
  | Link, prelink, start check | 21 s | The link | 17 s; 14 s |
  | | | The results of the image for later edits | 33 s; 32 s |

  **The memory by kind, the compiler server.**

  - The loaded process holds 1.1 to 1.4 GiB resident after the load, 6.1 to 6.2 GiB when
    all groups are done, and 9.3 to 9.5 GiB at its largest, in the save. So the save adds
    3.1 to 3.2 GiB. The collector counts 3.8 to 4.0 GiB of live data before the save (its
    count at the mark, with no collection before it).
  - The linker (GNU ld) holds 9.1 to 10.1 GiB for 14 to 16 s, for 117,709 and 130,042
    object files of the store. The linker runs alone, beside 0.5 GiB of the command.
  - The memory of the job passes 8 GiB two times: in the save (8.84 and 9.03 GiB) and in
    the link (8.55 and 9.55 GiB). So the number of D7 needs less memory in each of the two.
  - The process of the results of the image holds 2.8 to 3.3 GiB.
  - No process that writes a package file holds more than 0.7 GiB.

  **The memory by kind, the merged branch.** The image process holds 6.6 GiB when inference
  ends, 14.9 GiB after the LLVM code, 17.5 GiB with the image data, 26.7 GiB in the
  optimization and 29.7 GiB in the write of the object files. The trace process holds
  4.2 GiB. The processes of the package files hold 7.2 GiB together, and the largest one
  2.2 GiB.

  **The reading of M2.**

  - **The executable, 8 GiB: does not hold.** The job needs 8.8 GiB as it is and 9.6 GiB
    with the content of the merged image. By P6 this asks for step 9 (the link) and for
    step 10 (the save, a change of Julia: the decision of the owner). If the save added
    nothing, the loaded process would hold 6.1 to 6.2 GiB.
  - **Each package binary, 3 GiB: an open point for the owner.** The number came from the
    measure of 2026-12-03 of the first start of `bin/omnet_ide`, which writes a package
    image with machine code for each package (the largest writer: `ProjecturedPlatform`,
    7.3 GiB). The build with the compiler server writes no such file for a tracked package:
    their code is in the image. Step 8 measured the package files that the build writes
    (the largest writer 0.7 GiB). What the product writes at its first start is a matter of
    the steps 13 and 16.
  - **After D15** the limit for the executable is 10 GiB, and it holds: 8.8 and 9.6 GiB.

  **The third fault: the image did not load (found by the first run, corrected in our
  Julia).** Each of the two images of the first run stopped at its load with
  `undefined symbol: japart_14cb9613835dc6ec.2`.

  - The part `japart_14cb9613835dc6ec` is
    `Base._throw_boundserror_indices(::Vector{Type}, ::Int64)`. The provider gives the
    three code instances of this method instance one name, by design (`apart_table_add!`
    in `src/provider.jl`). In the table of the image, 4,493 of the 110,391 function names
    of parts stand for more than one code instance.
  - The image writer of our Julia gave each call target of a module the name of its part
    (`aot_link_output` in `src/aotcompile.cpp`: `target.decl->setName(...)`). When the
    module held that name already, LLVM added a number to the new name. Here the code of
    the writer (two functions of `Dates`) called two code instances of the one part. So an
    object file of the writer named `japart_14cb9613835dc6ec.2`, and no object file
    defined that name.
  - The evidence, from the archive of the first run: the object `text#1.o` has the name as
    an undefined one; `metadata.o` has the right name with three entries. In the store of
    each build (117,709 and 130,043 object files) no object file has the name with the
    number, and 20 and 18 object files have the name of the part. Each of the two images
    has this one undefined name of a part and no other. With a preload library that
    defines the one name, each image loads and the executable starts.
  - The measure of step 7 did not meet the fault: no code of the writer of projectured
    called two code instances of one part name.
  - **The correction (D14):** commit 35 of the series, `054687f6c2`, 10 lines in
    `src/aotcompile.cpp` and a test of 64 lines in `test/compile_apart.jl`. A module has
    one declaration for the name of a part: the call to a second code instance goes to the
    declaration that the module holds for the name. The design by the assistant. The same
    code links the calls of a part, so a new part calls no name with a number for this
    cause.

  The checks of the correction, each a job of `bounded-run` (2026-12-05):

  | check | result |
  |---|---|
  | the new test on the Julia of before (`4a2d85356f`) | fails: the part of two callers calls `inner` and `inner.1`, and the install stops with "Symbols not found: [ inner.1 ]" |
  | the test files `compile_apart` and `use_record` of the Julia tree, on commit 35 | 38 of 38 |
  | unit tests of the compiler server (`test/runtests.jl`) | 345 of 345 |
  | gates `project_run`, `changes`, `executable` | each passes (3m22s, 7m44s, 9m23s on 8 cores) |
  | the two builds of the omnet IDE | no image has an undefined name of a part; `bin/omnet_ide --build-info` of each build prints the build information and ends with exit code 0, with no preload library |

  **Other facts.**

  - **The recorded lists.** At its start, the program warns for each package whose recorded
    calls do not all resolve: 10 packages in the merged program, 12 with the content of the
    merged image, and 20 in the build as it is. For `ProjecturedPlatform`, 1,739, 1,755 and
    3,210 of 15,397 calls do not resolve. The cause is that of step 7.
  - The merged build needs two lazy artifacts of `Libiconv_jll` in its depot, as in step 7.
    The measure installed them with network before the build.
  - **Not checked:** the source of the compiler server names an open fault of the same
    kind, a part of a package writer that calls a name with a number
    (`apart_for_image!` in `src/apart.jl`). If commit 35 closes it is not checked, and that
    source is not changed.
  - The reports, the samples, the scripts and the evidence of the third fault are in
    `/var/tmp/ide-build-memory/omnet-ide-2026-12-05`; its folder `second-run` has the
    second run, the logs of the checks and the patch of commit 35.
  - The design document of the compiler server has the measure and the third fault
    (`documentation/design/architecture.md`, section 11.3), and the list of the Julia changes has commit 35
    as row 28 (`documentation/design/julia-changes.md`).
- [x] **9 (CS). Less memory in the link**, only by P6: another linker, or fewer and larger
  object files. Check: step 8 again.
  - **Done (2026-12-05), landed and pushed by the word of the owner ("land and push all":
    the compiler server `8fcbfb3` and `843e8ba`, projectured-julia `44f766758`).** The link
    step needs about 1 GiB in place of 9.6 GiB, and 1.8 s in place of
    17 s. **The largest memory of the job does not go down**, because the save needs as
    much as the link did: 9.35 and 9.50 GiB. M2 (10 GiB, D15) holds for the two builds.
  - **The measure:** the link of one kept archive of the image of the omnet IDE (129,868
    object files, 2.0 GB; the build with the content of the merged image, our Julia
    `054687f6c2`):

    | | Time of the link | Memory of the linker, with no mapped file | Resident size of the linker | Image file |
    |---|---|---|---|---|
    | GNU ld 2.46 through PackageCompiler, in the build, 8 cores | 17 s | 9.25 GiB | 10.13 GiB | 1,131 MiB |
    | the lld that Julia ships (LLD 23.1.4), 8 threads | 2.1 s | 0.99 GiB | 2.99 GiB | 1,094 MiB |
    | the same with 1 thread | 2.9 s | 0.97 GiB | 3.89 GiB | 1,094 MiB |

    - The job of the lld link needs 1.16 GiB (`memory.stat anon`).
    - The executable starts in the same time with each image: the median of 10 starts of
      `bin/omnet_ide --build-info`, in turns on one core, is 435 ms and 434 ms.
    - Each image holds 108,833 functions, and no image has an undefined name of a part.
    - Not measured: the lld of the system through the compiler of the system, and GNU ld
      alone, out of a build.
  - **The design (by the assistant):** `executable_link_image` in `src/executable.jl` links
    the archive with the command of Julia for a system image
    (`Base.Linking.link_image_cmd(archive, linked; is_sysimage = true)`), as the build of
    Julia links its own image. The first image and each next image use it, and the gate
    `changes` also. The app folder still comes from PackageCompiler.
  - **A second gain:** the command of Julia has `-z defs`. A small check proves that the
    link stops with "undefined symbol" when an object names a function that no object
    defines. So the third fault of step 8 stops the build, not the start of the program.
  - **Checks that passed with the change:** the unit tests (345 of 345) and the gates
    `project_run`, `changes` and `executable`. The gate `fork_image` still links through
    PackageCompiler and did not run.
  - **The check, step 8 again** (2026-12-05, 16:54 to 17:20): two first builds of the omnet
    IDE with the new link, each one job of `bounded-run` with 8 cores, a cap of 16 GiB and
    no network, from a depot with no compiled file of a package of the program. The sources
    are those of step 8 (omnet-julia `5878ae4fc`, projectured-julia `36c093ffc`, our Julia
    `054687f6c2`). A land run of another session (`template-rules-land`, all the test parts
    of projectured) started at 16:56 and ran beside the two builds, so the times are too
    long. The first try of the check waited for memory, and the owner stopped it ("I don't
    have that much time, stop them now"); this is the second try ("I'm back, you can
    continue").

    | Measure | The build as it is | The content of the merged image |
    |---|---|---|
    | Wall time of the command | 673 s | 798 s |
    | Time of the link step | 1.8 s | 1.8 s |
    | Memory of the linker, with no mapped file | 0.86 GiB | 0.99 GiB |
    | Memory of the job before the save, largest (`memory.stat anon`) | 6.59 GiB | 6.97 GiB |
    | Memory of the job in the save, largest | 9.35 GiB | 9.50 GiB |
    | Memory of the job after the link, largest | 3.54 GiB | 2.97 GiB |
    | Largest process (`VmHWM`), the loaded process | 9.38 GiB | 9.95 GiB |
    | Functions in the image | 96,744 | 108,834 |
    | Image file | 1,021 MiB | 1,094 MiB |

    - Each executable starts as built (`bin/omnet_ide --build-info`, 5 starts, exit code 0
      each), no image has an undefined name of a part, and the log of each link is empty.
    - In step 8, the same builds took 710 s and 921 s, and the job needed 8.84 and 9.55 GiB.
      The build of today with GNU ld and the content of the merged image took 943 s: 9.66
      GiB in the save, 9.56 GiB in the link.
    - **The save decides M2 now, and it changes from run to run:** for the content of the
      merged image, three builds gave 9.03, 9.50 and 9.66 GiB in the save. So the room to
      the 10 GiB of D15 is 0.3 to 1.0 GiB. This plan does not lower the memory of the save
      (D15).
  - The data: `/var/tmp/ide-build-memory/omnet-ide-link-2026-12-05` (`after`, `after-full`).
- ~~**10 (J). Image data direct to a file**, only by P6 and with the decision of the owner.
  Check: step 8 again.~~ No step of this plan (D15). The reasons that the assistant gave:
  no machine size builds the IDE at 8 GiB and not at 9.6 GiB; the step is a new change of
  Julia (D3), in the code that writes the image; the other open conditions of the switch
  are worth more. A later plan can take it. Facts for that plan, from the samples of step 8
  (the build with the content of the merged image): the loaded process holds 6.2 GiB
  resident at the start of the save, stays near that size for 24 s, grows to 8.4 GiB in the
  next 10 s, is between 7.3 and 8.7 GiB for 20 s, and holds 7.6 GiB when it writes the
  archive. The collector counts 3.8 to 4.0 GiB of live data before the save and 2.1 to
  2.2 GiB after it.

### The edit gap

- [x] **11 (CS). An exported name that comes gives a file of changes:** the check of the
  written pages, as section 11.6 of the design document has it. Check: a new gate case on the
  test project, with the bytes of a whole build; the time of the edit on projectured (M4).
  - **Done 2026-12-05, landed and pushed on the same day by the word of the owner ("land and
    push all"):** the commits `6953b8b` (the code and the unit tests), `771134c` (the test
    project and the gate cases) and `99670b9` (the design document) of the compiler server,
    and the plan record `66043778a` of projectured-julia. The edit on projectured gives a
    file of changes in 25.1 s. Before, it gave the whole image in 149.0 s.
  - **Started 2026-12-05** by the word of the owner ("yes, continue with step 11"), on the
    branch `julia-release-1-14` of the compiler server. No change of Julia is planned.
  - **The parts of the work (by the assistant, from section 11.6 of the design document):**
    1. A new source file `src/pages.jl` with the prefix `pages_`: the address range of the
       image of the process, the owner map, the copy of before, the read of the soft-dirty
       bits, the compare of the words, and the class of each word.
    2. The owner map has four bits for each word of the image, and not the two bits of the
       design text, because it has more than four classes: no owner, accepted, the header of
       an object of the map (only the bits of the collector can differ), the counter of the
       generated names of a module of the program (only its 32 bits), and the word of a
       method with the marks of the scan of its source (only that byte). The results process
       writes it into the base folder, before its other work (`changes_results`).
    3. The check runs in the apply around the evaluations of the queue (`rc_apply_tracked`),
       only in the process of the changes (`changes_build` arms it). It starts before the
       first change of the queue with the id X, D2 or E1, and only when each change of the
       queue is one that a file carries or has one of these ids. So a change that joins the
       queue while the apply evaluates is also in the check.
    4. `changes_build` goes on to the file of changes when the check accepts each word. Else
       it answers the whole image, and the reason names the first word and its owner.
    5. The file of changes carries the counter of the generated names of each module of the
       program whose counter moved, and the install moves the counter forward.
    6. The generated test project gets a loop of the form of projectured in its application
       module, which exports again each name that the low package exports. The edit "an
       export of a function of the first build" of the changes gate is the new gate case.
    7. Unit tests of the check, the gates, and then the measure of the edit on projectured.
  - **What is built (2026-12-05).** The seven parts are built, not landed. The design
    document has the record: section 11.6, "The check as it is built". Where the code is
    more than the parts above:
    - *Seven classes, not five.* Two more: "state of this package" (the globals of the
      compiler server, and the registry of the log ids of Julia), and "mark byte" (only the
      second byte of a word: the mark of a module for an export after its load, and the
      count of the entries of a type name in the type map). The "counter" class also holds
      the most arguments of a method for a type name.
    - *Two looks more, in each build, with or with no check* (`changes_select`). A new or a
      deleted method of a module that is not of the program gives the whole image. A used
      module of a module of the program with other flags (`Base.Experimental.@reexport`)
      gives the whole image.
    - *The wait and the collection.* Before the copy of before, the process waits for each
      task (`jl_task_wait_empty`), flushes its output and runs a full collection. After the
      evaluations it waits, runs a full and a quick collection, and waits again, as Julia
      does before it writes an image.
    - *A map file that is not whole* starts no check.
  - **Faults that the work found, each corrected and with a test:**
    1. *The first measure on projectured.* The edit gave the whole image in 149.0 s. The
       check did not accept 4 words. They are in a table of the type map that is the value
       of another table (the runtime splits a table of type names by the type again). The
       walk of the owner map now enters each table.
    2. *A review of the change by a subagent,* each point checked in the source by the
       assistant. A method of another module was in no file, and the check accepted its
       words in the method table: now a look. A task, a timer or a finalizer of a statement
       wrote after the check: now the wait and the collections. The word of the mark of a
       module also holds the limit of the inference, and each word of a type name was
       accepted: now the class "mark byte" and a class for each field of a type name. The
       flags of a used module were accepted: now no class, and a look.
    3. *The gate.* Julia starts a task in each process that waits for its first run (the
       listener for a profile). The wait at the end of the check gave it its first run, and
       it stored into the table of the open handles of Julia, an object of the image. Three
       gate cases gave the whole image. The process now waits before the copy too.
  - **The checks (2026-12-05, our Julia `1.14.0-beta2.35`, the final code).** The unit tests:
    432 of 432. The gate `changes`: 21 cases pass. Its new case "an export of a function of
    the first build" gives a file of changes with the bytes of a whole build: 170 pages
    written, 268 words differ, each accepted, 64.0 ms from the start of the check to its
    end. Its second new case "an export of a function of the middle package of the first
    build" gives the whole image, with the reason at the global `GenApp.KEPT_NAMES`: its
    loop also stores each name in a list. The gates `project_run` and `executable` pass, and
    `bench/check_edits.jl` passes for the two new edits. The owner map of the small test
    project has 9,575,307 words with a class, and the results process writes it in 0.54 s.
  - **The measure on projectured (2026-12-05, the final code, our Julia `1.14.0-beta2.35`).**
    Each build runs in a job of 8 cores with a limit of 16 GiB, from the plan worktree, with
    the project file as `bin/build_projectured --no-compile` writes it.

    | build | way | wall time | largest memory of the job | jobs of other sessions beside it |
    |---|---|---|---|---|
    | first build | first | 474.2 s | 12.0 GiB | none at its start; two started while it ran |
    | no edit | nothing | 1.8 s | 852 MiB | `template-rules-frame`, `template-rules-omnet` |
    | one more name (`_format_kinds`) in the `export` line of `source/kernel/agent/AgentModule.jl` | a file of changes | 25.1 s | 3.4 GiB | the same two |

    - *The owner map:* 39,282,595 words with a class, written in 1.04 s by the results
      process. The file has 44,144,208 bytes, for an image file of 872,509,560 bytes.
    - *The check:* 330 pages written, 367 words differ (277 accepted, 84 header, 1 counter,
      3 state of this package, 2 mark byte), 0 not accepted. It takes 395.1 ms from its start
      to its end, with the evaluations. Of them, 117.4 ms are the wait and the collection
      before the copy, and 123.3 ms are the wait and the collections after the evaluations.
    - *Where the 25.1 s go:* the process of the changes takes 24.5 s, and the apply 23.1 s of
      them. The trial of the apply takes 20.5 s: the edit touches 21,995 names, and the trial
      compares 2,564 of 2,701 candidates. The rest of the process (the select, the compile
      and the write of the file) takes 1.4 s, and the link under 0.1 s.
    - *The result:* the executable starts 5 of 5 times (`projectured --build-info`, exit
      code 0, 0.31 s each). The image with the file has the new export in `AgentModule`, in
      `KernelModule` and in `ProjecturedKernel`, so the file carries what the two loops did.
    - *The first measure of the day, with the walk that did not enter each table:* first
      build 497.3 s and 11.8 GiB, and the edit gave the whole image in 149.0 s (fault 1
      above). A land run of another session (10 cores) ran beside that build of the edit.
  - **M4 for a name that comes.** The first part holds: a file of changes. The second part
    ("not longer than the merged branch") is not compared. The plan has no measured time of
    the merged branch for this edit (section 4.2 says "seconds"), and step 11 measured only
    the compiler server. The trial decides the time, and the check does not: 20.5 s of the
    25.1 s.
  - **Decisions of the assistant (proposed):**
    - The two looks give the whole image also for an edit that a file carried before by
      its id. The file did not hold these changes, so the image of such a build was wrong.
    - The functions that write the owner map get no `precompile` in the image of the
      compiler server. The results process writes the map one time for each image (0.38 to
      0.55 s on the small test project, 0.86 s on projectured).
  - **Not built, and not examined:**
    - A statement that runs again because it names a changed constant has the id of that
      change. The check starts by the id, so it does not start for such a statement. The
      code of before step 11 has this rule.
    - A deleted method of an image of another module has a look and no test.
    - The review said that a file carried `@eval Base f(::T) = 1` as A1 and
      `@reexport using` as C3 before step 11. The assistant did not check these two claims.
    - A side finding in our Julia, with no change: a compiled store into the field
      `max_methods` of a type name has no effect, and a store at the top level works.
- [x] **12 (CS). An exported name that leaves gives a file of changes,** as the same section
  has it. Check: as step 11.
  - **Done 2026-12-06, landed and pushed on the same day by the word of the owner ("land and
    push all"):** the commits `dfd17f2` (the replay of the shown names and its unit tests),
    `5b5ae12` (the four cases that the gate and the measure found), `90f06c5` (the test
    project and the gate cases) and `cf13cb0` (the design document) of the compiler server,
    and the plan record `7abcb9c86` of projectured-julia. Julia has no change. Before the
    land, the commits were rebased on the document commits of another session: the
    requirements of the compiler server (17 commits) and D16 of this plan. The code, the
    tests and the design document of `cf13cb0` are those of the commit that the checks ran
    on.
  - **Started 2026-12-05** by the word of the owner ("yes, continue with step 12").
  - **Three probes on projectured, before the code** (a process from a first image, our
    Julia `1.14.0-beta2.35`; the first build has one more name, `_format_kinds`, in the
    `export` line of `AgentModule`, so the edit of the measure takes it out). The text of
    the probes says "mark" for the export or the public state of a name; the code says "a
    module shows a name".
    1. *The cost.* `KernelModule` has 768 export marks. A take back of each one takes 0.75 to
       0.79 s, and its loop then takes 0.73 to 0.75 s (0.011 s with each mark there). For
       `ProjecturedKernel` (767 marks) the two take 0.003 s and 0.009 to 0.029 s. So the
       design is practical. Julia gives each module an export mark for its own name: no
       statement gives it, and the take back leaves it out.
    2. *Who gives the marks.* projectured has 72 statements that the replay knows (an
       expression with an `eval`), each with a key, in 42 modules. In 33 modules the
       statements give each mark that no export line gives (`ProjecturedPlatform`: 4,761
       marks). In 6 modules no statement gives the marks, 1,099 in all: the expansion of
       `@document` gives them, and the statements of these modules give none. 3 modules
       have no such mark. The evaluation of the 72 statements, each after a take back of the
       marks of its module, takes 7.2 s in all.
    3. *The design as section 11.6 had it does not find the name.* The loop of
       `KernelModule` lists each module whose parent is `ProjecturedKernel`. A root module
       is its own parent, so the loop also exports the names of `ProjecturedKernel`. The
       loop of `ProjecturedKernel` exports the names of `KernelModule`. So each of the two
       modules gives the other one the name that left:

       ```julia
       # the name leaves the export line of AgentModule; then, by hand:
       # take back the marks of KernelModule alone, run its loop:
       #     KernelModule exports the name again (it comes from ProjecturedKernel)
       # take back the marks of the two modules, run the two loops in the load order:
       #     KernelModule: 766 marks, ProjecturedKernel: 765 marks, the name is in no one
       ```
  - **Decision of the assistant (proposed): the replay of the shown names.** It keeps the
    way that the owner chose on 2026-12-01 (take the given exports back, run the statement
    again, compare the names), and it changes the points 1 to 5 of the first design. The
    design document of the compiler server has it in full (section 11.6, "A name that
    leaves: the design as built"). In short:
    - *The words.* A module *shows* a name when it exports it or makes it public. A
      *statement name* is a shown name that no export line gives and that comes back when
      each such name is hidden in each module of the program, and each statement runs again
      in the load order. Each other such name is a *kept name*: the expansion of a macro
      showed it, or code that the replay does not know. The first word was "mark"; the code
      has a type `RcMark` for another thing, so the word changed.
    - *The record, one time for each image.* The results process finds the statement
      names with one replay, and it runs a second replay with the statement names alone
      hidden: the program must show the same names. Else the record is open, and the
      refusal of before stays.
    - *The trial of an edit that takes a name out of an export line.* A first replay, in a
      copy of the copy, hides the names of the lines that leave and the statement names of
      the same name. A name that does not come back is a removal of the edit, in the trial
      and in the apply. A second replay at the end hides each statement name: the program
      must show the same names, else the edit is refused.
    - *The file of changes* carries the removals with no new item.
    - A name of a `public` line that leaves loses its public state too.
  - **What the gate and the measure found, and what the code does now:**
    1. *A statement that shows other names when it runs again.* The first form of the two
       loops of the small test project had a loop that lists the names of its parent
       module, and the parent shows names by export lines that come after the loop. At the
       load the loop sees none of them. When a build evaluates the loop again in the loaded
       program, it sees them, and its module shows them. Now the record of the image
       compares the names that the program shows after each statement ran again with the
       names of the image: when they differ, the record is open and the trial has no
       replay. The loops of the test project have the form of projectured now: each one
       gives the names of the load when it runs again.
    2. *The same statement is a fault of step 11,* and it is not closed: for an edit where
       an exported name comes, the apply evaluates such a statement in the loaded program,
       and the program then shows more names than a load of the sources gives. The loops
       of projectured do not have this form.
    3. *The line table of a kept method.* A statement that runs again defines its methods
       again, and the method filter keeps the method of before for the same code. The
       filter stored the new line table in the kept method each time, and the check of the
       written pages has no class for that word. Now the filter stores a line table only
       when its content differs.
    4. *The table of the global roots of the runtime,* not closed. The compile of a
       top-level statement with a loop stores each literal value and each quote of the
       statement there. The table is in the image, and no symbol of the library names it,
       so the check has no class for its words. Each statement of a module that loses a
       shown name runs again in the apply. So a name that leaves a module with an `@eval`
       loop gives the whole image, and not a file of changes (the low package of the small
       test project: 18 words of the table). projectured has 11 such loops in 81 packages.
    5. *A kept name with the name of a name that leaves.* The replay does not know who
       gives a kept name, so it can not tell whether the name leaves there too. Now the
       trial has no replay for such an edit, and the refusal of before stays.
    6. *The memory of a copy that runs a replay.* A copy of a process runs with the
       collector off, and each hide of a shown name allocates about 0.23 MiB that is
       garbage at once. In the first build of projectured the copy of the results process
       grew to 12.0 GiB in the two replays of the record, and the job reached its limit of
       16 GiB. Now a replay turns the collector on in its copy, with the finalizers off in
       its task: the copy needs 3.2 GiB, and the job 11.3 GiB. A unit test of this change
       found a fault of its first form: the collector went on before the finalizers went
       off, and a collection between the two ran a finalizer.
  - **The checks (2026-12-06, our Julia `1.14.0-beta2.35`, the final code).** The unit
    tests: 470 of 470. `bench/check_edits.jl`: 46 of 46 edits. The gate `changes`: 25 cases pass; 21 give a file of changes, 1 gives nothing, and 3 give the whole image.
    Its two new cases take a name out of an export line of the first part package (the
    last name of a line, and a whole line): each gives a file of changes, the replay takes
    3 and 9 statement names out, and the names of each module are those of a session from
    the edited sources. The same two edits in the low package give the whole image (point
    4), with the right names. The gates `project_run` and `executable`: each one passes.
  - **The measure on projectured (2026-12-06, the final code, our Julia
    `1.14.0-beta2.35`).** Each build runs alone in a job of 8 cores with a limit of
    16 GiB, from the plan worktree, with the project file as
    `bin/build_projectured --no-compile` writes it. No other job of `bounded-run` ran.

    | build | way | wall time | largest memory of the job |
    |---|---|---|---|
    | first build, with `_format_kinds` in the `export` line of `source/kernel/agent/AgentModule.jl` | first | 471.3 s | 11.3 GiB |
    | no edit | nothing | 2.0 s | 852 MiB |
    | `_format_kinds` leaves the `export` line | a file of changes | 33.4 s | 3.8 GiB |

    - *The record of the image:* 72 statements, 20,138 shown names that no export line
      gives, 7,718 statement names. Its two replays take 13.1 s of the 43.4 s of the
      results process.
    - *The replays of the edit:* the first one hides 3 names, and 2 statement names leave
      (`KernelModule` and `ProjecturedKernel`): 1.06 s. The second one hides 7,716
      statement names, and the program shows the same names after it: 6.84 s.
    - *The check:* 326 pages written, 351 words differ, 0 not accepted, 363.9 ms from its
      start to its end.
    - *Where the 33.4 s go:* the process of the changes takes 32.4 s, and the apply 31.1 s
      of them. The trial takes 26.9 s with the two replays (2,632 of 2,701 candidates
      compared, 2 differ).
    - *The result:* the executable starts 5 of 5 times (`projectured --build-info`, exit
      code 0, 0.32 to 0.35 s). No module of the image with the file shows `_format_kinds`.
      Another name of the same line, `run_turn!`, is still shown by `AgentModule`,
      `KernelModule` and `ProjecturedKernel`.
  - **The memory, with the collector off in the copy and with the collector on** (point 6;
    the same builds, each alone):

    | | collector off | collector on |
    |---|---|---|
    | first build: the largest memory of the job | 16.0 GiB, the limit | 11.3 GiB |
    | first build: the largest resident memory of the copy of the results process | 12.0 GiB | 3.2 GiB |
    | first build: the two replays of the record | 11.0 s | 13.1 s |
    | build of the edit: the largest memory of the job | 7.6 GiB | 3.8 GiB |
    | build of the edit: the copy of the second replay, proportional set size | 5.63 GiB | 1.67 GiB |
    | build of the edit: wall time | 32.3 s | 33.4 s |

    The first build of step 11 needs 12.0 GiB for its job, and the build of its edit
    3.4 GiB. A limit stays: Julia keeps the state of the finalizers for each task. When a
    statement of a replay switches to another task and a collection ends there, a
    finalizer of the program can run in the copy.
  - **M4 for a name that leaves.** The first part holds: a file of changes. The second part
    ("not longer than the merged branch") is not compared, as for step 11. The build takes
    8.3 s more than the build of the edit of step 11 (25.1 s): the two replays take 7.9 s.
  - **Decisions of the assistant (proposed):**
    - The replay of the shown names, as above, in place of the points 1 to 5 of the first
      design.
    - An edit with no replay keeps the refusal of before. An open record, a kept name with
      the name of a name that leaves, and a process that can not fork give no replay.
    - The gate asks for a file of changes only for the two edits of the part package. For
      the two edits of the low package it checks the replay and the names, and it asks for
      no way (point 4).
    - A replay turns the collector on in its copy, in a process with no thread of the
      collector (point 6). The other copies run with the collector off, as before.
  - **Not built, and not examined:**
    - Point 2 above: a statement that shows other names when it runs again, in a build
      where a name comes. A way to close it, not decided: a build refuses a statement that
      differs when the record of the image says that the statements show other names when
      they run again.
    - Point 4 above: a class for the table of the global roots. Two ways, not decided: our
      Julia exports the two symbols of the table (a change of Julia), or the results
      process finds the table by one write into it (no change of Julia, more code).
    - The limit of point 6: a finalizer in another task of a copy that runs a replay.
    - The collector in the other copies. The copy of the trial needs 2.87 GiB, and the copy
      of the results process grows by about 2 GiB when it evaluates the candidates.
    - A name that leaves an export line is hidden in the module of the line, also when the
      expansion of a macro in that module shows the same name. The code of before step 12
      has this rule.
    - The method filter gives a kept method the place of its new definition, and it does
      not record the new place for the file of changes. Not examined: whether a file of
      changes then holds the old line of such a method.

### The builder, and the measures of the product

- [x] **13 (P). The builder builds with the compiler server** (P7 to P10, P12). Check: the
  tests of the builder (`test_builder`); `bin/build_projectured` on our Julia gives a program
  that runs; an edit and a second build give a file of changes; the table of the options of
  P8 is in this plan.
  - **Started 2026-12-06** by the word of the owner ("yes, continue with step 13"), on the
    branch `builds-with-the-compiler-server` of projectured-julia, and for two small changes
    on the branch `julia-release-1-14` of the compiler server. No change of Julia is planned.
  - **Facts that the read of the code found, before the code:**
    1. *One build environment can not serve the two ways.* CompilerServer.jl needs Julia
       1.14 and PackageCompiler 2.4.5 or later (its `[compat]`). The merged way needs Julia
       1.13.4 and the branch `reactive` of the fork of PackageCompiler, which is version
       2.4.1. Pkg resolves one project file for one Julia, so P12 as written ("the build
       environment gets CompilerServer.jl and the released PackageCompiler") can not hold
       while the merged way is in the builder (until step 19).
    2. *What marks our Julia.* The option `--deterministic-object-ids` is a field of
       `Base.JLOptions` on our Julia (`1.14.0-beta2.35`), and not on the merged Julia
       (1.13.4) and not on stock Julia 1.12.7. The merged Julia has `reactive_server`,
       `sysimage_prelink` and `strip_uncompiled`; our Julia has none of the three.
    3. *A program finds its file of changes beside the file of its image.* The image of a
       build of the compiler server holds CompilerServer.jl, and at a start its `__init__`
       reads the path of the image (`Base.JLOptions().image_file`) and loads the file of
       changes of the folder `<image>.changes`. The launcher of the builder is linked with
       the image into one program today, and that program has no image file. So with the
       compiler server the launcher must load `lib/julia/sys.so`.
    4. *The released PackageCompiler can not keep the object archive of an image*
       (`create_app` of 2.4.5 has no `sysimage_object_path` and no `keep_object_archive`).
       The plain build of the builder on Linux links its launcher with that archive. So a
       plain build on our Julia (a distribution, P10) needs the other form of the launcher
       too.
    5. *Two gaps of the one command of the compiler server* (`executable_build`): the
       preferences file of the application is no input of a build, so a changed preference
       keeps the value of before in the image; and the app folder gets no lazy artifact,
       where the builder asks `create_app` for them.
  - **Decisions of the assistant (proposed):**
    - *The way (P7).* `build_executable` gets a third way, the build with the compiler
      server. The default (`reactive = :auto`) takes it when the Julia that runs has the
      hooks (`has_compiler_server_julia`, fact 2), on Linux, for a build that compiles. A
      build that asks for what this way does not give takes the plain way by itself and
      says so: a fresh image (`--no-incremental`, a distribution), code for many processor
      families, an image with no metadata. `--no-reactive` asks for the plain way on each
      Julia.
    - *The call.* The builder loads CompilerServer.jl by its identity, as it loads
      PackageCompiler, and calls `executable_build` with the package of the binary, the
      output, the `-O` and `-g` levels, the processor target, and the lazy artifacts. It
      passes no workload and no statements file: the image holds what the recorded lists of
      the packages compile. Step 15 measures that content (M6).
    - *The launcher (P9).* `launcher.c` gets a second form, chosen when it is compiled: it
      loads the image from its file (fact 3). The build with the compiler server and the
      plain build with the released PackageCompiler use it (fact 4). The linked form stays
      for the merged way and for the fork.
    - *The end steps* are those of each way, by the same code: the files that no run reads
      go, the fonts and the assets come, and the report starts the program one time.
    - *The environment (P12, changed by fact 1).* A second build environment,
      `environment/build-compiler-server`, holds the builder, CompilerServer.jl (from its
      repository, the branch `main`, as the fork of PackageCompiler comes today) and the
      released PackageCompiler. `tool/build-binary.jl` chooses it from the Julia that runs.
      `environment/build` stays as it is for the merged way. At step 19 one environment
      stays.
    - *No build refuses the output of another way.* A build with the compiler server over
      the output of another way is a first build, and the old output goes. A plain build
      and a reactive build remove the state of the compiler server of the output, because
      a later build with the compiler server would write a file of changes for an image
      that is not there.
    - *Two changes of the compiler server* (fact 5): the preferences files of the
      application are an input of a build, and `executable_build` gets the keyword
      `include_lazy_artifacts`.
  - **The table of the options (P8)**, for a build on a Julia with the hooks of the compiler
    server. Each option of `bin/build_projectured` has one of three states.

    | State | Options |
    | --- | --- |
    | It works through the compiler server | no option (the default build); `--optimization=N`, `--debug-info=N` (a change gives the first build again); `--cpu-target=<target>` with one target; `--found` (the first build again) |
    | It works as today | `--backends`, `--precompile-calls`, `--name`, `--output`, `--log`, `--log-level`, `--no-compile`, `-h`: the same for each way. `--no-reactive`, `--no-incremental`, `--filter-stdlibs`, `--strip-metadata`, `--distribution`, `--archive`, `--cpu-target` with many targets: the build compiles the whole program with PackageCompiler and says so. `--no-prelink`: nothing to turn off, the program has no prelink |
    | It stops with a message | `--reactive`, `--dev`, `--watch`, `--refresh-trace`, `--no-server`, `--image`, `--delta-optimization`, `--compact`, `--trim`, `--status`, `--stop-server`: an option of the reactive store. `--strip-uncompiled`: our Julia does not have the option (the check of today) |

    No default build uses an option that stops.
  - **Done 2026-12-06, landed and pushed on the same day by the word of the owner** ("land
    and push all"). The compiler server: the commit `67948ba` on `main` (the two changes of
    fact 5, with a unit test and the design document). projectured-julia: the commits
    `89cea6e57` (the start record), `0f30e14d6` (the code, the tests, the documents and this
    record) and `20db5c329` (the runs before a land) on `main`. No change of Julia.
    Before the land, another session pushed document commits to the two repositories: the
    folder `docs/` of the compiler server is now `documentation/`, and the plans name the new
    places. So the commits of the step were rebased on them. The ids of the tested commits
    (`045c13d` of the compiler server; `ceefd2df7`, `0a0de6469` and `65aa6b3d4` of
    projectured-julia) are on no branch. The code of the landed commits is the tested code:
    in the compiler server, the only difference is four comment lines of the other session
    that name the new place of a document; in projectured-julia, the only difference is the
    two plan files of the other session.
  - **What is built.**
    - `source/tool/builder/CompilerServerBuild.jl`, a new fragment: `has_compiler_server_julia`,
      `get_compiler_server_state`, `describe_compiler_server_build`, `_choose_build_way`
      (the answer is `:compiler_server`, `:reactive` or `:plain`; the facts about the Julia
      are keywords, so a test names them), `_check_compiler_server_options`, and the step
      that takes the place of `compile_app`: the call of `executable_build`, then the
      launcher.
    - `launcher.c` has two forms. With `-DIMAGE_IN_FILE` it calls `jl_init()` and the runtime
      loads `lib/julia/sys.so`. `link_launcher!` links that form, `is_launcher_stale` says if
      a bundle needs the link, and `compile_launcher_app!` is the plain build with a
      PackageCompiler that keeps no object archive.
    - `run_reactive_build_action!` answers 1 for `--status`, `--stop-server` and `--watch` on
      a Julia with the hooks and no reactive compiler, and names `<output>.build/builds.txt`.
    - `environment/build-compiler-server/Project.toml`, and `tool/build-binary.jl` activates
      it when the Julia has the field `deterministic_object_ids`.
    - The build guide, the document of the builder, the tests (`BuilderTest.jl`: one new
      testset and new checks of the command line).
    - The export lines of `LinkedExecutable.jl` and of `BuildCommand.jl` are now in the order
      of the definitions, so the two entries of them left `EXPORT_KNOWN` of the export guard.
  - **The checks.** Before each measure no other job of `bounded-run` ran, if the line does
    not say another thing.

    | Check | Result |
    | --- | --- |
    | The unit tests of the compiler server (our Julia) | 473 of 473 pass |
    | The gate `executable` of the compiler server (our Julia, 8 cores) | passes: 8m10s, 4.7 GiB for the job. The builds of the small package ran beside it for a part of that time |
    | `test_builder` (the merged Julia, 2 workers) | 751 pass, 0 fail, 0 error, 2 broken. The step adds no marker |
    | The six static guards of `test/suite/` | each ends with 0; the documentation guard lists no new line |
    | A package with one function, through `build_executable`, our Julia, 4 cores | the first build: 111.2 s in `executable_build`, 4.1 GiB for the job, and the program prints its line. No edit: "nothing changed", 0.44 s. An edit: a file of changes, 0.58 s, and the program prints the new line. `reactive = true` and `trimmed = true`: each stops with a message. `reactive = false`: the plain way with the released PackageCompiler and the launcher that loads its image, 83.4 s, the state `<output>.build` goes, the program runs. The default again over that output: the first build, the program runs |
    | The same package with CompilerServer.jl installed in the depot from its git branch (the form of the environment file) | the first build and a file of changes for an edit |
    | `bin/build_projectured` on our Julia: the first build (8 cores, limit 16 GiB) | 496.0 s from the start of the command to its end, 494.2 s of it in `executable_build` (the loaded process 424.9 s). 11.4 GiB for the job. The bundle has 1,139.9 MB. The program runs: `--build-info` prints the record with the line of CompilerServer.jl and ends with 0 |
    | An edit and a second build (two text edits in `run_application_command` of `source/platform/application/Application.jl`, one after the other) | each one gives a file of changes: 6.3 s in `executable_build`, 10.1 s and 7.7 s from the start of the command to its end, 1.7 GiB for the job. The files are 32,640 bytes (`Changes.ji`) and 28,032 bytes (`Changes.so`). The program prints the edited text |
    | The sources of the first build again | "nothing changed": 1.5 s in `executable_build`, 2.8 s for the command. The program prints the first text |

    The logs and the scripts are in `/var/tmp/ide-build-memory/builder-2026-12-06/`.
  - **The runs before a land** (2026-12-06, on the tested commit `0a0de6469`, with the
    merged Julia and no network):

    | Run | Result |
    | --- | --- |
    | All the parts of projectured-julia in the worktree (10 cores, the record `/var/tmp/builds-with-the-compiler-server-land.tsv`) | 799 parts, each one done: 3,568,393 pass, 0 fail, 0 error, 3,825 broken. 1h40m, 32.9 GiB for the job at its peak |
    | The simulator repository, `main` `5878ae4fc`, against the branch: the repository guards, `test_build` and the native samples | 125 pass, 0 fail, 0 error, 88 broken. The first try stopped at its limit of 8 GiB while `OmnetPresentationExample` compiled; the second try had 16 GiB |
    | The simulator repository, `main` `5878ae4fc`, against the branch: the fast parts (8 cores) | 265 parts, each one done: 43,035 pass, 4 fail, 0 error, 264 broken. The 4 failures are in the one part `OmnetLegacy/test_project_page` |
    | That part alone, with a short temporary folder (`TMPDIR=/var/tmp/s13`) | 159 pass, 0 fail, 0 error |

    The 4 failures are not from the branch. The test makes its project in the temporary
    folder, a card of the page shows that path, and the test expects three cards in one line
    at 1200 px. `julia-worktree run` puts the temporary folder into the depot of the worktree,
    and the check worktree had a long name
    (`/var/tmp/omnet-julia-check-builds-with-the-compiler-server-depot/tmp`, 68 characters). A
    check run of another session with a long name has the same 4 failures and the same
    totals, and a run with a short name passes the part. The test of the simulator repository
    depends on the length of that path: a fault of that test, not corrected here.
  - **Facts that the work found.**
    1. *The first build of projectured needs the network one time.* The builder asks for
       the lazy artifacts in each way, and the manifest of Julia 1.14 names two lazy
       artifacts of `Libiconv_jll` 1.18.1 that were not installed: its build log and its
       extract log. The run with network installed them into the depot of the worktree. A
       first build in another depot downloads them again.
    2. *The program prints 19 warnings at each start:* "The precompilation of
       ProjecturedPlatform failed ... 3210 of the 15397 recorded calls ... no longer
       resolve", one for each of 19 packages. The lists were recorded on the merged Julia,
       and a part of the calls does not resolve on the lowering of Julia 1.14 (the fact of
       step 7). The program runs. Step 15 measures the content of the image.
    3. *The start of the program takes 0.31 to 0.35 s* for `--build-info`, in the report of
       each build. The program is not prelinked. Step 14 is the start.
    4. *The names in the texts for a person.* In the texts of the builder, "the compiler
       server" is the server process of the reactive store. So each new message, help text
       and document says "CompilerServer.jl" for the new way. The two meanings stay side by
       side until step 19.
    5. *A Julia with the two compilers* does not exist today. `_choose_build_way` still
       gives an answer for it: `:auto` takes the compiler server, and `reactive = true` takes
       the reactive build.
    6. *The defaults of the options of the reactive store come from the environment*
       (`JULIA_REACTIVE_DELTA_OPT` and the others). A build with the compiler server stops
       when one of them is set to another value than the default.
  - **Not run in this step.** A distribution build of projectured on our Julia (P10): the
    plain way on our Julia ran with the small package only. The tests of the builder on our
    Julia: step 17.
  - **Decisions of the assistant in the work (proposed).**
    - `--status` and `--stop-server` stop with a message on a Julia that builds with the
      compiler server. The message names `builds.txt`. A print of that record by
      `--status` is not built.
    - A build with the compiler server over an output that holds a reactive store is a
      first build, and the store goes with the old bundle. The plain way on a Julia with no
      reactive compiler stops at such an output, as before.
    - `tool/build-binary.jl` activates the second environment only for a Julia with the
      hooks. For each other Julia the project of the command line stays, as before.
- [x] **14 (J, CS). The start.** If #64840 is in `release-1.14`, the base moves along the
  branch (P2). Then measure the start of the projectured program against the merged branch
  (M5), and report. The answer of the owner to the question after D11 says what the step does
  when #64840 is not in `release-1.14`.
  - **Started 2026-12-06** by the word of the owner ("yes, continue with step 14").
  - **#64840 is not in `release-1.14`** (read on 2026-12-06 with `gh pr view`): the pull
    request is open and not merged, its base is master, it has the label "backport 1.14",
    and its last change is of 2026-12-04. So the base of our Julia does not move, and this
    step changes nothing in Julia (D9, D11).
  - **At the start of the step, the question after D11 had no answer of the owner.** So
    the step did the part that needs no answer first: the measure of M5 and the report,
    which asked the question.
  - **The way of the measure (the assistant, proposed).** Two programs of projectured from
    the same sources, each from `bin/build_projectured` with an output of its own: one from
    the merged Julia (the reactive build), one from our Julia (the build with
    CompilerServer.jl). The start is the wall time of `bin/projectured --build-info` from
    the start of the process to its end. Each program starts in turns with the other one,
    on one core, and the number is the median. The same after one edit and a second build
    in each system, because the merged program then reads an overlay and the other program
    a file of changes.
  - **Measured 2026-12-06.** The sources are those of `main` `e3ee49ed9`: the worktree is
    at `a18cfccbb`, which adds only the start record of this step. The edit is a changed
    text in `run_application_command`. The data is in
    `/var/tmp/ide-build-memory/start-2026-12-06`.

    | `bin/projectured --build-info`, the median of 20 starts (least to most) | Merged Julia | Our Julia, CompilerServer.jl | Difference |
    |---|---|---|---|
    | Wall time, the program of a first build | 48.7 ms (41.7 to 50.3) | 312.8 ms (306.2 to 316.4) | 264 ms more, 6.4 times |
    | Wall time, the program after one edit and a second build | 66.4 ms (60.1 to 67.5) | 330.8 ms (327.0 to 337.1) | 264 ms more, 5.0 times |
    | Processor time of the process, first build: user, system | 36.5 ms, 12.1 ms | 136.1 ms, 174.9 ms | |
    | Largest resident size of the process, first build | 500 MiB | 682 MiB | |
    | Page faults of one start after the edit, none with a read from the disk | 18,076 (71 MiB of pages) | 155,597 (608 MiB of pages) | |

    - **The conditions.** A start is the wall time from the start of the process to its
      end, with the output to `/dev/null`. One start of each program comes first and does
      not count, so each file of the program is in the file cache. The programs start in
      turns, in one job of `bounded-run` with one core, and no other job of `bounded-run`
      runs. Round 1 holds the two programs of the compiler server (the first build, and
      after the edit) and the merged program of the first build. Round 2 holds the same
      two programs and the merged program after the edit. The two programs of the compiler
      server give 312.8 ms and 329.6 ms in round 1, and 314.3 ms and 330.8 ms in round 2,
      so the machine was the same in the two rounds. Each row of the table compares
      programs of one round.
    - **Where the difference is.** Three starts of each program ran under `strace`, which
      makes each part longer. The load of the image takes 244 to 261 ms in the program of
      the compiler server, and 17 to 19 ms in the merged program. The end of the process
      takes 35 to 44 ms and 8 to 10 ms. The part before the load of the image takes 12 to
      13 ms in each program. The work of the program after the load takes 24 to 25 ms
      (first build) and 37 to 40 ms (after the edit) with the compiler server, and 38 to
      43 ms in the merged program after the edit. So the difference is the load of the
      image and the end of the process, as section 4.5 says: Julia 1.14 corrects each
      pointer of the image at each start. The process writes into about 600 MiB of the
      pages of the image, each such page becomes a copy of the process, and the kernel
      takes the copies back at the end. The merged program maps its image as the build
      wrote it.
    - **An edit costs about the same start time in each system:** 17 ms for the file of changes
      (72 KiB on the disk), and 18 ms for the overlay (20.0 MB).
    - **The builds of the measure,** each a job of 8 cores. With the compiler server: the
      first build takes 472.2 s for the command (465.6 s in `executable_build`), the job
      peak is 12.0 GiB, and the image has 878.0 MB. One job of another session ran beside
      it (the record of the test calls of ProjecturedKernelTest), so this time is no
      measure of M1. The edit gives a file of changes in 6.6 s (8.0 s for the command, job
      peak 1.7 GiB). With the merged Julia: the first build takes 1,502.6 s for the
      command, the job peak is 25.9 GiB, and the image has 1,387.3 MB. The edit takes
      39.4 s for the command (job peak 2.4 GiB): no server of the store lived, because the
      server ends with its job, so the build started one.
  - **Facts that the work found.**
    - **A first build in a checkout with no manifest needs the network.** The resolve of
      `environment/build-compiler-server` reads the branch `main` of CompilerServer.jl from
      GitHub, as the resolve of `environment/build` reads the fork of PackageCompiler. With
      the manifest, a build needs no network: the second build ran with none.
    - **Each program prints warnings at a start: 19 with our Julia, 11 with the merged
      Julia.** Each warning names a package whose recorded calls do not all resolve
      (ProjecturedPlatform: 3,210 of 15,397 with our Julia, 1,739 with the merged Julia).
      So the lists of the product packages are old for the sources of `main` with each
      Julia, and Julia 1.14 adds more calls that do not resolve. The record of step 13
      names only the Julia as the cause. A call that does not resolve compiles when the
      program runs, so this is a fact for step 15.
    - **The build guide gives about 60 ms after a founding and about 110 ms with an
      overlay** for the merged program. This measure gives 49 ms and 66 ms. The guide is
      not changed: step 19 writes it again.
  - **Not measured.**
    - The start with #64840. No tree of Julia with #64840 on `release-1.14` exists here,
      and such a tree is a change of Julia, which the owner decides (D9). On the smaller
      program of section 4.5, the pull request brings 243 ms down to 26 ms.
    - The start with files that are not in the file cache.
    - The time to the first frame of a window. It holds the code that compiles when the
      program runs, which step 15 measures.
    - The omnet IDE. Step 9 measured 435 ms for `bin/omnet_ide --build-info` with the
      compiler server. Step 16 builds the two programs of the IDE.
  - **Done 2026-12-06.** The owner accepts the measured start for the switch (D17), so
    the step does no more while #64840 is not in `release-1.14`.
- [x] **15 (CS, P). Code that compiles when the program runs, and run speed** (M6): the
  program of each system runs the same recorded workload. The measures are the count of
  functions that compile, the wall time, and the largest resident size.
  - **Started 2026-12-06** by the word of the owner ("yes, continue with step 15").
  - **The workload of the measure (the assistant, proposed)** is the drive of the guard
    `test_gestures_compile_little` (`_GESTURE_DRIVE` in
    `test/projectured/GestureCompileTest.jl`), which is the measure of U7 of
    `documentation/design/compile-ahead.md`: the start of the application window on SDL
    with no display, each item of each menu, each tool of the toolbar, an assistant turn,
    and a file of each format that the binary holds. A mark before each gesture cuts the
    compile trace, so each gesture has its own count.
  - **Where the drive runs (the assistant, proposed).** The program of a bundle runs only
    its `julia_main`, so the drive runs in a process that starts from the image of the
    bundle: `bin/julia -J lib/julia/sys.so` of the bundle, with `--threads=auto,2` and
    `--trace-compile`. The drive has two changes, the same for each system: it takes the
    module `ProjecturedApp` from the loaded modules, because no project names it there, and
    each mark prints its time.
  - **The builds** are `bin/build_projectured` as it is, with an output of its own for each
    system. So the build with the compiler server gets no workload and no statements file
    (step 13), and the merged build traces its workload.
  - **Measured 2026-12-06, the first time.** The images of the compiler server in this
    measure have the fault of our Julia that the measure found (below). The measure
    after the correction is below also, and its numbers are the result of this step.
    The sources are those of `main` `946a3c3fc`: the worktree is at
    `58932f0e2`, which adds only records of this plan. Three programs ran the drive:
    `build/m6-merged` from the merged Julia (1.13.4), `build/m6-cs` from our Julia
    (1.14.0-beta2.35) with CompilerServer.jl `67948ba`, and `build/m6-cs-statements`, the
    program of the experiment below. The data is in
    `/var/tmp/ide-build-memory/run-compile-2026-12-06`.

    | The drive: the start of the window, then 174 gestures | Merged Julia | Our Julia, CompilerServer.jl, the build as it is | Our Julia, CompilerServer.jl, with the statements of a workload trace |
    |---|---|---|---|
    | Statements that compile at the start of the window | 6 | 855 | 9 |
    | Statements that compile in the 174 gestures | 290 | 5,017 | 303 |
    | The sum | 296 | 5,872 | 312 |
    | Compile time of these statements | 2.46 to 2.60 s | 16.76 to 16.85 s | 0.47 to 1.73 s |
    | Gestures that compile more than 10 statements | 4 | 80 | 5 |
    | Gestures that compile no statement | 130 | 53 | 126 |
    | The most statements of one gesture (the menu File) | 52 | 587 | 51 |
    | Wall time of the start of the window | 1.64 to 1.77 s | 4.38 to 4.69 s | 1.47 to 1.55 s |
    | Wall time of the 53 gestures that compile no statement in each run of the three programs | 47.7 to 47.8 s | 47.2 to 47.4 s | 47.3 to 47.6 s |
    | Wall time of the 126 gestures that compile no statement in each run of the first and the third program | 107.1 s | | 106.2 to 107.0 s |
    | Wall time of the process | 153.5 to 153.9 s | 279.0 to 279.9 s | 149.9 to 151.8 s |
    | Largest resident size of the process | 1.68 to 1.73 GiB | 1.71 to 1.72 GiB | 1.38 GiB |
    | The end of the drive | exit 0 | exit 1: one gesture fails | exit 0 |

    - **The conditions.** Each program ran the drive two times, and a range gives the two
      runs. Each run is a job of `bounded-run` with 8 cores, and no other job of
      `bounded-run` ran. The merged program and the program of the build as it is ran in
      turns. The two runs of the third program came later on the same day. The two runs of
      a program give the same counts.
    - **What a number counts.** A statement is a line of `--trace-compile`: a function with
      the types of its arguments, which the process compiles while it runs. The compile
      time is the sum of the times that `--trace-compile-timing` gives. The counts hold the
      start of the window and the gestures, and not the load of the drive.
    - **The wall time of the process is no measure of the run speed.** The drive waits for
      the window after each gesture, and the program of the build as it is waits 120 s for
      the gesture that fails. So the run speed compares the gestures in which no program
      compiles.
  - **The build as it is does not meet M6 (the first measure).** Its program compiles 5,872 statements, against
    296 of the merged program: 20 times as many. The start of the window takes 4.38 to
    4.69 s, against 1.64 to 1.77 s. The code that the image holds is not slower: the 53
    gestures that compile nothing take 47.2 to 47.4 s, against 47.7 to 47.8 s. The largest
    resident size is the same.
  - **The cause: the image of the compiler server holds only the recorded calls.**
    - The merged build compiles two sets of calls. Each package compiles its recorded lists
      (`precompile_calls = "recorded"`). And each first build traces the workload of the
      binary in a process of its own and compiles the statements of the trace: 22,827 in
      the build of this step. The build with the compiler server gets no workload and no
      statements file (step 13), so its image holds the first set only.
    - The lists are of 2026-11-26, and they are old for the sources of `main`. On our Julia
      at least 7,494 of the 32,295 recorded calls do not resolve, and 19 packages give a
      warning. With the merged Julia 11 packages give a warning.
    - The 5,872 statements, by kind: 3,195 name a closure and are in no list and not in the
      trace of the merged build. 1,920 are in the trace of the merged build and in no list.
      382 are a line of a list when the name of each closure and the spelling of `Type{}`
      are ignored. 350 are in neither and name no closure. 25 are a line of a list with the
      same text. The new lowering of Julia 1.14 gives a closure another name than Julia
      1.13 gives it, and Julia 1.14 prints `Type{T}` as `Core.TypeEgal{T}` (479
      statements). So a list that one Julia recorded does not all resolve on the other one.
  - **The experiment: the build gets the statements of a workload trace.** It answers if the
    compiler server can meet M6. It changes no file of a repository.
    - **The trace.** Our Julia ran `build/app/projectured/trace_workload.jl` from the
      sources in a process of its own, as PackageCompiler does for the merged build
      (`--pkgimages=no --compile=all --trace-compile`). It took 639.9 s of wall time in a
      job of 8 cores, with a job peak of 3.5 GiB, and gave 23,434 statements.
    - **The build.** `bin/build_projectured` on our Julia gave the file to
      `CompilerServer.executable_build` in its keyword `statements`. A temporary edit of
      `_make_compiler_server_step` did that. The edit is not committed, and the file is as
      before. 13 of the 23,434 statements compiled no code. The build took 562.8 s in
      `executable_build` (581.4 s for the command), the job peak was 13.3 GiB, and the image
      has 960.7 MB. The build as it is took 465.1 s (470.9 s for the command), with a job
      peak of 11.4 GiB and an image of 876.6 MB. The merged build of this step took
      1,649.2 s for the command, with a job peak of 25.0 GiB and an image of 1,388.0 MB. Each
      build is a job of 8 cores, and no other job of `bounded-run` ran.
    - **The result.** The program compiles 312 statements, against 296 of the merged
      program: 16 more, 5 %. Their compile time is 0.47 to 1.73 s, against 2.46 to 2.60 s.
      The 126 gestures that compile nothing take 106.2 to 107.0 s, against 107.1 s. The
      largest resident size is 1.38 GiB, against 1.68 to 1.73 GiB. So the run is not slower,
      and the count of M6 ("not more code") misses by 16 statements.
    - **The statements that stay are of the same kind in the two programs.** 214 statements
      are the same when the name of each closure and the spelling of `Type{}` are ignored.
      Of the rest, 98 in this program and 82 in the merged program, 72 in each name a
      closure of `ProjecturedKernel`, mostly an argument of `_read_level`. The drive makes
      gestures that the workload of the binary does not make.
    - **The trace and the build together take 1,221 s** (639.9 s and 581.4 s), against
      1,649.2 s for the merged build. The trace is work of the first build only: an edit
      writes a file of changes.
  - **`--precompile-calls=live` does not work with the compiler server.** The build failed
    after 919.8 s (job peak 12.7 GiB). Three faults show, and the log is in the data folder.
    - The workloads of ProjecturedSDL and ProjecturedBuild fail in the loaded process: it
      finds no SDL library (`could not load symbol "SDL_WasInit"`).
    - A workload gives the warning "The agent did not stop. MethodError: no method matching
      stop_agent_connection!(::Nothing)".
    - The image writer then throws, and the process ends with "attempted to enter inference
      while writing out image": the `println` of the catch block at `executable.jl:629`
      compiles. So the error of the writer itself is not printed.
  - **A fault of our Julia: an image that is written with deterministic object ids holds
    zeros in place of values.** The gesture that fails led to it.
    - **What the program shows.** In the program of the build as it is, a press with the
      right button on a row of the Explorer opens no menu. The scroll area of the tree has
      the size 0 by 0 there, so no point hits a row. From the sources on our Julia, and in
      the merged program, the area has 217 by 651 pixels and the menu opens.
    - **The wrong values.** The constant `Fill` is `SizePolicy(0, 0, nothing, 1.0)`. The
      image of the compiler server holds `SizePolicy(0, 0, nothing, 0.0)`. A row or a
      column with the weight 0.0 gets no share, so it has 0 pixels. The same holds for
      `_PIVOT_COLUMN_POLICY`, `_ASSISTANT_TITLE_POLICY` and `_ROSTER_COLUMN_POLICY`, which
      have the weight 1.0 in the sources. `Relative(1.0)` gives the right value when the
      program calls it. A comparison of the 5,556 constants with no pointer that the
      modules of the two images share finds no other difference outside Base, Core and
      Compiler, but one constant of StructUtils that follows the Julia version.
    - **The demonstration needs no compiler server.** A package of 30 lines has a struct
      with four fields of the types `Union{Nothing,Int}` and `Union{Nothing,Float64}`, and
      constants of it. On our Julia,
      ``Base.compilecache(pkg; flags = `--deterministic-object-ids=yes`)`` writes its
      package image, and a new process loads it:
      `Policy(7, 8, 9, 0.0)` reads as `Policy(0, 0, 0, 0.0)`, `Policy(7, nothing, 9, 2.5)`
      as `Policy(0, nothing, 0, 0.0)`, and `Pair2(1.5, 2.5)` as `Pair2(0.0, 0.0)`. The same
      values in a `Ref{Any}` and in a `Vector` are wrong also. A struct with plain fields
      and a tuple are right. Without the option, each value is right, also with the merged
      Julia. The program of the same package from `CompilerServer.executable_build` (a
      first build of 187 s) reads the same wrong values.
    - **The cause.** `zero_unheld_bytes` in `src/staticdata.c` writes zeros into the bytes
      of an object that no field holds. It is of commit `6d5c1cdef6` of the series (row 18
      of `documentation/design/julia-changes.md` of the compiler server). For an inline
      union field, it calls itself for the type of the value with `gaps = 1`. A primitive
      type has no field, so the function takes each byte of the value as a byte after the
      fields. Its two other calls ask `jl_datatype_nfields(...) > 0` first, and this call
      does not. The selector byte stays, so `nothing` stays `nothing`. The commit has no
      test.
    - **What it reaches.** Each image that a process writes with
      `--deterministic-object-ids=yes`: each program of the compiler server, and each
      package image that the compiler server writes with parts. In such an image, each
      inline union field whose value has a primitive type (`Int`, `Float64`, `Bool`, an
      enum) reads as zero. Stock Julia and the merged Julia do not have the function.
    - **The fault can hide.** The program with the statements holds the same wrong `Fill`,
      but its Explorer has the right size and the drive ends with exit 0. The code that the
      build compiled holds the value of the constant in its machine code. Code that
      compiles when the program runs reads the wrong object. So a program can show the
      fault in one place and not in another one, and more compiled code hides more of it.
    - **The checks did not find it.** The gates of the compiler server compare a program
      from a rebuild with a program from a whole build (M8, D16), and the two have the same
      wrong values. The checks of the steps before start the program with `--build-info`,
      which draws no window.
  - **The correction (D18): commit 36 of the series,** `b646603281` on the local branch
    `linked-products-1.14`, not pushed. `zero_unheld_bytes` returns for a type with no field:
    such a type holds each byte of its value. The commit has 4 new lines in
    `src/staticdata.c` and a test of 55 lines in `test/compile_apart.jl`. The test writes a
    package file with the option, and a new process compares its constants. Our Julia is
    now `1.14.0-beta2.36`. The design by the assistant: the condition is in the function,
    so each call of it is right, and not only the call for a union field.

    The checks of the correction, each a job of `bounded-run` (2026-12-06):

    | check | result |
    |---|---|
    | the new test on the Julia of before (`054687f6c2`) | fails, with 8 pass and 1 fail: the new process loads the package file, and the constants and the list are wrong ("true false false true") |
    | the build of our Julia (`make -j8`) | 3m12s, job peak 5.9 GiB |
    | the test files `compile_apart` and `use_record` of the Julia tree, on commit 36 | 39 of 39 |
    | the small package of the demonstration, with the option | each value is that of the source |
    | unit tests of the compiler server (`test/runtests.jl`) | 473 of 473 |
    | gates `project_run`, `changes`, `executable` | each passes (3m13s, 8m27s, 8m22s on 8 cores; the builds of projectured ran beside the two last ones) |
    | the image of projectured, the build as it is | `Fill` has the weight 1.0, and the scroll area of the Explorer tree has 217 by 651 pixels. Of the 5,556 constants with no pointer that the modules of this image and of the merged image share, none differs outside Base, Core and Compiler, but the one of StructUtils |
    | the drive | each program ends it with exit 0 |

    The list of the Julia changes has the commit in its row 18
    (`documentation/design/julia-changes.md` of the compiler server, commit `698afdc` on the
    branch `julia-release-1-14`, not landed).
  - **Measured again 2026-12-06, with right images.** The sources, the drive and the
    conditions are those of the first measure. The two programs of the compiler server are
    new builds on our Julia `1.14.0-beta2.36`. The merged program did not change and did not
    run again: its column is that of the first measure.

    | The drive: the start of the window, then 174 gestures | Merged Julia (the runs of the first measure) | Our Julia 36, CompilerServer.jl, the build as it is | Our Julia 36, CompilerServer.jl, with the statements of a workload trace |
    |---|---|---|---|
    | Statements that compile at the start of the window | 6 | 944 | 8 |
    | Statements that compile in the 174 gestures | 290 | 5,108 | 301 |
    | The sum | 296 | 6,052 | 309 |
    | Compile time of these statements | 2.46 to 2.60 s | 17.13 to 17.20 s | 0.47 to 1.76 s |
    | Gestures that compile more than 10 statements | 4 | 80 | 5 |
    | Gestures that compile no statement | 130 | 56 | 126 |
    | The most statements of one gesture (the menu File) | 52 | 510 | 51 |
    | Wall time of the start of the window | 1.64 to 1.77 s | 4.74 s | 1.46 to 1.73 s |
    | Wall time of the 56 gestures that compile no statement in each run of the three programs | 50.9 s | 50.6 s | 50.7 s |
    | Wall time of the 126 gestures that compile no statement in each run of the first and the third program | 107.1 s | | 106.5 to 106.9 s |
    | Wall time of the process | 153.5 to 153.9 s | 160.2 to 160.5 s | 150.5 to 152.4 s |
    | Largest resident size of the process | 1.68 to 1.73 GiB | 1.57 GiB | 1.36 to 1.38 GiB |
    | The end of the drive | exit 0 | exit 0 | exit 0 |

    - **The conditions.** Each run is a job of `bounded-run` with 8 cores, and no other job
      of `bounded-run` ran. The two programs ran in turns, two times each. The two runs of
      the program with the statements give the same 309 statements.
    - **One run is not in the table.** The first run of the program of the build as it is
      gave 16 warnings of a slow frame (1 to 7 s for a frame) and 6,115 statements. So that
      program ran a third time. The second and the third run give the same 6,052 statements
      and one such warning each, as each run of the merged program. The cause of the slow
      frames is not known.
    - **The builds of this measure are no measure of the build time:** they ran beside the
      checks of the compiler server. The build as it is took 514.5 s for the command (job
      peak 11.2 GiB, image 876.6 MB). The build with the statements took 559.9 s (job peak
      12.4 GiB, image 960.7 MB), and 13 of the 23,434 statements compiled no code. The
      statements file is that of the first measure, and the temporary edit of the builder
      is the same and is not committed.
  - **M6 with right images.**
    - **The build as it is does not meet M6.** Its program compiles 6,052 statements,
      against 296 of the merged program. The start of the window takes 4.74 s, against 1.64
      to 1.77 s. The code that the image holds is not slower: the 56 gestures that compile
      nothing take 50.6 s, against 50.9 s.
    - **With the statements of a workload trace, the program compiles 309 statements,
      against 296:** 13 more, 4 %. Their compile time is 0.47 to 1.76 s, against 2.46 to
      2.60 s. The 126 gestures that compile nothing take 106.5 to 106.9 s, against 107.1 s.
      The largest resident size is 1.36 to 1.38 GiB, against 1.68 to 1.73 GiB. So the run
      is not slower, and the count of M6 ("not more code") misses by 13 statements.
    - **The statements that stay are of the same kind in the two programs.** 214 statements
      are the same when the name of each closure and the spelling of `Type{}` are ignored.
      Of the rest, 95 in this program and 82 in the merged program, 72 in each name a
      closure of `ProjecturedKernel`.
    - **The fault changed the counts little:** 5,872 and 312 statements with the fault,
      6,052 and 309 without it.
  - **P15 is built (D19), 2026-12-06,** on the branch, commit `9cde72a40`.
    - **What the builder does.** A build with the compiler server makes the trace of the
      workload before it calls `CompilerServer.executable_build`. `trace_workload!` of
      `source/tool/builder/CompilerServerBuild.jl` runs `trace_workload.jl` of the app
      package in a new Julia: `--startup-file=no --pkgimages=no --compile=all
      --trace-compile`, with the load path `<app package>:@stdlib`, as PackageCompiler
      traces a workload. The script is the one of the merged way (`write_trace_workload`):
      the workload of each package that the build names and that compiles ahead. For
      projectured these are 9 packages, and `ProjecturedBuild` is one of them. The file of
      the statements goes to the keyword `statements` of the command.
    - **The rules of the trace (P16, proposed).** The trace is in
      `<output>.trace/statements.jl`. A build makes it when the output has none, and with
      `found` (`--found`). Each other build gives the statements that are there. A first
      build that the command makes again by itself, after a change of an input, keeps the
      trace: the build then says that the image holds the code of the trace of an earlier
      build, gives the time of that trace, and names `--found`. Two other ways were not
      taken. A keyword of `executable_build` that makes the trace in each first build is a
      change of CompilerServer.jl, which D19 does not name. A second first build after a
      new trace costs about 520 s more. `precompile_calls = "none"` makes no trace, and a
      binary with no package that compiles ahead has none. A trace that fails stops the
      build and leaves the statements of before. A build of another way removes
      `<output>.trace` with `<output>.build`.
    - **The checks.**

      | Check | Result |
      | --- | --- |
      | `test_builder` (the merged Julia, 2 workers) | 4 parts, 779 pass, 0 fail, 0 error, 2 broken. The step adds no marker. The new test set gives `trace_workload!` a command of its own, so it starts no Julia |
      | The six static guards of `test/suite/` | each ends with 0; the documentation guard lists no new line |
      | `bin/build_projectured` on our Julia 36: the first build (8 cores, limit 20 GiB, no other job of `bounded-run`) | 1,119.7 s from the start of the command to its end: the trace 595.0 s (23,409 statements), and `executable_build` 519.1 s (the loaded process 471.0 s). 13.8 GiB for the job. The image has 958.9 MB. 13 of the 23,409 statements compiled no code. The merged build of this step: 1,649.2 s, 25.0 GiB, 1,388.0 MB |
      | The same command with no edit | "nothing changed": 1.84 s in `executable_build`, 9.9 s for the command. No new trace |
      | One text edit in `run_application_command` of `source/platform/application/Application.jl` | a file of changes: 6.43 s in `executable_build`, 7.8 s for the command, 1.7 GiB for the job. No new trace. The program prints the edited text |
      | The sources of the first build again | "nothing changed": 1.6 s in `executable_build`, 2.9 s for the command. The program prints the first text |

    - **M6 with the builder as it is now.** Two runs of the drive from the image of that
      first build. Each run is a job of 8 cores, and no other job of `bounded-run` ran. The
      merged column is that of the first measure.

      | One run of the drive | Merged branch | Compiler server, with the trace of P15 |
      | --- | --- | --- |
      | Statements at the start of the window | 6 | 8 |
      | Statements in the 174 gestures | 290 | 301 and 302 |
      | The sum | 296 | 309 and 310 |
      | Compile time of these statements | 2.46 to 2.60 s | 1.76 s and 0.48 s |
      | Gestures that compile more than 10 statements | 4 | 5 |
      | Wall time of the start of the window | 1.64 to 1.77 s | 1.54 s and 1.45 s |
      | Wall time of the process | 153.5 to 153.9 s | 151.8 s and 150.3 s |
      | Largest resident size of the process | 1.68 to 1.73 GiB | 1.40 GiB |
      | The end of the drive | exit 0 | exit 0 |

      The second run compiles one statement more than the first one: one call that draws
      a circle. The 125 gestures that compile nothing in the two runs take 106.3 s and
      105.9 s. So the real builder gives the result of the experiment: 309 to 310
      statements against 296, 13 to 14 more, and the run is not slower.
    - **The image holds the code of two lists, and `compile-ahead.md` names one.** That
      document is the one design of the compilation ahead of time. Its Decision 1 says that
      a build uses the recorded list (the step `recorded` of U4), and that a run of the
      workload at the build is the step `live`. With P15, a default build (`recorded`)
      with the compiler server compiles two lists into the image: the recorded calls of
      each package, when the loaded process loads it, and the statements of a trace of the
      workloads at the build. The merged build does the same: its founding traces the
      workload, and the document does not name that trace. The assistant did not change
      `compile-ahead.md`.
    - **The measure with one list.** A build with `--precompile-calls=none` and a temporary
      edit of `_has_workload_trace`, which made the trace at `none` too. So no package
      compiles a recorded call, and the image gets the statements of the trace only. The
      edit is not committed. Each build and each run is a job of 8 cores, and no other job
      of `bounded-run` ran. One build of each kind.

      | | Two lists (P15 as built) | The trace only |
      | --- | --- | --- |
      | The trace | 595.0 s, 23,409 statements | 576.0 s, 23,356 statements |
      | `executable_build` | 519.1 s (load 22.8 s, prepare 400.5 s) | 491.9 s (load 16.2 s, prepare 381.5 s) |
      | The command, from its start to its end | 1,119.7 s | 1,072.6 s |
      | The peak of the job | 13.8 GiB | 11.8 GiB |
      | The image | 958.9 MB | 935.0 MB |
      | Packages that warn of recorded calls that do not resolve, at each start of the program | 19 | 0 |
      | Statements at the start of the window, in the drive | 8 | 18 |
      | Statements in the 174 gestures | 301 and 302 | 303 and 302 |
      | The sum | 309 and 310 | 321 and 320 |
      | Wall time of the process of the drive | 151.8 s and 150.3 s | 151.8 s and 150.3 s |
      | Largest resident size of the process of the drive | 1.40 GiB | 1.39 GiB and 1.37 GiB |

      The build with no trace had a job peak of 11.2 to 11.4 GiB, and the earlier builds
      with the two lists had 12.4 and 13.3 GiB. So the peak of a build changes by about
      1 GiB from run to run, and one run of each kind does not fix the difference.
    - **The memory limit of the omnet IDE.** M2 limits the first build of the omnet IDE to
      10 GiB (D15), and its build with no trace had 9.35 to 9.50 GiB (step 9). On
      projectured the trace adds 0.4 GiB as the one list and 2.4 GiB with the recorded
      calls. So step 16 must measure M2 with the trace.
  - **P15 leaves the builder again (D20), 2026-12-06.** The commit `38ca63e0a` on the branch
    takes the commit `9cde72a40` back. The sources, the tests and the documents are then
    those of before P15. The measures above stay as a record.
    - **The reason.** `compile-ahead.md` says that a build compiles the recorded list, and
      that a run of the workload at the build is the step `live`, which a person asks for.
      P15 made each first build run the workload. The assistant proposed P15 before it read
      that document, and so the question to the owner did not say this.
    - **The cause of the 6,052 statements is that the recorded lists are stale.** The same
      files, read from the logs of the builds of this step: on the merged Julia 4,159 of the
      30,459 lines of the 11 packages that warn do not resolve; on our Julia 7,494 of the
      35,659 lines of the 19 packages that warn. A package warns when more than 10 % of its
      lines do not resolve. The lists are of 2026-11-26.
    - **The next work, by D20:** a new recording, a commit of the lists, and a build with
      them. The owner said "maybe this is a good time".
    - **The Julia of the new recording** was not known then, and D21 answers it: our Julia
      1.14. The merged Julia and our Julia give a closure different names, so a list that
      one of them records does not fully resolve on the other. The lines of the lists of
      2026-11-26 that fail only on our Julia are at least 3,335.
  - **The lists are recorded again on our Julia (D21), 2026-12-06.** The commit `4711fc08c`
    on the branch holds them.
    - **What ran.** One process on our Julia `1.14.0-beta2.36`, in the sandbox of the
      worktree (`julia-worktree run`), as a job of `bounded-run` with 8 cores and no other
      job. It recorded each source package that has a workload with `record_package_calls!`,
      23 packages, and then the application with
      `record_application_calls!("ProjecturedBuild", "projectured")`. The job took 2,056.0 s
      from the start of the command to its end, of which the application took 755.2 s. Its
      peak was 11.3 GiB (the memory of all processes of the job).
    - **The lists.** The `workload.txt` of the 23 packages hold 41,960 calls, against 40,864
      before. The `projectured.txt` of 30 packages hold 5,580 calls, against 5,347 in 28
      packages before; ProjecturedMCP and ProjecturedMermaid have a new file. No list is
      cut: the largest decrease is that of ProjecturedGraph, 733 calls against 962. The
      lists of the test packages did not change: `tool/record-test-calls.jl` records them,
      and the tests run on the merged Julia.
    - **A fault of the order, corrected (`1d4248b12`).** `record_repository_calls!` sorted
      the packages with a key that counted over the array while the sort moved its items.
      So the order could put a package before a package that it depends on. The driver of
      this recording had the same lines, and it took ProjecturedMath before
      ProjecturedPlatform. The list of ProjecturedMath then held 2,391 calls, because the
      image of ProjecturedPlatform still came from the old list. A second recording of
      ProjecturedMath alone, after ProjecturedPlatform, gives 578 calls (573 before). The
      other 22 packages were in a right order. `sort_packages_for_recording` now computes
      the counts before the sort, and `test_precompile_recording` has the part "the order
      of a recording"; the sort of before gives a wrong order on the data of that part. The
      suite of ProjecturedPrecompile gives 65 pass, 0 fail and 0 error on the merged Julia,
      and each of the six static guards ends with exit code 0. An earlier recording with
      `record_repository_calls!()` can have had a wrong order too. That is not examined.
    - **The workload of ProjecturedExample fails for 13 of 142 examples,** so its list holds
      no call of such an example after its failure. The examples: `filesystem` (FieldError:
      a `FileSystemFile` has no field `value`), `files` (ReferenceNotReachedException: the
      step `.elements` reaches no place in a `Workspace`), the 7 chart examples (`chart`,
      `chart_line`, `chart_bar`, `chart_histogram`, `chart_scatter`, `chart_strip`,
      `chart_inspector`: under-typed `@reference` at `ChartToChartPlot.jl:106`) and the 4
      sequence chart examples (`sequencechart`, `sequencechart_vertical`,
      `sequencechart_linear`, `sequencechart_pair`: under-typed `@reference` at
      `SequenceChartToSequenceChartPlot.jl:110`). The same 13 examples fail with the same
      errors on the merged Julia, with the same sources and the lists of before: one run of
      `run_example_workload()` in a temporary worktree of the branch, a job of 8m32s. So
      the fault is in the sources of `main`. It is not in the recording and not in our
      Julia. This plan does not correct it.
  - **The build and the drive with the new lists, 2026-12-06.** `bin/build_projectured` on
    our Julia `1.14.0-beta2.36` with CompilerServer.jl `698afdc`, from the sources of
    `4711fc08c`, with the builder as it is: the recorded calls, and no trace. Each build and
    each run was a job of `bounded-run` with 8 cores, and no other job ran. Each program ran
    the drive two times.

    | | Merged branch | Compiler server, the lists of 2026-11-26 | Compiler server, the new lists |
    |---|---|---|---|
    | First build, the command from its start to its end | 1,649.2 s | 465.1 to 514.5 s | 512.6 s |
    | First build, the peak of the job | 25.0 GiB | 11.2 to 11.4 GiB | 12.1 GiB |
    | The image `sys.so` | 1,388.0 MB | 876.6 MB | 935.3 MB |
    | Packages with a list that fails: more than 10 % of its lines do not resolve | 11 | 19 | 0 |
    | Statements at the start of the window | 6 | 944 | 12 |
    | Statements in the 174 gestures | 290 | 5,108 | 298 |
    | The sum | 296 | 6,052 | 310 |
    | Gestures that compile no statement | 130 | 56 | 128 |
    | Compile time of the statements of the sum | 2.46 to 2.60 s | | 0.52 to 2.26 s |
    | Wall time of the start of the window | 1.64 to 1.77 s | 4.74 s | 1.50 to 1.54 s |
    | Wall time of the 128 gestures that compile no statement in each run of the first and the third program | 110.0 to 110.1 s | | 108.2 to 108.7 s |
    | Largest resident size of the run | 1.68 to 1.73 GiB | | 1.38 to 1.41 GiB |

    - **The new lists close the gap.** The program of the compiler server compiles 310
      statements in each of its two runs, against 6,052 with the lists of 2026-11-26. The
      count is that of the build with the trace of P15 (309 to 310), and the build runs no
      workload.
    - **The statements that stay are of the same kind in the two programs.** 214 statements
      are the same when the name of each closure and the spelling of `Type{}` are ignored.
      96 are only in the new program and 82 only in the merged program. 71 and 72 of them
      name ProjecturedKernel first, and most of these are a closure of `_read_level`.
    - **M6.** The run is not slower. The count of M6 ("not more code") misses by 14
      statements, 4.7 %. The assistant reads the two programs as equal on this measure. The
      verdict is the owner's, in step 18.
  - **The new lists on the merged Julia, 2026-12-06.** The tests and the work on `main` run
    on the merged Julia (1.13.4). One job compiled the 32 source packages that have a list
    on the merged Julia, with their recorded calls, and one session then counted the lines
    of each list that do not resolve (8 cores, no other job, 10m52s, peak 7.5 GiB).
    - **14,063 of the 47,540 lines do not resolve, 29.6 %.** 30 of the 32 packages have a
      list that fails: more than 10 % of its lines do not resolve, and the package warns
      when it compiles. The two others, ProjecturedACP and ProjecturedAnthropic, have 3
      lines together. The largest counts: ProjecturedPlatform 4,747 of 16,305,
      ProjecturedExample 1,900 of 9,178, ProjecturedBuild 1,836 of 5,032, ProjecturedJulia
      1,526 of 3,355.
    - **The lists of 2026-11-26 on the merged Julia,** from the record above: 4,159 lines
      of the 11 packages that warn do not resolve.
    - **So the new lists are right for our Julia and worse for the merged Julia.** On a
      `main` that keeps the merged Julia for its tests, the new lists make 30 packages warn
      and compile more while a test runs. The design of `compile-ahead.md` has one list for
      each package, and no list for each Julia.
  - **Not measured.**
    - The run speed of code that does numeric work. The drive is gestures of the window.
    - The omnet IDE (step 16).
    - The steps 7 to 14 again. Their programs had the fault. Their measures are build time,
      memory and start time, and the assistant expects no change of them.
    - The lists of the omnet IDE. They are not recorded again (step 16).
    - All the parts of the tests with the new lists. No land run was made.
  - **The new lists stay on the branch until the switch (D22).** Until then the tests of
    `main` run on the merged Julia, where 29.6 % of the lines of the new lists do not
    resolve. The correction of the order (`1d4248b12`) is a commit of the same branch,
    after the commit of the lists, so `main` keeps the fault of the order until the branch
    lands or the owner asks for that commit alone.
  - **Done 2026-12-06.** The program of each system is measured, the program of the
    compiler server with lists that fit its Julia. Step 18 gives the verdict on M6.
- [x] **16 (O). The omnet IDE builds with the compiler server** through `bin/build_omnet_ide`.
  Check: the program runs; M1 and M2 with the real build command.
  - **Started 2026-12-06** by the word of the owner ("yes, continue with step 16"), on the
    branch `builds-with-the-compiler-server` of omnet-julia, which starts at its `main`
    (`5878ae4fc`).
  - **Facts that the read of the code found, before the code:**
    1. *The builder of omnet-julia needs no change for the way.* `OmnetBuilder` gives each
       build to `ProjecturedBuilder.build_executable`, with `reactive = :auto`. Since step
       13 that function takes the compiler server by itself on a Julia with the hooks,
       when the environment of the build holds CompilerServer.jl.
    2. *What is missing is the environment.* `bin/build_omnet_ide` runs
       `source/tool/build_binary.jl` in `environment/build`, which holds the fork of
       PackageCompiler and no CompilerServer.jl. One environment can not hold the two
       compilers (step 13, fact 1).
  - **Decisions of the assistant (proposed), the same as in step 13 for projectured:**
    - A second build environment, `environment/build-compiler-server`, holds `OmnetBuilder`,
      CompilerServer.jl (from its repository, the branch `main`) and the released
      PackageCompiler.
    - `source/tool/build_binary.jl` chooses it from the Julia that runs, by the field
      `deterministic_object_ids` of `Base.JLOptions`. `environment/build` stays as it is
      for the merged way. At step 19 one environment stays.
  - **What is built (omnet-julia, the branch of the step).**
    - `environment/build-compiler-server/Project.toml`, a new environment.
    - `source/tool/build_binary.jl` activates it on a Julia with the hooks, before it
      resolves the environment and loads `OmnetBuilder`.
    - The help of the build command (`source/build/BuildCommand.jl`) and the build guide
      (`documentation/guide/reactive-build-guide.md`, section 7) describe the build with
      the compiler server.
    - No change of projectured-julia, of the compiler server and of Julia.
  - **Facts of the first runs.**
    - *The first resolve of the new environment needs the network one time,* because
      CompilerServer.jl comes from its repository. It took the commit `80b51fc` of the
      branch `main`. The source of that commit (`src`, `Project.toml`) is that of `67948ba`
      of step 13; the 7 files of difference are documents and plans of another session.
    - *The bundle step needs two lazy artifacts of `Libiconv_jll`,* as the merged build
      does (step 8). A first build with the compiler server and with no network stopped
      there after 9 s. The measure installs them before the build.
  - **Measured 2026-12-06.** Each build is `bin/build_omnet_ide`, with no option but the
    output of the second one. Each is one job of `bounded-run` with 8 cores and no network,
    one after the other, and no other job ran. Each build starts from a depot that holds
    the compiled files of the build tool only. A sampler in the job reads the memory two
    times a second.
    - *The sources.* omnet-julia `main` `5878ae4fc` with the change of this step. The
      merged build takes projectured-julia `main` `946a3c3fc`, with the lists of `main`.
      The build of the compiler server takes the branch of the plan at `5435559ed`, with
      the lists that were recorded on our Julia (step 15).
    - *The Julias.* The merged Julia `merged-next` (1.13.4). Our Julia `1.14.0-beta2.36`
      with CompilerServer.jl `80b51fc`.

    | Measure | Merged branch | Compiler server |
    |---|---|---|
    | Wall time of the command | 2,005.6 s | 697.8 s |
    | Memory of the job, largest (`memory.stat anon`) | 28.25 GiB | 9.60 GiB |
    | The job with its file cache (`memory.peak`; the caps were 36 and 24 GiB) | 30.06 GiB | 14.11 GiB |
    | Largest process (`VmHWM`) | 28.10 GiB, the image process | 9.55 GiB, the loaded process in the save |
    | Largest process that writes a package file | 2.21 GiB (`OmnetIde`) | 0.72 GiB (`DataFrames`) |
    | Image file | 1,711 MiB | 1,091 MiB |
    | Start of the program in the report of the builder | 0.06 s | 0.41 s |

    - **M1 holds on the omnet IDE:** 697.8 s against 2,005.6 s. The merged build of step 8
      took 2,005 s too.
    - **M2 holds:** the job needs 9.60 GiB, which is under the 10 GiB of D15 by 0.40 GiB.
      The largest sample is in the save of the image, at 626 s. No process that writes a
      package file needs more than 0.72 GiB, under the 3 GiB of D7.
    - **The time by step, the compiler server** (the record of its state, `builds.txt`):
      the app folder 1.9 s; the package files 57.9 s; the loaded process 579.8 s, of which
      the load 32.3 s, inference and machine code 494.2 s and the save 48.5 s; the link
      1.8 s; the results of the image for later edits 50.2 s.
    - **The memory of the merged build:** the image process holds 28.10 GiB at its
      largest, the trace process 4.21 GiB.
  - **The program runs.** The report of the builder starts each program one time. A drive
    of the 287 gestures of the IDE then ran one time from the image of each program, on SDL
    with no display, in the sandbox with no network, as a job of 8 cores. The drive is that
    of the guard `test_ide_gestures_compile_little` of omnet-julia with two changes: the
    modules come from the loaded modules of the image, and each mark prints its time. Each
    run ends with the line "GESTURES DONE" and exit code 0.

    | The drive of 287 gestures, one run | Merged branch | Compiler server |
    |---|---|---|
    | Statements at the start of the window | 4 | 191 |
    | Statements in the gestures | 112 | 1,824 |
    | The sum | 116 | 2,015 |
    | Gestures that compile no statement | 263 | 195 |
    | Compile time of the statements of the sum | 1.39 s | 29.34 s |
    | Wall time of the start and the gestures | 232.3 s | 250.6 s |
    | Largest resident size of the run | 2.39 GiB | 2.01 GiB |
    | Packages with a list that fails: more than 10 % of its lines do not resolve | 11 | 4 |

    - **The program of the compiler server compiles 2,015 statements in the drive, against
      116.** The cause is that of step 15 before the new recording. The lists of omnet-julia
      are of 2026-11-26, recorded on the merged Julia. On our Julia 3,234 of the 15,746
      lines of the 4 omnet packages of the binary do not resolve: `OmnetIde` 1,526 of 7,185,
      `OmnetLegacyFormat` 783 of 3,991, `OmnetLegacyResultPresentation` 660 of 2,712,
      `OmnetIdeBuild` 265 of 1,858. No projectured package warns, because the build takes
      the lists of step 15.
    - **M2 with omnet lists that fit our Julia** was not measured in this first measure.
      The measure with the new lists is below.
    - **A fault of the sources, in the two programs:** each run writes one warning "The
      agent did not stop", a `MethodError` for `stop_agent_connection!(::Nothing)`. This
      plan does not correct it.
  - **The checks of the change,** on the merged Julia against projectured-julia `main`
    `946a3c3fc`, one job of 8 cores with 16 GiB and no network:
    - `test_repository_guards`: 14 pass, 0 fail, 0 error, 84 marked.
    - `test_build`: 98 pass, 0 fail, 0 error, 4 marked.
    - `test/build.jl` in `environment/build`: 123 pass, 1 marked.
    - The counts of the two parts are those of omnet-julia `main` in the check before the
      land of step 13.
    - *Two results of a first run were not of the change.* The job had 10 GiB, and the
      precompile of `OmnetPresentationExample` was stopped at that limit. Two build tests
      gave an error, because `build_omnet_ide_executable(; compile = false)` writes to
      `build/omnet_ide`, where the measured build left its reactive store: "the store ...
      was founded for another package". With no `build` folder the two tests pass. So a
      person who builds the IDE and then runs the build tests gets these two errors on
      `main` too.
  - **The commit:** omnet-julia `54e7f1a30` on the branch `builds-with-the-compiler-server`.
    No land and no push.
  - **The lists of omnet-julia are recorded again (D23), 2026-12-07.** The question was
    open at the end of the first measure: the lists were of 2026-11-26, recorded on the
    merged Julia.
    - *The recording.* `record_package_calls!` for each of the 19 packages of omnet-julia
      with a workload, each one after the packages that it depends on
      (`sort_packages_for_recording`), and then
      `record_application_calls!("OmnetIdeBuild", "omnet_ide")`. The Julia is our Julia
      `1.14.0-beta2.36`. The driver runs in `environment/all` of the worktree of this plan
      (`ee5a6045c`), so the packages of projectured have the lists of step 15. One job of 8
      cores with no network: 36m04s, job peak 12.2 GiB. A job of another session (a build
      of INET C++ on 8 other cores) ran beside its first minutes.
    - *No workload failed.* Each workload writes the warning "The agent did not stop" of
      the fault below.
    - *The lists.* 23 files hold 31,144 calls; they held 29,956. 15,062 calls stay, 14,894
      leave and 16,082 come. `OmnetBuilder/precompile/rebuild.txt` is not recorded: it is
      the list of the rebuild command of the merged way
      (`source/tool/record_rebuild_calls.jl`).
    - *The commit:* omnet-julia `3a3ac4a85` on the branch `builds-with-the-compiler-server`.
      No land and no push. The lists stay on the branch until the switch.
  - **Measured again with the new lists, 2026-12-07.** The build of the compiler server
    and the drive, as in the first measure: `bin/build_omnet_ide`, one job of 8 cores with
    no network, from a depot with the compiled files of the build tool only. The sources
    are omnet-julia `3a3ac4a85` and projectured-julia `ee5a6045c`. A job of another session
    ran beside each run, with the load of one core (simulations of INET C++). The merged
    build was not made again: it takes the lists of `main`, which did not change.

    | The first build of the compiler server | The lists of 2026-11-26 | The new lists |
    |---|---|---|
    | Wall time of the command | 697.8 s | 725.9 s |
    | Memory of the job, largest (`memory.stat anon`) | 9.60 GiB | 9.43 GiB |
    | The job with its file cache (`memory.peak`, cap 24 GiB) | 14.11 GiB | 14.31 GiB |
    | Largest process (`VmHWM`), the loaded process in the save | 9.55 GiB | 9.66 GiB |
    | Largest process that writes a package file (`DataFrames`) | 0.72 GiB | 0.73 GiB |
    | Image file | 1,091 MiB | 1,101 MiB |
    | Start of the program in the report of the builder | 0.41 s | 0.4 s |
    | Packages with a list that fails | 4 | 0 |

    | The drive of 287 gestures | Merged branch, one run | Compiler server, the lists of 2026-11-26, one run | Compiler server, the new lists, two runs |
    |---|---|---|---|
    | Statements at the start of the window | 4 | 191 | 18 and 18 |
    | Statements in the gestures | 112 | 1,824 | 146 and 147 |
    | The sum | 116 | 2,015 | 164 and 165 |
    | Gestures that compile no statement | 263 | 195 | 260 and 259 |
    | Compile time of the statements of the sum | 1.39 s | 29.34 s | 2.04 s and 0.43 s |
    | Wall time of the start and the gestures | 232.3 s | 250.6 s | 229.7 s and 227.5 s |
    | Largest resident size of the run | 2.39 GiB | 2.01 GiB | 1.92 GiB and 1.89 GiB |

    - **M1 holds with the new lists:** 725.9 s against 2,005.6 s.
    - **M2 holds with the new lists:** 9.43 GiB, under the 10 GiB of D15 by 0.57 GiB. The
      two builds of this step give 9.60 and 9.43 GiB, and three builds of step 9 gave
      9.03, 9.50 and 9.66 GiB. So the memory changes by about 0.6 GiB from build to build,
      and the lists do not decide it.
    - **The time by step** (`builds.txt`): the app folder 4.1 s; the package files 60.2 s;
      the loaded process 600.9 s, of which the load 32.3 s, inference and machine code
      512.8 s and the save 51.0 s; the link 1.9 s; the results of the image for later edits
      51.7 s.
    - **The code that compiles when the program runs:** 164 and 165 statements, against
      116 of the merged program and 2,015 with the old lists. The difference of 48
      statements is in 13 of the 291 marks of the drive: one press of the return key
      gives 22 of them (methods of Base and of DataAPI for collections, such as `map`,
      `mapreduce`, `copyto!`, `collect_similar` and `defaultarray`), the start of the
      window 14, and a press on "Run" 5. 91 statements are in the two programs, 73 only in
      the program of the compiler server and 25 only in the merged one. The run is not
      slower.
    - **The count of M6 misses by 48 statements (41 %) on the omnet IDE.** On projectured
      it misses by 14 (4.7 %, step 15). The verdict is the owner's, in step 18.
    - **The checks.** `test/build.jl` in `environment/build` on our Julia: 123 pass, 1
      marked, as on the merged Julia. The parts of omnet-julia on our Julia are in step
      17; the guard `test_ide_gestures_compile_little` passes there.
  - **Data:** `/var/tmp/ide-build-memory/omnet-ide-builder-2026-12-06` holds the logs, the
    memory samples, the runs of the drive, the scripts and a README.
  - **Done 2026-12-06.** The omnet IDE builds with the compiler server through
    `bin/build_omnet_ide`, the program runs, and M1 and M2 are measured with the build
    command. Step 18 gives the verdicts.

### The switch

- [x] **17 (P, O). Each test part runs one time on our Julia** (M7).
  - **Started 2026-12-06** by the word of the owner ("yes, run step 17 and draft step 18").
  - **The conditions.** Our Julia `1.14.0-beta2.36`. Each run is the command of "Main is
    green" of its repository, in the worktree of this plan, with no network. The store of
    the test records is a copy (`PROJECTURED_TEST_RECORDS`), so no record of a run on our
    Julia becomes the record of `main`. The memory limit of a worker comes from the records
    of `main`, which are of the merged Julia: 1.25 times the peak there (`--memory-from
    auto`). The process of a worktree compiles each package of projectured with no
    recorded calls (`environment/worktree`).
  - **projectured-julia `ee5a6045c`, all the suites** (10 cores, 1h20m, job peak 22.7 GiB;
    the recording and then the tests of omnet-julia ran beside it on 8 other cores).
    - 799 parts. 792 end, 7 pass the memory limit of their worker: 3,567,997 pass, 1 fail,
      0 error, 3,823 marked.
    - *The 7 parts that pass the memory limit:* `test_json_view_natural_row`,
      `test_json_document_insertion_view`, `test_markdown_link_gestures`,
      `test_rst_link_gestures`, `test_research_to_widget`, `test_research_assistant_api`
      and `test_application_video`. Their limits were 1,630 to 2,077 MiB. With the default
      limit of 8 GiB for a worker, each one passes in a second run: 413 pass, 0 fail, and
      the peaks of their workers are 1.84 to 3.30 GiB.
    - *The 1 failure:* `test_editor_memory_cycle`, the check `isempty(unused)`
      (`test/projectured/performance/EditorMemoryCycleTest.jl`). The test names three
      known growths of the memory (`_MC_KNOWN_GROWTH`), and it fails when one of them does
      not show. In this run the third one did not show: the growth at the root that no
      holder explains. Four more runs of the part alone pass, each with 1 pass and 3 marked,
      as on `main`. So this check fails at some times on our Julia: 1 of 5 runs, and the
      run of the failure had the load of all the parts. The 8 stored records of the part on
      `main` each have 1 pass. The cause of the difference is not known.
    - *The memory of a worker* at a part on our Julia is 1.22 times that of the merged
      Julia at the median of 792 parts (against the record of the land run of step 13,
      `0a0de6469`). The largest ratios are 3.7 (`test_chart_time_axis`: 3.48 GiB against
      0.94 GiB) and 3.1 (`test_message_log_feed`: 7.98 GiB against 2.55 GiB). A worker
      runs many parts, so the number of one part depends on the parts before it.
  - **omnet-julia `3a3ac4a85`, with the lists of D23, against projectured-julia
    `ee5a6045c`** (8 cores, 1h12m for the two commands, job peak 17.0 GiB).
    - The suites of the test packages: 272 parts. 271 end, 1 passes the memory limit of
      its worker: 897,046 pass, 0 fail, 0 error, 400 marked. The 265 parts that the record
      of `main` holds have the counts of `main`.
    - *The 1 part that passes the memory limit:* `test_cosim_presentation` (limit
      1,783 MiB). With the default limit it passes in a second run: 23,476 pass, 4 marked,
      peak 1.95 GiB.
    - `test_routing_topology_graph` passed 8,192 MiB in its first worker and passed in a
      new worker. Its record on `main` is 7.99 GiB.
    - `test_repository_guards`, `test_build` and `test_native_samples`: 125 pass, 0 fail,
      88 marked, as on the merged Julia.
    - The memory of a worker at a part is 1.17 times that of the merged Julia at the
      median of 265 parts.
  - **So each part passes one time on our Julia.** 9 of the 1,071 parts of the two runs
    need a second run: 7 of projectured and 1 of omnet for the memory limit, which comes
    from the merged Julia, and `test_editor_memory_cycle` for a check that fails at some
    times.
  - **Open, for the owner.**
    1. A test part needs about 1.2 times the memory on our Julia. The tests stay on stock
       Julia (P11), so the limits of the workers stay right for them. The assistant
       recommends no change now.
    2. `test_editor_memory_cycle` fails at some times on our Julia. The assistant
       recommends no marker and no change of the test before the cause is known.
  - **Data:** `/var/tmp/ide-build-memory/tests-on-julia-1.14-2026-12-07`.
  - **Done 2026-12-07.** Step 18 gives the verdict on M7.
- [x] **18. The report of the conditions M1 to M8,** with each number and what it measures.
  The owner says if the builds switch. The switch is the juliaup override of the two
  repositories.
  - **Done 2026-12-07.** The owner gave a verdict for each point ("The verdicts of the
    owner" below), and the builds switched on the same day ("The switch" below).
  - **A draft of the assistant, 2026-12-07,** by the word of the owner ("yes, run step 17
    and draft step 18"). The verdict of each condition is the owner's. The column "Reading
    of the assistant" is a proposal, and the step stays open.
  - **The two systems.** "Merged" is the merged Julia `merged-next` (1.13.4) with the
    reactive build. "Compiler server" is our Julia `1.14.0-beta2.36` with CompilerServer.jl
    (the source of `67948ba`). Each build is one job of `bounded-run` with 8 cores and no
    network. The memory of a job is `memory.stat anon`: all its processes, with no file
    cache. Each row names the step that holds the conditions of its numbers. The numbers
    of step 18a in the rows M3, M4 and M8 are of our Julia `1.14.0-beta2.37` with the branch
    `julia-release-1-14` of CompilerServer.jl (`388b799`). The other numbers of these rows
    are of before the repair, for builds whose changes hold only the edit of the row.

    | | Condition and limit | Merged | Compiler server | Reading of the assistant |
    |---|---|---|---|---|
    | M1 | First build of projectured, wall time of the command; not longer (step 15) | 1,649.2 s | 512.6 s | holds: 3.2 times shorter |
    | M1 | First build of the omnet IDE, wall time of the command; not longer (step 16) | 2,005.6 s | 725.9 s | holds: 2.8 times shorter |
    | M2 | First build of the omnet IDE, memory of the job; under 10 GiB (step 16) | 28.25 GiB | 9.43 GiB | holds, with 0.4 to 0.6 GiB of room |
    | M2 | The largest process that writes a package file in that build; under 3 GiB (step 16) | 2.21 GiB | 0.73 GiB | holds for the build; open point 3 |
    | M3 | Edit of the body of a function, wall time of the build command; not longer (this step, and step 18a) | 37.1 s | 7.9 to 9.1 s, a file of changes; 36.1 and 36.2 s, a file of changes, when a name that left an export line is in the changes | holds: 4.1 to 4.7 times shorter, 0.9 to 1.0 s shorter after a name left, and 10.3 to 10.7 s shorter after a name came and stays (26.4 to 26.8 s, the third chain of step 18a); open point 1 |
    | M3 | A new `import` line; not longer (this step) | 29.7 s | 8.5 s, a file of changes | holds: 3.5 times shorter |
    | M4 | An exported name comes; a file of changes, and not longer (this step, and step 18a) | 33.1 s | 26.3 s, a file of changes; 27.4 s, a file of changes, when a body edit is in the changes | holds: 1.2 to 1.3 times shorter; open point 1 |
    | M4 | An exported name leaves; a file of changes, and not longer (this step, and step 18a) | 49.4 s | 19.3 to 19.4 s, a file of changes; 36.5 s, a file of changes, when a body edit is in the changes | holds: 1.4 to 2.6 times shorter; open point 1 |
    | D10 | A new global variable with no `const`; a new module (the known difference; this step) | 29.6 s; 29.5 s | 113.7 s; 90.0 s, the whole image | accepted by D10 |
    | M5 | Start of the executable of projectured: the median of 20 starts of `--build-info` (step 14) | 48.7 ms | 312.8 ms | accepted by D17 |
    | M6 | Statements that compile in the drive of projectured, 174 gestures; not more (step 15) | 296 | 310 and 310 | 14 more (4.7 %); the run is not slower |
    | M6 | Statements that compile in the drive of the omnet IDE, 287 gestures; not more (step 16) | 116 | 164 and 165 | 48 more (41 %); the run is not slower |
    | M7 | Each test part passes one time on our Julia (step 17) | not applicable | projectured: 799 of 799 parts; omnet: 272 of 272 parts and its three other suites; 9 parts in a second run | holds |
    | M8 | The unit tests and the gates of the compiler server (step 15, 2026-12-06; step 18a) | not applicable | 473 of 473; the gates `project_run`, `changes` and `executable` pass. With the repair of step 18a: 483 of 483, and the three gates pass | holds |

  - **The edit measure of this step, 2026-12-07** (M3, M4, D10). The assistant chose the
    edits and the order.
    - *Conditions.* A chain is one job with 8 cores and no network: the first build of
      projectured with `bin/build_projectured`, and then edits of the sources, each with a
      build of the same output. The edits add up. Merged: a worktree of `main` `946a3c3fc`.
      Compiler server: the plan branch `68356ed77`. Each number is the wall time of the
      build command of one build. After each build the program started, and it printed the
      edited text. A job of another session with the load of one core ran beside the
      first two chains.
    - *The edits.* Body: one more word in the text of an error message of
      `run_application_command` (`Application.jl`). Import: a new line
      `import ..PaneModule` in `ApplicationModule.jl`. Export: the name `_format_kinds`
      comes into an `export` line of `source/kernel/agent/AgentModule.jl`, and leaves it
      again (the edit of the steps 11 and 12). Global: a new line `p18_counter = 0`.
      Module: a new module `P18Module`.
    - *The first chain,* the same six edits for each system. The memory is the largest
      `memory.stat anon` of the job in the build.

      | Build | Merged | Compiler server | Its form with the compiler server |
      |---|---|---|---|
      | first | 1,372.2 s, 23.87 GiB | 525.0 s, 8.12 GiB | the first build |
      | body | 37.1 s, 2.31 GiB | 8.0 s, 1.62 GiB | a file of changes |
      | import | 29.7 s, 2.40 GiB | 8.5 s, 1.71 GiB | a file of changes |
      | export comes | 33.1 s, 2.41 GiB | 166.9 s, 4.62 GiB | the whole image |
      | export leaves | 49.4 s, 2.39 GiB | 19.4 s, 3.15 GiB | a file of changes |
      | global | 29.6 s, 2.43 GiB | 113.7 s, 4.39 GiB | the whole image (D10) |
      | module | 29.5 s, 2.46 GiB | 90.0 s, 4.67 GiB | the whole image (D10) |

      Each merged build of an edit writes an overlay. Its compile step takes 4.7 to 5.0 s,
      and the other 25 to 45 s are the build tool: its start, the resolve, the bundle.
    - *Two more chains with the compiler server,* because step 11 gave a file of changes
      in 25.1 s for the edit "export comes", and the first chain gave the whole image.

      | The second chain | | The third chain | |
      |---|---|---|---|
      | first | 515.7 s | first | 513.4 s |
      | export comes | 26.3 s, a file of changes | body | 7.8 s, a file of changes |
      | export leaves | 2.9 s, nothing changed | export comes | 164.0 s, the whole image |
      | body | 7.8 s, a file of changes | export leaves | 19.3 s, a file of changes |
      | export comes | 166.2 s, the whole image | body, a second word | 121.0 s, the whole image |
      | export leaves | 19.4 s, a file of changes | export comes | 11.3 s, a file of changes |
      | import | 19.5 s, a file of changes | body, a third word | 101.9 s, the whole image |
      | export comes | 7.1 s, a file of changes | | |

    - *The result.* A file of changes carries each change since the last whole image. When
      these changes hold the export edit and a body edit, the build writes the whole image:
      5 of 5 such builds, 101.9 to 166.9 s. The export edit is "comes" in 4 of them and
      "leaves" in 1. The body edit is the first of the two in 3 of them and the last in 2.
      When the changes hold only one of the two, the build writes a file of changes: 7.8 to
      26.3 s. The last "export comes" of the second chain carries only the import line,
      because the image of before holds the name.
    - *The cause, as far as the records of the store show it.* The export edit makes the
      two loops run again that export the names of the kernel (`KernelModule.jl:15`,
      `ProjecturedKernel.jl:56`). So the check of the written pages (step 11) runs around
      the evaluations of the build. With the body edit in the changes, these evaluations
      write 8,681 to 196,953 words of the image (three builds), and 4 of them have no owner
      that the check knows. The reason of the build is "an evaluation wrote the word
      +230de580 of the image, whose owner a search from the globals did not find, and 3
      more words" (the second chain). With no body edit, they write 154 to 199 words (four
      builds), and the check accepts each one. The 4 words are two words side by side that
      change from 0 to a pointer, and two words in which two bytes change.
    - *The cause, found 2026-12-07* by the word of the owner ("yes, find the cause"), with
      reads and measures only. No code of a repository changed.
      - The words are in the table of the global roots of the Julia runtime
        (`jl_global_roots_list` and `jl_global_roots_keyset` of `src/staticdata.c`). It is
        the table of point 4 of step 12, which the owner map gives no class. A probe in a
        process from the image of a first build shows it: the two pointer words are the
        slots 16640 and 16641 of the list, and the two other words are words of the key
        set, a memory of 32,768 items of 16 bits.
      - The definition of a method adds to the table each string literal of its body that
        the table does not hold (`jl_encode_as_indexed_root` in `src/ircode.c` calls
        `jl_as_global_root`). One new value writes one word of the list and one word of
        the key set. The two values of the measured build are the new string of the body
        edit and the string `", "` of the same body.
      - The table of the image does not hold each string of its methods. Of the 4,951
        methods of the packages of projectured that hold a string as a root, 1,402 hold a
        string that the table does not hold (336 distinct strings). So a body edit with no
        new string can also write the table. One more chain shows it: with an export edit
        in the changes, the body edit `return Cint(1)` to `return Cint(1) + Cint(0)` gives
        the whole image in 121.7 s, and the check names 2 words.
      - In the measured builds the check accepts each other word: 196,879 of the 196,952
        words that differ are accepted, 69 have a class of their own, and 4 are the table.
      - Not searched: why the table of the image does not hold these 336 strings.
      - Data: the folder `cause` of the data folder below.
    - *The steps 11 and 12* measured the export edit as the only edit after a first build.
      Each case of the gate `changes` has one edit, and its last case has two: a body edit
      and a new function. So no check had an export edit and a body edit in one build.
    - *Not measured:* an export line of a module of another package; the same edits on the
      omnet IDE; a second run of the first chain.
    - *Data:* `/var/tmp/ide-build-memory/edits-2026-12-07` (the README has the tables, the
      scripts and the records of the store after each build of the two last chains).
  - **What each number measures, and what is not measured.**
    - *M1.* One build of each system. The lists of the build of the compiler server are
      those that were recorded on our Julia (D21, D23). The merged build runs its workload
      for a trace; a build with the compiler server runs no workload (D20). In the merged
      build of step 15 and of this step, the lists of 11 packages of `main` fail on the
      merged Julia, because more than 10 % of their lines do not resolve. The first builds
      of the edit measure, with one more job beside the merged one: 1,372.2 s merged, and
      513.4 to 525.0 s with the compiler server (three builds).
    - *M2.* The two builds of step 16, with the build command, gave 9.60 and 9.43 GiB.
      The builds of the steps 8 and 9, before the builder had this way, gave 8.8 to
      9.66 GiB. The limit was 8 GiB before D15.
    - *M5.* The omnet IDE: 0.06 s against 0.4 s for one start in the report of the builder
      (step 16), and 435 ms for the median of 10 starts with the compiler server (step 9).
      The start from a cold file cache and the time to the first frame are not measured.
    - *M6.* A statement is one line of `--trace-compile` in one run of the drive. The
      gestures that compile nothing take the same time in the two programs. The run speed
      of code that does numeric work is not measured.
    - *M7.* The tests ran with the lists of the two branches. 8 parts passed a memory
      limit that comes from the merged Julia, and one check fails at some times (step 17).
    - *M8.* The gates `changes` and `executable` compare the program of a rebuild with the
      program of a whole build of the same sources (D16). They ran on our Julia with commit
      36 and the source of CompilerServer.jl that the builds of this report use.
    - *The steps 7 to 14* measured programs of our Julia before commit 36 (the fault of
      the zeros in inline union fields). Their build times, memory and start times were
      not measured again. The rows M1 to M4, D10, M6 and M7 of this table are of commit 36.
  - **Open points for the owner.**
    1. *M3 and M4 when the changes hold an export edit and a body edit* (the edit measure
       above). Before the repair each such build wrote the whole image: 101.9 to 166.9 s,
       against 29.5 to 49.4 s for a merged build of an edit. D10 says that an exported name
       that comes and one that leaves block the switch. The cause was the open point 4 of
       step 12: the owner map had no class for the table of the global roots of the
       runtime, and the definition of a method with a string literal writes that table.
       - **Repaired on the branches by step 18a** (D24, the first way, by the word of the
         owner). Each such build now writes a file of changes: 27.4 s when a name comes,
         and 36.1 to 36.5 s when a name leaves and for each body edit after it.
       - **Landed and pushed 2026-12-07** by the word of the owner ("yes, land and push"):
         the commits of the compiler server are on its `main` (`ee36565`), on GitHub. A
         build of projectured takes CompilerServer.jl from there. Commit 37 of our Julia
         (`62c0006b64`) stays local, as the branch of our Julia is.
       - **Measured 2026-12-07** by the word of the owner ("yes, run the chain"): a body
         edit after a name came into an export line and stays there. One chain on
         projectured, one job with 8 cores and 16 GiB and no other job, with
         CompilerServer.jl from GitHub (`ee36565`). Each number is the wall time of
         `bin/build_projectured`: the first build 518.3 s; the name comes 26.4 s; a body
         edit 26.6 s; a body edit with no new string 26.4 s; a second word 26.8 s. Each
         build of an edit writes a file of changes: 196,944 words of the image differ, and
         the check accepts each one. The merged build of a body edit takes 37.1 s. Data:
         the folder `repair/cs7` of the data folder.
    2. *M6 on the omnet IDE.* The program of the compiler server compiles 48 statements
       more in the drive (164 against 116), and it is not slower. On projectured the
       difference is 14. The limit says "not more code".
    3. *M2, the 3 GiB of a package binary.* The number came from the start of the IDE from
       source (`bin/omnet_ide` of the checkout, 2026-12-03), where the largest process
       that writes a package image needed 7.3 GiB (`ProjecturedPlatform`). A build with
       the compiler server writes no package image for a package of the two repositories:
       their code is in the image of the program. The start from source on our Julia was
       not measured. Open since step 8.
    4. *The lists after the switch.* A package has one list, and the lists of the two
       branches fit our Julia. On the merged Julia 29.6 % of their lines for projectured do
       not resolve (step 15), so a test run there compiles more after the lists land.
       The tests stay on stock Julia (P11). **Closed by D25:** the tests move to our Julia,
       in a plan of their own.
    5. *What lands at the switch.* The branch of projectured-julia (the lists, the order of
       a recording, this plan), the branch of omnet-julia (the second build environment,
       the lists), and the documents of CompilerServer.jl (`698afdc`). Commit 36 of our
       Julia is local and not pushed. No land and no push were made for the steps 14 to 18.
    6. *The two points of step 17:* a test part needs about 1.2 times the memory on our
       Julia, and `test_editor_memory_cycle` fails at some times there.
    7. *Faults of the sources that the measures found and this plan does not correct:* the
       warning "The agent did not stop" at the end of each program
       (`stop_agent_connection!(::Nothing)`); 13 of 142 examples fail in the workload of
       ProjecturedExample (step 15); two build tests of omnet-julia fail when a real build
       left `build/omnet_ide` (step 16).
  - **The verdicts of the owner, 2026-12-07.** The assistant asked one question in each
    message. The rows M1, M2 (10 GiB), M3, M4 and M8 meet their limit as it is written, M5
    has D17, and the two known differences have D10. The other points got these answers:

    | Point | The question of the assistant | The answer of the owner |
    |---|---|---|
    | M6 on the omnet IDE (open point 2) | "Do you accept the 48 more statements of the omnet IDE as good enough for the switch?" The message gave 164 against 116 statements, and 2.04 s against 1.39 s of compile in a drive of 230 s. | "yes, I accept it" |
    | M2, the 3 GiB of a package binary (open point 3) | "Do you accept that the 3 GiB limit holds for the build, and that the start from source stays outside the switch?" | "yes, I accept it for the switch" |
    | M7 (open point 6) | "Do you accept that the test condition holds for the switch, with these two notes kept for later?" The two notes: a test part needs about 1.2 times the memory on our Julia, and `test_editor_memory_cycle` fails at some times there. | "yes, I accept it" |
    | The three faults of the sources (open point 7) | "Do you accept that these three faults stay outside the switch?" | "yes, I accept it" |
    | The order of the switch (open point 5), and the lists after the switch (open point 4) | "Do you agree with this order, and does the correction change your answer on the test point?" | "yes, I agree, and my answer stays", and D25 in the same message |
    | What comes first | "Do I finish the switch of the builds first, and write a separate short plan for the move of the tests and the retirement of the merged Julia?" | "yes, finish the switch first" |

    - *Two corrections that the assistant made to the owner before the answers.* (1) A run
      of all the test parts in the worktree does not measure what the new lists cost the
      tests: in a worktree each package compiles with no list (`compile-ahead.md`,
      Decision 12). (2) The tests do not all stay on the merged Julia after the switch: a
      test run of the worktree tool and CI stay as they are, and a `julia` command that a
      person types in the main checkout runs on our Julia, because the juliaup override
      applies to each `julia` command there.
    - *The small measure of the lists,* by the word of the owner ("yes, run the small
      measure"), before D25: the suite `test_json` in the form of the main checkout, on the
      merged Julia 1.13.4, one job of 8 cores, with one job of another session beside it.
      Each time is the wall time of the command.
      - With the lists of `main` (`ef91c5a0e`): the load with its compile 390.5 s; two
        runs of the suite, 48.9 s and 33.3 s.
      - With the lists of the branch: the load failed after 275.4 s, because the compile
        of ProjecturedPlatform ended with signal 9 (the memory of the job: the largest
        value 13.2 GiB, and the limit of the job went from 16 to 9.2 GiB). The first run
        of the suite compiled the rest in 586.0 s, and the second run took 51.1 s.
      - Each of the four runs: 23 parts done, 1,443 checks pass, 0 fail, 0 error.
      - With the lists of the branch, 80 of the 358 recorded calls of ProjecturedKernel
        and 4,746 of the 16,305 of ProjecturedPlatform do not resolve on Julia 1.13.4.
        That is more than 10 %, so the precompilation of the two packages fails by the
        rule of `compile-ahead.md`: the calls that resolve compile, and each load of the
        package shows a warning.
      - Not repeated. One run for each state gives no verdict, and D25 moves the tests
        to our Julia. Data: the folder `repair/lists` of the data folder of step 18.
    - *Each land and each push still needs the explicit word of the owner.*
  - **The switch, in the order that the owner agreed to.** The owner approved the parts
    3 to 6 on 2026-12-07: "yes, land and push", the answer to the question "Do I do these
    four actions: the land and push of projectured, the land and push of omnet-julia, the
    push of our Julia to your fork, and the new Julia setting of the two repositories?"
    1. [x] The plan branch of projectured is on top of `main` (`ef91c5a0e`), in its
       worktree, by the word of the owner ("yes, rebase and run the tests"). No conflict.
       The rule for a land changed on `main` on 2026-12-07: a land runs the suite of each
       package that the branch changes, and no suite of a package that depends on it. The
       branch changes the precompile tool, so the suite is `ProjecturedPrecompileTest
       test_precompile`: 4 parts done, 65 checks pass, 0 fail, 0 error, 50 s.
    2. [x] ~~A check that the assistant proposed after D26: a build of the omnet IDE with a
       stock Julia from the two branches, in the form of a main checkout, and the start
       of its program.~~ **Not run, by the word of the owner** (D26): no stock Julia is
       installed for it, and each colleague chooses the Julia.
       - *What the two branches change for a Julia with no hooks* (read 2026-12-07). The
         builder of projectured with its three ways is on `main` since step 13. The
         branch of projectured changes the recording of the lists and the lists. The
         branch of omnet-julia changes a help text, one `if` that is false on such a
         Julia (`source/tool/build_binary.jl`), a second build environment and the
         lists. So the land changes no build code for a stock Julia: it changes the
         lists. On Julia 1.13 a part of their lines does not resolve (the small measure
         above), so a program compiles more when it runs, and a package whose list has
         more than 10 % of such lines shows a warning at each load.
       - *No build with a stock Julia ran:* not for step 13, and not for this check. The
         machine has the stock Julia 1.12.7 and no stock Julia 1.13, and the colleagues
         use 1.13. The download of Julia 1.13.4 into a temporary folder was denied by the
         permission check of the session, so the install needs the word of the owner.
       - *One try with the plain way on the merged Julia* (`bin/build_omnet_ide --no-reactive
         --no-prelink`, in the form of a main checkout, with no network) stopped after 28 s
         at the resolve of the app project: Pkg asked for a version of DataStructures that
         no depot holds, and it can not download. The registry of the machine got newer
         versions when `Pkg.update("CompilerServer")` ran with the network for step 18a.
         So this try shows nothing about the build. A build with a new app project needs
         the network on this machine now.
       - *What a person sees when a list fails,* from the code: the default of the
         preference `precompile_failure` is `"warning"`, so each load of the package, and
         each start of a program that holds it, shows one warning for that package.
    3. [x] The plan branch of projectured lands on `main`, with a push.
       - Done 2026-12-07: `main` went forward from `ef91c5a0e` to `b321d0fe2`, the 28
         commits of the branch, and the push sent them (`origin/main` = `b321d0fe2`).
    4. [x] The branch of omnet-julia goes on top of its `main` (1 commit behind), its land
       checks run, and it lands, with a push.
       - Done 2026-12-07: `main` of omnet-julia went forward from `a12fcd6b7` to
         `e7007024f`, the 2 commits of the branch (`eafae2a50` and `e7007024f`), and the
         push sent them.
       - *The rebase, 2026-12-07,* in the worktree, with no land: the 2 commits are on top
         of `main` `a12fcd6b7`, and the branch is at `e7007024f`. The commit of `main` that
         came in changes `CLAUDE.md` only: the rule for a land.
       - *The land checks, on `e7007024f`,* on the merged Julia with the worktree of
         projectured (`182cda443`) beside it, with no network. The branch changes the
         build, so the checks are the two commands of the rule for the build.
         - `test_repository_guards`, `test_build` and `test_native_samples`
           (`test/runtests.jl --only`): 125 pass, 0 fail, 0 error, 88 marked. One job of 4
           cores with 16 GiB: 47m11s, most of it the compile of the packages after the
           rebase, and the largest memory of the job is 14.8 GiB.
         - `test/build.jl` in `environment/build`: 123 pass, 1 marked. 18 s.
         - The counts are those of step 16 and step 17.
       - *The lists of the branch on Julia 1.13.4,* from the warnings of the first check:
         in each of the 19 packages of omnet-julia with a list, 25 % to 37 % of the
         recorded calls do not resolve (OmnetIde: 2,418 of 7,446; OmnetPresentationExample:
         3,101 of 11,562). So each of the 19 lists fails by the rule of 10 % on that
         Julia. The logs of the tests of step 17, on our Julia, hold no such warning.
    5. [x] The 3 local commits of our Julia (35, 36 and 37) go to the fork `levy/julia`, so
       that a colleague can build our Julia (D26).
       - Done 2026-12-07: the branch `linked-products-1.14` of the fork went forward from
         `4a2d85356f` to `62c0006b64`.
    6. [x] A new juliaup channel links to the tree of our Julia, and the override of the
       two repositories moves from `merged` to that channel.
       - Done 2026-12-07: the channel `compiler-server` (a name that the assistant
         proposed in the question) links to
         `julia-linked-products-1.14/usr/bin/julia`. The override of
         `workspace/projectured-julia` and of `workspace/omnet-julia` changed from
         `merged` to `compiler-server`, and `julia --version` gives `1.14.0-beta2` in
         each. The channel `merged` stays, and it is still the default of juliaup. The
         way back is `juliaup override set merged` in each checkout.
       - The tool `julia-worktree` names its Julia by itself, so a test run of a
         worktree stays on the merged Julia until the plan for the tests (D25).
    7. [x] In each main checkout: `Pkg.update("CompilerServer")` in the build environment of
       the compiler server, and one build of each program.
       - Done 2026-12-07. One job of 8 cores with 16 GiB, with the network, and one job
         of another session beside it. Each build runs from its main checkout with the
         `julia` of the override, into an output folder of its own, so the `build`
         folder of the checkout stays as it was. The build made the manifest of the
         build environment by itself: it holds the tree `f147ab5` of CompilerServer.jl
         (`ee36565`).
       - projectured (`b321d0fe2`): `bin/build_projectured` ends with exit code 0 after
         996.7 s of wall time, with the resolve of the build environment and the first
         compile of the builder in the depot of the user. `projectured --build-info`
         ends with exit code 0 and no line on the error output.
       - The omnet IDE (`e7007024f`): `bin/build_omnet_ide` ends with exit code 0 after
         811.9 s of wall time. `omnet_ide --help` ends with exit code 0 and no line on
         the error output.
       - The memory of the job, with the file cache, reached its limit of 16 GiB. No
         process was stopped.
       - Data: the folder `repair/switch` of the data folder of step 18.
    8. [x] The new name of the branch and of the worktree of our Julia (D27). The branch
       has its name. The folder of the worktree keeps the old name: section 11 holds this
       open point.
       - Done 2026-12-07, local: the branch of the worktree has the name
         `compiler-server-1.14`. It still follows `linked-products-1.14` of the fork.
       - *The move of the worktree folder failed, and it is undone.* A built tree of
         Julia holds its own path: 68 links under `usr` (`usr/share/julia/base`, each
         standard library) point to the old folder by a full path, and `sys.so` and
         `libjulia-internal.so` hold the path 415 and 79 times. From the new folder the
         Julia did not find `Pkg`, and no compiled file was valid. The folder is
         `workspace/julia-linked-products-1.14` again, the juliaup channel points to it,
         and the compiled files are valid. Between the move and the move back, about
         3 minutes, `julia` did not work in the two repositories. So the new folder
         name needs a build of Julia in the new folder, and then each depot compiles
         its packages again.
       - Done 2026-12-07, by the word of the owner: "yes, land and push", the answer to
         the question "Do I push the Julia branch to your fork under the name
         compiler-server-1.14, delete the old name linked-products-1.14 on the fork, and
         land and push the document commit of the compiler server and the two plan
         commits of projectured?"
         - The fork `levy/julia` has the branch `compiler-server-1.14` at `62c0006b64`,
           and the local branch follows it. The name `linked-products-1.14` is removed
           from the fork. No open pull request used it.
         - `main` of CompilerServer.jl went forward from `ee36565` to `d349319`, and the
           push sent it: `julia-changes.md` names the branch `compiler-server-1.14` of
           the fork. The source of the package did not change.
         - `main` of projectured-julia went forward from `b321d0fe2` to `1e09ac091`,
           the two plan commits, and the push sent them. A push that changes only
           `plan/` starts no CI run.
       - Open: the folder of the worktree keeps the name
         `workspace/julia-linked-products-1.14`. The assistant recommends the new
         folder name at the next build of that Julia.
       - In this plan, the name `linked-products-1.14` in a record of before D27 is
         the same branch.
    9. [x] The default channel of juliaup, by the word of the owner ("udpate the default
       julia channel too"): `juliaup default compiler-server`, 2026-12-07. Each `julia`
       command of this machine outside a folder with an override runs our Julia. The
       channels `merged` and `1.12` stay. Only the release guide uses `1.12`
       (`julia +1.12`).
    10. [x] The start from source and the build in place, in each main checkout, 2026-12-07.
       - *A fault of the old build folder.* `bin/omnet_ide --help` failed one time: "the
         store .../build/omnet_ide/reactive-store was founded for another package: what
         the binary holds, or its workload, changed since". The folder `build/omnet_ide`
         was of the merged Julia, of 2026-12-06, and the land changed the lists. The second
         start passed. A person with an output of the merged way gets this error at the
         first start from source after each change of the lists, until a build replaces
         the output.
       - *The builds in place,* which the assistant told the owner before it ran them:
         `Pkg.update("CompilerServer")` in the build environment (the tree of `d349319`),
         then `bin/build_omnet_ide` (676.5 s) and `bin/build_projectured` (740.6 s), each
         into its default output. The old output of the merged way went. Each binary
         starts. One job of 8 cores with 20 GiB, 14.6 GiB at most with the file cache.
       - *The starts from source after it:* `bin/omnet_ide --help` 13.3 s and 18.6 s;
         `bin/projectured --help` 372.9 s, because the packages compile one more time
         after the build, and then 9.6 s. Each ends with exit code 0.
       - Data: the folder `repair/post-checks` of the data folder of step 18.
  - **The post for the colleagues** ("Install, run, build", pinned in Google Chat), by the
    word of the owner ("update the pinned Google post now"). The checks of its commands,
    2026-12-07:
    - A new clone of the fork branch and `make -j8` in a temporary folder: 13.3 s and
      380.6 s on 8 cores, the tree takes 2.2 GB, and the Julia has the hooks.
    - Each clone address of the post answers with no login, but `omnetpp/omnetpp-julia`,
      which needs one.
    - The omnet IDE needs 4 folders beside it: `projectured-julia`,
      `AgentClientProtocol.jl`, `ClaudeCodeACP.jl` and `ModelContextProtocol.jl`. The
      folder `PackageCompiler.jl` is not needed: each build environment takes its
      compiler from GitHub. `AutoIntegration.jl` is a need of the package `Projectured`
      only, and the omnet IDE does not load it.
    - Not run, by the word of the owner: a standard Julia 1.13 or 1.14. Not run: the start
      of a window with a sample project.
    - **For step 19:** with a standard Julia, a build still prints how to get the branch
      `merged` (`describe_reactive_build` in `ReactiveBuild.jl`, and the message of
      `LinkedExecutable.jl` about `--sysimage-prelink`). The post tells a colleague that
      this text is old.
- [x] **18a (J, CS). The table of the global roots of the runtime gets a class in the check
  of the written pages** (D24). It repairs open point 1 of the draft of step 18, and it
  closes point 4 of step 12. Check: the tests of Julia, the unit tests and the three gates
  of the compiler server with a new gate case, and the edit measure on projectured.
  - **Started 2026-12-07** by the word of the owner ("yes, repair it the first way"). No
    land and no push.
  - **The parts** (fixed at the start):
    1. [x] (J) Commit 37 of our Julia: `jl_global_roots_list` and `jl_global_roots_keyset`
       are exported, with a test. The build of Julia, and its tests `compile_apart` and
       `use_record`.
       - Done 2026-12-07: commit `62c0006b64` on the branch `linked-products-1.14`, local
         (7 lines in `src/julia_internal.h` and `src/staticdata.c`, 13 lines of the test in
         `test/compile_apart.jl`). The branch has 37 commits, 29 files, 2,394 lines added and
         89 removed against `v1.14.0-beta2`.
       - The build (`make -j8`, 8 cores) takes 4m09s, and the library exports the two
         symbols (`nm -D usr/lib/libjulia-internal.so`). The tests `compile_apart` and
         `use_record` give 43 of 43 checks (39 before, and the 4 of the new test).
    2. [x] (CS) The owner map gives the two memory objects of the table and their data
       the class "accepted" (`pages_global_roots!` in `src/pages.jl`), with unit tests.
       With a Julia that does not export the variables, the map is as before.
       - Done 2026-12-07: commit `5b98077` on the branch `julia-release-1-14` of
         CompilerServer.jl, local. The unit tests give 483 of 483 checks (473 before).
       - *A limit, in the code comment and in the design document.* The walk gives the
         class to the table that the results process has at the walk. The runtime packs a
         full list in place, or it copies the list to a new memory object outside the
         image (`jl_idset_put_key` in `src/idset.c`). A part of the table that left the
         image before the walk gets no class, and a process that still writes that part in
         the image gives the whole image. That is slow, and it is not wrong.
       - In the process of the unit tests, the data of one of the two memory objects is in
         the image, so the unit test checks the class of one of them. The gate cases of
         part 3 are the test of the two.
    3. [x] (CS) The generated test project gets a body edit with a new string, and the
       gate of the changes gets two cases: that edit alone, and that edit with an export
       that makes the build evaluate the loops again. The answer must be a file of
       changes.
       - Done 2026-12-07: commit `388b799` on the same branch, local. The edit is "the
         body of a leaf function of the application with a new text", and
         `bench/check_edits.jl` passes for it.
       - *Found: the place of the method decides.* The check starts before the first
         statement that runs again, so it sees the definition of a method only after such a
         statement. The first form of the edit took a function of the low package. The
         build defines it before the loops of the application, and the gate passed with
         the class turned off. So the edit takes a function that the application defines
         after its loops. On projectured the edit of the measure is in the platform, after
         the loops of the kernel.
       - *The cases fail with no class.* One run of the gate with the class turned off (a
         temporary edit, not committed) fails for three cases with the whole image: the
         pair (2 words of the table), and the two edits that take a name out of an export
         line of the low package (18 words each). The gate asked for no way for these two
         edits. They are now in the list of the edits that a file of changes must carry.
    4. [x] (CS) The design document and the document of the changes of Julia.
       - Done 2026-12-07: commit `3225d36` on the same branch, local.
         `documentation/design/architecture.md` has the class, the reason why a write into
         the table changes no result of the program, the place of the check among the
         evaluations and the limit. `documentation/design/julia-changes.md` has change 29
         and the state of the branch of Julia.
    5. [x] The unit tests and the gates `project_run`, `changes` and `executable` on the
       new Julia.
       - Done 2026-12-07, on our Julia `1.14.0-beta2.37` with the source of `388b799`. The
         unit tests: 483 of 483 checks, 2m50s. The gate `changes` passes in 9m18s,
         `executable` in 8m34s, and `project_run` in 3m30s. Each gate is one job with 8
         cores and a limit of 8 GiB, alone; the largest memory of a job is 6.2 GiB.
    6. [x] The edit measure on projectured with the new Julia and the branch of the
       compiler server: body, export comes, export leaves, a body edit with no new
       string, a body edit with a new string.
       - Done 2026-12-07. *Conditions:* as the edit measure of step 18: a chain is one job
         with 8 cores, a limit of 16 GiB and no network, and no other job of `bounded-run`
         ran. The build environment took CompilerServer.jl from the local branch by a
         temporary path source, which is not committed. A time is the wall time of
         `bin/build_projectured`; the memory is `memory.stat anon` of the job.
       - *The first chain,* with the same edits as the chain of the cause search:

         | edit | before the repair | with the repair |
         |---|---|---|
         | body | 8.0 s, a file of changes | 9.1 s, 1.62 GiB, a file of changes |
         | export comes | 171.4 s, the whole image | 27.4 s, 3.50 GiB, a file of changes |
         | export leaves | 19.9 s, a file of changes | 8.1 s, 1.65 GiB, a file of changes |
         | body, no new string | 121.7 s, the whole image | 8.0 s, 1.58 GiB, a file of changes |
         | body, a second word | 7.4 s, a file of changes | 7.9 s, 1.63 GiB, a file of changes |

         The check of "export comes" accepts each word: 197,612 words differ, and 0 are
         not accepted. With the repair, "export leaves" gives the export line of the first
         image back, because no build wrote a new image. So the last three builds hold no
         export edit, and no check runs in them.
       - *The second chain,* which the assistant added for a name that leaves the image:
         the sources of the first build have the edit "export comes".

         | edit | with the repair |
         |---|---|
         | body | 7.9 s, 1.64 GiB, a file of changes |
         | export leaves | 36.5 s, 3.94 GiB, a file of changes |
         | body, no new string | 36.2 s, 3.95 GiB, a file of changes |
         | body, a second word | 36.1 s, 3.93 GiB, a file of changes |

         Each of the last three builds runs the replay of the shown names and the check:
         197,595 words differ, and 0 are not accepted. The executable of each build of the
         two chains starts and shows the edited text.
       - *The third chain,* by the word of the owner ("yes, run the chain"), after the land
         of the compiler server part: a name comes into an export line and stays there.
         The build environment took CompilerServer.jl from GitHub (`ee36565`).

         | edit | with the repair |
         |---|---|
         | first build | 518.3 s |
         | export comes | 26.4 s, a file of changes |
         | body | 26.6 s, a file of changes |
         | body, no new string | 26.4 s, a file of changes |
         | body, a second word | 26.8 s, a file of changes |

         Each build of an edit runs the check: 196,944 words differ, and 0 are not
         accepted.
       - *Not measured:* the same edits on the omnet IDE; a second run of each chain.
       - *Data:* `/var/tmp/ide-build-memory/edits-2026-12-07/repair` (the README of the
         data folder has the tables, the logs and the scripts).
  - **State after the parts, 2026-12-07.** Commit 37 of our Julia and the three commits of
    CompilerServer.jl are local. The merged Julia does not build with the compiler server,
    so the repair changes no build of `main`.
  - **The compiler server part is landed and pushed, 2026-12-07,** by the word of the owner
    ("yes, land and push").
    - The branch `julia-release-1-14` was 4 commits ahead of `origin/main` (`80b51fc`) and
      7 behind. The 7 are document and plan commits of another session, and they change
      no file of the 4. A rebase put the 4 on top, so they have new hashes: `2e07ecc` (the
      document commit of commit 36 of Julia, `698afdc` before), `1f60f8e` (`5b98077`),
      `18e09a3` (`388b799`) and `ee36565` (`3225d36`). The source, the tests and the
      generator are those of the tested commit: the diff is empty.
    - `main` of CompilerServer.jl went forward to `ee36565`, and the push sent these 4
      commits: `origin/main` = `ee36565`.
    - The build environment of the compiler server of this worktree and of the worktree of
      omnet-julia took the new commit (`Pkg.update("CompilerServer")`, tree `f147ab5`).
      Its manifest is not in git, so each other checkout needs the same update one time.
    - Commit 37 of our Julia stays local. The tree of our Julia is built at that commit.
- [x] **19 (P, O). The merged way leaves the builder** (P13), and the build guide, the setup
  guide and the document of the builder describe the build as it is then.
  - **What is built (2026-12-07).** The six parts are built on the branch
    `builds-with-the-compiler-server` of the two repositories. The two repositories land
    together, because omnet-julia reads the builder of projectured-julia by its path. Two
    things stay open for the owner: the offer of alsa-lib in a distribution build (19e),
    and when the lists are recorded again (19f).
  - **Landed and pushed on 2026-12-07, by the word of the owner** ("yes, land and push").
    `main` of projectured-julia went forward from `1e09ac091` to `3eac0262c`, and `main` of
    omnet-julia from `e7007024f` to `6d933f027`. The old file
    `environment/build/Manifest.toml` of the two main checkouts is deleted. The two
    worktrees, their depots and their branches are removed. The CI run 47877988449 of
    projectured-julia for `3eac0262c` was in the queue when the plan closed.
  - The plain way stays: each Julia with no hooks of the compiler server builds the
    program whole, as today (D26). The guides name our Julia with the compiler server as
    the recommended setup, and a stock Julia as a setup that works.
  - **Started 2026-12-07** by the word of the owner ("continue with step 19"), on the branch
    `builds-with-the-compiler-server` of projectured-julia and of omnet-julia. In the work
    the owner also said: "I think we should remove the references to "merged" from the Chat
    message and also from the builder, etc". No change of Julia and no change of the compiler
    server is planned.
  - **Facts that the read of the code found, before the code:**
    1. *Three features of the builder work only with the merged Julia.* The reactive build
       reads the field `reactive_server` of `Base.JLOptions`, the prelink reads
       `sysimage_prelink`, and `--strip-uncompiled` reads `strip_uncompiled`. The merged Julia
       (1.13.4) has the three fields. Our Julia (`1.14.0-beta2.37`) has none of them, and a
       stock Julia has none.
    2. *The program that holds its image exists for the prelink.* The builder links it from
       the object archive of the image, and only the fork of PackageCompiler keeps that
       archive. With no prelink, that program restores its image at each start, as the
       program that loads `lib/julia/sys.so` does.
    3. *One build environment can not serve each Julia.* CompilerServer.jl has
       `julia = "1.14"` in its `[compat]`, so a Julia 1.13 can not resolve an environment
       that holds it. The sentence of step 13, "At step 19 one environment stays", is from
       before D26, and it does not hold with D26.
    4. *The fork of PackageCompiler has one feature that is not of the merged way:* its
       branch `reactive` keeps the fresh base image of a build with `--no-incremental` in a
       cache (`fresh_base_sysimage_cache`), so a second distribution build does not make that
       image again. A build on our Julia runs in `environment/build-compiler-server` with the
       released PackageCompiler, so it has no such cache today.
    5. *The texts that name the branch `merged`:* `describe_reactive_build` and the message
       of `_choose_prelink` in the builder, one test, the build guide, and in omnet-julia the
       help text of the build command, the head comment of `source/tool/build_binary.jl` and
       `documentation/guide/reactive-build-guide.md`.
    6. *The builder is no released package* (`PROJECTURED_RELEASE_EXCLUSIONS` names
       `ProjecturedBuilder`), so a removed export needs no version step.
    7. *The lists `precompile/rebuild.txt` of `ProjecturedBuilder` and of `OmnetBuilder` hold
       the calls of a reactive rebuild.* `tool/record-rebuild-calls.jl` and
       `source/tool/record_rebuild_calls.jl` of omnet-julia record them from a traced reactive
       rebuild on the merged Julia.
    8. *No distribution build ran with the program that loads its image from a file.* Step 13
       ran the plain way on our Julia with a package of one function only.
  - **The parts of the step, fixed at the start:**
    - [x] **19a (P). The code of the builder.** `ReactiveBuild.jl` goes. From
      `LinkedExecutable.jl` go the program that holds its image, the object archive, the
      prelink and `strip_bundle!`; `launcher.c` keeps the one form that loads the image from
      its file. `--strip-uncompiled` goes. `build_executable` and the command line lose the
      options of the reactive store, and the tests follow.
      Done on 2026-12-07, commit `fcacd541e`. `build_executable` has the keywords
      `compiler_server::Bool = true` and `found::Bool = false`. `_choose_build_way` answers
      `:compiler_server` or `:plain`. On Linux the plain compile is `compile_launcher_app!`,
      and on each other system `compile_app!`. The command line has `--no-compiler-server`
      and `--found` (`COMPILER_SERVER_BUILD_OPTIONS`, `apply_compiler_server_build_option!`).
      `--distribution --found` stops, because a distribution always compiles the whole
      program.
    - [x] **19b (P). The environments and the scripts.** `environment/build` takes the
      released PackageCompiler. The comments of the two environment files, of
      `tool/build-binary.jl`, of `bin/build_projectured` and of `bin/projectured` say what
      is.
      Done on 2026-12-07, commit `0f4af299e`. *A fact of Pkg found here:* with an
      `environment/build/Manifest.toml` from before, which tracks the fork, `Pkg.resolve()`
      writes the fork back into `[sources]` of the tracked `Project.toml`. Pkg 1.13 and
      Pkg 1.14 both do it. So each checkout needs that old manifest deleted one time after
      the update. The manifest is an ignored file. No script does it: the post for the
      colleagues holds the line (a proposed decision of the assistant).
    - [x] **19c (P). The documents:** the build guide, the setup guide, the document of the
      builder, and each other guide that names the reactive Julia or the branch `merged`.
      Done on 2026-12-07, commit `f04c51509`. The build guide has the new section "The Julia
      for builds" with the steps for the Julia that has the hooks. No tracked file outside
      `plan/` names the merged Julia or the branch `merged` then; the recorded lists still
      hold names of the removed code (19f).
    - [x] **19d (O). The same in omnet-julia:** the build command, `build_executable`, the
      two environment files, the scripts, the tests of the build, and the guide
      `reactive-build-guide.md`, which gets a name that says what it holds.
      Done on 2026-12-07, commit `6d933f027` of omnet-julia. The guide is
      `documentation/guide/build-guide.md`. `parse_omnet_build_arguments` answers
      `(what, sample, keywords, distribution)`.
    - [x] **19e. The checks:** `test_builder` on the merged Julia and on our Julia; the tests
      of the build of omnet-julia; the static guards; `bin/build_projectured` on our Julia,
      a first build and a build after an edit; a plain build of projectured with the
      released PackageCompiler on the merged Julia, which stands in for a Julia with no
      hooks; a distribution build of projectured on our Julia (fact 8).
      Run on 2026-12-07. Each job ran with 8 cores unless a line says other. Two checks did
      not go as planned: the plain build on the merged Julia, and the last steps of the
      distribution build.
      - *`test_builder`:* 653 pass, 0 fail, 0 error, 2 broken (markers from before) on Julia
        1.13.4 and on our Julia. The run needs `--memory-from` with a stored record: with no
        record for the commit of `main`, the limit of a worker is 1536 MiB, and the part
        `test_build_executable` peaks at about 2.2 GB.
      - *omnet-julia, `test_build` and `test_repository_guards`:* 91 pass, 0 fail, 0 error,
        1 broken, and 14 pass, 0 fail, 0 error, 84 broken, on Julia 1.13.4 and on our Julia.
        On Julia 1.13.4 the run prints that the lists of 19 packages are stale, because
        the commit `e7007024f` recorded them on Julia 1.14. This is no effect of the step.
      - *The six static guards of projectured* (`test/suite/*.jl`): each ends with 0.
      - *A first build with CompilerServer.jl,* `bin/build_projectured` on our Julia:
        543.69 s by `builds.txt` (way `first`), 9 min 11 s for the job, memory peak of the
        job 13.5 GB, bundle 1195.0 MB, start of the program 0.34 s. Beside it ran the omnet
        guards (3 min 12 s, peak 4.0 GB) and four list jobs of some seconds each.
      - *A build after an edit of one text in `Application.jl`:* way `changes`, 6.52 s by
        `builds.txt`, 9 s for the job, memory peak 1.9 GB. No other job ran. The program
        printed the new text. The edit is taken back.
      - *The plain build on the merged Julia fails, for a reason of that Julia.*
        PackageCompiler 2.4.5 of the registry calls
        `Base.Compiler.collect_all_method_defs(nothing, nothing)` on a Julia 1.13. The
        upstream branch `release-1.13` has this method with two arguments. The merged Julia
        has it with three arguments, so the compile of the image stops with a
        `MethodError`. So the merged Julia builds only with the fork of PackageCompiler, and
        it can not stand in for a standard Julia. After this step, no build environment
        serves the merged Julia.
      - *The plain build on our Julia,* `bin/build_projectured --no-compiler-server`, with
        PackageCompiler 2.4.5 of the registry: 5 min 49 s for the job, memory peak 20.9 GB,
        bundle 1120.5 MB, start of the program 0.37 s. No other job ran after its first
        30 seconds.
      - *No check ran with a standard Julia.* None is installed here, and the owner declined
        a check build with one. What stands for a standard Julia 1.13: `test_builder` on
        1.13.4, which compiles no image, and the read of PackageCompiler 2.4.5 against
        `release-1.13`.
      - *The distribution build on our Julia,* `bin/build_projectured --distribution`: the
        fresh image for several processor families compiled, the launcher linked, and the
        program started in 0.38 s. Bundle 1215.1 MB, 10 min 51 s for the job to its stop,
        memory peak 18.0 GB. Beside it ran the omnet guards on our Julia (9 min 28 s, peak
        14.9 GB). A copy of the bundle in another folder, with an empty depot, served the
        web client, the list of fonts and the tool list of the MCP server. This covers
        fact 8.
      - *The distribution build then stopped in `build_source_archive`,* and this is no
        effect of the step: "the binary carries alsa_jll 1.2.16+0, and the offer of alsa-lib
        is the source of 1.2.15+0". The app package of the worktree was new, so its resolve
        took the newest `alsa_jll`. The main checkout holds an app manifest from before with
        1.2.15+0. The step changed neither `SourceArchive.jl` nor
        `PROJECTURED_SOURCE_OFFERS`. So the archive and `check_projectured_copy` of the build
        did not run. **Open for the owner:** a distribution build from a new clone stops
        there until the offer of alsa-lib names the source of 1.2.16. This plan does not
        change the offer.
    - [x] **19f. The lists `rebuild.txt`** (fact 7), see the decision below.
      Measured on 2026-12-07, after 19a and 19d: the count of the recorded calls that
      `_compile_recorded_call` can not compile, against the limit of 10 % that stops the
      precompile of a package (`PRECOMPILE_STALE_SHARE`).

      | List | Calls | Do not resolve on Julia 1.13.4 | Do not resolve on our Julia |
      | --- | --- | --- | --- |
      | `package/ProjecturedBuilder/precompile/rebuild.txt` | 227 | 13 (5.7 %) | 17 (7.5 %) |
      | `package/OmnetBuilder/precompile/rebuild.txt` | 120 | 7 (5.8 %) | 9 (7.5 %) |

      Both lists stay under the limit, so the builder compiles its recorded calls as before.
      One call of the projectured list names removed code (`_call_reactive_compiler`); the
      others are closures of Pkg and of Dates, whose names differ between the two Julias. The
      list `package/ProjecturedBuilderTest/precompile/workload.txt` holds 41 lines of 545
      that name removed things, by a text search; no run of `test_builder` printed that the
      list is stale. No list is recorded again in this step. A new recording waits for the
      word of the owner.
  - **Decisions of the assistant (proposed):**
    - *What leaves with the merged way* (P9, P13, fact 1, fact 2): the reactive build, the
      prelink, `--strip-uncompiled`, and the program that holds its image with its object
      archive. Each build on Linux gives the launcher of the builder and the image in
      `lib/julia/sys.so`. The launcher stays (P9).
    - *Two build environments stay* (fact 3, D26). `environment/build` is for each Julia
      with no hooks and holds the released PackageCompiler (P12): no build needs the fork of
      PackageCompiler then. `environment/build-compiler-server` stays as it is. The cost is
      fact 4: a distribution build with a Julia with no hooks makes the fresh base image at
      each build, as a build on our Julia does today.
    - *The option that chooses the way gets a name that says what it does.* The keyword
      `reactive` (`:auto`, `true`, `false`) becomes `compiler_server` (`true`, `false`), and
      `--no-reactive` becomes `--no-compiler-server`. With `true`, the default, a build takes
      the compiler server when the Julia has its hooks and the build asks for nothing that
      this way does not give; each other build compiles the whole program and says so. This
      replaces the line of the table of P8 that kept `--no-reactive`.
    - *The options of the reactive store are unknown options then:* `--reactive`, `--dev`,
      `--watch`, `--refresh-trace`, `--no-server`, `--image`, `--delta-optimization`,
      `--compact`, `--trim`, `--status`, `--stop-server`, `--strip-uncompiled` and
      `--no-prelink`. The parser refuses an unknown option, as P8 says. `--found` stays: the
      first build again with the compiler server. With the plain way each build is a whole
      build, so `--found` changes nothing there and the build does not stop.
    - *A build with a Julia with no hooks says one line:* that it compiles the whole
      program, and where a person reads about the compiler server. No text of the builder
      names a branch of a Julia fork: the guides hold the setup.
    - *No build cleans the output of the old ways.* A plain build and a first build with the
      compiler server write the bundle new. The folder `<output>.object` of an old build
      stays on disk until a person deletes it.
    - *No text names the merged Julia, and no code finds it* (the word of the owner on the
      references to "merged", and the fact of 19e). A person who builds with the merged Julia
      after this step gets the `MethodError` of PackageCompiler. The post for the colleagues
      told them not to build that Julia, so the post gets no line for it.
    - *The old manifest of `environment/build` is deleted by hand, one time* (the fact of
      19b). The post for the colleagues holds the line, and the land deletes the file in
      the two main checkouts.
    - *The lists `rebuild.txt` (19f).* The mechanism stays: a recorded list and
      `@compile_ahead`. The two record scripts say what the traced build is then: a build
      after an edit with the compiler server, on our Julia. The step measures how many
      calls of each list still resolve after 19a and 19d. A new recording is a commit of its
      own, and the owner decides when a list is recorded again.

## 8. What this plan does not do

- It does not move the tests or CI to our Julia.
- It makes no design for a new module or a new global variable.
- It makes no package binary for delivery, and no cycle of an agent. Those are goals of the
  document `an-agent-gets-a-cheap-cycle-and-a-user-gets-a-fast-application.md`.
- It does not build a distribution through the parts of the store.
- It sends nothing to upstream Julia, and it pushes no branch without the word of the owner.
- It does not lower the memory of the save of the image (D15).

## 9. What is not known

- The shares of section 4.3 on projectured and on the omnet IDE. The test project has 47,029
  functions, and projectured has 148,683.
- ~~If the name of a part can be made before the typed code of each function that it calls
  exists. Step 5 depends on it.~~ Answered in step 5: the name of a part comes from its
  code instance alone. A new part needs the names of the functions that it calls, and the
  compile queue of Julia gives each of them in the same group or in an earlier one.
- The start of projectured with the upstream image format, and if a file of changes works
  with that format. Step 14 measured the start with the image format of `release-1.14`:
  313 ms, against 49 ms with the merged branch. The start with #64840 is still not known.
- The time of the two `export` edits with a file of changes. Step 11 answers the first one:
  25.1 s on projectured for a name that comes, of which the trial of the apply takes 20.5 s.
  Step 12 answers the second one: 33.4 s on projectured for a name that leaves, of which the
  trial of the apply takes 26.9 s with its two replays.
- ~~If the omnet IDE builds with the compiler server at all: the image of the measure of
  projectured held 39 of the 128 dependencies of `environment/all`.~~ Answered in step 8:
  it builds, with 161 packages in its manifest, and its executable starts, on our Julia
  with commit 35.
- ~~If the build with the compiler server gets the code of a workload (P15).~~ Answered by
  D20: no. A build compiles the recorded calls and runs no workload.
- ~~On which Julia the new recording of the lists runs, and what the drive compiles with the
  new lists.~~ Answered by D21 and in step 15: our Julia 1.14, and 310 statements against
  296 of the merged program.
- If a measure of the steps 7 to 14 changes with commit 36. Their programs had the fault of
  commit `6d5c1cdef6`, and the measures were not made again.
- The memory of the first build of the omnet IDE, and the code that its program compiles
  when it runs, with lists of omnet-julia that were recorded on our Julia. Step 16 measured
  with the lists of 2026-11-26: 9.60 GiB, and 2,015 statements against 116.

## 10. How the work runs

- Each Julia run and each long run is a job of `workspace/bin/bounded-run`.
- No job starts from the tree of our Julia while another session builds it.
- A land on `main` and a push need the word of the owner each time, in each repository.
- A new change of Julia needs the decision of the owner first. Our Julia carries no commit
  of #64840 (D17).
- Each step ends with a commit in its repository and a mark in this file, with the facts that
  the work found.

## 11. What stays open at the close

The plan closed on 2026-12-07 with these points open. Each one needs the word of the owner.

- **The offer of alsa-lib** (19e). A distribution build from a new app package stops in
  `build_source_archive`: the resolve takes `alsa_jll` 1.2.16+0, and
  `PROJECTURED_SOURCE_OFFERS` names the source of 1.2.15+0.
- **The recorded lists** (19f). The lists `rebuild.txt` of the two builders and the list
  `workload.txt` of `ProjecturedBuilderTest` hold names of the removed code. They stay
  under the limit. The owner decides when a list is recorded again.
- **The folder of the worktree of our Julia** (D27). It keeps the name
  `workspace/julia-linked-products-1.14`. The new name needs a build of that Julia in a
  new folder.
- **The tests on our Julia** (D25). They move in a plan of their own. No such plan is
  written.
- **Three files of CompilerServer.jl name this plan by its old path** in `plan/pending/`:
  `documentation/requirement/requirements.md`, `plan/pending/README.md` and
  `plan/pending/the-compiler-server-meets-its-requirements.md`.

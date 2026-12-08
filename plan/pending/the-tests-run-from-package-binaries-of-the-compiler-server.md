# The tests run from package binaries that the compiler server writes

> **Status (2026-12-09): written by the assistant on the word of the owner ("Yes", the answer
> to the question "Do I write a short plan for 'the tests run from package binaries that the
> compiler server writes', with that measure as its first step?"). The decisions of section 4
> are proposals of the assistant. The plan lands on `main` only with the approval of the
> owner, so on `main` it is approved with those decisions. No step started, and each step
> needs the word of the owner.**

## 1. The problem

The tests gain nothing from the compiler server. A test process loads the package files of
stock Julia: the package binaries, for each package a pair `.ji` and `.so`. After an edit,
stock Julia writes the file of the edited package again, and the file of each package above
it, each with all its code.

So a worktree has two choices after an edit of one function of the kernel, and both are bad:

```julia
# a new worker, after an edit of one function of the kernel
# the lists off (a worktree of today):  ready after 2 min 8 s to 2 min 35 s;
#                                       then each part compiles the code that it uses
#                                       (the parts of `test_json`: 197 s)
# the lists on (the main checkout):     ready after about 22 minutes, with up to 17 GB;
#                                       then the parts compile little
#                                       (the parts of `test_json`: 7.6 s)
# with this plan:                       the lists are on, and a writer takes the machine code
#                                       of each function that did not change from a store
```

The image of the compiler server is no base for the tests. The plan
`a-test-starts-from-the-image-of-the-compiler-server.md` measured it: a process starts from
the image in 0.6 s, but the compiled code of all the tests does not fit one image, each
worktree needs a first build of 32 minutes and 25 GiB, and a test gives its result 103.5 s
after an edit.

The owner, 2026-12-09: "So what can we do about the tests? We should be better than stock
Julia and the merged branch was. We can run from package binaries too if that helps."

## 2. The goal

After an edit of one function of the kernel, in a worktree:

- The lists are on, and a new worker is ready sooner than a worktree of today with the lists
  off.
- The parts of the worker compile as little as with the files of stock Julia and the lists
  on.
- A run gives the counts of a run from the files of stock Julia.
- No aspect is worse than with stock Julia: the time after an edit, the compile in the parts,
  the first run of a new worktree, and the memory.

Step 1 measures how far the parts that exist go. On the small test project of
CompilerServer.jl they give little wall time, because they remove one of the steps of a
writer (fact 6). The lists of projectured are large, so step 1 measures it there. Step 2
puts the choice of the next part to the owner.

## 3. The facts

Each fact is checked on 2026-12-09.

1. **The tests run from the package files of stock Julia.** A worktree compiles each package
   of the repository with `precompile_calls = "none"` (Decision 12 of `compile-ahead.md`),
   and the main checkout with `"recorded"`. 39 of the 41 test packages have a recorded list,
   89,403 calls together. `ProjecturedPlatformTest` and `ProjecturedTest` have none: their
   package files did not build in 20 GB and in 10 GB (Julia 1.13).
2. **The cycle of today** (Julia 1.14.0-beta2.37, 2026-12-08, 8 cores, no other job): a new
   worker after an edit in a low package is ready in 2 min 8 s to 2 min 35 s, with a peak of
   3.1 GB. `using ProjecturedTest` in a new process takes 128.1 s, of which 104 packages
   compile for 115 s. An open session applies an edit with Revise, and a request for one
   part takes 3 to 5 s. With the lists on, the wait was about 22 minutes with up to 17 GB:
   that is Julia 1.13, on 2026-12-03, with other jobs on the machine. No measure of it exists
   on Julia 1.14.
3. **Most of a full run is compile.** The record of `main` on Julia 1.14 has 805 parts and
   13,801 s, of which 11,287 s are compile. The parts of the two test packages with no list
   take about 10,000 s.
4. **The image, measured** (the plan of section 1): the first build takes 32 min 20 s with a
   job peak of 24.7 to 27.7 GiB; the build after an edit takes 99 s, of which 71 s are a
   fault of CompilerServer.jl (section 9, point 1).
5. **CompilerServer.jl has a writer of a package file with parts:**
   `compilecache_with_parts(pkg, store)` in `src/write_parts.jl`. It writes the file of one
   package as `Base.compilecache` does. The writer takes the machine code of each function
   whose part in the store holds, and it compiles only the others. The file gets its build id
   from its content, so a package whose bytes did not change keeps its id, and the packages
   above it stay valid. It has unit tests and the gate `parts_package`.
6. **That writer removes one step: the machine code.** It still starts a process for each
   package, loads the dependencies, evaluates the sources, runs the list through inference,
   and writes the file. On the small test project of CompilerServer.jl, with 3 packages:
   after an edit of the body of a leaf function, 3.94 s with parts and 3.82 s with stock,
   with 4.12 s and 7.37 s of CPU time; after an edit of a comment, 0.87 s and 3.62 s,
   because one writer runs and not three; a new worktree of the same commit compiles no
   function.
7. **No command writes the package files of a real project with parts.** `bench/run.jl` of
   CompilerServer.jl does it for its generated test project. The command line of
   CompilerServer.jl has the verbs `build`, `status`, `stop`, `watch` and `run`, for an
   executable and for the image of a project.
8. **Three more parts exist or are named, and no build uses them:** the link of the package
   files above an edit with no run of each package (`src/link.jl`, a prototype with a gate);
   machine code from the store into a process that runs (`jl_install_objects` of our Julia);
   and the results of inference in the store (not built).
9. **One compile for each process of a machine is in analysis.**
   `documentation/design/shared-compile.md` of CompilerServer.jl holds the idea of the owner
   of 2026-12-06, with nothing decided. The plan
   `the-probes-show-whether-the-shared-compile-holds.md` there waits for the word of the
   owner. Both name the parts of fact 8.
10. **The process of a writer with parts loads CompilerServer.** So its load path must name
    an environment that has it, after the active project.

## 4. Decisions of the assistant (proposed)

- **P1. The plan of the image ends after its step 2.** Its measures stay as facts for this
  plan. It moves to `plan/done`, and its worktree, its depot and its image store are
  removed, when this plan lands.
- **P2. Measures before the questions of the design.** Step 1 uses only parts that exist:
  the writer of fact 5 and one script that walks the packages. It changes no Julia, no test
  runner, no tool of the worktrees and no CI.
- **P3. One script walks the packages for both writers.** It is a file of `bench/` of
  CompilerServer.jl, on a branch there. It writes each stale package of a project in the
  order of the dependencies, with the same count of writers at a time, by `Base.compilecache`
  or by the writer with parts. So the two ways differ only in the writer.
- **P4. The calls come from the recorded lists only** (`compile-ahead.md`). This plan
  records no list again, and it gives the two large test packages no list, without the word
  of the owner.
- **P5. Two edits, in one file of the kernel that is not sealed:** a comment, which changes
  no code, and the body of `Base.show(io::IO, c::ReactiveCell{T})` in
  `source/kernel/cell/ReactiveCell.jl`, which is the edit of the measure of the image.
- **P6. The store of step 1 is a folder of this plan in `/var/tmp`.** One store for each
  machine is a question of step 2.
- **P7. The bounds of a measure:** a job has at most 32 GiB, a measure runs with no other job
  of `bounded-run`, and its record names the cores and the load.
- **P8. The open session with Revise stays the edit loop.** This plan is about a new
  process.

## 5. The steps

- [ ] **1. The measure.** In a worktree at `main`, three ways for the packages that
  `ProjecturedTest` and `ProjecturedJSONTest` load:

  | way | writer | lists |
  |---|---|---|
  | A | stock | off, as a worktree of today |
  | B | stock | on |
  | C | with parts | on |

  Way C first writes each file one time, which fills the store. Then each way gets the
  comment edit, and then the body edit. The record for each way and each edit: the time
  until the files are ready, the CPU time of the writers, the peak of the job, the count of
  the writers that ran, and the count of the functions that LLVM compiled. After the body
  edit, the 23 parts of `test_json` run in a new process: the time, the compile, and the
  counts. The estimate of the assistant is 2.5 hours of jobs. **Done when** the plan holds these numbers, or a
  measure passes a bound of P7 and the plan says where.
- [ ] **2. The questions of the design, to the owner,** with the facts of step 1, one at a
  time. They are at least: which part of fact 8 comes first; if the store is one for each
  machine; if the lists are on in a worktree; if the two large test packages get a list; and
  which command writes the files, and when. **Done when** the owner answered each question,
  and the answers are in this plan and in `compile-ahead.md`. If the owner stops the plan
  here, it moves to `plan/done` with the measures.
- [ ] **3. The tests of a worktree run from the files of the writer with parts,** as step 2
  decides it. **Done when** the suite of each test package gives the counts of a run from
  the files of stock Julia.
- [ ] **4. The measure and the documents.** The numbers of the goal beside the numbers of
  today. `CLAUDE.md`, `compile-ahead.md` and the testing guide take them, and so do the
  requirements and the overview plan of CompilerServer.jl.

Each part of fact 8 that step 2 chooses is a plan of its own.

## 6. What this plan does not do

- It does not change Julia.
- It does not start the probes of the shared compile (fact 9).
- It records no list again.
- It does not change CI: its runs take the map of the tested lines, with the lists off.
- It does not move the tests of another repository.

## 7. How the work runs

- Read `compile-ahead.md`, and the sections 8 and 10 of the architecture of CompilerServer.jl,
  before step 1.
- The work is in a worktree of its own, with one commit for each step.
- Each Julia run and each long run is a job of `tool/bounded-run`.
- A land on `main` and a push need the word of the owner, in each repository.

## 8. The answers of the owner

2026-12-09, to the question "Do I write a short plan for 'the tests run from package binaries
that the compiler server writes', with that measure as its first step?": "Yes".

## 9. Open points for the owner

1. **Fault 4 of CompilerServer.jl: the rule of the reach fails on projectured.** Each build
   after an edit then compares each of its 3,766 candidates, which is 71 s of the 99 s of
   the image. The call that throws is `Base.binding_module` at `src/reach.jl:266`, for a
   name that a module gets from more than one used module. The plan of the image found it
   and did not correct it. The recommendation of the assistant: correct it on a branch
   there, with a test, as a work apart from this plan. Not decided.
2. **The order with the probes of the shared compile** (fact 9). Step 2 of this plan can name
   a part that is also a probe there. The recommendation of the assistant: step 1 of this
   plan first, because it gives numbers of the real project, and then the owner chooses.
   Not decided.

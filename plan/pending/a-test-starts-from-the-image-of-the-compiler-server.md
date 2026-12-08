# A test starts from the image of the compiler server

> **Status (2026-12-08): written, not approved. No step started.** The owner agreed the goal
> on 2026-12-07 ("yes", the answer to the question "Do you agree that the next first goal is
> 'a test starts from the image of the compiler server', with the move of the tests to our
> Julia as its first step?"), and asked for this plan on 2026-12-08 ("yes, write the short
> plan"). That first step is done: the tests run on the Julia of the compiler server. The
> decisions of section 4 are proposals of the assistant.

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

## 4. Decisions of the assistant (proposed)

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

- [ ] **1. The image of the tests, measured.** In a worktree at `main`: the first build of
  the image of `environment/all` with the recorded lists. The record: the time, the memory
  of the job, the size of the image, the count of the packages that it holds, and the time
  and the resident memory of a plain process that starts with it. **Done when** the plan
  holds these numbers, or the build passes the bound of P6 and the plan says where.
- [ ] **2. One sample from the image, before and after an edit.** The 23 parts of
  `test_json` and the parts of `test_kernel` in a process that starts with the image: the
  time, the compile, and the counts beside those of a run without the image. Then an edit of
  the body of one function of the kernel, in a file that is not sealed: the time of the
  build, the proof that a new process has the edit, and the time from the edit to the result
  of one part. **Done when** the plan holds these numbers beside the numbers of today.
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

## 9. Open points for the owner

None now. Step 3 holds the questions of the design.

# A test gives the same result each time

> **Status (2026-12-17):** the owner asked for this plan. It waits for the approval of the owner. No step is done.

## 1. The goal

A test is **deterministic** when its result depends only on the code of the program, on the test and on the files of the repository. Many tests of the editor also depend on the speed of the machine, on a
program that they start, on an environment variable, or on the packages that the worker loaded before.

This plan answers one question:

**Can each test of the editor be deterministic by itself, in Julia and before the port to Giulia?**

| Goal | What this plan gives |
|---|---|
| a red test is a fault of the code | No test fails because the machine is busy. |
| less waiting | No test sleeps for a fixed time. |
| the port | In Giulia, a test that reaches a program, the network or an environment variable fails if it has no declaration. The store keeps the result of each other test. |

The plan of Giulia for this is [a program has tasks, files and processes](https://github.com/projectured/giulia/blob/main/plan/pending/a-program-has-tasks-files-and-processes.md), section 9.

## 2. What is decided

| | Decision | Source |
|---|---|---|
| 1 | All tests change so that each one is deterministic by itself. | the owner, 2026-12-17 |
| 2 | The change happens in Julia, before the port, so that stock Julia checks it. | the owner, 2026-12-17, who agreed to this proposal |
| 3 | In Giulia, the system gives each test a fixed order of its tasks, a clock of its own and a fixed start for `rand()`. | the owner, 2026-12-17, who agreed to this proposal |

All other choices in this plan are proposals of the assistant.

**Decision 3 sets a border for this plan.** Julia has no fixed order of threads. So here, a test must give the same result for each order that Julia can take. It does not have to take the same order.

## 3. What the tests do now

The numbers come from a search in the text of `test/` on 2026-12-17, without `test/kernel/runner` and the benchmarks. 741 files are in `test/`. 619 of them use nothing from outside, or only files.

| Group | Places | Example |
|---|---|---|
| a wait for a condition, with a limit | 225 in about 70 files | `timedwait(() -> isready(editor.inbox), 5.0)` |
| a check that something took less than a time | 42 in 20 files | `@test time() - started < 5` |
| a check of the speed of the code | 9 in 6 files | `@test (@elapsed _chart_canvas(chart)) < 5.0` |
| a sleep before a check that nothing happened | about 13 in 11 files | `sleep(0.2); @test length(connection.prompts) == 1` |
| a sleep so that a file gets another time | 11 in 6 files | `sleep(0.01); @test mtime(path) == before` |
| a program | about 30 files | `` ProgramTask(`sh -c "sleep 1"`) `` |
| a server on this machine | 3 files | a local HTTP server for the test of Ollama |
| a service outside of the machine | 3 files | a database, two models |
| an environment variable | 22 in 11 files | `withenv("XDG_CACHE_HOME" => cache)` |
| random numbers with no fixed start | 7 files, and 3 of them only for a new name or to use time | `x = rand(n)` |
| a check that a worker skips when some package is loaded | 10 in 9 files | `@test_skip "test_agent_work with ProjecturedMCP loaded"` |

**The waits have many forms.** About 30 functions with names such as `_wait_until`, `_wait_for_idle` and `_run_frames_until` do nearly the same thing, with limits from 5 s to 120 s.

**Whole tests do not run.** Five of the ten skipped checks are whole tests of the assistant. When `ProjecturedMCP` is loaded, an agent turn starts an MCP server for the fake editor of the test, and the turn fails. In
Giulia, all packages are one program, so these tests would never pass.

**What is not known:** how often a test fails only because of the moment. The stored records of 86 commits since 2026-11-21 have 46,869 results of parts, and 157 of them are not green. These are all causes together, also faults of the code.

## 4. The design

### A wait for a condition

**If there is a thing to wait for, the test waits for it:** `wait(task)`, `fetch(task)`, `take!(channel)`, `wait(event)`. These need no limit of their own.

**All other waits use one function** of `ProjecturedKernelTest`:

```julia
wait_until(() -> isready(editor.inbox))
wait_until(() -> is_shown(editor); step = () -> (drain_operations!(editor); run_frame!(editor)))
```

- **It has one limit for all tests, 120 s.** When the limit ends, it throws an error that says where the call is, and it prints the stacks of all tasks. So a test does not go on after a wait that failed.
- **The limit is no part of a check.** A slow machine makes a test slower, and not red. The limit of a part is 600 s, so the error comes first.
- **`step` runs before each look,** for a test that moves the editor by itself. The function `run_frames_until!(editor, condition)` takes the place of the 6 copies with a drain and a frame.
- **In Giulia,** the clock of the test jumps, so these waits need no real time. When all tasks wait for each other, the test ends at once with a list of them.

**Rejected:** a larger limit at each place. It stays a guess, and 225 places keep it.

### A check that something did not wait

```julia
started = time()                                          # now
answer = execute_julia_code!(editor.tools, editor, "sleep(10); :slept")
@test time() - started < 5
```

The test wants to know that the answer comes before the slow work ends. A gate says this without a clock:

```julia
gate = Base.Event()                                       # after this plan
answer = execute_julia_code!(editor.tools, editor, "wait_for_gate(); :slept")
@test occursin("goes on", answer)                         # the slow work can not be done: the gate is closed
notify(gate)
```

If the code waits for the slow work by mistake, the test never reaches the second line, and the limit reports it.

**A wait of the window that must end early,** such as `wait_for_input(backend, devices, 30.0)`, gets `Inf` in place of 30 s. Then only the wake can end it, and the check of the time goes.

### A check that nothing happened

A fixed sleep can not show this. There are two forms:

- **A later event.** The test sends a second thing on the same way, and waits for it. When the second one is there, the first one would be there too.
- **The end of the work.** The test waits until the task, the queue or the group is done, and then looks.

### The time of a file

A test gives the file an old time, saves it again, and checks that the old time is still there. It needs no sleep. `set_file_time!(path, time)` of `ProjecturedKernelTest` uses `Base.Filesystem.futime` of Julia. It also replaces the program `touch` in two tests.

### The speed of the code

A check of the speed gets a count of the work, such as the number of computed cells, compared texts or allocations. The frame guards already do this. If a part keeps no such count, the check goes into a test part of its own with
`is_alone = true`, which exists for measures of time. In Giulia, such a part declares that it needs the real clock.

### Programs

| What the test needs | Files | The change |
|---|---|---|
| a task that takes a time or gives a text: `TaskDocumentTest`, `TaskPagesTest`, `TaskVerbsTest`, `TaskWorkItemTest`, `TaskGroupToWidgetTest`, `AgentTerminalTest`, `AssistantWakeTest`, `AssistantWorkTest` | 8 | `run_with_process_imitation`, which the editor has and `TaskGroupTest` uses |
| the time of a file: `BuildStepTest`, `AssistantPictureTest` | 2 | `set_file_time!` |
| the program itself: start, exit code, signal, the list of the processes, a terminal and the sign-in in it, git, a language server, a build, a first window, a load in a new Julia | about 20 | none, but a declaration |

**The declaration** is a list in the guard of the next section. Each entry has the file and the reason. A test file that needs a program for one check only gets a file of its own for this check, when the other checks are many.

### The network, variables and random numbers

- **A local server** stays in the test of the server itself: the MCP server and the web backend. The test of the Ollama client gets a function that answers in place of the connection, as `FakeLlm` does for the assistant.
- **A service outside** stays as it is. These 3 tests run only with a key or a name of a database, and they get a declaration.
- **An environment variable:** the function under test gets the value as an argument, and reads the variable only as the default. Some functions read it deep inside. There, `withenv` stays, with a declaration.
- **Random numbers** come from `Xoshiro(1)`, and the text of a failed check has the number of the round.

### The packages that are loaded

The result of a test must not depend on the packages that the worker loaded before. The change is at the cause:

- **The assistant with MCP, 5 tests:** the fake editor of the test is a `NamedTuple` with no field `tools`. The tests get a real `Editor` with a `HeadlessBackend`, or say that the turn starts no server.
- **The 5 other checks** expect what the editor does without a package, such as a text that is no Markdown. They give the list of parts or parsers as an argument and do not look at the loaded packages.

When such a check needs a change in `source/`, the step says so, and it checks [SEALING.md](../../SEALING.md) first.

### The guard

A new static check, `test_determinism`, keeps the rule. It reads the syntax tree of each test file and lists each use of these names:

| Name | Use in place of it |
|---|---|
| `time`, `time_ns`, `now`, `@elapsed`, `timedwait`, `sleep` | `wait_until`, a gate, or a count of the work |
| `run`, `open` and `read` with a command | `run_with_process_imitation` |
| `rand` with no generator | `rand(Xoshiro(1))` |
| `ENV`, `withenv` | an argument |
| `Base.loaded_modules` | an argument |

It works as the other guards of [testing-guide.md](../../documentation/guide/testing-guide.md): a list of `key => reason` pairs holds the uses that stay, a new use fails, and an entry with no use fails too. `test/kernel/runner`, the benchmarks and the frame guards are not in the check,
because they measure time.

**A limit of the guard:** it sees the test, and not the code under test. A function of the editor that calls `time()` is not in the list. Giulia sees this when the test runs.

## 5. The steps

The number of steps is fixed. Each step is one branch with its own land, and it runs the suite of each package that it changes. Each step ends with its tests green, the documents up to date, and one commit for each package.

- [ ] **Step 1: the functions.** `wait_until`, `run_frames_until!` and `set_file_time!` in `ProjecturedKernelTest`, each with a test. The tests of the kernel use them.
  *Done when* no test in `test/kernel`, but for the runner and the guards, has a wait with a limit of its own.
- [ ] **Step 2: the waits** of the platform, the domains, the adapters and the backends.
  *Done when* the search of section 3 finds no `timedwait` and no loop with a limit outside of the functions of step 1.
- [ ] **Step 3: the checks of a time, and the sleeps.** The 42 checks, the 9 checks of the speed, and the sleeps of section 3.
  *Done when* each of them is a gate, a count, a wait, or a part with `is_alone = true`. For each gate, a fault in the code that makes it wait must fail the test.
- [ ] **Step 4: programs, variables, random numbers and the local server.**
  *Done when* each test file that still starts a program has a line with its reason.
- [ ] **Step 5: the loaded packages.**
  *Done when* the 10 checks run and pass in a worker with all packages, and their markers are gone.
- [ ] **Step 6: the guard, the guide and the proof.** The list of section 4, a section "A test gives the same result each time" in the testing guide, and section 6 with a report in this plan.

Steps 3, 4 and 5 need step 1. Steps 2 to 5 do not need each other.

## 6. The proof and the measures

**The proof.** Each part that the steps changed runs 20 times: 10 times on free processors, and 10 times while other work takes all processors. Each run must give the same counts of pass, fail, error and broken. One difference goes back to its step.

| | Measure | Limit |
|---|---|---|
| 1 | differences in the 20 runs of each changed part | 0 |
| 2 | checks that pass on `main` before this plan and are gone after it, without a replacement in the plan | 0 |
| 3 | time of the suites of the changed packages, before and after, on the same number of workers | not slower |
| 4 | entries in the list of the guard | a report, with one reason for each |

Measure 2 compares the counts of the stored records of `main`. If a limit does not hold, the report names the cause. The owner then decides how to continue.

## 7. Not in this plan

- **The clock of the editor.** 201 lines of `source/` read the time of the machine. In Giulia, a test has its own clock, so these lines need no change.
- **A fixed order of threads in Julia.** It needs another scheduler.
- **The frame guards.** They compare the work of frames at two sizes. Their three skipped ratios of times keep their markers.
- **The tests of Giulia itself.** They have their own plan.
- **Tests that need a file outside of the repository.** A search found none but for the services of section 3.

## 8. Risks

- **A wait that hid a fault.** Some loops go on after their limit and then check something else. `wait_until` throws there, so a test can become red on `main`. Each such case is a fault that the test now shows. It gets a fix, or a marker with the word of the owner.
- **A gate that tests less.** A test with an imitated process does not see a fault in the start of a real one. `ProgramTaskTest` and the terminal tests keep the real programs for this.
- **A test that is slower when it fails.** A wait that never ends now needs 120 s in place of 5 s. This costs time only when the code has a fault.
- **Many files in one step.** Step 2 changes about 70 files while other sessions work on tests. It lands one package at a time.

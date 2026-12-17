# The editor moves to Giulia

> **Status (2026-12-17):** approved by the owner, after a discussion on 2026-12-16 and 2026-12-17. The owner decided
> the points of section 2. The other choices are proposals of the assistant, which the owner approved with the plan. No
> step started.

Giulia is a language, a compiler and a store for programs that agents write. Its repository is `projectured/giulia`. This
plan names three plans that are there, in `plan/pending/`:

| Short name | File | State |
|---|---|---|
| the compiler | `the-compiler-compiles-itself.md` | in work |
| the bound database | `the-program-is-a-bound-database.md` | approved, not started |
| the macros | `the-macros-are-a-program-of-their-own.md` | approved, not started |

## 1. The goal

The editor is a Julia program of 256,000 lines. After this plan, it is a Giulia program. An agent then changes the
editor with the short cycle of Giulia, and many agents share one store.

This plan answers one question:

**Can the editor move to Giulia in small steps, while its development in Julia goes on and no second copy gets old?**

The second part is hard, because the sources change fast. In the 30 days before 2026-12-16, the repository had 901
commits, and 259 of them changed `source/`.

## 2. What is decided

| | Decision | Source |
|---|---|---|
| 1 | After the switch, the editor does not stay a Julia package. | the owner, 2026-12-16 |
| 2 | A macro is a step without side effects, as a projection. The macros are a program of their own. | the owner, 2026-12-16 and 2026-12-17; the plan of the macros |
| 3 | The program is data in a database. Git holds a text form of it. | the owner, 2026-12-16; the plan of the bound database |
| 4 | Background tasks run as in Julia: tasks and threads in one process, with shared memory. | the owner, 2026-12-17 |
| 5 | The update of a live program is explicit work of the agent. Section 6 has the rule. | the owner, 2026-12-17 |
| 6 | Each test is deterministic by itself. The tests change in Julia before the port. | the owner, 2026-12-17; [a test gives the same result each time](a-test-gives-the-same-result-each-time.md) |

**Rejected:**

- **A process for each background work,** which gets values and gives values back. The owner chose the way of Julia.
- **A generic rule for the state after an update,** such as "each computed cell computes again". The owner: "there's no
  generic rule I think".

## 3. The way: one source until the switch

**The Julia sources stay the only source until step 6.** A converter reads them and makes the Giulia program. Nobody
edits the converted program.

When Giulia does not accept a form, there are three ways. The first one that works is the right one:

1. **The Julia source gets another form** that both languages accept. The change goes into this repository as each other
   change, and the Julia tests check it.
2. **The language of Giulia gets the feature,** when many definitions need it.
3. **A replacement:** a definition that Giulia has in a form of its own, such as the read of a file or the body of a
   lock. The converter has a list of them, each one with its reason. Both forms must pass the same tests.

About 700 of the 3,500 macro calls need a new form, because a macro call of Giulia contains only ordinary code. This is
the first way: the macro in Julia accepts the new form too, so the source changes once.

**The converter binds the names.** Julia knows which definition a name means, because it has modules. Giulia has no
modules and stores the thing itself. So the converter asks Julia, and it keeps a table from each Julia definition to its
number in Giulia. The numbers stay the same from run to run. Names that two modules share are then no problem. On
2026-12-10, these were 2 of about 11,100 public names and 207 of about 8,300 private ones.

## 4. What the language needs

Counted in `source/` on 2026-12-17, with 15,729 methods. A method counts when the language has each feature that it uses.
The count reads the syntax only. The last column is the thin chain of step 4.

| The language has | Methods of the editor | Methods of the thin chain |
|---|---|---|
| numbers, texts, structs, loops | 9 % | 10 % |
| + symbols, tuples, keyword arguments, print | 18 % | 19 % |
| + abstract types, and the selection of a method at run time | 60 % | 65 % |
| + closures | 72 % | 73 % |
| + type parameters | 79 % | 80 % |
| + dictionaries, `@computation`, `try` | 84 % | 86 % |
| + fields by name | 93 % | 96 % |
| + macros | 95 % | 98 % |
| + files, processes, regular expressions | 98 % | 99 % |
| + tasks and locks | 99.9 % | 100 % |
| + `eval` | 100 % | 100 % |

With only the first row, no slice of the editor fits completely. So the language grows first, and then the code moves.

**The library is a part of this work.** The sources name 521 functions of `Base`, and the thin chain names 157. The
licence of Julia permits a copy, with its notice and its tests.

Five new plans in the Giulia repository cover the table, and the plan of the macros covers its own row:

| Plan | What it adds |
|---|---|
| A. values | floats, characters, symbols, tuples, keyword arguments, print |
| B. types and functions | abstract types, the selection at run time, closures, type parameters |
| C. memory and faults | a garbage collector that works with many threads, dictionaries, weak references, `try`, the check for old instances (section 6) |
| D. fields by name | the read and the write of a field whose name is a value |
| E. the outside | files, processes, timers, tasks, threads, locks, C code that calls Giulia, the check of the stacks (section 6) |

`eval` is not in the list. Code that the assistant runs becomes a definition in the database, which runs as each other
one.

## 5. Background tasks

Giulia gets the tasks of Julia, with the same syntax and the same meaning. The editor uses this part of them (lines in
`source/` on 2026-12-17, found by text):

| Part | Lines |
|---|---|
| `@spawn`, `@async` | 52 |
| `lock`, `@lock`, `ReentrantLock` | about 260 |
| `Channel` | 24 |
| `Timer`, `sleep`, `timedwait` | 54 |
| atomic values | about 50 |
| `ScopedValue`, task storage | 27 |
| `Threads.@threads` | 0 |

- **The rule of one owner stays.** Only the task that owns the documents writes a cell, and each other task brings it
  values (`PAR-SINGLE-WRITER`). Code of the assistant that edits the documents owns them while it runs, as today.
- **A test with many tasks is deterministic in Giulia.** All its tasks run one at a time in a fixed order, and it has a
  clock of its own. So the store keeps its result. A test that reaches a program, the network or an environment variable
  fails if it has no declaration. Plan E has the rules: [a program has tasks, files and processes](https://github.com/projectured/giulia/blob/main/plan/pending/a-program-has-tasks-files-and-processes.md).

## 6. The update of a running editor

A running program can get new versions of its structs and functions. The agent does this in five steps:

1. It stops the tasks.
2. It saves what it needs into a generic form: numbers, texts, lists, and names with values. This form is in memory or
   in a file.
3. It asks for the update.
4. It makes the new data from the generic form.
5. It starts the tasks again.

**The system does only two things.** It checks two conditions, and then it applies the new versions:

- **No instance of an old struct exists.** A closure is an instance too. If there is one, the update is refused, and the
  answer says where it is, such as `editor.tabs[3].document`.
- **No stack of any task has a frame of a function whose machine code changes.**

It converts nothing, and it makes no cell invalid without a request. So a computed cell can still have a value from old
code after an update. The agent makes such a cell invalid, or leaves it out in step 2.

Tests do not need this. A test makes its state with code, in a new process.

## 7. The steps

The number of steps is fixed. Each step ends with its tests green and with the documents of both repositories up to
date.

**The order (the owner, 2026-12-17):** the work takes the shortest way to step 3, the tests of the cells, and then to a
simple form of step 4, the JSON editor. The plan of the calls in the Giulia repository has the order of the language
steps, in its section 16. The owner agreed to three rules:

- The language plans start now, and not after the server is a Giulia program.
- Until the plan of the macros is done, the converter expands the macros with Julia. So the cells and the JSON editor
  come before that plan.
- The large proof at the end of each language plan comes after the JSON editor.

So step 1 starts small, with the cells and their tests only. Of the 459 checks of the cells, 350 need only the first
language steps. The others need the print, the search for free memory, tasks, or new code while the test runs.

- [ ] **Step 1: the converter.** A Julia program in this repository. It reads the sources and puts each definition that
  Giulia accepts into the branch `editor` of a store. It lists each other one with its first reason. It runs once a day,
  and the report has the share of the accepted methods for each package.
  *Done when* it runs for all packages, two runs on one commit give the same program, and the report agrees with section 4
  to 3 points, or names the cause.
  *Needs* step 4 of the plan of the bound database.
- [ ] **Step 2: the language.** The plans A to E of section 4 and the plan of the macros. Each one has its own steps and
  its own approval by the owner.
  *Done when* all six are done. Steps 3 and 4 below start earlier, as soon as the plans that they need are done.
- [ ] **Step 3: the cells.** `source/kernel/cell` has 1,820 lines, and its tests have 1,658.
  *Done when* each test of the cells gives the result of Julia. For 10,000 random graphs of cells with random writes, the
  values and the number of computations must also be equal.
  *Needs* A, B and C.
- [ ] **Step 4: the thin chain.** A JSON document in a window, from a key press to the new picture. In Julia, 572 methods
  with 4,124 lines run for this, without the window, the loop and the code that macros make (measured by the lines that
  ran, 2026-12-17).
  *Done when* 1,000 random key presses give the same document and the same printed result as in Julia, and the measures 1
  to 4 of section 8 are done. **If a limit does not hold, the plan stops for a decision of the owner.**
  *Needs* A to E and the macros.
- [ ] **Step 5: the rest,** in four parts: the kernel, the platform, the domains, and the backends with the adapters.
  *Done when*, for each part, each test suite gives the results of Julia, and each difference has a reason that the owner
  accepted.
- [ ] **Step 6: the switch.** The database becomes the source. This repository then holds the text form that the database
  writes. The converter and the Julia sources go.
  *Done when* three things are true: all suites agree for seven days in a row, the owner worked with the Giulia editor,
  and each program that stands on this editor has a plan of its own. **The owner gives the word for the switch.**

### The packages of Julia that the editor uses

Giulia can call C, but it can not load a Julia package. Step 5 needs one of these ways for each package:

| Package | Used by | Way |
|---|---|---|
| SDL, X11, FFMPEG, the ODBC driver | the window, the video, ODBC | call the C library |
| HTTP, JSON3 | the web backend, the models, the language server, MCP | the converter takes the code, or a C library takes its place |
| ModelContextProtocol, AgentClientProtocol, ClaudeCodeACP | the MCP server, the agents | the converter takes the code |
| DataFrames, Tulip, MathOptInterface | two adapters | open: take the code, use a Julia process, or leave the adapter out |

The owner decides the last row before the adapters start.

## 8. The measures of step 4

The limits are proposals. Nobody measured them in Giulia. "Julia" means the same chain in Julia on the same machine,
after its first runs.

| | Measure | Limit |
|---|---|---|
| 1 | from a key press to all cells of the new print, median of 1,000 | 1.2 times the time of Julia |
| 2 | the same, for the first key press after the start | 50 ms, because nothing compiles |
| 3 | from an edit of one function of the chain to its test results, median of 100 | 1 s |
| 4 | memory that one editor has alone, with the JSON example | a report, with the same number for Julia |

In Julia, measure 1 gave 5.4 ms and 10.8 ms in two runs of 100 key presses, while other work used the machine. Step 4
measures it again on a quiet machine.

## 9. The proof

Julia is the check until the switch. The converter takes the tests too, so one test runs in both languages. Three things
must be equal after each daily run, for the part that Giulia accepts:

1. the outcome of each test;
2. the document and the printed result after random key presses, for each example of the gallery that runs in both;
3. the list of the replacements and the list in the repository.

A difference stops the work on new code until its cause is known.

## 10. Not in this plan

- **The programs that stand on this editor.** Each one gets its own plan, because it uses this repository as a Julia
  package today.
- **A new design of the editor.** The move keeps each behaviour. A better design comes before the move in Julia, or after
  the switch.
- **An editor for Giulia code.** The Julia domain moves as it is. A domain that edits the bound database is a plan of its
  own.

## 11. Risks

- **The language plans are most of the work.** Steps 3 and 4 test them early with real code, and step 4 can stop the plan.
- **The code can be too slow.** Giulia calls each large function through a table. It also has the open question of one
  code for each method or one for each list of types. The plan of the compiler has both points.
- **A daily report that nobody reads.** The share of the accepted methods must not go down. A change that uses a new
  feature of Julia shows in the report of the next day.
- **The replacements grow.** Each one is code that exists two times. The report counts them, and step 4 looks at the
  list.
- **The order of threads.** Julia has no fixed order, and a test in Giulia has one. A test that depends on the order can
  differ between the languages. Such a difference needs a reason and not only a second run. [The plan of the
  tests](a-test-gives-the-same-result-each-time.md) removes such tests before step 5.

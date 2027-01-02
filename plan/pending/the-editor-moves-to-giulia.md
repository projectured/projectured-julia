# The editor moves to Giulia

> **Status (2026-12-17):** approved by the owner, after a discussion on 2026-12-16 and 2026-12-17. The owner decided
> the points of section 2. The other choices are proposals of the assistant, which the owner approved with the plan. On
> 2026-12-22 the owner accepted the changes of the converter, which are the rows 7 to 12 of section 2. Part 1 of step 1,
> the report, is done (2026-12-22). Section 12 has its results, and section 13 has what the owner decided about the features
> that no plan of Giulia had. Part 2 of step 1, the program, is done too (2026-12-22). Section 14 has its design, its results
> and a correction of the numbers of part 1. Part 3, the daily run, is built (2026-12-22, section 15). It is done when it
> ran on seven days in a row without a red run. The night runs of 2026-12-23 and 2026-12-24 were red. On 2026-12-26 the owner decided
> that the daily run reports only the JSON editor for now, so the seven days start again. They start with the first run that has the repair for Julia 1.13 (section 23). Since
> 2026-12-22 the converted program starts with the library of Giulia (section 16). Section 17 has the language of 2026-12-23, with which
> Giulia accepts 32.5 % of the methods. Sections 18 to 20 have the work of 2026-12-24. With the types with parameters, Giulia accepts 43.5 % of the methods. Section 24 counts
> what stops the whole editor, by cause, and proposes an order of the work.

Giulia is a language, a compiler and a store for programs that agents write. Its repository is `projectured/giulia`. This
plan names three plans that are there, in `plan/pending/` and `plan/done/` (state of 2026-12-22):

| Short name | File | State |
|---|---|---|
| the compiler | `the-compiler-compiles-itself.md` | in work |
| the bound database | `the-program-is-a-bound-database.md` | done |
| the macros | `the-macros-are-a-program-of-their-own.md` | approved, step 1 (the probe) done |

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
| 5 | The update of a live program is explicit work of the agent. Section 6 has the rule. The system converts the values of a changed struct, when the agent asks for it. | the owner, 2026-12-17; the owner, 2026-12-22, for the conversion |
| 6 | Each test is deterministic by itself. The tests change in Julia before the port. | the owner, 2026-12-17; [a test gives the same result each time](a-test-gives-the-same-result-each-time.md) |
| 7 | A program makes the port, and it runs again when the editor or Giulia changes. It can port a part of the editor. It shows what is hard to port, and it can also serve other Julia programs. | the owner, 2026-12-22 |
| 14 | The converter puts a scoped value in place of the store of the task, which holds the list of the cells that compute now. The Julia source stays as it is. Section 20 has the form. | the owner, 2026-12-24 |
| 15 | Giulia gets `new{typeof(a), typeof(b)}(a, b)` with step 4 of its plan B. The macro of the documents stays as it is. | the owner, 2026-12-24 |

The rows 8 to 13 are proposals of the assistant for row 7. The owner accepted them on 2026-12-22. Section 3 has the
rules of the rows 8 to 12, and [section 7](#the-declarations-of-sdl) has those of row 13.

| | Proposal | Rejected |
|---|---|---|
| 8 | The report has all reasons why Giulia refuses a definition. | Only the first reason. The next one then shows only after Giulia has the first feature, and nobody sees which change helps most. |
| 9 | The converter also works on a part that we choose by its tests, and the report counts three things. | Only the share of the accepted methods. It can be high while almost nothing runs. |
| 10 | A replacement holds a hash of the Julia definition that it replaces. | A list without a hash. The editor changes each day, and an old replacement then hides a change. |
| 11 | The converter is a general program. The rules of the editor are in files of their own. | One program with the rules of the editor inside. Each other Julia program then needs a copy. |
| 12 | The report comes before the language steps. | The converter after six language steps. Its report can help to choose these steps. |
| 13 | The converter takes the declarations of SDL that the editor uses from the Julia package `SimpleDirectMediaLayer`. | Declarations that we write by hand: we must keep them equal to the package until the switch. All declarations from the C headers: more work, and the editor uses less than a tenth of the functions. *The branches `sdl3-port` and `sdl3-jll` replace this package with one of our own. Section 7 has both cases.* |

**Rejected:**

- **A process for each background work,** which gets values and gives values back. The owner chose the way of Julia.
- **A generic rule for the state after an update,** such as "each computed cell computes again". The owner: "there's no
  generic rule I think".

## 3. The way: one source until the switch

**The Julia sources stay the only source until step 6.** A converter reads them and makes the Giulia program. Nobody
edits the converted program. So we can delete its store and make it again after each change of the editor or of Giulia.

When Giulia does not accept a form, there are three ways. The first one that works is the right one:

1. **The Julia source gets another form** that both languages accept. The change goes into this repository as each other
   change, and the Julia tests check it.
2. **The language of Giulia gets the feature,** when many definitions need it.
3. **A replacement:** a definition that Giulia has in a form of its own, such as the read of a file or the body of a
   lock. The converter has a list of them, each one with its reason. Both forms must pass the same tests.

**The converter does not guess.** If it has no exact rule for a form, it refuses the definition and reports it.

**A replacement can get old.** Each one holds a hash of the Julia definition that it replaces, without its comments. If
the hash differs, the converter does not use the replacement. It refuses the definition, and the report lists the
replacement as old.

About 700 of the 3,500 macro calls need a new form, because a macro call of Giulia contains only ordinary code. This is
the first way: the macro in Julia accepts the new form too, so the source changes once.

**The converter binds the names.** Julia knows which definition a name means, because it has modules. Giulia has no
modules and stores the thing itself. So the converter asks Julia, and it computes the number of each definition in Giulia
from its name in Julia (section 14). The numbers stay the same from run to run. Names that two modules share are then no problem. On
2026-12-10, these were 2 of about 11,100 public names and 207 of about 8,300 private ones.

**Until Giulia has macros, the converted program is only for tests.** The converter then expands the macros with Julia,
and the expanded code is hard to read. The switch needs a program with its macros.

### The report

**The report has all reasons for each refused definition.** An example:

```julia
function get_total(items)
    return sum(item -> item.size, items)
end
```

On 2026-12-22, Giulia lacks three things for this function: the closure, the field of a value with an unknown type, and
the function `sum`. The converter finds the reasons itself, with a table of the forms and functions that Giulia lacks. It
also gives each definition to Giulia, so a table that is old or not complete shows as a difference.

For each reason, the report has three numbers:

| Number | What it helps to decide |
|---|---|
| the methods that need it | how much of the editor waits for it |
| the methods that need only it | what we gain at once when Giulia gets it |
| the places in the sources | few places are a reason to change the editor, and many places are a reason to change Giulia |

**The report counts three things,** for each package and for the part that we chose:

1. the methods that Giulia accepts;
2. the methods that can run, because Giulia also accepts all that they need;
3. the tests that give the result of Julia.

**We choose a part by its tests.** We name some tests, and the converter takes each definition that they reach. Step 1
decides how it finds them: by the names that the code uses, or by the lines that ran in Julia. The first part is the
cells with their tests. Part 2 of step 1 decided for the names (section 14).

### The general program and the rules of the editor

The converter has two parts:

- **The general program** knows Julia and Giulia. It has no name of the editor, and a test checks this.
- **The rules of the editor** are files with data and code for this repository only: the list of the packages, the chosen
  parts, and the replacements.

Another Julia program needs only its own rules. The first use can be the Julia packages whose code step 5 takes. The
general program is a Julia program, because it asks Julia for the names and the macros. It stays in this repository, in
a folder of its own, because the repository of Giulia gives up its Julia code.

## 4. What the language needs

Counted in `source/` on 2026-12-17, with 15,729 methods. A method counts when the language has each feature that it uses.
The count reads the syntax only. The last column is the thin chain of step 4.

**Do not plan with the shares of this table.** It counts no missing function of Julia, and it takes each row as if Giulia
accepted every use of the feature. The converter counted both on 2026-12-22: Giulia accepts 77.6 % of the methods after all
plans that existed on that day, and not 99.9 %. Section 12 has the reasons, and section 14 corrects the numbers of today.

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

The report of step 1 gives the numbers of today, with the missing functions of Julia:
[editor-report.md](../../tool/converter/editor-report.md). Section 12 compares the two counts.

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

A running program can get new versions of its structs and functions. The agent asks for the update, and nothing occurs
without a request. [A plan of Giulia](https://github.com/projectured/giulia/blob/main/plan/pending/a-live-program-takes-a-changed-struct.md) has
the design, which the owner approved on 2026-12-22:

1. The agent asks for the update. When no live value is old and no task runs a changed function, the update takes effect at
   once, and the window stays open.
2. Else the answer is a list, and nothing changes: which fields the system copies, which it drops, which need a value, and
   which tasks must end.
3. The agent asks again, with an expression for each field that needs a value. The window closes for a moment, because the
   system makes a copy of the process for the way back.
4. The system copies each field that stayed, the expressions give the rest, and each reference gets the new value. When a part
   fails, the program continues as before the update.

- **A closure is a value of a struct too.** A cell holds the closure of its computation. When the variables of this closure
  changed, the editor must make the views again, because no expression can read an old closure.
- **The system makes no cell invalid without a request.** So a computed cell can still have a value from old code after an
  update. The agent makes such a cell invalid with ordinary code of the same request.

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

**The report comes first (accepted by the owner, 2026-12-22).** Part 1 of step 1 waits for no language step, because it
reads Giulia as it is. It starts on the word of the owner. The order of the language steps stays, until the owner
changes it after a look at the report.

The converted program starts small, with the cells and their tests only. Of the 459 checks of the cells, 350 need only
the first language steps. Of the others, 47 need the print, 23 the search for free memory, 26 tasks, and 13 need new code
while the test runs, a docstring, or a measure of time.

- [ ] **Step 1: the converter,** with the rules of section 3. It has three parts:
  - [x] **Part 1: the report** (2026-12-22, section 12). The general program reads the sources of all packages, and lists each definition that
    Giulia refuses with all its reasons. It counts the accepted methods and the methods that can run.
    *Done when* the report covers all packages and agrees with section 4 to 3 points, or names the cause. For each
    definition, the table of the reasons and Giulia must also agree: both accept it, or both refuse it.
  - [x] **Part 2: the program** (2026-12-22, section 14). The converter puts each accepted definition into the branch `editor` of a store. It has
    the replacements with their hashes, and it can take a part that we choose by its tests.
    *Done when* two runs on one commit into two empty stores give the same program, a changed Julia definition makes its
    replacement old in the report, and a small Julia program that is not the editor goes through with rules of its own.
  - [ ] **Part 3: the daily run** (built 2026-12-22, section 15; the seven days start again with the first green run that has the repair for Julia 1.13, section 23). The converter runs once a day, runs the tests that can run in both languages, and
    compares the report with that of the day before.
    *Done when* it ran on seven days in a row, and each report has the three counts of section 3.

  *Needs* the plan of the bound database, which is done.
- [ ] **Step 2: the language.** The plans A to E of section 4, the plan of the operations of
  [section 13](#13-the-features-that-no-plan-had), and the plan of the macros. Each one has its own steps and its own
  approval by the owner.
  *Done when* all seven are done. Steps 3 and 4 below start earlier, as soon as the plans that they need are done.
- [x] **Step 3: the cells** (done 2026-12-25). `source/kernel/cell` has 1,820 lines, and its tests have 1,658.
  *Done when* 420 of the 459 checks of the cells give the result of Julia: the 350, the 47 with the print and the 23 with the
  search. The 26 with tasks follow when plan E has its tasks. Each of the other 13 has a reason that the owner accepted, or
  another form in both languages. For 10,000 random graphs of cells with random writes, the values and the number of
  computations must also be equal.
  *Reached:* 444 of the 453 checks that both languages have give the result of Julia ([section 21](#21-the-tests-of-the-cells-run-in-giulia)).
  The 10,000 random graphs are equal, and the cost of `_get_computing_stack` is measured ([section 22](#22-the-random-graphs-of-cells)).
  *Still waits:* the last 9 checks, all in the test "a struct of untracked cells", need an own `getproperty` and a struct type
  without its parameters as a value (step 4 of plan B). The checks with tasks pass with all tasks on one thread, and the run
  with more threads waits for step 5 of plan E.
  *Needs* the steps of A, B and C that section 16 of the plan of the calls names, step 2 of the plan of the operations for
  `c[]`, and an answer for the three needs that [section 14](#what-the-cells-wait-for) found.
- [ ] **Step 4: the thin chain.** A JSON document in a window, from a key press to the new picture. In Julia, 572 methods
  with 4,124 lines run for this, without the window, the loop and the code that macros make (measured by the lines that
  ran, 2026-12-17). The same measure with the definitions of the converter gives 556 methods on 2026-12-25, and Giulia
  316024ac5 accepts 353 of them (63.5 %). The first count took the methods from the plain syntax, so the difference of 16
  is no list of 16 methods. **Use 556 from now on.** A first list of the same day had 564 methods. For 8 of them only the
  lines of quoted code in a macro ran, so no key press calls them.
  [editor-thin-chain.md](../../tool/converter/editor-thin-chain.md) has these methods with the reasons against each one, and
  the daily report has their counts. The owner ordered this list on 2026-12-25.
  *Done when* 1,000 random key presses give the same document and the same printed result as in Julia, and the measures 1
  to 4 of section 8 are done. **If a limit does not hold, the plan stops for a decision of the owner.**
  *Needs* step 3, steps 2 to 4 of D, step 3 of A for the methods with any number of arguments
  ([section 13](#what-the-probe-of-the-operations-showed)), more of the library of A, and a window through C libraries,
  with [the declarations of SDL](#the-declarations-of-sdl) that this window uses. It does not need the macros:
  until their plan is done, the converter expands them with Julia.
  *The window is done* (2026-12-26): the converted editor opens the JSON document in its window, and 1,000 random inputs give the
  same documents and pictures as in Julia. The plan [the JSON window runs in Giulia](../done/the-json-window-runs-in-giulia.md) has the
  proof and the numbers.
- [ ] **Step 5: the rest,** in four parts: the kernel, the platform, the domains, and the backends with the adapters.
  *Done when*, for each part, each test suite gives the results of Julia, and each difference has a reason that the owner
  accepted.
  *Needs* A to E and the macros.
- [ ] **Step 6: the switch.** The database becomes the source. This repository then holds the text form that the database
  writes. The rules of the editor and the Julia sources go. The owner decides then where the general program stays.
  Only after this step can an agent develop the editor from within. Before it, the converter makes the program again each day,
  so an edit in the Giulia editor would be lost.
  *Done when* three things are true: all suites agree for seven days in a row, the owner worked with the Giulia editor,
  and each program that stands on this editor has a plan of its own. **The owner gives the word for the switch.**

### The packages of Julia that the editor uses

Giulia can call C, but it can not load a Julia package. Step 5 needs one of these ways for each package:

| Package | Used by | Way |
|---|---|---|
| SimpleDirectMediaLayer, or ProjecturedSDL3Library when the branches for SDL 3 land | the window | the converter takes the declarations that the editor uses, and they call the C library |
| X11, FFMPEG, the ODBC driver | the window, the video, ODBC | call the C library |
| HTTP, JSON3 | the web backend, the models, the language server, MCP | the converter takes the code, or a C library takes its place |
| ModelContextProtocol, AgentClientProtocol, ClaudeCodeACP | the MCP server, the agents | the converter takes the code |
| DataFrames, Tulip, MathOptInterface | two adapters | open: take the code, use a Julia process, or leave the adapter out |

The owner decides the last row before the adapters start.

### The declarations of SDL

The Julia package `SimpleDirectMediaLayer` declares the functions, the structs and the constants of SDL. A tool made most of
it from the C headers, and almost each function is one call of C:

```julia
function SDL_RenderFillRect(renderer, rect)
    ccall((:SDL_RenderFillRect, libsdl2), Cint, (Ptr{SDL_Renderer}, Ptr{SDL_Rect}), renderer, rect)
end
```

**The converter takes the used part of the package** (accepted by the owner, 2026-12-22). The names stay the same, so the
calls in the SDL backend stay the same. The Julia editor keeps the package without a change. After the switch, the
declarations are ordinary code of the editor.

| In the package, version 0.5.0 | All | Used in `source/`, commit 9461a49b1 |
|---|---:|---:|
| functions | 1,118 | 92 |
| structs | 98 | 19 |

A search of the text counted them, without comments and docstrings. The tests of the backend are not in the count.

**The 7 functions that the first report refused need no new form of Giulia.** They are `SDL_GetRendererInfo`, `SDL_MapRGBA`,
`SDL_PeepEvents`, `SDL_PollEvent`, `SDL_PushEvent`, `SDL_SaveBMP_RW` and `SDL_WaitEventTimeout`. Each of them takes the address of
a struct that has a tuple of numbers, and Giulia does not take such a struct behind an address. On 2026-12-25, small programs
in Giulia 316024ac5 called all 7 in the library of SDL 2, without a window, and each result was right. The declarations had these forms:

| In the package | In Giulia |
|---|---|
| `SDL_Event` with a tuple of 56 bytes | seven fields of the type `UInt64`. For one kind of event, the code reads the memory of C with `unsafe_load(Ptr{SDL_KeyboardEvent}(memory))`. |
| `SDL_PixelFormat` with a tuple for the bytes that nobody uses, and an address of its own type | two fields `padding1` and `padding2`, and `next::Ptr{Cvoid}` |
| `SDL_RendererInfo` with a tuple of numbers for the formats | one field for each number |
| `Ptr{SDL_RWops}` | `Ptr{Cvoid}`, because the backend only gives the address to the next function |

**Proposal:** the converter writes a tuple of numbers in a struct of C as one field for each number. The replacements of the
editor have the other forms.

The converter does not have this part yet. It needs work at these points:

- **The converter reads only the packages of the editor.** The rules of the editor must also name a package of which the
  converter takes only the definitions that the program uses.
- **A parameter without a type.** The functions of the package have such parameters, and in Giulia they have the type `Any`.
  The first test must show whether a `ccall` of Giulia takes such a value and converts it as Julia does.
- **An enumeration.** The package makes its enumerations with the macro `@cenum`, and it uses them as types in a `ccall`.
  Giulia accepts only numbers, `Bool` and addresses there. A replacement can make each enumeration a number.
- **The event.** `SDL_Event` holds 56 bytes, and a method of `getproperty` reads each kind of event from them. The backend
  must read the event from the memory of C with `unsafe_load`, as in the table above, or the method needs a replacement.
- **The language.** Giulia needs `Ref`, which is step 4 of
  [a program opens a window](https://github.com/projectured/giulia/blob/main/plan/pending/a-program-opens-a-window.md).
- **The library files.** In Julia, packages bring the files of SDL2, SDL2_ttf and SDL2_image. A program of Giulia takes the files
  of the system. A comparison with Julia must use the same files on both sides, because another version can draw a text in
  another way. **Open:** how a release of the Giulia editor gets these files.
- **The licence.** The package has the MIT licence, so its notice stays with the declarations.

**When the branches for SDL 3 land.** The branches `sdl3-port` and `sdl3-jll` move the SDL backend to SDL 3. On 2026-12-22 they
are not on `main`, and nobody decided whether they land. There the backend uses `ProjecturedSDL3Library`, a package of this
repository, and its file `Sdl3Api.jl` has the declarations. Clang.jl makes this file from the C headers. The way stays the
same: the converter takes the declarations that the editor uses. These points change:

- The converter reads a package of the editor there, so the rules need no foreign package. It must still take only the used
  definitions, because the file has 1,468 functions and 179 structs. The counts in the table above are only for
  SimpleDirectMediaLayer.
- An enumeration is a plain integer there, such as `const SDL_BlendMode = Uint32`. So it needs no replacement.
- A call has the form `@ccall libsdl3.SDL_RenderFillRect(renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_FRect})::Bool`. So the
  converter must write the macro `@ccall`.
- The library files are those of SDL3, SDL3_ttf and SDL3_image.

The parameters without a type and the need for `Ref` stay. The method of `getproperty` for `SDL_Event` stays too, and the event
holds 128 bytes there.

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
3. the list of the replacements and the list in the repository, with no old replacement in use.

A difference stops the work on new code until its cause is known. The daily run of section 15 compares the first and the third
one. The second one comes with step 4, because no example runs in Giulia before.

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
  list. Each change of a replaced Julia definition also needs work on its replacement.
- **The general program grows for programs that nobody ports.** It gets a rule only when the editor or a named program
  needs it.
- **The order of threads.** Julia has no fixed order, and a test in Giulia has one. A test that depends on the order can
  differ between the languages. Such a difference needs a reason and not only a second run. [The plan of the
  tests](a-test-gives-the-same-result-each-time.md) removes such tests before step 5.

## 12. The report of part 1

**Part 2 corrected these numbers (2026-12-22).** Giulia accepts 22.4 % of the methods, and not 16.1 %. The rows before
"D, fields by name" are about 6 points too low, and the bullet about the field of a value with an open type is wrong.
[Section 14](#the-correction-of-the-report) has the cause and the new table.

**The result (2026-12-22):** Giulia accepts 2,547 of the 15,812 written methods, which is 16.1 %. 784 to 881 methods can run.
The report covers all packages, and the reader refused no file. For each definition that both sides judged, the table of
the converter and Giulia agree, or the difference has a cause. The full report is
[editor-report.md](../../tool/converter/editor-report.md), and
[converter-guide.md](../../documentation/guide/converter-guide.md) says how to make it again. One run needs about 45
seconds, and two runs on one commit give the same numbers.

### What the plans of Giulia bring

Each row adds one plan to those above it. The number is the share of the written methods that Giulia then accepts.

| Giulia has | Share |
|---|---:|
| what it has today | 16.1 % |
| + A, values and the library | 38.9 % |
| + B, types and functions | 50.6 % |
| + C, memory and faults | 53.0 % |
| + D, fields by name | 67.1 % |
| + the macros | 68.6 % |
| + E, the outside | 71.9 % |
| + the forms that the converter does not write yet | 77.6 % |

- **22.4 % of the methods stay refused after all plans.** Four reasons make most of them. Each of the first three alone
  stops more than 800 methods:

  | Reason | Methods that need it | Places | In the plans of Giulia |
  |---|---:|---:|---|
  | `object[]`, the read of a cell | 1,096 | 2,973 | no plan names it |
  | a method with a default value for a keyword and an argument with an open type | 987 | 987 | a limit of today, without a plan |
  | an operation, an index or `length` of a value with an open type | 977 | 2,562 | plan B refuses it on purpose |
  | a question about types or methods, such as `nameof` or `supertype` | 531 | 738 | no plan names it |

- **The field of a value with an open type brings the most at once.** 1,261 methods need only this feature of plan D. No other single
  feature brings more than 644.
- **The library is the widest need.** 6,109 methods call a missing function of Julia, and 529 functions are missing. `isempty` alone is in 1,287 methods.

Section 13 has what the owner decided about these four features.

### The design

- **The table has two sorts of rows.** The converter finds most reasons in the form of the code. Some need the types of all
  values, so only the checker of Giulia finds them. For these, the table has the form of the message.
- **The converter writes a text also for a refused definition.** Giulia then judges the same code, and this finds a row
  that is old. The converted text shows a form that is refused for the same cause.
- **An abstract type stands for each type that is missing.** Without it, one refused struct hides the errors of all methods that name it.
- **"Can run" has two limits,** because the converter counts the values of a call, but does not find its method.
- **Each report has a new store.** A fault of the server can leave a store that refuses each later edit.
- **The seed of the server is fixed.** The server gives random keys to new things, and the order of its checks follows the keys.
- **Three labels stand in the place of a plan:** the converter does not write the form yet, a rule of Giulia refuses it, or no
  plan names it.

### The comparison with section 4

Section 4 counts each feature, also those that Giulia has today. The table of the converter counts only what is missing. So the rows
before "abstract types" can not agree. Without the library, the other rows differ by 3.1 points or less:

| The language has | Section 4 | The converter |
|---|---:|---:|
| + abstract types, and the selection of a method | 60 % | 56.9 % |
| + closures | 72 % | 69.1 % |
| + type parameters | 79 % | 76.8 % |
| + dictionaries, `@computation`, `try` | 84 % | 81.9 % |
| + fields by name | 93 % | 91.2 % |
| + macros | 95 % | 94.6 % |
| + files, processes, regular expressions | 98 % | 97.4 % |
| + tasks and locks | 99.9 % | 99.9 % |

*The cause of the 3.1 points:* section 4 finds a function as a value only in a call of a known function, such as `map`. The converter
finds each one, and also each call of a value. The call of a value alone makes 0.9 points.

### Faults that the work found

- **In the editor:** the macro `@_printer_only` in `source/platform/widget/WidgetToGraphics.jl` writes its four functions without `esc`. So Julia
  gives them hidden names, and the 28 methods of its 7 uses have no effect. The general methods run in their place.
- **In the server of Giulia** (commit 90bac91), two programs stop a request with "the index 1 is outside, the number of
  elements is 0", and the store then refuses each later edit:
  - a struct with an error, and beside it a method with the name of the struct;
  - `(e isa Unknown) && (e.head === 1)`, where the program has no type `Unknown`.
- **In the checker of Giulia:** when methods call each other without a written result type, the random keys decide which of them get
  the error. So one text can give 4,409 errors in one run and 4,428 in the next one.

## 13. The features that no plan had

The owner decided on 2026-12-22 about each feature of the table in section 12. Most of them come into the language, and the plan
`an-operation-is-a-call-of-a-function.md` of the Giulia repository has their design and their steps. The owner
approved that plan on 2026-12-22, and it is one of the plans of step 2. The table of the converter names it as "operations".

| Feature | Decision of the owner | Where |
|---|---|---|
| `object[]` | brackets on a struct call `getindex` and `setindex!` | Giulia |
| a keyword with a default value, and an argument with an open type | a call with keywords selects its method when the program runs | Giulia |
| an operation, an index or `length` of a value with an open type | operations are functions with methods, and they select when the program runs | Giulia |
| two kinds of numbers in one operation | Giulia converts them as Julia does | Giulia |
| a number that goes into a place with a type, such as a field or an element of an array | Giulia converts it as Julia does | Giulia |
| the name of a type, the type above it, and its kind | as in Julia | Giulia |
| `methods(f)` | one function gives the types for which a function has a method | Giulia and the editor |
| `invoke` | as in Julia | Giulia |
| `invokelatest(f, x)` | a function of the library that calls `f(x)`; until it is there, the converter writes `f(x)` | the library and the converter |

After that plan, Giulia can accept about 98 % of the methods. This is a sum from the report of section 12, and not a measure.

### What the probe of the operations showed

Step 1 of that plan is a probe. It read the loaded editor without its adapters on 2026-12-22 (51c97d7f6). The editor has 269 methods for the
functions of the operations, such as `getindex`, `length`, `==` and `push!`. Each of them keeps the rule of the plan: at one place or more, it
takes only types of the editor. Two facts change the work of the port:

- **154 of the 269 methods take any number of arguments.** The macros of `ForwardProtocol.jl` write them, for the cell vectors and for the documents
  of JSON, YAML, Markdown and RST. So they also need step 3 of plan A, the arguments with tuples. Step 4 of this plan, the JSON editor, needs
  them.
- **Seven types get operations from the library of Julia,** because they lie below a collection of Julia. Giulia has no such type above them, so
  the port must write these methods for each type:

| Types | Below | The operations of the library that the port must write |
|---|---|---|
| `ImmutableList`, `HiddenElements`, `DocumentMatches`, `ChartDateColumn`, `_WorkspaceFileChoices` | `AbstractVector` | `length`, `==`, `copy`, `isless`, and an index with a range |
| `ImmutableTable` | `AbstractDict` | `==`, `copy` and `getindex` |
| `ImmutableSet` | `AbstractSet` | `==`, `<` and `<=` |

The three enums `LayoutDirection`, `SqlTokenKind` and `_CellState` need `isless` in the same way. The port writes only the methods that the
editor calls. The report of part 1 does not count these missing methods, because no text of the editor has them.

### What the converter does

The counts are from the text of `source/` on 2026-12-22.

- **`invokelatest(f, x)` stays** since a decision of the owner of 2026-12-31: the library of Giulia gets `invokelatest(f, values...)`, which calls `f(values...)`.
  For a Giulia without it, the call becomes `f(x)`. The macro form `@invokelatest f(x)` always becomes `f(x)`. The older decision was: it becomes `f(x)`, at about 104 places. Each call of Giulia goes through the program table, so
  it runs the newest code. This rule belongs to the general program, because it is right for each Julia program.
- **`@invoke f(a::T, b)` becomes `invoke(f, Tuple{T, typeof(b)}, a, b)`,** at 20 places.

### What changes in the editor

- **One function takes the place of the loops over `methods(f)`.** The editor has 16 such loops, and 14 of them collect the types or
  the keys of one argument: the file formats, the settings, the backends and others. They become calls of one function of the
  kernel. Its draft name in the plan of Giulia is `list_argument_types(f, place)`. In Julia, its body is the loop of today. In Giulia, the
  language has it. This makes the editor simpler in Julia too, so it can come at any time before step 5.

### What needs another form

Giulia has no modules, and its store holds the program and its documentation. So some places get a replacement, or another
form in both languages. These are proposals of the assistant:

| Form | Places | Other form |
|---|---:|---|
| `which(f, types)`, to see if a type has its own method and not only the default | 4 | a function that answers this question, with a method for each type |
| `parentmodule`, `moduleroot`, `names(module)` | about 40 | the text for a person has only the name of the type; the tools that read the Julia program ask the store |
| `invoke_in_world`, `get_world_counter` | 10 | none is necessary, because a program of Giulia has one version |
| `typename`, `unwrap_unionall` | 47 | decided with the type parameters, step 4 of plan B |

## 14. The program of part 2

**The result (2026-12-22):** the command `write-program.jl` puts the converted program into the branch `editor` of a store.
[converter-guide.md](../../documentation/guide/converter-guide.md) says how to use it.

| | The whole editor | The cells with their tests |
|---|---:|---:|
| definitions in the sources | 36,381 | 280 |
| definitions in the branch | 7,650 | 55 |
| types with an abstract type in their place | 1,469 | 8 |
| time of a run, with the report | about 90 s | about 45 s |

The three conditions of part 2 hold:

- **Two runs into two empty stores give the same program.** This is true for the whole editor, the cells and the sample program. The files
  are equal, also the file with the numbers of the definitions.
- **A changed Julia definition makes its replacement old in the report.** The tests of the converter change a copy of the
  sample program. A changed comment changes no hash.
- **The sample program goes through with rules of its own,** in `tool/converter/test/sample/SampleRules.jl`. Three of its
  four converted tests run in Giulia and pass. The other one waits for type parameters.

**The cells are not complete.** Giulia accepts 32 of their 231 methods today. Of the 90 tests that the converter makes of
their five test functions, one runs in Giulia, and it passes. The others wait for the plans of step 2.

### The design

These choices are proposals of the assistant.

- **The number of a definition comes from the name of its Julia definition.** Giulia finds a thing by a long number, which is
  random for a new thing. The converter computes it as a hash of the name with its modules, and for a method also of the
  types of its arguments. So no file with a table is necessary. A definition keeps its number in each store, also when the
  program around it changes, and the store keeps its results.
- **The program goes into the store as files.** A text for `giulia set` can not give a number to a new thing. So the
  converter first makes the program in a temporary store, and removes what Giulia refuses. It then writes the
  files with `giulia save`, puts its own numbers in, and reads them with `giulia load`.
- **The old program goes away last.** The new program first gets a branch of its own, `editor-incoming`. Only when it is in the
  store does it take the place of the branch `editor`.
- **An abstract type stands for each missing type,** in the group `stand-ins.gl`, below the same type as in Julia. No value has
  such a type.
- **The names in the code choose a part, and not the lines that ran.** Giulia checks a whole method, so a method that no
  test runs is still necessary. A method stays out when no code of the part can make a value for one of its arguments.
- **A test set becomes a test of its own** when it uses no variable of the function around it. Without this rule, one missing form
  refuses the 331 checks of `test_cell` together. A check that fails throws an error with its text.
- **A replacement names its Julia definition with the types of its arguments,** and it stands in a file of the language of
  Giulia. The editor has one: the preference that turns the check of the writer on.
- **Of two definitions with the same name and types, the last one goes in,** as in Julia.
- **Four labels stand in the place of a plan.** The new one is "another form": the program gets another form there, as section 13 says.

### The correction of the report

An abstract type has no fields. When it stood for the struct `FaultStore`, Giulia refused `store.wake` with the same message as for a
value with an open type. Part 1 gave this reason to plan D. But the method only waits for its struct, as another
method waits for a function that is not there. The converter now makes this difference.

| Giulia has | Part 1 | Now |
|---|---:|---:|
| what it has today | 16.1 % | 22.4 % |
| + A, values and the library | 38.9 % | 45.0 % |
| + B, types and functions | 50.6 % | 56.8 % |
| + C, memory and faults | 53.0 % | 59.2 % |
| + D, fields by name | 67.1 % | 67.3 % |
| + the operations | no plan | 84.7 % |
| + the macros | 68.6 % | 86.3 % |
| + E, the outside | 71.9 % | 90.3 % |
| + the forms that the converter does not write yet | 77.6 % | 98.8 % |

- **Plan D brings less at once.** 412 methods need only this plan, and not 1,378. The field of a
  value with an open type is the only reason of 293 methods, and not of 1,261.
- **The library brings the most at once.** 656 methods need only a missing function of Julia, and 522 only a missing type.
- **The new numbers are an upper limit.** Giulia can find another reason in a method when its struct is there.
- **The comparison with section 4 changes sides.** The rows before "fields by name" rise by about 6 points. They were 3 points below
  section 4, and they are now 3 to 4 points above it. The cause is this upper limit.
- **After all plans, 1.2 % of the methods stay.** Most of them ask about the methods or the modules of the program, which section 13
  answers with another form.

### What the cells wait for

[cells-report.md](../../tool/converter/cells-report.md) has all reasons. The plans that section 16 of the plan of the calls names do
not give the cells everything. Three needs come in addition to `c[]`. All of them are in `source/kernel/cell`:

| Need | Methods | Where | Plan |
|---|---:|---|---|
| the store of the task, `task_local_storage` | 3 | `_get_computing_stack`, `run_without_cell_tracking`, `find_cell_fault_scope` | E |
| locks, atomic fields and the current task | 9, and 2 structs | `CellWriterCheck.jl` | E |
| `isdefined(cell, :value)` | 2 | `_recompute!`, `_is_same_plain_value` | D |

**Each computed cell uses the first row.** So the 350 checks of section 7 that need only the first language steps also wait
for it. Three answers were possible, and the owner chose the first one on 2026-12-24:

1. a replacement in the converter, which keeps the stack of the computations in a scoped value;
2. the part of plan E with the store of the task comes earlier;
3. the Julia source gets another form.

The first one needs no change of the language and of the order of the plans. Section 20 has its form.

## 15. The daily run of part 3

**The result (2026-12-22):** the command `write-day.jl` makes the reports of a day, and the workflow
[converter.yml](../../.github/workflows/converter.yml) runs it each night on GitHub with the newest `main` of this repository, with a fixed commit of Giulia, and with the newest `main` of Giulia.
[converter-guide.md](../../documentation/guide/converter-guide.md#the-daily-run) says how to read a report and what to do when a run is red.
The part is done when the workflow ran on seven days in a row.

### The design

These points are proposals of the assistant:

- **It runs on GitHub, and not with a timer on this machine.** GitHub compiles the packages in about 20 minutes and costs nothing here.
  The machine is often full, and its nights are for measures that need quiet. The night run of Giulia works in the same way.
- **Each run writes a record,** `day-record.tsv`, with a row for each definition and for each test. The next run reads it, so the report names each
  definition that changed. GitHub keeps the files of a run for 90 days.
- **The definitions come from the names.** A row has the name with the arguments and the hash of the Julia code. So the
  report can say if a definition changed its state because its Julia code changed, or because Giulia or the converter did.
- **Julia runs the test functions as they are.** A test set of another type records the outcome of each test set in it. So the check
  does not depend on how the converter splits a test, and it knows how many checks ran.
- **A run is red only when something needs a person:** a test with two outcomes, a replacement that is old, that has no definition or that
  Giulia refuses, a difference between the table and Giulia, a form that the converter can not read, and a failed test of the converter.
  GitHub then sends a mail to the person who changed the time of the workflow last. A lower count makes no run red, because each day changes the
  sources, and a report that is red each day finds no reader. The first table of the report shows each change of the counts.
- **The workflow opens no issue.** The night run of Giulia does. Here, the guard of the development cycle opens an issue only after a
  person says yes, and this run keeps to that.
- **The tests of the converter run after the reports,** because no other workflow runs them.

### What the first runs found

The command ran on this machine with one commit of the editor (9461a49b1) and two commits of Giulia: dad8fde of the afternoon and
31dec16 of the evening. A run needs 2.5 to 4 minutes on the busy machine, and 5 GB of memory.

| | The whole editor | The cells |
|---|---:|---:|
| methods that a person wrote | 15,812 | 231 |
| accepted by Giulia | 3,536 (22.4 %), 8 less than in the afternoon | 32 (13.9 %) |
| can run | 786 to 887 | 6 |
| tests that give the result of Julia | - | 1 of 90 |
| checks in these tests | - | 1 of 459 |

- **Eleven methods are no longer accepted, and three others are.** Giulia now selects a method for an open value when the program
  runs. So it sees that these methods can call themselves, and it asks for a written result type. An example is
  `get_link_target(link::ReferencedDocument)`. The Julia sources can get these types.
- **Giulia does not check code that can never run.** It accepts a method that calls a missing function there. The report names no
  difference when Giulia says for another method that this function is not there.
- **Giulia has a library now,** with functions for texts and numbers such as `isempty`, `max` and `startswith`. The numbers of the
  table above are without it. Section 16 has the work that takes it.

### What the first run on GitHub found

The run of 2026-12-22 (51165666676) was red. It made all reports, and the tests of the converter passed. It uses Julia 1.13.5, and this
machine uses Julia 1.14. So it showed two faults of the converter that no run here can show:

- **A type as a value, `Type{T}`.** Julia 1.14 represents such a type in another way than 1.13. Here the converter gave these methods the reason
  "a type parameter". On GitHub it gave the right reason, but its example text was `DataType`, which Giulia accepts. So the table and
  Giulia differed for 20 methods. Now both versions give the reason "an argument or a field with the type `Type{T}`", and Giulia refuses the text.
  The report counts 589 methods with this reason, and step 4 of plan B brings the feature. The part `cells` also had 17 definitions here that it did not have on GitHub, and three were missing. Now it has the same definitions in both
  versions. So the cells have 225 methods, and not 231 as in the table above and in section 14.
- **The names that a macro makes.** Julia puts a counter into them, such as in `#9#value`. The converter removed such a number only at the end of
  a name. So 189 methods had another hash on GitHub, and a replacement of such a method could look old after a change somewhere else.

The tests of the converter now cover both, and they pass with Julia 1.12, which represents `Type{T}` as 1.13 does.

### What the first night run found

The run of 2026-12-23 (51294605054) was red. In the night before it, Giulia got operations, calls and fields with values of open types, and other
forms. [Section 17](#17-the-language-of-2026-12-23) has the work that follows them. The run showed two faults of the converter:

- **Two methods got one slot.** Giulia writes `f(items::Vector{T}) where {T}` and `f(x::T) where {T}` as two slots. The converter wrote
  `f(Any)` for both in its own table. So Giulia refused the whole text, and the report had no verdict for any definition.
- **An answer with left-out entries looked complete.** Since this night, an answer of Giulia shows a limited number of errors and says how many it left out. The
  converter read no such line, so a definition whose error was left out counted as accepted. Now it asks with `--all`, and an answer that is not complete stops the
  run. The counts of the runs before are right, because their version of Giulia had no such limit.

### What the second night run found

The run of 2026-12-24 (51555623371) was red, with the commit d107662f8 of the editor and Giulia bd4d3e0. The tests of the converter passed. One test of the
cells had two outcomes, `test_cell_make_similar_cell_keeps_the_kind_and_the_value_type`: it passes in Julia, and it stopped in Giulia.

- **The cause.** Giulia selects a method for a value of an open type only when the program runs. So its checker accepts the test, and the run then stops with the text
  "the selection of `MutableCell{#1}(Computation)` for a value of the type `Any` is not in the language yet". The converter took each stop as a fault.
- **The change.** A test that stops with "is not in the language yet" waits now, as a test that can not start does. Each other stop is still a fault. The record of the day keeps the text.
- **The check.** The part `cells`, run as the daily run does it, with Giulia 39fd2f2b: no fault, 1 test passes and 89 wait.
- **The text comes from Giulia.** The complete tests now run three small programs that stop in this way, `test/sample/MissingForms.gl`, and compare the texts. The first form of the rule knew only one of
  the three texts. When Giulia changes a text, this check is red and shows the new one. When Giulia has all three forms, the check asks for another example. The coordinator of Giulia proposed this check.

Giulia no longer accepts 163 methods with the same Julia code. 139 of them have two reasons that the types with parameters brought: 77 need a selection for a value with an open type in the braces, and
62 use a type as a value. The plans of Giulia bring both. In the same run, Giulia accepts 2,001 definitions more.

### What a check before the third night run found

On 2026-12-25 the tests of the converter and `write-day.jl` ran on this machine with Giulia ce60d3e05, which is `main` of Giulia since that night. Both were red:

- **Three checks of the text of a report.** The library of Giulia has the function `get` now. The complete tests convert the sample program with the library of
  the checkout, so one more method of the sample had no missing function, and the report counted 121 methods and not 120. These checks say nothing about Giulia. They
  use the small library of the tests now, so a new function of Giulia changes no number in them.
- **Old rows of the table.** The report of the whole editor had 87 differences. In 86 of them Giulia accepts a definition for which the table has a reason:
  `main` of Giulia has prints and `IO`, `hash`, `iterate`, `isbits`, `in`, questions about fields, `Ref`, a `new` that leaves a field without a value, the type `Type`, and
  tuples with any number of parts. The converter writes these forms now, and the table has them no more.
- **Four calls that Giulia refuses, and that had no row:** `getindex` as a value, `Tuple(items)`, `Bool(number)` and `IOBuffer(text)`.

A gain makes the run red, because the design above asks for a red run when the table and Giulia differ: a row that is old makes the converter leave out definitions that Giulia can take.
That rule did not change. Here the old rows hid 690 methods: with the same Giulia, the table before accepted 7,322.

| With Giulia ce60d3e05 | The last night run (Giulia bd4d3e0) | With the repairs |
|---|---:|---:|
| methods of the editor that Giulia accepts, of 15,813 | 6,882 (43.5 %) | 8,012 (50.7 %) |
| methods that can run | 1,097 to 1,594 | 1,243 to 1,994 |
| methods of the cells that Giulia accepts, of 225 | 111 | 148 |

A tuple with any number of parts has the text `Tuple` in the slot of a method, and `Tuple{}` is the tuple without parts. `SlotName.jl` knows this difference, because the
store of Giulia refuses a program whose file `numbers` has the wrong one.

**The questions about types.** Giulia b9542ddc8 also has `<:` between two types as values, `nameof`, `supertype`, `isabstracttype`, `isconcretetype`, `isstructtype`,
`ismutabletype`, and `in` for a value of an open type. The converter writes them now. `main` of Giulia did not have them on 2026-12-25 at 03:00, so the commit with these
forms lands after they are on `main` of Giulia. Before that, the daily run is red, because Giulia refuses these forms.

| With Giulia b9542ddc8 | Before these forms (Giulia ce60d3e05) | With these forms |
|---|---:|---:|
| methods of the editor that Giulia accepts, of 15,813 | 8,012 (50.7 %) | 8,480 (53.6 %) |
| methods that can run | 1,243 to 1,994 | 1,410 to 2,720 |
| methods of the cells that Giulia accepts, of 225 | 148 | 176 |

**A call that can never run.** Giulia does not check a call in code that can never run. So it accepts `get_file_content` in `FileProject.jl`, although it has no
`getproperty`: `get_edited_field` gives only `nothing` for the value there. The converter asks Giulia which functions are missing, and a call of a missing function
is no difference between the table and Giulia. It asked only for the functions without a row of their own. It asks now also for those that belong to a feature, such as
`getproperty`. A method that the program adds to such a function is still a difference when Giulia accepts it.

**An error that hides another one.** Giulia does not check what follows a call that has an error. So a new form of Giulia can also make it refuse a method that it
accepted before. With b9542ddc8 these are two methods, `_fs_build` and `_tree_build` in `FileSystemToWidget.jl`: their variable `tail` has values of two types. The real
texts of the two methods with small types around them get the same refusal from ce60d3e05. In the editor, ce60d3e05 had an error in the call `ReactiveCell{Any}(x)`, so
it did not check the rest.

### The daily run knows its commit of Giulia

The run took the newest `main` of Giulia for everything. So a land in Giulia could make the run red before the table of the converter followed, and the red run then
showed no fault of this repository. The assistant proposed a fixed commit, and the owner agreed on 2026-12-25:

- [x] A file beside the table, [giulia-commit](../../tool/converter/giulia-commit), has the commit of Giulia that the table fits.
- [x] The run makes the reports and the tests with this commit. A red result there is a fault of this repository.
- [x] The run then makes the same reports with the newest `main` of Giulia, when it is another commit. The page of the run shows this day report below the first one. It
  compares with the fixed commit, so its lists have only what Giulia changed. The step makes no run red, also when it stops with an error.
- [x] The run is red when the fixed commit is not the newest one and is seven days old or more, because nobody reads a list that makes no run red. GitHub then sends the mail of a red run.
- [ ] The first run on GitHub with both versions is green.

The commit that corrects the table also moves the fixed commit. The guide has the steps in "Move the fixed commit".
Only the workflow changed: it calls `write-day.jl` a second time, with the folder of the first run as the run before.
The cost is one more build of Giulia and one more set of reports in each run. A set needed 13 minutes on this machine with 8 GB, and up to 18 minutes with the tests of the cells of section 21.

## 16. The library of Giulia

**The result (2026-12-22):** the converted program calls the functions of the library, and Giulia accepts 111 more methods of the editor. The gain
is small, because most methods that call such a function also wait for something else.
[converter-guide.md](../../documentation/guide/converter-guide.md#the-library-of-giulia) says how it works.

### The design

These points are proposals of the assistant:

- **The converter reads the library from the checkout of Giulia,** in its folder `library`. No table of the converter names a function of the
  library. The library grows with step 5 of plan A, and the daily run takes its new functions without a change here.
- **The program starts with the library.** The store loads the library into a branch, and the program of the converter begins as a copy of this
  branch. So the branch `editor` has the library too, and the things of the library keep their numbers there.
- **A function of the library is one that `Base` exports with the same name.** The library also has helpers, such as `is_continuation`. The
  converter does not call them, because no function of Julia has their names.
- **An equal name gets the name of its module as an ending,** as two equal names of the editor do. Giulia could show such names with a number behind them,
  but then the text of a definition would depend on numbers. Today no definition of the editor has such a name.
- **The editor can add a method to a function of the library.** It does so for `isempty`, with eight methods. The number of such a method follows from the number of
  the function and from the types.
- **A call that the library does not take has a reason of its own.** The library has fewer kinds of values than Julia. The converter
  finds a wrong count of values, such as in `floor(Int, x)`, and a keyword that is not there. The checker of Giulia finds the types. It says the same thing
  when a method of the editor is missing, so the converter asks Julia whether a method of the editor takes these types.
- **A wrong method of the editor for `isempty` blocks no other definition,** because most calls of `isempty` take a method of the library.

### What it found

Both columns are for one commit of the editor and one of Giulia (b650c912), whose library has 29 functions with a name of Julia.

| | Without the library | With the library |
|---|---:|---:|
| methods of the editor that Giulia accepts, of 15,812 | 3,536 (22.4 %) | 3,647 (23.1 %) |
| methods that can run | 786 to 887 | 802 to 907 |
| methods that call a function that Giulia does not have | 6,106 | 5,382 |
| methods of the cells that Giulia accepts, of 225 | 32 | 34 |
| methods of the cells that can run | 6 | 6 |

- **The next functions that help most** are `String` (1,188 methods need it), `string` (745), `in` (482), `get` (436), `collect` (433) and
  `first` (411). The cells need others: `print` (10 of their methods), `eachindex` (9), `peek` (9) and `foreach` (7).
- **Values that the library does not take:** `floor` and `ceil` with two values, such as `floor(Int, x)`, in 23 and 29 methods, `isempty` of a list, and
  `max` and `min` of four values. The numbers for the lists are lower limits: Giulia looks at the types only in a method that has no other reason, and it found
  11 such methods. The sources call `isempty` in about 1,700 lines, for texts and for lists.
- **Three methods are no longer accepted.** Giulia knows more about them now, so it sees that they call themselves without a written result type. An example is
  `get_wrapped_document(x::ReferencedDocument)`.
- **The daily run had a fault:** a method whose default text starts with a space was new and gone in each run. The name of a definition now has
  one space between two words.

## 17. The language of 2026-12-23

**The result:** Giulia accepts 5,143 of the 15,812 methods (32.5 %), and 3,657 (23.1 %) in the run before. The converter follows the language with its
table, and it writes no new form yet. [converter-guide.md](../../documentation/guide/converter-guide.md#follow-the-language) says how to follow
the next change.

| | Giulia da9d7bb, 2026-12-22 | Giulia 7ac756d4, 2026-12-23 |
|---|---:|---:|
| methods of the editor that Giulia accepts, of 15,812 | 3,657 (23.1 %) | 5,143 (32.5 %) |
| methods that can run | 802 to 910 | 1,119 to 1,265 |
| methods of the cells that Giulia accepts, of 225 | 34 | 53 |
| methods of the cells that can run | 6 | 10 |
| tests of the cells that give the result of Julia, of 90 | 1 | 1 |

These features gave the most. A method can have more than one of these reasons before:

| Reason that went away | Methods that Giulia accepts now | It was their only reason |
|---|---:|---:|
| a type above the types of the language, such as `AbstractString` and `Number` | 408 | 276 |
| a field of a value with an open type | 357 | 234 |
| keywords, and an argument with an open type | 206 | 142 |
| an operation of a value with an open type | 151 | 53 |
| a list with a written type, `Type[a, b]` | 146 | 105 |

### The design

These points are proposals of the assistant:

- **A row of the table can say "the converter".** Giulia then has the form, and the converter writes only an example that stands for it. So the definition stays
  refused, and the report shows how much work waits in the converter and not in the language. Eleven rows changed to this.
- **The converter asks Giulia which functions are missing.** It sends one small function with a call for each name. A method without an error is no
  proof, because Giulia does not check the code after an error in a method of an operation.
- **A definition gets the slot that Giulia gives it,** also with type parameters, with a method of `Base.length` or `Base.:(==)`, and with a method of a value.
- **A message of the checker names its plan.** A loop over a value with an open type waits for step 4 of plan C. A text from such a value and `*` of two
  texts wait for step 4 of plan A.

### What it found

- **The converter is now the largest reason.** 6,189 methods need a form that Giulia has and the converter does not write. For 1,631 of them it is the only
  reason, so the share can grow from 32.5 % to 42.8 % at most without a change of Giulia. The largest forms are closures (2,477 methods), tuples (2,452), an assignment to several
  names (1,810), an `if` inside a value (935), a text with values (429) and a named tuple (410).
- **The cells wait for type parameters.** 104 of their 225 methods need them, and 94 need a closure. So the converter work alone brings only six more methods of the
  cells.
- **79 methods have no other reason than one without a plan.** 64 of them use an operation that Giulia does not have for a value with an open type, such as `push!(items, x)` with an
  `items::Any`. The other forms are the call of a value with keywords (25 methods), `eval` (21) and the type of a function (10).
- **13 methods are no longer accepted.** Giulia knows more about them now. Seven use the value of a function that gives none, four call themselves without a
  written result type, and the result of two has values of two types.
- **A fault of Giulia.** An argument without a name and with a default value stopped the server with "the index 0 is outside". The converter does not write this
  form and gives it a reason. The session that works on the server has the small case.

## 18. The forms that Giulia has in another way

> **Status:** done and on `main` since 2026-12-24, but for one new count.

The owner agreed on 2026-12-24 to two pieces of work: first the cause of the noise in the count, and then the forms that Giulia has and the converter
did not write, with closures, tuples and assignments to several names first. The owner also decided that Giulia gets fields without a value, such as
`new{T}()`. So the converter does not rewrite the cell, and such a method counts as not accepted until Giulia has the form.

- [x] The noise: its cause, and the written result types.
- [x] Closures and local functions, tuples and named tuples, an assignment to several names.
- [x] Values that need lines of their own: an `if`, a `let`, a `try`, a block or an assignment inside a value, and a chain of comparisons.
- [x] Texts with values, `end` in an index, an index with many parts, a range with a step, scoped values, `hasmethod`, methods of a value.
- [x] A comparison of random methods with their converted text.
- [x] The tests of the converter, with Julia 1.14 and 1.12: 223 of 223 pass in both (2026-12-24, with Giulia aa2bcbf3).
- [x] The whole report and the report of the cells. Section 19 has the numbers, because its branch contains this work.
- [x] A new count when the types with parameters, such as `Box{Int}`, are on `main` of Giulia. The daily run of 2026-12-24 made it, with Giulia bd4d3e0: 6,882 of 15,813 methods (43.5 %), and 1,097 to 1,594 can run.

### The noise in the count

Two runs with the same sources gave 5,137 and 5,143 methods. The ten methods that differed all had the reason "a method that calls itself, without a
written result type". Giulia needs a written result type at one method of a circle of calls. It named the method where its check entered the circle, and the order of its checks
follows the random numbers of the definitions. So another machine got the message at another method.

The converter now takes this message as a question. It writes the result type and asks again, until no such message stays. So a circle
is accepted or refused as a whole, and the order does not matter.

### The design

These points are proposals of the assistant:

- **A definition can have a second form.** The converter does not know the types of the values, and Giulia does. So the converter writes the plain form
  first. When the message of Giulia asks for another form, the converter writes the definition again. Two messages do this today: a missing result type, and a
  value with an open type that is taken apart. Without this rule, the converter needs a type check of its own, or it writes the long form at each place.
- **The result type comes from Julia.** Julia finds the result type of the method for the written types of its arguments. When Giulia does not have this type, the
  text has `Any`. The type is a fact about the Julia program, so it changes no result.
- **A value with lines keeps the order of Julia.** The lines stand in front of the statement. Each value that Julia computes before them gets a variable first,
  except a value that no later step can change.
- **Two variables of Julia never share one name by accident.** The converter finds the variables with the scopes of Julia: a closure, a `let`, a loop and a `try` have variables
  of their own. Giulia joins two variables with one name in some of these cases, so the second one gets a number, as `x_2`.
- **A sample with results proves the forms.** [SampleForms.jl](../../tool/converter/test/sample/SampleForms.jl) has a function for each form, and its result shows a wrong order or a wrong variable. The tests run in
  Julia and in Giulia, and the daily run compares them. A test of the text alone does not find such a fault.

### The check with random methods

On 2026-12-24 a script made about 24,000 random methods of Julia with assignments, loops, closures, `let`, `try`, tuples, keywords and places on the left side. Each
method writes down the order of its steps. The script compared the result of a method with the result of its converted text, without the optimizer of Julia. This found
faults that the sample did not show, and the sample now has a method for each one:

| Form | The fault before |
|---|---|
| `object().field += value` | The text computed the object two times. |
| `a = object.field = value` | Julia computes the value first, and then it sets the places from right to left. The text computed the object first. |
| `for a in x, b in y` with an assignment to `a` | Julia gives `a` its value again for each `b`. The text kept the new value. |
| Three variables with one name, one inside the other | The third one could take the name of the first one. |
| `(y -> (z = y + 1; z * x))(3)` | A `function` with lines had no parentheses in front of its arguments, and Giulia refuses that. |

The last 7,200 methods ran with all corrections. Each one that the table accepts gives the result of Julia, with two kinds of exceptions that are no fault of the converter: the lowering of Julia 1.14
refuses the text of some methods, and one text has a variable of the method where Julia has a variable of the loop. In Giulia, 1,241 methods of five runs
pass, and none fails. Most of the methods that Giulia refuses read a variable that can have no value, where Julia throws an error at the run.

The script is not in the repository. It stays a tool of this step until the owner decides about it.

## 19. The types with parameters

> **Status:** done and on `main` since 2026-12-24, on the word of the owner. It needs the types with parameters of Giulia and the repair of `giulia save`, which are on `main` of
> Giulia since the same day (39fd2f2b).

- [x] The text of structs, methods, calls and tests with type parameters, and their slots.
- [x] The numbers of the methods in the store, which have type parameters too.
- [x] A sample with results: five functions of tests with 59 checks run in Julia and in Giulia with equal results.
- [x] Each area of the editor through the checker of Giulia, one by one. It loses no error.
- [x] The complete tests of the converter, with Julia 1.14 and 1.12: 264 of 264 checks pass in both (2026-12-24). They ran with the commit 8de747e8 of Giulia, which is cfcf3a96 with the
  repair of `giulia save`. Without this repair, `giulia save` writes files that `giulia load` refuses.
- [x] The whole report and the report of the cells, with the new numbers here.

### The numbers

Giulia cfcf3a96 accepts 6,881 of the 15,802 methods of the editor (43.5 %). `main` of Giulia with the converter before this work accepts 5,143 of 15,812 (32.5 %).

| | `main` of Giulia, 7ac756d4 | Giulia cfcf3a96 with this branch |
|---|---:|---:|
| methods that a person wrote and Giulia accepts | 5,143 (32.5 %) | 6,881 (43.5 %) |
| methods that can run | 1,119 to 1,265 | 1,097 to 1,594 |
| methods that a macro made and Giulia accepts | 3,544 of 15,055 | 7,373 of 15,106 |
| structs that Giulia accepts, of 2,980 | 1,278 | 2,073 |
| methods that need a form that only the converter lacks | 6,189 | 53 |
| methods of the cells that Giulia accepts, of 225 | 53 | 111 |
| methods of the cells that can run | 10 | 17 to 27 |
| tests of the cells that Giulia accepts, of 90 | 2 | 40 |
| tests of the cells that can run | 1 | 1 |

The converter wrote these reports from the commit f9d0c0a96: [editor-report.md](../../tool/converter/editor-report.md) and [cells-report.md](../../tool/converter/cells-report.md).

- **The lower limit of the methods that can run is smaller than before, and the count is now more exact.** The converter did not know of 120 names that have no definition (section 20), so
  the count before was too high.
- **The order of the checks does not change the numbers.** Two runs of `platform/widget` with two seeds of Giulia gave the same verdict for each definition.
- **The largest reason is now the library.** 4,988 methods call a function of the library of Julia that Giulia does not have, and it is the only reason of 1,857 of them.

The forms that stop the most methods are in this table. "Alone" counts the methods that need only this form. "Together" counts the accepted methods when Giulia has this form and each one above it.

| The form | Plan of Giulia | Methods that need it | Alone | Together |
|---|---|---:|---:|---:|
| functions for arrays, and functions that take a function, such as `any` and `filter` | A, part 5.2 | 2,732 | 706 | 7,587 |
| `getfield`, `isdefined`, `fieldnames`, `hasfield` | D, step 3, the branch `names-as-values` | 964 | 421 | 8,075 |
| a dictionary or a set, and their functions | C, step 4 | 1,180 | 334 | 8,527 |
| a list from a rule | A, step 4 | 1,305 | 241 | 9,019 |
| other functions of the library, such as `something` | A, step 5 | 1,363 | 313 | 9,539 |
| `String(value)` for a text or a symbol | A, step 5, which does not name it yet | 1,186 | 267 | 9,969 |
| an argument or a field with the type `Type{T}` | B, step 4 | 589 | 316 | 10,334 |
| `f(items...)` | A, step 3 | 831 | 168 | 10,701 |
| `Pair` as a type | A, step 5 | 677 | 138 | 11,050 |
| a range as a value | A, step 4 | 541 | 44 | 11,379 |

The converter does not write `String(value)` as `string(value)`, because the two give different results for an array of bytes. So the form is a proposal for Giulia.
### The design

These points are proposals of the assistant:

- **Julia computes each type.** The converter gives the code of a type to Julia, with a type variable for each type parameter, and writes the value. So a
  second name, such as `const IntBox = Box{Int}`, needs no rule of its own. Without this, the converter would read the code of a type with rules that repeat those of Julia.
- **Each type has one text.** `Slot{Int,<:Item}` is `Slot{Int}` when the declaration has this limit. Giulia refuses a limit in the braces of a call, and two texts
  of one type would be two slots.
- **A slot has the form of Giulia.** The messages of Giulia name a slot such as `put!(Box{#1}, #1)`. [SlotName.jl](../../tool/converter/source/SlotName.jl) finds it with the rules of `TypeParameter.gl` in the compiler
  of Giulia. The tests have a list of slots that Giulia gave.
- **A method on a second name belongs to the type.** The method `IntBox(size)` has the name `Box{Int}` in the text, because each call has the type there.
- **`new` with fewer values than fields has a reason of its own**, "a `new` that leaves a field without a value". The owner decided that Giulia gets this form.
- **A field that an own `getproperty` reads has another name in Giulia.** About 1,300 types of the editor have such a method, and `clock.time` gives the value in the cell. Giulia
  takes such a method with step 4 of plan D. Until then, `clock.time` would give the cell without a message. With the name `time_field`, the read finds no field, and the method waits for a definition
  that is not there. It counts as accepted and not as one that can run. *Rejected:* a reason against each such method. Its text is right already, and
  the converter does not know the types of all objects.

### What it found

| Fault | What it did |
|---|---|
| A method on a second name kept this name. | No call found the method, and Giulia refused the whole text of the platform. |
| `push!(drawer.items, a, b)` left a line `drawer.items`. | Giulia refused the method. |
| An index on a value of the program whose method is not there counted as a rule of Giulia. | One method of the cells had the wrong reason. |

**A fault of Giulia.** `giulia save` writes a struct with type parameters and an inner method, such as `Box{T}(value) where {T}`, without its `{T}`. `giulia load` then refuses the files. Each cell is
such a struct, so the program of the editor needs the repair. The counts do not depend on it, because they come from the checker. The repair is on `main` of Giulia since 2026-12-24.

**A limit of the count.** Giulia finds the type of `x.width` for an open `x` from the structs with such a field. A field with another name is not among them, so the type can be too narrow. A few
methods then get a refusal that goes away with step 4 of plan D.

**What the documents need.** 691 of the 2,980 structs of the editor wait for the same two forms. The macro of the documents writes `new{typeof(a), typeof(b)}(a, b)`,
and Giulia takes no computed type in braces. It also writes `getfield(document, 1)`, which comes with plan D. The owner decided on 2026-12-24 that Giulia
gets the first form with step 4 of plan B, because only the run knows these types. *Rejected:* another text of the macro.

## 20. What the cells need to run

> **Status:** done on 2026-12-24 and on `main`.

A method that is accepted can still wait for another definition. So this section asks which forms let the tests of the cells run, and not only which forms let Giulia accept more methods.

### The names without a definition

The first answer was wrong. With each form of the list in Giulia, only 5 of the 90 tests of the cells could run. The cause was in the converter: 120 names of the program had no definition, and 4,207
definitions of the editor need one of them. Nothing in the report named them. There were four causes:

| Form | Names | What the converter does now |
|---|---|---|
| `@enum`, at three places, one of them the state of a reactive cell | the type and its values | A struct with the number, and a function for each value. |
| `(::typeof(f))(…) = …`, which the macro of the documents writes, and `typeof(f)` as the type of an argument | the functions such as `get_document_family` | A method of `f`, and a need for `f`. |
| a function with `@doc` in the code of a macro, as `@theme` writes it | 42 functions such as `get_widget_style` | It reads the definition that `@doc` puts into an `if`. |
| `@static if` at the top level | one function | Julia chooses the branch. |

- [x] Each name of the editor has a definition.
- [x] A name without a definition goes into the part of the report with the forms that the converter can not read. So the daily run is red when a new macro makes such a name. This is a proposal of the assistant.
- [x] The enumeration runs in Giulia with the results of Julia, in a small program.
- [x] The numbers of the two reports. They are in section 19.

**A limit.** Giulia prints a value of an enumeration as a struct, and Julia prints its name. The method for the print comes when Giulia takes own `show` methods.

### The forms on the path of a reactive cell

**Seven forms come together.** A read of a reactive cell reaches 78 definitions, and on 2026-12-24 Giulia 39fd2f2b did not accept 28 of them, before the replacement of `_run_computation`. Without any one of these seven forms, only the one test of
today can run, of the 90 tests of the cells:

| The form | Where the cells use it | Plan of Giulia |
|---|---|---|
| a `new` that leaves a field without a value | the struct `ReactiveCell` | D, step 7 |
| `isdefined(cell, :value)`, and with it `getfield` and `fieldnames` | `_recompute!`, `_is_same_plain_value` | D, step 3, the branch `names-as-values` |
| `ismutable(value)` | `_capture_fault_scope`, for each computation | the operations, step 6 |
| functions for arrays: `isempty`, `eachindex`, `in`, `any`, `foreach`, `findfirst`, `empty!`, `resize!`, `sort!` | the lists of the readers and of the dependencies | A, part 5.2 |
| `isbits(value)` | `_is_plain_value` | A, step 5 |
| `IdSet` | `_remove_repeated_dependencies!` | C, step 4 |
| a field that holds a type as a value, `cell_type::Type`; its only value is `typeof(c)` | the struct `ForeignCellWriteException` | B, step 4 |

The scope of `ismutable` can have any type. The tests give structs that are mutable, structs that are not, and symbols. Julia answers `true` for a symbol and for a text.

| The forms that Giulia has | Tests of 90 that can run |
|---|---:|
| those of today | 1 |
| and the seven forms | 40 |
| and a call of a method with type parameters for a value of an open type (B, part 3 of step 4) | 46 |
| and `Ref` | 56 |
| and `peek` | 59 |
| and the print | 62 |
| and a matrix, a list from a rule and other functions for arrays | 69 |
| and `@spawn` | 76 |

The numbers are upper limits. They count with the replacements, and with the forms of the converter for [`convert`](#the-conversion-of-a-value) and [`@atomic`](#the-atomic-fields). Before these two forms and the replacement of
`(scoped::_FaultScopedComputation)()`, 14 tests could run with the eight forms that the cells needed then.

**A correction of the numbers.** This table first said 27 tests with the eight forms and 47 with `convert`. The count had `@spawn`, `Task` and `@atomic` in one group, so it took `@spawn` as given with `@atomic`. Two of the 47 tests use `Threads.@spawn`: "a read on
another task records no reader" and "with no owner nothing is checked". Ten of the 90 tests need `@spawn`, and one of them also needs `Channel{Nothing}`.

**A correction.** The first table of this section said that 74 tests can run with a `new` without a value and other forms. The converter does not know which method `cell[]` selects, so that count did not have the read and
the write of a reactive cell. A test that reads a cell now also needs their methods.

The owner decided on 2026-12-24 that Giulia gets a field without a value.

### The definitions and the tests behind the numbers

**How the count works.** A script takes the verdicts of Giulia 39fd2f2b. It adds a set of forms, and then each definition whose reasons are all in the set counts as accepted. A test can run when each definition that it needs is accepted,
and so on through all that they need. A definition with `x[]` also needs the method that reads a reactive cell, and one with `x[] = value` needs the method that writes one. An own method takes the write of a computation, `x[] = @computation …`. The numbers are upper limits, because the checker gives only
its first error for a definition, and the converter does not follow the call of a closure or of a value.

*A proposal of the assistant:* the report of the converter gets the rule for `x[]` too. Today its column "can run" does not have it.

**The definitions that a read of a reactive cell reaches and that Giulia did not accept.** `_run_computation` has a replacement now, and the
converter has a form for `convert` and `@atomic`, so the definitions with only these reasons are not in the table.

| Definition | Place | What Giulia does not have |
|---|---|---|
| `is_fault_exception` | `FaultDefaults.jl:21` | `OutOfMemoryError` |
| `ReactiveCell` | `ReactiveCell.jl:46` | a `new` without a value |
| `_remove_repeated_dependencies!` | `ReactiveCell.jl:163` | `in`, `sort!`, `IdSet`, `eachindex`, `resize!`, `foreach` |
| `_record_read!` | `ReactiveCell.jl:366` | `isempty(Vector{ReactiveCell})` |
| `_check_dependencies!` | `ReactiveCell.jl:394` | `eachindex` |
| `_recompute!` | `ReactiveCell.jl:435` | `isdefined` |
| `_invalidate_dependents!` | `ReactiveCell.jl:501` | `eachindex` |
| `_mark_readers_maybe_invalid!` | `ReactiveCell.jl:523` | `eachindex` |
| `_invalidate_maybe_invalid_readers!` | `ReactiveCell.jl:543` | `eachindex` |
| `_is_same_plain_value` | `ReactiveCell.jl:589` | `isdefined` |
| `_is_plain_value` | `ReactiveCell.jl:593` | `isbits` |
| `_detach_upstream!` | `ReactiveCell.jl:798` | `empty!` |
| `_sweep_dependents!` | `ReactiveCell.jl:853` | `eachindex`, `resize!` |
| `_remove_dependent!` | `ReactiveCell.jl:873` | `findfirst` |
| `_move_dependency_place!` | `ReactiveCell.jl:896` | `eachindex` |
| `ForeignCellWriteException` | `CellWriterCheck.jl:10` | a field that holds a type as a value |
| `_is_cell_writer` | `CellWriterCheck.jl:145` | `any` |
| `_find_reader_writer_check` | `CellWriterCheck.jl:158` | `eachindex` |
| `_find_distant_writer_check` | `CellWriterCheck.jl:180` | `eachindex` |
| `_record_foreign_write!` | `CellWriterCheck.jl:206` | `any` |
| `_capture_fault_scope` | `CellFaultScope.jl:160` | `ismutable` |
| `_write_cell_struct_field!` | `CellStruct.jl:75` | `getfield`, `nameof` |
| `Base.getproperty` | `UntrackedCellTest.jl:10` | `getfield`, `getproperty` |
| `Base.setproperty!` | `UntrackedCellTest.jl:10` | `setproperty!` |

**The functions for arrays, with the types of their arguments:**

| Function | Types in the cells |
|---|---|
| `eachindex(items)`, only as the range of a `for` | `Vector{WeakRef}`, `Vector{_Dependency}` |
| `isempty(items)` | `Vector{ReactiveCell}`, `Vector{WeakRef}`, `Vector{Task}` |
| `any(f, items)` | a closure and `Vector{Task}` or `Vector{ForeignCellWriteException}` |
| `foreach(f, items)` | a closure and `Vector{_Dependency}` |
| `findfirst(f, items)` | a closure and `Vector{WeakRef}`; the result is an `Int` or `nothing` |
| `empty!(items)` | `Vector{_Dependency}` |
| `resize!(items, count)`, only to a smaller length | `Vector{_Dependency}`, `Vector{WeakRef}` |
| `sort!(items; by, rev = true)` | `Vector{_Dependency}`, with a closure that gives an `Int` |
| `value in items` | an `AbstractCell` and an `IdSet{AbstractCell}` |

The other definitions of the part use six more forms, and a read does not reach them:

- `task in tasks` with a `Vector{Task}`, in `add_cell_writer!`
- `copy(writes)` and `empty!(writes)` with a `Vector{ForeignCellWriteException}`, in `take_foreign_cell_writes!`
- `any(f, dependents)` with a closure and a `Vector{WeakRef}`, in `has_dependent_cells`
- `collect(T, items)` and `collect(items)` with an open type, in `ImmutableList`
- `size(items)` with a `Vector{T}`, in `ImmutableList`

**The 40 tests that can run with the seven forms:**

- **`test_cell`, 14 tests:** a computation that reads a provisional cell is provisional up the chain; a failure that a provisional value caused is provisional also for the reader that catches it; a new computation of
  a failed cell runs at the next read; a new computed cell holds nothing until its first read; a typed cell keeps its value until the first read of a
  new computation; a value that stays the same but becomes final reaches the readers; a write of its own cell inside a run makes the cell final; a write that does not convert leaves a typed
  computed cell as it was; an exception in a check reaches the computation of the reader; get cell value type; has dependent cells; is computed cell; make similar cell keeps the kind and the
  value type; mark computation provisional needs a computation that records its reads.
- **`test_cell_fault_scope`, 18 tests:** a computation given to a cell that exists keeps the scope; a computation made by a running computation takes its scope; a computation made in a scope
  keeps it; a computation made in an untracked run inside a computation takes its scope; a computation made in an untracked run takes the scope that runs; a computation outside every scope
  throws as before; a computation whose scope is gone makes its cells with no scope; a mutable scope that nothing holds goes the fault goes to the reader; a mutable scope that something holds
  stays and takes the fault; a scope set inside a running computation takes its place; a scope that does not take the fault lets it go on; a scope that is not mutable stays; a scope with no
  method takes no fault; an interrupt passes every scope; an untracked cell hands its fault to its scope; find cell fault scope answers the scope of a computation made now; the innermost
  computation that throws hands the fault to its scope; the value comes back when the computation works.
- **`test_cell_writer_check`, 1 test:** the checks of the function itself.
- **`test_untracked_cell`, 7 tests:** a cell that computes inside keeps its own dependencies; a computation runs at each read; a read deep inside the computation records no edge; a reader
  records no edge; an untracked cell inside an untracked cell; run without cell tracking outside a computation; the stack comes back after an error.

### The conversion of a value

**Two definitions of the cells call `convert(T, value)`:** the write of a reactive cell and the constructor of `UntrackedCell`. A run of the four test functions of the cells in Julia shows each call. The type `T` is `Any`, `Int` or `Float64`. For `Any`,
the value stays as it is. For `Int` and `Float64`, the value is a number. The write of `2.5` into an `Int` gives the `InexactError` that a test expects. No test of the cells reaches one of the ten own methods of `convert` that the editor has.

**Giulia has a form for this today.** A place with a type changes a number into its type, also for a value of an open type. These two forms give the result of Julia in ten small tests with Giulia 39fd2f2b. The types were `Int`, `Any`, `String`, `Symbol`,
`Union{Nothing,Int}`, `Vector{Int}` and an own struct, and two tests expect the `InexactError` and the `MethodError`:

- `T[value][1]`, an array with one element
- `Converted{T}(value).value`, a struct with one field, which the converter must add to the program

A call of a function with the result `::T` does not work yet: the selection of a method with type parameters for a value of the type `Any` comes with part 3 of step 4 of plan B. `name::T = value` is no form of Giulia.

**The owner decided on 2026-12-24 that the converter writes `convert(T, value)` as `T[value][1]`.** So the tests of the cells need no change of Giulia for `convert`. It costs one array for each write of a cell, until Giulia has
`convert` as a function. The JSON editor needs the own methods, and the owner decides about them before it.

- **The converter refuses the call when the program has its own `convert` for the type,** as for `convert(Label, text)` in the sample, because a list does not call this method.
- **A limit:** in `convert(T, value)` with a type parameter `T` that has no limit, the converter does not know the type. When the program runs with a type that has its own `convert`, it throws a `MethodError`, and Julia changes the value.
  The write of a reactive cell has this form, so a `ReactiveCell{Spacing}` that gets a number is such a case. No test of the cells has one.
- [x] The form, and a sample with `Int`, `Float64`, `String`, `Any` and `Union{Nothing,Int}`. Julia and Giulia give the same results.
- [x] A fault that this form showed: the converter did not send a struct to Giulia when a constructor inside it asks `value isa T` for its own type parameter. So Giulia refused each method of `UntrackedCell`. `tests_missing_type` now reads the type parameters of each method in the text.

### The atomic fields

**The owner decided on 2026-12-24 that the converter writes `@atomic x` with one argument as `x`,** for the field, the read and the write. The session "Giulia tasks" proposed it. So Giulia needs seven forms for the cells, and not eight.

- **It is right while all tasks of a program run on one thread.** With threads, which are step 5 of plan E, the plain form is a race. So a check of the converter asks Giulia for `@atomic` and for `@spawn`, and fails when Giulia has one of them. Then the converter must write the real form.
- **The place is `mark_library_macros`.** It also changes `@async` and `@lock`, and it sees the field, the read and the write.
- **`@atomic x.count += value()` stays refused.** In Julia, ten tasks whose `value()` waits give 10 with `@atomic` and 1 without it. The editor has no such use: its 25 lines with `@atomic` are 4 fields, plain reads and plain writes.
- **The value of a write differs:** `@atomic x.count = 2` gives `2.0` for a field `Float64`, and `x.count = 2` gives `2`. None of the 4 fields is a number, so this does not reach the editor.

- [x] The form, the check, and a sample with a field, two reads and a write.

### The store of the task

Section 14 has the three possible answers. The owner decided on 2026-12-24 that the converter puts a scoped value in place of the store of the task. The other points are proposals of the assistant:

- **Giulia has no global value that can change,** so a replacement needs a scoped value. This corrects the first text of section 14. Plan E of Giulia also says that the uses of `task_local_storage` in the
  editor become scoped values.
- **Four definitions have a replacement:** `_get_computing_stack`, `run_without_cell_tracking`, `find_cell_fault_scope` and `_bring_up_to_date!`. A scoped value changes only inside a `with`, so the first cell that computes in a task
  opens the scope in `_bring_up_to_date!`. *Rejected:* a replacement of `_recompute!`, which has 55 lines. A person then compares both forms after each change of it. `_bring_up_to_date!` has 5 lines, and `_recompute!` runs only inside the scope.
- **The scoped value is an added constant.** Julia has no definition for it, so the file with the replacements has a second form, `# adds <constant>`. The program must not have a constant with this name.
- **The list must know its task.** A new task of Giulia gets the scoped values of its maker, and in Julia its list is empty. Without this rule, a read in the new task writes down the computation of its maker as the reader.

*Rejected:* `task_local_storage` in the library of Giulia, because it needs plan C and plan E and is against plan E. *Rejected:* another form of the
Julia source, because each computation would then open a scope in Julia too.

- [x] The four replacements and the added constant. Giulia refuses none of them. Two wait for the struct `ReactiveCell`, which needs a `new` that leaves a field without a value.
- [x] A sample with the same form, `use_sections`: a section inside a section, and a new task that has no section. Julia and Giulia give the same result.
- [x] A replacement for `_run_computation`. Julia runs a computation again in the newest world, and each call in Giulia takes the newest method. The owner decided this for such places on 2026-12-22.
- [x] The complete tests of the converter with Julia 1.14 and 1.12: 275 of 275 checks pass in both, with Giulia 39fd2f2b.
- [x] The whole report with these replacements (Giulia 39fd2f2b): 6,892 of 15,813 methods are accepted (43.6 %), and 1,098 to 1,595 can run. Giulia refuses no replacement. It showed one difference: `record_paint_fault!` in
  `FaultBarriers.jl:78` calls `catch_backtrace()` outside of a `catch` block. Julia allows this, because its caller is in a `catch`. The table has this reason now.
- [x] The whole report with the forms for `convert` and `@atomic` and the replacement of the call of a computation (Giulia 39fd2f2b): 6,898 of 15,813 methods are accepted (43.6 %), 1,100 to 1,591 can run, and there is no difference.
  Giulia refuses no replacement. The count of the accepted structs went from 2,075 to 1,666. The converter makes 411 structs with the call `UntrackedCell{T}(value)` for a value of an open type, and most of them are projections. Before, Giulia did
  not have `UntrackedCell`, so it could not check this call, and the report counted the structs as accepted. Now Giulia says that the call needs part 3 of step 4 of plan B. So this part is worth about 400 structs.
- [ ] Another form for `record_paint_fault!`. A proposal of the assistant: the renderer gives it the list of the calls as an argument, as `_keep_held_fault!` gets it.
- [ ] The tests of the cells with these replacements in Giulia. They can run when Giulia has the seven forms above.
- [x] The call of a computation that has a fault scope, `(scoped::_FaultScopedComputation)()` in `CellFaultScope.jl`. The owner decided on 2026-12-24 that the converter can replace a method without a name, and that this method gets a replacement.
  It asks for the worlds of Julia, which Giulia does not have. Each call in Giulia takes the newest method, so a `MethodError` is always a fault there, and the replacement leaves this question out. The name of such a method has the value in the place of
  the name, as in `CellModule.(scoped::_FaultScopedComputation)()`. The text of the replacement must have the same types of its arguments.

Giulia now knows the type of the list. So it refuses two methods that it accepted before, `_record_read!` and `is_computation_running`: they call `isempty` for an array, which comes with part 5.2 of plan A.

**A cost.** `_get_computing_stack` makes a new empty list for each read outside of a computation. In Julia, a task makes it one time. [Section 22](#the-cost-of-a-read) has the measure: 3.5 ns for each such read, and the read is as fast as in Julia.

### The tasks

The table of the converter was old here. `main` of Giulia has `Task`, `@async` and `errormonitor` in the language, and locks, conditions, events and timers in its library. The converter now writes them:

- `@async value` becomes `schedule(Task(function () … end))`, which has the same meaning in Julia.
- `@lock owned value` becomes the `try` with `finally` that Julia makes of it.
- A type of Julia that the library of Giulia has, such as `ReentrantLock`, keeps its name. `Threads.Condition` is `LockedCondition` there.

`@spawn`, `@atomic` and `Threads.Atomic` wait for step 5 of plan E, and `Channel{T}` for the type of its values.

## 21. The tests of the cells run in Giulia

> **Status (2026-12-25):** on `main` since 2026-12-25. The first land (0608ff196) had 84 of the 90 tests. The second one has [the four tests about Julia itself](#the-four-tests-about-julia-itself): 86 of 88 tests pass, 2 wait, and none fails. With `isbitstype` of Giulia, 87 of 88 tests pass (444 of 453 checks), one waits, and none fails. The first counts use Giulia c92e9c597 of the branch `identity-set-library`, and the last ones 6cbf4710d, the end of step 3 of the type parameters, with this branch merged in. Both are on `main` of Giulia since 2026-12-25.

**The goal.** Each of the 90 tests of the cells runs in Giulia and gives the result of Julia, or this section says which part of the language it waits for.

### The counts

Each run gives all 90 tests to stock Julia and to Giulia. All 90 pass in stock Julia, and no test of any run failed in Giulia.

| The change of the converter | Tests of 90 that pass in Giulia |
|---|---:|
| the table of the day before | 1 |
| the forms of Giulia c92e9c597: `IdSet`, questions about fields and types, own prints, `eachindex`, `new` with fewer values | 6 |
| a call for its effect behind two conditions, as in `a && b && push!(items, item)` | 58 |
| lists from a rule, support functions for lists, `T[items; item]` | 67 |
| the order of the lists in a test set, `@assert`, constants with a number | 72 |
| the type of a read, a list of variables that a closure can change, `vcat`, and one more question before a definition goes away | 74 |
| the same, with the rule for one thread | **84** |

The split of the 84 tests:

- 74 tests pass with no rule for one thread.
- 10 more pass with this rule: `test_cell()`, "a read on another task records no reader", and the 8 tests of `test_cell_writer_check` that start a task with `Threads.@spawn`.
- No test passes without one of its checks. The 84 tests have 434 checks in Julia, and the text for Giulia has the same 434.

Two controls say that the counts are true. A wrong expected value in one check of `test_cell()` makes Giulia report exactly this check. `@inferred` for a cell of the type `Any` is refused, and Julia throws there.

### The design

- [x] **A list from a rule is a loop.** The loop fills a list with a written type, and the inference of Julia gives this type ([ElementType.jl](../../tool/converter/source/ElementType.jl)). When only the run knows the type, the list gets the type of its first value. A value of another type is then an error, and never another result.
- [x] **Support functions.** The library of Giulia does not have `sum`, `count`, `all`, `only` and `collect` for lists yet. The converter has them in its folder [support](../../tool/converter/support/), with the helpers that its own text calls. Each one goes away when the library has a function with its name. A test compares each function with that of Julia. This is a proposal of the assistant.
- [x] **`OutOfMemoryError` and `AssertionError`** are structs of the converted program. Giulia never throws the first one itself. A program can name both and throw both. This is a proposal of the assistant.
- [x] **`@inferred f(x)` is `[f(x)][1]`.** The checker of Giulia refuses a list with one value of an open type. So Giulia answers the question of the macro before the run. This is a proposal of the assistant.
- [x] **A read of a cell has the type of the cell.** `Base.getindex(c::ReactiveCell)` becomes `getindex(c::ReactiveCell{T})::T where {T}`. The two are the same method in Julia, which compiles a method for each type of its arguments. Giulia compiles the first form one time for all cells, and its result has the type `Any`. The converter asks the inference of Julia with a type that no program knows. It writes the type parameters only when the type of the result depends on them. The `::T` is necessary for a cell that holds a closure of the caller: Giulia knows the closure only after the check of the caller, and this check waits for the result type. This is a proposal of the assistant.
- [x] **A variable that a closure sets first** gets the line `x = nothing` before the closure. A read before the first value is an error in Julia and gives `nothing` in Giulia.
- [x] **A list of variables that a closure can change**, as `[a, b]`, gets the type of its first value when the program runs, as a list from a rule. The converter writes this form only when Giulia asks for it.
- [x] **`Channel{Any}(1)` and `Channel{Nothing}(1)` are `Channel(1)`.** The channel of Giulia takes each value. The converter refuses each other type, because `put!` of Julia converts the value to it.
- [x] **The converter asks again before a definition goes away.** An error of a method can give its callers a false error. So a refused definition that needs a changed one, also through definitions without an error, waits for the next answer. All others go away at once. With a wait only through refused definitions, `test_cell()` was lost.
- [x] **A circle gets its result types in one round.** When several methods of one function call this function, Giulia names one of them in each answer. The converter writes the result type into all of them after the first answer. The first form of the loop waited with every definition and wrote one type in each round. The cells did not show it, but the report of the whole editor did not end. A run of the kernel and the platform needs 8 minutes with the new loop, and needed 17 with the first one. The number of accepted definitions there is almost the same: 5,706 with the new loop, and 5,704 with the first one.
- [x] **A method of a type that Giulia does not accept** stays out of the store when it has an error. No value can have this type, but a call that selects its method when the program runs would stop at the error.

### Decisions of the owner of 2026-12-25

1. **`Threads.@spawn` as `@async`: the rule stays.** Giulia has tasks, and all tasks of a program run on one thread. The owner decided on 2026-12-17 that background tasks run as in Julia, with threads, and step 5 of plan E gives Giulia the threads. Until then, one switch of the converter (`has_one_thread` in the rules of the program) writes `@async` in place of `Threads.@spawn`. It is on for the editor. With it, 10 more tests of the cells pass:
   - `test_cell()`
   - "a read on another task records no reader"
   - "with no owner nothing is checked"
   - "the owner writes and another task is recorded once"
   - "a task that is older than the owner is recorded"
   - "a computation on another task is recorded"
   - "a print reads the cell through a computed cell of the document"
   - "a scope inside the print leads to the check"
   - "each editor records the writes of its own cells"
   - "a removed owner is checked no more"

   In stock Julia with one thread, the tests of the cells give the same results with both macros. When Giulia has threads, the switch goes off. The daily report has only the counts with the rule. The table in the facts below has both.
2. **The four tests about Julia itself stay tests of Julia only.** They get no form in Giulia. So 86 of the 90 tests are the goal in Giulia, and 84 pass. On the same day the owner asked whether a test must rather change or go, and approved another answer for three of the four: [the next part](#the-four-tests-about-julia-itself) has it.

   | Test | What it needs |
   |---|---|
   | "a MethodError in a chain of ten computed cells" | `@eval` in a test, and a call in an older world of Julia. Each call of Giulia takes the newest method, so no older world exists there. |
   | "a MethodError of an older world goes to no scope and the retry runs" | the same |
   | "the reactive cell has its docstring" | `Base.Docs.hasdoc`, a question about the documentation |
   | `test_cell_example()` | `Core.eval` for the lines of a text. `giulia evaluate` on an instance can take its place later. |

### The four tests about Julia itself

The owner approved these four changes on 2026-12-25. After them, 88 tests run in both languages, and one function has the checks that only Julia can run. A run with Giulia 5b1215c34, which has the code of its `main` 316024ac5:

| | Before | After |
|---|---:|---:|
| tests for both languages | 90 | 88 |
| tests that give the result of Julia | 84 | **86** |
| checks in the tests for both languages | 459 | 453 |
| checks in the tests that give the result of Julia | 434 | 438 |

The 6 checks that left are the one of the docstring and the 5 that `test_cell_world_age()` has now.

- [x] **`isbitstype`.** Giulia 5d3e31b6d has this function, and the table of the converter names it. The test of `ImmutableCell` then gives the result of Julia: 87 of 88 tests and 444 of 453 checks. The test "a struct of untracked cells" waits for the own `getproperty` of Giulia.

- [x] **`test_cell_example()` runs in Giulia.** It prints a session: a constant list of lines that a function runs with `eval`. The converter knows the lines, so it writes them as the code of the method ([SessionCode.jl](../../tool/converter/source/SessionCode.jl)). The rules name the function that runs a session, and a replacement of this function prints one line with its value. The struct of a line and the method that a line gives a function of the kernel are definitions of the program. The guide has the form in "Write a session as code". Four more examples of the kernel are such sessions, and no part of the rules has them yet: `CellStructExample`, `ClockExample`, `FaultExample` and `PerformanceExample`.
- [x] **"the reactive cell has its docstring" is gone.** A comment between the docstring and the type once left the type without its documentation, and the test came with the repair of 2026-10-12. The guard of PAR-TOP-LEVEL-DECLARES finds the same fault since 2026-12-10, for each definition of all packages, and it runs in the suite of the kernel. For the file before the repair it says "a docstring that documents nothing". It does not find a docstring that somebody deletes on purpose.
- [x] **"a MethodError in a chain of ten computed cells" has two halves.** The first one says that no computation runs two times when all methods are there. It runs in both languages, with a real call without a method in place of a `MethodError` that the test makes by hand. The second one needs a read in an older world of Julia.
- [x] **`test_cell_world_age()` is a test of Julia only.** It has this second half, and "a MethodError of an older world goes to no scope, and the retry runs". Giulia calls the newest method each time, so it has no older world. The rules name the function in `julia_tests`, and the report of the part names it. The test and the code that it checks can go when Giulia becomes the source.

Facts from this work:

- **A call that never gives a value.** Giulia refuses `return MutableCell(Computation(...))`, because the method for a computation always throws. The converter asks the inference of Julia, and only when an answer of Giulia has this message. Then it writes the call as a statement.
- **An index in a `try`.** Giulia refuses `title[] = "other"` for an `ImmutableCell` before the run. In a `try`, the converter writes `open_value(title)[] = "other"` when Giulia refuses the first form, as it does for `@test_throws`. So the run throws the `MethodError`.
- **`MethodError(identity, ())`** has no form in Giulia, because a program can not make this exception with values. In the sources, the tests and the examples it occurs one time, in `test_cell_world_age()`.
- **`stdout`** is a value that Giulia does not have. A session with the default value `io = stdout` becomes two methods, as in Julia, and Giulia refuses only the one without the argument.

The two other tests wait for a part of the language, and they need no decision in this plan:

- "ImmutableCell" needs `isbitstype(T)`. Giulia has only `isbits(value)`. Its other questions about types show where this one belongs.
- "a struct of untracked cells" needs an own `getproperty` and `setproperty!`, and a type without its parameters as a value. Both are in step 4 of plan B of Giulia.

### Facts for the next parts of the editor

- **The faults 76 and 77 of Giulia** came from these tests. The commit 520b027bd of Giulia repairs both: the tests give the same counts there, also without the rule of the converter that avoided fault 77.
- **Fault 82 of Giulia stays.** A method with a type parameter that gets a closure of its caller, or a struct with such a closure, needs a written result type. The converter writes the type when the inference gives the type parameter itself. Another method can still stop there.
- **The land order.** The branch `converter-for-new-library` lands first. [Section 15](#15-the-daily-run-of-part-3) has its three commits: the forms that `main` of Giulia has, the questions about types, and the call that can never run. This branch contains them. It also needs `IdSet`, so it lands after `identity-set-library` is on `main` of Giulia, or the daily run is red.
- **The end of step 3 of Giulia,** b9542ddc8 with `IdSet` merged in, gives the same counts: 84 tests with the rule for one thread, and 74 without it. The commit 6cbf4710d, which
  has the repairs of the faults 76 and 77, gives the same 84 tests with this rule.
- **The whole editor with this branch** (Giulia 6cbf4710d with `IdSet`, two complete reports of the day, nothing needs a person in either):

  | | The branch `converter-for-new-library` with b9542ddc8 | This branch | This branch with the rule for one thread |
  |---|---:|---:|---:|
  | methods of the editor that Giulia accepts | 8,480 of 15,813 (53.6 %) | 8,907 (56.3 %) | 8,912 (56.4 %) |
  | tests of the cells that give the result of Julia | 6 of 90 | 74 | 84 |
  | checks in these tests | 19 | 311 | 434 |

  Outside of the tests, the rule for one thread opens 7 methods of the editor, all with `Threads.@spawn`: 2 of the tasks, and 1 each of the clipboard, the reflection, the assistant, the
  adapter of the language server and the adapter of MCP.
- **29 methods are accepted no more** with this branch, with the same Julia code. An error in a method that they call hid their own error before. Most of them use an operation on a value
  with an open type.
- **A variable with two exact types.** Giulia refuses a variable that is first an `EmptyReference` and then a `ConcreteReference`. With b9542ddc8, 15 methods of the editor wait for
  this alone. An idea that is not built: the converter writes the type of the variable, as in `tail::Reference = …`, when the inference of Julia gives types with a common abstract
  type.
- **The size of the whole editor.** One request with the whole editor has 131,754 lines. On this machine it needs about 180 s, and the two processes of the server need 3.5 to
  4.5 GB for it. The Julia process with all packages needs 3 GB. So one daily report with this branch needs a job with 12 GB here. The machine of GitHub has 16 GB. This goes together with
  the work on the first load in Giulia: a measure there in the same night found that the list of the faults takes 64 % of the time of a first load, and a trial made it 15 % shorter.
- **An idea that is not built:** the report sends only what changed after its first request, as an agent does with `set`. A report makes about ten requests with the whole text now.
- **The load of the library** into an empty store of c92e9c597 needs 75 s, and a round of the cells needs 50 s on a copy of a store that has the library.

## 22. The random graphs of cells

> **Status (2026-12-25):** on `main` since 2026-12-25 (69196b514), measured with Giulia a18ba6662 and 5d3e31b6d.

**The goal.** For 10,000 random graphs of cells with random steps, each value and the count of the computations of each cell are equal in Julia and in Giulia. This is the last part of step 3.

**The result.** All 10,000 graphs give the same text in both languages. No fault of Giulia came out of them. A new run needs 15 seconds, with a store that has the part `cells`.

- [x] **The graphs.** [CellGraphTest.jl](../../test/kernel/cell/CellGraphTest.jl) makes a graph from a seed and runs it. The converter takes the file to Giulia as each other test.
- [x] **The comparison.** [compare-cell-graphs.jl](../../tool/converter/compare-cell-graphs.jl) runs the seeds in both languages, and makes the smallest graph for a difference. [The guide](../../documentation/guide/converter-guide.md#compare-the-cells-on-random-graphs) says how to run it.
- [x] **The control.** The tool breaks one rule of the cells in Giulia and compares again. It must find each broken rule.
- [x] **The cost of `_get_computing_stack`.**

**The checks before the land:**

- [x] A full conversion of the part `cells` with the rules of this branch into a new store, and the comparison on it: 10,000 graphs, 0 with a difference, and the control finds all four broken rules. It ran two times: with Giulia a18ba6662, and after the merge of `main` with Giulia 5d3e31b6d, the fixed commit of the converter. With the second one, 89 of the 90 tests of the part are accepted and pass, with the two new ones.
- [x] The kernel suite: 94 parts done, 5,744 pass, 0 fail, 0 error, 5 broken. `test_cell_graph` is its only new part.
- [x] The word of the owner for the land, on 2026-12-25.

### The design

- **A graph** has 3 to 12 cells, and 1 of 25 graphs has 36 to 43, because a cell with more than 32 dependencies finds its repeated reads in another way. A cell has one of seven kinds: `ReactiveCell` with `Any`, `Int`, `Float64` or `String`, `UntrackedCell`,
  `MutableCell` and `ImmutableCell`. It holds a value or one of twelve computations: a choice between two cells, a repeated read, an exception, a catch, `peek`, a read without a record, a provisional value, a cell that the computation makes, and others.
- **The 8 to 32 steps** are writes, writes of the value that the cell has, reads, invalidations, new computations, new cells, and a run that computes the provisional values again. 1 of 40 graphs collects the old cells.
- **The text of a run** has a line for each step: its answer, which cells are valid, and the count of the computations of each cell since the start. So the first line with a difference names the step.
- **The random numbers** come from a function of the test file, because the generators of the two languages differ.
- **One language alone** also has a question: a graph in which no computation asks about the past must give the values that a new graph with the same definitions gives. `test_cell_graph()` asks this for 300 graphs in each run of the kernel suite. All 10,000 graphs of this kind passed in Julia one time.

### The control

The tool compares 300 graphs for each broken rule:

| The broken rule | Graphs that differ |
|---|---:|
| a new value of a computation does not reach the readers that wait for a check | 36 |
| a write of the same plain value reaches the readers | 49 |
| a write marks only the direct readers | 72 |
| only an integer is a plain value | 40 |

### The cost of a read

The time and the instructions for one read of a `ReactiveCell{Int}`, as the difference between a run with 41 million reads and one with 1 million:

| The read | Giulia | Giulia without the new list | Julia |
|---|---:|---:|---:|
| `peek(cell)` | 1.7 ns, 41 instructions | 1.7 ns, 41 | 1.0 ns, 27 |
| `cell[]` outside of a computation | 7.8 ns, 126 | 4.3 ns, 88 | 7.2 ns, 207 |
| `cell[]` in a computation with 10 reads, with its part of the computation | 97 ns, 2,359 | 95 ns, 2,344 | 64 ns, 1,774 |

The new list costs 3.5 ns for each read outside of a computation. Such a read is about as fast as in Julia, so the replacement stays as it is. The faster form is a replacement of `_record_read!` that asks the scoped value itself.

### What the graphs found

- **A fault of the cells in Julia.** After a cycle of cells, a write of a cell that the cycle read gives a `StackOverflowError`. Each cell of the cycle is failed and is a reader of the next one, and `_mark_readers_maybe_invalid!` walks through a failed reader and changes no state.
  So the walk has no end. [cell.md](../../documentation/package/kernel/cell.md#a-cycle) says that the editor goes on after a cycle. This branch does not repair it: a graph with a cycle does only reads after it. When the repair is on `main`, the field `has_cycle` of the test file goes away.
- **Three forms that the test file avoids.** The converted program can not take `length` of a `String`, `item in (a, b, c)` with a tuple, and `>>`. The file uses `ncodeunits`, written comparisons and `>>>`.
- **The memory of a conversion.** Julia with all packages of the editor and the two servers need 4 to 5 GB for the part `cells`. With `--heap-size-hint=1500M`, 4 GB and one core were enough. The conversion then took 11 minutes, and more than 2 of them compiled the packages.

## 23. The methods of a key press run in Giulia

> **Status (2026-12-26):** the whole key press runs in Giulia and gives the same picture as in Julia. The owner approved this first part of step 4 on
> 2026-12-25, and its land for the night of 2026-12-26. The other parts of step 4 are open.

**The goal.** Each method of the thin chain that Giulia can run gives the same result as in Julia for the values of a real key press, or this section says what it waits for.

### The tests

- [x] **A record of the key press.** A script puts a recorder around each method of the list that can run, and Julia runs the key press of [EditorThinChain.jl](../../tool/converter/rule/EditorThinChain.jl). The record has the arguments and the result of each call. Up to three different calls of a method become checks.
- [x] **The checks are plain source.** [EditorThinChainTest.jl](../../tool/converter/rule/EditorThinChainTest.jl) has a test set for each method, with the text of the values. `test_recorded_calls` has the recorded calls. `test_small_calls` has the methods whose recorded values hold a closure, a table or a large document, with small values that a person chose.
- [x] **The part `thin chain` of the rules** gives these tests to both languages. So the daily run has them too.

These points are proposals of the assistant:

- The script that records the calls stays out of the repository. The checks are source, and a person changes them as each other test.
- The tests are in the folder of the rules and in no test package. Only the converter needs them, because the suites of the editor test the same methods in Julia with more values.

### The result

The 127 test sets have 254 checks. All of them pass in Julia.

| Giulia | Same result | Wait | Stop | Another result |
|---|---:|---:|---:|---:|
| 5d3e31b6d, the second shared entry of repairs (2026-12-25) | 57 (120 checks) | 70 | 0 | 0 |
| the branch `own-property`, 89293d82c, with a trial copy of the converter | 62 (129 checks) | 63 | 2 | 0 |
| the branch `open-property`, a23272528, with the same trial copy | 64 (131 checks) | 63 | 0 | 0 |
| `main`, 8801078c9, with the forms of this section and four more tests of the whole key press (2026-12-26) | 131 (263 checks) | 0 | 0 | 0 |

A test waits when Giulia does not have a method that the test calls. **No test gives another result than Julia.** The four more tests
call [EditorKeyPress.jl](../../tool/converter/rule/EditorKeyPress.jl) and the program of the comparison with Julia. The daily run has the two of the key press in its part `key press`, and not the two of the comparison.

- [x] **The helper of the tests has exact types.** `has_same_parts` compares two values with all their parts. Its first form had an index and `==` on values with an open type. Giulia then needs each own `getindex` and `==` of the program, so 34 more tests waited. Now a method for a `Vector` and one for a `Tuple` compare the items.
- [x] **A test that used a refused method waits.** Giulia refuses `get_document_cell_type(::Type{T})`, because it asks for `Base.typename`. The call then took the general method, which calls itself without end, and the test ran out of time. The converter now says that such a test waits, and names the function.

### The whole key press runs in Giulia

The program opens the JSON example, draws it, types one letter and draws again. **All 131 tests pass in Giulia with all their 263 checks** (Giulia
8801078c9, the converter of c09ba4d77). The last picture has the same 1,636 values as in Julia, and "Alice" becomes "Alxice".

**Not each method of the program has its own text.** The program has 4,852 methods. Giulia does not take 182 of them yet, and they stop with
their name when something calls them. Three facts say that the key press needs none of them:

- The official Julia 1.12.7 runs the converted text with the counts of its coverage. 852 of the 4,852 methods run in the key press and in its tests.
- None of the 182 methods is one of these 852.
- The text with the bodies that stop passes all 131 tests in Julia too. A call of such a body would stop a test.

So another key, such as an arrow or a paste, can still reach a method that stops. The run then ends with the name of the method. It never gives a wrong result.

**How the text is made.** The converter asks Giulia with the whole text, and each answer gives some definitions another form, up to 40 rounds. A script
starts with the forms that an earlier run found, so one run needs 14 minutes on two cores. A form stays when no later answer needs it. So 168 of the
463 result types in the text are not needed. This is an open point: the converter must try to take such a form away again.

**A result type can change with an edit of another method.** When Giulia asks for a result type, the converter writes the type that the inference of Julia
gives. So a mistake in one method can change the written type of a method that calls it. The comparison with Julia found one such case, `make_number_range_operation`. A person
who edits the program in Giulia does not have this effect, because the types are text there. This is an open point for an edit that starts in Julia.

**The text of the comparison.** The session of the comparison uses the text of the converter of ae26b40e9 and Giulia 8801078c9: 55,802 lines, 0 errors, 131 of 131 tests in Giulia and
in Julia 1.12.7. The hash (sha256) of its `program.gl` starts with 78b9b346977f, and the one of `only-giulia.gl`, the support functions that Julia does not need, with cf5dabd09668.
After 1,000 keys, the document and the picture are equal to those of Julia, byte for byte.

### The methods that only stop

The converter counts 190 methods. Eight of them belong to a struct that Giulia does not take either, so the text has 182. The table has the cause
that Giulia names first. The last column says what must come: **library** is a function that a support function or the library of Giulia can have,
**language** is a missing form of Giulia, and **converter** is a form that the converter can write.

| The cause | Methods | An example | What must come |
|---|---:|---|---|
| a function of the library of Julia | 55 | `strip` in `complete_insertion` | library |
| no error of its own: it needs another method without a text | 39 | `_resolve_click` | the other method |
| a type that only the run knows, or a type without its braces | 18 | `with_object_field`, `_conditional_print` | language: step 4.5 of the plan of the types |
| a question about methods or modules | 17 | `get_world_counter` in `compute_concrete_subtypes` | language, or a list of the types that the converter writes |
| an array with two dimensions | 10 | `CellMatrix`, `CellTable` | language |
| a tuple or a list with parts of open types | 10 | `_find_documents_above` gives a `Tuple{Document,Vector{ReferenceStep}}` to a list of `Tuple{Any,Vector{Any}}` | converter: a list with a wider type |
| code as a value | 9 | `Expr` in the reader of a reference | language |
| a list from a rule, and other forms of Julia | 9 | a rule with two loops in `describe_roster` | converter |
| a value with an open type | 7 | `tryparse` in `splice_number` | converter: a test with `isa` first |
| a regular expression | 7 | `Regex` in `parse_filter_text` | library |
| a task, a file or a process | 5 | `FolderMonitor` in `_start_folder_watch!` | library |
| a method that calls itself without a result type | 2 | `_collect_references!` | converter |
| others | 2 | `Serialization.deserialize`, a range of `Float64` | library |

Twelve of the 190 methods need `strip`, six need `replace`, three need `codeunits`, and three need `uppercasefirst`. No other function of the
library is missing in more than two of them.

**What a user of a JSON editor can reach.** The converted text also runs in the official Julia 1.12.7, and there a method that only stops ends with the
same error. A script sent 531 events to the open JSON example: 177 keys, keys with modifiers and clicks, each with the caret in a string, in a number
and in a Boolean value. 43 events make an operation, 35 make none, and **453 end in one of six methods**:

| The method | Events | What the user does |
|---|---:|---|
| `_read_geometry_key` | 404 | an arrow up or down, Home, End, Page Up, Page Down, and each key that no other rule takes, such as F5 or Ctrl+C |
| `_resolve_click` | 33 | clicks with the mouse |
| `_hl_piece_blank` | 8 | selects with Shift and an arrow, or with Ctrl+A |
| `splice_number` | 4 | types a digit, a minus or a point into a number, or removes a digit |
| `_convert_slot_value` | 2 | types a comma in a number or in a Boolean value |
| `map_reference_forward` of an insertion | 2 | types `[` over a number or over a Boolean value |

Another method can stand behind each of the six. The events do not cover a new value in an empty place, the search, a tooltip, a context menu, copy and
paste, and a function that only the library of Giulia lacks. The other methods of the list belong to the settings, the themes, the filters of a table,
the images, and the read and write of files.

**The same script on 2026-12-26: no event stops.** 122 events make an operation and 409 make none, with Giulia 655f5f9b4 and 6,887 definitions. The forms of the key press and of the window gave the six
methods a text: on `main` fcc77d4bf, 519 events worked and 12 stopped, all with Page Up or Page Down (`_read_page_key`). Three of the 409 are a pressed mouse button without a release. This program makes no
such event itself, so it does not have the methods for it.

A person uses the window and not this program. The window has the comparison of 4,052 keys and clicks, and each one gives the document, the caret and the picture of the real editor
([each-key-and-click-works-in-the-json-window.md](../done/each-key-and-click-works-in-the-json-window.md)).

**A function that only Giulia lacked.** The program of the comparison also removes characters. There the first backspace stopped, because Giulia has
no `collect` for the list of cells. The tests press only one letter, so they did not find it. Now a support function has `collect` for each value that a
`for` takes, and `hash`, `vcat` and `filter` of a list of cells have their own text again. With it, 1,000 keys give the document and the picture of Julia (measured by the
session of the comparison with Giulia cac7b0f92). Its result type `::Vector` is necessary: without it, each loop over the result has an open type, and a key press needs 8 % more instructions
(Giulia 1633555c4).

### The rounds of the converter

- [x] **A round sends only the next form of the program.** Before, each round made a new branch and sent the whole text again. Now `set --whole` gives Giulia the next form of the whole branch, and Giulia checks what
  changed. The rounds of the key press needed 118 s in place of 430 s, and the whole run 7.5 minutes in place of 14 (2 cores). The text that comes out is equal, byte for byte.
- [ ] **The whole editor does not fit into one check of Giulia.** A process of the server of Giulia has a limit of 4 GB (`MEMORY_LIMIT` in `runtime/Runtime.h`). The first `set` of the whole editor reaches it, also
  alone in a new store: 4,083 MB after 287 s with Giulia 1633555c4. The cause is the size of the program. The converter now has a text for 36,022 of the 38,079 definitions, in 20.6 MB, and the last complete
  report had 11,943 definitions in its store. The key press has 5,527 definitions, and its largest process has 0.9 GB. On 2026-12-26 the owner
  decided that the daily run reports only the JSON editor for now. The whole editor comes back when Giulia can check it: delete `whole_program_limit` in [EditorRules.jl](../../tool/converter/rule/EditorRules.jl).
- **A growth in one long run (fault 179 of Giulia).** The largest process of the server grew from 1,422 MB in the second full round to 2,411 MB in the 16th one, about 65 MB in each round: the text of the key press with
  5,500 definitions, the branch deleted and made again in each round, 2 cores. Four shorter runs of the same kind with 5 rounds show no growth: 1,621, 1,521, 1,533 and 1,623 MB. So the fact is weak, and the cause is not known.

### The fields by their places

- [x] **`getfield(value, 1)` needs no name.** The support function `get_field_at` made a tuple with the names of all fields, took one name and searched the field again. One draw calls it 7,800 times. Now it gives
  `getfield(value, place)`, and `is_field_defined_at` gives `isdefined(value, place)`. The session "Giulia type parameters" found it, and measured 8.5 to 8.9 ms for a draw in place of 11.5 to 12.4 ms (one core, beside other work).
- [x] **The converter writes `getfield(value, 1)` itself**, when the number stands in the text. Giulia finds the field at the compile when it knows the struct, and at the run for an open value. The owner approved the work on a branch
  on 2026-12-26 (`getfield-by-number`), and the land on the same day. The text of the 131 tests has 4 calls of `get_field_at` in place of 2,119. All 131 tests and 263 checks pass in both languages, as before.
- The two support functions stay for one case: a closure over a range gets the place as an argument, so no number stands in the text.
- The numbers below are from three jobs with 8 cores, beside other work (load 8 to 10), with Giulia 1633555c4. The converter is 47b7910d4 before and 9c939000d after. Each job ran both sides one time. The first job had 12 GB and ran "before"
  first. The two others ran "after" first, one with 12 GB and one with 6 GB. The cells with 12 GB have the values of both jobs.

| | 12 GB, before | 12 GB, after | 6 GB, before | 6 GB, after |
| --- | --- | --- | --- | --- |
| the program from nothing with all 131 tests, time | 27.1 s, 25.4 s | 26.3 s, 24.2 s | 33.3 s | 32.1 s |
| the same, instructions | 591.2 G, 593.3 G | 551.1 G, 549.7 G | 618.9 G | 578.6 G |
| the same, largest memory of the server | 2,579 MB, 2,877 MB | 2,515 MB, 2,508 MB | 1,651 MB | 1,655 MB |
| the build of the executable, time | 22.3 s, 22.0 s | 20.8 s, 21.0 s | 28.2 s | 27.5 s |
| the same, instructions | 373.1 G, 375.2 G | 356.3 G, 358.6 G | 397.9 G | 380.9 G |
| the same, largest memory of the server | 1,741 MB, 1,750 MB | 1,965 MB, 1,705 MB | 955 MB | 942 MB |
| the executable, size | 9.95 MB | 8.70 MB | 9.95 MB | 8.70 MB |
| the executable, functions | 17,881 | 17,007 | 17,881 | 17,007 |

- The memory of the build shows no loss that repeats. It was larger after the change in one of the three jobs.
- **The cap of a job changes the memory and the time of the server.** With 6 GB in place of 12 GB, the program from nothing needed 34 to 43 % less memory and 22 to 33 % more time on the clock. The load of the machine was not equal in the
  three jobs. A row that compares the largest memory with Julia must name the cap of its job.

### Two costs of the forms

- **A constant that is a function computes its value at each use.** One key press has 29 such calls, which need 0.011 ms, about 5 % of its time. A full draw has 618 calls, which need 0.182 ms, about 4 %.
  The font tables are the exception: they are computed one time at the start. The owner approved this on 2026-12-26.
- **125 of the 131 tests declare `outside_effect`, so Giulia runs them after each edit.** The converter decides by the names that a test can reach, and almost each test can reach a name that opens a file or calls C.
  A proposal of the assistant for later: the converter writes the declaration only when Giulia asks for it.

### What the first tests waited for

These points are from 2026-12-25. Each of them has a form now, or a temporary replacement.

- **The own `getproperty` and `setproperty!`.** Each document type has them.
- **The constructors of the documents.** They need `new{typeof(a), typeof(b)}(a, b)`, and a union of types as a value.
- **`get_stored_value`.** Each constructor calls it. It needs `eachindex`, `eltype`, `isassigned`, `isbitstype` and `map` of the library. In one key press it gets 6,031 values, and none of them is a `Vector` or a named tuple (counted in Julia).
- **An own `getproperty` where only the run knows the struct.** The two tests that stop need it: `get_iomap_projection` and `_project_output_cell`. The branch `open-property` has it, and both pass there.
- **`==` with a written result type.** With own properties, Giulia needs `::Bool` for an own `==` that compares open values. The converter does not write it yet.
- **`Val`.** Only `find_palette` and `get_palette(::Val{:radix})` need it.

### The forms for own properties and constructors

> **Status (2026-12-26):** done, and on `main` since 2026-12-26 (fcc77d4bf). The owner approved the start on 2026-12-25 and the land on 2026-12-26. The fourth shared entry of Giulia is on its `main`,
> and [giulia-commit](../../tool/converter/giulia-commit) names 1633555c4, a commit of `main`.

Giulia has own properties, types as arguments and `new{typeof(a)}(a)` from the fourth shared entry on. The converter writes these forms:

- [x] **An own `getproperty` and `setproperty!`** are methods in Giulia too. A field keeps its name.
- [x] **`f(::Type{T})`** stays as it is. The checker of Giulia refuses the places that it does not have, such as a field with this type.
- [x] **`new{typeof(a), typeof(b)}(a, b)`** stays as it is.
- [x] **An own `==` or `isequal`** gets the result type `Bool` when Giulia asks for a written one.
- [x] **A type parameter that is always the type of an argument** is `typeof(a)` where the method uses it as a value. In `f(a::T, b::T) where {T}` both are the same. Giulia does not take `T` as a value where only the run knows it. A `T` that also stands inside another type, as in `f(a::T, items::Vector{T})`, stays `T`, because it can be a type above that of `a`.
- [x] **A range with an open end in a `for`** has `Int[value][1]` as its end. This takes each whole number that fits into an `Int`, as Julia does.
- [x] **The argument of a closure for the numbers of a range** has the type `Int`.
- [x] **The head of a struct with many type parameters** has more than one line in the files of Giulia. The converter lost the numbers of its fields.
- [x] **A union or a variable as a type value** stays as it is, and the checker of Giulia decides. The branch of Giulia with unions as values takes them.
- [x] **A function that computes a type from types**, such as `_get_cell_layout_value_type`, becomes the type itself where Julia knows it. The rules of the program name such functions.
- [x] **`Base.fieldindex(T, name, false)`** is `find_field_index(T, name)`, a new support function.
- [x] **`AbstractVector` and `AbstractVector{T}`** stay as they are, also above a struct. The checker of a Giulia without own lists refuses them.
- [x] **The abstract types of the library of Giulia**, such as `AbstractDict`, and its types that Julia has in `Core`, such as `Pair`, are types that Giulia has.
- [x] **`String(value)`** stays as it is, and the checker of Giulia decides.
- [x] **`foldl`, `foldr`, `reduce`, `sum`, `maximum` and `minimum` with a start value** are loops. With a start value, Julia goes through each list from left to right, so the loop gives the same number also for `Float64`.
- [x] **A product of two texts**, such as `get_mark() * text`, is `multiply_or_join(a, b)` when Giulia says that the values are texts. This is a new support function.
- [x] **`context = :limit => true` of a `repr`** is an `IOContext` with this pair.
- [x] **A constant that a macro makes with a hidden name**, such as the table of `@gestures`, has the name of the loaded module. Before, its use was an unknown name.
- [x] **The check in the constructor of a document** has a replacement without the conversion of Julia: a value of another type throws a `DeclaredTypeMismatchException`. The owner approved this on 2026-12-25. In one key press and in the 127 tests, no value needs this conversion.
- [x] **`get_stored_value`, `_convert_losslessly` and `_record_declared_type_mismatch!`** have a replacement each. The owner approved the three on 2026-12-25. Where a replacement can not do the work of Julia, the run stops with an error that names the function. The guide of the converter has the limits. In a print, a key press and the 127 tests, none of the missing cases occurs (counted in Julia).
- [x] **A call of a type that only the run knows**, `base(arguments...)`, is a call of `make_from_values(type, values)`. The converter writes one method of this function for each document, 56 in the part of the key press. `K{V}(value)` for a cell is `make_typed_cell(K, V, value)`, with one method for each of the three types of a cell. Five methods have a replacement that calls them: `copy_document_fields`, three methods of `copy_document`, and `_wrap_placeholder`. The owner approved this on 2026-12-25 and knows the price: a document that a person adds in Giulia by hand needs its own `make_from_values`. Step 4.5 of the plan of Giulia for types, together with `f(items...)`, makes all of it unnecessary.
- [x] **The rule for a missing type** left a definition out when it tests `value isa declared_type` with a variable. So `_check_constructed_value` was not in the store, and 44 tests waited for it. Now only a type of the program that is not there keeps a definition out.
- [x] **A method that always throws** has the result type `Any` when another method of its function gives a value, such as `make_copy_placeholder(policy::CopyPolicy, document)`. Without it, no caller can use the value of the other method.
- [x] **A dictionary from a rule**, such as `Dict{Symbol,Any}(name => make(name) for name in names)`, is a loop that fills the dictionary.
- [x] **A type parameter that an argument `::Type{D}` gives** is the argument itself where the method uses it as a value. 37 of the 127 tests stopped at this place, because Giulia does not take `D` as a value when only the run knows that it is a union. On the commit 55fe93790 of Giulia, the argument works in each of the 15 forms that the test asked, and the type parameter stops in 6 of them.
- [x] **Lists as arguments**, `f(items...)`, `items::T...` and `f(; options...)`, stay as they are, and the checker of Giulia decides. A method that uses its `options` in a closure or in a question such as `haskey(options, name)` puts them into a tuple with names first. A loop over `options` stays refused.
- [x] **`applicable(f, a, b)`** is `hasmethod(f, Tuple{typeof(a), typeof(b)})` for a function of the program or of the library. Giulia has no such question for `length`, `getindex` and `show`.
- [x] **The questions for `length`, `getindex` and `show`** have generated methods with the answers of Julia: `has_length`, `has_index` and `has_own_show`. `_has_own_show` has a replacement that calls the last one. The owner approved this on 2026-12-25. For the whole editor, the answers are those of Julia for 34,983 questions with 3,887 types. A person who adds an own `length`, `getindex` or `show` in Giulia by hand must add the answer too.
- [x] **Functions of the language as values**, such as `string` and `getindex`, are closures that call them.
- [x] **More support functions:** `collect(T, items)`, `findlast`, `get` of a list, a tuple and a text, `insert!`, `deleteat!`, `sort`, `sortperm`, `minmax`, and `first` and `last` of a pair. A test compares each one with Julia. The converter now leaves a support function out only when the library has a method for the same types. Before, the name was enough, so a missing method of `collect` stayed missing.
- [x] **A field by its place**, `getfield(value, place)` and `isdefined(value, place)`, is a support function also for the numbers of a range. `nfields(value)` is `fieldcount(typeof(value))`.
- [x] **`a isa S || a isa T`** is `a isa Union{S,T}`. The checker of Giulia then knows the type of `a` behind the test.
- [x] **`Module` in a type test** goes away, because Giulia has no value that is a module.
- [x] **A method `(::Type{Box{Int}})(size)`** is the constructor `Box{Int}(size)`. `@document` writes three of them in the part of the key press.
- [x] **A constructor with the name of an abstract type**, such as `Reference(steps...)`, is the function `make_Reference`. A constructor with a limit in its braces, such as `ICCellVector(items)`, is `make_ICCellVector`. Giulia has no method with such a name.
- [x] **A method that only gives its `args...` and `kw...` to a function of the language**, as `@forward` writes them for a list, gets the count of arguments that this function takes. A call with another count is then an error of the checker.
- [x] **`all`, `any` and `count` of a function** take each value that a `for` takes, such as a dictionary, a set and a pair.
- [x] **`Val`** stays as it is in an argument and in a call, such as `get_palette(::Val{:radix})` and `Val(Symbol(name))`. `T isa UnionAll` stays too. So `_is_list_type` needs no other text.
- [x] **`Base.typename(T).wrapper`** is `get_type_without_braces(T)`, a question that only Giulia has. A Giulia without it refuses the method.
- [x] **`Dict{K,V}(key => value)`** fills an empty dictionary with an assignment for each pair, in the order of Julia. The text makes no pair. The 556 methods of the key press have 31 pairs in 10 methods, and none of them has a tuple with names. Only the text of one test had such a pair, in a dictionary.
- [x] **A list from a rule whose type has a limit with another variable**, as in `JsonObject(pairs...)`, starts with a wider type, such as `JsonObjectEntry{<:AbstractCell,…}[]`. Then it gets the type of its values, as each such list. An argument with such a type stays refused, because the wider type takes more values than Julia.
- [x] **`Returns(value)` and `NamedTuple{(:char,)}((value,))`**, which `@gestures` writes, are a struct of the support code and a tuple with names. The gesture tables still wait for the rule about constants with a computed value.
- [x] **Ranges as values**, `a:b` and `a:step:b`, stay as they are when the library of Giulia has them. `Iterators.reverse(items)` in a loop is `reverse(items)`, a `view` that a function only reads is a part of the list, and `similar(items, count)` is a support function.
- [x] **`collect(items)` of a tuple**, as in `JsonArray(items::Document...)`, is a support function. The list gets the nearest type above the types of all values, as in Julia.
- [x] **A variable that gets values of two types**, such as `path = EmptyReference()` and later `path = make_step(path)`, starts with `open_value(…)`. The converter writes it only after Giulia refused the method, and only for the variable that the message names.
- [x] **A conditional whose branches have two types**, as in `slots = is_open ? Any[…] : Int[…]`, gets `open_value(…)` in each branch, for a variable and for an argument.
- [x] **`isempty(items)` of a tuple and of a tuple with names** is a support function.
- [x] **`eachindex` and `lastindex`** can have methods of the program, and the converter reads from the library which functions of the language take them.
- [x] **A range inside a macro**, `length(items):-1:1`, is a range too. There, `:` has the name of a module.
- [x] **Small forms:** `Vector{T}(items)`, `minimum(f(item) for item in items)`, `f((g(item) for item in items)...)`, `T()` for a type parameter, and `return a || b` where `b` gives no `Bool`.
- [x] **A `return` inside a `try` with a value** leaves the closure as a `ReturnedValue`, and the line behind the call returns it.
- [x] **A constructor whose exact type has no text** gets the name of its struct as its result type.
- [x] **A constant with a computed value**, such as `const color_default = _color(1, 1, 1)`, is a function without arguments, when two computations give the same value. The owner approved this on 2026-12-25.
- [x] **A gesture table, a color palette and each other table that never changes** is a function without arguments too. The rules name their types, because Julia can not prove for a table that nothing changes it. The owner approved this on 2026-12-25, with this order: the computation when Giulia can run it, the value that Julia computed only when it can not, and the report names each such table with the definitions that are missing. In the kernel, the platform and JSON these are 72 constants, and each one gives the same content again: 35 gesture tables, 4 palettes, 14 other tables and 19 lists. Julia compares two closures by their code and their captured values. 31 of the 72 have a text for the stored value; the others hold closures.
- [x] **The type of a document without its cells**, such as `CellVector{Int}`, comes from `get_document_layout_type`. `@document` writes its methods, and the converter converts them as each other method. "The type of a document without its cells" below has the decision.
- [x] **A macro that asks the program** gets the answers of its place in the load. `@document` asks two functions about the type of a field, and the converter expands it after the load. So the list `CellVector` had other field types than in Julia, and its constructor called itself without end. The rules name these functions in `macro_questions`. Among the 92 documents of the key press, only the list had this fault.
- [x] **A constant that is a function** has its exact result type, because a computation can call a function whose result has an open type in Giulia.
- [x] **The whole key press** is a program, [EditorKeyPress.jl](../../tool/converter/rule/EditorKeyPress.jl). It opens the JSON example, presses one key and draws again, and it has the test `test_key_press`. It reaches 5,578 definitions, and the 127 tests reach 2,134. No part of the rules names it yet, because the daily run then needs more memory: that is a decision for the comparison of [the same JSON editor in both languages](the-same-json-editor-is-measured-in-giulia-and-in-julia.md).
- [x] **The forms that only the whole key press needs:** a closure with a default value, a local function with more than one method, a set from a rule, `[a; b; c]`, `pairs` of a tuple with names, `string` with a base, `iscntrl`, and a tuple with names whose type a macro puts into its code. No other method of the list is refused, except `IndexStyle` of `ImmutableList`, which only makes a loop faster.
- [x] **The converted text runs in Julia.** The official Julia 1.12.7 loads the text of the whole key press, and all 129 tests pass (2026-12-25). The picture has 1,636 values, and a number computed from all plain values is the same as with the packages of the editor.
- [ ] **The converter compares the code of a macro with the method that Julia has.** This would find each macro like `@document` without a person who looks for it. It is a proposal of the assistant.
- [x] **Only the methods of the program are hidden while the converter reads it.** A test package that is loaded beside the editor can give a function of the editor one more method, as `DocumentMacroTest.jl` does for
  `is_collection_field_type`. The converter counted this method too and stopped the daily report. Now it asks only for the methods of the modules of the program.
- [x] **A document of a test package with a type parameter of its own** gets its `make_from_values` as each other document, because `count_schema_parameters` has no list of the documents with such a parameter.
- [x] **Two tuples with `<` or `>`** are `is_before(a, b)`, also when a part has an open type. The function compares numbers, texts and tuples, part by part.
- [x] **The name of a field with an open type**, `getproperty(value, name)`, is `getproperty(value, name::Symbol)`.
- [x] **The count of a new array with an open type** is `Int[count][1]`, because an element of a list has the type of the list.
- [x] **A constructor with a list whose count only the run knows**, `Tint(parts..., cover)`, has a call for each count that a method of Julia takes. Another count stops the run.
- [x] **A dictionary with a stored value** has the written type at each key and each value that is a tuple. Without it, the run refuses a tuple whose parts came from a call with an open result.
- [x] **A product of two texts with an open type** is `multiply_or_join(a, b)`.
- [x] **A local function that a closure in front of it reads** is a variable. The method starts with `name = open_value(nothing)`, and `name = function (…) … end` stands in the place of the function.
- [x] **`write(io, a, b, …)`** is one call of `write` for each value and the sum of the counts. A character is a text there, through `write_open_value`.
- [x] **`collect(Pair{A,B}, pairs)`** gives each pair the types of the list, as Julia converts it. `push!` of Giulia takes only a pair whose types are equal to those of the list.
- [x] **The result type of `CellVector{T}()`** has the types of the call. The converter asked Julia about `CellVector()` before, so the text said `CellVector{Any,…}` and the run refused a list of another type.
- [x] **A list of values whose types are surely different**, such as `[SyntaxLeaf(…), project(:value)]`, is `collect((…))` of a tuple. The list gets the nearest type above the types of its values, as in Julia. The converter asks the inference of Julia for the types.
- [x] **A list of calls that make two structs**, such as `[SyntaxLeaf(…), project(:value)]`, is `collect_shared((…))`. The list gets the nearest type above the types of its values, as in Julia. The rule comes from the branch of the window. A list from a rule whose values have two types gets its type in the same way.
- [x] **A dictionary whose keys or values are tuples**, such as `Dict{Any,NamedTuple}`, is `Dict{Any,Any}`. This form also comes from the branch of the window.
- [x] **A support function for a list of numbers** stays beside a function of the library for a list of texts, such as `join`. Before, the converter compared the types without their braces and left it out.
- [x] **A test that can reach a call of `open`** has `declares(outside_effect)`, as a test that reaches C.
- [x] **A call of a type that only the run knows** is `open_value(type)(…)`, only in the text of a program that can stop. Giulia takes this text, and the run stops at the call. So a method can run on each other path, as `map_operation_backward` for a template does. The report of each day does not use this form, because it must not count such a method as accepted.
- [x] **Replace the five temporary methods of `make_schema_type`.** The replacement and its methods are gone (2026-12-26). "The type of a document without its cells" below has both ways and the result.
- [ ] **Remove the other temporary replacements** when Giulia has what they stand for. "The temporary replacements" below has all of them.

These points are proposals of the assistant:

- The forms change no source file of the editor.
- No form writes `value::Int` for an open number, because another type of number then stops the run where Julia goes on.
- "Two computations give the same value" has a strict test. Julia must prove that the computation has no effect and always gives the same value, and then `===` must hold for a second value.
- With this test, 439 of the 702 constants with a computed value become functions. The other 263 stay refused. Most of them hold a value that can change, such as a dictionary, or their computation has an effect.

### The temporary replacements

The word `TEMPORARY` marks each one in [EditorReplacements.gl](../../tool/converter/rule/EditorReplacements.gl), and its reason
names the missing part. This file has 38 entries: 27 with the
mark and 11 without it. [WindowReplacements.gl](../../tool/converter/rule/WindowReplacements.gl) has 6 more for the window. **The way back is the same for each one:** delete the entry. The converter then converts the definition of Julia
again, and the tests of the key press say whether Giulia runs it.

| The replacement | What Giulia needs first |
|---|---|
| `copy_document_fields`, `copy_fields_by_kind`, `_with_path_cells`, and the generated `make_from_values` | a call of a type that only the run knows (step 4.5 of the plan of the types) |
| `make_typed_list` (3 methods), `_wrap_list_value`, `_wrap_list_value_of`, `_wrap_list_value_of_kind` | the same |
| `make_typed_cell` (3 methods), `_wrap_placeholder`, `copy_document` of a cell and of a `CellVector` | a type `K{V}` whose name `K` only the run knows |
| `_scan_atomic!` | the names of the fields of a type without its braces: `fieldnames(Page)` for `Page{T}` |
| `_admit_constructed_value!`, `_convert_losslessly` | a `convert` to a type that only the run knows |
| `get_stored_value` | a `map` whose result has such a type |
| `_has_own_show`, with the generated `has_own_show`, `has_length` and `has_index` | a question for the method that a call selects, also for a function of the language |
| `_collect_wrapper_keywords` | a question for the methods of a function, or a list of the names in the editor |
| `_record_declared_type_mismatch!` | the list of the frames of a run |
| `SdlRenderer`, `_is_hashed_faithfully` | a type `Ptr` without the type of its target |
| `_read_x11_monitors`, `_detect_display_density!`, `_read_system_colors` | a process that a program starts, and `ENV` |
| `_render_image!`, for the window | a type `Ptr` without the type of its target |
| `font_search_path`, for the window | `ENV`, and the folder of the program |
| `make_glyph_cursor_pixels`, for the window | an array with two dimensions |
| `record_paint_fault!`, for the window | the calls that wait, also outside of a `catch` |
| `_refuse_key_focus!`, for the window on macOS | `@cfunction` |

The converter also writes four things that go away in the same way: the tables with the value that Julia computed, for which the report
names the missing functions; `open_value(type)(…)` in a text that can stop; and a method that only stops, for each method that Giulia
does not take.

**The other 12 entries follow from a rule of Giulia, so they stay.** Eight are about the cells: Giulia has no store of a task, no older world and no
preferences. One prints a walkthrough, because Giulia has no `eval`. Two give the walk over the fields of a document a name, because Giulia has no
`invoke` with `Type{<:AbstractCell}`. One is `wake_backend!`, because an event of SDL is a struct of numbers in Giulia.

### The type of a document without its cells

> **Decision of the owner (2026-12-26, 10:44): way B.** `@document` writes the answer. It is built on the branch `document-layout-type`, and its land
> needs a word of the owner.

**The problem.** A document can have a type parameter of its own, such as `T` in `CellVector{T}`. Its cell layout has one more parameter for each
field, so the type of a list is `CellVector{Int, Cell, Cell, Cell}`. A copy must keep `Int` and give the cells new types. So the editor asks for the type without
the cells. Before, a function counted the parameters:

```julia
copy_document(list)                                  # needs CellVector{Int}, to call it with the new cells
_apply_schema_parameters(CellVector, typeof(list))   # counted the parameters, then CellVector{Tuple(T.parameters)[1:1]...}
```

Giulia has no type whose number of parameters only the run knows. Five short methods of the converter stood in place of this function, and they named the two
documents with a parameter that the editor has, `CellVector{T}` and `File{F}`. A third document of this kind stopped the converter.

**Way A: Giulia gets such a type.** The text `base{items...}` is then a type, where only the run knows `base` and `items`. Step 4.5 of
"a call selects its method when the program runs" has a type in a variable with written braces, such as `K{T}(value)`. No step of a plan has a list in the braces.

**Way B: `@document` writes the answer.** The macro knows the parameters of a document. It writes two methods for each layout, and only for a document with a parameter:

```julia
get_document_layout_type(::Type{T}) where {T} = Base.typename(T).wrapper                 # the default, for each other document
get_document_layout_type(::Type{<:CellVector{T}}) where {T} = CellVector{T}              # written by the macro: the same layout
get_document_schema_type(::Type{<:MCellVector{T}}) where {T} = CellVector{T}             # written by the macro: the cell layout
```

| | Way A | Way B |
|---|---|---|
| What changes | the language: the reader, the checker, the run process, the list `T.parameters` as a value, and the documents of the language | the editor: `DocumentMacro.jl`, `DocumentCopy.jl`, `DocumentDefaults.jl`, the interface and the module head of the document slice. None of them is sealed. |
| Size | more than 300 new lines in about 16 files, as an estimate. The nearest step that is done, `new{typeof(a), T}(a, b)`, has 278 new lines in 16 files, and there the text gives the number of the parameters. | built: 64 new lines in the source with the docstring and the comments, and 22 lines go away. The tests have 56 new lines. |
| Methods in the editor | none | four for each document with a parameter, so eight |
| Other places that it helps | none. No other type in the editor has a list in its braces. | none in Giulia. In Julia, a copy no longer needs the order and the number of the type parameters of a layout. |

**The result of way B:**

- **The types are the same.** For 5,754 concrete types of all 1,918 layouts, the old function and the new questions give equal answers. These are all packages of the editor with the documents of the kernel tests.
- **A copy keeps its time in Julia.** A copy of a text needs about 140 ns, of a list with one item 560 ns, of a list with 100 items 16 µs, and of a file 600 ns, with both codes. The old code under a second name differs from itself by as much. Julia computed the old function already when it compiled the copy.
- **The question alone is faster**, where only the run knows the type: 29 ns for a text (before: 70), 43 ns for a list (before: 600) and 39 ns for a file (before: 910). All times are the least of many rounds, one core, Julia 1.14, beside other work.
- **The kernel has no document with a parameter**, so its precompile gets no method more. One `@document` with a parameter needs about 4 ms to define. The two questions add less than 0.6 ms, which is near the noise of the measure.
- **`Union{}` fits each of these methods**, so both questions have a method for it that throws, as the four other questions about a layout.
- **`make_from_values` stays.** The copy calls the type with a list of values, `base(arguments...)`. This is step 4.5 of the plan of Giulia for types, and way A needs it too.

### The function `in` of a tuple

`main` of Giulia has no `in` for a tuple. The converter did not read this message, so the report counted such methods as accepted. Two changes correct it:

- [x] The converter reads "there is no method in(…)" as a gap of the library.
- [x] The support functions have `in(item, items::Tuple)`. The converter leaves it out when the library of Giulia has it.

### The daily report with these tests

> **Decision of the owner (2026-12-26):** the daily run reports only the JSON editor for now, because Giulia can not check the whole editor in one process.

**What the smaller daily run does:**

- [x] It asks Giulia about three parts: the cells, the thin chain and the key press. For each one, the report has the accepted methods, the methods that can run and the result of each test in both languages.
- [x] For the whole editor, it reports only what the converter itself finds: the methods that it has a text for, and the methods that it refuses with their reasons. The row of the accepted methods says
  "not measured, needs more memory than Giulia has". A number that is not measured is never a zero.
- [x] In the parts `thin chain` and `key press`, a method that Giulia does not take gets a body that stops. Without it, the test of a whole key press can not start. The report counts these methods as not accepted, and a test that calls one waits.
- [x] It compares a count with the run before only when both runs measured it.

**What the report loses until then:** how many of the 15,923 methods of the whole editor Giulia accepts.

**The proof on this computer** (2026-12-26, the commit 6eccd403b, Giulia 1633555c4, 2 cores, beside other work): nothing needs a person. The run needed 19 min 8 s and 8.8 GB of memory at most. The computer of GitHub has 16 GB
and stops the job after 180 minutes, because the job also runs the tests of the JSON window. The run before it, with another form of one row in the table of the messages, gave the same counts:

| | Methods | Accepted by Giulia | Methods that only stop | Tests with the result of Julia | Checks in them |
|---|---:|---:|---:|---:|---:|
| the part `cells` | 257 | 252 (98.1 %) | - | 90 of 90 | 455 of 455 |
| the part `thin chain` | 1,046 | 998 (95.4 %) | 36 | 127 of 127 | 254 of 254 |
| the part `key press` | 2,769 | 2,469 (89.2 %) | 223 | 2 of 2 | 3 of 3 |
| the list `thin chain`, the methods of one key press | 556 | 550 (98.9 %) | - | - | - |
| the whole editor | 15,923 | not measured | - | - | - |

- The converter has a text for 14,051 of the 15,923 methods of the whole editor (88.2 %).
- The counts of the methods that only stop also have methods that a macro made. Four methods of the list are in no part. Two of them compute a type, and the converter writes the type itself.
- The first proof run found eight points that need a person, because no part had these methods with Giulia 1633555c4 before. Six came from three messages that the table did not have, one was `propertynames`, which takes own methods now,
  and one was the replacement of `copy_document_fields`. This method is in a circle of calls, and Giulia names only one method of a circle. So a replacement in a circle needs a written result type.

**The first run of this form at GitHub had less than the run here** (2026-12-26, the commit fcc77d4bf). GitHub has Julia 1.13.5, and this computer has 1.14. The report was green, although it lost both tests of the
key press, and the step "The tests of the converter" failed. The repair has six parts:

- [x] The converter finds the types of the lists in a method with a keyword without a default value. Up to Julia 1.13, the body of such a method stands behind a `throw`, so the converter found no body and Giulia refused
  the method. With `_node_print`, `_mixed_print` and `_sections_print`, both tests of the key press waited.
- [x] A part with `must_run = true` has no test that waits, and none that is gone since the run before. Each such test needs a person, so the run is red. The three parts of the editor have it.
- [x] The test of `isspace` accepts the answer of each version. Only Julia 1.14 takes the characters U+2028 and U+2029 as spaces, and the converter always writes this form.
- [x] A method that only stops and gives a type has the result type `Any`. At GitHub, Giulia refused four callers of `get_file_type`, because this method had the result type `Type` there, and Giulia has no call of a value with this type.
- [x] The reports and the tests are two jobs at GitHub, each with a limit of 180 minutes, and each script of the tests is a step that runs also after a red one. The run of 2026-12-26 needed 117 of its 120 minutes, although
  the step with the tests stopped at the first of its three scripts. The session "Giulia projectured" wrote this form.
- [x] A test with a window gives Giulia the folders of all package files that Julia has loaded. The list before did not have the folder of `libiconv`, which SDL needs. This computer has another `libiconv` in `/usr/local/lib`, so
  the fault showed only at GitHub, in the first run of `sdl-sample-tests.jl` there.

**The proof on this computer** (the commit f4353e71a, Giulia 1633555c4, Julia 1.14, 2 cores, beside other work): each count of the report is equal to that of f388a15a6, the commit before the repair. The report needed 23 min 28 s and 9.6 GB.
The tests of the converter pass in 1.12.7, in 1.13.0-rc4 and in 1.14. This computer has no 1.13.5, so only a run at GitHub proves the repair for that version.

**The proof at GitHub** (the run 51949240451 of the commit 9c80dbb45, Julia 1.13.5): each count of the three parts is equal to the count of this computer. Before the repair, Giulia accepted 2,498 methods of the key press and ran none of its two tests.
Now it accepts 2,504, and both tests pass. The tests of the converter pass, 1,414 and 63. The run was red, because it found the fault with `libiconv`.

**The proof of the commit that lands** (8adcef982, with the repair, the direct `getfield` and the two repairs of the input of the editor; Giulia 1633555c4, Julia 1.14, 2 cores): nothing in the daily report needs a person. All tests give the
result of Julia: 91 of `cells`, 127 of `thin chain` and 2 of `key press`. The report needed 22 min 4 s and 9.0 GB. The same report without the two branches of the converter needed 9.9 GB, so give the job 11 GB. The part `thin chain` has 923 methods and
the part `key press` 2,734, which is 28 and 35 less than in the report of f4353e71a. The report of the commit without the two branches has the same counts. The
cause is three older commits of the converter (bf502e617, f8a859f2f and d4fbdae41): a type that is only named brings no constructor into a part now. So the parts have fewer methods that no test runs, and no test is lost. In the same way, the text of the
131 tests has 5,116 definitions at e0091d950, and 5,541 at 47b7910d4. A comparison of these two texts shows this change of the converter too.
The tests of the converter pass in 1.12.7, 1.13.0-rc4 and 1.14, and the 4,052 events of the window give the same result in both languages.

**The second proof at GitHub** (the run 51963932832 of the commit c4a528266, Julia 1.13.5): both jobs are green. All 91, 127 and 2 tests of the parts give the result of Julia. The tests of the converter pass, 1,430 and 63, those of SDL, 10 of 10, and
those of the JSON window with the 4,052 events, 7 of 7. The job of the tests needed 29 minutes and the job of the reports 80. In the part `key press`, 588 methods can run by the lower limit, and 595 in the report of this computer for the commit
that lands. The cause is not known. No test depends on it.

The seven good days of part 3 start with the first run that has this repair. This is a proposal of the assistant: the run of 2026-12-26 lost two tests, so it does not count.

**The last report of the whole editor**, with Giulia 5d3e31b6d, had no point that needs a person:

- 8,925 of 15,813 methods are accepted (56.4 %), and 1,440 to 2,790 can run. Of the 556 methods of the key press, 353 are accepted, and 60 to 173 can run.
- Six methods are refused now that counted as accepted before. Each of them calls a function of the language with types that Giulia does not have, such as `in` for a character in a text.
- The report took 25 minutes and 7.8 GB on the computer of the owner, and 23 minutes and 7.5 GB without the new part.

## 24. The errors of the whole editor by cause

**The result:** 50 causes stop the whole editor, and no few causes stop most of it. One small form gives the largest single gain: a tuple with a name that only the run knows
stands in 8 methods, and its repair frees 364. The first 10 causes free half of the methods that stop today, and the first 20 free three quarters. This section only counts. It
changes no code of Giulia, of the converter or of the editor.

The input is the editor at 9881ff61d and Giulia at db4a1665d (2026-12-26). The converter asked five rounds, and each round got the forms that the answer before asked for. The jobs
used one core and at most 9 GB.

### What the numbers mean

| | Count |
|---|---:|
| Methods of the program, with those that a macro makes | 32,661 |
| Methods that a person wrote | 15,916 |
| of these, with a text for Giulia | 14,356 |
| Definitions that Giulia gets | 36,356 |
| Errors of Giulia after the last round, in 1,158 definitions | 1,599 |
| Definitions that can not run by the rule of Giulia, with those that have an error | 22,237 |
| Methods that can run when one method is enough for a call that selects at run time | 27,765 |

**Giulia has a strict rule, and it hides the order.** A function can not run when a call in it can select a method with an error. Many calls of the editor select at run time, such as `items[index]`
with an open type. So one error in `getindex(MarkdownListItem, Any)` stops each function with such a call. In my graph of the calls, this rule gives no useful order: 48 of the 50 causes
together free 1,021 methods, and one of the last two frees 16,010.

The table below uses the softer rule: a call that selects at run time needs one method that can run. It shows which causes really stand in the way.

**An error that follows from another one has no cause of its own.** Of 1,447 different messages, 1,112 follow: 1,020 name a definition that is not there, and 92 stand behind a call of a function with an error.
The other 335 messages and the 1,746 definitions without a text have the 50 causes.

### The first 20 causes

The order takes the cause that frees the most methods next.

- **Errors** are the messages of Giulia. **No text** counts the definitions that the converter refuses. One definition can have more than one cause.
- **Alone** counts the methods that get free when only this cause goes away.
- **Next** counts the methods that get free at this place of the order.
- **Behind** counts the methods that still stop when all other causes are gone.
- **Plan A** is `the-language-gets-the-values-of-julia.md`, **plan B** is `a-call-selects-its-method-when-the-program-runs.md`, **plan E** is `a-program-has-tasks-files-and-processes.md`, and **plan L** is
  `the-language-takes-more-code-of-julia-as-it-is.md`, all of the repository of Giulia.

| | Cause | Errors | No text | Alone | Next | Behind | Repair in | Plan | Size, with the reason |
|---:|---|---:|---:|---:|---:|---:|---|---|---|
| 1 | a tuple with a name that only the run knows | 0 | 8 | 364 | 364 | 614 | Giulia | no plan | small: one form, and the run can make types already |
| 2 | code of Julia as a value: `Expr`, `eval`, the parser of Julia | 0 | 299 | 266 | 268 | 569 | converter, editor | no plan | middle: about 150 of them only serve macros, and the converter can leave these out; 66 are the parser of the Julia domain, which needs another form |
| 3 | functions for texts: `replace`, `rstrip`, `uppercasefirst`, `chop`, `split` of an open text | 51 | 192 | 246 | 265 | 1,082 | Giulia, library | A, step 5; L, step 3 | middle: many functions, each one small |
| 4 | functions for lists: `findall`, `argmin`, `view`, `vcat`, `merge`, `Dict(a => b, c => d)` | 51 | 186 | 237 | 261 | 1,092 | Giulia, library | A, step 5; L, step 3 | middle: many functions, each one small |
| 5 | programs of the system, their streams and the environment: `Cmd`, `run`, `ENV`, `stderr` | 0 | 146 | 179 | 222 | 587 | Giulia | E, step 4 | large: processes and pipes in the run process; `ENV` and `homedir` are small and can come first |
| 6 | regular expressions | 0 | 150 | 116 | 175 | 593 | Giulia | A, part 4.5 | middle: the C library PCRE2, and a type for the pattern and the match |
| 7 | functions for numbers: `log10`, `atan`, `isnan`, `rand`, `parse` with a base | 6 | 61 | 85 | 187 | 598 | Giulia, library | A, step 5; L, step 3 | small: most are one call of the C library |
| 8 | matrices and own types of arrays: `Array`, `Matrix`, `IndexStyle` | 0 | 48 | 77 | 289 | 629 | Giulia | A, part 4.5 | large: a new kind of array in the compiler and in the run process |
| 9 | a list from a rule whose element type the converter does not know | 4 | 94 | 74 | 215 | 671 | Giulia | A, part 4.3 | middle: the type comes from the values of the run |
| 10 | a constant with a computed value | 0 | 52 | 59 | 163 | 398 | Giulia | L, step 2 | large: the compiler, the store and the tests must know the computation |
| 11 | a type that only the run knows, as a value or in braces | 14 | 70 | 75 | 161 | 664 | Giulia | B, steps 4.4 and 4.5 | large: a type in a variable gets braces and a call |
| 12 | questions about modules and methods: `names`, `parentmodule`, `methods`, `which` | 6 | 165 | 75 | 192 | 720 | editor | no plan | large: each place needs a decision, such as a list that the converter writes |
| 13 | the type `Union{}` | 0 | 31 | 13 | 208 | 341 | Giulia | L, step 4 | small: one type without values |
| 14 | a constant with fixed documents: the constructor gives an open type | 60 | 0 | 123 | 145 | 171 | converter | no plan | small: one rule for the result type of a constructor |
| 15 | `convert`, and own methods for it | 0 | 18 | 83 | 115 | 183 | Giulia | L, step 5 | middle: each place that converts a number must ask for them |
| 16 | dates and times: `strftime`, `Dates.format` | 0 | 49 | 41 | 101 | 188 | Giulia, library | A, step 5 | small: 25 of them need only `strftime` of C |
| 17 | the packages for the agents | 0 | 58 | 65 | 89 | 128 | converter | step 5 of this plan | middle: the converter takes the code of three packages |
| 18 | the type of one function: `::typeof(f)` | 0 | 64 | 36 | 75 | 91 | Giulia | no plan | middle: a method that selects by one function |
| 19 | the packages for data frames and databases | 0 | 49 | 25 | 68 | 86 | open | step 5 of this plan | large: the owner decides the way first |
| 20 | a keyword with a type that gets a value of an open type | 16 | 0 | 28 | 68 | 118 | converter | no plan | small: the converter writes a test of the type |

**Causes 2, 6 and 16 free nearly only their own methods** when they go away alone. The parser of Julia, for example, stops few methods of other parts. Causes 1, 8, 10, 14 and 15 free mostly other methods.

One example for each cause. All paths start at `source/`.

| | Where | The code |
|---:|---|---|
| 1 | `kernel/gesture/GesturePattern.jl:114` | `NamedTuple{(name,)}((value,))` |
| 2 | `kernel/struct/CellStructPlan.jl:123` | `expression isa Expr && expression.head === :(::)` |
| 3 | `kernel/gesture/GesturePattern.jl:195` | `get(special, key, uppercasefirst(string(key)))` |
| 4 | `kernel/reference/ReferenceCase.jl:476` | `gaps = findall(s -> s isa PatStepGap, pattern)` |
| 5 | `platform/style/TrueType.jl:96` | `get(ENV, "PROJECTURED_FONT_DIR", "")` |
| 6 | `kernel/reference/ReferenceSearch.jl:109` | `search_documents(x, query::Union{AbstractString,Regex}; keywords...)` |
| 7 | `kernel/fault/FaultStore.jl:151` | `floor(Int, log10(count))` |
| 8 | `platform/collection/CellMatrix.jl:30` | `CellMatrix(cells::Matrix{Cell})` |
| 9 | `kernel/gesture/GesturePattern.jl:184` | `join((labels[flag] for flag in _MODIFIER_FLAGS if flag in modifiers), "+")` |
| 10 | `kernel/tool/SearchQuery.jl:41` | `const _STOP_WORDS = ImmutableSet(["the", "a", …])` |
| 11 | `platform/projection/generic/Reversing.jl:28` | `CellVector{input isa CellVector ? eltype(input) : Any}(…)` |
| 12 | `kernel/tool/Tool.jl:124` | `names(entry.module_)` |
| 13 | `kernel/document/DocumentDefaults.jl:106` | `get_document_family(::Type{Union{}})` |
| 14 | `platform/workplan/WorkPlanToWidget.jl:27` | `const _TEXT_STEPS = (ICFieldReferenceStep("children"), ICRangeReferenceStep(0, 1))` |
| 15 | `platform/pane/PaneSurgery.jl:48` | `convert(Vector{Pair{Any,Any}}, subs)` |
| 16 | `platform/task/TaskExecution.jl:341` | `Libc.strftime("%H:%M:%S", shadow.start_time)` |
| 17 | `adapter/acp/AcpConnection.jl:60` | the field `transport::Union{Nothing,ACP.Connection}` |
| 18 | `kernel/editor/DocumentEdits.jl:231` | `make_change(::typeof(insert_elements!), collection, index::Integer, values)` |
| 19 | `adapter/dataframes/DataFrameTable.jl:9` | `is_table(::AbstractDataFrame) = true` |
| 20 | `kernel/editor/DocumentEdits.jl:226` | `insert_elements!(…; editor::Editor = get_evaluation_editor())` |

The other 30 causes free 1,265 methods together. The largest of them are operations on a value of an open type, keywords of a local function, small forms that the converter does not write, `!isempty`,
`invoke`, which Giulia has and the converter does not write yet, and the packages JSON3 and TOML.

### Single definitions that stop the most

The causes stand in 2,062 definitions. 25 of them stop 100 methods or more each. A repair of only the first 40 frees 837 methods, so a few places are worth a look before the whole cause:

| Definition | Stops | Cause |
|---|---:|---|
| the struct `CellMatrix`, which `GraphicsCanvas` and the text documents name in a field | 553 | 8 |
| `_conditional_print` in `ProjectionTemplate.jl:638` | 226 | 1 |
| `_constrain_field` in `GesturePattern.jl:113` | 223 | 1 |
| `_trail_into!` in `PaneSurgery.jl:47` | 158 | 15 |
| `compute_theme_defaults` in `Theme.jl:243` | 154 | 1 |
| `collect_file_formats` in `FileFormat.jl:303` | 140 | 11 and 12 |
| the struct `ImitatedProcess`, for the field `command::Base.AbstractCmd` | 137 | 5 |

### The order that I propose

**This is a proposal of the assistant.** It is not the order of the table. It takes the small repairs first, then the plans that exist, and last what needs a decision of the owner.

| | Step | Causes | Methods that can run after it | Tests that can run after it |
|---:|---|---|---:|---:|
| | today | | 27,765 | 855 |
| 1 | the converter: `invoke`, constants with fixed documents, keywords with a type, methods that Giulia does not need | 14, 20 and 6 small ones | 28,008 | 901 |
| 2 | Giulia: a tuple with a name that only the run knows | 1 | 28,374 | 971 |
| 3 | the library: small functions for texts, lists and numbers, `!isempty`, own lists | 3, 4, 7 and 4 small ones | 29,113 | 1,096 |
| 4 | own `convert`, computed constants, `Union{}` (plan L, steps 2, 4 and 5) | 10, 13, 15 | 29,355 | 1,164 |
| 5 | regular expressions, matrices, lists from a rule, dates (plan A) | 6, 8, 9, 16 | 30,199 | 1,482 |
| 6 | types that only the run knows, `::typeof(f)`, and the other forms with open values (plan B; plan L, steps 7 and 8) | 11, 18 and 7 small ones | 30,758 | 1,603 |
| 7 | programs of the system, threads, the log (plan E, steps 4 and 5) | 5 and 3 small ones | 31,133 | 1,874 |
| 8 | another form for the questions about modules, and for code as a value | 2, 12 | 31,957 | 2,713 |
| 9 | the packages | 17, 19 and 7 small ones | 32,335 | 2,941 |
| | the 3 mixed causes that have no single repair, so all 50 | | 32,661 | 3,716 |

Steps 1 to 3 are small and need no decision about the language but one: the form for a tuple with a computed name. Step 8 is late because each place needs a decision. It gives the most tests of all steps, so these decisions
can start early.

### Step 1: the rules of the converter

**The rules are written (2026-12-26).** The owner agreed to step 1. The converter now refuses 1,605 definitions of the editor and not 1,746. By the graph of the calls, 27,982 methods can run and not 27,765, so step 1 frees 217.
**Giulia did not check the new texts of the editor yet.** All numbers of methods in this section come from the assistant's graph of the calls. A definition that gets a text for the first time can have errors of its own, so the next count with Giulia
can give a smaller number.

| Rule | Definitions | Methods that it frees alone |
|---|---:|---:|
| A constant with a value of an open type: after the message of Giulia, the value gets the type that Julia knows (cause 14) | 60 | 123 |
| A default value of an open type: after the message, the value gets the written type of its argument (cause 20) | 16 | 28 |
| `invoke` with keywords | 36 | 26 |
| Each message of a definition can ask for another form, not only the first one, and the type of a closure is `Function` | 2 | 7 |
| A control character in a text | 9 | 6 |
| `@compile_ahead` has no text, because it belongs to the build | 58 | 3 |
| `NamedTuple()` is `(;)` | 3 | 3 |
| A `break` and a `continue` out of a `try` that gives a value | 4 | 2 |
| `missing` in `something` and `get` | 3 | 2 |
| A default value of an argument without a name | 1 | 1 |
| `alg = MergeSort` in a sort goes, because the sort of Giulia keeps the places of equal items too, and `a ∉ b` is `!(a in b)` | 7 | 8 |
| The methods of a function with a hidden name of a macro have no text | 28 | they leave the count |

**Seven methods of `MarkdownListItem` need no rule.** They call themselves, and Giulia said so for the first time in the last round. One more round repairs them, and they are 7 of the 217 methods. So the next count needs six or seven rounds.

The table above expected 28,008 methods. The first ten rows of rules give 27,974. The difference of 34 has two parts: the 28 methods with a hidden name leave the count, and 6 definitions have a name that Julia can not find.

**The converter still refuses these 6 definitions, because they show faults of the editor.** A rule would hide the faults:

- `WorkspaceFileList.jl:69`: `get_session_workspace_file_list()` throws an `UndefVarError` for `find_evaluation_editor`.
- `DatabaseInstanceToDbCatalog.jl:87`: `OdbcModule` has no `set_output_path_computations!`.
- `FileFormat.jl:64`: `File(; filename = "a")` throws an `UndefVarError` for `F`. A macro makes 4 methods of it.

One more fault does not stop the converter. `@_printer_only` in `WidgetToGraphics.jl:9248` writes its names without `esc`, so its 28 methods for 7 widgets are methods of functions with a hidden name. No call finds them, in Julia too.

**Four more rules came from the work beside this one:**

- Each macro expands alone, so only the call that throws gets a mark. `@doc name` as a value is a gap, and no definition with a wrong name.
- A support function goes also when the library has it as an operator, with a list of arguments, or for the two types of texts.
- The converter refuses a change of a constant that is a function, such as `push!(TABLE, item)` and `TABLE[1] = item`, because the next use makes a new table. No code of the editor does this today.
- A part of a text becomes a `String` at a place that takes only a `String`: `tryparse(Int, String(strip(text)))`. The converter writes this form only for the place and the value that the message of Giulia names.

**The proof with the fixed commit 1633555c4** (2026-12-26, the commit 27800114e): nothing in the daily report needs a person, and all 220 tests of the parts give the result of Julia. In the whole program, 1,588 definitions only stop, and 1,650 before.
In the JSON editor, 51 definitions have no text or a refusal of Giulia, and 52 before. The tests of the converter pass, and so do the tests of the three programs with a window.

One method was worse for one land. `_end_background_work_record!` has `failure = isempty(failures) ? "" : first(split(text, '\n'))`. The rule for a part of a text took the message about `failure`, but it did not look into the two branches.
Now it does, and the method gets `String(first(split(text, '\n')))`. No test runs this method.

**The rules that the tests of the kernel need** came from the count of these tests:

- A function that only throws gets the result type `Any` when the program uses its value, as in `new = make_unsynced_placeholder(policy)`.
- `isdefined` with an open name, `wait` and `fetch` with a task that can be `nothing`, a list of literals with two types, and a `return` that ends a test early.
- A constant that a test fills, such as `const STEPS = String[]`: the rules name it in `start_constants`, and each test starts with a new list.
- `Union{AbstractString,Regex}` in a signature loses `Regex`, because no code can make such a value in Giulia.
- `join` and `only` of a rule whose values are texts.

**What the next branches of Giulia free after step 1.** These numbers come from the graph too, and not from a run in Giulia:

| Branch of Giulia | Methods that can run |
|---|---:|
| step 1 alone | 27,982 |
| `small-functions`, the functions for texts and lists | 28,224 |
| the same, and the branch after it, in which 30 functions of the library take a part of a text | 28,247 |
| the same, and `computed-names`, a tuple whose names only the run knows | 28,614 |

The branch after `small-functions` has a reason. The new `strip` gives a part of a text, as in Julia, and `startswith`, `lowercase` and 28 other functions of the library refused this part. 31 definitions of the editor have such a use, by a search of
their texts. So the fixed commit moved past `small-functions` together with `parts-of-texts`.

**The fixed commit of Giulia is 19dfe50c1** (2026-12-26). It has `small-functions`, `parts-of-texts` and `libraries-beside-executable`, which the JSON editor needs for the folder of its libraries, and the repair of fault 188. The library now has 20 functions of the support files, so the
converter leaves its own ones out. The next move of the commit brings the rule for `computed-names`, when that branch is on `main` of Giulia.

### The second count

**The whole editor with Giulia 19dfe50c1** (2026-12-26, the rules of the converter up to a2258c3e3, seven rounds, each in a new store). The last round changed no form.

| | First count | Second count |
|---|---:|---:|
| Definitions that Giulia gets | 36,356 | 36,618 |
| Definitions with no text | 1,739 | 1,383 |
| Definitions with an error of Giulia | 1,158 | 928 |
| Both together, each one time | 2,893 | 2,307 |
| Methods that can run when one method is enough for a call that selects at run time | 27,765 | 28,349 |
| Definitions that can run by the strict rule of Giulia | 14,119 | 14,108 |

- **512 definitions are better.** The functions for texts stopped 230 definitions and stop 83 now, the functions for lists 231 and 147. These numbers count each name one time, so the next table has a few more.
- **Four causes have no definition now**: a constant with fixed documents (60 before), `invoke` (36), `!isempty` (17), and a keyword with a type that gets a value of an open type (16).
- **Eleven definitions have an error that they did not have before.** Six are the methods `length`, `lastindex`, `eachindex`, `setindex!`, `push!` and `pop!` of `MarkdownTableRow`: Giulia says that each one calls itself and has no written result type.
  The converter writes the result types of such a circle in one round since 2d937e0b3, which came after this count. Four call a function that has no text: `search_api`, `wrap_editor!` of the message log, `wait_for_task_group!` and `_read_agent_terminal_output`.
  The last one, `get_task_output`, calls `last(list, count::Integer)`.
- **The strict rule shows no progress, and two methods are the main reason.** Giulia names for 9,639 definitions the definition whose error stops them. Two definitions stand at the end of 7,984 of these ways:

  | Definition | Stops | The error |
  |---|---:|---|
  | `isless(PivotMonth, PivotMonth)` | 4,815 | `isless` takes no tuples: `isless((a.year, a.month), (b.year, b.month))` |
  | `length(MarkdownTableRow)` | 3,169 | the circle above |

  The next one stops 148. Each call of `isless` or `length` with a value of an open type can select these methods, so an error in one of them stops all these callers. Giulia names only the first way, so a repair shows another one behind it.
- The graph said 28,247 for these two branches of Giulia. The count with Giulia gives 102 more. It also has the rules for the tests of the kernel, which the graph did not have.

**The next causes in the order**, each with the methods that it frees at its place:

| | Cause | Next | Definitions |
|---:|---|---:|---:|
| 1 | a tuple with a name that only the run knows (`computed-names`) | 380 | 8 |
| 2 | code of Julia as a value | 288 | 299 |
| 3 | programs of the system, their streams and the environment | 197 | 146 |
| 4 | functions for lists | 195 | 149 |
| 5 | regular expressions | 180 | 143 |
| 6 | functions for texts | 148 | 86 |
| 7 | functions for numbers | 168 | 58 |
| 8 | matrices and own types of arrays | 236 | 48 |

The job needed 40 minutes on one core beside other work, and 8.9 GB at most.

### The third count

**The whole editor with Giulia 80c05cd08** (2026-12-27, the rules of the converter up to ef8401e9d, seven rounds, each in a new store). The last round changed no form. In this way of the count, a definition with an error stays in the program with its error.

| | Second count | Third count |
|---|---:|---:|
| Definitions that Giulia gets | 36,618 | 36,668 |
| Definitions with no text | 1,390 | 1,340 |
| Definitions with an error of Giulia | 928 | 849 |
| Both together, each one time | 2,318 | 2,189 |
| Methods that can run when one method is enough for a call that selects at run time | 28,349 | 29,061 |
| Definitions that can run by the strict rule of Giulia | 14,108 | 14,133 |

Both columns count the methods, the structs and the constants in the same way. The table of the second count has 7 definitions fewer in its second row, and 11 fewer in its fourth.

- **The largest gain comes from one form**: a tuple with a name that only the run knows (`computed-names`). It was the first cause of the second count, and no definition has it now.
- **137 definitions are better, and 9 are worse.** Five of the 9 are methods of `MarkdownParagraph` (`length`, `lastindex`, `eachindex`, `push!`, `pop!`), and one is `getindex` of `_DeletedValueVector`: "calls itself and has no written result type".
  The macro `@forward_protocol` writes the function as `Base.length`, and the rule for such a circle did not see this form. The rule sees it since 01e8506a2, which came after this count.
  The other three are `_make_language_server_message`, `_read_mermaid_bracket_text` and `_parse_mermaid_link!`.
- **Two of these circles are the main reason for the strict number.** `length(MarkdownParagraph)` stands at the end of 4,493 ways that Giulia names, and `getindex(_DeletedValueVector, Int)` at the end of 3,386. The next definition stops 351. The error of `isless` is gone.
- **Of the eleven definitions that got a new error in the second count, the six methods of `MarkdownTableRow` can run now.** The other five still only stop. Four of them call a function without a text, and `get_task_output` calls `last(list, count::Integer)`.

**The next causes in the order**, each with the methods that it frees at its place:

| | Cause | Next | Definitions |
|---:|---|---:|---:|
| 1 | code of Julia as a value | 293 | 299 |
| 2 | programs of the system, their streams and the environment | 223 | 143 |
| 3 | regular expressions | 166 | 143 |
| 4 | questions about the modules, the methods and the memory of the program that runs | 131 | 171 |
| 5 | a constant with a computed value | 130 | 52 |
| 6 | functions for lists | 129 | 121 |
| 7 | a type that only the run knows, as a value or in braces | 168 | 79 |
| 8 | the type `Union{}` | 178 | 31 |
| 9 | matrices and own types of arrays | 146 | 48 |
| 10 | a list from a rule whose element type the converter does not know | 227 | 62 |
| 11 | functions for numbers | 243 | 44 |
| 12 | functions for texts | 151 | 69 |

### The third count as a build

**A build of the whole editor can run 93 % of the methods of the binary `projectured`** (2026-12-27, Giulia 80c05cd08). In a build, the program has no error: a method that Giulia refuses gets a body that stops, and its callers stay. The steps are those of `judge_program!`:

1. The rounds of the forms, until the program has 0 errors.
2. The constants whose computation Giulia can not run get the value of Julia: 6 more constants.
3. Each method that stops because of Giulia gets its own text again, until no more of them can work.

| Methods of the binary | First way of the count | As a build |
|---|---:|---:|
| all | 31,799 | 31,803 |
| can run | 28,560 (90 %) | 29,502 (93 %) |
| call one that stops | 1,432 | 825 |
| do not work: an error of Giulia | 739 | 415 |
| do not work: the converter has no text | 1,068 | 1,061 |

In the whole editor, 30,041 of 32,606 methods can run. "Can run" has the meaning of the first table: a call that selects at run time needs one method that can run.

- **The first way counts too many errors.** There, a definition with an error stays in the program, and other definitions get false errors from it (fault 187 of Giulia). A build has no such error at its end.
- **25 methods still stop by a false error in the build of today** ([fault 187](#three-points-for-the-whole-editor-in-giulia)). The program with their own texts has 0 errors, so the table counts them as methods that can run.
- **322 methods are not in the program at all**, because their head has no text, such as `f(x::Expr)`. The table counts them as methods that do not work.
- **The program does not need 152 of the 1,476 methods that do not work.** They build the code of a macro, and Julia calls them only when it expands the macro. The converter gives Giulia the expanded code. No definition that a start of the program reaches names one of them, and none of them ran in the gestures. 142 of them are in the kernel.
  So 1,324 methods are left, 407 with an error of Giulia and 917 without a text.

| Package | Methods | Can run | Calls one that stops | Error of Giulia | No text | Can run |
|---|---:|---:|---:|---:|---:|---:|
| `ProjecturedPlatform` | 15,894 | 14,746 | 514 | 231 | 403 | 93 % |
| `ProjecturedKernel` | 2,342 | 2,010 | 40 | 37 | 255 | 86 % |
| `ProjecturedRST` | 1,640 | 1,606 | 16 | 8 | 10 | 98 % |
| `ProjecturedJulia` | 1,635 | 1,533 | 20 | 5 | 77 | 94 % |
| `ProjecturedSQL` | 1,084 | 1,051 | 28 | 4 | 1 | 97 % |
| `ProjecturedMarkdown` | 847 | 828 | 5 | 5 | 9 | 98 % |
| `ProjecturedChart` | 791 | 766 | 3 | 3 | 19 | 97 % |
| `ProjecturedMath` | 749 | 711 | 26 | 12 | 0 | 95 % |
| `ProjecturedSequenceChart` | 647 | 626 | 2 | 6 | 13 | 97 % |
| `ProjecturedMermaid` | 578 | 564 | 3 | 0 | 11 | 98 % |
| `ProjecturedJSON` | 498 | 492 | 1 | 2 | 3 | 99 % |
| `ProjecturedPivot` | 494 | 443 | 24 | 7 | 20 | 90 % |
| `ProjecturedResearch` | 488 | 445 | 15 | 3 | 25 | 91 % |
| `ProjecturedProcess` | 481 | 478 | 1 | 1 | 1 | 99 % |
| `ProjecturedGraph` | 446 | 405 | 14 | 18 | 9 | 91 % |
| `ProjecturedFSM` | 377 | 375 | 0 | 0 | 2 | 99 % |
| `ProjecturedSDL` | 360 | 300 | 30 | 3 | 27 | 83 % |
| `ProjecturedWorkflow` | 325 | 299 | 11 | 0 | 15 | 92 % |
| `ProjecturedYAML` | 325 | 314 | 5 | 3 | 3 | 97 % |
| `ProjecturedFormula` | 317 | 281 | 25 | 1 | 10 | 89 % |
| `ProjecturedGit` | 310 | 286 | 13 | 4 | 7 | 92 % |
| `ProjecturedBook` | 223 | 218 | 3 | 1 | 1 | 98 % |
| `ProjecturedXML` | 203 | 197 | 1 | 2 | 3 | 97 % |
| `ProjecturedDBCatalog` | 183 | 183 | 0 | 0 | 0 | 100 % |
| `ProjecturedACP` | 124 | 46 | 6 | 21 | 51 | 37 % |
| `ProjecturedLanguageServer` | 104 | 73 | 7 | 14 | 10 | 70 % |
| `ProjecturedDatabase` | 80 | 80 | 0 | 0 | 0 | 100 % |
| `ProjecturedWeb` | 61 | 42 | 2 | 5 | 12 | 69 % |
| `ProjecturedPDF` | 44 | 33 | 4 | 4 | 3 | 75 % |
| `ProjecturedConsole` | 43 | 31 | 2 | 2 | 8 | 72 % |
| `ProjecturedPrecompile` | 39 | 11 | 3 | 3 | 22 | 28 % |
| `ProjecturedOllama` | 25 | 11 | 0 | 1 | 13 | 44 % |
| `ProjecturedMCP` | 24 | 10 | 1 | 4 | 9 | 42 % |
| `ProjecturedAnthropic` | 22 | 8 | 0 | 5 | 9 | 36 % |
| **The binary** | 31,803 | 29,502 | 825 | 415 | 1,061 | 93 % |
| Not in the binary | 803 | 539 | 38 | 26 | 200 | 67 % |
| All | 32,606 | 30,041 | 863 | 441 | 1,261 | 92 % |

**A start of the program reaches 121 methods that do not work,** of 2,733 that the record of Julia names for sure. The second count had 191. The gestures of the record reach 217 of 4,682, where the second count had 341.

**The causes of the methods of the binary that do not work.** A method can have more than one cause.

| Cause | Methods | Only this cause |
|---|---:|---:|
| code of Julia as a value | 287 | 258 |
| regular expressions | 132 | 119 |
| programs of the system, their streams and the environment | 128 | 107 |
| questions about the modules, the methods and the memory of the program that runs | 108 | 56 |
| functions for lists | 87 | 50 |
| the type of a function of Julia, and an operator as a value | 81 | 79 |
| the packages for the agents | 76 | 64 |
| small functions for texts and numbers | 70 | 50 |
| a constant with a computed value | 68 | 63 |
| a function of the library that does not take these types | 61 | 61 |
| a type that only the run knows, as a value or in braces | 59 | 34 |

148 of the 287 methods with code as a value are in the files of the kernel that write macros, and 71 are in the domain of Julia. 57 methods with the type of a function have `::typeof(f)` in their head, and 56 of them are methods of `make_change`.

**`time` as a value has a text now.** Four feeds of the platform have the keyword `now::Function = time`. Giulia takes no function of the language as a value, so the converter writes `now::Function = (() -> time())`. Giulia 80c05cd08 refuses the old text of a small program with this keyword, accepts the new one, and gives the values of Julia. The type of a function has a reason of its own in the report, apart from a function as a value.

**The plan of the language removes few of them.** 158 methods have only causes that this plan or a fault with a number covers, and 44 more have such a cause and another one. The other 1,271 have none, and at the start it is 98 of 121.

### The fourth count as a build

This count has the converter `19913316a`, with the four small forms of section 28, and Giulia
`046972585`. It has no step by hand.

| The methods of the binary | Third count | Fourth count |
| --- | --- | --- |
| all | 31,803 | 32,448 |
| can run | 29,409 (92 %) | 31,369 (97 %) |
| call one that stops | not counted | 390 |
| only stop: an error of Giulia | not counted | 116 |
| only stop: the converter writes no text | not counted | 573 |

The totals differ because the program grew: the converter writes 603 more methods, and the editor
has 75 more in its source. 31,770 methods are in both counts. Of these, 30,698 can run now. In the
third count, with its step by hand, 29,488 of them could run.

The start of the editor runs 8,174 methods, and 7,952 of them can run. The gestures of the trace
run 20,230 methods, and 19,899 of them can run.

**The methods that block the start.** Each row has one method that only stops, and the number of
methods that it alone keeps from their run. The gestures are those of the trace.

| Method | Start | Gestures | Binary | Cause |
| --- | --- | --- | --- | --- |
| `set_theme!` | 116 | 133 | 161 | a tuple with names at a place of a `WeakKeyDict` |
| `find_arranged_projection` | 23 | 39 | 66 | the type `AbstractVector` as a value |
| `ObjectToSyntax` | 21 | 21 | 30 | the type `Type` as a value |
| `CellMatrix` | 12 | 11 | 24 | the type `Array` |
| `OpenContextMenuOperation` | 9 | 15 | 57 | a call that selects a constructor by open values |
| `_find_reference_leaf_type` | 9 | 8 | 17 | a call of `make_reference_leaf` for a `SourceFileFormat` |
| `record_paint_fault!` | 8 | 2 | 30 | `catch_backtrace()` out of a `catch` block |
| `MessageLogLogger` | 6 | 4 | 8 | the type `AbstractLogger` |
| `_parse_guide_sections` | 4 | 13 | 34 | a constructor gets a `SubString` for a `String` |
| `_read_meaning_record` | 4 | 9 | 25 | `>=` gets a text and a number |

**A type as a value: what a form can repair, and what needs Giulia.** The user left types as plain values out of the new list for Giulia
(2026-12-28). So no large form comes for them now.

| Methods | What is missing | Who can repair it |
| --- | --- | --- |
| `find_arranged_projection`, `find_arranged_entry` | `AbstractVector` as an argument of a call | the converter: each has a replacement in `EditorReplacements.gl` that tests the value with `isa`. A form is possible, because the code names the type. |
| `ObjectToSyntax` | `Type` as a key of a table that selects a projection | the converter: a replacement in `ApplicationReplacements.gl`. A form for the complete table is large. |
| `CellMatrix` with its 17 methods, and `_compute_pivot_chart_data`, `compute_meaning_vectors` | a list with two dimensions, `Matrix` | the library of Giulia. The type is not the problem here: the library has no such list. |
| `_get_cell_layout_value_type`, `is_domain_placeholder`, `_collect_cell_layout_names`, `_build_help_type_text` | the parts of a `Union` that only the run knows | the language, or a table that the converter computes |
| four methods of the memory report | the memory of a value (`GenericMemory`) | nobody: Giulia has another memory, so they stay out |

**The causes of the methods without a text.** One method can have more than one cause.

| Cause | Methods |
| --- | --- |
| code of Julia as a value (`Expr`, `eval`, the parser of Julia) | 249 |
| questions about the modules, the methods and the memory of the program | 86 |
| the packages for the agents | 53 |
| own types of arrays (`Array`, `view`, `IndexStyle`) | 41 |
| functions for lists (`argmin`, `view`, `reverse!`, `splice!`) | 40 |
| the package JSON3 | 25 |
| dates and times | 23 |
| programs of the system, their streams and the environment | 19 |

### The families of methods that stop the editor by the strict rule

**The definitions that the strict rule stops hang on a few families of methods, and not on single ones.** A trial repaired them one after the other in a copy of the store of the second count. Giulia names for a definition only the first error that stops it,
so the number falls slowly until the last family is gone.

| Step | Definitions that Giulia names as stopped | The next one stops |
|---|---:|---|
| the store of the second count | 9,634 | `isless(PivotMonth, PivotMonth)`: 4,814 |
| `isless` of two tuples works, and six methods of `MarkdownTableRow` have the result type `Any` | 9,544 | `length(RstBulletList)`: 4,666 |
| `length` of `RstBulletList` and of `RstFieldList` only stops | 9,542 | `length(MarkdownParagraph)`: 4,664 |
| 264 methods get the result type `Any`: those that only give `getindex`, `iterate`, `length`, `lastindex`, `eachindex`, `setindex!`, `push!` or `pop!` to a part of a struct, and others that call their own name | 9,070 | `==(AbstractVector, CellVector)`: 7,490 |
| 24 more methods of 14 other functions get it, such as `copy_document` | 9,058 | `==(AbstractVector, CellVector)`: 6,931 |

- **No person must write these result types.** When Giulia names one method of such a circle, the converter writes the type for all methods of the function in one round (2d937e0b3).
- **The trial did not repair the circle of `==`**, where `==(AbstractVector, CellVector)` and `==(CellVector, AbstractVector)` call each other. Behind it stand `font_file` (145 definitions), `make_from_values` of a matrix of cells (141) and `format_url` (103).
- The count of all definitions that can not run was 21,574 at the start and 21,539 at the end, because each of them reaches more than one of these errors. **The next count of the whole editor gives the true number**, because the rules for the circles and for `isless` are then in it.

### The checks with the fixed commit 19dfe50c1

| Check | Result |
|---|---|
| Report of a day, compared with that of d80edb765 | nothing needs a person, no definition got worse, 220 tests before and now |
| Definitions that only stop | whole program 1,588 → 1,365, `key press` 252 → 233, `cells` 6 → 6, `thin chain` 38 → 38 |
| Tests of the converter | 1,549 checks; one had an old count and has the new one now. Calls of C: 66 |
| Tests of the kernel in Giulia | 456 of the goal of 656, 424 before, none lost. The run also had a replacement for `_get_fault_count_bucket`, which gives 6 to 8 of them and is not in this step |
| JSON editor in its window | 10 checks, 1 skipped; no method got worse, 42 definitions have no text, and Giulia refuses 8 |
| Calls of SDL, picture of the window | 10 checks, 4 checks |

**One check of the JSON editor depended on the speed of the computer.** Two of the 1,000 inputs were clicks at almost one place, with four inputs between them. They are a double click only when these inputs need less than 0.3 s, and the picture shows the difference.
The inputs now have at least 10 pixels between two clicks that follow each other, and the check prints the lines that differ.

**The memory of the rounds, for fault 188.** Each round gave the whole program to a new store with one `set`. The process of Giulia had 2,790, 2,876, 2,904 and 2,868 MB at the end of rounds 2 to 5.
The converter had 4.1 to 4.2 GB, so both together need a job of 10 GB.

### Which parts and which tests come first

The table has the methods that a person wrote and that can run, in the order of the first table. It leaves out the 110 declarations of SDL, which can all run.

| Part | Methods | Today | After 5 causes | After 10 | After 20 |
|---|---:|---:|---:|---:|---:|
| kernel | 2,023 | 73 % | 85 % | 90 % | 95 % |
| platform | 9,274 | 75 % | 80 % | 86 % | 93 % |
| domains | 3,194 | 72 % | 80 % | 88 % | 94 % |
| backends | 542 | 69 % | 80 % | 83 % | 83 % |
| adapters | 582 | 36 % | 45 % | 46 % | 78 % |
| tools | 189 | 24 % | 43 % | 53 % | 63 % |

The slices `cell`, `event`, `selection`, `intent`, `iomap` and `clock` of the kernel have no method that stops. The slices `operation` and `projection` have 95 % and more.

| Tests | All | Today | After 5 causes | After 10 | After 20 |
|---|---:|---:|---:|---:|---:|
| kernel | 816 | 439 | 500 | 546 | 588 |
| platform | 1,490 | 285 | 428 | 676 | 982 |
| domains | 678 | 64 | 73 | 189 | 368 |
| the whole editor (`test/projectured`) | 334 | 31 | 37 | 68 | 144 |
| adapters | 216 | 28 | 33 | 46 | 104 |
| backends | 124 | 6 | 11 | 27 | 45 |
| tools | 58 | 2 | 7 | 8 | 11 |

**The tests of the kernel can run first:** 91 of 93 tests of the cells, 52 of 53 of the operations, 54 of 63 of the projections and 25 of 32 of the bindings. In the platform, 24 of 26 tests of the undo can run. `CellMatrix` alone stops 199 tests, and
`collect_graphics_projection_types` stops 105.

### Three points for the whole editor in Giulia

**1. A second `set` of the whole program needs more than 4 GB (fault 188 of Giulia).** The first `set` in a new store needs about 3 GB and 202 to 407 s on one core. A second one in the same store ends with this message:

```
a fault in the server: the run used 4294967296 bytes of memory
```

So the count used a new store for each round. The work on the whole editor needs many edits in one store. A small edit works: one more method in the store with the whole program needs 2.7 to 53 s and at most 4.5 GB
for all processes together. But the limit is near, and each larger edit can reach it. **Giulia repaired this point on 2026-12-26** in its commit 29b22f797. The fixed commit of this repository is older, so its next move brings the repair.

**2. Methods that only stop make the strict rule harmless.** This is a proposal of the assistant. The JSON editor already works in this way (section 23): each method that Giulia does not take gets a body that stops. Then no function stops before the
run, and a test fails only when its run calls such a method. With this form, the tests show which causes matter in use, and the order above gets a second and better measure. The converter has this form, so the
whole editor needs no new mechanism, but it needs point 1.

**3. Giulia gives a wrong message behind a call of a function that has an error (fault 187 of Giulia).** There, `items[2:end]` gets the type of one item and not of the list:

```julia
function bad(n::Int)
    return not_there(n)            # the only true error
end

function count_rest(body::Vector{String})
    bad(1)
    return count_lines(body[2:end])    # now: "there is no count_lines(String)"; expected: no message
end
```

92 of the messages have this form, or a similar one. They go away with the first error, so they cost only time for the reader. The repair is in Giulia, and it is small.

**The same occurs after a condition with a blocked call.** A blocked call is a call of a method that stops because of an error in another method. In this function, `==` is blocked, and `steps` is a `Vector{ReferenceStep}`:

```julia
if !(step isa RangeReferenceStep && step.stop == step.start + 1)    # `==` is blocked
    return ()
end
return (steps[1:(end - 1)]...,)    # now: "`...` needs a tuple, …, the value gives ReferenceStep"; expected: no message
```

Without the second half of the condition, the function has no error. In the third count, 41 methods have this message. The first error is in `length(MarkdownParagraph)`, which `==(AbstractVector, CellVector)` reaches through `length(CellVector)`.

**The proof of a repair: 25 methods of the whole editor have no error of their own.** The build as a program with 0 errors stops each of them because of a false error. I gave 257 refused methods their own text again on the program with 0 errors, first in small groups and then 239 of them alone. These 25 had no error. The other refused methods only miss a definition that is not there. The program with all 25 has 0 errors too.

| File | Methods, each with its line |
|---|---|
| `backend/sdl/SdlBackend.jl` | `_print_image_canvas` (4862) |
| `domain/sequencechart/SequenceChartGeometry.jl` | `tick_common_prefix` (301) |
| `kernel/operation/Description.jl` | `_find_titled_reference` (100) |
| `kernel/operation/Operations.jl` | `_find_cell_anchor` (466) |
| `platform/arrangement/ArrangementProgram.jl` | `_find_arranged_path` (510) |
| `platform/arrangement/Arranging.jl` | `_replace_picked_index` (254) |
| `platform/assistant/ExternalAgentTurn.jl` | `_run_external_agent_turn!` (129) |
| `platform/conversation/ConversationEditor.jl` | `_find_selection_prefix` (184) |
| `platform/explorer/DashboardToWidget.jl` | `map_reference_forward` (331) |
| `platform/filesystem/FileSystemChooserToWidget.jl` | `map_reference_backward` (101) |
| `platform/filesystem/FileSystemToWidget.jl` | `_map_row_part_forward` (265), `_map_explorer_path_backward` (296), `map_reference_backward` (326) |
| `platform/projection/higherorder/Viewing.jl` | `make_content_edit` (187), `_make_view_path` (312), `_make_plain_path` (336), `_find_caret_part_route` (347), `_make_printed_edit` (380) |
| `platform/roster/RosterToGraphics.jl` | `_map_rows_forward` (525) |
| `platform/task/TaskGroup.jl` | `_drive!` (500) |
| `platform/widget/ObjectToWidget.jl` | `map_reference_forward` (286), `map_reference_backward` (303) |
| `platform/widget/WidgetToGraphics.jl` | `_push_text_block!` (1341), `_measure_link_lines` (3123), `print_document` (7587) |

**In 8 more methods the false error hides the question for a written result type.** Alone, each of them has the message "calls itself and has no written result type", for which the converter has a form. In the build they have another message, so the converter stops them. They are `_collect_rule_child_iomaps!`, `_own_inline_walk!`,
`_decode_appearance_value`, `_map_content_into_view`, `_find_work_plan_step_path`, `_resolve_click`, `wrap_task_group_document` and `layout_graph`.

**The converter can not find these methods well.** The test of each method alone needs 50 minutes for 239 methods. Groups of 30 methods need 8 minutes, but they miss 7 of the 25, because the true errors of a group give false errors to its other methods.

### The memory of the server over many questions (fault 200 of Giulia)

**One server of Giulia reaches its limit of 4 GB after a few or up to 29 questions about the whole editor.** For the count as a build, the converter gives the whole program to one server many times. Each time, only a part of the definitions differs. At the limit, the answer is this message:

```
a fault in the server: the run used 4294967296 bytes of memory
```

This is the memory of the server in one run, measured after the question:

| Question | Memory (MB) | What the question changed |
|---:|---:|---|
| 3 | 2,590 | |
| 4 | 3,028 | |
| 5 | 3,200 | |
| 10 | 3,368 | |
| 15 | 3,380 | |
| 20 | 3,423 | |
| 25 | 3,374 | |
| 26 | 3,933 | the answer names 128 definitions that changed |
| 27 | 4,090 | the answer names 495 |
| 28 | 4,180 | the answer names 289 |
| 29 | the message above | |

- **The memory does not grow by the same amount with each question.** It stays between 3,200 and 3,450 MB for 20 questions. Then a question that changes many definitions adds up to 560 MB, and the memory does not go down after it.
- **At least 1.2 GB of it is memory of the process and not of the program.** A new start of the server on the same store went from 4,178 to 2,951 MB. After it, 13 more questions needed 3,041 to 3,262 MB.
- **A program with fewer errors can need more memory.** One run started from the forms of the run before, so its program had only 51 errors. The first question alone needed 4,160 MB, and the fourth ended with the message. My explanation, which I did not measure, is that Giulia checks more of such a program.
- **The store can already hold the edit when the message comes.** The number of the program was then one higher than the last answer said, and the same `set --from` with the old number gave `conflicts`. A client must ask `branches` for the number before it asks again.
- A small program does not show the fault: the JSON editor needed 259 MB at question 4 and 312 MB at question 8.

The count works around the fault with a new start of the server on the same store when its memory is near the limit. The forms that Giulia already asked for stay in a file, so the next run starts from them.

### The limits of this count

- **Each count can be too low.** A method with an error can have more errors behind it that Giulia does not show yet.
- **The number 22,237 comes from Giulia itself.** With the strict rule, my own graph of the calls finds only 80 % of these definitions, because Giulia gives no list of the calls that select at run time.
- **The softer rule is a best case.** A real run can select the one method that does not work.
- **The calls of a method without a text, and those of the tests, come from the names that the converter finds.** Giulia did not check the tests.
- **A test counts as free when its functions can run.** The count leaves out 16 constants and variables that the converter sets at the start of each test. One of them, `_FRAME_PART_MEASUREMENT_NAMES`, has cause 9. It stops each converted test until it gets another form.
- Four causes of this section are groups of small functions. Their counts belong to the group, and not to one function.

## 27. The converter asks a newer Giulia

`main` of Giulia has many functions that the editor waited for: the regular expressions, the commands of the system, the variables of the
environment, `take`, `drop`, `partition`, `strftime`, `deepcopy` and the functions for angles. It also has the methods of an abstract type and the
repair of fault 197, which stopped 213 test sets of the platform. So the converter moves from Giulia 80c05cd08 to this one before the next
count of the platform. The coordinator agreed to this order on 2026-12-27.

- [x] **The support functions that the library has now go away by themselves.** With 804b17cf3, 29 of 266 disappear, because the converter reads
  the library. All others fit beside it.
- [x] **Fault 235 of Giulia.** With the new library, each text with `items[place] = value` for a list of an open type was refused, because the
  write into a view had no written result type. The smallest text went to the session of the library, which repaired it.
- [x] **A regular expression** is a call of `Regex` with its text and its letters. A constant with one is a function without arguments.
- [x] **A group that a regular expression found** becomes `String(found[1])` where `parse`, `tryparse` or a list of texts takes it. For a group
  that is `nothing`, both languages throw a `MethodError`.
- [x] **Functions that a program calls with the name of their module**, such as `Iterators.drop` and `Libc.strftime`, are functions of the library.
- [x] **`parse(type, text; base = 16)` with the type in a variable** is a support function for six types of whole numbers. The reader of the
  `.pred` files uses it. The support function for `UInt64` now also reads the numbers above `typemax(Int)`, as Julia does.
- [x] **A byte that is no character**, such as `'\x80'`. The new tests of the marker parser have one, and the converter stopped with an error.
  Giulia has the same `Char` as Julia, so the converter writes the same sign.
- [x] **A test that reads the environment or starts another program** has `declares(outside_effect)`, as a test that reaches C or a file. The
  functions of the library for them call C, and the converter knows them by their names: `ENV`, `getpid`, `homedir`, `which`, `isexecutable`,
  `withenv`, `run` and `pipeline`. Giulia 4ea9620f4 named them for small tests.
- [x] **A support function with the name of a helper of the library.** The library got a helper `find_digit`, which reads digits up to `f`. The
  support function with this name reads the digits of each base, and the converter dropped it. It has another name now, and the converter stops
  with an error for each such pair with a name that Julia does not have.
- [x] **`stdout`, `stdin`, `stderr` and `devnull`** are constants of the library now, as `ENV` is. The converter writes the name when the library
  has it.
- [x] **A list of places on the left side**, as in `items[places] = values`. The library reads such an index and does not write one. The support
  files have one method `Base.setindex!` for it, so the converter needs no form of its own for a list of places any more. A trial text with five
  tests passes with Giulia b195412a4. The session "WORKING: Giulia ranges and lists" has it on its list of functions for the library.
- [x] **`escape_raw_string(io, text)` and `typemax(UInt64)`** are support functions, because the library does not have them. They are on the same list.
- [ ] **A marker that calls a function**, `_evaluate_splice(project, index, call::_MarkerCall)`. It calls a function with keywords whose names only
  the run knows, and Giulia has no such call. No function of a marker has a keyword, so the call throws a `MethodError` in Julia. The replacement
  throws one too. Giulia did not take the replacement in a run yet.
- [x] **`replace`, `split`, `findfirst` and the other functions with a pattern, and `SubstitutionString`** are in Giulia 046972585. The converter
  needed no change for them. Trial texts and the tests of the sample pass.
- [x] **A found group in a text**, such as `string(found[1])`, an interpolation, and `join(found.captures, ",")`. The repair of fault 234 is in
  Giulia 046972585, so the converter writes these calls as they are.
- [x] **The complete tests of the converter with the newer Giulia** (2026-12-27, branch `converter-newer-giulia` at da5ff9ea4, Giulia b195412a4,
  which has the same files as 046972585). 2,511 checks pass, 1 failed and 3 have a mark with their reason. The run took 17 minutes with 2 cores and
  6 GB. The failed check expected that Giulia has no `stdout`. It uses the small library of the tests now, and it passes. The file
  `tool/converter/giulia-commit` names 046972585.
- [ ] The support functions for tuples, such as `is_before`, go away where a test shows that Giulia does not need them any more.
- [ ] The count of the platform tests with the newer Giulia.
- [ ] **One replacement for each definition, before the branch `kernel-tests-stop` lands.** Its files and those of `whole-executable` have three
  replacements of the same definitions: `_get_fault_count_bucket`, `_make_limit` and `_get_output_path_computations`. The converter refuses two
  replacements for one definition. A small check of the merged rules files found it, before the large count.

### The size of a part with a table of names

A table of names gives each name that a `.pred` file can use its type. With the first form of the table, the part `key press` had 33,503
definitions in place of 6,901. The cause was a row such as `XmlFile => File{XmlFileFormat}`. The part has a value of `File`, so the row stayed,
and it gave the XML format a value too. Then the code of this format came into the part, with its own types. Now a row stays only when each
type in its braces has a value in the part, and so does a value in the list of all file formats. The part has 6,972 definitions, counted with
b8b033388 on 2026-12-27. 170 of the 796 types and functions of the tables stay in it.

## 28. The methods of the whole editor that only stop

The session "WORKING: Giulia projectured" asked Giulia 408321fd8 for the whole editor on 2026-12-27, with the converter 6551bf173. Giulia took
31,009 of 31,277 definitions, and 177 methods only stop. This section has the forms for the general
converter, on the branch `converter-editor-forms`. A form counts only the methods whose first message it answers. A method can stop at a second
message after it, so the next trial of the whole editor gives the real count.

Giulia 046972585 frees some of the methods without a new form: `split` and `findall` with a pattern, `addenv` with a pair or a dictionary, and `stderr`.

- [ ] **The lines of a text**, `eachline(IOBuffer(text))`: 3 methods, in the guides, in the rules of `.gitignore` and in the time of the start.
- [ ] **A table with functions in its tuples**, `_JULIA_KEYWORD_SCAFFOLDS`: 2 methods. Each computation of the table gives its functions new
  types, so the check of the same content compares a tuple and a pair by their parts.
- [ ] **A computed regular expression**, `_ESCAPE_SEQUENCE_AT_START`: 1 method. `Regex` is one of the `fixed_types` of the editor.
- [ ] **A local function with the name of an earlier variable**: 1 method, the toggle of a row in a tree.
- [ ] **`wait` and `fetch` as a value**: 1 method, the end of a terminal.
- [ ] **A change of a place as the last value of a method of `setindex!`**: 1 method.
- [ ] **`isvalid(Char, number)` for a `UInt32`**: 1 method, the references in an XML text.
- [ ] **A part of a text for a field that can be `nothing`**: 1 method.
- [ ] **`write` of two values to the output of another value**: 1 method, the input of a terminal.
- [ ] **`contains` as a function of the library**: the constant `_COMPARISON_OPERATORS`.
- [ ] **`findfirst` of a dictionary and of a tuple with names**: 1 method. It gives the key, as in Julia.
- [ ] **A type from an expression**, `typeof(x)(text)` and `Base.typename(T).wrapper(values...)`: 3 methods. One of them is the general copy of each
  document. The constructor function of the list also takes the parts of an answer of a model and the lengths of a theme.
- [ ] **A call with names that only the run knows**, `draw(; names...)` with a list of pairs, a dictionary or an argument without a type: 6 methods.
  A type of the run with such names goes to the constructor function with names.
- [ ] **A type without its parameters**, `Base.unwrap_unionall(type)` and `type isa DataType`: 5 methods. Giulia has a `UnionAll` there.
- [ ] **Keywords in a loop and in a call of the same method**, `build_editor(document; keywords...)`: 1 method. 10 test sets of the platform stop there.
- [ ] **A default value that reads a type parameter without a value**, the constructors of `File`: 4 methods. In Julia, `File("a.json")` without a type
  in braces throws an `UndefVarError`, and the form does the same. This is also a gap of the editor, because the default value of `content` reads `F`.
- [ ] **`write` of bytes, of an `Int32` and of a `Vector{Float32}`**: 1 method, the records of the search by meaning.
- [ ] **Three functions that ask Julia for a list of types or methods**: 3 methods. The converter computes their values, by the rules of the editor.
- [ ] **Small forms of the library**, 1 or 2 methods each: `@boundscheck` and `@simd`, `@view`, `@__DIR__`, `eachindex` of a text and of two lists, `ntuple`
  with a place, `fieldnames` of a type with parameters, the parameter of a `Val`, `minimum` over `zip`, and `startswith(text)` with one value.
- [ ] **A closure for each count of arguments**, `(_...) -> inner`: 1 method, the press of a widget with parts that no part answers.
- [ ] **Small functions of Julia that the library of Giulia does not have**, 1 method each: `round` with `sigdigits`, `tryparse` of a `Bool`, `expanduser`,
  `Libc.strerror`, and `tempname` with `cleanup = false`. `Sys.username` needs a newer Giulia, because the library has it since 444945075.

**A tuple of a call in a list of tuples has no form here.** Five methods of the layout of a graph stop at `Tuple{Int,Int}[_border_point(…), …]`.
The branch `own-convert` of Giulia changes such a tuple at its place (0092aeff4), so the converter needs nothing. A first form with a support
function was written and taken out again on 2026-12-27. When that branch is on `main` of Giulia, add a sample of such a list to the tests.

Without a form: `LOADABLE_STANDARD_LIBRARIES`, whose values are package names of `Base.PkgId`, and the constructor `_GuideSection` with a text of an
abstract type.

**The tests of these forms.** At 3ca63f215, the part `forms` of the sample passes in Giulia 046972585 with 69 of 69 test sets, and the short tests
have no failure. The forms answer the first message of about 53 of the 177 methods. Giulia 046972585 frees about 9 more.

**Four faults that only the run shows.** I compared the problems of the third platform run with the forms and the replacements on 2026-12-27:

- [x] **A tuple with names at a place of an open list**, `appearance.themes[type] = (theme = theme, scaled = scaled)`. The form for a tuple did not know the message
  for a tuple with names. This is `set_theme!`, which stopped 230 test sets. The replacement for it was only in the rules of the application.
- [x] **The copy of a document asked for the fields of a type without its parameters.** Giulia gives no names of such fields in the run. The replacement
  `copy_fields_by_kind` now counts the declared types of the document. 10 test sets stopped there.
- [x] **`String.(values)` for an empty list** gave a `Vector{Nothing}`, and `BuildCommandTask` needs a `Vector{String}`. 9 test sets stopped there. The
  function or the type now says the type of the list. Julia gives a `Vector{Any}` when it does not know the types of the values, so the types differ in this case.
- [x] **The call of a type parameter**, `get_file_format(::File{F}) where {F} = F()`. Giulia takes `F()` only when it knows `F` before the run. 23 test sets
  stopped there. The code now tests the type and calls `make_from_values`. This form also reaches `make_insertion_document` and
  `insert_document_operation`, and the replacement of `get_file_format` in the rules of the application is not necessary. `_make_limit` calls a type
  of a number, so it keeps its replacement.

**Ranges of `Float64`.** Three groups of settings of the editor and the tests have a range such as `0.1:0.05:1.0`, and about 10 test sets stopped there. The
library of Giulia has only ranges of `Int` and `Char`, and a range of `Float64` is not planned there now. So the support functions of the converter have the type
`FractionRange` with the results of Julia.

**Seven more forms for tests of the platform.** At 94eb2f03b the converter refused 147 test sets of the platform. With
these forms it takes 70 of them, and 77 stay refused (choices of the assistant):

- **A local name of a module**, such as `tools = ProjecturedKernel.ToolModule`. The module stands in each place of the name. This is a step on
  the form of the method before the converter reads it, so no other part of the converter knows a module as a value.
- **`===` as a value**, such as `map(===, items, others)`: a closure.
- **A `break` in a loop over two lists**: a variable that the outer loop asks.
- **A literal command**, such as `` `git add $path` ``. Giulia has them since 046972585.
- **`issetequal`, `allequal`, `diff`, `countlines` and `setdiff` with three lists**: support functions.
- **`a ⊇ b`**: `issubset(b, a)`.
- **The question whether a package is loaded**, `any(id -> id.name == "X", keys(Base.loaded_modules))`: the converter answers whether the program has
  the package. A program of Giulia loads no package later, so the answer does not change in the run.

**Four forms for the new conversions of Giulia.** With the local branch `own-convert` (9a744b3c4), Giulia converts the values of lists, results
and fields before the run, and it refuses nine methods of the editor that it took before. The converter has a form for each of the four
messages. They are in the table of the messages in the converter guide. The sample program checks them only with the texts of the messages, because
`own-convert` is not on `main` of Giulia. A question to that Giulia with small texts passed for each form. If `own-convert` can take the old texts
again before its land, the forms go away in one step when it is on `main`.

The trial in the real program found two faults in these forms, and both are repaired:

- **A tuple for elements of lists**, such as `(paths[i], names[i]) = …`, takes its parts one by one only at that place. A loop such as
  `for (a, b) in rows` keeps its form.
- **A value that can be `nothing`** opens only for the field whose type is in the message. The converter compares the text of the type. Before the
  repair, a type that the converter did not know became `Any`, and another argument was opened.

Three more faults came from the trial and from the fourth run of the platform tests, and all three are repaired:

- **The type of an empty list.** A list with two `for`, whose rule reads variables with an open type, had an unknown type, so an empty list stopped
  the program. Each graph without a saved place stopped for this reason. Julia knows the type, but the converter counted the inner rule twice. It now
  compares the closures of the rules by name, so an empty list keeps the type that Julia gives it.
- **The declaration `outside_effect`** stood behind the first value of an early variable, and Giulia takes it only at the start of the body. This left
  out 5 test sets of the platform.
- **The wait for a program.** The support function `wait_for_open_value` took no program and no type of the editor with its own `wait`, such as
  `LocalProcess`. The task that waits for the end of a program stopped with an error, so nobody heard of the end, and a group of tasks waited for
  ever. This is the cause of most of the 46 test sets that end by time. The function takes a program now, and the converter writes a test of the
  type before it for each type of the editor with its own `wait`.

The hash of a definition with a literal command changed with the form for commands, so two replacements of SDL have a new hash.

Two forms are new after the fourth run: a list over two sources with a condition (2 test sets), and a check with an option, `@test a ≈ b rtol = 1e-3`
(1 test set).

`test_object_to_widget` waits for a repair of the test. The test and the example `ObjectToWidgetProjectionExample.jl` call `is_form_record`, and
neither of them imports it. Julia does not reach the call, so the test passes there. The repair is one name in two `using` lines, and it changes a
file of the editor, so the user decides.

The converter still refuses the test sets with `@test_logs`, `@allocated`, `@eval`, a matrix, and a closure with keywords
that the program gives to another function.

**The fourth run of the platform tests** (2026-12-28 02:01, converter and rules c0ee16cac, Giulia 046972585): 596 of 1,474 test sets pass. The third
run had 387. Each test set of the third run that has a name in the answer still passes. 27 of the new ones run only because of the new forms. The run
tried only a part of the 55 stopped methods again, because each try runs the tests and takes about a minute.

| Outcome | Test sets |
|---|---:|
| pass | 596 |
| stop at `get_theme_place`, which asks for the module of a type | 261 |
| stop at the values of a theme, a tuple with names that only the run knows | 227 |
| stop at another method that has no text | 142 |
| stop at another gap of the language or of the library | 90 |
| end by time | 46 |
| not in the program: the converter or Giulia refuses the test | 112 |

The rules of the application window have a replacement for the first two causes and for 7 more methods that stop tests. The rules of the platform tests
take the same file of replacements next, so nobody writes them a second time.

**A proposal for the log (not decided, and not built).** The largest group of the 77 test sets is the log: 14 test sets use `@test_logs`, and 3 use
`global_logger`. The converter leaves out all 115 lines such as `@warn` of the editor. So the page of the messages in the editor also stays empty in
Giulia. Giulia has `stderr` now, so the reason in the converter guide is no longer true. The proposal has three parts:

- Giulia gets `AbstractLogger`, `ConsoleLogger`, `global_logger` and `with_logger` with the meaning of Julia. The editor extends four functions of
  them for its own logger, in `source/platform/log/MessageLogCapture.jl`.
- The converter writes a line such as `@warn "text" value` as a call that asks the logger first. So a line that nobody reads computes no value, as in
  Julia.
- `@test_logs` becomes a logger that keeps the messages, and a check of the kept messages.

The user decides whether the first part belongs to the library of Giulia or to the support functions of the converter. The store of the global logger is
a value that the program changes, so it needs a start constant, and a new start constant also needs the word of the user.

**The fifth run of the platform tests** (2026-12-28 04:25, converter and rules e64030bf6, Giulia 046972585): 972 of 1,474 test sets pass. 380 stop or
fail, 58 are blocked, and 64 are not in the program. Two test sets of the fourth run are lost, because the rules of the tests miss `FloatRange`.
The run had no commit with the repair of the waits. Its time limit cut the last pass, so 17 methods with an error got a body that only stops by hand.

| Cause | Test sets | Who |
|---|---:|---|
| end by time, most of them at a wait for a program | 66 | repaired in 4deb1e0f8 |
| a tuple in an open place: `typeof`, a type parameter, `map` over its names | 35 | the language, part 6.2b |
| the menu of a part: `OpenContextMenuOperation` | 30 | the rules |
| a tuple with open parts in a `Dict` with an exact tuple type | 30 | the library: `make_item` |
| the fields of a type that leaves a type parameter open | 23 | the language |
| a count of memory | 22 | the language |
| the limits of the settings: `FloatRange` | 21 | the rules |
| the log | 21 | a decision of the user |
| `UndoBuffer` with one value | 15 | repaired in the rules |
| a module as a value | 14 | the language |
| a list with values of different types | 13 | repaired in 82f2a7e74 |
| a call of a function value with keywords | 10 | the language |
| the calls of a marker | 9 | the rules |

**The fifth run needs one step by hand** (fault 268 of Giulia). Giulia writes the file `numbers` of a program and does not read a line of it that has a
type such as `Val{Symbol("test-book")}`, because it takes the `)` in the text for the end of the types. The run takes such lines out before the
program goes into the store. The method stays and gets a new number. The step goes away with the repair in Giulia.

**The platform tests that check something that Giulia does not have (the user decides).** Until then, each of them counts as not passed. A program of
Giulia does not get new methods while it runs, and it has no `eval`. It also has no `macroexpand`: Julia expands the macros before the conversion.

| Test set (under `test/platform/`) | What has no meaning | The rest of the test set |
|---|---|---|
| `test_assistant_api`: a loaded package offers names to the assistant | a package that loads later adds a method | none |
| `test_assistant_api`: a loaded package tells the model about its names | a package that loads later adds a method | none |
| `test_file_format`: an extension that two formats declare is an error that names both | the second format gets its method during the test | the error can have a check with a method in the test file |
| `test_file_format`: a format of a later world stops no search of an older world | a world of methods | none |
| `test_widget_action`: a callback newer than the loop that presses it still runs | a function that is newer than the loop | none |
| `test_insertion_choices`: a field keeps the kinds that it offers until the loaded code changes | one check of four steps: a new method ends the kept list | normal checks |
| `test_pred_file`: one read lists the loaded modules once, and finds a type that the read loads | a type that is newer than the read, two checks | normal checks |
| `test_clipboard`, the check of the code that a copy gives | the code of the clipboard runs with `eval`, one check | normal checks |
| `test_settings`: a declaration that breaks a rule is an error that names it | the error of the macro `@settings` | none |
| `test_content_view_declaration`: a declaration that names a field of the content again is an error | the error of the macro `@content_view` | none |
| `test_theme`: a string before a field is its docstring | the error of the macro `@theme`, the last check | normal checks |
| `test_platform_layering`, `test_platform_slice_edges`, `test_widget_printer_projection`, `test_widget_gap_role` | they read the Julia source files, which Julia already checks | none |

The user decides about the last row with the others. Without it, 6 test sets have no meaning as a whole, and 5 have some checks with no meaning. The proposal: the 6 are out of the goal, and the 5 run without
these checks. Two more test sets add a method with `@eval`, but only as a tool: `test_marker_language` (nested calls) and `test_widget_icon`. A
replacement gives them the same method as a part of the program, so all of their checks stay.

**A count of memory is a gap of the language, and not a test with no meaning.** 11 test sets read `@allocated` or `Base.gc_live_bytes`: the fonts (3),
the walk and the reflection of a document (2), the sync of a large collection, the folding, the text on the screen, and the explorer (3). A program
of Giulia also uses memory, so these checks have a meaning when Giulia can count it.

**What waits for the library or the language of Giulia**, by the first message of each method. The coordinator brings this list to the user:

| Function or type | Methods | Place in the editor |
|---|---:|---|
| Dates: `DateTime`, `Date`, `UTM`, the periods, `Dates.format` | 5 | the time axis of a chart |
| `nonmissingtype` | 2 | the filter text and the counts of a column |
| `AbstractVector` as a value | 2 | an arranged projection. The rules of the editor have two replacements until Giulia has it. |
| `range` with `length` | 1 | the samples of a function in a chart |
| `first:last` of two `Int32` | 1 | the keys of SDL |
| `atexit` | 1 | the end of the terminals |
| `global_logger` | 1 | the message log |
| `isprint` | 1 | a key in a reference |
| `Base.Fix1` and `Base.Fix2` | 1 | a comparison in a filter |
| `applicable` of a function value of the run | 1 | a button of a task |

**The tests that ask a module as a value**: 15 test sets of the fifth run. Six are tests of the assistant, which collects the names that a model can
call in Julia code. The names that the assistant offers in the binary are a question of their own for the user. Four read the source files, in the
table above. `test_layout_rules` and `test_about_page_to_syntax` have replacements. `test_interface_api` reads docstrings of functions, which the
program does not have. `test_held_memory` counts the bytes of a module. `test_task_group_verbs` stops at its last part, which asks a module for a
name that only the run knows, so it stays open.

**Tuples with open parts** in a place with an exact type, such as an entry of a `Dict`: 30 test sets. The branch `own-convert` of Giulia takes them,
as a sample with 4 tests showed. So the converter has no form for them.

**Forms after the fifth run**, from the small causes. Each one has a sample in the tests of the converter:

| Form | Test sets that it answers |
|---|---|
| the bytes of a text or a list, `Vector{UInt8}(value)`. The text gave its characters, which was a wrong result. | terminal, links |
| `push!(list, :a => x)` for a list of pairs with an open type | the save of an assistant |
| a variable of an inner scope with the name of a function that the method calls outside of this scope | layout list, images |
| a local name of a type, `Tag = PlainTag` | images |
| a variable that a local function shares, before the code around it gives the first value | window shell, explorer |
| `end` or `begin` in an index that needs lines or a closure | explorer |
| `map` over a tuple with names that only the run knows | a held file in a tuple |
| `something(list...)`, `values[[1, 3]]` of a tuple, a list of pairs with functions | pane, size range, routed gesture, table |
| `fetch` for a value with an open type | background work |
| a test that only calls another test function | part click |
| the library: `setdiff`, `intersect`, `count` of a text, `Set` of a tuple or a range, `readline`, `chmod`, `isapprox` of lists, `pair[1]`, a list of texts of two types | about 15 test sets that did not run |
| `wait` of a program whose type only the run knows | about 60 test sets that ended by their time limit |
| `@test a == b == f()` runs each part before the first comparison. The text stopped at the first comparison that is `false`, which was a wrong result. | tree of documents |

**Why 66 test sets of the fifth run ended by their time limit.** About 60 had one cause: `wait` of a process had no form. The error ended only the
task in the background, and the test waited for its result to the limit. In the kept program of the fifth run, 5 of 15 of these test sets pass with the
form, and the others stop later at another cause of this list. Six are slow in Giulia: they need more than the 1 s of a test.
`test_letter_match` compares 100,000 texts. `test_drag_tracking`, `test_pane_rename`, `test_roster_table`, `test_widget_table_cell_order` and a zoom
tab of an image draw many frames.

**Why a constant with a computed value must be a constant in Giulia.** The converter wrote about 330 constants of the platform program as functions,
because Giulia had no form for a value that the start computes. Each use made the value again. This was 37 % of the time of a draw, and
`palette === RADIX_PALETTE` was `false`. Giulia 41dedcc6d has the form `const NAME::Type = value`, and the branch `converter-constants` uses it.

**One stop text has two cases.** The text is "a type parameter as a type, when its value is a tuple in the place of an open type". When the type
parameter has the value `NamedTuple`, Giulia 046972585 passes it. This is the case of at least 208 of the 213 test sets of the third run. When a
type parameter gets its value from a tuple in the run, as in `name => value` and `Some(value)`, the run still ends. Part 6.2b of the values of
Giulia gives it. The converter has no form for it. The rules of the editor have replacements for single methods, and they go away with 6.2b.

**Replacements that can go away with the group commit 328693f8b of Giulia.** It is not on `main` of Giulia yet. "Giulia executable" compared small
programs with the text of the converter against Julia.

- Not necessary with it: `make_theme_values_field`, the struct `UntrackedCell`, and the method of `getindex` for an `UntrackedCell{NamedTuple}`.
- Try the original text: `set_theme!`, `_get_output_path_computations`, `_map_folded_offset`, `_map_unfolded_offset`, and the `open_value` around the
  tuple in `_write_background_answers!`. The loop with an index there stays, because `zip` of four open values stops.
- Still necessary: `OpenContextMenuOperation(layers, source, point)`, `map_operation_position(::OpenTooltipOperation, move)`, `_with_path_cells` and
  `_find_target_place`.

**A list whose rows have different types.** Giulia takes the type of the first row for a list without a written type. So three constants with
the cases of a test (`_CONTRAST_RULES`, `_URL_CASES`, `_OPP_REPL_GROUP_CASES`) left the platform program in the fifth and the sixth run. The
converter reads the literals in the rows and writes the type that Julia gives the elements, such as `Tuple{String,Any}[…]`. Rows with names
whose parts have different types get the type `NamedTuple`, because Giulia has no text for a type with only the names. A list of pairs or
tuples counts `==(true)` and `contains("a")` as a function now, as it did with `() -> 1`: the test `test_roster_program` needs this.

**The sixth run, 2026-12-28** (converter and rules 5b34b3526): 1,183 of the 1,485 test sets of the platform pass in Giulia 41dedcc6d, 223 fail, and 79
are not in the program. The run took 1 h 28 min with 2 cores. The runs of single sets after it used the store of
this run, and a store always uses its own server, so they ran in 41dedcc6d too. `main` has 11 new test sets since the fifth run, so the count of all
sets is higher.

| Cause of a failing set | Test sets |
|---|---|
| a tuple in an open place | 53 |
| the fields of a type with an open parameter | 34 |
| the names that the assistant offers, `_collect_surface_packages` | 18 |
| repaired after the run, and passed in the kept store | 32 |
| an array of values with different types, which only the run knows | 12 |
| the time limit of 1 s, and no other cause | 12 |
| `atexit`, the count of the held memory, `String` of bytes | 6 for each |
| the log, `with_logger` | 5 |
| the fields of a closure, which `walk_document` asks | 5 |
| the table of the gestures of `PaneTree`, which Julia makes once, and the program at each read | 1 |
| the help, which holds texts in place of types | 3 |
| the parts of an own list that only the run knows, `kept, moved = tabs` | 3 |
| a check that has the mark "broken" and passes in Giulia | 3 |
| the fields of a type value, which `walk_document` asks | 3 |

The rest are causes with one or two sets.

| Cause of a set that is not in the program | Test sets |
|---|---|
| `@test_logs` | 14 |
| `eval`, code or a macro as a value | 13 |
| `@allocated`, `gc_live_bytes` | 9 |
| `sizeof` of a type | 5 |
| keywords or a list in the call of a value | 5 |
| a module as a value | 4 |
| `range`, `rand` | 4 |
| a matrix | 3 |
| `global_logger` | 3 |
| other causes, with one or two sets each | 19 |

**A stop inside of a `catch` looks like a wrong answer.** Three checks of the sixth run gave another value than Julia, and the cause was a method
without a text: the editor or the test catches its error. The fault records of the editor name this method. So look there first when a check of
a part with a feed or with a load gives a wrong answer.

**The walk of the documents opens a type.** `walk_document` takes the fields of each value. In Julia, it visits 89 to 164 inner objects below one type
value, such as `TypeName` and `TypeVar`. PROPOSAL: a type value is a leaf of the walk. The user decides. The time of one search for a text that is not
there, in stock Julia, the best of 15 runs:

| Document | Nodes now | Nodes with the proposal | Search now | Search with the proposal |
|---|---|---|---|---|
| the document of a test window, with no type value | 1,237 | 1,237 | 1.3 ms | 1.5 ms |
| the first content of the explorer, with no type value | 1,339 | 1,339 | 1.4 ms | 1.5 ms |
| the help tree of all document types | 40,001 | 11,195 | 51 ms | 9 ms |

The first two rows visit the same nodes, so their difference is the noise of the measure.

**Two constants that the program must make once.** Two test sets compare a value with `EMPTY_STREAM_WINDOW` and with `COMMAND_PALETTE_GESTURE` by `===`.
As functions, the constants gave a new value at each read, so a comparison gave false. The rules of the platform tests have them as start constants
now, on the trial branch. They add about 1 µs to the start: 0.65 µs and 0.54 µs of processor time, from `giulia profile` over 100,000 values in each
run, with 1 core. No code of the editor compares them, so the program itself gives the same result without these rows. The table of the
gestures of a type has no name in Julia, because `@gestures` makes it with `gensym`. A start constant for it needs a new mechanism, so it is not
built.

**The parts of an own list that only the run knows (fault 267 of Giulia).** Three test sets wait for it. The code is `kept, moved = tabs` and
`f(steps...)`, where the value is open and its type has an own `iterate`. A `for` over the same value works. This program shows it, and only
`test_walk` passes in 41dedcc6d:

```julia
struct Shelf
    items::Vector{Any}
end

function Base.iterate(shelf::Shelf, place::Int)::Any
    if place > length(shelf.items)
        return nothing
    end
    return (shelf.items[place], place + 1)
end

function Base.iterate(shelf::Shelf)::Any
    return iterate(shelf, 1)
end

function open_shelf()::Any
    return Shelf(Any[1, 2])
end

function count_values(values...)::Int
    return length(values)
end

# A `for` over the open value works.
function test_walk()::Bool
    count = 0
    for item in open_shelf()
        count = count + 1
    end
    return count == 2
end

# Julia gives 1 and 2.
function test_take_apart()::Bool
    first_item, second_item = open_shelf()
    return first_item === 1 && second_item === 2
end

# Julia gives 2.
function test_pass_parts()::Bool
    return count_values(open_shelf()...) == 2
end
```

**The comparison with a literal.** The converter writes `==("done")` as a function value that takes the comparison of the library for an open value. It
finds this method by its operator, `==(Any)`, and not by the name of a function.

**The seventh run, 2026-12-28** (converter and rules 868c7e000, a local trial of Giulia ae508df24): **1,302 of the 1,485** test sets of the platform pass, 108
fail, and 75 are not in the program. The run took 53 minutes with 2 cores, and its peak of memory was 16.0 GB. The load of the program into the store took
302 s, against 766 s in the sixth run, and no line of the file `numbers` had to go (fault 268). The trial holds three branches that are not on `main` of
Giulia: `two-types-and-ranges` 849c105d8, `fields-of-open-types` 2d97bf05d and `symbols-and-own-lists` ef31cd7e7. Each test had a limit of 40 s.

| Cause of a failing set | Test sets |
|---|---|
| the names that the assistant offers, `_collect_surface_packages` | 18 |
| `fieldnames` of a tuple: "the parts of Tuple{Int64, Int64} have numbers and no names" | 13 |
| `String` of bytes | 7 |
| the log, `with_logger` | 7 |
| `atexit`, the count of the held memory, the fields of a closure | 6 for each |
| the comparison of a filter, whose replacement was deleted before this run | 5 |
| the fields of a type value, which `walk_document` asks | 4 |
| a call with a `Val` that only the run knows, such as `Val{:filter_collection!}` | 4 |
| the parts of an own list, a check that has the mark "broken" and passes, the help, `_check_tool_theme` with the keywords of a value | 3 for each |
| `deepcopy` of a value, `load_standard_library!`, `@allocated` in a function of the tests | 2 for each |
| other causes | 14 |

- **The branches of Giulia repaired most of their sets.** 33 of the 49 sets with a tuple in an open place pass now, and 13 stop later at `fieldnames` of a
  tuple. In Julia, the names are the numbers 1 and 2, and `getfield` takes them. Of the 34 sets with the fields of a type with an open parameter, 26 pass.
  All 12 sets with an array of values with different types pass.
- **Two sets passed before and fail now.** `test_arrangement_filter_language` needed the replacement of `_get_comparison`: `Base.Fix2` is `Fix{2}` in
  Julia, which the converter did not know. The converter now writes `Fix1` and `Fix2` for these types when the library of Giulia has them. `Fix1` is in the
  library of `two-types-and-ranges` and not in 41dedcc6d, so the replacement goes away when the fixed commit has it.
- **The other set is not stable because of the shell of the system, and not because of Giulia.** `test_task_work_item_a_task_alone…` starts
  `sh -c "sleep 30"` and stops it at once. `dash` holds the signal 2 back while it starts a program. If the signal comes in this time, about 0.2 to 0.5 ms
  after the start, `sleep` does not get it, and `dash` waits for the end of `sleep`. A Python program without Giulia shows the same: 22 of 500 shells lived
  on after a signal 0.3 ms after the start. A second signal ended all 22. With `exec sleep 30`, 0 of 960 lived on. So the test needs `exec sleep 30`, as two
  tests of `AgentTerminalTest.jl` have it. The user approved this change on 2026-12-28. The branch `task-stop-shell` has it.
- **12 of the 13 sets with `fieldnames` of a tuple stop in `_walk_document!`,** at the loop over `walk.order(obj, fieldnames(typeof(obj)))`. The other one is
  `test_undo_buffer_the_natural_renderer…`. It stops at a loop directly over `fieldnames(typeof(iomap))` in `_has_iomap` of `UndoBufferTest.jl`.
- **18 sets need more than 1 s**, and 15 of them pass. Three need more than 1 s of processor time: `test_task_group_table` (3.8 s, 12.1 s with its waits),
  `test_widget_table_cell_order` (3.8 s) and `test_letter_match` (2.1 s). The others wait for a program or for a change of a file. All sets
  together need 44 s of processor time.

**The joined trial, 2026-12-28** (Giulia 8544676dd: ae508df24 with `symbols-and-own-lists` 24cbb69f0 and `names-of-tuple-parts` 8624d2f76). The whole
program of the seventh run loads with 0 errors in 299 s, and 22 test sets ran there with 12 changed functions of the converter f51c736db.

- **A number as the name of a part works.** 12 of the 13 sets of `fieldnames` go through the walk now. For that, `getfield` and `isdefined` lost the
  `::Symbol` that the converter wrote for each name that only the run knows. It writes it only when Giulia asks again.
- **The three sets of fault 267 pass**, 3 of the 12 sets pass completely, and 3 of the 5 sets with the comparison of a filter pass with no replacement.
- **`isassigned` was the next stop of 6 window sets.** Giulia has it only for a `Vector`. A support function has it for each array now. With it, these 6 sets
  stop where a seventh one stops: at the fields of `UnionAll`. `walk_document` goes into a type that a document holds as a value. In Julia this walk goes
  into `var` and `body` of the type. The user decided on 2026-12-28 that a type is one value, and that a text matches a type by its name, such as `Int64`.
  It is on `main` since 2026-12-28 (70dedb902). A search in the help tree finds the same matches with 7,922 visits in place of 25,607, in 13 ms in place of 44 ms.
  The same form gives the same five texts in Giulia.
- **The other stops:** the fields of a closure (3 sets), `group_collection!` (1), and a loop directly over `fieldnames` (1).

**The names for the assistant are data, approved by the user on 2026-12-28.** 18 test sets stop where the tools ask Julia for its packages, the names of each
module and the docstrings. The way: Julia writes them one time, when the program is written, and the program answers from this text.

- [ ] `ToolNames.jl` has the text and the functions that read it, and `ToolReplacements.gl` has 14 replacements of the tools. Both are on the trial branch
  `kernel-names-trial`, because they need the rules of the platform tests.
- [x] `tool-names-tests.jl` compares the table with Julia: the modules, the names, the kind of each value, each docstring, the fields of a type with no
  docstring, and the names that the marks offer.
- [x] The 18 sets run in Giulia 26679f6fe: 17 pass. 10 pass with the table alone. 7 more need the replacement of `stream_turn` on the trial branch: the
  scripted model waits without a random part, because the converter refused `rand`, and no test asks for one. The last set runs new code
  (`run_julia_code!`), so it stays on the list.
- [ ] The replacements of `make_editor_api` and of `make_application_system` in the rules of the executable go away, because the program has the names now.

**A type as a value in a table of projections.** Giulia refuses `Type` as a value, and takes its three kinds `DataType`, `UnionAll` and `Union`. So the
replacement of `ObjectToSyntax` has a row for each kind. Without these rows, a type printed as an object with all its fields, and
`test_object_field_to_syntax` stopped at them. With the walk that takes a type as one value and with these rows, no set of the trial asks for the fields of a type. 9 sets
stop at the fields of a closure. The user decided on 2026-12-28 that Giulia gives the variables of a closure as its fields, so the walk stays as it is
for a function.

**The fields of a closure, 2026-12-28** (the branch `fields-of-closures` 3c6b0d529 of Giulia, joined with 26679f6fe). 17 sets ran whose first or next stop was a
closure, and 14 pass: 7 sets of the window, the saved user interface, both dashboards of the explorer, the round trip of the assistant, both sets of the
settings, one set of the task pages. No set asks for a variable that changes after the closure was made.

- [ ] Two sets of the navigator stop at `nameof(typeof(f))` of a closure, because the editor shows a closure as an object with the name of its type. Julia
  gives a made name there. The session of `fields-of-closures` has the text.
- [ ] `test_task_pages` needs a text for `_collect_stream_line_starts` of the test, `cumsum([0; sizeof.(readlines(path)) .+ 1])[1:(end - 1)]`.

### The platform sets that are not in the program, 2026-12-28

75 of the 1,485 platform sets of the seventh run have no text that Giulia accepts, so they never ran. The first reason of each:

| Sets | First reason | Who decides or repairs |
| --- | --- | --- |
| about 17 | `@test_logs`, or a logger of the test | done on `converter-log`: 16 of them pass |
| about 14 | `@allocated`, `gc_live_bytes`, `sizeof` | the user, with the count of the memory |
| about 13 | `code_typed`, `eval`, a macro at run time | these sets stay on the list |
| 5 | keywords of a closure | the branch of Giulia with keywords of functions |
| 4 | a module as a value, and two of them read source files | the user |
| 3 | a matrix | open |
| 2 | `range` | the next fixed commit has it |
| 2 | `rand` | the converter: it did not know that Giulia has `rand` |
| 4 | one each: `hardlink`, `process_signaled`, `is_form_record`, a default of a theme | open |

The other sets needed a form of the converter. The log is the largest cause in the whole suite: with the sets that run and stop at `with_logger`, it holds
about 24 sets back. 12 more sets wait for `typeof(f)` in the head of a method, for the keywords of a value, or for both.

**Three new forms**, each with a sample that Giulia 41dedcc6d ran:

- [x] **A closure with any number of arguments**, `(parts...) -> value`: Giulia refuses it. The support type `ArgumentGatherer` holds a closure with one
  argument, the tuple of all arguments, and a call of the value gives the arguments to it.
- [x] **A local function with `::Type{T}` and `where {T}`** gets `T::Type`, and a list `T[]` in it is made with the type at run time.
- [x] **A call with a point and with keywords**, `f.(a, b; key = value)`, is a loop that gives the keywords to each call.

`map` over a value that has its own `iterate`, such as a chain of items, is not a form. A support method `map(change, items)` for each value took the calls
with a named tuple too, and 11 functions of the editor were refused. Julia has this method in its library, so it belongs into the library of Giulia, where
the compiler can choose between the forms. `test_widget_toolbar` waits for it.

In the trial, the set of the arrowhead passes with these forms.

- [x] `test_widget_tab_strip` and `test_task_pages` run in Giulia and pass.
- [x] `test_widget_text_fit` passes with the repair of fault 278: a closure `(::Any) -> …` with two statements in a call with one line for each argument
  did not read back.
- [x] **A loop over the names of a value that can be a tuple**, `for name in fieldnames(typeof(value))`, gets a variable for the names (7bd3f94b4). Giulia gives
  the numbers 1 and 2 as the names of a tuple, so the type of the names is open. All 78 sample sets of the converter pass with this form.

**The joined commit of the third land, 2026-12-28** (Giulia d4e2b01fb with `fields-of-closures` and the limit of 40 s). The whole program loads with 0 errors in
348 s. 21 sets ran there again, and 18 pass. The three sets of fault 275 end with the right `TypeError` in place of the signal 11 with the old text of the
editor, and they pass with the new text. Both sets of the assistant that waited 30 s, `test_assistant_wake_…`, pass with the newer text of the program.

The later tip bbde8e26e of that land gives the same results: 0 errors at the load (374 s), and 20 of 22 sets pass with the two replacements below.

- [x] `test_appearance_tab` passes. A preset of a theme is the type itself, `"Plain" => FaultTheme`, and the tab calls it with no argument. Giulia has no call
  of a type that only the run knows, so two replacements on the trial branch write `() -> FaultTheme()`.
- [x] `test_undo_buffer_the_natural_renderer…` passes. `_has_iomap` of the test walks into a list as if it were a struct. In Julia this walk goes into the memory
  of the list and never to an item, so the replacement gives `false` for a list and for a dictionary.
- [ ] Two sets of the navigator wait for `nameof(typeof(f))` of a closure.

**What the replacements wait for, 2026-12-28.** The rules of the whole program and of the platform tests have 245 replacements and added methods on the trial
branch 0bcfbc3b6. The count goes by the first reason that the comment of a replacement names:

| Replacements | Lines | What Giulia lacks |
| ---: | ---: | --- |
| 31 | 414 | a type that only the run knows: its call (15), `convert` to it (10), `K{V}` with an open `K` (6) |
| 23 | 761 | regular expressions |
| 15 | 168 | questions about methods: `methods`, `hasmethod`, `applicable`, `invoke`, `parentmodule` |
| 15 | 135 | dates |
| 13 | 135 | packages, modules and docstrings |
| 9 | 130 | a list of the types of the program |
| 7 | 79 | `ENV`, `Sys`, or the start of a program |
| 132 | | single reasons, or a comment that names no lack |

**The comments of some rows are old.** Giulia 046972585 already had `Regex`, `ENV`, `homedir`, `log10`, `eps`, `splice!`, `copyto!`, `empty` and `replace`. A trial
shows which replacements can go: the converter wrote its own text for each of the 163 replaced definitions of the platform program, and Giulia bbde8e26e
got these texts in the place of the replacements.

- 70 definitions have no text without a new form, and the checker of Giulia refuses 34 texts. Four structs and one constant did not run in the trial.
- 54 texts are accepted. 31 of them can go: the same 1,334 platform sets pass, set by set.
- 23 accepted texts must stay replacements. They call a type that only the run knows and stop there, or the converter leaves out a line of the log, or the text
  has a path of this computer, or the names for the assistant come from the table.

**The platform tests with Giulia bbde8e26e, 2026-12-28: 1,334 of 1,485 pass** (1,302 in the seventh run). The count comes from a `set` in the trial store: a change of the
core runs each set with an outside effect again.

### The work for the next fixed commit of Giulia

It starts when the coordinator of Giulia names the commit, in one branch with `converter-constants` and `converter-log`. `symbols-and-own-lists` is on `main` of Giulia. The commit
comes after `functions-and-keywords`, `macro-forms-next` with `selection-rows`, and `lists-in-brackets` with `names-of-function-types`, and with `library-log` when the user says yes.

- [x] `giulia-commit` names the new commit, 687ad5962. `FunctionSelector.jl` is gone, and `typeof(f)` stays in the head of a method. The keywords of a closure and of a local
  function stay too, also in the call of a value.
- [x] The forms of e9a52222a are gone (`:converted_tuple`, `:converted_part`, `:absent_value`, `convert_value`), except `_count_wtree_rows_before` (fault 259) and the field
  `vector::AbstractVector` of `InsertDataFrameColumnOperation` (fault 266). Each place with a type calls `convert` now (decision 281 of Giulia). So the constructor of a struct with
  lists of pairs, the forms for a pair in `push!`, and the empty dictionary of another type are gone too. Two forms stay: Giulia converts no part of a list with `...`, and no part of a
  tuple with names.
- [ ] The replacements for `Fix1` and `range` go, and the form for the keywords of a closure.
- [ ] `AppearanceToWidget.jl` and `AppearancePartToWidget.jl` keep closures with keywords in a tuple with names, and call `controls.button("a", 1; tooltip = "t")` where only the
  run knows `controls`. "Giulia converter" tested this on Giulia 8fa625f49: the run stops at the read of the part, "the value is a tuple with names; test it with `isa NamedTuple`
  before the use of its part button". Look whether the fixed commit reads the part. If it does not, the coordinator gets the small program first, because Julia needs no test there.
- [ ] `fieldnames` and `propertynames` of a closure with keywords end the run, so a walk through the fields of each value stops there. Look whether a set of the editor does this.
- [x] A keyword of a library function keeps its name: `range(first, last; length = n)`. The converter wrote `length_2`, the name of a reserved word in the program.
- [x] A support function of the converter never has the name of a helper of the library. The library of `own-append-and-float-ranges` has a `find_common_multiple` and a
  `join_parts` for its ranges. With the same name, the converter lost its form for `[a; b]` without a message. Now this is an error at the start of a run.
- [x] `FractionRange` in `NumberFunctions.gl` and `prepend!` in `ListFunctions.gl` are gone, because the library has both.
- [ ] These 31 replacements go. They are on the trial branch, and "Giulia projectured" has them in the rules of the executable:
  - `EditorReplacements.gl`: `ImmutableSet iterate`, `ImmutableTable iterate`, `_constrain_field`, `_get_fault_count_bucket`, `_get_output_path_computations`, `_has_syntax_projection`, `_read_page_key`, `_scan_atomic!`
  - `WindowReplacements.gl`: `_camel_words`, `_compute_frame_part_measures`, `_format_fault_message`, `_format_fault_traceback`
  - `ApplicationReplacements.gl`: `_build_preparation_line`, `_cut_choice_note`, `_ends_with_semicolon`, `_find_domain_format`, `_find_node_children`, `_find_target_place`, `_format_json_path`, `_format_node_line`, `_map_folded_offset`, `_map_unfolded_offset`, `_push_icon_mark!`, `_stop_unused_folder_watch!`, `close_file_change_store!`, `get_document_title`, `get_setting_descriptions`, `make_theme_values_field`
- [ ] The same trial for the replacements of the file formats and of the JSON editor. The program of the platform tests does not have them.

### The log of Julia in Giulia, 2026-12-28

The user said yes to the log in the library of Giulia. Giulia has it on the local branch `library-log` (3273ae218): `log_message`, the loggers of `Base.CoreLogging`,
`global_logger` and `with_logger`. The branch `converter-log` has the form of the converter. It needs this library, so it joins only with the next fixed commit.

**What the converter writes:**

- `@warn "text" name = value` becomes a call of `log_message` with a function that makes the text and the values. Nobody calls the function when no logger takes the line. The
  keywords `_module`, `_group`, `_id`, `_file` and `_line` say where the line stands, as in Julia.
- `@test_logs patterns... code` becomes `check_logs`, a support function in `LogFunctions.gl`. The file has the `TestLogger` of the package `Test` too, with `maxlog`.
- A method of `min_enabled_level`, `shouldlog` and `catch_exceptions` gets the result type that the library asks for. A call of `handle_message` is a statement, because no
  code of Julia uses its value.
- A test or a start that can reach a change of the global logger gets `LOG_PLACE => make_log_place()`, as it gets the first value of a constant that changes.

**The trial.** Giulia bbde8e26e with `library-log` as a part of the program accepts all 127 definitions of the editor with a line of the log. 26 of 28 sets pass:

- All 16 platform sets that the log held back pass. None of them was in the program before. So 1,352 of the 1,485 platform sets pass: 1,334, two for the names of function types,
  and these 16.
- 7 of 9 kernel sets pass. The other two do not stop at the log: `test_agent_loop_the_round_cap…` needs `Base.loaded_modules`, and `test_code_execution_an_observer…` needs
  `Meta.parseall` and `eval`.
- Six sets of the program reach `global_logger(logger)` now and stop without a place for the log. The trial did not write the place for them, because it converts only the
  definitions with a line of the log. The real run must do it.

**Open:**

- [ ] The search for the reached constants finds the six sets, and they pass.
- [x] The sample of the converter has lines of the log. It passes in Julia and in Giulia 687ad5962.
- [x] The start of the program gives the place of the log, `LOG_PLACE`. The user agreed to this on 2026-12-28 at 18:48 (decision 295 of Giulia).
- [ ] Three replacements change with the log. `_report_on_console` and `install_message_log_capture!` go, and `_read_settings_values` gets its three lines of the log.
  The first one is done. The other two are in the rules of the executable of "Giulia projectured".

**The names of function types.** The branch `names-of-function-types` of Giulia (50ca39c1b) gives `nameof(typeof(f))` a name. Both navigator sets that waited for it pass, and
the 20 other sets of the last lands too.

### What holds the last platform sets back, 2026-12-28

The trial store has Giulia bbde8e26e with the names of function types, a limit of 40 s and the log. After the corrections below, **1,359 of the 1,485 platform sets pass**. The
remaining sets of the program, by cause:

| Sets | Cause | What repairs it |
| ---: | --- | --- |
| 7 | the scripted model of the assistant waits for an irregular time: `rand`, and `sleep` of a number whose type only the run knows | the library of Giulia has `rand`. `sleep` waits for Giulia |
| 3 | the assistant runs Julia code that the model wrote (`run_julia_code!`) | new code in a program that runs, which Giulia has only as a plan |
| 10 | the assistant asks for the list of the loaded packages (`_collect_surface_packages`) | the question about a module as a value. The 10 sets pass with an empty list |
| 7 | `String` of a `Vector{UInt8}` | `bytes-and-buffers` |
| 6 | `atexit`, for the programs of a terminal | the library of Giulia |
| 6 | `compute_held_memory` | the question about the count of the memory |
| 4 | the arrangement functions: `typeof(f)` in the head of `make_change`, with a list of values in the call | the next fixed commit, without `FunctionSelector.jl` |
| 3 | `_check_tool_theme`: the call of a value with keywords | the next fixed commit |
| 3 | a check with the mark `broken` passes (`feed_frame_guards`) | they stay as they are |
| 3 | the help holds the record `HelpType` in place of a type | the rules of the executable |
| 2 | `deepcopy` of a struct of the program | the library of Giulia |
| 2 | the fields of `Base.Condition` | open, the place is not known |
| 2 | a package that the program loads while it runs (`load_standard_library!`) | they stay on the list |
| 1 each | `invoke` with `Val{:type}` in the types; the choice between `Document...` and two written arguments; `intersect` of a list and a tuple; `supertype(UnionAll)`; the type `T` in a call that selects in the run; the call of a type that only the run knows | Giulia |
| 1 | `convert(Vector{String}, list)` with the own method of `CellVector` | the form `convert_value` goes with the next fixed commit. A small program with the method of `convert` passes |
| 1 each | `_mp_print_julia_tree` (`Meta.parse`), `save_document` (`Serialization`), `_collect_source_types` (`methods`), `_ft_measure_map_bytes` and `_ttg_measure_gesture_bytes` (`@allocated`) | they stay on the list, the last two with the count of the memory |

- [x] **The random numbers of the library.** Nine sets of the table pass with `rand`: the seven sets of the scripted model, `test_link` and `test_plot_geometry_folding`. So **1,368 of the 1,485**
  platform sets pass in this trial. The scripted model has a temporary replacement with `sleep(seconds::Float64)`, because `sleep` of Giulia needs a number whose type the checker knows.
- [x] **A list of tuples gets its type.** `narrow_list` gave a list of tuples back as `Vector{Any}`, because Giulia had no list type from the type of a tuple. It has one now, also for named
  tuples, so `[row for row in rows]` is a table again. `test_arrangement_filter_sort` passes. An instance refuses a type that no text of the program names, so this holds for tests and executables.
- [x] **The product of two texts in open variables**, `log.typing * event.text`: each key in a window with the gesture log stops there. `macro-forms-next` and `bytes-and-buffers` have the
  product in the library. With the support function in its place, `test_file_workload` passes.
- [ ] `test_reference_dispatching_path` passes with `Dict([a => x, b => y])`. The converter writes `Dict(make_value_list(Any[…]))`, because an earlier Giulia refused a list of pairs of two types.
  Look whether the form `:mixed_list` can leave out pairs with the next fixed commit.
- [ ] `test_window_workload` needs more than 40 s of processor time in Giulia. In Julia the part needs 55 to 85 s, 17 to 35 s of them for the compile. It also waits for the code of the model.

### Four small forms on the branch `converter-small-forms`

Each form has a sample in the tests of the converter, and Giulia 046972585 ran each sample. The count is the methods whose first message the
form answers.

- [x] **Variables in the head of a `let`**, `let part = begin first = 1; … end`: 1 method, the drag of a slider. They are variables of the `let`,
  and an assignment to a variable of the method changes that one, as in Julia.
- [x] **The type of a field whose name only the run knows**, `fieldtype(T, name::Symbol)`: 1 method, the documentation of a type.
- [x] **The parts of an own list as the arguments of a call**, `Reference(get_list_parts(PREFIX())..., steps...)`: 1 method, a caret in the input
  of a terminal. `collect` around each list was the other way. It gives a tuple an open type, and `get_list_parts` keeps a tuple and an own
  list of Giulia as they are.
- [x] **A tuple with open parts at a place of an open list**, `table[key] = open_value((a, b))`: 3 methods. Giulia refuses the selection of
  `setindex!` for such a tuple, because a later part of its step 4 selects a method by the types in a tuple. With an open value, the run
  selects the method. The form stays right when Giulia has that part.

28 of the 177 messages had a form already in the converter of the branch `converter-editor-forms` (9a9f4acfb). The trial had an older
converter, so the next trial can free some of these methods without new code.

### The tests of the kernel in Giulia, on the branch `converter-small-forms`

The rules of these tests are on that branch, in `tool/converter/rule`. They land with the rules of the whole editor, on the branch `whole-executable`.

The goal is that all 656 test sets of the list pass. Each count is with Giulia 046972585. No test set of an earlier run was lost.

| Run | Pass | What the converter got before the run |
|---|---:|---|
| the trial of `kernel-tests-trial` | 479 | the rules for the test files |
| first | 516 | the merge with the forms of this branch |
| second | 525 | an effect for a test with a task, four settings, a list with items of different types |
| third | 534 | an effect for a test with a timer, an own list type for a declared `Vector{T}` |
| fourth | 549 | the open values in a check of an exception, `ImmutableCell` with its constructors inside, and the forms for single causes |
| fifth | 551 | `MutableCell` with its constructors inside, and the exact result type of a constructor |
| sixth | 557 | exact loops over `ImmutableTable` and `ImmutableSet`, and four library methods for sets, dictionaries and letters |
| seventh | 558 | the equality of two dictionaries |
| ninth | 558 | the forms for the platform tests, from the branch `converter-editor-forms`. The eighth run had a part of them, with the same count |
| tenth | 558 | a type in a test with `<:` makes no value, see "The daily run found a fault" below |

**The daily run found a fault in the size of a part.** The converter writes a call of a type parameter `T()` with the test `if T <: Union{Document, Event, ...}`
in front of it. Each type of this test counted as a type with a value, so the part `key press`, a key press in the JSON editor, had 33,527
definitions. It had 7,027 with the converter of `main`. The daily run reached its limits, one hour and 12 GB. Now a type in a test with `<:` is
only a name, the part has 7,052 definitions, and the kernel tests give the same result. So a change of the forms needs a daily run, and not only
the tests of the converter.

The daily run after the repair, with Giulia 046972585: all 220 tests of the three parts give the result of Julia, and no definition is lost. Giulia
accepts 95.9 % of the methods of `key press` (91.0 % on 2026-12-26), 98.4 % of `thin chain` (96.1 %) and 98.6 % of `cells` (97.8 %).
The converter has a text for 95.5 % of the methods of the whole program (90.2 %).

The run also showed three reasons of Giulia against the replacement of `_evaluate_splice`, one behind the other: a `MethodError` with values, no written
result type, and a call of a value with a list whose count only the run knows. The replacement has a form for each of them.

**The 98 test sets that are left after the seventh run, by cause.** A test set counts for its first cause. The groups A3 and E are done: the
converter and the rules have a form for each of them.

| Group | Cause | Test sets | Who has it |
|---|---|---:|---|
| A1 | a type parameter whose value is a tuple | 14 | the fast build of Giulia |
| A2 | an array of open values with different types | 8 | "Giulia plain tuples" |
| A4 | `typeof` of a tuple | 5 | the fast build of Giulia |
| B | the log: `with_logger`, `TestLogger`, `@test_logs` | 15 | the user decides about the log |
| C | the library: `backtrace` 4, `//` 2, `MIME` 2, and one each for `Symbol('a')`, `show_default`, `redirect_stderr`, `seekstart` of an `IOBuffer`, `==` of two commands, `setindex!` of an own list, and the field `sticky` of a task | 15 | the list for the user |
| D | a check of something that a program of Giulia does not have | 30 | the user decides, see the table below |
| G | a rule of Giulia that differs from Julia, see the list below | 11 | the list for the user |

**Group G, one test set for each line, and two for the first one:**

- A constant with a computed value gets a new value at each use, so `===` of two uses is `false`. In Julia, the table of the gestures is built once.
- `setindex!(list, 5, 2)` as a value. Giulia has only `list[2] = 5`.
- A constructor `CsList([1, 2])` whose type parameter no argument gives.
- An own `convert` in `push!(leaves, referenced)`. A newer Giulia has it, by decision 264.
- The text of the type `Union{}` is `Never`.
- The name of the type of `Ref{Any}(value)` is not `RefValue`.
- The fields of a type without its parameters, `ACDmNativeOwner`.
- `DmBounded("text")` with `A<:Real` throws another exception than a `TypeError`.
- A closure with a call that no method takes, outside of a check of an exception.
- A list of tuples whose first values have different types.

One more rule differs, and the replacement of `ImmutableTable` avoids it: for one `Pair`, Julia takes the method with `pairs::Pair...` and not the one
with `pairs`, and Giulia takes none of them.

**The methods of the kernel that only stop, after the seventh run.** They are 80, without the methods of the tests. This list comes from their
causes and not from a run of the editor:

- 37 are the inner part of a macro: 22 for a struct of cells, 8 for the patterns of gestures and 7 for the reference rules. They take or give
  code, or look for a type in a module. The converter runs the macros in Julia, so the program does not need these methods.
- 36 are in the tools of the assistant: they evaluate Julia code, load a library, read docstrings and look for names. The assistant needs an own
  form in Giulia, because a program there has no `eval`.
- 4 are in the scripted language model and in the tests.
- 3 are single methods: `load_standard_library!`, `_evaluate_answer` and `Base.show` of a `ProjectionReferenceStep`.

**The methods of this list that a person can reach in the editor**, from a search for their callers:

| Method | What the person does | Cause |
|---|---|---|
| `_find_docstring_texts`, `collect_field_docstrings`, below `compute_docstring_summary` | opens the settings, the appearance or the help | the docstrings of a module are a table of Julia. The converter can write the texts as a constant |
| `load_standard_library!` | opens a file with a date, such as `Dates.Date("2026-11-24")` | `require` of a library in the run |
| `run_julia_code!` and the methods below it | runs a code cell of a conversation, or the assistant runs code | `eval` |
| `describe_value_for_person`, `_describe_value_for_model` | sees the value of such a cell | `MIME"text/plain"` |
| `collect_marked_api` and the search tools of the assistant | sends a message to the assistant | the docstrings and the names of the modules |
| `Base.show` of a `ProjectionReferenceStep` | reads a reference in a message for a developer | `show_default` |

`_evaluate_answer` is only below `apply_reference_rules`, and neither the editor nor an example calls that function. `collect_method_keys` stops too,
but the converter writes a list for each of its calls. So only the first row and the second one stop a person who does not use the assistant.

**The message of A3**, exactly: "a method of ImmutableCell{V} in a call that selects its method in the run is not in the language yet: a later part
of step 4 of plan/pending/a-call-selects-its-method-when-the-program-runs.md gives it". 4 test sets have it with `{V}`, 2 with `{A}` and 1 with
`{Tuple{A}}`. The cause: Giulia does not select between the default constructor of a struct and an own method of it with the same count of values,
when only the run knows the type parameter. "Giulia executable" says that this is a missing part and no fault: step 4 of the plan in the message
says "A call that both a method and the default constructor can take stays a stop." The smallest example:

```julia
struct Box{T}
    value::T
end
function Box{T}(::Computation) where {T}
    throw(ArgumentError("a box takes no computation"))
end
function make_box(::Type{V}, value) where {V}
    return Box{V}(value)            # stops, and without the method above it works
end
```

**The rules avoid it with a replacement of the struct `ImmutableCell`.** The struct gets its two constructors inside, `ImmutableCell{T}(value)` and
`ImmutableCell(value::T)`, so it has no default constructor, and the run selects between its methods. A small program with 13 checks has the
results of Julia, also for the conversion of a number and for a `Computation`. The replacement is temporary, and the one of `make_similar_cell`
for a fixed cell is gone.

**The test sets of group D (the user decides).** Until then, each of them counts as not passed.

| Test set (under `test/kernel/`) | What has no meaning | The rest of the test set |
|---|---|---|
| `test_cell_struct`: the generated methods point to the declaration | the place of a method in a file, `methods` and `which` | none |
| `test_cell_struct`: the argument parse | the code of a macro call as a value | none |
| `test_performance_counter`: the switch is the preference that the kernel was compiled with | the preferences of a package | none |
| `test_document_macro`: Rule C emits its bracketed form exactly once | the list of the methods of a function | none |
| `test_document_macro`: each registry function has one method for `Union{}` | `which` with `Union{}` | none |
| `test_document_macro`: a docstring reaches the struct that the bare name names | the table of the docstrings of a module | none |
| `test_standard_library`: the list | the libraries that Julia can load in the run | none |
| `test_standard_library`: a library of the list loads, another name gives nothing | the load of a library in the run | none |
| `test_standard_library`: the load needs no stdlib in the load path | the load path of Julia | none |
| `test_gesture_module`: the parser builds a pattern and the field bindings | the parser of a macro | none |
| `test_gesture_module`: the parser names what is wrong | the parser of a macro | none |
| `test_gesture_binding`: `@gestures` rejects a nameless rule | the error of a macro, with `@eval` | none |
| `test_gesture_binding`: a block takes one precondition | the error of a macro, with `macroexpand` | none |
| `test_declared_api`: a name that its module does not have is refused | a module as a value | none |
| `test_search_query`: `register_default_tools` carries its own documentation | `@doc` of a function | none |
| `test_projection_macro` | the exported names of a module, `isexported` | about 10 checks |
| `test_document_contract`: `@forward_protocol` forwards the listed functions | `hasmethod` and `macroexpand` | 4 checks |
| `test_document_contract`: `@adapt_map_protocol` reads and writes the entries | `macroexpand` | 9 checks |
| `test_document_macro`: Rule C stays silent without a collection field | the list of the methods of a function | 1 check |
| `test_document_macro`: the layout type keeps the parameters | `which`, 2 checks | 13 checks |
| `test_document_macro`: the layout list says which layouts a schema emits | the error of a macro, with `@eval` | 5 checks |
| `test_document_macro`: the first layout code says what the bare name is | `hasmethod` with types of the run | 18 checks |
| `test_document_macro`: each generated method names the line of the declaration | the place of a method in a file | 1 check |
| `test_reference_evaluation`: the arm vocabulary | the error of a macro, with `@eval` | 1 check |
| `test_selection`: `@selected` builds a path | the error of a macro, with `@eval` | 5 checks |
| `test_gesture_module`: `@gesture_case` matches an event type of another module | the parser of a macro | 2 checks |
| `test_iomap_defaults`: `@iomap` takes the kind of its cells before `struct` | `macroexpand` | 3 checks |
| `test_editor_frame_performance` | new methods with `eval`, and `@test_logs` | most of the test |
| `test_reference_rules`: a call of compiled arms allocates nothing | nothing: the count of memory is a gap of the language | 1 check |
| `test_headless_backend`: a paint reads as far into a lazy list as the paint before it | nothing: the count of memory is a gap of the language | 2 checks |

So 15 test sets have no meaning as a whole. 13 have some checks with no meaning, and 2 wait for a count of memory, as 11 test sets of the platform
do. My proposal is the same as for the platform: the 15 are out of the goal, and the 13 run without these checks.

**The exact result type of a constructor.** A method that calls itself needs a written result type in Giulia. The converter wrote
`ImmutableList` for the constructor `ImmutableList(items::AbstractVector{T})`, so each use of the list had an open type. Now a constructor whose
code ends with `ImmutableList{T}(…)` or `new{T}(…)` has the type `ImmutableList{T}`. This also makes the program faster, because the loops and the
reads have exact types.

**Group E: a value of an open type is enough.** In Julia, `@test_throws MethodError push!(table, 1 => 2)` throws in the run. Giulia refuses the call
before the run, because it knows the type of `table`. I tried the same checks with `open_value(table)` in a small program: `push!`, `delete!`,
`empty!`, a write at an index and a function of the program each throw the `MethodError` in the run. So these test sets need no decision of the user.

### Quoted code and modules as values, 2026-12-29

The kernel count of 2026-12-29 has two causes that hold back many sets each: a quoted code, such as `:(left + $size)`, and a module as a value. Both forms are on the branch
`converter-constants`.

**Quoted code (47 sets of the kernel tests).** The text of a quoted code is a call of `make_quoted_code`, a support function that makes an `Expr` from its kind and its parts. The
program has only one type for code, the `Expr` of `parse-code`.

- [x] The converter writes the calls before it writes the text of a method, so a value behind a dollar sign follows the rules of each other value ([CodeValue.jl](../../tool/converter/source/CodeValue.jl)).
- [x] `esc`, `gensym` and `Base.remove_linenums!` are support functions.
- [x] Giulia 687ad5962 accepts the support functions and the sample: the three tests of the sample pass.
- [ ] The second kernel run shows which of the 47 sets pass.

**Modules as values (44 sets of the kernel tests, all outside of the goal).** The user said yes to the tables on 2026-12-29, for the tests only. The first binary has no names and no texts for the
assistant. About 24 of the sets only read names, docstrings and values. The other 20 run new code too, so they wait for the plan "a program runs new code in its own process".

Choices of the assistant (proposals):

- The field `module_tables` of the rules names the modules with a table. The rules of the program do not use it, so the text of the executable stays the same.
- A module is a value of the struct `Module`: its name, and the function that gives its table. The table has the names, whether the module exports them, their values and their
  docstrings, each with its signature as a text. `ToolNames.jl` of the executable keeps its own table as text, and it uses the same struct.
- The table has each name that a person wrote, because a test counts them. A value that the program can not have stops at the read. A question for the names of a module without a table
  stops too, because an empty list would be a wrong answer.
- [x] The small sample program `ModuleProgram` passes in Giulia 687ad5962.
- [x] The rules of the kernel tests name 22 modules of the tests, and the replacements for the docstrings read the tables (branch `count-trial`, f78681698). The second kernel run
  tests them.

### Repairs from the first counts with one Giulia, 2026-12-29

The first platform count and the first count of the formats showed these causes. Each repair has a sample with a test.

- [x] A local function with a keyword that has the name of another function, such as `take(; sort = 1)`: the keyword keeps its name.
- [x] `map` for two values whose types only the run knows. An open `map` for one value is wrong: a method of the program goes before the rule that Giulia has for a tuple with names, and
  357 test sets stopped because of it.
- [x] `intersect` for an open value, `max` with five values, `joinpath` with seven and eight parts, and `backtrace()`.
- [x] `exp` with the algorithm and the table of Julia, so each result has the same bits.
- [x] `Base.PkgId` and `Base.UUID` are types of the support files. The constant `LOADABLE_STANDARD_LIBRARIES` has a text now. Giulia has no `UInt128`, so a `UUID` keeps its digits as a text.
- [x] A struct with a constructor for any number of values, such as `CompoundOperation(operations...)`, gets its default constructor in the text. Without it, Giulia gives the call with a list of
  another type to the method with `operations...` (fault 297 of Giulia). 5 test sets of the charts stopped because of it. This text goes away after a repair in Giulia.
- [x] Each pair of a list of names with closures is `Pair{String,Function}(name, closure)`, because Giulia converts no pair with a closure (fault 299 of Giulia). This text goes away after a repair too.
- [x] `vcat` and `abs` for values whose types only the run knows, `Symbol` of a character, `typeof(a).name === typeof(b).name`, and `getproperty(mod, name)` for the name of a module with a table.
- [x] A local function with methods for other counts of values gets one function for each count, and two closures can have an inner function with one name. 3 test sets of the platform wait for this.
- [x] The value of a call of `setindex!`, by a support function.
- [x] A keyword or a part of a tuple with names whose name only the run knows, such as `wrap(; keyword => true)`.
- [x] `randn`, with the distribution of Julia and other numbers for a seed. No code of the editor gives a seed to it.
- [x] `min` and `max` of three numbers of open types, a range that starts with a number with a point, and `IdDict` with several pairs. 4 test sets of the formats wait for this.
- [x] `sleep` with a number of an open type. 13 test sets of the kernel wait for this, in the agent loop.
- [x] `@__MODULE__` in a method, as a module as a value. The hash of a definition is that of the code with the macro, so no replacement needs a new hash.
- [x] A local function that calls `catch_backtrace()` outside of a `catch` block gets the trace as its last argument. The platform sets with `test_part_click` wait for this.
- [x] An empty dictionary or set gets the type of its field. Giulia does not convert it in a method of the same constructor (fault 298 of Giulia). This form goes away after a repair.
- [x] A name without a value throws the `UndefVarError` of Julia when the run reads it. 2 test sets wait for this: one test imports `is_form_record` from a module that does not define it, and
  one checks this error itself.
- [x] A macro without a definition stays in the arguments of a macro of the program, such as `glob"b*"` in `@reference_case`. 1 set of the kernel waits for this.
- [x] A list and a struct that a macro puts into the code are made again from their values. 2 sets of the kernel wait for this.
- [x] `@test_throws words code` with a local variable that holds the words. 1 set of the kernel waits for this.
- [x] A variable with a list in one branch and a tuple in another one has an open type in a method with a type parameter. Giulia can check such a method only at a call in the run, so no message
  asks for the form. `test_appearance_tab` waits for this.
- [x] `Base.isexported(shelf, :name)` for a local name of a module. 1 set of the kernel waits for this.
- [x] A call of a type for which Julia has no method, such as `CsList([1, 2])`, throws a `MethodError`. 1 set of the kernel waits for this.
- [x] A type in braces that is not below its limit, such as `DmBounded("text")`, throws a `TypeError`: the added method of the constructor has a second one for each other type.
  2 sets of the kernel wait for this.
- [x] A method that gives a type or another value has the result type `Any`, such as `build_cell_struct_field_type`. 1 set of the kernel waits for this.
- [x] The replacement of `get_stored_value` makes the new list and the new tuple with names, so it does the same as Julia. 1 set of the kernel waits for this.
- [ ] Tables of names for `ToolModule` in the rules of the kernel tests (4 sets) and for `TaskModule` in those of the platform tests (1 set). Only the tests use them, and they do not land.
- [x] The watched folders: when the branch `watched-folders` of Giulia is on `main`, the start of the converted editor is `with(LOG_PLACE => make_log_place(), WATCH_PLACE => make_watch_place()) do … end`.
  Then all monitors of the program share one open file of `inotify`. The library has `FolderMonitor`, `wait`, `take!`, `isopen`, `close` and `FileEvent` then, with the names of Julia. Until then, the line has only
  the place of the log. The user approved this work on 2026-12-29 at 12:37, and the land in Giulia has its own question.
  The branch `converter-next-giulia` has the converter part: each test and each start that can make a `FolderMonitor` gets the place, and no other one (see "The next fixed commit of Giulia, after 687ad5962").

**The first counts were too low because of a script.** My script for the rounds gave no refused method another form after round 45, so each such method then only stopped. The limit is 150
now. The first count of the platform, 1,325 of 1,485, has 63 sets that stopped at two such methods.

**A small run goes before each large one.** The script runs 24 test sets that passed in an older run. When more than 2 of them have a problem, it ends. The coordinator asked for this after two
large runs were lost to one text each.

**The final counts** of the kernel, the platform and the formats use one Giulia, 30e2e582a with a limit of 40 s for a test, and one commit of the converter, 38e186df7.

- [x] The kernel: 654 of 806 sets pass, and 607 of the 657 sets of the goal. The first count had 613 and 601. No set that passed in the first count fails now. The run used 4 cores for 13 min 35 s.
- [ ] The platform.
- [x] The formats: 458 of 592 sets pass. The session "Giulia projectured" ran this count.

### The land with the log of Julia, 2026-12-29

The first part of `converter-constants` (up to 38e186df7) and `converter-log` land together, on the branch `converter-constants-land`, with Giulia 687ad5962 as the fixed commit.

**The measure against `main`** (converter 3d20f281a with Giulia 687ad5962, and `main` 86ba7624b with its Giulia 046972585; the lines of the 1,000 inputs are equal):

| The JSON editor | `main` | The land | Change |
|---|---|---|---|
| Instructions of the start | 0.0152 G | 0.0124 G | 18 % fewer |
| Instructions with 1 input | 2.327 G | 2.136 G | 8 % fewer |
| Instructions with 1,000 inputs | 196.5 G | 185.9 G | 5.4 % fewer |
| The program file | 14,309,089 bytes | 14,753,889 bytes | 3.1 % more |

The new Giulia alone adds 1.5 % to the program file, and the converter adds 1.6 %. The limit was 2 %. The user accepted the 3.1 % on 2026-12-29. The editor writes 2,009 lines of the
log for the 1,000 inputs, and `main` writes none.

The checks of this land needed three more repairs in the converter:

- [x] A pair with a closure has the type of its list, and a closure computes a default value that names a variable by the name of the argument.
- [x] An empty dictionary gets the type of its field (fault 298 of Giulia).
- [x] The replacement of `_get_native_window_place` reads `SDL_WINDOWPOS_CENTERED` as a constant. It called it, so the tests of both windows waited.

**The window test compared empty pictures.** It has three repairs:

- [x] After a new size of a window in X11 with the graphics driver, the first picture that the test reads can be black, in both languages. The session waits for one blink of the caret.
- [x] The driver `dummy` sends no event for a new size, so the editor painted nothing. 54 of the 1,000 inputs had an empty picture. The input `size` sends the event now.
- [x] A picture with only one colour is red, also when both languages have it.

**A fault of the editor in Julia, not repaired here.** In an X server without a screen, with OpenGL in software, a window that the program made 120 pixels less high showed the page 120
pixels too low until the next paint. No trial used a real graphics card, or a window that a person resizes.

### The land of the newer part of `converter-constants`

The commits of `converter-constants` after 38e186df7 land after `main` is in the branch and these checks are green. New forms go into another branch.

- [x] The converter tests (4,961 pass, 3 known broken) and the file of the C calls (74) with Giulia 687ad5962, on 629a13971.
- [x] The window checks with Giulia, on 629a13971: the sample of SDL (10), the pictures of the window (4), and the window of the JSON editor (18, 1 known broken).
- [x] The measure against `main` d5b44df40, on 629a13971. The limit is 2 %. The JSON editor has the same speed: at most 0.06 % more instructions with 0, 1 and 1,000 inputs. Its program file has
  15,717,096 bytes, which is 0.03 % more.
- [x] The cost of the conversion of the JSON editor. The instructions of `main` vary by 4 % between two rounds, and the branch shows no larger difference. The memory at the peak is 2,884 MB,
  against 2,799 and 2,775 MB.
- [x] A count of the kernel sets with Giulia 30e2e582a, on the merge 81ac6698b with `main` 416617f7d: 676 of 806 pass, against 654. 22 sets are closed, and none is lost.
- [x] After the merge of `converter-package-rules`, on d0a54304b: the converter tests (4,952 pass, 3 known broken) and the calls of C (68) without Giulia, and the samples `forms` (81 tests),
  `jumps` (4) and `modules` (1) with Giulia 687ad5962.
- [x] The user approved the land and the push on 2026-12-30: "Yes to all 7". Point 1 of the list was this land, with 676 of 806 kernel sets. `main` is at 5d3ced65e.

28 kernel sets waited for a form of this branch, and 21 of them pass now. `test_projection_reference_step_a_short_line_shows_the_printed_part_between_marks` passes too. The other 7:

- 6 sets run code from a text. They wait for `run_code`, in the plan for new code in a program: 4 sets of the reference rules (`_evaluate_answer`), and 2 of the agent loop (`execute_julia_code`).
- `test_immutable_a_list_copies_its_items_and_takes_no_write` writes into an `ImmutableList`, which has no method of `setindex!`. Proposal of the assistant, with no word of the user yet: an
  assignment into a list without such a method becomes a call that throws the error of Julia, `CanonicalIndexError`.

For the platform and the formats there is no count with this branch. The repairs have samples, and 16 sets wait for them. The complete count after the next fixed commit of Giulia gives the number.

**A table of names stops as a whole when one value has no text.** `ToolModule` has the scoped value `_CURRENT_CODE_UNIT`, and Giulia refuses a scoped value as a value. With a row for this module
in the rules of the kernel tests, 4 sets of `DeclaredApiTest.jl` stopped. So the row goes in only when such a name gives a `LostValue`.

**One test of the kernel needs another wait in Giulia.** All tasks of Giulia share one thread, and `wait_for_input` of the test backend `BarrierProbeBackend` returns at once. So the loop of the
editor never gives time to the task that called it. With `yield()` in this method, the set passes. The rules of the kernel tests get a replacement for it, in the next branch.

### The test sets that do not count, 2026-12-29

The three parts have 2,883 test sets together: 806 of the kernel, 1,485 of the platform and 592 of the formats. **The user decided on 2026-12-29: a set that tests Julia itself stays a test for Julia, and it
does not count for ProjecturEd in Giulia** ("I agree with option A"). These are 38 sets. On 2026-12-30, 5 more sets followed, which only check that a macro refuses wrong code. So 43 sets do not count, and **the goal is
2,840 sets**.

| What the set tests | Sets |
|---|---|
| The source text of the editor, or a tool of the tests | 16 |
| A text with `module`, `using` or `import`, which the parser of Giulia does not take | 7 |
| The environment of Julia: packages, preferences, the stack, the binary form of values | 6 |
| A method that a test adds to a finished function | 9 |
| That a macro refuses wrong code, and nothing else | 5 |

- A set enters this list only after somebody read its text, and a new set needs a word of the user. A set that is only difficult stays in the goal.
- The count shows these sets in a row of their own, and not as passed.
- The names are in the file `UncountedTestSets.jl`, beside the rules of the tests. The branch `converter-test-count` adds it.
- The user still decides about 56 other sets: 35 about the memory of Julia and 21 about the list of the methods of a function.
- The last row has two words of the user. On 2026-12-30 at 9:36, "F: yes to all" took out the sets that only check a refusal. The question named 9 sets, but only 2 of them have no other check. At 10:39, "Agreed, way A"
  took out 3 more, and decided about the 11 sets that have such a check beside others: they count with their other checks. The branch `converter-macro-refusals` does this.

### The window test, 2026-12-30

`test_window_workload` gives 75 steps to the window of the application. Each step finds its target in Giulia. The set does not pass yet, for two reasons:

- The step with the assistant runs Julia code, and `run_julia_code!` has no text until Giulia has `run_code`. The set wants no fault in the window.
- A test in Giulia has 40 s, and the steps need more. The coordinator said on 2026-12-30 that this limit stays.

All 75 steps, measured outside of a test, with 2 cores and a load of 12 to 19, so the computer was not free. Giulia is abf590486. The numbers of Julia are for warm code, and the first run of
Julia needs 161 s.

| Tooltip delay | Packages | Giulia | Julia |
|---|---|---|---|
| 0.5 s | the platform | 55 to 63 s | 39 and 40 s |
| 0.5 s | the platform and the charts | not measured | 28 and 30 s |
| 0.1 s | the platform | 27 and 29 s | 15 and 15 s |

- **The tooltip delay** takes nearly all of the time of 72 steps: 28 s in Giulia and 26 s in Julia. A move of the pointer starts it, and a click starts no wait.
- **The page of the frame times** takes the rest: 27 to 33 s in Giulia and 13 to 14 s in Julia, for the 3 steps after its click. Only the chart package has a projection for this page. The
  platform alone writes each number of up to 1,000 frames as text.
- **Only the test sets the tooltip delay and the time of a double click to 0.1 s.** The user approved it on 2026-12-30 ("F: yes to all", point F3). The keyword `settings_groups` of `run_application_workload` and
  `run_window_workload` gives the settings. The workload that compiles code ahead keeps 0.5 s, because a check with 0.2 s lost 2 lines of compiled code on 2026-12-14.
- **The checks at GitHub (2026-12-30, Julia 1.13.6):** on 8fbbd55cd, the platform suite has 242,055 passed, 0 failed and 44 known broken, and the static guards are green. `test_window_workload` needs 87.5 s there, and
  32.5 s of it compile code.

**A session with no agent stops without a warning (point F6).** `stop_external_agent!` asked a session with no connection to stop, and wrote "The agent did not stop." into the log. With only the new check (181ab202c),
the platform suite is red at this one check and nowhere else. With the repair it is green. Two test files also import `is_form_record` now, which they used without an import.

### The branch `converter-kernel-sets`

It starts from `main` 5d3ced65e. It has the repairs that need no newer Giulia. It leaves out the sets about Julia itself and those about the memory and the methods of Julia, because the user decides
about them.

- [x] **A variable of the Julia process gets a function.** The converter wrote `Sys.CPU_THREADS` as `32` and `Sys.BINDIR` as the folder of the Julia of this computer. So an executable on another
  computer started 32 tasks, and it did not find its help files. Now the run asks: `find_program_directory()` reads `/proc/self/exe`, and `count_system_processors()` asks C with `sysconf`. Both are
  support functions. Many tests of the task groups reach the count, so the converter does not wait for the `count_processors()` of a newer Giulia. Each other variable of Julia gets a reason in the
  report, and a constant such as `Sys.WORD_SIZE` stays a value. In the whole editor this takes the text of one definition, `_set_x11_locale_directory!`, and the programs with a window have a
  replacement for it. The builder reads such variables too, and it is no part of the program.
- [x] **A scoped value in the table of a module gives a `LostValue`,** and the other names keep their rows. The row for `ToolModule` in the rules of the kernel tests needs this.
- [x] **A call that lacks a keyword throws an `UndefKeywordError` in the run.** Giulia refuses the call before the run, and its message names the keyword. This was a form only for `@test_throws`.
- [x] **An empty dictionary from a rule gets the type that Julia gives.** `RuleType` in `TypeText.jl` keeps for each rule whether the types in the code are exact. When they are exact and Julia finds no
  type for the pairs, no run finds one, and the empty dictionary is a `Dict{Any,Any}`. When a run of Julia can find a nearer type, an empty dictionary stays an error, because `Dict{Any,Any}` can be
  a wrong result there. A dictionary with pairs takes its types from them in both cases.
- [x] **A constant from a rule with two loops has its type.** The converter asked Julia for the type of the inner loop alone, and that loop uses a variable of the outer one.
- [x] **The search for the types of the rules finds a closure with two types.** A local function that captures a value which can be `nothing` has a `Union` of two closure types in the inference of Julia. The
  search took only one plain type, so it did not find the rules in such a function. One rule that it misses takes the types of all rules of the method, because the converter compares both lists by
  their order. In `test_chart_projection`, two of 107 rules took the types of all. Four sets of this test stop at an empty list and one at an empty dictionary. The next
  count shows whether they pass now.
- [x] **The converter reads the rules of a method in the order in which Julia computes them.** It compared its list with that of Julia by the place, and it read the code in the order of the syntax tree.
  Julia computes the keywords behind a `;` after the other arguments, the closure of a `do` before the arguments of the call, and the value of `table[key] = value` before the key. The body of a
  function stands before its default values, and the code of a `finally` stands two times in the lowered code. So a list could get the type of another list. The file `rule-forms.jl` has 37 kinds of
  code for the test. Julia 1.12 computes the second part of `a < b < c` first, so the test leaves out this kind for a Julia before 1.14. In the whole editor, the converter of `main` found 1,117 such
  rules in 792 methods. 4 of these methods had another count of rules than Julia, and one rule had a type that its code contradicts. Now the converter finds 1,121 rules in 794 methods, and one
  method has another count: a `show` with `MIME"text/plain"`, which has no text anyway. No rule has a wrong type.
- [ ] After the raise of the fixed Giulia, `count_processors()` of its library takes the place of `count_system_processors()`.

**The text of the whole editor, compared with `main` 5d3ced65e (2026-12-30).** 13 of 38,686 definitions have another text. The kinds are:

- Four definitions get the types of their rules, because the converter finds the same rules as Julia in the same order: `_emit_autowrap_ctor`, `_gen_concat_chain`, `_FRAME_PART_MEASUREMENT_NAMES`
  and `make_application_usage`. In the last one, two types were exchanged before.
- Six definitions ask for the folder of the program in the run. They are `_get_bundle_directory`, `font_search_path`, `get_web_asset_directory` and three of the builder.
- `get_default_job_count` asks for the count of the processors in the run.
- `_set_x11_locale_directory!` has no text now, because it reads a variable of a package. So 38,228 definitions have a text, and `main` has 38,229.
- `build_source_archive` of the builder has one more reason, `Sys.STDLIB`. It had no text before.

**The sets of the kernel in Giulia 30e2e582a (2026-12-30).** 674 of 806 sets pass. The count of the evening before had the same rules of the trial branch and the converter f242c047d, which is `converter-constants` before its merge with
the rules for the packages. It gave 673. No set is lost. The new one is a set of
`FaultBarriersTest.jl`, and it needs the replacement for `BarrierProbeBackend`. In an older count, without the row for `ToolModule` in the trial rules, four more sets of `DeclaredApiTest.jl` passed. The table of
this module still has no text: its function `_collect_docs_of_binding` takes a `Docs.Binding`, so it has no method in Giulia, and Giulia refuses its name as a value. The branch `converter-value-gaps`
repairs this.

**The tests of the converter with Giulia 687ad5962 (2026-12-30).** All pass: 81 tests of the sample with 611 checks and 19 tests with calls of C with 53 checks give the same results in both languages.

The rules of the kernel tests and of the platform tests are not on `main`. They stand in the trial branch and in the branches of the whole executable, so the replacement for `BarrierProbeBackend`
and the rows for the test modules go there.

### The branch `converter-value-gaps`

It starts from `converter-kernel-sets`. The session "Giulia projectured" found the first four gaps with the whole executable.

- [x] **A letter in a part of a text.** The support method for `'\n' in text` takes each `AbstractString`, also a `SubString{String}`. Giulia refuses the open method `Base.in(item, items::T)` for a type below
  `AbstractString`, and one such call stopped 13,249 definitions of the whole executable. A small program with Giulia 687ad5962 shows the error without the change and none with it.
- [x] **An empty tuple behind a `;`.** In `f(; (is_short ? (count = 1,) : ())...)`, the empty tuple becomes `(;)`, because Giulia takes only the parts of a tuple with names there.
- [x] **A function that is only a value.** When a part has no method of the function, it takes the methods with a body that only stops, as it does for a call. Before, only a replacement had this rule.
- [x] **A constant with a tuple of plain values** gets the value of this load when Julia can not prove that each computation gives the same value. Nothing can change such a tuple. A plain text or
  number has this rule already.
- [x] **A function whose methods can not have a text** gets one that takes no value, when the function is a value somewhere. Then the table of a module keeps its text, and a call of the function
  throws a `MethodError`. The table of `ToolModule` needs this for four sets of `DeclaredApiTest.jl`.

**The texts of the whole editor, before and after (2026-12-30).** The converter of `main` 39492e09b and that of a1ba73ae1 give 38,700 definitions. Beside the folder of the program in the texts, 4 definitions
differ: two have `(;)` in place of `()`, and the constants `PROJECTURED_RELEASE_EXCLUSIONS` and `_SOURCE_FILE_EXTENSIONS` have a text now. So the converter accepts 38,230 definitions, and it accepted 38,228 before.

The four sets of `DeclaredApiTest.jl` are not counted yet. They wait for the next count of the kernel sets.

### The branch `converter-dates`

- [x] **The types and the functions of the package `Dates` are those of the library of Giulia, when the library has them.** So `Dates.Date(2026, 12, 29)` becomes `Date(2026, 12, 29)`. An own function
  with such a name, for example `format`, gets another name. A function of the package that the library does not have stays a reason in the report. The table `LIBRARY_PACKAGES` in `LanguageTable.jl`
  names the packages that the library covers in this way. With a library that has no dates, a program with dates gets the same reasons as before.

**The tests (2026-12-30).** After the merge with `main` 6595ad899, the sets of the converter in Julia give 4,736 passes, no failure and 3 known failures. The new sample `DateProgram.jl` has 4 tests with
14 checks, and they pass in Julia. They also passed in Giulia before this merge, with a version that has dates. They did not run again in Giulia after it.

The dates are not on `main` of Giulia yet. So the fixed commit 687ad5962 has none, and the whole editor gets its dates only after the raise of this commit.

### The branch `converter-function-variables`

It starts from `converter-value-gaps`. A program that contains the editor needs these two rules.

- [x] **A variable that holds a function is no type in a call with names.** A method can give a variable `make` one of some functions, and the converter took the call `make(…; name = value)` for the call of a
  type that only the run knows. A variable that gets only functions keeps its call. Each other variable that is no `::Type` gets a test in the run, `if (make isa Type)`, with both forms.
- [x] **A function that `Base` has and does not export** goes to the function of the library with the same name, such as `Base.process_signaled`. Before, only a table of the converter had such names.

- [x] **`Symbol(name)` takes each value but a list of bytes.** Giulia takes only a `String` there. After its message, the converter writes `Symbol(string(name))`, as `Base` does.

**Facts.** The library of Giulia 687ad5962 has 11 functions whose names `Base` has and does not export, and the support files have 7. A comparison of the text of each one with `Base` shows that it does the same. So the rule needs
no list, and seven rows of the table `INNER_FUNCTIONS` go away. Two more support functions had such a name and did another thing, `unsafe_convert` and `load_from_array`. Giulia refused `wake_backend!` because of the first one. They
have the names `convert_to_address` and `load_from_bytes` now, and a test has the list of the support functions with an inner name of `Base`.

**The checks (2026-12-30).** The converter tests in Julia: 4,992 passed and 3 known broken. The part "forms" of the sample in Giulia 687ad5962: 81 of 81 tests with 619 checks are equal in both languages. A small
text with a process that a signal stopped gives the answers of Julia.

**The texts of the whole editor, before and after.** Of 38,700 definitions, 33 differ, and the converter accepts 38,231 in place of 38,230:

- Both `run_editor!` methods with a closure in `make`, and `run_window_workload` with a function in `open_file`, lose a test of the run that was always false.
- `_make_filled_gutter` gets a test in the run, because its argument `gutter_type` can also be a function. The first form of this branch wrote `gutter_type(; ((field => mark),)...)` there. Giulia takes only a tuple with names behind
  the `;`, so the call of a function gets its names through `make_named_values` too.
- The method `Base.process_signaled` for `ImitatedProcess` has a text now. Giulia accepts it, and its test gives the result of Julia. In
  this check, the text of `wake_backend!` came from `WindowReplacements.gl` and not from the converter, which still refuses this method.
- `_start_imitated_process` and `run_with_slow_output` stay refused, because the keywords of `link_pipe!` are missing in the library of Giulia.
- 26 definitions differ only by the names `convert_to_address` and `load_from_bytes`.

Giulia can still refuse a definition for which the converter has a text.

- [x] The complete converter tests with Giulia, before a land. Exit 0 on 5ff5cd10e: 5,019 passed, 0 failed, 3 known broken; the calls of C 77 of 77.
- [x] The merge with `main` 23fb21814. The converter tests in Julia: 4,999 passed and 3 known broken. The part "forms" in Giulia: 81 of 81 tests with
  619 checks. In the texts of the whole editor, the same 33 of 38,700 definitions differ from `main`, and the merge loses no change of `main`.

### The branch `converter-open-junctions`

It starts from `converter-function-variables`. The work on the packages for tables found the fault, and the repair can also change a text of the editor, so it has a branch of its own.

- [x] **The variable of `a && b` gets an open type when Giulia asks for it.** `length(items) < 2 && push!(items, item)` gives a list or `false`. `push!` gives no value in Giulia, so `b` has lines of its own, and an `if`
  gives the value to a variable. Giulia refused this variable, because its two values have two types. The converter knew the message and the form, but the code that writes `&&` did not read the form.
- [x] The converter tests in Julia: 4,996 passed and 3 known broken. The part "forms" of the sample in Giulia 687ad5962: 81 of 81 tests with 620 checks are equal in both languages.
- [x] The texts of the whole editor, before and after: no definition of 38,700 differs.
- [x] The complete converter tests with Giulia 687ad5962, on the merge with `main` aa82c602e: 5,024 passed, 0 failed, 3 known broken, and 77 of 77 calls of C. On the same merge, the tests in Julia have 5,003 passed
  and 0 failed, the part "forms" is equal in both languages (81 tests, 620 checks), and no definition of 38,700 differs.

**Facts.** The first text of a method does not change, because the converter uses the form only after a message of Giulia. In the day record of the whole editor (2026-12-29, 23,634 rows), no method is refused for such a
variable.

### The branch `converter-text-address`

It starts from `converter-function-variables`. A program that contains the editor and more packages needs these two repairs.

- [x] **A text stays a text where C needs the address of letters.** A package can give a value of its own an address, with a method of `Base.unsafe_convert`. The converter then wrote `convert_to_address(Ptr{Int8}, name)::Ptr{Int8}` for
  each argument of this type. A `String` is no `Ptr{Int8}`, so Giulia refused the methods of SDL that take a text, or their run stopped. Now an argument with a written type gets the call only when an own method takes this type.
  For the address of letters, the check behind the call goes away.
- [x] **An empty dictionary from a rule over a `Vector{Any}` is a `Dict{Any,Any}`,** as in Julia. `Dict(folder.name => folder for folder in folders)` with an open `folders` stopped there, because the types of such a dictionary can
  depend on the type of the list. The converter asks the inference of Julia for the case with a `Vector{Any}`. When this case has no exact type, the text gives the list to `make_sourced_dictionary`. An empty list of another type still stops.
- [x] The converter tests in Julia: 4,995 passed and 3 known broken, and 73 of 73 for the calls of C. In Giulia 687ad5962, 81 of 81 tests of the part "forms" with 621 checks and 79 of 79 checks of the sample with calls of C pass.
- [x] The texts of the whole editor, before and after. Of 38,700 definitions, 6 differ: `_read_settings_values`, `load_appearance!`, `_print_pane_bars`, `_compute_app_load_order`, `build_package_release!` and
  `make_openrouter_relevance_model`. Each one gives its list to `make_sourced_dictionary`. Julia gives a `Dict{Any,Any}` for an empty `Vector{Any}` in four such rules of the editor. No call of C differs.
- [x] The complete converter tests with Giulia 687ad5962, on `converter-macro-refusals`, which holds this branch: 5,131 passed, 0 failed, 3 known broken, and 81 calls of C.

**Facts, with small texts in Giulia 868d38248.** A call of C takes a value only when Giulia knows its type before the run. `text::T where {T}` has an exact type when the caller knows the type. The check `::Ptr{Int8}` stops for a text and
passes for an own type and for an open value. Without the check, a text and an own type pass, and an open value stops. An `if text isa String` with a call of C in both branches passes in all cases.

**Not done (a proposal).** An open value where C needs the address of letters stops. The form with the `if` would close this gap, with two calls of C in the text for each such argument. No program needed it until now.

### The branch `converter-base-functions`

It starts from `converter-value-gaps`. The packages for tables (DataFrames and the packages below it) have 776 methods that the converter refuses. For 283 of them, a reason is a function of `Base` that the
library of Giulia does not have and to which a package adds methods, such as `parent`, `axes` and `eachcol`. For 208 of them, it is the only reason. These counts come from a list of the session "Giulia
projectured", with the converter 96915b523, on 2026-12-30.

- [x] **Such a function becomes a function of the program,** without `Base.` and with its plain name. The converter guide describes the rule under "The library of Giulia".
- [x] The report names each such function with the count of its methods.
- [x] `Base.Cartesian.@nexprs`, `@ntuple` and `@static` become the code that Julia makes from them. `Base.depwarn` becomes a support function that writes no line, as in Julia without `--depwarn`.
- [x] A call of a function of the language with keywords, such as `copy(table; copycols = true)`, keeps its text when the program has a method of the function. Giulia then says whether a method has the keyword.
- [x] A method of the type `NamedTuple` gets its reason. Before, it ended the converter with an error of `fieldcount`.
- [x] The methods for `Base.unsafe_convert` stay with the support function `convert_to_address`. The rule also took this function, so the calls of C did not reach the methods, such as the one for `SdlRenderer` of the
  editor. The complete run with Giulia showed the fault with two red checks, and no test in Julia showed it. Now a test in Julia compares the text of these methods. It also asks for one function of each kind that Julia
  calls itself (`unsafe_convert`, `cconvert`, `convert`, `show`, `getproperty`, `setproperty!`, `iterate`, `hash`): none is a function of the program. In the editor, the rule takes only `Base.display` and `Base.unsafe_write`.
  Julia itself calls some functions of `Base`, such as `unsafe_write` from `write` and `print`. A method of the program for such a function has no effect inside the library of Giulia.
- [x] After the merge with `main`: the tests in Julia have 5,026 passed and 0 failed, the calls of C have 75 of 75 checks, the part "forms" is equal in both languages (83 tests, 629 checks), and 38,237 of 38,700 definitions of the whole editor
  have a text, 6 more than before the branch. The repair for `Base.unsafe_convert` takes one of them back, `wake_backend!`, because Giulia has no `unsafe_convert`. None is lost.
- [x] The complete converter tests with Giulia 687ad5962, on `converter-macro-refusals`, which holds this branch: 5,131 passed, 0 failed, 3 known broken, and 81 calls of C.
- [ ] A count with the packages for tables, in the program of "Giulia projectured".

**Decisions** (proposals of the assistant):

- **The library comes first.** The converter reads the names of the library in each run, so a new function there takes the methods with no change of the converter. When the library has only a
  thing with the same name, the converter refuses the methods. So the program and the library never have the same function twice without a message.
- **The rule fits decision 322 of Giulia** (a name belongs to a namespace, and each definition has versions). There, a definition with a plain word belongs to the namespace of the text, and a method for a function of
  another namespace needs the long form. The converter writes the same two forms: `function parent(…)` for an own function, and `function Base.parent(…)` for a function of the library. One point
  needs care when decision 322 is built: an own word wins over a word of a link. So a function of the program hides a new function of the library with the same word, and the store gives no message. The
  converter must stay the one that compares the names, as it does now.
- **Rejected: a table with a row for each function.** A program with other packages would need new rows, and the methods of the program say it already.
- **Rejected: also when a method of Julia comes first.** The call would select a method of the program for a value of Julia, and give a wrong value without a message.

**The packages for tables as a program of their own (2026-12-30).** DataFrames and the 17 packages below it have 4,314 methods. With the names of the library of Giulia 687ad5962, the converter accepts 2,805 of them
without the rule for functions of Julia, and 3,164 with it. Giulia did not get these texts yet, so the numbers are upper limits. With the rule, 60 functions of Julia belong to the program. Only `defalg` keeps the old reason,
because InlineStrings has a method of it behind two methods of Julia.

The reasons that most of the other 1,150 methods have: `Ordering` (190 methods, 130 with only this reason), a type as a value (95 and 47), a type parameter (82 and 56), `AbstractArray` (78 and 42), `Colon` (69 and 44), a value as a
parameter of a type (45 and 30), and `Face` of StyledStrings (38 and 35).

**The order values of `Base.Order` (2026-12-30).** Giulia gets the types `Ordering`, `By`, `Lt`, `Perm` and the constants `Forward` and `Reverse` on a branch that is not on its `main` yet. With this library, 214 of the 219 methods that wait
only for these names get a text. The converter needed one rule: the table of the constants that the library can have names `Forward` and `Reverse`. Without it, 175 methods get one. Of the other 5, four name the type `Iterators.Reverse`, and one
adds a method to `Perm`.

Giulia judged the texts of these packages for the first time, with this library and the compiler of its branch `joined-language-2`. Of 4,897 texts it accepts 2,467. Another 1,048 have no fault of their own, but they call something that
is refused or missing. 910 name something that has no text yet, and 472 are refused. The answer comes from the checker, and no method ran. Of the 214 methods above, 84 are accepted, 96 call something refused or missing, 30 name such a
thing, and 3 are refused for another cause. Most of the 30 need two structs of DataStructures: one has a field that can be without a value, and the other needs `BitSet`.

The converter needed two more repairs before it could read these answers:

- A message about a call such as `intersect(items...)` with more values behind the list names a list of any length before the last type. A `Tuple` of Julia takes such a list only at its end, so the list then stands for each value from its place on.
- DataFrames has a function of its own with the name `IteratorSize`. Giulia gives no function the name of a type of `Base`. So a function with such a name gets the name of its module as an ending. The converter reads the names from Julia, and
  they are the ones in the list of Giulia.

**The packages that belong to Julia.** StyledStrings, Markdown, Printf and Future need no new rule: a program names them in its `packages`, and their folder must be a source of the program. Then 53 more methods of the
packages for tables have a text, and 292 of the 419 methods of these four packages. Of the other 127, 30 need the type `AnnotatedString`, which is in the file `strings/annotated.jl` of `Base`.

**The texts of the whole editor, against `main` 39492e09b (2026-12-30).** 38,235 of 38,700 definitions have a text, and 38,230 with `converter-value-gaps`. Beside the 4 differences of that branch, only methods of
functions of Julia or of a package changed: `unsafe_write`, `display`, `serialize`, `deserialize`, `receive_notification` and `answer_request` are functions of the program now. So `save_document` and `load_document` have a text
too. They can not work yet, because Giulia has no `serialize` for a document. `save_document` writes a file beside the old one first, so a stop there leaves the old file as it is.

**Not done (a proposal): a file of `Base` as code of the program.** The rules would name the file, for example `strings/annotated.jl`, and its types and functions that Giulia does not have would belong to the program. In the
packages for tables, only `AnnotatedString` would need this rule, and it stops 30 methods. That is too small for a new rule. For the types of an order, the better place is the library of Giulia, because its own sort needs them too.

### The branch `converter-package-forms`

It starts from `converter-base-functions`. The packages for tables show which small forms of Julia the converter refuses most. The branch has the forms that need no change of Giulia.

- [x] A lone `:` as a place, an argument or a default value. It is the only reason of 98 methods, together with the index that has it.
- [x] `T >: Missing`, `ifelse(test, left, right)` and `one(T)`.
- [x] `show(io, format, value)` with a `MIME`. The editor has 7 such methods, and 5 of its tests use them.
- [x] `@sync` with the tasks of its code, and `Threads.nthreads()` as 1 under `has_one_thread`. They are the only reasons of the struct `DataFrame`.
- [x] A list of the converter lines that refuse a type parameter, and a form for the most frequent ones: a type with a number of dimensions, a part of a union that is only a limit, and a value in the braces of a
  slot. The others stay refused, such as a type variable deeper in the braces and an open tuple with names.
- [x] The tests in Julia: 5,083 passed and 0 failed. The part "forms" is equal in both languages (86 tests, 653 checks).
- [x] The texts of the whole editor: 38,253 of 38,705 definitions have a text, and 38,237 before. Eleven are methods of the editor, such as six methods of `show` with a format, and five are new answers of `has_own_show`,
  `has_index` and `has_length` for types that the converter knows now. None is lost.
- [x] The complete converter tests with Giulia 687ad5962, on `converter-macro-refusals`, which holds this branch: 5,131 passed, 0 failed, 3 known broken, and 81 calls of C.

**Decisions** (proposals of the assistant):

- **`:` is a value of the type `Colon`,** which the support files have. The plan of Giulia for matrices names the same type for its library. When the library has it, the converter takes that one.
- **`ifelse` becomes an `if`, and no support function.** Each branch keeps the type of its value, so the code after it has no open type. The converter gives each value a variable first, because Julia computes both.
- **`@sync` keeps its tasks in a list,** and a support function waits for them at the end. So the tasks run in the order that Julia has with one thread, and the faults come together in a `CompositeException`.
  A task belongs to the nearest `@sync` around its text, as in Julia. So the outer one of two blocks does not wait for a task of the inner one two times, and a task that a called function starts belongs to no block.
- **A type with a number of dimensions keeps its text,** as `AbstractArray{<:Any,0}`. The first idea was that `value isa AbstractArray{<:Any, 0}` is always `false` in Giulia, because Giulia has no array with zero
  dimensions. This is wrong: a program can have its own type there, and the package `InvertedIndices`, which `DataFrames` uses, has `struct ZeroDArray{T} <: AbstractArray{T,0}`. Giulia 687ad5962 knows the type.
  Giulia takes no own `size` for such a type, so the `Base.size` of `ZeroDArray` stays refused.
- **A number in the braces of a slot can be a value.** The file `numbers` of Giulia writes the `0` of `AbstractArray{Int,0}` and the `3` of `Val{3}` as it writes the number of a thing. So the converter knows a value by its
  place: the part of a `Val`, and the second part of an `AbstractArray`.
- **A part of a union that is only a limit gets the type of the limit.** `Union{<:Item, Nothing}` has the same values as `Union{Item, Nothing}`. The nine joins of `DataFrames` have such an argument and no other reason.
- **The sample with `@sync` needs the branch `converter-open-junctions`.** The line `place == 1 && @async …` gives a task or `false`, and Giulia takes this value only in an open variable. The whole editor can have this form too, so the repair has its own branch.
- **A `MIME{part}` gets the text of a `Val{part}`.** Giulia has no other type with a value in its braces. Two methods of one function that differ only in `MIME` and `Val` would be equal then, and Giulia refuses the second one.
- **`show_in_format` throws for a list, a dictionary, a set, a function, a character, a task, a channel and a lock** when the program has no method for it. Julia prints them on more lines, and a print of one line would be a wrong answer.

### The branch `converter-read-only-lists`

It starts from `converter-package-forms`. The user approved the change on 2026-12-30 ("F: yes to all", point F4).

- [x] **A write into a list that takes no write throws the error of Julia.** `list[1] = 3` with an `ImmutableList` calls the method of Julia for each `AbstractArray`, which throws a `CanonicalIndexError`. Giulia has no such method and
  refused the program. The converter adds a method `Base.setindex!(list::X, value, place::Int)` that throws, one for each `AbstractVector` type of the program that no method of a package changes. The methods of Julia say which
  types these are.
- [x] The converter tests in Julia: 5,089 passed and 0 failed. The part "forms" is equal in both languages (86 tests, 658 checks).
- [ ] The kernel set `test_immutable_a_list_copies_its_items_and_takes_no_write` passes in Giulia.
- [x] The texts of the whole editor, before and after: 7 list types of the editor get the method, and no other definition of 38,705 differs.
  After the merge with `main` 4fa77ec12 and the repair for `Base.unsafe_convert`, 38,259 of 38,708 definitions have a text. The part "forms" is equal in both languages again (86 tests, 658 checks).
- [x] The complete converter tests with Giulia 687ad5962, on `converter-macro-refusals`, which holds this branch: 5,131 passed, 0 failed, 3 known broken, and 81 calls of C.

**Decision** (a proposal of the assistant): the converter adds a method, and it does not change the assignment. So a list whose type only the run knows also throws this error.

**Not done.** A write with another place, such as `list[1:2] = [3, 4]` or `list[0x1] = 3`, has no method in Giulia. No program needed it until now.

### The branch `converter-connections`

This branch has the rules that the packages HTTP, ModelContextProtocol and DataFrames need. It also changes texts of the whole editor. A comparison of all texts with those of `main` 23fb21814, with the
fixed commit 687ad5962 of Giulia, gives these differences. The editor has 38,700 definitions, 131 of them differ, and 9 are new.

| Count | What changes | Why |
|---|---|---|
| 86 | The module in a line of the log: `Symbol("ProjecturedKernel.FaultModule")` in place of `:FaultModule` | Julia writes the whole name of a module that stands inside another one. All 112 lines of the log keep the last part of the name. |
| 26 | The reason for a matrix: `Array with 2 dimensions` in place of `Array`, and the same for `AbstractArray` | A list with one dimension or with any count of dimensions has a text now. The reason tells which ones have none. |
| 2 | `MCellMatrix` in `CellMatrix.jl` and `_PivotChartData` in `PivotChartView.jl` get this reason and were accepted before | Their field for a matrix had the type `Never`, so no code could make a value of them. Now the report names the missing matrix. |
| 4 | `x isa Vector` in place of `x isa Array` with a reason | Each array of Giulia has one dimension. The four methods of the memory view have another open reason too. |
| 6 | No reason for `VersionNumber` | The library of Giulia has versions. The six methods of the builder stay open for `TOML.parsefile`. |
| 2 | No reason for `unsafe_convert` | The support code has it. `wake_backend!` of `SdlBackend.jl` is accepted now. |
| 2 | A more exact reason for `link_pipe!` | The library has this function, and not with these keywords. |
| 2 | A type that only the run knows, `Union{A,B}` or `Tuple{A,B,Int}`, comes from a function for this form | So this reason is gone. Both methods have another open reason. Eight of the nine new definitions are these functions. |
| 1 | `v"0.0.0"` in the start of an agent is a value | The library of Giulia has versions. |
| 1 | `@__FILE__` and `@__LINE__` in the code that a macro makes are values | The converter knows both. |
| 1 | `read_random_bytes(32)` in place of `rand(RandomDevice(), UInt8, 32)` | The support code reads the bytes from the system. |

The ninth new definition is `has_own_show(::VersionNumber)`, because the table of the types with an own `show` has this type now. The groups have two methods of the builder in common, so their sum is 133. No definition is gone. 38,230 definitions were accepted before, and 38,238 after.

### The branch `converter-macro-refusals`

It starts from `converter-read-only-lists`. The user approved it on 2026-12-30 at 10:39 ("Agreed, way A").

- [x] **The converter leaves out a check that a macro refuses wrong code,** and its report names each one. `@test_throws LoadError @eval @document [X] struct DmBadCode … end` can not run in Giulia, because the macros run before the
  conversion. The rule knows the check by its form: `@test_throws` around `@eval`, `@macroexpand` or `macroexpand(@__MODULE__, code)`, with a macro of the program. The converter runs the macro, and leaves the check out only when the
  macro throws the exception or the text that the check expects. So a macro that changed keeps its check, and the set stays red. Julia runs each of these checks in its own tests.
- [ ] The converter tests in Julia, and the part "forms" in Giulia.
- [ ] The report names the checks of the 11 sets, and each of the other checks of these sets stays.
- [ ] The texts of the whole editor, before and after.
- [ ] The complete converter tests with Giulia, before a land.

### The branch `converter-loops-in-julia`

A package can make definitions in a loop with `@eval` while it loads. Giulia compiles a program before its run, so the converter must know these definitions. The owner chose this way on 2026-12-30, with
"Yes to both": the converter runs the loop a second time in a separate Julia and reads the methods that it makes. It takes a method only when its code is equal to the method in the loaded program. If not,
the message stays.

- **The second Julia** has the same packages. It starts at the first loop, and it takes all loops of the program one after the other. Each `@eval` keeps its code. The code comes back as a plain record, and
  then the converter reads it as if it stood in the file.
- **The proof** compares the types and the lowered code of each method, and the types and constants that the loop makes, in both directions. A closure stands with its own methods, because Julia numbers the
  names of closures in each process.
- **A loop that does more than this is refused.** The state of all modules is measured before and after the loop. A filter of the system stops the loop at a write, a connection, a program start and a
  question about a file. The process gets another count of processors and of threads, so a loop that reads them makes other methods. Questions for the time and for the environment leave a note.
- **The line of a method is no part of the proof.** Julia 1.14 gives a method from `@eval` the line of its head, and a method from the same code in a call of `eval` the line of its body. The line only
  selects the methods of the loaded program that the loop must make.
- **A loop can call a macro of another file.** Its methods have the file and the line of the macro, so they do not show which loop made them. When a loop makes only such methods, all methods of this
  macro in the module must come from it.

**A limit:** a constant that the package computed at its own compilation has the same value in both runs.

```julia
const NAMES = isdir("/opt/fonts") ? (:read_font, :find_font) : (:read_font,)
for name in NAMES
    @eval $name() = 1
end
```

The second run does not see that the count of the methods comes from this computer. The program that Julia loads has the same limit: its compiled package also keeps the value of the compilation.

*Rejected:* the converter runs the loop again in its own process, where each `@eval` only gives its code. It looked at the text of the loop to find a change of the program, such as a call with a `!` in
its name. A function without such a name can also change something, so this rule could give a wrong program and no message.

**What the rule gives,** measured on 2026-12-30. "With no reason" means that the converter knows no cause for a refusal. Giulia did not check the texts of the packages for tables.

| Program | Loops | Definitions before | Definitions with the rule | Result |
|---|---|---:|---:|---|
| the whole editor | none outside of a method | 38,709 | 38,709 | No text changes. The second Julia does not start, so the rule costs nothing. |
| 22 packages for tables, with DataFrames.jl | 19 of 19 go through | 5,156 | 5,407 | 3,596 definitions have no reason, and 3,430 had none before. |
| the tool server with HTTP and ModelContextProtocol | 3 of 3 go through | 3,826 | 3,891 | The read of the program needs 5.8 s in place of 0.2 s, because the second Julia starts. |

The packages for tables have 14 more places that run code: 5 calls of `eval`, 8 `@generated` functions and one call of `parseall`. The rule does not take them.

### The next fixed commit of Giulia, after 687ad5962

The work starts when `wrong-answers` is on `main` of Giulia, because that land repairs wrong results. It gets a new branch. Before each form goes, a small program shows that Giulia does the same as
Julia without it.

The branch `converter-next-giulia` moved the fixed commit to 41a3651f1. That commit has `choose-by-tuple-parts` and `ten-repairs`, and the repair of fault 345. The group `converter-raise-repairs` moves it
on to f12d580f8 of the Giulia branch `joined-language-2`. That one also has `language-repairs` with the repairs of the faults 405, 416 and 417, and its library counts the places of a text. These parts of the
converter changed for both moves:

- The library counts the processors with `count_processors`, and it has the package `FileWatching`. So the support function for the count goes, and the monitor of a folder is the one of the library.
- The checks that need a function that Giulia lacks name another one, because the library has `mapfoldl` and `get_family` now.
- `parse_type` takes `Symbol("if")` for a name that is a word of the language.
- The library has `intersect` for lists, tuples and sets. A call with a list fitted this method and the one of the converter, and the test `test_forms_names` stopped. The converter keeps only the
  method for other values, such as a text or a rule.
- A search over all support functions found no other pair of methods of this kind.
- The library has general folds now: `all`, `any`, `count`, `sum`, `minimum` and `maximum` take each value that a loop takes. Its `count(test, items)` also took the calls `count('a', text)` and
  `count("an", text)`, where the first value is a pattern and no test. So a method of the library with a slot for each value no longer replaces a support method that names a type there.
- 16 support methods went away, because the general methods of the library do the same: `max` and `min` with an `Int32`, `join` for symbols, numbers and tuples, `foreach` for a tuple and for a set,
  and the folds over the values of a dictionary. The small libraries of the tests have these general methods too, so the same samples are accepted.
- Seven programs of `sample/MissingMethods.gl` give the result of Julia in this Giulia: the copies of own structs with `deepcopy`, the common values of two tuples and of a list and a tuple, a method
  with a fixed count of arguments beside one with a list of them, a selected call with `Val{:kind}`, and the type above the type of a type. The sample has them now. Three programs stay in the file.
- The complete run of the converter tests with 41a3651f1 found only two old expectations: the count of the checks of the samples (663, all equal), and these seven programs.

These gaps are closed on `main` of Giulia since 2f92d6ba2 (2026-12-29):

- [ ] The default constructor beside `Group(parts...)` goes (fault 297). It is in `DefinitionText.jl`.
- [ ] The type of an empty dictionary or set in a constructor goes, `name_empty_values` in `TupleText.jl` (fault 298).
- [ ] `deepcopy`, `atexit`, `invoke` with a `Val` type, `supertype` without parameters, and a method with `items...` beside one with two arguments need no list of stops (branch `six-gaps`).
- [x] The start of the converted editor has `WATCH_PLACE => make_watch_place()` beside the place of the log, and the replacements for the watched folders go. The user agreed to this start value on
  2026-12-30 at 12:46. The converter writes it for each test and each start that can make a `FolderMonitor`. A test of the sample counts the open files of `inotify` in both languages: a second monitor adds none.
  `_start_folder_watch!`, `close_file_change_store!` and `_stop_unused_folder_watch!` have the text of the editor now. All 29 sets
  `test_file_change_store_…` pass in Giulia 1ac92d995, the head of its branch `language-repairs` on 2026-12-30, with the limit of 40 s for a test that the other counts have. One set waits 1.0 s, so it
  runs out of time with the usual limit of 1 s.
- [x] The library of Giulia counts the places of a character and of a text in a text (`count(pattern, text)`), so the two support methods for it go. With them, a call with two texts fits two methods
  and Giulia refuses it. All 90 sets of the part "forms" pass in both languages with Giulia 1ac92d995, 679 checks.
- [x] The slot of a method has one name for each abstract array type. Julia writes `AbstractArray{<:Any,2}` and Giulia writes `AbstractMatrix` for one type. The converter computed the first name and
  read the second one in a message of Giulia. So the message about the constructor `CellTable(items::AbstractMatrix)` went to the struct `CellTable`, and the struct left the program. Now
  `simplify_type` in `SlotName.jl` gives both names one form, as Julia prints them. Only the constructor stops, because Giulia has no matrix. Four slots of such heads are equal to those of
  Giulia 41a3651f1. The complete Julia tests pass with it: 5,205 checks, 3 with a marker, and 78 checks for the calls of C.
- [x] The table of a module accepts a name for a union, such as `const _ResearchProjection = Union{…}` in the research package. A union has no module, so the search for its docstring stopped the
  conversion of the tests of the formats. The search now asks `has_home`, the question that `is_at_home` asked already.
- [ ] Julia code with more than one statement, with comments and with docstrings goes through `parse_written_code`.
- [ ] `2x`, a short definition, a chain of comparisons and a symbol with other characters stay as they are in Julia.

- [ ] A method that the converter can not write stops with `stop_at_missing_form(text)` and not with `error(text)`. This change is a commit of its own directly after the move of the fixed commit. The set
  `test_reference_rules_the_object_is_closed` then ends, because it passes now for a wrong reason: its code expects an error.

These gaps close with `wrong-answers`:

- [ ] The pair of a name and a closure keeps its text without `Pair{String,Function}` (fault 299). It is in `ValueText.jl`.
- [ ] `narrow_list` goes where a loop only fills a list.

### The branch `converter-called-forms`

The converted packages for tables showed small forms that Giulia refuses. "Giulia converter" ran a sample of each one with f51725dbb. This branch starts at `converter-next-giulia` and
lands after the move of the fixed commit. Each form has a sample in the part "forms".
The complete Julia tests of the converter pass on top of the raise to 41a3651f1: 5,201 checks, 3 with a marker, and 78 checks for the calls of C. All 90 sets of the part "forms" pass in both
languages with Giulia 41a3651f1. The branch also holds `converter-variable-types`, and both land together with the raise.

- [x] The call of an operator with a list of values, `*(first, list...)`, has the operator in parentheses. Giulia refuses this call too when only the run knows the count of the list. So the answer
  gives `+` and `*` a loop that starts with `first`. A program with a method of its own for more than two values keeps the call. A method of `*` with one argument stays a gap of Giulia.
- [x] `IOBuffer(; sizehint = n)` is `IOBuffer()`, when `n` has no effect.
- [x] `sprint(write_value, value; context = (pair, pair))` gives an `IOContext` with both pairs. The sample reads the two keys with a function of its own: `:compact` changes nothing in the print of
  Giulia, as its documentation says, so `print(io, 1 / 3)` writes all digits there and six in Julia.
- [x] `(value,) = place` of a `Ref` is `value = place[]`. The message of Giulia about a tuple, a pair or an array names the variable and the `Ref`. The converter had an old text of this message, so the
  form for the parts by their index did not work either.
- [x] A constant that names a list type makes the same lists as the type in braces.
- [x] `rethrow(exception)` of the caught exception is `rethrow()`, and `rethrow(other)` is `throw(other)`.
- [x] The converter no longer works around three faults that f51725dbb repairs: 297 (a default constructor beside `Group(parts...)`), 298 (an empty dictionary in a constructor) and 299 (a pair with a
  closure). A small program for each one passes in Giulia. A list of pairs with closures still names its type `Pair{String,Function}`, because each closure has a type of its own.
- `rule, target = choice`, where only a limit such as `<:Pair{<:Function,Symbol}` gives the type of `choice`, gets no form. f51725dbb refuses it or stops its server (fault 345 of Giulia). A build with
  the branch `ten-repairs` accepts it as it is.
- `fieldtype(types, i)` with a number is a gap of Giulia: `fieldtype` takes only a name, and `fieldtypes` does not exist.
- [x] An argument `(_, place)::Tuple{Nothing, Any}` in the head of a method. Giulia 41a3651f1 selects the method by the parts of the tuple, also when only the run knows them. The set for it is in
  `LayoutTest.jl`.

### The branch `converter-variable-types`

"Giulia projectured" wrote four texts by hand for the program with all packages. The branch starts at `whole-executable`, because the rule for the type that a function gives is only there.
Both samples pass in Julia and in Giulia 41a3651f1. The sample `LayoutProgram.jl` has a test in both languages now, `LayoutTest.jl`, with one set for each form.

- [x] A variable holds the type that a function gives: `type = find_type(layout, Memo); type(text)`, also with an `if`.
- [x] A call of such a type with names: `find_type(layout, Memo)(; text = value, size = 3)`.
- [x] `nameof(type)` gives the name that Julia has, also when the type has a longer name in Giulia. `string(type)` and the text of a value without a `show` of its own keep the longer name.
- [x] A function of C with an open first argument and two methods, such as `SDL_SetWindowTitle(window, title)`, gets a third method, `(window::Ptr{Nothing}, title::String)`. Giulia f51725dbb stops at the
  open window without it: "C needs Ptr{Nothing}, window gives Any". With it, the call of a small program selects the third method in the run.
  A function that takes only such an address, such as `fclose(file)`, gets a second method. The first form of the rule left it out, and the sample stopped in Giulia there. The Julia tests did not show it.
- [x] A variable that holds a type in one branch and a function in the other one, `action = is_card ? Card : find_action(name)`. Giulia names it only with the type. So the text of `action(text)` asks in the
  run what the variable holds. The first form took it as a type at each place, and the sample stopped in Giulia.
- A call of a type that only the run knows, `Type{<:Record}`, waits for Giulia. Its set in `LayoutTest.jl` does not pass there.
- The print of a number with the option `:compact`, as in a cell of a data frame, waits for Giulia too: Julia writes `0.333333`, and Giulia writes all digits. The set for it in `LayoutTest.jl` does not
  pass there. The test of the converter expects exactly these two names, so it fails when Giulia gives the text of Julia.

### The branch `converter-one-statement`

This branch starts at `converter-raise-repairs` and lands with it. The user approved all lands of the night of 2026-12-31, and the list of the methods that change is in the report of that morning.

The method `_evaluate_answer` of the reference rules has one statement that runs new code, `Core.eval(…)`. Most answers of a rule are finished values, such as `:hit`, and never reach it. The converter refused the
whole method because of this statement, so each test set of the rules that asks for an answer stopped.

- [x] **Only the statement stops.** In a part with `stops`, a statement that has no text and whose value nobody reads becomes `stop_at_missing_form(…)` with the name of the method and the reason. The other
  statements keep their text (`write_statement_or_stop!`, `write_partial_method`). The rule goes through `stop_method!`, as the stop of a whole body and of the default values. When Giulia refuses the text, the
  whole body stops.
- [x] A value never comes from a stop. When the method needs the value of the statement, the whole body stops as before, so no type is a guess.
- [x] A statement in a `try` with a `catch` does not stop alone. In an executable, the `catch` takes the stop as an exception. The method `_watch_console_input!` of the console showed this: its `catch` ends the loop, so
  the console would take no input, and only the error output would say why.
- [x] The method counts as refused, and the report names each method of this kind.
- [x] The sample `compute_answer` in the part "modules" has the same form as the method of the editor.
- [x] The 28 test sets of the reference rules in Giulia 64bb2d2ce: 20 pass. Two more stop at the text of code in a print (`10i`, `=> (owner, rest)`), three reach `Core.eval`, and three have a form that Giulia lacks.
  One of the three that reach `Core.eval`, `the object is closed`, passed before for a wrong reason: it expects an error, and the stop was one.
- [x] `unsafe_copyto!(pointer(values, place), address, count)` has a text now, `copy_from_address!`. The list showed why it is necessary: `decode_sdl_image` loads a picture, copies its rows and frees the
  memory after that. With a stop at the copy, each picture of a file kept its memory. The sample `read_rows` copies two rows out of the memory of C, and it passes in both languages with Giulia 1ac92d995.
- [x] Giulia finds no method with a slot `address::Ptr{T}` and `where {T}` for a call. Julia does. So `copy_from_address!` has a type parameter for the whole type of the address.
- [x] The list of the methods that now work until they reach such a statement, with the packages of `main` 0a435ca20: 8 of 88 refused methods of the kernel tests, 8 of 122 of the platform tests, 6 of 80 of the
  tests of the formats, and 9 of 103 of the executable. These are 14 different methods. None of them writes a file, starts a process or changes a document before its stop:
  - Four are only in tests and examples: `print_clock_example`, `collect_package_top_level`, `_make_relevance_big_toy` and `_delete_assistant_api_test_methods`.
  - Three belong to the code tool of the assistant: `_flat_reexport!`, `_make_scratch_module!` and `_bind_standard_library!`.
  - `_normalize_meaning_columns` and `CellTable(nrows, ncols)` now work for an empty list and for a table without rows.
  - `_evaluate_answer` writes one entry into its cache. `_print_text_value` and two methods `_getindex` of `StructUtils` do nothing before the stop.
  - `decode_sdl_image` was the list's one case with a harm, and `copy_from_address!` closes it. The count of the executable is from before that commit.
- [x] The complete converter tests with 83d48a49b: 5,224 checks pass, 3 with a marker, and 79 checks for the calls of C. The part "modules" passes in Giulia 1ac92d995.

### The branch `converter-test-count`

The rules of the three suites are on `main`. This branch adds what the counts of 2026-12-28 had beside them, so that each count uses only files of the repository. It starts at
`converter-raise-repairs`.

- [x] The rows of the tests that the rules lacked: the table of the names of `ToolModule`, three plain structs of the platform tests that an edit copies, and the wait of the test backend
  `BarrierProbeBackend`, which gives the other tasks their turn.
- [x] `UncountedTestSets.jl` has the 43 sets that do not count. `KernelTestGoal.txt` goes: it is an older list with 107 lines for the kernel. The goal of 2026-12-29 has all sets of the three
  suites without these 43, so the older list no longer says what counts.
- [x] `count-tests.jl` runs the tests of one suite in both languages and counts the sets.
- [x] The workflow of the converter can count the sets of one suite at GitHub, because the user wants the suites of ProjecturEd there and not on this computer. A run with `count=kernel`, `platform` or
  `formats` makes only this count on one machine. Its build of Giulia gives each test 40 s. The daily run makes no count.
- [ ] A complete count of the three suites with it, after the move of the fixed commit. The kernel is done: 701 of the 786 sets that count pass (Giulia f12d580f8). Three more had only the
  old hash of `_print_walkthrough`. The first two counts of the formats at GitHub ended without a result, because the machine had too little memory, so the count has a swap file of 12 GB.

The first complete run of the group at GitHub was red. It found no wrong result of Giulia:

- The replacement of `_print_walkthrough` was older than its definition, because the converter got another text for `MIME"text/plain"`. The function of the editor did not change. The count of
  the sets now names each old replacement.
- The sample with calls of C has 56 checks since the copy from the memory of C.
- `test_fault_session` of the JSON editor ran a method without a text on purpose. Such a method calls `stop_at_missing_form` now, and no `catch` of a test takes this stop. The test leaves
  these inputs out. The session of the executable keeps them, and it checks the message and that the editor goes on.
- `test_window_change_session` and `test_empty_document_session` went over the 1 s that Giulia gives a test. The second complete run had the same red tests and `test_fault_session` too.
  The cause is the wait and not the speed of the machine. These tests declare `outside_effect`, so they use the clock of the computer, and each sleep takes its time from the limit. Giulia
  687ad5962 set the timer `ITIMER_PROF` again after each sleep, and Linux adds one tick to each new value, so short sleeps nearly did not count: 2,000 ms of sleeps of 1 ms took 106 ms from
  the limit. The timer of f12d580f8 is exact. The caret shows only in the first half of each second, and the first session waits until it goes and comes back, so it needs more than 1 s on
  each machine. Now each frame of a session in a test moves the clock of the editor by 0.05 s, and the loop does not wait. The limit, the inputs and the expected numbers stay, and the
  executable still runs the sessions with the clock of the computer.
- The third complete run was red in four window tests, only in Giulia: "the list of the methods that run does not have JsonWindowTest.run_session(lines::Vector{String})". The part `json`
  stops each method that is not in `JsonWindowMethods.txt`, and a helper of the test module counts too. So the four tests call `JsonWindow.run_json_session` with `frame_seconds` themselves.
  No other part of the rules has a `run_list`, so no other helper of a test can stop for this reason.
- The editor is not slower: 69.96 G instructions for the 1,000 inputs against 69.77 G on 2026-12-29 with Giulia 687ad5962, and 9.20 G against 9.17 G for the sessions.
- The executable has one more place that ends the window: the `I()` of `insert_document_operation(::Type{I})`, in the branch for a type that is no document. Nothing takes this branch. The
  place goes when the converter writes the call of a type that only the run knows as Julia has it.

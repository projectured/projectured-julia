# The same JSON editor is measured in Giulia and in Julia

Status: APPROVED by the user on 2026-12-25, with the choices of section 6. A land of code and a push of code need their own word of the user.

State on 2026-12-26: the commands exist, and section 15 has the newest rough numbers of both programs. The document with the newest numbers alone is
[json-editor-in-giulia-and-julia.md](../../documentation/evidence/json-editor-in-giulia-and-julia.md). The exact runs of the steps wait: the user, 2026-12-26 at 01:10: "Wait, the big comparison run
doesn't make sense if the two are not in the same ballpark".

## 1. The goal

The user, 2026-12-25: "I'd like to extend the plans to build, run and compare the numbers for the same json editor, all kinds of
numbers, between giulia and Julia. Executable size, compilation, Startup, memory, test speed, etc." And: "It should be apples to apples".

**The problem.** The numbers of today do not answer how good Giulia is for the editor. The programs in `measure/` of Giulia are small. The first numbers of
the editor in Julia come from the original packages, and the numbers in Giulia will come from the converted text. These are two different
programs, so a difference can come from the program and not from the language.

**The result of this plan** is one command that builds one program in both languages, runs it with the same input, checks that both
do the same work, and writes one table.

This plan measures. It makes nothing faster. It belongs to step 4 of [the editor moves to Giulia](the-editor-moves-to-giulia.md), and it holds the table
that step 6 of the plan `the-json-window-runs-in-giulia` asks for.

**The target** (the user, 2026-12-26 at 01:17): "Btw, my expectation is that we are either the same or better in numbers in general but for incremental compilation and testing
we are much better". So each row has a target for the factor Giulia divided by Julia:

- In general, which is the size, the whole compile, the start, the speed and the memory: 1 or less.
- One change, and the tests after it: much less than 1. A proposal of the coordinator, and not a word of the user: 0.1 or less, for the time from the change until every
  test has a known result.

**The main number is the cycle of an agent** (the user, 2026-12-26 at 01:34): "Be realistic and try to measure for the agentic development cycle". Section 11 has its form.

## 2. Apples to apples

**The main rule: one text, two compilers.** The converter writes the JSON editor as one text. Giulia compiles this text, and Julia
compiles the same bytes. The command compares the hash of the two before it measures.

| What | It is equal in both, because |
|---|---|
| the program | The text is the same. If a rule of the converter leaves work out, both programs leave it out. |
| the forms that only one language has | A small support file for each language defines them. The table names the size of both files, and each function in them that does work. |
| the library | The text of the editor is the same, and each language uses its own library. 41 support functions have the name of a function of Julia, such as `sort` and `findfirst`. Julia runs its own, and Giulia runs the text of its support file. This is the same case as `push!` or a dictionary. |
| the input | One file holds the document, the keys, the clicks and the new sizes. Both programs read it. |
| the work | After the run, the document and each printed result or picture must be equal. **If one byte differs, the command writes no number.** |
| the checks of the language | An index outside of an array is an error in both. No check is off in one of them. |
| the optimization | Each language uses the level that it uses for a release. The table names the level and the version of LLVM. |
| the processor | Both make code for the processor of this computer. The files that a person gets are built a second time for each x86-64 processor. |
| the cores | The program runs on one thread, and its garbage collector too. Each compile gets 8 processors in both languages, and the table has the processor time beside the time. The user, 2026-12-26 at 01:33: "We should measure compilation with using multiple cores like a real agentic development would use. You don't compile using 1 CPU". |
| the memory | Each run is a job with a limit of 12 GB in both languages, and the table names the limit and the largest memory that was used. Giulia looks for free memory late only when 8 GB are free: the same whole text needed 49.4 s in a job of 7 GB and 43.0 s in a larger one. Four agents at the same time get 24 GB together. |
| the result after a change | Each result is the one that a new start with the changed text gives. See "The same guarantee" below. |
| the files of the text | Giulia keeps definitions, and Julia compiles files. The command splits the ordered text for Julia into 174 files of about 300 lines, at the ends of definitions. The files one after the other are the text, byte for byte, so the hash of the text stays one for both. The reason is Revise: it reads a changed file as a whole, and one file of 55,543 lines made each change slow for Julia only. |
| the ready parts | A compile "from nothing" starts with an empty store in Giulia and an empty depot in Julia. The library of the language itself is ready in both: the seed in Giulia, the system image in Julia. |
| the names for a debugger | Each file is built with them and without them, in both languages. |
| the libraries of C and the fonts | Both use the same files of SDL. The table counts them apart, because they are equal. |
| the computer | It is quiet, and the runs of the two languages take turns. |
| Julia | One Julia for each number: the installed one, 1.14.0-beta2 with 37 commits of our own. Each table names it, because it is not the official build. |

**Julia gets its best form.** A comparison with a slow way of Julia says nothing. So:

- The text is a package in Julia, and the file with the input is its precompile workload. Then the first key press compiles as little as possible.
- A compile uses all processors of the job. The command sets neither `JULIA_NUM_PRECOMPILE_TASKS` nor `JULIA_IMAGE_THREADS`. Without them, this version of Julia compiles the
  packages beside each other and shares the processors between them and the parts of an image, so this is its best way and the way of a developer.
- The rows of a change run with the converted text and with the original packages. The faster one of the two counts for Julia, and the table names it.
- For the executable, the command tries the three ways of section 4, and the smallest one that passes the check of the work counts.

**The same guarantee.** The user, 2026-12-26 at 01:28: "Revise is unreliable, you are not comparing apples to apples. If an agent changes a big chunk of code in a package low
enough, who says the Revise session is correctly updated for the large program?" So the main pair after a change is the normal command of Giulia against a new process of
Julia, which compiles the changed package and each package above it. The rows of an open session with Revise stand in a table of their own, "Without a guarantee". The
rows of the tests that a person names stand there too, because a person can forget one. For each change, the command asks the open session and a new process for three things: how
many methods have the change, which tests pass, and the picture after 20 keys. The first run found the case that the user expects: after a new field in the struct of the
cell, 75 of the 129 tests fail in the open session, and all pass in a new process.

**The original packages are a control, and a side of the comparison only for the rows of a change.** The command also measures the original packages of the editor in Julia with the same
input. If the converted text needs more than 10 % more time in Julia than the original packages, the converter made the program slower, and Giulia
would look too good. Then the table names the cause. These numbers stand in a table of their own.

## 3. The two programs

| | Program | What it does | It waits for |
|---|---|---|---|
| K | **key press** | It opens the JSON example, prints it, takes the keys and prints the result again. It has no window. | the key press in Giulia |
| W | **window** | It opens the JSON example in its window, with the driver `dummy` of SDL. It takes the keys, the clicks and the new sizes, and draws each picture into memory. | steps 5 and 6 of the plan of the window |

Program K comes first, so the numbers do not wait for the window. A real window on the desktop opens only with the word of the user.

## 4. The numbers

Each row has Giulia, Julia, and Giulia divided by Julia. A row that is worse than Julia stays in the table, with its cause.

**Size**

| Number | What it measures |
|---|---|
| the executable | the bytes of the file; for Julia, the smallest of the three ways below |
| the folder that a person gets | all files that the program needs on another computer, without SDL and the fonts, and with them |
| the archive | the same folder, compressed |
| the parts of the file | machine code, data, names |
| the parts of the folder | the program with its image, the runtime of the language, its compiler, the other libraries, SDL and the fonts |
| the folder without the compiler of Julia | the folder with no file of LLVM and of the compiler, if the program does the same work without them |
| the smallest program | the executable, the folder and the start of a program that prints one line. It shows which part of a size belongs to the language and which part to the editor. Approved by the user on 2026-12-26 |
| the disk of the development | the store of Giulia; the depot of Julia for this program |

The three ways in Julia: a system image with the package builder of the editor, `juliac` with the whole library, and `juliac --trim`. The last one gives the
smallest file, but it probably refuses the editor: [static-compilation-guide.md](../../documentation/guide/static-compilation-guide.md) names the reason. One try shows it, and
the plan changes no source to make it pass.

**Compile**

| Number | What it measures |
|---|---|
| from nothing | the time, the processor time and the largest memory of all processes together, until the program can run |
| the executable from nothing | the same three, until the file is there |
| after an edit of one method that few use | the same three, until the program can run |
| after an edit of one method that most use | the same three. The method is the read of a cell |
| after an edit of 50 methods in one step | the same three. The methods are real methods of the cells and the references, with one more line that changes their code and not their results |
| after a new field in the struct of the cell | the same three |
| the executable after an edit of one function | the same three |
| the source | the packages, files, lines and methods that the compile from nothing takes. The control and the converted text differ here |
| the compile that is left for the run | the number of functions that compile while the program runs, and their time |

**Start**

| Number | What it measures |
|---|---|
| to the first line of the program | the time and the instructions |
| to the first picture | the time, one time with the files in the memory of the system, and one time when the system must read them from the disk |
| the first key press after the start | the time |

**Speed**

| Number | What it measures |
|---|---|
| one key press | the time: the middle one, the slowest one of 100, and the slowest one of 1,000 |
| one move of the caret | the same |
| one click, one turn of the wheel | the same; **only program W**, because program K has no window |
| one full draw | the same |
| one walk through the picture | A cell computes only when something reads it, so a key and a draw end with a walk that reads each cell of the picture. The paint of the window does this work in program W. A second walk with nothing to compute gives the cost of the walk alone |
| one key press and one full draw without the walk | the time with the walk, less the middle one of ten second walks behind it |
| 1,000 keys | the processor time and the instructions |
| the longest stop | the longest time that the garbage collector stops the program |
| no input | the processor time in 60 s |

**Memory of the run**

| Number | What it measures |
|---|---|
| after the first picture | the memory that the process has alone, and all of its memory |
| after 1,000 keys, and after 100,000 keys | the same, which shows if the memory grows |
| the largest memory | of the whole run |
| what one key press makes | the bytes of new values |

**Tests**

| Number | What it measures |
|---|---|
| all tests, first run | the time with the compile |
| all tests again | the time with nothing to compile, and with no kept result |
| from an edit until every test has a known result | the time, for each of the four edits above. Julia needs a new process and all tests, because it does not know which tests an edit can change. Giulia runs its normal command, which chooses them. The tests are the same 129 for the converted text and for the original packages: the command writes their imports for the packages |
| the largest memory | of the tests |

**How a number is made.** A compile runs 5 times, a start 30 times, and a key press 1,000 times. A build of an executable runs 2 times (approved by the user on 2026-12-26), because five of them would need many hours. No row has one core: the later words of the user on the cores replace the build with 1 core that the user approved before. The table has the middle value, the smallest and
the largest. Two runs of the whole command must agree within 5 % for a time and within 1 % for a size, or the row names the range.

**A rough table comes first** (a decision of the user, 2026-12-26 at 01:10). The words of the user: "Wait, the big comparison run doesn't make sense if the two are not in the
same ballpark". So no complete run starts before a new word of the user. The rough table has each row one time, with few rounds, beside the other jobs. Each compile has 8
processors. Its aim is the factor between Giulia and Julia, and a range such as "3 to 4 times" is enough. Its rows:

- the time and the largest memory to compile the whole text
- the time after a change, for the four edits of the part "Compile", until every test has a known result
- the start until the first picture
- one key press, and one full draw
- the memory while the program runs
- the size of the smallest executable of each language
- all tests one time

Both languages take the same converted text. A row that one language can not do yet stays out, with the reason. In Julia, the command makes this table with
`--quick`. The parts of the command for the exact runs stay as they are.

## 5. The steps

The plan has five steps. The number of steps is fixed.

- [ ] **Step 1: the Julia side of program K, and the command.** *Needs* the converted text of the key press in a form that Julia can run. It needs nothing of Giulia.
  The file with the input, the package around the text, the control with the original packages, the three ways to an executable, and the
  command with its table.
  *Done when* one command fills each row of section 4 for Julia, and two runs agree as section 4 says.
- [ ] **Step 2: the Giulia side of program K.** *Needs* step 1, and the whole key press in Giulia.
  *Done when* the document and the printed result are equal after 1,000 random keys, and each row has both numbers.
- [ ] **Step 3: program W in both.** *Needs* step 2, and step 6 of the plan of the window, which builds the executable.
  *Done when* each picture is equal after 1,000 random keys, clicks and new sizes, and each row has both numbers.
- [ ] **Step 4: larger documents.** *Needs* step 3. JSON documents with 10 kB, 100 kB and 1 MB, for the rows of the start, the speed and the memory.
  *Done when* the table shows how each of these numbers grows with the document, in both languages.
- [ ] **Step 5: the record and the causes.** *Needs* step 3. The table goes into this repository, and the job of each day runs the command and
  names each row that got more than 5 % worse. For each row where Giulia is worse than Julia, the plan names the cause and proposes a repair.
  *Done when* the job ran on three days, and the user has the list of the causes with one proposal for each.

**Four conditions for the 41 support functions** (the coordinator of the Giulia sessions, 2026-12-25):

1. Giulia compiles the same ordered file as Julia, with the same hash. An order that only Julia gets does not count.
2. The 41 functions count for Giulia in the size of the executable, in the time of the compile and in the time of the run.
3. Each of them gives the result of the function of Julia for the input of the comparison. When a result differs, the command names the function.
4. When one of them needs more than 5 % of the time of a key press in Giulia, the table names it as a cause. Then the library needs a repair, and not the compiler.

After step 1 and after each later step, the user gets the table. A repair of a cause is not in this plan. It needs its own word.

## 6. The choices

| | Proposal | Rejected |
|---|---|---|
| 1 | **Both languages compile the same converted text.** | Giulia with the converted text and Julia with the original packages: two different programs. |
| 2 | **The original packages are a control in a table of their own.** | Leave them out: then nobody sees if the converter made the program slow for Julia. |
| 3 | **No number without equal work.** The command checks the document and the pictures first. | A number with a note: a program that does less work looks faster. |
| 4 | **The smallest executable that Julia can make counts.** | Only the usual build, which has a whole Julia in it. That makes the difference larger than it has to be. |
| 5 | **Program K comes before program W.** | Wait for the window: the first numbers then come much later. |
| 6 | **The command lives in this repository, in `tool/converter`,** and takes the path of `giulia` as an option. | The repository of Giulia: it does not have the packages of the editor. |
| 7 | **The installed Julia,** with its commits named in the table. The user decided on 2026-12-25 that no other Julia is downloaded. | The official build of the same version: it is not on this computer. |

## 7. Not in this plan

- No work that makes Giulia or the editor faster.
- No new function of the editor, such as a file name as an argument or a save.
- No other domain than JSON, and no other system than Linux on x86-64.
- No measure of the thoughts of an agent. The cycle of section 11 has fixed changes, so it measures only the tools.

## 8. Risks

- **The text of the converter can be bad for Julia.** One large text compiles on one core in Julia, and the original packages compile beside each other. The processor time and the
  control show this.
- **Giulia keeps the results of tests.** A second run then costs almost nothing. So the row "all tests again" runs them with `--again`, and the table names the kept form apart.
- **A build of Julia can need much memory.** A plain build of the whole editor went past 20 GB. The JSON editor is smaller, but each build runs alone with a limit.
- **A number under load is wrong.** The command writes the load beside each run, and a run over the limit does not count.

## 9. First numbers

These numbers are only for the control: the original packages of `main` 1b2580205, on 2026-12-25, with the installed Julia, 2 cores and no recorded calls. One run each, on a
computer that was not quiet. The work is the character `x` in a text of the JSON example. No pixel is painted.

| Number | Julia, original packages |
|---|---|
| compile of the four packages Precompile, Kernel, Platform and JSON | 16.0 s, largest process 770 MB |
| the images of these packages | 73.6 MB |
| load in a new process | 160 ms |
| first draw, in the first and in the second process | 8.6 s and 2.4 s |
| first key press, in the first and in the second process | 1.35 s and 0.38 s |
| later draw of a new document | 4.7 to 4.9 ms |
| later key press | 0.13 to 0.17 ms |
| largest memory, in the first and in the second process | 607 MB and 555 MB |

The compile does not have the 14 packages below these four.

Two facts from the test of the command on 2026-12-26, for the control:

- **The program runs without LLVM and the compiler of Julia.** I took these files out of a copy of the folder of the package builder. The copy had 351 MB in place
  of 491 MB. It gave the same document and the same picture after 1,000 keys, in the same time (564 ms and 558 ms). So the table has both sizes, and the command
  checks this in each run.
- **The control compiles much source that the key press does not use.** It has 7 packages outside of the standard library, 593 files, 169,618 lines and 31,043
  methods. The converted text has only the definitions that the key press reaches. So a compile of the control is no measure for the converted text.

A trial with the converted text of 2026-12-25, 23:58, on 2026-12-26. The text was not complete for Giulia, and the measure module in it was changed by hand. So the trial
tests only the command:

- The text works as one package in Julia: 55,572 lines and 6,950 methods. No definition needed a change.
- Its document and its picture are equal to those of the original packages after 500 and after 1,000 keys.
- All 129 tests of the text pass in Julia.
- The three edits exist in the text with the same words as in the original packages, so both programs get equal edits.
- The first comparison found a fault of the command: a value of an `@enum` has no field in Julia and is a struct in the text. The command wrote no number for the 30
  layout directions of the picture. It writes their numbers now.

**What only Julia has.** The support file `JuliaSupport.jl` compiles `isequal` ahead for three keys of dictionaries. The editor keeps lines and spans under keys with
object numbers, and these numbers change from run to run. So the workload of the precompile reaches these three functions only sometimes, and each one then needs about 6 ms in a
key press. The table has a row for the time of the compiles that an executable still does.

**The base of an executable in Julia.** The smallest program, which prints one line, needs 138 MB with the package builder and 1.1 MB with `juliac --trim`, and its build
with the package builder needs 5 to 6 minutes with 4 cores. `juliac --trim` refuses the editor. So most of the size and of the build time belongs to the language, and the
row of the smallest program shows this part. These are single quick numbers on a busy computer.

**The control has fewer rows.** It has the compile from nothing, the size, the start, the speed and the memory, for the package and for the package builder, and all rows of the
tests. It has no second way to an executable.

**The command has two parts.** `--part=counts` measures the sizes, the memory of the run, the source and the processor time without input. Other work on the computer does
not change these numbers, so this part can run at any time. `--part=times` measures all other rows in four groups that can run alone: Compile, Build, Tests and Run. Each compile also has a row with its instructions, which stay equal on a busy computer.

**The times need their cores alone, and no quiet computer.** Two processors of this computer share one core: 0 with 16, 1 with 17, and so on. I measured the converted text on
processor 13 in 9 rounds on 2026-12-26, while the other sessions worked:

| Other work | one key | start to the first picture |
|---|---|---|
| nothing more | 0.51 ms | 74 ms |
| one process on the second thread of the same core | 0.97 ms, 90 % more | 102 ms, 37 % more |
| two processes on two other cores | 0.51 ms, 1 % less | 75 ms, 1 % more |

So the job of the times takes both threads of each of its cores, and uses one of them. Without that, the command refuses to measure times.

**A proposal for `bounded-run`, not decided.** The tool gives a job the first free processors from 8 to 31, and it does not know which two share a core. Example: one job gets
processor 9, and the next job gets 25. Both run on the same core, and each one makes the other slower, as the table shows. An option `--whole-cores` could give a job
both threads of each core: `--cores 2 --whole-cores` gives 9, 25, 10 and 26. The jobs without this option stay as they are. The tool belongs to all sessions, so this change
needs the word of the user. Until then, the variable `BOUNDED_RUN_CORE_POOL` of the tool names the processors: `BOUNDED_RUN_CORE_POOL=9,25,10,26 bounded-run start … --cores 4`.

**The base image of Julia.** The package builder first makes a base image of Julia, which needs about 5 of the 6 minutes of a build. It depends on the version of Julia and
not on the program, and the builder keeps it. So a build has two rows: from nothing, and with this image. The control and the build after an edit have only the second one.

**The version of Julia.** The command measures the Julia that runs it. Another version needs another folder and no change of the command.

**The tests in Julia.** The tests compile when they run, as in each package of Julia. The rows are: a run after an edit in a new process, the first run with the compile of the
program, the first run with the compiled program, and a run again in the same process.

## 10. The rough table

Each row ran one time, or 3 to 10 times for a start, a key and an edit of an open session. These numbers show only the factor.

- **One text.** The converted text of the key press has 55,812 lines and 4,852 methods, and its hash starts with 10213041f40d0a0f. The converter at c09ba4d77 made it. Both languages compile these bytes.
  The rows of the start, the speed and the memory of the run use a second text, 5bc63bd72b737025. It differs only in three lines: the measure has one more request, `walk`.
- **What the methods do.** 852 of the 4,852 methods run in the key press and its tests. 182 only stop in Giulia, because a form of Julia has no translation yet. None of the 182 is among the 852.
- **The work is equal.** All 131 tests pass in both languages. The document and the picture are equal, byte for byte, after 500 and after 1,000 keys.
- **One function was added for this.** At key 17, the first backspace, the program in Giulia stopped: no method of `collect` fits a list of cells. The file that only Giulia gets has this method now, so its
  hash changed from 7c739ef98fe3c4d6 to f3759533c451c4e9:

  ```
  function collect(items::ACellVector)::Vector{Any}
      return collect(Any, items)
  end
  ```
- **Two commits of Giulia.** "Giulia" is the code of 72a6dff01, which is on its `main` as 1633555c4. "Before" is cac7b0f92, the `main` before this land.
- **Julia** is 1.14.0-beta2.37 of this computer, `-O2` for the package, with code for this processor. "The package" starts Julia and loads the compiled package. It has no build of an executable.
- **The computer.** 8 processors for each compile and 12 GB for each job, on 2026-12-26 between 05:38 and 06:16, beside the other jobs, with a load of 5 to 14. One processor for a run.

| Row | Giulia | Before | Julia | Giulia / Julia | Target | Holds |
|---|---|---|---|---|---|---|
| one method that few use, until all 131 tests have a result | 0.69 s | 0.59 s | 15.3 s | 0.05 | 0.1 | yes |
| one method that most use, the same | 0.75 s | 0.57 s | 11.7 s | 0.06 | 0.1 | yes |
| 50 methods of the cells and the references in one step, the same | 0.86 s | 0.86 s | 11.8 s | 0.07 | 0.1 | yes |
| a new field in the struct of the cell, the same | 2.8 s | 5.1 s | 14.9 s | 0.19 | 0.1 | **no** |
| largest memory after these four changes | 1,153, 993, 1,132, 1,975 MB | 2,108, 961, 1,434, 2,126 MB | 1,046 to 1,079 MB | 1.0 to 1.8 | 1 | **no** |
| all 131 tests again, nothing to compile, new process | 0.63 s | 0.74 s | 1.71 s | 0.37 | 1 | yes |
| all 131 tests again in a process that stays open | 0.63 s | 0.74 s | 29 ms | 22 | 1 | **no** |
| the whole text from nothing, until all 131 tests have a result | 25.0 s | 48 s | 19.8 s | 1.3 | 1 | **no** |
| processor time of the same | 66.2 s | | 30.8 s | 2.1 | 1 | **no** |
| largest memory of the same | 2,595 MB | | 1,047 MB | 2.5 | 1 | **no** |
| the executable | 9.1 MB | 9.1 MB | 148 MB | 0.06 | 1 | yes |
| the folder | 9.1 MB | 9.1 MB | 317 MB | 0.03 | 1 | yes |
| the archive | 1.0 MB | 1.0 MB | 65 MB | 0.02 | 1 | yes |
| start to the first line | 5.3 ms | 5.4 ms | 68 ms | 0.08 | 1 | yes |
| start to the first picture | 53 ms | 55 ms | 76 ms | 0.69 | 1 | yes |
| the same, with the files not in the memory | 63 ms | 61 ms | 206 ms | 0.31 | 1 | yes |
| the first key after the start, with the walk | 4.2 ms | 4.3 ms | 1.2 ms | 3.6 | 1 | **no** |
| one key press, the middle one of 1,000, with the walk | 3.08 ms | 3.13 ms | 0.49 ms, the package | 6.3 | 1 | **no** |
| the walk alone | 2.49 ms | 2.42 ms | 0.26 ms, the package | 9.6 | 1 | **no** |
| one key press without the walk | 0.48 ms | 0.49 ms | 0.23 ms, the package | 2.1 | 1 | **no** |
| one key press, the slowest one of 100, with the walk | 6.6 ms | 7.0 ms | 1.6 ms, the package | 4.2 | 1 | **no** |
| one full draw, with the walk | 12.5 ms | 12.5 ms | 3.9 ms, the package | 3.2 | 1 | **no** |
| one full draw without the walk | 10.3 ms | 10.1 ms | 3.7 ms, the package | 2.8 | 1 | **no** |
| 1,000 keys, instructions, with the walks | 64.5 G | 65.3 G | 10.2 G, the package | 6.3 | 1 | **no** |
| 1,000 keys without the walks, instructions | 9.0 G | | 3.7 G, the package | 2.5 | 1 | **no** |
| memory after the first picture | 51 MB | 51 MB | 185 MB | 0.27 | 1 | yes |
| the largest memory of the run | 271 MB | 272 MB | 224 MB | 1.2 | 1 | **no** |

What a reader must know about these rows:

- **The walk is a part of the measure, and not of the editor.** A cell computes only when something reads it. So a key and a draw end with a walk that reads each cell of the picture. In the window the paint
  does this work. A second walk has nothing to compute, and its time is the row "the walk alone". The rows "without the walk" take the middle walk of ten from each of the ten keys before them. A second
  walk has warmer caches, so these rows are a little too large in both languages. "Giulia type parameters" found that the walk hides the speed of the editor. The cause of the slow walk is the
  table of `IdSet`: it uses the numbers of `objectid` without a mix. A repair exists on a branch.
- **The small changes in Giulia run 125 of the 131 tests each time**, because these tests declare an outside effect. They need 0.48 to 0.50 s of the time in the first two rows, 0.83 s after the 50 methods, and 1.1 s after the new field.
  So the change itself is a small part of the time. The number of the functions that compile is 1, 2, 52 and 73.
- **The open process.** Giulia runs each test in a new process, and Julia runs all of them in one. So the row "a process that stays open" compares two forms with different protection.
- **The methods.** The first one is `_text_insert`, and 2 tests reach it. The second one is the read of a `ReactiveCell`. The list of the 50 methods stands in `tool/converter/measure/large-edit-methods.tsv`.
- **The file of the program in Giulia** has 9.1 MB, and 1.0 MB as an archive. Its build needs 17 s when the program is compiled, and 24 s after an edit of one small function. A file for each x86-64 processor needs 36 s.
- **The smallest program** in Giulia has 283 kB and needs 0.65 ms from its start to its end. In Julia it has 1.1 MB with `juliac --trim`, and 112 MB with the package builder.
- **The load of the library** in Giulia needs 70 s from a checkout with its history, and 0.5 s from a repository with one commit. `load` takes each commit of the history as a program. This is a finding, and nobody repairs it yet.
- **The compile in Julia** makes machine code only for what the workload uses. The tests reach 1,119 of the 13,311 functions of the program, and Giulia makes machine code for all of them.

**Two repairs on branches.** "Set": the table of `IdSet` mixes the number of an object (43a88ff49 of Giulia). "Field": the converter reads a field by its place in one step (the text 6665414c7908f90d).
The first three rows are the middle of two runs with fixed addresses in memory (`setarch -R`), on 2026-12-26 at 07:45. The other rows are from one run each.

| Row | Giulia | Set | Field | Both | Julia |
|---|---|---|---|---|---|
| one key press without the walk | 0.49 ms | 0.43 ms | 0.48 ms | 0.45 ms | 0.23 ms |
| one full draw without the walk | 9.9 ms | 9.5 ms | 8.4 ms | 8.1 ms | 3.7 ms |
| the walk alone | 2.57 ms | 0.59 ms | 2.45 ms | 0.58 ms | 0.26 ms |
| 1,000 keys without the walks, instructions, fixed addresses | 8.99 G | 8.83 G | 9.56 G | 9.30 G | 3.66 G, and 3.69 G with the text of "Field" |
| the same with the first form of this row, the addresses of each run, the least and the most of eight | 9.14, 9.48 G | 8.55, 9.03 G | 9.43, 9.98 G | 9.13, 9.41 G | |
| the first key after the start, with the walk | 4.2 ms | 1.7 ms | 4.3 ms | 1.9 ms | 1.2 ms |
| start to the first picture | 53 ms | 51 ms | 34 ms | 32 ms | 76 ms |

- **The field read makes a draw 15 % faster, and leaves the time of a key as it is.** An earlier run gave 0.53 ms for a key, and this was noise. In Giulia the keys need about 5 % more instructions with this text, and in Julia the same
  number. The cause is not known. "Giulia converter 2" repaired one part of it: `collect` of a file that only Giulia gets had no result type. Its own count, with other addresses, gives 3 % less for the new text.
- **The walk behind each key.** The first form of this row took walks of one picture away from keys that change the picture. So the row rose when the walk got cheaper: 9.71 G for "Field", and 3.91 G for the same text in Julia.
  From these numbers I first concluded that the text has more work for a key, and this was wrong. Now each key has one more walk directly behind it. The walk is 6.3 G of the 10.0 G of Julia, and 55.6 G of the 64.6 G of Giulia.
- **The addresses of a run change its instructions by up to 6 %**, as eight runs of each program show. "Giulia type parameters" found one cause, a small table of types that uses addresses. So a comparison of two versions needs fixed addresses.

**The sizes in Julia** for the final text are 148 MB for the smallest executable with its image, 317 MB for its folder, 177 MB for the folder without the compiler of Julia, and 65 MB for the archive. They are equal
to those of the older text fdd758088132e729, with 55,543 lines. The table has one build of the older text for each way:

| Way | Executable with its image | Folder | Folder without the compiler of Julia | Archive |
|---|---|---|---|---|
| package builder | 180 MB | 348 MB | 209 MB | 71.8 MB |
| package builder without metadata | 148 MB | 316 MB | 176 MB | 65.1 MB |
| `juliac` | 208 MB | 432 MB | not possible: a key press is 3.6 times slower without it | 85.9 MB |
| the original packages, package builder | 324 MB | 492 MB | 353 MB | 95.9 MB |
| the smallest program, package builder without metadata | 112 MB | 281 MB | | |

`juliac --trim` refuses the editor: 146 calls of the converted text whose method it does not know before the run, and 90 calls of the original packages. I tried each one time.

**Without a guarantee.** An open session with Revise, from the save of the file until all tests have a result. The user, 2026-12-26 at 01:28: "Revise is unreliable, you are not comparing apples to apples".

| Row | Julia | The original packages | The session and a new process agree |
|---|---|---|---|
| one method that few use | 0.08 s, the first edit of a session 0.8 s | 0.04 s, the first edit of a session 4.4 s | yes |
| one method that most use | 2.4 s | 4.6 s | yes |
| 50 methods in one step | 6.1 s | 8.4 s | yes |
| a new field in the struct of the cell | 10.4 s | 30 s | **NO**: in the session 6 of the 131 tests fail with the converted text, and 75 of 129 with the original packages. In a new process all pass |

**Julia as a person uses it today.** The original packages, one run each on 2026-12-26 between 01:39 and 02:50, in jobs with other limits. They have 129 tests.

| Row | The original packages |
|---|---|
| one method that few use, until all tests have a result | 23.0 s |
| one method that most use, the same | 23.9 s |
| 50 methods in one step, the same | 25.9 s |
| a new field in the struct of the cell, the same | 26.4 s |
| from nothing, until all tests have a result | 31.2 s |
| the largest memory of a compile | 1,078 MB |
| the largest memory of the run | 340 MB |

A whole editor has more tests. All parts of the editor needed 70 to 72 minutes as a sum on 2026-09-25, by the testing guide.

## 11. The cycle of an agent

The user, 2026-12-26 at 01:34: "Be realistic and try to measure for the agentic development cycle". The form is a proposal of the coordinator of the Giulia sessions.

**The size of a real change.** The coordinator counted 573 commits on `main` since 2026-11-01 that change the kernel, the platform or the JSON domain. The middle one has 65 lines in 2 files, a
quarter has more than 151 lines, and a tenth more than 305.

**Cycle A: one agent with 8 processors.** Its number is the sum of these parts, with each part beside it, and the largest memory of all processes:

1. a new place for the work, until the first edit is possible, and its disk
2. the change arrives with one mistake, until the agent can read the error
3. the repaired change, until the tests that reach it have a result
4. three more rounds of 5 to 13 lines, each like part 3
5. before the land, until every test has a known result

**The changes are real commits.** The command starts from the text of today without this one commit, and replays it. The commit must go back cleanly, its methods must stand in the converted
text, and tests must reach it. Four commits fit:

| Name | Commit | Size | What it changes | Tests that reach it |
|---|---|---|---|---|
| selection | 20a53c189 | 46 lines, 1 file | how a selection is read and written | 4 |
| cell | 00d0f77e0 | 158 lines, 1 file | 10 methods and the struct of the cell | 47 |
| template | f3e382e85 | 35 lines, 1 file | the printer of the projection templates, and a struct | 4 |
| projection | c548956c9 | 64 lines, 18 files | the types of the fields of the wrapper projections | 2 |

The largest one has 158 lines. No commit near 300 lines fits: git can not take it back, or its state before has a table in a constant, which Giulia does not take, or its methods are
not in the text. The mistake is a call with a wrong argument, and the rounds are small changes that keep each result. The patches stand in `tool/converter/measure/cycle`.

**Cycle A with the same text in both languages**, one time each on 2026-12-26 between 06:47 and 07:00, 8 processors, 12 GB, beside other work. "Giulia" and "before" are the two commits of section 10.

| Part | selection: before | Giulia | Julia | cell: before | Giulia | Julia |
|---|---|---|---|---|---|---|
| **the whole cycle** | **11.8 s** | **10.2 s** | **54.4 s** | **23.0 s** | **13.0 s** | **63.9 s** |
| processor time | 13.4 s | 11.7 s | 97.1 s | 24.2 s | 14.2 s | 107 s |
| a new place | 4 ms | 5 ms | 7 ms | 4 ms | 3 ms | 5 ms |
| the mistake, until its error is there | 2.5 s | 3.2 s | 3.3 s | **17.0 s** | **7.8 s** | 6.8 s |
| the repaired change, until its tests have a result | 5.8 s | 3.7 s | 12.6 s | 2.9 s | 2.0 s | 13.7 s |
| the three rounds | 1.5, 0.7, 0.8 s | 1.5, 0.6, 0.8 s | 10.4, 10.6, 12.3 s | 1.1, 0.6, 0.8 s | 1.2, 0.6, 0.8 s | 16.9, 12.5, 11.3 s |
| all tests at the end | 0.5 s | 0.6 s | 5.2 s | 0.5 s | 0.6 s | 2.7 s |
| the largest memory | 2,646 MB | 3,041 MB | 1,075 MB | 2,592 MB | 2,286 MB | 1,102 MB |

- **The factor of the whole cycle**, Giulia divided by Julia, is 0.19 for `selection` and 0.20 for `cell`. Before the land it was 0.22 and 0.36. The proposal of 0.1 does not hold.
- **The first edit in a new branch is the slow part.** For `cell`, Giulia is slower there than Julia. The edit is one `set` with 12 definitions, two of them structs, and one `delete`. The rounds behind it hold 0.1.
  "Giulia cells test" found one cause: a new branch has no process that holds its program, so its first edit reads the program again. A repair is in work.
- **The memory of Giulia is a peak without a pause.** The process that holds the program has 1,458 MB directly after the first `set` of the whole text, and 399 MB after one second without a request. So
  about 1.06 GB is garbage, which it gives back in its first pause. After a new start of the server it has 95 MB. The steps of the cycle have no pause between them, and a real agent makes pauses.
  So a second run of `selection` waited 3 s before each edit. Its peak was 2,170 MB, and 748 MB stayed at the end of a pause. In Julia no process stays between two edits.
- **One run is not exact.** The same second run gave the times of the cycle again: 7.5 s in all, and 1.8 s, 3.0 s, 1.1 s, 0.5 s, 0.7 s and 0.5 s for its parts. The table has the first run, with 10.2 s.
- **The first edit after a new start of the server** needs 3.5 s, and the later ones 0.6 s. Before the land it needed 5.8 s.
- **The two languages stop at the mistake in another way.** Giulia names the call that has no method, before a test runs. In Julia the compile ahead runs the program and stops at the call.
- **The times come from a run of their own.** A read of the memory stops a process for a moment. So Giulia does the cycle two times in new stores, one time for the memory and one time for the times. In Julia the read comes five
  times in a second. An earlier run with 50 reads in a second gave the same times: 11.6 s and 54.9 s for `selection`.

**Cycle A in Julia with the original packages**, "Julia as a person uses it today", one time each on 2026-12-26:

| Part | selection | cell | template | projection |
|---|---|---|---|---|
| **the whole cycle** | **103 s** | **107 s** | **103 s** | **93 s** |
| processor time | 154 s | 159 s | 154 s | 136 s |
| a new place | 0.07 s | 0.06 s | 0.06 s | 0.06 s |
| the error of the mistake | 12.9 s | 16.4 s | 14.0 s | 10.8 s |
| the repaired change | 22.4 s | 23.3 s | 21.7 s | 19.1 s |
| the three rounds | 21.7, 21.1, 21.8 s | 22.5, 22.1, 20.9 s | 21.5, 21.4, 21.6 s | 19.7, 20.0, 20.1 s |
| all tests at the end | 2.9 s | 2.2 s | 3.1 s | 3.2 s |
| the largest memory | 1,101 MB | 1,107 MB | 1,102 MB | 1,083 MB |
| the disk of the place | 221 MB | 221 MB | 221 MB | 209 MB |

- **The place** has its own copy of the sources, and hard links to the compiled files. Each process of the place sees it at the path of the kept files, so they are valid there. The worktree tool
  of this repository works in the same way: a place of the whole editor needed 0.5 s and 184 MB.
- **The mistake stops the compile.** The compile ahead of the package runs the program, so the error comes before a test starts. A mistake in a method that neither the program nor a test uses
  gives no error in Julia.

**Cycle B: four agents at the same time** with 16 processors together, each with another one of the four changes. Its numbers are the time until the last one is done, the largest memory and the
disk. In Julia each agent has its own place. In Giulia all four work in one store, because this is its normal use. So one agent can find an answer that the other one stored. Julia has nothing that is the same.

Only two of the four changes have texts. So the first run has **two agents with 8 processors together**, which is again 4 for each agent. One run on 2026-12-26 at 07:19, 16 GB, Giulia 72a6dff01:

| Row | Giulia | Julia |
|---|---|---|
| **until the last agent is done** | **16.0 s** | **65.1 s** |
| processor time of both | 30.0 s | 201 s |
| `selection`: alone, and beside the other one | 10.2 s, 12.9 s | 54.4 s, 54.1 s |
| `cell`: alone, and beside the other one | 13.0 s, 13.4 s | 63.9 s, 63.1 s |
| the largest memory of all processes | 3,849 MB | 2,123 MB |
| the disk | the store grows from 566 MB to 746 MB | 70 MB for both places |
| the file `store.sqlite-wal`, before and after | 299 MB, 408 MB | |

The 16.0 s have more in them than the longer cycle: the merge of each agent into `main`, and a run of the tests of `main` before the work. After both merges, all 131 tests pass in `main`.
A compile of one agent in Julia uses about 1.8 processors, so two agents do not disturb each other there.

The file `store.sqlite-wal` stays small here. Four clients that edit with no pause made this file grow to 6.7 GB beside 1.4 GB of data, and `giulia collect` then needed more than 200 s (fault 171 of
Giulia, the cause is not proven).

## 12. The window

Program W, the editor in its window, one run for each row on 2026-12-26. The session "Giulia projectured" made the text. It has 49,465 lines, its hash starts with 390b931d23f188fd, and it has the faster read of a field. The program takes 1,000 keys, clicks
and new sizes through the queue of SDL, with a new window for each 25 of them. It draws into memory with the driver `dummy`. It writes 1,040 lines about the document and the pixels. These lines are equal in the original
packages and in the text in Julia, byte for byte.

| Row | Giulia | Julia |
|---|---|---|
| compile from nothing, 8 processors | 19.4 s | 27.4 to 38.2 s in four runs |
| processor time of the same | 58.3 s | 53 to 64 s |
| the largest memory of the job of this compile, with the text before | 2.8 GB | 1.7 GB |
| from the start to the end, with one window and one input | 0.106 s | 0.24 s |
| open the window and draw the first picture | 90 ms | 77 ms |
| the first key | 1.36 ms | 0.77 ms |
| one key, the middle one of 1,000 | 1.02 ms | 0.27 ms |
| one key, the mean of 1,000 | 1.70 ms | 0.92 ms |
| 40 new windows, in the run of the 1,000 inputs | 3.44 s | 2.84 s |
| the 1,000 inputs, without the windows and the checks | 3.25 s | 2.33 s |
| the whole run of the 1,000 inputs | 8.0 s | 7.1 s |
| the largest memory of the run | 281 MB | 321 MB |
| the largest memory with one window | 76 MB | 285 MB |
| the executable, without the library of SDL | 8.8 MB | not built |
| the archive of the executable | 1.1 MB | not built |

- **The compile of Julia varies.** The four runs needed 27.4, 32.3, 34.4 and 38.2 s: two of them with this text, and one with each of the two texts before it. A fifth run needed 54.5 s and 84 s of processor time. Other work
  disturbed it, so the table does not have it.
- **The middle key hides a part of the work.** A few keys paint much more than the others, so the table also has the mean.
- **One known cause makes a key slow.** `_FRAME_PART_MEASUREMENT_NAMES` is a constant in the editor and a function in the converted text, so each frame makes this table again, in both languages. "Giulia projectured" found it. In its
  trial with one table for the whole run, on an older text, the middle key needed 0.46 ms in Giulia and 0.28 ms in Julia. The text of section 13 has this repair.
- **Without the faster read of a field** (the text e70e68e5b2c24df0), Giulia needed 119 ms for the first picture, 4.33 s for the 40 windows and 1.09 ms for the middle key.

The checks walk through each byte of 240 pictures. They need 1.5 s in Giulia and 1.8 s in Julia, and only the row of the whole run has them. "Giulia projectured" measured Giulia 1633555c4, and this session measured Julia, each one in its own job.
The compile of Julia runs the 1,000 inputs one time, because Julia finds out in this way what to compile. This run alone needs about 7 s. The version of this measure is a script, and not the command of the plan. So step 3 of the plan is still open.

## 13. The numbers at the land of this command

On 2026-12-26 between 10:08 and 11:18, one short run for each row, 8 processors and 12 GB for each compile. Three things changed since section 10:

- **Giulia is 101245b2a**, its `main` of 10:16. It has the repaired table of `IdSet`, a new branch takes the process that holds the program of its parent, the memory repairs, and a dictionary copy that is faster.
- **The converter is d7b4abc60**, which is on `main`. It reads a field by its place. The text a080d69483aba12b has 55,847 lines. 179 of its methods only stop in Giulia, in place of 182.
- **One text for all rows but two.** The cycle of an agent keeps the text 10213041f40d0a0f, because only this text has the states before and behind each commit. The window has its own text, f3a0d5f4323a7502.

All 131 tests pass in both languages. The document and the picture are equal, byte for byte, after 1,000 keys. The measure is the command of the branch, with the request `walk` and the walk behind each key.

| Row | Giulia | Before, section 10 | Julia | Before | Giulia / Julia |
|---|---|---|---|---|---|
| the cycle of an agent, `selection` | 3.29 s, 3.53 s | 10.2 s, 7.5 s | the same run | 54.4 s | 0.06 |
| the cycle of an agent, `cell` | 9.81 s, 9.77 s | 13.0 s | the same run | 63.9 s | 0.15 |
| the largest memory of these cycles | 823 MB, 2,751 MB | 3,041 MB, 2,286 MB | the same run | 1,075 MB, 1,102 MB | 0.77, 2.5 |
| the same, with a pause of 3 s before each edit | 773 MB, 2,644 MB | 2,170 MB | | | |
| at the end of such a pause | 559 MB, 1,613 MB | 748 MB | | | |
| two agents, until the last one is done | 11.1 s | 16.0 s | the same run | 65.1 s | 0.17 |
| one method that few use, until all 131 tests have a result | 0.45 s | 0.69 s | 14.6 s | 15.3 s | 0.03 |
| one method that most use, the same | 0.50 s | 0.75 s | 12.0 s | 11.7 s | 0.04 |
| 50 methods in one step, the same | 0.61 s | 0.86 s | 11.1 s | 11.8 s | 0.06 |
| a new field in the struct of the cell, the same | 2.20 s | 2.8 s | 15.1 s | 14.9 s | 0.15 |
| the first edit after a new start of the server | 1.42, 1.23, 1.24 s | 3.5 s | | | |
| largest memory after these four changes | 725, 583, 706, 1,651 MB | 1,153, 993, 1,132, 1,975 MB | 1,083, 1,051, 1,062, 1,086 MB | 1,046 to 1,079 MB | 0.55 to 1.5 |
| all 131 tests again, nothing to compile, new process | 0.41 s | 0.63 s | 1.39 s | 1.71 s | 0.30 |
| the whole text from nothing, until all 131 tests have a result | 22.9 s | 25.0 s | 16.2 s | 19.8 s | 1.4 |
| processor time of the same | 67.8 s | 66.2 s | 26.5 s | 30.8 s | 2.6 |
| largest memory of the same | 2,251 MB | 2,595 MB | 1,031 MB | 1,047 MB | 2.2 |
| the executable, the archive | 9.1 MB, 1.0 MB | the same | 147 MB, 65 MB | 148 MB, 65 MB | 0.06, 0.02 |
| start to the first line | 6.3 ms | 5.3 ms | 62, 67 ms | 68 ms | 0.10 |
| start to the first picture | 28 ms | 53 ms | 71, 75 ms | 76 ms | 0.39 |
| the same, with the files not in the memory | 34 ms | 63 ms | 198 ms | 206 ms | 0.17 |
| the first key after the start, with the walk | 1.9 ms | 4.2 ms | 1.2 ms | 1.2 ms | 1.7 |
| the walk alone | 0.60 ms | 2.49 ms | 0.27 ms | 0.26 ms | 2.2 |
| one key press without the walk | 0.46 ms | 0.49 ms | 0.24 ms | 0.23 ms | 1.9 |
| one full draw without the walk | 8.25, 8.41 ms | 9.9 ms | 3.95, 3.93 ms | 3.7 ms | 2.1 |
| 1,000 keys without the walks, instructions | 9.22 G | 9.0 G | 3.66 G | 3.7 G | 2.5 |
| memory after the first picture | 32 MB | 51 MB | 185 MB | 185 MB | 0.17 |
| the largest memory of the run | 264 MB | 271 MB | 222 MB | 224 MB | 1.2 |

- **The compile from nothing got no worse for Giulia.** Julia needed 19.8 s before and 16.2 s now, with the same work: 207.2 G and 207.6 G instructions. So other work on the computer made the earlier run slow, and the factor
  1.3 of section 10 was too good for Giulia.
- **The 5 % more instructions for a key with the field read are open.** The new text needs 9.22 G. This is less than the 9.30 G of "Both" in section 10, and more than the 8.83 G without the field read.
- **The first line comes 1 ms later in Giulia** than in section 10, with the same work: 7.79 M and 7.80 M instructions from the start to the end. So other work on the computer is the probable cause.
- **Two statements of an earlier form of the document came from other sessions**, for the text of section 10: Giulia looks up a type, a field or a method 289,000 times in one draw, and Julia 40,000 times ("Giulia type parameters"). The first
  edit of `cell` checks 1,450 functions again ("Giulia cells test"). The document has them without the numbers now, because nobody counted them for the new text.

**The window**, the text f3a0d5f4323a7502 of "Giulia projectured", from d37ba61ac on `main`. It makes three constant tables one time at its start. The earlier text made one of them again for each frame. Both languages wrote the
same 1,040 lines. The runs of the two languages took turns on one processor. A row of the keys is the middle of eight runs, and the other rows are the middle of three to five.

| Row | Giulia | Before, section 12 | Julia | Before | Giulia / Julia |
|---|---|---|---|---|---|
| compile from nothing, 8 processors | 18.0, 18.3 s | 19.4 s | 26.0, 26.0, 35.0 s | 27.4 to 38.2 s | 0.5 to 0.7 |
| processor time of the same | 57.5, 57.7 s | 58.3 s | 51 to 61 s | 53 to 64 s | 0.9 to 1.1 |
| from the start to the end, with one window and one input | 0.10 s | 0.106 s | 0.24 s | 0.24 s | 0.43 |
| open the window and draw the first picture | 91 ms | 90 ms | 81 ms | 77 ms | 1.1 |
| the first key | 0.71 ms | 1.36 ms | 0.93 ms | 0.77 ms | 0.76 |
| one key, the middle one of 1,000 | 0.48 ms | 1.02 ms | 0.26 ms | 0.27 ms | 1.8 |
| one key, the mean of 1,000 | 1.13 ms | 1.70 ms | 0.94 ms | 0.92 ms | 1.2 |
| 40 new windows, in the run of the 1,000 inputs | 3.42 s | 3.44 s | 2.91 s | 2.84 s | 1.2 |
| the 1,000 inputs, without the windows and the checks | 2.54 s | 3.25 s | 2.40 s | 2.33 s | 1.1 |
| the whole run of the 1,000 inputs | 8.4 s | 8.0 s | 7.2 s | 7.1 s | 1.2 |
| the largest memory of the run | 274 MB | 281 MB | 330 MB | 321 MB | 0.83 |
| the largest memory with one window | 67 MB | 76 MB | 284 MB | 285 MB | 0.24 |
| the executable, without the library of SDL, and its archive | 8.4 MB, 1.0 MB | the same | not built | not built | |

- **The memory in section 12 has another unit.** One MB is 1,000 kB there, and 1,024 kB here. In the unit of this section, the four older values are 274, 313, 74 and 278 MB.
- **"Giulia projectured" measured the same text** with Giulia 1633555c4 at 10:04, when the computer had less other work: a mean key of 1.06 ms, and 0.84 ms in Julia. So the factor is about the same.
- **The newer Giulia is no faster for a key of the window.** In 6 runs in turn with fixed addresses, f1feb2a61 needed 14.08 to 14.18 G instructions for one start and 1,001 keys, and 1633555c4 needed 14.33 to 14.43 G. The times of both overlap.

**The effect of the new order of the fields alone**, on 2026-12-26 between 12:02 and 12:17. 655f5f9b4 of Giulia puts the fields whose size depends on a type parameter behind the others in memory. So the code reads each other
field at a fixed place. The two texts are those of the tables above, and Julia ran again in turn with Giulia. The document in `documentation/evidence` never had these rows. Two more changes of
the text came to `main` in the same hour, and the measure of section 14 replaced all rows.

| Row | Giulia 101245b2a | Giulia 655f5f9b4 | Julia, the same hour | Giulia / Julia |
|---|---|---|---|---|
| 1,000 keys without the walks, instructions | 9.22 G | 7.89 G | 3.66 G | 2.2 |
| one key press without the walk | 0.46, 0.46 ms | 0.42, 0.41 ms | 0.25, 0.24 ms | 1.7 |
| one full draw without the walk | 8.4, 8.2 ms | 7.6, 7.2 ms | 4.2, 3.7 ms | 1.9 |
| the walk alone | 0.59, 0.60 ms | 0.50, 0.49 ms | 0.27 ms | 1.8 |
| start to the first picture | 28.5, 28.2 ms | 28.8, 27.2 ms | 69, 71 ms | 0.40 |
| the whole text from nothing, until all 131 tests have a result | 22.9 s | 22.1 s | 16.2 s, not measured again | 1.4 |
| largest memory of the same | 2,251 MB | 2,559 MB | 1,031 MB, not measured again | 2.5 |
| the window: one key, the mean of 1,000 | 1.13 ms | 1.10 ms | 0.93 ms | 1.2 |
| the window: one key, the middle one of 1,000 | 0.48 ms | 0.45 ms | 0.26 ms | 1.8 |
| the window: compile from nothing, 8 processors | 18.0, 18.3 s | 19.0, 17.9 s | | |

- **The instructions show the effect best:** 14 % fewer for the keys. Two runs of one version give the same number. The times have the noise of other work: the runs of the 1,000 inputs in the window needed 7.2 to 8.6 s in Giulia and
  7.6 to 9.0 s in Julia in this hour, so the plan does not compare them.
- **The peak of the memory of the first compile changes from run to run.** Section 10 has 2,595 MB, and the two runs here have 2,251 and 2,559 MB. One run for each version does not show a change.

## 14. The numbers with the types of `@document`

On 2026-12-26 between 12:43 and 13:43, the complete measure with new texts. Three things changed since the first tables of section 13:

- **Giulia is 655f5f9b4.** It puts the fields with a fixed size first in memory.
- **The converter is 64031cd7a**, which is on `main` with 849ea0ab2. The methods of `@document` write the type of a document without its cells, so the converter needs no replacement for it. Two closures of the cells name the type
  of their argument.
- **The texts are new.** The key press is 0c8719d6f7b99c3b, with 56,911 lines, 4,875 methods and 157 methods that only stop. 851 methods run in the key press and its tests, and none of the 157 is one of them. The window is
  6abb67a60598e8c9, from 849ea0ab2. The change of an agent keeps 10213041f40d0a0f.

All 131 tests pass in both languages, the document and the picture are equal after 1,000 keys, and the 1,040 lines of the window are equal. A cell with two values has both runs. The document has the faster one of each language,
because other work on the computer only adds time.

| Row | Giulia | Before, section 13 | Julia | Before | Giulia / Julia |
|---|---|---|---|---|---|
| 1,000 keys without the walks, instructions | 7.20, 7.20 G | 9.22 G | 3.68, 3.67 G | 3.66 G | 2.0 |
| one key press without the walk | 0.38, 0.40 ms | 0.46 ms | 0.26, 0.23 ms | 0.24 ms | 1.7 |
| one full draw without the walk | 6.85, 6.83 ms | 8.25, 8.41 ms | 3.89, 3.50 ms | 3.95, 3.93 ms | 1.9 |
| the walk alone | 0.50, 0.50 ms | 0.60 ms | 0.24, 0.24 ms | 0.27 ms | 2.1 |
| the first key after the start, with the walk | 1.63, 1.66 ms | 1.9 ms | 1.22, 1.09 ms | 1.2 ms | 1.5 |
| start to the first line | 6.1, 5.8 ms | 6.3 ms | 66, 59 ms | 62, 67 ms | 0.10 |
| start to the first picture | 25.9, 25.9 ms | 28 ms | 75, 71 ms | 71, 75 ms | 0.36 |
| the same, with the files not in the memory | 32.0, 32.5 ms | 34 ms | 199, 187 ms | 198 ms | 0.17 |
| memory after the first picture | 32, 31 MB | 32 MB | 185 MB | 185 MB | 0.17 |
| the largest memory of the run | 266, 265 MB | 264 MB | 222 MB | 222 MB | 1.2 |
| the executable, the archive | 9.5 MB, 1.1 MB | 9.1 MB, 1.0 MB | 148 MB, 65 MB | 147 MB, 65 MB | 0.06, 0.02 |
| the whole text from nothing, until all 131 tests have a result | 24.5, 25.5 s | 22.9 s | 18.6, 18.2 s | 16.2 s | 1.3 |
| processor time of the same | 69.5, 71.0 s | 67.8 s | 31.7, 28.9 s | 26.5 s | 2.4 |
| largest memory of the same | 2,408, 2,625 MB | 2,251 MB | 1,045, 1,037 MB | 1,031 MB | 2.3 |
| one method that few use, until all 131 tests have a result | 0.43 s | 0.45 s | 16.0, 14.3 s | 14.6 s | 0.03 |
| one method that most use, the same | 0.51 s | 0.50 s | 12.2, 12.4 s | 12.0 s | 0.04 |
| 50 methods in one step, the same | 0.61 s | 0.61 s | 12.8, 11.3 s | 11.1 s | 0.05 |
| a new field in the struct of the cell, the same | 2.43 s | 2.20 s | 15.8, 15.1 s | 15.1 s | 0.16 |
| the first edit after a new start of the server | 1.23, 1.21, 1.20 s | 1.42, 1.23, 1.24 s | | | |
| all 131 tests again, nothing to compile, new process | 0.45, 0.41 s | 0.41 s | 1.57, 1.49 s | 1.39 s | 0.28 |
| the cycle of an agent, `selection` | 3.70, 3.66, 3.60, 3.60 s | 3.29, 3.53 s | not measured again | 54.4 s | 0.07 |
| the cycle of an agent, `cell` | 10.6, 10.7 s | 9.81, 9.77 s | not measured again | 63.9 s | 0.17 |
| the largest memory of these cycles | 826, 2,740 MB | 823, 2,751 MB | not measured again | 1,075, 1,102 MB | 0.77, 2.5 |
| two agents, until the last one is done | 12.5 s | 11.1 s | not measured again | 65.1 s | 0.19 |
| the window: one key, the mean of 1,000 | 1.07 ms | 1.13 ms | 0.92 ms | 0.94 ms | 1.2 |
| the window: one key, the middle one of 1,000 | 0.43 ms | 0.48 ms | 0.26 ms | 0.26 ms | 1.7 |
| the window: the first key | 0.65 ms | 0.71 ms | 0.98 ms | 0.93 ms | 0.66 |
| the window: open it and draw the first picture | 87 ms | 91 ms | 80 ms | 81 ms | 1.1 |
| the window: the whole run of the 1,000 inputs | 7.29, 7.24, 7.21 s | 8.4 s | 7.19, 6.98, 6.80 s | 7.2 s | 1.1 |
| the window: compile from nothing, 8 processors | 18.8, 19.4 s | 18.0, 18.3 s | 26.6, 26.7, 36.0 s | 26.0, 26.0, 35.0 s | 0.5 to 0.7 |
| the window: the largest memory of the run | 274 MB | 274 MB | 328 MB | 330 MB | 0.84 |

- **The keys need 22 % fewer instructions.** The order of the fields took away 14 % (section 13), from 9.22 to 7.89 G. The new text took away 9 % of the rest, from 7.89 to 7.20 G. A draw went from 8.3 to 6.8 ms.
- **The compile from nothing has more work in both languages.** The new text has 1,064 lines more. Julia needs 2.2 to 2.4 % more instructions for it: 212.1 and 212.6 G in place of 207.6 G. Nobody counted the instructions in Giulia. The rest
  of the difference in time is the computer, because the two runs of Julia with equal work have 18.6 and 18.2 s, and the run of section 13 has 16.2 s.
- **The change of an agent is not slower in the new Giulia.** The first runs were 8 % slower than those of section 13, at the same load. So both versions ran in turn, two times each: 101245b2a needed 3.60 and 3.57 s, and
  655f5f9b4 needed 3.60 and 3.60 s. The whole command had 2,890 and 2,892 G instructions with the first, and 2,892 and 2,894 G with the second. So the cause is the computer in this hour.
- **A second run of the small edits in one store is not valid.** The store already has the answers of the first run, so the server compiles 0 functions. The table has only the first run in Giulia.
- **The first rows of Julia had more other work beside them:** the load was 14 to 17, and 5 for Giulia. So the compile rows ran again in both languages, one after the other.
- **The number of functions is counted again** by "Giulia compiler parallelism" for this text: the 131 tests run 3,288 of the 14,071 functions of the machine code. The older pair, 1,119 of 13,311, belongs to another text.
- **146 refused calls of `juliac --trim`** (section 10) belong to the text 10213041f40d0a0f. Nobody counted them again.

## 15. The numbers of the evening, with the newest text

On 2026-12-26 between 18:30 and 19:57, two runs of each time, Giulia and Julia in turn. The larger change of an agent has a third run, because its two runs differ by more than 10 %. The start and the speed have four runs for the same reason. Three things changed since section 14:

- **Giulia is 1005c9cdd**, its `main` of 18:28.
- **The converter is e0091d950.** It writes `getfield` with a number itself, and it writes fewer methods.
- **Two texts are new.** The key press is 9bba7c92ad7fffc2, with 53,229 lines, 5,116 definitions and 137 methods that only stop. The window is 810c81501ada698d, with 66,805 lines. The change of an agent keeps 10213041f40d0a0f.

All 131 tests pass in both languages, the document and the picture are equal after 1,000 keys, and the 1,040 lines of the window are equal.

**How to read the table.** "Load" is the average number of threads that ran or waited in the minute before the start of the run, the first number for Giulia and the second for Julia. The computer has 32 threads. A star marks a load over 12.
"Before" is the measure of 12:43 to 13:43, section 14. Only the change of an agent has the same text in both measures. Each other row has a new text, so it does not show a change of Giulia alone.

| Row | Giulia | Before | Julia | Before | Giulia / Julia | Load |
|---|---|---|---|---|---|---|
| the change of an agent, `selection`, 46 lines | 3.56, 3.60 s | 3.60 s | 55.2, 51.7 s | 54.4 s | 0.07 | 14*, 11; 9, 14* |
| the change of an agent, `cell`, 158 lines | 9.74, 10.9, 11.1 s | 10.6 s | 57.2, 55.9, 63.7 s | 63.9 s | 0.17 | 11, 9, 19*; 13*, 10, 20* |
| processor time of both changes | 4.6, 11.2 s | 4.6, 12.0 s | 92.9, 96.8 s | 97.1, 107 s | 0.05, 0.12 | the same runs |
| largest memory of both, cap 12 GB | 811, 2,719 MB | 826, 2,740 MB | 1,057, 1,088 MB | 1,075, 1,102 MB | 0.77, 2.5 | the same runs |
| the same, with a pause of 3 s before each edit | 792, 2,600 MB | 783, 2,736 MB | | | | |
| at the end of such a pause | 551, 1,606 MB | 561, 1,622 MB | | | | |
| two agents, until the last one is done | 11.4, 12.0 s | 12.5 s | 64.6, 63.1 s | 65.1 s | 0.18 | 11, 12; 10, 10 |
| largest memory of two agents, cap 12 GB | 2,810, 2,739 MB | 2,559 MB | 2,118, 2,147 MB | 2,123 MB | 1.3 | the same runs |
| the whole text from nothing, until all 131 tests have a result | 23.2, 22.7 s | 24.5 s | 18.1, 18.3 s | 18.2 s | 1.3 | 21*, 12; 22*, 22* |
| processor time of the same | 71.9, 68.6 s | 69.5 s | 30.1, 29.8 s | 28.9 s | 2.3 | the same runs |
| largest memory of the same, cap 12 GB | 2,676, 2,564 MB | 2,408 MB | 1,051, 1,002 MB | 1,037 MB | 2.4 | the same runs |
| the same text with a cap of 6 GB, time | 27.9, 28.4 s | not measured | not measured | | | 11, 13* |
| largest memory of the same, cap 6 GB | 1,558, 1,540 MB | not measured | not measured | | | 11, 13* |
| one method that few use, until all 131 tests have a result | 0.48, 0.47 s | 0.43 s | 15.3, 14.8 s | 14.3 s | 0.03 | 14*, 11; 22*, 22* |
| one method that most use, the same | 0.52, 0.48 s | 0.51 s | 12.9, 12.5 s | 12.2 s | 0.04 | the same runs |
| 50 methods in one step, the same | 0.59, 0.67 s | 0.61 s | 12.5, 12.4 s | 11.3 s | 0.05 | the same runs |
| a new field in the struct of the cell, the same | 2.11, 2.37 s | 2.43 s | 15.5, 15.4 s | 15.1 s | 0.14 | the same runs |
| largest memory after these four changes, cap 12 GB | 651, 524, 650, 1,639 MB | up to 748, 1,585 MB | 1,011 to 1,071 MB | 1,045 to 1,118 MB | 0.5 to 1.6 | the same runs |
| the first edit after a new start of the server | 1.21, 1.24, 1.25 s | 1.20 s | | | | 12 |
| all 131 tests again, nothing to compile, new process | 0.42, 0.51 s | 0.41 s | 1.66, 1.63 s | 1.49 s | 0.26 | 12, 19*; 22*, 22* |
| the executable, the archive | 7.6 MB, 1.0 MB | 9.5 MB, 1.1 MB | 147 MB, 65 MB | 148 MB, 65 MB | 0.05, 0.01 | |
| start to the first line | 6.3, 5.9, 5.5, 5.4 ms | 5.8 ms | 81, 71, 65, 62 ms | 59 ms | 0.09 | 14*, 13*, 15*, 11; 16*, 15*, 10, 14* |
| start to the first picture | 27.7, 26.8, 24.7, 24.4 ms | 25.9 ms | 91, 80, 74, 70 ms | 71 ms | 0.35 | the same runs |
| the same, with the files not in the memory | 33.8, 31.5, 29.9, 30.8 ms | 32.0 ms | 261, 247, 234, 228 ms | 187 ms | 0.13 | the same runs |
| the first key after the start, with the walk | 2.19, 1.83, 1.61, 1.65 ms | 1.63 ms | 1.92, 1.43, 1.25, 1.09 ms | 1.09 ms | 1.5 | the same runs |
| one key press without the walk | 0.38, 0.36, 0.32, 0.32 ms | 0.38 ms | 0.45, 0.28, 0.24, 0.22 ms | 0.23 ms | 1.4 | the same runs |
| one full draw without the walk | 6.86, 6.40, 5.81, 5.94 ms | 6.83 ms | 7.81, 4.83, 3.99, 4.00 ms | 3.50 ms | 1.5 | the same runs |
| the walk alone | 0.56, 0.56, 0.51, 0.51 ms | 0.50 ms | 0.45, 0.28, 0.25, 0.24 ms | 0.24 ms | 2.1 | the same runs |
| 1,000 keys without the walks, instructions | 6.05 G in all four | 7.20 G | 3.51, 3.88, 3.55, 3.22 G | 3.67 G | 1.6 to 1.9 | the same runs |
| memory after the first picture | 29 MB | 31 MB | 183 MB | 185 MB | 0.16 | the same runs |
| the largest memory of the run | 263 MB | 265 MB | 219 MB | 222 MB | 1.2 | the same runs |
| the window: compile from nothing, 8 processors | 20.0, 20.9 s | 18.8 s | 42.5, 33.9, 31.7 s | 26.6 s | 0.5 to 0.6 | 10, 9; not noted, 11, 12 |
| the window: from the start to the end, with one window and one input | 0.12 s | 0.10 s | 0.27 s | 0.23 s | 0.44 | 11 |
| the window: open it and draw the first picture | 106 ms | 87 ms | 99 ms | 80 ms | 1.1 | 11 |
| the window: the first key | 0.65 ms | 0.65 ms | 0.80 ms | 0.98 ms | 0.8 | 11 |
| the window: one key, the middle one of 1,000 | 0.50 ms | 0.43 ms | 0.32 ms | 0.26 ms | 1.6 | 11 |
| the window: one key, the mean of 1,000 | 1.27 ms | 1.07 ms | 1.16 ms | 0.92 ms | 1.1 | 11 |
| the window: the whole run of the 1,000 inputs | 8.17, 8.01, 8.18 s | 7.21 s | 8.04, 7.84, 8.46 s | 6.80 s | 1.0 | 11 |
| the window: the largest memory of the run | 275 MB | 274 MB | 326 MB | 328 MB | 0.84 | 11 |

- **The change of an agent shows no change of Giulia.** Giulia needs 1 % and 8 % less time than before with the same text. Julia did not change, and it needs 5 % and 13 % less. So the computer is the probable cause.
- **The window is slower in both languages.** A mean key needs 19 % more in Giulia and 26 % more in Julia. The new text is larger, and the computer had more other work, so the factor says more than the times.
- **The edit that adds a field to the cell failed at first.** The cell has a new field, `is_met`, and the edit searched for the old constructor. e9c37472c repairs the edit.
- **The Julia part then refused its own executables**, because its fingerprint also covers the source of the measure. The executables come from the text without an edit, and the repair changes only the edit. So the fingerprint was set by hand
  to the new commit, and the executables stayed.
- **The keys need 16 % fewer instructions in Giulia**, 6.05 G in place of 7.20 G, and a draw needs 15 % less time. The table does not show how much of this comes from the text and how much from Giulia. One land of the day was measured
  with one text: the kinds of the memory of 1005c9cdd took away 1.4 %.
- **Some rows of Giulia have more than 10 % between their two runs, and no third run:** 50 methods in one step, the new field, and all tests again. A new run of the edits needs a new store, and other sessions waited for the computer. Each of
  these rows is below one third of Julia, so a third run does not change a result.
- **The count of the functions that the tests run is not new.** 3,288 of 14,071 belongs to the text of section 14.
- **The speed rows of Julia failed one time more**, because the script asked for 8 processors in a job of 2. They ran again with the number 2, which the rows of a run do not use.

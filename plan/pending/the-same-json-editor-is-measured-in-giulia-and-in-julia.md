# The same JSON editor is measured in Giulia and in Julia

Status: APPROVED by the user on 2026-12-25, with the choices of section 6. Step 1 starts. A land of code and a push of code need their own word of the user.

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

**The Julia side**, measured on 2026-12-26 from 01:11 to 01:19. Each row ran one time, or 3 to 10 times for a start and an edit. These numbers show only the factor.

- The text: the converted text of 9fed773f9 (hash aa2b30130ee083fc) with the measure module behind it, which I changed by hand. The whole text has 55,543 lines and the hash
  fdd758088132e729.
- Julia 1.14.0-beta2.37 of this computer, `-O2` for the package and `-O3` for the executable, code for this processor.
- 4 processors for a compile and 1 for a run, beside the other jobs, with a load of 8 to 10.

| Row | Julia | Giulia | Target | Holds |
|---|---|---|---|---|
| compile the whole text, time | 20 s | | 1 | open |
| compile the whole text, largest memory | 1,220 MB | | 1 | open |
| after a change of one method, until the program can run: open session with Revise | 1.2 s | | 0.1 | open |
| after a change of one method, until the program can run: new process | 17 s | | 0.1 | open |
| after a change of one method, until the results of the 2 tests that reach it: open session with Revise | 1.1 s | | 0.1 | open |
| after a change of one method, until the results of the 2 tests that reach it: new process | 26 s, 2 processors | | 0.1 | open |
| after a change of a method that most others reach, until the first draw and key: open session | 5.2 s | | 0.1 | open |
| start to the first picture: package | 140 ms | | 1 | open |
| start to the first picture: executable | 82 ms | | 1 | open |
| one key press, the middle one of 1,000 | 0.51 ms | | 1 | open |
| one full draw | 4.6 ms | | 1 | open |
| the largest memory of the run: package | 264 MB | | 1 | open |
| the largest memory of the run: executable | 214 MB | | 1 | open |
| the smallest executable of the editor, with its image | 148 MB | | 1 | open |
| the folder of this executable without the compiler of Julia | 176 MB | | 1 | open |
| the smallest program, `juliac --trim` | 1.1 MB | | 1 | open |
| the smallest program, the package builder | 112 MB | | 1 | open |
| all 129 tests one time, the program is compiled | 1.4 s | | 1 | open |
| all 129 tests again, nothing to compile | 25 ms | | 1 | open |

What a reader must know about these rows:

- **The changed method** is `_text_insert`. I let it fail always, and 2 of the 129 tests failed: `test_key_press_one_key_press` and `test_key_press_the_measure`. So a
  person can name these two. The other changed method is the read of a `ReactiveCell`, and 46 of the 129 tests reach it.
- **The converted text is one file of 55,543 lines**, and Revise reads the whole file after each change. With the original packages in 593 files, the same change needed 0.6 s
  in an open session. So the open session is about two times faster for a program in many files.
- **The compile in Julia** makes machine code only for what the workload uses: the start, 1,000 keys and 2 full draws. The other functions compile when they run.
- `juliac --trim` refuses the original packages: 90 calls whose method it does not know before the run. I did not try it with the converted text yet.
- `juliac` without `--trim` has no number for the converted text yet. For the original packages, its folder was larger than that of the package builder.

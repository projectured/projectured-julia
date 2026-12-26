# The JSON editor in Giulia and in Julia, in numbers

> **Kind:** evidence · **For:** user, developer · **Status:** snapshot 2026-12-26 · **Stands on:** [converter-guide.md](../guide/converter-guide.md)

This document compares one JSON editor in two languages, [Giulia](https://github.com/projectured/giulia) and Julia. It gives the size, the compile time, the
time of a change, the time of the tests, the speed and the memory. The numbers are rough: each one comes from one short run or a few, on a computer that also did other work.

## The result

The table divides the number of Giulia by the number of Julia. Below 1, Giulia needs less.

| Question | Giulia | Julia | Giulia / Julia | Result |
| --- | --- | --- | --- | --- |
| How large is the executable? | 7.6 MB | 147 MB | 0.05 | better |
| How long does the compile from nothing take, with all tests? | 22.7 s | 18.1 s | 1.3 | worse |
| How much memory does that compile need, with a limit of 12 GB? | 2,564 MB | 1,051 MB | 2.4 | worse |
| How long is a small edit, until all tests have a result? | 0.5 to 0.6 s | 12 to 15 s | 0.03 to 0.05 | better |
| How long is a whole change of an agent? | 3.6 and 9.7 s | 52 and 56 s | 0.07 and 0.17 | better |
| How long is the start, until the first picture? | 24 ms | 70 ms | 0.35 | better |
| How long is one key press? | 0.32 ms | 0.22 ms | 1.4 | worse |
| How long is one full draw? | 5.8 ms | 4.0 ms | 1.5 | worse |
| How much memory does the running program have after the first picture? | 29 MB | 183 MB | 0.16 | better |

The target of the project is that Giulia is as good as Julia or better in each row, and much better for a small change with its tests. Giulia reaches it for the size, the start and
each kind of change. It does not reach it for the compile from nothing, the memory of the compiler and the running speed. In this document, 1 MB is 1,048,576 bytes.

## What makes the comparison fair

- **One text.** The converter writes the editor as Giulia, and Julia compiles the same bytes. The text has 53,229 lines and 5,116 method definitions.
- **Equal work.** All 131 tests pass in both languages. After 1,000 keys, the document and the picture are equal byte for byte.
- **What does not work in Giulia.** 137 of the 5,116 definitions only stop, because Giulia does not have a form of Julia yet. The key press and its tests give the result of Julia, so they need none
  of the 137.
- **A new process for Julia.** Each result after a change comes from a new process, because only a new process always gives the result of the changed text. An open session with Revise is
  faster, but after a new field in the struct of the cell, 6 of the 131 tests failed in it.
- **The same cores.** Each compile has 8 cores and 12 GB in both languages. A run has one core.
- **The fastest run.** Most rows were measured two to four times, and the table has the fastest run of each language, because other work on the computer only adds time. The keys of the window are the middle of eight runs.
- **Other work on the computer.** The last section names the load of each part. The load is the average number of threads that ran or waited, and the computer has 32 threads.
- **Three texts.** The change of an agent starts from a state before a real commit. Only an earlier text of the converter has these states. The window is a program of its own, with its own text. In
  each row, both languages have the same text, and the last section names it.

## A whole change of an agent

An agent gets a new place for its work, makes a real commit of the editor with one mistake in it, repairs it, does three more small rounds, and runs all tests.

| Part | 46 lines: Giulia | Julia | 158 lines: Giulia | Julia |
| --- | --- | --- | --- | --- |
| **the whole change** | **3.6 s** | **51.7 s** | **9.7 s** | **55.9 s** |
| processor time | 4.6 s | 92.9 s | 11.2 s | 96.8 s |
| the mistake, until its error is there | 1.0 s | 3.1 s | 4.8 s | 6.8 s |
| the repair, until its tests have a result | 0.9 s | 11.6 s | 2.1 s | 13.1 s |
| three more rounds | 0.3, 0.3, 0.4 s | 10.6, 10.8, 11.9 s | 1.0, 0.5, 0.5 s | 11.3, 11.3, 10.8 s |
| all tests at the end | 0.7 s | 3.7 s | 0.8 s | 2.5 s |
| largest memory, no pause between the steps, 12 GB | 811 MB | 1,057 MB | 2,719 MB | 1,088 MB |

- **The first edit of the larger change is the slow step in Giulia.** It needs half of the time of the whole change. It changes two structs and leaves errors, so Giulia checks many functions again and looks
  for each function that can not run.
- **The memory is a peak.** The process that holds the program gives a part of it back after one second without a request. With a pause of 3 s before each edit, the peak is 792 MB for the smaller
  change and 2,600 MB for the larger one. Between two edits, 551 and 1,606 MB stay. In Julia, no process stays between two edits.
- **The times change with the other work on the computer.** Three runs of the larger change needed 9.7, 10.9 and 11.1 s in Giulia, and 55.9, 57.2 and 63.7 s in Julia. The slowest run of each language had the highest load, 19 to 23.

**Two agents at the same time**, one change each, with 4 cores for each agent:

| Part | Giulia | Julia |
| --- | --- | --- |
| until the last agent is ready | 11.4 s | 63.1 s |
| processor time of both | 19.8 s | 199 s |
| 46 lines: alone, together | 3.6 s, 5.9 s | 51.7 s, 55.5 s |
| 158 lines: alone, together | 9.7 s, 9.8 s | 55.9 s, 61.4 s |
| largest memory, no pause between the steps, 12 GB | 2,810 MB | 2,147 MB |

In Giulia, both agents work in one store, so one agent can use an answer that the other one stored. Julia has nothing that is the same.

## One small edit, until all tests have a result

| Edit | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| one method that few others call | 0.47 s | 14.8 s | 0.03 |
| one method that most others call | 0.48 s | 12.5 s | 0.04 |
| 50 methods in one step | 0.59 s | 12.4 s | 0.05 |
| a new field in the struct of the cell | 2.1 s | 15.4 s | 0.14 |
| no edit, all tests again | 0.42 s | 1.63 s | 0.26 |

The first edit after a new start of the server of Giulia needs 1.2 s. 123 of the 131 tests declare an effect outside of the program, so they run after each edit. They need 0.3 to 0.8 s
of each time of Giulia. The largest memory of Giulia is 654 MB or less for the first three edits and 1,639 MB for the new field. Julia needs 1,011 to 1,071 MB. The limit was 12 GB.

## The compile from nothing

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| until all 131 tests have a result, 8 cores, 12 GB | 22.7 s | 18.1 s | 1.3 |
| processor time | 68.6 s | 30.1 s | 2.3 |
| largest memory | 2,564 MB | 1,051 MB | 2.4 |
| the same with 6 GB | 27.9 s | not measured | |
| largest memory with 6 GB | 1,558 MB | not measured | |

Giulia makes machine code for all functions of the program, and Julia only for those that run. For an earlier text, the tests ran 3,288 of 14,071 functions. The time and the peak of the memory change from run to run: the
other run needed 23.2 s and 2,676 MB in Giulia, and 18.3 s and 1,002 MB in Julia. With 6 GB, Giulia takes less memory and more time.

## The program that a person gets

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| the executable | 7.6 MB | 147 MB | 0.05 |
| the folder | 7.6 MB | 315 MB, or 175 MB without the compiler of Julia | 0.02 |
| the folder as an archive | 1.0 MB | 65 MB | 0.01 |
| start until the first line | 5.4 ms | 62 ms | 0.09 |
| start until the first picture | 24 ms | 70 ms | 0.35 |
| the same, with the files not in the memory | 30 ms | 228 ms | 0.13 |
| memory after the first picture | 29 MB | 183 MB | 0.16 |
| largest memory of the run | 263 MB | 219 MB | 1.2 |

`juliac --trim` makes smaller executables, but it did not accept an earlier text of this program: 146 of its calls have a method that only the run knows.

## The running speed

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| one key press, the middle one of 1,000 | 0.32 ms | 0.22 ms | 1.4 |
| one full draw | 5.8 ms | 4.0 ms | 1.5 |
| 1,000 keys, instructions | 6.1 G | 3.2 to 3.9 G | 1.6 to 1.9 |
| the first key after the start, with the read of the whole picture | 1.6 ms | 1.1 ms | 1.5 |

A cell computes its value only when something reads it, so the measure reads the whole picture after each key. The first three rows are without the time of this read, which is 0.51 ms in Giulia and
0.24 ms in Julia. The main cause of the difference is that the code of Giulia finds types, fields and methods in the run. Julia makes code for the exact types of the arguments.

## The editor in its window

The window draws into memory and not onto a screen. For 1,000 keys, clicks and new sizes, the 1,040 lines that describe the document and the pixels are equal in both languages.

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| compile from nothing, 8 cores | 20 s | 32 to 43 s | 0.5 to 0.6 |
| start, one window, one input, end | 0.12 s | 0.27 s | 0.44 |
| open the window and draw the first picture | 106 ms | 99 ms | 1.1 |
| one key, the mean of 1,000 | 1.27 ms | 1.16 ms | 1.1 |
| one key, the middle one of 1,000 | 0.50 ms | 0.32 ms | 1.6 |
| 1,000 inputs, the whole run | 8.0 s | 7.8 s | 1.0 |
| largest memory of the run | 275 MB | 326 MB | 0.84 |

A few keys paint much more than the others, so the mean is larger than the middle one. The compile of Julia also runs the 1,000 inputs one time, because Julia finds out in this way what to compile. This run
needs about 8 s.

## The versions

Each row of a part has the versions of this table. Both languages compile the same text, and its name is the start of its SHA-256.

| Part of this document | The converted text | Commit of the converter | Load: Giulia, Julia |
| --- | --- | --- | --- |
| a whole change of an agent | `10213041f40d0a0f` | `c09ba4d77` | 9 to 19, 9 to 20 |
| two agents | `10213041f40d0a0f` | `c09ba4d77` | 11 to 12, 10 |
| one small edit, the compile from nothing | `9bba7c92ad7fffc2` | `e0091d950` | 11 to 21, 22 |
| the start and the running speed | `9bba7c92ad7fffc2` | `e0091d950` | 11 to 15, 10 to 16 |
| the editor in its window | `810c81501ada698d` | `e0091d950` | 9 to 11, 11 to 12 |

| | |
| --- | --- |
| Giulia | the commit `1005c9cdd` |
| Julia | 1.14.0-beta2, a build with 37 commits of its own, `-O2` |
| the computer | AMD Ryzen AI Max+ 395, 16 cores with 2 threads each, 61 GB of memory, Linux |
| the limits | 8 processors and 12 GB for each compile, if the row names no other limit, and 1 processor for a run |
| the day | 2026-12-26, 18:30 to 19:57 |

## Bring the numbers up to date

This document holds only the newest numbers. The plan
[the same JSON editor is measured in Giulia and in Julia](../../plan/pending/the-same-json-editor-is-measured-in-giulia-and-in-julia.md) keeps the earlier ones, the reasons, and the rows
that this document leaves out.

1. Run the commands of [Compare the program with Julia](../guide/converter-guide.md#compare-the-program-with-julia). They write the table with both languages into `table.md`.
2. Before you replace a number, check that all tests pass and that the document and the picture are equal in both languages. The commands write no number when they are not.
3. Replace the row in its section and in the table of the result. Take both languages from the same text.
4. Change the versions, the day, and the date in the status line at the top.
5. Write the old number and the cause of the change into the plan.
6. Run the check of the documents, `test_documentation()`.

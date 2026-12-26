# The JSON editor in Giulia and in Julia, in numbers

> **Kind:** evidence · **For:** user, developer · **Status:** snapshot 2026-12-26 · **Stands on:** [converter-guide.md](../guide/converter-guide.md)

This document compares one JSON editor in two languages, [Giulia](https://github.com/projectured/giulia) and Julia. It gives the size, the compile time, the
time of a change, the time of the tests, the speed and the memory. The numbers are rough: each one comes from one short run or a few, on a computer that also did other work.

## The result

The table divides the number of Giulia by the number of Julia. Below 1, Giulia needs less.

| Question | Giulia | Julia | Giulia / Julia | Result |
| --- | --- | --- | --- | --- |
| How large is the executable? | 9.1 MB | 148 MB | 0.06 | better |
| How long does the compile from nothing take, with all tests? | 25.0 s | 19.8 s | 1.3 | worse |
| How much memory does that compile need? | 2,595 MB | 1,047 MB | 2.5 | worse |
| How long is a small edit, until all tests have a result? | 0.7 to 0.9 s | 12 to 15 s | 0.06 | better |
| How long is a whole change of an agent? | 10 and 13 s | 54 and 64 s | 0.2 | better |
| How long is the start, until the first picture? | 53 ms | 76 ms | 0.7 | better |
| How long is one key press? | 0.49 ms | 0.23 ms | 2.1 | worse |
| How long is one full draw? | 9.9 ms | 3.7 ms | 2.7 | worse |
| How much memory does the running program have after the first picture? | 51 MB | 185 MB | 0.27 | better |

The target of the project is that Giulia is as good as Julia or better in each row, and much better for a small change with its tests. Giulia reaches it for the size, the start and
each kind of change. It does not reach it for the compile from nothing, the memory of the compiler and the running speed.

## What makes the comparison fair

- **One text.** The converter writes the editor as Giulia, and Julia compiles the same bytes. The text has 55,812 lines and 4,852 methods.
- **Equal work.** All 131 tests pass in both languages. After 1,000 keys, the document and the picture are equal byte for byte.
- **What does not work in Giulia.** 182 of the 4,852 methods only stop, because Giulia does not have a form of Julia yet. The key press and its tests run 852 methods, and none of
  the 182 is one of them.
- **A new process for Julia.** Each result after a change comes from a new process, because only a new process promises the result of the changed text. An open session with Revise is
  faster, but after a new field in the struct of the cell, 6 of the 131 tests failed in it.
- **The same cores.** Each compile has 8 cores and 12 GB in both languages. A run has one core.
- **Two versions of the text.** The rows of the running program use a text with one more request for the measure. The window uses a later text of the converter. In each row, both languages
  have the same text.

## A whole change of an agent

An agent gets a new place for its work, makes a real commit of the editor with one mistake in it, repairs it, does three more small rounds, and runs all tests.

| Part | 46 lines: Giulia | Julia | 158 lines: Giulia | Julia |
| --- | --- | --- | --- | --- |
| **the whole change** | **10.2 s** | **54.4 s** | **13.0 s** | **63.9 s** |
| processor time | 11.7 s | 97.1 s | 14.2 s | 107 s |
| the mistake, until its error is there | 3.2 s | 3.3 s | 7.8 s | 6.8 s |
| the repair, until its tests have a result | 3.7 s | 12.6 s | 2.0 s | 13.7 s |
| three more rounds | 1.5, 0.6, 0.8 s | 10.4, 10.6, 12.3 s | 1.2, 0.6, 0.8 s | 16.9, 12.5, 11.3 s |
| all tests at the end | 0.6 s | 5.2 s | 0.6 s | 2.7 s |
| largest memory, no pause between the steps | 3,041 MB | 1,075 MB | 2,286 MB | 1,102 MB |

- **The first edit is the slow step in Giulia.** For the larger change, it is slower than in Julia. A new branch has no process that holds its program, so the first edit reads the program
  again. The larger change also changes two structs and leaves errors, so Giulia checks 1,450 functions again and looks for each function that can not run.
- **The memory is a peak.** The process that holds the program gives most of it back after one second without a request: 1,458 MB become 399 MB. With 3 s before each edit, the peak was
  2,170 MB, and 748 MB stayed between two edits. In Julia, no process stays between two edits.
- **One run is not exact.** The run with the pauses needed 7.5 s for the smaller change, without the pauses.

**Two agents at the same time**, one change each, with 4 cores for each agent:

| Part | Giulia | Julia |
| --- | --- | --- |
| until the last agent is ready | 16.0 s | 65.1 s |
| processor time of both | 30.0 s | 201 s |
| 46 lines: alone, together | 10.2 s, 12.9 s | 54.4 s, 54.1 s |
| 158 lines: alone, together | 13.0 s, 13.4 s | 63.9 s, 63.1 s |
| largest memory, no pause between the steps | 3,849 MB | 2,123 MB |

In Giulia, both agents work in one store, so one agent can use an answer that the other one stored. Julia has nothing that is the same.

## One small edit, until all tests have a result

| Edit | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| one method that few others call | 0.69 s | 15.3 s | 0.05 |
| one method that most others call | 0.75 s | 11.7 s | 0.06 |
| 50 methods in one step | 0.86 s | 11.8 s | 0.07 |
| a new field in the struct of the cell | 2.8 s | 14.9 s | 0.19 |
| no edit, all tests again | 0.63 s | 1.71 s | 0.37 |

The first edit after a new start of the server of Giulia needs 3.5 s. 125 of the 131 tests declare an effect outside of the program, so they run after each edit. They need about 0.5 s
of each time of Giulia.

## The compile from nothing

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| until all 131 tests have a result, 8 cores | 25.0 s | 19.8 s | 1.3 |
| processor time | 66.2 s | 30.8 s | 2.1 |
| largest memory | 2,595 MB | 1,047 MB | 2.5 |

Giulia makes machine code for all 13,311 functions of the program. Julia makes it only for the functions that run, and the tests reach 1,119 functions.

## The program that a person gets

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| the executable | 9.1 MB | 148 MB | 0.06 |
| the folder | 9.1 MB | 317 MB, or 177 MB without the compiler of Julia | 0.03 |
| the folder as an archive | 1.0 MB | 65 MB | 0.02 |
| start until the first line | 5.3 ms | 68 ms | 0.08 |
| start until the first picture | 53 ms | 76 ms | 0.69 |
| the same, with the files not in the memory | 63 ms | 206 ms | 0.31 |
| memory after the first picture | 51 MB | 185 MB | 0.27 |
| largest memory of the run | 271 MB | 224 MB | 1.2 |

`juliac --trim` makes smaller executables, but it does not accept this program: 146 of its calls have a method that only the run knows.

## The running speed

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| one key press, the middle one of 1,000 | 0.49 ms | 0.23 ms | 2.1 |
| one full draw | 9.9 ms | 3.7 ms | 2.7 |
| 1,000 keys, instructions | 9.2 G | 3.6 G | 2.6 |

A cell computes its value only when something reads it, so the measure reads the whole picture after each key. These rows are without the time of this read. The main cause of the difference is that
the code of Giulia finds types, fields and methods in the run, 289,000 times in one draw. Julia makes code for the exact types of the arguments, and does it 40,000 times.

## The editor in its window

The window draws into memory and not onto a screen. For 1,000 keys, clicks and new sizes, the 1,040 lines that describe the document and the pixels are equal in both languages.

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| compile from nothing, 8 cores | 19 s | 27 to 38 s | 0.5 to 0.7 |
| start, one window, one input, end | 0.11 s | 0.24 s | 0.44 |
| open the window and draw the first picture | 90 ms | 77 ms | 1.2 |
| one key, the mean of 1,000 | 1.70 ms | 0.92 ms | 1.9 |
| one key, the middle one of 1,000 | 1.02 ms | 0.27 ms | 3.8 |
| 1,000 inputs, the whole run | 8.0 s | 7.1 s | 1.1 |
| largest memory of the run | 281 MB | 321 MB | 0.88 |

The converted text makes one constant table of the editor again for each picture. This is about 0.7 ms of a mean key in Giulia and 0.1 ms in Julia.

## The versions

| | |
| --- | --- |
| Giulia | the code of its commit 1633555c4 |
| Julia | 1.14.0-beta2, a build with 37 commits of its own, `-O2` |
| the converted text | `10213041f40d0a0f`; for the running program `5bc63bd72b737025`; for the window `390b931d23f188fd` |
| the computer | AMD Ryzen AI Max+ 395, 16 cores with 2 threads each, 61 GB of memory, Linux |
| the day | 2026-12-26 |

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

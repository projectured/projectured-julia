# The JSON editor in Giulia and in Julia, in numbers

> **Kind:** evidence · **For:** user, developer · **Status:** snapshot 2026-12-26 · **Stands on:** [converter-guide.md](../guide/converter-guide.md)

This document compares one JSON editor in two languages, [Giulia](https://github.com/projectured/giulia) and Julia. It gives the size, the compile time, the
time of a change, the time of the tests, the speed and the memory. The numbers are rough: each one comes from one short run or a few, on a computer that also did other work.

## The result

The table divides the number of Giulia by the number of Julia. Below 1, Giulia needs less.

| Question | Giulia | Julia | Giulia / Julia | Result |
| --- | --- | --- | --- | --- |
| How large is the executable? | 9.1 MB | 147 MB | 0.06 | better |
| How long does the compile from nothing take, with all tests? | 22.9 s | 16.2 s | 1.4 | worse |
| How much memory does that compile need? | 2,251 MB | 1,031 MB | 2.2 | worse |
| How long is a small edit, until all tests have a result? | 0.5 to 0.6 s | 11 to 15 s | 0.04 | better |
| How long is a whole change of an agent? | 3.3 and 9.8 s | 54 and 64 s | 0.06 and 0.15 | better |
| How long is the start, until the first picture? | 28 ms | 73 ms | 0.39 | better |
| How long is one key press? | 0.46 ms | 0.24 ms | 1.9 | worse |
| How long is one full draw? | 8.3 ms | 3.9 ms | 2.1 | worse |
| How much memory does the running program have after the first picture? | 32 MB | 185 MB | 0.17 | better |

The target of the project is that Giulia is as good as Julia or better in each row, and much better for a small change with its tests. Giulia reaches it for the size, the start and
each kind of change. It does not reach it for the compile from nothing, the memory of the compiler and the running speed. In this document, 1 MB is 1,048,576 bytes.

## What makes the comparison fair

- **One text.** The converter writes the editor as Giulia, and Julia compiles the same bytes. The text has 55,847 lines and 4,852 methods.
- **Equal work.** All 131 tests pass in both languages. After 1,000 keys, the document and the picture are equal byte for byte.
- **What does not work in Giulia.** 179 of the 4,852 methods only stop, because Giulia does not have a form of Julia yet. The key press and its tests run 852 methods, and none of
  the 179 is one of them.
- **A new process for Julia.** Each result after a change comes from a new process, because only a new process always gives the result of the changed text. An open session with Revise is
  faster, but after a new field in the struct of the cell, 6 of the 131 tests failed in it.
- **The same cores.** Each compile has 8 cores and 12 GB in both languages. A run has one core.
- **Three texts.** The change of an agent starts from a state before a real commit. Only an earlier text of the converter has these states. The window is a program of its own, with its own text. In
  each row, both languages have the same text, and the last section names it.

## A whole change of an agent

An agent gets a new place for its work, makes a real commit of the editor with one mistake in it, repairs it, does three more small rounds, and runs all tests.

| Part | 46 lines: Giulia | Julia | 158 lines: Giulia | Julia |
| --- | --- | --- | --- | --- |
| **the whole change** | **3.3 s** | **54.4 s** | **9.8 s** | **63.9 s** |
| processor time | 4.3 s | 97.1 s | 11.2 s | 107 s |
| the mistake, until its error is there | 1.0 s | 3.3 s | 4.8 s | 6.8 s |
| the repair, until its tests have a result | 0.8 s | 12.6 s | 2.2 s | 13.7 s |
| three more rounds | 0.3, 0.3, 0.3 s | 10.4, 10.6, 12.3 s | 1.0, 0.5, 0.5 s | 16.9, 12.5, 11.3 s |
| all tests at the end | 0.6 s | 5.2 s | 0.8 s | 2.7 s |
| largest memory, no pause between the steps | 823 MB | 1,075 MB | 2,751 MB | 1,102 MB |

- **The first edit of the larger change is the slow step in Giulia.** It needs half of the time of the whole change. It changes two structs and leaves errors, so Giulia checks many functions again and looks
  for each function that can not run.
- **The memory is a peak.** The process that holds the program gives a part of it back after one second without a request. With a pause of 3 s before each edit, the peak is 773 MB for the smaller
  change and 2,644 MB for the larger one. Between two edits, 559 and 1,613 MB stay. In Julia, no process stays between two edits.
- **A second run** in Giulia needed 3.5 s for the smaller change and 9.8 s for the larger one. The numbers of Julia are from one run.

**Two agents at the same time**, one change each, with 4 cores for each agent:

| Part | Giulia | Julia |
| --- | --- | --- |
| until the last agent is ready | 11.1 s | 65.1 s |
| processor time of both | 18.9 s | 201 s |
| 46 lines: alone, together | 3.3 s, 5.4 s | 54.4 s, 54.1 s |
| 158 lines: alone, together | 9.8 s, 9.5 s | 63.9 s, 63.1 s |
| largest memory, no pause between the steps | 3,033 MB | 2,123 MB |

In Giulia, both agents work in one store, so one agent can use an answer that the other one stored. Julia has nothing that is the same.

## One small edit, until all tests have a result

| Edit | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| one method that few others call | 0.45 s | 14.6 s | 0.03 |
| one method that most others call | 0.50 s | 12.0 s | 0.04 |
| 50 methods in one step | 0.61 s | 11.1 s | 0.06 |
| a new field in the struct of the cell | 2.2 s | 15.1 s | 0.15 |
| no edit, all tests again | 0.41 s | 1.39 s | 0.30 |

The first edit after a new start of the server of Giulia needs 1.2 s. 125 of the 131 tests declare an effect outside of the program, so they run after each edit. They need 0.3 to 0.8 s
of each time of Giulia. The largest memory of Giulia is 725 MB or less for the first three edits and 1,651 MB for the new field. Julia needs 1,051 to 1,086 MB.

## The compile from nothing

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| until all 131 tests have a result, 8 cores | 22.9 s | 16.2 s | 1.4 |
| processor time | 67.8 s | 26.5 s | 2.6 |
| largest memory | 2,251 MB | 1,031 MB | 2.2 |

Giulia makes machine code for all 13,311 functions of the program. Julia makes it only for the functions that run, and the tests reach 1,119 functions. Other work on the computer changes this time:
another run of Julia needed 19.8 s with the same number of instructions.

## The program that a person gets

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| the executable | 9.1 MB | 147 MB | 0.06 |
| the folder | 9.1 MB | 316 MB, or 176 MB without the compiler of Julia | 0.03 |
| the folder as an archive | 1.0 MB | 65 MB | 0.02 |
| start until the first line | 6.3 ms | 65 ms | 0.10 |
| start until the first picture | 28 ms | 73 ms | 0.39 |
| the same, with the files not in the memory | 34 ms | 198 ms | 0.17 |
| memory after the first picture | 32 MB | 185 MB | 0.17 |
| largest memory of the run | 264 MB | 222 MB | 1.2 |

`juliac --trim` makes smaller executables, but it does not accept this program: 146 of its calls have a method that only the run knows.

## The running speed

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| one key press, the middle one of 1,000 | 0.46 ms | 0.24 ms | 1.9 |
| one full draw | 8.3 ms | 3.9 ms | 2.1 |
| 1,000 keys, instructions | 9.2 G | 3.7 G | 2.5 |
| the first key after the start, with the read of the whole picture | 1.9 ms | 1.2 ms | 1.7 |

A cell computes its value only when something reads it, so the measure reads the whole picture after each key. The first three rows are without the time of this read, which is 0.60 ms in Giulia and
0.27 ms in Julia. The main cause of the difference is that the code of Giulia finds types, fields and methods in the run. Julia makes code for the exact types of the arguments.

## The editor in its window

The window draws into memory and not onto a screen. For 1,000 keys, clicks and new sizes, the 1,040 lines that describe the document and the pixels are equal in both languages.

| Part | Giulia | Julia | Giulia / Julia |
| --- | --- | --- | --- |
| compile from nothing, 8 cores | 18 s | 26 to 35 s | 0.5 to 0.7 |
| start, one window, one input, end | 0.10 s | 0.24 s | 0.43 |
| open the window and draw the first picture | 91 ms | 81 ms | 1.1 |
| one key, the mean of 1,000 | 1.13 ms | 0.94 ms | 1.2 |
| one key, the middle one of 1,000 | 0.48 ms | 0.26 ms | 1.8 |
| 1,000 inputs, the whole run | 8.4 s | 7.2 s | 1.2 |
| largest memory of the run | 274 MB | 330 MB | 0.83 |

A few keys paint much more than the others, so the mean is larger than the middle one. The compile of Julia also runs the 1,000 inputs one time, because Julia finds out in this way what to compile. This run
needs about 7 s.

## The versions

Each row of a part has the versions of this table. Both languages compile the same text, and its name is the start of its SHA-256.

| Part of this document | Commit of Giulia | The converted text | Commit of the converter |
| --- | --- | --- | --- |
| a whole change of an agent, two agents | `101245b2a` | `10213041f40d0a0f` | `c09ba4d77` |
| one small edit, the compile from nothing, the program that a person gets, the running speed | `101245b2a` | `a080d69483aba12b` | `d7b4abc60` |
| the editor in its window | `101245b2a` | `f3a0d5f4323a7502` | `d37ba61ac` |

| | |
| --- | --- |
| Julia | 1.14.0-beta2, a build with 37 commits of its own, `-O2` |
| the computer | AMD Ryzen AI Max+ 395, 16 cores with 2 threads each, 61 GB of memory, Linux |
| the limits | 8 processors and 12 GB for each compile, 1 processor for a run |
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

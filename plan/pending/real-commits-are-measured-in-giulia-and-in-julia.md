# Real commits are measured in Giulia and in Julia

Status: NOTED on 2026-12-28, not started. The start needs a word of the user, and each land and each push needs its own word.

The user, 2026-12-28: "in the projectured repository, we should do an incremental compiler test for real past commits to compare the [speedup] of giulia compared to Julia. Not right now, but this
should be noted or be a step somewhere." Everything else in this file is a proposal of the assistant.

## 1. The problem

The largest promise of Giulia is the time after a change: only what the change reaches gets checked, compiled and tested again. Today, four commits show this
([section 11 of the plan of the JSON editor](the-same-json-editor-is-measured-in-giulia-and-in-julia.md#11-the-cycle-of-an-agent)), and only two of them have numbers for both languages. They
are not enough for three reasons:

- **They are chosen.** Each one had to go back cleanly from the text of today, so all of them are small and simple. The largest one has 158 lines.
- **They change the JSON editor.** The whole ProjecturEd has more packages, more tests and more open calls, and a change in a low package reaches much more there.
- **Two commits give no distribution.** An agent feels the slow commits, and a mean of two does not show them.

## 2. The result

One command takes a list of past commits of this repository. For each one, it starts from the state before the commit, brings the commit into Giulia and into Julia, and writes one row:

| Number | From the commit until … |
| --- | --- |
| the check | all errors are known, or the program is ready to run |
| the tests | each test has a known result |
| the executable | a new file is there that a person can start |
| the cost | the processor time, the largest memory of all processes, and the growth on the disk |

The answer is the speedup, which is the time in Julia divided by the time in Giulia: the middle one, the smallest tenth, and the smallest one. The table also shows it for each group of packages
(kernel, platform, domains) and for the size of the commit.

## 3. What makes it fair

- **A fixed rule chooses the commits,** before the first measure: 30 commits, 10 from each group of packages, by chance with a written seed. A commit that can not be used gets a reason in the table,
  and the next one of the same group takes its place.
- **Both sides take the same text,** the one that the converter makes. The time of the converter is a number of its own. It does not count for Giulia, because an agent that writes code of Giulia
  does not need it.
- **Both sides have the same tests with the same results.** A row with another result does not count.
- **Julia works as it does best without a risk:** a new process that uses the compiled files of all packages that the commit does not reach. A second column has the way of this repository, a worktree
  with its workers. A session with Revise is not a column of its own: the user, 2026-12-26: "Revise is unreliable, you are not comparing apples to apples."
- **Both sides get the same 8 processors and the same limit of memory,** and nothing large runs beside them.

## 4. The steps

The number of steps is fixed.

- [ ] **Step 1: how far back can we go?** No measure. The converter makes the text before and after each of the last 200 commits that change the program. Only the states count that Giulia takes without a
  change by hand.
  *Done when* this plan has the count for each group of packages, and the reason for each commit that does not fit.
  *Stop when* a group has less than 10 commits. Then the daily run of the converter keeps the text of each new commit, and the plan waits until there are enough.
- [ ] **Step 2: the command for one commit.** It uses the parts that exist in `tool/converter/measure`: `GiuliaCycle.jl`, `JuliaCycle.jl` and `ProcessMeasure.jl`.
  *Done when* the two commits that have numbers, `selection` and `cell`, give a row in both languages, and two runs differ by less than 10 %.
- [ ] **Step 3: the 30 commits.** A change in a low package can need more than 20 minutes in Julia, so the run takes some hours, in the night, one time for each commit.
  *Done when* each of the 30 commits has a row or a reason.
- [ ] **Step 4: the table and the causes.** The table goes into `documentation/evidence`. Each commit that is not faster in Giulia, and the slowest tenth, get a cause and a proposal.
  *Done when* the user has the table and the list. A repair is not in this plan.

## 5. What it needs first

- The whole program runs in Giulia, and its test suite passes: steps 5 and 6 of the plan "ProjecturEd is an executable of Giulia".
- A `set` in Giulia runs only the tests that a change reaches. Without this, the second number shows a fault that is known already. The plan of Giulia
  "a set runs only the tests that a change reaches" builds it.
- The user wants an exact comparison only when both sides are close: "the big comparison run doesn't make sense if the two are not in the same ballpark" (2026-12-26). Step 3 needs a word for this.

## 6. Other plans

- [The same JSON editor is measured](the-same-json-editor-is-measured-in-giulia-and-in-julia.md) compares the size, the start, the speed and the memory. This plan only compares the time after a
  commit, and it takes over the commands of that plan.
- `tool/development-cycle` measures how long a change of an agent takes, with the time in which the agent thinks. This plan measures only the tools.

## 7. Not in this plan

- No change that makes Giulia, Julia or the editor faster.
- No commit that somebody wrote for the measure.
- No limit in the CI. When the numbers are good, a small part of the 30 commits can become a guard, by a plan of its own.

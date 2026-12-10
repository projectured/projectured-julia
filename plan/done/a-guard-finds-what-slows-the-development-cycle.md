# A guard finds what slows the development cycle

> **Status (2026-12-09): done, steps 1 to 6.** The owner
> asked for this plan on 2026-12-08 ("yes, I agree, write the plan") and approved it the same day
> ("yes, I approve, include julia-rename.jl and start with step 1"). The answers of the owner are
> in section 8. The decisions of section 4 are proposals of the assistant, approved with the
> plan.

## 1. The problem

Each step of the development cycle leaves a record, but the records do not connect. No record
can answer this question: "this change took 9 hours from the first edit to `main`: where did the
hours go?" So a slow step shows only when a person notices it.

```text
today:      bounded-run   one job took 22 minutes
            GitHub        one CI run took 116 minutes
            git           the branch moved main at 14:09

with this   land 14:09 of branch X: 9 h 10 min from the first edit
plan:         tests 2 h 05, builds 0 h 40, commands 1 h 10, the agent 1 h 25,
              wait for approval 3 h 00 (the approver was away for 2 h 20 of it),
              no record 0 h 50
              CI confirmed main 4 h 30 min after the land
```

The numbers of the second part are an example, not a measure.

## 2. The goal

- A script records the steps of each change and joins them into one report. It uses no agent.
- A guard agent reads the report when a number passes its limit. It writes one finding: the
  evidence, the probable cause, the expected gain, and the measurement that would prove it.
- The main number is the time from the first edit to `main`. The wait for approval is a separate
  number beside it.
- Another developer can use the same cycle and the same guard from a clone of this repository.

## 3. The facts

All numbers are of projectured-julia, measured on 2026-12-08. "14 days" are the 14 days before.

1. **The lands are in git.** The reflog of `main` gives the time and the branch of each merge. In
   14 days `main` moved 138 times. 87 moves were merges, and 64 of these changed a file outside
   `plan/`. Three direct commits did so too. The reflog is local: GitHub does not have it.
2. **The start of a change is in the transcripts.** For 39 of the 64 merges with code, a
   transcript holds an `Edit` or a `Write` call in the worktree of the branch. For 23, it holds
   only commands that name the worktree. For 2, only the first commit gives a time. The time from
   this first trace to the land has a median of 3.4 h. A quarter of the lands took less than
   0.2 h, and a quarter took more than 14.6 h. These times include the nights.
3. **The branch field of a transcript does not help.** It is almost always `main` or empty. The
   path of the worktree in a tool call is the better link. Of 46 sessions, 12 name no worktree.
4. **The local records do not stay.** `bounded-run` removes a job 7 days after its end, at the
   next start of a job. The oldest transcript is of 2026-11-11, so the transcripts seem to go
   after about 30 days. The settings of this machine name no other time.
5. **`bounded-run` records what a job needs:** the command, the folder, the cores, the elapsed
   time, the CPU time, the peak memory and the exit code. It had 158 results, 20.5 hours in sum.
6. **The test runner stores a record for each commit,** in
   `~/.cache/projectured-test-records`: the result, the time, the compile time and the memory of
   each part. There were records of 206 commits.
7. **CI confirms few lands.** Of the last 200 runs, 15 passed, 91 failed and 94 were cancelled.
   Of the runs of 14 days, 10 passed, 10 failed and 39 were cancelled. A run that passed took 116
   minutes (median, of the 15). A new push cancels the run before it (`cancel-in-progress`). In
   the newest run that passed, the longest of the 43 jobs is `integration 2 of 4`, with 116
   minutes. The longest wait of a job for a machine is 10 minutes.
8. **GitHub does not always answer.** `gh run view --json jobs` failed two times with no data, the
   second time with HTTP 502. A direct request for the same jobs then worked.
9. **The tools of the cycle are in no repository.** `CLAUDE.md` tells a developer to use
   `bounded-run` (1,097 lines) and `julia-worktree` (445 lines). They are only in
   `workspace/bin` of this machine, which is not under git. Both are Python with no package. The
   same is true for `julia-rename.jl` (215 lines), a Julia script with no package.
10. **The tools hold values of this machine:**
    - `bounded-run`: a budget of 48 GiB, and the cores `8-12,14-27`. The machine has 61 GiB and
      32 cores. The variables `BOUNDED_RUN_TOTAL` and `BOUNDED_RUN_CORE_POOL` replace them.
    - `julia-worktree`: the folder `~/workspace`, the Julia of the juliaup channel
      `compiler-server`, and a list of repositories that names a private one.
11. **A command of a Claude session knows its session,** by the variable
    `CLAUDE_CODE_SESSION_ID`.

## 4. Decisions of the assistant (approved with the plan)

### The tools

- **P1. Each tool finds its own values, and a variable replaces them.** The budget of
  `bounded-run` is three quarters of the memory of the machine. Its pool leaves the first quarter
  of the cores to the person, and it leaves out the cores of the kernel lists `isolated` and
  `nohz_full`. This machine keeps 48 GiB and its cores by the two variables that exist.
- **P2. `julia-worktree` names no repository in its code.** Its workspace is the folder beside
  the main checkout that holds the tool. It mounts that repository, the repository of the worktree
  that the command names, and those of `--with`. When the channel `compiler-server` does not
  exist, it uses the `julia` of the `PATH` and prints which one.
- **P3. The old paths stay as links.** `bounded-run`, `julia-worktree` and `julia-rename.jl` in
  `workspace/bin` become links to `tool/` of the main checkout. So open sessions, older branches
  and the other repositories work as before.

### The record and the report

- **P4. One program, `tool/development-cycle`, in Python with no package.** In the discussion I
  named two programs, one in Julia and one in Python. One is better: the two tools that write
  records are Python, the program loads no Julia package, and the other two projects can use it.
- **P5. One record is one line of JSON:** project, change, step, start, end, result, source and a
  name, such as the name of a job or of a program. It holds times, names and results. It holds no
  text of a session and no output of a command.
- **P6. The records are in `~/.local/state/development-cycle/<repository>/`,** outside git, on
  the machine of the developer. The program copies what the report needs before it goes (fact 4).
- **P7. The clock of one change.** It starts at the first edit outside `plan/` after the land
  before it of the same branch. With no edit call, it starts at the first command that names the
  worktree, and then at the first commit. The report says which one it used. It ends when `main`
  moves. A land that changes only `plan/` is not a change.
- **P8. Each moment of a change has one label,** the first of this list that is true:
  1. a test job runs;
  2. a build job runs;
  3. another job or a command of the agent runs;
  4. the agent works;
  5. the change waits for approval, and the approver is active: between two messages, in any
     session, that are at most 30 minutes apart;
  6. the change waits for approval, and the approver is away;
  7. no record explains the time.

  The program that a job runs gives its label, by a table of program names in the project
  settings. A program that is not in the table is "another job", and the report names it.
- **P9. The report has two parts that never mix.** The GitHub part reads only GitHub: the time
  until CI confirms `main`, the runs that passed, failed and were cancelled, the longest jobs, and
  the time of a pull request. The local part reads the records of this machine.
- **P10. CI confirms a push** at the end of the first run that passed and that holds the commit
  of the push. So a cancelled run does not count, and the next run that passes confirms both.
- **P11. A source that does not answer is "not read".** The report never shows it as zero.
- **P12. Each speed number has a quality number beside it:** the lands whose CI run failed. So a
  change that removes tests to save time shows its cost.

### The guard

- **P13. A script decides if the agent starts.** Once a day, the program makes the report and
  compares it with the limits in `tool/cycle-guard/project.toml`. If no number passed its limit, or
  if a finding is open, no agent starts and nothing is written.
- **P14. The guard has no tool that writes.** It can read files, `git` history and CI output. The
  program takes the answer of the agent and writes the finding beside the records. The
  instructions are the plain file `tool/cycle-guard/guard.md`, for any agent.
- **P15. A finding for an issue never sees local data.** When a number of the GitHub part passed
  its limit, the agent gets only that part, and it can not read the records or the transcripts.
  So the text of an issue can not hold them. A finding of the local part has no way to an issue.
- **P16. The program opens an issue only by a command that a person gives,**
  `development-cycle publish`. It shows the text first. The issue has the label
  `development-cycle`.
- **P17. A finding stays open until its number is checked.** The finding holds the number of its
  day. After the fix lands, the report shows the number of the next 20 lands beside it. Then the
  person closes the finding, and the next one can come.

## 5. The steps

- [x] **1. The three tools move into `tool/`** (P1, P2, P3): `bounded-run`, `julia-worktree` and
  `julia-rename.jl`. `CLAUDE.md` and the guides name the new paths. **Done when** `bounded-run
  selftest` passes from `tool/`; a new worktree, a test session and one request work with the new
  paths; the same commands work through the links; a report of `julia-rename.jl` works; and no
  file of the three names a private repository. **Done (2026-12-08).** What the work found:
  - The self test passes its 25 checks, two of them new. On this machine the defaults give 45.8
    GiB and the cores `8-12,14-28,30-31`. The first version of P1 took each core that is not
    isolated, so a job would take the cores 0 to 7, which the pool of today leaves to the person.
  - A job did not pass `BOUNDED_RUN_TOTAL` to its command. The test runner grows its own job, so
    it used the default and not the value of the machine. The two variables now go to the command.
  - `julia-worktree` gives the same mounts and the same load path as the tool of before for each
    worktree of a repository that depends on this one. A worktree of this repository no longer
    mounts the main checkout of such a repository. No file here reads it.
  - `seed` with no option compiles this repository and each one that the seed of this Julia
    holds. For a new Julia, name the others once with `--repositories`.
  - `new` was tried in a small repository with another folder name and an empty seed. The session
    ran with 2 cores and one worker, because other sessions held the rest of the budget.
  - The machine itself changes at the land, not in the repository: the three links of P3 in
    `workspace/bin`, and the two variables in the `env` of `~/.claude/settings.json`.
- [x] **2. The report from the logs that exist** (P4 to P12). The program gets the commands
  `collect`, `report` and `selftest`. The self test makes its own small logs, with a known answer
  for each label. It needs no network, and the job `guards` of CI runs it. **Done when** the self
  test passes, the report covers the lands of the last 14 days, and I checked three of its lands
  by hand against the transcripts and git. **Done (2026-12-08).** The program is
  `tool/development-cycle`, and its settings are `tool/cycle-guard/project.toml`. The first
  `collect` read 571 transcripts in 1 min 7 s, and the store has 48 MB. What the work found:
  - Sessions remove their job records with `bounded-run clean` long before 7 days. The store got 27
    jobs, so the times of commands come from the transcripts first.
  - A test session that stays open (`--stay`) runs for hours and tests only on a request. Its
    job does not count. The setting `idle_commands` names such commands.
  - **The hand check found two faults of the first version.** A wait for approval was lost when the
    summary of a session came between the question and the answer. And a command that waited for
    a permission in the editor counted as a command that ran, up to 12.7 h for one `grep`.
  - Both tools that run a command stop it at its limit, 10 minutes at most. Of 49,139 calls of
    `Bash` in 20 days, none took longer. So the part of a call past its limit is a wait for a
    permission.
  - A message that a person writes in the editor has no mark of its sender. The program takes a
    plain message of an editor session as one of a person. A program that drives such a session
    counts as a person too.
  - The lands that I checked: `innermost-click` and `an-agent-event-wakes-the-window` (the waits
    agree with the raw events), and `worktree-compiles-none` (tests ran during the waits that the
    report does not show).
  - "No record" has two known causes: the session of the change works on another change, and a
    parent session never names the worktree in which its subagent works. Step 4 closes the second.

  The numbers of the first report:

  | | 14 days | 7 days |
  | --- | --- | --- |
  | changes | 66 | 31 |
  | from the first edit to `main`, median | 3 h 22 | 2 h 23 |
  | the wait for approval, median | 16 min | 21 min |
  | share of the time: wait for approval, approver away | 48 % | 43 % |
  | share: wait for approval, approver active | 9 % | 3 % |
  | share: tests | 15 % | 15 % |
  | share: other commands and jobs | 15 % | 20 % |
  | share: the agent | 2 % | 3 % |
  | share: no record | 10 % | 15 % |
  | from a push to the CI run that confirms it, median | 28 h 14 | 3 h 23 |
  | CI runs of a push: passed, failed, cancelled | 10, 9, 38 | 8, 2, 19 |
  | changes whose first finished CI run failed | 41 of 64 | 11 of 29 |
- [x] **3. The owner reads the first report.** I show the report and the largest losses of time
  in it. The owner says if it is useful, and sets the limits of `project.toml` from its numbers.
  **Done when** the owner answered. If the answer is "not useful", the plan stops here and moves
  to `plan/done` with the report. **Done (2026-12-08):** "it is useful but the from push to CI
  confirm 3 h 23 minutes is ridiculously long", and "continue with step 4". The limits, over 7
  days; the owner named no value, so these are proposals of the assistant:

  | Number | Now | Limit |
  | --- | --- | --- |
  | from a push to the CI run that confirms it, median | 3 h 23 | 1 h |
  | changes whose first finished CI run failed | 11 of 29 | 10 % |
  | from the first edit to `main`, without the time when the approver is away, median | 2.3 h | 3 h |
  | time with no record | 15 % | 20 % |

  The first limit was 3 h in my question. After the answer of the owner I set it to 1 h.
- [x] **4. The logs that are missing.** `julia-worktree new` and `run` record the session, the
  worktree and the branch. `bounded-run` records the end of each job. If the report of step 2 shows
  another large gap, the plan names it here before the work starts. **Done when** the report of new
  lands takes the link from these records, and the plan holds the share of the time with no
  record, before and after. **Done (2026-12-08),** with these facts:
  - `bounded-run` writes one line for each job that ended in its own file `ended.jsonl`, and not
    in the store of P6. So it knows nothing of the report, and the store holds no command line.
    `clean` leaves the line, and a start removes it after 30 days.
  - `julia-worktree` writes the session to `link.jsonl` of the store. A subagent has the ID of its
    parent, so the link names the parent.
  - The report also links a parent session through the worktree of its subagents. This works for
    old transcripts too. A link counts only while the session names no worktree itself: without
    this rule, one change lost 9 h to the worktree of its subagent.
  - When a session ends, its change waits for a person until the next session works on it.
  - The share with no record, before and after: 15 % and 11 % for 7 days, 10 % and 9 % for 14 days.
    This is from the new rules on old transcripts. The two new logs have an effect only for the
    work after the land, so the numbers of that work come with step 6.
  - What stays is mostly the time in which the session of a change works on another change.
- [x] **5. The guard** (P13 to P17). The commands `guard`, `findings` and `publish`, the
  instructions, and a systemd timer of the user that runs `guard` once a day on this machine. A
  desktop notification says that there is a finding. **Done when** a limit that I set low for the
  test gives one finding; a second run gives none, because the first is open; the guard could
  write no file; and `publish` shows the text and stops before the issue. The first real issue
  needs the word of the owner. **Done (2026-12-09),** with these facts:
  - The four numbers have names in `NUMBERS` of the program, and `[limits]` of `project.toml`
    names them in the order in which the guard checks them. `[guard]` holds the days (7), the
    agent command, its folders and its time (30 min).
  - The quality number of step 3 counted the changes whose first finished CI run failed. The guard
    counts the pushes to `main` instead, because a number of the GitHub part reads only GitHub
    (P15). Over the 7 days before 2026-12-09, the two give 36 % of 33 pushes and 38 % of 34
    changes (13 of 34).
  - `guard` collects first, because the logs of the machine do not stay. Then it writes nothing
    when a finding is open or when no number passed its limit. The time of a number starts at
    the land of the fix of its last finding, or at its close when it has no fix, so that a closed
    finding does not come back from the data before its fix.
  - The agent is `claude -p --restricted` with the tools `Read`, `Grep` and `Glob`, and `Bash`
    only for `gh run list` and `gh run view`. It has no `git`, because `git log --output=FILE`
    writes a file and the allow list of `claude` lets it pass. The program gives the commits of
    `origin/main` in the prompt, and `GH_REPO` names the repository for `gh`. The permission
    check of `claude` stops a redirection and `tee`.
  - The agent runs in `bwrap`, with its own processes, so that none outlives it. All files are
    read-only but `~/.claude`, where `claude` keeps its login: it writes a new token through a
    temporary file and a rename in that folder, so a token that it can not write would be lost.
    In that folder, the files that set what `claude` runs (`agent_protected`: its settings,
    hooks, skills, agents, commands and plugins) stay read-only. `/tmp`, `/var/tmp`, the runtime
    folder of the user with its services and its bus, the git folder of the checkout, the
    transcripts, the records and the jobs are empty folders. So the agent of both parts gets the
    data of this machine only from its prompt, and P15 holds without a second rule. With no
    `bwrap`, the guard starts no agent.
  - The finding is the answer from its first line that starts with `# `. An answer with no such
    line gives no finding. An agent that fails or takes more than its time gives a desktop
    notification and no finding, and `guard` ends with code 1.
  - The findings change under a lock of the store, from the file as it is at that moment. So a
    `publish` or a `--close` during the run of the agent stays. A second `guard` while one runs
    does nothing.
  - A run that GitHub runs again keeps its ID. So the store keeps the result and the end of the
    first attempt of each run, and `first_run_failed_percent` and the count of the local part
    use the first attempt. A failure that a run again hides still counts.
  - With no record of a session, the numbers of the local part are "not measured" (P11).
  - `findings ID --fixed COMMIT` names the commit of the fix. Then the number counts at most 20
    pushes or changes after its land, and without a fix, those after the day of the finding.
    `findings ID --close` closes it.
  - `publish` asks only a person at a terminal. A piped `yes` opens no issue. The label
    `development-cycle` is made with the first issue.
  - The program has a fourth command, `timer`, which writes the service and the timer of systemd
    for the main checkout and starts the timer: each day at 06:00, also after a missed day. The
    service has `MemoryMax=4G` and `TimeoutStartSec=2h`, so systemd bounds it as `bounded-run`
    would. `RuntimeMaxSec` has no effect on a service of the type `oneshot`. `timer --remove`
    stops and removes both.
  - The self test has 36 checks, with a fake agent and a fake `gh`. Where `bwrap` does not run,
    such as in CI, it prints a `skip` line for the check of the sandbox.
  - A review of the diff found the faults that the points above fix: a closed finding came back
    the next day, a change of the findings during the run of the agent was lost, the agent could
    reach the services of the user and write to the settings of `claude`, `git` reached the
    reflog and the local branches, a run again erased a failure, the time bound of the service
    had no effect, and a failed agent gave no notification.
  - The test with the real data, on a new copy of the store, after the fixes: the numbers of 7
    days were 2.76 h for `confirm_hours` and 36 % for `first_run_failed_percent`. Both passed
    their limits, so no low limit was needed. The agent wrote finding 1 on `confirm_hours` in
    3 min, with a peak of 381 MB. It counted the 33 pushes itself and got the median of the
    report. It names the length of a run that passes (at least 1 h 31), the runs that a push
    cancels (20 of 33), the jobs that took too long before `dc2d86dee`, and three failed runs. It
    proposes to split the long jobs so that no job takes more than about 40 min. A second run
    started no agent, because finding 1 was open. The main checkout had no changed file after the
    run. `publish 1` with a piped `yes` showed the text and opened no issue, and GitHub has no
    label `development-cycle`. Before the fixes, `findings 1 --fixed f3eb78382` and `--close`
    worked on the first copy of the store.
  - The agent also found that run 48030060300 counts as cancelled, while its job "integration 3
    of 4" failed. A failure in a run that a push cancels is not in `first_run_failed_percent`.
  - `timer` wrote and started the timer, and `timer --remove` removed it. The timer stays off until
    step 5 lands, because the timer runs the program of the main checkout.
- [x] **6. The documents.** A guide `documentation/guide/development-cycle-guide.md`, its line in
  the index, and the section "The cycle of a change" of `CLAUDE.md`. The plan also gets the share
  of the time with no record for the lands after step 4. The guide says what another
  developer needs: Linux with systemd, `bwrap`, Python 3.11 and `gh`. **Done when** the guard of
  the documentation passes, and the commands of the guide work in a new clone. **Done
  (2026-12-09),** with these facts:
  - The guide also names Claude Code, because its transcripts give the times of the agent and
    of the person, and `claude` is the agent of the guard. `CLAUDE.md` got one paragraph after
    the list of "The cycle of a change".
  - The guard of the documentation passes, with the same 10 known faults of `main` and the same
    176 lines for a person to read as before the change.
  - The commands of the guide, in a new clone of `main` at `1e87dc813` with its origin on GitHub
    and a store of its own, all ended with code 0: `selftest`, `collect` (573 sessions),
    `report`, `guard` (an agent wrote finding 1 on `confirm_hours`, 2.72 h of 32 pushes),
    `findings`, `findings 1`, `publish 1` with a piped `yes` (no issue), `findings 1 --close`,
    `timer --at 08:30` and `timer --remove`. The clone had no changed file after the run. Its
    folder was `fresh-clone`: a folder `<repository>-<name>` counts as a worktree of that
    repository in the report of this machine.
  - The job of the clone had a peak of 2.7 GB. The program of `main` and a version that keeps
    only the fields that the reader uses both read all transcripts again in jobs of their own:
    321 MB and 124 MB, with the largest transcript at 172 MB. So the peak of the clone was the
    file cache of the first read of 2.9 GB of transcripts, which `bounded-run` counts to the job.
    The kernel frees that cache under a limit, so the reader stays as it is.
  - The lands after step 4: one change, `cycle-guard` with step 5, of 36 minutes. No record
    explains 0 % of it: the agent 52 %, the wait for approval while the approver was away 32 %,
    and the commands 17 %. One change is too few for a share; the report of the next weeks
    gives it.

## 6. What this plan does not do

- It makes no step of the cycle faster. The plans `agents-work-fast.md`,
  `a-change-runs-only-the-tests-that-it-reaches.md` and
  `a-test-starts-from-the-image-of-the-compiler-server.md` do that. The report can show what each
  of them gained.
- It does not fix CI. The owner asked on 2026-12-09 to find its problems and to fix nothing
  ("don't fix anything only identify the problems"). They are in section 10.
- It does not cover omnet-julia and inet-cpp. Each one gets its own short plan after step 3.
- The guard starts no build and no test, and it prepares no fix.
- The guard does not run in CI.

## 7. How the work runs

- The work is in a worktree of its own, with one commit for each step.
- Steps 1 and 4 change tools that other sessions use. The links of P3 change only after the land
  of step 1, and only while no job of `bounded-run` is at its start.
- The timer of step 5, the variables of P1 and the links of P3 are changes of this machine
  outside the repository. Each one is named in the report of its step.
- A land on `main`, a push, the new label and each issue need the word of the owner.

## 8. The answers of the owner

All of 2026-12-08, in the discussion before this plan:

- What the guard must make smaller, with the time from the first edit to `main` as option A: "A,
  with the wait for me as a separate number".
- If each land of a branch is one change: "yes, each land is one change".
- What the guard may do before it asks, with "read and report" as level 1: "yes, level 1 for the
  start".
- If the shared part goes into a new private repository: "no, why not the respsective
  repositories? other developers will need that too. I'm in control of each 3".
- If `bounded-run` and `julia-worktree` can move into `tool/` of projectured-julia: "yes, move
  them into projectured-julia".
- If findings become GitHub issues, each one after the yes of the owner, and if I write the plan
  for projectured-julia only: "yes, I agree, write the plan".
- If the plan is approved, and if step 1 starts: "yes, I approve, include julia-rename.jl and start
  with step 1".
- If step 1 lands with the two changes of the machine, and if `main` is pushed: "yes, land it, push,
  and continue with step 2".
- If the report is useful, and if the work continues with the limits that I named: "it is useful
  but the from push to CI confirm 3 h 23 minutes is ridiculously long", "continue with step 4".

Of 2026-12-09:

- If steps 2 and 4 land and `main` is pushed, and if CI is fixed before step 5: "1: yes", "2:
  don't fix anything only identify the problems".
- If step 5 starts: "yes, continue with step 5".
- If step 5 lands, `main` is pushed and the daily timer starts, and if step 6 starts: "yes, land
  it, push, and continue with step 6".
- If step 6 lands and `main` is pushed: "yes, land it and push".
- If the limit of 1 h for the time from a push to the CI run that confirms it is right: "Yes".

## 9. Open points for the owner

- The first real issue (step 5). When the plan closed, the store held no finding. The first daily
  run of the guard writes one if a number is over its limit. The owner types yes at a terminal to
  publish it.

## 10. The problems of CI (2026-12-09, found, not fixed)

The data: the runs of a push to `main` of the 14 days before 2026-12-09, and the jobs of the 6
newest runs that finished. A CI run that passes takes about 2 hours, and a push waits 3 h 23 for
the run that confirms it (median, 7 days).

1. **A push cancels the run in progress.** 32 of 53 runs were cancelled, after 38 minutes of
   work each (median), 41 hours in sum. Two pushes are 156 minutes apart (median), and 23 of 52
   are less than 2 hours apart. So a run often ends only when no push comes for 2 hours.
2. **The long tests compile in CI.** In the longest job, `test_catalog` takes 28 minutes and
   `test_application` 27 minutes. On this machine they take 11.1 and 4.7 minutes, of which 10.5
   and 4.2 minutes are compile. The probable cause is the option `--code-coverage=@.`: the comment
   of the workflow says that the coverage leaves the compiled code of the package images out. No
   run without coverage measured it.
3. **One job decides the length of the run.** `integration 2 of 4` holds the two slowest parts and
   takes 1 h 55. The other three integration jobs take 58 to 99 minutes.
4. **Each job compiles the packages of the repository again.** In the setup of the longest job,
   27 packages compile in 7 minutes. The setup of the five jobs of `environment/all` takes 11 to
   22 minutes (median). The 86 caches of the repository have 10.7 GB, more than the 10 GB that
   GitHub keeps for a repository, and each job saves a new cache of up to 370 MB in each run.
   Whether the limit makes some setups slower is not proven.
5. **Each push runs all 43 jobs,** 650 to 750 minutes of jobs, whatever it changes. Only a change
   of `plan/` alone runs no job.
6. **Some faults show only after the land.** The rule of a land runs the suite of the changed
   package and no suite of a package that depends on it, and it names no static guard. In 14 days,
   8 runs of `main` failed. The failed jobs in the runs of 11-25 to 12-04 were integration jobs,
   and the static guards in 4 runs. The red run of 2026-12-08 (`01977a832`) failed one click
   test in `integration 4 of 4`, and the next commit fixed it.

Not a problem: the first job starts at most 1 minute after the push, and a long job waits at most
3 minutes for a machine.

The self test of `bounded-run` fails one check on 2026-12-09 after a restart with a new kernel:
"a grandchild that outlives the command ends with the unit". The version from before this plan
fails the same way. The unit ends about 40 seconds after the start of the job, which is the stop
limit of the unit, and the check waits only 2 seconds. A single job ends at once.

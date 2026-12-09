# Find what slows the development cycle

> **Kind:** procedure · **For:** developer · **Status:** current · **Stands on:** [testing-guide.md](testing-guide.md)

`tool/development-cycle` measures where the time of each change goes, from its
first edit to `main`, and how long CI needs to confirm a push. Once a day, its
guard compares four numbers with their limits, and an agent writes a finding
when a number passed its limit. This guide says what the program needs, how to
read its report, and how to work with a finding.

## What you need

- **Linux with systemd for the user.** `tool/bounded-run` runs each job as a
  service of the user, and the guard runs from a timer of the user.
- **`bwrap`**, the program of the package `bubblewrap`. `tool/julia-worktree`
  and the sandbox of the agent use it.
- **Python 3.11 or later.** `tool/development-cycle` and `tool/bounded-run` use
  only its standard library.
- **`gh`, signed in to GitHub.** The GitHub part of the report and `publish`
  read and write through it.
- **Claude Code.** Its transcripts give the times of the agent and of the
  person, and `claude` is the agent of the guard. Without transcripts, the
  numbers of this machine are "not measured". The settings can name another
  agent.

## What the program measures

A **change** is one land on `main` by a merge of a branch whose diff touches
more than the ignored paths. The ignored path of this repository is `plan/`. A
change starts at the first edit of the branch after its land before, and it ends
when `main` moves.

Each moment of a change has one label, the first in this list that is true:

1. A test runs.
2. A build runs.
3. Another command or job runs.
4. The agent works.
5. The change waits for approval, and the person is active.
6. The change waits for approval, and the person is away.
7. No record explains the time.

The person is active between two messages, in any session, that are at most 30
minutes apart. A command of the agent in the foreground stops at its time limit.
So when a call of a command took longer, the time before the limit was a wait
for a permission, and it counts as a wait for approval.

The program reads these sources:

- The reflog of `main`: the time and the branch of each land.
- The transcripts in `~/.claude/projects`: each edit, each command, each turn of
  the agent and each message of the person. The store keeps the times, and no
  text of a session.
- The jobs of `tool/bounded-run`. Each job that ended has a line in
  `/var/tmp/bounded-run/ended.jsonl`.
- The records of `tool/julia-worktree`: which session works in which worktree.
- GitHub: the CI runs of the workflow, the jobs of the runs that passed, and the
  pull requests.

The report finds the change of a session by the folder of its worktree,
`<repository>-<branch>`. So do the work of a branch in a worktree that
`tool/julia-worktree new` makes, and run the long commands as jobs of
`tool/bounded-run`.

## Collect and read the report

1. Copy the new records into the store:

   ```bash
   tool/development-cycle collect
   ```

2. Show the report of the last 14 days, or of another number of days:

   ```bash
   tool/development-cycle report
   tool/development-cycle report --days 7 --part github
   ```

The store is `~/.local/state/development-cycle/<repository>/`. The variable
`DEVELOPMENT_CYCLE_ROOT` names another folder for all stores. `report` reads
only the store, so collect first. The logs of the machine do not stay, so
collect at least once a week. The timer of the guard collects each day.

The report has two parts that never mix:

- **The GitHub part** reads only GitHub. It gives the results of the CI runs of a
  push to `main`, the time from a push to the first run that passed and holds its
  commit, and the longest jobs.
- **The part of this machine** is private. It gives the time from the first edit
  to `main`, the time of each label, the slowest changes, and the commands that
  took the most time.

A source that does not answer is "not read", with the time of its last numbers.
The report never shows it as zero.

## Start the guard

Start the timer once:

```bash
tool/development-cycle timer
```

It writes a service and a timer of systemd for the main checkout, and it starts
the timer. The guard runs each day at 06:00. If the services of the user did not
run at that time, the guard runs when they start again. `--at 08:30` gives another time, and `--remove` stops and
removes both. The output of each run is in the journal:

```bash
journalctl --user -u development-cycle-<repository>.service
```

Each run of `tool/development-cycle guard` does these steps:

1. It collects.
2. If a finding is open, it stops.
3. It compares each number of the last 7 days with its limit, in the order of
   the limits.
4. For the first number over its limit, it starts the agent with the
   instructions [guard.md](../../tool/cycle-guard/guard.md), the number, the
   part of the report that the number comes from, and the commits of
   `origin/main`.
5. It writes the answer of the agent as a finding, and it shows a desktop
   notification.

| Number | Part | What it measures | Limit |
| --- | --- | --- | --- |
| `confirm_hours` | GitHub | The median time from a push to `main` to the CI run that confirms it, in hours. | 1 |
| `first_run_failed_percent` | GitHub | The pushes to `main` whose first finished CI run failed, in percent. A run that ran again counts with its first attempt. | 10 |
| `edit_to_main_hours` | this machine | The median time from the first edit of a change to `main`, without the time in which the person is away, in hours. | 3 |
| `no_record_percent` | this machine | The share of the time of the changes that no record explains, in percent. | 20 |

After a finding closes, its number counts only the time after the land of its
fix, or after the close when it has no fix.

The agent reads and reports only. It runs in a sandbox of `bwrap` in which all
files are read-only, but the folder where `claude` keeps its login. In that
folder, the settings, the hooks, the skills and the plugins stay read-only. The
transcripts, the store, the jobs, the git folder of the checkout, `/tmp` and
`/var/tmp` are empty folders in the sandbox. Its tools read files and run `gh run
list` and `gh run view`. If `bwrap` is not there, the guard starts no agent.

## Work with a finding

1. List the findings, and show the text of one:

   ```bash
   tool/development-cycle findings
   tool/development-cycle findings 1
   ```

2. Fix the cause in a branch, and land it.
3. Record the commit of the fix after the land:

   ```bash
   tool/development-cycle collect
   tool/development-cycle findings 1 --fixed <commit>
   ```

4. Read the number after the fix in `findings`. It counts at most 20 pushes or
   changes after the land of the fix.
5. Close the finding. Then the guard can write the next one:

   ```bash
   tool/development-cycle findings 1 --close
   ```

A finding of the GitHub part can become a GitHub issue:

```bash
tool/development-cycle publish 1
```

The command shows the title and the text of the issue. It opens the issue, with
the label `development-cycle`, only when you type `yes` at a terminal. A piped
`yes` opens no issue. A finding of the part of this machine never becomes an
issue.

## The settings

The settings of a repository are in `tool/cycle-guard/project.toml`:

- `ignored_paths`: a land that changes only these paths is no change.
- `away_after_minutes`: the gap between two messages after which the person is
  away.
- `idle_commands`: a command with one of these words only waits for requests,
  such as a test session that stays open. Its time does not count.
- `[programs]`: the regular expressions that make a command a test or a build.
- `[github] workflow`: the file of the CI workflow.
- `[guard]`: the days of the numbers, the agent command and its time limit, the
  folders of its state, and the files in them that stay read-only. The agent
  command reads the prompt from its input and writes the finding to its output.
- `[limits]`: the limit of each number, in the order in which the guard checks
  them.

## Check the program

```bash
python3 tool/development-cycle selftest
```

The self test builds a small repository with known times, a fake agent and a
fake `gh`, and it needs no network. CI runs it. Where `bwrap` does not run, it
prints a `skip` line for the check of the sandbox.

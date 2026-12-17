# Record what the agents do

> **Kind:** procedure · **For:** developer · **Status:** current · **Stands on:** [development-cycle-guide.md](development-cycle-guide.md)

`tool/agent-record` writes a line when an agent of Claude Code starts and ends
something: a tool call, a shell command, a wait for a permission. The lines hold
the time, the exit code, the processor time and the memory. Its service also
samples the machine each second and keeps the files that each command started
with. The program draws no conclusion, so a later question can use the old lines.
This guide says what the record holds, how to install the recorder, and how to
stop it.

## What you need

- **Linux with systemd for the user,** and control groups of version 2. Without
  them the recorder still works, but a command has no peak memory of its group.
- **Python 3.11 or later** at `/usr/bin/python3`. The program uses only its
  standard library.
- **Claude Code.** Its hooks and its setting `CLAUDE_CODE_SHELL_PREFIX` call the
  recorder.

## What the record holds

The folder `~/.local/state/agent-record` has one folder for each day. Each line
of a file is one JSON object with its `source`, its `event` and its `time`. The
file `activity.jsonl` says what the agents did:

| Source | Lines |
| --- | --- |
| `hook` | Each event of a session under the name that Claude Code gives it, such as `PreToolUse` and `PostToolUse`. |
| `shell` | Each shell command: `start`, `group`, `signal` and `end`. |
| `job` | Each job of `tool/bounded-run`: `ask`, `wait` for room, `refuse`, `start`, `grow`, `shrink` and `end`. |
| `test` | Each request to `tool/run-tests.jl` and each step of its work (see below). |
| `group` | The last numbers of a command that left a child behind, or whose recorder was killed. |

A line with the event `fault` holds an error of the recorder itself, and
`tool/agent-record status` counts these lines. When an event of a session has a
field with the name of a field of each line, the line keeps it with `hook_` in
front: `SessionStart` has `hook_source`.

A start and an end are two lines with the same `id`, so a command that the
system kills leaves its start. The `end` of a command has the exit code, the
processor time and the peak memory of the command and all its children.

An `ask` of a job or of a test request holds the control group of its caller. The
last word of that group is the `id` of the shell command, so the two join.

A command that sends a request to an open test session does no work itself. The
session works, so `tool/run-tests.jl` writes a line for each step. Each line has the
`id` of its request:

| Events | What they bound |
| --- | --- |
| `ask` | the time when a client sent the request to a session |
| `start`, `end` | the request, or a run with no session; the start has the arguments, the checkouts and the job |
| `worker start`, `worker ready` | the start of a worker process |
| `revise start`, `revise end` | the apply of an edit by a worker |
| `load start`, `load end` | the load of a test package |
| `tree open start`, `tree open end` | the wait of a run with `--tree` until the holder of its worktree has the edits |
| `list start`, `list end` | the choice of the parts of a suite |
| `part start`, `part end` | one part; the end has its counts, its times and its memory |

The `worker` of a line is the id of its process, and the samples below name it too.

Three facts help to read the lines:

- The hooks report the end of a background command when it starts. The `shell`
  line has the true end.
- A command that Claude Code refuses has a `PreToolUse` line and no `shell`
  line.
- A command that the person cancels has no hook at its end. Its `shell` lines
  have the signal and the end.

### The samples

The service writes `sample.jsonl`. A control group and a process have a line only
when their numbers changed:

| Event | When | What it holds |
| --- | --- | --- |
| `machine` | each second | the processor time, the memory, the disk and the pressure of the machine; `root` is what the kernel counts for all groups together |
| `group` | each second | the processor time, the memory and the peak of one control group; each 5 seconds also the kinds of its memory |
| `group gone` | when it goes | the name |
| `process start`, `process end` | each 2 seconds | the program, the arguments, the folder, the group and the `JULIA_` variables; at the end the processor time |
| `process memory` | each 30 seconds or less often | the own part and the shared part of the memory of a process |

At the start of a day, each group and each process that runs already has a line. So the
file of a day needs no other day.

The groups of the user are all there. The rest of the machine has only its
highest groups. A process that lives less than two seconds can be missing, but
its group has its processor time. The kernel charges a page to one group only,
so the memory of the groups next to each other can be added. A group contains the
numbers of the groups inside it.

### The snapshots

The service takes a snapshot of a checkout at the start and at the end of each
command, job and test request that names it, after each edit of a file in it, and
in a round of all checkouts that an agent used in the last hour. `snapshot.jsonl`
has a line for each one, with the branch, the commit and the `tree`. Two lines with
the same `tree` mean that no file changed. A line with a change has `change_times`, the
time of the first and of the last change. It also names the first 50 changed `files`, and
`file_times` has the time of each one.

A snapshot holds the files that git follows and the new files. It also holds the
`Manifest.toml` and `LocalPreferences.toml` files beside each `Project.toml`,
because Julia loads them also when git ignores them. It leaves out each file
above 10 MB and names it in `left_out`. A checkout with more than 30,000 changed
files, or more than 1 GB of them, has a line `too large` with its commit only.
The scratch folder of a session has snapshots too, without its logs and compiled files.
They leave out each folder with more than 1,000 files, such as an unpacked program,
and name it in `left_out` with a `/` at its end.

The files are in a git store of the recorder, so the repository does not change.
To get the files of a snapshot into an empty folder:

```bash
git --git-dir ~/.local/state/agent-record/snapshot/store.git archive <tree> | tar x -C <folder>
```

### The days

A day that is over is compressed. A day older than 90 days goes, with its
snapshots. When the disk has less than 50 GB free, the recorder turns itself off
and shows a notification. `context.jsonl` describes the machine and the Julia
programs that ran.

### The check of a day

The service checks each day that is over and writes the result into `check.jsonl`.
`tool/agent-record status` shows the last seven results. To see one day, also the day of
today:

```bash
tool/agent-record check 2026-12-17
```

The check answers three questions. Each one has a limit:

| Question | Limit |
| --- | --- |
| Which share of the processor time of the user do the lines explain? | at least 95 % |
| For which share of the requests are the sources sure? | at least 95 % |
| How much disk does the day need? | at most 2 GB |

**The processor time.** A line explains the time of a command, of a job and of the
recorder by its control group. It explains other time by the processes that have lines.
The check names the groups with the most time that no line explains.

**The sources.** A request is a run of tests, or a command or a job that started Julia.
Its sources are sure when one snapshot has the files of the moment of its start, for each
checkout that it names. This is true in three cases:

- The last snapshot before the start and the next one have the same `tree`.
- All changes in the next snapshot came before the start. Then the next one counts.
- All changes in the next snapshot came after the start. Then the last one counts.

The check counts the other requests by their reason: `no snapshot`, `too large` or
`changed at the start`. A request that names no checkout does not count.

**The record is private.** It holds whole commands, the input of each tool and
the sources, also from private repositories. Only you can read the folder, and the program
sends nothing. The messages of the person and of the model are not in it, only
their length.

## Install the recorder

1. Install the program:

   ```bash
   tool/agent-record install
   ```

   The command runs the self test first. Then it copies the program to
   `~/.local/share/agent-record`, starts the service `agent-record`, and prints
   the settings. An edit of the repository does not change the copy.
2. Add the printed lines to `~/.claude/settings.json`. The program does not write
   that file.
   The sessions that are open use the new settings at once.
3. Run a command in a session of Claude Code. Then look at the number of lines
   and at the size:

   ```bash
   tool/agent-record status
   ```

After a change of the program, run `install` again.

## Stop the recorder

```bash
tool/agent-record off
```

This command stops all sources at once, also in the sessions that are open. The
service stays and does nothing until the recorder is on.
`tool/agent-record on` starts them again. To remove the recorder:

1. Remove the lines from `~/.claude/settings.json`.
2. Run `tool/agent-record uninstall`. It keeps the record, and it keeps the
   script `~/.local/share/agent-record/shell`.
3. When no session from before step 1 is open, remove the folder
   `~/.local/share/agent-record`.

Do not remove that script before the settings change. Claude Code runs each shell
command through it, so each command of each agent fails when it is not there.

## How a command runs

Claude Code calls the script `shell` with the text of the command. The script
starts the recorder. When the recorder is off or not there, the script runs the
command with `bash`, as Claude Code does without the setting.

The recorder writes the start, and starts the command in a control group of its
own. The service `agent-record` owns the folder of these groups. When a step
before the start of the command fails, the recorder runs the command with `bash`
in the same way. A stop of the service stops no command.

The assistant of the editor runs its commands in terminals of the editor. Its agent,
`ClaudeCodeACP.jl`, reads the same setting from `~/.claude/settings.json`, so these
commands go through the recorder too.

The recorder gives a signal to the command one second after it got the signal.
Claude Code sends a signal to the whole process group, so the command has it
already, and a second `SIGTERM` makes some programs skip their work at exit.

In a folder that is deleted, the shell script prints one warning line more than
`bash` alone.

## Check the program

```bash
python3 tool/agent-record selftest
```

The self test runs commands with and without the recorder and compares the
output and the exit code. It also takes snapshots of a small repository and
compares the files. It checks a small record whose numbers are known. It uses a folder and a service of its own. CI runs it.
Where systemd does not run for the user, it prints a `note` line and skips the
checks of the control groups and of the samples.

```bash
tool/agent-record measure
```

This command prints the time that the recorder adds to a command, as the
difference of the medians of 100 commands each.

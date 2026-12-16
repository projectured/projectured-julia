# Record what the agents do

> **Kind:** procedure · **For:** developer · **Status:** current · **Stands on:** [development-cycle-guide.md](development-cycle-guide.md)

`tool/agent-record` writes a line when an agent of Claude Code starts and ends
something: a tool call, a shell command, a wait for a permission. The lines hold
the time, the exit code, the processor time and the memory. The program draws no
conclusion, so a later question can use the old lines. This guide says what the
record holds, how to install the recorder, and how to stop it.

## What you need

- **Linux with systemd for the user,** and control groups of version 2. Without
  them the recorder still works, but a command has no peak memory of its group.
- **Python 3.11 or later** at `/usr/bin/python3`. The program uses only its
  standard library.
- **Claude Code.** Its hooks and its setting `CLAUDE_CODE_SHELL_PREFIX` call the
  recorder.

## What the record holds

The folder `~/.local/state/agent-record` has one folder for each day, with the
file `activity.jsonl`. Each line is one JSON object. Its field `source` says who
wrote it:

| Source | Lines |
| --- | --- |
| `hook` | Each event of a session under the name that Claude Code gives it, such as `PreToolUse` and `PostToolUse`. |
| `shell` | Each shell command: `start`, `group`, `signal` and `end`. |
| `group` | The last numbers of a command that left a child behind, or whose recorder was killed. |

A line with the event `fault` holds an error of the recorder itself, and
`tool/agent-record status` counts these lines. When an event of a session has a
field with the name of a field of each line, the line keeps it with `hook_` in
front: `SessionStart` has `hook_source`.

A start and an end are two lines with the same `id`, so a command that the
system kills leaves its start. The `end` of a command has the exit code, the
processor time and the peak memory of the command and all its children.

Three facts help to read the lines:

- The hooks report the end of a background command when it starts. The `shell`
  line has the true end.
- A command that Claude Code refuses has a `PreToolUse` line and no `shell`
  line.
- A command that the person cancels has no hook at its end. Its `shell` lines
  have the signal and the end.

**The record is private.** It holds whole commands and the input of each tool,
also from private repositories. Only you can read the folder, and the program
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
3. Run a command in a session of Claude Code. Then look at the number of lines:

   ```bash
   tool/agent-record status
   ```

After a change of the program, run `install` again.

## Stop the recorder

```bash
tool/agent-record off
```

This command stops all sources at once, also in the sessions that are open.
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
output and the exit code. It uses a folder and a service of its own. CI runs it.
Where systemd does not run for the user, it prints a `note` line and skips the
checks of the control groups.

```bash
tool/agent-record measure
```

This command prints the time that the recorder adds to a command, as the
difference of the medians of 100 commands each.

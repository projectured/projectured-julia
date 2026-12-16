# A record of the agents shows which alternative works best

> **Status (2026-12-16): approved by the owner ("yes, commit the plan and start with step 1", "yes,
> start step 2", "yes, start step 3", "yes, accept the new wording and start step 4", "yes, land both
> and start step 5"). Steps 1 to 4 are done and on the local `main` of this repository and of
> `ClaudeCodeACP.jl` since 2026-12-16, not pushed. Step 5 is in work: its check is done, and its 7 days
> are 2026-12-17 to 2026-12-23. The recorder records all sessions of the account `projectured` since
> 2026-12-16 10:45, on the word of the owner ("yes, skip the trial and record all sessions"), and it
> samples the machine and takes snapshots since 12:52 on that day.** The owner asked for the plan on
> 2026-12-15: "yes, write the plan for the recorder". Section 6 separates the answers of the owner from the proposals of the assistant, which are
> approved with the plan.

## 1. The ask

The owner, 2026-12-15:

- "we measure probes and tests and everything the agents do"
- "we need to record the raw data in log files, when something started, when it ended, how much
  CPU it used, how much memory it used, etc. we can compute the derived statistics from there"
- "Let's say the agents work with method 1, we do the measurements, then on the next day agents
  work with method 2 and we do the measurements again. We need to be able to compare."
- "We need to be able to record enough data from which we can conclude that which alternative
  works the best. Ideally we could even replay the important parts of recorded use with another
  alternative and see how it would have worked compared to the one which was actually used. The
  only way to decide if our approach is better than existing methods is to measure and compare."

When this plan is done:

1. A recorder runs all the time. It writes raw data about each thing that an agent does, and about
   the machine.
2. A report computes the statistics from the raw data only.
3. A replay runs a recorded period again with another alternative, and the same report compares the
   two.

## 2. The words

- **Alternative:** a way to turn an edit into a result. Section 4.5 names them.
- **Activity:** one thing that an agent does: a command, a test run, a probe, a build, an edit, a
  read.
- **Request:** an activity that runs code of a project: a test run, a probe or a build. A replay
  runs the requests again.
- **Period:** a part of a record between two times, with all its agents.
- **Snapshot:** the exact files of a checkout at one time.

## 3. The facts

Measured on 2026-12-15 on this machine (32 cores, 61 GB, Linux 7.0, Claude Code 2.1.332), one run
for each number.

| Fact | Number |
| --- | --- |
| Tool calls of the agents in 14 days | 49,004, from 24 sessions and their subagents |
| Shell commands in these calls | about 39,900, of which 14,552 ran through the Bash tool of the assistant in the editor (`mcp__claude_code_acp__Bash`) |
| A control group for one command (`systemd-run --user --scope`) | 3.8 ms median, 21.4 ms at most, 10 runs |
| A snapshot of projectured-julia (3,514 files) in a git store of its own | 1.55 s for the first, 11 to 13 ms for the next; 44 MB |
| A sample of memory and processor time of all 27 control groups of the user | 1.0 ms |
| `smaps_rollup` of the 57 processes of the user | 296 ms |
| Checkouts of the four repositories | 24 |
| Free disk | 176 GB, 90 % used |

What the sources of today give, and what they lack:

1. **The transcripts** hold each call with its time, and they stay for about 30 days. They have no
   processor time and no memory.
2. **`bounded-run`** writes the processor time and the peak memory of a job into `result.json`, and
   removes that file 7 days after the end. The line that stays, in `ended.jsonl`, does not have
   them. No record holds the time that a start waited for room.
3. **The test supervisor** writes the time, the compile time and the peak memory of each part
   (`PartRecord`) when a run asks for it. It writes no time of day, and nothing about a request to a
   session.
4. **A shell command outside `bounded-run`** runs in the control group of the editor, VS Code. So
   nothing separates its processor time from that of VS Code.
5. **`tool/development-cycle`** tells where the time of a change goes, from its first edit to `main`.
   It does not compare alternatives. It stays as it is.

What Claude Code gives, from its documentation:

- A hook runs before and after each tool call, also in subagents and in VS Code. It gets the
  session, the agent, the input and an id of the call. After the call it also gets the duration
  without the wait for a permission.
- A hook can run with no delay for the agent (`"async": true`).
- `CLAUDE_CODE_SHELL_PREFIX` names a program that gets each shell command and runs it.
- **Not documented:** a hook at the end of a background command, and the effect of the prefix on the
  permission rules. A cancelled call runs no hook at its end. Step 1 tests these three.

## 4. The design

### 4.1 Who writes the record

One program, `tool/agent-record`, in Python with the standard library only, as `bounded-run` is.

| Source | When | What it adds |
| --- | --- | --- |
| **hook** | each event of a session: start and end of a tool call, a message of the person, a permission, the start and the end of an agent | who, what, when |
| **shell** | each shell command, through the prefix (section 4.9) | a control group for the command: its processor time, peak memory and exit code, with all its children |
| **job** | each job of `bounded-run` | the time of the ask, the time of the start, the limits, the use |
| **test** | each request to the test supervisor, each apply of an edit, each part | the work inside a session, which no command shows |
| **server** | each work item of a server of an alternative | the request that it serves, or "background" |
| **sampler** | each second, a service of systemd | the use of each control group and of the machine |

Each source writes its lines itself. If the sampler stops, the lines of the other sources remain.

### 4.2 The files

A folder for each day: `~/.local/state/agent-record/<date>/`. Each file has one JSON object on each
line, and a program only appends to it.

- **`activity.jsonl`**: one line for each start, each begin of the work after a queue, and each end.
- **`snapshot.jsonl`**: one line for each snapshot: the checkout, the commit, the tree, the time
  before and after. The files are in a git store beside the days. A snapshot replaces the "edit"
  file of the first idea, because agents also change files with shell commands.
- **`sample.jsonl`**: one line each second for the machine, and one for each control group whose
  numbers changed. Each process has a line at its start, with its command and its parent, and one at
  its end, with its processor time. Each process that worked gets a line with its shared and its own
  memory, every 30 s or less often, so that this look takes at most 0.3 % of a core.
- **`context.jsonl`**: the machine, the kernel, the version and the commit of each Julia that ran, and
  the hash of the recorder: one line at each start and at each change. The alternative of each day is C
  until the first adapter comes, so no line names it yet.

A line of a hook keeps the name that Claude Code gives the event: `PreToolUse` is the start of a tool
call, and `PostToolUse` or `PostToolUseFailure` is its end. The messages of the person and of the model
leave only their length.

An example of one test request. The numbers are invented:

```json
{"source":"hook","event":"PreToolUse","time":1000.00,"session_id":"16c7","tool_use_id":"toolu_41","tool_name":"Bash","tool_input":{"command":"... run-tests.jl --send ..."}}
{"source":"shell","event":"start","time":1000.02,"id":"s-881","session":"16c7","folder":"...","command":"..."}
{"source":"shell","event":"group","time":1000.03,"id":"s-881","group":".../agent-record.service/s-881"}
{"source":"test","event":"ask","time":1000.09,"id":"1000-77","folders":["..."],"arguments":["--only","cell","ProjecturedKernelTest","test_kernel"],"session":"...","group":".../agent-record.service/s-881"}
{"source":"test","event":"start","time":1000.10,"id":"1000-77","folders":["..."],"job":"topic-session","process":700}
{"source":"test","event":"revise start","time":1000.11,"id":"1000-77","worker":710}
{"source":"test","event":"revise end","time":1003.40,"id":"1000-77","worker":710,"answer":["revised","yes"]}
{"source":"test","event":"part start","time":1003.50,"id":"1000-77","worker":710,"part":"ProjecturedKernel/test_cell","package":"ProjecturedKernelTest"}
{"source":"test","event":"part end","time":1009.75,"id":"1000-77","worker":710,"part":"ProjecturedKernel/test_cell","is_retried":false,"record":{"result":"done","pass":"334","compile_seconds":"5.1"}}
{"source":"test","event":"end","time":1009.80,"id":"1000-77","exit_code":0}
{"source":"shell","event":"end","time":1009.95,"id":"s-881","exit_code":0,"cpu_seconds":0.4,"memory_peak":71000000,"children_left":false}
{"source":"hook","event":"PostToolUse","time":1009.97,"session_id":"16c7","tool_use_id":"toolu_41","duration_ms":9950}
```

The command itself used 0.4 s of processor time. The work was in the session. The lines of the
source `test` and the samples of the group of the session show it.

### 4.3 The rules of the record

1. **Raw data only.** No line says "test" or "probe" about a command. The report decides that from
   the text of the command, so a better rule also works for old records.
2. **A start and an end are two lines.** A process that the system kills leaves its start.
3. **The recorder never stops an agent.** If any step of the recorder fails, the command runs as if
   no recorder was there. `agent-record off` stops all sources at once.
4. **All work counts.** Each process of the user is in a control group of the samples, so a server
   or a background process can not hide its cost.
5. **Memory counts once.** The kernel charges a page to one control group only. So the sum over the
   groups is the memory of the machine, also when processes share pages.
6. **The record is private.** It holds commands and sources, also of private repositories. The
   folder has the mode 700, and nothing leaves the machine. A report for other people holds only
   statistics.
7. **The disk has a bound.** A closed day is compressed. A day older than 90 days goes, and the
   recorder stops with a notification when less than 50 GB of the disk is free.

### 4.4 A snapshot for each run

A replay needs the exact sources of each request. A command asks for a snapshot of the checkouts that
it names, at its start and at its end. Each other tool that can write a file asks at its end. A round
takes each checkout that an agent named in the last hour, every minute or less often, so that the
round takes at most 0.3 % of the time. The scratch folder of a session is a checkout too, because
probes are there.

- The snapshot uses an index and a store of its own, so it changes nothing in the repository.
- It also takes the `Manifest.toml` and `LocalPreferences.toml` files that git ignores, beside each
  `Project.toml`, because they decide what Julia loads. It leaves out each file above 10 MB, and names
  it. A checkout with more than 30,000 changed files or more than 1 GB of them has no snapshot, only a
  line with its commit.
- Each snapshot is a commit under `refs/day/<date>/<checkout>` in one store. It does not use the
  objects of the repository, so it stays when the repository removes a branch.
- The sources of a request are **sure** when one snapshot has the files of the moment of its start.
  That is so when the snapshot before the start and the next one have the same tree. It is also so when
  all changes in the next one came before the start, or all of them after it. A line of a snapshot has
  the times of its first and its last change for this. The report counts the requests that are not sure.
- The snapshot of a scratch folder leaves out each folder with more than 1,000 files, and names it.

### 4.5 The alternatives

| | Alternative | What runs a request |
| --- | --- | --- |
| A | Plain Julia | an official build of Julia, and a new process for each run |
| B | A session with Revise, official Julia | an official build, and one open test session for each checkout |
| C | A session with Revise, our Julia | the way of today, from `CLAUDE.md` |
| D | The tree of holders | the branch `tests-in-the-tree` of CompilerServer.jl |

B against C shows what our changes of Julia do alone. B against D is the comparison that counts
for other Julia developers. Each alternative has an adapter: a program with the five commands `prepare`,
`change`, `test`, `probe` and `build`. A new alternative needs only a new adapter.

### 4.6 The replay

A replay takes a period and an alternative. For each agent it makes a list of the requests and the
pauses between them, and it runs the lists at the same time.

1. **A pause begins when the agent got its last result,** not at a fixed time. So a faster
   alternative finishes the period earlier, as it does in real use.
2. **Only requests run again.** Each other activity becomes a pause of its recorded length: the model
   that thinks, a read, a commit, a command that uses the network.
3. **A look at a job is no request.** Agents look at a job again and again because it is slow. In the
   replay, the agent gets the result when the job ends.
4. **A pause for a person is at most 5 minutes.** A night says nothing about an alternative.
5. **Each replay starts from the same state:** the same checkouts and the same seed of compiled
   files, with no session open. No other work runs on the machine.
6. **The recorder records the replay too.** So one report serves the real use and the replay.

The replay stands on one assumption: an agent that gets the same results does the same things. The
correctness rule gives the same results. Only the times differ, and rules 1 and 3 handle that.

What a replay can not show: an agent that gets faster answers possibly asks more often. Only the
real days with the new alternative show that.

### 4.7 From the goals to the data

The goals are those of `documentation/design/development-cycle.md` of CompilerServer.jl.

| Goal | Computed from | Real days | Replay |
| --- | --- | --- | --- |
| Request-to-result latency | start and end of each request, with the queue | yes | yes |
| Scaling with project size | latency by the functions that the snapshots show as changed, for each repository | yes | yes |
| Cold-start latency | the first snapshot of a checkout, the end of its first request | yes | yes |
| First-call latency | compile time of each part | tests only | yes |
| Marginal memory per checkout | samples of the groups, by the count of active checkouts | yes | yes: 1, 2, 4 and 8 agents |
| CPU time per request | processor time of all groups in a period, divided by its requests | yes | yes |
| Repeated compilation | the list of compiled calls of each process (`--trace-compile`) | no, it changes the times | one extra run |
| Peak memory of a build | the group of the build | yes | yes |
| Parallelism of a build | processor time and time of the group | yes | yes |
| Disk space and I/O | size of the caches at the start and the end of a period | yes | yes |
| Correctness (a constraint) | the result of each test and probe, against alternative A | no | yes |

The recorder does not measure the goals for the products: the size, the equal bytes, and the speed of
the built code. `bench/` of CompilerServer.jl measures these.

### 4.8 How we decide

The rule is fixed before the first comparison, so that a result can not change it.

1. **Three periods of one hour, chosen by a rule:** the hour with the median count of requests, the
   hour with the most requests, and the hour with the most callers of changed functions.
2. **Each alternative runs each period two times,** in the order first, second, second, first.
3. **The report shows each measure alone:** the median, the value that 1 request in 10 exceeds, and
   the range of the runs. There is no single score.
4. **An alternative is better** when its median latency is lower in each period, no result is wrong,
   and no other measure is more than 10 % worse. If not, the report shows the trade-off, and the
   owner decides.

### 4.9 How a shell command is recorded

Step 1 found this form. Each part of it has its reason in the results of step 1.

1. `CLAUDE_CODE_SHELL_PREFIX` names a small `sh` script outside the repository. The script starts the
   recorder when the recorder is there, and else it runs the command with `bash -c`.
2. The recorder that runs is an installed copy. `agent-record install` makes it after the `selftest`
   passes, so an edit of the repository can not break the commands of the agents. The copy is a module
   with a small start program, because Python keeps the compiled form of a module only.
3. The recorder writes the start line first, before any other step.
4. One service of the user owns a folder of control groups (`Delegate=yes`, `KillMode=process`). The
   recorder makes a group there, and starts the command inside it with `clone3` and
   `CLONE_INTO_CGROUP`. When a step fails, the command starts with no group.
5. At the end, the recorder reads the group, writes the end line, and removes the group when it is
   empty. A child that still runs keeps the group. The service looks each second, and it writes the last
   numbers of a group that is empty and removes it.
6. The hooks have the form with `args`, which does not go through the prefix. They run beside the
   session (`async`), except the one for the end of a session.
7. A signal to the recorder reaches the command one second later, if the command still runs. The sender
   stops the whole process group, so the command has the signal already. A second SIGTERM makes Julia
   skip its work at exit.
8. A SIGKILL to the recorder ends the command too, as a SIGKILL to `bash` does with no recorder.
9. After the start of a command, no fault of the recorder starts the command again.

## 5. The steps

Each step has a bar. Each step is a commit in a worktree.

1. [x] **Probe the hook and the prefix** (done 2026-12-15, the results are below). One session with its
   own settings runs each kind of command with and without the recorder: foreground, background, `cd`, a
   time limit, a cancel, a denied permission, a subagent, and the Bash tool of the editor. *Bar:* each
   command behaves in the same
   way, and each one leaves a start and an end. *If the prefix changes a permission or a result:* the
   recorder uses no prefix, and the sampler finds the processes of a command by the variable
   `CLAUDE_CODE_SESSION_ID` in their environment.
2. [x] **The program, the hooks and the shell commands,** with a `selftest`. *Bar:* at most 30 ms more
   for a command, in the median of 100. (Done 2026-12-16, the results are below. The owner
   skipped the trial in one session, and the settings are in `~/.claude/settings.json`.)
3. [x] **The sampler and the snapshots,** as a service of the user. *Bar:* at most 2 % of one core over
   an hour, and the sum of the groups agrees within 5 % with what the kernel counts for all processes.
   (Done 2026-12-16, the results are below. The owner accepted this wording of the second bar on that
   day. The first wording compared with the memory of the machine, and it did not hold.)
4. [x] **The lines of `bounded-run` and of the test supervisor,** and the prefix for the terminals of the
   editor. *Bar:* the self test of `bounded-run` and the tests of the supervisor pass. (Done
   2026-12-16, the results are below. They are on `main` since that day.)
5. [ ] **The baseline: 7 days of normal use** with the way of today. `agent-record check` runs each day.
   *Bar:* the lines explain 95 % of the processor time of the user, 95 % of the requests have sure
   sources, and a day needs at most 2 GB. (In work: the command is done, and the days are 2026-12-17 to
   2026-12-23.)
6. [ ] **The report,** computed from the files only: the measures of section 4.7 for each alternative,
   in groups by the kind of edit. *Bar:* for 20 requests chosen at random, the report agrees with a
   count by hand.
7. [ ] **The replay, with the adapters A, B and C.** *Bar:* the replay of C gives the median latency and
   the processor time of the recorded period within 20 %. If it does not, the replay does not stand
   for the real use, and the plan stops here with a report.
8. [ ] **The comparison of A, B and C** on the three periods, with the report.
9. [ ] **The adapter D and its comparison.** It starts when the tree runs the suites of the kernel and
   the platform. A request that the tree can not run goes to B, and the report counts these.

### The results of step 1 (2026-12-15)

A separate `claude -p` process with its own settings ran each case one time without and one time with a
test recorder. The 12 basic commands, the cancel, the time limit and the child process ran with Claude
Code 2.1.332, the build of the terminal. The quotes, two refused commands and the subagent ran also
with 2.1.347, the build that VS Code starts.

**The bar holds for each case that ran:** each command gave the same output, the same exit code and the
same answer of the permission rules, and each command that ran left a start and an end.

| Case | Result |
| --- | --- |
| Permission rules: allowed, denied, not allowed | equal; the rules see the command without the prefix. A refused command has a start in the hooks and no shell line. |
| Background command | the hook ends when the command starts; the shell line has the true end |
| Time limit | Claude Code stops the command (SIGTERM), or moves it to the background. In the second case the true end came 13 s after the end of the hook. |
| Cancel | no hook at the end; the shell line has the signal and the end |
| `cd`, quotes, a here document, a pipe, the input | equal |
| A child that lives longer than its command | it lives on, as without the recorder |
| Subagent | its hook lines have the id of the agent; its shell lines have only the session, so the report joins them by the session, the text and the time |
| The form of the editor (`bash -c` in a process group of its own, stopped by a signal to the group) | equal; tested outside the editor |

What step 1 changed in the design:

1. **A prefix that names a missing file breaks each command of each agent** (exit code 127). So the
   prefix is a small script with a fallback.
2. **A group from systemd is too slow, and it stays.** systemd kept the group of almost every command
   after its end: 125 groups in this probe. They were empty, and they are removed.
3. **The move of a process into a group is slow** when the machine is quiet. A start inside the group
   needs no move.
4. **A hook with `command` alone goes through the prefix too.** A hook with `args` does not.
5. **A start line after the first steps can get lost:** one recorder was killed before it wrote.

The time that the recorder adds to a command that does nothing, as the difference of the medians, with
a pause of 0.5 s between the commands:

| How the command gets its group | Commands | Added time |
| --- | --- | --- |
| systemd makes the group (with the fallback script) | 40 | 46 ms |
| the recorder makes the group and moves into it | 60 | 37 ms |
| the recorder starts the command inside the group | 100 | 19 ms |

About 14 ms of the last number is the start of Python.

Not tested in step 1, and tested later:

- a permission that a person gives in the dialog, and VS Code itself with its window: step 2, in one
  session of the owner, before the settings change for all sessions;
- the Bash tool of the assistant inside the editor: step 4, with the change of the terminals.

### The results of step 2 (2026-12-15)

`tool/agent-record` writes the lines of the sources `hook`, `shell` and `group`. The guide is
`documentation/guide/agent-record-guide.md`, and CI runs the self test.

**The bar holds:** the recorder adds 13.9 ms to a command, as the difference of the medians of 100
commands each (1.6 ms with `bash` alone, 15.5 ms with the recorder).

| Check | Result |
| --- | --- |
| The self test: each command gives the same output, exit code, signals, environment and open files as with `bash` alone | all pass |
| Ten faults put into copies of the program on purpose | the self test finds each one |
| Real sessions with the builds 2.1.332 and 2.1.347: permission asked and given or refused, the 12 basic commands, quotes, a child, a cancel, a subagent | equal without and with the recorder, except the words that the model chose for a subagent |
| The record of these sessions | each of the 40 shell commands has a start, a group and an end |
| A restart and a SIGKILL of the service while a command runs | the command runs on, and its end is recorded |

What step 2 found:

1. **A caller that ignores `SIGCHLD` made the command run two times**, because the wait for it failed and
   the fallback started it again. The recorder now sets the signal back, and after the start of a command
   nothing starts it again.
2. **Python compiles a program at each start, but a module only once.** The copy as a module made the
   added time 13 ms smaller.
3. **The start of a session left no line.** `SessionStart` has a field `source`, as each line has, so the
   write failed, and the program hid the failure. The first session of the trial folder showed it. Such a
   field now keeps its value under another name, and each fault of the recorder leaves a line. The status
   counts these lines.
4. **The sessions that are open take up the settings at once,** with the hooks and the prefix.
5. **The event `Interrupt` is not in the settings.** The build 2.1.332 does not know it and prints a
   warning at each start. It gave no line in any of the cancel tests, also not with 2.1.347. A cancel shows
   in the lines of the shell.
6. The account `levy` of this machine has its own settings, so its sessions are not in the record.

Two differences from `bash` alone stay:

- In a folder that is deleted, `sh` writes one warning line more to the error output.
- When the caller ignores `SIGPIPE` or `SIGXFSZ`, the command does not ignore them, because Python loses
  that fact at its start. Claude Code sets the signals back before it starts a command.

Not tested before the installation: VS Code with its window. The answer to a permission came from a test program, through the
protocol that a program outside of Claude Code uses for it.

### The results of step 3 (2026-12-16)

The hour from 12:52 to 13:52, with the agents at work: the machine used 18.8 cores on average, and 80
shell commands ran.

| Measure | Result |
| --- | --- |
| Processor time of the service | 54.2 s in the hour = **1.51 % of one core** (bar: 2 %), with the start of the service inside it; 1.19 to 1.52 % in each ten minutes after the first |
| Lines of the machine | 3,593 in 3,600 s, the longest gap 3.7 s |
| Memory of the groups against what the kernel counts for all processes | median difference **0.25 %** (bar: 5 %) |
| Memory of the machine that no group has | median 4.27 GB = 7.4 % of the used memory, 3.10 to 6.54 GB |
| Snapshots | 748 of 29 checkouts, median 19 ms, longest 2.75 s; 77 had a change |
| The files of the snapshots against their checkouts, after the last change | 24 checkouts: no file missing, no content different; 9 files of `omnet-julia` are above 10 MB and left out |
| Disk | 62.5 MB of samples in the hour, about 8 % of that after compression; 7.5 MB of snapshots after the first 380 MB |
| The time that the recorder adds to a command | 13.1 ms (median of 100, load 12); 25 to 29 ms at a load of 30 |

**The first wording of the bar of the memory did not hold:** the sum of the groups against the memory of
the machine. The memory that no group has belongs to the kernel and not to a process: the groups have all
anonymous memory and 99.7 % of the file memory. It does not follow the used memory (correlation 0.13).
Each line of the machine has the numbers of both sides, so a report can show that rest. The owner
accepted the new wording on 2026-12-16: "yes, accept the new wording and start step 4".

What step 3 found:

1. **The kernel can not tell which files change.** The limit of the account is 65,536 watches, and
   65,333 were in use. So git compares the times of the files, 10 to 30 ms for a checkout.
2. **A search of git for ignored files walks each ignored folder:** 35 s in `omnet-julia`, with 1.3
   million files. So the program looks only beside each `Project.toml`.
3. **A look at the memory of all processes takes 0.65 to 0.78 s.** So it waits until it is a small share
   of the time, and the round of the snapshots does the same.
4. **A snapshot of all checkouts of a session at each command needs three times as many** as one of the
   checkouts that the command names: 3,028 against 902 in an hour.
5. **An ignore list can name a file that the repository follows.** The comparison of real snapshots with
   their checkouts showed it. The snapshot now has these files.
6. An endless loop for a path that starts with `//` used one core for 90 s, and a new start of the
   service began a new chain, so the packing of the store removed the older snapshots of the day. The
   self test has a check for each.
7. The end of a compaction held the first 4,096 characters of the summary of the model, and a message
   held the title of the session. Now a line has only their length, and the texts of before are removed.

A change that a command makes and then uses itself, as in `sed -i ... && julia ...`, shows only in the
snapshot at the end of that command.

### The results of step 4 (2026-12-16)

**The bar holds.** The self test of `bounded-run` passes with 6 new checks, and the one of `agent-record`
with 2 new checks. The tests of the supervisor pass with 85 checks. The whole suite of the kernel has 90
parts, 0 fail and 0 error. The 517 tests of `ClaudeCodeACP.jl` pass. Of 11 faults put in on purpose in
the two tools, the self tests find 10. The other one writes a `wait` line at each look, not only at the
first, and a check of it would take a minute.

| Source | Lines | Where |
| --- | --- | --- |
| `job` | `ask`, `wait`, `refuse`, `start`, `grow`, `shrink`, `end` with the whole result | `tool/bounded-run`, through the installed recorder |
| `test` | the ask of a client; start and end of the request, of a worker, of the apply of an edit, of a load, of a list and of a part with its record | `test/kernel/runner/ActivityRecord.jl`, with Base only |
| `shell` | the commands of the assistant of the editor | `ClaudeCodeACP.jl`, branch `shell-prefix` |

A trial in the worktree: the second request to an open session took 10.8 s. The apply of an edit took
1.4 s in each of two workers, one after the other, and the parts took the rest. No command shows this.

What step 4 found, and the decisions in it:

1. **A process in the sandbox of `julia-worktree` sees only the neutral path of its worktree.** So
   `julia-worktree` names the mounted checkouts in `JULIA_WORKTREE_FOLDERS`, and a line of a test
   request has them. The snapshots take a checkout at the start of a job and of a test request too. In
   the trial the snapshot came 0.2 to 0.9 s after the start.
2. **An ask names the control group of its caller,** whose last word is the `id` of the shell command.
   So a job and a test request join their command and their session with no new variable.
3. **`AGENT_RECORD_ROOT` and `AGENT_RECORD_HOME`** give the tests a record of their own.
4. **The first line of a Julia process takes 15 ms,** because its code compiles, and each next one 0.1 ms.
5. **The editor gives its commands no prefix by itself.** The prefix is a setting of Claude Code, and the
   agent of the editor replaces the Bash tool of Claude Code. So `ClaudeCodeACP.jl` reads the setting, from
   the settings of the person only, because a person did not write each project that they open. It also
   gives a command `CLAUDE_CODE_SESSION_ID`, as Claude Code does. So `julia-worktree` also links the
   sessions of the editor to their worktrees. The binary of the editor must be built again to use it.
6. With the prefix, a command of the assistant runs in a control group of the recorder and not in the one
   of the editor. So the memory cap of a job that runs the editor does not count these commands.
7. A step that fails leaves its end with the answer of the worker. A start with no end means that the
   process ended.

### The results of step 5

**The command `check`** (2026-12-16). It reads the files of one day and answers the three questions of the
bar. The service runs it for each day that is over, and keeps the answer in `check.jsonl`. Its self test
uses a small record with known numbers. Of 23 faults put in on purpose, the self test finds each one.
The service used 1.39 % of one core in 10 minutes with the new program.

What its numbers mean:

- **Explained** is the processor time of the groups of commands, jobs and the recorder, and of each
  process that has lines. The rest is the time that the groups counted and no line has.
- **A request** is a run of tests, or a command or a job that started Julia. A request to a session does
  not count two times.

The first look, at 2.8 hours of 2026-12-16, with the program of before. It is no day of the baseline:

| Question | Result | Cause |
| --- | --- | --- |
| Processor time that the lines explain | 73.7 % of 153,985 s | 42,261 s in the group of the desktop session: simulations that the assistant of the editor of the owner started |
| Requests with sure sources | 20.9 % of 43 | 17 too large and 12 with no snapshot, nearly all from one scratch folder with 75,000 unpacked files; 5 changed at the start |
| Disk | 669 MB | 468 MB of it are the first snapshots of all checkouts |

What step 5 changed, and the decisions in it:

1. **A scratch folder can hold a whole unpacked Julia.** Its snapshot was then too large, so each request
   that named the folder was not sure. Now the snapshot leaves out such a folder and keeps the scripts.
2. **A change just before a request made it not sure,** also when nothing changed after the start. The times
   of the changes tell the order. A file has only the time of its last change. So a file that changed
   before the start and again after it, in the time between two snapshots, counts as a change after it.
3. **A request can start while the files of its scratch folder change,** some before and some after the
   start. It is not sure, but a line has the time of each of the first 50 changed files, so a replay can
   put the files together from the two snapshots.
4. **The file of a day can now be read alone.** Before, a process that started on the day before had no
   line with its command, and a counter had no first value.
5. **The editor of the owner runs a binary from before step 4.** The commands of its assistant stay in the
   group of the desktop until the owner builds the editor again and restarts it. Until then the first
   bar can not hold on a day with much work in the editor.
6. **A worktree from before the land has the old runner of the tests.** Its runs have the lines of their
   command or job, and no `test` lines, until the worktree takes the new `main`.
7. **The processes of a container are outside the group of their job:** 199 s of that day.

Steps 1 to 4 must come first, because each day without a record is lost for the comparison.

## 6. The decisions

The owner, 2026-12-15: the record covers everything that the agents do; the log holds raw data, and
the statistics come from it; a replay of the important parts is wanted.

Proposed by the assistant:

- **P1.** The program is in `tool/` of this repository, beside `bounded-run`, and it records the work in
  all repositories of the machine.
- **P2.** Claude Code gets the hooks and the prefix in `~/.claude/settings.json`. The exact lines are
  shown to the owner before they are written, because they affect each session.
- **P3.** The output of a command is in the record up to 64 kB, so that a replay can compare results.
- **P4.** The limits: 90 days, 50 GB free, files up to 10 MB in a snapshot.
- **P5.** The alternatives A to D of section 4.5, and the rule of section 4.8.
- **P6.** An official Julia 1.14 is installed for A and B. Only 1.12 and our own build are installed now.
- **P7.** (after step 1) The recorder runs from an installed copy, behind a script with a fallback
  (section 4.9).
- **P8.** (in step 2) The messages of the person and of the model leave only their length. The measures
  of section 4.7 need their times, and the transcripts of Claude Code hold the texts.

## 7. When the plan stops

- A source changes what a command does, and step 1 finds no way around it.
- The recorder makes the agents slower than the bar of step 2 allows.
- The replay of C does not give the numbers of the recorded period (step 7).

In each case the record of the steps before stays in use, and a report says what is missing.

## 8. What is not in this plan

- A change of the way in which the agents work today.
- A change of `tool/development-cycle`, which can read the new record later.
- The measures of the products of a build.
- A record of other machines or of CI.

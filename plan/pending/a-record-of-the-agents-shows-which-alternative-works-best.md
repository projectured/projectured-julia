# A record of the agents shows which alternative works best

> **Status (2026-12-15): approved by the owner ("yes, commit the plan and start with step 1"). Step 1
> is in work.** The owner asked for the plan on 2026-12-15: "yes, write the plan for the recorder".
> Section 6 separates the answers of the owner from the proposals of the assistant, which are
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
| **shell** | each shell command, through the prefix | a control group for the command: its processor time, peak memory and exit code, with all its children |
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
  numbers changed. Each new process gets a line with its command and its parent. Every 30 s, each
  process of the user gets a line with its shared and its own memory.
- **`context.jsonl`**: the machine, the kernel, the version of each Julia, the commits of the tools,
  and the alternative of each checkout: one line at each start and at each change.

An example of one test request. The numbers are invented:

```json
{"event":"start","source":"hook","id":"toolu_41","session":"16c7","agent":null,"tool":"Bash","time":1000.00,"input":{"command":"... run-tests.jl --send ..."}}
{"event":"start","source":"shell","id":"s-881","session":"16c7","time":1000.02,"group":"agent-s-881.scope","command":"..."}
{"event":"start","source":"test","id":"r-12","request":"1000-77","package":"ProjecturedKernelTest","suite":"test_kernel","only":"cell","time":1000.10}
{"event":"end","source":"test","id":"r-12.revise","time":1003.40}
{"event":"end","source":"test","id":"r-12","time":1009.80,"parts":4,"fail":0,"compile_seconds":5.1}
{"event":"end","source":"shell","id":"s-881","time":1009.95,"exit_code":0,"cpu_seconds":0.4,"memory_peak":71000000}
{"event":"end","source":"hook","id":"toolu_41","time":1009.97,"duration_ms":9950}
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

A replay needs the exact sources of each request. The sampler makes a snapshot of each active
checkout after each event of a tool that can write, and at the start of each shell command. A
checkout is active when a command named it or a file of it changed in the last hour. The scratch
folder of a session is a checkout too, because probes are there.

- The snapshot uses an index and a store of its own, so it changes nothing in the repository.
- It also takes the `Manifest.toml` and `LocalPreferences.toml` files that git ignores, because they
  decide what Julia loads. It leaves out each file above 10 MB, and names it.
- The sources of a request are **sure** when the snapshot before its start and the snapshot after
  its start have the same tree. The report counts the requests that are not sure.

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

## 5. The steps

Each step has a bar. Each step is a commit in a worktree.

1. [ ] **Probe the hook and the prefix.** One session with its own settings runs each kind of command
   with and without the recorder: foreground, background, `cd`, a time limit, a cancel, a denied
   permission, a subagent, and the Bash tool of the editor. *Bar:* each command behaves in the same
   way, and each one leaves a start and an end. *If the prefix changes a permission or a result:* the
   recorder uses no prefix, and the sampler finds the processes of a command by the variable
   `CLAUDE_CODE_SESSION_ID` in their environment.
2. [ ] **The program, the hooks and the shell commands,** with a `selftest`. *Bar:* at most 30 ms more
   for a command, in the median of 100.
3. [ ] **The sampler and the snapshots,** as a service of the user. *Bar:* at most 2 % of one core over
   an hour, and the sum of the groups agrees with the memory of the machine within 5 %.
4. [ ] **The lines of `bounded-run` and of the test supervisor,** and the prefix for the terminals of the
   editor. *Bar:* the self test of `bounded-run` and the tests of the supervisor pass.
5. [ ] **The baseline: 7 days of normal use** with the way of today. `agent-record check` runs each day.
   *Bar:* the lines explain 95 % of the processor time of the user, 95 % of the requests have sure
   sources, and a day needs at most 2 GB.
6. [ ] **The report,** computed from the files only: the measures of section 4.7 for each alternative,
   in groups by the kind of edit. *Bar:* for 20 requests chosen at random, the report agrees with a
   count by hand.
7. [ ] **The replay, with the adapters A, B and C.** *Bar:* the replay of C gives the median latency and
   the processor time of the recorded period within 20 %. If it does not, the replay does not stand
   for the real use, and the plan stops here with a report.
8. [ ] **The comparison of A, B and C** on the three periods, with the report.
9. [ ] **The adapter D and its comparison.** It starts when the tree runs the suites of the kernel and
   the platform. A request that the tree can not run goes to B, and the report counts these.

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

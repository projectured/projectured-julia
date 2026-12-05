# An agent event wakes the window

Status (2026-12-05): implemented on the branch `an-agent-event-wakes-the-window`, not landed.
The owner approved the landing and the bounded hold of §4 on 2026-12-05; the land run is open.

## 1. The fault

The maintainer, 2026-12-04, in the omnet IDE binary with Claude Code over ACP: "If I don't
generate events in the omnet IDE by mouse move or keyboard type-ins then the assistant
conversation is not growing, nothing happens; as soon as I start typing, new stuff starts to
come."

## 2. The cause

An event of a prompt goes into the queue of its session and wakes the editor
(`_post_agent_event!`, `source/platform/assistant/AgentEventFeed.jl`). An event between two
prompts takes another path: the ACP connection puts it into the same queue with
`put_agent_event!` from the frame of the session (`source/adapter/acp/AcpConnection.jl`,
`_register_session!` and `_find_session_turn!`), and nothing wakes the editor. The window then
applies it only when `compute_wake_deadline(::AgentEventFeed, …)` asks for a frame: four times a
second while a subagent or a background task of the agent runs, or for 5 s after a prompt ends.
Else the wait has no timeout, and on SDL the wait ends only at an input event.

Claude Code starts a turn by itself between two prompts: after a background task or a
background agent ends, at a message from another device, at a scheduled wake. When that turn
starts after the 5 s and after the work that the feed saw running ended, each of its events
waits in the queue until the next input. Each input event runs a frame, which drains the queue,
so the turn appears while the person types.

The wake of the editor, the backend kick, and the SDL wait work as designed: a probe of the SDL
backend is not needed for the fault, and the probe backend of the test shows it.

## 3. The repair

- [x] `AgentEventQueue` holds the wake of its reader (kernel `agent/AgentConnectionEvent.jl`).
  `put_agent_event!` calls it after each event, outside the lock.
  `attach_agent_event_wake!(queue, wake)` gives it, runs it at once when events wait, and
  `nothing` takes it back.
- [x] `AgentEventFeed` keeps the wake of its editor (`attach_wake_callback!`), gives it to each
  queue that joins the feed, and takes it back when the queue leaves the feed and in the stop
  step of the wrapper `agent_event` at the end of the loop.
- [x] Tests: the kernel test of the queue and its wake (`AgentScriptedTest.jl`), and a live loop
  on a backend whose wait blocks until a wake (`AgentWorkTest.jl`, "a turn that the agent starts
  by itself wakes a window that sleeps"). The second fails before the repair.
- [x] The package documents: `agent.md`, `acp.md`, `assistant.md`.
- [ ] The land run of all the parts, and the fast parts of omnet-julia against the branch.

## 3.1 What was measured (2026-12-04)

- Before the repair, `test_agent_work`: 165 pass, 1 fail, the new check: the turn does not show
  in 5 s. The checks before it pass: the loop waits with no timeout and stays asleep.
- A probe on the real `SdlBackend` under `SDL_VIDEODRIVER=dummy`, with `--threads=auto,2` and the
  loop on an interactive thread, as in the omnet IDE: before the repair, an idle window runs 0
  frames in 2 s, and the turn that the agent starts by itself does not show in 10 s. After it, 0
  frames in 2 s still, and the turn shows after 0.039 s.
- After the repair, 32 parts of `test_kernel`, `test_platform`, `test_acp` and `test_all`
  (the queue, the wait, the feeds, the layering, the docstrings, the agent work, the external
  agent turn, the assistant wake, the frame guards of the feeds, the ACP connection and
  transport, the assistant stream and the assistant MVP): 2604 pass, 0 fail, 0 error, 30
  broken, all markers that were there before.
- The omnet IDE binary needs a new build to get the repair. The repair adds a field to two
  structs and a name to the exports of `AgentModule`, which a rebuild of the reactive store may
  refuse; a founding takes about 40 minutes and a cap of about 28 GB
  (omnet-julia, `documentation/guide/reactive-build-guide.md`).

## 4. The question for the owner

PAR-NO-EDITOR-IN-DOCUMENT says that no document stores the editor, "not even in a closure". The
assistant document holds its session, the session holds the queue, and the queue now holds the
wake of the editor, a closure over it, while the feed of that editor holds the queue. It is the
same kind of bounded hold as the `on_event` of a prompt, which the connection keeps for the
call. The rule needs the word of the owner: accept the bounded hold of the wake (and add it to
the rule), or choose the other repair, which keeps the queue free of functions: the feed asks
for a frame at a fixed rate, such as once a second, while the session of an agent is open. That
one costs a frame each second in an idle window and up to a second before the first event of a
turn shows.

**The decision of the owner (2026-12-05).** The recommendation was the bounded hold of the wake,
not a frame each second. The owner answered: "I approve with all recommended answers and land the
projectured fix too." So:

- [x] The bounded hold of the wake is accepted: the queue holds the wake of the editor only while
  the feed of that editor holds the queue.
- [x] PAR-NO-EDITOR-IN-DOCUMENT (`documentation/rule/architecture-invariants.md`, the row of the
  index and the section) allows a bounded hold, stated by its shape: a callback over the editor
  that an object of a session holds only while a part of the editor holds that object, given when
  the part takes the object and taken back when it lets the object go and when the window ends.
  The rule names two holds of this shape: the wake of an `AgentEventQueue`, and the `on_event` of
  a prompt, which the rule did not name before.
- [ ] The repair lands (§3, the last step).

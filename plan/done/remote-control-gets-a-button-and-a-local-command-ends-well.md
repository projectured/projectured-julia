# Remote Control gets a button, and a local command of claude ends well

The owner, 2026-11-28: "assistant remote control didn't work for me in the omnet IDE. I tried to
run /remote-control as a user message. After that I only got an exception. I would also like to
have a button with which I can enable/disable Claude remote control over ACP."

## 1. The problem

Three faults stop Remote Control in the IDE. Two are in ClaudeCodeACP.jl, one is in the editor.

| Id | Fault | Where |
| --- | --- | --- |
| P1 | `claude -p` answers a local command, such as `/remote-control`, with one `assistant` event of the model `<synthetic>` and no stream events. The translation takes text only from stream events in a session, so the chat shows nothing. | ClaudeCodeACP.jl `src/translation.jl` |
| P2 | The agent keeps the `uuid` of that answer as the last answer of the session. The file of the conversation holds this `uuid` as a `system` record of the subtype `local_command`, not as an `assistant` record. So the check before the next prompt finds another last answer in the file, and refuses the prompt: "Claude Code added turns to this conversation." The editor then empties the conversation and loads it again. This is the exception that the owner saw. | ClaudeCodeACP.jl `src/agent.jl` `_check_conversation!` |
| P3 | ClaudeCodeACP offers the option Remote Control (Off, On) with no category. The bar of the Assistant pane shows only the options of the categories model, effort and mode, so the option never shows. The decision of 2026-11-19 (plan `the-editor-for-the-assistant-of-the-catch-up.md`, W8) put it in the bar as a fourth option. | projectured-julia `source/platform/assistant/AssistantToWidget.jl` |

Facts found on 2026-11-28 with `claude` 2.1.309:

- The record of the IDE session `1ad2543f` (omnet-julia) holds `/remote-control` at
  2026-11-27 22:24:41, the answer "/remote-control isn't available in this environment.", and no
  prompt after it.
- `claude -p --input-format stream-json --replay-user-messages` gives for `/remote-control`:
  `command_lifecycle` queued and started, one `assistant` event with the model `<synthetic>` and
  the text, a `result` of the subtype `success` with the same text, `command_lifecycle` completed.
  No echo of the user message, and no stream event.
- The `uuid` of that `assistant` event is the `uuid` of the second `system`/`local_command`
  record in the file. The file has no `assistant` record for it.
- `/remote-control` is not in the `slash_commands` of `system/init`, so the menu Commands does not
  list it.
- In the IDE session, `/remote-control` came while a turn ran. `claude` stopped that turn, and
  wrote the synthetic answer "No response requested." for it. With D1, that line shows in the chat.
- The synthetic answer of an error, such as "API Error: 529 Overloaded.", has the field `error`.

## 2. The design

- D1 (P1). In a session, an `assistant` event whose message did not stream gives its text and its
  thinking as chunks, as in a subagent. A message streamed when its `id` is the `id` of the last
  `message_start`. An event with an `error` gives no text: the `result` of the turn carries it as
  the error of the turn.
- D2 (P2). The check before a prompt finds an answer of another program only after the record
  that the session knows as its last answer. It reads the file from the end: the record that the
  session knows ends the search, and an `assistant` record before it is a new answer. A session
  that knows no answer yet takes the last answer of the file as known, as now.
- D3 (P3). The owner, 2026-11-28: "a remote control off button should use an icon, there are too
  many things there". So Remote Control is an icon button with no word, in the row under the
  composer, beside the button of the work page. The bar of the menus does not change.
  - ClaudeCodeACP gives the option the category `_remote_control`. ACP leaves a category that
    starts with `_` free for custom use, and says that a client can give an option its icon and
    its place by the category. So the editor knows the option by its category, not by the id
    of one agent.
  - The icon shows the state: `broadcast_off` (Lucide `radio-off`) when Remote Control is off,
    `broadcast` (Lucide `radio`) when it is on. `WidgetButton` has no look for a state that
    stays, so the icon carries it. The tooltip says the state and what a click does.
  - A click sets the other value of the option with `SetAgentOptionOperation`.
  - The button shows only while the agent offers an option of this category.

Not in this plan: a prompt `/remote-control` that turns the option on; the release of
ClaudeCodeACP 0.1.13 and its registry entry; the live check with a real Remote Control session.

## 3. Steps

- [x] 1. ClaudeCodeACP.jl: D1, with a test in `test/translation.jl`. Done: `ed95adf`.
- [x] 2. ClaudeCodeACP.jl: D2, with a test in `test/agent.jl`: a local command answer, then a
  prompt that passes. The category `_remote_control` of the option, and the README. Done:
  `553d2f7`. The suite passes 506 of 506 (main 492). With the old `_check_conversation!`, the
  new test fails with "Claude Code added turns to this conversation", the error of the IDE.
  `find_last_answer_record` takes the keyword `after`, so no new reader is needed. The test of
  ClaudeCodeACP.jl runs with its own manifest, installed into a private depot: `julia-worktree`
  maps only worktrees of projectured-julia and omnet-julia, and so loads ClaudeCodeACP.jl from
  its main clone.
- [x] 3. projectured-julia: D3, with the two icons, a test in
  `test/platform/conversation/ExternalAgentTurnTest.jl`, and the paragraph of the row in
  `documentation/package/platform/assistant/assistant.md`. Done. `test_external_agent_turn`
  passes 404 of 404, and `test_widget_icon` 611 of 611. A picture of the row at density 1 and 2
  shows the button beside the button of the work page, with the crossed waves while off and the
  waves while on. `test_external_agent_turn` skips itself in a process that loaded
  ProjecturedMCP, so the test session of the umbrella does not run it: it ran in a process of
  `environment/all` that loads only ProjecturedPlatformTest. The ignored manifest of
  `package/ProjecturedPlatformTest` in the main checkout is from Julia 1.13.0-rc4 and does not
  load.
- [x] 4. The tests before a land: the whole suite of ClaudeCodeACP.jl, the run of all the parts of
  projectured-julia, and the fast parts of omnet-julia. The IDE gets the fixes with its next build.
  - ClaudeCodeACP.jl: 506 of 506 (step 2).
  - projectured-julia at `2ee9fc1b6`: 785 parts, all `done`; 3522165 pass, 0 error, 3822 broken,
    and 1 fail in `test_editor_memory_cycle`. Its list of known growths names three holders of
    files and folders, and in this run two of them did not grow in each half, so the list named
    a growth that did not come. A second run of the part on the branch passed: 1 pass, 3 broken.
    The check fails only at some times, and the branch changes no file or folder of the editor,
    so the fault is not of the branch. It needs a decision of the owner: the rules give such a
    check no `@test_broken`.
  - omnet-julia `main` at `4ba5785e6`, its fast parts against the branch: 265 parts, 42878 pass,
    0 error, 264 broken; `test_simulator` failed one check of a time (`large < small * 64`) and
    passed in a second run, 6967 of 6967; `test_parallel_sim_dashboard_panel` stopped at its 600 s
    bound, because the run had `--threads 2` and the part starts an engine with two workers of
    its own. With `--threads 4`, as the land command of omnet-julia says, it passes: 10 pass, 5
    broken, 4.6 s. The first try of this run stopped when the precompile of
    `OmnetPresentationExample` passed the cap of 9 GB; the second had 16 GB.

Landed on 2026-11-28 with the word of the owner, not pushed: ClaudeCodeACP.jl `main` at `553d2f7`
by a fast-forward, and projectured-julia `main` by a fast-forward after a rebase over three
commits of plans. ClaudeCodeACP.jl has no new release; the IDE loads it from its main clone.

The work: the branch `local-command` of ClaudeCodeACP.jl (worktree
`ClaudeCodeACP.jl-local-command`) and the branch `remote-control-button` of projectured-julia
(worktree `projectured-julia-remote-control-button`).

"""
    AgentModule

The agent layer, in its three directions. The **outbound** half is the only thing
in the kernel that is actually an *agent*: the glue between a language model, a set
of tools, and something to act on. The **inbound** half is the contract through
which an agent outside the process drives this editor. The **external** direction
is the contract through which this editor drives an agent that runs its own loop
in another process.

Eight fragments share this namespace:

- [`Agent.jl`](Agent.jl) — the `Agent` itself, and the `AgentToolResult` event it
  reports a completed tool call with.
- [`AgentLoop.jl`](AgentLoop.jl) — `run_turn!`, the loop.
- [`AgentInterface.jl`](AgentInterface.jl) — the agent-server contract:
  `make_agent_server`, `start_agent_server!`, `stop_agent_server!`,
  `get_agent_server_access` and `run_on_editor_task!`, each a body-less generic.
- [`AgentDefaults.jl`](AgentDefaults.jl) — the fallback behaviours for that
  contract, answered when no concrete server package is loaded.
- [`EditorCallTimeoutException.jl`](EditorCallTimeoutException.jl) — the end of
  the wait of a call that `run_on_editor_task!` posted and the editor did not
  start in time, and how long that wait is by default.
- [`AgentConnectionInterface.jl`](AgentConnectionInterface.jl) — the
  external-agent contract: `make_agent_connection`, `start_agent_connection!`,
  `open_agent_session!`, `fork_agent_session!`, `list_agent_sessions`,
  `load_agent_session!`, `set_agent_option!`,
  `send_agent_prompt!`, `cancel_agent_prompt!`, `cancel_agent_subagent!`,
  `stop_agent_background_task!`, `close_agent_session!`,
  `stop_agent_connection!`, `sign_in_agent!`, `has_agent_sign_out`,
  `sign_out_agent!`, `has_agent_steering` and `steer_agent_prompt!`, each a
  body-less generic.
- [`AgentConnectionDefaults.jl`](AgentConnectionDefaults.jl) — the fallback
  behaviours for that contract.
- [`AgentConnectionEvent.jl`](AgentConnectionEvent.jl) — the events an external
  agent reports: `AgentToolCallUpdate`, `AgentPlanUpdate`,
  `AgentPermissionRequest`, `AgentTerminalRequest`, `AgentQuestionRequest` with its
  `AgentQuestionField`s, `AgentOptionsUpdate`, `AgentUsageUpdate`,
  `AgentSessionInfoUpdate`, `AgentCommandsUpdate`, and the work of the agent:
  `AgentSubagentUpdate`, `AgentBackgroundTaskUpdate`, `AgentNoticeUpdate` and
  `AgentCompactionUpdate`; the sign-in that an agent asks for:
  `AgentSignInException` with its `AgentSignInMethod`s; the sessions that an
  agent keeps, `AgentSessionInfo`, and the refusal of a prompt in a session
  that another program writes, `AgentSessionConflictException`; and the
  `AgentEventQueue` that holds the events of a session between two prompts and
  wakes the reader that takes them.

**What the loop owns, and what it does not.** It owns the *control flow* of an agent
turn: stream a round, collect the tool calls the model made, dispatch them through
the `ToolSet`, go again while the model asks for a tool, and stop at the round cap.
It owns nothing about *conversations* — how a transcript is stored, how a
message is built from it, how an answer is rendered are all the caller's, because
they are the caller's domain and not an agent's. The seam is two functions:
`messages`, which the loop calls to get the prompt, and `on_event`, which the loop
calls with everything that happens.

The agent-server contract of `AgentInterface.jl` is the mirror image: the
inbound direction, where an agent outside the process drives *this* editor.
A concrete server (e.g. `:mcp`) lives in its own optional package and answers
`make_agent_server(::Val{kind}, editor; kwargs...)`. Both halves use the editor's
`ToolSet`: an agent server publishes it, and an agent loop calls it. Both call it
from a task that is not the editor's, so both make their calls through
`run_on_editor_task!`.

The external contract has no tool set of its own: the agent runs its own tools,
and it reaches the tools of the editor through an agent server that the caller
names in `open_agent_session!`.
"""
module AgentModule

using ..FaultModule
using ..LlmModule
using ..ToolModule

export Agent, run_turn!, AgentEvent, AgentToolResult
export make_agent_server, start_agent_server!, stop_agent_server!, stop_agent_server_work!,
       run_on_editor_task!, is_editor_loop_running,
       EditorCallTimeoutException, EDITOR_CALL_TIMEOUT_SECONDS
export get_agent_server_names, get_agent_server_access
export make_agent_connection, start_agent_connection!, open_agent_session!, fork_agent_session!,
       list_agent_sessions, load_agent_session!, set_agent_option!, send_agent_prompt!, cancel_agent_prompt!, cancel_agent_subagent!,
       stop_agent_background_task!, close_agent_session!,
       stop_agent_connection!, get_agent_connection_names, sign_in_agent!, has_agent_sign_out,
       sign_out_agent!, has_agent_steering, steer_agent_prompt!
export AgentToolCallUpdate, AgentPlanEntry, AgentPlanUpdate,
       AgentPermissionOption, AgentPermissionRequest, AgentTerminalRequest, AGENT_TERMINAL_METHODS,
       AgentQuestionField, AgentQuestionRequest,
       AgentOptionValue, AgentOption, AgentOptionsUpdate, AgentUsageUpdate,
       AgentSessionInfoUpdate, AgentCommand, AgentCommandsUpdate,
       AgentSubagentUpdate, AgentBackgroundTaskUpdate, AgentNoticeUpdate, AgentCompactionUpdate,
       AgentSignInMethod, AgentSignInException, AgentSessionInfo, AgentSessionConflictException,
       AgentEventQueue, put_agent_event!, take_agent_events!, attach_agent_event_wake!

include("AgentInterface.jl")
include("AgentDefaults.jl")
include("EditorCallTimeoutException.jl")
include("Agent.jl")
include("AgentLoop.jl")
include("AgentConnectionInterface.jl")
include("AgentConnectionDefaults.jl")
include("AgentConnectionEvent.jl")

end # module

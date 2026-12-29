"""
The chat with an agent in the application window without a screen. The agent is a program in a process of its own, `small-agent.jl`, which has no model. The
case writes a message, reads the answer that streams, gives a permission, stops a turn, and closes the window. The converter takes it to show that the
converted application does the same as the one in Julia.
"""
module ChatWindow

using ProjecturedKernel.EditorModule: run_editor!
using ProjecturedKernel.EventModule: Event, WindowInput
using ProjecturedPlatform.ApplicationModule: ApplicationModule, DrawnPart, DrawnText, WorkloadClick, WorkloadKey, WorkloadStep, WorkloadTyping, WorkloadWait, _make_application_editor, _make_tool_target, make_application_settings, run_workload_steps!
using ProjecturedPlatform.ConversationModule: ConversationDraft
using ProjecturedPlatform.DisplayModule: WorkloadBackend
using ProjecturedPlatform.StyleModule: Appearance, FontFileMeasure
using ProjecturedPlatform.WidgetModule: WidgetButton

"The most seconds that the window waits for a text of the agent. The start of the agent takes the longest."
const ANSWER_TIME_LIMIT = 30

"A step that gives no input. It waits until the agent has the message `method`, which its file `log` says."
struct AgentMessageWait <: WorkloadStep
    log::String
    method::String
end

function ApplicationModule.find_workload_inputs(editor, step::AgentMessageWait)
    step.method in readlines(step.log) || return nothing
    return WindowInput[]
end

"The steps that write `text` into the draft of the chat and send it."
get_message_steps(text::String) = WorkloadStep[WorkloadClick(DrawnPart(input -> input isa ConversationDraft)), WorkloadTyping(text), WorkloadKey(:return)]

"The steps of the case: a message with an answer, one with a question for a permission, and one whose answer has no end until the button of the chat stops it."
get_chat_steps(log::String) = WorkloadStep[
    WorkloadClick(_make_tool_target("Assistant")), get_message_steps("hello")..., WorkloadWait(DrawnText(r"has three parts")),
    get_message_steps("ask")..., WorkloadWait(DrawnText("Allow it")), WorkloadClick(DrawnText("Allow it")), WorkloadWait(DrawnText(r"The person chose allow")),
    get_message_steps("wait")..., WorkloadWait(DrawnText(r"part 5")), WorkloadClick(DrawnPart(input -> input isa WidgetButton && input.tooltip == "Stop the turn.")), AgentMessageWait(log, "session/cancel")]

"""
The messages that the agent of the chat got, each one on a line. `agent` is the command of the small agent without its last argument. The last line is `end` when the
close of the window ended the agent. A step whose target the window does not draw, and each fault of the editor, throws an error.
"""
function run_chat_case(agent::String)
    root = mktempdir()
    log = joinpath(root, "agent.txt")
    settings = make_application_settings(nothing; assistant = :acp, mcp = false, agent_command = string(agent, " ", log))
    editor = run_editor!(; wait = false) do
        _make_application_editor(String[], settings; backend = WorkloadBackend(; events = Event[]), root = root,
            width = 1280, height = 800, measure = FontFileMeasure(), appearance = Appearance(), llm = nothing)
    end
    run_workload_steps!(editor, get_chat_steps(log); timeout = ANSWER_TIME_LIMIT)
    timedwait(() -> last(readlines(log)) == "end", Float64(ANSWER_TIME_LIMIT))
    return readlines(log)
end

end # module

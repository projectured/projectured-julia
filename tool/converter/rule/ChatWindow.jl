"""
The chat with an agent in the application window without a screen. The agent is a program in a process of its own, `small-agent.jl`, which has no model. The
case writes a message, reads the answer that streams, gives a permission, stops a turn, and closes the window. The converter takes it to show that the
converted application does the same as the one in Julia.
"""
module ChatWindow

using ProjecturedKernel.EditorModule: run_editor!
using ProjecturedKernel.EventModule: Event, WindowInput
using ProjecturedKernel.PerformanceModule: get_frame_count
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
    run_workload_steps!(open_chat_window(agent, root, log), get_chat_steps(log); timeout = ANSWER_TIME_LIMIT)
    timedwait(() -> last(readlines(log)) == "end", Float64(ANSWER_TIME_LIMIT))
    return readlines(log)
end

"The editor of the window in the folder `root`, with the agent `agent` that writes into the file `log`."
function open_chat_window(agent::String, root::String, log::String)
    settings = make_application_settings(nothing; assistant = :acp, mcp = false, agent_command = string(agent, " ", log))
    return run_editor!(; wait = false) do
        _make_application_editor(String[], settings; backend = WorkloadBackend(; events = Event[]), root = root,
            width = 1280, height = 800, measure = FontFileMeasure(), appearance = Appearance(), llm = nothing, system = "")
    end
end

"The letters that a measure types before it reads a time, so that Julia has the machine code of the frames."
const FIRST_KEY_COUNT = 50

"The letters whose times a measure reads."
const MEASURED_KEY_COUNT = 100

"A step that gives no input. It adds the count of the frames that the window drew to `counts`."
struct FrameCountStep <: WorkloadStep
    counts::Vector{Int}
end

function ApplicationModule.find_workload_inputs(editor, step::FrameCountStep)
    push!(step.counts, get_frame_count(editor.frame_measurements))
    return WindowInput[]
end

"""
The time of a key press in the draft of the chat while an answer streams, as one line of text. The agent sends a part of the answer after each 50 ms. The time of
one key is that of the slowest frame between this key and the next one, in milliseconds. No test compares this line, because it is another one in each run.
"""
function measure_chat_keys(agent::String)
    root = mktempdir()
    log = joinpath(root, "agent.txt")
    counts = Int[]
    steps = WorkloadStep[WorkloadClick(_make_tool_target("Assistant")), get_message_steps("wait")..., WorkloadWait(DrawnText(r"part 5")),
        WorkloadClick(DrawnPart(input -> input isa ConversationDraft))]
    for _ in 1:FIRST_KEY_COUNT+MEASURED_KEY_COUNT
        push!(steps, WorkloadTyping("a"), FrameCountStep(counts))
    end
    editor = open_chat_window(agent, root, log)
    run_workload_steps!(editor, steps; timeout = ANSWER_TIME_LIMIT)
    store = editor.frame_measurements
    column = store.columns[:frame_time]
    times = Float64[]
    for key in FIRST_KEY_COUNT+1:length(counts)
        counts[key] > counts[key-1] && push!(times, maximum(column[mod1(frame, store.capacity)] for frame in counts[key-1]+1:counts[key]) * 1000)
    end
    sort!(times)
    return [string("keys ", length(times), ", frames ", last(counts) - counts[FIRST_KEY_COUNT], ", median ", round(times[cld(length(times), 2)]; digits = 2), " ms, slowest ",
        round(last(times); digits = 2), " ms")]
end

end # module

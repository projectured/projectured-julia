# Fragment of `AssistantModule`.
#
# Operations, streaming orchestration, and message building for the
# in-editor AI chat surface. Glue between `AssistantModule.Assistant`, the
# editor's `ToolSet`, and the `LlmModule` provider seam.
#
# Submit flows:
# - `SubmitProseOperation(assistant)`  — append a user message from `assistant.input`,
#   clear the input, launch a streaming Claude turn as background work.
# - `SubmitJuliaOperation(assistant)`  — parse `assistant.input` as Julia, run it via
#   the editor's `execute_julia_code` tool, append the input/result message pair,
#   clear the input. No Claude call now; the next prose turn synthesizes the eval
#   into the conversation history.
#
# The tools come from `editor.tools` — the `ToolSet` that editor owns. Nothing here
# holds a registry of its own, so two editors in one process never share tools or
# evaluate code into each other's namespace.
#
# Internal helpers:
# - `build_messages(conversation)`  — walk the conversation history and produce
#   the `LlmMessage`s the provider seam takes.
# - `parse_markdown_blocks(text)`   — split a finished assistant text block into
#   parts: top-level fenced code blocks become live domain documents, prose runs
#   become real `MarkdownRoot` documents. Streaming-safe: invoked once per text
#   block, when it closes.
# The assistant names no source domain. What it needs of one — parse this
# fenced block, render this document back to its own text — is the natural-format
# seam, which every domain registers itself with. A domain that is not loaded
# has no method there, and the fenced-text fallback below answers instead.
# Bare, to extend the composer's two generics by qualification below. That is
# `PAR-QUALIFIED-EXTENSION`.
using ..ConversationModule

# ═══════════════════════════════════════════════════════════════════════
# Operations
# ═══════════════════════════════════════════════════════════════════════

"""
    SubmitProseOperation(assistant)

Snapshot `assistant.input` into a user message, clear the input,
flip `status` to `:streaming`, and launch an async Claude turn. While a turn
streams it does nothing, and the input keeps its text.
"""
struct SubmitProseOperation <: Operation
    assistant::Assistant
end

"""
    SubmitJuliaOperation(assistant)

Snapshot `assistant.input`, parse it as Julia, evaluate via the shared
`execute_julia_code` tool, and append the input/result message pair.
Synchronous (no network).
"""
struct SubmitJuliaOperation <: Operation
    assistant::Assistant
end

"""
    ClearInputOperation(assistant)

Empty `assistant.input`.
"""
struct ClearInputOperation <: Operation
    assistant::Assistant
end

"""
    CancelAssistantTurnOperation(assistant)

Stop the turn of `assistant` that runs. A turn of a model ends at its next event
or round, and keeps what it streamed. An external agent stops its turn, answers
each question that waits as cancelled, and a turn that is still starting its
session sends no prompt. It does nothing when no turn runs.
"""
struct CancelAssistantTurnOperation <: Operation
    assistant::Assistant
end

"""
    SetAssistantWakesOperation(assistant, count)

Set `wakes_left` of `assistant` to `count`, at least 0: the person allows the wakes
that a long work needs, or stops them with 0. When the count rises while no turn
runs and the conversation ends with a note of a held wake, a turn starts with the
note, and it takes no wake: the raise is the act of the person.
"""
struct SetAssistantWakesOperation <: Operation
    assistant::Assistant
    count::Int
end

OperationModule.is_self_contained_operation(::SetAssistantWakesOperation) = true

function evaluate_operation(editor, operation::SetAssistantWakesOperation)
    a = operation.assistant
    before = a.wakes_left
    a.wakes_left = max(0, operation.count)
    a.wakes_left > before && !is_assistant_turn_running(a) || return nothing
    turns = collect(a.conversation.turns)
    !isempty(turns) && _is_held_wake_turn(last(turns)) && _send_user_turn!(editor, a, last(turns))
    nothing
end

"""
    is_assistant_turn_running(assistant) -> Bool

Whether a turn of `assistant` runs now, with a model or with an external agent.
"""
is_assistant_turn_running(a::Assistant) = a.status === :streaming

"""
    AssistantTurnControl()

The live control of the turn of an assistant that runs: a stop sets
`is_cancelled`; a message that the agent took into the turn sets
`is_split_asked`, so the answer goes on in a new turn below the message;
`seen_turn_count` counts the turns of the conversation that the turn read, so a
user turn after them is a message that waits; and `work` is the background work of
the turn while it runs, so a stop of the turn reaches the work of its tool calls.
The assistant holds it in `turn_control` while the turn runs.
"""
mutable struct AssistantTurnControl
    is_cancelled::Bool
    is_split_asked::Bool
    seen_turn_count::Int
    # The task of the turn clears it, and the task of the editor reads it.
    @atomic work::Union{BackgroundWork,Nothing}
end

AssistantTurnControl() = AssistantTurnControl(false, false, 0, nothing)

# The control is no document: a walk of the documents stops here and does not
# reach what the work of the turn holds, such as the editor.
is_walk_opaque(::AssistantTurnControl) = true

# Stop the work of the turn of `control`, which stops the work of its tool call.
function _stop_turn_work!(control::AssistantTurnControl)
    work = @atomic control.work
    work === nothing || stop_background_work!(work)
    nothing
end

# What the callbacks of a turn of a model throw after a stop. It ends the stream
# of the model, which closes its connection, and the loop of the kernel with it.
struct TurnCancelledException <: Exception end

"""
    ResetConversationOperation(assistant)

Drop all messages from `assistant.conversation`, clear the input, and stop the
external agent and forget its session.
"""
struct ResetConversationOperation <: Operation
    assistant::Assistant
end

# ═══════════════════════════════════════════════════════════════════════
# Helpers for input/output mutation
# ═══════════════════════════════════════════════════════════════════════

_text_to_string(t::TextBlock) = get_flat_string(t)

_text_to_string(s::PrimitiveString) = something(s.value, "")
# Any other content — a document a part holds — answers with its own source
# text, through the seam. `_content_to_string` is where that decision lives.
_text_to_string(d) = _content_to_string(d)

# Stringify an arbitrary part content (text / a document / a placeholder).
# A document the seam can render answers with its own source text, which is what
# the editor shows and therefore what the model should see.
_content_to_string(t::TextBlock) = _text_to_string(t)
_content_to_string(s::PrimitiveString) = _text_to_string(s)
_content_to_string(n::ConversationNote) = n.text
function _content_to_string(d)
    make_natural_projection(d, :string) === nothing || return _doc_source(d)
    hasproperty(d, :name) ? String(d.name) : string(d)
end

# ── Document → source text ──────────────────────────────────────────────────
# `print_natural_text` is the natural-format seam's own chain: the domain's
# `*ToSyntax`, then `SyntaxToText`, then `TextToString`. The assistant built five
# copies of it, one per domain, and naming five domains was the price.
#
# A document whose domain registered nothing — or which is not a document at all
# — falls back to the plain stringification above.
function _doc_source(c)
    make_natural_projection(c, :string) === nothing && return _content_to_string(c)
    try
        print_natural_text(c)
    catch
        hasproperty(c, :name) ? String(c.name) : string(c)
    end
end

# One LLM text-block string for a part's content: prose as-is, a structured
# document fenced with its kind (```julia / ```json / ```xml / ```yaml). Markdown
# is prose the assistant wrote (or a ```markdown block), so it round-trips as its
# raw markdown *source* — unfenced — which is exactly the text Claude produced.
#
# The fence names the first fence name of the document's own natural format
# (`get_file_format_languages`), so a domain says what it is called rather than
# this file listing them.
_block_text(c::TextBlock) = _content_to_string(c)
# A note is the editor's line, and the model reads it as it reads the person.
_block_text(c::ConversationNote) = c.text
function _block_text(c)
    format = find_natural_file_format(c)
    format === nothing && return _content_to_string(c)
    name = first(get_file_format_languages(format))
    name == "markdown" ? _doc_source(c) :
        "```" * name * "\n" * _doc_source(c) * "\n```"
end

# Part / turn helpers for the uniform turn/part model.
_part_content(p::ConversationPart) = p.content
_part_text(p::ConversationPart) = _content_to_string(p.content)
# The text the call was made with, as it arrived. Re-deriving it from `ef.form`
# put the display document into the model's history as source: an unparsable
# snippet came back as `PrimitiveString("…")`, a fenced one as `Core.@cmd "…"`,
# and a comment-only one as nothing at all. The model then copied what it was
# shown and called `PrimitiveString(…)`, which no scratch module resolves.
#
# A form kept without a source — one a person typed into the conversation, or one
# an older transcript holds — still answers from the document.
_eval_code(ef::EvaluatorForm) =
    isempty(ef.source) ? _doc_source(ef.form) : String(ef.source)
# The text the tool answered, as it arrived, for the same reason: a result drawn
# as a Markdown page prints back with the lines of each paragraph joined, so the
# model would read a tool result it was never given. A form kept without an
# output — a live value, one a person ran, one an older transcript holds — still
# answers from the result.
_eval_result(ef::EvaluatorForm) =
    isempty(ef.output) ? _content_to_string(ef.result) : String(ef.output)

# The call a form replays as. A form that kept its input replays the call as it
# was made — its own tool, its own arguments. A form that kept none — one a
# person typed, or one an older transcript holds — is an evaluation whose input
# is its code.
_replayed_call(ef::EvaluatorForm) =
    isempty(ef.input) ?
        LlmToolUse(ef.tool_use_id, "execute_julia_code",
                   Dict{String,Any}("code" => _eval_code(ef))) :
        LlmToolUse(ef.tool_use_id, ef.tool_name, Dict{String,Any}(ef.input))

function _set_input!(a::Assistant, s::AbstractString)
    a.input.value = String(s)
    n = length(s)
    a.input.selection = @reference(a.input, value{n})
    nothing
end

# ═══════════════════════════════════════════════════════════════════════
# evaluate_operation
# ═══════════════════════════════════════════════════════════════════════

function evaluate_operation(editor, op::ClearInputOperation)
    _set_input!(op.assistant, "")
    nothing
end

# A new conversation is a new session of an external agent, which holds the
# history of the old one, so the assistant forgets the old session and its work.
function evaluate_operation(editor, op::ResetConversationOperation)
    a = op.assistant
    a.conversation = ConversationConversation()
    _set_input!(a, "")
    stop_external_agent!(a)
    _end_running_agent_work!(a, a.agent_work)
    a.agent_work = AgentWork("")
    a.agent_session_id = ""
    a.agent_session_directory = ""
    a.agent_session_turn_count = 0
    a.agent_fork = nothing
    a.agent_title = ""
    nothing
end

function evaluate_operation(editor, op::SubmitJuliaOperation)
    a = op.assistant
    code = _text_to_string(a.input)
    isempty(strip(code)) && return nothing

    # This editor's own tools; make sure the exec tool is registered (idempotent).
    set = editor.tools
    register_default_tools!(set)
    output = try
        execute_julia_code!(set, editor, code; describe_value = describe_value_for_person)
    catch e
        sprint(showerror, e, catch_backtrace())
    end
    is_error = occursin("ERROR", output) || occursin("Error", output)
    # A Document return value (e.g. a live SimulationTaskDocument) is embedded as
    # the result so it renders live; anything else falls back to its text repr.
    val = get_last_evaluated_value(set)
    result = val isa Document ? val : make_evaluator_result_text(output)
    push!(a.conversation.turns,
          _make_instant_turn(:user, [ConversationPart(
              EvaluatorForm(_eval_form_doc(code);
                            source = code, result = result, is_error = is_error))]))

    _set_input!(a, "")
    nothing
end

# Flip to streaming and launch the agent loop on a task. `FakeLlm` synthesises
# events in-process (tests / offline); `AnthropicLlm` streams from Claude — the
# same `_handle_llm_event!` consumes both, because both speak `LlmEvent`.
#
# The turn runs as background work, and the frame of a running editor reads and
# paints the assistant. So every read and write of the turn of the assistant goes
# through `run_on_editor_task!`: a status change and a streamed part are posted
# and applied in the drain of the next frame, which then paints them. With a
# running loop the turn runs on a thread of the default pool, so it holds no
# frame. With no loop, as in a test that drives no frames, a call through the
# door runs at once on the task of the turn, so the turn runs on the thread of
# the caller and never at the same time as it. No code unit waits for the turn,
# so its work belongs to none, and a stop of the turn stops the work of its tool
# call.
function _launch_agent_turn!(editor, a::Assistant)
    a.status = :streaming
    control = AssistantTurnControl()
    control.seen_turn_count = length(a.conversation.turns)
    a.turn_control = control
    is_external = a.backend === :acp
    is_sticky = !is_editor_loop_running(editor)
    # The turn starts once its control holds its work, so its end clears it there.
    is_kept = Base.Event()
    work = start_background_work(; description = "the turn of the assistant", editor,
                                 parent = nothing, is_sticky) do
        wait(is_kept)
        try
            is_external ? _run_external_agent_turn!(editor, a; control) : _run_agent_loop!(editor, a; control)
        catch e
            # An agent that needs a sign-in is no fault: the person signs in.
            if e isa AgentSignInException
                run_on_editor_task!(() -> _add_agent_sign_in_request!(a, e), editor; wait = false)
                return
            end
            traceback = catch_backtrace()
            err = sprint(showerror, e, traceback)
            # The turn is told to the person in the chat, and the fault is told
            # to the editor's log as well, so one place carries every failure.
            run_on_editor_task!(editor; wait = false, description = "the fault of a turn") do
                record_fault!(get_fault_store(editor), :tool; origin = :Assistant,
                              exception = e, traceback)
            end
            @error "Assistant turn failed" exception = (e, traceback)
            run_on_editor_task!(editor; wait = false) do
                a.status = :error
                push!(a.conversation.turns,
                      _make_instant_turn(:assistant, [ConversationPart("Error: " * err)]))
            end
        finally
            @atomic control.work = nothing
            run_on_editor_task!(editor; wait = false) do
                a.status === :streaming && (a.status = :idle)
                a.turn_control === control && (a.turn_control = nothing)
                # A message that waited while the turn ran starts the next turn,
                # unless a person stopped this one or it failed.
                a.status === :idle && !control.is_cancelled && _has_waiting_message(a, control) &&
                    _launch_agent_turn!(editor, a)
            end
        end
    end
    @atomic control.work = work
    notify(is_kept)
    nothing
end

# What a stop of a code unit, in which a tool call of a turn of `a` runs, does to
# the turn: it cancels the turn, as the Stop button of the assistant does. The step
# runs on a task of its own, so it posts the cancel to the editor.
_make_turn_stop_step(editor, a::Assistant) =
    () -> run_on_editor_task!(editor; wait = false, description = "the stop of the turn") do
        evaluate_operation(editor, CancelAssistantTurnOperation(a))
    end

function evaluate_operation(editor, operation::CancelAssistantTurnOperation)
    a = operation.assistant
    is_assistant_turn_running(a) || return nothing
    control = a.turn_control
    control isa AssistantTurnControl && (control.is_cancelled = true)
    a.wakes_left = 0
    a.backend === :acp ? _cancel_external_agent_turn!(a) : _decline_open_questions!(a)
    # The stop of the work of the turn stops the work of its tool call.
    control isa AssistantTurnControl && _stop_turn_work!(control)
    nothing
end

function evaluate_operation(editor, op::SubmitProseOperation)
    a = op.assistant
    text = _text_to_string(a.input)
    isempty(strip(text)) && return nothing
    turn = _make_instant_turn(:user, [ConversationPart(text)])
    push!(a.conversation.turns, turn)
    _raise_wakes_left!(a)
    _set_input!(a, "")
    _send_user_turn!(editor, a, turn)
end

"""
    SubmitDraftTurnOperation(assistant)

Submit the composer's draft turn: finalize it (`finalize_draft!`), push it into
the conversation history, reset the draft in place, and launch a streaming turn.
This is what the panel emits when the composer's `ComposerSubmitOperation` fires
(ENTER on a text typein). While a turn streams, the message shows at once below
the answer: an external agent that takes a prompt into a turn that runs gets it
there, and else the message waits for the next turn.
"""
struct SubmitDraftTurnOperation <: Operation
    assistant::Assistant
end

function evaluate_operation(editor, op::SubmitDraftTurnOperation)
    a = op.assistant
    draft = a.draft
    finalize_draft!(draft) || return nothing          # nothing to submit
    _make_part_pictures!(draft)
    turn = _make_instant_turn(:user, collect(draft.parts))
    push!(a.conversation.turns, turn)
    _raise_wakes_left!(a)
    reset_draft!(draft)
    sync_draft_selection!(editor, draft)
    _send_user_turn!(editor, a, turn)
end

# A user turn that a person sent. With no turn that runs, a turn starts with it.
# While a turn runs, an external agent that takes a prompt into a turn that runs
# gets it there, and the answer goes on in a new turn below the message; else the
# message waits in the conversation, and the next turn starts with it when the
# running turn ends.
function _send_user_turn!(editor, a::Assistant, turn::ConversationTurn)
    a.status === :streaming || return _launch_agent_turn!(editor, a)
    a.backend === :acp && _steer_external_agent!(editor, a, turn)
    nothing
end

# Whether the conversation ends with a message that the turn of `control` did not
# take: a user turn after the turns that it read. A note of a held wake is no such
# message: the model reads it with the next message.
function _has_waiting_message(a::Assistant, control::AssistantTurnControl)
    turns = collect(a.conversation.turns)
    index = findlast(turn -> !_is_held_wake_turn(turn), turns)
    index !== nothing && turns[index].role === :user && index > control.seen_turn_count
end


"""
    EvaluateDraftTurnOperation(assistant)

ALT+ENTER on a draft that belongs to an assistant: evaluate the form, and put
the form and its result into the conversation as one whole, committing the draft
with them. A fresh empty cell takes the draft's place.

This is the notebook gesture. The evaluation itself is the composer's — this
adds the commit and the push, which is the part a composer alone cannot do,
because a conversation is not its to write to.

Prose typed before the form travels with it: the draft is finalized, so a cell
is a turn rather than only a form. And because the composer keeps a `Document`
return value as the result, a form that answers a document puts the live thing
in the transcript instead of a description of it.

No Claude call now. The next prose turn synthesises the evaluation into the
history, which is what `build_messages` already does with an `EvaluatorForm`.

While a turn streams it does nothing, and the draft keeps its text: a user turn
pushed into a streamed turn would come between a tool call and its result.
"""
struct EvaluateDraftTurnOperation <: Operation
    assistant::Assistant
end

# Both of these name the ASSISTANT they act on rather than a path into one, so
# there is nothing for a projection to re-root and nothing for one to place.
# They travel up the chain as they are, which is what lets ENTER and ALT+ENTER in
# a conversation embedded in a page reach the editor at all.
OperationModule.is_self_contained_operation(
    ::Union{SubmitDraftTurnOperation, EvaluateDraftTurnOperation}) = true

function evaluate_operation(editor, op::EvaluateDraftTurnOperation)
    a = op.assistant
    # As for Return: a turn that streams owns the end of the conversation.
    a.status === :streaming && return nothing
    draft = a.draft
    # The composer evaluates the active insertion in place, leaving an
    # `EvaluatorForm` — the form and its result as one part.
    evaluate_operation(editor, ComposerEvaluateOperation(draft))
    finalize_draft!(draft) || return nothing
    push!(a.conversation.turns, _make_instant_turn(:user, collect(draft.parts)))
    _raise_wakes_left!(a)
    reset_draft!(draft)
    sync_draft_selection!(editor, draft)
end

"""
What a draft's two owned gestures mean when the draft belongs to an `Assistant`.
ENTER submits the turn and ALT+ENTER evaluates it into one.

These are methods and not a registration. The composer loads first and cannot
name either operation, so it declares `make_submit_operation` and
`make_evaluate_operation` and this module answers for its own type. Two hosts
can therefore mean two different things at once, which a single mutable hook
could not: it held one answer for the whole process and the last writer won.

A method also survives precompilation. The pair this replaces were `Ref`s in the
composer's module, and writing another package's `Ref` while this one
precompiles writes into an image that is thrown away — at run time the fresh
image read `nothing` and both gestures fell back to what the composer alone can
do. That is why they had to be filled from the package's `__init__`, and why a
method needs no `__init__` at all.
"""
ConversationModule.make_submit_operation(assistant::Assistant) =
    SubmitDraftTurnOperation(assistant)

ConversationModule.make_evaluate_operation(assistant::Assistant) =
    EvaluateDraftTurnOperation(assistant)

# ═══════════════════════════════════════════════════════════════════════
# Code → a Julia document for an EvaluatorForm
# ═══════════════════════════════════════════════════════════════════════
# Parse the executed code through the natural-format seam so it renders as a
# syntax-highlighted Julia document in the conversation, which is its natural
# form. With no Julia domain loaded, or with a snippet that does not parse, the
# code is kept as a string: it still renders, and it still runs.

# The form of a call: an evaluation shows its code, parsed; any other tool shows
# its arguments, one line each.
_eval_form_doc(call::LlmToolUse) =
    call.name == "execute_julia_code" ?
        _eval_form_doc(String(get(call.input, "code", ""))) :
        make_evaluator_arguments_text(call.input)

function _eval_form_doc(code::AbstractString)
    # Strip surrounding blank lines so the rendered form does not carry an empty
    # leading/trailing gutter line (common when the snippet is a triple-quoted
    # block). Execution still runs the original code; only the display is trimmed.
    src = strip(String(code))
    has_natural_parser(:jl) || return PrimitiveString(src)
    try
        parse_natural_text(:jl, src)
    catch
        # The snippet does not parse. A string still renders and still runs.
        PrimitiveString(src)
    end
end

# ═══════════════════════════════════════════════════════════════════════
# The tools exposed to the model
# ═══════════════════════════════════════════════════════════════════════

# The tools the model may call are simply the editor's — `list_tools(editor.tools)`.
# There is nothing to render here: an `LlmRequest` carries `Tool`s, and the provider
# adapter turns them into its own schema (`render_tool_schema`).
#
# `list_resources` and `read_resource` are ordinary registered tools, so they
# arrive through `list_tools` and dispatch through `call_tool` like every other
# tool. Neither needs a provider schema written here or a dispatcher of its own.

# ═══════════════════════════════════════════════════════════════════════
# Conversation → LlmMessages
# ═══════════════════════════════════════════════════════════════════════

"""
    build_messages(conversation::ConversationConversation) -> Vector{Dict}

Walk the conversation and produce the `LlmMessage`s the provider seam takes.

A code execution is an `EvaluatorForm` part, and the role of the turn that
holds it says who ran it:

  * a `:user` turn      (ALT+ENTER) → serialised as a single `user` text turn
    ("I ran the following Julia code: …  Result: …"). Claude sees this
    as the human reporting an execution they did themselves.

  * an `:assistant` turn (Claude calling `execute_julia_code`) → reassembled into
    the tool-use shape: appended to the preceding
    assistant message as a `tool_use` block (using `tool_use_id`), and
    followed by a `user` turn whose `tool_result` block carries the
    result. The id pairs the two so the API recognises the call.

Keep the turn's role load-bearing here: collapsing a user call into the
tool-use shape would tell Claude it had asked for a run it never requested.

The walk starts at the first `:user` turn. A conversation may open with an
assistant turn nobody sent — a pane that greets the person on open writes one —
and a payload whose first message is an assistant message is rejected. A
conversation that holds no user turn is serialised whole: there is no first
message to protect.
"""
function build_messages(conversation::ConversationConversation; until = nothing)
    out = LlmMessage[]
    turns = collect(conversation.turns)
    # A turn that runs reads the conversation up to itself, and not a message
    # that waits below it for the next turn.
    stop = until === nothing ? nothing : findfirst(turn -> turn === until, turns)
    stop === nothing || (turns = turns[1:stop])
    # A payload cannot open with an assistant message. The provider wants the
    # first message to carry the `user` role and answers a leading assistant
    # message with a 400, so the walk starts at the first thing a person said. A
    # pane that greets the person on open puts an assistant turn in front of it,
    # and nothing is lost by dropping that turn: the model never wrote it.
    #
    # A conversation with no user turn is left whole. There is no first message
    # to protect, and this function is also how a turn is serialised on its own.
    first_user = findfirst(t -> t.role === :user, turns)
    i = first_user === nothing ? 1 : first_user
    while i <= length(turns)
        t = turns[i]
        if t.role === :user
            push!(out, LlmMessage(:user, _make_user_turn_content(t)))
            i += 1
        elseif t.role === :assistant
            # Coalesce consecutive assistant turns into one logical turn before
            # serialising: a provider merges consecutive same-role messages, and a
            # tool_use block must share its assistant message with the preceding
            # thinking/text. A later assistant turn that only carries the tool call
            # would otherwise emit a second assistant message (and 400 the API).
            parts = Any[]
            while i <= length(turns) && turns[i].role === :assistant
                append!(parts, collect(turns[i].parts))
                i += 1
            end
            _emit_assistant_turn!(out, parts)
        else
            i += 1
        end
    end
    out
end

# The content of one user turn: the text of its parts in one block, blank-line
# separated so a heading or a prose part never runs straight into the next fenced
# source (adjacent text blocks of an API concatenate with no separator), and each
# picture as an image where it stands, between the blocks of text. An empty turn
# still needs a non-empty block. A user turn never legitimately holds thinking,
# so a thinking part is dropped.
function _make_user_turn_content(t::ConversationTurn)
    content = LlmContent[]
    texts = String[]
    function add_texts!()
        isempty(texts) || push!(content, LlmText(join(texts, "\n\n")))
        empty!(texts)
    end
    for part in t.parts
        c = part.content
        # A command goes to a model as the call that ran it.
        c isa AgentTerminalCommand && (c = c.call)
        if c isa ConversationThinking
            continue
        elseif c isa ImageFile
            image = _read_picture(c)
            if image === nothing
                push!(texts, "(A picture is left out: its file can not be read.)")
            else
                add_texts!()
                push!(content, image)
            end
        elseif c isa EvaluatorForm
            push!(texts, "I ran the following Julia code:\n```julia\n" * _eval_code(c) *
                         "\n```\nResult:\n```\n" * _eval_result(c) * "\n```")
        else
            push!(texts, _block_text(c))
        end
    end
    add_texts!()
    isempty(content) ? LlmContent[LlmText(" ")] : content
end

# The types of a picture that a model reads, by the extension of its file.
const _PICTURE_TYPES = ImmutableTable(".png" => "image/png", ".jpg" => "image/jpeg", ".jpeg" => "image/jpeg",
                                      ".gif" => "image/gif", ".webp" => "image/webp")

# The bytes of the file of a picture, or `nothing` when the file is gone or is of
# a type that a model does not read.
function _read_picture(image::ImageFile)
    filename = image.filename
    media_type = get(_PICTURE_TYPES, lowercase(splitext(filename)[2]), nothing)
    (media_type === nothing || !isfile(filename)) && return nothing
    LlmImage(media_type, read(filename))
end

# Serialize one :assistant turn — an ordered mix of thinking / text / eval parts —
# into messages. The tool-use protocol requires each tool call to
# sit in an assistant message whose immediately-following user message carries the
# `tool_result`, so a single turn becomes one or more
# `assistant(thinking+text+tool_use) → user(tool_result)` pairs, split at each run
# of eval parts, plus a trailing assistant message for any closing prose. Thinking
# blocks must lead each assistant message and keep their signature unchanged, or a
# tool-use continuation 400s.
function _emit_assistant_turn!(out, parts)
    thinking = LlmContent[]
    text     = String[]
    evals    = EvaluatorForm[]

    flush_segment! = function ()
        content = LlmContent[]
        append!(content, thinking)    # thinking first
        # The segment's text parts join into ONE block, blank-line separated —
        # adjacent text blocks concatenate with no separator otherwise.
        isempty(text) || push!(content, LlmText(join(text, "\n\n")))
        for ef in evals               # then the tool calls
            push!(content, _replayed_call(ef))
        end
        isempty(content) || push!(out, LlmMessage(:assistant, content))
        if !isempty(evals)
            push!(out, LlmMessage(:user,
                LlmContent[LlmToolResult(ef.tool_use_id, _eval_result(ef), ef.is_error)
                           for ef in evals]))
        end
        empty!(thinking); empty!(text); empty!(evals)
    end

    prev_was_eval = false
    for part in parts
        c = part.content
        # A command goes to a model as the call that ran it.
        c isa AgentTerminalCommand && (c = c.call)
        # A request for the person is no content of the model: the answer to a
        # question reaches the model in the result of its tool. A note under an
        # answer is the editor's line to the person, not the model's text.
        c isa Union{ConversationQuestionRequest,ConversationPermissionRequest,ConversationSignInRequest,
                    ConversationNote} && continue
        if c isa EvaluatorForm
            push!(evals, c)
            prev_was_eval = true
        else
            # Prose after a run of evals begins a new assistant message — close the
            # current (thinking+text+tool_use) → tool_result segment first.
            prev_was_eval && flush_segment!()
            if c isa ConversationThinking
                push!(thinking, _thinking_block(c))
            else
                push!(text, _block_text(c))
            end
            prev_was_eval = false
        end
    end
    flush_segment!()
end

# One content block for a thinking part. Redacted blocks carry an opaque `data`
# payload; normal blocks carry the reasoning text plus the signature that must go
# back unchanged.
_thinking_block(c::ConversationThinking) =
    c.redacted ? LlmRedactedThinking(c.data) :
                 LlmThinking(_content_to_string(c.text), c.signature)

"""
    format_conversation(conversation) -> String

A plain, human-readable rendering of the whole conversation (for logging and as a
non-API fallback): each turn labelled by role, an answer also by its backend and
model, each part rendered with its kind
(prose, fenced code/JSON/XML, an `EvaluatorForm` as `> code` / `= result`, or an
`AgentTerminalCommand` as `# title` / `\$ command` / `= result time row`).

Use it to write a conversation as plain text, such as for a log.

# Example

    text_1 = format_conversation(assistant_1.conversation)

See also `find_first_prompt` and `describe_assistant_activity`.

For the assistant.
"""
function format_conversation end

function format_conversation(conversation::ConversationConversation)
    io = IOBuffer()
    for t in conversation.turns
        writer = t.backend === :none ? "" :
                 string(" (", t.backend, isempty(t.model) ? "" : ", " * t.model, ")")
        println(io, uppercasefirst(string(t.role)), writer, ":")
        for part in t.parts
            c = part.content
            if c isa AgentTerminalCommand
                println(io, "# ", get_evaluation_title(c.call))
                println(io, "\$ ", c.command)
                println(io, "= ", _describe_terminal_command_result(c))
            elseif c isa EvaluatorForm
                c.tool_name == "execute_julia_code" || println(io, "# ", get_evaluation_title(c))
                println(io, "> ", _eval_code(c))
                println(io, "= ", _eval_result(c))
            elseif c isa ConversationThinking
                println(io, "∴ ", c.redacted ? "[redacted thinking]" : _content_to_string(c.text))
            elseif c isa ConversationNote
                println(io, "※ ", c.text)
            else
                println(io, _block_text(c))
            end
        end
        println(io)
    end
    String(take!(io))
end

format_conversation(conversation::ReferencedDocument) = format_conversation(get_document(conversation))

"""
    write_conversation(assistant_or_conversation, path) -> path

Write the assistant's chat history to `path` as a readable transcript (the same
rendering as `format_conversation`: `Role:` headers, with the backend and the
model of an answer as `Assistant (anthropic, a-model):`, prose / fenced source
blocks, `> code` / `= result` for tool calls, `∴` for thinking, `※` for a
note of the editor). Accepts a `Assistant` (uses its `.conversation`) or a
`ConversationConversation` directly. Returns `path`.
"""
write_conversation(a::Assistant, path::AbstractString) =
    write_conversation(a.conversation, path)

function write_conversation(conversation::ConversationConversation, path::AbstractString)
    write(path, format_conversation(conversation))
    path
end

# ═══════════════════════════════════════════════════════════════════════
# Streaming agent loop
# ═══════════════════════════════════════════════════════════════════════

# Build the backend this assistant names. Every real backend lives in an opt-in
# package that the core stack does not depend on, so no type can be named here —
# `make_llm(:ollama; …)` is how one is asked for, and the method that answers it
# exists exactly while its package is loaded.
#
# The key and the model are the backend's own configuration, so a backend serves
# the settings that it was made from and no others. `invokelatest` because the
# package can be loaded after this code was compiled.
#
# An empty `model` means "the backend's own default", which is the only sound
# answer: a model name belongs to a provider, and a Claude id means nothing to a
# local server. A `context` of 0 means the same for the size of the window.
#
# The three keywords are what a caller can hold without knowing which provider
# will answer, and a backend uses the ones that apply to it.
function _build_llm(backend::Symbol, api_key::AbstractString, model::AbstractString,
                    context::Integer)
    Base.invokelatest(make_llm, backend;
                      api_key = api_key, model = model, context = context)
end

# The backend of a turn of `a` with these settings: `kept`, the one that the
# assistant keeps, when it was made from the same settings, else a new one, which
# the assistant then keeps. A backend can ask its provider for the model while it
# is made, so it is made on the task of the turn and not on that of the editor.
function _get_turn_llm!(editor, a::Assistant, kept::Union{Nothing,KeptLlm}, backend::Symbol,
                        api_key::AbstractString, model::AbstractString, context::Integer)
    kept !== nothing && kept.backend === backend && kept.api_key == api_key &&
        kept.model == model && kept.context == context && return kept.llm
    llm = _build_llm(backend, api_key, model, context)
    run_on_editor_task!(editor) do
        a.kept_llm = KeptLlm(llm, backend, api_key, model, context)
        nothing
    end
    llm
end

# The backends whose packages are loaded, for an error message. "none" is the
# honest answer when the person loaded no adapter at all: the fix then is to load
# one, not to name one.
function _backend_list()
    names = Base.invokelatest(get_llm_backend_names)
    isempty(names) && return "none (load ProjecturedAnthropic or ProjecturedOllama)"
    join(map(n -> ":" * String(n), names), ", ")
end

# `observe`, when given, sees every event of the turn before the conversation
# does: each `LlmEvent` as it streams, and each `AgentToolResult`. A measurement
# counts the rounds, the tool calls and the tokens there, and the conversation is
# not made to carry them.
#
# A stop sets `control.is_cancelled`. The next event, or the start of the next
# round, then throws, which ends the stream of the model and the loop. The result
# of a tool that ran is still drawn first, so the transcript says what the tool
# did, and no other tool of the round runs. The turn keeps what it streamed, and
# its stop reason is `:cancelled`.
function _run_agent_loop!(editor, a::Assistant; observe::Union{Nothing,Function} = nothing,
                          control::AssistantTurnControl = AssistantTurnControl())
    set = editor.tools
    # Resolve the backend now, not at construction. Reading ENV here — rather than
    # baking it into the precompiled document — is what lets a key exported before
    # launch take effect. A backend's own `stream_turn` reports a missing or wrong
    # key with the provider's message, so no key is validated here.
    #
    # A LOCAL MODEL IS THE DEFAULT, and `:ollama` is what an assistant names
    # when nobody names another. A person who wants Claude says `:anthropic` and
    # exports a key. `:none` names no backend at all, and a submit then says so
    # rather than guessing one. Tests and examples that want offline behaviour
    # pass an explicit `llm` (a `FakeLlm`/`ScriptedLlm` from
    # `ProjecturedKernelExample`), and production never fabricates one.
    # The turn runs off the editor, so it reads the settings of the assistant
    # through its door.
    key, llm, kept, backend, model, context, system = run_on_editor_task!(editor) do
        (isempty(a.api_key) ? get(ENV, "ANTHROPIC_API_KEY", "") : a.api_key,
         a.llm, a.kept_llm, a.backend, a.model, a.context, a.system)
    end
    if llm === nothing
        backend === :none && error(
            "Assistant: no LLM backend was named. Set `assistant.backend` to one " *
            "of " * _backend_list() * ", or construct the assistant with an " *
            "explicit `llm` (e.g. a FakeLlm from ProjecturedKernelExample in " *
            "tests/examples).")
        llm = _get_turn_llm!(editor, a, kept, backend, key, model, context)
    end
    # A backend that has a meaning model ranks the searches of this turn by the
    # meaning of a description. One that has none leaves the tool set as it is.
    Base.invokelatest(bind_meaning_model!, set, llm)
    turn_t0 = time()
    @info "[assistant] turn start" llm=nameof(typeof(llm)) backend model

    # One assistant turn for the whole response. The event handler appends thinking/
    # text parts as deltas arrive, and each tool call appends an EvaluatorForm part
    # below — so the conversation stays strictly alternating user/assistant, with
    # this single turn holding every part in order. `build_messages` re-expands it
    # into the tool_use/tool_result message shape. The turn names the backend and
    # the model of the assistant, so a transcript says what answered.
    turn = ConversationTurn(:assistant; start_time = time(), backend, model)

    # The blocks currently being streamed into (one text part, one thinking part).
    state = Dict{Symbol,Any}(:current_block => nothing, :current_thinking => nothing)

    # The events of the turn go into a queue that the feed of the window applies
    # in each frame, as it applies the events of an external agent: a stream of
    # many small parts costs the window no call for each part. The queue joins the
    # feed in the call that puts the turn into the conversation.
    source = _TurnEventSource(a, turn, state, set)
    run_on_editor_task!(editor; wait = false) do
        _add_agent_event_source!(editor, source)
        push!(a.conversation.turns, turn)
    end

    # The loop itself is the kernel's. What is left here is the two things that are
    # genuinely this domain's: how a conversation becomes messages, and how an event
    # becomes a part of it.
    #
    # `messages` is re-derived from the conversation at the start of every round —
    # the tool results the previous round appended to it are exactly the continuation
    # prompt — so the conversation stays the single source of truth rather than a
    # view of some message list held elsewhere. It is read on the editor's task,
    # after every part this turn posted before it. It keeps the time limit of a call:
    # a turn that can not read its conversation in time fails with a message, and
    # nothing that it streamed is lost.
    try
        # The text of the window, then what every model of the pane learns about
        # its answer.
        system = isempty(system) ? ASSISTANT_ANSWER_INSTRUCTIONS :
                 system * "\n\n" * ASSISTANT_ANSWER_INSTRUCTIONS
        agent = Agent(llm, set; system, thinking = true, max_rounds = a.max_rounds)
        stop_reason = try
            run_turn!(agent, editor; tools = Tool[_make_ask_person_tool(a, turn)],
                on_stop = _make_turn_stop_step(editor, a),
                # The code of a tool call runs with the assistant and the id of the
                # call as its starter, so a row that it starts names both.
                call_starter = call -> make_assistant_starter(a; tool_call = call.id),
                messages = () -> begin
                    control.is_cancelled && throw(TurnCancelledException())
                    _run_turn_call!(() -> build_messages(a.conversation; until = turn), editor, source)
                end,
                on_event = ev -> begin
                    control.is_cancelled && !(ev isa AgentToolResult) && throw(TurnCancelledException())
                    observe === nothing || observe(ev)
                    # The end of a text block, the end of a round and the result of a
                    # tool apply in a call that waits, after the events before them: the
                    # end of a block parses its text in a code unit, so the window shows
                    # that it is busy; a tool of the round runs after every part that the
                    # round streamed; and the next tool after the result of the one
                    # before it. Such a call has no time limit, because a result that the
                    # call drops is lost, and the end of the editor loop answers a call
                    # that waits.
                    if ev isa Union{LlmTextStop, LlmTurnEnd, AgentToolResult}
                        _run_turn_call!(() -> _handle_turn_event!(source, ev), editor, source;
                                        timeout = Inf)
                    else
                        _post_turn_event!(editor, source, ev)
                    end
                    control.is_cancelled && throw(TurnCancelledException())
                end)
        catch exception
            is_fault_exception(exception) || rethrow()
            # A backend can wrap what a callback threw, so the flag tells a stop
            # from a failure.
            control.is_cancelled || rethrow()
            # The blocks that streamed close, so their text is drawn as an answer.
            _run_turn_call!(editor, source; wait = false) do
                state[:current_block] === nothing || _handle_turn_event!(source, LlmTextStop())
                state[:current_thinking] === nothing || _handle_turn_event!(source, LlmThinkingStop())
            end
            :cancelled
        end

        @info "[assistant] turn done" elapsed_s=round(time() - turn_t0; digits=2)

        _run_turn_call!(editor, source; wait = false) do
            _finish_turn!(a, turn, stop_reason)
            _watch_turn_task_groups!(editor, a, turn)
        end
    finally
        # The events that wait apply before the posts after the turn, such as its
        # status and the error of a turn that failed, and the queue leaves the feed.
        _run_turn_call!(() -> _remove_agent_event_source!(editor, source), editor, source; wait = false)
    end
    nothing
end

# The tool of a native turn that asks the person a question: it adds a question
# card to the turn, and answers a task that waits for the answer, so no frame of
# the editor waits with it. Only this turn has it; an ACP agent and an MCP client
# have their own way to ask.
function _make_ask_person_tool(a::Assistant, turn::ConversationTurn)
    Tool("ask_person";
         description = "Ask the person a question, and wait for the answer. Give the options one a line " *
                       "when the person chooses, and set multiple to let the person choose several; the " *
                       "person can also answer in their own words. Leave the options empty for an answer " *
                       "in words.",
         parameters = NamedTuple[
             (name = "question", type = "string", description = "The question.", required = true),
             (name = "options", type = "string", description = "The options, one a line.", required = false),
             (name = "multiple", type = "boolean", description = "Whether the person can choose several options.",
              required = false)],
         handler = (target, args) -> begin
             options = [String(strip(line)) for line in split(string(get(args, "options", "")), '\n')
                        if !isempty(strip(line))]
             fields = _make_ask_person_fields(options, get(args, "multiple", false) === true)
             answer = Channel{Any}(1)
             is_answered = Threads.Atomic{Bool}(false)
             reply = values -> (Threads.atomic_xchg!(is_answered, true) ? false : (put!(answer, values); true))
             request = ConversationQuestionRequest(string(get(args, "question", "")), fields; reply)
             push!(turn.parts, Cell(ConversationPart(request)))
             @async _format_ask_person_answer(take!(answer))
         end)
end

# The fields of a question of a model: a choice of the options, or of several of
# them, and a text field for an answer in words; only the text field when the
# question has no options.
function _make_ask_person_fields(options::Vector{String}, is_multiple::Bool)
    isempty(options) &&
        return AgentQuestionField[AgentQuestionField("answer", "Answer", "", :text, AgentOptionValue[], true)]
    AgentQuestionField[
        AgentQuestionField("choice", "Choice", "", is_multiple ? :choices : :choice,
                           AgentOptionValue[AgentOptionValue(option, option, "") for option in options], false),
        AgentQuestionField("other", "Other", "An answer in your own words", :text, AgentOptionValue[], false)]
end

# The answer as the model reads it.
function _format_ask_person_answer(values)
    values === nothing && return "The person declined to answer."
    own = strip(string(get(values, "other", get(values, "answer", ""))))
    isempty(own) || return "The person answered: " * own
    chosen = get(values, "choice", nothing)
    chosen isa AbstractVector && !isempty(chosen) && return "The person chose: " * join(chosen, ", ")
    chosen isa AbstractString && !isempty(chosen) && return "The person chose: " * chosen
    "The person answered nothing."
end

# A stop of a native turn declines the question that waits, so the loop that
# waits for its answer goes on to the stop.
function _decline_open_questions!(a::Assistant)
    turns = collect(a.conversation.turns)
    isempty(turns) && return nothing
    for part in collect(last(turns).parts)
        content = part.content
        content isa ConversationQuestionRequest && answer_question_request!(content, nothing)
    end
    nothing
end

# A turn ends with its stop reason and the time of its end. A turn that produced
# nothing (an immediate stop, or an error before any content) is dropped, so it
# does not render as a bare "assistant:" line.
# A turn that used its budget of rounds ends with a note that says so. With wakes
# left the turn goes on by itself and takes one; with none, the button of the note
# tells the model to go on.
function _finish_turn!(a::Assistant, turn::ConversationTurn, stop_reason::Symbol)
    goes_on = stop_reason === :round_limit && a.wakes_left > 0
    goes_on && (a.wakes_left -= 1)
    stop_reason === :round_limit &&
        push!(turn.parts, Cell(ConversationPart(_make_round_limit_note(a, goes_on))))
    _finish_turn!(a.conversation, turn, stop_reason)
    # The user turn after it is a message that waits, and the next turn starts with it.
    goes_on && push!(a.conversation.turns, _make_instant_turn(:user, [ConversationPart(GO_ON_PROMPT)]))
    nothing
end

# What the button under a turn that used its rounds sends as the person.
const GO_ON_PROMPT = "Go on."

# The note under a turn that used its rounds: a turn that goes on says how many
# wakes are left, and a turn that stops offers the button.
function _make_round_limit_note(a::Assistant, goes_on::Bool)
    text = "The turn reached its " * string(a.max_rounds) * " rounds."
    goes_on && return ConversationNote(string(text, " Wakes left: ", a.wakes_left, "."); kind = :round_limit)
    ConversationNote(text; kind = :round_limit, action_label = "Go on",
                     action = editor -> send_go_on!(editor, a))
end

"""
    send_go_on!(editor, assistant) -> nothing

Send "Go on." to `assistant` as the person, and start a turn with it. It does
nothing while a turn runs. The note under a turn that used its rounds calls it.
"""
function send_go_on!(editor, a::Assistant)
    is_assistant_turn_running(a) && return nothing
    turn = _make_instant_turn(:user, [ConversationPart(GO_ON_PROMPT)])
    push!(a.conversation.turns, turn)
    _raise_wakes_left!(a)
    _send_user_turn!(editor, a, turn)
    nothing
end

function _finish_turn!(conversation::ConversationConversation, turn::ConversationTurn,
                       stop_reason::Symbol)
    turn.stop_reason = stop_reason
    turn.finish_time = time()
    if isempty(turn.parts)
        elems = getfield(conversation.turns, :elements)[]
        if !isempty(elems) && elems[end][] === turn
            deleteat!(conversation.turns, length(elems))
        end
    end
    nothing
end

# A turn that starts and finishes at once: a turn of the person, and the error of
# a turn that failed.
function _make_instant_turn(role::Symbol, parts::Vector)
    now = time()
    ConversationTurn(role, parts; start_time = now, finish_time = now)
end

# The natural format of the media type of a result, the extension that the
# parsers of the session are keyed by, or `nothing` for a text that is only text.
const _RESULT_FORMATS = ImmutableTable(
    "text/markdown" => :md, "text/x-julia" => :jl, "application/json" => :json,
    "application/xml" => :xml, "text/xml" => :xml, "application/yaml" => :yaml, "text/yaml" => :yaml)

_find_result_format(mime_type::AbstractString) = get(_RESULT_FORMATS, lowercase(mime_type), nothing)

# The document a tool's text becomes: a document of the format the tool declares,
# when the session can read that format, and else the text. An error is a stack
# trace and stays text, and so does a text the parser refuses.
function _make_tool_result_document(tool, output::AbstractString, is_error::Bool)
    format = tool === nothing || is_error ? nothing : _find_result_format(tool.result_mime_type)
    if format !== nothing && has_natural_parser(format)
        document = try
            parse_natural_text(format, output)
        catch
            nothing
        end
        document === nothing || return document
    end
    make_evaluator_result_text(output)
end

# A tool the model asked for has run. Its code and result live together in one
# `EvaluatorForm` part, and `tool_use_id` is what pairs the call with its
# tool_use/tool_result blocks when `build_messages` re-serialises the conversation.
function _handle_agent_event!(ev::AgentToolResult, a, turn, state, set)
    call = ev.call
    is_evaluation = call.name == "execute_julia_code"
    code = is_evaluation ? String(get(call.input, "code", "")) : ""
    # For `execute_julia_code`, a `Document` return value is embedded as the live
    # result and renders in place. The loop of the turn kept the value under the id
    # of the call. Any other result is made from the text of the tool, in the
    # format the tool declares, and `output` keeps that text: it is the
    # tool_result `build_messages` sends the model in each later round.
    val = is_evaluation ? take_tool_call_value!(set, call.id) : nothing
    is_live = val isa Document
    result = is_live ? val :
             _make_tool_result_document(find_tool(set, call.name), ev.output, ev.is_error)
    push!(turn.parts, Cell(ConversationPart(
        EvaluatorForm(_eval_form_doc(call);
                      source      = code,
                      result      = result,
                      output      = is_live ? "" : ev.output,
                      is_error    = ev.is_error,
                      tool_use_id = call.id,
                      tool_name   = call.name,
                      input       = call.input))))
    nothing
end

# Materialise one streamed `LlmEvent` into the conversation. Each block kind opens a
# part, fills it delta by delta, and closes it — so the panel renders the answer as
# it arrives rather than at the end.
#
# The tool-call events pass through unhandled: the loop collects and dispatches them,
# and what this module wants is the *result*, which arrives as an `AgentToolResult`.
function _handle_agent_event!(ev::LlmEvent, a, turn, state, set)
    if ev isa LlmTextStart
        # The raw text of the model while it streams, a plain text until it ends.
        part = ConversationPart(PrimitiveString(""))
        push!(turn.parts, Cell(part))
        state[:current_block] = part

    elseif ev isa LlmTextDelta
        _append_text_delta!(state[:current_block], ev.text)

    elseif ev isa LlmTextStop
        # A finished prose block is re-parsed: fenced code becomes live domain
        # documents, prose becomes a real Markdown document.
        cb = state[:current_block]
        if cb isa ConversationPart
            parts = parse_markdown_blocks(_part_text(cb))
            isempty(parts) || _replace_last_part!(turn, parts)
        end
        state[:current_block] = nothing

    elseif ev isa LlmThinkingStart
        part = make_conversation_thinking_part("")
        push!(turn.parts, Cell(part))
        state[:current_thinking] = part

    elseif ev isa LlmThinkingDelta
        _append_thinking_delta!(state[:current_thinking], ev.text)

    elseif ev isa LlmThinkingSignature
        _set_thinking_signature!(state[:current_thinking], ev.signature)

    elseif ev isa LlmThinkingStop
        # Thinking is plain prose — no markdown parse. Just close the block.
        state[:current_thinking] = nothing

    elseif ev isa LlmRedactedThinkingBlock
        # Nothing streams; the opaque payload is all there is.
        push!(turn.parts, Cell(make_conversation_thinking_part(""; redacted = true, data = ev.data)))
    end
    nothing
end

# A delta adds its text at the end of the plain text of its part, which
# `LlmTextStart` made. The view of a plain text keeps each line that did not
# change, so it lays out the last line again and keeps the print of the others.
_append_text_delta!(part::ConversationPart, s::AbstractString) =
    _append_plain_text!(part.content::PrimitiveString, s)

_append_text_delta!(_, _) = nothing

# A thinking delta adds its text at the end of the thinking part, as
# `_append_text_delta!` does.
function _append_thinking_delta!(part::ConversationPart, s::AbstractString)
    c = part.content
    c isa ConversationThinking || return nothing
    _append_plain_text!(c.text::PrimitiveString, s)
end

_append_plain_text!(text::PrimitiveString, s::AbstractString) =
    (text.value = something(text.value, "") * s; nothing)

_append_thinking_delta!(_, _) = nothing

# A signature_delta carries the opaque signature near the end of the block.
function _set_thinking_signature!(part::ConversationPart, s::AbstractString)
    c = part.content
    c isa ConversationThinking || return nothing
    c.signature = String(s)
    nothing
end

_set_thinking_signature!(_, _) = nothing

function _replace_last_part!(turn::ConversationTurn, new_parts::Vector)
    # Drop the scratch part at the end, replace with new_parts.
    elems = getfield(turn.parts, :elements)[]
    !isempty(elems) && pop!(elems)
    for p in new_parts
        push!(elems, Cell(p))
    end
    getfield(turn.parts, :elements)[] = elems
    nothing
end

# ═══════════════════════════════════════════════════════════════════════
# Markdown → structured parts
# ═══════════════════════════════════════════════════════════════════════

# A fenced code block → a part whose content is the parsed domain document, with
# a graceful fallback to a Markdown code block when the language is unknown or
# won't parse.
function _code_part(lang::AbstractString, body::AbstractString)
    format = find_fence_file_format(lang)
    if format !== nothing
        doc = try
            parse_document_string(format, body)
        catch
            nothing
        end
        doc === nothing || return ConversationPart(doc)
    end
    _prose_part("```" * lang * "\n" * body * "\n```")
end

# A run of prose → one real markdown part, so headings / lists / **bold** /
# `code` / links become a genuine projectured document instead of flat text. It
# needs the markdown domain: with none loaded, or when the parse fails, the prose
# is a plain-text part.
_prose_part(s::AbstractString) = ConversationPart(make_prose_document(s))

"""
    parse_markdown_blocks(text::AbstractString) -> Vector{ConversationPart}

Split a completed assistant text block into conversation parts. Top-level fenced
code blocks are peeled out at the source level and handed to the natural-format
seam, so a ```julia / ```json / ```xml / ```yaml block becomes a live document of
that domain; every run of prose between and around the fences (headings, lists,
**bold**, `code`, links, …) goes the same way as markdown. So the assistant's
answer becomes a genuine projectured document rather than flat text.

**Each of those needs its domain loaded.** The seam answers for a language only
when the domain that owns it has registered a parser, and a language it cannot
place falls back to fenced text — the same fallback a block that fails to parse
already took. This module names no domain, so what an answer renders as is the
caller's choice of packages.

Nothing here throws: a malformed block never breaks the turn.
"""
function parse_markdown_blocks(text::AbstractString)
    out = Any[]
    lines = split(replace(String(text), "\r\n" => "\n", "\r" => "\n"), '\n')
    n = length(lines)
    prose = String[]
    # Flush the accumulated prose run as one MarkdownRoot part (blank runs drop).
    flush_prose! = function ()
        body = strip(join(prose, "\n"))
        empty!(prose)
        isempty(body) || push!(out, _prose_part(body))
    end
    i = 1
    while i <= n
        open = match(r"^[ \t]*```[ \t]*([^`]*)$", lines[i])
        if open !== nothing
            flush_prose!()
            lang = lowercase(strip(String(open.captures[1])))
            code = String[]
            i += 1
            while i <= n && match(r"^[ \t]*```[ \t]*$", lines[i]) === nothing
                push!(code, lines[i]); i += 1
            end
            i <= n && (i += 1)              # consume the closing fence
            push!(out, _code_part(lang, join(code, "\n")))
        else
            push!(prose, lines[i]); i += 1
        end
    end
    flush_prose!()
    # A wholly-blank block still yields one part so the turn is never partless.
    isempty(out) && push!(out, _prose_part(String(text)))
    out
end

# ═══════════════════════════════════════════════════════════════════════
# Assistant input event handling
# ═══════════════════════════════════════════════════════════════════════
# A key reaches the draft (`assistant.draft`, the message being composed) the way
# any key reaches a document: the split pane routes it to the pane the assistant's
# selection names, and the composer's chain answers it there. The panel only
# intercepts the composer's `ComposerSubmitOperation` (ENTER on a text typein) —
# which merely normalizes the draft — and turns it into a
# `SubmitDraftTurnOperation`, which pushes the draft into the conversation and
# launches a streaming turn.
function map_operation_backward(::AssistantToWidgetSplitPane,
                                iomap, op::ComposerSubmitOperation)
    iomap.input isa Assistant || return op
    SubmitDraftTurnOperation(iomap.input::Assistant)
end

# The composer's Escape stops the turn that runs, and reverts the draft at any
# other time.
function map_operation_backward(::AssistantToWidgetSplitPane, iomap, op::ComposerRevertOperation)
    a = iomap.input
    a isa Assistant && is_assistant_turn_running(a) ? CancelAssistantTurnOperation(a) : op
end

# ── the card ────────────────────────────────────────────────────────────
#
# A key that nothing below took reaches the card's reader as the raw event. While
# the assistant's selection is in its draft, the card hands the key to the
# composer's own table, which answers the composer's keys (`Return`, `Tab`,
# `Escape`); the text keys reach the draft through the containers. A card that
# is selected as a whole takes no key.

_is_draft_selected(a::Assistant) =
    (path = a.selection; path isa ConcreteReference && path.head == FieldReferenceStep("draft"))

read_gesture(::AssistantToWidgetCard, iomap, evt::KeyPress; answer = nothing) =
    answer === nothing ? ((a = iomap.input; a isa Assistant && _is_draft_selected(a) ?
        resolve_composer_host_operation(a, read_composer_gesture(a.draft, evt)) : nothing)) : nothing

# Escape stops the turn that runs. The composer's own Escape, which reverts the
# draft, answers at any other time.
function read_gesture(::AssistantToWidgetCard, iomap, evt::KeyDown; answer = nothing)
    answer === nothing || return nothing
    a = iomap.input
    a isa Assistant || return nothing
    evt.key === :escape && is_assistant_turn_running(a) && return CancelAssistantTurnOperation(a)
    _is_draft_selected(a) ? resolve_composer_host_operation(a, read_composer_gesture(a.draft, evt)) : nothing
end

# An operation made below, said onward. `resolve_composer_host_operation` turns
# the two the assistant owns into its own. An operation that carries a path — the
# text layer's edit of the draft, say — takes the default map of the kernel, which
# maps the path back through this card's `map_reference_backward`. One that
# carries none passes as it is.
function map_operation_backward(p::AssistantToWidgetCard, iomap, op::Operation)
    a = iomap.input
    a isa Assistant || return op
    resolved = resolve_composer_host_operation(a, op)
    resolved === op || return resolved
    mapped = invoke(map_operation_backward, Tuple{Projection, Any, Any}, p, iomap, op)
    (mapped === nothing && OperationModule.operation_reference(op) === nothing) ? op : mapped
end

# Fragment of `WorkflowModule` — the edits of a workflow: the operations that the
# view and the assistant make, and the verbs that the assistant calls.
#
# Each operation is a `ReplaceReferencedValueOperation` that carries the node it
# writes into, or a `CompoundOperation` of such writes, so it passes unchanged
# through every reader above the node, and a history inverts it as any other
# write.

# ── Operations ───────────────────────────────────────────────────────────

_make_journal_path() = Reference(FieldReferenceStep("journal"))

"""
    make_add_workflow_entry_operation(node, entry) -> Operation

Append `entry` to the journal of `node`.
"""
make_add_workflow_entry_operation(node, entry::WorkflowEntry) =
    make_insert_elements_operation(_make_journal_path(), length(node.journal) + 1, Any[entry];
                                   root = node)

"""
    make_workflow_entry(text; author = :person, kind = :comment, source = nothing,
                        time = get_workflow_time()) -> WorkflowEntry

A new entry that says `text`: a string becomes a `PrimitiveString`, and a
document stays as it is.
"""
make_workflow_entry(text; author::Symbol = :person, kind::Symbol = :comment, source = nothing,
                    time::AbstractString = get_workflow_time()) =
    WorkflowEntry(time = String(time), author = _check_author(author), kind = _check_kind(kind),
                  text = _make_text(text), source = source)

"""
    make_workflow_state_operation(node, state; author = :person, time = get_workflow_time())
        -> CompoundOperation

Give `node`, a step or an option, the state `state`, and write a `:state` entry
that names the state into its journal.
"""
function make_workflow_state_operation(node::Union{WorkflowStep, WorkflowOption}, state::Symbol;
                                       author::Symbol = :person,
                                       time::AbstractString = get_workflow_time())
    state in get_workflow_states(node) ||
        throw(ArgumentError("A " * string(nameof(typeof(node))) * " has no state :" * string(state) *
                            "; its states are " * join((":" * string(s) for s in get_workflow_states(node)), ", ") * "."))
    entry = make_workflow_entry(String(state); author, kind = :state, time)
    CompoundOperation(Any[ReplaceReferencedValueOperation(node, "state", state),
                          make_add_workflow_entry_operation(node, entry)])
end

make_workflow_state_operation(::WorkflowDecision, state::Symbol; keywords...) =
    throw(ArgumentError("A decision has no state; choose, reject or park one of its options."))

"""
    get_next_workflow_state(node) -> Symbol

The state after the state of `node`, in the order of `get_workflow_states`,
around the end.

Use it to know which state a press on the state of a step or an option moves it to.

# Example

    step_1 = WorkflowStep(title = PrimitiveString("Write the view"), state = :active)
    state_1 = get_next_workflow_state(step_1)

See also `get_workflow_states` and `change_workflow_state!`.

For the assistant.
"""
function get_next_workflow_state end

function get_next_workflow_state(node::Union{WorkflowStep, WorkflowOption})
    states = get_workflow_states(node)
    index = something(findfirst(==(node.state), states), 0)
    states[mod1(index + 1, length(states))]
end

get_next_workflow_state(node::ReferencedDocument) = get_next_workflow_state(get_document(node))

"""
    make_insert_workflow_node_operation(parent, index, child) -> Operation

Insert `child` among the children of `parent`, so that it is the child at the
1-based `index`. A decision takes an option; a step and an option take a step or
a decision.
"""
function make_insert_workflow_node_operation(parent, index::Integer, child)
    _check_child(parent, child)
    make_insert_elements_operation(Reference(FieldReferenceStep(String(_get_children_field(parent)))),
                                   index, Any[child]; root = parent)
end

"""
    make_delete_workflow_node_operation(parent, index) -> Operation

Remove the child at the 1-based `index` from the children of `parent`.
"""
make_delete_workflow_node_operation(parent, index::Integer) =
    make_delete_elements_operation(Reference(FieldReferenceStep(String(_get_children_field(parent)))),
                                   index; root = parent)

"""
    make_workflow_decision(question, options; chosen = 0, reason = "", author = :person,
                           time = get_workflow_time()) -> WorkflowDecision

A new decision that asks `question`, with one open option for each of `options`.
When `chosen` is the index of an option, that option is `:chosen` with `reason`,
and the journal of the decision holds a `:decision` entry that names it.
"""
function make_workflow_decision(question, options; chosen::Integer = 0, reason = "",
                                author::Symbol = :person,
                                time::AbstractString = get_workflow_time())
    made = Any[WorkflowOption(title = _make_text(option)) for option in options]
    0 <= chosen <= length(made) ||
        throw(ArgumentError("`chosen` is " * string(chosen) * ", and the decision has " *
                            string(length(made)) * " options."))
    journal = Any[]
    if chosen > 0
        made[chosen].state = :chosen
        made[chosen].reason = _make_reason(reason)
        push!(journal, make_workflow_entry(_describe_choice(made[chosen], reason);
                                           author, kind = :decision, time))
    end
    WorkflowDecision(question = _make_text(question), options = made, journal = journal)
end

"""
    make_choose_workflow_option_operation(decision, index; reason = nothing, author = :person,
                                          time = get_workflow_time()) -> CompoundOperation

Choose the option at the 1-based `index` of `decision`, for `reason`, and write a
`:decision` entry that names it into the journal of the decision. An option that
was chosen before becomes `:open`, because a decision has one chosen option; the
other options keep their states, and a person rejects or parks each of them.
`reason = nothing` keeps the reason that the option has.
"""
function make_choose_workflow_option_operation(decision::WorkflowDecision, index::Integer;
                                               reason = nothing, author::Symbol = :person,
                                               time::AbstractString = get_workflow_time())
    option = decision.options[index]
    entry = make_workflow_entry(_describe_choice(option, reason); author, kind = :decision, time)
    operations = Any[ReplaceReferencedValueOperation(option, "state", :chosen)]
    reason === nothing || push!(operations, ReplaceReferencedValueOperation(option, "reason", _make_reason(reason)))
    # A decision has one chosen option: the choice of another one opens the one
    # that was chosen, and the journal says which option the decision moved to.
    for other in decision.options
        other !== option && other.state === :chosen &&
            push!(operations, ReplaceReferencedValueOperation(other, "state", :open))
    end
    push!(operations, make_add_workflow_entry_operation(decision, entry))
    CompoundOperation(operations)
end

_describe_choice(option, reason) =
    (r = _get_plain_text(reason); isempty(r) ? "Chose " * option.title.value * "." :
                                               "Chose " * option.title.value * ": " * r)

_get_plain_text(text::AbstractString) = String(text)
_get_plain_text(text::PrimitiveString) = text.value
# A document of another domain, such as a Markdown page, as its own text, when its
# domain has a text form.
_get_plain_text(text::Document) =
    make_natural_projection(text, :string) === nothing ? "" : print_natural_text(text)
_get_plain_text(text) = ""

# The reason of an option is a text: a document of another domain gives its text.
_make_reason(reason) = PrimitiveString(_get_plain_text(reason))

_make_text(text::AbstractString) = PrimitiveString(String(text))
_make_text(text::Document) = text
_make_text(text) = PrimitiveString(string(text))

_check_author(author::Symbol) =
    author in WORKFLOW_ENTRY_AUTHORS ? author :
        throw(ArgumentError("An entry has no author :" * string(author) * "; its authors are :person and :assistant."))

_check_kind(kind::Symbol) =
    kind in WORKFLOW_ENTRY_KINDS ? kind :
        throw(ArgumentError("An entry has no kind :" * string(kind) * "; its kinds are " *
                            join((":" * string(k) for k in WORKFLOW_ENTRY_KINDS), ", ") * "."))

function _check_child(parent::WorkflowDecision, child)
    child isa WorkflowOption ||
        throw(ArgumentError("A decision holds options, and this is a " * string(nameof(typeof(child))) * "."))
    nothing
end

function _check_child(parent::Union{WorkflowStep, WorkflowOption}, child)
    child isa Union{WorkflowStep, WorkflowDecision} ||
        throw(ArgumentError("A step and an option hold steps and decisions, and this is a " *
                            string(nameof(typeof(child))) * "."))
    nothing
end

# ── The verbs of the assistant ───────────────────────────────────────────

#
# Each verb takes a node as a `ReferencedDocument`, makes the operation above, and
# lets the readers of the editor carry it from the node to the root, so the
# history of the tab that shows the workflow records it, as it records an edit of
# the person. A workflow that no view shows takes the operation directly.

# The operation as a change from the root of the editor's document; `nothing` when
# `node` is no part of a window that the editor printed.
function _find_workflow_change(editor, node, operation, description)
    node isa ReferencedDocument && editor isa Editor && editor.iomap !== nothing || return nothing
    rooted = find_rooted_operation(editor, get_reference(node), relative -> operation; description)
    rooted === nothing ? nothing : RootedOperation(rooted, description)
end

function _make_workflow_change(editor, node, operation, description, thing::String, verb)
    change = _find_workflow_change(editor, node, operation, description)
    change === nothing &&
        throw(ArgumentError("The " * thing * " is no part of a window that the editor printed, so no " *
                            "history can record a change of it; call `" * string(nameof(verb)) *
                            "`, which changes it at once."))
    change
end

function _evaluate_workflow_operation!(editor, node, operation, description)
    change = _find_workflow_change(editor, node, operation, description)
    evaluate_operation(editor, change === nothing ? operation : change)
end

"""
    record_workflow_decision!(node, question, options; chosen = 0, reason = "",
                              editor = get_evaluation_editor()) -> ReferencedDocument

Record a decision under the step or the option `node`: the question, its options,
and, when `chosen` is the index of one, the chosen option and the reason. Answer
the new decision. The entry of the decision says that you made it.

Use it to record a question with its options under a step or an option.

Use it at an important point of the work: when a question with more than one
answer is settled, or when the person must settle one. Record the options that
were rejected too, with `reject_workflow_option!`, so the record shows what was
tried. Do not record every turn.

# Example

    record_workflow_decision!(step, "How to store a workflow",
                              [".pdoc binary", ".pred with markers"];
                              chosen = 2, reason = "a reference into another file is durable")

See also `choose_workflow_option!`, `reject_workflow_option!`.

For the assistant.
"""
function record_workflow_decision! end

function record_workflow_decision!(node, question, options; chosen::Integer = 0, reason = "",
                                   editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "record_workflow_decision!") do
        operation, description, index = _make_record_workflow_decision(node, question, options; chosen, reason)
        _evaluate_workflow_operation!(editor, node, operation, description)
        _get_child(node, index)
    end
end

make_change(::typeof(record_workflow_decision!), node, question, options; chosen::Integer = 0,
            reason = "", editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        operation, description, _ = _make_record_workflow_decision(node, question, options; chosen, reason)
        _make_workflow_change(editor, node, operation, description, "node", record_workflow_decision!)
    end

# The operation, its description and the index of the new decision among the
# children of `node`.
function _make_record_workflow_decision(node, question, options; chosen, reason)
    parent = get_document(node)
    decision = make_workflow_decision(question, options; chosen, reason, author = :assistant)
    index = length(get_workflow_node_children(parent)) + 1
    (make_insert_workflow_node_operation(parent, index, decision),
     "Record the decision " * repr(_get_plain_text(question)), index)
end

"""
    choose_workflow_option!(decision, index; reason = nothing, editor = get_evaluation_editor())
        -> ReferencedDocument

Choose the option at the 1-based `index` of `decision`, for `reason`, and write a
`:decision` entry by you into the journal of the decision. An option that was
chosen before becomes `:open`. `reason = nothing` keeps the reason that the option
has. Answer the decision.

Use it to settle a decision with one of its options.

# Example

    choose_workflow_option!(decision_1, 2; reason = "it needs no new tool")

See also `reject_workflow_option!`, `record_workflow_decision!`.

For the assistant.
"""
function choose_workflow_option! end

function choose_workflow_option!(decision, index::Integer; reason = nothing,
                                 editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "choose_workflow_option!") do
        operation = _make_choose_workflow_option(decision, index; reason)
        _evaluate_workflow_operation!(editor, decision, operation, "Choose an option")
        decision
    end
end

make_change(::typeof(choose_workflow_option!), decision, index::Integer; reason = nothing,
            editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        operation = _make_choose_workflow_option(decision, index; reason)
        _make_workflow_change(editor, decision, operation, "Choose an option", "decision",
                              choose_workflow_option!)
    end

_make_choose_workflow_option(decision, index::Integer; reason) =
    make_choose_workflow_option_operation(get_document(decision), index; reason, author = :assistant)

"""
    reject_workflow_option!(decision, index; reason = nothing, editor = get_evaluation_editor())
        -> ReferencedDocument

Reject the option at the 1-based `index` of `decision`, for `reason`. The option
stays, with its steps and its reason, as the record of a branch that was tried.
`reason = nothing` keeps the reason that the option has. Answer the decision.

Use it to record that an option of a decision is not taken.

# Example

    reject_workflow_option!(decision_1, 1; reason = "no domain can add a tool")

See also `choose_workflow_option!`, `record_workflow_decision!`.

For the assistant.
"""
function reject_workflow_option! end

function reject_workflow_option!(decision, index::Integer; reason = nothing,
                                 editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "reject_workflow_option!") do
        operation = _make_reject_workflow_option(decision, index; reason)
        _evaluate_workflow_operation!(editor, decision, operation, "Reject an option")
        decision
    end
end

make_change(::typeof(reject_workflow_option!), decision, index::Integer; reason = nothing,
            editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        operation = _make_reject_workflow_option(decision, index; reason)
        _make_workflow_change(editor, decision, operation, "Reject an option", "decision",
                              reject_workflow_option!)
    end

function _make_reject_workflow_option(decision, index::Integer; reason)
    option = get_document(decision).options[index]
    operations = Any[make_workflow_state_operation(option, :rejected; author = :assistant)]
    reason === nothing || push!(operations, ReplaceReferencedValueOperation(option, "reason", _make_reason(reason)))
    CompoundOperation(operations)
end

"""
    add_workflow_entry!(node, text; kind = :comment, source = nothing,
                        editor = get_evaluation_editor()) -> ReferencedDocument

Write an entry by you into the journal of `node`: a step, a decision or an
option. `text` is a string or a document, such as a Markdown page. `kind` is
`:comment`, `:decision` or `:link`; `source` is the document the entry comes
from, such as a turn of the conversation. Answer `node`.

Use it to write a finding or a link into the journal of a node.

Use it for a fact that the work needs later: a finding, a constraint, a result,
a link to a document. Do not record every turn.

# Example

    add_workflow_entry!(step_1, "The view embeds an element through the renderer."; kind = :comment)

See also `add_element!`, `collect_workflow_entries`.

For the assistant.
"""
function add_workflow_entry! end

function add_workflow_entry!(node, text; kind::Symbol = :comment, source = nothing,
                             editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "add_workflow_entry!") do
        _evaluate_workflow_operation!(editor, node, _make_add_workflow_entry(node, text; kind, source),
                                      "Add an entry")
        node
    end
end

make_change(::typeof(add_workflow_entry!), node, text; kind::Symbol = :comment, source = nothing,
            editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        _make_workflow_change(editor, node, _make_add_workflow_entry(node, text; kind, source),
                              "Add an entry", "node", add_workflow_entry!)
    end

function _make_add_workflow_entry(node, text; kind, source)
    entry = make_workflow_entry(text; author = :assistant, kind, source)
    make_add_workflow_entry_operation(get_document(node), entry)
end

"""
    start_workflow!(title; steps = String[], editor = get_evaluation_editor()) -> ReferencedDocument

Make a new workflow whose goal is `title`, with one open step for each entry of
`steps`, in order; open it in a tab and add it to the explorer. Answer the
workflow as the part of the window that the tab shows, which every other verb
takes.

The tab opens above the conversation of the assistant that calls: the group of
the conversation, which `pane_group_to_avoid` names, becomes a split with the
workflow on top, a third of the height, and the conversation below. A second
workflow joins the tab group on top. A window with no conversation opens the tab
as `open_pane!` places any pane.

Use it to open a workflow at the start of work of several stages, before the first
of them, so the person sees the stages ahead and the one that runs: a study, a port, a release.
Keep the steps at the level of the stages; mark each `:active` when it starts and
`:done` when it ends, and add to it what it made with `add_element!`.

# Example

    plan_1 = start_workflow!("A study of the Aloha sample";
                             steps = ["Read the model", "Run the sweep", "Answer the question"])

See also `add_workflow_step!`, `change_workflow_state!`, `add_element!`.

For the assistant.
"""
function start_workflow! end

function start_workflow!(title; steps::AbstractVector = String[], editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "start_workflow!") do
        root = WorkflowStep(title = _make_text(title), state = :active)
        for step in steps
            push!(root.children, WorkflowStep(title = _make_text(step)))
        end
        evaluate_operation(editor, AddExplorerEntryOperation(root))
        get_edited_document(_open_workflow_pane!(editor, root))
    end
end

# The tab of `root` above the conversation: in the group of workflows that sits
# over it, else in a new group that takes the top third of the conversation's
# place. Without a conversation, the placement of `open_pane!`. The tab shows the
# page of the workflow (`make_document_view`), which scrolls it.
function _open_workflow_pane!(editor, root::WorkflowStep)
    page = follow_content_selection!(make_document_view(root))
    tree = get_window_tree(; editor)
    conversation = pane_group_to_avoid(tree)
    conversation === nothing && return open_pane!(page; editor)
    parent = get_pane_parent(tree, conversation)
    if parent !== nothing
        owner, index = parent
        if owner isa PaneSplit && owner.orientation === :horizontal && index > 1
            above = owner.elements[index - 1]
            if above isa PaneGroup && !isempty(above.tabs) &&
               all(tab -> get_edited_document(tab.content) isa WorkflowStep, above.tabs)
                return open_pane!(page; group = above, editor)
            end
        end
    end
    title = get_document_title(root)
    name = title === nothing ? "Workflow" : String(title)
    group = PaneGroup(PaneTab[PaneTab(name, page)])
    reference = first(search_references(editor.document, node -> node === conversation;
                                        walk = DocumentWalk(; descend = is_pane_search_step)))
    replace_referenced_value!(reference,
        PaneSplit(:horizontal, Any[group, conversation]; weights = [1 / 3, 2 / 3]); editor)
    find_pane(name; editor)
end

"""
    add_workflow_step!(node, title; editor = get_evaluation_editor()) -> ReferencedDocument

Add an open step that says `title` after the last child of `node`, a step or an
option. Answer the new step.

Use it to add a sub-step to a step or to an option.

# Example

    step_2 = add_workflow_step!(step_1, "Write the view")

See also `change_workflow_state!`, `record_workflow_decision!`.

For the assistant.
"""
function add_workflow_step! end

function add_workflow_step!(node, title; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "add_workflow_step!") do
        operation, description, index = _make_add_workflow_step(node, title)
        _evaluate_workflow_operation!(editor, node, operation, description)
        _get_child(node, index)
    end
end

make_change(::typeof(add_workflow_step!), node, title; editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        operation, description, _ = _make_add_workflow_step(node, title)
        _make_workflow_change(editor, node, operation, description, "node", add_workflow_step!)
    end

# The operation, its description and the index of the new step among the children
# of `node`.
function _make_add_workflow_step(node, title)
    parent = get_document(node)
    index = length(get_workflow_node_children(parent)) + 1
    (make_insert_workflow_node_operation(parent, index, WorkflowStep(title = _make_text(title))),
     "Add the step " * repr(_get_plain_text(title)), index)
end

"""
    change_workflow_state!(node, state; editor = get_evaluation_editor()) -> ReferencedDocument

Give the step or the option `node` the state `state`, and write a `:state` entry
by you that names it. A step is `:open`, `:active`, `:done` or `:dropped`; an
option is `:open`, `:chosen`, `:rejected` or `:parked`. Answer `node`.

Use it when a step starts, when it is done, or when it is dropped.

Use it to mark a step or an option as active, done, dropped or parked.

# Example

    change_workflow_state!(step_1, :done)

See also `add_workflow_step!`, `choose_workflow_option!`.

For the assistant.
"""
function change_workflow_state! end

function change_workflow_state!(node, state::Symbol; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "change_workflow_state!") do
        _evaluate_workflow_operation!(editor, node, _make_change_workflow_state(node, state),
                                      "Change the state to :" * string(state))
        node
    end
end

make_change(::typeof(change_workflow_state!), node, state::Symbol; editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        _make_workflow_change(editor, node, _make_change_workflow_state(node, state),
                              "Change the state to :" * string(state), "node", change_workflow_state!)
    end

_make_change_workflow_state(node, state::Symbol) =
    make_workflow_state_operation(get_document(node), state; author = :assistant)

# The child at `index` of `node`, as a `ReferencedDocument` when `node` is one.
function _get_child(node::ReferencedDocument, index::Integer)
    field = _get_children_field(get_document(node))
    getproperty(node, field)[index]
end
_get_child(node, index::Integer) = get_workflow_node_children(node)[index]

# ── Reading ──────────────────────────────────────────────────────────────

"""
    collect_workflow_entries(workflow; author = nothing, kind = nothing, text = "")
        -> Vector{Pair}

Every entry of the tree under `workflow`, the oldest first, as `node => entry`.
`author` and `kind` keep only the entries of that author or kind; `text` keeps
only the entries whose text holds it, without regard to case.

Use it to read what was decided and found before you continue a workflow.

# Example

    entries_1 = collect_workflow_entries(workflow_1; kind = :decision)

See also `add_workflow_entry!`, `WorkflowJournal`.

For the assistant.
"""
function collect_workflow_entries end

function collect_workflow_entries(workflow; author::Union{Nothing, Symbol} = nothing,
                                  kind::Union{Nothing, Symbol} = nothing, text::AbstractString = "")
    found = Pair{Any, WorkflowEntry}[]
    _collect_entries!(found, get_document(workflow))
    needle = lowercase(String(text))
    filter!(found) do (_, entry)
        (author === nothing || entry.author === author) &&
        (kind === nothing || entry.kind === kind) &&
        (isempty(needle) || occursin(needle, lowercase(_get_entry_text(entry))))
    end
    sort!(found; by = pair -> last(pair).time)
end

function _collect_entries!(found, node)
    is_workflow_node(node) || return found
    for entry in node.journal
        push!(found, node => entry)
    end
    for child in get_workflow_node_children(node)
        _collect_entries!(found, child)
    end
    found
end

_get_entry_text(entry::WorkflowEntry) = _get_plain_text(entry.text)

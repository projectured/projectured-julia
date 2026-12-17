# Fragment of `AssistantModule` — the list of the open assistants of the session:
# one document that the Assistants pane shows, whose rows compute from a source
# that reads the tabs of a window, with the sessions that the external agent of
# the window keeps below them, and the wrapper of `build_editor` that links the
# list to the window.

"""
    AssistantList()

The assistants that are open in the session, as one document: `assistants`
computes them from `source`, a function that answers them in the order of the
rows, or `nothing` while nothing linked the list
([`link_assistant_list!`](@ref)). The link gives a source that reads the tabs of
a window, so a tab that opens, closes or comes back with an undo changes the
rows, and an edit inside an assistant does not compute them again. `selected` is the assistant whose detail the pane shows, or `nothing`.
`opener` is what Show does, `opener(editor, assistant)`, or `nothing` while
nothing linked the list.

`stored_sessions` are the sessions that the external agent of the window keeps,
each an `AgentSessionInfo`, the newest first, as the last read of
[`read_stored_assistant_sessions!`](@ref) gave them; the pane shows each one that
no open assistant keeps below the open assistants. `factory` makes an assistant
of the window from the editor, `factory(editor)`, as the toolbar does, or is
`nothing`: the read takes the agent of such an assistant, and Show on a stored
session opens a new one that keeps that session. `connection` is the connection
of the read to the agent, which the list keeps for the next read and the unlink
stops. The three are live state, as the rows are.

Every list that a person opens in a window of an editor is the list of the
session of that editor ([`get_session_assistant_list`](@ref)): the toolbar, a
name typed into an empty tab and the load of a file all give it. The wrapper
`assistant_list`, which is off by default, gives the editor that list; in an
editor with no such list, each of them is an error.

The list is opaque to the walk of the documents (`is_walk_opaque`). Its rows are
the assistants of the tabs, which the walk reaches there, and its source and its
opener are functions, which are no documents.

# Example

    list = get_session_assistant_list(; editor)
    [compute_assistant_overview_title(a) for a in list.assistants]
"""
@document struct AssistantList <: Document
    assistants::Any
    selected::Any
    source::Any
    opener::Any
    stored_sessions::Any
    factory::Any
    connection::Any
end

# The rows are a `CellVector`, a document, so the selection of the list goes down
# through a row into the description or the comment of its assistant.
function AssistantList()
    # The last cell is the selection of the document.
    list = AssistantList(Cell(CellVector{Assistant}(Assistant[])), Cell(nothing), Cell(nothing), Cell(nothing),
                         Cell(AgentSessionInfo[]), Cell(nothing), Cell(nothing), Cell(nothing))
    set_cell_computation!(getfield(list, :assistants), () -> begin
        source = getfield(list, :source)[]
        CellVector{Assistant}(source === nothing ? Assistant[] : collect(Assistant, source()))
    end)
    list
end

get_document_title(::AssistantList) = "Assistants"
get_insertion_aliases(::Type{AssistantList}) = ["assistants"]

# The list is a tool pane of the session: a paste does not replace it, and a
# duplicate would be the same list.
accepts_pasted_document(::AssistantList) = false
has_document_duplicate(::AssistantList) = false
is_walk_opaque(::AssistantList) = true

# In a tree the list has a node for each assistant, and an assistant has its work
# and its conversation below it: its subagents, its background tasks, then the
# turns of its conversation.
get_tree_children_steps(::AssistantList) = ((FieldReferenceStep("assistants"),),)
get_tree_children_steps(::Assistant) =
    ((FieldReferenceStep("agent_work"), FieldReferenceStep("subagents")),
     (FieldReferenceStep("agent_work"), FieldReferenceStep("background_tasks")),
     (FieldReferenceStep("conversation"), FieldReferenceStep("turns")))

# The list says how many of its assistants work, and how many wait for the person.
function get_document_decoration(list::AssistantList)
    assistants = collect(list.assistants)
    working = count(a -> a.status === :streaming, assistants)
    waiting = count(a -> !isempty(collect_open_assistant_requests(a)), assistants)
    conditions = DocumentCondition[]
    working > 0 && push!(conditions, DocumentCondition(:running))
    waiting > 0 && push!(conditions, DocumentCondition(:waiting; count = waiting))
    counts = working == 0 ? DocumentCount[] : [DocumentCount(string(working, " working"); role = :accent)]
    DocumentDecoration(; icon = :chats, conditions, counts,
                       tooltip = () -> TooltipNote(; title = "Assistants", text = "Every assistant conversation of this window.",
                                                   facts = ["Assistants" => string(length(assistants)),
                                                            "Working" => string(working),
                                                            "Waiting" => string(waiting)]))
end

# The number of a new assistant in the window of `editor`: the lowest that no
# assistant in a tab of that window has. With no editor, or an editor that shows no
# window, 1. The read of the tabs records no reader, so a computation that makes an
# assistant does not compute again when a tab opens.
function _compute_assistant_number(editor)
    editor isa Editor || return 1
    tree = try
        get_window_tree(getfield(editor, :document))
    catch
        nothing
    end
    tree isa PaneTree ? _compute_assistant_number(tree) : 1
end

function _compute_assistant_number(tree::PaneTree)
    taken = run_without_cell_tracking(() -> Set(a.number for a in collect_pane_tab_contents(tree, Assistant)))
    number = 1
    while number in taken
        number += 1
    end
    number
end

"""
    get_session_assistant_list(; editor = find_evaluation_editor()) -> AssistantList

The list of the open assistants of the session of `editor`: by default the editor
of the evaluation, or of the loop that runs the calling code. Each editor has its
own, a part of the editor that the wrapper `assistant_list` gives. With no editor,
such as while a file loads before its window exists, a new list, which nothing
keeps and no window links. An editor with no such list is an error.

Use it to read the assistants that the window holds open.

# Example

    list_1 = get_session_assistant_list()

See also `describe_assistant_activity` and `collect_pane_tab_contents`.

For the assistant.
"""
function get_session_assistant_list end

function get_session_assistant_list(; editor = find_evaluation_editor())
    editor === nothing ? AssistantList() : get_editor_part(editor, AssistantList)
end

make_insertion_document(::Type{AssistantList}) = get_session_assistant_list()
is_explorer_entry_type(::Type{AssistantList}) = true
is_session_explorer_entry_type(::Type{AssistantList}) = true

# A file keeps that a tab shows the list, not the rows, which belong to a session.
# A file that loads before its window exists gives a new list, which the window
# makes the list of its session.
pred_arguments(::AssistantList) = (), Pair{Symbol,Any}[]
make_pred_document(::Type{<:AssistantList}, positional, keywords) = get_session_assistant_list()

"""
    set_assistant_list_source!(list, source) -> list

Say where the open assistants come from: `source()` answers them, in the order
of the rows. [`link_assistant_list!`](@ref) gives a source that reads the tabs of
a window, with `collect_pane_tab_contents`. A source that reads cells makes the rows
follow those cells. `nothing` empties the list.
"""
function set_assistant_list_source!(list::AssistantList, source)
    list.source = source
    list
end

"""
    set_assistant_list_opener!(list, action) -> list

Say what Show does: `action(editor, assistant)` puts the tab of `assistant` on
the screen of the editor that evaluates the press. [`link_assistant_list!`](@ref)
gives an action that focuses the tab that shows the assistant, or opens it again. It
captures no editor, because no document stores one.
"""
function set_assistant_list_opener!(list::AssistantList, action)
    list.opener = action
    list
end

"""
    open_assistant_tab!(editor, list, assistant)

Put the tab of `assistant` on the screen of `editor`, as the opener of the list
says; `nothing` when the list has no opener.
"""
function open_assistant_tab!(editor, list::AssistantList, assistant::Assistant)
    action = list.opener
    action === nothing ? nothing : action(editor, assistant)
end

"""
    set_assistant_list_factory!(list, factory) -> list

Say how the list makes an assistant of its window: `factory(editor)` answers a
new one, as the toolbar makes it. The wrapper `assistant_list` gives the factory
of the `shell` wrapper. `nothing` makes no assistant, so the list reads no
stored session.
"""
function set_assistant_list_factory!(list::AssistantList, factory)
    list.factory = factory
    list
end

"""
    find_stored_assistant_sessions(list) -> Vector{AgentSessionInfo}

The stored sessions that the pane of `list` shows: each of `stored_sessions`
whose id no open assistant of the list keeps, so a stored session whose tab
opened shows only as the open assistant.
"""
function find_stored_assistant_sessions(list::AssistantList)
    kept = Set(a.agent_session_id for a in list.assistants if !isempty(a.agent_session_id))
    AgentSessionInfo[session for session in list.stored_sessions if !(session.id in kept)]
end

"""
    read_stored_assistant_sessions!(editor, list)

Read the sessions that the external agent of the window keeps into
`stored_sessions` of `list`, on a task of its own. The agent is the one of an
assistant that the factory of the list makes, with its command and the `_meta`
of its sessions, through the connection of the list, which the first read makes.
A list with no factory, or whose factory makes an assistant of a backend that is
not `:acp`, reads none. A read that fails keeps the rows as they are, and a
warning says why. The acquire of the list and its button "Refresh" call it.
"""
function read_stored_assistant_sessions!(editor, list::AssistantList)
    list.factory === nothing && return nothing
    _start_agent_task(editor) do
        connection = run_on_editor_task!(() -> _get_stored_session_connection!(editor, list), editor)
        connection === nothing && return nothing
        sessions = try
            Base.invokelatest(start_agent_connection!, connection)
            Base.invokelatest(list_agent_sessions, connection)
        catch exception
            is_fault_exception(exception) || rethrow()
            @warn "The agent did not list the sessions that it keeps." exception
            return nothing
        end
        run_on_editor_task!(() -> (list.stored_sessions = sessions; nothing), editor; wait = false)
        nothing
    end
    nothing
end

# The connection of the reads of `list`: the one that it keeps, else a new one to
# the agent of an assistant of its factory, or `nothing` when that assistant has
# no external agent.
function _get_stored_session_connection!(editor, list::AssistantList)
    list.connection === nothing || return list.connection
    factory = list.factory
    factory === nothing && return nothing
    model = factory(editor)
    (model isa Assistant && model.backend === :acp) || return nothing
    :acp in Base.invokelatest(get_agent_connection_names) || return nothing
    list.connection = Base.invokelatest(make_agent_connection, :acp; command = Base.shell_split(model.agent_command),
                                        directory = pwd(), session_meta = model.agent_session_meta)
end

"""
    open_stored_assistant_session!(editor, list, session::AgentSessionInfo)

Show on a stored session: a new assistant with the settings of an assistant of
the factory of `list` and no turn keeps `session`, and the opener of the list
puts its tab on the screen. The acquire of the tab loads the session from the
agent, with its history. The assistant of the factory stays as it is, because a
factory can answer the same assistant each time. With no factory it does
nothing.
"""
function open_stored_assistant_session!(editor, list::AssistantList, session::AgentSessionInfo)
    factory = list.factory
    factory === nothing && return nothing
    model = factory(editor)
    model isa Assistant || return nothing
    a = Assistant(; backend = model.backend, model = model.model, system = model.system, context = model.context,
                  agent_command = model.agent_command, agent_session_meta = model.agent_session_meta,
                  agent_mode = model.agent_mode, max_rounds = model.max_rounds,
                  number = _compute_assistant_number(editor), agent_session_id = session.id,
                  agent_session_directory = session.directory, agent_title = something(session.title, ""))
    open_assistant_tab!(editor, list, a)
end

# The open of the pane of the list reads the stored sessions.
acquire_document!(editor, list::AssistantList) = read_stored_assistant_sessions!(editor, list)

"""
    select_assistant!(list, assistant) -> list

Show the detail of `assistant` in the pane of `list`; `nothing` shows none.
"""
function select_assistant!(list::AssistantList, assistant)
    list.selected = assistant
    list
end

# ── The list of a window, as a wrapper of `build_editor` ─────────────────────

"""
    link_assistant_list!(list, tree) -> list

Make the Assistants pane of `list` show the assistants of the tabs of `tree`, and
make its Show focus the tab of an assistant, or open it again. The wrapper
`assistant_list` links the list of the session of its editor to the pane tree of
its window, and every other list that a tab of the tree holds.
"""
function link_assistant_list!(list::AssistantList, tree::PaneTree)
    set_assistant_list_source!(list, () -> collect_pane_tab_contents(tree, Assistant))
    set_assistant_list_opener!(list, _show_and_focus_assistant!)
end

# What a press of Show does: the tab of `assistant`, or a new one, comes to the
# front, and as a press of the person it also takes the focus.
function _show_and_focus_assistant!(editor, assistant::Assistant)
    show_document!(assistant; title = get_document_title(assistant), editor)
    found = search_references(editor.document,
                              node -> node isa PaneTab &&
                                      PaneModule.find_pane_tab_layer(node, layer -> layer === assistant) !== nothing;
                              walk = DocumentWalk(; descend = is_pane_search_step))
    isempty(found) || focus_pane!(first(found); editor)
    nothing
end

"""
    unlink_assistant_list!(list) -> list

Undo [`link_assistant_list!`](@ref): the list reads no tabs, its Show does
nothing, it shows no detail and no stored session, and the connection of its
reads stops, so it holds no document of a closed window and no agent.
"""
function unlink_assistant_list!(list::AssistantList)
    set_assistant_list_source!(list, nothing)
    set_assistant_list_opener!(list, nothing)
    set_assistant_list_factory!(list, nothing)
    connection = list.connection
    list.connection = nothing
    list.stored_sessions = AgentSessionInfo[]
    connection === nothing || errormonitor(@async try
        Base.invokelatest(stop_agent_connection!, connection)
    catch exception
        @warn "The agent of the Assistants pane did not stop." exception
    end)
    select_assistant!(list, nothing)
end

"""
    assistant_list = true

The wrapper of `build_editor` that links the Assistants pane to the tabs of the
window. It gives the editor the list of its session as a part
([`get_session_assistant_list`](@ref)): the first list that a tab of the pane tree
holds, which a file gave before the editor existed, or a new one. A start step
links every list that a tab holds, and the list of the session.
Each list gets the factory of assistants of the `shell` wrapper, so it lists
the sessions that the agent of those assistants keeps. A stop step unlinks them,
so no list holds a document of a closed window. While it
is on, the `shell` wrapper puts the button of the pane on the toolbar. It is off
by default, and the window needs a pane tree: the root that the caller gives, or
the one that the `tabs` wrapper makes.
"""
function wrap_editor!(::Val{:assistant_list}, layer::Symbol, argument, parts::EditorParts)
    tree = get_window_tree(parts.document)
    shown = collect_pane_tab_contents(tree, AssistantList)
    session = add_editor_part!(parts, isempty(shown) ? AssistantList() : first(shown))
    lists = AssistantList[]
    shell = get(parts.arguments, :shell, nothing)
    factory = shell isa NamedTuple ? get(shell, :assistant, nothing) : nothing
    push!(parts.start_steps, editor -> (append!(lists, _link_session_assistant_lists!(editor, tree, shown,
                                                                                      session, factory));
                                        nothing))
    push!(parts.stop_steps, _ -> (foreach(unlink_assistant_list!, lists); nothing))
    parts
end

get_wrapper_layers(::Val{:assistant_list}) = (:screen => 40,)

# Link `shown`, the assistant lists that a tab of `tree` shows, and `session`, the
# list of the session of `editor`. A list that a tab shows reads its stored
# sessions now, because it has its factory only from here. Answer the lists, for
# the unlink.
function _link_session_assistant_lists!(editor::Editor, tree::PaneTree, shown, session::AssistantList,
                                        factory)
    lists = copy(shown)
    any(list -> list === session, lists) || push!(lists, session)
    foreach(lists) do list
        link_assistant_list!(list, tree)
        set_assistant_list_factory!(list, factory)
    end
    foreach(list -> read_stored_assistant_sessions!(editor, list), shown)
    lists
end

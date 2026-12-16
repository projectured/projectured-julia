# A group of tasks on the screen: the document that the pane of a group holds.
# It holds the `TaskGroup`, it writes what each task says into that task's own
# document, and it answers the questions that a pane asks of the whole group:
# how many are done, what each ended with, how far the group has come, and what
# to run again. Nothing here reads a `Cell` outside a projection, and nothing
# here starts a process on its own: a pane calls `start_task_group_document!`,
# and the tasks report back into the documents that the pane already shows.

"""
    TaskGroupDocument

A group of tasks as one document: what was started, how far each task has
got, and what it ended with.

Use it to hold what a person or a client asked to run. It is what the pane of a
group shows, and what the verbs that start, stop and repeat a group act on. One
entry stands for one task, in the order the group was made.

# Example

    group_1 = find_task_group("T3")
    group_1 isa TaskGroupDocument
    tasks_1 = search_documents(group_1, part -> part isa TaskDocument)

See also `find_task_group`, `list_task_groups`, `TaskDocument` and `TaskGroupList`.

# Fields
- `title::String` — what the pane is called, such as the words that chose the
  tasks, or the name of the group.
- `description::String` — the words that chose the tasks, such as the selection
  of a run, or an empty string. The summary card shows it beside the number of
  jobs.
- `jobs::Int` — how many tasks go at once.
- `status::Symbol` — `:pending`, `:running`, `:stopping` or `:finished`.
- `tasks::CellVector` — one [`TaskDocument`](@ref) for each task, in the order
  the group was made. The order never changes, so a run again adds an execution
  to an entry and renumbers nothing.
- `group` — the native `TaskGroup`: its name and its action, its codes, and the
  execution of each task once it starts; a start, a stop and a run again act on
  it.
- `shadow` — the shadow of the group ([`make_task_group_shadow`](@ref)), which
  the slot of each task syncs after the task: its summary, and its counts, the
  parts of the summary that change only when a task starts or ends
  ([`get_task_group_document_summary`](@ref),
  [`get_task_group_document_counts`](@ref)).
- `identifier::String` — `T1`, `T2`, …: the name of the group that never
  changes, whatever the title becomes.
- `selected::Int` — the task the detail of the pane shows, `-1` for the
  preparation of the group, or 0 for none. A press on a row of the table writes
  it, and the table marks the row of that task.
- `anchor::Int` — the task whose row is at the head of the list of rows of the
  table of the pane. When the choice of rows does not show that task, the head is
  the first row after it. It is view state: a scroll far from the head moves it
  to the task at the top, and the list starts again from there.
- `row_filter` — which rows the pane shows: `"all"`, `"running"` or
  `"unexpected"`, as a `PrimitiveString` that the choice of the pane writes.
- `preparation` — the document of the preparation of the group: a
  `TaskGroupDocument` when it is a group, a [`TaskDocument`](@ref) when it is
  one task, or `nothing` when the group has none.
- `shown` — the tasks that `row_filter` shows, in the order of the group: the
  `tasks` collection itself for `"all"`, else a collection of the task documents
  that the choice keeps. The source of the roster of `table`.
- `table` — an `ArrangementDocument` around a [`Roster`](@ref) of the tasks in
  `shown`, which the pane draws as its table. The roster marks the task at
  `selected`, and starts its list at the task of `anchor`.
- `is_detail_alone::Bool` — whether the pane shows the detail of the selected task
  alone, in the whole place of the table and the split. Return on the table sets
  it, and Escape clears it. While it is set, Up and Down select the previous or
  the next task in the order of the table.
- `started_by` — who started the group, a [`WorkStarter`](@ref) that its first
  start records: the person, an assistant and its tool call, or a client over MCP;
  `nothing` before the start and for an inner group, whose outer group records it.

For the assistant.
"""
@document struct TaskGroupDocument <: Document
    title::String
    description::String
    jobs::Int
    status::Symbol
    tasks::CellVector
    group::Any
    shadow::Any
    identifier::String
    selected::Int
    anchor::Int
    row_filter::Any
    preparation::Any
    shown::Any
    table::Any
    is_detail_alone::Bool
    started_by::Any
end

const _TASK_GROUP_COUNT = Threads.Atomic{Int}(0)

"""
    make_task_group_identifier() -> String

A new identifier for a group: `T1`, `T2`, … in the order the groups of a session
are made.
"""
make_task_group_identifier() = "T" * string(Threads.atomic_add!(_TASK_GROUP_COUNT, 1) + 1)

"""The engine `TaskGroup` the document holds."""
get_task_group(doc::TaskGroupDocument) = getfield(doc, :group)[]

# A group is called by its title.
get_document_title(doc::TaskGroupDocument) = getfield(doc, :title)[]

# The facet of a group in a roster of tasks, which the tasks reach as `within.kind`:
# the name of the group, which the list of groups shows as its kind.
get_item_facets(::Type{TaskGroupDocument}) = [
    "kind" => "the kind of the group, its name, such as smoke test or fingerprint test",
    "state" => "the word of the state of the group: not started, running, stopping, cancelled, or the worst code " *
               "that its tasks ended with",
    "counts" => "the count of each code that its tasks ended with, and of the tasks that run and wait, in a line",
    "progress" => "the fraction of the tasks of the group that ended, between 0 and 1",
    "elapsed" => "the time in seconds from the start of the group, or nothing before it"]
compute_item_facet(doc::TaskGroupDocument, ::Val{:kind}) = get_task_group(doc).name
compute_item_facet(doc::TaskGroupDocument, ::Val{:state}) = first(_get_group_state_role(doc, get_task_group(doc)))
compute_item_facet(doc::TaskGroupDocument, ::Val{:counts}) = _format_group_counts(get_task_group_document_counts(doc))
compute_item_facet(doc::TaskGroupDocument, ::Val{:progress}) = get_task_group_document_summary(doc).progress
compute_item_facet(doc::TaskGroupDocument, ::Val{:elapsed}) = get_task_group_document_summary(doc).elapsed

# A group holds its task documents in its tasks and its preparation; its model and
# its shadow hold the task values, which hold no task document.
is_task_search_field(parent::TaskGroupDocument, name) = name === :tasks || name === :preparation

"""The `TaskGroupSummary` of the group at the last sync of its shadow."""
get_task_group_document_summary(doc::TaskGroupDocument) = getfield(doc, :shadow)[].summary

"""The counts of the summary of the group at the last sync of its shadow
([`get_task_group_counts`](@ref))."""
get_task_group_document_counts(doc::TaskGroupDocument) = getfield(doc, :shadow)[].counts

"""
    wrap_task_group_document(group; title = group.name, description = "",
                             identifier = make_task_group_identifier())

Wrap a `TaskGroup` as a document, with one [`TaskDocument`](@ref) for each of
its tasks. `description` is the words that chose the tasks. Nothing runs yet.
"""
function wrap_task_group_document(group::TaskGroup; title::AbstractString = group.name,
                                  description::AbstractString = "",
                                  identifier::AbstractString = make_task_group_identifier())
    documents = TaskDocument[TaskDocument(task) for task in group.tasks]
    # An inner group is a document of its own, which its task holds, named by its
    # place in the group.
    for (index, task) in enumerate(group.tasks)
        task isa TaskGroup || continue
        set_cell_value!(getfield(documents[index], :inner_group),
                        wrap_task_group_document(task; title = task.name, identifier = string(identifier, ".", index)))
    end
    # The preparation has the place 0, before the first task.
    preparation = group.preparation === nothing ? nothing :
                  group.preparation isa TaskGroup ?
                      wrap_task_group_document(group.preparation; title = group.preparation.name,
                                               identifier = string(identifier, ".0")) :
                      TaskDocument(group.preparation)
    doc = TaskGroupDocument(Cell(String(title)), Cell(String(description)), Cell(group.jobs), Cell(:pending),
                            CellVector(Cell[Cell(d) for d in documents]),
                            Cell(group), Cell(make_task_group_shadow(group)),
                            Cell(String(identifier)), Cell(0), Cell(1),
                            Cell(PrimitiveString("all")), Cell(preparation), Cell(nothing), Cell(nothing),
                            Cell(false), Cell(nothing))
    _make_task_group_table!(doc)
    # Each task knows its group and its place, so its page acts through the group.
    for (index, document) in enumerate(documents)
        getfield(document, :group)[][] = (doc, index)
    end
    doc
end

# A file keeps the group, its title, its description and its count of jobs, and not
# its run, its rows or its view. A load wraps the group again, not started, with a new
# identifier, and the group joins the task list of the session at its first start.
pred_arguments(doc::TaskGroupDocument) =
    ((get_task_group(doc),), Pair{Symbol,Any}[:title => getfield(doc, :title)[],
                                              :description => getfield(doc, :description)[],
                                              :jobs => getfield(doc, :jobs)[]])

function make_pred_document(::Type{<:TaskGroupDocument}, positional, keywords)
    options = Dict{Symbol,Any}(keywords)
    doc = wrap_task_group_document(only(positional); title = options[:title], description = options[:description])
    set_cell_value!(getfield(doc, :jobs), options[:jobs])
    doc
end

"""
    find_task_group_document(doc, index) -> TaskGroupDocument or nothing

The document of task `index` of the group when that task is a group itself, or
`nothing` when it is not, or when the group has no task `index`. The task
document holds it (`inner_group`), so it has the path `tasks[index].inner_group`.
"""
function find_task_group_document(doc::TaskGroupDocument, index::Integer)
    documents = getfield(doc, :tasks)[]
    1 <= index <= length(documents) || return nothing
    getfield(documents[index], :inner_group)[]
end

# The columns of the table of a group, in the order a reader wants them, with the
# weights that divide the width: the prose most, a number least. The columns of
# the kind of the tasks (`get_task_columns`) stand between the state and the
# progress, and are those of the first task.
const _LEADING_COLUMNS = ImmutableList{Pair{String,Int}}(["state" => 1])
const _TRAILING_COLUMNS = ImmutableList{Pair{String,Int}}(["progress" => 2, "elapsed" => 1, "process" => 1, "processor" => 1,
                                                           "memory" => 1, "result" => 1, "expected" => 1, "reason" => 4])

_get_table_columns(group) = vcat(_LEADING_COLUMNS,
    isempty(group.tasks) ? Pair{String,Int}[] : get_task_columns(first(group.tasks)), _TRAILING_COLUMNS)

# Whether the choice `word` of rows shows the task `document`.
function _is_task_shown(word, document::TaskDocument)
    word == "running" && return get_task_document_status(document) in (:running, :cancelling)
    word == "unexpected" && return (result = get_task_document_result(document)) !== nothing &&
                                   result.result != result.expected_result
    true
end

_get_row_word(doc::TaskGroupDocument) = something(getfield(doc, :row_filter)[].value, "all")

# The tasks that the choice shows: the collection of the tasks itself for all of
# them, so a roster of it computes again only when a task comes or goes.
function _compute_shown_tasks(doc::TaskGroupDocument)
    documents = getfield(doc, :tasks)[]
    word = _get_row_word(doc)
    word == "all" && return documents
    CellVector(Any[document for document in documents if _is_task_shown(word, document)])
end

# The task whose row is marked: the task at `selected`, or `nothing`.
function _find_selected_task(doc::TaskGroupDocument)
    documents = getfield(doc, :tasks)[]
    index = getfield(doc, :selected)[]
    1 <= index <= length(documents) ? documents[index] : nothing
end

# The task whose row is at the head of the list: the first task at or after
# `anchor` that the choice shows, else the last one it shows before it.
function _find_head_task(doc::TaskGroupDocument)
    documents = getfield(doc, :tasks)[]
    isempty(documents) && return nothing
    word = _get_row_word(doc)
    first_index = clamp(getfield(doc, :anchor)[], 1, length(documents))
    word == "all" && return documents[first_index]
    for index in first_index:length(documents)
        _is_task_shown(word, documents[index]) && return documents[index]
    end
    for index in (first_index - 1):-1:1
        _is_task_shown(word, documents[index]) && return documents[index]
    end
    nothing
end

# The table of a group: an arrangement of a roster of the tasks that the choice
# shows, linked to the group.
function _make_task_group_table!(doc::TaskGroupDocument)
    set_cell_computation!(getfield(doc, :shown), () -> _compute_shown_tasks(doc))
    columns = _get_table_columns(get_task_group(doc))
    roster = Roster(CollectionItems(extend_reference(EmptyReference(), FieldReferenceStep("shown")));
                    columns = first.(columns), title = getfield(doc, :title)[], shares = last.(columns))
    set_cell_computation!(getfield(roster, :marked), () -> _find_selected_task(doc))
    set_cell_computation!(getfield(roster, :anchor), () -> _find_head_task(doc))
    link_roster!(roster, doc)
    setproperty!(doc, :table, ArrangementDocument(roster, ArrangementEntry[]))
    doc
end

# The task documents, in the order the group was made. The field holds a
# `CellVector`, so the cell is read first and its elements after.
_task_documents(doc::TaskGroupDocument) =
    TaskDocument[document for document in getfield(doc, :tasks)[]]

"""
    remove_task_output_files!(doc::TaskGroupDocument) -> doc

Remove the files of the streams of every task of the group, at every depth, and
of its preparation.
"""
function remove_task_output_files!(doc::TaskGroupDocument)
    foreach(remove_task_output_files!, _task_documents(doc))
    preparation = getfield(doc, :preparation)[]
    preparation === nothing || remove_task_output_files!(preparation)
    doc
end

# Watch each task of the group with `store` from the moment it starts, and keep the
# store for the wait: a drain of the store syncs the shadow of its execution, and
# tells the slot of the task in the group, on the task that reads the documents. The
# pool names the task by its place, and the place is the same in both lists for the
# whole life of the group. A start of the document calls this before the pool
# starts, for the group, its preparation and each inner group, so the tasks of an
# inner group reach their documents too.
function _watch_task_group!(doc::TaskGroupDocument, store::TaskFeedStore)
    runtime = get_task_group(doc).runtime
    runtime.feed_store = store
    runtime.on_start = (index, execution) ->
        register_task_execution!(store, execution, _TaskGroupSlot(doc, index))
    preparation = getfield(doc, :preparation)[]
    if preparation !== nothing
        owner = preparation isa TaskGroupDocument ? _TaskGroupPreparation(preparation) : preparation
        runtime.on_preparation = execution -> register_task_execution!(store, execution, owner)
        preparation isa TaskGroupDocument && _watch_task_group!(preparation, store)
    end
    for document in getfield(doc, :tasks)[]
        inner = getfield(document, :inner_group)[]
        inner === nothing || _watch_task_group!(inner, store)
    end
    nothing
end

# The owner of the execution of task `index` of a group.
struct _TaskGroupSlot
    group::TaskGroupDocument
    index::Int
end

_drain_task_process_tree!(slot::_TaskGroupSlot, now) =
    _drain_task_process_tree!(getfield(slot.group, :tasks)[][slot.index], now)

# The first sync of an execution adds its shadow to the document of the task. A
# task that is a group starts its own tasks again: that first sync also puts the
# tasks of its document back to waiting, before their own syncs come. Each sync
# then syncs the shadow of the group, whose counts the status reads. A sync of an
# execution that the document no longer shows changes nothing.
function record_task_execution_sync!(slot::_TaskGroupSlot, execution, shadow,
                                     before::Symbol, made::Bool)
    doc = slot.group
    # One entry, not a copy of every task document: a sync runs for each task.
    document = getfield(doc, :tasks)[][slot.index]
    if made
        add_task_execution!(document, execution, shadow)
        inner = find_task_group_document(doc, slot.index)
        if inner !== nothing
            _reset_earlier_tasks!(inner)
            _sync_task_group_shadow!(inner)
        end
    elseif get_current_task_execution(document) !== shadow
        return nothing
    end
    _sync_task_group_shadow!(doc)
    nothing
end

# The preparation is watched as a task is, into its own document, and the tally
# of the group does not count it. A group runs its preparation at each start and
# each run again. A preparation that is one task is owned by its document, which
# starts afresh with each execution. A preparation that is a group writes its own
# tasks; the first sync of its execution puts them back to waiting, as for an
# inner group. This is the owner of the execution of such a preparation.
struct _TaskGroupPreparation
    group::TaskGroupDocument
end

function record_task_execution_sync!(preparation::_TaskGroupPreparation, execution, shadow,
                                     before::Symbol, made::Bool)
    doc = preparation.group
    made && _reset_earlier_tasks!(doc)
    _sync_task_group_shadow!(doc)
    nothing
end

"""
    get_task_group_preparation(doc) -> TaskGroupDocument, TaskDocument or nothing

The document of the preparation of the group, or `nothing` when it has none.
"""
get_task_group_preparation(doc::TaskGroupDocument) = getfield(doc, :preparation)[]

"""
    describe_task_group_preparation(doc) -> (text, state, expected)

The preparation of a group in words, such as `Before the tasks: building inet —
ERROR: …`, with its `state`: `:waiting`, `:running`, or the result code it ended
with; and whether that end was expected. The group must have a preparation.
"""
function describe_task_group_preparation(doc::TaskGroupDocument)
    preparation = get_task_group_preparation(doc)
    words = "Before the tasks: " * _describe_preparation(get_task_group(doc).preparation)
    if preparation isa TaskGroupDocument
        status = getfield(preparation, :status)[]
        status === :pending && return (words * " — waiting", :waiting, true)
        status in (:running, :stopping) && return (words * " — running", :running, true)
        summary = get_task_group_document_summary(preparation)
        summary.is_expected && return (words * " — " * summary.result, summary.result, true)
        return (words * " — " * summary.result * (summary.reason === nothing ? "" : ": " * summary.reason),
                summary.result, false)
    end
    result = get_task_document_result(preparation)
    if result === nothing
        waiting = get_task_document_status(preparation) === :pending
        return (words * (waiting ? " — waiting" : " — running"), waiting ? :waiting : :running, true)
    end
    is_expected(result) && return (words * " — " * result.result, result.result, true)
    (words * " — " * format_task_result(result), result.result, false)
end

# Sync the shadow of the group, and the status that its counts give, on the
# task that reads the documents.
function _sync_task_group_shadow!(doc::TaskGroupDocument)
    sync_document!(getfield(doc, :shadow)[], get_task_group(doc))
    _refresh_status!(doc)
    doc
end

# The tasks that are about to start again wait, with no current execution.
function _reset_tasks!(doc::TaskGroupDocument, indices)
    documents = _task_documents(doc)
    for index in indices
        reset_task_document!(documents[index])
    end
    doc
end

# At the first sync of a start of the group, put back to waiting each task whose
# document shows an execution of an earlier start. The driver of a group runs on a
# task of its own, so the first sync of a task of this start can come before the
# first sync of the group, and its document keeps what it shows.
function _reset_earlier_tasks!(doc::TaskGroupDocument)
    documents = _task_documents(doc)
    runs = _get_task_group_runs(get_task_group(doc))
    for (index, document) in enumerate(documents)
        current = getfield(document, :running)[]
        current !== nothing && current === runs[index] && continue
        reset_task_document!(document)
    end
    doc
end

# Called whenever a task starts or ends, so it must not count the tasks. It reads
# the counts of the shadow of the group, which the tally of the scheduler makes
# without a walk. A count is one walk of every task per change: on 18,500 tasks,
# 13 ms a walk and 2 walks a task, about eight minutes in which the window
# answers nothing, because this runs on the task of the driver, and the driver
# shares the thread that draws.
#
# A group that was told to stop starts no task that waits, so its waiting tasks
# do not keep it running: it is finished once nothing runs.
function _refresh_status!(doc::TaskGroupDocument)
    counts = get_task_group_document_counts(doc)
    running = counts.running
    pending = counts.pending
    current = getfield(doc, :status)[]
    stopping = current === :stopping || get_task_group(doc).stopping
    next = running > 0 ? (stopping ? :stopping : :running) :
           pending > 0 && !stopping ? :running :
           :finished
    next === current || set_cell_value!(getfield(doc, :status), next)
    doc
end

"""
    start_task_group_document!(doc; editor = find_evaluation_editor(),
                               store = get_session_task_feed_store(; editor),
                               end_operation = nothing, started_by = get_work_starter()) -> doc

Start every task of the group, `doc.jobs` at a time, and answer at once. Each
task reports into its own document while it goes, with each drain of `store`, which
the feed of `editor` drains. The group joins the end of the list of the session of
`editor`, which the Tasks pane shows ([`get_session_task_group_list`](@ref)). With
no editor, it joins no list, and the caller drains the store itself, with
[`wait_task_group_document`](@ref), or with [`drain_task_feed!`](@ref) and a store
that it gives here. A verb that names its editor passes it, because a call that runs
at once binds no editor of the evaluation.

The first start records `started_by`, who started the group: by default the
starter of the evaluation, the person for a press of a button, an assistant and
its tool call for the code of a tool call. A later start keeps it.

`end_operation` is an operation that `editor` evaluates when the group ends:
its tasks ended, or it stopped. A build passes the operation that reads again
what the build changes, such as the configurations of a project. A task of its
own waits for the group and posts the operation, so no document holds the
editor; with no editor, nothing is posted.
"""
function start_task_group_document!(doc::TaskGroupDocument; editor = find_evaluation_editor(),
                                    store::TaskFeedStore = get_session_task_feed_store(; editor),
                                    end_operation = nothing, started_by = get_work_starter())
    group = get_task_group(doc)
    # A group that runs goes on as it is: its Run is off while it goes.
    group.runtime.scheduler !== nothing && !istaskdone(group.runtime.scheduler) && return doc
    starter = getfield(doc, :started_by)
    starter[] === nothing && set_cell_value!(starter, started_by)
    group.jobs = max(1, getfield(doc, :jobs)[])
    set_cell_value!(getfield(doc, :status), :running)
    _reset_tasks!(doc, eachindex(group.tasks))
    _watch_task_group!(doc, store)
    start_task_group!(group)
    _sync_task_group_shadow!(doc)
    add_task_group!(get_session_task_group_list(; editor), doc)
    _post_at_group_end!(editor, group, end_operation)
    doc
end

# Post `operation` to `editor` when the scheduler of `group` ends: its tasks
# ended, or it stopped. A waiter task waits for the scheduler, so nothing stores
# the editor; an editor whose loop ended takes no post.
function _post_at_group_end!(editor, group, operation)
    (operation === nothing || !(editor isa Editor)) && return nothing
    scheduler = group.runtime.scheduler
    scheduler === nothing && return nothing
    errormonitor(@async begin
        try
            wait(scheduler)
        catch exception
            exception isa TaskFailedException || rethrow()
        end
        try
            post_operation!(editor, operation)
        catch exception
            exception isa InvalidStateException || rethrow()
        end
    end)
    nothing
end

# @optional: which follows the document, as what a rerun command names next.
"""
    rerun_task_group_document!(doc, which = :failed; editor = find_evaluation_editor(),
                               store = get_session_task_feed_store(; editor)) -> doc

Run part of the group again, in place. `which` is what
[`compute_task_group_indices`](@ref) understands: `:all`, `:failed`,
`:unexpected`, `:unfinished`, or the places of the tasks to repeat. A group whose
row was closed in the Tasks pane gets its row back, in its place, in the list of
`editor`. `store` watches the tasks, as at a start.
"""
function rerun_task_group_document!(doc::TaskGroupDocument, which = :failed; editor = find_evaluation_editor(),
                                    store::TaskFeedStore = get_session_task_feed_store(; editor))
    group = get_task_group(doc)
    lock(() -> group.start_time, group.runtime.lock) === nothing &&
        return start_task_group_document!(doc; editor, store)
    indices = compute_task_group_indices(group, which)
    isempty(indices) && return doc
    set_cell_value!(getfield(doc, :status), :running)
    _reset_tasks!(doc, indices)
    _watch_task_group!(doc, store)
    rerun_task_group!(group, indices)
    _sync_task_group_shadow!(doc)
    add_task_group!(get_session_task_group_list(; editor), doc)
    doc
end

"""Stop every task of the group. A task that runs is interrupted rather than
killed, so it can end in order and still write what it writes at its end."""
function stop_task_group_document!(doc::TaskGroupDocument)
    group = get_task_group(doc)
    group.start_time === nothing && return doc
    set_cell_value!(getfield(doc, :status), :stopping)
    stop_task_group!(group)
    # A group whose tasks all ended is finished now; no task writes again to say so.
    _sync_task_group_shadow!(doc)
    doc
end

"""
    wait_task_group_document(doc) -> doc

Wait for the group to end, and copy what its tasks said into their documents, with
a drain of the store that its start gave. Call it on the task that reads the
documents.
"""
function wait_task_group_document(doc::TaskGroupDocument)
    group = get_task_group(doc)
    wait_task_group(group)
    _drain_kept_store!(group.runtime)
    _sync_task_group_shadow!(doc)
    doc
end

"""
    select_task_document!(doc, index) -> doc

Show task `index` in the detail of the pane, or none with 0.
"""
select_task_document!(doc::TaskGroupDocument, index::Integer) =
    (set_cell_value!(getfield(doc, :selected), Int(index)); doc)

"""
    build_task_group_document_counts(doc) -> Dict{Symbol,Int}

How many tasks are in each state, and `:total`. A pane reads this inside its own
cell, so it follows every task that reports.
"""
function build_task_group_document_counts(doc::TaskGroupDocument)
    counts = Dict{Symbol,Int}(:pending => 0, :running => 0, :done => 0,
                              :error => 0, :cancelled => 0, :skipped => 0, :total => 0)
    for document in _task_documents(doc)
        state = get_task_document_status(document)
        counts[state] = get(counts, state, 0) + 1
        counts[:total] += 1
    end
    counts
end

"""
    measure_task_group_document_progress(doc) -> Float64

How much of the group is done, between 0 and 1. A finished task counts whole,
and a task that runs counts the fraction it reports, or nothing when it reports
none.
"""
function measure_task_group_document_progress(doc::TaskGroupDocument)
    documents = _task_documents(doc)
    isempty(documents) && return 1.0
    done = 0.0
    for document in documents
        state = get_task_document_status(document)
        if state in (:done, :error, :cancelled, :skipped)
            done += 1.0
        elseif state === :running
            progress = get_current_task_execution(document).progress
            progress === nothing || (done += progress)
        end
    end
    clamp(done / length(documents), 0.0, 1.0)
end

"""The state of the whole group, as its own cell holds it."""
get_task_group_document_status(doc::TaskGroupDocument) = getfield(doc, :status)[]

# ── The actions of a group as operations ─────────────────────────────────────

# The press of a button of a group and each verb of a group make one of these
# operations, and the editor evaluates it, so the person and the assistant act on
# a group through one path. A process that ran can not be undone, so the inverse
# of each is `DoNothingOperation`, and each names its documents, so each goes up
# through every projection as it is.

"""
    StartTaskGroupOperation(document)

Start every task of the group of `document`, as [`start_task_group_document!`](@ref)
does it for the editor that evaluates the operation: the group joins the list of
the session of that editor. A group that runs goes on as it is.
"""
struct StartTaskGroupOperation <: Operation
    document::TaskGroupDocument
end

evaluate_operation(editor, operation::StartTaskGroupOperation) =
    (start_task_group_document!(operation.document; editor); nothing)

describe_operation(operation::StartTaskGroupOperation) =
    string("Start the tasks of ", getfield(operation.document, :title)[])

"""
    StopTaskGroupOperation(document)

Stop every task of the group of `document` and start no more
([`stop_task_group_document!`](@ref)).
"""
struct StopTaskGroupOperation <: Operation
    document::TaskGroupDocument
end

evaluate_operation(editor, operation::StopTaskGroupOperation) =
    (stop_task_group_document!(operation.document); nothing)

describe_operation(operation::StopTaskGroupOperation) =
    string("Stop the tasks of ", getfield(operation.document, :title)[])

"""
    StopTaskOperation(document, index)

Stop the task at `index` of the group of `document`, and let the others go on. A
task that did not start, or has ended, is left as it is.
"""
struct StopTaskOperation <: Operation
    document::TaskGroupDocument
    index::Int
end

function evaluate_operation(editor, operation::StopTaskOperation)
    run = get_task_group(operation.document).runs[operation.index]
    run === nothing || stop_task_execution!(run)
    nothing
end

describe_operation(operation::StopTaskOperation) =
    string("Stop task ", operation.index, " of ", getfield(operation.document, :title)[])

"""
    RerunTaskGroupOperation(document, which)

Run part of the group of `document` again, in place: `which` is what
[`rerun_task_group_document!`](@ref) understands, a word or the places of the
tasks.
"""
struct RerunTaskGroupOperation <: Operation
    document::TaskGroupDocument
    which::Any
end

evaluate_operation(editor, operation::RerunTaskGroupOperation) =
    (rerun_task_group_document!(operation.document, operation.which; editor); nothing)

describe_operation(operation::RerunTaskGroupOperation) =
    string("Run tasks of ", getfield(operation.document, :title)[], " again")

"""
    CloseTaskGroupOperation(list, item)

Close the row of the work item `item`, a group or a search, in the task list
`list`. A group that runs goes on, and its panes stay: the verb that closes the
panes closes them first.
"""
struct CloseTaskGroupOperation <: Operation
    list::Any
    item::Any
end

evaluate_operation(editor, operation::CloseTaskGroupOperation) =
    (remove_task_group!(operation.list, operation.item); nothing)

describe_operation(::CloseTaskGroupOperation) = "Close the row of a task group"

const _TaskGroupOperation = Union{StartTaskGroupOperation,StopTaskGroupOperation,StopTaskOperation,
                                  RerunTaskGroupOperation,CloseTaskGroupOperation}

make_inverse_operation(document, ::_TaskGroupOperation) = DoNothingOperation()

is_self_contained_operation(::_TaskGroupOperation) = true

# A group drives a pool of processes. A pasted document replaces neither the
# group nor anything in it.
accepts_pasted_document(::TaskGroupDocument) = false

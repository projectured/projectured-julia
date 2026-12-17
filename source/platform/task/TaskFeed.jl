# The feed of the slice `task`: the executions of tasks, each brought into its
# shadow on the task of the editor, a few times a second. The readers and the
# sampler of a process write the native layout of a `TaskExecution`, off the loop,
# and each write notes the execution as changed in the store; a drain syncs the
# shadow of each execution that changed, in the cell layout, which the views read.
# So no reader of a process writes a cell, a drain reads no file, and a change of
# state is no edit: it goes into no undo list.
#
# Each execution has an owner: the document that shows it. A drain tells the
# owner what it synced ([`record_task_execution_sync!`](@ref)), so a document
# that adds the shadow to its executions, or a group that counts the states of
# its tasks, follows it.
#
# Each editor has a store of its own, a part that the wrapper `task` gives it, and
# a start of a task registers with the store of its editor. So each editor writes
# only its own documents. A start with no editor makes a store that the runtime of
# the execution keeps. The caller drains it itself, on the one task that reads the
# documents: with the wait for the task, or with `drain_task_feed!` and the document
# that it gave to the start.

# One execution, its shadow, its owner, and the count of the writes of the
# execution that the shadow holds.
mutable struct TaskFeedEntry
    execution::TaskExecution
    shadow::Any
    owner::Any
    version::Int
end

"""
    TaskFeedStore()

The executions of the tasks that run, each with its shadow and its owner, and the
entries whose execution changed since the last drain. Any task registers an
execution; a drain syncs what changed and lets an execution go once its end is
synced. An editor has one, a part that the wrapper `task` of `build_editor` gives
it ([`get_session_task_feed_store`](@ref)).
"""
mutable struct TaskFeedStore
    const lock::ReentrantLock
    const entries::Vector{TaskFeedEntry}
    changed::Vector{TaskFeedEntry}
end

TaskFeedStore() = TaskFeedStore(ReentrantLock(), TaskFeedEntry[], TaskFeedEntry[])

"""
    get_session_task_feed_store(; editor = find_evaluation_editor()) -> TaskFeedStore

The store of the task feed of the session of `editor`, by default the editor of the
evaluation: a part of the editor that the wrapper `task` gives when the editor is
built, and which its [`TaskFeed`](@ref) drains. With no editor, or with the
stand-in of a test that is no `Editor`, a new store, which the start of a task
keeps with its execution. An editor with no such store is an error.
"""
get_session_task_feed_store(; editor = find_evaluation_editor()) =
    editor isa Editor ? get_editor_part(editor, TaskFeedStore) : TaskFeedStore()

"""
    register_task_execution!(store, execution, owner; shadow = nothing) -> execution

Watch `execution` for `owner`. Each drain of `store` that finds it changed syncs
its shadow and calls [`record_task_execution_sync!`](@ref) with the owner. The
first drain makes the shadow when the caller gave none, and any task can register;
a caller on the editor task that made the shadow itself gives it. The runtime of
the execution keeps the store, so a wait for the execution can drain it.
"""
function register_task_execution!(store::TaskFeedStore, execution::TaskExecution, owner;
                                  shadow = nothing)
    entry = TaskFeedEntry(execution, shadow, owner, -1)
    execution.runtime.feed_store = store
    lock(store.lock) do
        push!(store.entries, entry)
        push!(store.changed, entry)
    end
    attach_task_execution_listener!(execution, () -> _record_task_feed_change!(store, entry))
    execution
end

# Note that the execution of `entry` changed, once until the next drain.
function _record_task_feed_change!(store::TaskFeedStore, entry::TaskFeedEntry)
    lock(store.lock) do
        any(changed -> changed === entry, store.changed) || push!(store.changed, entry)
    end
    nothing
end

"""
    record_task_execution_sync!(owner, execution, shadow, before, made) -> nothing

What a drain tells the owner of an execution after it synced the shadow:
`before` is the status that the shadow had, or `:pending` when the drain `made`
the shadow just now. An owner that shows the execution adds a shadow that the
drain made to its executions; a group counts the change of the state. The
default does nothing.
"""
record_task_execution_sync!(owner, execution, shadow, before::Symbol, made::Bool) = nothing

# The step of the sample of the tree of the processes of the document that an
# owner stands for, at each drain. An owner that stands for no task document has
# none.
_drain_task_process_tree!(owner, now) = nothing

"""
    has_task_feed_entries(store) -> Bool

Whether the store watches an execution that has not had its end synced.
"""
has_task_feed_entries(store::TaskFeedStore) = lock(() -> !isempty(store.entries), store.lock)

"""
    drain_task_feed!(store) -> Int

Sync the shadow of every execution of `store` that changed since the last drain,
and answer how many were synced. The sampler of a process that runs writes its
processor load and its memory, so a drain reads no file. An execution whose end
is synced is let go. The tree of the processes of the document of each execution
that changed, while a view reads it, takes its step here too
([`drain_system_process_tree!`](@ref)), and its read runs off the loop. The
sampler writes the execution of a process that runs at each sample, so the tree of
a running task takes its step at each drain.

Call it on the task that reads the documents of the executions: the task of the
editor, which its [`TaskFeed`](@ref) does, or the one task of a caller with no
window.
"""
function drain_task_feed!(store::TaskFeedStore)
    entries = lock(store.lock) do
        changed = store.changed
        store.changed = TaskFeedEntry[]
        changed
    end
    synced = 0
    ended = TaskFeedEntry[]
    now = time()
    for entry in entries
        version = get_task_execution_version(entry.execution)
        if version != entry.version
            made = entry.shadow === nothing
            before = made ? :pending : entry.shadow.status
            if made
                entry.shadow = make_task_execution_shadow(entry.execution)
            else
                sync_document!(entry.shadow, entry.execution)
            end
            entry.version = version
            record_task_execution_sync!(entry.owner, entry.execution, entry.shadow, before, made)
            synced += 1
            entry.shadow.result === nothing || push!(ended, entry)
        end
        _drain_task_process_tree!(entry.owner, now)
    end
    isempty(ended) || lock(store.lock) do
        filter!(entry -> !any(e -> e === entry, ended), store.entries)
    end
    synced
end

"""
    TaskFeed(; store = TaskFeedStore(), flush_interval = 0.25, now = time)

The feed of a window that shows tasks: each document of its editor that shows a
task follows it. The wrapper `task` of `build_editor` gives it, with its store as a
part of the editor, and is on by default. It syncs the executions of its store at
most once in each `flush_interval`, by the clock `now`, and asks for a frame at
that interval while its store watches an execution, and never when it watches none,
so an idle window draws nothing.
"""
mutable struct TaskFeed <: Feed
    store::TaskFeedStore
    flush_interval::Float64
    now::Function
    flushed_at::Float64
end

TaskFeed(; store::TaskFeedStore = TaskFeedStore(), flush_interval::Real = 0.25, now::Function = time) =
    TaskFeed(store, Float64(flush_interval), now, -Inf)

function drain_changes!(feed::TaskFeed, editor)
    now = feed.now()
    now - feed.flushed_at >= feed.flush_interval || return 0
    has_task_feed_entries(feed.store) || return 0
    feed.flushed_at = now
    drain_task_feed!(feed.store)
end

compute_wake_deadline(feed::TaskFeed, editor) =
    has_task_feed_entries(feed.store) ? feed.flush_interval : nothing

"""
    task = true | (; list)

The wrapper of `build_editor` that gives the editor a [`TaskFeed`](@ref), so each
document of the editor that shows a task follows it. It gives two parts: the store
of the feed ([`get_session_task_feed_store`](@ref)), and the list of the groups of
tasks of the session ([`get_session_task_group_list`](@ref)): `list`, or else the
list that a tab of the window shows, or else a new one. It is on by default: a feed
that watches no execution asks for no frame.
"""
function wrap_editor!(::Val{:task}, layer::Symbol, argument, parts::EditorParts)
    feed = TaskFeed()
    push!(parts.feeds, feed)
    add_editor_part!(parts, feed.store)
    given = argument isa NamedTuple ? get(argument, :list, nothing) : nothing
    list = given !== nothing ? given :
           something(_find_window_task_group_list(parts.document), TaskGroupList())
    add_editor_part!(parts, list)
    parts
end

get_wrapper_layers(::Val{:task}) = (:screen => 20,)
is_wrapper_default(::Val{:task}) = true

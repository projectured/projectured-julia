# Fragment of `EditorModule` — the `Editor`, its constructor, and the hooks it answers.

# The parts of a frame that the loop measures: the five stages, and the read of
# the input and the paint, which are parts of the read stage and of the print
# stage. The record of a frame gives the reader and the print as their stage less
# that part.
const _MEASURED_FRAME_PARTS = (:feed, :report, :read, :input, :evaluate, :print, :paint)

# The cell counts of the counters, in the order of the cell measures of a part.
const _CELL_COUNT_KEYS = (:reads, :checks, :computes, :stops, :invalidations, :writes)

# The stages of the frame that runs: its slowest stage with its work, the time and
# the cell counts of each measured part without its held frames, the time that the
# frame spent in the held frames of code units, and the counters of the process
# when the frame started.
mutable struct _FrameStages
    seconds::Float64
    stage::Symbol
    work::Any
    held_seconds::Float64
    # One entry for each part of `_MEASURED_FRAME_PARTS`. The counts are those of
    # `_CELL_COUNT_KEYS` that the part added, and zero while the counters are
    # compiled out.
    part_seconds::NTuple{length(_MEASURED_FRAME_PARTS),Float64}
    part_counts::NTuple{length(_MEASURED_FRAME_PARTS),NTuple{length(_CELL_COUNT_KEYS),Int}}
    started_bytes::Int64
    started_collection_ns::UInt64
    started_compile_ns::UInt64
    # `nothing` when the process keeps no running time of the task.
    started_running_ns::Union{UInt64,Nothing}
end

_FrameStages() = _FrameStages(0.0, :none, nothing, 0.0,
                              map(_ -> 0.0, _MEASURED_FRAME_PARTS),
                              map(_ -> map(_ -> 0, _CELL_COUNT_KEYS),
                                  _MEASURED_FRAME_PARTS),
                              Base.gc_bytes(), Base.gc_time_ns(),
                              first(Base.cumulative_compile_time_ns()),
                              Base.Experimental.task_running_time_ns(current_task()))

"""
    WindowLayers(arguments, backend)

The wrappers that an editor was built with, as [`make_window_content`](@ref) needs
them: the argument of each wrapper that is on, by its keyword, and the backend.
[`build_editor`](@ref) keeps them in the editor; an editor that it did not build
holds an empty `WindowLayers`, with no argument and no backend.
"""
struct WindowLayers
    arguments::Dict{Symbol,Any}
    backend::Union{Backend,Nothing}
end

"""
    Editor(document, projection; backend, devices = Device[Display(), Keyboard(), Mouse()],
           clock = Clock(), tools = ToolSet(), faults = FaultStore(),
           fault_policy = make_strict_fault_policy(), feeds = Feed[], parts = Any[])

Holds the state for a read-eval-print loop:
  - `document`   — the reactive document being edited
  - `projection` — the projection (or a chaining projection)
  - `backend`    — the display/input backend
  - `devices`    — input/output devices (e.g. display, keyboard)
  - `clock`      — this editor's private animation clock (fresh `Clock()` by
                   default); `run_editor!` ticks it once per frame from OS
                   time so subscribers reanimate, independently of any other
                   editor running in the same process.
  - `tools`      — what *this* editor exposes to an agent: the `ToolSet` an agent
                   loop drives and an agent server publishes. Empty by default;
                   `register_default_tools!(editor.tools)` fills it with the
                   built-ins on first use. Per editor, so two editors in one
                   process neither share a tool list nor evaluate code into each
                   other's namespace.
  - `inbox`      — operations posted from outside this editor's task; drained and
                   applied once per frame by `run_editor!`. It holds at most
                   `INBOX_CAPACITY`, so a fast producer waits. See
                   [`post_operation!`](@ref).
  - `owner_posts` — operations that the owner of the editor posted: the task of
                   its loop, its running code unit and the tasks that the unit
                   started, and any task before the loop starts. It has no bound,
                   so the owner never waits on its own inbox, and the next drain
                   takes it first (internal).
  - `iomap`      — the latest IoMap from the printer (internal)
  - `operation`  — the latest operation from the reader (internal)
  - `faults`     — the per-editor `FaultStore` every barrier writes to, and the
                   frame drains once. Per editor, so two editors in one process
                   never read each other's faults.
  - `fault_policy` — what this editor does with a fault. **It starts strict: a
                   barrier catches nothing.** An editor that a test builds with
                   `Editor(…)` therefore behaves exactly as it does without
                   this feature, and a broken projection fails its test rather
                   than passing quietly. [`make_editor`](@ref) and
                   [`build_editor`](@ref) start strict too; a program that a
                   person starts passes `FaultPolicy()`, because a loop that a
                   person sits in front of must survive. [`run_editor!`](@ref)
                   keeps the policy of its editor.
  - `replaced_projection` — the projection the safe mode put aside, or
                   `nothing` when the editor is not in the safe mode.
  - `noted_barriers` — the fault barriers that took a fault since the last
                   frame. The printer context carries it under
                   `:noted_barriers`, a barrier puts itself on it from inside a
                   computation, and the next frame shows the mark of each one
                   ([`show_barrier_mark!`](@ref)) (internal).
  - `marked_barriers` — the fault barriers that show a mark, held weakly, so a
                   part that is printed no more is not kept. The editor tries
                   each one again after an operation
                   ([`retry_barrier_print!`](@ref)) (internal).
  - `is_retry_pending` — an operation was applied since the editor last tried
                   the marks (internal).
  - `feeds`      — the registered inflows, drained once per frame by
                   [`drain_feeds!`](@ref). The built-in [`InboxFeed`](@ref) is
                   always first; the rest is given at construction and fixed
                   from then on.
  - `wake_pending` — set by [`wake_editor!`](@ref) from any task; each frame
                   takes ownership of every wake posted before it (internal).
  - `frame_measurements` — the `FrameMeasurementStore` that keeps the
                   measurements of the last frames: always the frame time,
                   plus the performance counters when they are compiled in. A
                   statistics feed flushes it into a document on its own
                   deadline.
  - `loop_task`  — the task that runs [`run_editor!`](@ref), or `nothing` while
                   no loop runs. [`run_on_editor_task!`](@ref) reads it to
                   know whether a call from another task must wait for a frame
                   (internal).
  - `cell_writer_check` — the tasks that may write the cells that the print of this
                   editor reads, the loop and the code unit that runs, and the
                   writes of other tasks, which the next frame records as faults
                   (internal).
  - `timers`     — the timers that readers set with `SetTimerOperation`: the
                   time of each, by its name. The loop wakes at the earliest,
                   and [`run_read_stage!`](@ref) reads a `TimerExpire` for each one whose
                   time has come (internal).
  - `stop_steps` — the functions `editor -> nothing` that run when the loop of
                   [`run_editor!`](@ref) ends, such as the removal of a log
                   capture that a wrapper of [`build_editor`](@ref) installed.
                   An editor whose loop never runs never runs them.
  - `code_unit`  — the code unit that runs on a thread of its own and owns the
                   documents and the state of this editor, or `nothing`; while
                   one runs, the loop runs held frames ([`run_code_unit!`](@ref)).
                   Atomic, because a task on any thread reads it to find the owner
                   (internal).
  - `held_faults` — the faults of the held frames of the code unit that runs:
                   the loop records them in `faults` when the unit ends, because
                   the unit writes that store meanwhile (internal).
  - `unapplied_operations` — the operations that a drain of the inbox took and
                   did not apply, because an exception that means stop ended the
                   drain. The end of the loop treats them as the operations still
                   in the inbox (internal).
  - `has_loop_ended` — the loop of [`run_editor!`](@ref) ran and ended. An editor
                   runs its loop once (internal).
  - `frame_stages` — the stages of the frame that runs: the slowest stage with
                   its work, the time and the cell counts of each part that the
                   loop measures, and the time that the frame spent in held
                   frames. A frame that is slow anyway is reported
                   with them, and each frame records them (internal).
  - `parts`      — the parts of the editor, such as its message log, at most one
                   of each type: the code that makes the editor gives them, as the
                   wrappers of [`build_editor`](@ref) do, and nothing adds one
                   later. A part is one object of this editor, so no part has two
                   owners. [`get_editor_part`](@ref) finds one by its type.
  - `background_demands` — the demands of the background cells in the frames
                   of this editor (internal).
  - `background_work_store` — the records of the works of the background cells
                   of this editor; see [`get_background_work_store`](@ref).
  - `window_layers` — the wrappers that the editor was built with, for a window
                   that opens later (internal).
"""
mutable struct Editor
    backend::Backend
    document::Document
    projection::Projection
    devices::Vector{Device}
    clock::Clock
    tools::ToolSet
    inbox::Channel{Operation}
    owner_posts::Channel{Operation}
    iomap::Union{IoMap, Nothing}
    operation::Union{Operation, Nothing}
    faults::FaultStore
    fault_policy::FaultPolicy
    replaced_projection::Union{Projection, Nothing}
    noted_barriers::Vector{Any}
    marked_barriers::Vector{WeakRef}
    is_retry_pending::Bool
    feeds::Vector{Feed}
    wake_pending::Threads.Atomic{Bool}
    frame_measurements::FrameMeasurementStore
    loop_task::Union{Task, Nothing}
    cell_writer_check::CellWriterCheck
    timers::Dict{Symbol, Float64}
    stop_steps::Vector{Any}
    @atomic code_unit::Union{CodeUnit, Nothing}
    held_faults::Vector{Any}
    unapplied_operations::Vector{Operation}
    has_loop_ended::Bool
    frame_stages::_FrameStages
    parts::Vector{Any}
    background_demands::BackgroundDemands
    background_work_store::BackgroundWorkStore
    window_layers::WindowLayers
end

# The inbox is bounded: a producer that outruns the editor should wait for it,
# not build a queue of syncs that are stale by the time they are applied.
const INBOX_CAPACITY = 64

# The devices of an editor when the caller names none: a display, a keyboard
# and a mouse, made new for each editor.
_make_default_devices() = Device[Display(), Keyboard(), Mouse()]

# The document and the projection are what the editor edits and how it shows
# it, as in `make_editor`; the backend, the devices and the services of the
# editor take names.
function Editor(document, projection; backend::Backend,
                devices::Vector{Device} = _make_default_devices(),
                clock::Clock = Clock(), tools::ToolSet = ToolSet(),
                faults::FaultStore = FaultStore(),
                fault_policy::FaultPolicy = make_strict_fault_policy(),
                feeds::Vector{Feed} = Feed[], parts::AbstractVector = Any[])
    editor = Editor(backend, document, projection, devices, clock, tools,
                    Channel{Operation}(INBOX_CAPACITY), Channel{Operation}(Inf),
                    nothing, nothing, faults, fault_policy, nothing,
                    Any[], WeakRef[], false,
                    # The wake starts pending: the first frame runs before the
                    # first wait, so the editor paints once before anything
                    # has happened.
                    Feed[InboxFeed(); feeds], Threads.Atomic{Bool}(true),
                    FrameMeasurementStore(), nothing, CellWriterCheck(), Dict{Symbol, Float64}(), Any[],
                    nothing, Any[], Operation[], false, _FrameStages(), _check_editor_parts(parts),
                    BackgroundDemands(), BackgroundWorkStore(), WindowLayers(Dict{Symbol,Any}(), nothing))
    # Registration is the one moment a feed meets its editor. The callback is
    # the only handle a producer-side store gets: a store lives below the
    # editor layer and must not name `Editor`.
    wake = () -> wake_editor!(editor)
    for feed in editor.feeds
        attach_wake_callback!(feed, wake)
    end
    # The fault store wakes the same way: a fault recorded while the editor
    # sleeps — or during the frame, from inside a computation — reaches the log on
    # the very next frame rather than on the next unrelated event.
    attach_fault_wake!(faults, wake)
    editor
end

# The parts of an editor. Two parts of one type are an error. The type of a
# `@document` is parametric, so the name of the type decides.
function _check_editor_parts(parts::AbstractVector)
    checked = Any[]
    for part in parts
        _has_part_of_type(checked, part) && error("The editor has two parts of type $(typeof(part)).")
        push!(checked, part)
    end
    checked
end

_has_part_of_type(parts::Vector{Any}, part) =
    any(other -> Base.typename(typeof(other)) === Base.typename(typeof(part)), parts)

# The first of `parts` that is a `type`, or `nothing`.
function _find_part(parts::Vector{Any}, type::Type)
    index = findfirst(part -> part isa type, parts)
    index === nothing ? nothing : parts[index]
end

# A timer set again under the same name replaces the one before.
function OperationModule.evaluate_operation(editor::Editor, operation::SetTimerOperation)
    editor.timers[operation.name] = operation.time
    nothing
end

# Drop the cached IoMap so the next `run_print_stage!` rebuilds the projection from
# scratch.
# `invalidate_projection!` is a no-op for an object that caches nothing; this method
# is what an operation like a whole-root `ReplaceReferencedValueOperation` swap
# actually reaches when it runs against a real `Editor`.
# A print from the start makes every barrier new, so the barriers of the IoMap
# that goes are forgotten with it.
function OperationModule.invalidate_projection!(editor::Editor)
    editor.iomap = nothing
    empty!(editor.noted_barriers)
    empty!(editor.marked_barriers)
    nothing
end

# An editor is where a model reads a reference from: its document, read at the
# call, so a reference is read from the document the editor holds now and not
# from one that it replaced.
ReferenceModule.get_parent(editor::Editor, x::Union{Reference, ReferencedDocument}) =
    get_parent(editor.document, x)
ReferenceModule.find_referenced_document(locator::DocumentLocator{<:Editor}) =
    find_referenced_document(DocumentLocator(locator.start.document, locator.reference))

# An editor is what keeps faults, and this is how code that holds one without
# being able to name its type reaches them. The kernel's agent layer drives a
# tool against a target it knows only as `Any`.
FaultModule.get_fault_store(editor::Editor) = editor.faults

"""
    get_editor_part(editor, type) -> part

The part of type `type` of `editor`, which the code that made the editor gave
it, such as the session of its evaluators that a wrapper of
[`build_editor`](@ref) made. Code that has only the editor reads
its part here: an operation that a key of a document type makes, the acquire of a
document that a pane shows, a document made from its type, and code that a person
types. It throws when the editor has no such part: the editor was built without
the wrapper that makes it, or not by [`build_editor`](@ref).

See also [`find_editor_part`](@ref).
"""
function get_editor_part(editor::Editor, type::Type)
    part = find_editor_part(editor, type)
    part === nothing &&
        error("The editor has no part of type $(type). Build it with `build_editor` and the ",
              "wrapper that makes the part.")
    part
end

"""
    find_editor_part(editor, type) -> part or nothing

The part of type `type` of `editor`, or `nothing` when the editor has none, for
code that works without it, such as the first content of an explorer, which shows
the documents of the session that the editor has.

See also [`get_editor_part`](@ref).
"""
find_editor_part(editor::Editor, type::Type) = _find_part(editor.parts, type)

# An object that is no editor, such as `nothing` when no editor evaluates, has no
# part.
find_editor_part(editor, type::Type) = nothing

# Fragment of `CellModule` — the check of the writer of a cell. While an editor runs
# its loop, only the task that owns its cells writes a cell that its print reads: the
# task of the loop, or the task of a code unit while it runs.
# A write from another task races the owner, and the check records it.
#
# A cell does not know its editor, but its readers do. The editor prints inside the
# fault scope of its check (`run_in_cell_fault_scope`), so a computation that the print
# makes keeps a scope that leads to the check. A write asks the readers of its cell.

"""
    ForeignCellWriteException(task, cell_type)

A task that does not own the cells wrote a cell of type `cell_type` that the print of
an editor reads, while the editor ran its loop. The write races the owner of the
cells. An editor records it as a fault, whose message names the task.

The fix is in the task that wrote: it posts its write to the editor with
`run_on_editor_task!`, or it calls a verb that does.
"""
struct ForeignCellWriteException <: Exception
    task::Task
    cell_type::Type
end

Base.showerror(io::IO, exception::ForeignCellWriteException) =
    print(io, "ForeignCellWriteException: the task ", exception.task, " wrote a ",
          exception.cell_type, " that the print of an editor reads, and that task does ",
          "not own the cells. Post the write with `run_on_editor_task!`.")

"""
    CellWriterCheck()

The tasks that own the cells which the print of one editor reads, and the writes of
other tasks that were found and that the editor did not take yet. Each editor has one.

With no task, nothing is checked. The check reads the list of the tasks with one
atomic load; an add or a remove makes a new list under the lock, which happens only
at the start and the end of a loop or of a code unit.

Print inside `run_in_cell_fault_scope(check)`, so that the computations of the print
lead to it. It takes no fault of a computation.
"""
mutable struct CellWriterCheck
    @atomic tasks::Vector{Task}
    # At most one for each task, and at most `_FOREIGN_WRITE_LIMIT` in all.
    const foreign_writes::Vector{ForeignCellWriteException}
    const lock::ReentrantLock
end

CellWriterCheck() = CellWriterCheck(Task[], ForeignCellWriteException[], ReentrantLock())

const _FOREIGN_WRITE_LIMIT = 64

"""
    add_cell_writer!(check, task) -> Nothing

Let `task` write the cells that the print of the editor of `check` reads: the task of
the loop from the start of the loop, and the task of a code unit while it runs.
While at least one task may write, a write from any other task to such a cell is
recorded as a [`ForeignCellWriteException`](@ref).
"""
function add_cell_writer!(check::CellWriterCheck, task::Task)
    lock(check.lock) do
        tasks = @atomic check.tasks
        task in tasks || (@atomic check.tasks = Task[tasks; task])
    end
    nothing
end

"""
    remove_cell_writer!(check, task) -> Nothing

End what [`add_cell_writer!`](@ref) allowed `task`.
"""
function remove_cell_writer!(check::CellWriterCheck, task::Task)
    lock(check.lock) do
        tasks = @atomic check.tasks
        @atomic check.tasks = Task[other for other in tasks if other !== task]
    end
    nothing
end

"""
    take_foreign_cell_writes!(check) -> Vector{ForeignCellWriteException}

The foreign writes that were found since the last call, oldest first, and empty the
list. An editor takes them once in each frame and records each one as a fault.
"""
function take_foreign_cell_writes!(check::CellWriterCheck)
    lock(check.lock) do
        writes = copy(check.foreign_writes)
        empty!(check.foreign_writes)
        writes
    end
end

"""
    get_cell_writer_check(scope) -> CellWriterCheck or nothing

The check of the editor whose print made `scope`, the fault scope of a computation.

Use it as the seam of a scope: the code that owns a scope which a print makes inside
the scope of an editor adds a method, which answers the check of the scope around it.
The fallback answers `nothing`.
"""
get_cell_writer_check(scope) = nothing
get_cell_writer_check(check::CellWriterCheck) = check

# ── The check at a write ──────────────────────────────────────────────────────

# Whether a write checks its task: the preference `cell_writer_check` of
# `ProjecturedKernel` when the kernel was compiled, `true` by default. A build of a
# binary writes `false`, and then no write does any work for the check, and an editor
# finds no foreign write.
const _CELL_WRITER_CHECK_ENABLED = let
    value = @load_preference("cell_writer_check", true)
    value isa Bool || throw(ArgumentError(
        "the preference cell_writer_check of ProjecturedKernel is true or false, " *
        "not $(repr(value))"))
    value
end

# How many readers a write asks, when the direct readers have no scope, such as the
# computed cell of a document that no print made. The walk goes on to their readers.
const _WRITER_CHECK_READER_LIMIT = 64

# The check at each write of a reactive cell, and at each store of a computed value. A
# cell that no computation reads is not checked, such as a cell of a document that a
# task builds before it posts it.
@inline function _check_cell_writer(c::ReactiveCell)
    _CELL_WRITER_CHECK_ENABLED || return nothing
    dependents = c.dependents
    (dependents === nothing || isempty(dependents)) && return nothing
    _check_read_cell_writer(c)
end

@noinline function _check_read_cell_writer(@nospecialize(c::ReactiveCell))
    task = current_task()
    check = _find_computation_writer_check(c.computation)
    check === nothing && (check = _find_reader_writer_check(c, task))
    (check === nothing || _is_cell_writer(check, task)) && return nothing
    _record_foreign_write!(check, c, task)
end

_is_cell_writer(check::CellWriterCheck, task::Task) =
    (tasks = @atomic check.tasks; isempty(tasks) || any(allowed -> allowed === task, tasks))

# The check that the scope of `computation` leads to.
@inline function _find_computation_writer_check(@nospecialize(computation))
    computation isa _FaultScopedComputation || return nothing
    scope = _get_held_scope(computation)
    scope isa CellWriterCheck && return scope
    scope === nothing ? nothing : get_cell_writer_check(scope)::Union{CellWriterCheck, Nothing}
end

# The check of a reader of `c`: one that lets `task` write, if there is one, else the first
# that does not. Two editors can read one cell, and the task of each may write it.
function _find_reader_writer_check(@nospecialize(c::ReactiveCell), task::Task)
    refusing = nothing
    has_reader_with_no_check = false
    dependents = c.dependents
    dependents === nothing && return nothing
    for i in eachindex(dependents)
        reader = dependents[i].value
        reader === nothing && continue
        check = _find_computation_writer_check((reader::ReactiveCell).computation)
        if check === nothing
            has_reader_with_no_check = true
        elseif _is_cell_writer(check, task)
            return check
        elseif refusing === nothing
            refusing = check
        end
    end
    (refusing === nothing && has_reader_with_no_check) || return refusing
    _find_distant_writer_check(c, task)
end

# The same for the readers of the readers of `c`, when no direct reader leads to a check.
@noinline function _find_distant_writer_check(@nospecialize(c::ReactiveCell), task::Task)
    refusing = nothing
    waiting = ReactiveCell[c]
    asked = 0
    while !isempty(waiting) && asked < _WRITER_CHECK_READER_LIMIT
        dependents = popfirst!(waiting).dependents
        dependents === nothing && continue
        for i in eachindex(dependents)
            reader = dependents[i].value
            reader === nothing && continue
            asked += 1
            check = _find_computation_writer_check((reader::ReactiveCell).computation)
            if check === nothing
                push!(waiting, reader)
            elseif _is_cell_writer(check, task)
                return check
            elseif refusing === nothing
                refusing = check
            end
            asked < _WRITER_CHECK_READER_LIMIT || break
        end
    end
    refusing
end

# Each task is recorded once.
@noinline function _record_foreign_write!(check::CellWriterCheck, @nospecialize(c::ReactiveCell),
                                          task::Task)
    writes = check.foreign_writes
    lock(check.lock) do
        length(writes) < _FOREIGN_WRITE_LIMIT && !any(write -> write.task === task, writes) &&
            push!(writes, ForeignCellWriteException(task, typeof(c)))
    end
    nothing
end

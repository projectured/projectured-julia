# The check of the writer of a cell, `cell/CellWriterCheck.jl`.
#
# While an editor runs its loop, only the task that owns its cells writes a cell
# that its print reads. A write from another task races the owner, and the check
# records it. The readers of a cell lead to the check, through the fault scope that
# the print of the editor ran in.

using Test
using ProjecturedKernel.CellModule
using ProjecturedKernel.CellModule: CellModule

# A cell that a computation of a print read, where the print runs in the scope `scope`, and
# the cell of the computation. A cell does not keep its readers alive, and a write to a cell
# without a reader is not checked. So a test reads the second cell after the write.
function _make_read_cell(scope)
    source = Cell(0)
    reader = run_in_cell_fault_scope(() -> Cell(@computation source[] + 1), scope)
    reader[]
    (source, reader)
end

# A scope that a print makes inside the scope of an editor, as a fault barrier does.
mutable struct _InnerScopeProbe
    check::CellWriterCheck
end
CellModule.get_cell_writer_check(scope::_InnerScopeProbe) = scope.check

# A check whose owner is the calling task.
function _make_owned_check()
    check = CellWriterCheck()
    add_cell_writer!(check, current_task())
    check
end

function test_cell_writer_check()
@testset "the check of the writer of a cell" begin
    # A kernel that the preference `cell_writer_check = false` compiled finds nothing.
    @test CellModule._CELL_WRITER_CHECK_ENABLED

    @testset "with no owner, nothing is checked" begin
        check = CellWriterCheck()
        source, reader = _make_read_cell(check)
        fetch(Threads.@spawn (source[] = 1))
        @test isempty(take_foreign_cell_writes!(check))
        @test reader[] == 2
    end

    @testset "the owner writes, and another task is recorded once" begin
        check = _make_owned_check()
        source, reader = _make_read_cell(check)
        source[] = 1
        @test isempty(take_foreign_cell_writes!(check))
        writer = Threads.@spawn begin
            source[] = 2
            source[] = 3
            current_task()
        end
        task = fetch(writer)
        writes = take_foreign_cell_writes!(check)
        @test length(writes) == 1
        @test only(writes).task === task
        @test only(writes).cell_type <: ReactiveCell
        @test occursin("Post the write with `run_on_editor_task!`",
                       sprint(showerror, only(writes)))
        @test reader[] == 4                      # the check records; the write stands
        @test isempty(take_foreign_cell_writes!(check))
    end

    @testset "a task that is older than the owner is recorded" begin
        check = CellWriterCheck()
        source, reader = _make_read_cell(check)
        go = Channel{Nothing}(1)
        writer = Threads.@spawn (take!(go); source[] = 1; current_task())
        add_cell_writer!(check, current_task())
        put!(go, nothing)
        task = fetch(writer)
        @test only(take_foreign_cell_writes!(check)).task === task
        @test reader[] == 2
    end

    @testset "a cell that no print reads is not checked" begin
        check = _make_owned_check()
        lonely = Cell(0)
        fetch(@async (lonely[] = 1))
        private = Cell(0)
        Cell(@computation private[] + 1)[]
        fetch(@async (private[] = 1))
        @test isempty(take_foreign_cell_writes!(check))
    end

    @testset "a computation on another task is recorded" begin
        check = _make_owned_check()
        source = Cell(0)
        middle, top = run_in_cell_fault_scope(check) do
            middle = Cell(@computation source[] * 2)
            (middle, Cell(@computation middle[] + 1))
        end
        top[]
        source[] = 5                             # `middle` and `top` are out of date
        task = fetch(Threads.@spawn (middle[]; current_task()))
        @test any(write -> write.task === task, take_foreign_cell_writes!(check))
    end

    @testset "a print reads the cell through a computed cell of the document" begin
        check = _make_owned_check()
        source = Cell(0)
        derived = Cell(@computation source[] + 1)
        further = Cell(@computation derived[] + 1)
        shown = run_in_cell_fault_scope(() -> Cell(@computation further[] + 1), check)
        shown[]
        source[] = 1
        @test isempty(take_foreign_cell_writes!(check))
        shown[]
        fetch(Threads.@spawn (source[] = 2))
        @test length(take_foreign_cell_writes!(check)) == 1
        @test shown[] == 5
    end

    @testset "a scope inside the print leads to the check" begin
        check = _make_owned_check()
        barrier = _InnerScopeProbe(check)
        source, reader = _make_read_cell(barrier)
        fetch(Threads.@spawn (source[] = 1))
        @test length(take_foreign_cell_writes!(check)) == 1
        @test reader[] == 2
    end

    @testset "each editor records the writes of its own cells" begin
        first_check, second_check = CellWriterCheck(), _make_owned_check()
        first_source, first_reader = _make_read_cell(first_check)
        second_source, second_reader = _make_read_cell(second_check)
        # The owner of the first editor writes a cell of the second one.
        fetch(Threads.@spawn begin
            add_cell_writer!(first_check, current_task())
            first_source[] = 1
            second_source[] = 1
        end)
        @test isempty(take_foreign_cell_writes!(first_check))
        @test length(take_foreign_cell_writes!(second_check)) == 1
        @test first_reader[] == second_reader[] == 2
        # A cell that both read can be written by the owner of each.
        shared = Cell(0)
        readers = [run_in_cell_fault_scope(() -> Cell(@computation shared[] + 1), check)
                   for check in (first_check, second_check)]
        foreach(getindex, readers)
        shared[] = 1
        @test isempty(take_foreign_cell_writes!(first_check))
        @test isempty(take_foreign_cell_writes!(second_check))
        @test all(reader -> reader[] == 2, readers)
    end

    @testset "a removed owner is checked no more" begin
        check = _make_owned_check()
        remove_cell_writer!(check, current_task())
        source, reader = _make_read_cell(check)
        fetch(Threads.@spawn (source[] = 1))
        @test isempty(take_foreign_cell_writes!(check))
        @test reader[] == 2
    end
end
end

export test_cell_writer_check

# A read of a cell in an older world of Julia: a computation that calls a method newer than the
# world of its reader runs again in the latest world.
#
# These tests ask about Julia itself: they add a method while they run, and they call a function
# in the world before it. Giulia calls the newest method each time, so the converter in
# `tool/converter` takes no test of this file.

using Test
using ProjecturedKernel.CellModule

function test_cell_world_age()
@testset "a cell in an older world" begin

    @testset "a MethodError of an older world in a chain of ten computed cells" begin
        runs = Ref(0)
        top = Cell(@computation (runs[] += 1; throw(MethodError(identity, ()))))
        for _ in 2:10
            below = top
            top = Cell(@computation below[])
        end
        # Each level retries once in the latest world.
        world = Base.get_world_counter()
        @eval _get_cell_test_newer_value() = 42
        @test_throws MethodError Base.invoke_in_world(world, getindex, top)
        @test runs[] == 11

        # A computation that calls a method newer than the world of its reader gets its
        # value through the retry.
        newer = Cell(@computation _get_cell_test_newer_value())
        @test Base.invoke_in_world(world, getindex, newer) == 42
    end

    @testset "a MethodError of an older world goes to no scope, and the retry runs" begin
        scope = FaultScopeProbe(:scope)
        # A new function for each run, which gets its method only after the cell is
        # made, so a read from the world before the method throws a `MethodError`.
        late = Core.eval(@__MODULE__, :(function $(gensym(:fault_scope_late)) end))
        cell = run_in_cell_fault_scope(() -> Cell(@computation late()), scope)
        world = Base.get_world_counter()
        Core.eval(@__MODULE__, :($(nameof(late))() = 11))
        @test Base.invoke_in_world(world, () -> cell[]) == 11
        @test isempty(scope.faults)
    end

end
end

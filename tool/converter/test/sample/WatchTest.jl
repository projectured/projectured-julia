"The tests of the small program that watches a folder."
module WatchTest

using Test
using ..WatchProgram: WatchProgram

test_folder_watch() = @testset "the changes of a folder" begin
    folder = mktempdir()
    @test WatchProgram.find_changed_entry(() -> write(joinpath(folder, "note.txt"), "a"), folder) == "note.txt"
    watcher = WatchProgram.start_watch(folder)
    write(joinpath(folder, "note.txt"), "b")
    @test WatchProgram.is_watching(watcher)
    WatchProgram.stop_watch!(watcher)
    @test !WatchProgram.is_watching(watcher)
    @test WatchProgram.start_watch(joinpath(folder, "missing")) === nothing
    @test WatchProgram.stop_watch!(:poll) === nothing
end

# All monitors of a program share one watch of Linux, because a user gets only 128 of them.
test_shared_watch() = @testset "two watched folders" begin
    first_count, second_count = WatchProgram.compare_watch_counts(mktempdir(), mktempdir())
    @test first_count >= 1
    @test second_count == first_count
end

end

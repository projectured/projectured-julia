"The tests of the small program that calls C. They run in both languages."
module ForeignTest

using Test
using ..ForeignProgram

function test_foreign_calls()
    @testset "numbers" begin
        @test ForeignProgram.compute_power(2, 3.0) == 8.0 && ForeignProgram.compute_power(2.0f0, Int32(3)) == 8.0
        @test ForeignProgram.split_number(40) == (0.625, 6) && ForeignProgram.split_number(0.5) == (0.5, 0)
        @test ForeignProgram.find_absolute(-3) == 3 && ForeignProgram.find_absolute(Int8(-4)) == 4 && ForeignProgram.find_absolute(-5.0) == 5
        @test_throws InexactError ForeignProgram.find_absolute(-5.5)
        @test ForeignProgram.draw_number(5) == ForeignProgram.draw_number(5)
    end

    @testset "texts" begin
        @test ForeignProgram.count_bytes("aé") == 3 && ForeignProgram.count_signs("abc", 2) == ForeignProgram.count_signs("abc", Int8(2)) == 2
        @test ForeignProgram.describe_error(2) == "No such file or directory"
        @test ForeignProgram.read_unknown_setting()
    end

    @testset "addresses" begin
        @test ForeignProgram.write_address(ForeignProgram.NetworkAddress(127, 0, 1, 200)) == "127.0.1.200"
        @test ForeignProgram.compare_clocks()
        @test ForeignProgram.fill_bytes(4, 200) == [200, 200, 200, 1]
        @test ForeignProgram.use_memory() == (9, 3, 9, 0)
        @test ForeignProgram.copy_divisions([ForeignProgram.Division(1, 2), ForeignProgram.Division(3, 4)]) == 34
    end
end

"It reaches no call of C, so Giulia can keep its result."
test_without_foreign_calls() = @test ForeignProgram.NetworkAddress(1, 2, 3, 4).third_part == 3

end # module

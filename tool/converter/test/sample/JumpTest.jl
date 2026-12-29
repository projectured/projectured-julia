"The tests of the small program with jumps."
module JumpTest

using Test
using ..JumpProgram: JumpProgram, ReadingError

"The result of a call, or what its error names."
function try_reading(action::Function)
    return try
        string(action())
    catch problem
        problem isa ReadingError ? string(problem.problem, " ", problem.place) : string(nameof(typeof(problem)))
    end
end

test_jumps() = @testset "jumps to a last call" begin
    @test JumpProgram.read_digits(" [1 , 2,3]") == [1, 2, 3]
    @test [try_reading(() -> JumpProgram.read_digits(text)) for text in ("", "1", "[", "[1", "[a]", "[1;", "[1,  ")] ==
          ["early_end 1", "no_start 1", "early_end 2", "early_end 3", "no_digit 2", "no_comma 3", "early_end 6"]
    @test [try_reading(() -> JumpProgram.name_sign(sign)) for sign in ('+', '-', ' ', 'a')] == ["plus", "minus", "ArgumentError", "no_sign 7"]
    @test [try_reading(() -> JumpProgram.check_size(size)) for size in (2, 0, -1)] == ["2", "no_size 0", "no_size -1"]
end

test_definitions_for_julia() = @testset "definitions that depend on Julia" begin
    @test JumpProgram.get_age() == "new"
    @test JumpProgram.make_bytes(2) == UInt8[0, 0]
end

end

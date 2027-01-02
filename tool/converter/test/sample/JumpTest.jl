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
    @test JumpProgram.get_sign(-1) == '-' && JumpProgram.get_sign(1) == '+'
    @test [JumpProgram.count_down(count) for count in (1, 4, 9)] == [0, 3, 3]
    @test [JumpProgram.name_letter(letter, is_start) for letter in "+ a" for is_start in (true, false)] == ["letter", "sign", "space", "space", "letter", "letter"]
    @test [try_reading(() -> JumpProgram.find_even(numbers)) for numbers in ([1, 3], [1, 4])] == ["0", "even 0"]
end

test_written_types() = @testset "variables with a written type" begin
    @test JumpProgram.parse("abc", 0x01) == (['a', 'b', 'c'], 4)
    @test JumpProgram.parse("abc", 3)[2] isa Int
    @test [JumpProgram.read_size(text, other) for (text, other) in (("12", 1), ("a", 0x02), ("a", nothing), ("a", 0.5))] == [12, 2, nothing, "InexactError"]
    @test JumpProgram.read_size("a", 0x02) isa Int
end

test_replaced_definitions() = @testset "definitions with a replacement" begin
    @test JumpProgram.is_high(JumpProgram.Level(0x09)) && !JumpProgram.is_high(JumpProgram.Level(0x01))
    @test JumpProgram.get_type_name(Int) == "Int64"
    @test JumpProgram.Item("a", JumpProgram.Kinds.T(2)).kind.number == 2
    @test JumpProgram.count_letters("abc") == 3
end

test_definitions_for_julia() = @testset "definitions that depend on Julia" begin
    @test JumpProgram.get_age() == "new"
    @test JumpProgram.make_bytes(2) == UInt8[0, 0]
end

test_forms_of_parser() = @testset "forms that the parser of Julia has" begin
    parts = [JumpProgram.TextPart(1, 4), JumpProgram.change_kind(JumpProgram.TextPart(1, 5), 7)]
    @test parts[2].kind === UInt32(7) && parts[2].size === UInt32(5) && JumpProgram.double_size(parts[2]).size === UInt32(10)
    @test JumpProgram.list_part_kinds(parts) == UInt32[1, 7] && JumpProgram.list_part_kinds(JumpProgram.TextPart[]) == UInt32[]
    @test try_reading(() -> JumpProgram.stop_with_words("a", "b")) == "ErrorException"
    @test JumpProgram.is_pair_of_type(1 => 2, Pair{Int, Int}) && !JumpProgram.is_pair_of_type(1, Int) && !JumpProgram.is_pair_of_type(1, Pair{Int, Int})
    @test Meta.unblock(Expr(:block, :name)) === :name && Meta.unblock(3) == 3 && Meta.ParseError("no end").msg == "no end"
    @test map(JumpProgram.get_vowel_place, ('e', 'x')) == (2, 0)
    @test JumpProgram.find_place("a.jl", 'b') == (LineNumberNode(3, Symbol("a.jl")), 2)
    @test JumpProgram.share_code("ab") == Core.svec("ab", 2) && JumpProgram.is_array([1]) && !JumpProgram.is_array(1)
    @test [JumpProgram.find_item_end(text) for text in ("(a(bc)d)  e", "ab")] == [11, 2]
    @test JumpProgram.count_items("(a(bc)d)") == 3
    @test [JumpProgram.read_item(text, 1) for text in ("(a(bc)d)", "()", "a")] == [9, 3, 2]
    @test collect(JumpProgram.LetterReader("abc")) == ['a', 'b', 'c']
    @test filter(JumpProgram.is_vowel, collect("a tree house")) == ['a', 'e', 'e', 'o', 'u', 'e']
end

end

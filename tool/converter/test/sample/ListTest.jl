"The tests of the small program with a list. The first one makes a value of one type of the list, and the second one of both types."
module ListTest

using Test
using ..ListProgram

test_plain_ending() = @testset "the ending of a text" begin
    @test ListProgram.get_ending(ListProgram.PlainFormat()) in ListProgram.find_endings()
    @test ListProgram.find_format_type(:PlainFormat) === ListProgram.PlainFormat
    @test ListProgram.FormatFile(ListProgram.PlainFormat()) isa ListProgram.find_format_type(:PlainFile)
end

test_both_endings() = @testset "both endings" begin
    @test ListProgram.find_endings() == [ListProgram.get_ending(ListProgram.PlainFormat()), ListProgram.get_ending(ListProgram.TableFormat())]
end

end

"The tests of the sample program with arrays of two dimensions."
module GridTest

using Test
using ..GridProgram: GridProgram, Board, Square

test_boards() = @testset "a board with two dimensions" begin
    @test size(GridProgram.get_squares(Board())) == (0, 0) && Board().name == "empty"
    board = Board(2, 3)
    @test size(GridProgram.get_squares(board)) == (2, 3) && all(square -> square.content === nothing, board.squares)
    filled = Board([1 2 3; 4 5 6])
    @test size(filled.squares) == (2, 3) && filled.squares[2, 1].content == 4 && filled.squares[3].content == 2
    filled.squares[2, 1].content = "changed"
    @test filled.squares[2, 1].content == "changed" && filled.squares[1, 1].content == 1
    @test Board(squares = filled.squares).squares === filled.squares
end

test_declared_types() = @testset "the type of a matrix as a value" begin
    types = GridProgram.get_declared_type(Board)
    @test types[1] === typeof(Board().squares) && types[1] !== Matrix{Int} && types[2] === String
end

test_rules() = @testset "a rule with two loops" begin
    @test GridProgram.make_table(2, 3) == [11 12 13; 21 22 23] && GridProgram.make_table(0, 2) == Matrix{Int}(undef, 0, 2)
    @test GridProgram.list_sums(3) == [3, 4, 3, 5, 4, 5]
end

end

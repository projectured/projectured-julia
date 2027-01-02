"The sample program with arrays of two dimensions. The forms are those of `CellMatrix` of the editor. The last value of the file is the module."
module GridProgram

mutable struct Square
    content::Any
end

struct Board
    squares::Matrix{Square}
    name::String
end

Board(; squares = Matrix{Square}(undef, 0, 0), name = "empty") = Board(squares, name)
Board(rows::Integer, columns::Integer) = Board([Square(nothing) for _ in 1:rows, _ in 1:columns], "new")
Board(items::AbstractMatrix) = Board([Square(items[row, column]) for row in 1:size(items, 1), column in 1:size(items, 2)], "filled")

get_squares(board::Board) = board.squares::Matrix{Square}

"The type of the values that a board declares, as a value."
get_declared_type(::Type{<:Board}) = Any[Matrix{Square}, String]

"The sum of two dice for each pair of values that differ. With a condition, the rule gives a list in Julia too."
list_sums(count::Int) = [left + right for left in 1:count, right in 1:count if left != right]

"A matrix whose rule gives the type of its values."
make_table(rows::Int, columns::Int) = Int[row * 10 + column for row in 1:rows, column in 1:columns]

end

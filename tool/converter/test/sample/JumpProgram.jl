"A small program with the forms that packages for more than one Julia have: jumps to a last call that throws, and definitions that depend on Julia."
module JumpProgram

struct ReadingError <: Exception
    problem::Symbol
    place::Int
end

@noinline stop_reading(problem::Symbol, place::Int) = throw(ReadingError(problem, place))

"Goes on behind the spaces. The macro uses and changes the variables of the method around it."
macro skip_spaces()
    esc(quote
        while true
            if place > ncodeunits(text)
                problem = :early_end
                @goto invalid
            end
            codeunit(text, place) == UInt8(' ') || break
            place += 1
        end
    end)
end

"Reads a list of digits, such as `[1, 2]`. Each error goes to the one label."
function read_digits(text::String)
    digits = Int[]
    place = 1
    @skip_spaces
    if codeunit(text, place) != UInt8('[')
        problem = :no_start
        @goto invalid
    end
    place += 1
    while true
        @skip_spaces
        letter = Char(codeunit(text, place))
        '0' <= letter <= '9' || (problem = :no_digit; @goto invalid)
        push!(digits, Int(letter) - Int('0'))
        place += 1
        @skip_spaces
        mark = Char(codeunit(text, place))
        if mark == ']'
            return digits
        elseif mark != ','
            problem = :no_comma
            @goto invalid
        end
        place += 1
    end
@label invalid
    stop_reading(problem, place)
end

"The label has a statement before its last call, and each branch before it ends the method."
function name_sign(sign::Char)
    if sign == '+'
        return "plus"
    elseif sign == '-'
        return "minus"
    else
        place = 7
        @goto unknown
    end
@label unknown
    sign == ' ' && throw(ArgumentError("a space is no sign"))
    stop_reading(:no_sign, place)
end

"A path also goes from the text to the label without a jump."
function check_size(size::Int)
    size == 0 && @goto invalid
    if size > 0
        return size
    end
@label invalid
    stop_reading(:no_size, size)
end

"A jump to a statement that gives a value. The method stays as it is."
function count_down(count::Int)
@label again
    count -= 1
    count > 3 && @goto again
    return count
end

"The loop has a variable with the name that the last call reads. The method stays as it is."
function find_even(numbers::Vector{Int})
    place = 0
    for place in numbers
        place % 2 == 1 || @goto found
    end
    return 0
@label found
    stop_reading(:even, place)
end

if VERSION < v"1.0"
    get_age() = "old"
else
    get_age() = "new"
end

@static if isdefined(Base, :no_such_name)
    make_bytes(count::Int) = Base.no_such_name(count)
elseif isdefined(Base, :StringVector)
    "The bytes for a text."
    make_bytes(count::Int) = zeros(UInt8, count)
end

if Base.thisminor(VERSION) == v"0.1"
    get_early_age() = 1
end

const HAS_NAMES = true
if HAS_NAMES
    get_name() = "a"
end

end

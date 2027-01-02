"A small program with forms that packages have: jumps to a last call that throws, definitions that depend on Julia, and variables with a written type."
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

"A jump back to a statement that gives a value. It has no older form."
function count_down(count::Int)
@label again
    count -= 1
    count > 3 && @goto again
    return count
end

"A jump into another branch of an `if`. It has no older form."
function name_letter(letter::Char, is_start::Bool)
    if letter == '+'
        is_start && @goto other
        return "sign"
    elseif letter == ' '
        return "space"
    else
        @label other
        return "letter"
    end
end

"The loop has a variable with the name that the last call reads. It has no older form."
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

"Each value of `place` is an `Int`, also the one from the tuple. The name of the function is one of the language too."
function parse(text::String, first)
    place::Int = first
    letters = Char[]
    while place <= ncodeunits(text)
        letter, place = read_letter(text, place)
        push!(letters, letter)
        place += 0x01
    end
    return letters, place
end

read_letter(text::String, place) = (text[place], Float64(place))

"The variable with a written type belongs to the block of the `try`."
function read_size(text::String, other)
    try
        local size::Union{Int, Nothing} = nothing
        try
            size = Base.parse(Int, text)
        catch
            size = other
        end
        return size
    catch problem
        return string(nameof(typeof(problem)))
    end
end

"Two blocks have a variable with this name, and only one has a written type. The method keeps its reason."
function read_two_sizes(text::String)
    try
        local size::Int = ncodeunits(text)
        size == 0 && error("no text")
        return size
    catch
        size = "none"
        return size
    end
end

"No jump goes to the label."
function get_sign(size::Int)
    size < 0 && return '-'
@label positive
    return '+'
end

"The code uses the value of an assignment, which is the value before the conversion."
function count_twice(first)
    count::Int = 0
    other = (count = first)
    return count + other
end

"A type of a number with a size of its own. Only a replacement gives it to Giulia."
primitive type Level 8 end
Level(size::UInt8) = reinterpret(Level, size)

is_high(level::Level) = level == Level(0x09)

"A type with the name of a type parameter."
module Kinds
struct T
    number::Int
end
end

"The field `kind` has the type of the module, and not the type of `value`."
struct Item{T}
    value::T
    kind::Kinds.T
end

"A method whose code makes the code that runs. Only a replacement gives it to Giulia."
@generated get_type_name(::Type{T}) where {T} = QuoteNode(string(T))

"The replacement of this method calls the function `parse` of this program by its name in Julia."
count_letters(text::String) = length(first(parse(text, 1)))

"A part of a text. `change_kind` is a function of the program, and it stands in the struct because it calls `new`."
struct TextPart
    kind::UInt32
    size::UInt32

    TextPart(kind::Integer, size::Integer) = new(UInt32(kind), UInt32(size))

    global change_kind
    function change_kind(part::TextPart, kind)
        new(UInt32(kind), getfield(part, :size))
    end

    global double_size(part::TextPart) = new(getfield(part, :kind), 2 * getfield(part, :size))
end

"The kinds of the parts. The variable has a value only behind the first part."
function list_part_kinds(parts::Vector{TextPart})
    local kinds
    for part in parts
        if @isdefined(kinds)
            push!(kinds, part.kind)
        else
            kinds = UInt32[part.kind]
        end
    end
    return @isdefined(kinds) ? kinds : UInt32[]
end

"The type parameter of the count is there, so that Julia makes a code for each count of the words."
stop_with_words(words::Vararg{String, N}) where {N} = error("stop: ", words...)

"Whether the value has this type, and the type is one of a pair."
is_pair_of_type(value, type) = value isa type <: Pair

"Gives the count of the items in the brackets and the place behind them to `finish`. An item can be a list in brackets, so the reader comes back to this function."
function read_brackets(finish::F, text::String, place::Int) where {F}
    count = 0
    while text[place] != ')'
        place = read_item(text, place)
        count += 1
    end
    return finish(count, place + 1)
end

"The count of the items in the brackets that a text starts with. So two methods give a closure to `read_brackets`."
count_items(text::String) = read_brackets((count, next) -> count, text, 2)

"The place behind the item at `place`, which is a letter or a list in brackets."
function read_item(text::String, place::Int)
    text[place] == '(' || return place + 1
    found = read_brackets(text, place + 1) do count, next
        (is_empty = count == 0, next = next)
    end
    return found.next
end

"Moves the place behind the spaces of a text."
function skip_spaces(place::Base.RefValue{Int}, text::String)
    while place[] <= ncodeunits(text) && text[place[]] == ' '
        place[] += 1
    end
end

"Moves the place behind a letter or a list in brackets, and behind the spaces there. No code uses the value of the call."
function skip_item(place::Base.RefValue{Int}, text::String)
    place[] += 1
    text[place[] - 1] == '(' || return
    while text[place[]] != ')'
        skip_item(place, text)
    end
    place[] += 1
    skip_spaces(place, text)
end

"The place behind the first item of a text."
function find_item_end(text::String)
    place = Ref(1)
    skip_item(place, text)
    return place[]
end

# The list is a variable, which only the load of the program reads.
vowels = ['a', 'e', 'i']

const VOWEL_PLACES = Dict(vowel => place for (place, vowel) in enumerate(vowels))

"The place of a vowel in the list, or 0."
get_vowel_place(letter::Char) = get(VOWEL_PLACES, letter, 0)

"The line of a file whose name is a text, and the category of a letter in the tables of Unicode."
find_place(file::String, letter::Char) = (LineNumberNode(3, file), Base.Unicode.category_code(letter))

"""
The code of a file with its length, in a list that does not change. Code of a caller in C comes as such a list too, with an address and
a length.
"""
function share_code(code)
    if code isa Core.SimpleVector
        (address, count) = code
        code = String(unsafe_wrap(Array, address, count))
    end
    return Core.svec(code, length(code))
end

"Whether a value is a list, a matrix or another array."
is_array(value) = value isa Array

"Gives the letters of a text one after the other, and does not say how many there are."
struct LetterReader{T}
    text::T
end

Base.IteratorSize(::Type{<:LetterReader}) = Base.SizeUnknown()
Base.IteratorEltype(::Type{<:LetterReader}) = Base.HasEltype()
Base.eltype(::Type{<:LetterReader}) = Char
Base.iterate(reader::LetterReader, place = 1) = iterate(reader.text, place)

"The code of a test whether the variable `name` has one of these letters."
make_letter_test(name::Symbol, letters) = foldr((one, other) -> :($one || $other), [:($name == $letter) for letter in letters])

# The code of the last line comes from a function, which runs while the program loads.
@eval function is_vowel(letter::Char)
    letter == ' ' && return false
    return $(make_letter_test(:letter, "aeiou"))
end

"The value in the code is that of the load, and the program changes the list later. So only a replacement gives this method to Giulia."
const LETTERS = ['a']
@eval is_first_letter(letter::Char) = letter == $(first(LETTERS))
pushfirst!(LETTERS, 'b')

const HAS_NAMES = true
if HAS_NAMES
    get_name() = "a"
end

end

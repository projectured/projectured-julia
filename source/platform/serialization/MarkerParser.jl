# Fragment of `SerializationModule` — the parser of a marker, from its text to a tree.
#
# A marker, and the text of a `.pred` file, is data that reads as Julia: a call of a
# name with values, with names for values, or both. A value is a string, a number, a
# character, `true`, `false`, `nothing`, a symbol, a list, a tuple with or without
# names, a text of a format such as `json"…"`, the bare name of a type or of a
# function that a file may name, or another call. The parser knows these forms and no
# other: an operator, an assignment, an index, a text with `$` and any control flow
# are no marker. So a text that parses runs nothing, and it means in Julia what it
# means here.
#
# The tree holds what the text says and evaluates nothing. `FileSplice.jl` evaluates
# the tree of a marker, and `PredFile.jl` the tree of a file.

# ── The tree ────────────────────────────────────────────────────────────────

# A call, `file("a.md")`. `module_name` is the module of a qualified name, such as
# `Dates` of `Dates.Date("2026-11-24")`, and `nothing` for a plain name. The keywords
# are those before and after a `;`, in the order written.
struct _MarkerCall
    module_name::Union{Symbol,Nothing}
    name::Symbol
    positional::Vector{Any}
    keywords::Vector{Pair{Symbol,Any}}
end

# A list, `["a", "b"]`.
struct _MarkerList
    elements::Vector{Any}
end

# A group of values, `("mm1k.sink", "lifeTime")`.
struct _MarkerTuple
    elements::Vector{Any}
end

# A mapping of names to values, `(lambda = 1.3, capacity = 8)`.
struct _MarkerNamedTuple
    fields::Vector{Pair{Symbol,Any}}
end

# A text of a format, `json"""{"port": 5000}"""`: a string tagged with the extension
# of the format, which stands for the document that the parser of the format reads
# from it.
struct _MarkerText
    tag::Symbol
    text::String
end

# A symbol, `:holds`, or a quoted operator, such as `:+` or `:(=)`, which a document
# of Julia code holds.
struct _MarkerSymbol
    value::Symbol
end

# The bare name of a type or of a function that a file may name.
struct _MarkerName
    name::Symbol
end

# Any other value of a tree is the literal itself: a string, a number, a character, a
# bool or `nothing`.

# ── The cursor over the text ────────────────────────────────────────────────

mutable struct _MarkerCursor
    characters::Vector{Char}
    place::Int
end

_MarkerCursor(text::AbstractString) = _MarkerCursor(collect(Char, text), 1)

# A text is no marker. The parser throws it at the first character that fits no form.
struct _MarkerTextException <: Exception end

_refuse_marker_text() = throw(_MarkerTextException())

# The character `distance` after the next one, or `'\0'` behind the end of the text.
_peek_marker(cursor::_MarkerCursor, distance::Int = 0) =
    cursor.place + distance <= length(cursor.characters) ? cursor.characters[cursor.place + distance] : '\0'

_is_at_marker_end(cursor::_MarkerCursor) = cursor.place > length(cursor.characters)

function _expect_marker!(cursor::_MarkerCursor, character::Char)
    !_is_at_marker_end(cursor) && _peek_marker(cursor) == character || _refuse_marker_text()
    cursor.place += 1
    nothing
end

# Go over spaces, line breaks and comments: `# …` to the end of its line, and
# `#= … =#`, which can hold another one.
function _skip_marker_space!(cursor::_MarkerCursor)
    while !_is_at_marker_end(cursor)
        character = _peek_marker(cursor)
        if character in (' ', '\t', '\n', '\r')
            cursor.place += 1
        elseif character == '#'
            _peek_marker(cursor, 1) == '=' ? _skip_marker_block_comment!(cursor) : _skip_marker_line!(cursor)
        else
            return nothing
        end
    end
end

function _skip_marker_line!(cursor::_MarkerCursor)
    while !_is_at_marker_end(cursor) && _peek_marker(cursor) != '\n'
        cursor.place += 1
    end
end

function _skip_marker_block_comment!(cursor::_MarkerCursor)
    depth = 0
    while !_is_at_marker_end(cursor)
        pair = (_peek_marker(cursor), _peek_marker(cursor, 1))
        cursor.place += pair in (('#', '='), ('=', '#')) ? 2 : 1
        depth += pair == ('#', '=') ? 1 : pair == ('=', '#') ? -1 : 0
        depth == 0 && return nothing
    end
    _refuse_marker_text()
end

# ── The values ──────────────────────────────────────────────────────────────

# The tree of the marker that `text` is, a call or a text of a format, or `nothing`
# when `text` is no marker.
function _parse_marker_expression(text::AbstractString)
    value = try
        _parse_marker_value(text)
    catch exception
        exception isa _MarkerTextException || rethrow()
        nothing
    end
    value isa Union{_MarkerCall,_MarkerText} ? value : nothing
end

# The tree of the one value that `text` writes.
function _parse_marker_value(text::AbstractString)
    cursor = _MarkerCursor(text)
    _skip_marker_space!(cursor)
    value = _parse_marker_value!(cursor)
    _skip_marker_space!(cursor)
    _is_at_marker_end(cursor) || _refuse_marker_text()
    value
end

# The value at the cursor. Its caller checks what stands behind it, so `2x` and
# `"a"b` are refused there.
function _parse_marker_value!(cursor::_MarkerCursor)
    character = _peek_marker(cursor)
    character == '"' && return _parse_marker_string!(cursor)
    character == '\'' && return _parse_marker_character!(cursor)
    character == '[' && return _parse_marker_list!(cursor)
    character == '(' && return _parse_marker_group!(cursor)
    character == ':' && return _parse_marker_symbol!(cursor)
    (character in ('-', '+', '.') || _is_decimal_digit(character)) && return _parse_marker_number!(cursor)
    _parse_marker_named!(cursor)
end

# A value that starts with a name: a call, a text of a format, a word that is a
# literal, or the bare name of a type or of a function.
function _parse_marker_named!(cursor::_MarkerCursor)
    name = _read_marker_word!(cursor)
    name === _TRUE_WORD && return true
    name === _FALSE_WORD && return false
    _check_marker_name(name)
    next = _peek_marker(cursor)
    next == '(' && return _parse_marker_call!(cursor, nothing, name)
    next == '"' && return _parse_marker_text!(cursor, name)
    if next == '.'
        cursor.place += 1
        return _parse_marker_call!(cursor, name, _read_marker_word!(cursor))
    end
    name === :nothing && return nothing
    _is_type_name(name) || _is_marker_function_name(name) || _refuse_marker_text()
    _MarkerName(name)
end

# The call of `name`, at its `(`.
function _parse_marker_call!(cursor::_MarkerCursor, module_name, name::Symbol)
    _expect_marker!(cursor, '(')
    positional = Any[]
    keywords = Pair{Symbol,Any}[]
    is_behind_semicolon = false
    _skip_marker_space!(cursor)
    while _peek_marker(cursor) != ')'
        if _peek_marker(cursor) == ';' && !is_behind_semicolon
            is_behind_semicolon = true
            cursor.place += 1
            _skip_marker_space!(cursor)
            continue
        end
        keyword = _find_marker_keyword!(cursor)
        value = _parse_marker_value!(cursor)
        if keyword !== nothing
            push!(keywords, keyword => value)
        else
            is_behind_semicolon && _refuse_marker_text()
            push!(positional, value)
        end
        _skip_marker_separator!(cursor, (')', ';'))
    end
    cursor.place += 1
    _MarkerCall(module_name, name, positional, keywords)
end

# Go over the `,` behind an element, or stop at a character of `ends`. The answer is
# whether there was a `,`.
function _skip_marker_separator!(cursor::_MarkerCursor, ends)
    _skip_marker_space!(cursor)
    _peek_marker(cursor) in ends && return false
    _expect_marker!(cursor, ',')
    _skip_marker_space!(cursor)
    true
end

# The name of `name = value` at the cursor, which then stands at the value, or
# `nothing`, and then the cursor does not move.
function _find_marker_keyword!(cursor::_MarkerCursor)
    start = cursor.place
    if _is_marker_name_character(_peek_marker(cursor)) && !_is_decimal_digit(_peek_marker(cursor))
        name = _read_marker_word!(cursor)
        # `a!=1` compares, and `a! = 1` names a value.
        is_comparison = _peek_marker(cursor) == '=' && _peek_marker(cursor, -1) == '!'
        _skip_marker_space!(cursor)
        if !is_comparison && _peek_marker(cursor) == '=' && !(_peek_marker(cursor, 1) in ('=', '>'))
            cursor.place += 1
            _skip_marker_space!(cursor)
            return _check_marker_name(name)
        end
    end
    cursor.place = start
    nothing
end

function _parse_marker_list!(cursor::_MarkerCursor)
    _expect_marker!(cursor, '[')
    elements = Any[]
    _skip_marker_space!(cursor)
    while _peek_marker(cursor) != ']'
        push!(elements, _parse_marker_value!(cursor))
        _skip_marker_separator!(cursor, (']',))
    end
    cursor.place += 1
    _MarkerList(elements)
end

# What stands in parentheses: a tuple, a mapping of names to values, which can start
# with a `;`, or one value alone, which is that value.
function _parse_marker_group!(cursor::_MarkerCursor)
    _expect_marker!(cursor, '(')
    elements = Any[]
    fields = Pair{Symbol,Any}[]
    _skip_marker_space!(cursor)
    is_mapping = _peek_marker(cursor) == ';'
    is_mapping && (cursor.place += 1; _skip_marker_space!(cursor))
    has_comma = false
    while _peek_marker(cursor) != ')'
        name = _find_marker_keyword!(cursor)
        value = _parse_marker_value!(cursor)
        name === nothing ? push!(elements, value) : push!(fields, name => value)
        has_comma |= _skip_marker_separator!(cursor, (')',))
    end
    cursor.place += 1
    if is_mapping || !isempty(fields)
        # `(a = 1)` is an assignment, and `(1, a = 2)` is neither of the two.
        isempty(elements) && (is_mapping || has_comma) || _refuse_marker_text()
        return _MarkerNamedTuple(fields)
    end
    length(elements) == 1 && !has_comma ? only(elements) : _MarkerTuple(elements)
end

# ── The words and the symbols ───────────────────────────────────────────────

# In Julia, `:true` is the value and no symbol.
const _TRUE_WORD = Symbol("true")
const _FALSE_WORD = Symbol("false")

# The words of Julia that name nothing: no call, no keyword and no bare name has one.
const _RESERVED_WORDS = (:begin, :while, :if, :for, :try, :return, :break, :continue, :function, :macro,
                         :quote, :let, :local, :global, :const, :do, :struct, :module, :baremodule,
                         :using, :import, :export, :else, :elseif, :catch, :finally, :end, _TRUE_WORD, _FALSE_WORD)

_is_decimal_digit(character::Char) = '0' <= character <= '9'

# Whether `character` can stand in a name. Of the characters of ASCII, these are the
# letters, the digits, `_` and `!`; `Base.isidentifier` checks the others.
_is_marker_name_character(character::Char) =
    isascii(character) ? isletter(character) || _is_decimal_digit(character) || character in ('_', '!') :
                         !isspace(character)

# The word at the cursor.
function _read_marker_word!(cursor::_MarkerCursor)
    start = cursor.place
    while !_is_at_marker_end(cursor) && _is_marker_name_character(_peek_marker(cursor))
        cursor.place += 1
    end
    word = String(cursor.characters[start:cursor.place - 1])
    Base.isidentifier(word) || word in ("true", "false") || _refuse_marker_text()
    Symbol(word)
end

_check_marker_name(name::Symbol) = name in _RESERVED_WORDS ? _refuse_marker_text() : name

# A symbol, at its `:`: a word, or an operator in the form that Julia prints, `:+` or
# `:(=)`.
function _parse_marker_symbol!(cursor::_MarkerCursor)
    _expect_marker!(cursor, ':')
    is_in_parentheses = _peek_marker(cursor) == '('
    is_in_parentheses && (cursor.place += 1)
    start = cursor.place
    while !_is_at_marker_end(cursor) && !(_peek_marker(cursor) in (' ', '\t', '\n', '\r', ',', ';', ')', ']', '#', '\''))
        cursor.place += 1
    end
    text = String(cursor.characters[start:cursor.place - 1])
    name = Symbol(text)
    if Base.isidentifier(text)
        # `:end` is a symbol, and in parentheses the word starts code.
        is_in_parentheses && _check_marker_name(name)
    else
        repr(name) == (is_in_parentheses ? ":(" * text * ")" : ":" * text) || _refuse_marker_text()
    end
    is_in_parentheses && _expect_marker!(cursor, ')')
    _MarkerSymbol(name)
end

# ── The numbers ─────────────────────────────────────────────────────────────

# A number: a decimal `Int`, a `Float64` such as `1.5e-7`, a `Float32` such as
# `1.5f0`, or an unsigned number such as `0x05`, whose digits give its size.
function _parse_marker_number!(cursor::_MarkerCursor)
    start = cursor.place
    _peek_marker(cursor) in ('-', '+') && (cursor.place += 1)
    if _peek_marker(cursor) == '0' && _peek_marker(cursor, 1) == 'x'
        cursor.place == start || _refuse_marker_text()
        cursor.place += 2
        return _read_marker_unsigned!(cursor)
    end
    digit_count = _skip_marker_digits!(cursor)
    is_float = _peek_marker(cursor) == '.'
    if is_float
        cursor.place += 1
        digit_count += _skip_marker_digits!(cursor)
    end
    digit_count > 0 || _refuse_marker_text()
    exponent = _peek_marker(cursor)
    if exponent in ('e', 'E', 'f')
        is_float = true
        cursor.place += _peek_marker(cursor, 1) in ('+', '-') ? 2 : 1
        _is_decimal_digit(_peek_marker(cursor)) || _refuse_marker_text()
        while _is_decimal_digit(_peek_marker(cursor))
            cursor.place += 1
        end
    end
    text = String(filter(!=('_'), cursor.characters[start:cursor.place - 1]))
    value = !is_float ? tryparse(Int, text) :
        exponent == 'f' ? tryparse(Float32, replace(text, 'f' => 'e')) : tryparse(Float64, text)
    value === nothing || isinf(value) ? _refuse_marker_text() : value
end

# Go over the digits at the cursor, which a `_` can separate. The answer is their number.
function _skip_marker_digits!(cursor::_MarkerCursor)
    count = 0
    while _is_decimal_digit(_peek_marker(cursor)) ||
          count > 0 && _peek_marker(cursor) == '_' && _is_decimal_digit(_peek_marker(cursor, 1))
        count += _peek_marker(cursor) == '_' ? 0 : 1
        cursor.place += 1
    end
    count
end

function _read_marker_unsigned!(cursor::_MarkerCursor)
    start = cursor.place
    while isxdigit(_peek_marker(cursor))
        cursor.place += 1
    end
    digits = String(cursor.characters[start:cursor.place - 1])
    size = length(digits)
    1 <= size <= 16 || _refuse_marker_text()
    type = size <= 2 ? UInt8 : size <= 4 ? UInt16 : size <= 8 ? UInt32 : UInt64
    parse(type, digits; base = 16)
end

# ── The strings and the characters ──────────────────────────────────────────

function _parse_marker_string!(cursor::_MarkerCursor)
    io = IOBuffer()
    _print_unescaped_marker(io, _read_marker_quotes!(cursor), true)
    String(take!(io))
end

function _parse_marker_character!(cursor::_MarkerCursor)
    _expect_marker!(cursor, '\'')
    start = cursor.place
    while _peek_marker(cursor) != '\'' || cursor.place == start
        cursor.place += _peek_marker(cursor) == '\\' ? 2 : 1
        cursor.place <= length(cursor.characters) || _refuse_marker_text()
    end
    io = IOBuffer()
    _print_unescaped_marker(io, cursor.characters[start:cursor.place - 1], false)
    text = String(take!(io))
    cursor.place += 1
    length(text) == 1 ? only(text) : _refuse_marker_text()
end

# The text of a format, at its quotes. A `\` stands for itself, but in front of a `"`
# two of them stand for one, and a single one takes the `"` into the text.
function _parse_marker_text!(cursor::_MarkerCursor, tag::Symbol)
    # `var"a b"` is a name of Julia and no text.
    tag === :var && _refuse_marker_text()
    characters = _read_marker_quotes!(cursor)
    io = IOBuffer()
    backslashes = 0
    for character in characters
        if character == '\\'
            backslashes += 1
            continue
        end
        print(io, "\\"^(character == '"' ? backslashes ÷ 2 : backslashes), character)
        backslashes = 0
    end
    print(io, "\\"^(backslashes ÷ 2))
    _MarkerText(tag, String(take!(io)))
end

# The characters between the quotes at the cursor, one or three on each side, with
# every `\` as written. A line break is one `\n`, and the lines between three quotes
# lose their common margin.
function _read_marker_quotes!(cursor::_MarkerCursor)
    is_block = _is_at_marker_quotes(cursor, 3)
    size = is_block ? 3 : 1
    cursor.place += size
    start = cursor.place
    while !_is_at_marker_quotes(cursor, size)
        cursor.place += _peek_marker(cursor) == '\\' ? 2 : 1
        cursor.place <= length(cursor.characters) || _refuse_marker_text()
    end
    characters = _join_marker_line_breaks(cursor.characters[start:cursor.place - 1])
    cursor.place += size
    is_block ? _remove_marker_margin(characters) : characters
end

_is_at_marker_quotes(cursor::_MarkerCursor, size::Int) =
    all(distance -> _peek_marker(cursor, distance) == '"', 0:(size - 1))

# `characters` with one `\n` for each line break, which is `\r\n` or `\r` in the text
# of some systems. Julia keeps a `\r` behind a `\`, so such a text is refused.
function _join_marker_line_breaks(characters::Vector{Char})
    '\r' in characters || return characters
    joined = Char[]
    for (index, character) in enumerate(characters)
        previous = index > 1 ? characters[index - 1] : ' '
        character == '\r' && previous == '\\' && _refuse_marker_text()
        character == '\n' && previous == '\r' && continue
        push!(joined, character == '\r' ? '\n' : character)
    end
    joined
end

# The text between three quotes without the line break behind the first ones, and
# without the longest margin of spaces and tabs that all its lines have. The line of
# the first quotes and an empty line have no margin. The line of the last quotes
# counts also when it is empty.
function _remove_marker_margin(characters::Vector{Char})
    lines = _split_marker_lines(characters)
    margin = nothing
    for (index, line) in enumerate(lines)
        (index == 1 || isempty(line) && index < length(lines)) && continue
        space = something(findfirst(character -> !(character in (' ', '\t')), line), length(line) + 1) - 1
        margin = _find_common_start(margin === nothing ? line : margin, line[1:space])
    end
    result = Char[]
    for (index, line) in enumerate(lines)
        index > 1 && !(index == 2 && isempty(first(lines))) && push!(result, '\n')
        append!(result, index == 1 || isempty(line) ? line : line[length(margin) + 1:end])
    end
    result
end

function _split_marker_lines(characters::Vector{Char})
    lines = Vector{Char}[Char[]]
    for character in characters
        character == '\n' ? push!(lines, Char[]) : push!(last(lines), character)
    end
    lines
end

# The longest start that the two lists of characters share.
function _find_common_start(left::Vector{Char}, right::Vector{Char})
    size = 0
    while size < min(length(left), length(right)) && left[size + 1] == right[size + 1]
        size += 1
    end
    left[1:size]
end

# Print `characters` with the value of each escape. In a string, a `$` that no `\`
# escapes puts code into the text, so the text is refused.
function _print_unescaped_marker(io::IO, characters::Vector{Char}, is_string::Bool)
    place = 1
    while place <= length(characters)
        character = characters[place]
        character == '$' && is_string && _refuse_marker_text()
        place = character == '\\' ? _print_marker_escape(io, characters, place + 1) : place + 1
        character == '\\' || print(io, character)
    end
end

const _ESCAPED_CHARACTERS = ('n' => '\n', 't' => '\t', 'r' => '\r', 'e' => '\e', 'a' => '\a', 'b' => '\b',
                             'f' => '\f', 'v' => '\v', '\\' => '\\', '"' => '"', '\'' => '\'', '$' => '$', '`' => '`')

# Print the value of the escape whose letter stands at `place`, and answer the place
# behind it. `\x41` and `\101` are one byte, and `\u00e9` and `\U0001f600` one character.
function _print_marker_escape(io::IO, characters::Vector{Char}, place::Int)
    letter = characters[place]
    for (name, value) in _ESCAPED_CHARACTERS
        name == letter && (print(io, value); return place + 1)
    end
    letter == 'x' && return _print_marker_number(io, characters, place + 1, 2, 16, true)
    letter == 'u' && return _print_marker_number(io, characters, place + 1, 4, 16, false)
    letter == 'U' && return _print_marker_number(io, characters, place + 1, 8, 16, false)
    _print_marker_number(io, characters, place, 3, 8, true)
end

# Print the byte or the character whose number stands at `place`, with one digit up to
# `size` digits of `base`, and answer the place behind them.
function _print_marker_number(io::IO, characters::Vector{Char}, place::Int, size::Int, base::Int, is_byte::Bool)
    number = 0
    stop = place
    while stop <= length(characters) && stop < place + size
        digit = tryparse(Int, string(characters[stop]); base)
        digit === nothing && break
        number = number * base + digit
        stop += 1
    end
    stop > place && number <= (is_byte ? 0xff : 0x10ffff) || _refuse_marker_text()
    is_byte ? write(io, UInt8(number)) : print(io, Char(number))
    stop
end

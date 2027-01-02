"""
    TomlTexts

Reads and writes the texts of the files of settings, because the library of Leia has no TOML. The replacements of
[ApplicationReplacements.leia](ApplicationReplacements.leia) use it in the place of `TOML.parsefile` and `TOML.print`.

A value is a `Dict{String,Any}`, a `Vector{Any}`, a `String`, an `Int`, a `Float64` or a `Bool`. The reader refuses a date, a time and a number with
another base than 10, which no file of settings has.
"""
module TomlTexts

export parse_toml_text, format_toml_text

"The letters of a text and the place of the next letter to read."
mutable struct TomlReader
    letters::Vector{Char}
    place::Int
end

# ── read ──

"The letter `distance` places after the next one, or `'\\0'` after the end of the text."
function get_letter(reader::TomlReader, distance::Int = 0)
    place = reader.place + distance
    return place <= length(reader.letters) ? reader.letters[place] : '\0'
end

is_at_end(reader::TomlReader) = reader.place > length(reader.letters)

function raise_toml_error(reader::TomlReader, message::String)
    line = 1
    for place in 1:min(reader.place - 1, length(reader.letters))
        reader.letters[place] == '\n' && (line += 1)
    end
    error(string("the TOML text has a fault in line ", line, ": ", message))
end

"Go after the letter `letter`, which must come next."
function read_letter!(reader::TomlReader, letter::Char)
    get_letter(reader) == letter && !is_at_end(reader) || raise_toml_error(reader, string("`", letter, "` must stand here"))
    reader.place += 1
    return nothing
end

"Go after the spaces and the tabs."
function skip_spaces!(reader::TomlReader)
    while get_letter(reader) == ' ' || get_letter(reader) == '\t'
        reader.place += 1
    end
    return nothing
end

"Go to the end of the line when a comment starts here."
function skip_comment!(reader::TomlReader)
    get_letter(reader) == '#' || return nothing
    while !is_at_end(reader) && get_letter(reader) != '\n'
        reader.place += 1
    end
    return nothing
end

"Go after spaces, ends of lines and comments."
function skip_lines!(reader::TomlReader)
    while !is_at_end(reader)
        letter = get_letter(reader)
        if letter == '#'
            skip_comment!(reader)
        elseif letter == ' ' || letter == '\t' || letter == '\n' || letter == '\r'
            reader.place += 1
        else
            return nothing
        end
    end
    return nothing
end

"Go after the end of a line, which can have only a comment."
function read_line_end!(reader::TomlReader)
    skip_spaces!(reader)
    skip_comment!(reader)
    get_letter(reader) == '\r' && (reader.place += 1)
    is_at_end(reader) && return nothing
    get_letter(reader) == '\n' || raise_toml_error(reader, "the line must end after its value")
    reader.place += 1
    return nothing
end

is_plain_key_letter(letter::Char) = 'a' <= letter <= 'z' || 'A' <= letter <= 'Z' || '0' <= letter <= '9' || letter == '_' || letter == '-'

"Read a key, which can have more parts with points between them."
function read_key!(reader::TomlReader)
    parts = String[]
    while true
        skip_spaces!(reader)
        letter = get_letter(reader)
        if letter == '"' || letter == '\''
            push!(parts, read_quoted_text!(reader, letter))
        else
            start = reader.place
            while is_plain_key_letter(get_letter(reader))
                reader.place += 1
            end
            reader.place > start || raise_toml_error(reader, "a key must stand here")
            push!(parts, join(reader.letters[start:(reader.place - 1)]))
        end
        skip_spaces!(reader)
        get_letter(reader) == '.' || return parts
        reader.place += 1
    end
end

"The letter that stands after a `\\` in a text, or the letter with a number of `count` digits."
function read_escaped_letter!(reader::TomlReader)
    letter = get_letter(reader)
    reader.place += 1
    letter == 'b' && return '\b'
    letter == 't' && return '\t'
    letter == 'n' && return '\n'
    letter == 'f' && return '\f'
    letter == 'r' && return '\r'
    letter == 'e' && return '\e'
    letter == '"' && return '"'
    letter == '\\' && return '\\'
    letter == 'u' && return read_numbered_letter!(reader, 4)
    letter == 'U' && return read_numbered_letter!(reader, 8)
    raise_toml_error(reader, "a text has an unknown letter after `\\`")
end

function read_numbered_letter!(reader::TomlReader, count::Int)
    number = 0
    for _ in 1:count
        letter = get_letter(reader)
        if '0' <= letter <= '9'
            number = 16 * number + (Int(letter) - Int('0'))
        elseif 'a' <= letter <= 'f'
            number = 16 * number + (Int(letter) - Int('a')) + 10
        elseif 'A' <= letter <= 'F'
            number = 16 * number + (Int(letter) - Int('A')) + 10
        else
            raise_toml_error(reader, "the number of a letter has too few digits")
        end
        reader.place += 1
    end
    number <= 1114111 && !(55296 <= number <= 57343) || raise_toml_error(reader, "no letter has this number")
    return Char(number)
end

"Read a text between two marks `mark`, or between two times three marks, which can have more lines."
function read_quoted_text!(reader::TomlReader, mark::Char)
    has_lines = get_letter(reader, 1) == mark && get_letter(reader, 2) == mark
    reader.place += has_lines ? 3 : 1
    if has_lines
        get_letter(reader) == '\r' && get_letter(reader, 1) == '\n' && (reader.place += 1)
        get_letter(reader) == '\n' && (reader.place += 1)
    end
    letters = Char[]
    while true
        is_at_end(reader) && raise_toml_error(reader, "a text has no end")
        letter = get_letter(reader)
        if letter == mark && !has_lines
            reader.place += 1
            return join(letters)
        elseif letter == mark && get_letter(reader, 1) == mark && get_letter(reader, 2) == mark && get_letter(reader, 3) != mark
            reader.place += 3
            return join(letters)
        elseif letter == '\n' && !has_lines
            raise_toml_error(reader, "a text has no end in its line")
        end
        reader.place += 1
        if letter != '\\' || mark == '\''
            push!(letters, letter)
        elseif has_lines && is_line_continued(reader)
            while get_letter(reader) in (' ', '\t', '\r', '\n')
                reader.place += 1
            end
        else
            push!(letters, read_escaped_letter!(reader))
        end
    end
end

"Whether only spaces stand between the next letter and the end of the line, so that a `\\` before them joins the line with the next one."
function is_line_continued(reader::TomlReader)
    distance = 0
    while get_letter(reader, distance) in (' ', '\t', '\r')
        distance += 1
    end
    return get_letter(reader, distance) == '\n'
end

"Read a number, `true` or `false`."
function read_word!(reader::TomlReader)
    start = reader.place
    while !is_at_end(reader) && !(get_letter(reader) in (' ', '\t', '\r', '\n', ',', ']', '}', '#'))
        reader.place += 1
    end
    word = join(reader.letters[start:(reader.place - 1)])
    isempty(word) && raise_toml_error(reader, "a value must stand here")
    word == "true" && return true
    word == "false" && return false
    (word == "inf" || word == "+inf") && return Inf
    word == "-inf" && return -Inf
    (word == "nan" || word == "+nan" || word == "-nan") && return NaN
    digits = replace(word, "_" => "")
    is_whole = true
    for letter in digits
        '0' <= letter <= '9' || letter in ('+', '-', '.', 'e', 'E') || raise_toml_error(reader, string("`", word, "` is no value that a file of settings has"))
        letter in ('.', 'e', 'E') && (is_whole = false)
    end
    number = is_whole ? tryparse(Int, digits) : tryparse(Float64, digits)
    number === nothing && raise_toml_error(reader, string("`", word, "` is no value"))
    return number
end

"Read the items of a list after its `[`."
function read_list!(reader::TomlReader)
    items = Any[]
    while true
        skip_lines!(reader)
        if get_letter(reader) == ']'
            reader.place += 1
            return items
        end
        push!(items, read_value!(reader))
        skip_lines!(reader)
        get_letter(reader) == ']' || read_letter!(reader, ',')
    end
end

"Read the values of a table in one line after its `{`."
function read_inline_table!(reader::TomlReader)
    table = Dict{String,Any}()
    while true
        skip_lines!(reader)
        if get_letter(reader) == '}'
            reader.place += 1
            return table
        end
        read_entry!(reader, table)
        skip_lines!(reader)
        get_letter(reader) == '}' || read_letter!(reader, ',')
    end
end

function read_value!(reader::TomlReader)
    letter = get_letter(reader)
    (letter == '"' || letter == '\'') && return read_quoted_text!(reader, letter)
    if letter == '['
        reader.place += 1
        return read_list!(reader)
    elseif letter == '{'
        reader.place += 1
        return read_inline_table!(reader)
    end
    return read_word!(reader)
end

"Read `key = value` into `table`."
function read_entry!(reader::TomlReader, table::Dict{String,Any})
    key = read_key!(reader)
    read_letter!(reader, '=')
    skip_spaces!(reader)
    target = find_table!(reader, table, key[1:(end - 1)])
    haskey(target, last(key)) && raise_toml_error(reader, string("the key `", last(key), "` has two values"))
    target[last(key)] = read_value!(reader)
    return nothing
end

"The table with the path `key` in `table`. A table that is not there comes into being, and a list of tables gives its last one."
function find_table!(reader::TomlReader, table::Dict{String,Any}, key::Vector{String})
    for name in key
        haskey(table, name) || (table[name] = Dict{String,Any}())
        value = table[name]
        if value isa Vector{Any} && !isempty(value)
            value = last(value)
        end
        value isa Dict{String,Any} || raise_toml_error(reader, string("`", name, "` is no table"))
        table = value
    end
    return table
end

"The table that the TOML text `text` has. An error names the line of a fault."
function parse_toml_text(text::String)
    root = Dict{String,Any}()
    table = root
    headers = Set{Vector{String}}()   # The tables that have a header of their own.
    reader = TomlReader(collect(text), 1)
    while true
        skip_lines!(reader)
        is_at_end(reader) && return root
        if get_letter(reader) != '['
            read_entry!(reader, table)
        elseif get_letter(reader, 1) == '['
            reader.place += 2
            key = read_key!(reader)
            read_letter!(reader, ']')
            read_letter!(reader, ']')
            parent = find_table!(reader, root, key[1:(end - 1)])
            haskey(parent, last(key)) || (parent[last(key)] = Any[])
            list = parent[last(key)]
            list isa Vector{Any} || raise_toml_error(reader, string("`", last(key), "` is no list of tables"))
            table = Dict{String,Any}()
            push!(list, table)
            filter!(header -> length(header) <= length(key) || header[1:length(key)] != key, headers)
        else
            reader.place += 1
            key = read_key!(reader)
            read_letter!(reader, ']')
            key in headers && raise_toml_error(reader, string("the table `", join(key, "."), "` stands here a second time"))
            push!(headers, key)
            table = find_table!(reader, root, key)
        end
        read_line_end!(reader)
    end
end

# ── write ──

"Write the letters of `text` as they stand between two `\"`."
function write_escaped_text(io::IO, text::AbstractString)
    for letter in text
        if letter == '\b'
            print(io, "\\b")
        elseif letter == '\t'
            print(io, "\\t")
        elseif letter == '\n'
            print(io, "\\n")
        elseif letter == '\f'
            print(io, "\\f")
        elseif letter == '\r'
            print(io, "\\r")
        elseif letter == '"'
            print(io, "\\\"")
        elseif letter == '\\'
            print(io, "\\\\")
        elseif iscntrl(letter)
            print(io, "\\u", lpad(string(Int(letter); base = 16), 4, '0'))
        else
            print(io, letter)
        end
    end
    return nothing
end

"Write a key with its parts and the points between them."
function write_key(io::IO, parts::Vector{String})
    for (index, part) in enumerate(parts)
        index == 1 || print(io, ".")
        if !isempty(part) && all(is_plain_key_letter, part)
            print(io, part)
        else
            print(io, "\"")
            write_escaped_text(io, part)
            print(io, "\"")
        end
    end
    return nothing
end

"Write a value behind the `=` of its key."
function write_value(io::IO, value)
    if value isa Bool || value isa Int
        print(io, value)
    elseif value isa Float64
        if isnan(value)
            print(io, "nan")
        elseif isinf(value)
            print(io, value > 0 ? "+inf" : "-inf")
        else
            print(io, value)
        end
    elseif value isa AbstractString
        mark = '\n' in value ? "\"\"\"" : "\""
        print(io, mark)
        write_escaped_text(io, value)
        print(io, mark)
    elseif value isa Vector{Any}
        print(io, "[")
        for (index, item) in enumerate(value)
            index == 1 || print(io, ", ")
            write_value(io, item)
        end
        print(io, "]")
    elseif value isa Dict{String,Any}
        print(io, "{")
        for (index, name) in enumerate(sort!(collect(keys(value))))
            index == 1 || print(io, ", ")
            write_key(io, String[name])
            print(io, " = ")
            write_value(io, value[name])
        end
        print(io, "}")
    else
        error("a file of settings has no form for this value")
    end
    return nothing
end

"Whether `value` is a list that has only tables, so that each of them gets a header."
function is_table_list(value)
    value isa Vector{Any} || return false
    for item in value
        item isa Dict{String,Any} || return false
    end
    return !isempty(value)
end

is_table_or_list(value) = value isa Dict{String,Any} || is_table_list(value)

"Write the values of `table`, whose path is `path`: first the plain values, and then each table with its header. `is_first` says that no empty line stands before the first header."
function write_table(io::IO, table::Dict{String,Any}, path::Vector{String}, indent::Int, is_first::Bool)
    names = sort!(collect(keys(table)))
    for name in names
        value = table[name]
        is_table_or_list(value) && continue
        print(io, repeat(" ", 4 * max(0, indent - 1)))
        write_key(io, String[name])
        print(io, " = ")
        write_value(io, value)
        print(io, "\n")
        is_first = false
    end
    for name in names
        value = table[name]
        inner_path = String[path; name]
        if value isa Dict{String,Any}
            # A table that has only tables needs no header of its own.
            has_header = isempty(value) || !all(is_table_or_list, values(value))
            if has_header
                is_first || print(io, "\n")
                is_first = false
                print(io, repeat(" ", 4 * indent), "[")
                write_key(io, inner_path)
                print(io, "]\n")
            end
            write_table(io, value, inner_path, has_header ? indent + 1 : indent, has_header)
        elseif value isa Vector{Any} && is_table_list(value)
            is_first || print(io, "\n")
            is_first = false
            for item in value
                print(io, repeat(" ", 4 * indent), "[[")
                write_key(io, inner_path)
                print(io, "]]\n")
                item isa Dict{String,Any} && write_table(io, item, inner_path, indent + 1, true)
            end
        end
    end
    return nothing
end

"The TOML text of `table`, with its keys in the order of the alphabet."
function format_toml_text(table::Dict{String,Any})
    io = IOBuffer()
    write_table(io, table, String[], 0, true)
    return String(take!(io))
end

end

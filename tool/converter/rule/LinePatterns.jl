"""
    LinePatterns

The patterns of one line that the parsers of the domains read, for the program of Leia, which has no regular expression. The replacements of
[FormatReplacements.leia](FormatReplacements.leia) call these functions in the place of `match`. Each function has the pattern of Julia in its docstring and
gives the same groups for a line without a line end.
"""
module LinePatterns

export LineMatch, has_link_mark, is_character_reference, is_plain_name, match_admonition, match_code_fence, match_flowchart, match_first_word, match_list_item, match_message,
    match_note, match_numbered_item, match_participant, match_pie, match_rst_bullet, match_rst_field, match_rst_number, match_title, replace_line_breaks

"The groups of a line that a pattern takes, each as a text. A group that takes no part of the line is `nothing`."
struct LineMatch
    captures::Vector{Any}
end

Base.getindex(found::LineMatch, number::Int) = found.captures[number]

"The letters of a line, so that each place is a number of letters."
read_letters(line::AbstractString) = collect(String(line))

is_blank_letter(letter::Char) = letter == ' ' || letter == '\t'
is_word_letter(letter::Char) = isletter(letter) || isdigit(letter) || letter == '_'
is_decimal_digit(letter::Char) = '0' <= letter && letter <= '9'
is_hexadecimal_digit(letter::Char) = is_decimal_digit(letter) || 'a' <= letter && letter <= 'f' || 'A' <= letter && letter <= 'F'

"The place behind the letters from `place` on for which `test` is true."
function skip_letters(test, letters::Vector{Char}, place::Int)
    while place <= length(letters) && test(letters[place])
        place += 1
    end
    return place
end

"The place before `end_place` where the blank letters start that stand there, and not before `start`."
function drop_blank_letters(letters::Vector{Char}, start::Int, end_place::Int)
    while end_place > start && is_blank_letter(letters[end_place-1])
        end_place -= 1
    end
    return end_place
end

"Whether `part` stands at the place `place`."
function has_part(letters::Vector{Char}, place::Int, part::String)
    for letter in part
        if place > length(letters) || letters[place] != letter
            return false
        end
        place += 1
    end
    return true
end

"The text from `first_place` to the place before `end_place`."
get_part(letters::Vector{Char}, first_place::Int, end_place::Int) = String(letters[first_place:end_place-1])

"The text from `place` to the end of the line."
get_rest(letters::Vector{Char}, place::Int) = get_part(letters, place, length(letters) + 1)

"`^[A-Za-z_][A-Za-z0-9_]*\$`"
function is_plain_name(text::AbstractString)
    is_first = true
    for letter in text
        is_name_letter = 'a' <= letter && letter <= 'z' || 'A' <= letter && letter <= 'Z' || letter == '_' || !is_first && is_decimal_digit(letter)
        if !is_name_letter
            return false
        end
        is_first = false
    end
    return !is_first
end

"`^&(lt|gt|quot|apos|amp|#[0-9]+|#x[0-9A-Fa-f]+);\$`"
function is_character_reference(text::AbstractString)
    letters = read_letters(text)
    if text in ("&lt;", "&gt;", "&quot;", "&apos;", "&amp;")
        return true
    end
    if !has_part(letters, 1, "&#") || letters[end] != ';'
        return false
    end
    start = has_part(letters, 3, "x") ? 4 : 3
    place = skip_letters(start == 4 ? is_hexadecimal_digit : is_decimal_digit, letters, start)
    return place > start && place == length(letters)
end

"`^[ \\t]*[-*+][ \\t]+(.*)\$`"
function match_list_item(line::AbstractString)
    letters = read_letters(line)
    place = skip_letters(is_blank_letter, letters, 1)
    if place > length(letters) || !(letters[place] in ('-', '*', '+'))
        return nothing
    end
    start = skip_letters(is_blank_letter, letters, place + 1)
    return start == place + 1 ? nothing : LineMatch(Any[get_rest(letters, start)])
end

"`^[ \\t]*\\d+[.)][ \\t]+(.*)\$`"
function match_numbered_item(line::AbstractString)
    letters = read_letters(line)
    first_place = skip_letters(is_blank_letter, letters, 1)
    place = skip_letters(isdigit, letters, first_place)
    if place == first_place || place > length(letters) || !(letters[place] in ('.', ')'))
        return nothing
    end
    start = skip_letters(is_blank_letter, letters, place + 1)
    return start == place + 1 ? nothing : LineMatch(Any[get_rest(letters, start)])
end

"`^!!![ \\t]+(\\w+)(?:[ \\t]+\\\"(.*)\\\")?[ \\t]*\$`"
function match_admonition(line::AbstractString)
    letters = read_letters(line)
    first_place = skip_letters(is_blank_letter, letters, 4)
    if !has_part(letters, 1, "!!!") || first_place == 4
        return nothing
    end
    last_place = drop_blank_letters(letters, 1, length(letters) + 1) - 1
    place = skip_letters(is_word_letter, letters, first_place)
    if place == first_place
        return nothing
    end
    kind = get_part(letters, first_place, place)
    if place > last_place
        return LineMatch(Any[kind, nothing])
    end
    start = skip_letters(is_blank_letter, letters, place)
    if start == place || letters[start] != '"' || last_place == start || letters[last_place] != '"'
        return nothing
    end
    return LineMatch(Any[kind, get_part(letters, start + 1, last_place)])
end

"`^(#{1,6})[ \\t]+(.*?)[ \\t]*#*[ \\t]*\$`"
function match_title(line::AbstractString)
    letters = read_letters(line)
    place = skip_letters(letter -> letter == '#', letters, 1)
    start = skip_letters(is_blank_letter, letters, place)
    if place == 1 || place > 7 || start == place
        return nothing
    end
    end_place = drop_blank_letters(letters, start, length(letters) + 1)
    while end_place > start && letters[end_place-1] == '#'
        end_place -= 1
    end
    end_place = drop_blank_letters(letters, start, end_place)
    return LineMatch(Any[get_part(letters, 1, place), get_part(letters, start, end_place)])
end

"`^[ \\t]*(`{3,})[ \\t]*([^`]*)\$`"
function match_code_fence(line::AbstractString)
    letters = read_letters(line)
    first_place = skip_letters(is_blank_letter, letters, 1)
    place = skip_letters(letter -> letter == '`', letters, first_place)
    start = skip_letters(is_blank_letter, letters, place)
    if place < first_place + 3 || skip_letters(letter -> letter != '`', letters, start) <= length(letters)
        return nothing
    end
    return LineMatch(Any[get_part(letters, first_place, place), get_rest(letters, start)])
end

"`^([-*+])(?:(\\s+)(.*))?\$`"
function match_rst_bullet(line::AbstractString)
    letters = read_letters(line)
    if isempty(letters) || !(letters[1] in ('-', '*', '+'))
        return nothing
    end
    if length(letters) == 1
        return LineMatch(Any[string(letters[1]), nothing, nothing])
    end
    start = skip_letters(isspace, letters, 2)
    return start == 2 ? nothing : LineMatch(Any[string(letters[1]), get_part(letters, 2, start), get_rest(letters, start)])
end

"`^(\\d+|#)([.)])(?:(\\s+)(.*))?\$`"
function match_rst_number(line::AbstractString)
    letters = read_letters(line)
    place = has_part(letters, 1, "#") ? 2 : skip_letters(isdigit, letters, 1)
    if place == 1 || place > length(letters) || !(letters[place] in ('.', ')'))
        return nothing
    end
    number, mark = get_part(letters, 1, place), string(letters[place])
    if place == length(letters)
        return LineMatch(Any[number, mark, nothing, nothing])
    end
    start = skip_letters(isspace, letters, place + 1)
    return start == place + 1 ? nothing : LineMatch(Any[number, mark, get_part(letters, place + 1, start), get_rest(letters, start)])
end

"`^:([^:\\s][^:]*):(?:\\s+(.*))?\$`"
function match_rst_field(line::AbstractString)
    letters = read_letters(line)
    place = skip_letters(letter -> letter != ':', letters, 2)
    if !has_part(letters, 1, ":") || place == 2 || isspace(letters[2]) || place > length(letters)
        return nothing
    end
    name = get_part(letters, 2, place)
    if place == length(letters)
        return LineMatch(Any[name, nothing])
    end
    start = skip_letters(isspace, letters, place + 1)
    return start == place + 1 ? nothing : LineMatch(Any[name, get_rest(letters, start)])
end

"`^(\\w+)(?:\\s+(.*))?\$`"
function match_first_word(line::AbstractString)
    letters = read_letters(line)
    place = skip_letters(is_word_letter, letters, 1)
    if place == 1
        return nothing
    end
    if place > length(letters)
        return LineMatch(Any[get_rest(letters, 1), nothing])
    end
    start = skip_letters(isspace, letters, place)
    return start == place ? nothing : LineMatch(Any[get_part(letters, 1, place), get_rest(letters, start)])
end

"`^participant\\s+(\\w+)(?:\\s+as\\s+(.+))?\$`, for a line with no space at its end, as the parser of Mermaid gives each line."
function match_participant(line::AbstractString)
    found = match_first_word(line)
    if found === nothing || found[1] != "participant" || found[2] === nothing
        return nothing
    end
    named = match_first_word(found[2]::String)
    if named === nothing || named[2] === nothing
        return named
    end
    label = match_first_word(named[2]::String)
    if label === nothing || label[1] != "as" || label[2] === nothing || isempty(label[2]::String)
        return nothing
    end
    return LineMatch(Any[named[1], label[2]])
end

"`^(\\w+)\\s*(-->>|->>|--x|-x|--\\)|-\\)|-->|->)\\s*(\\w+)\\s*:\\s*(.*)\$`"
function match_message(line::AbstractString)
    letters = read_letters(line)
    name_end = skip_letters(is_word_letter, letters, 1)
    arrow_place = skip_letters(isspace, letters, name_end)
    if name_end == 1
        return nothing
    end
    for arrow in ("-->>", "->>", "--x", "-x", "--)", "-)", "-->", "->")
        if has_part(letters, arrow_place, arrow)
            start = skip_letters(isspace, letters, arrow_place + length(arrow))
            place = skip_letters(is_word_letter, letters, start)
            mark = skip_letters(isspace, letters, place)
            if place > start && has_part(letters, mark, ":")
                return LineMatch(Any[get_part(letters, 1, name_end), arrow, get_part(letters, start, place), get_rest(letters, skip_letters(isspace, letters, mark + 1))])
            end
        end
    end
    return nothing
end

"`^[Nn]ote\\s+(over|left of|right of)\\s+(\\w+)(?:\\s*,\\s*(\\w+))?\\s*:\\s*(.*)\$`"
function match_note(line::AbstractString)
    letters = read_letters(line)
    start = skip_letters(isspace, letters, 5)
    if !(has_part(letters, 1, "Note") || has_part(letters, 1, "note")) || start == 5
        return nothing
    end
    for placement in ("over", "left of", "right of")
        if has_part(letters, start, placement)
            behind = start + length(placement)
            first_place = skip_letters(isspace, letters, behind)
            place = skip_letters(is_word_letter, letters, first_place)
            if first_place == behind || place == first_place
                return nothing
            end
            participant, other = get_part(letters, first_place, place), nothing
            mark = skip_letters(isspace, letters, place)
            if has_part(letters, mark, ",")
                first_place = skip_letters(isspace, letters, mark + 1)
                place = skip_letters(is_word_letter, letters, first_place)
                if place == first_place
                    return nothing
                end
                other = get_part(letters, first_place, place)
                mark = skip_letters(isspace, letters, place)
            end
            return has_part(letters, mark, ":") ? LineMatch(Any[placement, participant, other, get_rest(letters, skip_letters(isspace, letters, mark + 1))]) : nothing
        end
    end
    return nothing
end

"`^flowchart\\s+(TD|TB|BT|LR|RL)\$`"
function match_flowchart(line::AbstractString)
    found = match_first_word(line)
    is_flowchart = found !== nothing && found[1] == "flowchart" && found[2] in ("TD", "TB", "BT", "LR", "RL")
    return is_flowchart ? LineMatch(Any[found[2]]) : nothing
end

"`^pie(\\s+showData)?(?:\\s+title\\s+(.*))?\$`"
function match_pie(line::AbstractString)
    letters = read_letters(line)
    if !has_part(letters, 1, "pie")
        return nothing
    end
    show_data, place = nothing, 4
    start = skip_letters(isspace, letters, 4)
    if start > 4 && has_part(letters, start, "showData")
        place = start + 8
        show_data = get_part(letters, 4, place)
    end
    if place > length(letters)
        return LineMatch(Any[show_data, nothing])
    end
    start = skip_letters(isspace, letters, place)
    behind = skip_letters(isspace, letters, start + 5)
    if start == place || !has_part(letters, start, "title") || behind == start + 5
        return nothing
    end
    return LineMatch(Any[show_data, get_rest(letters, behind)])
end

"Whether `text` has a letter of the set `[\\\"\\[\\](){}|]`."
function has_link_mark(text::AbstractString)
    for letter in text
        if letter in ('"', '[', ']', '(', ')', '{', '}', '|')
            return true
        end
    end
    return false
end

"`text` with a line end in the place of each `<br\\s*/?>`, in capital and in small letters."
function replace_line_breaks(text::AbstractString)
    letters = read_letters(text)
    result, place = "", 1
    while place <= length(letters)
        if has_part(letters, place, "<br") || has_part(letters, place, "<BR") || has_part(letters, place, "<Br") || has_part(letters, place, "<bR")
            mark = skip_letters(isspace, letters, place + 3)
            if has_part(letters, mark, "/")
                mark += 1
            end
            if has_part(letters, mark, ">")
                result = string(result, '\n')
                place = mark + 1
                continue
            end
        end
        result = string(result, letters[place])
        place += 1
    end
    return result
end

end

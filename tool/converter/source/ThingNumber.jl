# The numbers of the things of a program in Giulia.
#
# A store finds a thing by its long number, such as `k3f9a2m7qd`. A new thing gets a random
# one, so two stores give two numbers to one definition. The converter gives each thing the
# number that follows from the name of its Julia definition. So a definition has the same
# number in each run and in each store, also when the program around it changes.
#
# `giulia save` writes a program as files: the text of each group, where each definition has
# a short number behind its name, the file `numbers`, which gives the long number of each
# short one, and the file `hash`. The converter writes other long numbers into `numbers`, and
# `giulia load` then takes the files as a program with these numbers.

const NUMBER_LETTERS = "0123456789abcdefghijklmnopqrstuvwxyz"

"The long number of a thing: a letter, and then nine letters or digits. `key` names its Julia definition."
function compute_long_number(key::String)
    value = foldl((sum, byte) -> sum << 8 | byte, sha256(key)[1:16]; init = UInt128(0))
    letters = [NUMBER_LETTERS[11 + Int(value % 26)]]
    value ÷= 26
    for _ in 1:9
        push!(letters, NUMBER_LETTERS[1 + Int(value % 36)])
        value ÷= 36
    end
    return String(letters)
end

"""
The name of a thing with its modules, such as `SampleProgram.Box`. A name that a macro made
has a number that differs from run to run, so the name in Giulia takes its place.
"""
function get_thing_key(names::ProgramNames, thing::Thing)
    name = occursin('#', string(thing[2])) ? get_name(names, thing) : thing[2]
    return join(filter(!=(:Main), (fullname(thing[1])..., name)), ".")
end

read_short_number(digits::AbstractString) = foldl((sum, digit) -> 10 * sum + (digit - '₀'), digits; init = 0)

"""
The key of each short number in the texts of the groups. A definition starts at the first
column, and each field of a struct has a line of its own. The things of the library of Giulia
have no key here.
"""
function collect_number_keys(names::ProgramNames, folder::String)
    things = Dict(name => thing for (thing, name) in names.names)
    keys = Dict{Int, String}()
    for (root, _, files) in walkdir(folder), file in files
        endswith(file, ".gl") || continue
        owner = nothing                                     # the key of the struct whose fields follow
        for line in eachline(joinpath(root, file))
            definition = match(DEFINITION_HEAD, line)
            if definition !== nothing && definition[2] in names.library.names
                owner = nothing
            elseif definition !== nothing
                haskey(things, definition[2]) || error("no Julia definition has the name ", definition[2])
                key = get_thing_key(names, things[definition[2]])
                keys[read_short_number(definition[3])] = key
                owner = endswith(definition[1], "struct") ? key : nothing
            elseif owner !== nothing
                field = match(r"^    ([A-Za-z0-9_!]+)([₀-₉]+)(?:::| = |$)", line)
                field === nothing ? (owner = nothing) : (keys[read_short_number(field[2])] = string(owner, ".", field[1]))
            end
        end
    end
    return keys
end

"""
The text of a type in the file `numbers`, such as `Vector{Union{12,Int}}`, in two forms: with
the text of `number_of` in the place of each short number, and as it stands. Giulia sorts the
types of a union by the first form, with `Nothing` before all others.
"""
function rewrite_type(number_of, text::AbstractString)
    head = findfirst('{', text)
    if head === nothing
        return all(isdigit, text) ? number_of(parse(Int, text)) : String(text), String(text)
    end
    name = text[1:head-1]
    parts = [rewrite_type(number_of, part) for part in split_types(chop(text, head = head, tail = 1))]
    name == "Union" && sort!(parts; by = part -> (first(part) != "Nothing", first(part)))
    join_form(place) = string(name, "{", join([part[place] for part in parts], ","), "}")
    return join_form(1), join_form(2)
end

"The types of a list such as `Int, Union{Int,String}`, without the spaces around them."
function split_types(text::AbstractString)
    parts = SubString{String}[]; depth = 0; start = 1
    text = String(text)
    for (index, letter) in pairs(text)
        letter == '{' && (depth += 1)
        letter == '}' && (depth -= 1)
        depth == 0 && letter == ',' && (push!(parts, strip(SubString(text, start, index - 1))); start = index + 1)
    end
    isempty(text) || push!(parts, strip(SubString(text, start)))
    return parts
end

"""
Write the long numbers of the Julia definitions into the files of a program that `giulia save`
wrote. The things and the methods of the library of Giulia keep their long numbers, and such a
number is the key of its thing.
"""
function give_long_numbers!(names::ProgramNames, folder::String)
    keys = collect_number_keys(names, folder)
    path = joinpath(folder, "numbers")
    # A thing has a number at the start of its line. A method of a function of the language has the name of the function there.
    lines = [match(r"^(\d+|[^\s\d(][^\s(]*)(?:\((.*)\))? (\w+)( .+)?$", line) for line in eachline(path)]
    is_language_method(line) = !isdigit(first(line[1]))
    is_kept(line) = line[3] in names.library.long_numbers
    for line in lines
        line[2] === nothing && is_kept(line) && (keys[parse(Int, line[1])] = line[3])
        line[4] === nothing && !is_language_method(line) && !haskey(keys, parse(Int, line[1])) && error("the files have no definition with the number ", line[1])
    end
    long_numbers = Dict(number => key in names.library.long_numbers ? key : compute_long_number(key) for (number, key) in keys)
    text = IOBuffer(); used = Set{String}(); methods = String[]
    function write_number!(io, start, number)
        number in used && error("two things have the long number ", number)
        push!(used, number)
        println(io, start, " ", number)
    end
    flush_methods!() = (foreach(line -> print(text, line), sort!(methods)); empty!(methods))
    for line in lines
        if line[2] === nothing
            flush_methods!()
            number = parse(Int, line[1])
            # The long number of a group comes from its name in Giulia too.
            line[4] === nothing ? write_number!(text, number, long_numbers[number]) : println(text, line.match)
        elseif is_kept(line)
            push!(methods, string(line.match, "\n"))
        else
            types = split_types(line[2])
            shown = join([last(rewrite_type(short -> string("~", long_numbers[short]), type)) for type in types], ", ")
            key = join([first(rewrite_type(short -> keys[short], type)) for type in types], ",")
            name = is_language_method(line) ? string("Base.", line[1]) : keys[parse(Int, line[1])]
            push!(methods, sprint(write_number!, string(line[1], "(", shown, ")"), compute_long_number(string(name, "(", key, ")"))))
        end
    end
    flush_methods!()
    write(path, take!(text))
    write(joinpath(folder, "hash"), compute_files_hash(folder), "\n")
    return nothing
end

"The hash that `giulia save` gives the files of a program: that of a list with the name and the hash of each one."
function compute_files_hash(folder::String)
    files = [relpath(joinpath(root, file), folder) for (root, _, files) in walkdir(folder) for file in files]
    lines = [string(bytes2hex(open(sha256, joinpath(folder, file))), "  ", file, "\n") for file in sort!(files) if file == "numbers" || endswith(file, ".gl")]
    return bytes2hex(sha256(join(lines)))
end

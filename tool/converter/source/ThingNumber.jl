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
    thing = get(LANGUAGE_METHOD_THINGS, thing, thing)
    name = occursin('#', string(thing[2])) ? get_name(names, thing) : thing[2]
    return join(filter(!=(:Main), (fullname(thing[1])..., name)), ".")
end

count_open_braces(line::AbstractString) = count('{', line) - count('}', line)

read_short_number(digits::AbstractString) = foldl((sum, digit) -> 10 * sum + (digit - '₀'), digits; init = 0)

"The start of a definition without the word `function`, such as `get_size₇(box) = 1` or `Box₇{Int}(text) = 1`. Its first part is empty, because it has no word in front."
const SHORT_DEFINITION_HEAD = r"^()([A-Za-z_][A-Za-z0-9_!]*)([₀-₉]+)(?=[({])"

"The start of a method in a struct, such as `function reset₇(box::Box)`. It can be a method of a function that a line `global reset` in front of it names."
const STRUCT_METHOD_HEAD = r"^    (?:global )?(?:function )?([A-Za-z_][A-Za-z0-9_!]*)([₀-₉]+)(?=[({])"

"""
The key of each short number in the texts of the groups. A definition starts at the first
column, and each field of a struct has a line of its own. The things of the library of Giulia
have no key here, and those of the support files have the converter in place of a module.
"""
function collect_number_keys(names::ProgramNames, folder::String)
    things = Dict(name => thing for (thing, name) in names.names)
    keys = Dict{Int, String}()
    for (root, _, files) in walkdir(folder), file in files
        endswith(file, ".gl") || continue
        owner = nothing                                     # the key of the struct whose fields follow
        depth = 0                                           # the braces of a struct head that are open at the end of the line
        for line in eachline(joinpath(root, file))
            if depth > 0                                    # a long head goes on, and has no field
                depth += count_open_braces(line)
                continue
            end
            inner = match(STRUCT_METHOD_HEAD, line)
            inner !== nothing && haskey(things, inner[1]) && (keys[read_short_number(inner[2])] = get_thing_key(names, things[inner[1]]))
            definition = @something(match(DEFINITION_HEAD, line), match(SHORT_DEFINITION_HEAD, line), Some(nothing))
            definition !== nothing && endswith(definition[1], "struct") && (depth = count_open_braces(line))
            if definition !== nothing && definition[2] in names.library.support_names
                key = string("the converter.", definition[2])
                keys[read_short_number(definition[3])] = key
                owner = endswith(definition[1], "struct") ? key : nothing
            elseif definition !== nothing && definition[2] in names.library.names
                owner = nothing
            elseif definition !== nothing
                haskey(things, definition[2]) || error("no Julia definition has the name ", definition[2])
                key = get_thing_key(names, things[definition[2]])
                keys[read_short_number(definition[3])] = key
                owner = endswith(definition[1], "struct") ? key : nothing
            elseif owner !== nothing && !occursin(r"^\s*(#|$)", line)      # a comment or an empty line can stand between two fields
                field = match(r"^    (?:@atomic )?([A-Za-z0-9_!]+)([₀-₉]+)(?:::| = |\s*#|$)", line)
                field === nothing ? (owner = nothing) : (keys[read_short_number(field[2])] = string(owner, ".", field[1]))
            end
        end
    end
    return keys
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
A line of the file `numbers`: `12 k3f9a2m7qd` for a thing, `50 a7w3k9p2ds motion.gl` for a group,
`12(Int, 7) p8w4c6t1xz` for a method, and `12{#1}(Int) r4t8m2x6cv` for a method of a type in
braces. A method of a function of the language has the name of the function in place of a number.
"""
const NUMBER_LINE = r"^(?<owner>\d+|[^\s\d({][^\s({]*)(?:(?<braces>\{[^(]*\})?\((?<types>.*)\))? (?<long>\w+)(?: (?<file>.+))?$"

"""
Write the long numbers of the Julia definitions into the files of a program that `giulia save`
wrote. The things and the methods of the library of Giulia keep their long numbers, and such a
number is the key of its thing.
"""
function give_long_numbers!(names::ProgramNames, folder::String)
    keys = collect_number_keys(names, folder)
    path = joinpath(folder, "numbers")
    lines = map(eachline(path)) do line
        found = match(NUMBER_LINE, line)
        found === nothing && error("the file `numbers` has a line of an unknown form: ", line)
        return found
    end
    is_language_method(line) = !isdigit(first(line["owner"]))
    is_kept(line) = line["long"] in names.library.long_numbers
    for line in lines
        line["types"] === nothing && is_kept(line) && (keys[parse(Int, line["owner"])] = line["long"])
        line["file"] === nothing && !is_language_method(line) && !haskey(keys, parse(Int, line["owner"])) && error("the files have no definition with the number ", line["owner"])
    end
    long_numbers = Dict(number => key in names.library.long_numbers ? key : compute_long_number(key) for (number, key) in keys)
    short_numbers = Dict(long => short for (short, long) in long_numbers)
    text = IOBuffer(); used = Set{String}(); methods = String[]
    function write_number!(io, start, number)
        number in used && error("two things have the long number ", number)
        push!(used, number)
        println(io, start, " ", number)
    end
    flush_methods!() = (foreach(line -> print(text, line), sort!(methods)); empty!(methods))
    for line in lines
        if line["types"] === nothing
            flush_methods!()
            number = parse(Int, line["owner"])
            # The long number of a group comes from its name in Giulia too.
            line["file"] === nothing ? write_number!(text, number, long_numbers[number]) : println(text, line.match)
        elseif is_kept(line)
            push!(methods, string(line.match, "\n"))
        else
            owner = is_language_method(line) ? string("Base.", line["owner"]) : keys[parse(Int, line["owner"])]
            # A method of a type in braces, such as `Box{Int}(value)`, has the type before its arguments.
            made = line["braces"] === nothing ? String[] : [string(line["owner"], line["braces"])]
            types = [made; split_types(line["types"])]
            write_line(start, types, separator) = string(isempty(made) ? start : first(types), "(", join(types[length(made)+1:end], separator), ")")
            sorted = rename_slot_types(short -> string("~", long_numbers[short]), types)
            shown = [replace(type, r"~\w+" => number -> string(short_numbers[number[2:end]])) for type in sorted]
            key = write_line(owner, rename_slot_types(short -> keys[short], types), ",")
            push!(methods, sprint(write_number!, write_line(line["owner"], shown, ", "), compute_long_number(key)))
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

# Gives a converted program to Giulia, and reads what Giulia says about each definition.
#
# The converter starts a server of Giulia with a new store for each report, because a
# fault of the server can leave a store that refuses each later edit.
#
# The command `giulia set <branch> --from <program> --whole` takes the whole program as
# one text. When the reader of Giulia refuses a definition, it stores nothing and names
# each such definition. So the converter sends the program again without them, and the
# checker of Giulia then says what it refuses.

"""
What Giulia says about one definition:

- `:accepted`,
- `:refused`, with its first message,
- `:blocked`, when it has no error of its own and needs a definition with an error, also
  through other definitions. The checker of Giulia does not know the types behind such a
  call.
- `:unknown`, when Giulia only says that another definition is not there.
"""
struct GiuliaVerdict
    outcome::Symbol
    message::String
end

"""
What Giulia says about a program. `verdicts` has an entry for each definition that the
converter sent, by its index. `version` names the version of Giulia. `lost` has each
error whose definition the converter did not find.
"""
struct GiuliaAnswer
    version::String
    verdicts::Dict{Int, GiuliaVerdict}
    lost::Vector{String}
end

"""
Give the program to a new store of Giulia. `giulia_file` is the file `giulia` that a
checkout of Giulia builds in its root folder.

The first request has the definitions that the table accepts. The second one has the
refused methods too, to find a row of the table that is old. No request has a method
with the name of an abstract type, because Giulia then refuses the text as a whole.
"""
function ask_giulia(program::ConvertedProgram, giulia_file::String)
    version = readchomp(`git -C $(dirname(giulia_file)) rev-parse --short HEAD`)
    answer = GiuliaAnswer(version, Dict(), [])
    run_giulia_server(command -> judge_program!(answer, program, command), giulia_file)
    return answer
end

"""
Start a server with a new store, call `ask` with the file of its command, and stop the
server. The server gives each new thing a random key, and the order of its checks follows
the keys. So a fixed seed is necessary for two reports with the same numbers.
"""
function run_giulia_server(ask, giulia_file::String)
    mktempdir() do parent
        for attempt in 1:5
            folder = joinpath(parent, string("store-", attempt))
            output = Pipe()
            server = run(pipeline(addenv(Cmd(`$giulia_file start $folder`; dir = dirname(giulia_file)), "GIULIA_SEED" => "1"); stdout = output, stderr = output); wait = false)
            close(output.in)
            try
                lines = String[]
                while !eof(output)
                    push!(lines, readline(output))
                    occursin("The server is ready", lines[end]) && return ask(joinpath(folder, "giulia"))
                end
                attempt == 5 && error("the server of Giulia does not start: ", join(lines, " "))
            finally
                kill(server); wait(server)
            end
        end
    end
end

function judge_program!(answer::GiuliaAnswer, program::ConvertedProgram, command::String)
    verdicts = answer.verdicts
    can_send(converted) = !isempty(converted.text) && converted.definition.kind !== :other &&
        !any(reason -> reason.kind === :method_of_abstract_type, keys(converted.reasons))
    accepted = [index for (index, converted) in enumerate(program.definitions) if can_send(converted) && is_accepted(converted)]
    judge_definitions!(answer, program, accepted, accepted, command)
    good = filter(index -> haskey(verdicts, index) && verdicts[index].outcome in (:accepted, :blocked), accepted)
    refused = [index for (index, converted) in enumerate(program.definitions) if can_send(converted) && !is_accepted(converted) && converted.definition.kind === :method]
    judge_definitions!(answer, program, refused, [good; refused], command)
    return nothing
end

"Send the definitions `indices`, and write down the verdict of Giulia for each one of `judged`."
function judge_definitions!(result::GiuliaAnswer, program::ConvertedProgram, judged::Vector{Int}, indices::Vector{Int}, command::String)
    judged = Set(judged); verdicts = result.verdicts
    indices = keep_first_slots(program, sort(indices))
    stand_ins = find_missing_types(program, indices)
    type_names = find_type_names(program, indices, stand_ins)
    indices = filter(index -> !(program.definitions[index].thing in stand_ins) && !tests_missing_type(program.definitions[index], type_names), indices)
    for _ in 1:8
        text, places = join_texts(program, indices, stand_ins)
        answer = send_text(command, text)
        haskey(answer, "errors") || error("Giulia refuses the program: ", first(string(answer), 1000))
        errors = find_errors!(result.lost, program, indices, places, answer["errors"])
        for (index, message) in errors
            index in judged && (verdicts[index] = GiuliaVerdict(occursin(NEED_MESSAGES, message) ? :unknown : :refused, message))
        end
        if haskey(answer, "program")
            blocked = find_blocked(program, indices, keys(errors))
            foreach(index -> index in judged && get!(verdicts, index, GiuliaVerdict(index in blocked ? :blocked : :accepted, "")), indices)
            return verdicts
        end
        isempty(errors) && error("Giulia refuses a text that is no definition: ", first(string(answer["errors"]), 1000))
        filter!(index -> !haskey(errors, index), indices)
    end
    error("Giulia still refuses the text after eight rounds")
end

"The definitions of `indices` that need one of `wrong`, also through other definitions."
function find_blocked(program::ConvertedProgram, indices, wrong)
    users = Dict{Thing, Vector{Tuple{Int, Int}}}()
    for index in indices, need in program.definitions[index].needs
        push!(get!(users, need.thing, Tuple{Int, Int}[]), (index, need.count))
    end
    blocked = Set{Int}(); waiting = collect(Int, wrong)
    while !isempty(waiting)
        converted = program.definitions[pop!(waiting)]
        converted.thing === nothing && continue
        for (user, count) in get(users, converted.thing, ())
            can_call = converted.definition.kind !== :method || count == -1 || count in converted.counts
            can_call && !(user in blocked) && !(user in wrong) && (push!(blocked, user); push!(waiting, user))
        end
    end
    return blocked
end

"""
The types of the program that `indices` need and do not define. An abstract type stands
for each of them, so that Giulia can check the rest of a definition. A method with the
name of such a type is not sent, because the server of Giulia fails on a method of a
struct that has an error.
"""
function find_missing_types(program::ConvertedProgram, indices::Vector{Int})
    defined = Set(program.definitions[index].thing for index in indices if program.definitions[index].definition.kind in (:struct, :abstract_type))
    is_type(thing) = find_meaning(program.names, thing...).kind === :type
    things = Set{Thing}()
    for index in indices
        converted = program.definitions[index]
        foreach(need -> is_type(need.thing) && !(need.thing in defined) && push!(things, need.thing), converted.needs)
        thing = converted.thing
        thing === nothing || !is_own_thing(program.names, thing) || !is_type(thing) || thing in defined || push!(things, thing)
    end
    return things
end

"The names of all types that a text with the definitions `indices` has."
function find_type_names(program::ConvertedProgram, indices, stand_ins)
    names = Set{String}(["Vector", "Union", "Type", "Ptr", "Cvoid", "TypeParameter"])
    foreach(name -> push!(names, first(eachsplit(name, '{'))), values(GIULIA_TYPES))
    foreach(thing -> push!(names, get_name(program.names, thing)), stand_ins)
    for index in indices
        converted = program.definitions[index]
        converted.definition.kind in (:struct, :abstract_type) && converted.thing !== nothing && push!(names, get_name(program.names, converted.thing))
    end
    return names
end

"""
Whether a definition asks `value isa Name` for a type that the text does not have. Such
a definition is not sent, because the server of Giulia fails on a field of the value
after the test.
"""
tests_missing_type(converted::ConvertedDefinition, type_names) =
    any(test -> any(name -> !(name.match in type_names), eachmatch(r"\w+", test[1])), eachmatch(r" isa ([^()]+)\)", converted.text))

"One text with a group for each file, and the first line of each definition in it."
function join_texts(program::ConvertedProgram, indices::Vector{Int}, stand_ins = Set{Thing}())
    by_file = Dict{String, Vector{Int}}(); files = String[]
    for index in indices
        file = program.definitions[index].definition.file
        haskey(by_file, file) || push!(files, file)
        push!(get!(by_file, file, Int[]), index)
    end
    io = IOBuffer(); places = Tuple{Int, Int}[]
    print(io, "# group stand-ins.gl\n\n"); line = 3
    for name in sort!([get_name(program.names, thing) for thing in stand_ins])
        print(io, "abstract type ", name, " end\n\n"); line += 2
    end
    for file in files
        print(io, "# group ", get_group_name(program, file), "\n\n"); line += 2
        for index in by_file[file]
            text = program.definitions[index].text
            push!(places, (line, index))
            print(io, text, "\n\n"); line += count(==('\n'), text) + 2
        end
    end
    return String(take!(io)), places
end

get_group_name(program::ConvertedProgram, file::String) = replace(relpath(file, program.names.rules.root), r"^source/" => "", r"\.jl$" => ".gl")

"""
Give a text to Giulia as a whole program, and return its answer. The text goes into a
new branch, which starts from the empty program of the store and goes away after the
answer. So no request sees a definition of an earlier one.
"""
function send_text(command::String, text::String)
    ask(arguments; input = "") = read(pipeline(ignorestatus(`$command $arguments`); stdin = IOBuffer(input)), String)
    ask(["branch", "trial", "main"])
    number = read_json(ask(["list", "trial"]))["program"]
    answer = ask(["set", "trial", "--from", string(number), "--whole"]; input = text)
    ask(["delete-branch", "trial"])
    return read_json(answer)
end

"""
The first error of each definition that is more than a definition that is not there. The reader of Giulia names a line of the text, and
its checker names the slot of a definition. An error without a definition goes to `lost`.
"""
function find_errors!(lost::Vector{String}, program::ConvertedProgram, indices, places, entries)
    errors = Dict{Int, String}()
    slots = nothing
    for entry in entries
        if haskey(entry, "slot")
            slots === nothing && (slots = make_slot_table(program, indices))
            index = get(slots, sort_unions(replace(entry["slot"], " " => "")), nothing)
        else
            position = searchsortedlast(places, (entry["line"], typemax(Int)))
            index = position == 0 ? nothing : places[position][2]
        end
        message = entry["message"]
        if index === nothing
            push!(lost, string(get(entry, "slot", ""), ": ", message))
        elseif !haskey(errors, index) || occursin(NEED_MESSAGES, errors[index]) && !occursin(NEED_MESSAGES, message)
            errors[index] = message
        end
    end
    return errors
end

"The slot of a method is its name with its types, as Giulia writes them. So the head of the text gives the slot."
function make_slot_table(program::ConvertedProgram, indices)
    table = Dict{String, Int}()
    for index in indices
        slot = compute_slot(program.definitions[index])
        haskey(table, slot) || (table[slot] = index)
    end
    return table
end

"One definition for each slot, because a text of Giulia defines a slot one time. The later ones get no verdict."
keep_first_slots(program::ConvertedProgram, indices) = sort!(collect(values(make_slot_table(program, indices))))

function compute_slot(converted::ConvertedDefinition)
    head = first(eachsplit(converted.text, '\n'))
    kind = converted.definition.kind
    kind === :method || return String(first(eachsplit(replace(head, r"^(mutable struct|struct|abstract type|const|function) " => ""), ' ')))
    name = match(r"^function ([^(]+)\(", head)
    name === nothing && return head
    types = String[]
    for argument in split_arguments(head[length(name.match)+1:end])
        argument = first(split(argument, " = "))
        position = findfirst("::", argument)
        push!(types, position === nothing ? "Any" : argument[last(position)+1:end])
    end
    return sort_unions(replace(string(name[1], "(", join(types, ","), ")"), " " => ""))
end

"Giulia writes the types of a union in an order of its own, so the converter sorts them on both sides."
sort_unions(slot::AbstractString) = replace(slot, r"Union\{([^{}]*(?:\{[^{}]*\}[^{}]*)*)\}" => found -> string("Union{", join(sort(split(chop(found, head = 6, tail = 1), ',')), ","), "}"))

"The positional arguments at the start of `text`, which begins behind the `(` of a signature."
function split_arguments(text)
    arguments = String[]; depth = 0; start = 1; in_text = false
    for (index, letter) in pairs(text)
        if in_text
            letter == '"' && text[prevind(text, index)] != '\\' && (in_text = false)
        elseif letter == '"'
            in_text = true
        elseif letter in ('(', '{', '[')
            depth += 1
        elseif depth == 0 && letter in (',', ')', ';')
            part = strip(text[start:prevind(text, index)])
            isempty(part) || push!(arguments, part)
            letter == ',' || break
            start = nextind(text, index)
        elseif letter in (')', '}', ']')
            depth -= 1
        end
    end
    return arguments
end

# ── JSON ────────────────────────────────────────────────────────────────────

"Read a JSON value: a `Dict`, a `Vector`, a `String`, a number, a `Bool` or `nothing`."
read_json(text::String) = first(read_json_value(text, skip_spaces(text, 1)))

skip_spaces(text, index) = (while index <= ncodeunits(text) && codeunit(text, index) in b" \t\r\n"; index += 1; end; index)

function read_json_value(text::String, index::Int)
    letter = text[index]
    if letter == '{'
        object = Dict{String, Any}(); index = skip_spaces(text, index + 1)
        while text[index] != '}'
            name, index = read_json_text(text, index)
            index = skip_spaces(text, skip_spaces(text, index) + 1)
            object[name], index = read_json_value(text, index)
            index = skip_spaces(text, index)
            text[index] == ',' && (index = skip_spaces(text, index + 1))
        end
        return object, index + 1
    elseif letter == '['
        list = Any[]; index = skip_spaces(text, index + 1)
        while text[index] != ']'
            value, index = read_json_value(text, index)
            push!(list, value); index = skip_spaces(text, index)
            text[index] == ',' && (index = skip_spaces(text, index + 1))
        end
        return list, index + 1
    elseif letter == '"'
        return read_json_text(text, index)
    end
    word = match(r"\G[^,\]}\s]+", text, index).match
    value = word == "true" ? true : word == "false" ? false : word == "null" ? nothing : something(tryparse(Int, word), tryparse(Float64, word), Some(nothing))
    return value, index + ncodeunits(word)
end

function read_json_text(text::String, index::Int)
    io = IOBuffer(); index += 1
    while true
        byte = codeunit(text, index)
        byte == UInt8('"') && return String(take!(io)), index + 1
        if byte == UInt8('\\')
            sign = text[index+1]
            if sign == 'u'
                print(io, Char(parse(UInt32, text[index+2:index+5]; base = 16))); index += 6
            else
                print(io, sign == 'n' ? '\n' : sign == 't' ? '\t' : sign == 'r' ? '\r' : sign == 'b' ? '\b' : sign == 'f' ? '\f' : sign); index += 2
            end
        else
            write(io, byte); index += 1
        end
    end
end

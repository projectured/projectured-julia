# The program "key press" of the comparison of the JSON editor in Giulia and in Julia. It has no window.
#
# It reads a document and a list of keys from a file, opens the document and draws it. Then it reads requests from a second file, one on each line, and
# writes one line for each into a third file. The files can be `/dev/stdin` and `/dev/stdout`:
#
#     press <count>    gives the document the next keys of the list, which starts again at its end: `pressed <count> <nanoseconds>`
#     times <count>    does the same, and answers with the nanoseconds of each key: `times <nanoseconds>...`
#     draw <count>     prints the whole document again each time: `times <nanoseconds>...`
#     walk <count>     reads each cell of the picture again, when none has something to compute: `times <nanoseconds>...`
#     write <file>     writes the document and the picture as text into a file: `written`
#     facts            the memory that the language counts: the answer of the function that the caller gives
#     stop             ends the program, as the end of the input does
#
# So one program gives each number at the moment when the caller asks for it. The converter writes this module as text of Giulia.

module EditorMeasure

using Test
using ProjecturedJSON.JsonModule: JsonArray, JsonBool, JsonInsertion, JsonNull, JsonNumber, JsonObject, JsonObjectEntry, JsonString
using ProjecturedKernel.CellModule: ReactiveCell
using ProjecturedKernel.DocumentModule: Document
using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ProjectionModule: print_document, read_intent
using ProjecturedKernel.ReferenceModule: @reference
using ProjecturedKernel.SelectionModule: replace_selection!
using ProjecturedPlatform.GraphicsModule: LayoutDirection, layout_horizontal, layout_none
using ..EditorKeyPress: KeyPressHost, make_example_projection, read_all_cells

"The first line behind a document in a file of input."
const KEYS_LINE = "keys"

"""
Read the document that starts at the line `place`, and give it with the place of the line behind it.

The first character of a line names what it holds: `"` a text, `#` a whole number, `~` a number with a fraction, `!` a truth value, `0` the null,
`?` an empty place, `[` and `]` a list, `{` and `}` an object, and `:` the name of the next value of an object.
"""
function read_document(lines::Vector{String}, place::Int)::Tuple{Document, Int}
    line = lines[place]
    kind, content = line[1], String(line[2:end])
    kind == '"' && return (JsonString(content), place + 1)
    kind == '#' && return (JsonNumber(parse(Int, content)), place + 1)
    kind == '~' && return (JsonNumber(parse(Float64, content)), place + 1)
    kind == '!' && return (JsonBool(content == "true"), place + 1)
    kind == '0' && return (JsonNull(), place + 1)
    kind == '?' && return (JsonInsertion(), place + 1)
    parts = Document[]
    next = place + 1
    if kind == '['
        while lines[next] != "]"
            element, next = read_document(lines, next)
            push!(parts, element)
        end
        return (JsonArray(parts), next + 1)
    end
    kind == '{' || error("no document starts with the line ", line)
    while lines[next] != "}"
        name = String(lines[next][2:end])
        value, next = read_document(lines, next + 1)
        push!(parts, JsonObjectEntry(name, value))
    end
    return (JsonObject(parts), next + 1)
end

"The key of a line: `press x` types a character, and `down left` presses a key without a character."
function read_key(line::String)::Union{KeyPress, KeyDown}
    startswith(line, "press ") && return KeyPress(line[end]; time = 0.0)
    startswith(line, "down ") && return KeyDown(Symbol(line[6:end]), ModifierKeys(); time = 0.0)
    error("no key has the line ", line)
end

"Open the document in its first text, and draw it."
function open_document(document, projection)::KeyPressHost
    replace_selection!(document, @reference(document, entries[1].value.value{2}))
    host = KeyPressHost(document, print_document(projection, document))
    read_all_cells(host.iomap.output)
    return host
end

"Give the document one key, and compute the parts of the picture that it changed. The rest of the picture stays, as in the window."
function take_key!(host::KeyPressHost, projection, key)
    operation = read_intent(projection, nothing, Intent(key), host.iomap).operation
    operation === nothing || evaluate_operation(host, operation)
    read_all_cells(host.iomap.output)
    return nothing
end

"Print the whole document again."
function draw_whole!(host::KeyPressHost, projection)
    host.iomap = print_document(projection, host.document)
    read_all_cells(host.iomap.output)
    return nothing
end

"The number of a direction in the picture. A value of an enumeration has no part in Julia, and the converted text writes it as a struct."
get_direction_number(direction::LayoutDirection)::Int = direction == layout_none ? 0 : direction == layout_horizontal ? 1 : 2

"""
Write each number, text, symbol and truth value that `root` reaches, one on each line and in one order. It reads each cell. It writes no name of
a type, because the converted program can have other names.
"""
function write_all_values(stream, root)
    seen = Base.IdSet{Any}()
    waiting = Any[root]
    while !isempty(waiting)
        value = pop!(waiting)
        if value === nothing
            println(stream, "nothing")
        elseif value isa Union{Number, String, Symbol, Char}
            println(stream, value)
        elseif value isa LayoutDirection
            println(stream, "direction ", get_direction_number(value))
        elseif value isa Union{Type, Function, AbstractDict}
            continue
        elseif !isbits(value) && value in seen
            println(stream, "again")
        else
            isbits(value) || push!(seen, value)
            if value isa ReactiveCell
                push!(waiting, value[])
            elseif value isa Vector
                println(stream, "list ", length(value))
                for item in value
                    push!(waiting, item)
                end
            else
                count = fieldcount(typeof(value))
                println(stream, "parts ", count)
                for index in 1:count
                    isdefined(value, index) && push!(waiting, getfield(value, index))
                end
            end
        end
    end
    return nothing
end

function write_result(host::KeyPressHost, path::String)
    open(path, "w") do stream
        println(stream, "document")
        write_all_values(stream, host.document)
        println(stream, "picture")
        write_all_values(stream, host.iomap.output)
    end
    return nothing
end

"""
Do the program with the document and the keys of the file `path` and the requests of the file `request_path`. The function `describe_memory` gives
the text for the request `facts`: each language counts its memory itself. The answers go into the file `answer_path`. With an empty `path`, the program ends
behind its first line.
"""
function run_editor_measure(path::String, request_path::String, answer_path::String, describe_memory)
    answers = open(answer_path, "w")
    println(answers, "started")
    flush(answers)
    if path == ""
        close(answers)
        return nothing
    end
    lines = readlines(path)
    document, next = read_document(lines, 1)
    lines[next] == KEYS_LINE || error("the line behind the document is not ", KEYS_LINE)
    keys = Union{KeyPress, KeyDown}[]
    foreach(line -> push!(keys, read_key(line)), lines[next+1:end])
    projection = make_example_projection()
    host = open_document(document, projection)
    println(answers, "ready")
    flush(answers)
    place = 0
    requests = open(request_path, "r")
    while true
        words = split(readline(requests), ' ')
        request = words[1]
        (request == "" || request == "stop") && break
        if request == "press"
            count = parse(Int, words[2])
            start = time_ns()
            for index in 1:count
                take_key!(host, projection, keys[mod1(place + index, length(keys))])
            end
            println(answers, "pressed ", count, " ", Int(time_ns() - start))
            place += count
        elseif request == "times" || request == "draw" || request == "walk"
            times = zeros(Int, parse(Int, words[2]))
            for index in 1:length(times)
                start = time_ns()
                if request == "draw"
                    draw_whole!(host, projection)
                elseif request == "walk"
                    read_all_cells(host.iomap.output)
                else
                    take_key!(host, projection, keys[mod1(place + index, length(keys))])
                end
                times[index] = Int(time_ns() - start)
            end
            request == "times" && (place += length(times))
            println(answers, "times ", join(times, " "))
        elseif request == "write"
            write_result(host, String(words[2]))
            println(answers, "written")
        elseif request == "facts"
            println(answers, describe_memory())
        else
            error("no request has the name ", request)
        end
        flush(answers)
    end
    close(requests)
    close(answers)
    return nothing
end

function test_editor_measure()
    @testset "a document and a key of the input" begin
        document, next = read_document(["{", ":name", "\"Alice", ":ages", "[", "#30", "]", "}", KEYS_LINE], 1)
        @test next == 9
        @test document.entries[1].value.value == "Alice"
        @test document.entries[2].value.elements[1].value == 30
        @test read_key("press x").char == 'x'
        @test read_key("down left").key === :left
    end
    @testset "the start without a document" begin
        @test run_editor_measure("", "", "/dev/null", () -> "facts") === nothing
    end
end

end

# The written result types of a trial. A list names methods by the text of their signature, and the text for Giulia gets a result type for the first ones of the list.

"""
Put the result types of the list `file` into `text`, for the lines of the list with a number of at most `last`. A line has a number,
the type, and the signature up to its `)`, with a tab between them and with the escapes of a string literal. A signature that the text does
not have exactly one time, or that has a type, stays, and `io` gets a line about it. No line of the text moves.
"""
function write_result_types(io::IO, text::String, file::String, last::Int)
    places = Tuple{Int, String}[]
    for line in eachline(file)
        number, type, signature = split(line, '\t')
        parse(Int, number) <= last || continue
        found = findall(string('\n', unescape_string(signature)), text)
        place = length(found) == 1 ? Base.last(only(found)) : 0
        if place == 0 || startswith(SubString(text, nextind(text, place)), "::")
            println(io, "no result type for row ", number, ", which the text has ", length(found), " times: ", first(signature, 200))
        else
            push!(places, (place, type))
        end
    end
    sort!(places)
    parts = String[]; start = 1
    for (place, type) in places
        push!(parts, text[start:place], "::", type); start = nextind(text, place)
    end
    println(io, length(places), " methods get a written result type")
    return string(join(parts), SubString(text, start))
end

"The text for Giulia, with the result types of the list that the variable `RESULT_TYPES` of the environment names, and of it the first `RESULT_TYPE_COUNT` rows."
write_trial_types(text::String) = haskey(ENV, "RESULT_TYPES") ? write_result_types(stderr, text, ENV["RESULT_TYPES"], parse(Int, ENV["RESULT_TYPE_COUNT"])) : text

# julia ResultTypes.jl <text> <list> <count>: puts the types into the file <text>.
abspath(PROGRAM_FILE) == @__FILE__() && write(ARGS[1], write_result_types(stdout, read(ARGS[1], String), ARGS[2], parse(Int, ARGS[3])))

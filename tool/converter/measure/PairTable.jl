# The table with both languages: each row has the number of Giulia, the number of Julia, and Giulia divided by Julia.

"""
One row of the table with both languages. `target` is the largest value of Giulia divided by Julia that the user expects: 1 in general, and 0.1 for a change with
its tests. A place of a number is its group, its name and its program.
"""
struct NumberPair
    title::String
    target::Float64
    julia::NTuple{3, String}
    giulia::NTuple{3, String}
end

"The pairs of the table, for compiles with `where_text`, such as `8 cores`."
function make_number_pairs(where_text::AbstractString)
    package, file, built = "converted, package", "converted, the package builder without metadata", "Giulia, small executable"
    pairs = NumberPair[]
    for name in EDIT_NAMES
        push!(pairs, NumberPair("$name, until every test has a known result", 0.1, ("Tests", "$name, until $EVERY_TEST, new process, $where_text, time", package),
            ("Tests", "$name, until $EVERY_TEST, $where_text, time", "Giulia")))
    end
    add!(title, target, group, name, julia_program, giulia_name, giulia_program) = push!(pairs, NumberPair(title, target, (group, name, julia_program), (group, giulia_name, giulia_program)))
    add!("the whole text from nothing, until every test has a known result", 1.0, "Tests", "all tests, first run, with the compile of the program, $where_text, time", package, "", "")
    pairs[end] = NumberPair(pairs[end].title, 1.0, pairs[end].julia, ("Compile", "from nothing, $where_text, time", "Giulia"))
    add!("the whole text from nothing, until the program can run", 1.0, "Compile", "from nothing, $where_text, time", package, "from nothing, $where_text, time", "Giulia")
    add!("the largest memory of the compile from nothing", 1.0, "Compile", "from nothing, $where_text, largest memory", package, "from nothing, $where_text, largest memory", "Giulia")
    add!("the executable after an edit of one small function", 0.1, "Compile", "the executable after an edit of one small function, $where_text, time", "converted, the package builder",
        "the executable after an edit of one small function, $where_text, time", "Giulia, executable")
    add!("all tests again, nothing to compile", 1.0, "Tests", "all tests, first run, the program is compiled, $where_text, time", package, "all tests again, nothing to compile, $where_text, time", "Giulia")
    for (group, name) in ["Size" => "the executable, with its image", "Size" => "the folder that a person gets", "Size" => "the archive", "Start" => "to the first line of the program",
        "Start" => "to the first picture, files in the memory", "Start" => "to the first picture, files on the disk", "Start" => "the first key press after the start",
        "Speed" => "one key press, the middle one", "Speed" => "one key press, the slowest one of 100", "Speed" => "one full draw",
        "Speed" => "one walk through the picture, nothing to compute", "Speed" => "one key press without the walk", "Speed" => "one full draw without the walk",
        "Speed" => "1,000 keys, processor time",
        "Speed" => "1,000 keys, instructions", "Speed" => "1,000 keys without the walks, instructions", "Speed" => "the longest stop of the garbage collector in 10,000 keys", "Memory of the run" => "after the first picture, all",
        "Memory of the run" => "the largest memory", "Memory of the run" => "new values of one key press"]
        add!(name, 1.0, group, name, file, name, built)
    end
    for name in ["the executable, with its image", "from its start to its end"]
        add!("the smallest program: $name", 1.0, "The smallest program", name, "the smallest program, the package builder without metadata", name, built)
    end
    return pairs
end

"""
Write the pairs that both languages have, those that miss the target first. A row that only one language has stands in a table behind them, with the reason if
the rows have one.
"""
function write_pair_table(stream::IO, julia_rows::Vector{TableRow}, giulia_rows::Vector{TableRow}, where_text::AbstractString)
    find_row(rows, place) = (index = findlast(row -> (row.group, row.name, row.program) == place, rows); index === nothing ? nothing : rows[index])
    find_processor_row(rows, place) = endswith(place[2], ", time") ? find_row(rows, (place[1], chopsuffix(place[2], ", time") * ", processor time", place[3])) : nothing
    describe(row) = row === nothing ? "not measured" : row isa TextRow ? row.text : format_values(row)
    describe_processor(row) = row === nothing ? "" : format_values(row)
    whole, open = [], []
    for pair in make_number_pairs(where_text)
        giulia, julia = find_row(giulia_rows, pair.giulia), find_row(julia_rows, pair.julia)
        giulia isa MeasuredRow && julia isa MeasuredRow || (push!(open, (pair, giulia, julia)); continue)
        ratio = median(giulia.values) / median(julia.values)
        push!(whole, (; pair, giulia, julia, ratio, miss = ratio / pair.target))
    end
    println(stream, "\n## Giulia and Julia\n\n| Number | Giulia | its processor time | Julia | its processor time | Giulia / Julia | Target | Holds |\n|---|---|---|---|---|---|---|---|")
    for row in sort(whole; by = row -> -row.miss)
        println(stream, "| ", join([row.pair.title, describe(row.giulia), describe_processor(find_processor_row(giulia_rows, row.pair.giulia)), describe(row.julia),
            describe_processor(find_processor_row(julia_rows, row.pair.julia)), string(round(row.ratio; sigdigits = 2)), string(row.pair.target), row.miss <= 1 ? "yes" : "**no**"], " | "), " |")
    end
    isempty(open) || println(stream, "\n## Rows with one language\n\n| Number | Giulia | Julia |\n|---|---|---|")
    foreach(((pair, giulia, julia),) -> println(stream, "| ", pair.title, " | ", describe(giulia), " | ", describe(julia), " |"), open)
    return nothing
end

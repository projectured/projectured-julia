# The rows of the plan for the program in Giulia. Each function gives the rows of one group.

"The rows for some equal requests: the time, the processor time, and the largest memory of the server with all its processes."
function make_request_rows(group, name, label, counts::Vector{RequestCounts})
    rows = TableRow[MeasuredRow(group, "$name, time", "s", label, [count.seconds for count in counts]),
        MeasuredRow(group, "$name, processor time", "s", label, [count.processor_seconds for count in counts])]
    memory = filter(>(0), [count.memory for count in counts])
    isempty(memory) || append!(rows, [MeasuredRow(group, "$name, largest memory", "bytes", label, memory),
        TextRow(group, "$name, the parts of the largest memory", label, argmax(count -> count.memory, counts).memory_parts)])
    return rows
end

"What the server did for an edit, in words: the tests that ran again, and the functions that it compiled."
function describe_work(counts::RequestCounts)
    tests = counts.answer["tests"]
    return "$(tests["ran_count"]) tests ran, and $(tests["compiled_count"]) functions compiled"
end

"""
The rows of the four edits. One request sends the changed definitions. The server compiles them, runs each test that the edit reaches and each test that can see
the outside, and answers with the errors and the results. Each other test keeps its result, so then every test has a known result. A second request runs only
the tests that can see the outside, which shows their part of the time. A third request, which does not count, runs all tests, and it must find the same
results. The first round of an edit reads the memory, and the later rounds give the times.
"""
function measure_edits(store::GiuliaStore, text::String, label, rounds, cores)
    where_text, definitions, rows = describe_cores(cores), read_definitions(text), TableRow[]
    expected, number = read_test_results(ask_store(store, ["test", "main", "--all"])), find_program_number(store, "main")
    for (index, edit) in enumerate(make_text_edits(text))
        edits, repeats = RequestCounts[], RequestCounts[]
        for round in 0:rounds
            edited = read_definitions(apply_edit!(Dict("" => text), edit, 100 * index + round)[""])
            counts_memory = round == 0
            answer = edit_branch(store, "main", number, definitions, edited; counts_memory)
            push!(repeats, ask_store(store, ["test", "main", "--all"]))
            tests = ask_store(store, ["test", "main", "--again", "--all"])
            read_test_results(tests) == expected && isempty(tests.answer["changed"]) ||
                error("after the edit `$(edit.name)`, the tests give $(read_test_results(tests)), and not $expected; changed: $(tests.answer["changed"])")
            push!(edits, answer)
            number = get_program_number(edit_branch(store, "main", get_program_number(answer), edited, definitions))
        end
        # The times of the first round have the reads of the memory in them.
        clean(counts) = [RequestCounts(count.answer, count.seconds, count.processor_seconds, first(counts).memory, first(counts).memory_parts) for count in counts[2:end]]
        append!(rows, make_request_rows("Tests", "$(edit.name), until $EVERY_TEST, $where_text", label, clean(edits)))
        append!(rows, [MeasuredRow("Tests", "$(edit.name), the tests that run each time, $where_text, time", "s", label, [count.seconds for count in repeats[2:end]]),
            TextRow("Tests", "$(edit.name), the work of the server", label, "$(describe_work(last(edits))); $(length(get(last(repeats).answer, "ran", []))) tests run each time")])
    end
    return rows
end

"The rows of all tests that run again. The machine code is there, and no kept result counts."
function measure_all_tests(store::GiuliaStore, label, rounds, cores)
    counts = [ask_store(store, ["test", "main", "--again", "--all"]) for _ in 1:rounds]
    results = read_test_results(last(counts))
    return append!(make_request_rows("Tests", "all tests again, nothing to compile, $(describe_cores(cores))", label, counts),
        TableRow[MeasuredRow("Tests", "the tests that pass", "", label, [Float64(results.passed)]), MeasuredRow("Tests", "the tests that fail", "", label, [Float64(length(results.failed))])])
end

"""
The rows of the first program: the whole text goes into a new store that has the library of the language, and all tests run. The library is ready before, as
that of Julia is. Its load and the first start, which compiles the server of the store, have rows of their own. The guide for an agent loads the library from
the checkout, with each commit of its history, so this load has a row too.
"""
function measure_whole_text(giulia, folder, text::String, label, cores)
    rm(folder; recursive = true, force = true)
    store, seconds = start_store(giulia, folder; cores)
    used, size, history = try
        loaded = load_program(store, giulia, text; counts_memory = true)
        loaded, compute_store_sizes(store).all, ask_store(store, ["load", joinpath(dirname(giulia), "library"), "library-history"])
    finally
        stop_store!(store)
    end
    rm(folder; recursive = true)
    where_text = describe_cores(cores)
    return [make_request_rows("Compile", "from nothing, $where_text", label, [used.program]);
        make_request_rows("Compile", "the library of the language, from a repository with one commit, $where_text", label, [used.library]);
        make_request_rows("Compile", "the library of the language, from the checkout with its history, $where_text", label, [history]);
        TableRow[MeasuredRow("Compile", "the first start of a new store, which compiles the server", "s", label, [seconds]),
            MeasuredRow("Size", "the store of the program", "bytes", label, [Float64(size)]),
            MeasuredRow("Compile", "the errors of the program", "", label, [Float64(length(read_errors(used.program)))])]]
end

"The ways to an executable, with the options of `giulia build`."
const GIULIA_WAYS = ["executable" => String[], "small executable" => ["--small"], "small executable for each x86-64 processor" => ["--small", "--processor", "x86-64"]]

get_executable_file(folder::AbstractString, way) = joinpath(folder, replace(way, ' ' => '-'), "key-press")

"Build the executables of `main`, and give the rows of their builds and their sizes. The file is all that a person gets, beside the fonts."
function measure_executables(store::GiuliaStore, folder, text::String, label, cores)
    where_text, rows = describe_cores(cores), TableRow[]
    build(path, options) = (mkpath(dirname(path)); ask_store(store, ["build", "main", "run_comparison(Vector{String})", path, options...]; counts_memory = true))
    for (way, options) in GIULIA_WAYS
        path = get_executable_file(folder, way)
        append!(rows, make_request_rows("Compile", "the build of the file, the program is compiled, $where_text", "$label, $way", [build(path, options)]))
        archive = tempname() * ".tar.xz"
        run(pipeline(`tar -c -C $(dirname(path)) $(basename(path))`, `xz -6 -T4 -c`, archive))
        append!(rows, [MeasuredRow("Size", name, "bytes", "$label, $way", [Float64(size)]) for (name, size) in
            ["the executable, with its image" => filesize(path), "the folder that a person gets" => compute_folder_size(dirname(path)), "the archive" => filesize(archive)]])
        rm(archive)
    end
    definitions, edit = read_definitions(text), first(make_text_edits(text))
    edited = read_definitions(apply_edit!(Dict("" => text), edit, 900)[""])
    answer = edit_branch(store, "main", find_program_number(store, "main"), definitions, edited)
    built = build(joinpath(folder, "edited", "key-press"), String[])
    edit_branch(store, "main", get_program_number(answer), edited, definitions)
    return append!(rows, make_request_rows("Compile", "the executable after an edit of one small function, $where_text", "$label, executable", [join_counts(answer, built)]))
end

const SMALL_PROGRAM = "function print_start(arguments::Vector{String})\n    println(\"started\")\nend\n"

"The rows of the smallest program, which prints one line and ends. It has a branch of its own, without the program."
function measure_small_program(store::GiuliaStore, folder, label, starts)
    ask_store(store, ["branch", "small", LIBRARY_BRANCH])
    ask_store(store, ["set", "small", "--from", find_program_number(store, "small")]; input = SMALL_PROGRAM)
    path = joinpath(folder, "small", "started")
    mkpath(dirname(path))
    ask_store(store, ["build", "small", "print_start(Vector{String})", path, "--small"])
    times = map(1:starts) do _
        start = time_ns()
        readchomp(`$path`) == "started" || error("the smallest program printed another line")
        (time_ns() - start) / 1e9
    end
    ask_store(store, ["delete-branch", "small"])
    return TableRow[MeasuredRow("The smallest program", "the executable, with its image", "bytes", "$label, small executable", [Float64(filesize(path))]),
        MeasuredRow("The smallest program", "from its start to its end", "s", "$label, small executable", times)]
end

"The rows of the run of the executable. Giulia counts no memory for a program, so the row of the new values has the reason."
function measure_run(command::Cmd, input, label, counts; log)
    made = "new values of one key press"
    memory = filter(row -> row.name != made, measure_memory(command, input, label, counts; log))
    return [measure_start(command, input, label, counts; folder = dirname(first(command.exec)), log); measure_speed(command, input, label, counts; log); memory;
        TableRow[TextRow("Memory of the run", made, label, "not possible yet: Giulia gives a program no count of its memory")]]
end

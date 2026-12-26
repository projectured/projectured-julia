# The compiles after an edit: a new process, an open session with Revise, and the executable.

"""
An edit of the program. Each change has a text of the source, its new text, and how many times the old text stands in the file. `NUMBER` in the new text
is another number in each edit, so no compile is kept.
"""
struct SourceEdit
    name::String
    changes::Vector{@NamedTuple{file::String, old::String, new::String, times::Int}}
end

make_change(file, old, new; times = 1) = (; file, old, new, times)

"The change that puts a line behind the head of a function."
make_line_change(file, head, line) = make_change(file, head * "\n", "$head\n    $line\n")

const SMALL_EDIT_LINE = "str == \"edit NUMBER\" && error(\"edit NUMBER\")"
const REACHED_EDIT_LINE = "c.is_provisional && c.computation === nothing && error(\"edit NUMBER\")"
const HOST_CALL = "KeyPressHost(document, print_document(projection, document))"
const EDITED_HOST_CALL = "KeyPressHost(document, print_document(projection, document), NUMBER)"
make_field_change(file) = make_change(file, "    document::Any\n    iomap::Any\n", "    document::Any\n    iomap::Any\n    edit_NUMBER::Int\n")

const EDIT_NAMES = (small = "after an edit of one small function", reached = "after an edit of a function that most others reach", field = "after a new field in a struct")

"The three edits of the plan. For the control, the files stand in the copy of the packages and in the package of the program."
function make_edits(program::JuliaProgram)
    source, package = joinpath(program.folder, "checkout", "source"), joinpath(get_package_folder(program), "src")
    small_head = "function _text_insert(text::TextBlock, str::AbstractString, selection = text.selection)"
    if program.text === nothing
        key_press = joinpath(package, "EditorKeyPress.jl")
        return [SourceEdit(EDIT_NAMES.small, [make_line_change(joinpath(source, "platform", "text", "TextDocument.jl"), small_head, SMALL_EDIT_LINE)]),
            SourceEdit(EDIT_NAMES.reached, [make_line_change(joinpath(source, "kernel", "cell", "ReactiveCell.jl"), "function Base.getindex(c::ReactiveCell)", REACHED_EDIT_LINE)]),
            SourceEdit(EDIT_NAMES.field, [make_field_change(key_press), make_change(key_press, HOST_CALL, EDITED_HOST_CALL),
                make_change(joinpath(package, "EditorMeasure.jl"), HOST_CALL, EDITED_HOST_CALL)])]
    end
    find_part(text) = only(filter(file -> contains(read(file, String), text), readdir(joinpath(package, "text"); join = true)))
    reached_head, field_text = "function Base.getindex(c::ReactiveCell{T})::T where {T}", "mutable struct KeyPressHost\n"
    call_files = filter(file -> contains(read(file, String), HOST_CALL), readdir(joinpath(package, "text"); join = true))
    call_changes = [make_change(file, HOST_CALL, EDITED_HOST_CALL; times = count(HOST_CALL, read(file, String))) for file in call_files]
    sum(change -> change.times, call_changes) == 2 || error("the text does not make the host of the key press at two places")
    return [SourceEdit(EDIT_NAMES.small, [make_line_change(find_part(small_head * "\n"), small_head, SMALL_EDIT_LINE)]),
        SourceEdit(EDIT_NAMES.reached, [make_line_change(find_part(reached_head * "\n"), reached_head, REACHED_EDIT_LINE)]),
        SourceEdit(EDIT_NAMES.field, [make_field_change(find_part(field_text)); call_changes])]
end

"Put the edit with the number `number` into the source, run `action`, and put the source back."
function with_edit(action, edit::SourceEdit, number::Integer)
    files = unique(change.file for change in edit.changes)
    kept = Dict(file => read(file, String) for file in files)
    texts = copy(kept)
    for change in edit.changes
        found = count(change.old, texts[change.file])
        found == change.times || error("the text of the edit `$(edit.name)` is $found times in $(change.file), and not $(change.times) times")
        texts[change.file] = replace(texts[change.file], change.old => replace(change.new, "NUMBER" => string(number)))
    end
    foreach(file -> write(file, texts[file]), files)
    try
        return action()
    finally
        foreach(file -> write(file, kept[file]), files)
    end
end

"The code of an open session. It takes a line for each edit, and answers with the time of the revision, and with the time of the first key press or of all tests behind it."
const SESSION_CODE = """
    using Revise, $PROGRAM_NAME
    request_path, input, work = ARGS[1:3]
    requests = tempname(); write(requests, "times 1\\nstop\\n")
    $RUN_TESTS_CODE
    # A test can print, and the command reads only the lines of this session.
    run_work() = redirect_stdout(work == "tests" ? () -> run_tests(ARGS[4:end]) : () -> Base.invokelatest($PROGRAM_NAME.run_program, [input, requests, "/dev/null"]), devnull)
    run_work(); run_work()
    println("ready")
    lines = open(request_path)
    while readline(lines) == "revise"
        start = time_ns()
        while isempty(Revise.revision_queue) && time_ns() - start < 10_000_000_000
            sleep(0.001)
        end
        Revise.revise(; throw = true)
        revised = time_ns()
        run_work()
        println("revised ", Int(revised - start), " ", Int(time_ns() - revised))
    end
    """

"""
Give `action` an open session with Revise: a function that waits for the edit that the command saved, the process id, and what the first edit of the session
used. The first edit also compiles functions of Revise, so it has a row of its own. `work` is `["key"]` for the
first draw and one key, `["tests"]` for all tests, or `["tests"]` with the names of some of them. The time starts when the file is saved.
"""
function with_session(action, program::JuliaProgram, tools::JuliaTools, first_edit, work)
    revise = joinpath(tools.folder, "revise")
    command = make_julia_command(program, `-e $SESSION_CODE --`)
    command = addenv(command, "JULIA_LOAD_PATH" => "@:$revise:@stdlib", "JULIA_DEPOT_PATH" => "$(joinpath(program.folder, "depot")):$(get_tool_depot(tools)):$KEPT_DEPOT:")
    request_path = tempname()
    run(`mkfifo $request_path`)
    requests = open(request_path, "r+")
    process = open(pipeline(wrap_command(command, `$(command.exec) $request_path $(get_input_file(program)) $work`); stderr = get_log_file(program), append = true))
    readline(process) == "ready" || error("the session with Revise did not start, see $(get_log_file(program))")
    process_id = getpid(process)
    function revise_once()
        before, start = read_processor_seconds(process_id), time_ns()
        println(requests, "revise"); flush(requests)
        words = split(readline(process))
        length(words) == 3 || error("the session with Revise did not take the edit, see $(get_log_file(program))")
        return (seconds = parse(Float64, words[2]) / 1e9, total = (time_ns() - start) / 1e9, processor = read_processor_seconds(process_id) - before)
    end
    first_answer = with_edit(revise_once, first_edit, 1000)
    revise_once()
    answer = action(revise_once, process_id, first_answer)
    println(requests, "stop"); flush(requests)
    wait(process); close(requests); rm(request_path)
    return answer
end

"Do an edit `counts.compiles` times in an open session, and give what each one used."
measure_revisions(revise_once, edit::SourceEdit, counts, first_number) = map(1:counts.compiles) do number
    answer = with_edit(revise_once, edit, first_number + number)
    revise_once()
    return answer
end

"The rows of an open session with Revise. The session stays open for all edits, as a person works."
measure_session(program::JuliaProgram, tools::JuliaTools, edits, label, counts) = with_session(program, tools, first(edits), ["key"]) do revise_once, process_id, first_answer
    rows = TableRow[MeasuredRow("Compile", "$(first(edits).name), the first edit of an open session, with the first draw and key behind it", "s", label, [first_answer.total])]
    for (index, edit) in enumerate(edits)
        found = measure_revisions(revise_once, edit, counts, 1000 + 100 * index)
        append!(rows, [MeasuredRow("Compile", "$(edit.name), open session, until the edit is in", "s", label, [answer.seconds for answer in found]),
            MeasuredRow("Compile", "$(edit.name), open session, with the first draw and key behind it", "s", label, [answer.total for answer in found]),
            MeasuredRow("Compile", "$(edit.name), open session, processor time", "s", label, [answer.processor for answer in found])])
    end
    return push!(rows, MeasuredRow("Compile", "the open session after all edits, largest memory", "bytes", label, [read_largest_memory(process_id)]))
end

"The rows of the compile in new processes, with `cores` processors. The package stays compiled without an edit."
function measure_compile(program::JuliaProgram, edits, label, counts, cores)
    where_text = describe_cores(cores)
    from_nothing = map(1:counts.compiles) do _
        # The compile of the package does not read the base image of an executable.
        empty_depot!(program; keeps_base = true)
        compile_package(program; cores)
    end
    rows = make_count_rows("Compile", "from nothing, $where_text", label, from_nothing)
    for (index, edit) in enumerate(edits)
        found = map(number -> with_edit(() -> compile_package(program; cores), edit, 100 * cores + 10 * index + number), 1:counts.compiles)
        append!(rows, make_count_rows("Compile", "$(edit.name), new process, $where_text", label, found))
    end
    compile_package(program; cores)
    return rows
end

"The compile that is left while the program runs, as a package: the number of the functions, and their time."
function measure_left_compile(program::JuliaProgram, label)
    trace, compiled = tempname(), tempname()
    command = make_julia_command(program, `--trace-compile=$trace -e "using $PROGRAM_NAME; $PROGRAM_NAME.run_program(ARGS)" --`)
    with_program(live -> (ask(live, "press 1000"); ask(live, "draw 1")), addenv(command, "KEY_PRESS_COMPILED" => compiled), get_input_file(program); log = get_log_file(program))
    return TableRow[MeasuredRow("Compile", "functions that compile while the program runs", "functions", label, [Float64(countlines(trace))]),
        MeasuredRow("Compile", "the time of the compiles while the program runs", "s", label, [parse(Float64, read(compiled, String)) / 1e9])]
end

"The time of the compiles that an executable does in 20,000 keys and 20 full draws. A good build leaves none for the program."
function measure_executable_compile(command::Cmd, input, label; log)
    compiled = tempname()
    with_program(live -> (ask(live, "press 20000"); ask(live, "draw 20")), addenv(command, "KEY_PRESS_COMPILED" => compiled), input; log)
    return MeasuredRow("Compile", "the time of the compiles while the program runs", "s", label, [parse(Float64, read(compiled, String)) / 1e9])
end

"The longest stop of the garbage collector while the program takes keys. The first 1,000 keys do not count."
function measure_longest_stop(command::Cmd, input, label)
    log = tempname()
    first_count = with_program(addenv(command, "KEY_PRESS_STOPS" => "yes"), input; log) do program
        ask(program, "press 1000")
        kept = count(contains("GC: pause"), eachline(log))
        ask(program, "press 10000")
        return kept
    end
    stops = [parse(Float64, match(r"GC: pause ([\d.]+)ms", line)[1]) / 1e3 for line in eachline(log) if contains(line, "GC: pause")][first_count+1:end]
    rm(log)
    return TableRow[MeasuredRow("Speed", "the longest stop of the garbage collector in 10,000 keys", "s", label, [maximum(stops; init = 0.0)]),
        MeasuredRow("Speed", "the stops of the garbage collector in 10,000 keys", "stops", label, [Float64(length(stops))])]
end

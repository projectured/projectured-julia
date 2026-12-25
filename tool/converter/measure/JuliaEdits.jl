# The compiles after an edit: a new process, an open session with Revise, and the executable.

"An edit of the program. Each pair has a text of the source and its new text. `NUMBER` in the new text is another number in each edit, so no compile is kept."
struct SourceEdit
    name::String
    changes::Vector{@NamedTuple{file::String, old::String, new::String}}
end

"The three edits of the plan for the control. The files stand in the copy of the packages, and in the package of the program."
function make_control_edits(program::JuliaProgram)
    source, package = joinpath(program.folder, "checkout", "source"), joinpath(get_package_folder(program), "src")
    insert_line(file, head, line) = [(file = file, old = head * "\n", new = "$head\n    $line\n")]
    return [
        SourceEdit("after an edit of one small function", insert_line(joinpath(source, "platform", "text", "TextDocument.jl"),
            "function _text_insert(text::TextBlock, str::AbstractString, selection = text.selection)", "str == \"edit NUMBER\" && error(\"edit NUMBER\")")),
        SourceEdit("after an edit of a function that most others reach", insert_line(joinpath(source, "kernel", "cell", "ReactiveCell.jl"),
            "function Base.getindex(c::ReactiveCell)", "c.is_provisional && c.computation === nothing && error(\"edit NUMBER\")")),
        SourceEdit("after a new field in a struct", [
            (file = joinpath(package, "EditorKeyPress.jl"), old = "    document::Any\n    iomap::Any\n", new = "    document::Any\n    iomap::Any\n    edit_NUMBER::Int\n"),
            (file = joinpath(package, "EditorKeyPress.jl"), old = "KeyPressHost(document, print_document(projection, document))", new = "KeyPressHost(document, print_document(projection, document), NUMBER)"),
            (file = joinpath(package, "EditorMeasure.jl"), old = "KeyPressHost(document, print_document(projection, document))", new = "KeyPressHost(document, print_document(projection, document), NUMBER)")])]
end

"Put the edit with the number `number` into the source, run `action`, and put the source back."
function with_edit(action, edit::SourceEdit, number::Integer)
    files = unique(change.file for change in edit.changes)
    kept = Dict(file => read(file, String) for file in files)
    texts = copy(kept)
    for change in edit.changes
        count(change.old, texts[change.file]) == 1 || error("the text of the edit `$(edit.name)` is not one time in $(change.file)")
        texts[change.file] = replace(texts[change.file], change.old => replace(change.new, "NUMBER" => string(number)))
    end
    foreach(file -> write(file, texts[file]), files)
    try
        return action()
    finally
        foreach(file -> write(file, kept[file]), files)
    end
end

"The code of an open session. It takes a line for each edit, and answers with the seconds of the revision and of the first key press behind it."
const SESSION_CODE = """
    using Revise, $PROGRAM_NAME
    request_path, input = ARGS
    requests = tempname(); write(requests, "times 1\\nstop\\n")
    run_key() = redirect_stdout(() -> Base.invokelatest($PROGRAM_NAME.run_program, [input, requests]), devnull)
    run_key(); run_key()
    println("ready")
    lines = open(request_path)
    while readline(lines) == "revise"
        start = time_ns()
        while isempty(Revise.revision_queue) && time_ns() - start < 10_000_000_000
            sleep(0.001)
        end
        Revise.revise(; throw = true)
        revised = time_ns()
        run_key()
        println("revised ", Int(revised - start), " ", Int(time_ns() - revised))
    end
    """

"The rows of an open session with Revise. The session stays open for all edits, as a person works. The time starts when the file is saved."
function measure_session(program::JuliaProgram, tools::JuliaTools, edits, label, counts)
    revise = joinpath(tools.folder, "revise")
    command = make_julia_command(program, `-e $SESSION_CODE --`)
    command = addenv(command, "JULIA_LOAD_PATH" => "@:$revise:@stdlib", "JULIA_DEPOT_PATH" => "$(joinpath(program.folder, "depot")):$(get_tool_depot(tools)):$KEPT_DEPOT:")
    request_path = tempname()
    run(`mkfifo $request_path`)
    requests = open(request_path, "r+")
    process = open(pipeline(wrap_command(command, `$(command.exec) $request_path $(get_input_file(program))`); stderr = get_log_file(program), append = true))
    readline(process) == "ready" || error("the session with Revise did not start, see $(get_log_file(program))")
    rows = TableRow[]
    number = 1000
    function revise_once()
        before, start = read_processor_seconds(getpid(process)), time_ns()
        println(requests, "revise"); flush(requests)
        words = split(readline(process))
        length(words) == 3 || error("the session with Revise did not take the edit, see $(get_log_file(program))")
        return (seconds = parse(Float64, words[2]) / 1e9, total = (time_ns() - start) / 1e9, processor = read_processor_seconds(getpid(process)) - before)
    end
    # The first edit also compiles functions of Revise, so it does not count.
    isempty(edits) || (with_edit(revise_once, first(edits), number); revise_once())
    for edit in edits
        found = map(1:counts.compiles) do _
            number += 1
            answer = with_edit(revise_once, edit, number)
            revise_once()
            return answer
        end
        append!(rows, [MeasuredRow("Compile", "$(edit.name), open session, until the edit is in", "s", label, [answer.seconds for answer in found]),
            MeasuredRow("Compile", "$(edit.name), open session, with the first draw and key behind it", "s", label, [answer.total for answer in found]),
            MeasuredRow("Compile", "$(edit.name), open session, processor time", "s", label, [answer.processor for answer in found])])
    end
    push!(rows, MeasuredRow("Compile", "the open session after all edits, largest memory", "bytes", label,
        [1024 * parse(Float64, match(r"VmHWM:\s+(\d+)", read("/proc/$(getpid(process))/status", String))[1])]))
    println(requests, "stop"); flush(requests)
    wait(process); close(requests); rm(request_path)
    return rows
end

"The rows of the compile in new processes, with `cores` processors."
function measure_compile(program::JuliaProgram, edits, label, counts, cores)
    where_text = "$cores core$(cores == 1 ? "" : "s")"
    from_nothing = map(1:counts.compiles) do _
        empty_depot!(program)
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
        MeasuredRow("Compile", "the time of these compiles", "s", label, [parse(Float64, read(compiled, String)) / 1e9])]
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

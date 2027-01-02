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

const SMALL_EDIT_HEAD = "function _text_insert(text::TextBlock, str::AbstractString, selection = text.selection)"
const SMALL_EDIT_LINE = "str == \"edit NUMBER\" && error(\"edit NUMBER\")"
"The line does nothing, but no compiler can know this. So the machine code of each changed method is new, and its results stay."
const EDIT_LINE = "time_ns() == 0 && error(\"edit NUMBER\")"

const EDIT_NAMES = (small = "after an edit of one method that few use", reached = "after an edit of one method that most use",
    large = "after an edit of 50 methods of the cells and the references", field = "after a new field in the struct of the cell")

"The methods of the large edit: for each one, its file in the packages, its head there, and its head in the converted text."
function read_large_edit()
    fields = split.(readlines(joinpath(@__DIR__, "large-edit-methods.tsv")), '\t')
    return [(file = String(field[1]), head = String(field[2]), converted_head = String(field[end])) for field in fields]
end

"The new field of the cell: in the struct, and in its two constructors."
const FIELD_CHANGES = ["    dependents::Union{Nothing,Vector{WeakRef}}\n" => "    dependents::Union{Nothing,Vector{WeakRef}}\n    edit_NUMBER::Int\n",
    "new{T}(value, nothing, _VALID(), false, false, false, UInt32(0), nothing, nothing)" => "new{T}(value, nothing, _VALID(), false, false, false, UInt32(0), nothing, nothing, NUMBER)",
    "        c.dependents = nothing\n        return c\n" => "        c.dependents = nothing\n        c.edit_NUMBER = NUMBER\n        return c\n"]

"The first line of a method in the converted text. Behind the head `head`, the converter can write the type of the result."
function find_head_line(text::String, head::String)
    found = [line.match for line in eachmatch(Regex("^\\Q$head\\E(?:::.*)?\$", "m"), text)]
    length(found) == 1 || error("the converted text has $(length(found)) methods with the head `$head`")
    return String(only(found))
end

"The four edits of the plan as changes of the converted text `text`. The text is no file, so the changes name none."
function make_text_edits(text::String)
    methods = read_large_edit()
    reached = only(filter(method -> startswith(method.head, "function Base.getindex("), methods))
    make_method_change(head, line) = make_line_change("", find_head_line(text, head), line)
    return [SourceEdit(EDIT_NAMES.small, [make_method_change(SMALL_EDIT_HEAD, SMALL_EDIT_LINE)]),
        SourceEdit(EDIT_NAMES.reached, [make_method_change(reached.converted_head, EDIT_LINE)]),
        SourceEdit(EDIT_NAMES.large, [make_method_change(method.converted_head, EDIT_LINE) for method in methods]),
        SourceEdit(EDIT_NAMES.field, [make_change("", old, new) for (old, new) in FIELD_CHANGES])]
end

"The four edits in the files of a program. For the control, the files stand in the copy of the packages."
function make_edits(program::JuliaProgram)
    if program.text === nothing
        methods = read_large_edit()
        reached = only(filter(method -> startswith(method.head, "function Base.getindex("), methods))
        checkout = joinpath(program.folder, "checkout")
        cell_file = joinpath(checkout, reached.file)
        # The packages write the same struct with a space in the types, and with a constant in place of the call.
        in_packages(text) = replace(text, "{Nothing,Vector" => "{Nothing, Vector", "_VALID()" => "_VALID")
        return [SourceEdit(EDIT_NAMES.small, [make_line_change(joinpath(checkout, "source", "platform", "text", "TextDocument.jl"), SMALL_EDIT_HEAD, SMALL_EDIT_LINE)]),
            SourceEdit(EDIT_NAMES.reached, [make_line_change(cell_file, reached.head, EDIT_LINE)]),
            SourceEdit(EDIT_NAMES.large, [make_line_change(joinpath(checkout, method.file), method.head, EDIT_LINE) for method in methods]),
            SourceEdit(EDIT_NAMES.field, [make_change(cell_file, in_packages(old), in_packages(new)) for (old, new) in FIELD_CHANGES])]
    end
    parts = Dict(file => read(file, String) for file in readdir(joinpath(get_package_folder(program), "src", "text"); join = true))
    find_part(text) = only(file for (file, part) in parts if contains(part, text))
    return [SourceEdit(edit.name, [merge(change, (; file = find_part(change.old))) for change in edit.changes]) for edit in make_text_edits(join(values(parts), "\n"))]
end

"""
Write the converted text with each edit into the folder `folder`, one file for each edit, and the text without an edit. Leia compiles these files, so both
languages get the same edits.
"""
function write_edited_texts(program::JuliaProgram, folder::AbstractString)
    mkpath(folder)
    join_parts() = join(read(file, String) for file in readdir(joinpath(get_package_folder(program), "src", "text"); join = true))
    write(joinpath(folder, "without-edit.leia"), join_parts())
    names = [string(name) for (name, _) in pairs(EDIT_NAMES)]
    for (number, (name, edit)) in enumerate(zip(names, make_edits(program)))
        write(joinpath(folder, "$name.leia"), with_edit(join_parts, edit, number))
    end
    return nothing
end

"Put the edit with the number `number` into the texts `texts` of the files."
function apply_edit!(texts::Dict{String, String}, edit::SourceEdit, number::Integer)
    for change in edit.changes
        found = count(change.old, texts[change.file])
        found == change.times || error("the text of the edit `$(edit.name)` is $found times in the file `$(change.file)`, and not $(change.times) times")
        texts[change.file] = replace(texts[change.file], change.old => replace(change.new, "NUMBER" => string(number)))
    end
    return texts
end

"Put the edit with the number `number` into the source, run `action`, and put the source back."
function with_edit(action, edit::SourceEdit, number::Integer)
    files = unique(change.file for change in edit.changes)
    kept = Dict(file => read(file, String) for file in files)
    texts = apply_edit!(copy(kept), edit, number)
    foreach(file -> write(file, texts[file]), files)
    try
        return action()
    finally
        foreach(file -> write(file, kept[file]), files)
    end
end

"""
The code of the function `describe_state`: how many methods of the program have the edit `number`, how many tests pass and fail, and a hash of the document
and the picture after 20 keys. An open session is right when a new process gives the same words.
"""
const STATE_CODE = """
    using SHA: sha256
    has_edit(part, number) = part isa String ? part == "edit \$number" : part isa Symbol ? part === Symbol("edit_", number) :
        part isa QuoteNode ? has_edit(part.value, number) : part isa Expr && any(inner -> has_edit(inner, number), part.args)
    function describe_state(input, number)
        edited = Ref(0)
        Base.visit(Core.methodtable) do method
            name = string(nameof(Base.moduleroot(method.module)))
            (startswith(name, "Projectured") || name == "$PROGRAM_NAME") && isdefined(method, :source) || return
            edited[] += any(part -> has_edit(part, number), Base.uncompressed_ast(method).code)
        end
        passed, faults = redirect_stdout(run_tests, devnull)
        requests, work = tempname(), tempname()
        write(requests, "press 20\\nwrite \$work\\nstop\\n")
        picture = try Base.invokelatest($PROGRAM_NAME.run_program, [input, requests, "/dev/null"]); bytes2hex(sha256(read(work)))[1:8] catch failed; "none, because of " * first(split(sprint(showerror, failed), '\\n')) end
        return "\$(edited[]) methods with the edit, \$passed tests pass, \$(length(faults)) fail, picture \$picture"
    end
    """

"The state of a new process with the edit `edit`, as `describe_state` writes it. The process reads the changed text, so this state is right."
function describe_new_process(program::JuliaProgram, edit::SourceEdit, number::Integer; cores::Integer)
    path = tempname()
    code = "using $PROGRAM_NAME\n$RUN_TESTS_CODE\n$STATE_CODE\nwrite(ARGS[1], describe_state(ARGS[2], ARGS[3]))"
    with_edit(() -> run_counted(make_julia_command(program, `-e $code -- $path $(get_input_file(program)) $number`); cores, log = get_log_file(program)), edit, number)
    text = read(path, String)
    rm(path)
    return text
end

"""
The code of an open session. The line `revise` asks for the next edit, and the answer has the time of the revision, and the time of the first key press or of
all tests behind it. The line `describe <number>` asks for the state of the session with the edit `number`.
"""
const SESSION_CODE = """
    using Revise, $PROGRAM_NAME
    request_path, input, work = ARGS[1:3]
    requests = tempname(); write(requests, "times 1\\nstop\\n")
    $RUN_TESTS_CODE
    $STATE_CODE
    # A test can print, and the command reads only the lines of this session.
    run_work() = redirect_stdout(work == "tests" ? () -> run_tests(ARGS[4:end]) : () -> Base.invokelatest($PROGRAM_NAME.run_program, [input, requests, "/dev/null"]), devnull)
    run_work(); run_work()
    println("ready")
    lines, fault = open(request_path), ""
    while (words = split(readline(lines))) != ["stop"]
        if words[1] == "describe"
            println(describe_state(input, words[2]), fault)
            continue
        end
        start = time_ns()
        while isempty(Revise.revision_queue) && time_ns() - start < 10_000_000_000
            sleep(0.001)
        end
        global fault = try Revise.revise(; throw = true); "" catch failed; ", and Revise gives the error " * first(split(sprint(showerror, failed), '\\n')) end
        revised = time_ns()
        # Without a right revision, the work can fail. The state then says so.
        try run_work() catch; end
        println("revised ", Int(revised - start), " ", Int(time_ns() - revised))
    end
    """

"""
Give `action` an open session with Revise: a function that waits for the edit that the command saved, a function that describes the session with the edit of
a number, the process id, and what the first edit of the session used. The first edit also compiles functions of Revise, so it has a row of its own. `work`
is `["key"]` for the first draw and one key, `["tests"]` for all tests, or `["tests"]` with the names of some of them. The time starts when the file is saved.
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
    ask_session(line) = (println(requests, line); flush(requests); readline(process))
    function revise_once()
        before = read_processor_seconds(process_id)
        words = split(ask_session("revise"))
        length(words) == 3 || error("the session with Revise did not take the edit, see $(get_log_file(program))")
        seconds = parse.(Float64, words[2:3]) ./ 1e9
        return (seconds = seconds[1], total = sum(seconds), processor = read_processor_seconds(process_id) - before)
    end
    first_answer = with_edit(revise_once, first_edit, 1000)
    revise_once()
    answer = action(revise_once, number -> ask_session("describe $number"), process_id, first_answer)
    println(requests, "stop"); flush(requests)
    wait(process); close(requests); rm(request_path)
    return answer
end

"""
The group of the rows that can be fast but do not promise the result of a new start. Revise keeps a session open and does not follow each kind of change, and
a person who names the tests to run can forget one.
"""
const UNSAFE_GROUP = "Without a guarantee"

"Do an edit `counts.compiles` times in an open session, and give what each one used."
measure_revisions(revise_once, edit::SourceEdit, counts, first_number) = map(1:counts.compiles) do number
    answer = with_edit(revise_once, edit, first_number + number)
    revise_once()
    return answer
end

"The rows of an open session with Revise. The session stays open for all edits, as a person works."
measure_session(program::JuliaProgram, tools::JuliaTools, edits, label, counts) = with_session(program, tools, first(edits), ["key"]) do revise_once, _, process_id, first_answer
    rows = TableRow[MeasuredRow(UNSAFE_GROUP, "$(first(edits).name), the first edit of an open session, with the first draw and key behind it", "s", label, [first_answer.total])]
    for (index, edit) in enumerate(edits)
        found = measure_revisions(revise_once, edit, counts, 1000 + 100 * index)
        append!(rows, [MeasuredRow(UNSAFE_GROUP, "$(edit.name), open session, until the edit is in", "s", label, [answer.seconds for answer in found]),
            MeasuredRow(UNSAFE_GROUP, "$(edit.name), open session, with the first draw and key behind it", "s", label, [answer.total for answer in found]),
            MeasuredRow(UNSAFE_GROUP, "$(edit.name), open session, processor time", "s", label, [answer.processor for answer in found])])
    end
    return push!(rows, MeasuredRow(UNSAFE_GROUP, "the open session after all edits, largest memory", "bytes", label, [read_largest_memory(process_id)]))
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

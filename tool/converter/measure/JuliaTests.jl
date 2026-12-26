# The tests of the converted text in Julia. A test is a function of the text whose name starts with `test_`, and it gives `true`.

"The tests that reach the function of the small edit. A person who changes this function can name them, and no other test reaches it."
const SMALL_EDIT_TESTS = ["test_key_press_one_key_press", "test_key_press_the_measure"]

"""
The code of the function `run_tests`, which gives the number of the tests that pass, and the first line of each fault. It runs the tests with the names
`chosen`, or all tests without a name.
"""
const RUN_TESTS_CODE = """
    function run_tests(chosen = String[])
        program = isdefined($PROGRAM_NAME, :RecordedTests) ? $PROGRAM_NAME.RecordedTests : $PROGRAM_NAME
        passed, faults = 0, String[]
        for name in sort!([name for name in names(program; all = true) if startswith(string(name), "test_") && (isempty(chosen) || string(name) in chosen)])
            fault = try Base.invokelatest(getglobal(program, name)) === true ? nothing : "another result" catch failed; first(split(sprint(showerror, failed), '\\n')) end
            fault === nothing ? (passed += 1) : push!(faults, string(name, ": ", fault))
        end
        return passed, faults
    end
    """

"The code of a process that runs the tests `ARGS[3:end]`, or all tests, `ARGS[2]` times. The file `ARGS[1]` gets the times, the number of the tests that pass and the faults."
const TESTS_CODE = """
    using $PROGRAM_NAME
    $RUN_TESTS_CODE
    times, found = Int[], nothing
    for _ in 1:parse(Int, ARGS[2])
        start = time_ns()
        global found = run_tests(ARGS[3:end])
        push!(times, Int(time_ns() - start))
    end
    write(ARGS[1], join([join(times, ' '); string(found[1]); found[2]], '\\n'))
    """

"Run all tests or the tests `chosen` in a new process, `rounds` times. Give what the process used, the seconds of each round, the number of the tests that pass, and the faults."
function run_tests(program::JuliaProgram; cores::Integer, rounds::Integer = 1, chosen = String[])
    path = tempname()
    used = run_counted(make_julia_command(program, `-e $TESTS_CODE -- $path $rounds $chosen`); cores, log = get_log_file(program))
    lines = readlines(path)
    rm(path)
    return (; used, times = parse.(Float64, split(lines[1])) ./ 1e9, passed = parse(Int, lines[2]), faults = lines[3:end])
end

"The state of a new process with the edit `edit`, as `describe_state` writes it. The process reads the changed text, so this state is right."
function describe_new_process(program::JuliaProgram, edit::SourceEdit, number::Integer; cores::Integer)
    path = tempname()
    code = "using $PROGRAM_NAME\n$RUN_TESTS_CODE\n$STATE_CODE\nwrite(ARGS[1], describe_state(ARGS[2], ARGS[3]))"
    with_edit(() -> run_counted(make_julia_command(program, `-e $code -- $path $(get_input_file(program)) $number`); cores, log = get_log_file(program)), edit, number)
    text = read(path, String)
    rm(path)
    return text
end

const EVERY_TEST = "every test has a known result"

"""
The rows of the edits in an open session: all tests, or the tests `chosen` that a person names. With all tests, each edit has a row that says if the session is
in the same state as a new process. `states` has the state of a new process for each edit.
"""
measure_session_tests(program, tools, edits, label, counts, what, chosen; states = nothing) = with_session(program, tools, first(edits), ["tests"; chosen]) do revise_once, describe, process_id, first_answer
    rows = TableRow[MeasuredRow(UNSAFE_GROUP, "$(first(edits).name), until $what, the first edit of an open session", "s", label, [first_answer.total])]
    for (index, edit) in enumerate(edits)
        answers = measure_revisions(revise_once, edit, counts, 3000 + 100 * index)
        push!(rows, MeasuredRow(UNSAFE_GROUP, "$(edit.name), until $what, open session", "s", label, [answer.total for answer in answers]))
        states === nothing && continue
        found = with_edit(() -> (revise_once(); describe(index)), edit, index)
        revise_once()
        push!(rows, TextRow(UNSAFE_GROUP, "$(edit.name), the open session and a new process agree", label, found == states[index] ? "yes: $found" : "NO: the session has $found; a new process has $(states[index])"))
    end
    return push!(rows, MeasuredRow(UNSAFE_GROUP, "the open session after all edits, until $what, largest memory", "bytes", label, [read_largest_memory(process_id)]))
end

"""
The rows of the tests. After an edit, Julia does not know which tests the edit can change. So every test has a known result only when all tests ran in a new
process, which compiles the changed package and each package above it. The rows of an open session, and of the tests that a person names, are shorter, but they
do not promise this result, so they stand in a group of their own. The tests compile when they run, as in each package of Julia: no compile ahead has them.
"""
function measure_tests(program::JuliaProgram, tools::JuliaTools, edits, label, counts, cores; has_session)
    where_text, named = describe_cores(cores), "the $(length(SMALL_EDIT_TESTS)) tests that a person names have a result"
    rows = TableRow[]
    # The two edits of one method go one after the other with other numbers, so no compile is kept.
    measure_edit(edit, chosen, first_number) = map(1:counts.compiles) do number
        answer = with_edit(() -> run_tests(program; cores, chosen), edit, first_number + number)
        isempty(answer.faults) || error("a test fails after an edit: $(answer.faults)")
        return answer.used
    end
    for (index, edit) in enumerate(edits)
        append!(rows, make_count_rows("Tests", "$(edit.name), until $EVERY_TEST, new process, $where_text", label, measure_edit(edit, String[], 2000 + 200 * index)))
    end
    append!(rows, make_count_rows(UNSAFE_GROUP, "$(first(edits).name), until $named, new process, $where_text", label, measure_edit(first(edits), SMALL_EDIT_TESTS, 4000)))
    states = has_session ? [describe_new_process(program, edit, index; cores) for (index, edit) in enumerate(edits)] : nothing
    run_tests(program; cores)
    has_session && append!(rows, measure_session_tests(program, tools, edits, label, counts, EVERY_TEST, String[]; states))
    has_session && append!(rows, measure_session_tests(program, tools, first(edits, 1), label, counts, named, SMALL_EDIT_TESTS))
    from_nothing = map(1:counts.compiles) do _
        empty_depot!(program; keeps_base = true)
        run_tests(program; cores).used
    end
    append!(rows, make_count_rows("Tests", "all tests, first run, with the compile of the program, $where_text", label, from_nothing))
    append!(rows, make_count_rows("Tests", "all tests, first run, the program is compiled, $where_text", label, [run_tests(program; cores).used for _ in 1:counts.compiles]))
    repeated = run_tests(program; cores, rounds = 1 + 4 * counts.compiles)
    foreach(fault -> println("a test fails in $label: ", fault), repeated.faults)
    return append!(rows, [MeasuredRow("Tests", "all tests again in the same process", "s", label, repeated.times[2:end]),
        MeasuredRow("Tests", "the tests that pass", "", label, [Float64(repeated.passed)]), MeasuredRow("Tests", "the tests that fail", "", label, [Float64(length(repeated.faults))])])
end

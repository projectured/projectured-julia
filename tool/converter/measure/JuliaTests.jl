# The tests of the converted text in Julia. A test is a function of the text whose name starts with `test_`, and it gives `true`.

"The tests that reach the function of the small edit. A person who changes this function can name them, and no other test reaches it."
const SMALL_EDIT_TESTS = ["test_key_press_one_key_press", "test_key_press_the_measure"]

"""
The code of the function `run_tests`, which gives the number of the tests that pass, and the first line of each fault. It runs the tests with the names
`chosen`, or all tests without a name.
"""
const RUN_TESTS_CODE = """
    function run_tests(chosen = String[])
        program, passed, faults = $PROGRAM_NAME, 0, String[]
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
    used = run_counted(make_julia_command(program, `-e $TESTS_CODE -- $path $rounds $chosen`; compile_cores = cores); cores, log = get_log_file(program))
    lines = readlines(path)
    rm(path)
    return (; used, times = parse.(Float64, split(lines[1])) ./ 1e9, passed = parse(Int, lines[2]), faults = lines[3:end])
end

"The rows of an edit in an open session: all tests, or the tests `chosen` that a person names."
measure_session_tests(program, tools, edits, label, counts, what, chosen) = with_session(program, tools, first(edits), ["tests"; chosen]) do revise_once, process_id, first_answer
    rows = TableRow[MeasuredRow("Tests", "$(first(edits).name), until $what, the first edit of an open session", "s", label, [first_answer.total])]
    for (index, edit) in enumerate(edits)
        answers = measure_revisions(revise_once, edit, counts, 3000 + 100 * index)
        push!(rows, MeasuredRow("Tests", "$(edit.name), until $what, open session", "s", label, [answer.total for answer in answers]))
    end
    return push!(rows, MeasuredRow("Tests", "the open session after all edits, until $what, largest memory", "bytes", label, [read_largest_memory(process_id)]))
end

"""
The rows of the tests. After an edit, Julia does not know which tests the edit can change. So every test has a known result only when all tests ran. A person
can also name the tests that reach the changed function, and those rows are shorter. The tests compile when they run, as in each package of Julia: no compile
ahead has them.
"""
function measure_tests(program::JuliaProgram, tools::JuliaTools, edits, label, counts, cores; has_session)
    where_text, changed = describe_cores(cores), edits[1:2]
    every, named = "every test has a known result", "the $(length(SMALL_EDIT_TESTS)) tests that a person names have a result"
    rows = TableRow[]
    has_session && append!(rows, measure_session_tests(program, tools, changed, label, counts, every, String[]))
    has_session && append!(rows, measure_session_tests(program, tools, changed, label, counts, named, SMALL_EDIT_TESTS))
    for (index, edit) in enumerate(changed), (what, chosen) in [every => String[], named => SMALL_EDIT_TESTS]
        found = map(1:counts.compiles) do number
            answer = with_edit(() -> run_tests(program; cores, chosen), edit, 2000 + 200 * index + 100 * isempty(chosen) + number)
            isempty(answer.faults) || error("a test fails after an edit: $(answer.faults)")
            return answer.used
        end
        append!(rows, make_count_rows("Tests", "$(edit.name), until $what, new process, $where_text", label, found))
    end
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

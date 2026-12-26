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

make_trusted_row(name, label, seconds) = MeasuredRow("Tests", "$name, until an answer that a person can trust", "s", label, seconds)

"Run all tests or the tests `chosen` in a new process, `rounds` times. Give what the process used, the seconds of each round, the number of the tests that pass, and the faults."
function run_tests(program::JuliaProgram; cores::Integer, rounds::Integer = 1, chosen = String[])
    path = tempname()
    used = run_counted(make_julia_command(program, `-e $TESTS_CODE -- $path $rounds $chosen`; compile_cores = cores); cores, log = get_log_file(program))
    lines = readlines(path)
    rm(path)
    return (; used, times = parse.(Float64, split(lines[1])) ./ 1e9, passed = parse(Int, lines[2]), faults = lines[3:end])
end

"""
The rows of the tests. After an edit, one row has the time until the results of all tests, and one row has the time until an answer that a person can trust.
Julia does not know which tests an edit can change, so it needs all of them for both. The tests compile when they run, as in each package of Julia: no
compile ahead has them.
"""
function measure_tests(program::JuliaProgram, tools::JuliaTools, edits, label, counts, cores; has_session)
    where_text = describe_cores(cores)
    from_nothing = map(1:counts.compiles) do _
        empty_depot!(program; keeps_base = true)
        run_tests(program; cores)
    end
    repeated = run_tests(program; cores, rounds = 1 + 4 * counts.compiles)
    foreach(fault -> println("a test fails in $label: ", fault), repeated.faults)
    rows = [make_count_rows("Tests", "all tests, first run, with the compile of the program, $where_text", label, [found.used for found in from_nothing]);
        make_count_rows("Tests", "all tests, first run, the program is compiled, $where_text", label, [run_tests(program; cores).used for _ in 1:counts.compiles]);
        TableRow[MeasuredRow("Tests", "all tests again in the same process", "s", label, repeated.times[2:end]),
            MeasuredRow("Tests", "the tests that pass", "", label, [Float64(repeated.passed)]), MeasuredRow("Tests", "the tests that fail", "", label, [Float64(length(repeated.faults))])]]
    for (index, edit) in enumerate(edits[1:2])
        found = map(number -> with_edit(() -> run_tests(program; cores).used, edit, 2000 + 100 * index + number), 1:counts.compiles)
        append!(rows, make_count_rows("Tests", "$(edit.name), until the results of all tests, new process, $where_text", label, found))
        push!(rows, make_trusted_row("$(edit.name), new process, $where_text", label, [count.seconds for count in found]))
    end
    small = first(edits)
    named = "$(small.name), until the results of the $(length(SMALL_EDIT_TESTS)) tests that reach it"
    found = map(1:counts.compiles) do number
        answer = with_edit(() -> run_tests(program; cores, chosen = SMALL_EDIT_TESTS), small, 2900 + number)
        answer.passed == length(SMALL_EDIT_TESTS) || error("the tests of the small edit do not pass: $(answer.faults)")
        return answer.used
    end
    append!(rows, make_count_rows("Tests", "$named, new process, $where_text", label, found))
    compile_package(program; cores)
    has_session || return rows
    seconds = with_session((revise_once, _) -> [answer.total for answer in measure_revisions(revise_once, small, counts, 3900)], program, tools, small, ["tests"; SMALL_EDIT_TESTS])
    push!(rows, MeasuredRow("Tests", "$named, open session", "s", label, seconds))
    return append!(rows, with_session(program, tools, small, ["tests"]) do revise_once, process_id
        found = [edit.name => measure_revisions(revise_once, edit, counts, 3000 + 100 * index) for (index, edit) in enumerate(edits[1:2])]
        return TableRow[[MeasuredRow("Tests", "$name, until the results of all tests, open session", "s", label, [answer.total for answer in answers]) for (name, answers) in found];
            [make_trusted_row("$name, open session", label, [answer.total for answer in answers]) for (name, answers) in found];
            MeasuredRow("Tests", "the open session after all edits, largest memory", "bytes", label, [read_largest_memory(process_id)])]
    end)
end

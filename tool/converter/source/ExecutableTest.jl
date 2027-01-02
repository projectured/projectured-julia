# Runs the tests that need new code in an executable.
#
# Giulia runs new code with `run_code`, and only an executable of `giulia build` can do this: its file says where the store
# with the program and the compiler is. So `giulia test` runs in a branch whose `run_code` only stops. No `catch` of a test
# takes this stop, so each test that comes to new code ends there, and the reason says so. One executable then runs each of
# these tests in a process of its own, and a test that ends its process ends no other one.

"The function of Giulia that runs new code. A program has it when the `branch_functions` of its rules name it."
const NEW_CODE_FUNCTION = "run_code"

"The reason of a test that comes to new code in `giulia test`."
const NEW_CODE_STOP = "only an executable can run new code"

"The method of `run_code` that each other one calls, with a body that only stops."
const STOPPING_NEW_CODE = """
    function $NEW_CODE_FUNCTION(code::Any, names::Vector{Symbol}, values::Vector{Any}; hook::Any = nothing)::Any
        $MISSING_FORM_STOP("$NEW_CODE_STOP")
    end
    """

"How many seconds a test has in an executable. `giulia test` gives it one second, but the first new code starts the compiler."
const EXECUTABLE_TEST_LIMIT = 60

"""
How many tests run in an executable at the same time. Each one compiles the new code that it uses in a process of its own, which needs a processor and up to some
hundred megabytes. The variable `TEST_PROCESSES` of the environment gives another number, for a machine that runs nothing else.
"""
get_test_process_count() = parse(Int, get(ENV, "TEST_PROCESSES", "1"))

"Write one line about the run of the tests, with the time. A run that a machine stops then shows which tests ended, and their outcomes."
write_test_progress(io::IO, text::String) = (println(io, Libc.strftime("%H:%M:%S", time()), " tests: ", text); flush(io))

"The same for the outcome of a test that does not pass."
write_problem_line(io::IO, problem) = write_test_progress(io, string(problem["test"], " ", get(problem, "outcome", "waits"), ": ", first(replace(string(get(problem, "reason", "")), r"\s+" => " "), 200)))

"The length of the text that a reason takes from the end of the output of a test."
const SHOWN_OUTPUT_LENGTH = 1000

runs_new_code(rules::ProgramRules) = any(((branch, functions),) -> NEW_CODE_FUNCTION in functions, rules.branch_functions)

"What Giulia says about all tests of the program in its branch, in the form of `giulia test`, and the names of the tests that ran in an executable."
function run_all_tests(program::ConvertedProgram, giulia_answer::GiuliaAnswer, command::String)
    runs_new_code(program.names.rules) && return run_tests_with_new_code(program, giulia_answer, command)
    return (answer = run_giulia_tests(program, giulia_answer, command), executable_tests = String[])
end

"""
The same for a program with `run_code`. A test that does not pass in the executable keeps its list of the used methods, which
`giulia test` gave up to the new code.
"""
function run_tests_with_new_code(program::ConvertedProgram, giulia_answer::GiuliaAnswer, command::String)
    branch = program.names.rules.branch
    answer = with_changed_branch(command, branch, STOPPING_NEW_CODE; replaces = true) do test_branch
        run_giulia_tests(program, giulia_answer, command, test_branch)
    end
    problems = filter(needs_executable, answer["problems"])
    write_test_progress(stderr, string(answer["passed"], " passed in the store, ", length(answer["problems"]) - length(problems), " did not pass, ", length(answer["blocked"]),
        " are blocked, and ", length(problems), " need new code"))
    foreach(problem -> needs_executable(problem) || write_problem_line(stderr, problem), answer["problems"])
    isempty(problems) && return (; answer, executable_tests = String[])
    filter!(!needs_executable, answer["problems"])
    names = String[problem["test"] for problem in problems]
    outcomes = run_executable_tests(program, command, branch, names)
    for (problem, outcome) in zip(problems, outcomes)
        outcome === nothing ? (answer["passed"] += 1) : push!(answer["problems"], merge(problem, outcome))
    end
    return (; answer, executable_tests = names)
end

"Whether a test ended because it came to new code."
needs_executable(problem) = occursin(NEW_CODE_STOP, get(problem, "reason", ""))

"""
Call `ask` with the name of a new branch, which has the program of `branch` with the definition `text` in it. With `replaces`, the
program must have this definition already. The branch goes away after the call. The two uses have different names, because a server can
give a branch with the name of a deleted one the process of the deleted one.
"""
function with_changed_branch(ask, command::String, branch::String, text::String; replaces::Bool = false)
    changed = string(branch, replaces ? "-without-new-code" : "-executable")
    ask_command(command, ["delete-branch", changed])
    number = ask_command(command, ["branch", changed, branch])["program"]
    try
        answer = ask_command(command, ["set", changed, "--from", string(number), "--all"]; input = text)
        changes, errors = get(answer, "changes", []), get(answer, "errors", [])
        # A program without the group `main.gl` gets this group too, with its first definition there.
        kinds = [change["change"] for change in changes if !endswith(change["slot"], ".gl")]
        kinds == [replaces ? "changed" : "added"] || error("Giulia does not take the definition for the tests with new code. Its changes are ", first(string(changes), 1000),
            ", its errors are ", first(string(errors), 1000), ", and the other parts of its answer are ", join(sort!(collect(keys(answer))), ", "))
        return ask(changed)
    finally
        ask_command(command, ["delete-branch", changed])
    end
end

"""
The outcomes of the tests with the `names`, such as `test_sheet()`, in one executable of the program in `branch`: `nothing` for a
test that passes, and else the outcome and its reason, as `giulia test` names them.
"""
function run_executable_tests(program::ConvertedProgram, command::String, branch::String, names::Vector{String})
    start = "run_named_test"
    while start in values(program.names.names) || start in program.names.library.names
        start = string(start, "_2")
    end
    return mktempdir() do folder
        file = joinpath(folder, "tests")
        with_changed_branch(command, branch, write_test_start(start, names)) do test_branch
            answer = ask_command(command, ["build", test_branch, "$start(Vector{String})", file]; limit = 4 * 3600)
            isfile(file) || error("Giulia builds no executable for the tests with new code: ", first(string(answer), 2000))
        end
        write_test_progress(stderr, "the executable is built")
        asyncmap(names; ntasks = get_test_process_count()) do name
            start = time()
            outcome = run_executable_test(file, name)
            time_text = string(" after ", round(time() - start; digits = 1), " s in the executable")
            outcome === nothing ? write_test_progress(stderr, string(name, " passed", time_text)) : write_problem_line(stderr, merge(Dict("test" => string(name, time_text)), outcome))
            outcome
        end
    end
end

"The function that runs the test whose name is the first argument of the executable. The last line of its output says whether the test passes."
function write_test_start(start::String, names::Vector{String})
    lines = ["function $start(arguments::Vector{String})", "    name = arguments[1]", "    passes = false"]
    foreach(name -> append!(lines, ["    if name == \"$name\"", "        passes = $name", "    end"]), names)
    return join([lines; "    println()"; "    println(passes)"; "end"; ""], '\n')
end

"""
The outcome of one test in its own process, or `nothing` when it passes. The process gets a new folder as its folder and as its
`HOME`, and no network when the system allows this. A form that Giulia does not have ends the process also when a `catch` waits.
"""
function run_executable_test(file::String, name::String, limit = EXECUTABLE_TEST_LIMIT)
    return mktempdir() do folder
        command = addenv(Cmd(`$(find_network_limit()) $file $name`; dir = folder, ignorestatus = true), "HOME" => folder, "GIULIA_MISSING_FORM" => "stop")
        output, errors = joinpath(folder, "output"), joinpath(folder, "errors")
        process = run(pipeline(command; stdin = devnull, stdout = output, stderr = errors); wait = false)
        is_late = Ref(false)
        timer = Timer(_ -> (is_late[] = true; kill(process, Base.SIGKILL)), limit)
        wait(process); close(timer)
        lines = readlines(output)
        is_finished = success(process) && !isempty(lines)
        is_finished && last(lines) == "true" && return nothing
        reason = is_late[] ? string("the test did not end in ", limit, " s in an executable") : is_finished ? "the test gives `false` in an executable" :
            strip(last(string(read(errors, String), read(output, String)), SHOWN_OUTPUT_LENGTH))
        return Dict{String, Any}("outcome" => is_finished ? "failed" : "stopped", "reason" => String(reason))
    end
end

"The command before a program that takes its network away, or no command when the system does not allow it."
function find_network_limit()
    limit = `unshare --user --map-current-user --net`
    return Sys.which("unshare") !== nothing && success(pipeline(`$limit true`; stderr = devnull)) ? limit : ``
end

# Runs the tests of a part in both languages, and compares their outcomes.
#
# Julia runs the test functions of the program as they are. A test set of the type
# `RecordedTestSet` gives its type to each test set that runs inside of it, so the converter
# knows the outcome of each test set. In Giulia, a test set can be a test of its own. The
# outcome of such a test belongs to the checks of its test set, and the checks of the function
# around it are those that stayed there.

"A test set that keeps the count of its checks and the test sets inside of it. It prints nothing and throws nothing."
mutable struct RecordedTestSet <: Test.AbstractTestSet
    title::String
    passed::Int
    failed::Int
    fault::String                       # the first check that failed
    sets::Vector{RecordedTestSet}
end

RecordedTestSet(title::AbstractString; options...) = RecordedTestSet(title, 0, 0, "", RecordedTestSet[])

Test.record(set::RecordedTestSet, inner::RecordedTestSet) = (push!(set.sets, inner); inner)
Test.record(set::RecordedTestSet, result::Test.Broken) = result
Test.record(set::RecordedTestSet, result::Test.Pass) = (set.passed += 1; result)
function Test.record(set::RecordedTestSet, result::Test.Result)
    set.failed += 1
    isempty(set.fault) && (set.fault = first(replace(sprint(show, result), r"\s+" => " "), 300))
    return result
end

function Test.finish(set::RecordedTestSet)
    parent = Test.get_testset_depth() > 0 ? Test.get_testset() : nothing
    parent isa RecordedTestSet && Test.record(parent, set)
    return set
end

"""
One test of Giulia, with what both languages say about it.

- `part`, `name`, `origin`: the part of the program, the name of the test in Giulia, and the
  test function of the program in Julia.
- `julia`: `passed`, `failed`, or `absent` when Julia ran no such test set.
- `giulia`: `waits` when Giulia can not run the test yet, else `passed`, or the outcome that
  Giulia gives to a test that does not pass. `get_giulia_outcome` says when such a test waits.
- `checks`: the count of the checks that Julia ran for it, without those that the converter left out.
- `fault`: what went wrong, in the language where something did.
"""
struct TestRow
    part::String
    name::String
    origin::String
    julia::String
    giulia::String
    checks::Int
    fault::String
end

can_giulia_run(row::TestRow) = row.giulia != "waits"

"What Giulia says about a form that its plans give and that it does not have yet, and what a method says whose body only stops."
const MISSING_FORM_MESSAGES = r" is not in the language yet|, which the language does not call yet |the program has no text for "

"The name of the function in the text of a used method, such as `get_width(Any)` or `select get_width(Any)`."
const USED_FUNCTION = r"^(?:(?:boxed|forms|open|select) )?([\w!]+)"

"""
The outcome of a test that did not pass, from its entry in the answer of `giulia test`. Giulia
selects the method for a value of an open type when the program runs. So a test can start and
then stop at a form that Giulia does not have yet. Such a test waits, as one that can not start.

`gaps` has the functions of the program with a method that Giulia refuses. A call of such a
function can take a more general method, which gives another result or calls itself without
end. So a test that used one of them waits too.
"""
function get_giulia_outcome(problem, gaps = Set{String}())
    problem["outcome"] == "stopped" && occursin(MISSING_FORM_MESSAGES, get(problem, "reason", "")) && return "waits"
    return find_used_gap(problem, gaps) === nothing ? problem["outcome"] : "waits"
end

"The first function of `gaps` that the test of `problem` used, or `nothing`."
function find_used_gap(problem, gaps)
    names = [match(USED_FUNCTION, used) for used in get(problem, "used", [])]
    place = findfirst(name -> name !== nothing && name[1] in gaps, names)
    return place === nothing ? nothing : String(names[place][1])
end

"The names of the functions of the program with a method that is not in `kept`, the definitions that the program in the store has."
function find_functions_with_gaps(program::ConvertedProgram, kept)
    kept = Set(kept)
    return Set{String}(get_name(program.names, converted.thing) for (index, converted) in enumerate(program.definitions)
        if converted.definition.kind === :method && converted.thing !== nothing && is_own_thing(program.names, converted.thing) && !(index in kept))
end

is_same_outcome(row::TestRow) = can_giulia_run(row) && row.giulia != "fault" && row.julia != "absent" && (row.julia == "passed") == (row.giulia == "passed")

"The most tests of one request, after a request for all tests had a fault of the server."
const LARGEST_TEST_COUNT = 200

"""
What Giulia says about all tests of the program in `branch`. After a fault of the server, such as a full memory region, the
tests run in parts, each with at most half of the tests, and each half of a part with a fault is a part of its own. A test that has a fault alone gets the outcome
`fault`, with the text of the fault as its reason.
"""
function run_giulia_tests(program::ConvertedProgram, giulia_answer::GiuliaAnswer, command::String, branch::String = program.names.rules.branch)
    answer = ask_command(command, ["test", branch, "--all"])
    is_server_fault(answer) || return answer
    write_test_progress(stderr, string("the server had a fault, so the tests run in parts: ", first(string(answer["error"]), 300)))
    things = unique(program.definitions[index].thing for index in giulia_answer.kept)
    names = [get_name(program.names, thing) for thing in things if thing !== nothing && haskey(program.names.tests, thing)]
    outcomes = Dict{String, Any}("passed" => 0, "problems" => Any[], "blocked" => Any[])
    foreach(part -> add_test_outcomes!(outcomes, command, branch, collect(part)), Iterators.partition(names, clamp(cld(length(names), 2), 1, LARGEST_TEST_COUNT)))
    return outcomes
end

"Run the tests with the `names`, and add what Giulia says about them to `outcomes`."
function add_test_outcomes!(outcomes, command::String, branch::String, names::Vector{String})
    answer = ask_command(command, ["test", branch, "--again", names..., "--all"])
    if !is_server_fault(answer)
        haskey(answer, "problems") || error("Giulia does not run the tests: ", first(string(answer), 1000))
        outcomes["passed"] += answer["passed"]
        foreach(kind -> append!(outcomes[kind], answer[kind]), ("problems", "blocked"))
    elseif length(names) == 1
        push!(outcomes["problems"], Dict{String, Any}("test" => string(only(names), "()"), "outcome" => "fault", "reason" => answer["error"]))
    else
        middle = length(names) ÷ 2
        foreach(part -> add_test_outcomes!(outcomes, command, branch, part), (names[1:middle], names[middle+1:end]))
    end
    return nothing
end

"The rows for all tests of a part of the program. `answer` is what `giulia test` said about the program in a store."
function compare_test_outcomes(program::ConvertedProgram, giulia_answer::GiuliaAnswer, answer)
    origins = program.names.tests
    things = [converted.thing for converted in program.definitions if converted.thing !== nothing && haskey(origins, converted.thing)]
    kept = Set(program.definitions[index].thing for index in giulia_answer.kept)
    gaps = find_functions_with_gaps(program, giulia_answer.kept)
    paths = Dict{Thing, Set{Vector{Union{String, Nothing}}}}()
    get_function(thing) = (thing[1], origins[thing].name)
    foreach(thing -> push!(get!(() -> Set(), paths, get_function(thing)), origins[thing].titles), things)
    write_test_progress(stderr, string("the same tests run in Julia now, ", length(paths), " functions"))
    records = Dict(test => run_julia_test(test) for test in sort!(collect(keys(paths)); by = string))
    write_test_progress(stderr, "the tests ended in Julia")
    problems = Dict(entry["test"] => entry for entry in answer["problems"])
    blocked = Set(entry["test"] for entry in answer["blocked"])
    rows = map(things) do thing
        test, origin = get_function(thing), origins[thing]
        name = string(get_name(program.names, thing), "()")
        julia, checks, fault = find_julia_outcome(records[test], origin.titles, paths[test])
        checks = max(0, checks - count_left_out_checks(program.names.left_out_checks, test, origin.titles, paths[test]))
        problem = get(problems, name, nothing)
        giulia = !(thing in kept) || name in blocked ? "waits" : problem === nothing ? "passed" : get_giulia_outcome(problem, gaps)
        gap = problem === nothing ? nothing : find_used_gap(problem, gaps)
        problem === nothing || (fault = first(replace(string(gap === nothing ? "" : "Giulia refuses a method of `$gap`. ", problem), r"\s+" => " "), 300))
        TestRow(something(program.part, ""), name, string(origin.name), julia, giulia, checks, fault)
    end
    passed = count(row -> row.giulia == "passed", rows)
    passed == answer["passed"] || error("Giulia says that ", answer["passed"], " tests passed, and the converter finds ", passed)
    return rows
end

"Run a test function of the program, and give the test set with all test sets that ran inside of it."
run_julia_test(test::Thing) = Test.@testset RecordedTestSet "$(test[2])" begin
    Base.invokelatest(Base.invokelatest(getglobal, test...))
end

"""
The outcome in Julia of the checks in the test sets at `titles`, the count of these checks, and
the first one that failed. `paths` has the titles of each test that comes from the same
function. The checks of an inner test set with a test of its own belong to that test.
"""
function find_julia_outcome(record::RecordedTestSet, titles, paths)
    sets = [record]
    for title in titles
        sets = [inner for set in sets for inner in set.sets if title === nothing || inner.title == title]
    end
    isempty(sets) && return "absent", 0, "Julia ran no such test set"
    passed, failed, fault = 0, 0, ""
    function add_checks(set, path)
        passed += set.passed; failed += set.failed
        isempty(fault) && (fault = set.fault)
        for inner in set.sets
            inner_path = [path; inner.title]
            inner_path in paths || add_checks(inner, inner_path)
        end
    end
    foreach(set -> add_checks(set, titles), sets)
    return failed == 0 ? "passed" : "failed", passed + failed, fault
end

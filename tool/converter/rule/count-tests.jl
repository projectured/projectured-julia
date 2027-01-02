# Counts the test sets of one suite of the editor that pass in Leia.
#
#     julia --project=environment/all tool/converter/rule/count-tests.jl <rules> <leia> <folder>
#
# - <rules>: the rules of the suite, such as tool/converter/rule/KernelTestRules.jl
# - <leia>: the file `leia` in the root folder of a checkout of Leia, after its build. Leia gives each test one second. Some
#   sets of the platform need more, so the count needs a build with a `TEST_TIME_LIMIT` of 40 s in `server/TestRun.leia`.
# - <folder>: the folder that gets the report of the suite, and `tests.tsv` with a line for each test set
#
# The sets of `UncountedTestSets.jl` have a line of their own, and so does each replacement that is older than its definition. The exit
# code is 0 when the run ends, also when a set does not pass.

include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: find_replacement_faults, run_part
include(joinpath(@__DIR__, "UncountedTestSets.jl"))

length(ARGS) == 3 || error("count-tests.jl takes three arguments: <rules> <leia> <folder>")
const SUITE_RULES = include(abspath(ARGS[1]))

"One line of `tests.tsv`: the name of the set, its function, the outcomes in Julia and in Leia, the count of the checks, and the fault."
write_test_line(io::IO, row) = println(io, join((row.name, row.origin, row.julia, row.leia, row.checks, replace(row.fault, r"\s+" => " ")), '\t'))

function print_test_counts(rows)
    uncounted = Set(string(name, "()") for (_, names) in UNCOUNTED_TEST_SETS for name in names)
    is_passed(row) = row.julia == "passed" && row.leia == "passed"
    for (label, part) in ("sets that count" => filter(row -> !(row.name in uncounted), rows), "sets that do not count" => filter(row -> row.name in uncounted, rows))
        println(label, ": ", length(part), ", and ", count(is_passed, part), " of them pass")
    end
end

let (leia_file, folder) = abspath.(ARGS[2:3]), part = only(keys(SUITE_RULES.parts))
    mkpath(folder)
    run = Base.invokelatest(run_part, SUITE_RULES, part, leia_file, folder)
    open(io -> foreach(row -> write_test_line(io, row), run.tests), joinpath(folder, "tests.tsv"), "w")
    println(part, " with Leia ", run.leia_version)
    print_test_counts(run.tests)
    # A replacement without a definition is no fault here: another suite can have the definition.
    foreach(println, find_replacement_faults(filter(use -> use.state === :old, run.uses)))
end

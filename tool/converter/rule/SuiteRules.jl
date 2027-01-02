# The rules of a program with the tests of one suite of the editor, for a file such as `KernelTestRules.jl`.
#
# Such a program has the packages that the suite needs, and no other one. In the whole editor, the tests of the kernel reach 31,000
# definitions, because a step of the editor can name a method of each domain. A method that Giulia does not take only stops, so each
# test shows what its run needs. The file loads `ProjecturedKernelTest` and the packages of its suite before it includes this one.

include(joinpath(@__DIR__, "EditorSettings.jl"))

"""
The names of the test functions in a suite, also of those in a suite inside of it. A part that calls a test with an argument is a function
without a name. The program does not have it, because the converter finds a test by its name.
"""
find_test_functions(suite::ProjecturedKernelTest.TestSuite) = reduce(vcat, [find_test_functions(entry) for entry in suite.entries]; init = Symbol[])
find_test_functions(part::ProjecturedKernelTest.TestPart) = startswith(string(nameof(part.run)), "#") ? Symbol[] : [nameof(part.run)]

"`count` of the `tests`, at equal distances, so that they come from each suite. 0 takes all of them."
function take_spread_tests(tests::Vector{Symbol}, count::Int)
    return 0 < count < length(tests) ? [tests[cld(index * length(tests), count)] for index in 1:count] : tests
end

"The part of the report for a file: `kernel/cell` for `source/kernel/cell/ReactiveCell.jl`, and `package` for the first file of a package."
function find_suite_area(path::String)
    parts = splitpath(path)
    return length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[1]
end

"""
The rules of a program with the tests of `suite`. `make_rules` is `make_kernel_rules` or `make_editor_rules`, `packages` has the names of the
packages with the code, and `test_packages` those of the packages with the tests and the examples. The program has the name `branch` in a store,
and its part has the name `<branch> tests`. Only Julia runs the functions `julia_tests`. `test_constants` has the names of the constants of each test
module that a test changes, or that have a computed value. Each test starts with a new value. With a `test_count`, the part has only so many test functions. It has the test functions `more_tests` in each case, also when they are not in `suite`.
`helpers` has the modules that the replacements call, each with its file in this folder. The other `options` are those of `make_rules`.
"""
function make_suite_rules(make_rules::Function, branch::String, suite, packages::Vector{String}, test_packages::Vector{String};
        replacements::Vector{String}, helpers = Pair{Module, String}[], julia_tests::Vector{Symbol} = Symbol[], test_constants = Pair{Module, Tuple}[], test_count = 0, more_tests = Symbol[], options...)
    tests = union(take_spread_tests(setdiff(find_test_functions(suite), julia_tests), test_count), more_tests)
    part = ProgramPart(tests, get_editor_modules(test_packages), get_editor_entries(test_packages); julia_tests, stops = true, whole_lists = true)
    return make_rules(string("the tests of the ", branch), [get_editor_modules(packages); first.(helpers)],
        [get_editor_entries(packages); [joinpath(@__DIR__, file) for (_, file) in helpers]], find_suite_area;
        branch, replacements, start_constants = [make_start_constant(test_module, name) for (test_module, names) in test_constants for name in names], parts = Dict(string(branch, " tests") => part), options...)
end

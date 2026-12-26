# The rules of the program with the tests of the kernel. The last value of the file is the `ProgramRules`.
#
# The package with these tests needs only the kernel, so the program has no platform and no domain. In the whole editor, the same tests
# reach 31,000 definitions, because a step of the editor can name a method of each domain. A method that Giulia does not take only stops,
# so each test shows what its run needs.

import ProjecturedKernel, ProjecturedKernelExample, ProjecturedKernelTest
include(joinpath(@__DIR__, "EditorSettings.jl"))

"The names of the test functions in a suite, also of those in a suite inside of it."
find_test_functions(suite::ProjecturedKernelTest.TestSuite) = reduce(vcat, [find_test_functions(entry) for entry in suite.entries]; init = Symbol[])
find_test_functions(part::ProjecturedKernelTest.TestPart) = [nameof(part.run)]

let names = ["ProjecturedKernel"], test_names = ["ProjecturedKernelExample", "ProjecturedKernelTest"]
    find_area(path) = (parts = splitpath(path); length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[1])
    tests = setdiff(find_test_functions(ProjecturedKernelTest.test_kernel), [:test_cell_world_age])
    make_kernel_rules("the tests of the kernel", get_editor_modules(names), get_editor_entries(names), find_area;
        branch = "kernel", replacements = ["EditorReplacements.gl", "KernelReplacements.gl"],
        parts = Dict("kernel tests" => ProgramPart(tests, get_editor_modules(test_names), get_editor_entries(test_names); julia_tests = [:test_cell_world_age], stops = true)))
end

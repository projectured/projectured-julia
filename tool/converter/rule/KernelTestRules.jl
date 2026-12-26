# The rules of the program with the tests of the kernel. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a
# program is.

import ProjecturedKernel, ProjecturedKernelExample, ProjecturedKernelTest
include(joinpath(@__DIR__, "SuiteRules.jl"))

# `test_cell_world_age` asks about the ages of the methods of Julia, which Giulia does not have.
make_suite_rules(make_kernel_rules, "kernel", ProjecturedKernelTest.test_kernel, ["ProjecturedKernel"], ["ProjecturedKernelExample", "ProjecturedKernelTest"];
    replacements = ["EditorReplacements.gl", "KernelReplacements.gl"], julia_tests = [:test_cell_world_age])

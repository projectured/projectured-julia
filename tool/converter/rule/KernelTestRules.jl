# The rules of the program with the tests of the kernel. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a
# program is.

import ProjecturedKernel, ProjecturedKernelExample, ProjecturedKernelTest
include(joinpath(@__DIR__, "SuiteRules.jl"))

# `test_cell_world_age` asks about the ages of the methods of Julia, which Giulia does not have.
# Four of the constants are lists and dictionaries that a probe fills, and each test empties them before it reads them. The other three are tuples
# of reference steps that no code changes.
make_suite_rules(make_kernel_rules, "kernel", ProjecturedKernelTest.test_kernel, ["ProjecturedKernel"], ["ProjecturedKernelExample", "ProjecturedKernelTest"];
    replacements = ["EditorReplacements.gl", "KernelReplacements.gl"], julia_tests = [:test_cell_world_age], test_module = ProjecturedKernelTest,
    test_constants = (:OUT_PROBE_LOG, :_JOB_STEPS, :_INTENT_ROUTE_STEPS, :_reconciled_indexes, :_BUILD_PROBE_STEPS, :_BUILD_PROBE_STOPPED, :_ROUTED_EDIT_STEPS))

# The rules of the program with the tests of the kernel. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a
# program is.

import ProjecturedKernel, ProjecturedKernelExample, ProjecturedKernelTest
include(joinpath(@__DIR__, "SuiteRules.jl"))

# `test_cell_world_age` asks about the ages of the methods of Julia, which Giulia does not have.
# The lists and the dictionary in `test_constants` get their values from probes. Each test empties such a list before it reads it, and asks the
# dictionary only for its own objects. The three tuples hold reference steps, and no code changes them.
make_suite_rules(make_kernel_rules, "kernel", ProjecturedKernelTest.test_kernel, ["ProjecturedKernel"], ["ProjecturedKernelExample", "ProjecturedKernelTest"];
    replacements = ["EditorReplacements.gl", "KernelReplacements.gl"], julia_tests = [:test_cell_world_age], test_module = ProjecturedKernelTest,
    test_constants = (:OUT_PROBE_LOG, :_JOB_STEPS, :_INTENT_ROUTE_STEPS, :_reconciled_indexes, :_BUILD_PROBE_STEPS, :_BUILD_PROBE_STOPPED, :_ROUTED_EDIT_STEPS))

# The rules of the program with the tests of the kernel. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a
# program is.

import ProjecturedKernel, ProjecturedKernelExample, ProjecturedKernelTest
include(joinpath(@__DIR__, "SuiteRules.jl"))

# `test_cell_world_age` asks about the ages of the methods of Julia, which Leia does not have.
# The lists and the dictionary in `test_constants` get their values from probes. Each test empties such a list before it reads it, and asks the
# dictionary only for its own objects. The three tuples hold reference steps, and no code changes them. The two scenes of the frame guards hold
# functions and counters, and the start of a scene sets its counters to zero.
make_suite_rules(make_kernel_rules, "kernel", ProjecturedKernelTest.test_kernel, ["ProjecturedKernel"], ["ProjecturedKernelExample", "ProjecturedKernelTest"];
    replacements = ["EditorReplacements.leia", "KernelReplacements.leia", "ModuleTableReplacements.leia", "KernelTestReplacements.leia"], julia_tests = [:test_cell_world_age], session_function = :_print_walkthrough,
    # The tests of the tools give these modules to a model, and read their names and docstrings. The module of the tools compares its own names with theirs.
    module_tables = Module[ProjecturedKernel.ToolModule; Module[getglobal(ProjecturedKernelTest, name) for name in (:ToyDocumented, :ToyApi, :ToyIndexed, :ToyShaped, :ToyExtra, :ToyEcho, :ToyStorage, :ToyAliased, :ToyRival, :ToyLookalike, :ToyMarked, :ToyShown, :ToySpelled, :NearToy, :EditorToy, :PictureToy, :_SummaryModule, :MeaningToy, :MethodKeysFixture, :RelevanceToy, :AnswerToy, :SearchToy)]],
    # They read the methods of a function, which Leia can not do.
    list_functions = Function[ProjecturedKernel.ToolModule.collect_method_keys, ProjecturedKernel.LlmModule.get_llm_backend_names,
        ProjecturedKernel.AgentModule._collect_val_kinds, ProjecturedKernel.EditorModule.collect_backend_types],
    # An operation writes a field of the first two, plain structs, by a copy with the new value. The choice of a backend calls the type that it finds.
    called_types = Type[ProjecturedKernelTest.PlainOpWindow, ProjecturedKernelTest.PlainOpServer, ProjecturedKernelTest.BuildProbeBackend],
    test_constants = [ProjecturedKernelTest => (:OUT_PROBE_LOG, :_JOB_STEPS, :_INTENT_ROUTE_STEPS, :_reconciled_indexes, :_BUILD_PROBE_STEPS, :_BUILD_PROBE_STOPPED, :_ROUTED_EDIT_STEPS,
        :_FRAME_GUARD_SIZES, :_FRAME_GUARD_LINEAR, :_KERNEL_FRAME_GUARD_OWNER_POSTS)])

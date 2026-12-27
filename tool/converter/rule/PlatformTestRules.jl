# The rules of the program with the tests of the platform. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a
# program is.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedConsole, ProjecturedJSON, ProjecturedPDF
import ProjecturedKernelExample, ProjecturedKernelTest, ProjecturedPlatformExample, ProjecturedPlatformTest
include(joinpath(@__DIR__, "SuiteRules.jl"))

# The lists and the dictionaries in `test_constants` get their values from probes, or hold the cases of a test. The others hold a cell, such as a theme,
# or a reference step, and no code changes them. The first line has the constants of the tests of the kernel that the program reaches.
# The work of the image sizes has one place in the program, because an editor keeps its demands for each such work.
const TEST_CONSTANTS = [
    ProjecturedPlatform.StyleModule => (:_IMAGE_SIZE_SOURCE,),
    ProjecturedKernelTest => (:OUT_PROBE_LOG, :_JOB_STEPS, :_BUILD_PROBE_STEPS, :_BUILD_PROBE_STOPPED, :_ROUTED_EDIT_STEPS),
    ProjecturedPlatformTest => (:_CONTRAST_RULES, :_URL_CASES, :_ITW_PROJECTION, :_RULES_KINDS, :_FACT_THEME, :_MTM_ROW_STEPS, :_DOCTREE_HOLD_EVENTS,
        :_DOCTREE_LABEL_COUNTS, :_TASK_RESULT_FAMILIES, :_OPP_REPL_GROUP_CASES, :_TASK_RESULT_TIMES, :_TASK_VIEW_PRESSES, :_TASK_VIEW_KIND_CALLS,
        :_TASK_VIEW_CARDS, :_TASK_PICTURE_SHAPES, :_TASK_PAGE_LINKED, :_TASK_PAGE_KIND_PRESSES, :_TN_APPEARANCE),
    ProjecturedPlatformTest._RoundTripProbe => (:_LEAF,),
    ProjecturedPlatformTest.FileChangeTests => (:_READ_ONLY_PROBE_READERS,)]

# `test_shell_completeness` reads the names in the module of the tests of the shell, which Giulia does not have.
make_suite_rules(make_editor_rules, "platform", ProjecturedPlatformTest.test_platform,
    ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedConsole", "ProjecturedJSON", "ProjecturedPDF"],
    ["ProjecturedKernelExample", "ProjecturedKernelTest", "ProjecturedPlatformExample", "ProjecturedPlatformTest"];
    replacements = ["EditorReplacements.gl"], julia_tests = [:test_shell_completeness], test_constants = TEST_CONSTANTS,
    # A test makes the steps of a text with a type in a variable.
    called_types = Type[ProjecturedKernel.ReferenceModule.ReferenceStep])

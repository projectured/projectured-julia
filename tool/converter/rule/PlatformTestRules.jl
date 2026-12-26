# The rules of the program with the tests of the platform. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a
# program is.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedConsole, ProjecturedJSON, ProjecturedPDF
import ProjecturedKernelExample, ProjecturedKernelTest, ProjecturedPlatformExample, ProjecturedPlatformTest
include(joinpath(@__DIR__, "SuiteRules.jl"))

# `test_shell_completeness` reads the names in the module of the tests of the shell, which Giulia does not have.
make_suite_rules(make_editor_rules, "platform", ProjecturedPlatformTest.test_platform,
    ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedConsole", "ProjecturedJSON", "ProjecturedPDF"],
    ["ProjecturedKernelExample", "ProjecturedKernelTest", "ProjecturedPlatformExample", "ProjecturedPlatformTest"];
    replacements = ["EditorReplacements.gl"], julia_tests = [:test_shell_completeness])

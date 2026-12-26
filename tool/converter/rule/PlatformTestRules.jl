# The rules of the program with the tests of the platform. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a
# program is.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedConsole, ProjecturedJSON, ProjecturedPDF
import ProjecturedKernelExample, ProjecturedKernelTest, ProjecturedPlatformExample, ProjecturedPlatformTest
include(joinpath(@__DIR__, "SuiteRules.jl"))

make_suite_rules(make_editor_rules, "platform", ProjecturedPlatformTest.test_platform,
    ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedConsole", "ProjecturedJSON", "ProjecturedPDF"],
    ["ProjecturedKernelExample", "ProjecturedKernelTest", "ProjecturedPlatformExample", "ProjecturedPlatformTest"];
    replacements = ["EditorReplacements.gl"])

# The rules of the program with the tests of the domain of JSON. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a
# program is, and `PlatformTestRules.jl` has the same helpers and replacements.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedConsole, ProjecturedJSON, ProjecturedPDF
import ProjecturedKernelExample, ProjecturedKernelTest, ProjecturedPlatformExample, ProjecturedPlatformTest, ProjecturedJSONExample, ProjecturedJSONTest
include(joinpath(@__DIR__, "SuiteRules.jl"))
foreach(file -> include(joinpath(@__DIR__, file)), ("HelpTable.jl", "FloatRange.jl", "NumberTexts.jl", "TomlTexts.jl", "CellMethods.jl"))

# The types of the themes that stand under the tools, which the replacement of `get_theme_place` lists with `TYPE_NAMES`.
Core.eval(ProjecturedPlatform.StyleModule, :(collect_tool_theme_types(type::Type) =
    filter(T -> first(get_theme_place(T)) === :tools, $(ProjecturedPlatform.DomainModule.compute_document_types)(type))))

# A function of the replacements that Julia does not have. It says whether a key of JSON needs no quotes in a path.
Core.eval(ProjecturedJSON.JsonModule, Expr(:function, :is_plain_key))

make_suite_rules(make_editor_rules, "json", ProjecturedJSONTest.test_json,
    ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedConsole", "ProjecturedJSON", "ProjecturedPDF"],
    ["ProjecturedKernelExample", "ProjecturedKernelTest", "ProjecturedPlatformExample", "ProjecturedPlatformTest", "ProjecturedJSONExample", "ProjecturedJSONTest"];
    replacements = ["EditorReplacements.leia", "WindowReplacements.leia", "ApplicationReplacements.leia", "PlatformTestReplacements.leia"],
    helpers = [HelpTable => "HelpTable.jl", FloatRanges => "FloatRange.jl", NumberTexts => "NumberTexts.jl", TomlTexts => "TomlTexts.jl", CellMethods => "CellMethods.jl"],
    # The guard of the layers reads the source files as Julia code.
    julia_tests = [:test_json_layering],
    test_constants = [ProjecturedPlatform.StyleModule => (:_IMAGE_SIZE_SOURCE,), ProjecturedPlatformTest => (:POSITION_NAVIGATION_KEYS, :TREE_NAVIGATION_KEYS)],
    # A test makes the steps of a text with a type in a variable.
    called_types = Type[ProjecturedKernel.ReferenceModule.ReferenceStep])

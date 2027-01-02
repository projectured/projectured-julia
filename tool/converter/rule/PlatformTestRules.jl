# The rules of the program with the tests of the platform. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a
# program is.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedConsole, ProjecturedJSON, ProjecturedPDF
import ProjecturedKernelExample, ProjecturedKernelTest, ProjecturedPlatformExample, ProjecturedPlatformTest
include(joinpath(@__DIR__, "SuiteRules.jl"))
foreach(file -> include(joinpath(@__DIR__, file)), ("HelpTable.jl", "ToolNames.jl", "FloatRange.jl", "NumberTexts.jl", "TomlTexts.jl", "CellMethods.jl"))

# The types of the themes that stand under the tools, which the replacement of `get_theme_place` lists with `TYPE_NAMES`.
Core.eval(ProjecturedPlatform.StyleModule, :(collect_tool_theme_types(type::Type) =
    filter(T -> first(get_theme_place(T)) === :tools, $(ProjecturedPlatform.DomainModule.compute_document_types)(type))))

# The types of the platform below a root, which the replacement of `_rules_leaf_types` lists with `TYPE_NAMES`.
Core.eval(ProjecturedPlatformTest, :(collect_layout_rule_types(root::Type) =
    filter(type -> Base.moduleroot(parentmodule(type)) === ProjecturedPlatform, compute_concrete_subtypes(root))))

# A function of the replacements that Julia does not have. It says whether a key of JSON needs no quotes in a path.
Core.eval(ProjecturedJSON.JsonModule, Expr(:function, :is_plain_key))

# The lists and the dictionaries in `test_constants` get their values from probes, or hold the cases of a test. The others hold a cell, such as a theme,
# or a reference step, and no code changes them. The first line has the constants of the tests of the kernel that the program reaches.
# The work of the image sizes has one place in the program, because an editor keeps its demands for each such work.
# A read of a stream gives the empty window itself, and a tooltip holds the gesture of the palette itself: `===` finds them, so each one has one copy.
const TEST_CONSTANTS = [
    ProjecturedPlatform.StyleModule => (:_IMAGE_SIZE_SOURCE,),
    ProjecturedPlatform.TaskModule => (:EMPTY_STREAM_WINDOW,),
    ProjecturedPlatform.GestureHelpModule => (:COMMAND_PALETTE_GESTURE,),
    ProjecturedKernelTest => (:OUT_PROBE_LOG, :_JOB_STEPS, :_BUILD_PROBE_STEPS, :_BUILD_PROBE_STOPPED, :_ROUTED_EDIT_STEPS),
    ProjecturedPlatformTest => (:_CONTRAST_RULES, :_URL_CASES, :_ITW_PROJECTION, :_RULES_KINDS, :_FACT_THEME, :_MTM_ROW_STEPS, :_DOCTREE_HOLD_EVENTS,
        :_DOCTREE_LABEL_COUNTS, :_TASK_RESULT_FAMILIES, :_OPP_REPL_GROUP_CASES, :_TASK_RESULT_TIMES, :_TASK_VIEW_PRESSES, :_TASK_VIEW_KIND_CALLS,
        :_TASK_VIEW_CARDS, :_TASK_PICTURE_SHAPES, :_TASK_PAGE_LINKED, :_TASK_PAGE_KIND_PRESSES, :_TN_APPEARANCE),
    ProjecturedPlatformTest._RoundTripProbe => (:_LEAF,),
    ProjecturedPlatformTest.FileChangeTests => (:_READ_ONLY_PROBE_READERS,)]

# `test_shell_completeness` reads the names in the module of the tests of the shell, which Leia does not have.
make_suite_rules(make_editor_rules, "platform", ProjecturedPlatformTest.test_platform,
    ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedConsole", "ProjecturedJSON", "ProjecturedPDF"],
    ["ProjecturedKernelExample", "ProjecturedKernelTest", "ProjecturedPlatformExample", "ProjecturedPlatformTest"];
    replacements = ["EditorReplacements.leia", "WindowReplacements.leia", "ApplicationReplacements.leia", "ToolReplacements.leia", "PlatformTestReplacements.leia"],
    helpers = [HelpTable => "HelpTable.jl", ToolNames => "ToolNames.jl", FloatRanges => "FloatRange.jl", NumberTexts => "NumberTexts.jl", TomlTexts => "TomlTexts.jl", CellMethods => "CellMethods.jl"],
    julia_tests = [:test_shell_completeness], test_constants = TEST_CONSTANTS,
    # A test makes the steps of a text, a segment and a projection with a type in a variable, and an edit makes a changed copy of a plain struct.
    called_types = Type[ProjecturedKernel.ReferenceModule.ReferenceStep, ProjecturedPlatform.TextModule.SegmentCoordinate,
        ProjecturedPlatformTest._RoundTripProbe.FaultyStringToSyntaxLeaf, ProjecturedPlatformTest.OfPlainWindow, ProjecturedPlatformTest.OfPlainServer,
        ProjecturedPlatformTest.OfPlainCounter, ProjecturedPlatformTest.ConvWindow, ProjecturedPlatformTest.ConvServer, ProjecturedPlatformTest.ConvHost])

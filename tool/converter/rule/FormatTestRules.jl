# The rules of the program with the tests of the domains that the whole editor opens: the formats of files, and the domains that such a format
# needs. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a program is. One program has all these tests, because
# the packages below them take most of the time of a conversion.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedConsole, ProjecturedPDF, ProjecturedJSON, ProjecturedYAML, ProjecturedXML, ProjecturedMarkdown, ProjecturedRST, ProjecturedSQL, ProjecturedBook, ProjecturedMath,
    ProjecturedGraph, ProjecturedChart, ProjecturedSequenceChart, ProjecturedMermaid, ProjecturedWorkflow, ProjecturedFormula, ProjecturedJulia, ProjecturedResearch
import ProjecturedKernelExample, ProjecturedKernelTest, ProjecturedPlatformExample, ProjecturedPlatformTest

const FORMAT_DOMAINS = ["JSON", "YAML", "XML", "Markdown", "RST", "SQL", "Book", "Math", "Graph", "Chart", "SequenceChart", "Mermaid", "Workflow", "Formula", "Julia", "Research"]
for domain in FORMAT_DOMAINS, kind in ("Example", "Test")
    Core.eval(Main, :(import $(Symbol("Projectured", domain, kind))))
end
include(joinpath(@__DIR__, "SuiteRules.jl"))
foreach(file -> include(joinpath(@__DIR__, file)), ("HelpTable.jl", "ToolNames.jl", "FloatRange.jl", "LinePatterns.jl", "DateTexts.jl", "NumberTexts.jl", "TomlTexts.jl", "CellMethods.jl"))

# The types of the themes that stand under the tools, which the replacement of `get_theme_place` lists with `TYPE_NAMES`.
Core.eval(ProjecturedPlatform.StyleModule, :(collect_tool_theme_types(type::Type) =
    filter(T -> first(get_theme_place(T)) === :tools, $(ProjecturedPlatform.DomainModule.compute_document_types)(type))))

# A function of the replacements that Julia does not have. It says whether a key of JSON needs no quotes in a path.
Core.eval(ProjecturedJSON.JsonModule, Expr(:function, :is_plain_key))

# The functions of `CodeReplacements.leia` that Julia does not have. They make the `Expr` of Julia from the code that the parser of Leia gives.
foreach(name -> Core.eval(ProjecturedJulia.JuliaModule, Expr(:function, name)), (:_make_parsed_expression, :_ends_with_semicolon))

let suites = [getglobal(getglobal(Main, Symbol("Projectured", domain, "Test")), Symbol("test_", lowercase(domain))) for domain in FORMAT_DOMAINS]
    # The guards of the layers read the source files as Julia code.
    layer_guards = [Symbol("test_", lowercase(domain), "_layering") for domain in FORMAT_DOMAINS]
    make_suite_rules(make_editor_rules, "formats", ProjecturedKernelTest.TestSuite("the formats", suites),
        [["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedConsole", "ProjecturedPDF"]; ["Projectured$domain" for domain in FORMAT_DOMAINS]],
        [["ProjecturedKernelExample", "ProjecturedKernelTest", "ProjecturedPlatformExample", "ProjecturedPlatformTest"]; ["Projectured$domain$kind" for domain in FORMAT_DOMAINS for kind in ("Example", "Test")]];
        replacements = ["EditorReplacements.leia", "WindowReplacements.leia", "ApplicationReplacements.leia", "ToolReplacements.leia", "DomainReplacements.leia", "FormatReplacements.leia", "CodeReplacements.leia"],
        # Seven tests read the names of these modules.
        module_tables = Module[ProjecturedMathExample, ProjecturedJuliaExample, ProjecturedGraph.GraphModule, ProjecturedJulia.JuliaModule, ProjecturedResearch.ResearchModule, ProjecturedWorkflow.WorkflowModule],
        # The parser of Leia, which reads the formulas and the Julia code.
        branch_functions = ["leia-parser" => ["parse_written_code"]],
        helpers = [HelpTable => "HelpTable.jl", ToolNames => "ToolNames.jl", FloatRanges => "FloatRange.jl", LinePatterns => "LinePatterns.jl", DateTexts => "DateTexts.jl", NumberTexts => "NumberTexts.jl", TomlTexts => "TomlTexts.jl", CellMethods => "CellMethods.jl"],
        julia_tests = layer_guards,
        # The lists of the keys and of the events that a test sends, and the tables of three tests.
        test_constants = [ProjecturedPlatform.StyleModule => (:_IMAGE_SIZE_SOURCE,), ProjecturedPlatformTest => (:POSITION_NAVIGATION_KEYS, :TREE_NAVIGATION_KEYS),
            ProjecturedKernelTest => (:_ALL_KEY_SYMBOLS, :_ALL_KEY_EVENTS, :_MOUSE_SAMPLE_XY, :_ALL_MOUSE_EVENTS, :_ALL_READER_EVENTS),
            ProjecturedMathTest => (:_TREE_STABLE,), ProjecturedJuliaTest => (:_JULIA_KINDS_OF_AN_EDIT, :_CE_TOOLS)],
        # A test makes the steps of a text with a type in a variable.
        called_types = Type[ProjecturedKernel.ReferenceModule.ReferenceStep])
end

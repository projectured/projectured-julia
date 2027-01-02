# The rules of the program with the tests of the domains that the whole editor opens: the formats of files, and the domains that such a format
# needs. The last value of the file is the `ProgramRules`. `SuiteRules.jl` says what such a program is. One program has all these tests, because
# the packages below them take most of the time of a conversion.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedConsole, ProjecturedPDF, ProjecturedJSON, ProjecturedYAML, ProjecturedXML, ProjecturedMarkdown, ProjecturedRST, ProjecturedSQL, ProjecturedBook, ProjecturedMath,
    ProjecturedGraph, ProjecturedChart, ProjecturedSequenceChart, ProjecturedMermaid, ProjecturedWorkflow, ProjecturedFormula, ProjecturedJulia, ProjecturedResearch
import ProjecturedKernelExample, ProjecturedKernelTest, ProjecturedPlatformExample, ProjecturedPlatformTest

const FORMAT_DOMAINS = ["JSON", "YAML", "XML", "Markdown", "RST", "SQL", "Book", "Math", "Graph", "Chart", "SequenceChart", "Mermaid", "Workflow", "Formula", "Julia", "Research"]

# The domains of each part, when some machines share the tests. Each part has about 150 tests.
const FORMAT_PARTS = [["Julia", "RST", "YAML", "XML", "SQL", "Math", "Book"], ["Graph", "Research"], ["Chart", "Formula", "Markdown"], ["Workflow", "SequenceChart", "JSON", "Mermaid"]]
sort!(reduce(vcat, FORMAT_PARTS)) == sort(FORMAT_DOMAINS) || error("the parts of the formats do not have each domain one time")

"The domains whose tests the program has: those of the part that the variable `FORMAT_PART` of the environment names, and all without it."
const TESTED_DOMAINS = haskey(ENV, "FORMAT_PART") ? FORMAT_PARTS[parse(Int, ENV["FORMAT_PART"])] : FORMAT_DOMAINS

for domain in FORMAT_DOMAINS, kind in ("Example", "Test")
    Core.eval(Main, :(import $(Symbol("Projectured", domain, kind))))
end
include(joinpath(@__DIR__, "SuiteRules.jl"))
foreach(file -> include(joinpath(@__DIR__, file)), ("HelpTable.jl", "NumberTexts.jl", "TomlTexts.jl", "CellMethods.jl", "EditorGaps.jl"))

# The functions of `CodeReplacements.leia` that Julia does not have. They make the `Expr` of Julia from the code that the parser of Leia gives.
foreach(name -> Core.eval(ProjecturedJulia.JuliaModule, Expr(:function, name)), (:_make_parsed_expression, :_ends_with_semicolon))
# The answer to `applicable(iterate, value)` in a test that walks over a document.
Core.eval(ProjecturedJuliaTest, Expr(:function, :has_iteration))

let suites = [getglobal(getglobal(Main, Symbol("Projectured", domain, "Test")), Symbol("test_", lowercase(domain))) for domain in TESTED_DOMAINS]
    # The guards of the layers read the source files as Julia code.
    layer_guards = [Symbol("test_", lowercase(domain), "_layering") for domain in TESTED_DOMAINS]
    make_suite_rules(make_editor_rules, "formats", ProjecturedKernelTest.TestSuite("the formats", suites),
        [["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedConsole", "ProjecturedPDF"]; ["Projectured$domain" for domain in FORMAT_DOMAINS]],
        [["ProjecturedKernelExample", "ProjecturedKernelTest", "ProjecturedPlatformExample", "ProjecturedPlatformTest"]; ["Projectured$domain$kind" for domain in FORMAT_DOMAINS for kind in ("Example", "Test")]];
        replacements = ["EditorReplacements.leia", "WindowReplacements.leia", "ApplicationReplacements.leia", "DomainReplacements.leia", "FormatReplacements.leia", "CodeReplacements.leia", "RunCodeReplacements.leia", "FormulaReplacements.leia"],
        # Seven tests read the names of these modules.
        module_tables = Module[ProjecturedMathExample, ProjecturedJuliaExample, ProjecturedGraph.GraphModule, ProjecturedJulia.JuliaModule, ProjecturedResearch.ResearchModule, ProjecturedWorkflow.WorkflowModule],
        # The compiler of Leia, which runs the formulas, and its parser, which reads them and the Julia code.
        branch_functions = ["leia-compiler" => ["run_code", "convert_julia_code", "parse_written_code"]],
        helpers = [HelpTable => "HelpTable.jl", NumberTexts => "NumberTexts.jl", TomlTexts => "TomlTexts.jl", CellMethods => "CellMethods.jl"],
        julia_tests = layer_guards,
        known_gaps = [EDITOR_GAPS; "842: the two parts of a union, as `T.a` and `T.b`" => ["ProjecturedKernel.DocumentModule._get_cell_layout_value_type(T::Union)"]],
        # A short run shows first how Leia treats the program. The other variable names tests of any domain that the program has in each case.
        test_count = parse(Int, get(ENV, "FORMAT_TEST_COUNT", "0")), more_tests = Symbol.(split(get(ENV, "FORMAT_MORE_TESTS", ""), ','; keepempty = false)),
        method_questions = [MethodQuestion(ProjecturedJuliaTest, :has_iteration, iterate, [nothing])],
        # The lists of the keys and of the events that a test sends, and the tables of three tests.
        test_constants = [ProjecturedPlatform.StyleModule => (:_IMAGE_SIZE_SOURCE,), ProjecturedPlatformTest => (:POSITION_NAVIGATION_KEYS, :TREE_NAVIGATION_KEYS),
            ProjecturedKernelTest => (:_ALL_KEY_SYMBOLS, :_ALL_KEY_EVENTS, :_MOUSE_SAMPLE_XY, :_ALL_MOUSE_EVENTS, :_ALL_READER_EVENTS),
            ProjecturedMathTest => (:_TREE_STABLE,), ProjecturedJuliaTest => (:_JULIA_KINDS_OF_AN_EDIT, :_CE_TOOLS)])
end

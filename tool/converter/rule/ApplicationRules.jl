# The rules of the program that opens the application window of ProjecturEd without a screen. The last value of the file is the `ProgramRules`.
#
# The program has the kernel, the platform, the SDL backend and each domain with a format of files. The domain of formulas has a field for a document of Julia
# code, so the package of that domain is here too, but no gesture opens a file of it. The chat with an agent needs the adapter for the Agent Client Protocol, and the
# packages AgentClientProtocol, JSON and StructUtils, whose replacements are in the folder `library`. The program has each method that its start or a test can reach. A method
# that Leia refuses only stops, and its error names it. The script `application-window-tests.jl` tests the window with `write_window_case`, which shows nothing: only
# `write_application_picture` and `run_projectured` draw with SDL.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON, ProjecturedYAML, ProjecturedXML, ProjecturedMarkdown, ProjecturedRST, ProjecturedSQL, ProjecturedBook, ProjecturedMath,
    ProjecturedGraph, ProjecturedChart, ProjecturedSequenceChart, ProjecturedMermaid, ProjecturedWorkflow, ProjecturedFormula, ProjecturedJulia, ProjecturedResearch, ProjecturedACP
include(joinpath(@__DIR__, "EditorSettings.jl"))
include(joinpath(@__DIR__, "HelpTable.jl"))
include(joinpath(@__DIR__, "ToolNames.jl"))
include(joinpath(@__DIR__, "FloatRange.jl"))
include(joinpath(@__DIR__, "LinePatterns.jl"))
include(joinpath(@__DIR__, "DateTexts.jl"))
include(joinpath(@__DIR__, "NumberTexts.jl"))
include(joinpath(@__DIR__, "TomlTexts.jl"))
include(joinpath(@__DIR__, "CellMethods.jl"))
include(joinpath(@__DIR__, "ChatWindow.jl"))
include(joinpath(@__DIR__, "ProgramOptions.jl"))
include(joinpath(@__DIR__, "ApplicationWindow.jl"))
include(joinpath(@__DIR__, "ApplicationWindowTest.jl"))

# The types of the themes that stand under the tools, which the replacement of `get_theme_place` lists with `TYPE_NAMES`.
Core.eval(ProjecturedPlatform.StyleModule, :(collect_tool_theme_types(type::Type) =
    filter(T -> first(get_theme_place(T)) === :tools, $(ProjecturedPlatform.DomainModule.compute_document_types)(type))))

# A function of the replacements that Julia does not have. It says whether a key of JSON needs no quotes in a path.
Core.eval(ProjecturedJSON.JsonModule, Expr(:function, :is_plain_key))

# The functions of `CodeReplacements.leia` that Julia does not have. They make the `Expr` of Julia from the code that the parser of Leia gives.
foreach(name -> Core.eval(ProjecturedJulia.JuliaModule, Expr(:function, name)), (:_make_parsed_expression, :_ends_with_semicolon))

# The types of the requests that the handler of the editor answers, which the replacement of `_is_request_served` lists with `TYPE_NAMES`.
Core.eval(ProjecturedACP.AcpModule, Expr(:function, :find_agent_program))
Core.eval(ProjecturedACP.AcpModule.ACP, :(list_served_requests(handler::Type) =
    [fieldtype(method.sig, 3) for method in methods(answer_request) if fieldtype(method.sig, 2) === handler && fieldtype(method.sig, 3) <: ProtocolObject]))

"The packages of the chat that are no part of the editor."
const AGENT_PACKAGES = Module[only(package for package in values(Base.loaded_modules) if nameof(package) === name && pathof(package) !== nothing) for name in (:StructUtils, :JSON, :AgentClientProtocol)]

let names = ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedSDL", "ProjecturedJSON", "ProjecturedYAML", "ProjecturedXML", "ProjecturedMarkdown", "ProjecturedRST", "ProjecturedSQL", "ProjecturedBook",
        "ProjecturedMath", "ProjecturedGraph", "ProjecturedChart", "ProjecturedSequenceChart", "ProjecturedMermaid", "ProjecturedWorkflow", "ProjecturedFormula", "ProjecturedJulia", "ProjecturedResearch", "ProjecturedACP"]
    find_area(path) = (parts = splitpath(path); length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[1])
    make_editor_rules("the application window without a screen", [get_editor_modules(names); AGENT_PACKAGES; HelpTable; ToolNames; FloatRanges; LinePatterns; DateTexts; NumberTexts; TomlTexts; CellMethods; ChatWindow; ProgramOptions; ApplicationWindow],
        [get_editor_entries(names); map(normpath ∘ pathof, AGENT_PACKAGES); [joinpath(@__DIR__, file) for file in ("HelpTable.jl", "ToolNames.jl", "FloatRange.jl", "LinePatterns.jl", "DateTexts.jl", "NumberTexts.jl", "TomlTexts.jl", "CellMethods.jl", "ChatWindow.jl", "ProgramOptions.jl", "ApplicationWindow.jl")]], find_area;
        branch = "application", replacements = ["EditorReplacements.leia", "WindowReplacements.leia", "ApplicationReplacements.leia", "ToolReplacements.leia", "DomainReplacements.leia", "FormatReplacements.leia", "CodeReplacements.leia", "AgentReplacements.leia", "ProgramReplacements.leia", ConverterModule.define_package_replacements!(AGENT_PACKAGES)...],
        # The tables of the variants of a message, and the version that the client says to the agent.
        fixed_types = Type[Dict{String, DataType}, Vector{Pair{DataType, Vector{String}}}, VersionNumber],
        build_macros = [Symbol("@compile_ahead"), Symbol("@setup_workload"), Symbol("@compile_workload")],
        # The parser of Leia, which reads the formulas and the Julia code.
        branch_functions = ["leia-parser" => ["parse_written_code"]],
        # The work of the image sizes has one place in the program, because an editor keeps its demands for each such work.
        start_constants = [make_start_constant(ProjecturedPlatform.StyleModule, :_IMAGE_SIZE_SOURCE)],
        parts = Dict("application" => ProgramPart([:run_projectured, :write_window_case, :write_application_picture, filter(name -> startswith(string(name), "test_"), Base.names(ApplicationWindowTest; all = true))...], Module[ApplicationWindowTest],
            # The program has all methods of its packages, because a person can press what no test has, and a file has forms that no test file has.
            [joinpath(@__DIR__, "ApplicationWindowTest.jl")]; stops = true, whole_lists = true)))
end

# The rules of the program that opens the application window of ProjecturEd without a screen. The last value of the file is the `ProgramRules`.
#
# The program has the kernel, the platform, the SDL backend and each domain with a format of files. The domain of formulas has a field for a document of Julia code, so the package of that domain is here too, but no gesture opens a file of it. No test opens a window of SDL: only `write_application_picture` draws with SDL. Its list has the methods that the tests run in Julia. Each other method only stops.
# These two commands write the list. The first one loads the packages from their source, because the constants of the editor call methods at the load too.
#
#     julia -O1 --startup-file=no --compiled-modules=no --project=environment/all --code-coverage=<file>.info tool/converter/rule/run-application-window.jl
#     julia --project=environment/all tool/converter/write-method-list.jl tool/converter/rule/ApplicationRules.jl <giulia> "application window" <file>.info

import ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON, ProjecturedYAML, ProjecturedXML, ProjecturedMarkdown, ProjecturedRST, ProjecturedSQL, ProjecturedBook, ProjecturedMath,
    ProjecturedGraph, ProjecturedChart, ProjecturedSequenceChart, ProjecturedMermaid, ProjecturedWorkflow, ProjecturedFormula, ProjecturedJulia, ProjecturedResearch
include(joinpath(@__DIR__, "EditorSettings.jl"))
include(joinpath(@__DIR__, "HelpTable.jl"))
include(joinpath(@__DIR__, "FloatRange.jl"))
include(joinpath(@__DIR__, "LinePatterns.jl"))
include(joinpath(@__DIR__, "DateTexts.jl"))
include(joinpath(@__DIR__, "NumberTexts.jl"))
include(joinpath(@__DIR__, "CellMethods.jl"))
include(joinpath(@__DIR__, "ApplicationWindow.jl"))
include(joinpath(@__DIR__, "ApplicationWindowTest.jl"))

# The types of the themes that stand under the tools, which the replacement of `get_theme_place` lists with `TYPE_NAMES`.
Core.eval(ProjecturedPlatform.StyleModule, :(collect_tool_theme_types(type::Type) =
    filter(T -> first(get_theme_place(T)) === :tools, $(ProjecturedPlatform.DomainModule.compute_document_types)(type))))

# A function of the replacements that Julia does not have. It says whether a key of JSON needs no quotes in a path.
Core.eval(ProjecturedJSON.JsonModule, Expr(:function, :is_plain_key))

"The names of the modules of the platform that the program does not use, because its assistant is off and it starts no other program and no terminal."
const UNUSED_MODULES = (:McpLogModule, :SystemProcessModule, :TerminalModule)

"The modules that `package` itself has, without those of `UNUSED_MODULES`."
function find_own_modules(package::Module)
    is_own(name) = isdefined(package, name) && getglobal(package, name) isa Module && getglobal(package, name) !== package && parentmodule(getglobal(package, name)) === package
    return Module[getglobal(package, name) for name in Base.names(package; all = true) if is_own(name) && !(name in UNUSED_MODULES)]
end

# A person can press what no gesture of the list has, a window of X11 calls more than one without a screen, and a file has forms that no test file has. So
# each module that gives the window its parts and each format of a file is whole. Only the domain of Julia keeps the list, because nothing reads Julia code.
const WINDOW_MODULES = [ProjecturedKernel; ProjecturedSDL; find_own_modules(ProjecturedPlatform); ProjecturedJSON; ProjecturedYAML; ProjecturedXML; ProjecturedMarkdown; ProjecturedRST;
    ProjecturedSQL; ProjecturedBook; ProjecturedMath; ProjecturedGraph; ProjecturedChart; ProjecturedSequenceChart; ProjecturedMermaid; ProjecturedWorkflow; ProjecturedFormula; ProjecturedResearch]

let names = ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedSDL", "ProjecturedJSON", "ProjecturedYAML", "ProjecturedXML", "ProjecturedMarkdown", "ProjecturedRST", "ProjecturedSQL", "ProjecturedBook",
        "ProjecturedMath", "ProjecturedGraph", "ProjecturedChart", "ProjecturedSequenceChart", "ProjecturedMermaid", "ProjecturedWorkflow", "ProjecturedFormula", "ProjecturedJulia", "ProjecturedResearch"]
    find_area(path) = (parts = splitpath(path); length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[1])
    make_editor_rules("the application window without a screen", [get_editor_modules(names); HelpTable; FloatRanges; LinePatterns; DateTexts; NumberTexts; CellMethods; ApplicationWindow],
        [get_editor_entries(names); [joinpath(@__DIR__, file) for file in ("HelpTable.jl", "FloatRange.jl", "LinePatterns.jl", "DateTexts.jl", "NumberTexts.jl", "CellMethods.jl", "ApplicationWindow.jl")]], find_area;
        branch = "application", method_lists = Dict("application window" => joinpath(@__DIR__, "ApplicationMethods.txt")), replacements = ["EditorReplacements.gl", "WindowReplacements.gl", "ApplicationReplacements.gl", "FormatReplacements.gl"],
        # Each color of a theme reads its palette, and the start reads the one of Radix about 96,000 times.
        start_constants = [make_start_constant(ProjecturedPlatform.StyleModule, name) for name in (:RADIX_PALETTE, :TAILWIND_PALETTE, :SOLARIZED_PALETTE, :OKLCH_PALETTE, :_IMAGE_SIZE_SOURCE)],
        parts = Dict("application" => ProgramPart([:run_projectured, :print_application_start, :print_gesture, :print_file_gesture, :write_application_picture, filter(name -> startswith(string(name), "test_"), Base.names(ApplicationWindowTest; all = true))...], Module[ApplicationWindowTest],
            [joinpath(@__DIR__, "ApplicationWindowTest.jl")]; run_list = "application window", stops = true,
            # Only Giulia calls the functions of the first six modules, so the run in Julia does not have them.
            whole_lists = true, whole_modules = [HelpTable; FloatRanges; LinePatterns; DateTexts; NumberTexts; CellMethods; ApplicationWindow; WINDOW_MODULES])))
end

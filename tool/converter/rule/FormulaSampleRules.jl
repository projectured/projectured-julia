# The rules of a small program with the code that a person writes into a formula or into the answer of a rule. The last value of the file is the `ProgramRules`.

import ProjecturedKernel, ProjecturedPlatform, ProjecturedMath, ProjecturedJulia, ProjecturedFormula
include(joinpath(@__DIR__, "EditorSettings.jl"))
foreach(file -> include(joinpath(@__DIR__, file)), ("HelpTable.jl", "NumberTexts.jl", "TomlTexts.jl", "CellMethods.jl", "FormulaSampleTest.jl"))

# The types of the themes that stand under the tools, which the replacement of `get_theme_place` lists with `TYPE_NAMES`.
Core.eval(ProjecturedPlatform.StyleModule, :(collect_tool_theme_types(type::Type) =
    filter(T -> first(get_theme_place(T)) === :tools, $(ProjecturedPlatform.DomainModule.compute_document_types)(type))))

# The functions of `CodeReplacements.leia` that Julia does not have.
foreach(name -> Core.eval(ProjecturedJulia.JuliaModule, Expr(:function, name)), (:_make_parsed_expression, :_ends_with_semicolon))

let names = ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedMath", "ProjecturedJulia", "ProjecturedFormula"], helpers = ("HelpTable.jl", "NumberTexts.jl", "TomlTexts.jl", "CellMethods.jl")
    find_area(path) = (parts = splitpath(path); length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[1])
    make_editor_rules("the code of formulas and of rules", [get_editor_modules(names); HelpTable; NumberTexts; TomlTexts; CellMethods],
        [get_editor_entries(names); [joinpath(@__DIR__, file) for file in helpers]], find_area; branch = "formulas",
        replacements = ["EditorReplacements.leia", "WindowReplacements.leia", "ApplicationReplacements.leia", "CodeReplacements.leia", "RunCodeReplacements.leia", "FormulaReplacements.leia"],
        # The program compiles the code of a formula while it runs, so it has the compiler of Leia.
        branch_functions = ["leia-compiler" => ["run_code", "convert_julia_code", "parse_written_code"]],
        parts = Dict("formulas" => ProgramPart(filter(name -> startswith(string(name), "test_"), Base.names(FormulaSampleTest; all = true)), Module[FormulaSampleTest], [joinpath(@__DIR__, "FormulaSampleTest.jl")]; stops = true)))
end

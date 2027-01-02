# The rules of the sample program that changes a module while it runs. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "ChangeProgram.jl"))
include(joinpath(@__DIR__, "ChangeTest.jl"))
# Only the program in Giulia has this function.
Core.eval(ChangeProgram, Expr(:function, :change_to_text))

ProgramRules("the sample program that changes a module", @__DIR__, Module[ChangeProgram], [joinpath(@__DIR__, "ChangeProgram.jl")], path -> first(splitext(basename(path)));
    replacements = [joinpath(@__DIR__, "ChangeReplacements.gl")],
    parts = Dict("changes" => ProgramPart([:test_changes_of_a_module], Module[ChangeTest], [joinpath(@__DIR__, "ChangeTest.jl")]; stops = true)),
    branch_functions = ["giulia-compiler" => ["run_code", "convert_julia_code", "parse_code", "compiler_get_new_code", "ask_program", "edit_program", "EditException", "change_program", "ChangeException"]], module_tables = Module[ChangeProgram.Shapes])

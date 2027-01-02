# The rules of the sample program that runs new code. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "EvaluationProgram.jl"))
include(joinpath(@__DIR__, "EvaluationTest.jl"))

ProgramRules("the sample program that runs new code", @__DIR__, Module[EvaluationProgram], [joinpath(@__DIR__, "EvaluationProgram.jl")], path -> first(splitext(basename(path)));
    replacements = [joinpath(@__DIR__, "EvaluationReplacements.gl")],
    parts = Dict("evaluation" => ProgramPart([:test_kept_names, :test_objects_in_code, :test_names_of_modules, :test_written_names, :test_code_of_a_text, :test_functions_in_a_module, :test_types_of_quoted_values, :test_quoted_names,
        :test_objects_by_quote, :test_quoted_values_in_functions, :test_codes_of_formulas], Module[EvaluationTest], [joinpath(@__DIR__, "EvaluationTest.jl")]; stops = true)),
    branch_functions = ["giulia-compiler" => ["run_code", "convert_julia_code", "parse_code", "compiler_get_new_code"]], module_tables = Module[EvaluationProgram.SampleShapes])

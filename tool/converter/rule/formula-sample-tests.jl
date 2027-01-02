# Tests the code of formulas and of rule answers in the converter, with the small program of `FormulaSampleRules.jl`.
#
#     julia --startup-file=no --project=environment/all tool/converter/rule/formula-sample-tests.jl [<giulia>]
#
# Without <giulia>, the tests of the program run in Julia. With it, the converter writes the text of the program, and Giulia builds an executable with it. The executable runs each test in a process
# of its own, because only an executable can run new code.

using Test
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: MISSING_FORM_MESSAGES, run_part

const FORMULA_RULES = include(joinpath(@__DIR__, "FormulaSampleRules.jl"))

@testset "the code of formulas and of rules" begin
    @testset "in Julia" begin
        foreach(name -> getglobal(FormulaSampleTest, name)(), FORMULA_RULES.parts["formulas"].tests)
    end

    isempty(ARGS) || @testset "in both languages" begin
        run = mktempdir(folder -> run_part(FORMULA_RULES, "formulas", abspath(ARGS[1]), folder))
        foreach(row -> println(row.name, ": Julia ", row.julia, ", Giulia ", row.giulia, " ", first(row.fault, 2000)), run.tests)
        foreach(println, run.faults)
        @test isempty(run.faults) && length(run.tests) == length(FORMULA_RULES.parts["formulas"].tests)
        # Each test runs new code. The stop at a form that Giulia does not have ends one of them, also when the test expects an exception.
        @test issetequal(run.executable_tests, [row.name for row in run.tests])
        @test all(row -> row.julia == "passed" && row.giulia == (row.name == "test_missing_form()" ? "waits" : "passed"), run.tests)
        @test any(row -> row.name == "test_missing_form()" && occursin(MISSING_FORM_MESSAGES, row.fault), run.tests)
    end
end

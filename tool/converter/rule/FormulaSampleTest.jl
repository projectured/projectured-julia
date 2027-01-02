"The tests of the code that a person writes into a formula or into the answer of a rule. They run in both languages."
module FormulaSampleTest

using Test
using ProjecturedFormula.FormulaModule: ComputeFormulasOperation, FormulaEnvironment, FormulaError, FormulaFormula, evaluate_formula
using ProjecturedJulia.JuliaModule: parse_julia
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ReferenceModule: @reference_rules, ElementReferenceStep, FieldReferenceStep, Reference, apply_reference_rules
using ProjecturedMath.MathModule: parse_math

make_sheet(pairs...) = FormulaEnvironment([FormulaFormula(name, parse_julia(code)) for (name, code) in pairs])
compute_value(sheet, index) = evaluate_formula(sheet.formulas[index], sheet)

function test_formula_code()
    sheet = make_sheet("rho" => "0.8", "queue" => "rho * 2", "items" => "[1, 2, 3]", "total" => "sum(items) + length(items)", "range" => "1:3", "table" => "Dict(\"a\" => rho)")
    @test compute_value(sheet, 2) == 1.6
    @test compute_value(sheet, 3) == [1, 2, 3]
    @test compute_value(sheet, 4) == 9
    # The program itself makes no such values.
    @test string(compute_value(sheet, 5)) == "1:3"
    @test compute_value(sheet, 6)["a"] == 0.8
end

function test_formula_functions()
    sheet = make_sheet("F" => "x -> x^2", "G" => "F(3)", "H" => "let y = G\n    y + 1\nend")
    @test compute_value(sheet, 1) isa Function
    @test compute_value(sheet, 2) == 9
    @test compute_value(sheet, 3) == 10
end

function test_formula_math()
    sheet = FormulaEnvironment([FormulaFormula("T", parse_julia("2")), FormulaFormula("H(u)", parse_math("u T")), FormulaFormula("K", parse_math("H(5)"))])
    @test compute_value(sheet, 3) == 10
end

function test_formula_errors()
    sheet = make_sheet("a" => "error(\"no\")", "b" => "a + 1", "c" => "c + 1", "e_1" => "e", "e" => "3")
    @test compute_value(sheet, 1).text == "#ERROR! no"
    @test compute_value(sheet, 2).text == "#ERROR! no"
    @test compute_value(sheet, 3).text == "#CYCLE!"
    # A formula with the name `e` wins over Euler's number.
    @test compute_value(sheet, 4) == 3
    @test compute_value(make_sheet("x" => "e + 1"), 1) == 3.718281828459045
end

function test_stored_values()
    sheet = make_sheet("a" => "2", "b" => "a * 21")
    evaluate_operation(nothing, ComputeFormulasOperation(sheet))
    @test sheet.formulas[2].result == 42
end

function test_rule_answers()
    rules = @reference_rules begin
        buckets[2].capacity => 20
        buckets[i].capacity => 10 * i
        when(buckets[i].rate, i > 2) => (i, "rate")
        buckets[i].rate => :low
    end
    make_path(index, name) = Reference(FieldReferenceStep("buckets"), ElementReferenceStep(index), FieldReferenceStep(name))
    @test apply_reference_rules(rules, make_path(2, "capacity")) == 20
    @test apply_reference_rules(rules, make_path(4, "capacity")) == 40
    @test apply_reference_rules(rules, make_path(3, "rate")) == (3, "rate")
    @test apply_reference_rules(rules, make_path(1, "rate")) === :low
end

"Giulia does not have `methods`, so this function only stops there."
throw_with_methods(value) = isempty(methods(sin)) ? value : error("the value is ", value)

# In Giulia, the stop must not count as the exception that the check waits for.
function test_missing_form()
    value = compute_value(make_sheet("x" => "1 + 1"), 1)
    @test_throws Exception throw_with_methods(value)
end

end # module

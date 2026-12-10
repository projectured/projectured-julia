# What a formula owes its file: a sheet written as its own constructor reads
# back with the same results, and a name in a formula's code binds to the
# formula of that name in the sheet.

using ProjecturedFormula.FormulaModule: FormulaEnvironment, FormulaError, FormulaFormula,
    get_formula_dependencies, get_formula_names, get_formula_value, wire_result!,
    would_create_cycle
using ProjecturedJulia.JuliaModule: parse_julia
using ProjecturedKernel.CellModule: Cell
using ProjecturedKernel.DocumentModule: @document, Document
using ProjecturedKernel.ReferenceModule: Reference
using ProjecturedMath.MathModule: parse_math
using ProjecturedPlatform.SerializationModule: FileProject, PredFile, get_file_content,
    load_project, parse_pred_text, print_pred_text, save_project!

function test_formula_file()
@testset "a formula and its file" begin

    @testset "a name in the code binds to the formula of that name" begin
        sheet = FormulaEnvironment([
            FormulaFormula("rho", parse_julia("0.8")),
            FormulaFormula("n", parse_julia("6")),
            FormulaFormula("p_block", parse_julia("(1 - rho) * rho^n / (1 - rho^(n + 1))")),
        ])
        p_block = sheet.formulas[3]
        @test get_formula_names(p_block.code) == ["rho", "n"]
        @test length(get_formula_dependencies(p_block, sheet)) == 2
        @test isapprox(get_formula_value(p_block), 0.066341; atol = 1e-5)
        # A changed load changes every number below it.
        sheet.formulas[1].code = parse_julia("0.5")
        @test isapprox(get_formula_value(p_block), 0.007874; atol = 1e-5)
        # A callee is a name, and the sheet holds no formula of the name `sqrt`.
        @test get_formula_names(parse_julia("sqrt(rho) + exp(n)")) == ["sqrt", "rho", "exp", "n"]
        # A name the sheet does not hold is an error the result says.
        stray = FormulaFormula("stray", parse_julia("rho + missing_name"))
        push!(getfield(sheet, :formulas)[], Cell(stray))
        wire_result!(stray, sheet)
        @test get_formula_value(stray) isa FormulaError
        @test startswith(get_formula_value(stray).text, "#ERROR!")
        @test !would_create_cycle(sheet, p_block, sheet.formulas[1])
        @test would_create_cycle(sheet, sheet.formulas[1], p_block)
    end

    @testset "a sheet round-trips through its constructor" begin
        sheet = FormulaEnvironment([
            FormulaFormula("rho", parse_julia("0.8")),
            FormulaFormula("n", parse_julia("6")),
            FormulaFormula("p_block", parse_julia("(1 - rho) * rho^n / (1 - rho^(n + 1))");
                           display_mode = :result),
        ])
        text = print_pred_text(sheet)
        @test startswith(text, "FormulaEnvironment(")
        @test occursin("FormulaFormula(", text)
        @test occursin("code = \"0.8\"", text)
        @test occursin("display_mode = :result", text)
        @test !occursin("result", replace(text, "display_mode = :result" => ""))
        loaded = parse_pred_text(text)
        @test loaded isa FormulaEnvironment
        @test length(loaded.formulas) == 3
        @test loaded.formulas[3].name == "p_block"
        @test loaded.formulas[3].display_mode === :result
        @test isapprox(get_formula_value(loaded.formulas[3]), 0.066341; atol = 1e-5)
        # Byte stable: a second print of the loaded sheet is the same text.
        @test print_pred_text(loaded) == text
        # The positional form reads too.
        one = parse_pred_text("FormulaFormula(\"rho\", \"0.8\")")
        @test one isa FormulaFormula && one.name == "rho"
        # Code is text and nothing else.
        @test_throws Exception parse_pred_text("FormulaFormula(name = \"rho\", code = 1)")
    end

    @testset "a function formula keeps its name in the file and reads back to a function" begin
        directory = mktempdir()
        sheet = FormulaEnvironment([
            FormulaFormula("S_{pure}(G)", parse_math("G exp(-2G)")),
            FormulaFormula("S_{peak}", parse_math("S_{pure}(0.5)")),
        ])
        project = FileProject(directory, [PredFile("study.pred", sheet)])
        @test save_project!(project) === true
        text = read(joinpath(directory, "study.pred"), String)
        @test occursin("name = \"S_{pure}(G)\"", text)
        back = get_file_content(load_project(directory, ["study.pred"]).files[1])
        pure, peak = back.formulas
        @test pure.name == "S_{pure}(G)"
        @test Base.invokelatest(get_formula_value(pure), 0.5) ≈ 0.5 * exp(-1)
        @test get_formula_value(peak) ≈ 0.5 * exp(-1)
        rm(directory; recursive = true, force = true)
    end

    @testset "a sheet saves as a file, and a reference into it splices back" begin
        # The code of a formula is a Julia tree the file writes as text, so the
        # save must not walk it: a node of the Julia domain that no file writes
        # would be an orphan, and it is not.
        directory = mktempdir()
        sheet = FormulaEnvironment([
            FormulaFormula("rho", parse_julia("0.8")),
            FormulaFormula("twice", parse_julia("2 * rho")),
        ])
        holder = TestFormulaHolder(formula = sheet.formulas[2])
        project = FileProject(directory, [PredFile("formulas.pred", sheet), PredFile("holder.pred", holder)])
        @test save_project!(project) === true
        @test occursin("code = \"2 * rho\"", read(joinpath(directory, "formulas.pred"), String))
        @test occursin("node(file(\"formulas.pred\"), \"formulas[2]\")", read(joinpath(directory, "holder.pred"), String))
        loaded = load_project(directory, ["holder.pred"]; follow = true)
        holder_back = get_file_content(loaded.files[1])
        @test holder_back.formula isa FormulaFormula
        @test holder_back.formula.name == "twice"
        @test isapprox(get_formula_value(holder_back.formula), 1.6; atol = 1e-9)
        rm(directory; recursive = true, force = true)
    end
end
end

"A document that holds one formula of a sheet, to prove a reference into the sheet."
@document struct TestFormulaHolder
    formula::Any = nothing
end

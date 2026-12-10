using ProjecturedFormula.FormulaModule: FormulaEnvironmentToTable, FormulaToSyntax
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure, StyleFont
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

function make_formula_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        RecursiveProjection(FormulaToSyntax()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

# The sheet as the grid of a spreadsheet: each cell shows the value of the formula
# that its name names, such as `B3`. The grid only shows the sheet; the view of
# `make_formula_projection_example` edits it.
make_formula_grid_projection_example(; measure=FontFileMeasure()) =
    ChainingProjection(FormulaEnvironmentToTable(),
                       NaturalToGraphics(measure=measure, font=StyleFont("Ubuntu", 20)))

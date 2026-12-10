using ProjecturedMath.MathModule: MathToGraphics, MathToSyntax
using ProjecturedPlatform.CollectionModule: CellVector
using ProjecturedPlatform.LayoutModule: CellVectorToVerticalLayout, LayoutToGraphics,
    VerticalLayoutToGraphicsCanvas
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection,
    TypeDispatchingProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

function make_math_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        RecursiveProjection(MathToSyntax()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

# The two-dimensional form: the math rules, plus the collection-to-stack rewrap
# so the example's list of formulas renders one under the other. Every element
# re-enters the same recursion, so a formula inside the stack is typeset by the
# math rules and anything else by whatever rule matches it.
function make_math_display_projection_example(; measure=FontFileMeasure())
    RecursiveProjection(TypeDispatchingProjection(vcat(
        MathToGraphics(measure=measure).dispatch,
        Pair{Type,Any}[CellVector => ChainingProjection(CellVectorToVerticalLayout(gap=16),
                                                        VerticalLayoutToGraphicsCanvas())],
        LayoutToGraphics().dispatch)))
end

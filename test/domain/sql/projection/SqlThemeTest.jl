# The SQL syntax follows the scales of the appearance: the natural renderer gives
# the SQL projections the scaled `SqlTheme` of its appearance, so at a font scale
# of 1.5 every text of a SQL document is 1.5 times as large, and a SQL projection
# that a builder gives no style has the default styles.

using ProjecturedKernel.CellModule: unwrap_cell
using ProjecturedKernel.ProjectionModule: PrinterContext, print_document
using ProjecturedPlatform.StyleModule: Appearance, AppearanceScale, ColorRole,
    get_scaled_theme!, get_theme_value, is_color_equal, resolve_theme_color
using ProjecturedSQL.SqlModule: SqlColumnDefinitionToSyntaxNode, SqlColumnNameToSyntaxLeaf,
    SqlColumnReference, SqlColumnReferenceToSyntaxLeaf,
    SqlCreateSchemaStatementToSyntaxNode, SqlScalarValue, SqlScalarValueToSyntaxLeaf,
    SqlSelectItemToSyntaxNode, SqlTableNameToSyntaxLeaf, SqlTheme, SqlToSyntax,
    get_sql_style, parse_sql_text

function test_sql_theme()
@testset "the SQL syntax follows the scales of the appearance" begin
    document = parse_sql_text("SELECT a FROM t WHERE a = 1")
    plain = draw_font_sizes(document, Appearance())
    @test !isempty(plain)
    @test draw_font_sizes(document, Appearance(scale = AppearanceScale(font_scale = 1.5))) == round.(Int, plain .* 1.5)
    @test SqlColumnReferenceToSyntaxLeaf().style.font.size == 14
    theme = get_scaled_theme!(Appearance(scale = AppearanceScale(font_scale = 1.5)), SqlTheme)
    leaf = SqlColumnReferenceToSyntaxLeaf(; style = get_sql_style(theme, :plain_text))
    @test leaf.style.font.size == 21
    @test is_color_equal(leaf.style.color, get_theme_value(SqlTheme(), :plain_text).color)
    # A projection holds its styles and no theme, and its builder reads a theme
    # that is not scaled as at no scale.
    # Each kind of name takes the role of its kind.
    role(name) = resolve_theme_color(ColorRole(name), Appearance())
    @test is_color_equal(SqlColumnReferenceToSyntaxLeaf().style.color, role(:field))
    @test is_color_equal(SqlColumnNameToSyntaxLeaf().style.color, role(:field))
    @test is_color_equal(SqlTableNameToSyntaxLeaf().style.color, role(:type_name))
    @test is_color_equal(SqlColumnDefinitionToSyntaxNode().type.color, role(:type_name))
    @test is_color_equal(SqlCreateSchemaStatementToSyntaxNode().name_style.color, role(:module_name))
    @test is_color_equal(SqlSelectItemToSyntaxNode().alias.color, role(:variable))
    @test !hasfield(SqlColumnReferenceToSyntaxLeaf, :theme)
    built = SqlToSyntax(; theme = SqlTheme())
    @test unwrap_cell(only(rule for rule in built.dispatch if first(rule) === SqlColumnReference)[2].style).font.size == 14
end

@testset "a SQL value takes the role of its kind, and follows a change of its kind" begin
    role(name) = resolve_theme_color(ColorRole(name), Appearance())
    color_of(value) = print_document(SqlScalarValueToSyntaxLeaf(), nothing, value, PrinterContext()).output.value.font_color
    @test color_of(SqlScalarValue(42)) == role(:number_literal)
    @test color_of(SqlScalarValue("x")) == role(:string_literal)
    @test color_of(SqlScalarValue(true)) == role(:boolean_literal)
    value = SqlScalarValue(42)
    leaf = print_document(SqlScalarValueToSyntaxLeaf(), nothing, value, PrinterContext()).output.value
    value.value = "x"
    @test leaf.content == "'x'"
    @test leaf.font_color == role(:string_literal)
end
end

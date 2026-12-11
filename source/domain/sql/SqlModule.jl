"""
    SqlModule

SQL statement documents: select, insert, update and other statements, after the ANSI
and PostgreSQL conventions. The AST is database-agnostic; `SqlToSyntax` renders it
and `SqlToCellTable` executes it against a `DatabaseInstance`.
"""
module SqlModule

using ..ImmutableModule
using ..ReferenceModule   # `@document` injects the implicit `selection::Union{Nothing, Reference}` field

# Imported to extend: this module adds a method to each of these.
import ..SerializationModule: make_reference_leaf, find_reference_marker, make_document_seed,
                              get_file_format_extensions, get_file_format_domain,
                              parse_document_string
import ..NaturalModule: make_syntax_projection, find_natural_file_format
import ..ProjectionModule: print_document, map_reference_forward, map_reference_backward
import ..ProjectionModule: map_operation_backward
import ..GestureBindingModule: read_gesture
import ..DisplayModule: make_workload_file

using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..IoMapModule
using ..OperationModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..SerializationModule
using ..StyleModule
using ..SyntaxModule
using ..TextModule

export SqlStatement, SqlSelectExpression, SqlFromBaseItem, SqlJoinType,
       SqlJoinCondition, SqlJoinConditionExpression, SqlWhereCondition, SqlBooleanExpression
export parse_sql_text, parse_sql_file
export SqlTheme, ScaledSqlTheme
export SqlInsertionToSyntaxLeaf,
       SqlAllColumnsToSyntaxLeaf, SqlColumnReferenceToSyntaxLeaf,
       SqlColumnNameToSyntaxLeaf, SqlTableNameToSyntaxLeaf,
       SqlTableExpressionToSyntaxLeaf, SqlSubqueryFromItemToSyntaxNode, SqlJoinTypeToSyntaxLeaf,
       SqlSelectItemToSyntaxNode, SqlSelectClauseToSyntaxNode,
       SqlFromItemToSyntaxNode, SqlFromClauseToSyntaxNode,
       SqlJoinedFromItemToSyntaxNode, SqlJoinOnConditionToSyntaxNode,
       SqlJoinUsingConditionToSyntaxNode,
       SqlWhereFilterConditionToSyntaxNode, SqlWhereClauseToSyntaxNode,
       SqlScalarValueToSyntaxLeaf, SqlRawExpressionToSyntaxLeaf, SqlRawConditionToSyntaxLeaf,
       SqlComparisonToSyntaxNode,
       SqlBooleanBinaryToSyntaxNode, SqlNotToSyntaxNode,
       SqlSelectStatementToSyntaxNode,
       SqlInsertStatementToSyntaxNode, SqlUpdateAssignmentToSyntaxNode,
       SqlUpdateStatementToSyntaxNode,
       SqlColumnDefinitionToSyntaxNode, SqlCreateTableStatementToSyntaxNode,
       SqlCreateSchemaStatementToSyntaxNode, SqlStatementListToSyntaxNode, SqlToSyntax
export SqlSelectStatement, SqlSelectClause, SqlFromClause, SqlWhereClause, SqlNothing, SqlDocument
export SqlFileFormat, SqlFile


include("SqlDocument.jl")
include("SqlParser.jl")
include("SqlTheme.jl")
include("SqlToSyntax.jl")
include("SqlFile.jl")

# The file that a workload of the window opens (`run_file_workload`).
make_workload_file(::Type{SqlFile}) =
    (; name = "a.sql", text = "SELECT name FROM people;\n", shown = r"people")

end # module

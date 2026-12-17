"""
    ProjecturedSQL

The SQL source domain.

The statement documents (select, insert, update, create), the text parser, and
the syntax projection. `ProjecturedODBC` runs these statements against a live
database; nothing here needs a driver.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedSQL

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, GestureBindingModule, ImmutableModule, IoMapModule,
    OperationModule, ProjectionModule, ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, NaturalModule,
    ProjectionAlgebraModule, SerializationModule, StyleModule, SyntaxModule, TextModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/sql/SqlModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedSQL`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .SqlModule
export ACSqlAllColumns, ACSqlAnd, ACSqlColumnAlias, ACSqlColumnDefinition, ACSqlColumnName,
       ACSqlColumnReference, ACSqlComparison, ACSqlCreateSchemaStatement,
       ACSqlCreateTableStatement, ACSqlCrossJoin, ACSqlDistinct, ACSqlFromClause,
       ACSqlFromItem, ACSqlFullOuterJoin, ACSqlInnerJoin, ACSqlInsertStatement,
       ACSqlInsertion, ACSqlJoinOnCondition, ACSqlJoinUsingCondition, ACSqlJoinedFromItem,
       ACSqlLeftOuterJoin, ACSqlNot, ACSqlNothing, ACSqlOr, ACSqlRawCondition,
       ACSqlRawExpression, ACSqlRightOuterJoin, ACSqlScalarValue, ACSqlSelectClause,
       ACSqlSelectItem, ACSqlSelectStatement, ACSqlStatementList, ACSqlSubqueryFromItem,
       ACSqlTableAlias, ACSqlTableExpression, ACSqlTableName, ACSqlTheme,
       ACSqlUpdateAssignment, ACSqlUpdateStatement, ACSqlWhereClause,
       ACSqlWhereFilterCondition, ASqlAllColumns, ASqlAnd, ASqlColumnAlias,
       ASqlColumnDefinition, ASqlColumnName, ASqlColumnReference, ASqlComparison,
       ASqlCreateSchemaStatement, ASqlCreateTableStatement, ASqlCrossJoin, ASqlDistinct,
       ASqlFromClause, ASqlFromItem, ASqlFullOuterJoin, ASqlInnerJoin, ASqlInsertStatement,
       ASqlInsertion, ASqlJoinOnCondition, ASqlJoinUsingCondition, ASqlJoinedFromItem,
       ASqlLeftOuterJoin, ASqlNot, ASqlNothing, ASqlOr, ASqlRawCondition, ASqlRawExpression,
       ASqlRightOuterJoin, ASqlScalarValue, ASqlSelectClause, ASqlSelectItem,
       ASqlSelectStatement, ASqlStatementList, ASqlSubqueryFromItem, ASqlTableAlias,
       ASqlTableExpression, ASqlTableName, ASqlTheme, ASqlUpdateAssignment,
       ASqlUpdateStatement, ASqlWhereClause, ASqlWhereFilterCondition, DCSqlAllColumns,
       DCSqlAnd, DCSqlColumnAlias, DCSqlColumnDefinition, DCSqlColumnName,
       DCSqlColumnReference, DCSqlComparison, DCSqlCreateSchemaStatement,
       DCSqlCreateTableStatement, DCSqlCrossJoin, DCSqlDistinct, DCSqlFromClause,
       DCSqlFromItem, DCSqlFullOuterJoin, DCSqlInnerJoin, DCSqlInsertStatement,
       DCSqlInsertion, DCSqlJoinOnCondition, DCSqlJoinUsingCondition, DCSqlJoinedFromItem,
       DCSqlLeftOuterJoin, DCSqlNot, DCSqlNothing, DCSqlOr, DCSqlRawCondition,
       DCSqlRawExpression, DCSqlRightOuterJoin, DCSqlScalarValue, DCSqlSelectClause,
       DCSqlSelectItem, DCSqlSelectStatement, DCSqlStatementList, DCSqlSubqueryFromItem,
       DCSqlTableAlias, DCSqlTableExpression, DCSqlTableName, DCSqlTheme,
       DCSqlUpdateAssignment, DCSqlUpdateStatement, DCSqlWhereClause,
       DCSqlWhereFilterCondition, ICSqlAllColumns, ICSqlAnd, ICSqlColumnAlias,
       ICSqlColumnDefinition, ICSqlColumnName, ICSqlColumnReference, ICSqlComparison,
       ICSqlCreateSchemaStatement, ICSqlCreateTableStatement, ICSqlCrossJoin, ICSqlDistinct,
       ICSqlFromClause, ICSqlFromItem, ICSqlFullOuterJoin, ICSqlInnerJoin,
       ICSqlInsertStatement, ICSqlInsertion, ICSqlJoinOnCondition, ICSqlJoinUsingCondition,
       ICSqlJoinedFromItem, ICSqlLeftOuterJoin, ICSqlNot, ICSqlNothing, ICSqlOr,
       ICSqlRawCondition, ICSqlRawExpression, ICSqlRightOuterJoin, ICSqlScalarValue,
       ICSqlSelectClause, ICSqlSelectItem, ICSqlSelectStatement, ICSqlStatementList,
       ICSqlSubqueryFromItem, ICSqlTableAlias, ICSqlTableExpression, ICSqlTableName,
       ICSqlTheme, ICSqlUpdateAssignment, ICSqlUpdateStatement, ICSqlWhereClause,
       ICSqlWhereFilterCondition, MCSqlAllColumns, MCSqlAnd, MCSqlColumnAlias,
       MCSqlColumnDefinition, MCSqlColumnName, MCSqlColumnReference, MCSqlComparison,
       MCSqlCreateSchemaStatement, MCSqlCreateTableStatement, MCSqlCrossJoin, MCSqlDistinct,
       MCSqlFromClause, MCSqlFromItem, MCSqlFullOuterJoin, MCSqlInnerJoin,
       MCSqlInsertStatement, MCSqlInsertion, MCSqlJoinOnCondition, MCSqlJoinUsingCondition,
       MCSqlJoinedFromItem, MCSqlLeftOuterJoin, MCSqlNot, MCSqlNothing, MCSqlOr,
       MCSqlRawCondition, MCSqlRawExpression, MCSqlRightOuterJoin, MCSqlScalarValue,
       MCSqlSelectClause, MCSqlSelectItem, MCSqlSelectStatement, MCSqlStatementList,
       MCSqlSubqueryFromItem, MCSqlTableAlias, MCSqlTableExpression, MCSqlTableName,
       MCSqlTheme, MCSqlUpdateAssignment, MCSqlUpdateStatement, MCSqlWhereClause,
       MCSqlWhereFilterCondition, MSqlAllColumns, MSqlAnd, MSqlColumnAlias,
       MSqlColumnDefinition, MSqlColumnName, MSqlColumnReference, MSqlComparison,
       MSqlCreateSchemaStatement, MSqlCreateTableStatement, MSqlCrossJoin, MSqlDistinct,
       MSqlFromClause, MSqlFromItem, MSqlFullOuterJoin, MSqlInnerJoin, MSqlInsertStatement,
       MSqlInsertion, MSqlJoinOnCondition, MSqlJoinUsingCondition, MSqlJoinedFromItem,
       MSqlLeftOuterJoin, MSqlNot, MSqlNothing, MSqlOr, MSqlRawCondition, MSqlRawExpression,
       MSqlRightOuterJoin, MSqlScalarValue, MSqlSelectClause, MSqlSelectItem,
       MSqlSelectStatement, MSqlStatementList, MSqlSubqueryFromItem, MSqlTableAlias,
       MSqlTableExpression, MSqlTableName, MSqlTheme, MSqlUpdateAssignment,
       MSqlUpdateStatement, MSqlWhereClause, MSqlWhereFilterCondition, RCSqlAllColumns,
       RCSqlAnd, RCSqlColumnAlias, RCSqlColumnDefinition, RCSqlColumnName,
       RCSqlColumnReference, RCSqlComparison, RCSqlCreateSchemaStatement,
       RCSqlCreateTableStatement, RCSqlCrossJoin, RCSqlDistinct, RCSqlFromClause,
       RCSqlFromItem, RCSqlFullOuterJoin, RCSqlInnerJoin, RCSqlInsertStatement,
       RCSqlInsertion, RCSqlJoinOnCondition, RCSqlJoinUsingCondition, RCSqlJoinedFromItem,
       RCSqlLeftOuterJoin, RCSqlNot, RCSqlNothing, RCSqlOr, RCSqlRawCondition,
       RCSqlRawExpression, RCSqlRightOuterJoin, RCSqlScalarValue, RCSqlSelectClause,
       RCSqlSelectItem, RCSqlSelectStatement, RCSqlStatementList, RCSqlSubqueryFromItem,
       RCSqlTableAlias, RCSqlTableExpression, RCSqlTableName, RCSqlTheme,
       RCSqlUpdateAssignment, RCSqlUpdateStatement, RCSqlWhereClause,
       RCSqlWhereFilterCondition, ScaledSqlTheme, SqlAllColumns, SqlAllColumnsToSyntaxLeaf,
       SqlAnd, SqlBooleanBinaryToSyntaxNode, SqlBooleanExpression, SqlColumnAlias,
       SqlColumnDefinition, SqlColumnDefinitionToSyntaxNode, SqlColumnName,
       SqlColumnNameToSyntaxLeaf, SqlColumnReference, SqlColumnReferenceToSyntaxLeaf,
       SqlComparison, SqlComparisonToSyntaxNode, SqlCreateSchemaStatement,
       SqlCreateSchemaStatementToSyntaxNode, SqlCreateTableStatement,
       SqlCreateTableStatementToSyntaxNode, SqlCrossJoin, SqlDistinct, SqlDocument, SqlFile,
       SqlFileFormat, SqlFromBaseItem, SqlFromClause, SqlFromClauseToSyntaxNode,
       SqlFromItem, SqlFromItemToSyntaxNode, SqlFullOuterJoin, SqlInnerJoin,
       SqlInsertStatement, SqlInsertStatementToSyntaxNode, SqlInsertion,
       SqlInsertionToSyntaxLeaf, SqlJoinCondition, SqlJoinConditionExpression,
       SqlJoinOnCondition, SqlJoinOnConditionToSyntaxNode, SqlJoinType,
       SqlJoinTypeToSyntaxLeaf, SqlJoinUsingCondition, SqlJoinUsingConditionToSyntaxNode,
       SqlJoinedFromItem, SqlJoinedFromItemToSyntaxNode, SqlLeftOuterJoin, SqlNot,
       SqlNotToSyntaxNode, SqlNothing, SqlOr, SqlRawCondition, SqlRawConditionToSyntaxLeaf,
       SqlRawExpression, SqlRawExpressionToSyntaxLeaf, SqlRightOuterJoin, SqlScalarValue,
       SqlScalarValueToSyntaxLeaf, SqlSelectClause, SqlSelectClauseToSyntaxNode,
       SqlSelectExpression, SqlSelectItem, SqlSelectItemToSyntaxNode, SqlSelectStatement,
       SqlSelectStatementToSyntaxNode, SqlStatement, SqlStatementList,
       SqlStatementListToSyntaxNode, SqlSubqueryFromItem, SqlSubqueryFromItemToSyntaxNode,
       SqlTableAlias, SqlTableExpression, SqlTableExpressionToSyntaxLeaf, SqlTableName,
       SqlTableNameToSyntaxLeaf, SqlTheme, SqlToSyntax, SqlUpdateAssignment,
       SqlUpdateAssignmentToSyntaxNode, SqlUpdateStatement, SqlUpdateStatementToSyntaxNode,
       SqlWhereClause, SqlWhereClauseToSyntaxNode, SqlWhereCondition,
       SqlWhereFilterCondition, SqlWhereFilterConditionToSyntaxNode, get_sql_style,
       parse_sql_file, parse_sql_text

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(SqlModule)
    run_file_workload(SqlModule.SqlFile)
end

end # module ProjecturedSQL

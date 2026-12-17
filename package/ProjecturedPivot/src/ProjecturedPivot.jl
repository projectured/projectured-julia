"""
    ProjecturedPivot

The pivot domain.

The pivot table, its dimensions and its measures, the cross table that cuts the
rows of any table of the table interface into parts, and the view of the parts.
A cell can show a chart of its part, so this depends on `ProjecturedChart`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedPivot

using ProjecturedChart
using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedChart: ChartModule
using ProjecturedKernel: AgentModule, CellModule, DocumentModule, EditorModule, EventModule,
    GestureBindingModule, GestureModule, ImmutableModule, IntentModule, IoMapModule, OperationModule,
    ProjectionModule, ReferenceModule, ToolModule
using ProjecturedPlatform: AssistantModule, CollectionModule, DomainModule, DraggingModule,
    GraphicsModule, LayoutModule, ProjectionAlgebraModule, StyleModule, TooltipModule,
    WidgetModule

using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/pivot/PivotModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedPivot`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .PivotModule
export ACPivotBarChartView, ACPivotCellRow, ACPivotCells, ACPivotChartCell,
       ACPivotDimension, ACPivotGroupView, ACPivotInsertion, ACPivotLineChartView,
       ACPivotMeasure, ACPivotNothing, ACPivotNumberView, ACPivotPartTable,
       ACPivotPieChartView, ACPivotRowsView, ACPivotTable, APivotBarChartView,
       APivotCellRow, APivotCells, APivotChartCell, APivotDimension, APivotGroupView,
       APivotInsertion, APivotLineChartView, APivotMeasure, APivotNothing, APivotNumberView,
       APivotPartTable, APivotPieChartView, APivotRowsView, APivotTable,
       DCPivotBarChartView, DCPivotCellRow, DCPivotCells, DCPivotChartCell,
       DCPivotDimension, DCPivotGroupView, DCPivotInsertion, DCPivotLineChartView,
       DCPivotMeasure, DCPivotNothing, DCPivotNumberView, DCPivotPartTable,
       DCPivotPieChartView, DCPivotRowsView, DCPivotTable, ICPivotBarChartView,
       ICPivotCellRow, ICPivotCells, ICPivotChartCell, ICPivotDimension, ICPivotGroupView,
       ICPivotInsertion, ICPivotLineChartView, ICPivotMeasure, ICPivotNothing,
       ICPivotNumberView, ICPivotPartTable, ICPivotPieChartView, ICPivotRowsView,
       ICPivotTable, MCPivotBarChartView, MCPivotCellRow, MCPivotCells, MCPivotChartCell,
       MCPivotDimension, MCPivotGroupView, MCPivotInsertion, MCPivotLineChartView,
       MCPivotMeasure, MCPivotNothing, MCPivotNumberView, MCPivotPartTable,
       MCPivotPieChartView, MCPivotRowsView, MCPivotTable, MPivotBarChartView,
       MPivotCellRow, MPivotCells, MPivotChartCell, MPivotDimension, MPivotGroupView,
       MPivotInsertion, MPivotLineChartView, MPivotMeasure, MPivotNothing, MPivotNumberView,
       MPivotPartTable, MPivotPieChartView, MPivotRowsView, MPivotTable, PivotBarChartView,
       PivotBin, PivotCellRow, PivotCellView, PivotCells, PivotChartCell,
       PivotChartCellToChart, PivotCrossTable, PivotDimension, PivotDocument,
       PivotGroupView, PivotInsertion, PivotLineChartView, PivotMeasure, PivotMonth,
       PivotNothing, PivotNumberView, PivotPartTable, PivotPartTableToWidget,
       PivotPieChartView, PivotRowsView, PivotTable, PivotTableToWidget,
       PivotTableToWidgetIoMap, PivotTotal, RCPivotBarChartView, RCPivotCellRow,
       RCPivotCells, RCPivotChartCell, RCPivotDimension, RCPivotGroupView, RCPivotInsertion,
       RCPivotLineChartView, RCPivotMeasure, RCPivotNothing, RCPivotNumberView,
       RCPivotPartTable, RCPivotPieChartView, RCPivotRowsView, RCPivotTable,
       collect_pivot_cell_views, compute_pivot_cross_table, compute_pivot_measure,
       describe_pivot_cell_view, describe_pivot_measure, find_pivot_part_rows,
       find_pivot_value, format_pivot_value, get_pivot_cell_document, get_pivot_cell_key,
       get_pivot_cell_view, get_pivot_cell_view_lines, get_pivot_column_count,
       get_pivot_measures, get_pivot_row_count, make_pivot_cell_document,
       make_pivot_chart_cell_projection, make_pivot_part_table_projection, make_pivot_table,
       make_pivot_table_projection, move_pivot_field!

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(PivotModule)
end

end # module ProjecturedPivot

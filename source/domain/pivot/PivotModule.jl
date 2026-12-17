"""
    PivotModule

Pivot tables: a table cut into parts by the values of its dimensions, and a
view of each part. The source is any table of the table interface of the
collection slice, so a data frame, a vector of named tuples and a named tuple of
vectors pivot alike, and a part of a data frame is a `SubDataFrame`.

A [`PivotTable`](@ref) holds the source and five zones: the unused dimensions,
the column, the row and the cell dimensions, and the measures. The row and the
column dimensions cut the rows of the source into the cells of a
[`PivotCrossTable`](@ref); the keys that occur make the headers, and the part of
each cell is an index vector into the source. [`PivotTableToWidget`](@ref) draws
the zones as a bar above a table whose headers have one level for each
dimension, and each cell shows the document that the view of the pivot makes.
A drag of a badge of the bar, or a key, moves a dimension from one zone to
another.
"""
module PivotModule

using Dates

using ..ChartModule

# Imported to extend: this module adds a method to each of these.
import ..ProjectionModule: print_document, read_intent, map_reference_forward, map_reference_backward
import ..EditorModule: make_change
import ..WidgetModule: make_graphics_projection
import ..DomainModule: compute_context_menu
import ..GestureBindingModule: get_document_gesture_bindings_own, read_gesture
import ..AssistantModule: get_assistant_api_description

using ..AgentModule
using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..DraggingModule
using ..EditorModule
using ..EventModule
using ..GestureBindingModule
using ..GestureModule
using ..GraphicsModule
using ..ImmutableModule
using ..IntentModule
using ..IoMapModule
using ..LayoutModule
using ..OperationModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..StyleModule
using ..ToolModule
using ..TooltipModule
using ..WidgetModule

export PivotDimension, PivotMeasure, PivotCellView, PivotNumberView, PivotRowsView, PivotBarChartView,
       PivotLineChartView, PivotPieChartView, PivotGroupView, PivotChartCell, PivotPartTable, PivotTable, PivotCells,
       PivotCellRow, make_pivot_table
export PivotTotal, PivotBin, PivotMonth, PivotCrossTable, get_pivot_row_count, get_pivot_column_count, find_pivot_part_rows,
       compute_pivot_cross_table, compute_pivot_measure, find_pivot_value
export get_pivot_cell_view, describe_pivot_cell_view, get_pivot_cell_view_lines, get_pivot_measures,
       describe_pivot_measure, format_pivot_value, get_pivot_cell_document, get_pivot_cell_key,
       make_pivot_cell_document
export PivotChartCellToChart, make_pivot_chart_cell_projection
export collect_pivot_cell_views
export move_pivot_field!
export PivotTableToWidget, PivotTableToWidgetIoMap, make_pivot_table_projection
export PivotPartTableToWidget, make_pivot_part_table_projection

include("PivotDocument.jl")
include("PivotCrossTable.jl")
include("PivotCellView.jl")
include("PivotChartView.jl")
include("PivotGroupView.jl")
include("PivotMenu.jl")
include("PivotZoneEdit.jl")
include("PivotTableToWidget.jl")
include("PivotPartTableToWidget.jl")
include("PivotTableDisplay.jl")

# A pivot draws as its bar and its table in a tab, and inside any document that
# the natural renderer draws.
make_graphics_projection(::Type{PivotTable}; measure, appearance) =
    make_pivot_table_projection(; measure, appearance)
make_graphics_projection(::Type{PivotPartTable}; measure, appearance) =
    make_pivot_part_table_projection(; measure, appearance)
make_graphics_projection(::Type{PivotChartCell}; measure, appearance) =
    make_pivot_chart_cell_projection(; measure, appearance)

# The sentence that the system text of a window says about a pivot: what a pivot
# table is. The verbs of a pivot and their examples are in their docstrings.
get_assistant_api_description(::Val{:pivot}) =
    "A pivot table groups the rows of a table by the values of its fields, " *
    "and computes measures over each group."

end # module PivotModule

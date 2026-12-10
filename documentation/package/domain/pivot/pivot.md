# Pivot domain

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [domain-anatomy.md](../../../design/domain-anatomy.md), [collection.md](../../platform/collection/collection.md), [widget.md](../../platform/widget/widget.md)

`ProjecturedPivot` cuts a table into parts by the values of its dimensions. The values of the row dimensions make the row headers, the values of the column dimensions make the column headers, and each cell shows the part of the table where its row and its column meet. This document says what a pivot holds, how it finds the parts, and what it reads of its source.

## How it works

### The source

A pivot reads its source through the table interface of the collection slice: `is_table`, `get_table_row_count`, `get_table_column_names`, `get_table_column_type`, `get_table_value`, `find_table_column` and `make_table_part`. So any table pivots alike:

- a vector of named tuples, and a named tuple of vectors of one length, which the collection slice reads;
- a `TablePart`, the rows of a table by their numbers, which is a table itself;
- a data frame, which `ProjecturedDataFrames` reads. Its part is a `SubDataFrame`, so an edit in a part writes the frame.

The pivot does not depend on DataFrames, and `ProjecturedDataFrames` does not depend on the pivot. The pivot depends on the chart domain, because its cells hold charts.

### The documents

| Document | What it holds |
| --- | --- |
| `PivotTable` | `source`, the five zones, `cell_view`, `source_version`, and the computed `cross_table` and `cells` |
| `PivotDimension` | `column`, `order` (`:natural` or `:first`), `descending`, and `hidden_values` |
| `PivotMeasure` | `column` and `aggregate`: `:count`, `:sum`, `:mean`, `:minimum`, `:maximum` or `:distinct_count` |
| `PivotNumberView` | a kind of `PivotCellView`: the cell shows the value of each measure |
| `PivotCells`, `PivotCellRow` | what the path `cells[r][c]` steps through |

The five zones of a `PivotTable` are `CellVector`s, in the order of the rows of the bar above the table:

- `unused_dimensions`: the dimensions that no zone uses;
- `column_dimensions`: one level of column headers each;
- `row_dimensions`: one level of row headers each;
- `cell_dimensions`: the dimensions that the view of a cell uses inside it;
- `measures`: what a cell computes from its part.

A zone is a `CellVector`, so the move of a dimension from one zone to another is a `MoveRangeOperation` of the dragging slice. It keeps the cell of the dimension and has an inverse.

`make_pivot_table(source; rows, columns, cells, measures)` makes a pivot whose zones hold the named columns, and puts every other column of the source in `unused_dimensions`. It also sets the two computed fields: `cross_table`, the cross table of the source, computed again when a zone, a dimension or `source_version` changes, and `cells`.

### The parts

`compute_pivot_cross_table(pivot)` gives a `PivotCrossTable`: the row keys, the column keys, and the rows of the source in each cell. A key is the tuple of the values of the dimensions of its axis. Only the keys that occur in the source are there. An axis with no dimension has one key, the empty tuple.

The computation makes one pass over each dimension, and reads the column as a vector when the kind of table holds one:

1. Each value of a dimension gets a code, in the order in which the values first occur. A hidden value gets the code 0, and its rows are in no part.
2. The codes of the dimensions of an axis make the code of a combination: one `Int` in mixed radix, or a vector of codes when the counts of the values do not fit in an `Int`.
3. The keys sort by the order of each dimension, the first dimension first. `:natural` is the order of `isless`, and two values that `isless` does not compare sort by their texts. `missing` is a value of its own, last in either direction.
4. A stable sort of the rows by their cells gives the part of each cell as a range of one vector, in the order of the source.

`find_pivot_part_rows(cross, r, c)` gives the rows of a cell, or `nothing` for a cell that no row reaches. `make_table_part(source, rows)` gives the part itself.

**Order and limit.** A dimension orders its values by `isless` (`:natural`), by their first occurrence (`:first`), or by the value of the first measure of the pivot over the rows of each value (`:measure`); `descending` turns the order round. `limit`, when it is not 0, keeps the first values in that order and leaves out the rows of the others, so a descending order by the measure and a limit of 10 is the top 10. `hidden_values` leaves out the rows of the values that it names.

**Derived dimensions.** The `bin` of a dimension derives the value of a row from its column: a positive number is the width of the bins of a number, so a value is a `PivotBin` such as `10–20`; `:year`, `:month` and `:day` take the year, the `PivotMonth` such as `2024-03`, or the day of a date. The pivot uses the standard library `Dates` for this. A column dimension with no limit of its own keeps its first 200 values, so a column of thousands of values does not make a table too wide to draw, and its badge says how many values it has, such as `price (1234 values)`, in the colour of a warning. The menu of a dimension offers two widths of bins for a column of numbers, about a tenth of its range and ten times that, and the year, the month and the day for a column of dates.

**Totals.** A key whose value is `PivotTotal()` from some level on is a total: `("EU", PivotTotal())` is the subtotal of EU, and a key of only `PivotTotal()` is the total. With `totals` on the pivot, a subtotal row follows each run of an outer row dimension, a total row follows every row, and a total column every column. The details sort by their prefixes, so a total covers a contiguous range of details (`row_details`, `column_details`), and its part is gathered from the parts of those details when it is read: a total costs nothing until a cell shows it. A run of the row headers whose prefix is in `collapsed` shows only its subtotal row, with or without the totals, and its label starts with ▸. An Alt+double click on the label of a run of an outer level selects the text of the label, and Alt+Up widens it to the run. Enter on a selected run, or on the text of its label, closes or opens it.

The cost, measured on 2026-10-06 with a data frame and three dimensions of 4, 40 and 10 values: 0.07 s for one million rows and 1.0 s for ten million rows. The `groupby` of DataFrames takes 0.05 s and 0.66 s for the same groups.

### The cells

A path names a cell of a pivot by its row and its column in the cross table: `cells[r][c]`, and `cells[r]` names the row. `PivotCells` and `PivotCellRow` are what the path steps through, as the rows of a data frame view are. The document of a cell is made by the view of the pivot when a path or the table first reaches it, and `PivotCells` keeps it by the key of its row, the key of its column and the kind of the view. So a change of the pivot that keeps both keys keeps the document, and a selection inside it. A new cross table drops the documents of the keys that it does not have.

`get_pivot_cell_view(pivot)` is the kind of view of the cells: the `cell_view` of the pivot, or the one that follows from its cell dimensions. With no cell dimension the cells show numbers, and with cell dimensions they show rows. The kinds:

- `PivotNumberView` shows the value of each measure of the part, with `format_pivot_value`: a whole number with no fraction, any other number with at most two decimal places. A pivot with no measure shows the count of the rows.
- `PivotRowsView` shows the rows of the part as a table, in the columns of the cell dimensions, or in every column when there is none. The package of the source gives the table through the seam `make_table_document` of the collection slice: a data frame gives a `DataFrameView` of its `SubDataFrame`, so an edit in the cell writes the frame. Any other source gives a `PivotPartTable`, which `PivotPartTableToWidget` draws as a read-only table whose rows are a list. The corner of the table shows the count of the rows of the part.

- `PivotBarChartView`, `PivotLineChartView` and `PivotPieChartView` show a chart of the first measure over the values of the first cell dimension in the part, with a series for each value of the second. The data of every chart is computed in one pass over the parts, so every cell has the same categories and the same range of values, and the charts can be compared; a line has its x from values that are numbers, and a pie gives a value the same colour in every cell. The cell holds a `PivotChartCell`, which the chain of the chart domain draws at the size of the cell, with no title, no legend and no labels of the axes.

- `PivotGroupView` is a layout of the table rather than a view of a cell: the rows of the table are the rows of the source in the order of their groups, under the columns of the cell dimensions or under every column that is no row dimension, and the columns of the pivot do not divide them. The header of a row holds the labels of its group and the number of the row in the source, so the labels of the row dimensions merge across the rows of a group and name it once. A closed group, a closed run and a total are one row that counts the rows that they hold. In this layout Enter also closes a group of the last row dimension. A path of the pivot `cells[r][c]` still names the table of a part, as in the rows view.

The automatic choice: no cell dimension gives numbers; one cell dimension of numbers a line chart; one cell dimension of eight values or fewer a bar chart; two cell dimensions a bar chart with a series for each value of the second; anything else rows. A pie chart is a view that a person chooses in the menu.

A cell that no row reaches is empty. A row of the table is as tall as the lines that the view takes, `get_pivot_cell_view_lines`: one for numbers, five for a chart, ten for rows. Any view but numbers is offered the width of its column (the `:wrap` cell policy). `get_pivot_cell_key` says what the document of a cell depends on beside its keys: nothing for numbers, which read their part when they draw, and the rows and the columns for a table, which are fixed when it is made.

**The menus.** A right click on a measure chooses its aggregate, and F2 adds the menu of the pivot after it. The bar draws an item as a badge, which answers no right click, so the reader of the pivot gives a right click or a dwell that the bar and the table do not answer to the item that the mouse target of the pivot names, and then to the pivot. A right click on the pivot chooses the view of the cells, the automatic one or a kind, shows or hides the totals, and opens every closed run. A right click on a dimension in the bar adds the items of the dimension: its order, its direction, the first 5, the first 10 or every value, and a check for each of its first 20 values, which hides or shows the value. `collect_pivot_cell_views()` lists the kinds from the method table of `describe_pivot_cell_view`, so a kind that a package adds is in the menu with no registry. The Cells row of the bar starts with an outlined badge that names the view, such as `as rows (automatic)`.

**An edit in a cell.** An edit in a cell changes the source, which no computation of the pivot reads, so the reader of the view adds a write of `source_version` to any answer of the table that is not a selection, view state or a part of a drag. The pivot then computes its parts again.

### The view

`PivotTableToWidget` draws a pivot as a grid of two rows:

- **The bar** has a row for each zone: Fields, Columns, Rows, Cells and Values. Each row shows the name of the zone and a badge for each dimension or measure in it. An empty Values row shows a muted `count` badge.
- **The table** is a `WidgetTable` that scrolls its own parts. Its rows are a list, so it builds only the rows that it shows. The header of a column is a `CellVector` of the labels of its key, and so is the header of a row, so the table draws one level for each dimension and merges a run of equal labels; see the headers with levels in [widget.md](../../platform/widget/widget.md). The corner names the row dimensions. With no column dimension, the one column is headed by the names of the measures; with no row dimension, the one row is headed `all`.

`cells[r][c]` of the pivot maps to `cells[r][c]` of the table, and `cells[r]` to `rows[r]`. A part of the table that the pivot does not name, such as a run of headers, maps back as a `ProjectionReferenceStep` of the projection, and a selection of the pivot that holds one shows in the table. The mouse target of the pivot maps forward the same way into the mouse targets of the grid, the bar and the table, so the table lights the row under the pointer, and a container knows the child that the pointer leaves.

A chart in a cell takes the gestures of a chart: Ctrl and the wheel zoom it, a drag draws a band and zooms to it, and Shift and a drag pan it. The parts of the drag come back to the chart through the table by the path of the cell. A plain turn of the wheel scrolls a chart only while it is zoomed in; otherwise the table scrolls.

### The bar

The badge of the selected item is filled, and the others are muted. The bar is a `WidgetComposite` that holds one grid: a change of a zone or of the drag builds a new grid, and the composite prints it again, because a layout prints its children once and a composite keeps a child by its identity. The selection builds no grid: each badge reads it.

`<zone>[i]` of the pivot, such as `row_dimensions[2]`, maps to the badge of the item, and `<zone>` to the row of the zone. A point on a badge maps back to its item, and a point on the name of a zone or beside the badges to the zone. So the mouse target of the pivot names the item or the zone under the pointer.

- **A press** on a badge selects its item.
- **A drag** of a badge moves its item. The pivot keeps the state of the drag in its field `drag`, view state: the item, the point of the press, and the place where a drop puts the item now. A held move of 5 pixels starts the drag, and the drag tracker sends `DragMove`, `DragEnd` and `DragCancel` to the pivot by its path. A move over a badge puts the item before it, and a move over the name of a zone puts it at the end; the bar shows the place as an outlined badge. A dimension dropped in Values stays where it was and gives a new measure of its column: the sum of a column of numbers, and the count of any other column. A measure dropped outside Values goes out of the pivot.
- **The keys** move the selected item: Alt+Left and Alt+Right one place in its zone, Alt+Up and Alt+Down to the zone above or below, at the same place. Alt+Down from Cells gives a new measure. Delete puts a dimension back in Fields and takes a measure out of the pivot. The keys are the gesture table of `PivotTable`, so the gesture help lists them.

Each edit is an operation with an inverse: a move is a `MoveRangeOperation`, which keeps the cell of the item, and a new or a removed measure is a splice of `ReplaceReferencedValueOperation`. The selection follows the item to its new place.

`make_pivot_table_projection(; measure, appearance)` gives the projection with the row height of the font of the widget theme, and the pivot domain gives it to the natural renderer through the seam `make_graphics_projection`. So a pivot draws in a tab, and inside any document that the natural renderer draws.

### The measures

`compute_pivot_measure(table, rows, measure)` computes a measure over a part. A `missing` value counts for `:count` and for nothing else. `:sum` of no value is `0`; `:mean`, `:minimum` and `:maximum` of no value are `missing`.

### The assistant

The model of an assistant reads and changes a pivot through `execute_julia_code`. `PivotModule` gives the names of the pivot with a method of `get_assistant_api_description(::Val{:pivot})`, with a paragraph of the system text that shows a worked example of each request that a person makes of a pivot. A pivot in a tab is the `ReferencedDocument` that `get_edited_document(find_pane(title))` answers.

- **Make.** The source of `make_pivot_table` can be the data of a tab, as a read answers it: a referenced document of a table is a table, and a `DataFrameView` is the table of all the rows of its frame ([collection.md](../../platform/collection/collection.md)). The pivot keeps the document, not the referenced document, because the constructor of a document stores `get_document` of each value.
- **Read.** The display of a pivot, `MIME"text/plain"`, is a line that names each zone as the bar names it, with the field of the pivot that holds it, such as `Rows (row_dimensions): region, country`, then the grid of the table as text: the keys of the rows and of the columns, and the value of each measure in a text column of its own. The answer of a tool is a limited display, so it shows the rows and the columns that its display size holds and says how many it leaves out. A `print` writes Julia's own form of the struct, as it does for `WidgetTable`. `find_pivot_value(pivot, row_key, column_key; measure = 1)` reads one value, the number that the cell shows, and `find_pivot_part_rows(pivot.cross_table, row_key, column_key)` the numbers of the rows of the source in the cell. A key is a tuple of the values of the dimensions, and a key that does not occur gives `nothing`.
- **Change.** Each verb makes the operation that the UI makes, so the tool `undo` takes it back in one step. No verb moves the selection of the person.
  - `move_pivot_field!(pivot, column, zone; place)` makes the `MoveRangeOperation` of a drag. `zone` is `:fields`, `:columns`, `:rows` or `:cells`.
  - A measure is an element of `pivot.measures`, so `insert_elements!` and `delete_elements!` add and remove one.
  - `replace_referenced_value!(part, field, value)` writes a setting of the pivot, of a dimension or of a measure, as a menu writes it: `totals`, `cell_view`, `order`, `limit`, `bin`, `hidden_values` or `aggregate`. The field form of the verb writes a field of any part, also one that holds `nothing`. A request that changes several settings of one field, such as the top 5, is one write of a new `PivotDimension`, and one step of undo.

```julia
pivot_1 = make_pivot_table(get_edited_document(find_pane("Sales")); rows = ["region", "country"],
                           columns = ["year"], measures = [PivotMeasure("amount", :sum)])
find_pivot_value(pivot_1, ("EU", "DE"), 2025)                       # 80.0
find_pivot_part_rows(pivot_1.cross_table, ("EU", "DE"), (2025,))   # [5, 6, 7, 8]
move_pivot_field!(pivot_1, "country", :columns)
replace_referenced_value!(pivot_1, :totals, true)
replace_referenced_value!(pivot_1.row_dimensions[1],
                          PivotDimension("region"; order = :measure, descending = true, limit = 5))
```

## Usage

```julia
using ProjecturedPivot

sales = [(region = "EU", year = 2024, amount = 12.0),
         (region = "US", year = 2024, amount = 5.0),
         (region = "EU", year = 2025, amount = 15.0)]
pivot = make_pivot_table(sales; rows = ["region"], columns = ["year"],
                         measures = [PivotMeasure("amount", :sum)])
cross = compute_pivot_cross_table(pivot)
cross.row_keys                                  # [("EU",), ("US",)]
rows = find_pivot_part_rows(cross, 1, 2)        # the rows of EU in 2025
compute_pivot_measure(sales, rows, PivotMeasure("amount", :sum))   # 15.0
```

The example `pivot` draws the sales of `make_pivot_sales_rows()` by region and country down and by year across: `run_example("pivot")`.

The narrowest tests are `test_pivot_cross_table()`, `test_pivot_table_projection()` and `test_pivot_zone_edits()`, `test_pivot_cell_views()`, `test_pivot_chart_views()`, `test_pivot_table_display()` and `test_pivot_assistant_api()`; the test of the package is `test_pivot()`. `test_pivot_data_frame()` of the umbrella test package pivots a data frame and compares each sum with `groupby` and `combine` of DataFrames.

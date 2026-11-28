# Layout

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [graphics.md](../graphics/graphics.md), [cell.md](../../kernel/cell.md), [layout-rules.md](../../../rule/layout-rules.md)

The layout slice of `ProjecturedPlatform` places documents of any kind next to each other: in a row, a column, a grid, a flow, a stack, relative to an anchor, or by constraints. This document says how a layout measures and places its children with reactive cells, how the available size from a parent reaches a child, and how a press reaches the right child.

<img width="396" alt="Layout example" src="../../../asset/image/example/layout.png">

## How it works

| Document | What it places |
| --- | --- |
| `HorizontalLayout`, `VerticalLayout` | a row or a column, with `gap` and alignment; a row can align its children on the baseline of their first line |
| `GridLayout`, `FormLayout` | cells in `columns`, with a size policy for each column and row; a form is a two-column grid |
| `FlowLayout` | a row that wraps at the edge of its range, or at `max_width` when that is less; it is as wide as its widest line, or as the edge of an exact range, but not wider than `max_width` unless one child is |
| `StackLayout` | children on top of each other, the last on top |
| `AnchoredLayout` | a `content`, and children placed next to parts of it |
| `ScrollLayout` | a `center`, and up to four edges and four corners around it |
| `ConstraintLayout` | children placed by linear relations between their edges |

A child is any document that has a projection to a `GraphicsCanvas`. The package names no widget and no domain.

### Measure and place with cells

Each layout projection works in two phases. It first prints each child through the outer `recursion` and gets a canvas. It then makes computed cells for the `x` and `y` of each child and for the size of the whole canvas, from the sizes that the children report. No layout cache exists apart from these cells: the reactive engine computes a cell once and again only when a cell it read changes.

A container prints its children in its build, and the build reads only the structure: the children and the policies. The container places the outputs of the children in a computation of its own (`_place_child_outputs`). So a structural change, a child added or removed, builds the layout again. A child that gives a new output, such as a fault mark, or a canvas that it makes again, such as the count chips of an arrangement bar, is placed again, and no child prints again. An output that stays keeps its wrapper. A child that only changes its size changes only the position cells that read that size. This holds for the vertical, horizontal, constraint, flow, anchored and scroll layouts.

**A column and a row place their children from aligned blocks.** `PlaceBlocks{T}(read_value, combine)` combines a value of each place over blocks of places whose size is a power of two and whose first place follows a multiple of that size, with `+` or `max`. `get_total_before(blocks, i)` combines the blocks of the binary form of `i - 1`, so the top of a child reads cells to a depth of log2 of the count of children, and the totals of all children share their blocks; `get_total_before(blocks, n + 1)` is the total of all of them. `find_place_at(blocks, offset, count)` is the descent through the same blocks to the place that holds an offset. A column keeps the height of each child with the gap after it, and the width of each child; a row keeps the width with the gap, the baseline, and how low each child reaches in the row. A child that keeps its extent moves no other child, and one that changes it computes again the blocks that hold it, and the places that read those. The lines of a text use the same blocks ([text.md](../text/text.md)).

The output of a `HorizontalLayout` or a `VerticalLayout` of a vector is a canvas with no layout that holds two elements: the canvas of the children and the selection ring. The canvas of the children declares the axis of the layout (`layout_horizontal` or `layout_vertical`) and no overlap, and it has the size of the layout, so a backend paints and walks only the children that meet its clip, and a size query takes its box and reads no child. The ring stands beside it, so it still draws when the children after the selected one lie past the far edge. A child of a layout of a vector follows the main axis in order and draws inside its extent on that axis; nothing checks it, and a child that draws past its extent is cut where its extent leaves the clip. The output of a `GridLayout` of a vector has the same form with one level more: its canvas of the children declares `layout_vertical` and no overlap and holds a canvas for each row, and each row canvas stands at the top of its row, is as tall as the row, and holds the cells of the row in their columns, in the frame of the row. A row whose cells keep to their columns declares `layout_horizontal` and no overlap, so a backend searches the rows, and in a row the cells. A row with a child that spans columns which do not hand out their width declares no axis, because such a child can reach past its columns, and a backend walks its cells whole when the row meets the clip. The rows of a grid of a list declare `layout_horizontal` too. The output of a `FlowLayout` has the same form as a grid: its canvas of the children declares `layout_vertical` and no overlap and holds a canvas for each line, and each line canvas stands at the top of its line, is as tall as the line and holds the children of the line in the frame of the line, in the order of the line plan, with `layout_horizontal` and no overlap. A line keeps its canvas and the wrappers of its children while the build of the flow stays, and a reflow adds or drops the canvases at the end. A gap of a row, a column, a grid or a flow is never negative: the constructor throws an `ArgumentError` for a negative gap, and a gap set negative later gives the same error where the print reads it (`make_layout_gap_cell`), so the editor shows a fault of the view. Children that must overlap go in a `StackLayout`. `FlowLayoutIoMap` carries the line of each child (`lines`) that the print placed it in, so the reference maps place no child again. The stack, the constraint layout and the anchored layout keep one canvas with no layout. The split pane and the stack layout have the same form. The eager `GridLayout` places the cells of each row in a computation too, and it reads the slot of each child at its print.

A wrapper that forwards the output of its child forwards it as a computation. `LayoutConstraint`, `AppearanceToWidget` and `WindowManaging` do so.

A `HorizontalLayout` places its children with `vertical_align ∈ (:top, :center, :bottom, :baseline)`. At `:baseline`, each child stands so that the baseline of its first line of text, `find_first_baseline` of the [graphics package](../graphics/graphics.md), meets the lowest baseline of the row; a child with no text, such as an image, stands on its bottom edge instead, as CSS takes it. So a label beside a text of another font or of another line spacing reads on one line.

A layout that can hold a selection draws the ring around a whole-selected child with the values of a `GraphicsTheme`: the color, the width and the corner radius come from the theme of the appearance that `LayoutToGraphics(; theme)` is built with, or from the default theme with no `theme`; [graphics.md](../graphics/graphics.md#selection-and-clicks) describes it.

### The size that a parent offers

A layout sizes itself to its content by default. A parent gives a range on each axis through the printer context: an exact range, a slot (`with_exact_size`); a bounded range, an edge with no slot (`with_bounded_size`, or `with_size_range` with a minimum); a range with only a minimum (`with_size_range`), which a scroll area that grows gives its content; or a free axis (`with_free_axis`). A maximum is always an edge where the giver or an ancestor cuts, so a scroll area that grows gives no maximum on that axis. A part that builds only the rows that show reads the visible extent, `get_visible_width` and `get_visible_height`, which a scroll area gives with `with_visible_size` ([layout-rules.md](../../../rule/layout-rules.md) §3c). A part that moves a point of its content by a known distance answers a `KeepPointOperation(operation, move)`, and the scroll pane nearest to it scrolls by `move`: the zoom of a graph keeps the point under the pointer so, and Page Down in a text keeps the caret on its row of the screen. A part that a person must see answers a `RevealPartOperation(reference)`: each scroll pane on the way up whose content draws the part scrolls the least amount that shows it, and the selection does not move. Both types are in the layout slice, beside the visible extent, so a part below the widgets can make them. If a layout has an edge on its main axis and at least one child has a weight, the layout divides the edge among the weighted children. The edge can be exact or bounded, for a row, a column and the columns and rows of a grid alike, because an edge is where the giver cuts. A layout with a minimum and no edge, such as a page in a scroll pane that grows, divides the minimum, and each weighted child takes at least its share and its content (see [layout-rules.md](../../../rule/layout-rules.md) §4):

- `SizePolicy(min, preferred, max, weight)` describes a child on one axis. The named forms are `Fixed(n)`, `Content` (the default), `Relative(w)` and `Fill`, which is `Relative(1.0)`.
- `allocate_axis` is the one allocator for rows, columns, grids and the split pane. It gives each child its preferred size, then gives the rest to the weighted children in proportion to their weights, and repeats while a child reaches its minimum or maximum.
- A child without a weight gets the room the others leave, as a bounded range: the edge, less the gaps, less what the children before it drew, less the minimums of the others. It reads only children that come before it, so no cell reads its own result. So a child that reflows takes the room before the children after it; give it a weight to leave them their size. A scroll pane with no weight takes its content up to its room and scrolls the rest. A child after it that declares no minimum gets no space in that room, so give such a child a minimum.
- The layout places each child after the extent that the child before it drew, not after its slot.
- On the cross axis, a weighted child gets the layout's edge exactly, a `Fixed` child its number, and a `Content` child a bounded range: its content, up to the layout's edge and its placement maximum, and at least its placement minimum. So a label keeps its size in a column, and a long text wraps at the column's edge.

The policy is a property of the placement, not of the child: `child_width` and `child_height` on the layout, or a `LayoutConstraint` around one child. So the same card fills a column in one place and is as wide as its content in a toolbar.

A grid column that is offered a size must not read its cells to find its own width, or the cell graph has a cycle. `column_offers` lets a caller keep the offer from a sized column; the column then clips its cells with `clip_child_to_slot` instead of making them flow again. `row_offers` does the same for a sized row. A table uses both: the cells of a table clip, and the header column measures its headers in rows whose heights the cells decide. A column or a row is never narrower than the `min` nor wider than the `max` of its policy, whether a weight shares the offer or not. `GridLayoutIoMap` also gives the column and row positions as cells, so a table can draw its lines over a grid that has no code for tables. A cell wider than its column, or taller than its row, starts at the left or the top edge of its slot whatever its alignment, so a slot that clips it shows its start; the grid of a list does the same.

A weighted column or row of a grid that has only a minimum on that axis gives its cells its share as their minimum, and is as wide or as tall as the larger of its share and its cells. A weighted column or row that the grid itself was offered no extent on has no share to take: it acts as `Content` instead, and keeps its minimum, its maximum and the width or the height of its cells, as a weighted child of a stack does. So a `Fill` column fills the pane that offers the grid a width, and is as wide as its cells where the grid is offered none, such as inside a form that a walker prints with no width.

A child of a grid takes more than one column with `LayoutConstraint(child; column_span = n)` (`get_column_span`). The grid fills its rows in order; a spanning child starts a new row when its row has fewer columns left, and a span past the number of columns takes the whole row. A spanning child widens no column. When every column it spans hands out its extent, it gets their width with the gaps; otherwise it may reach from its first column to the edge that the grid was offered, so a text in it breaks there, and the grid is as wide as such a child. A grid that was offered no width gives it no edge, and it draws as wide as it measures. The settings tab and the appearance tab use it for the description of a field, under the row of its name and its control. A grid of a list takes no span.

`row_gaps` holds the gap above each row, by the index of the row; an entry past its end, or `nothing`, is `vertical_gap`. A weighted row shares what the gaps leave. The two tabs put no gap above the description of a field and a larger one above the next field, so a description reads as a part of the field above it.

The grid reads the kind of a policy, `Fixed`, a weight or `Content`, when it prints, with no dependency, because the kind decides what each cell is offered. It reads the numbers of a policy inside its extent cells. So a policy can be a computed cell: the header row of a table takes the widths of the grid of its cells as `Fixed`, and a new width does not print the header row again.

### Children in a list

The `children` of a `VerticalLayout` or a `HorizontalLayout` can be a `ListNode`, and so can the rows of a `GridLayout`, each row a vector of the cells of its columns. The layout walks the list from its head in both directions and builds only the children that a viewport shows, each after its neighbour; a `WidgetScrollPane` around it stops at the ends of the list. `children[k]` counts from the head, and a child before the head has an index of 0 or less. A grid whose `children` are `nothing` is a list with no rows: it is printed in the list form, so it draws the rows of a list that its children hold later, because a grid takes its form from the type of `children` at its first print. A `WidgetTable` whose body (`cells`) is `nothing` is a table of a list with no rows in the same way (`_is_listed_body`).

A layout of a list keeps the print of a child that stays, with the kept prints of a list of [collection.md](../collection/collection.md). A linear layout keeps the print of a child by the child document (`_LayoutListChild`). A grid keeps the print of a row by the row document: `_GridListRow` when its columns are a vector, and `_GridColumnListRow` when they are a list. A new head with the same children, such as the rows that a filter keeps or the rows of a table that moved its head, links the prints that the layout has, each with a new canvas, and only a new child prints. The path of a kept child is `children[k]`, where `k` is the count of the child from the head. This path is a computation, so it follows the child. The keep holds the prints linked under this head and under the head before it, its counts reach only as far as those links, and a child at two places is not kept. A change of the list inside one head that the counts do not reach prints the children after it again; the result is correct. The grid of a vector of columns prints a kept row again when a cell of the row holds a new document, as a cell of a data frame does when it opens for an edit. A row of a grid whose columns are a list types its path `children[k]` once at its print, and each cell types `[c]` against the row, so the list of its cells does not read the head of the rows. A new head column prints the cells of each row again. The view of a data frame gives a row that stays the same object (`_MadeRows`): it keeps a row by its number in the frame, for the frame, its version, the shown columns and the column anchor, so its table keeps the print of the row after a filter, a sort or a move of the anchor. A list has no count, so its axis takes no weight: a child along a list is `Fixed` or its content, and a column of a grid of a list is `Fixed` or a weight of an offered width, because a column that is its content would read rows that are never built. `GridLayoutListIoMap` gives the edges of the columns as cells, `get_grid_list_head` gives the list of the row canvases that the grid placed, and `find_grid_list_row` gives one row and its cells, so a container can draw graphics around the rows and route a press to a cell.

### The constraint layout

`ConstraintLayout` takes relations built with `make_layout_anchor(child, edge)` and `constrain(lhs, op, rhs; strength)`. Child `0` is the container. It solves in two passes:

1. **Measure.** Each child prints with no offer, to get its own size. The solve cell reads these sizes, and it must never read a size that comes from its own result.
2. **Arrange.** Only a child whose width or height a relation constrains prints again, with the solved size as its offer.

`solve_constraint_layout(solver, …)` is the seam for the solver. The default, `FallbackConstraintSolver`, places every child at the origin. The real solver, `TulipConstraintSolver`, is in the opt-in package `ProjecturedTulip`; see [tulip.md](../../adapter/tulip/tulip.md).

### The anchored layout

`AnchoredLayout` prints its `content` exactly as it prints alone, and then places each `AnchoredEntry` next to a target: a child document, or a reference into the content that the content's IO map maps to a graphics node. `compute_anchored_positions` tries the preferred side, then the opposite side, then the two other sides, and clamps into the region if no side fits. Children that still overlap stack downward.

### The scroll layout

`ScrollLayout` holds a `center` and up to four edges (`top`, `bottom`, `left`, `right`) and four corners (`top_left`, `top_right`, `bottom_left`, `bottom_right`), each any document or `nothing`. Printed on its own, by `ScrollLayoutToGraphicsCanvas`, it puts its parts in three columns and three rows: a column is as wide as its widest part and a row as high as its highest part (`compute_scroll_layout_extents`). The edges and the corners get a free range, and the center gets the range of the layout less the left and the right column and the top and the bottom row, so a text in the center wraps at what is left and no edge reads the range of the center. A `WidgetScrollPane` takes the same document apart instead and keeps its edges in view while the center scrolls.

The parts are fields, so a reference into a part begins with its name, `.center…` or `.left…`, and a click goes to the part at its point and comes back re-rooted into that field. The functions that find a part by its index in `SCROLL_LAYOUT_PARTS` (`get_scroll_layout_place`, `find_scroll_layout_part_at`) are the ones that the scroll pane and the content that made the parts use too, so they agree on where each part is.

### Events

Every container that draws its children at places of its own reads them with one reader, `read_placed_children`: the layouts, the two list layouts, and the widget containers ([widget.md](../widget/widget.md#a-press-goes-by-coordinate)). A container gives the reader its children as a `PlacedChildren`: how to find the child at a point (`find_first_child_at`, `find_topmost_child_at`, or a walk of its own, as a list walks from its head), the entry of a child, the steps to it, the child that a path names, and the order in which Tab walks them. The child answers first, and then the rules of the container read its answer. A container keeps only its own parts and its own rules. The rules of the reader:

- A mouse event goes to the child under the pointer. The reader translates the point into the frame of the child, limits the hit to the box of the child, and confirms it with `hit_element_at`. The box matters: a `GraphicsText` has no width of its own, so without the box a text on the left of a row would take clicks meant for its right neighbour. Stack, constraint and anchored layouts try the topmost child first, because their children can overlap. A child that is a bare graphics document, such as a circle laid out directly, has no canvas to hit: it is hit anywhere in the box of its size, `get_graphics_size`, the same box that sizes it.
- A key goes only to the child that the selection of the layout names. There is no broadcast.
- Tab goes to the selected child first; if it returns nothing, the focus moves to the next focusable sibling with the functions of the focus slice (`read_placed_tab`). A list walks the children that it built, which are the children that the screen drew.
- An Alt+click puts the caret at the character under the pointer, and an Alt+double click selects the innermost part under the pointer as a whole, a document or a value in a field. Neither acts (`read_child_event`).
- A left button down with no modifier on a focusable child that answers nothing selects that child as a whole, so a key after the click goes to it (`read_child_event`).
- A move with no button held goes first to the child that the mouse target of the layout names, when the point is not on that child, and then to the child under the pointer, which names the part under it (`read_child_event`, [graphics.md](../graphics/graphics.md#the-part-under-the-pointer)).

The reader roots the operation of a child under its steps, such as `children[i]`, and a layout adds the type checkpoints of the path, so a container above can use the reference.

### References

A layout maps a part forward by index (`descend_reference_forward`): `children[i]` maps to the node of the child's slot, `make_slot_reference`, which is `elements[slot].elements[1]`, one `content` step deeper when a viewport clips the slot, and for a row or a column of a vector one step more in front, `elements[1]`, the canvas of the children, and for a grid of a vector or a flow two more, the canvas of the row or the line of the child, `elements[row]`, with the slot counted among the drawn cells of that row or line, followed by what the child's own map answers. The backward map of a grid or a flow takes that step off and counts the slot among all the drawn cells, as a row does. The empty reference is the layout itself, and its image is its own canvas. A child that is not drawn has no image. The backward map of a point is the mirror: the child's slot at the point, in the child's frame, and on into the child.

`CellVectorToVerticalLayout` turns a plain `CellVector` into a `VerticalLayout` of the same cells. The general renderer uses it, so each element of a list of mixed domains draws in its own domain.

## How it fits

The layout slice depends on the graphics, focus, projection and collection slices. The widget, pane, natural and file-format slices, and the page domains, use it. It registers nothing; a caller composes `RecursiveProjection(LayoutToGraphics())` into its chain.

## Design decisions

- **A layout positions and draws nothing.** A layout places its children and reports where it placed them; it has no color, no line and no background. The appearance of a widget has many styles and states, and a layout that drew some of it would take that complexity in. A container that needs graphics around its children, such as a table with its rules and bands, draws them itself, relative to the places that the layout reports: the edges of the columns and rows of a grid, or the list of rows that a lazy grid placed.
- **The cells are the layout cache.** A layout adds no cache of its own on top of the reactive engine. See [plan/done/layout-documents.md](../../../../plan/done/layout-documents.md).
- **The container sets the size of a child.** A `SizePolicy` states a relation between a container and a child, so it is on the layout. See [plan/done/widget-layout.md](../../../../plan/done/widget-layout.md) and [layout-rules.md](../../../rule/layout-rules.md).
- **A layout only places; a size cuts where it is written.** A row, a column, a stack, a flow and a composite emit no viewport. A `LayoutConstraint` that states a preferred size, a weight or a maximum on an axis cuts its child there at the size that it gets, and a grid cuts a column or a row that has a set size or a share. A widget cuts its own content at its box. `clip_child_to_slot` makes the viewport of a constraint and of a grid. See [layout-rules.md](../../../rule/layout-rules.md) §3b.
- **A maximum is an edge that cuts.** A range carries no mark of its giver, so one value can not mean "the giver cuts here" and also "this much shows now". A maximum means the first, and the visible extent is a value of its own. So a viewport stops at its maximum and scrolls, and a row and a column share a maximum by one rule. See [layout-rules.md](../../../rule/layout-rules.md) §1, §3c and §6.
- **An annotation does not move what it annotates.** The anchored layout never feeds its children back into the layout of the content. See [plan/done/anchored-layout.md](../../../../plan/done/anchored-layout.md).
- **The solver is a separate package.** Tulip through MathOptInterface solves the relations as goal programming with a slack variable for each relation, weighted by its strength. No maintained Julia binding of Cassowary exists, and Tulip is pure Julia. The core layout package keeps no solver dependency. See [plan/done/constraint-layout.md](../../../../plan/done/constraint-layout.md).

## Usage

```julia
row  = HorizontalLayout([a, b, c]; gap = 8, child_width = Fill)
form = FormLayout([(name_label, name_field), (age_label, age_field)])
grid = GridLayout([a, b, c, d], 2)
tied = ConstraintLayout([a, b], [
    constrain(make_layout_anchor(2, :left), :(==), make_layout_anchor(1, :right) + 8),
])
projection = RecursiveProjection(LayoutToGraphics())
```

- Examples: `layout_example` and `constraint_layout_example` in `example/platform/`; `example/adapter/tulip/LayoutProjectionExample.jl` uses the Tulip solver. The six `layout_…` examples in `example/platform/LayoutCaseDocumentExample.jl` show the worked cases of [layout-rules.md](../../../rule/layout-rules.md) §5, each in a window with a splitter.
- Tests: `test_layout_rules()`, `test_graphics_layout()`, `test_layout_allocator()`, `test_layout_closeout()`, `test_anchored_layout()` and `test_layout_list()` in `test/platform/`.

## Limits

- A `ConstraintLayout` with the default solver ignores its relations. Pass `ConstraintLayoutToGraphicsCanvas(solver = TulipConstraintSolver())` to solve them.
- The anchored layout maps no reference back: its `map_reference_backward` returns `nothing`.
- A `StackLayout` declares no axis, because its children overlap at one place, so a backend walks each child that it draws. With `active` not 0 it draws only that page.
- A layout of a list maps no reference back, and a grid of a list has no lazy columns: a grid whose columns are a list keeps no row, so a filter or a move of the head prints its rows again.
- The widget and table projections still place their parts with their own arithmetic instead of these layouts. [plan/tentative/layout-extensions.md](../../../../plan/tentative/layout-extensions.md) lists this.

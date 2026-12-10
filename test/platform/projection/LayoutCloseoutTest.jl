# Layout closeout (Qt-gap Parts A+B): GridLayout per-column align and policy +
# FormLayout sugar, and StackLayout's `active` page container.

using ProjecturedKernel.ProjectionModule: with_exact_size
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsRect, GraphicsText,
    GraphicsViewport
using ProjecturedPlatform.LayoutModule: Content, Fill, Fixed, FlowLayout, FormLayout,
    GridLayout, GridLayoutIoMap, HorizontalLayout, LayoutToGraphics, SizePolicy,
    StackLayout, VerticalLayout
using ProjecturedPlatform.StyleModule: Appearance, AppearanceScale, FixedMeasure,
    make_scaled_theme
using ProjecturedPlatform.WidgetModule: WidgetBadge, WidgetLabel, WidgetText, WidgetTheme,
    WidgetToGraphics

const _LC_Cell = CellModule.Cell

# The output of a grid of a vector holds the canvas of the rows and the ring. A row is a
# canvas at the top of the row that holds the cells of the row in the frame of the row.
get_grid_row(output, row) = output.elements[1].elements[row]
get_grid_cell(output, row, slot) = get_grid_row(output, row).elements[slot]
get_place(node) = (Int(unwrap_cell(node.x)), Int(unwrap_cell(node.y)))

function test_layout_closeout()
@testset "Layout closeout (grid/form/stack)" begin

proj = make_layout_projection_example()

@testset "FormLayout builds a 2-column grid with hug/fill columns" begin
    f = FormLayout([(WidgetLabel("Name:"),  WidgetText("alice")),
                    (WidgetLabel("Email:"), WidgetText("a@b.com"))])
    @test f isa GridLayout
    @test f.columns == 2
    @test f.column_align == [:right, :left]
    @test f.column_policies == Any[Content, Fill]
    @test length(f.children) == 4
end

@testset "GridLayout per-column fields default to empty, and every column is Content" begin
    g = GridLayout(Any[WidgetLabel("a"), WidgetLabel("b")], 2)
    @test isempty(g.column_align)
    @test isempty(g.column_policies)
    @test isempty(g.row_policies)
    # `Content` is what a grid has always meant, so a grid that says nothing
    # draws what it drew before.
    @test g.column_policy === Content
    @test g.row_policy === Content
    # Renders as before (two cells side by side, no stretch).
    io = print_document(proj, g)
    @test io.output isa GraphicsCanvas
end

@testset "a stretched column fills a seeded available width" begin
    # Two cells in a 2-col grid; column 2 stretches. Both grids take the seeded
    # width, and only the column that fills takes what the first leaves: with no
    # policy both columns are their content.
    cells = Any[WidgetLabel("Name:"), WidgetText("x")]
    plain  = GridLayout(copy(cells), 2)
    filled = GridLayout(copy(cells), 2; column_policies=Any[Content, Fill], horizontal_gap=8)
    ctx = with_exact_size(PrinterContext(EmptyReference());
                          width=_LC_Cell(600), height=_LC_Cell(400))
    columns(grid) = [Int(w[]) for w in
                     _at_find_iomap(print_document(proj, nothing, grid, ctx), GridLayoutIoMap).col_w[1:2]]
    @test Int(print_document(proj, nothing, plain, ctx).output.w[]) == 600
    @test sum(columns(plain)) < 200
    @test sum(columns(filled)) + 8 >= 600 - 1   # the full seeded width, less the gap
end

@testset "a row takes a policy too, and Content is what a grid always meant" begin
    # Two rows of one column. The second fills, so it takes what the first
    # leaves of a seeded height; with no policy both are their content.
    cells() = Any[WidgetLabel("top"), WidgetLabel("rest")]
    ctx = with_exact_size(PrinterContext(EmptyReference());
                          width=_LC_Cell(600), height=_LC_Cell(400))
    plain  = GridLayout(cells(), 1)
    filled = GridLayout(cells(), 1; row_policies=Any[Content, Fill])
    rows(grid) = [Int(h[]) for h in
                  _at_find_iomap(print_document(proj, nothing, grid, ctx), GridLayoutIoMap).row_h[1:2]]
    # Rows that say nothing are their content, whatever the grid is offered. That
    # is the rule a table's rows depend on: a cell must not fill an offered
    # height. The grid itself takes its slot.
    @test sum(rows(plain)) < 100
    @test sum(rows(filled)) >= 400 - 1
    @test Int(print_document(proj, nothing, plain, ctx).output.h[]) == 400
end

@testset "a Fixed column clips what it holds, and a withheld offer draws one line" begin
    long = "a value that is far too wide for forty pixels of column"
    cells() = Any[WidgetLabel(long), WidgetLabel("b")]
    # A seeded width and no height, so the grid is as tall as its lines.
    ctx = with_exact_size(PrinterContext(EmptyReference()); width=_LC_Cell(600))
    # The column hands its forty pixels to the cell, which breaks its lines
    # there; the grid draws the cell inside a viewport of the slot, which is
    # §3b: what was handed out is clipped to.
    offered = print_document(proj, nothing,
                             GridLayout(cells(), 2; column_policies=Any[Fixed(40), Content]), ctx)
    first_element = get_grid_cell(offered.output, 1, 1)
    @test first_element isa GraphicsViewport
    @test Int(first_element.w) == 40
    @test get_place(first_element) == (0, 0)
    @test get_place(get_grid_row(offered.output, 1)) == (0, 0)
    # The offer withheld: the cell draws the one line it measures, wider than
    # the column, and the viewport still cuts it at forty. The grid is shorter,
    # because nothing broke into lines.
    withheld_grid = GridLayout(cells(), 2; column_policies=Any[Fixed(40), Content],
                               column_offers=Bool[false])
    withheld = print_document(proj, nothing, withheld_grid, ctx)
    element = get_grid_cell(withheld.output, 1, 1)
    @test element isa GraphicsViewport
    @test Int(element.w) == 40
    @test get_place(element) == (0, 0)
    child = element.content.elements[1]   # the viewport holds the cell's own canvas
    @test Int(child.w[]) > 40
    @test Int(withheld.output.h[]) < Int(offered.output.h[])
    # A column that is its content is drawn where it lands, in no viewport.
    second = get_grid_cell(withheld.output, 1, 2)
    @test !(second isa GraphicsViewport)
    @test get_place(second) == (40 + Int(unwrap_cell(withheld_grid.horizontal_gap)), 0)
end

@testset "a cell wider than its column starts at its left edge, whatever its alignment" begin
    long = "a value that is far too wide for forty pixels of column"
    ctx = with_exact_size(PrinterContext(EmptyReference());
                          width=_LC_Cell(600), height=_LC_Cell(400))
    for align in (:right, :center)
        grid = GridLayout(Any[WidgetLabel(long), WidgetLabel("b")], 2;
                          column_policies=Any[Fixed(40), Content], column_offers=Bool[false],
                          column_align=Symbol[align, :left])
        element = get_grid_cell(print_document(proj, nothing, grid, ctx).output, 1, 1)
        @test element isa GraphicsViewport
        @test Int(element.w) == 40
        # The column clips the end of the cell, so its start shows: the content
        # of the slot is at its left edge.
        @test Int(element.content.x[]) == 0
    end
    # A cell that fits keeps its alignment.
    grid = GridLayout(Any[WidgetLabel("ab"), WidgetLabel("b")], 2;
                      column_policies=Any[Fixed(40), Content], column_offers=Bool[false],
                      column_align=Symbol[:right, :left])
    first_element = get_grid_cell(print_document(proj, nothing, grid, ctx).output, 1, 1)
    @test first_element isa GraphicsViewport
    @test Int(first_element.content.x[]) == 40 - Int(first_element.content.elements[1].w[])
end

@testset "a flow breaks at the width it is offered, and its children are their content" begin
    words() = Any[WidgetBadge(w) for w in ("alpha", "beta", "gamma", "delta", "epsilon")]
    # A seeded width and no height, so the flow is as tall as its lines.
    wide = with_exact_size(PrinterContext(EmptyReference()); width=_LC_Cell(600))
    narrow = with_exact_size(PrinterContext(EmptyReference()); width=_LC_Cell(150))
    flow() = FlowLayout(words(); max_width=400, horizontal_gap=4, vertical_gap=4)
    at_wide = print_document(proj, nothing, flow(), wide)
    at_narrow = print_document(proj, nothing, flow(), narrow)
    # Offered more than its own width, the flow keeps its own; offered less, it
    # takes the offer, and more lines.
    @test Int(at_wide.output.w[]) == 400
    @test Int(at_narrow.output.w[]) == 150
    @test Int(at_narrow.output.h[]) > Int(at_wide.output.h[])
    # A child is as wide as its word, not as wide as the offer. The output holds
    # the canvas of the lines, a canvas for each line, and after it the selection
    # ring, which draws nothing here.
    parts = collect(at_narrow.output.elements)
    @test length(parts) == 2
    @test parts[2] isa GraphicsRect && Int(parts[2].w) == 0
    wrappers = [wrapper for line in collect(parts[1].elements) for wrapper in collect(line.elements)]
    @test length(wrappers) == 5
    for wrapper in wrappers
        child = only(collect(wrapper.elements))
        @test Int(child.w) < 150
    end
end

@testset "a Fixed column is exactly what it was told" begin
    cells = Any[WidgetLabel("a-very-long-label"), WidgetLabel("b")]
    g = GridLayout(cells, 2; column_policies=Any[Fixed(40), Content])
    io = print_document(proj, nothing, g,
                        with_exact_size(PrinterContext(EmptyReference());
                                        width=_LC_Cell(600), height=_LC_Cell(400)))
    # 40 for the first column plus whatever "b" measures — far under the 600
    # that the grid takes, because neither column asked for a share of it.
    columns = [Int(w[]) for w in _at_find_iomap(io, GridLayoutIoMap).col_w[1:2]]
    @test columns[1] == 40
    @test sum(columns) < 120
    @test Int(io.output.w[]) == 600
end

@testset "a column is at least its minimum, and a sized row can keep its height from its cells" begin
    ctx = with_exact_size(PrinterContext(EmptyReference());
                          width=_LC_Cell(600), height=_LC_Cell(400))
    # A recursive projection, so a print answers the IO map of the grid.
    proj = RecursiveProjection(TypeDispatchingProjection(vcat(
        LayoutToGraphics().dispatch,
        WidgetToGraphics(; measure = FixedMeasure(8, 12, 4, 0)).dispatch)))
    cells() = Any[WidgetLabel("a"), WidgetLabel("b")]
    # A column that is its content and has a minimum is at least that wide,
    # in a grid with no weight as in one with a weight.
    plain = print_document(proj, nothing, GridLayout(cells(), 2), ctx)
    floored = print_document(proj, nothing,
                             GridLayout(cells(), 2; column_policies=Any[SizePolicy(100, nothing, nothing, 0.0),
                                                                        Content]), ctx)
    @test Int(plain.col_w[1][]) < 100
    @test Int(floored.col_w[1][]) == 100
    # A row told its height hands it to its cells, unless `row_offers` keeps
    # it: then the cell draws the height it measures, and the row clips it.
    one() = Any[WidgetLabel("a")]
    offered = print_document(proj, nothing, GridLayout(one(), 1; row_policies=Any[Fixed(200)]), ctx)
    withheld = print_document(proj, nothing,
                              GridLayout(one(), 1; row_policies=Any[Fixed(200)], row_offers=Bool[false]), ctx)
    viewport(io) = only(e for e in get_grid_row(io.output, 1).elements if e isa GraphicsViewport)
    cell(io) = viewport(io).content.elements[1]
    @test Int(withheld.row_h[1][]) == 200
    @test Int(viewport(withheld).h) == 200
    @test get_place(viewport(withheld)) == (0, 0)
    @test Int(cell(offered).h[]) == 200
    @test Int(cell(withheld).h[]) < 200
end

# A gap is never negative: a row, a column, a grid and a flow put their children one after the
# other and declare no overlap.
@testset "a gap is never negative" begin
    cells() = Any[WidgetLabel("a"), WidgetLabel("b")]
    list() = ListNode(WidgetLabel("a"))
    function names_field(make, field)
        error = try make(); nothing catch caught; caught end
        error isa ArgumentError && occursin(string(field), error.msg) && occursin("-3", error.msg)
    end
    @test names_field(() -> HorizontalLayout(cells(); gap = -3), :gap)
    @test names_field(() -> HorizontalLayout(list(); gap = -3), :gap)
    @test names_field(() -> VerticalLayout(cells(); gap = -3), :gap)
    @test names_field(() -> VerticalLayout(list(); gap = -3), :gap)
    @test names_field(() -> GridLayout(cells(), 2; horizontal_gap = -3), :horizontal_gap)
    @test names_field(() -> GridLayout(cells(), 2; vertical_gap = -3), :vertical_gap)
    @test names_field(() -> GridLayout(list(), 2; horizontal_gap = -3), :horizontal_gap)
    @test names_field(() -> GridLayout(cells(), 2; row_gaps = Any[nothing, -3]), :row_gaps)
    @test names_field(() -> FormLayout([(WidgetLabel("a"), WidgetLabel("b"))]; vertical_gap = -3), :vertical_gap)
    @test names_field(() -> FlowLayout(cells(); horizontal_gap = -3), :horizontal_gap)
    @test names_field(() -> FlowLayout(cells(); vertical_gap = -3), :vertical_gap)
    # A gap of 0 prints, and so does an entry of `row_gaps` that is `nothing`.
    ctx = with_exact_size(PrinterContext(EmptyReference());
                          width=_LC_Cell(600), height=_LC_Cell(400))
    for document in (HorizontalLayout(cells(); gap = 0), VerticalLayout(cells(); gap = 0),
                     GridLayout(cells(), 2; row_gaps = Any[nothing, 0]), FlowLayout(cells()))
        @test Int(print_document(proj, nothing, document, ctx).output.w[]) >= 0
    end
    # A gap set negative after the print gives the error where the print reads it.
    row = HorizontalLayout(cells(); gap = 4)
    io = print_document(proj, nothing, row, ctx)
    @test Int(io.output.w[]) > 0
    row.gap = -10
    @test_throws ArgumentError io.output.w[]
    row.gap = 4
    @test Int(io.output.w[]) > 0
    flow = FlowLayout(cells(); horizontal_gap = 4)
    flow_io = print_document(proj, nothing, flow, ctx)
    @test Int(flow_io.output.w[]) > 0
    flow.horizontal_gap = -10
    @test_throws ArgumentError flow_io.output.w[]
end

@testset "StackLayout active shows exactly one page" begin
    # The full widget pipeline registers StackLayout (the layout-only example omits it).
    wproj = make_widget_projection_example()
    pages() = Any[WidgetLabel("P1"),
                  WidgetLabel("P2"),
                  WidgetLabel("P3")]
    all_io = print_document(wproj, StackLayout(pages()))                 # active=0 ⇒ z-stack
    one_io = print_document(wproj, StackLayout(pages(); active=2))       # only page 2
    @test length(collect(all_io.output.elements)) == 3
    @test length(collect(one_io.output.elements)) == 1
    # Out-of-range is empty (no crash).
    oor = print_document(wproj, StackLayout(pages(); active=9))
    @test length(collect(oor.output.elements)) == 0
end

# ── Reactive reflow (PAR-STABLE-IOMAP-IDENTITY): a page add/remove reflows the stack
# through the SAME held iomap — no re-print. A `build` cell reading `doc.children`
# rebuilds the child iomaps, and the extent / elements / entries re-derive from it. ──
@testset "StackLayout child add/remove reflows through the held iomap" begin
    wproj = make_widget_projection_example()
    stack = StackLayout(Any[WidgetLabel("P1"),
                            WidgetLabel("P2")])   # active=0 ⇒ all visible
    io = print_document(wproj, stack)
    @test length(collect(io.output.elements)) == 2
    push!(stack.children, WidgetLabel("P3"))
    @test length(collect(io.output.elements)) == 3    # add reflows reactively, no re-print
    pop!(stack.children)
    @test length(collect(io.output.elements)) == 2    # remove reflows back
end

# ── A container places the outputs of its children apart from their print: an
# output that a child computes again as the same object prints no child again,
# and a new output of a child is placed. ──
@testset "a container places a new output of a child, and prints no child again" begin
    measure = FixedMeasure(8, 12, 4, 0)
    layouts = LayoutToGraphics().dispatch
    plain = TypeDispatchingProjection(vcat(layouts, WidgetToGraphics(; measure).dispatch))
    large = TypeDispatchingProjection(vcat(layouts, WidgetToGraphics(; measure,
        theme = make_scaled_theme(WidgetTheme(), Appearance(scale = AppearanceScale(font_scale = 2.0)))).dispatch))
    choice = _LC_Cell(:plain)
    # Every place reads the choice, and only the second child changes with it.
    function choose(reference)
        kind = choice[]
        steps = get_reference_steps(strip_reference_types(reference))
        (kind === :large && !isempty(steps) && steps[end] == ElementReferenceStep(2)) ? large : plain
    end
    projection = RecursiveProjection(ReferenceDispatchingProjection(choose))
    function drawn(node, found = Dict{String,Any}())
        if node isa GraphicsCanvas
            for element in node.elements
                drawn(element isa _LC_Cell ? element[] : element, found)
            end
        elseif node isa GraphicsViewport
            drawn(node.content, found)
        elseif node isa GraphicsText
            found[node.text] = node
        end
        found
    end
    for layout in (VerticalLayout(Any[WidgetLabel("one"), WidgetLabel("two")]),
                   HorizontalLayout(Any[WidgetLabel("one"), WidgetLabel("two")]),
                   GridLayout(Any[WidgetLabel("one"), WidgetLabel("two")], 2))
        choice[] = :plain
        io = print_document(projection, nothing, layout, PrinterContext())
        first_child() = io.child_iomaps[1][3]
        child = first_child()
        before = drawn(io.output)
        choice[] = :large
        after = drawn(io.output)
        @test first_child() === child
        @test after["one"] === before["one"]
        @test after["two"] !== before["two"] && after["two"].font.size > before["two"].font.size
    end
end

end # @testset
end # function

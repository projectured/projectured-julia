# WidgetTree light feedback + click-to-collapse/expand.
#
# The tree renders a faint band behind the row that its own mouse target names: a
# move writes the path of the part under the pointer, and the band follows
# whatever row that path resolves to. It also toggles a parent's children when
# its chevron is clicked. Here we drive the WidgetTree projection directly with a
# deterministic text measure so row geometry is exact.

using ProjecturedKernel.CellModule: Cell, Computation, is_cell_valid
using ProjecturedKernel.SelectionModule: replace_selection!, get_selection
using ProjecturedKernel.ReferenceModule: evaluate_reference

using ProjecturedKernel.EventModule: MouseButtons, MouseMove, MouseScroll
using ProjecturedKernel.GestureModule: MouseClick, MouseDwell
using ProjecturedKernel.OperationModule: CompoundOperation, ReplaceViewStateOperation,
    get_mouse_target, get_wrapped_operation
using ProjecturedPlatform: WidgetModule
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsRect, GraphicsText,
    find_reference_box, layout_vertical
using ProjecturedPlatform.LayoutModule: VerticalLayout
using ProjecturedPlatform.StyleModule: FixedMeasure, Point2D, compute_theme_defaults
using ProjecturedPlatform.TooltipModule: OpenTooltipOperation
using ProjecturedPlatform.WidgetModule: WidgetShell, WidgetTabbedPane, WidgetTheme,
    WidgetToGraphics, WidgetTree, WidgetTreeNode

function test_widget_tree()
@testset "WidgetTree hover + collapse" begin

# Deterministic measure ⇒ a line of 16, indent 12, chevron column 16. The height of
# a row is that line and the padding of a row of the theme, which `_ROW` holds, and
# `_IN_ROW` is a point inside a row that lands on its text.
_det = FixedMeasure(8, 12, 4, 0)
_ROW = 16 + Int(compute_theme_defaults(WidgetTheme).tree_row_padding.top[]) +
            Int(compute_theme_defaults(WidgetTheme).tree_row_padding.bottom[])
_IN_ROW = _ROW ÷ 2
# The rows that the view of `_print_tree_pane` shows, the last one in part.
_VIEW_HEIGHT = 200
_VIEW_ROWS = cld(_VIEW_HEIGHT, _ROW)
_w2g = WidgetToGraphics(; measure = _det)
_treeproj = nothing
for (T, pr) in _w2g.dispatch
    T === WidgetTree && (_treeproj = pr)
end
@test _treeproj !== nothing

_mods = ModifierKeys()
_readop_marked(io, g) = begin
    ch = read_intent(_treeproj, nothing, Intent(g, nothing), io)
    ch isa Intent ? ch.operation : ch
end
# The answer, looking through the mark a hover carries as view state.
_readop(io, g) = (op = _readop_marked(io, g);
                  op isa ReplaceViewStateOperation ? get_wrapped_operation(op) : op)
_node(path) = WidgetModule._wtree_path_ref(path)
_fresh() = begin
    w = WidgetTree(Any[("src", Any["a.jl", "b.jl"]), "README"]; expanded = Set([[1]]))
    (w, print_document(_treeproj, w))
end
# Whether the node at `path` has children. A row holds no node, so this reads it.
_has_children(w, path) = WidgetModule._wtree_has_children(WidgetModule._wtree_node_at(w, path))
# The canvas of the rows, and the bands of row `k`: each row draws its own.
_rows_canvas(io) = only(el for el in io.output.elements
                        if el isa GraphicsCanvas && el.layout == layout_vertical)
_bands(io, k) = [r for r in _rows_canvas(io).elements[k].elements
                 if r isa GraphicsRect && r.color.alpha[] > 0]
# GraphicsRect overlays in the canvas (the hover + selection bands). Canvas
# elements may be raw graphics or Cell-wrapped, so unwrap defensively.
function _rects(io)
    out = GraphicsRect[]
    for el in io.output.elements
        el = el isa Cell ? el[] : el
        el isa GraphicsRect && push!(out, el)
    end
    out
end

@testset "the path of the child of a tuple node is a selection the tree takes" begin
    w, _ = _fresh()
    replace_selection!(w, _node([1, 2]))
    @test evaluate_reference(w, get_selection(w)) == "b.jl"
end

@testset "a node is closed until its path is in expanded" begin
    w = WidgetTree(Any[("src", Any["a.jl", "b.jl"]), "README"])
    geom = print_document(_treeproj, w).geometry
    @test [r.path for r in geom.rows] == [[1], [2]]    # src and README, src closed
    @test _has_children(w, [1]) && !([1] in w.expanded)
end

@testset "flatten records rows, chevron box, and open flag" begin
    w, io = _fresh()
    geom = io.geometry
    @test length(geom.rows) == 4                       # src, a.jl, b.jl, README
    @test [r.path for r in geom.rows] == [[1], [1, 1], [1, 2], [2]]
    @test _has_children(w, [1]) && [1] in w.expanded
    @test !_has_children(w, [2])                       # README is a leaf
    # The content of a row stands the side padding of the rows inside the row.
    theme = compute_theme_defaults(WidgetTheme)
    left = Int(theme.tree_row_padding.left[])
    @test geom.rows[1].chevron_x0 == left && geom.rows[1].chevron_x1 == left + theme.tree_chevron_column
    @test geom.rows[2].chevron_x0 == left + theme.indent   # indented one level
end

@testset "a move onto a row makes its node the part under the pointer, and on its label the character there; moving off it clears it" begin
    w, io = _fresh()
    driver = MttDriver(_treeproj, w)
    r1 = io.geometry.rows[1]
    r2 = io.geometry.rows[2]
    # A point after the first character of the label of row `k`.
    on_label(k, text) = Int(only(e for e in _rows_canvas(io).elements[k].elements
                                 if e isa GraphicsText && e.text == text).x) + 8 + 1

    # Off the label, on the chevron, the part under the pointer is the node.
    _mtt_move!(driver, r1.chevron_x0 + 2, r1.y0 + _IN_ROW, 1.0)
    @test get_mouse_target(w) == _node([1])

    # On the label of another row it is the character under the pointer, and the
    # row of its node lights, from the start of the path.
    _mtt_move!(driver, on_label(2, "a.jl"), r2.y0 + _IN_ROW, 1.1)
    @test get_mouse_target(w) == concat_references(_node([1, 1]), ConcreteReference(RangeReferenceStep(1, 1), EmptyReference()))
    @test any(Int(r.h[]) == r2.height for r in _bands(io, 2))
    @test all(Int(r.h[]) == 0 for r in _bands(io, 1))

    # The reader of the tree answers a move on a label, and no other move: the
    # move names the node there.
    @test _readop(io, MouseMove(r1.chevron_x0 + 2, r1.y0 + _IN_ROW, MouseButtons(), _mods; time = 0.0)) === nothing
    @test _readop(io, MouseMove(on_label(1, "src"), r1.y0 + _IN_ROW, MouseButtons(), _mods; time = 0.0)) isa
          ReplaceMouseTargetOperation

    # The leave of the window clears it.
    _mtt_leave!(driver, 1.2)
    @test get_mouse_target(w) === nothing
end

@testset "clicking a chevron collapses/expands; clicking a label selects" begin
    w, io = _fresh()
    r1 = io.geometry.rows[1]
    # Chevron click on the open parent → close it (children hidden).
    op = _readop(io, MouseClick(:left, (r1.chevron_x0 + r1.chevron_x1) ÷ 2, r1.y0 + 2, _mods; time = 0.0))
    @test op isa ReplaceReferencedValueOperation
    # A folded row is view state, so a history does not record the click.
    @test _readop_marked(io, MouseClick(:left, (r1.chevron_x0 + r1.chevron_x1) ÷ 2, r1.y0 + 2, _mods; time = 0.0)) isa
          ReplaceViewStateOperation
    getfield(w, :expanded)[] = op.value
    @test !([1] in w.expanded)
    g = io.geometry
    @test length(g.rows) == 2
    # Chevron click again → open.
    op = _readop(io, MouseClick(:left, (r1.chevron_x0 + r1.chevron_x1) ÷ 2, r1.y0 + 2, _mods; time = 0.0))
    getfield(w, :expanded)[] = op.value
    @test [1] in w.expanded
    @test length(io.geometry.rows) == 4

    # A click on the label (past the chevron column) selects instead of toggling.
    w2, io2 = _fresh()
    r = io2.geometry.rows[1]
    op = _readop(io2, MouseClick(:left, r.chevron_x1 + 20, r.y0 + _IN_ROW, _mods; time = 0.0))
    @test op isa ReplaceSelectionOperation
end

@testset "a plain click on the label of a node chooses the node, and an Alt+click puts the caret in the label" begin
    w = WidgetTree(Any[WidgetTreeNode(:file, "notes", Any[]), "README"])
    io = print_document(_treeproj, w)
    alt = ModifierKeys(alt = true)
    path_of(op) = strip_reference_types(op.path)
    label(k, text) = only(e for e in _rows_canvas(io).elements[k].elements if e isa GraphicsText && e.text == text)
    caret(node, k) = concat_references(node, ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))
    label_part = concat_references(_node([1]), ConcreteReference(FieldReferenceStep("label"), EmptyReference()))
    rows = io.geometry.rows
    # A point after the second character of each label, in the middle of its row.
    x1 = Int(label(1, "notes").x) + 2 * 8 + 1
    y1 = rows[1].y0 + rows[1].height ÷ 2
    x2 = Int(label(2, "README").x) + 3 * 8 + 1
    y2 = rows[2].y0 + rows[2].height ÷ 2
    @test path_of(_readop(io, MouseClick(:left, x1, y1, _mods; time = 0.0))) == _node([1])
    # The label of a `WidgetTreeNode` is its field `label`; a node that is a plain
    # value is the text itself.
    @test path_of(_readop(io, MouseClick(:left, x1, y1, alt; time = 0.0))) == caret(label_part, 2)
    @test path_of(_readop(io, MouseClick(:left, x2, y2, alt; time = 0.0))) == caret(_node([2]), 3)
    # The caret maps to its place on the label, and the row draws it there.
    box = find_reference_box(io.output, map_reference_forward(_treeproj, io, caret(label_part, 2)))
    @test box.x == Int(label(1, "notes").x) + 2 * 8 && box.width == 0
    replace_selection!(w, caret(label_part, 2))
    marks = [r for e in _rows_canvas(io).elements[1].elements if e isa GraphicsCanvas
             for r in e.elements if r isa GraphicsRect && Int(r.w[]) == 2 && Int(r.h[]) > 0]
    @test length(marks) == 1 && Int(only(marks).x[]) == box.x
    # A key moves the caret in the label, and Down goes on to the next node.
    @test path_of(_readop(io, KeyDown(:right, _mods; time = 0.0))) == caret(label_part, 3)
    @test path_of(_readop(io, KeyDown(:down, _mods; time = 0.0))) == _node([2])
end

@testset "a rest of the pointer on a row shows the tooltip of its node" begin
    w = WidgetTree(Any[WidgetTreeNode(:file, "notes", Any[]; tooltip = "unsaved edits"), "README"])
    io = print_document(_treeproj, w)
    op = _readop(io, MouseDwell(30, _IN_ROW, _mods; time = 0.0))
    @test op isa OpenTooltipOperation
    @test op.layers[1][1] == "notes" && op.layers[1][2].text == "unsaved edits"
    # A row whose node has no tooltip says nothing.
    @test _readop(io, MouseDwell(30, _ROW + _IN_ROW, _mods; time = 0.0)) === nothing
end

@testset "each row draws its light band, its selection band and the mark of the current page" begin
    w, io = _fresh()
    bands = _bands(io, 1)
    @test length(bands) == 3                            # light + selection bands + current mark
    @test all(Int(r.h[]) == 0 for r in bands)           # none active yet
    # Row 1 the part under the pointer → one of its bands gains the row's height.
    getfield(w, :mouse_target)[] = _node([1])
    @test any(Int(r.h[]) == _ROW for r in _bands(io, 1))
    @test all(Int(r.h[]) == 0 for r in _bands(io, 2))   # the next row stays dark
    # The row that the tree names as current gets the mark: a narrow bar as high as
    # the row, and no other row does.
    w.current = io.geometry.rows[2].path
    marks = [r for r in _bands(io, 2) if Int(r.w[]) < 10 && Int(r.h[]) == _ROW]
    @test length(marks) == 1
    @test all(Int(r.h[]) == 0 for r in _bands(io, 3))
end

@testset "a toggle keeps the canvas of each row that stays, and changes only its chevron" begin
    w = WidgetTree(Any[("src", Any["a.jl", "b.jl"]), ("doc", Any["c.md"]), "README"];
                   expanded = Set{Vector{Int}}())
    io = print_document(_treeproj, w)
    right = string(WidgetModule.find_icon_character(:chevron_right))
    down = string(WidgetModule.find_icon_character(:chevron_down))
    chevron(row) = only(e for e in row.elements if e isa GraphicsText && e.text in (right, down))
    before = collect(_rows_canvas(io).elements)
    @test length(before) == 3
    @test chevron(before[1]).text == right
    doc_chevron = chevron(before[2])

    getfield(w, :expanded)[] = Set([[1]])
    # The content of a folder row that did not toggle is not computed again: only
    # the glyph of its chevron reads the set of open folders.
    @test is_cell_valid(getfield(getfield(before[2], :elements)[], :elements))
    @test !is_cell_valid(getfield(doc_chevron, :text))
    # The rows of the folder are new, the rows that stay keep their canvas, and
    # the rows under the folder move down by its two rows.
    after = collect(_rows_canvas(io).elements)
    @test length(after) == 5
    @test after[1] === before[1] && after[4] === before[2] && after[5] === before[3]
    @test Int(after[4].y) == 3 * _ROW
    @test chevron(after[1]).text == down
    @test doc_chevron.text == right
end

@testset "a node that answers whether it has children reads no children while it is closed" begin
    reads = Ref(0)
    counted(names...) = CellVector(@computation((reads[] += 1; Any[names...])); element = name -> name)
    full = WidgetTreeNode("", "full", counted("a", "b"); has_children = () -> true)
    empty = WidgetTreeNode("", "empty", counted("c"); has_children = () -> false)
    w = WidgetTree(Any[full, empty]; expanded = Set{Vector{Int}}())
    io = print_document(_treeproj, w)
    marks = (string(WidgetModule.find_icon_character(:chevron_right)),
             string(WidgetModule.find_icon_character(:chevron_down)))
    chevrons(row) = [e for e in row.elements if e isa GraphicsText && e.text in marks]
    rows = collect(_rows_canvas(io).elements)
    @test length(chevrons(rows[1])) == 1 && isempty(chevrons(rows[2]))
    @test reads[] == 0
    # An open node reads its children, to draw the rows under it.
    getfield(w, :expanded)[] = Set([[1]])
    @test length(_rows_canvas(io).elements) == 4
    @test reads[] == 1
end

@testset "the whole tree canvas is a hit target (nested routability)" begin
    w, io = _fresh()
    _ = io.geometry
    # A transparent full-canvas rect makes the tree hittable over empty row space
    # when nested in a container that gates on hit_element_at.
    hit = [r for r in _rects(io) if r.color.alpha[] == 0]
    @test length(hit) == 1
    @test Int(hit[1].w[]) == io.width && Int(hit[1].h[]) == io.geometry.total_h
end

# A tree nested in a layout / tabbed pane / shell must still light under the
# pointer and take a click: a point maps backward through the containers to the
# node, and the hover goes to the tree by route.
@testset "the light and a click reach a tree nested in containers" begin
    _full = make_widget_projection_example(measure = _det)
    _tree() = WidgetTree(Any[
        WidgetTreeNode(:folder, "src", Any[WidgetTreeNode(:file, "a.jl")]),
        WidgetTreeNode(:file, "README")])
    # Count grid points where a move lights the tree and a click selects in it.
    function reach(tree, doc; xs, ys)
        io = print_document(_full, doc)
        driver = MttDriver(_full, doc)
        lit = clicks = 0
        time = 0.0
        for x in xs, y in ys
            _mtt_move!(driver, x, y, time += 0.01)
            get_mouse_target(tree) !== nothing && (lit += 1)
            cp = read_intent(_full, nothing, Intent(MouseClick(:left, x, y, _mods; time = 0.0), nothing), io)
            op = cp isa Intent ? cp.operation : cp
            op isa ReplaceSelectionOperation && (clicks += 1)
        end
        (lit, clicks)
    end
    for wrap in (tree -> VerticalLayout(Any[tree]),
                 tree -> WidgetTabbedPane([("Data", VerticalLayout(Any[tree]))]),
                 tree -> WidgetShell(WidgetTabbedPane([("Data", VerticalLayout(Any[tree]))]);
                                     size = Point2D(400, 300)))
        tree = _tree()
        e, c = reach(tree, wrap(tree); xs = 0:6:240, ys = 0:6:200)
        @test e > 0     # a move lights a row of the tree
        @test c > 0     # MouseClick selects a tree node through the container
    end
end

# A tree that prints as the rows of its own pane makes its rows as a lazy list: a
# walk from the head, as the renderer and the readers walk, makes each row that it
# reaches and no other.
_print_tree_rows(w; width = 300, height = 200) =
    print_document(_treeproj, _w2g, w,
                   ProjecturedKernel.ProjectionModule.with_property(
                       ProjecturedKernel.ProjectionModule.with_exact_size(
                           PrinterContext(); width = Cell(Int32(width)), height = Cell(Int32(height))),
                       :rows_of, w))

# The count of the rows that a walk down `height` pixels from the head reaches.
function _walk_tree_rows(io, height)
    link, walked = _rows_canvas(io).elements, 0
    while link !== nothing && Int(link.value.y) < height
        (link, walked) = (link.next, walked + 1)
    end
    walked
end

@testset "a tree that scrolls itself makes only the rows that a walk reaches" begin
    made = Ref(0)
    runs = make_index_list(10_000_000, 1, k -> (made[] += 1; WidgetTreeNode("", "Run $(k - 1)", Any[])))
    sweep = WidgetTreeNode("", "Sweep", runs; has_children = () -> true)
    w = WidgetTree(Any[WidgetTreeNode("", "project", Any[sweep])]; expanded = Set([[1], [1, 1]]))
    io = _print_tree_rows(w)
    @test io.geometry isa WidgetModule.WTreeListGeometry
    # An open node holds a lazy list of children, so the rows declare no height,
    # and the pane walks to the ends of the list.
    @test _rows_canvas(io).elements isa ListNode && Int(_rows_canvas(io).h) == 0
    @test WidgetModule._has_no_extent_along(io.output, :y)
    # A walk down a viewport of ten rows reaches those ten rows.
    @test _walk_tree_rows(io, 10 * _ROW) == 10 && made[] <= 20
    # A click on the fourth row selects the second run.
    op = _readop(io, MouseClick(:left, 100, 3 * _ROW + _IN_ROW, _mods; time = 0.0))
    @test op isa ReplaceSelectionOperation && WidgetModule._wtree_ref_path(op.path) == [1, 1, 2]
    # An Alt+click on the label of that run, where its forward map puts it, gives
    # the caret in the label.
    label = concat_references(_node([1, 1, 2]), ConcreteReference(FieldReferenceStep("label"), EmptyReference()))
    box = find_reference_box(io.output, map_reference_forward(_treeproj, io, label))
    op = _readop(io, MouseClick(:left, Int(box.x) + 2 * 8 + 1, Int(box.y) + 2, ModifierKeys(alt = true); time = 0.0))
    @test strip_reference_types(op.path) ==
          concat_references(label, ConcreteReference(RangeReferenceStep(2, 2), EmptyReference()))
    # The keys step one row from the selected row.
    replace_selection!(w, _node([1, 1, 2]))
    @test WidgetModule._wtree_ref_path(_readop(io, KeyDown(:down, _mods; time = 0.0)).path) == [1, 1, 3]
    @test WidgetModule._wtree_ref_path(_readop(io, KeyDown(:up, _mods; time = 0.0)).path) == [1, 1, 1]
    # The chevron of the open node, and a click on it, need no count of its children.
    @test _has_children(w, [1, 1])
    chevron = WidgetModule._wtree_row_at(io.geometry, _ROW)
    toggle = _readop(io, MouseClick(:left, (chevron.chevron_x0 + chevron.chevron_x1) ÷ 2, _ROW + _IN_ROW, _mods;
                                    time = 0.0))
    # The close writes the open nodes, and the row stays where it was pressed.
    @test toggle isa CompoundOperation
    write = get_wrapped_operation(first(toggle.operations))
    @test write isa ReplaceReferencedValueOperation && !([1, 1] in write.value)
    # The close leaves no open lazy list, so the rows become laid out: the anchor
    # goes, and the offset keeps the row at its place.
    evaluate_operation(nothing, toggle)
    @test w.anchor === nothing && Int(w.scroll_position.y[]) == 0
    @test made[] <= 20
end

@testset "a lazy list of rows finds a neighbour from the nodes, and has no row below its last" begin
    made = Ref(0)
    runs = make_index_list(10_000_000, 1, k -> (made[] += 1; WidgetTreeNode("", "Run $(k - 1)", Any[])))
    sweep = WidgetTreeNode("", "Sweep", runs; has_children = () -> true)
    # An open path deep inside the lazy list makes no walk to it.
    w = WidgetTree(Any[WidgetTreeNode("", "project", Any[sweep])];
                   expanded = Set([[1], [1, 1], [1, 1, 400_000]]))
    io = _print_tree_rows(w)
    @test io.geometry isa WidgetModule.WTreeListGeometry && made[] <= 2
    # The keys step from a row that no walk made, to the rows beside it.
    replace_selection!(w, _node([1, 1, 300]))
    @test WidgetModule._wtree_ref_path(_readop(io, KeyDown(:down, _mods; time = 0.0)).path) == [1, 1, 301]
    @test WidgetModule._wtree_ref_path(_readop(io, KeyDown(:up, _mods; time = 0.0)).path) == [1, 1, 299]
    @test made[] <= 400
    # A point below the last row of a short lazy list names no row.
    short = WidgetTree(Any[WidgetTreeNode("", "folder", make_index_list(3, 1, k -> "file $k");
                                          has_children = () -> true)];
                       expanded = Set([[1]]))
    short_io = _print_tree_rows(short)
    @test _readop(short_io, MouseClick(:left, 100, 3 * _ROW + _IN_ROW, _mods; time = 0.0)) isa ReplaceSelectionOperation
    @test _readop(short_io, MouseClick(:left, 100, 4 * _ROW + _IN_ROW, _mods; time = 0.0)) === nothing
end

# A tree in a slot, which prints its rows in a pane of its own.
_print_tree_pane(w; width = 300, height = 200) =
    print_document(_treeproj, _w2g, w,
                   ProjecturedKernel.ProjectionModule.with_exact_size(
                       PrinterContext(); width = Cell(Int32(width)), height = Cell(Int32(height))))

@testset "a far scroll moves the head of a lazy list of rows to the row at the top" begin
    made = Ref(0)
    runs = make_index_list(10_000_000, 1, k -> (made[] += 1; WidgetTreeNode("", "Run $(k - 1)", Any[])))
    sweep = WidgetTreeNode("", "Sweep", runs; has_children = () -> true)
    w = WidgetTree(Any[WidgetTreeNode("", "project", Any[sweep])]; expanded = Set([[1], [1, 1]]))
    io = _print_tree_pane(w)
    @test io isa WidgetModule.WidgetRowsPaneIoMap
    rows = io.pane.content_iomap
    head_path() = rows.geometry.head.value.row.path
    replace_selection!(w, _node([1, 1, 2]))
    # The wheel turns down, a notch at a time, until the head moves.
    turn!(notches, time) = (op = read_intent(_treeproj, nothing, Intent(MouseScroll(0, notches, 20, 60; time)), io).operation;
                            op === nothing || evaluate_operation(nothing, op))
    time = 0.0
    while w.anchor === nothing && time < 2000
        turn!(-3, time += 1.0)
    end
    @test w.anchor isa WidgetModule.WTreeListRow
    # The head is the row at the top, and the offset counts from it. Two rows lie
    # above the runs, so the head is run 199 or later.
    first_move = head_path()
    @test first_move[1:2] == [1, 1] && first_move[3] >= 199
    @test 0 <= Int(w.scroll_position.y[]) < _ROW
    # The rows of the new head that a walk made are few, and the selection stays.
    @test length(rows.geometry.built) <= 3
    @test WidgetModule._wtree_ref_path(w.selection) == [1, 1, 2]
    # A click at the top names the row of the head.
    time += 1.0
    click = read_intent(_treeproj, nothing, Intent(MouseClick(:left, 100, 5, _mods; time)), io).operation
    @test click isa ReplaceSelectionOperation && WidgetModule._wtree_ref_path(click.path) == first_move
    # Down again: the head moves on, each time by about the distance.
    while head_path() == first_move && time < 4000
        turn!(-3, time += 1.0)
    end
    second_move = head_path()
    @test second_move[3] > first_move[3] + 200
    # Up past the head: the rows before it come from the links back, and the head
    # moves up.
    while head_path() == second_move && time < 6000
        turn!(3, time += 1.0)
    end
    @test head_path()[3] < second_move[3]
    @test made[] < second_move[3] + 300
end

@testset "a toggle in a lazy list of rows keeps the toggled row where it was pressed" begin
    logs = WidgetTreeNode("", "Logs", Any["log $k" for k in 1:50])
    items = make_index_list(10_000_000, 1, k -> WidgetTreeNode("", "item $k", Any["a$k", "b$k"]))
    sweep = WidgetTreeNode("", "Sweep", items; has_children = () -> true)
    w = WidgetTree(Any[logs, sweep]; expanded = Set([[2]]))
    io = _print_tree_pane(w)
    rows = io.pane.content_iomap
    # The head is item 100, two rows below the roots, and Logs is 101 rows above it
    # at the top of the view.
    link = rows.geometry.head
    for _ in 1:101
        link = link.next
    end
    @test link.value.row.path == [2, 100]
    getfield(w, :anchor)[] = link.value
    getfield(w, :scroll_position)[] = Point2D(0, -101 * _ROW)
    @test rows.geometry.head.value.row.path == [2, 100]
    chevron = WidgetModule._wtree_row_at(rows.geometry, -101 * _ROW)
    @test chevron.path == [1]
    open = read_intent(_treeproj, nothing, Intent(MouseClick(:left, (chevron.chevron_x0 + chevron.chevron_x1) ÷ 2, 5, _mods;
                                                 time = 0.0)), io).operation
    evaluate_operation(nothing, open)
    # Logs is the head now, at the top of the view, and its logs follow it.
    @test [1] in w.expanded && rows.geometry.head.value.row.path == [1]
    @test Int(w.scroll_position.y[]) == 0
    @test rows.geometry.head.next.value.row.path == [1, 1]
    # A close of an item above the head keeps the item at its place too.
    replace_selection!(w, _node([2, 5]))
    getfield(w, :expanded)[] = Set([[1], [2], [2, 5]])
    item = WidgetModule._find_wtree_list_row_at(rows.geometry, (50 + 1 + 4 + 1) * _ROW)
    @test item.row.path == [2, 5]
    getfield(w, :scroll_position)[] = Point2D(0, item.row.y0)
    close = read_intent(_treeproj, nothing, Intent(MouseClick(:left, (item.row.chevron_x0 + item.row.chevron_x1) ÷ 2, 5,
                                                  _mods; time = 1.0)), io).operation
    evaluate_operation(nothing, close)
    @test !([2, 5] in w.expanded) && rows.geometry.head.value.row.path == [2, 5]
    @test Int(w.scroll_position.y[]) == 0
end

@testset "the row before the head of a lazy list of children is its parent" begin
    # A lazy list whose head has nodes before it: its children start at its head.
    w = WidgetTree(Any[WidgetTreeNode("", "folder", make_index_list(1000, 300, k -> "item $k");
                                      has_children = () -> true)];
                   expanded = Set([[1]]))
    io = _print_tree_rows(w)
    first_child = io.geometry.head.next.value
    @test first_child.row.path == [1, 1]
    # With the first child at the head, the row before it is made by the rule of the
    # rows: its parent, and no node before the head of the list.
    getfield(w, :anchor)[] = first_child
    @test io.geometry.head.value.row.path == [1, 1]
    @test io.geometry.head.prev.value.row.path == [1]
    @test io.geometry.head.prev.prev === nothing
end

@testset "a tree that scrolls itself writes the rows that its view shows" begin
    runs = make_index_list(10_000_000, 1, k -> WidgetTreeNode("", "Run $(k - 1)", Any[]))
    sweep = WidgetTreeNode("", "Sweep", runs; has_children = () -> true)
    w = WidgetTree(Any[WidgetTreeNode("", "project", Any[sweep])]; expanded = Set([[1]]))
    io = _print_tree_pane(w)
    rows = io.pane.content_iomap
    # A press on the chevron of Sweep opens it: the view of 200 pixels then shows
    # the project, Sweep, and the runs below Sweep down to the bottom of the view.
    chevron = WidgetModule._wtree_row_at(rows.geometry, _ROW)
    @test chevron.path == [1, 1]
    open = read_intent(_treeproj, nothing, Intent(MouseClick(:left, (chevron.chevron_x0 + chevron.chevron_x1) ÷ 2,
                                                 _ROW + _IN_ROW, _mods; time = 0.0)), io).operation
    evaluate_operation(nothing, open)
    @test w.shown == Set([[1], [1, 1], ([1, 1, k] for k in 1:(_VIEW_ROWS - 2))...])
    # A wheel turn down writes the rows of the view at the new offset.
    turn = read_intent(_treeproj, nothing, Intent(MouseScroll(0, -3, 20, 60; time = 1.0)), io).operation
    evaluate_operation(nothing, turn)
    top = Int(w.scroll_position.y[])
    @test top > 0
    @test w.shown == WidgetModule._collect_wtree_view_paths(rows.geometry, top, _VIEW_HEIGHT)
    @test _VIEW_ROWS <= length(w.shown) <= _VIEW_ROWS + 1 && !([1] in w.shown)
    # A plain tree, whose rows are laid out, writes the rows of its view too.
    files = WidgetTree(Any[WidgetTreeNode("", "folder", Any[WidgetTreeNode("", "f$k", Any[]) for k in 1:500])];
                       expanded = Set([[1]]))
    files_io = _print_tree_pane(files)
    evaluate_operation(nothing, read_intent(_treeproj, nothing, Intent(MouseScroll(0, -3, 20, 60; time = 2.0)), files_io).operation)
    files_top = Int(files.scroll_position.y[])
    first_row = fld(files_top, _ROW) + 1
    @test [1, first_row - 1] in files.shown && length(files.shown) in _VIEW_ROWS:(_VIEW_ROWS + 1)
    # Through the fault barriers of a window, a wheel turn writes the rows of the
    # view, and a far scroll moves the head of a lazy list of rows.
    barrier = RecursiveProjection(FaultCatchingProjection(
        inner = WidgetToGraphics(; measure = _det),
        substitute = ProjecturedPlatform.GraphicsModule.FaultToGraphics(; measure = _det)))
    items = make_index_list(10_000_000, 1, k -> "Run $k")
    deep = WidgetTree(Any[WidgetTreeNode("", "Sweep", items; has_children = () -> true)];
                      expanded = Set([[1]]))
    context = ProjecturedKernel.ProjectionModule.with_exact_size(PrinterContext();
                                                                 width = Cell(Int32(300)),
                                                                 height = Cell(Int32(200)))
    deep_io = print_document(barrier, nothing, deep, context)
    time = 10.0
    while deep.anchor === nothing && time < 1000
        time += 1.0
        op = read_intent(barrier, nothing, Intent(MouseScroll(0, -3, 20, 60; time)), deep_io).operation
        op === nothing || evaluate_operation(nothing, op)
    end
    @test deep.anchor isa WidgetModule.WTreeListRow
    @test length(deep.shown) in _VIEW_ROWS:(_VIEW_ROWS + 1) && !([1] in deep.shown)
end

@testset "a tree whose open nodes count their children lays out its rows and has their height" begin
    files = Any[WidgetTreeNode("", "file$(k).txt", Any[]) for k in 1:5000]
    w = WidgetTree(Any[WidgetTreeNode("", "folder", files)]; expanded = Set([[1]]))
    io = _print_tree_rows(w)
    # The folder and its 5,000 files: the renderer starts at the rows in view, and
    # the pane clamps to the rows and its bar shows them.
    @test io.geometry isa WidgetModule.WTreeGeometry && length(io.geometry.rows) == 5001
    @test Int(_rows_canvas(io).h) == 5001 * _ROW && Int(io.output.h) == 5001 * _ROW
    @test !WidgetModule._has_no_extent_along(io.output, :y)
end

end # @testset
end # function

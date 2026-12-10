# The chart pipeline: Chart → ChartPlot → GraphicsCanvas.
#
# These drive the real projections and assert on the canvas that comes out —
# what kinds of primitive appear, where the plot rectangle lands, that a data
# change repaints, and that a selection round-trips through both stages.
#
# The scale checks are the ones with teeth: element count has to stay bounded by
# the plot rectangle no matter how long the columns are, or the "scalable" claim
# is not true.

using Test

using ProjecturedChart: ChartModule
using ProjecturedChart.ChartModule: Chart, ChartAxis, ChartBarSeries, ChartCategoryAxis,
    ChartFunctionSeries, ChartHistogramSeries, ChartLegend, ChartLineSeries,
    ChartMatrixSeries, ChartNothing, ChartPieSeries, ChartPlot, ChartPlotToGraphicsCanvas,
    ChartPlotToGraphicsCanvasIoMap, ChartSampleReferenceStep, ChartScatterSeries,
    ChartStripSeries, ChartStyle, ChartTheme, ChartToChartPlot, ChartView,
    collect_chart_parts, find_chart_sample_link, get_chart_part_index, get_chart_sample,
    get_chart_series_family, get_chart_series_reference, get_legend_item_rects,
    get_selected_sample, get_selected_series_index, make_chart_projection,
    make_chart_sample_reference, resolve_view
using ProjecturedKernel.CellModule: AbstractCell, Cell
using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys, MouseButtons,
    MouseDown, MouseMove, MouseScroll, MouseUp
using ProjecturedKernel.GestureBindingModule: collect_command_keys, make_command_operation,
    read_gesture
using ProjecturedKernel.GestureModule: DragCancel, DragEnd, DragMove, MouseClick,
    describe_gesture_pattern
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.IoMapModule: IoMap
using ProjecturedKernel.OperationModule: CompoundOperation, ReplaceMouseTargetOperation,
    ReplaceReferencedValueOperation, ReplaceSelectionOperation, ReplaceViewStateOperation,
    evaluate_operation, get_mouse_target, get_wrapped_operation, replace_mouse_target!
using ProjecturedKernel.ProjectionModule: PrinterContext, map_reference_backward,
    map_reference_forward, print_document, read_intent
using ProjecturedKernel.ReferenceModule: @reference, ConcreteReference,
    ElementReferenceStep, EmptyReference, FieldReferenceStep, RangeReferenceStep, Reference,
    annotate_reference_types, concat_references, evaluate_reference, extend_reference,
    get_reference_node_type, is_fully_typed_reference, is_reference_equal,
    strip_reference_types
using ProjecturedPlatform: PlotModule
using ProjecturedPlatform.CollectionModule: CellVector
using ProjecturedPlatform.DomainModule: compute_context_menu
using ProjecturedPlatform.FileFormatModule: read_document_file, write_document_file!
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsCircle, GraphicsLine,
    GraphicsPolygon, GraphicsPolyline, GraphicsRect, GraphicsText, GraphicsViewport,
    PointReferenceStep, find_reference_box
using ProjecturedPlatform.PlotModule: build_marker_polygon, get_series_color
using ProjecturedPlatform.PrimitiveModule: ObjectField, get_object_field_root
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection,
    TypeDispatchingProjection
using ProjecturedPlatform.ScreenModule: ChangeScreenPointerShapeOperation
using ProjecturedPlatform.SerializationModule: parse_pred_text, print_pred_text
using ProjecturedPlatform.StyleModule: FontFileMeasure, StyleColor, color_solarized_blue,
    color_solarized_cyan, color_solarized_green, color_solarized_magenta,
    color_solarized_red, color_solarized_violet, compute_caret_offsets, compute_line_box,
    get_theme_defaults, get_theme_value
using ProjecturedPlatform.WidgetModule: ObjectFieldToValue, ObjectToWidget,
    OpenPageOperation, WidgetScrollBar, WidgetScrollBarToGraphicsCanvas, WidgetTheme,
    WidgetToolbar, WidgetToolbarItem, WidgetToolbarItemToGraphicsCanvas,
    WidgetToolbarToGraphicsCanvas

# A chart pipeline measuring text without a backend, so these run headless.
function _chart_projection(; width::Integer=760, height::Integer=460)
    ChainingProjection(
        ChartToChartPlot(),
        ChartPlotToGraphicsCanvas(measure=FontFileMeasure(),
                                  width=width, height=height))
end

# A recursion that prints the buttons of a chart, as `make_chart_projection` gives
# its renderer: a test prints the two stages with it, so a hover can show them.
_chart_widgets() = TypeDispatchingProjection(
    WidgetToolbar => WidgetToolbarToGraphicsCanvas(WidgetTheme(); measure = FontFileMeasure()),
    WidgetToolbarItem => WidgetToolbarItemToGraphicsCanvas(WidgetTheme(); measure = FontFileMeasure()),
    WidgetScrollBar => WidgetScrollBarToGraphicsCanvas(WidgetTheme()))

_chart_canvas(chart; kw...) = print_document(_chart_projection(; kw...), _chart_widgets(),
                                             chart, PrinterContext()).output

# Every element of a canvas, descending into viewports and nested canvases —
# what actually reaches a backend.
function _flatten_elements(doc)
    out = Any[]
    _flatten_elements!(out, doc)
    out
end
function _flatten_elements!(out, doc)
    if doc isa GraphicsCanvas
        for e in doc.elements
            push!(out, e)
            _flatten_elements!(out, e)
        end
    elseif doc isa GraphicsViewport
        _flatten_elements!(out, doc.content)
    end
    out
end

_count_kind(els, T) = count(e -> e isa T, els)
_viewport_of(canvas) = first(e for e in canvas.elements if e isa GraphicsViewport)
_series_elements(canvas) = collect(_viewport_of(canvas).content.elements)

# How high a chart's y axis has to reach to show what it draws — the cheapest
# way to see which histogram value transform is in effect.
_chart_y_max(chart) = resolve_view(ChartPlot(chart)).y_max

# The IO map of the canvas of a chart, found in an IO map tree.
function _find_chart_canvas_iomap(root)
    force(value) = value isa AbstractCell ? force(value[]) : value
    seen = Set{UInt}()
    stack = Any[root]
    while !isempty(stack)
        value = force(pop!(stack))
        value isa ChartPlotToGraphicsCanvasIoMap && return value
        if value isa IoMap
            objectid(value) in seen && continue
            push!(seen, objectid(value))
            for name in fieldnames(typeof(value))
                name in (:projection, :input, :output) || push!(stack, getfield(value, name))
            end
        elseif value isa Union{AbstractVector,Tuple}
            append!(stack, value)
        end
    end
    nothing
end

_chart_iomap(chart; kw...) = (p = _chart_projection(; kw...);
                              print_document(p, _chart_widgets(), chart, PrinterContext()))

# The laid-out frame the renderer works from, as the printer and the reader both
# see it.
_chart_layout(chart; kw...) = _chart_iomap(chart; kw...).step_iomaps[2][].geometry

# The decimated pixel points of one series, as the renderer computes them.
_line_points_of(g, index) = ChartModule._series_points(g, index, g.chart.series[index])

# A canvas point on the first series' geometry but more than a marker's reach
# from any of its samples, so a click there means "the series", not "a point".
function _series_hit_away_from_samples(g, pts)
    for k in 2:length(pts)
        x0, y0 = pts[k-1]; x1, y1 = pts[k]
        mx, my = (x0 + x1) ÷ 2, (y0 + y1) ÷ 2
        ChartModule._sample_hit(g, mx + g.plot_x, my + g.plot_y) === nothing &&
            ChartModule._series_hit(g, mx + g.plot_x, my + g.plot_y) !== nothing &&
            return (mx + g.plot_x, my + g.plot_y)
    end
    nothing
end

# Apply an operation against a chart that is not inside an editor: the chart is
# the root, so a document-rooted reference resolves against it directly.
function _apply_to(chart, op)
    editor = (; document = chart)
    evaluate_operation(editor, op)
end

# A callable object that reads a function from a cell, as a formula reads its
# stored function, and raises when it holds none.
struct _ChartCellCallable
    cell::Cell
end
function (callable::_ChartCellCallable)(x)
    f = callable.cell[]
    f === nothing && throw(ErrorException("the callable has no value yet"))
    f(x)
end

const alt_modifier = ModifierKeys(; alt=true)
const move_modifier = ModifierKeys(; ctrl=true, shift=true)
const no_modifier = ModifierKeys()

_line_chart() = Chart("Signal",
    [ChartLineSeries("sin", collect(0.0:0.05:10.0), sin.(0.0:0.05:10.0)),
     ChartLineSeries("cos", collect(0.0:0.05:10.0), cos.(0.0:0.05:10.0); line_width=2)];
    x_axis=ChartAxis(; title="time (s)"), y_axis=ChartAxis(; title="value"))

"""
    test_chart_projection()

The chart projection: frame composition, series geometry, reactivity and
selection round-trips.
"""
function test_chart_projection()
    @testset "chart" begin
        @testset "line chart frame" begin
            canvas = _chart_canvas(_line_chart())
            @test canvas isa GraphicsCanvas
            @test Int(canvas.w) == 760 && Int(canvas.h) == 460

            els = collect(canvas.elements)
            # Chart background and plot background.
            @test _count_kind(els, GraphicsRect) >= 2
            # Two axis lines, plus gridlines and tick marks.
            @test _count_kind(els, GraphicsLine) > 4
            # Tick labels plus the title and the two axis titles.
            texts = [e for e in els if e isa GraphicsText]
            labels = [String(t.text) for t in texts]
            @test "Signal" in labels
            @test "time (s)" in labels
            @test "value" in labels
            @test any(l -> l == "0", labels)
            # The title takes the title font and colour of the theme, and an axis
            # title the font of a column header in the muted colour.
            defaults = get_theme_defaults(ChartTheme)
            title = only(t for t in texts if String(t.text) == "Signal")
            axis_title = only(t for t in texts if String(t.text) == "value")
            @test (title.font, title.color) == (defaults.title_font, defaults.title_color)
            @test (axis_title.font, axis_title.color) == (defaults.axis_title_font, defaults.text_color)
            @test title.color != axis_title.color

            vp = _viewport_of(canvas)
            # The plot rectangle sits inside the canvas with room for the labels.
            @test Int(vp.x) > 0 && Int(vp.y) > 0
            @test Int(vp.x) + Int(vp.w) <= Int(canvas.w)
            @test Int(vp.y) + Int(vp.h) <= Int(canvas.h)
            @test Int(vp.w) > 100 && Int(vp.h) > 100
        end

        @testset "a function series samples the window the plot shows" begin
            legend_labels(g) = [item[2] for item in g.legend.items]
            # Alone, with an x range: 200 samples over the range.
            g = _chart_layout(Chart("f", [ChartFunctionSeries("sin", sin; x_range = (0, 2π))]))
            samples = g.function_samples[1]
            @test length(samples.x) == 200 && samples.reason === nothing
            @test samples.x[1] ≈ 0 atol = 1e-12
            @test samples.x[end] ≈ 2π atol = 1e-12
            @test samples.y ≈ sin.(samples.x) atol = 1e-12
            @test g.view.y_min < -1 && g.view.y_max > 1
            @test length(_line_points_of(g, 1)) == 200
            @test legend_labels(g) == ["sin"]
            # Beside a line series with no x range, it samples the fit window of the line.
            beside = Chart("f", [ChartLineSeries("pts", [1.0, 3.0], [0.0, 1.0]),
                                 ChartFunctionSeries("line", x -> 2 * x - 4)])
            g = _chart_layout(beside)
            samples = g.function_samples[2]
            @test samples.x[1] ≈ g.view.x_min && samples.x[end] ≈ g.view.x_max
            @test g.view.x_min < 1 && g.view.x_max > 3
            @test g.view.y_min <= minimum(samples.y) && g.view.y_max >= maximum(samples.y)
            # A zoom samples the new window.
            iomap = _chart_iomap(beside)
            iomap.step_iomaps[1][].output.view = ChartView(1.5, 2.0, -1.0, 1.0)
            zoomed = iomap.step_iomaps[2][].geometry.function_samples[2]
            @test zoomed.x[1] ≈ 1.5 && zoomed.x[end] ≈ 2.0 && length(zoomed.x) == 200
            # The line is in the canvas, as a polyline of the samples.
            polylines = [e for e in _series_elements(_chart_canvas(Chart("f", [ChartFunctionSeries("sin", sin; x_range = (0, 2π))])))
                         if e isa GraphicsPolyline]
            @test length(polylines) == 1 && length(polylines[1].points) == 200
            # A click on the curve selects the series.
            g = _chart_layout(Chart("f", [ChartFunctionSeries("sin", sin; x_range = (0, 2π))]))
            (px, py) = _line_points_of(g, 1)[100]
            @test ChartModule._series_hit(g, px + g.plot_x, py + g.plot_y) == 1
            @test ChartModule._sample_hit(g, px + g.plot_x, py + g.plot_y) === nothing
        end

        @testset "a function series that can not sample draws no line and the legend says why" begin
            reason(chart) = (g = _chart_layout(chart); (g.function_samples[1], [item[2] for item in g.legend.items]))
            samples, labels = reason(Chart("f", [ChartFunctionSeries("bad", x -> error("boom"); x_range = (0, 1))]))
            @test isempty(samples.x) && samples.reason == "gives no number at x = 0"
            @test labels == ["bad: gives no number at x = 0"]
            samples, labels = reason(Chart("f", [ChartFunctionSeries("text", x -> "no"; x_range = (0, 1))]))
            @test isempty(samples.x) && labels == ["text: gives no number at x = 0"]
            samples, labels = reason(Chart("f", [ChartFunctionSeries("sin", sin)]))
            @test isempty(samples.x) && labels == ["sin: no x range; give x_range"]
            # A callable object says why in its own words.
            callable = _ChartCellCallable(Cell(nothing))
            samples, labels = reason(Chart("f", [ChartFunctionSeries("held", callable; x_range = (0, 1))]))
            @test labels == ["held: the callable has no value yet"]
            canvas = _chart_canvas(Chart("f", [ChartFunctionSeries("held", callable; x_range = (0, 1))]))
            @test isempty([e for e in _series_elements(canvas) if e isa GraphicsPolyline])
            # A new value of what the callable reads draws the line again.
            chart = Chart("f", [ChartFunctionSeries("held", callable; x_range = (0, 1))])
            iomap = _chart_iomap(chart)
            canvas = iomap.output
            @test isempty([e for e in _series_elements(canvas) if e isa GraphicsPolyline])
            callable.cell[] = x -> 2x
            lines = [e for e in _series_elements(canvas) if e isa GraphicsPolyline]
            @test length(lines) == 1
            @test iomap.step_iomaps[2][].geometry.function_samples[1].y[end] ≈ 2
        end

        @testset "series geometry" begin
            canvas = _chart_canvas(_line_chart())
            series = _series_elements(canvas)
            polylines = [e for e in series if e isa GraphicsPolyline]
            @test length(polylines) == 2
            # The cycle hands out distinct colors to series that set none.
            @test polylines[1].color != polylines[2].color
            @test Int(polylines[2].width) == 2
            # Series geometry is in the viewport's local frame, so it starts at 0.
            vp = _viewport_of(canvas)
            for pl in polylines
                xs = [p[1] for p in pl.points]
                @test minimum(xs) >= -1
                @test maximum(xs) <= Int(vp.w) + 1
            end
        end

        @testset "draw styles" begin
            x = collect(0.0:1.0:10.0)
            y = collect(0.0:1.0:10.0)
            for style in (:linear, :steps_post, :steps_pre, :steps_mid)
                c = Chart("s", [ChartLineSeries("a", x, y; draw_style=style)])
                pls = [e for e in _series_elements(_chart_canvas(c)) if e isa GraphicsPolyline]
                @test length(pls) == 1
                # A staircase needs more vertices than the samples it came from.
                style === :linear ? (@test length(pls[1].points) == 11) :
                                    (@test length(pls[1].points) > 11)
            end
            # Pins draw one stem per point instead of a connected line.
            c = Chart("s", [ChartLineSeries("a", x, y; draw_style=:pins)])
            els = _series_elements(_chart_canvas(c))
            @test isempty([e for e in els if e isa GraphicsPolyline])
            @test _count_kind(els, GraphicsLine) == 11
            # :none suppresses the line, leaving only whatever markers are asked for.
            c = Chart("s", [ChartLineSeries("a", x, y; draw_style=:none, symbol=:circle)])
            els = _series_elements(_chart_canvas(c))
            @test isempty([e for e in els if e isa GraphicsPolyline])
            @test _count_kind(els, GraphicsCircle) == 11
            # Nothing but its markers draws the points of such a series, so they draw
            # past the marker limit, and its values hold the range of the y axis.
            many = collect(1.0:1.0:200.0)
            c = Chart("s", [ChartLineSeries("a", many, many; draw_style=:none, symbol=:circle)])
            @test _count_kind(_series_elements(_chart_canvas(c)), GraphicsCircle) == 200
            g = _chart_layout(c)
            @test g.view.y_min < 1 && g.view.y_max > 200
        end

        @testset "markers" begin
            x = collect(0.0:1.0:9.0)
            for (shape, T, n) in ((:circle, GraphicsCircle, 10), (:dot, GraphicsCircle, 10),
                                  (:square, GraphicsRect, 10), (:plus, GraphicsLine, 20),
                                  (:cross, GraphicsLine, 20), (:hline, GraphicsLine, 10),
                                  (:vline, GraphicsLine, 10),
                                  # The straight-edged shapes are filled polygons.
                                  (:diamond, GraphicsPolygon, 10),
                                  (:triangle_up, GraphicsPolygon, 10),
                                  (:triangle_down, GraphicsPolygon, 10),
                                  (:triangle_left, GraphicsPolygon, 10),
                                  (:triangle_right, GraphicsPolygon, 10),
                                  (:pentagon, GraphicsPolygon, 10),
                                  (:hexagon, GraphicsPolygon, 10),
                                  (:star, GraphicsPolygon, 10))
                c = Chart("s", [ChartLineSeries("a", x, x; draw_style=:none, symbol=shape)])
                @test _count_kind(_series_elements(_chart_canvas(c)), T) == n
            end

            # Each polygon marker has the vertex count its shape implies, and a
            # star is concave — which is the shape that needs a real polygon.
            @test length(build_marker_polygon(:diamond, 0, 0, 4)) == 4
            @test length(build_marker_polygon(:triangle_up, 0, 0, 4)) == 3
            @test length(build_marker_polygon(:pentagon, 0, 0, 4)) == 5
            @test length(build_marker_polygon(:hexagon, 0, 0, 4)) == 6
            @test length(build_marker_polygon(:star, 0, 0, 8)) == 10
            @test build_marker_polygon(:circle, 0, 0, 4) === nothing
            # The four triangles point four different ways.
            tips = [first(sort(build_marker_polygon(t, 0, 0, 6); by = p -> (p[2], p[1])))
                    for t in (:triangle_up, :triangle_down, :triangle_left, :triangle_right)]
            @test length(unique(tips)) >= 3
            # Past the marker limit the individual points stop being distinct, so
            # they are dropped rather than smeared into a solid band.
            big = collect(1.0:1.0:500.0)
            c = Chart("s", [ChartLineSeries("a", big, big; symbol=:circle)])
            @test _count_kind(_series_elements(_chart_canvas(c)), GraphicsCircle) == 0
        end

        @testset "axis configuration" begin
            x = collect(1.0:1.0:100.0)
            # A pinned axis end overrides the fit; the other end still fits. The
            # y ticks stop at the pin even though the data runs to 100.
            c = Chart("s", [ChartLineSeries("a", x, x)]; y_axis=ChartAxis(; min=0.0, max=50.0))
            canvas = _chart_canvas(c)
            vp = _viewport_of(canvas)
            ylabels = [String(e.text) for e in collect(canvas.elements)
                       if e isa GraphicsText && Int(e.x) < Int(vp.x)]
            @test "50" in ylabels
            @test !("100" in ylabels)

            # A low plot asks for two ticks, and the nice step nearest a range from 0
            # to about 700 is 1000; the y axis still labels two ticks, in
            # milliseconds and in seconds, for markers and for pins.
            arrival = collect(range(37.9, 38.8; length = 14))
            delay = [9.0, 9.6, 10.2, 10.9, 270, 276, 282, 289, 434, 450, 451, 451, 648, 650]
            for values in (delay, delay ./ 1000), s in (ChartScatterSeries("delay", arrival, values),
                                                        ChartLineSeries("delay", arrival, values; draw_style=:pins))
                c = Chart("", [s]; x_axis=ChartAxis(; title="arrival time (s)"),
                          y_axis=ChartAxis(; title="delay", min=0))
                g = _chart_layout(c; height=200)
                @test length(g.ylabels) == 2 && g.ylabels[1] == "0"
                texts = [String(e.text) for e in collect(_chart_canvas(c; height=200).elements) if e isa GraphicsText]
                @test all(label -> label in texts, g.ylabels)
            end

            # Hidden labels remove the tick text but keep the frame. (The title
            # and the legend are not tick labels, so both are off here.)
            c = Chart("", [ChartLineSeries("a", x, x)];
                      x_axis=ChartAxis(; show_labels=false),
                      y_axis=ChartAxis(; show_labels=false),
                      legend=ChartLegend(; visible=false))
            els = collect(_chart_canvas(c).elements)
            @test isempty([e for e in els if e isa GraphicsText])
            @test _count_kind(els, GraphicsLine) >= 2

            # Grid modes.
            base = length([e for e in collect(_chart_canvas(
                Chart("s", [ChartLineSeries("a", x, x)];
                      x_axis=ChartAxis(; grid=:none), y_axis=ChartAxis(; grid=:none))
                ).elements) if e isa GraphicsLine])
            gridded = length([e for e in collect(_chart_canvas(
                Chart("s", [ChartLineSeries("a", x, x)])).elements) if e isa GraphicsLine])
            @test gridded > base

            # A log axis puts the ticks on decades.
            c = Chart("s", [ChartLineSeries("a", x, x)]; y_axis=ChartAxis(; log=true))
            labels = [String(e.text) for e in collect(_chart_canvas(c).elements) if e isa GraphicsText]
            @test any(l -> l in ("10", "100"), labels)
        end

        @testset "visibility" begin
            c = _line_chart()
            @test length([e for e in _series_elements(_chart_canvas(c)) if e isa GraphicsPolyline]) == 2
            c.series[1].visible = false
            @test length([e for e in _series_elements(_chart_canvas(c)) if e isa GraphicsPolyline]) == 1
            # Hiding a series must not recolor the ones after it: the cycle is
            # keyed on position in the list, not on how many are showing.
            full = _line_chart()
            second_color = [e for e in _series_elements(_chart_canvas(full)) if e isa GraphicsPolyline][2].color
            @test [e for e in _series_elements(_chart_canvas(c)) if e isa GraphicsPolyline][1].color == second_color
        end

        @testset "reactivity" begin
            x = collect(0.0:0.5:10.0)
            s = ChartLineSeries("a", x, sin.(x))
            chart = Chart("live", [s])
            canvas = _chart_canvas(chart)
            pl = first(e for e in _series_elements(canvas) if e isa GraphicsPolyline)
            before = copy(pl.points)

            # Replacing a whole column is the granularity: one cell write, and
            # the geometry re-derives without the projection being re-run.
            s.y = cos.(x)
            after = first(e for e in _series_elements(canvas) if e isa GraphicsPolyline).points
            @test after != before

            # A style change repaints too.
            s.line_width = 5
            @test Int(first(e for e in _series_elements(canvas) if e isa GraphicsPolyline).width) == 5

            # And so does a title edit, without disturbing the canvas identity.
            chart.title = "renamed"
            labels = [String(e.text) for e in collect(canvas.elements) if e isa GraphicsText]
            @test "renamed" in labels
        end

        @testset "view window" begin
            x = collect(0.0:0.01:100.0)
            chart = Chart("z", [ChartLineSeries("a", x, sin.(x))])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            canvas = iomap.output

            wide = first(e for e in _series_elements(canvas) if e isa GraphicsPolyline)
            wide_n = length(wide.points)

            # Zooming in re-derives the geometry from the narrower window: the
            # same pixels now show a hundredth of the data, so the decimated
            # polyline covers a fraction of the samples.
            plot.view = ChartView(0.0, 1.0, -1.0, 1.0)
            zoomed = first(e for e in _series_elements(canvas) if e isa GraphicsPolyline)
            @test length(zoomed.points) != wide_n
            # Zoomed that far in, every sample in the window survives untouched.
            @test length(zoomed.points) <= 110

            # And the ticks follow the window rather than the data.
            labels = [String(e.text) for e in collect(canvas.elements) if e isa GraphicsText]
            @test !("100" in labels)
        end

        @testset "selection round-trip" begin
            chart = _line_chart()
            proj = ChartToChartPlot()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())

            # Every node of a reference names the type it reaches, terminal
            # included — that is the invariant @reference enforces.
            for reference in (EmptyReference(),
                              (@reference ::Chart.title::String),
                              (@reference ::Chart.series::CellVector[1]::ChartLineSeries.label::String),
                              (@reference ::Chart.x_axis::ChartAxis.title::String),
                              (@reference ::Chart.style::ChartStyle.marker_limit::Int),
                              (@reference ::Chart.legend::ChartLegend.position::Symbol))
                forward = map_reference_forward(proj, iomap, reference)
                @test forward !== nothing
                back = map_reference_backward(proj, iomap, forward)
                @test back !== nothing
                @test is_reference_equal(strip_reference_types(back),
                                         strip_reference_types(reference))
            end
        end

        @testset "a point maps back to the part a click there selects" begin
            chart = _line_chart()
            iomap = _chart_iomap(chart)
            stage = iomap.step_iomaps[2][]
            g = stage.geometry
            at(x, y) = map_reference_backward(stage.projection, stage, PointReferenceStep(x, y))
            pts = _line_points_of(g, 1)
            sx, sy = pts[3][1] + g.plot_x, pts[3][2] + g.plot_y
            click = read_intent(stage.projection, nothing, Intent(MouseClick(:left, sx, sy; time = 0.0)), stage).operation
            @test click isa ReplaceSelectionOperation
            @test is_reference_equal(at(sx, sy), click.path)
            # The swatch of a legend item maps to its series; its label is a text.
            if g.legend !== nothing
                (index, ix, iy, iw, ih) = first(get_legend_item_rects(g.legend))
                @test is_reference_equal(at(ix + 2, iy + ih ÷ 2),
                                         get_chart_series_reference(index, stage.input))
            end
            # The whole chain maps a data point on to the chart.
            @test map_reference_backward(iomap.projection, iomap, PointReferenceStep(sx, sy)) !== nothing
            @test at(-50, -50) === nothing
        end

        @testset "a text that a field holds takes the caret, and the frame draws it" begin
            chart = _line_chart()
            iomap = _chart_iomap(chart)
            stage = iomap.step_iomaps[2][]
            p, plot = stage.projection, stage.input
            read(event) = read_intent(p, nothing, Intent(event), stage).operation
            path_of(op) = strip_reference_types(op.path)
            texts() = [e for e in collect(stage.output.elements) if e isa GraphicsText]
            # A point a quarter into the character `k` of the drawn text `label`, so
            # the caret nearest to it is before that character.
            function point_in(label, k)
                text = only(e for e in texts() if String(e.text) == label)
                offsets = compute_caret_offsets(p.measure, label, text.font)
                box = compute_line_box(p.measure, label, text.font)
                (round(Int, text.x + offsets[k] + (offsets[k + 1] - offsets[k]) / 4),
                 round(Int, text.y - box.text_y + box.height ÷ 2))
            end
            part(steps...) = extend_reference(EmptyReference(), FieldReferenceStep("chart"), steps...)
            caret(path, k) = concat_references(path, ConcreteReference(RangeReferenceStep(k, k), EmptyReference()))
            x_title = part(FieldReferenceStep("x_axis"), FieldReferenceStep("title"))
            (x, y) = point_in("time (s)", 3)
            # An Alt+click puts the caret before the character, an Alt+double click
            # selects the title as a whole, and a move names the caret there.
            @test path_of(read(MouseClick(:left, x, y, 1, alt_modifier; time = 0.0))) == caret(x_title, 2)
            @test path_of(read(MouseClick(:left, x, y, 2, alt_modifier; time = 0.0))) == x_title
            @test strip_reference_types(map_reference_backward(p, stage, PointReferenceStep(x, y))) ==
                  caret(x_title, 2)
            # A plain click on the title of the y axis, which lies beside the strip of
            # the axis, selects the axis, and on the title of the chart the title.
            @test path_of(read(MouseClick(:left, point_in("value", 2)..., 1, no_modifier; time = 0.0))) ==
                  part(FieldReferenceStep("y_axis"))
            @test path_of(read(MouseClick(:left, point_in("Signal", 2)..., 1, no_modifier; time = 0.0))) ==
                  part(FieldReferenceStep("title"))
            # An Alt+click on the label of a series in the legend puts the caret there
            # and does not hide the series.
            @test any(text -> String(text.text) == "cos", texts())
            label = part(FieldReferenceStep("series"), ElementReferenceStep(2), FieldReferenceStep("label"))
            op = read(MouseClick(:left, point_in("cos", 2)..., 1, alt_modifier; time = 0.0))
            @test op isa ReplaceSelectionOperation && path_of(op) == caret(label, 1)
            # The caret in the title of the x axis is drawn at the character, and a
            # key moves it, read-only.
            getfield(chart, :selection)[] = annotate_reference_types(chart,
                caret(extend_reference(EmptyReference(), FieldReferenceStep("x_axis"), FieldReferenceStep("title")), 2))
            image = map_reference_forward(p, stage, getfield(plot, :selection)[])
            box = image === nothing ? nothing : find_reference_box(stage.output, image; measure = p.measure)
            @test box !== nothing && abs(box.x - x) <= 3
            @test path_of(read(KeyDown(:right, no_modifier; time = 0.0))) == caret(x_title, 3)
            # A press with Alt in the plot selects, so it starts no zoom.
            g = stage.geometry
            @test read(MouseDown(:left, g.plot_x + g.plot_w ÷ 2, g.plot_y + g.plot_h ÷ 2, alt_modifier; time = 0.0)) ===
                  nothing
            # The title as a whole draws a band behind its text.
            getfield(chart, :selection)[] = @reference ::Chart.x_axis::ChartAxis.title::String
            fill = get_theme_defaults(ChartTheme).selected_fill
            @test any(e -> e isa GraphicsRect && e.color == fill && e.x <= x < e.x + e.w && e.y <= y < e.y + e.h,
                      collect(stage.output.elements))
        end

        @testset "a sample step hashes as it compares" begin
            first_step = ChartSampleReferenceStep(3)
            second_step = ChartSampleReferenceStep(3)
            @test first_step == second_step
            @test hash(first_step) == hash(second_step)
            @test length(Set([Reference(first_step), Reference(second_step)])) == 1
        end

        @testset "empty chart" begin
            # A placeholder root still draws as a chart-shaped surface rather
            # than collapsing to nothing.
            canvas = _chart_canvas(ChartNothing())
            @test canvas isa GraphicsCanvas
            els = collect(canvas.elements)
            @test _count_kind(els, GraphicsRect) >= 2
            # A chart with no series at all is legal and still draws its frame.
            canvas = _chart_canvas(Chart("nothing yet"))
            @test "nothing yet" in [String(e.text) for e in collect(canvas.elements) if e isa GraphicsText]
        end

        @testset "bar placement" begin
            cats = ["a", "b", "c"]
            mk(placement) = Chart("bars",
                [ChartBarSeries("one", [3.0, 5.0, 1.0]),
                 ChartBarSeries("two", [2.0, 1.0, 4.0])];
                x_axis=ChartCategoryAxis(; categories=cats), bar_placement=placement)

            for placement in (:aligned, :overlap, :infront, :stacked)
                els = _series_elements(_chart_canvas(mk(placement)))
                rects = [e for e in els if e isa GraphicsRect]
                @test length(rects) == 6            # two series over three categories
                @test _count_kind(els, GraphicsLine) == 1   # the baseline
            end

            # Aligned bars share a slot side by side, so each is narrower than an
            # in-front bar, which takes the whole slot.
            aligned = [e for e in _series_elements(_chart_canvas(mk(:aligned))) if e isa GraphicsRect]
            infront = [e for e in _series_elements(_chart_canvas(mk(:infront))) if e isa GraphicsRect]
            @test Int(aligned[1].w) < Int(infront[1].w)

            # Stacking sums the series, so the axis has to reach the total.
            stacked_canvas = _chart_canvas(mk(:stacked))
            ylabels = [String(e.text) for e in collect(stacked_canvas.elements) if e isa GraphicsText]
            @test any(l -> tryparse(Float64, l) !== nothing && tryparse(Float64, l) >= 6.0, ylabels)

            # One label per category, and the categories are the labels.
            labels = [String(e.text) for e in collect(_chart_canvas(mk(:aligned)).elements)
                      if e isa GraphicsText]
            @test all(c -> c in labels, cats)
        end

        @testset "histogram" begin
            edges = collect(0.0:1.0:10.0)
            values = Float64[1, 3, 5, 8, 12, 10, 6, 4, 2, 1]
            solid = Chart("h", [ChartHistogramSeries("a", edges, values)])
            els = _series_elements(_chart_canvas(solid))
            @test _count_kind(els, GraphicsRect) == 10
            @test isempty([e for e in els if e isa GraphicsPolyline])

            # Outline mode draws a silhouette instead of filled cells, so several
            # overlaid histograms stay readable.
            outline = Chart("h", [ChartHistogramSeries("a", edges, values; draw=:outline)])
            els = _series_elements(_chart_canvas(outline))
            @test isempty([e for e in els if e isa GraphicsRect])
            @test length([e for e in els if e isa GraphicsPolyline]) == 1

            # The four value transforms.
            raw_top = _chart_y_max(Chart("h", [ChartHistogramSeries("a", edges, values)]))
            @test 12.0 <= raw_top <= 15.0                 # the tallest bin, plus margin
            cum = Chart("h", [ChartHistogramSeries("a", edges, values; cumulative=true)])
            @test _chart_y_max(cum) > 4 * raw_top         # a running sum reaches the total
            cdf = Chart("h", [ChartHistogramSeries("a", edges, values;
                                                   cumulative=true, density=true)])
            @test _chart_y_max(cdf) ≈ 1.0 atol=0.2        # a CDF reaches 1
            pdf = Chart("h", [ChartHistogramSeries("a", edges, values; density=true)])
            @test _chart_y_max(pdf) < 1.0                 # a density over unit-wide bins

            # Overflow cells appear only when asked for.
            without = length(_series_elements(_chart_canvas(
                Chart("h", [ChartHistogramSeries("a", edges, values; underflows=4.0, overflows=3.0)]))))
            with = length(_series_elements(_chart_canvas(
                Chart("h", [ChartHistogramSeries("a", edges, values;
                                                 underflows=4.0, overflows=3.0,
                                                 show_overflow=true)]))))
            @test with == without + 2

            # Binning a raw column.
            binned = ChartHistogramSeries("a", randn(5_000); nbins=25)
            @test length(binned.binedges) == 26 && length(binned.binvalues) == 25
            @test sum(binned.binvalues) == 5_000
        end

        @testset "scatter" begin
            n = 500
            c = Chart("s", [ChartScatterSeries("a", collect(1.0:n), collect(1.0:n))])
            els = _series_elements(_chart_canvas(c))
            @test _count_kind(els, GraphicsCircle) > 0
            # Markers are deduplicated per pixel, so overlapping samples do not
            # each cost an element.
            dup = Chart("s", [ChartScatterSeries("a", fill(1.0, n), fill(1.0, n))])
            @test _count_kind(_series_elements(_chart_canvas(dup)), GraphicsCircle) == 1

            # Marker shapes carry over from line series.
            c = Chart("s", [ChartScatterSeries("a", collect(1.0:10.0), collect(1.0:10.0);
                                               symbol=:square)])
            @test _count_kind(_series_elements(_chart_canvas(c)), GraphicsRect) == 10
        end

        @testset "intervals" begin
            x = [0.1, 0.5, 1.0]
            y = [0.08, 0.18, 0.14]
            lower, upper = y .- 0.01, [0.09, 0.30, 0.15]
            # A whisker is a stem with two caps at each point.
            c = Chart("s", [ChartLineSeries("a", x, y; lower, upper)])
            els = _series_elements(_chart_canvas(c))
            @test _count_kind(els, GraphicsLine) == 3 * 3
            @test _count_kind(els, GraphicsPolyline) == 1
            # The y axis reaches the highest upper bound.
            @test _chart_y_max(c) >= 0.30
            # A band is one polygon under the line, and no stem.
            c = Chart("s", [ChartLineSeries("a", x, y; lower, upper, interval_style = :band)])
            els = _series_elements(_chart_canvas(c))
            @test _count_kind(els, GraphicsPolygon) == 1 && _count_kind(els, GraphicsLine) == 0
            @test findfirst(e -> e isa GraphicsPolygon, els) < findfirst(e -> e isa GraphicsPolyline, els)
            @test_throws ArgumentError ChartLineSeries("a", x, y; interval_style = :cloud)
            # A value with no interval, as NaN, draws none.
            c = Chart("s", [ChartScatterSeries("a", x, y; lower = [NaN, 0.17, 0.13], upper = [NaN, 0.19, 0.15])])
            @test _count_kind(_series_elements(_chart_canvas(c)), GraphicsLine) == 2 * 3
            # A chart file keeps the intervals.
            series = ChartLineSeries("a", x, y; lower, upper, interval_style = :band)
            loaded = parse_pred_text(print_pred_text(series))
            @test (loaded.lower, loaded.upper, loaded.interval_style) == (lower, upper, :band)
        end

        @testset "strips" begin
            states = ["IDLE", "BUSY", "DONE"]
            t = collect(0.0:1.0:10.0)
            codes = [1, 1, 2, 2, 2, 3, 1, 2, 3, 3, 1]
            mk(; kw...) = Chart("m", [ChartStripSeries("a", t, codes; states=states, kw...)])

            # One rect per run of equal values, not one per sample.
            els = _series_elements(_chart_canvas(mk()))
            rects = filter(e -> e isa GraphicsRect, els)
            @test length(rects) == 7
            # The band is a single row, so every segment shares its top and height.
            @test length(unique(r.y for r in rects)) == 1
            @test length(unique(r.h for r in rects)) == 1
            # The segments tile left to right without gaps or overlaps.
            @test issorted([r.x for r in rects])
            @test all(k -> rects[k].x + rects[k].w == rects[k+1].x, 1:length(rects)-1)
            # Equal states take equal colours, distinct states distinct ones.
            @test rects[1].color == rects[4].color   # both IDLE
            @test rects[1].color != rects[2].color

            # Names are drawn inside the segments that can hold them.
            texts = [e.text for e in els if e isa GraphicsText]
            @test "IDLE" in texts && "BUSY" in texts
            @test isempty([e for e in _series_elements(_chart_canvas(mk(; show_labels=false)))
                           if e isa GraphicsText])

            # Edges are opt-in, as they are in OMNeT++.
            @test all(r -> r.border_width == 0, rects)
            edged = filter(e -> e isa GraphicsRect,
                           _series_elements(_chart_canvas(mk(; draw_edges=true))))
            @test all(r -> r.border_width == 1, edged)

            # A per-state override replaces what the cycle would have given.
            own = filter(e -> e isa GraphicsRect,
                         _series_elements(_chart_canvas(
                             mk(; state_colors=[color_solarized_red, color_solarized_green,
                                                color_solarized_blue]))))
            @test own[1].color == color_solarized_red
            @test own[2].color == color_solarized_green

            # A code the table does not reach still draws, and names itself.
            short = Chart("m", [ChartStripSeries("a", t, codes; states=["ONLY"])])
            @test !isempty(filter(e -> e isa GraphicsRect, _series_elements(_chart_canvas(short))))
            @test ChartModule.strip_state_name(short.series[1], 3) == "3"
            @test ChartModule.strip_state_name(short.series[1], 1) == "ONLY"

            # A column of names pools into codes and a table, in order of first
            # appearance.
            pooled = ChartStripSeries("a", t, ["on", "on", "off", "on", "off",
                                               "on", "off", "on", "off", "on", "off"])
            @test pooled.states == ["on", "off"]
            @test pooled.values[1] == 1 && pooled.values[3] == 2

            # Rows: the first strip in the list is on top, and the window spans
            # them all. `_data_bounds` owns the extent, so `resolve_view` — which
            # the gesture readers use too — agrees with what is drawn.
            three = Chart("m", [ChartStripSeries("a", t, codes; states=states),
                                ChartStripSeries("b", t, codes; states=states),
                                ChartStripSeries("c", t, codes; states=states)])
            g = _chart_layout(three)
            @test g.strip_count == 3
            @test g.strip_rows == Dict(1 => 3, 2 => 2, 3 => 1)
            view = resolve_view(ChartPlot(three))
            @test view.y_min < 0.6 && view.y_max > 3.4
            bands = [ChartModule._strip_band(g, i) for i in 1:3]
            @test issorted([b[1] for b in bands])          # series 1 highest on screen
            @test all(k -> bands[k][2] < bands[k+1][1], 1:2)   # and they do not overlap

            # The y axis carries the series labels, and drops the gridlines that
            # would only underline the bands.
            @test g.strip_only
            @test g.ylabels == ["a", "b", "c"]
            # The x gridlines stay; only the horizontal ones through the rows go.
            frame = _chart_canvas(three).elements
            dashed = [e for e in frame if e isa GraphicsLine && e.dash !== nothing]
            @test !isempty(dashed)
            @test all(e -> e.x1 == e.x2, dashed)

            # One non-strip series and the numeric y axis is back, untouched.
            mixed = Chart("m", [ChartLineSeries("v", t, t), ChartStripSeries("a", t, codes)])
            gm = _chart_layout(mixed)
            @test !gm.strip_only
            @test all(l -> tryparse(Float64, l) !== nothing, gm.ylabels)
            # A hidden strip gives up its row.
            hidden = Chart("m", [ChartStripSeries("a", t, codes; visible=false),
                                 ChartStripSeries("b", t, codes)])
            gh = _chart_layout(hidden)
            @test gh.strip_count == 1 && gh.strip_rows == Dict(2 => 1)

            @test get_chart_series_family(three.series[1]) === :xy
        end

        @testset "strip samples" begin
            states = ["IDLE", "BUSY", "DONE"]
            t = collect(0.0:1.0:10.0)
            codes = [1, 1, 2, 2, 2, 3, 1, 2, 3, 3, 1]
            chart = Chart("m", [ChartStripSeries("a", t, codes; states=states)])
            g = _chart_layout(chart)
            at(v) = round(Int, ChartModule.to_pixel(g.xs, v))
            band = ChartModule._strip_band(g, 1)
            row = (band[1] + band[2]) ÷ 2

            # A sample evaluates to its extent in the data and its state's name.
            @test get_chart_sample(chart.series[1], 3) == (2.0, 3.0, "BUSY")
            @test get_chart_sample(chart.series[1], 12) === nothing
            # The last segment reports the data end, not the view edge: a
            # reference must not evaluate differently as someone zooms.
            @test get_chart_sample(chart.series[1], 11) == (10.0, 10.0, "IDLE")

            # A click picks the segment holding at that time, by raw index.
            @test ChartModule._sample_hit(g, at(2.5), row) == (1, 3)
            @test ChartModule._sample_hit(g, at(0.5), row) == (1, 1)
            # Drawn past the last sample, so clickable there too.
            @test ChartModule._sample_hit(g, at(10.1), row) == (1, 11)
            # Before the first sample nothing is drawn: that means the series.
            @test ChartModule._sample_hit(g, at(-0.2), row) === nothing
            @test ChartModule._series_hit(g, at(-0.2), row) == 1

            # An explicit end closes the strip early, and the empty band past it
            # means the series rather than its last sample.
            pair = Chart("m", [ChartStripSeries("long", collect(0.0:1.0:20.0),
                                                [mod1(i, 3) for i in 1:21]; states=states),
                               ChartStripSeries("short", t, codes; states=states, x_end=10.0)])
            gp = _chart_layout(pair)
            bandp = ChartModule._strip_band(gp, 2)
            rowp = (bandp[1] + bandp[2]) ÷ 2
            atp(v) = round(Int, ChartModule.to_pixel(gp.xs, v))
            @test ChartModule._sample_hit(gp, atp(15.0), rowp) === nothing
            @test ChartModule._series_hit(gp, atp(15.0), rowp) == 2
            @test ChartModule._sample_hit(gp, atp(9.5), rowp) == (2, 10)

            # A click round-trips through both stages to a chart-rooted sample
            # reference: stage 1 peels its own step off on the way back.
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            gg = iomap.step_iomaps[2][].geometry
            band2 = ChartModule._strip_band(gg, 1)
            op = read_intent(proj, nothing, Intent(MouseClick(:left,
                                        round(Int, ChartModule.to_pixel(gg.xs, 2.5)),
                                        (band2[1] + band2[2]) ÷ 2; time = 0.0)), iomap).operation
            @test op isa ReplaceSelectionOperation
            chart.selection = op.path
            @test get_selected_sample(chart) == (1, 3)
            # A sample still counts as its series for everything coarser.
            @test get_selected_series_index(chart) == 1
            @test evaluate_reference(chart, op.path) == (2.0, 3.0, "BUSY")
            chart.selection = nothing

            # The selected segment is outlined where it is drawn.
            chart.selection = make_chart_sample_reference(chart, 1, 3)
            els = _series_elements(_chart_canvas(chart))
            @test count(e -> e isa GraphicsLine, els) >= 4
            # Hiding the series after selecting a sample draws nothing rather
            # than failing to look its row up.
            chart.series[1].visible = false
            @test _chart_canvas(chart) isa GraphicsCanvas
            chart.series[1].visible = true
            chart.selection = nothing

            # A point within tolerance beats band containment on a mixed chart.
            lt = collect(0.0:0.5:10.0)
            mixed = Chart("m", [ChartLineSeries("v", lt, fill(5.0, length(lt))),
                                ChartStripSeries("a", t, codes; states=states)])
            gm = _chart_layout(mixed)
            pts = _line_points_of(gm, 1)
            @test ChartModule._sample_hit(gm, pts[5][1] + gm.plot_x,
                                                        pts[5][2] + gm.plot_y)[1] == 1

            # The readout names the state under the pointer instead of reading
            # the row number back as a value.
            @test occursin("BUSY", ChartModule._strip_readout(g, 2.5, row))
            @test occursin("a", ChartModule._strip_readout(g, 2.5, row))
            @test ChartModule._strip_readout(g, 2.5, g.plot_y + 1) === nothing
        end

        @testset "strip legend" begin
            states = ["IDLE", "BUSY", "DONE"]
            t = collect(0.0:1.0:10.0)
            codes = [1, 1, 2, 2, 2, 3, 1, 2, 3, 3, 1]
            chart = Chart("m", [ChartStripSeries("a", t, codes; states=states),
                                ChartStripSeries("b", t, codes; states=states),
                                ChartStripSeries("c", t, codes; states=["ON", "OFF", "END"])])
            items = _chart_layout(chart).legend.items

            # A strip's own entry takes a neutral swatch: the band is many
            # colours and any one of them would misname the rest.
            own = filter(it -> it[1] != 0, items)
            @test [it[2] for it in own] == ["a", "b", "c"]
            @test all(it -> it[3] == get_theme_value(ChartTheme(), :strip_swatch), own)
            # ...and specifically not the colour the series cycle would give it.
            @test own[1][3] != get_series_color(nothing, 1, get_theme_defaults(ChartTheme).series_colors)

            # The states are listed instead, in their own colours, and two
            # strips sharing a table share the entries rather than repeating.
            values = filter(it -> it[1] == 0, items)
            @test [it[2] for it in values] == ["IDLE", "BUSY", "DONE", "ON", "OFF", "END"]
            # Series first, then the states — not each strip's states after it,
            # which would read as though a shared table belonged to the first.
            @test [it[1] != 0 for it in items] ==
                  [true, true, true, false, false, false, false, false, false]
            @test values[1][3] == get_series_color(nothing, 1, get_theme_defaults(ChartTheme).series_colors)
            @test values[1][3] != values[2][3]
            # Colour follows the code, so the first state of each table shares
            # one — which is exactly why a table of its own wants state_colors.
            @test values[1][3] == values[4][3]

            # A state entry fades only when no shown strip draws that state:
            # `a` and `b` share their states, and `c` has states of its own.
            shown_of(name) = only(it[4] for it in _chart_layout(chart).legend.items if it[2] == name)
            chart.series[1].visible = false
            @test !shown_of("a") && shown_of("b")
            @test shown_of("IDLE") && shown_of("BUSY") && shown_of("DONE")
            chart.series[2].visible = false
            @test !shown_of("IDLE") && !shown_of("BUSY") && !shown_of("DONE")
            @test shown_of("c") && shown_of("ON") && shown_of("OFF") && shown_of("END")
            # The entries keep their places while the strips are hidden.
            @test [it[2] for it in _chart_layout(chart).legend.items] == [it[2] for it in items]
            chart.series[1].visible = true
            chart.series[2].visible = true

            # A per-state override reaches the legend too.
            recolored = Chart("m", [ChartStripSeries("a", t, codes; states=states,
                                                     state_colors=[color_solarized_violet,
                                                                   color_solarized_cyan,
                                                                   color_solarized_magenta])])
            rv = filter(it -> it[1] == 0, _chart_layout(recolored).legend.items)
            @test rv[1][3] == color_solarized_violet

            # A strip with no state table has no vocabulary to list, and still
            # takes the neutral swatch.
            bare = Chart("m", [ChartStripSeries("a", t, codes)])
            bare_items = _chart_layout(bare).legend.items
            @test length(bare_items) == 1
            @test bare_items[1][3] == get_theme_value(ChartTheme(), :strip_swatch)

            # A state entry names no series, so it neither toggles nor hovers —
            # a click on one means the legend, the way empty space in the box
            # already does. The strip's own row still toggles.
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plan = iomap.step_iomaps[2][].geometry.legend
            rects = get_legend_item_rects(plan)
            series_row = first(r for r in rects if r[1] != 0)
            value_row = first(r for r in rects if r[1] == 0)

            op = read_intent(proj, nothing, Intent(MouseClick(:left, value_row[2] + 2, value_row[3] + value_row[5] ÷ 2; time = 0.0)), iomap).operation
            @test op isa ReplaceSelectionOperation
            @test is_reference_equal(strip_reference_types(op.path),
                                     strip_reference_types(@reference ::Chart.legend::ChartLegend))
            # Hovering one still moves the crosshair — an inside legend sits over
            # the plot — but it names no series, so nothing gets veiled. A move
            # writes only the cursor here; the mouse target that the veil reads
            # is written by the editor at its root, so this forces it to what
            # that point maps to and checks that it names no series.
            plot = iomap.step_iomaps[1][].output
            stage = iomap.step_iomaps[2][]
            hover = read_intent(proj, nothing, Intent(MouseMove(value_row[2] + 2, value_row[3] + value_row[5] ÷ 2,
                                          MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation
            hover === nothing || evaluate_operation(nothing, hover)
            target = map_reference_backward(stage.projection, stage,
                PointReferenceStep(value_row[2] + 2, value_row[3] + value_row[5] ÷ 2))
            getfield(plot, :mouse_target)[] = target
            @test ChartModule._reference_series_index(chart, get_mouse_target(plot)) == 0

            op = read_intent(proj, nothing, Intent(MouseClick(:left, series_row[2] + 2, series_row[3] + series_row[5] ÷ 2; time = 0.0)), iomap).operation
            @test op isa ReplaceReferencedValueOperation
            @test op.value == false

            # Every other series kind keeps its own colour, unchanged.
            line = Chart("m", [ChartLineSeries("v", t, t)])
            line_items = _chart_layout(line).legend.items
            @test length(line_items) == 1
            @test line_items[1][3] == get_series_color(nothing, 1, get_theme_defaults(ChartTheme).series_colors)
        end

        @testset "strip reactivity" begin
            states = ["IDLE", "BUSY"]
            t = collect(0.0:1.0:10.0)
            chart = Chart("m", [ChartStripSeries("a", t, fill(1, 11); states=states)])
            iomap = _chart_iomap(chart)
            before = length(filter(e -> e isa GraphicsRect,
                                   _series_elements(iomap.output)))
            @test before == 1
            # Replacing the column repaints from the same projection output.
            # The spans live on the layout, so this is also what proves the
            # layout re-derives: strips contribute no y bounds, so `values` is
            # read nowhere else in it.
            chart.series[1].values = [1, 1, 2, 2, 1, 1, 2, 2, 1, 1, 2]
            after = length(filter(e -> e isa GraphicsRect, _series_elements(iomap.output)))
            @test after > before
            # And again, so a second write is not serving the first one's spans.
            chart.series[1].values = [1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1]
            @test length(filter(e -> e isa GraphicsRect, _series_elements(iomap.output))) == 11
        end

        @testset "matrices" begin
            rows = ["a", "b", "c"]
            values = Any[Any[1.0, 2.0, nothing, 8.0],
                         Any[nothing, 4.0, 4.0, 4.0],
                         Any[0.5, missing, NaN, 3.0]]
            categories = ["w", "x", "y", "z"]
            mk(; kw...) = Chart("m", [ChartMatrixSeries("count", rows, values; kw...)];
                                x_axis = ChartCategoryAxis(categories = categories))
            # The shade of the block that shows the cell at `row`, `column`.
            function level(g, row, column)
                shape = g.matrix_shape
                rg = only(group for group in shape.row_groups if group[1] <= row <= group[2])
                cg = only(group for group in shape.column_groups if group[1] <= column <= group[2])
                only(block[5] for block in shape.blocks if block[1] == cg[3] && block[2] == rg[3])
            end

            chart = mk()
            @test get_chart_series_family(chart.series[1]) === :category
            # The cells fill the plot, as the slots of a category axis do.
            view = resolve_view(ChartPlot(chart))
            @test (view.x_min, view.x_max, view.y_min, view.y_max) == (0.5, 4.5, 0.5, 3.5)

            # One rectangle for each cell with a value: `nothing`, `missing` and
            # NaN are empty cells. Large cells keep a gap between them.
            g = _chart_layout(chart)
            @test g.matrix_only && g.matrix[1] == 1
            @test length(g.matrix_shape.blocks) == 8
            @test g.matrix_shape.gap
            rects = filter(e -> e isa GraphicsRect, _series_elements(_chart_canvas(chart)))
            @test length(rects) == 8
            # The cells fill the plot, so the legend goes below it and covers no cell.
            @test g.legend.position === :below
            @test g.legend.y >= g.plot_y + g.plot_h

            # Long names of the rows leave the plot narrow: the names of the columns are
            # thinned for the width of the plot, so no two of them overlap.
            wide = Chart("m", [ChartMatrixSeries("count", ["a long name of a row, $k" ^ 3 for k in 1:3],
                                                 [Any[Float64(c) for c in 1:40] for _ in 1:3])];
                         x_axis = ChartCategoryAxis(categories = ["group of scalars $c" for c in 1:40]))
            gw = _chart_layout(wide)
            @test gw.plot_w < 500
            places = [ChartModule.to_pixel(gw.xs, tick) for tick in gw.xticks]
            @test length(places) >= 2
            @test all(places[i + 1] - places[i] >= (gw.xsizes[i].width + gw.xsizes[i + 1].width) / 2
                      for i in 1:length(places) - 1)

            # The y axis names the rows, the first on top, with no horizontal grid lines.
            @test g.ylabels == rows
            @test g.yticks == [3.0, 2.0, 1.0]
            frame = _chart_canvas(chart).elements
            @test all(e -> e.y1 != e.y2,
                      [e for e in frame if e isa GraphicsLine && e.dash !== nothing])

            # The shade grows with the value: 8 is the darkest, 0.5 the lightest,
            # and equal values take one shade.
            @test level(g, 1, 4) == 8 && level(g, 3, 1) == 1
            @test level(g, 2, 2) == level(g, 2, 3) == level(g, 2, 4)
            @test level(g, 1, 1) < level(g, 2, 2) < level(g, 1, 4)
            # `min` and `max` fix the range; `log` shades by the logarithm.
            @test level(_chart_layout(mk(; min = 0.0, max = 16.0)), 1, 4) == 5
            @test level(_chart_layout(mk(; log = true)), 2, 2) == 7

            # A label shows inside its cell when it fits.
            labels = [["1", "2", "", "8"], ["", "4", "4", "4"], ["½", "", "", "3"]]
            texts = [e.text for e in _series_elements(_chart_canvas(mk(; labels))) if e isa GraphicsText]
            @test "8" in texts && "½" in texts
            @test isempty([e for e in _series_elements(_chart_canvas(mk(; labels, show_labels = false)))
                           if e isa GraphicsText])
            # An `AbstractMatrix` becomes one vector for each row.
            @test ChartMatrixSeries("m", ["a", "b"], [1 2; 3 4]).values == [[1, 2], [3, 4]]

            # The legend names the value of the lightest and of the darkest shade.
            legend = [item[2] for item in ChartModule._legend_items(chart, g.theme_values)]
            @test legend == ["count", ChartModule.format_tick(0.5), ChartModule.format_tick(8.0)]
            # The two values fade with the matrix when it is hidden.
            @test all(item -> item[4], ChartModule._legend_items(chart, g.theme_values))
            chart.series[1].visible = false
            @test !any(item -> item[4], ChartModule._legend_items(chart, g.theme_values))
            chart.series[1].visible = true

            # A cell is a sample: `(row, column, value)`, its index counted down the
            # rows first. An empty cell is no sample.
            @test get_chart_sample(chart.series[1], 8) == (2, 3, 4.0)
            @test get_chart_sample(chart.series[1], 7) === nothing
            at(column, row) = (round(Int, ChartModule.to_pixel(g.xs, Float64(column))),
                               round(Int, ChartModule.to_pixel(g.ys, Float64(length(rows) - row + 1))))
            @test ChartModule._sample_hit(g, at(3, 2)...) == (1, 8)
            @test ChartModule._sample_hit(g, at(3, 1)...) === nothing
            readout = ChartModule._format_matrix_readout(g, at(3, 2)...)
            @test occursin("b", readout) && occursin("y", readout) && occursin("4", readout)

            # A click round-trips to a chart-rooted sample reference.
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            gg = iomap.step_iomaps[2][].geometry
            op = read_intent(proj, nothing, Intent(MouseClick(:left, round(Int, ChartModule.to_pixel(gg.xs, 3.0)),
                                        round(Int, ChartModule.to_pixel(gg.ys, 2.0)); time = 0.0)), iomap).operation
            @test op isa ReplaceSelectionOperation
            chart.selection = op.path
            @test get_selected_sample(chart) == (1, 8)
            @test evaluate_reference(chart, op.path) == (2, 3, 4.0)
            # The selected cell is outlined.
            chart.selection = make_chart_sample_reference(chart, 1, 8)
            @test count(e -> e isa GraphicsLine, _series_elements(_chart_canvas(chart))) >= 4
            chart.selection = nothing

            # A matrix larger than the plot folds into blocks of a few pixels,
            # which show the greatest value of the block, with no gap.
            big = Chart("m", [ChartMatrixSeries("v", ["r$i" for i in 1:300],
                                                [Float64[i + j for j in 1:300] for i in 1:300])];
                        x_axis = ChartCategoryAxis(categories = ["c$j" for j in 1:300]))
            gb = _chart_layout(big; width = 400, height = 300)
            @test !gb.matrix_shape.gap
            @test length(gb.matrix_shape.blocks) <= (gb.plot_w ÷ 3 + 1) * (gb.plot_h ÷ 3 + 1)
            @test length(gb.ylabels) < 300

            # A chart file keeps the matrix, with `nothing` for an empty cell.
            saved = ChartMatrixSeries("count", rows, Any[Any[1.0, nothing], Any[nothing, 2.0]];
                                      labels = [["1", ""], ["", "2"]], log = true)
            loaded = parse_pred_text(print_pred_text(saved))
            @test loaded.values == Any[Any[1.0, nothing], Any[nothing, 2.0]]
            @test (loaded.labels, loaded.log) == ([["1", ""], ["", "2"]], true)
        end

        @testset "links" begin
            x = [1.0, 2.0, 3.0]
            y = [20.0, 30.0, 10.0]
            links = Any["file:///tmp/one.pred", "git+file:///tmp/project#3fa2c1d", nothing]
            chart = Chart("s", [ChartScatterSeries("p", x, y; links)])
            # A sample has the link of its place, and no link past the end or in a
            # series with none.
            @test find_chart_sample_link(chart.series[1], 1) == "file:///tmp/one.pred"
            @test find_chart_sample_link(chart.series[1], 3) === nothing
            @test find_chart_sample_link(chart.series[1], 4) === nothing
            @test find_chart_sample_link(ChartScatterSeries("p", x, y), 1) === nothing
            @test find_chart_sample_link(ChartLineSeries("l", x, y; links), 2) == "git+file:///tmp/project#3fa2c1d"
            @test find_chart_sample_link(ChartStripSeries("s", x, [1, 2, 1]; links), 1) == "file:///tmp/one.pred"
            # The links of a matrix are rows, as its values are; a cell counts down
            # the rows first.
            matrix = ChartMatrixSeries("m", ["a", "b"], Any[Any[1, 2], Any[3, 4]];
                                       links = Any[Any["file:///a", nothing], Any[nothing, "file:///b"]])
            @test find_chart_sample_link(matrix, 1) == "file:///a"
            @test find_chart_sample_link(matrix, 4) == "file:///b"
            @test find_chart_sample_link(matrix, 3) === nothing

            # Ctrl and a click on a point with a link follow it here, and Ctrl+Shift
            # opens it in a new tab, with the open of a Markdown link. A plain click
            # selects the point, and so does Ctrl and a click on a point with no link.
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            g = iomap.step_iomaps[2][].geometry
            at(k) = (round(Int, ChartModule.to_pixel(g.xs, x[k])), round(Int, ChartModule.to_pixel(g.ys, y[k])))
            click(k, modifiers) = read_intent(proj, nothing, Intent(MouseClick(:left, at(k)..., modifiers; time = 0.0)), iomap).operation
            op = click(1, ModifierKeys(; ctrl = true))
            @test op isa OpenPageOperation
            @test (op.document, op.target, op.place) == (nothing, "file:///tmp/one.pred", :here)
            @test click(1, ModifierKeys(; ctrl = true, shift = true)).place === :new_tab
            @test click(1, no_modifier) isa ReplaceSelectionOperation
            @test click(3, ModifierKeys(; ctrl = true)) isa ReplaceSelectionOperation

            # A cell of a matrix follows its link too, and the readout names it.
            cells = Chart("m", [matrix]; x_axis = ChartCategoryAxis(categories = ["w", "x"]))
            mproj = _chart_projection()
            miomap = print_document(mproj, _chart_widgets(), cells, PrinterContext())
            gm = miomap.step_iomaps[2][].geometry
            cell(column, row) = (round(Int, ChartModule.to_pixel(gm.xs, Float64(column))),
                                 round(Int, ChartModule.to_pixel(gm.ys, Float64(3 - row))))
            mop = read_intent(mproj, nothing, Intent(MouseClick(:left, cell(2, 2)..., ModifierKeys(; ctrl = true); time = 0.0)), miomap).operation
            @test mop isa OpenPageOperation && mop.target == "file:///b"
            @test occursin("link: file:///b", ChartModule._format_matrix_readout(gm, cell(2, 2)...))
            # A strip names the link of the segment under the pointer.
            strip = Chart("s", [ChartStripSeries("s", x, [1, 2, 1]; links, x_end = 4.0)])
            gs = _chart_layout(strip)
            band = ChartModule._strip_band(gs, 1)
            @test occursin("link: file:///tmp/one.pred", ChartModule._strip_readout(gs, 1.5, (band[1] + band[2]) ÷ 2))

            # A chart file keeps the links.
            loaded = parse_pred_text(print_pred_text(chart.series[1]))
            @test loaded.links == links
            @test parse_pred_text(print_pred_text(matrix)).links == matrix.links
        end

        @testset "a chart file writes an equal colour inline at each place" begin
            x = collect(0.0:1.0:3.0)
            green = StyleColor(0.1, 0.6, 0.2, 1.0)
            red = StyleColor(0.8, 0.1, 0.1, 1.0)
            first_series = ChartStripSeries("a", x, [1, 2, 1, 2]; states = ["ON", "OFF"],
                                            state_colors = [green, red])
            second_series = ChartStripSeries("b", x, [1, 2, 1, 2]; states = ["ON", "OFF"],
                                             state_colors = [green, green])
            chart = Chart("c", [first_series, second_series])
            directory = mktempdir()
            try
                path = joinpath(directory, "chart.pred")
                write_document_file!(chart, path)
                @test !occursin("node(", read(path, String))
                loaded = read_document_file(path)
                colors = [loaded.series[1].state_colors[1], loaded.series[1].state_colors[2],
                          loaded.series[2].state_colors[1], loaded.series[2].state_colors[2]]
                @test all(color -> color isa StyleColor, colors)
                @test colors == [green, red, green, green]
            finally
                rm(directory; recursive = true, force = true)
            end
        end

        @testset "line style" begin
            x = collect(0.0:1.0:10.0)
            mk(style) = Chart("s", [ChartLineSeries("a", x, x; line_style=style)])
            solid = first(e for e in _series_elements(_chart_canvas(mk(:solid)))
                          if e isa GraphicsPolyline)
            @test solid.dash === nothing
            for style in (:dotted, :dashed)
                pl = first(e for e in _series_elements(_chart_canvas(mk(style)))
                           if e isa GraphicsPolyline)
                @test pl.dash isa Tuple && pl.dash[1] > 0 && pl.dash[2] > 0
            end
            @test first(e for e in _series_elements(_chart_canvas(mk(:dotted)))
                        if e isa GraphicsPolyline).dash !=
                  first(e for e in _series_elements(_chart_canvas(mk(:dashed)))
                        if e isa GraphicsPolyline).dash
        end

        @testset "legend" begin
            c = _line_chart()
            canvas = _chart_canvas(c)
            labels = [String(e.text) for e in collect(canvas.elements) if e isa GraphicsText]
            @test "sin" in labels && "cos" in labels

            # Hiding the legend removes its items but nothing else.
            c.legend.visible = false
            labels = [String(e.text) for e in collect(_chart_canvas(c).elements) if e isa GraphicsText]
            @test !("sin" in labels)
            @test "Signal" in labels

            # An outside legend takes space from the plot; an inside one overlays.
            inside_w = Int(_viewport_of(_chart_canvas(_line_chart())).w)
            right = _line_chart(); right.legend.position = :right
            @test Int(_viewport_of(_chart_canvas(right)).w) < inside_w
            below = _line_chart(); below.legend.position = :below
            @test Int(_viewport_of(_chart_canvas(below)).h) <
                  Int(_viewport_of(_chart_canvas(_line_chart())).h)
            # A legend below starts under the labels of the x axis and ends over its title.
            gb = _chart_layout(below)
            @test !isempty(gb.xlabels)
            @test gb.legend.y >= gb.plot_y + gb.plot_h + gb.label_h
            @test gb.legend.y + gb.legend.box_h <= gb.h - gb.x_title_h

            # Anchors move the box without resizing it.
            boxes = map((:northwest, :northeast, :southeast)) do anchor
                ch = _line_chart(); ch.legend.anchor = anchor
                plan = _chart_iomap(ch).step_iomaps[2][].geometry.legend
                (plan.x, plan.y, plan.box_w, plan.box_h)
            end
            @test allunique([(b[1], b[2]) for b in boxes])
            @test all(b -> (b[3], b[4]) == (boxes[1][3], boxes[1][4]), boxes)

            # Sorting reorders the items without touching the series list.
            sorted = _line_chart(); sorted.legend.sort = true
            plan = _chart_iomap(sorted).step_iomaps[2][].geometry.legend
            @test [it[2] for it in plan.items] == ["cos", "sin"]
            @test String(sorted.series[1].label) == "sin"

            # Everything that does not fit is accounted for rather than dropped.
            many = Chart("many",
                [ChartLineSeries("series number \$i", [0.0, 1.0], [0.0, 1.0]) for i in 1:60];
                legend=ChartLegend(; position=:right))
            labels = [String(e.text) for e in collect(_chart_canvas(many).elements)
                      if e isa GraphicsText]
            @test any(l -> occursin("more", l), labels)
        end

        @testset "legend interaction" begin
            chart = _line_chart()
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            plan = iomap.step_iomaps[2][].geometry.legend
            index, ix, iy, iw, ih = first(get_legend_item_rects(plan))

            # Clicking a legend item hides the series it stands for.
            op = read_intent(proj, nothing, Intent(MouseClick(:left, ix + 2, iy + ih ÷ 2; time = 0.0)), iomap).operation
            @test op isa ReplaceReferencedValueOperation
            @test op.document === chart.series[index]
            @test op.value == false

            # A move over the legend item writes the cursor; the mouse target
            # that drives the veil is written by the editor at its root, so this
            # sets it directly to the series the item stands for and checks that
            # the frame veils the others.
            op = read_intent(proj, nothing, Intent(MouseMove(ix + 2, iy + ih ÷ 2, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation
            @test op !== nothing
            evaluate_operation(nothing, op)
            @test plot.cursor !== nothing
            getfield(plot, :mouse_target)[] = get_chart_series_reference(index, plot)
            veiled = [e for e in _series_elements(iomap.output) if e isa GraphicsPolyline]
            @test veiled[1].color.alpha != veiled[2].color.alpha

            # A move off the plot, as the move to (-1, -1) that the pointer
            # leaving gives, clears the cursor.
            op = read_intent(proj, nothing, Intent(MouseMove(-1, -1, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation
            @test op !== nothing
            evaluate_operation(nothing, op)
            @test plot.cursor === nothing
        end

        @testset "a hidden series stays in the legend, faded" begin
            swatch_width = get_theme_defaults(ChartTheme).swatch
            hidden_alpha = get_theme_defaults(ChartTheme).hidden_alpha
            # The label and the swatch that the legend draws in the entry `rect`.
            function entry_elements(canvas, rect)
                _, x, y, w, h = rect
                inside(e) = x <= Int(e.x) < x + w && y <= Int(e.y) < y + h
                elements = collect(canvas.elements)
                (first(e for e in elements if e isa GraphicsText && inside(e)),
                 first(e for e in elements if e isa GraphicsRect && inside(e) && Int(e.w) == swatch_width))
            end
            chart = _line_chart()
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plan() = iomap.step_iomaps[2][].geometry.legend
            polylines() = [e for e in _series_elements(iomap.output) if e isa GraphicsPolyline]
            rects = get_legend_item_rects(plan())
            @test [r[1] for r in rects] == [1, 2]
            label, swatch = entry_elements(iomap.output, rects[2])
            @test String(label.text) == "cos"
            label_alpha, swatch_alpha = label.color.alpha, swatch.color.alpha
            @test length(polylines()) == 2

            # A click on "cos" hides its line. Its entry stays at the same place, faded.
            _, ix, iy, iw, ih = rects[2]
            click = MouseClick(:left, ix + 2, iy + ih ÷ 2; time = 0.0)
            op = read_intent(proj, nothing, Intent(click), iomap).operation
            @test op isa ReplaceReferencedValueOperation && op.value == false
            evaluate_operation(nothing, op)
            @test !chart.series[2].visible
            @test length(polylines()) == 1
            @test get_legend_item_rects(plan()) == rects
            label, swatch = entry_elements(iomap.output, rects[2])
            @test String(label.text) == "cos"
            @test label.color.alpha ≈ label_alpha * hidden_alpha
            @test swatch.color.alpha ≈ swatch_alpha * hidden_alpha
            # The entry of the shown series keeps its full strength.
            label, swatch = entry_elements(iomap.output, rects[1])
            @test String(label.text) == "sin"
            @test label.color.alpha ≈ label_alpha
            @test swatch.color.alpha ≈ swatch_alpha

            # The pointer on the faded entry gives it the hover fill, and veils no
            # line, because the hidden series draws nothing. The editor writes the
            # mouse target at its root, so the test sets it.
            plot = iomap.step_iomaps[1][].output
            line_alpha = only(polylines()).color.alpha
            hover_fill = iomap.step_iomaps[2][].geometry.theme_values.hover_fill
            _, hx, hy, hw, hh = rects[2]
            getfield(plot, :mouse_target)[] = get_chart_series_reference(2, plot)
            @test any(e -> e isa GraphicsRect && e.color == hover_fill && Int(e.y) == hy &&
                           Int(e.x) <= hx && Int(e.x) + Int(e.w) >= hx + hw,
                      collect(iomap.output.elements))
            @test only(polylines()).color.alpha ≈ line_alpha
            getfield(plot, :mouse_target)[] = nothing

            # A second click at the same point shows the line again.
            op = read_intent(proj, nothing, Intent(click), iomap).operation
            @test op isa ReplaceReferencedValueOperation && op.value == true
            evaluate_operation(nothing, op)
            @test length(polylines()) == 2
            label, swatch = entry_elements(iomap.output, rects[2])
            @test label.color.alpha ≈ label_alpha
            @test swatch.color.alpha ≈ swatch_alpha
            # The pointer on a shown series still veils the other one.
            getfield(plot, :mouse_target)[] = get_chart_series_reference(2, plot)
            veil_alpha = iomap.step_iomaps[2][].geometry.theme_values.veil_alpha
            @test polylines()[1].color.alpha ≈ line_alpha * veil_alpha
            @test polylines()[2].color.alpha ≈ line_alpha
            getfield(plot, :mouse_target)[] = nothing

            # A chart whose series are all hidden still draws its legend, with
            # each entry faded, so a click can show each series again.
            none = _line_chart()
            none.series[1].visible = false
            none.series[2].visible = false
            @test [(it[2], it[4]) for it in _chart_layout(none).legend.items] ==
                  [("sin", false), ("cos", false)]

            # A pie hides as one series: a click on the entry of a slice hides
            # the whole pie, and the entry of each slice fades.
            pie = Chart("", [ChartPieSeries("share", ["a", "b", "c"], [1, 2, 1])])
            iomap = print_document(proj, _chart_widgets(), pie, PrinterContext())
            rects = get_legend_item_rects(plan())
            @test [r[1] for r in rects] == [1, 1, 1]
            _, ix, iy, iw, ih = rects[2]
            op = read_intent(proj, nothing, Intent(MouseClick(:left, ix + 2, iy + ih ÷ 2; time = 0.0)), iomap).operation
            @test op isa ReplaceReferencedValueOperation && op.document === pie.series[1] && op.value == false
            evaluate_operation(nothing, op)
            @test [(it[2], it[4]) for it in plan().items] == [("a", false), ("b", false), ("c", false)]
        end

        @testset "part selection" begin
            chart = _line_chart()
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            g = iomap.step_iomaps[2][].geometry

            # A click on the title strip selects the title, on an axis strip the
            # axis — and the reference that comes back is in the chart's own
            # domain, not the plot's, because stage 1 peels its step off.
            op = read_intent(proj, nothing, Intent(MouseClick(:left, g.plot_x + 10, 2; time = 0.0)), iomap).operation
            @test op isa ReplaceSelectionOperation
            @test is_reference_equal(strip_reference_types(op.path),
                                     strip_reference_types(@reference ::Chart.title::String))

            op = read_intent(proj, nothing, Intent(MouseClick(:left, 4, g.plot_y + g.plot_h ÷ 2; time = 0.0)), iomap).operation
            @test op isa ReplaceSelectionOperation
            @test is_reference_equal(strip_reference_types(op.path),
                                     strip_reference_types(@reference ::Chart.y_axis::ChartAxis))

            # A click right on a data point selects the point.
            pts = _line_points_of(g, 1)
            @test !isempty(pts)
            px, py = pts[length(pts) ÷ 2]
            op = read_intent(proj, nothing, Intent(MouseClick(:left, px + g.plot_x, py + g.plot_y; time = 0.0)), iomap).operation
            @test op isa ReplaceSelectionOperation
            chart.selection = op.path
            @test get_selected_sample(chart) !== nothing
            # A sample still counts as its series for everything coarser —
            # navigation, the hover veil, the legend highlight.
            @test get_selected_series_index(chart) == 1
            @test get_chart_part_index(chart, op.path) == 5

            # A click on the series' geometry but away from any sample selects
            # the whole series instead.
            far = _series_hit_away_from_samples(g, pts)
            if far !== nothing
                op = read_intent(proj, nothing, Intent(MouseClick(:left, far[1], far[2]; time = 0.0)), iomap).operation
                @test op isa ReplaceSelectionOperation
                @test is_reference_equal(strip_reference_types(op.path),
                    strip_reference_types(@reference ::Chart.series::CellVector[1]::ChartLineSeries))
            end
        end

        @testset "point selection" begin
            x = collect(0.0:1.0:20.0)
            chart = Chart("p", [ChartLineSeries("a", x, x .^ 2)])

            # A sample is named by a step on the series, not by descending into
            # the column: there is no per-sample document for a path to reach.
            reference = make_chart_sample_reference(chart, 1, 5)
            @test is_fully_typed_reference(reference)
            @test evaluate_reference(chart, reference) == (4.0, 16.0)
            chart.selection = reference
            @test get_selected_sample(chart) == (1, 5)
            @test get_selected_series_index(chart) == 1

            # Out of range names nothing rather than throwing.
            @test get_chart_sample(chart.series[1], 999) === nothing
            @test get_chart_sample(chart.series[1], 0) === nothing

            # Each series kind says what one of its samples is.
            hist = ChartHistogramSeries("h", [0.0, 1.0, 2.0], [3.0, 4.0])
            @test get_chart_sample(hist, 2) == (1.0, 2.0, 4.0)
            @test get_chart_sample(ChartBarSeries("b", [7.0, 8.0]), 2) == 8.0

            # The selected sample is drawn.
            plain = length(_series_elements(_chart_canvas(Chart("p", [ChartLineSeries("a", x, x .^ 2)]))))
            @test length(_series_elements(_chart_canvas(chart))) > plain

            # Picking a point out of a huge sorted series is a binary search, not
            # a scan — so it stays interactive at a million samples.
            big_x = collect(range(0.0, 1000.0; length=1_000_000))
            big = Chart("big", [ChartLineSeries("a", big_x, sin.(big_x))])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), big, PrinterContext())
            g = iomap.step_iomaps[2][].geometry
            target = PlotModule.to_pixel(g.xs, 500.0)
            elapsed = @elapsed op = read_intent(proj, nothing, Intent(MouseClick(:left, round(Int, target),
                           round(Int, PlotModule.to_pixel(g.ys, sin(500.0))); time = 0.0)), iomap).operation
            @test op isa ReplaceSelectionOperation
            @test elapsed < 0.5
            big.selection = op.path
            picked = get_selected_sample(big)
            @test picked !== nothing
            @test abs(big_x[picked[2]] - 500.0) < 1.0

            # A folded scatter draws no individual points, so there is none to
            # click: the click falls through to the series.
            cloud = Chart("c", [ChartScatterSeries("a", rand(50_000), rand(50_000))];
                          style=ChartStyle(; scatter_fold_threshold=1_000))
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), cloud, PrinterContext())
            g = iomap.step_iomaps[2][].geometry
            op = read_intent(proj, nothing, Intent(MouseClick(:left, g.plot_x + g.plot_w ÷ 2, g.plot_y + g.plot_h ÷ 2; time = 0.0)), iomap).operation
            cloud.selection = op === nothing ? nothing : op.path
            @test get_selected_sample(cloud) === nothing
        end

        @testset "series reordering" begin
            chart = _line_chart()
            first_label = String(chart.series[1].label)
            second_label = String(chart.series[2].label)

            # Nothing selected, nothing to move.
            @test get_selected_series_index(chart) == 0
            @test read_gesture(chart, KeyDown(:down, move_modifier; time = 0.0)) === nothing

            chart.selection = @reference ::Chart.series::CellVector[1]::ChartLineSeries
            @test get_selected_series_index(chart) == 1

            op = read_gesture(chart, KeyDown(:down, move_modifier; time = 0.0))
            @test op !== nothing
            _apply_to(chart, op)
            @test String(chart.series[1].label) == second_label
            @test String(chart.series[2].label) == first_label
            # The selection follows the series that moved.
            @test get_selected_series_index(chart) == 2

            op = read_gesture(chart, KeyDown(:up, move_modifier; time = 0.0))
            _apply_to(chart, op)
            @test String(chart.series[1].label) == first_label

            # Moving past either end is not an operation at all.
            chart.selection = @reference ::Chart.series::CellVector[1]::ChartLineSeries
            @test read_gesture(chart, KeyDown(:up, move_modifier; time = 0.0)) === nothing

            # Deleting removes exactly the selected series.
            op = read_gesture(chart, KeyDown(:delete, alt_modifier; time = 0.0))
            @test op !== nothing
            _apply_to(chart, op)
            @test length(chart.series) == 1
            @test String(chart.series[1].label) == second_label
        end

        @testset "zoom and pan" begin
            x = collect(0.0:0.1:100.0)
            chart = Chart("z", [ChartLineSeries("a", x, sin.(x))])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            g = iomap.step_iomaps[2][].geometry
            mid_x = g.plot_x + g.plot_w ÷ 2
            mid_y = g.plot_y + g.plot_h ÷ 2

            before = resolve_view(plot)
            ctrl = ModifierKeys(; ctrl=true)
            # Ctrl and the wheel zoom about the cursor: the window narrows, and the
            # data point that was under the pointer is still under it.
            under = PlotModule.to_data(g.xs, mid_x)
            op = read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, mid_y, ctrl; time = 0.0)), iomap).operation
            @test op !== nothing
            evaluate_operation(nothing, op)
            after = resolve_view(plot)
            @test (after.x_max - after.x_min) < (before.x_max - before.x_min)
            @test (after.y_max - after.y_min) < (before.y_max - before.y_min)
            # The point under the cursor stays under it — to within a couple of
            # pixels, since a narrower window means different tick labels and so
            # a slightly different left margin.
            g2 = iomap.step_iomaps[2][].geometry
            pixel = (after.x_max - after.x_min) / g2.plot_w
            @test PlotModule.to_data(g2.xs, mid_x) ≈ under atol=4pixel

            # Wheeling out again widens it back.
            op = read_intent(proj, nothing, Intent(MouseScroll(0, -1, mid_x, mid_y, ctrl; time = 0.0)), iomap).operation
            evaluate_operation(nothing, op)
            back = resolve_view(plot)
            @test (back.x_max - back.x_min) ≈ (before.x_max - before.x_min) atol=1e-6

            # Over the x-axis strip only x zooms; over the y strip only y.
            op = read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, g.plot_y + g.plot_h + 4, ctrl; time = 0.0)), iomap).operation
            evaluate_operation(nothing, op)
            v = resolve_view(plot)
            @test (v.x_max - v.x_min) < (before.x_max - before.x_min)
            @test (v.y_max - v.y_min) ≈ (before.y_max - before.y_min) atol=1e-6

            plot.view = nothing
            op = read_intent(proj, nothing, Intent(MouseScroll(0, 1, g.plot_x - 4, mid_y, ctrl; time = 0.0)), iomap).operation
            evaluate_operation(nothing, op)
            v = resolve_view(plot)
            @test (v.x_max - v.x_min) ≈ (before.x_max - before.x_min) atol=1e-6
            @test (v.y_max - v.y_min) < (before.y_max - before.y_min)

            # A chart that shows all its data has nothing to scroll to, so a turn
            # with no Ctrl is not the chart's, and the page around it scrolls.
            plot.view = nothing
            @test read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, mid_y, ModifierKeys(); time = 0.0)), iomap).operation === nothing
            @test read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, mid_y, ModifierKeys(; shift=true); time = 0.0)), iomap).operation === nothing

            # After a zoom, the wheel scrolls up and down, and Shift and the wheel
            # across, by a tenth of the window, with no change of its size. A turn
            # away shows what is above, and what is to the left.
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseScroll(0, 2, mid_x, mid_y, ctrl; time = 0.0)), iomap).operation)
            zoomed = resolve_view(plot)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, mid_y, ModifierKeys(); time = 0.0)), iomap).operation)
            v = resolve_view(plot)
            @test v.y_min ≈ zoomed.y_min + 0.1 * (zoomed.y_max - zoomed.y_min)
            @test (v.y_max - v.y_min) ≈ (zoomed.y_max - zoomed.y_min)
            @test v.x_min == zoomed.x_min
            plot.view = zoomed
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, mid_y, ModifierKeys(; shift=true); time = 0.0)), iomap).operation)
            v = resolve_view(plot)
            @test v.x_min ≈ zoomed.x_min - 0.1 * (zoomed.x_max - zoomed.x_min)
            @test v.y_min == zoomed.y_min
            # A turn across, as the backend gives Shift and the wheel, and the
            # fraction of a notch from a touchpad.
            plot.view = zoomed
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseScroll(-1, 0, mid_x, mid_y, ModifierKeys(); time = 0.0)), iomap).operation)
            @test resolve_view(plot).x_min ≈ zoomed.x_min + 0.1 * (zoomed.x_max - zoomed.x_min)
            plot.view = zoomed
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseScroll(0, 0, mid_x, mid_y, ModifierKeys(); time = 0.0, precise_dy = 0.5)), iomap).operation)
            @test resolve_view(plot).y_min ≈ zoomed.y_min + 0.05 * (zoomed.y_max - zoomed.y_min)

            # The scroll stops at the edge of the data, and the next turn is not
            # the chart's.
            plot.view = nothing
            fit = resolve_view(plot)
            plot.view = zoomed
            for _ in 1:20
                op = read_intent(proj, nothing, Intent(MouseScroll(0, -1, mid_x, mid_y, ModifierKeys(); time = 0.0)), iomap).operation
                op === nothing && break
                evaluate_operation(nothing, op)
            end
            @test resolve_view(plot).y_min ≈ fit.y_min
            @test read_intent(proj, nothing, Intent(MouseScroll(0, -1, mid_x, mid_y, ModifierKeys(); time = 0.0)), iomap).operation === nothing
            @test read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, mid_y, ModifierKeys(); time = 0.0)), iomap).operation !== nothing

            # A wheel outside the plot and its axis strips is not ours.
            @test read_intent(proj, nothing, Intent(MouseScroll(0, 1, 2, 2, ModifierKeys(); time = 0.0)), iomap).operation === nothing

            # Keyboard: pan, zoom, and reset to auto-fit.
            # Shift+arrow pans; the bare arrows belong to selection navigation. A
            # chart that shows all its data has nowhere to pan to.
            plot.view = nothing
            @test read_intent(proj, nothing, Intent(KeyDown(:right, ModifierKeys(; shift=true); time = 0.0)), iomap).operation === nothing
            plot.view = zoomed
            op = read_intent(proj, nothing, Intent(KeyDown(:right, ModifierKeys(; shift=true); time = 0.0)), iomap).operation
            @test op !== nothing
            evaluate_operation(nothing, op)
            @test resolve_view(plot).x_min ≈ zoomed.x_min + 0.1 * (zoomed.x_max - zoomed.x_min)
            # A bare arrow falls past the view reader to the chart's own
            # navigation, which is what moves the selection.
            @test read_intent(proj, nothing, Intent(KeyDown(:right, ModifierKeys(); time = 0.0)), iomap).operation isa ReplaceSelectionOperation
            # '0' drops back to auto-fit, whatever the window had become.
            op = read_intent(proj, nothing, Intent(KeyPress('0'; time = 0.0)), iomap).operation
            @test op !== nothing
            evaluate_operation(nothing, op)
            @test plot.view === nothing
        end

        @testset "rubber band" begin
            x = collect(0.0:0.1:100.0)
            chart = Chart("z", [ChartLineSeries("a", x, sin.(x))])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            g = iomap.step_iomaps[2][].geometry
            x0, y0 = g.plot_x + 30, g.plot_y + 30
            x1, y1 = g.plot_x + 160, g.plot_y + 140

            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseDown(:left, x0, y0, ModifierKeys(); time = 0.0)), iomap).operation)
            @test plot.drag_anchor !== nothing

            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragMove(x1, y1; time = 0.0)), iomap).operation)
            @test plot.drag_rect !== nothing
            # While the band is up it is drawn over the series.
            @test _count_kind(_series_elements(iomap.output), GraphicsRect) >= 1

            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragEnd(x1, y1; time = 0.0)), iomap).operation)
            @test plot.drag_anchor === nothing && plot.drag_rect === nothing
            v = resolve_view(plot)
            # The committed window is what the band enclosed.
            @test v.x_min ≈ PlotModule.to_data(g.xs, x0) atol=0.5
            @test v.x_max ≈ PlotModule.to_data(g.xs, x1) atol=0.5

            # A band that never grew is a click, not a zoom.
            plot.view = nothing
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseDown(:left, x0, y0, ModifierKeys(); time = 0.0)), iomap).operation)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragEnd(x0 + 2, y0 + 2; time = 0.0)), iomap).operation)
            @test plot.view === nothing

            # A move with no button held mid-drag, as after a release that was
            # lost, abandons it rather than committing halfway.
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseDown(:left, x0, y0, ModifierKeys(); time = 0.0)), iomap).operation)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragMove(x1, y1; time = 0.0)), iomap).operation)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragCancel(; time = 0.0)), iomap).operation)
            @test plot.drag_anchor === nothing && plot.drag_rect === nothing
            @test plot.view === nothing

            # Shift-dragging pans instead of banding, in a window that has room to move.
            plot.view = ChartView(20.0, 60.0, -0.5, 0.5)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseDown(:left, x1, y1, ModifierKeys(; shift=true); time = 0.0)), iomap).operation)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragMove(x1 - 40, y1; time = 0.0)), iomap).operation)
            @test plot.drag_rect === nothing
            @test plot.view.x_min > 20.0
            # A move to the point of the last move writes no cell, though the pan
            # changed the geometry that the first move read.
            @test read_intent(proj, nothing, Intent(DragMove(x1 - 40, y1; time = 0.0)), iomap).operation === nothing
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragEnd(x1 - 40, y1; time = 0.0)), iomap).operation)

            # A pan stops at the edge of the data.
            plot.view = ChartView(20.0, 60.0, -0.5, 0.5)
            fit = (plot.view = nothing; resolve_view(plot))
            plot.view = ChartView(20.0, 60.0, -0.5, 0.5)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseDown(:left, x0, y0, ModifierKeys(; shift=true); time = 0.0)), iomap).operation)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragMove(x0 + 2000, y0; time = 0.0)), iomap).operation)
            @test plot.view.x_min == fit.x_min
            @test plot.view.x_max - plot.view.x_min ≈ 40.0
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragEnd(x0 + 2000, y0; time = 0.0)), iomap).operation)
        end

        @testset "the limits of the window" begin
            x = collect(0.0:0.1:100.0)
            chart = Chart("z", [ChartLineSeries("a", x, sin.(x))])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            g = iomap.step_iomaps[2][].geometry
            mid_x = g.plot_x + g.plot_w ÷ 2
            mid_y = g.plot_y + g.plot_h ÷ 2
            ctrl = ModifierKeys(; ctrl=true)
            # A zoom out stops at all the data: the view goes back to the fit, and
            # the next notch is not the chart's.
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseScroll(0, 2, mid_x, mid_y, ctrl; time = 0.0)), iomap).operation)
            @test plot.view isa ChartView
            for _ in 1:10
                op = read_intent(proj, nothing, Intent(MouseScroll(0, -1, mid_x, mid_y, ctrl; time = 0.0)), iomap).operation
                op === nothing && break
                evaluate_operation(nothing, op)
            end
            @test plot.view === nothing
            @test read_intent(proj, nothing, Intent(MouseScroll(0, -1, mid_x, mid_y, ctrl; time = 0.0)), iomap).operation === nothing
            @test read_intent(proj, nothing, Intent(KeyPress('-'; time = 0.0)), iomap).operation === nothing
            # A zoom in stops before two ticks get the same label.
            notches = 0
            while notches < 1000
                op = read_intent(proj, nothing, Intent(MouseScroll(0, 10, mid_x, mid_y, ctrl; time = 0.0)), iomap).operation
                op === nothing && break
                evaluate_operation(nothing, op)
                notches += 1
            end
            @test notches < 1000
            v = resolve_view(plot)
            @test v.x_max - v.x_min > 0
            @test length(unique(iomap.step_iomaps[2][].geometry.xlabels)) ==
                  length(iomap.step_iomaps[2][].geometry.xlabels)
        end

        @testset "a log axis pans and zooms on its decades" begin
            x = 10 .^ range(0, 3; length = 300)
            chart = Chart("log", [ChartLineSeries("a", collect(x), collect(range(0, 1; length = 300)))];
                          x_axis = ChartAxis(; log = true))
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            g = iomap.step_iomaps[2][].geometry
            mid_x = g.plot_x + g.plot_w ÷ 2
            mid_y = g.plot_y + g.plot_h ÷ 2
            ctrl = ModifierKeys(; ctrl=true)
            for _ in 1:4
                evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, mid_y, ctrl; time = 0.0)), iomap).operation)
            end
            zoomed = resolve_view(plot)
            g = iomap.step_iomaps[2][].geometry
            # A Shift+drag keeps the value under the press under the pointer, and
            # no bound reaches zero.
            press_x = mid_x + 50
            under = PlotModule.to_data(g.xs, press_x)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseDown(:left, press_x, mid_y, ModifierKeys(; shift=true); time = 0.0)), iomap).operation)
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragMove(press_x - 100, mid_y; time = 0.0)), iomap).operation)
            v = resolve_view(plot)
            @test v.x_min > zoomed.x_min > 0
            g2 = iomap.step_iomaps[2][].geometry
            @test PlotModule.to_data(g2.xs, press_x - 100) ≈ under rtol = 0.02
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(DragEnd(press_x - 100, mid_y; time = 0.0)), iomap).operation)
            # A turn across keeps the decades that the window spans.
            plot.view = zoomed
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, mid_y, ModifierKeys(; shift=true); time = 0.0)), iomap).operation)
            v = resolve_view(plot)
            @test log10(v.x_max / v.x_min) ≈ log10(zoomed.x_max / zoomed.x_min)
            @test v.x_min < zoomed.x_min
            # The pan stops at the first decade of the data.
            for _ in 1:40
                op = read_intent(proj, nothing, Intent(KeyDown(:left, ModifierKeys(; shift=true); time = 0.0)), iomap).operation
                op === nothing && break
                evaluate_operation(nothing, op)
            end
            plot_fit = (saved = plot.view; plot.view = nothing; f = resolve_view(plot); plot.view = saved; f)
            @test resolve_view(plot).x_min == plot_fit.x_min
            @test resolve_view(plot).x_min > 0
        end

        @testset "a pie takes no view gesture" begin
            chart = Chart("pie", Any[ChartPieSeries("p", ["a", "b"], [1.0, 2.0])])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            g = iomap.step_iomaps[2][].geometry
            mid_x = g.plot_x + g.plot_w ÷ 2
            mid_y = g.plot_y + g.plot_h ÷ 2
            @test read_intent(proj, nothing, Intent(MouseScroll(0, 1, mid_x, mid_y, ModifierKeys(; ctrl=true); time = 0.0)), iomap).operation === nothing
            @test read_intent(proj, nothing, Intent(KeyPress('+'; time = 0.0)), iomap).operation === nothing
            @test read_intent(proj, nothing, Intent(KeyDown(:right, ModifierKeys(; shift=true); time = 0.0)), iomap).operation === nothing
            @test read_intent(proj, nothing, Intent(MouseDown(:left, mid_x, mid_y, ModifierKeys(); time = 0.0)), iomap).operation === nothing
            @test plot.view === nothing && plot.drag_anchor === nothing
        end

        @testset "the mouse moves the view" begin
            x = collect(0.0:0.1:100.0)
            chart = Chart("z", [ChartLineSeries("a", x, sin.(x))])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            g = iomap.step_iomaps[2][].geometry
            mid_x = g.plot_x + g.plot_w ÷ 2
            mid_y = g.plot_y + g.plot_h ÷ 2
            below = g.plot_y + g.plot_h + 4
            left = g.plot_x - 4
            fit = resolve_view(plot)
            zoomed = ChartView(20.0, 60.0, -0.5, 0.5)
            send(event) = (op = read_intent(proj, nothing, Intent(event), iomap).operation; op === nothing || evaluate_operation(nothing, op); op)
            unwrap(o) = o isa ReplaceViewStateOperation ? get_wrapped_operation(o) : o
            shape(op) = only(unwrap(o).shape for o in op.operations if unwrap(o) isa ChangeScreenPointerShapeOperation)

            # The middle button pans, and a pan shows the closed hand.
            plot.view = zoomed
            op = send(MouseDown(:middle, mid_x, mid_y, ModifierKeys(); time = 0.0))
            @test shape(op) === :closed_hand
            send(DragMove(mid_x - 40, mid_y; time = 0.0))
            @test plot.view.x_min > zoomed.x_min
            @test plot.view.x_max - plot.view.x_min ≈ 40.0
            send(DragEnd(mid_x - 40, mid_y; time = 0.0))
            @test plot.drag_anchor === nothing
            # A band keeps the arrow.
            plot.view = nothing
            op = send(MouseDown(:left, mid_x, mid_y, ModifierKeys(); time = 0.0))
            @test shape(op) === :arrow
            send(DragCancel(; time = 0.0))

            # A band that is thin across y zooms x alone, and draws over the whole
            # height of the plot; one thin across x zooms y alone.
            send(MouseDown(:left, mid_x, mid_y, ModifierKeys(); time = 0.0))
            send(DragMove(mid_x + 100, mid_y + 5; time = 0.0))
            @test plot.drag_rect == (mid_x, g.plot_y, 100, g.plot_h)
            send(DragEnd(mid_x + 100, mid_y + 5; time = 0.0))
            v = resolve_view(plot)
            @test v.x_max - v.x_min < fit.x_max - fit.x_min
            @test (v.y_min, v.y_max) == (fit.y_min, fit.y_max)
            plot.view = nothing
            send(MouseDown(:left, mid_x, mid_y - 50, ModifierKeys(); time = 0.0))
            send(DragMove(mid_x + 4, mid_y + 50; time = 0.0))
            @test plot.drag_rect == (g.plot_x, mid_y - 50, g.plot_w, 100)
            send(DragEnd(mid_x + 4, mid_y + 50; time = 0.0))
            v = resolve_view(plot)
            @test (v.x_min, v.x_max) == (fit.x_min, fit.x_max)
            @test v.y_max - v.y_min < fit.y_max - fit.y_min

            # A drag on an axis pans that axis alone.
            plot.view = zoomed
            op = send(MouseDown(:left, mid_x, below, ModifierKeys(); time = 0.0))
            @test shape(op) === :closed_hand
            send(DragMove(mid_x - 40, below + 30; time = 0.0))
            @test plot.view.x_min > zoomed.x_min
            @test (plot.view.y_min, plot.view.y_max) == (zoomed.y_min, zoomed.y_max)
            send(DragEnd(mid_x - 40, below + 30; time = 0.0))
            plot.view = zoomed
            send(MouseDown(:left, left, mid_y, ModifierKeys(); time = 0.0))
            send(DragMove(left + 30, mid_y + 40; time = 0.0))
            @test plot.view.y_min > zoomed.y_min
            @test (plot.view.x_min, plot.view.x_max) == (zoomed.x_min, zoomed.x_max)
            send(DragEnd(left + 30, mid_y + 40; time = 0.0))

            # A double click on the x axis fits x to all the data, and one on the y
            # axis fits y to the data that the x window shows.
            plot.view = zoomed
            send(MouseClick(:left, mid_x, below, 2, ModifierKeys(); time = 0.0))
            @test (plot.view.x_min, plot.view.x_max) == (fit.x_min, fit.x_max)
            @test (plot.view.y_min, plot.view.y_max) == (zoomed.y_min, zoomed.y_max)
            plot.view = ChartView(20.0, 21.0, -1.0, 0.0)
            send(MouseClick(:left, left, mid_y, 2, ModifierKeys(); time = 0.0))
            @test (plot.view.x_min, plot.view.x_max) == (20.0, 21.0)
            @test 0.5 < plot.view.y_min < 0.8
            @test 1.0 < plot.view.y_max < 1.1
            # A double click on an axis at its fit selects the axis, as a click does.
            plot.view = nothing
            @test read_intent(proj, nothing, Intent(MouseClick(:left, mid_x, below, 2, ModifierKeys(); time = 0.0)), iomap).operation isa
                  ReplaceSelectionOperation
        end

        @testset "the keys move the view" begin
            x = collect(0.0:0.1:100.0)
            chart = Chart("z", [ChartLineSeries("a", x, sin.(x))])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            fit = resolve_view(plot)
            zoomed = ChartView(20.0, 60.0, -0.5, 0.5)
            send(event) = (op = read_intent(proj, nothing, Intent(event), iomap).operation; op === nothing || evaluate_operation(nothing, op); op)
            ctrl = ModifierKeys(; ctrl = true)

            # Ctrl+= and Ctrl+- zoom about the middle, and Ctrl+0 shows all the data.
            @test send(KeyDown(:equals, ctrl; time = 0.0)) !== nothing
            v = resolve_view(plot)
            @test v.x_max - v.x_min ≈ (fit.x_max - fit.x_min) / 1.15
            @test (v.x_min + v.x_max) / 2 ≈ (fit.x_min + fit.x_max) / 2
            send(KeyDown(:minus, ctrl; time = 0.0))
            @test plot.view === nothing
            # At a limit the key is not the chart's: Ctrl+- and Ctrl+0 at the fit
            # go on to the zoom of the interface.
            @test read_intent(proj, nothing, Intent(KeyDown(:minus, ctrl; time = 0.0)), iomap).operation === nothing
            @test read_intent(proj, nothing, Intent(KeyDown(:zero, ctrl; time = 0.0)), iomap).operation === nothing
            plot.view = zoomed
            send(KeyDown(:zero, ctrl; time = 0.0))
            @test plot.view === nothing
            # A typed character with Ctrl is not a second zoom.
            @test read_intent(proj, nothing, Intent(KeyPress('=', ctrl; time = 0.0)), iomap).operation === nothing
            @test read_intent(proj, nothing, Intent(KeyPress('+', ModifierKeys(; shift = true); time = 0.0)), iomap).operation !== nothing

            # Page Up and Page Down scroll a page up and down, Alt and the page keys
            # a page across, and each stops at the edge of the data.
            plot.view = zoomed
            send(KeyDown(:page_up, ModifierKeys(); time = 0.0))
            @test plot.view.y_min ≈ min(0.5, fit.y_max - 1.0)
            @test (plot.view.x_min, plot.view.x_max) == (20.0, 60.0)
            plot.view = zoomed
            send(KeyDown(:page_down, ModifierKeys(; alt = true); time = 0.0))
            @test (plot.view.x_min, plot.view.x_max) == (60.0, 100.0)
            send(KeyDown(:page_up, ModifierKeys(; alt = true); time = 0.0))
            @test (plot.view.x_min, plot.view.x_max) == (20.0, 60.0)
            plot.view = nothing
            @test read_intent(proj, nothing, Intent(KeyDown(:page_down, ModifierKeys(); time = 0.0)), iomap).operation === nothing

            # Ctrl+Shift and an arrow is the move of a series, not a pan.
            plot.view = zoomed
            send(KeyDown(:up, ModifierKeys(; ctrl = true, shift = true); time = 0.0))
            @test plot.view == zoomed
        end

        @testset "the menu and the buttons" begin
            x = collect(0.0:0.1:100.0)
            chart = Chart("z", [ChartLineSeries("a", x, sin.(x))])
            view = make_chart_projection(; measure = FontFileMeasure())
            iomap = print_document(view, view, chart, PrinterContext())
            canvas_iomap = _find_chart_canvas_iomap(iomap)
            plot = canvas_iomap.input
            # An answer as the editor takes it: a mouse target goes to the chart.
            apply!(op) = op isa CompoundOperation ? foreach(apply!, op.operations) :
                         op isa ReplaceMouseTargetOperation ? replace_mouse_target!(chart, op.path) :
                         evaluate_operation(nothing, op)
            send(event) = (op = read_intent(view, nothing, Intent(event), iomap).operation; op === nothing || apply!(op); op)
            viewports() = [e for e in canvas_iomap.output.elements if e isa GraphicsViewport]

            # The menu holds the view actions, and an action that changes nothing is
            # disabled: a chart that shows all its data can not zoom out.
            # An item that names a command does what the plot makes of it, as the
            # context menu window routes it to the plot; the other items hold theirs.
            menu = compute_context_menu(plot)
            labels = [String(string(item.action.label)) for item in menu.elements]
            @test labels == ["Zoom in", "Zoom out", "Show all the data", "Fit the x axis", "Fit the y axis"]
            answer(item) = item.command === nothing ? (item.enabled ? item.operation : nothing) :
                           make_command_operation(item.command, plot, EmptyReference())
            @test [answer(item) !== nothing for item in menu.elements] == [true, false, false, false, false]
            @test describe_gesture_pattern(first(collect_command_keys(ChartPlot, menu.elements[1].command))) == "Ctrl+="
            evaluate_operation(nothing, answer(menu.elements[1]))
            @test plot.view isa ChartView
            menu = compute_context_menu(plot)
            @test answer(menu.elements[3]) !== nothing
            evaluate_operation(nothing, answer(menu.elements[3]))
            @test plot.view === nothing
            # A right click on the plot opens that menu.
            g = canvas_iomap.geometry
            op = read_intent(view, nothing, Intent(MouseClick(:right, g.plot_x + 20, g.plot_y + 20, 1, ModifierKeys(); time = 0.0)), iomap).operation
            @test op !== nothing
            @test compute_context_menu(ChartPlot(Chart("pie", Any[ChartPieSeries("p", ["a"], [1.0])]))) === nothing

            # The buttons: their icons, and the disabled state of an action at a limit.
            buttons = plot.toolbar.elements
            @test [item.action.icon for item in buttons] == [:zoom_in, :zoom_out, :maximize]
            @test [item.enabled for item in buttons] == [true, false, false]
            # They show only while the pointer is over the chart.
            @test length(viewports()) == 1
            replace_mouse_target!(chart, EmptyReference())
            @test length(viewports()) == 2
            shown = first(ChartModule._find_shown_chart_parts(canvas_iomap))
            @test shown.x + shown.w < canvas_iomap.output.w && shown.y < g.plot_y + g.plot_h
            # A click on the first button zooms in; the third then shows all the data.
            centre(k) = (shown.x + (2k - 1) * shown.w ÷ 6, shown.y + shown.h ÷ 2)
            bx, by = centre(1)
            # The button under the pointer lights, and a press holds it down.
            send(MouseMove(bx, by, MouseButtons(), ModifierKeys(); time = 0.0))
            @test get_mouse_target(buttons[1]) !== nothing
            @test get_mouse_target(buttons[2]) === nothing
            @test length(viewports()) == 2
            send(MouseDown(:left, bx, by, ModifierKeys(); time = 0.0))
            @test plot.drag_anchor === nothing
            @test buttons[1].pressed
            send(MouseUp(:left, bx, by, ModifierKeys(); time = 0.0))
            @test !buttons[1].pressed
            send(MouseClick(:left, bx, by, 1, ModifierKeys(); time = 0.0))
            @test plot.view isa ChartView
            @test buttons[3].enabled
            cx, cy = centre(3)
            send(MouseClick(:left, cx, cy, 1, ModifierKeys(); time = 0.0))
            @test plot.view === nothing
            # A drag hides them, and so does the leave of the pointer.
            plot.drag_anchor = (0, 0, :zoom, resolve_view(plot), g.xs, g.ys, nothing)
            @test length(viewports()) == 1
            plot.drag_anchor = nothing
            replace_mouse_target!(chart, nothing)
            @test length(viewports()) == 1
            # A pie shows none.
            pie = Chart("pie", Any[ChartPieSeries("p", ["a", "b"], [1.0, 2.0])])
            pie_iomap = _find_chart_canvas_iomap(print_document(view, view, pie, PrinterContext()))
            replace_mouse_target!(pie, EmptyReference())
            @test count(e -> e isa GraphicsViewport, pie_iomap.output.elements) == 1
        end

        @testset "the bars of a zoomed chart" begin
            x = collect(0.0:0.1:100.0)
            chart = Chart("z", [ChartLineSeries("a", x, sin.(x))])
            view = make_chart_projection(; measure = FontFileMeasure())
            iomap = print_document(view, view, chart, PrinterContext())
            canvas_iomap = _find_chart_canvas_iomap(iomap)
            plot = canvas_iomap.input
            apply!(op) = op isa CompoundOperation ? foreach(apply!, op.operations) :
                         op isa ReplaceMouseTargetOperation ? replace_mouse_target!(chart, op.path) :
                         evaluate_operation(nothing, op)
            send(event) = (op = read_intent(view, nothing, Intent(event), iomap).operation; op === nothing || apply!(op); op)
            bars() = Dict(part.field => part for part in ChartModule._find_shown_chart_parts(canvas_iomap))
            fit = resolve_view(plot)
            h, v = plot.horizontal_scroll_bar, plot.vertical_scroll_bar
            span_x, span_y = fit.x_max - fit.x_min, fit.y_max - fit.y_min

            # At the fit no bar is there.
            @test h.thumb_size == 1.0 && v.thumb_size == 1.0
            @test isempty(bars())
            # A zoom on x: the bar under the plot holds the place of the window.
            plot.view = ChartView(25.0, 50.0, fit.y_min, fit.y_max)
            @test h.thumb_size ≈ 25 / span_x
            @test h.value ≈ (25 - fit.x_min) / (span_x - 25)
            @test v.thumb_size == 1.0
            shown = bars()
            @test haskey(shown, "horizontal_scroll_bar") && !haskey(shown, "vertical_scroll_bar")
            g = canvas_iomap.geometry
            bar = shown["horizontal_scroll_bar"]
            @test bar.x == g.plot_x && bar.w == g.plot_w
            @test bar.y + bar.h == g.plot_y + g.plot_h
            # A zoom on y too: the bar right of the plot holds the place from the
            # top, and the bar under the plot stops before it.
            plot.view = ChartView(25.0, 50.0, 0.0, 0.5)
            @test v.thumb_size ≈ 0.5 / span_y
            @test v.value ≈ 1 - (0.0 - fit.y_min) / (span_y - 0.5)
            shown = bars()
            right, under = shown["vertical_scroll_bar"], shown["horizontal_scroll_bar"]
            @test right.x + right.w == g.plot_x + g.plot_w && right.y == g.plot_y && right.h == g.plot_h
            @test under.x + under.w == right.x

            # A click on the track moves the window a page; a press there starts no band.
            plot.view = ChartView(25.0, 50.0, fit.y_min, fit.y_max)
            under = bars()["horizontal_scroll_bar"]
            far, middle = under.x + under.w - 2, under.y + under.h ÷ 2
            send(MouseDown(:left, far, middle, ModifierKeys(); time = 0.0))
            @test plot.drag_anchor === nothing
            send(MouseUp(:left, far, middle, ModifierKeys(); time = 0.0))
            send(MouseClick(:left, far, middle, 1, ModifierKeys(); time = 0.0))
            @test plot.view.x_min > 25.0
            @test plot.view.x_max - plot.view.x_min ≈ 25.0

            # A drag of the thumb moves the window with the pointer, and the chart
            # keeps the drag.
            plot.view = ChartView(25.0, 50.0, fit.y_min, fit.y_max)
            under = bars()["horizontal_scroll_bar"]
            along = under.x + round(Int, under.w * (h.value * (1 - h.thumb_size) + h.thumb_size / 2))
            send(MouseDown(:left, along, middle, ModifierKeys(); time = 0.0))
            @test h.thumb_drag !== nothing
            @test plot.drag_anchor === nothing
            send(DragMove(along + 40, middle; time = 0.0))
            @test plot.view.x_min > 25.0
            @test plot.view.x_max - plot.view.x_min ≈ 25.0
            send(DragEnd(along + 40, middle; time = 0.0))
            @test h.thumb_drag === nothing
            # A view that shows all the data on x again takes the bar away.
            plot.view = nothing
            @test isempty(bars())
        end

        @testset "crosshair" begin
            x = collect(0.0:1.0:20.0)
            chart = Chart("c", [ChartLineSeries("a", x, x)])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            g = iomap.step_iomaps[2][].geometry

            plain = length(_series_elements(iomap.output))
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseMove(g.plot_x + g.plot_w ÷ 2, g.plot_y + g.plot_h ÷ 2, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation)
            @test plot.cursor !== nothing
            els = _series_elements(iomap.output)
            @test length(els) > plain
            # Two dashed crosshair lines, and a readout naming the series.
            @test count(e -> e isa GraphicsLine && e.dash !== nothing, els) == 2
            @test any(e -> e isa GraphicsText && occursin("a", String(e.text)), els)
        end

        @testset "an axis that names its whole numbers" begin
            names = ["before step 5", "step 5", "step 7", "step 8"]
            chart = Chart("c", [ChartLineSeries("timeouts", 1:4, [63.0, 63.0, 60.0, 75.0])];
                          x_axis = ChartAxis(; names, min = 0.5, max = 4.5))
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            g = iomap.step_iomaps[2][].geometry
            # Each whole number has its name as its tick, and no tick lies between them.
            @test g.xticks == [1.0, 2.0, 3.0, 4.0]
            @test g.xlabels == names
            # The readout gives the name of the nearest whole number, and a number outside.
            @test ChartModule._format_axis_value(chart.x_axis, 2.3) == "step 5"
            @test ChartModule._format_axis_value(chart.x_axis, 4.4) == "step 8"
            @test ChartModule._format_axis_value(chart.x_axis, 4.6) == ChartModule.format_tick(4.6)
            # The pointer on the third point reads its name and its value.
            x = round(Int, ChartModule.to_pixel(g.xs, 3.0))
            y = round(Int, ChartModule.to_pixel(g.ys, 60.0))
            evaluate_operation(nothing, read_intent(proj, nothing, Intent(MouseMove(x, y, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation)
            @test plot.cursor !== nothing
            @test any(e -> e isa GraphicsText && occursin("timeouts  step 7, ", String(e.text)),
                      _series_elements(iomap.output))

            # Many names in a narrow chart: every k-th, each at its whole number.
            many = ["run $k" for k in 1:40]
            narrow = Chart("n", [ChartLineSeries("a", 1:40, rand(40))]; x_axis = ChartAxis(; names = many))
            gn = _chart_layout(narrow; width = 300)
            @test 2 <= length(gn.xticks) < 40
            @test all(isinteger, gn.xticks)
            @test gn.xlabels == [many[Int(tick)] for tick in gn.xticks]

            # The y axis names its whole numbers too, and hides the names when its labels are off.
            levels = Chart("y", [ChartLineSeries("a", [0.0, 1.0, 2.0], [1.0, 2.0, 3.0])];
                           y_axis = ChartAxis(; names = ["low", "middle", "high"]))
            @test _chart_layout(levels).ylabels == ["low", "middle", "high"]
            hidden = Chart("y", [ChartLineSeries("a", [0.0, 1.0], [1.0, 2.0])];
                           y_axis = ChartAxis(; names = ["low", "high"], show_labels = false))
            @test isempty(_chart_layout(hidden).ylabels)

            # A file keeps the names.
            loaded = parse_pred_text(print_pred_text(chart))
            @test loaded.x_axis.names == names
        end

        @testset "a zoomed strip draws the segment that covers its window" begin
            commits = ChartStripSeries("commits", collect(1:1188), ones(Int, 1188); states = ["passed"], x_end = 1189)
            positions = ChartStripSeries("positions", [1, 209], [1, 2]; states = ["approved", "ahead"], x_end = 1189)
            chart = Chart("w", [commits, positions])
            iomap = _chart_iomap(chart)
            plot = iomap.step_iomaps[1][].output
            # A window inside the last segment: no start of the strip lies in it.
            plot.view = ChartModule.ChartView(300.0, 400.0, 0.5, 2.5)
            g = iomap.step_iomaps[2][].geometry
            spans = g.strip_spans[2]
            @test length(spans) == 1 && spans[1][3] == 2
            @test spans[1][1] <= g.plot_x && spans[1][2] >= g.plot_x + g.plot_w
            # A window across the change of state draws both segments.
            plot.view = ChartModule.ChartView(150.0, 250.0, 0.5, 2.5)
            @test [span[3] for span in iomap.step_iomaps[2][].geometry.strip_spans[2]] == [1, 2]
        end

        @testset "part navigation" begin
            chart = _line_chart()
            # Title, both axes, the legend, then one entry per series.
            parts = collect_chart_parts(chart)
            @test length(parts) == 4 + length(chart.series)
            @test get_chart_part_index(chart, parts[1]) == 1
            @test get_chart_part_index(chart, parts[end]) == length(parts)

            ed = (; document = chart)
            # Ctrl+Home seeds a selection, which is what every navigation walk
            # needs before it can start.
            op = read_gesture(chart, KeyDown(:home, ModifierKeys(; ctrl=true); time = 0.0))
            @test op isa ReplaceSelectionOperation
            _apply_to(chart, op)
            @test get_chart_part_index(chart, chart.selection) == 1

            # Right walks forward through every part and stops at the end.
            seen = Int[1]
            for _ in 1:20
                op = read_gesture(chart, KeyDown(:right, no_modifier; time = 0.0))
                op === nothing && break
                _apply_to(chart, op)
                push!(seen, get_chart_part_index(chart, chart.selection))
            end
            @test seen == collect(1:length(parts))
            @test read_gesture(chart, KeyDown(:right, no_modifier; time = 0.0)) === nothing

            # And Left walks back.
            op = read_gesture(chart, KeyDown(:left, no_modifier; time = 0.0))
            @test op !== nothing
            _apply_to(chart, op)
            @test get_chart_part_index(chart, chart.selection) == length(parts) - 1

            _apply_to(chart, read_gesture(chart, KeyDown(:end, ModifierKeys(; ctrl=true); time = 0.0)))
            @test get_chart_part_index(chart, chart.selection) == length(parts)
            _apply_to(chart, read_gesture(chart, KeyDown(:home, no_modifier; time = 0.0)))
            @test get_chart_part_index(chart, chart.selection) == 1

            # Tree navigation, as in any document: Alt+Up out to the whole
            # chart, Alt+Down back in to the first part.
            _apply_to(chart, read_gesture(chart, KeyDown(:up, alt_modifier; time = 0.0)))
            @test chart.selection isa EmptyReference
            @test get_chart_part_index(chart, chart.selection) == 0
            # The whole chart has nothing above it and no sibling here.
            @test read_gesture(chart, KeyDown(:up, alt_modifier; time = 0.0)) === nothing
            @test read_gesture(chart, KeyDown(:left, alt_modifier; time = 0.0)) === nothing
            @test read_gesture(chart, KeyDown(:right, alt_modifier; time = 0.0)) === nothing
            _apply_to(chart, read_gesture(chart, KeyDown(:down, alt_modifier; time = 0.0)))
            @test get_chart_part_index(chart, chart.selection) == 1
            @test read_gesture(chart, KeyDown(:down, alt_modifier; time = 0.0)) === nothing
            # Alt+Right and Alt+Left move between siblings, and the first part
            # keeps the selection.
            _apply_to(chart, read_gesture(chart, KeyDown(:right, alt_modifier; time = 0.0)))
            @test get_chart_part_index(chart, chart.selection) == 2
            _apply_to(chart, read_gesture(chart, KeyDown(:left, alt_modifier; time = 0.0)))
            @test get_chart_part_index(chart, chart.selection) == 1
            _apply_to(chart, read_gesture(chart, KeyDown(:left, alt_modifier; time = 0.0)))
            @test get_chart_part_index(chart, chart.selection) == 1
            _apply_to(chart, read_gesture(chart, KeyDown(:right, alt_modifier; time = 0.0)))

            # Ctrl+Alt+Home selects the whole chart, wherever the cursor was.
            _apply_to(chart, read_gesture(chart, KeyDown(:home, ModifierKeys(; ctrl=true, alt=true); time = 0.0)))
            @test chart.selection isa EmptyReference

            # The view gestures do not take the arrows away from navigation.
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            @test read_intent(proj.projections[2], nothing, Intent(KeyDown(:right, no_modifier; time = 0.0)), iomap.step_iomaps[2][]).operation === nothing
            # Shift and an arrow pan a window that has room to move.
            iomap.step_iomaps[1][].output.view = ChartView(2.0, 4.0, 0.0, 1.0)
            @test read_intent(proj.projections[2], nothing, Intent(KeyDown(:right, ModifierKeys(; shift=true); time = 0.0)), iomap.step_iomaps[2][]).operation !== nothing
        end

        @testset "selection is drawn" begin
            chart = _line_chart()
            parts = collect_chart_parts(chart)
            ed = (; document = chart)

            plain = length(_flatten_elements(_chart_canvas(chart)))
            renders = Int[]
            for reference in parts
                chart.selection = reference
                push!(renders, length(_flatten_elements(_chart_canvas(chart))))
            end
            # Every part adds something to the output when it is selected —
            # a selection nothing draws would be invisible to the user.
            @test all(n -> n > plain, renders)

            # The whole chart is called out with a frame of its own.
            chart.selection = EmptyReference(get_reference_node_type(chart))
            @test length(_flatten_elements(_chart_canvas(chart))) > plain
        end

        @testset "property inspector" begin
            # A chart beside a reflection-driven form over one of its own
            # series: the same document, two projections. This is what makes a
            # chart property editable without writing a property editor.
            chart = make_chart_line_document_example()
            series = chart.series[1]
            inspector = ObjectToWidget(fields=[:label, :line_width, :visible])
            form = print_document(inspector, series)

            names = [String(path.head.name) for (_, path) in form.controls]
            @test names == ["label", "line_width", "visible"]
            # The data columns are not properties: a form row per sample would be
            # useless, and unusable at a million of them.
            @test !("x" in names) && !("y" in names)

            # The checkbox holds a field of the series, so its write is a write of
            # the series' own cell.
            field = form.controls[3][1].content
            @test field isa ObjectField && field.object === series
            op = ReplaceReferencedValueOperation(get_object_field_root(field), field.path, false)
            @test String(op.reference.head.name) == "visible"

            # And that write repaints the chart, because it is the very cell the
            # chart draws from.
            before = length([e for e in _series_elements(_chart_canvas(chart))
                             if e isa GraphicsPolyline])
            evaluate_operation(nothing, op)
            after = length([e for e in _series_elements(_chart_canvas(chart))
                            if e isa GraphicsPolyline])
            @test after == before - 1

            # A text edit round-trips the same way: the field turns the text into
            # the number that it holds.
            field = form.controls[2][1].content
            value = print_document(ObjectFieldToValue(), field)
            op = read_intent(ObjectFieldToValue(), nothing, Intent(ReplaceReferencedValueOperation(nothing, EmptyReference(), "4")), value).operation
            @test op isa ReplaceReferencedValueOperation
            @test String(op.reference.head.name) == "line_width"
            evaluate_operation(nothing, op)
            @test series.line_width == 4
        end

        @testset "family mismatch" begin
            # A bar series on a numeric axis is a configuration error, not a
            # crash: the chart draws its frame and leaves the series out.
            c = Chart("mixed", [ChartBarSeries("bars", [1.0, 2.0, 3.0])])
            canvas = _chart_canvas(c)
            @test canvas isa GraphicsCanvas
            @test isempty(_series_elements(canvas))
        end
    end
end

"""
    test_chart_scale()

The cost of a chart is bounded by its plot rectangle, not by its data. These
are the assertions behind the scalability claim.
"""
function test_chart_scale()
    @testset "chart scale" begin
        # The ceiling every case is held to: a chart may not emit more elements
        # than a few per pixel column of its plot rectangle, whatever it is
        # showing. 760x460 is the default canvas.
        ceiling = 4_000

        @testset "million-sample line" begin
            n = 1_000_000
            x = collect(range(0.0, 100.0; length=n))
            y = sin.(range(0.0, 400π; length=n))
            chart = Chart("big", [ChartLineSeries("a", x, y)])

            canvas = _chart_canvas(chart)
            @test length(_flatten_elements(canvas)) < 200
            pl = first(e for e in _series_elements(canvas) if e isa GraphicsPolyline)
            # At most four points per pixel column of the plot rectangle.
            @test length(pl.points) <= 4 * (Int(_viewport_of(canvas).w) + 2)
            @test length(pl.points) < n ÷ 100

            # A ten-times-shorter column does not make a smaller picture: the
            # cost is the plot rectangle, not the data.
            short = Chart("small", [ChartLineSeries("a", x[1:100_000], y[1:100_000])])
            short_pl = first(e for e in _series_elements(_chart_canvas(short))
                             if e isa GraphicsPolyline)
            @test abs(length(short_pl.points) - length(pl.points)) < length(pl.points)

            elapsed = @elapsed length(_series_elements(_chart_canvas(chart)))
            @test elapsed < 5.0
        end

        @testset "million-sample strip" begin
            n = 1_000_000
            x = collect(range(0.0, 1000.0; length=n))
            # A state per sample: nothing coalesces, so every segment is far
            # narrower than a pixel and the fold is what has to hold the line.
            codes = [isodd(i) ? 1 : 2 for i in 1:n]
            chart = Chart("trace", [ChartStripSeries("a", x, codes; states=["off", "on"])])

            canvas = _chart_canvas(chart)
            els = _series_elements(canvas)
            @test !isempty(els)
            @test length(els) < ceiling
            @test all(e -> e isa GraphicsRect, els)
            # A sub-pixel toggle dithers rather than collapsing to one colour.
            @test length(unique(e.color for e in els)) == 2

            elapsed = @elapsed _series_elements(_chart_canvas(chart))
            @test elapsed < 5.0

            # Spans come off the layout rather than being recomputed: the
            # printer and the overlay both want them on every repaint, which is
            # every pointer move.
            g = _chart_layout(chart)
            @test haskey(g.strip_spans, 1)
            @test ChartModule._strip_spans(g, 1) === g.strip_spans[1]
            # A series with no row contributes none, and asking is not an error.
            @test ChartModule._strip_spans(g, 99) == Tuple{Int,Int,Int}[]

            # Zoomed in far enough that every segment is a pixel or more, each
            # one draws exactly — the fold is only what sub-pixel spans need.
            plot = ChartPlot(chart)
            plot.view = ChartView(0.0, 0.1, 0.5, 1.5)
            p = ChartPlotToGraphicsCanvas(measure=FontFileMeasure())
            zoomed = print_document(p, _chart_widgets(), plot, PrinterContext()).output
            spans = filter(e -> e isa GraphicsRect, _series_elements(zoomed))
            visible = count(v -> 0.0 <= v <= 0.1, x)
            # Every visible segment draws as its own rect — nothing folded away.
            # The clipping keeps one extra index each side so a segment
            # straddling an edge still draws, which is the only slack here.
            @test visible <= length(spans) <= visible + 2
            @test all(e -> e.w >= 1, spans)
        end

        @testset "million-point scatter" begin
            n = 1_000_000
            chart = Chart("cloud", [ChartScatterSeries("a", randn(n), randn(n))])
            canvas = _chart_canvas(chart)
            els = _series_elements(canvas)
            # Folded into a density grid: one shaded cell per occupied bin, so
            # the count is bounded by the plot area rather than by the points.
            @test !isempty(els)
            @test length(els) < ceiling
            @test all(e -> e isa GraphicsRect, els)
            # Density is carried by alpha, so the cells cannot all be identical.
            @test length(unique(e.color.alpha for e in els)) > 1
        end

        @testset "ten-thousand-category bar" begin
            cats = ["c$i" for i in 1:10_000]
            chart = Chart("many", [ChartBarSeries("v", collect(1.0:10_000.0))];
                          x_axis=ChartCategoryAxis(; categories=cats),
                          legend=ChartLegend(; visible=false))
            canvas = _chart_canvas(chart)
            @test length(_series_elements(canvas)) < ceiling
            # And the labels are thinned to what fits rather than one per slot.
            labels = [e for e in collect(canvas.elements) if e isa GraphicsText]
            @test 0 < length(labels) < 40
        end

        @testset "ten-thousand-bin histogram" begin
            edges = collect(0.0:1.0:10_000.0)
            values = Float64.(1:10_000)
            chart = Chart("h", [ChartHistogramSeries("a", edges, values)];
                          legend=ChartLegend(; visible=false))
            els = _series_elements(_chart_canvas(chart))
            @test !isempty(els)
            @test length(els) < ceiling
        end

        @testset "four-million-cell matrix" begin
            # Cells of a few pixels fold into blocks, and blocks of one shade
            # along a row merge, so a smooth matrix stays under the ceiling.
            n = 2_000
            chart = Chart("m", [ChartMatrixSeries("v", ["r$i" for i in 1:n],
                                                  [Float64[i + j for j in 1:n] for i in 1:n])];
                          x_axis = ChartCategoryAxis(categories = ["c$j" for j in 1:n]))
            @test length(_flatten_elements(_chart_canvas(chart))) < ceiling
            @test (@elapsed _chart_canvas(chart)) < 5.0
        end

        @testset "zoomed in stays exact" begin
            # Once the window holds few enough samples that each has its own
            # pixel column, decimation drops nothing.
            x = collect(0.0:1.0:100_000.0)
            chart = Chart("z", [ChartLineSeries("a", x, sin.(x ./ 500))])
            proj = _chart_projection()
            iomap = print_document(proj, _chart_widgets(), chart, PrinterContext())
            plot = iomap.step_iomaps[1][].output
            plot.view = ChartView(0.0, 100.0, -1.0, 1.0)
            pl = first(e for e in _series_elements(iomap.output) if e isa GraphicsPolyline)
            @test 100 <= length(pl.points) <= 110
        end
    end
end

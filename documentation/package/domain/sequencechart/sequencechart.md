# Sequence chart domain

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [domain-anatomy.md](../../../design/domain-anatomy.md), [chart.md](../chart/chart.md), [plot.md](../../platform/plot/plot.md)

`ProjecturedSequenceChart` draws what happened where, in which order, and what caused what: lanes of occurrences with arrows between them, for any source with participants and messages. It also draws the parts of a UML sequence diagram: the heads of the arrows, notes and frames. This document says how time becomes distance before it becomes pixels, why the window is anchored to an occurrence, how a chart takes the size that it needs, how the cost stays bounded, and what the domain leaves to the domains that print into it.

<img width="396" alt="Sequence chart example" src="../../../asset/image/example/sequencechart.png">

## How it works

### The documents

| Concept | Document | What it is |
| --- | --- | --- |
| lane | `SequenceChartAxis` | a participant, with its `bands` |
| occurrence | a row of `SequenceChartEvents` | something that happened on a lane at a time |
| arrow | a row of `SequenceChartArrows` | one occurrence that causes another |
| frame | a row of `SequenceChartFrames` | a box around a part of the trace, with a kind, a label and sections |
| state | `SequenceChartBandSeries` | a value that a lane holds from one occurrence to the next |
| kind | `SequenceChartEventKind`, `SequenceChartArrowKind` | how a class of occurrence or arrow looks, and whether it shows; the symbol `:note` makes an occurrence a note |
| mapping | `SequenceChartTimeline` | how time becomes distance |
| scale | `SequenceChartGutter` | the ticks, the hairlines and the readouts |

`SequenceChart` holds these with a `title`, an `axis_order`, an `orientation` and a `style`. The event, arrow and frame tables are columnar, one cell for each column, as the columns of a chart series are. The row index of an event is its identity: an arrow names its two ends by event row, a frame names its first and its last event row, and a band sample names the event that caused the change. The rows must ascend by time, because the `:step` and `:nonlinear` mappings walk them in order. An arrow joins two events and never two bare times, because outside the `:time` mode one time can cover a range of positions.

`axes` is the identity order, which the `axes` column of the event table indexes, and `axis_order` is the display order. So a reorder of the lanes does not touch the event table. `ordinals` keeps the original numbers of the events when a filter upstream drops some. Several rows can share one ordinal, so one occurrence can span several lanes.

**Styling is data.** An event or an arrow has a small integer kind, and the kind documents hold the colour, the symbol, the line style, the head and the route. A domain that prints a sequence chart styles it with the data it prints, not with a callback. One `visible` flag on a kind hides that class of occurrence or arrow.

### Heads, notes and frames

These are the parts that a UML sequence diagram adds to a trace.

- **The head of an arrow.** `SequenceChartArrowKind.head` is `:filled`, the default, a filled triangle; `:open`, two lines back from the end; `:cross`, an x on the end of the line, as UML draws a lost message; or `:none`.
- **A message to itself.** An arrow on one lane draws as a curve. Between two coordinates it is an arc before its lane, above the lane of a horizontal chart. At one coordinate, as the send and the receipt of one step, it is a loop after its lane: right of the lane of a vertical chart, and below the lane of a horizontal one. The loop is one arc height long and wide, it ends in the head of its kind on the lane, and its label stands beside it. The kind route `:direct` draws a straight line instead.
- **A note.** An event whose kind has the symbol `:note` draws no mark. It draws its label in a box on its lane. The events of one ordinal and one note kind draw one box, from before the first to after the last of their lanes, with the label of the first event. So a note over two lanes is two rows with one ordinal. An arrow draws over a note, so a note does not hide the arrow of another step.
- **A frame.** Frame `k` of `SequenceChartFrames` holds the event rows `first_events[k]` to `last_events[k]`. Its box reaches over the lanes of those events, around the notes and the frames inside it. The text `kinds[k]`, such as `"alt"`, stands in a tab at the top-left corner of the box, and the text `labels[k]` stands after the tab. Section `j` is a row of three more columns: `section_frames[j]` names its frame, `section_events[j]` its first event row, and `section_labels[j]` its text. A section draws a dashed line across its frame, with its text under the line. A frame whose rows lie inside the rows of another frame draws inside its box.

A frame draws its tab, and a section its text, before the step of its first row. The frame inside draws nearer to the step, so the tabs of nested frames that start at one step stack. The bottom lines of frames that end at one step stack in the same way.

### The chain

```
SequenceChart ──SequenceChartToSequenceChartPlot──▶ SequenceChartPlot ──SequenceChartPlotToGraphicsCanvas──▶ GraphicsCanvas
```

The first stage wraps the chart in a `SequenceChartPlot`: the `view`, `follow_end`, the lane scroll `cross_offset`, the `cursor`, the state of a drag, and the parts that only the plot has: the `toolbar` of the buttons and the two scroll bars, `time_scroll_bar` and `lane_scroll_bar`. These are the state of the view, and the reader marks each write of them as view state, so a history records no zoom, lane scroll, drag or readout. The stage builds the buttons and the bars once with the plot, gives each its part of the mouse target (`follow_output_mouse_target!`), and names a part of them by an introduced reference, as `ChartToChartPlot` does. The event or the arrow that the mouse target of the plot names lights. It keeps its identity across prints and maps a reference by one step, as `ChartToChartPlot` does, and it types a path that a container gives without types; see [chart.md](../chart/chart.md#the-chain). The second stage does the layout, the gutter, the lanes, the arrow routes, the decimation and the reader.

The renderer splits its work into three cells by what makes each one stale: the cumulative timeline pass, the frame layout, and the element list. The hover, the selection and the cursor are read only by the last cell. So a pointer move over a long trace builds an overlay again, not the frame. Two more cells hold what does not depend on the window: what the steps, the notes and the frames draw, and the size that the chart needs. A zoom runs neither of them. Only a chart with notes or frames, or a chart that takes the size that it needs, reads the first of them.

### The size that a chart needs

`SequenceChartPlotToGraphicsCanvas(; width, height)` and `make_sequence_chart_projection(; width, height)` take a size for each axis, 900 × 520 pixels by default. With a number, the canvas has that size, and the chart fits the window into it. With `nothing`, the chart takes the size that it needs on that axis, and the size is of the whole trace:

- **Across the time**, two neighbouring lanes stand as far apart as what they draw between them needs: half of each lane name, of each mark and of each note over one lane, each loop and its label after its lane, the label of each arrow between them with the padding on each side, and the line of each frame that ends at one of them. A label, a note or the tab of a frame over several lanes widens the gaps between its outer lanes by the same amount each.
- **Along the time**, each step is as long as what it draws: its marks, the box of each note, the lines of the label of each arrow, each loop and its label, and the tabs and the section texts of the frames that start at it. A step stands after the step before it by what the two draw between them and `step_spacing`. A step is the rows that share a timeline coordinate.

The size of the canvas is a computed cell over this measure, so the canvas grows when a label grows. A parent layout can still give the chart a range of sizes: the chart then takes the size that it needs, cut at the maximum and at least the minimum. Inside that size, the lanes keep their places and scroll when they do not fit, and the steps keep their proportions. A zoom works as at a fixed size: the window takes the same body.

### Time becomes distance before it becomes pixels

```
time ──(timeline mapping)──▶ timeline coordinate ──(AxisScale over the window)──▶ flow pixel
```

The times of a real trace span orders of magnitude: microseconds between two protocol steps, seconds until the next timeout. A proportional axis shows one scale or the other. So `get_timeline_coordinates` makes the mapping a choice, through `SequenceChartTimeline.mode`:

| Mode | The coordinate | Use it when |
| --- | --- | --- |
| `:time` | the elapsed time | the gaps of interest are of one size |
| `:ordinal` | the number of the event | a filter hid events and the holes matter |
| `:step` | one unit for each event | only the order matters |
| `:nonlinear` | each gap compressed through an arctangent | the trace is real; this is the usual case |

`:nonlinear` gives each gap `c + (1 − c)·atan(Δt / focus)/(π/2)` units, where `c` is `nonlinear_minimum`. A gap is never less than `c` and never more than one, and a longer gap is always wider. So a microsecond gap and a ten-second gap both show, and their order stays readable.

Two visible results follow:

- **Zero-time regions.** Outside `:time`, events at one instant still take width. Width reads as duration, so the renderer shades those regions.
- **Honest tick labels.** A tick label has the fewest digits that the time span of one pixel needs, and the leading digits that all labels share go into one prefix. A zoom makes the labels longer by exactly the resolution it adds.

### The window is anchored to an occurrence

`SequenceChartView(anchor, offset, span)` names the window as an offset and a span in timeline coordinates, from the coordinate of the event row `anchor`. It is not a pair of times: inside a burst of events at one instant, both ends of a smaller window are the same time, so two times can not name a position there. The anchor also keeps the window still when events arrive behind it, and `follow_end` pins the end of the window to the newest event for a trace that is still being written.

### Horizontal and vertical

`orientation` is `:horizontal`, time to the right and lanes down, or `:vertical`, time down and lanes side by side as in a UML sequence diagram. The renderer computes in **flow** and **cross** coordinates, and `FlowFrame` is the one place that maps them to x and y. So the orientation is one swap of coordinates, not a branch in each drawing function.

### Selection and navigation

A row of a table has no document of its own. `SequenceChartRowReferenceStep`, written `.row(k)`, names a row inside the event table, the arrow table or a band. It is the same idiom as the sample step of the chart; [chart.md](../chart/chart.md#a-reference-step-into-a-column) describes it. `evaluate_reference_step(step, document, default)` gathers the row back out of the columns, and gives `default` for a row out of range or for a document that is not a table of rows. `get_event_reference`, `get_arrow_reference` and `get_band_reference` build the typed paths.

A click selects the most specific thing under the pointer: an event before an arrow, an arrow before a frame, a frame before a band, a band before a lane. A click in the box of a note selects the first event of the note. A click on the box, the tab or the line of a section of a frame selects the frame, `.chart.frames.row(k)`, and a click inside the box and off its lines goes to what the frame holds. `get_frame_reference` builds the path of a frame. A selected frame, and the frame under the pointer, draw their box again, thicker.

The title, the name of a lane, the label of an arrow, an event or a note, and the kind, the label and the section texts of a frame are texts of fields of the chart, such as `.chart.axes[2].label`, `.chart.arrows.labels[3]` and `.chart.frames.section_labels[1]`. A label with a line break draws each line. The label of an arrow, a loop, a frame and a section stands on a rectangle of `label_fill`, the colour of the body, so a lane does not cross its text. The renderer records the line of each (a `DrawnTextLine`, [widget.md](../../platform/widget/widget.md)), so these texts act as the text of a label. An Alt+click puts the caret at the character, an Alt+double click selects the text as a whole, a move names the text under the pointer, and a key moves the caret or the range in the text, read-only. A plain click on a label selects its arrow or its event, on a text of a frame the frame, on the name of a lane the lane, and on the title the title. The renderer draws the caret and the band in the canvas that holds the line: the body for a label, the frame for the title and the name of a lane. A label of arrows or events that a trace reads holds no list, so it takes no caret, and neither do the labels of the time and the names of the states of a band. A press with Alt selects, so it starts no band and no pan, and an Alt+double click selects and does not show the whole trace.

The keyboard treats the chart as a graph, not as a picture:

| Gesture | What it does |
| --- | --- |
| `←` `→` | move between the parts; with an event selected, move along the trace |
| `Shift+←` `Shift+→` | the previous or next event on the same lane |
| `Ctrl+←` | follow the arrow back to the cause |
| `Ctrl+→` | follow the arrow on to the consequence |
| `Ctrl+Shift+↑` `Ctrl+Shift+↓` | move the selected lane in the display order |
| `Alt+Delete` | remove the selected lane |
| `Ctrl`+wheel | zoom about the pointer, 1.15 for each notch |
| wheel; `Shift`+wheel | scroll up and down; scroll across |
| wheel over the lane labels | scroll the lanes |
| drag in the body | draw a band along the time, across all the lanes, and zoom the time to it |
| `Shift`+drag; middle-button drag | pan the time and scroll the lanes; the pointer is a closed hand |
| drag on the time scale | pan the time |
| `Escape` during a drag | stop the drag; a pan puts back the view of the press |
| double click in the body or on the time scale | show the whole trace again |
| Alt+click on a text that a field holds; Alt+double click | the caret at the character; the text as a whole |
| `Ctrl+=` `Ctrl+-` | zoom in; zoom out |
| `Ctrl+0` | show the whole trace |
| `+` `-` `0` | the same, as typed characters |
| `Page Up` `Page Down` | scroll up or down a page: the lanes of a horizontal chart, the time of a vertical one |
| `Alt+Page Up` `Alt+Page Down` | scroll across a page: the time of a horizontal chart, the lanes of a vertical one |
| right click | the menu of the view: zoom in, zoom out, show the whole trace |
| the buttons in the top-right corner, while the pointer is over the chart | zoom in, zoom out, show the whole trace |
| a scroll bar: a click on the track; a drag of the thumb | scroll a page; move the window or the lanes |

The window zooms and pans in the coordinates of the trace with the window arithmetic of the plot slice that the chart uses ([plot.md](../../platform/plot/plot.md)), inside the first and the last event: the same 1.15 for each notch of a zoom, and the same 0.1 of the window for each notch of a scroll along the time. A zoom out stops at the whole trace, and a window that shows the whole trace is `view = nothing`. A zoom in stops at the smallest span, where two tick labels would get the same text. A gesture at a limit answers `nothing`, so `Ctrl+0` on a chart that shows its whole trace goes on to the zoom of the interface, and a turn of the wheel that moves nothing is not the chart's, so the page around it scrolls. A turn across the time, and `Page Up` and `Page Down`, scroll the lanes by 20 pixels for each notch or by the body, inside the last lane and its margin. A move back from the end of a plot that follows the end stops the follow.

A press in the body starts the band, and a click that follows a release with no move still selects, so a click selects as it did before the band. A band shorter than 6 pixels is a click and leaves the window. The pointer is an arrow during a band and a closed hand during a pan.

### The menu, the buttons and the bars

`compute_context_menu(::SequenceChartPlot)` is the menu of a right click, bound with `make_context_menu_binding`; an item whose action changes nothing is disabled, and each item names its key.

`make_sequence_chart_buttons(plot)` makes the buttons, a `WidgetToolbar` of three `WidgetToolbarItem`s with the icons `:zoom_in`, `:zoom_out` and `:maximize`. A press does what the key does, the tooltip names the key, and a button whose action changes nothing is disabled. They show in the top-right corner while the plot has a mouse target and no drag runs, and not on a body narrower than four buttons or lower than two. A chart that takes the size that it needs on both axes shows no buttons, because a page shows only the drawing; its keys and its menu still zoom.

`make_sequence_chart_scroll_bar(plot, axis)` makes a `WidgetScrollBar` for the `:time` and one for the `:lanes`. The bar of the time lies along the edge of the body that the time runs along, and the bar of the lanes along the other edge, both over the data. The thumb of the time bar is the window among the trace, in the space of the coordinates, and the thumb of the lane bar is the lanes that the body shows among all of them; the renderer sets the value and the thumb from its laid-out frame. A bar is there only while its thumb is less than the whole track. A click on the track scrolls a page, a write of the value moves the view or the lanes, and the plot keeps the drag of the thumb.

The renderer prints the buttons and the bars through its recursion and finds them with the functions of the drawn children of the graphics slice (`find_drawn_child_at`, `read_drawn_child_move`, `map_drawn_child_point`), and gives them a pointer gesture in their frame with the one passing of a child (`read_child_in_frame`). `make_sequence_chart_projection(; measure, widget_theme, width, height, theme)` builds the two stages in a `NestingProjection` whose recursion prints a `WidgetToolbar`, a `WidgetToolbarItem` and a `WidgetScrollBar`; a chain of the two stages built by hand must give such a recursion.

### Cost

The amount of output depends on the size of the chart, not on the length of the trace. `SequenceChartGeometry.jl` holds the arithmetic, with `AxisScale` and the ticks of [plot.md](../../platform/plot/plot.md):

- `decimate_events` keeps one mark for each lane, kind and mark radius, because events closer than the width of a mark paint pixels that are already painted.
- `deduplicate_arrow_coverage` keeps an arrow on a pixel column only while it adds cross-axis pixels that the column does not have.
- `split_arrow` draws an arrow whose ends are farther apart than the window as two stubs. At that length the angle of the line carries no information.
- A note box draws only when it stands at least one pixel along the time after the last note box on the same lanes.

`test_sequencechart_scale()` draws a trace of 20,000 events on eight lanes at 900 pixels wide in fewer than 6,000 graphics elements, and 20,000 spread arrows in fewer than 8,000. A zoom to ten events draws every one of them. A click tests what was drawn, not what exists.

A chart that takes the size that it needs grows with its trace, so its output grows with its size too. Its measure runs once for each change of the data, and it measures each label of an arrow when the lanes take their size.

### The theme

`SequenceChartTheme` holds what `SequenceChartPlotToGraphicsCanvas` draws when the
document says nothing: the colors of the backgrounds, the axis, the text, the
gutter and its border, the hairlines, the shading of time zero, an arrow, an
event, a selection, the hover and the band of a zoom, the box and the border of a
note, the lines and the tab of a frame, the rectangle behind a label and its padding, the title, axis, label and frame fonts, and the
padding, the padding of the gutter, the gap of a label, the spacing of the ticks,
of the lanes and of the steps, the offset of a lane, the padding of a note and of
a frame, the height of a band and the dash of a section. A value that
`SequenceChartStyle`, a kind or an axis sets keeps its priority; the labels of the
events, the arrows and the bands draw with `label_font`. The printer takes
`theme`, holds all its values as one style field, reads it once at each print,
and gives the tuple to its layout. The sequence chart has no natural
registration, so a builder passes the theme.

## How it fits

`ProjecturedSequenceChart` depends on the kernel and the platform. It is a target language: a domain upstream, such as a trace of a simulation or a protocol log, prints a sequence chart as the JSON domain prints syntax. `ProjecturedMermaid` depends on it: a Mermaid sequence diagram prints a sequence chart at the size that it needs, with notes, frames and the heads of the arrows; see [mermaid.md](../mermaid/mermaid.md).

It has no `__init__` and registers nothing. A caller builds the chain, or adds `SequenceChart => make_sequencechart_pipeline_example()` to the `extra` table of `NaturalToGraphics`.

## Design decisions

- **A strict boundary with the domains upstream.** The chart holds lanes, events, arrows, bands, kinds and a timeline. A feature that needs to know what a trace means goes upstream and must be expressible without a change to this domain. See [plan/done/sequence-chart-domain.md](../../../../plan/done/sequence-chart-domain.md).
- **The timeline mapping is a choice.** A proportional axis can not show a microsecond and ten seconds on one screen. See [plan/done/sequence-chart-domain.md](../../../../plan/done/sequence-chart-domain.md).
- **The window names an occurrence, not a time.** Inside a zero-time burst, a pair of times can not name a sub-window.
- **Columnar tables.** A hundred thousand occurrences do not become a hundred thousand cells. A row is a reference step, not a child.
- **Identity order and display order are separate.** A reorder of the lanes writes `axis_order` and leaves the event table alone.

The features that go upstream:

| Feature | Where it goes |
| --- | --- |
| module hierarchies, lanes that fold | upstream: a fold is a new print with a different flat list of lanes |
| filters, a summary of a hidden chain | upstream: it prints an arrow of an `elided` kind and keeps the original numbers in `ordinals` |
| message, send and reuse taxonomies | upstream: kind tables and labels |
| very large traces, lazy loading | upstream: it prints a bounded chart, and a live source writes new columns |

## Usage

```julia
axes = Any[SequenceChartAxis("client"), SequenceChartAxis("server")]
events = SequenceChartEvents([0.0, 0.0008, 0.2, 5.0], [1, 2, 2, 1]; labels = ["GET", "parse", "reply", "done"])
arrows = SequenceChartArrows([1, 3], [2, 4]; labels = ["request", "200 OK"])
chart = SequenceChart("request", axes; events = events, arrows = arrows,
                      timeline = SequenceChartTimeline(; mode = :nonlinear))
projection = ChainingProjection(SequenceChartToSequenceChartPlot(),
                                SequenceChartPlotToGraphicsCanvas(measure = FontFileMeasure()))
```

A UML sequence diagram, with time down by ordinal, a note over two lanes and a frame, at the size that it needs:

```julia
axes = Any[SequenceChartAxis("client"), SequenceChartAxis("server")]
events = SequenceChartEvents([1.0, 1.0, 2.0, 2.0], [1, 2, 1, 2];
                             kinds = [1, 1, 2, 2], labels = ["", "", "the cache is cold", ""],
                             ordinals = [1, 1, 2, 2])
arrows = SequenceChartArrows([1], [2]; labels = ["GET /order"])
frames = SequenceChartFrames([1], [4]; kinds = ["opt"], labels = ["[first visit]"])
chart = SequenceChart("", axes; events, arrows, frames, orientation = :vertical,
                      event_kinds = Any[SequenceChartEventKind("message"),
                                        SequenceChartEventKind("note"; symbol = :note)],
                      arrow_kinds = Any[SequenceChartArrowKind("call"; head = :open)],
                      timeline = SequenceChartTimeline(; mode = :ordinal),
                      gutter = SequenceChartGutter(; visible = false, hairlines = false))
projection = make_sequence_chart_projection(; measure = FontFileMeasure(), width = nothing, height = nothing)
```

- Examples: `sequencechart`, a request through four tiers with a retry timer, an elided chain and a state band; `sequencechart_vertical`, the same trace as a UML diagram; `sequencechart_linear`, the same trace on a proportional axis, which shows why `:nonlinear` exists; `sequencechart_pair` and `sequencechart_inspector`. All are in `example/domain/sequencechart/`. The atomic catalog has `sequencechart/plot`.
- Test: `test_sequencechart()` runs the layering guard, `test_sequencechart_geometry()`, `test_sequencechart_projection()`, `test_sequencechart_diagram()`, `test_sequencechart_scale()` and `test_sequencechart_selection()`. `test_sequencechart_diagram()` tests the heads, the notes, the frames, a click on a frame, and the size that a chart needs.

## Limits

- Not built: call and return brackets with activation regions, transmission-duration parallelograms, a legend of the kinds, and a rubber-band zoom. The brackets and the parallelograms need more anchor columns on the arrow table. [plan/done/sequence-chart-domain.md](../../../../plan/done/sequence-chart-domain.md) lists them as deferred.
- `SequenceChartPlot.drag_anchor` and `drag_rect` are fields that no reader writes.
- An arrow drawn as two stubs shows no angle.
- At a fixed size, the labels do not make room for each other: a long arrow label can cover another one, and a note box or the tab of a frame can cover the step before it.
- At the size that a chart needs, the label of an arrow between two steps takes half of its length from each step, and the tab of a frame over one lane can reach past the next lane.
- At the size that a chart needs, each step is as long as its labels in every timeline mode, so a chart in the `:time` or `:nonlinear` mode does not show the distances of its times along the time.

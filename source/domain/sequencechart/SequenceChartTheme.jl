# Fragment of `SequenceChartModule` — the theme of a sequence chart: the colors
# of its frame, its lanes, its arrows, its events, its notes and its frames, the
# fonts of its title and its labels, the lengths of its padding, its gaps and its
# lane spacing, and the dash and the width of what it draws.

"""
    SequenceChartTheme

The colors, the fonts and the spacing of a sequence chart: its lanes, its
arrows, its events, its notes, its frames and the selection and hover rings.

The theme of the SequenceChart projections. `@theme` declares it, so
`ScaledSequenceChartTheme` holds each value times its scale, and
`SequenceChartTheme()` is the default theme.

The fields are in groups: the colors of the frame, the lanes, the arrows and
the events; the fonts of the title and the labels; the lengths of the
padding, the gaps and the lane spacing; and the radius, the width, the dash
and the opacity of what it draws. Each field has a docstring that says what it
draws, which the appearance tab shows under its name.

A SequenceChart projection holds the values of the theme, and no theme, in its
`style` field: one `NamedTuple` that its builder reads with
`make_theme_values_field` from a theme, scaled or not; with no theme it holds the
plain values of the default theme.
"""
@theme struct SequenceChartTheme
    "The colors of the kinds of arrows and events that name no color of their own, in order, when the style names no cycle."
    series_colors::Vector{ThemeColor} = ThemeColor[ColorRole(Symbol("series_", i)) for i in 1:8]
    "The whole canvas, behind the body."
    background::ThemeColor = ColorRole(:background)
    "The body, where the lanes and their events draw."
    body_background::ThemeColor = ColorRole(:surface)
    "A lane's line, when the lane names no color of its own."
    axis::ThemeColor = ColorRole(:border_strong)
    "A tick, a lane name, a readout, and a label."
    text_color::ThemeColor = ColorRole(:text_muted)
    "The chart's own title."
    title_color::ThemeColor = ColorRole(:text)
    "The time-scale strip, when the chart names no color of its own."
    gutter::ThemeColor = ColorRole(:surface_sunken)
    "The border of the gutter strip."
    gutter_border::ThemeColor = ColorRole(:border)
    "The dotted line a tick draws down through the body."
    hairline::ThemeColor = ColorRole(:grid)
    "The wash over a stretch where the clock stands still."
    zero_time::ThemeColor = ColorRole(:hover)
    "An arrow, when its kind names no color of its own."
    arrow::ThemeColor = ColorRole(:series_1)
    "An occurrence, when its kind names no color of its own."
    event::ThemeColor = ColorRole(:series_4)
    "The ring, the highlight and the cursor line of a selection."
    selected::ThemeColor = ColorRole(:selection_ring)
    "The ring and the highlight of what the pointer is over."
    hover::ThemeColor = ColorRole(:selection_ring; alpha = 0.5)
    "The rubber band of a zoom drag."
    band_fill::ThemeColor = ColorRole(:selection_band)
    "The box of a note."
    note_fill::ThemeColor = ColorRole(:surface_sunken)
    "The border of the box of a note."
    note_border::ThemeColor = ColorRole(:border_strong)
    "The lines of a frame: its box, its tab and the dashed line of each section."
    frame_line::ThemeColor = ColorRole(:border_strong)
    "The tab of a frame, which holds its kind."
    frame_tab::ThemeColor = ColorRole(:surface_sunken)
    "The rectangle behind the label of an arrow, a loop, a frame or a section, so a lane does not cross its text: the colour of the body."
    label_fill::ThemeColor = ColorRole(:surface)
    "The opacity of a state band's generated color, when it names none of its own."
    band_overlay_alpha::Float64 = 0.45
    "The font of the chart's title."
    title_font::ThemeFont = FontRole(:document_text; weight = 500)
    "The font of a tick, a lane name, a readout and the empty-chart placeholder."
    axis_font::ThemeFont = FontRole(:quiet)
    "The font of the label of an event, an arrow, a band, a note or a frame."
    label_font::ThemeFont = FontRole(:quiet)
    "The font of the kind of a frame in its tab."
    frame_font::ThemeFont = FontRole(:quiet; weight = 600)
    "The space around the whole chart."
    padding::Spacing = Spacing(8)
    "The space inside a gutter, above and below its text."
    gutter_padding::Spacing = Spacing(3)
    "The space between a lane and its label."
    label_gap::Spacing = Spacing(4)
    "The target space one tick spans."
    tick_spacing::Spacing = Spacing(100)
    "The least space a lane gives the one next to it."
    lane_spacing::Spacing = Spacing(16)
    "The space from the body edge to the first lane."
    lane_offset::Spacing = Spacing(14)
    "The space between the box of a note, or the tab of a frame, and its text."
    note_padding::Spacing = Spacing(5)
    "The space between a frame and what it holds, and between a frame and the frame around it."
    frame_padding::Spacing = Spacing(8)
    "The space between the parts of two steps, when the chart takes the size that it needs."
    step_spacing::Spacing = Spacing(10)
    "How far the rectangle behind a label reaches past its text on each side."
    label_padding::Spacing = Spacing(2)
    "How far the ring around a selected or hovered occurrence reaches past its mark."
    ring_margin::Spacing = Spacing(4)
    "The thickness of a state strip."
    band_height::ControlSize = ControlSize(12)
    "The rounded corner of the box an empty sequence chart draws in place of its body."
    radius::Radius = Radius(4)
    "The width of a thin line: a hairline, a lane, the elided-arrow marker, and the cursor line."
    line_width::LineWidth = LineWidth(1)
    "The border drawn around a filled shape: a gutter strip and the empty-chart placeholder."
    border_width::LineWidth = LineWidth(1)
    "The ring around a selected or hovered occurrence."
    ring_width::LineWidth = LineWidth(2)
    "The line of a selected or hovered arrow."
    selected_width::LineWidth = LineWidth(3)
    "The dash of the tick hairline through the body."
    hairline_dash::Tuple{Int,Int} = (2, 3)
    "The dash of the pointer's cursor line."
    cursor_dash::Tuple{Int,Int} = (3, 3)
    "The dash of an arrow kind drawn dashed."
    dashed_arrow_dash::Tuple{Int,Int} = (5, 3)
    "The dash of an arrow kind drawn dotted."
    dotted_arrow_dash::Tuple{Int,Int} = (2, 2)
    "The dash of the stub where a split arrow continues past the edge of the window."
    continuation_dash::Tuple{Int,Int} = (2, 3)
    "The dash of the line of a section of a frame."
    section_dash::Tuple{Int,Int} = (4, 3)
end

using ProjecturedKernel.EventModule: KeyPress, MouseButtons, MouseDown, MouseMove, MouseUp
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.OperationModule: ReplaceViewStateOperation, get_mouse_target,
    get_wrapped_operation
using ProjecturedKernel.ProjectionModule: with_exact_size
using ProjecturedPlatform.FocusModule: FocusCyclingProjection, get_first_focusable_path,
    get_last_focusable_path
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsImage, GraphicsRect
using ProjecturedPlatform.LayoutModule: LayoutToGraphics, VerticalLayout
using ProjecturedPlatform.StyleModule: FixedMeasure, ImageMemory, Point2D, StyleFont,
    compute_text_extent
using ProjecturedPlatform.WidgetModule: InvokeActionOperation, WidgetButton, WidgetCard,
    WidgetCheckbox, WidgetComposite, WidgetLabel, WidgetMenuItem, WidgetRadioGroup,
    WidgetSelect, WidgetSlider, WidgetSwitch, WidgetText, WidgetTextarea, WidgetToGraphics,
    WidgetToggle, WidgetToggleGroup

mutable struct _WidgetButtonMockEditor
    document::Any
end

# What a hover, a held button or a drag in flight answers: a write of the widget's
# pointer state, marked as view state so that a history never records it. The
# write inside, or `nothing` when `op` is not marked — so an assertion on it
# checks the mark and the write at once.
_view_state_write(op) = op isa ReplaceViewStateOperation ? get_wrapped_operation(op) : nothing

function test_widget_button_behavior()

_font = StyleFont("Ubuntu Mono", 20)
_stub = FixedMeasure(10, 18, 6, 0)

# Recursively scan a canvas's elements for a GraphicsImage (canvases nest other
# canvases as elements).
function _canvas_has_image(canvas)
    for elem in canvas.elements
        elem isa GraphicsImage && return true
        elem isa GraphicsCanvas && _canvas_has_image(elem) && return true
    end
    false
end

# The standard widget renderer used by the button examples, with the start over
# of Tab at the ends.
_proj() = ChainingProjection(
    FocusCyclingProjection(inner =
        RecursiveProjection(TypeDispatchingProjection(
            WidgetToGraphics(; measure=_stub).dispatch))))

# A lone button with a side-effecting action over a captured counter.
function _button_doc()
    count = Ref(0)
    button = WidgetButton("Go";
                          size = Point2D(120, 40), action = (_editor) -> (count[] += 1))
    (button, count)
end

@testset "a widget declines a position outside what it drew" begin
    # A container is expected to clip before handing an event down, and every
    # container here does — but a widget can be put into anything, or into
    # nothing at all when it is the root, and a contract nothing enforces is not
    # one to build on. Each widget therefore checks itself.
    button, count = _button_doc()          # 120x40 at the origin
    proj = _proj()
    iomap = print_document(proj, nothing, button, PrinterContext())

    @test read_intent(proj, nothing, Intent(MouseClick(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation !== nothing
    for (x, y) in ((200, 10), (10, 300), (900, 500), (-5, 10), (10, -5))
        @test read_intent(proj, nothing, Intent(MouseClick(:left, x, y, ModifierKeys(); time = 0.0)), iomap).operation === nothing
    end
    # The reader is pure (PAR-READER-IS-PURE): it answers with the operation and
    # never performs it, so the action has not run and the count is still zero.
    @test count[] == 0

    # A move with no button held off the button is the move to (-1, -1) that a
    # container gives the child that the pointer leaves: it is outside by
    # definition, and declining it would suppress the very event that ends a
    # press held on the button.
    button.pressed = true
    @test read_intent(proj, nothing, Intent(MouseMove(-1, -1, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation !== nothing
end

@testset "button click invokes its action via InvokeActionOperation" begin
    button, count = _button_doc()
    proj = _proj()
    iomap = print_document(proj, nothing, button, PrinterContext())
    @test iomap.output isa GraphicsCanvas

    # Click inside the button (its canvas is at 0,0 sized 120×40).
    op = read_intent(proj, nothing, Intent(MouseClick(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation
    @test op isa InvokeActionOperation
    @test op.action === button.action

    evaluate_operation(_WidgetButtonMockEditor(button), op)
    @test count[] == 1
    evaluate_operation(_WidgetButtonMockEditor(button), op)
    @test count[] == 2
end

@testset "a non-left click does nothing" begin
    button, _ = _button_doc()
    proj = _proj()
    iomap = print_document(proj, nothing, button, PrinterContext())
    @test read_intent(proj, nothing, Intent(MouseClick(:right, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation === nothing
end

@testset "press / release drive the transient pressed flag" begin
    button, _ = _button_doc()
    proj = _proj()
    iomap = print_document(proj, nothing, button, PrinterContext())

    down = read_intent(proj, nothing, Intent(MouseDown(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation
    @test _view_state_write(down) isa ReplaceReferencedValueOperation
    @test _view_state_write(down).value == true
    evaluate_operation(_WidgetButtonMockEditor(button), down)
    @test button.pressed == true

    up = read_intent(proj, nothing, Intent(MouseUp(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation
    @test _view_state_write(up) isa ReplaceReferencedValueOperation
    @test _view_state_write(up).value == false
    evaluate_operation(_WidgetButtonMockEditor(button), up)
    @test button.pressed == false
end

@testset "a move onto a button makes it the part under the pointer" begin
    button, _ = _button_doc()
    proj = _proj()
    iomap = print_document(proj, nothing, button, PrinterContext())
    # A motion alone answers no operation: the button's own reader has no case
    # for a move onto it, and the one that gives it the move names the part under
    # the pointer.
    @test read_intent(proj, nothing, Intent(MouseMove(10, 10, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation === nothing

    driver = MttDriver(proj, button)
    @test get_mouse_target(button) === nothing
    _mtt_move!(driver, 10, 10, 1.0)
    @test get_mouse_target(button) !== nothing
end

@testset "a move onto another button clears the mouse target of the previous one" begin
    # Two buttons side by side inside a composite.
    a = WidgetButton("A"; size = Point2D(100, 40), action = (_e) -> nothing)
    b = WidgetButton("B"; position = Point2D(120, 0), size = Point2D(100, 40), action = (_e) -> nothing)
    driver = MttDriver(_proj(), WidgetComposite(Any[a, b]))

    _mtt_move!(driver, 10, 10, 1.0)
    @test get_mouse_target(a) !== nothing

    # Move onto B: A, which the pointer leaves, loses its mouse target and its
    # press, and B is the part under the pointer.
    getfield(a, :pressed)[] = true
    _mtt_move!(driver, 130, 10, 1.1)
    @test get_mouse_target(a) === nothing && a.pressed == false
    @test get_mouse_target(b) !== nothing

    # Move into dead space: B clears, nothing new is the part under the pointer.
    _mtt_move!(driver, 300, 300, 1.2)
    @test get_mouse_target(b) === nothing
end

@testset "button click inside a composite still reaches the action" begin
    count = Ref(0)
    button = WidgetButton("X";
                          size = Point2D(100, 40), action = (_e) -> (count[] += 1))
    composite = WidgetComposite(Any[button])
    proj = _proj()
    iomap = print_document(proj, nothing, composite, PrinterContext())
    op = read_intent(proj, nothing, Intent(MouseClick(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation
    @test op isa InvokeActionOperation && op.action === button.action
    evaluate_operation(_WidgetButtonMockEditor(composite), op)
    @test count[] == 1
end

@testset "an ImageDocument content renders as a GraphicsImage" begin
    # A 2×2 RGBA buffer carried by an ImageMemory, so no decode/SDL is needed.
    pixels = UInt8[0xff,0x00,0x00,0xff, 0x00,0xff,0x00,0xff,
                   0x00,0x00,0xff,0xff, 0xff,0xff,0xff,0xff]
    image = ImageMemory((pixels, 2, 2))
    button = WidgetButton(image; size = Point2D(40, 40), action = (_e) -> nothing)
    iomap = print_document(_proj(), nothing, button, PrinterContext())
    canvas = iomap.output
    @test canvas isa GraphicsCanvas
    @test _canvas_has_image(canvas)
end

@testset "a label with image content renders a GraphicsImage at its natural size" begin
    pixels = UInt8[0xff,0x00,0x00,0xff, 0x00,0xff,0x00,0xff,
                   0x00,0x00,0xff,0xff, 0xff,0xff,0xff,0xff]
    label = WidgetLabel(ImageMemory((pixels, 2, 2)))
    iomap = print_document(_proj(), nothing, label, PrinterContext())
    @test _canvas_has_image(iomap.output)
end

# Stage 1, Step 1: the shared `enabled` interactivity flag. Defaults to `true`,
# is settable by keyword, and — because it is threaded through the order-sensitive
# positional constructor right after `visible` — must not shift any other field.
@testset "enabled flag: defaults true, settable, and leaves other fields intact" begin
    btn = WidgetButton("Go"; size = Point2D(120, 40))
    @test btn.enabled === true
    @test btn.visible === true                       # slot after visible not shifted
    btn_off = WidgetButton("Go"; size = Point2D(120, 40), enabled=false)
    @test btn_off.enabled === false
    @test btn_off.visible === true
    # A disabled button is still a normal document: it prints to a canvas.
    @test print_document(_proj(), nothing, btn_off, PrinterContext()).output isa GraphicsCanvas

    cb = WidgetCheckbox(true)
    @test cb.enabled === true
    @test cb.content === true                         # content slot intact
    cb_off = WidgetCheckbox(false; enabled=false)
    @test cb_off.enabled === false
    @test cb_off.content === false
end

# Stage 1, Step 2: a disabled control still prints, but its reader emits no
# operation for any pointer event — no action, no toggle, no hover/press state.
@testset "a disabled button is inert: no action, no hover/press" begin
    fired = Ref(false)
    btn = WidgetButton("Go";
                       size = Point2D(120, 40), action = (_e) -> (fired[] = true), enabled = false)
    proj = _proj()
    iomap = print_document(proj, nothing, btn, PrinterContext())
    @test iomap.output isa GraphicsCanvas                      # disabled still renders
    @test read_intent(proj, nothing, Intent(MouseClick(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation === nothing
    @test read_intent(proj, nothing, Intent(MouseDown(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation === nothing
    @test read_intent(proj, nothing, Intent(MouseMove(10, 10, MouseButtons(), ModifierKeys(); time = 0.0)), iomap).operation === nothing
    @test fired[] == false
    @test get_mouse_target(btn) === nothing && btn.pressed == false
end

@testset "a disabled checkbox swallows the toggle click" begin
    cb = WidgetCheckbox(false; enabled = false)
    proj = _proj()
    iomap = print_document(proj, nothing, cb, PrinterContext())
    @test iomap.output isa GraphicsCanvas
    @test read_intent(proj, nothing, Intent(MouseClick(:left, 5, 5, ModifierKeys(); time = 0.0)), iomap).operation === nothing
    @test cb.content === false                                # value unchanged
end

# Stage 1, Step 5: the `enabled` field is carried uniformly across the other
# interactive controls — default true, settable by keyword, and threaded through
# each order-sensitive positional constructor without shifting a neighbour field.
@testset "enabled flag is present on the other interactive widgets" begin
    @test WidgetText("x").enabled === true
    @test WidgetText("x"; enabled=false).enabled === false
    @test WidgetTextarea("x").enabled === true
    @test WidgetTextarea("x"; rows=3, enabled=false).enabled === false
    @test WidgetTextarea("x"; rows=3).rows == 3          # neighbour intact
    @test WidgetSelect("v").enabled === true
    @test WidgetSelect("v"; enabled=false).enabled === false
    @test WidgetSwitch(; checked = true).enabled === true
    @test WidgetSwitch(; checked = true, enabled=false).checked === true   # neighbour intact
    @test WidgetSlider(0.3).enabled === true
    @test WidgetSlider(0.3; enabled=false).value == 0.3        # neighbour intact
    @test WidgetToggle("t"; pressed=true).enabled === true
    @test WidgetToggle("t"; pressed=true, enabled=false).pressed === true
    @test WidgetToggleGroup(["a","b"]; selected=2).enabled === true
    @test WidgetToggleGroup(["a","b"]; selected=2).selected == 2
    @test WidgetRadioGroup(["a","b"]; selected=2).enabled === true
    @test WidgetRadioGroup(["a","b"]; selected=2, enabled=false).selected == 2
    @test WidgetMenuItem("m").enabled === true
    @test WidgetMenuItem("m"; enabled=false).enabled === false
end

# Stage 1, Step 3: the disabled surface differs from the enabled one (muted fill
# / no drop shadow). We compare the element count: an enabled resting button
# carries an extra shadow rect that the disabled one drops.
@testset "a disabled button renders flat (no shadow rect)" begin
    on  = WidgetButton("Go"; size = Point2D(120, 40))
    off = WidgetButton("Go"; size = Point2D(120, 40), enabled = false)
    proj = _proj()
    on_canvas  = print_document(proj, nothing, on,  PrinterContext()).output
    off_canvas = print_document(proj, nothing, off, PrinterContext()).output
    @test length(off_canvas.elements) < length(on_canvas.elements)
end

# A disabled Switch, Toggle and Select draw with the muted colors. The disabled
# print branch must not throw and must still produce a canvas.
@testset "disabled Switch / Toggle / Select still render via the muted branch" begin
    proj = _proj()
    for w in (WidgetSwitch(; checked = true, enabled=false),
              WidgetToggle("Bold"; pressed=true, enabled=false),
              WidgetSelect("Apple"; width=180, enabled=false))
        @test print_document(proj, nothing, w, PrinterContext()).output isa GraphicsCanvas
    end
end

# Stage 2, Step 5: the focus ring renders on the selected widget (focus = a
# non-nothing selection), adding exactly one ring element to the canvas.
@testset "focus ring renders on the selected widget" begin
    proj = _proj()
    # The focus ring is a *persistent* overlay element (present whether or not the
    # widget is focused) so a pure selection move never rebuilds the elements vector
    # — printer-locality dimension A. Focus drives its w/h from 0 (hidden; the
    # renderer skips a zero-size rect) to the full control bounds. The ring is the
    # transparent-fill (color.alpha=0) bordered (border_width>0) rect. Distinct instances per
    # case, since each ring's lazy w/h reads its own widget's live selection.
    _ring(canvas) = let els = [e isa Cell ? e[] : e for e in collect(canvas.elements)]
        i = findfirst(e -> e isa GraphicsRect && e.color.alpha == 0 && Int(e.border_width) > 0, els)
        i === nothing ? nothing : els[i]
    end
    for mk in (() -> WidgetButton("Go"; size = Point2D(80, 30)),
               () -> WidgetCheckbox(false))
        un = print_document(proj, nothing, mk(), PrinterContext()).output
        fw = mk(); getfield(fw, :selection)[] = EmptyReference()
        fo = print_document(proj, nothing, fw, PrinterContext()).output
        # Same element count in both states (the ring element is persistent)…
        @test length(collect(fo.elements)) == length(collect(un.elements))
        ru = _ring(un); rf = _ring(fo)
        @test ru !== nothing && rf !== nothing
        # …and the ring is collapsed to 0×0 when unfocused, full bounds when focused.
        @test Int(ru.w) == 0 && Int(ru.h) == 0
        @test Int(rf.w) > 0 && Int(rf.h) > 0
    end
end

# Stage 2, Step 4: Enter/Space activate the focused button/checkbox (the keystroke
# reaches the focused leaf via selection routing). Disabled leaves stay inert.
@testset "Enter/Space activate the focused button and checkbox" begin
    proj = _proj()
    btn = WidgetButton("Go"; size = Point2D(80, 30), action = (_e) -> nothing)
    biomap = print_document(proj, nothing, btn, PrinterContext())
    @test read_intent(proj, nothing, Intent(KeyPress('\n'; time = 0.0)), biomap).operation isa InvokeActionOperation
    @test read_intent(proj, nothing, Intent(KeyPress(' '; time = 0.0)), biomap).operation isa InvokeActionOperation
    dbtn = WidgetButton("Go"; size = Point2D(80, 30), action = (_e) -> nothing, enabled = false)
    @test read_intent(proj, nothing, Intent(KeyPress('\n'; time = 0.0)), print_document(proj, nothing, dbtn, PrinterContext())).operation === nothing

    cb = WidgetCheckbox(false)
    ciomap = print_document(proj, nothing, cb, PrinterContext())
    op = read_intent(proj, nothing, Intent(KeyPress(' '; time = 0.0)), ciomap).operation
    @test op isa ReplaceReferencedValueOperation && op.value == true
    @test read_intent(proj, nothing, Intent(KeyPress('\n'; time = 0.0)), ciomap).operation isa ReplaceReferencedValueOperation
    dcb = WidgetCheckbox(false; enabled = false)
    @test read_intent(proj, nothing, Intent(KeyPress(' '; time = 0.0)), print_document(proj, nothing, dcb, PrinterContext())).operation === nothing
end

# Stage 2, Step 2: first/get_last_focusable_path locate enabled interactive leaves as
# relative ∅ paths, skipping disabled ones, and recurse through containers.
@testset "first/get_last_focusable_path find enabled leaves and skip disabled" begin
    # A bare focusable leaf is its own whole-element (∅) selection.
    @test get_first_focusable_path(WidgetButton("A"; size = Point2D(80,30))) isa EmptyReference
    # A disabled leaf has no focusable path.
    @test get_first_focusable_path(WidgetButton("A"; size = Point2D(80,30), enabled=false)) === nothing
    # A display-only widget has none either.
    @test get_first_focusable_path(WidgetLabel("x")) === nothing

    comp = WidgetComposite(Any[
        WidgetButton("A"; size = Point2D(80,30)),
        WidgetButton("B"; size = Point2D(80,30), enabled=false),
        WidgetCheckbox(true),
    ])
    fp = get_first_focusable_path(comp)
    @test fp isa ConcreteReference
    @test fp.head isa FieldReferenceStep && fp.head.name == "elements"
    @test fp.tail.head isa RangeReferenceStep && fp.tail.head.start == 0      # slot 1 (enabled button)
    @test fp.tail.tail isa EmptyReference
    lp = get_last_focusable_path(comp)
    @test lp.tail.head.start == 2                                         # slot 3 (checkbox); disabled slot 2 skipped

    # Nested: the first focusable descends into the child container.
    nested = WidgetComposite(Any[
        WidgetLabel("x"),                                   # skipped (not focusable)
        WidgetComposite(Any[WidgetCheckbox(false)]),
    ])
    np = get_first_focusable_path(nested)
    @test np.head.name == "elements" && np.tail.head.start == 1          # outer slot 2
    @test np.tail.tail.head isa FieldReferenceStep && np.tail.tail.head.name == "elements"
    @test np.tail.tail.tail.head.start == 0                               # inner slot 1
end

# Regression: an embedded `ListNode` (the doubly-linked backing of text/syntax/
# collection lists) is cyclic — `prev`/`next` point at each other — so the focus
# walk recursed `next → prev → next …` forever and Tab stack-overflowed on the
# file tab/assistant examples. The objectid `visited` guard must make it terminate.
@testset "focus traversal terminates on a cyclic ListNode graph" begin
    a = ListNode("x"); b = ListNode("y")
    a.next = b; b.prev = a                                  # a ⇄ b (the prev/next cycle)
    @test get_first_focusable_path(a) === nothing               # no focusable; terminates (was StackOverflow)
    @test get_last_focusable_path(a)  === nothing
    # A focusable widget stored as a node's value is still reached (the walk doesn't loop).
    c = ListNode(WidgetButton("OK"; size = Point2D(40,20))); d = ListNode("z")
    c.next = d; d.prev = c
    @test get_first_focusable_path(c) isa ConcreteReference
end

# Stage 2, Step 3: distributed Tab traversal in the composite reader. Tab moves
# the selection to the next focusable child (skipping disabled ones); bootstrap
# focuses the first; the last child declines (no wrap yet). Shift-Tab reverses.
@testset "composite Tab advances the selection across focusable children" begin
    _mk(i) = ConcreteReference(FieldReferenceStep("elements"),
                ConcreteReference(RangeReferenceStep(i - 1, i), EmptyReference()))
    _btn(t) = WidgetButton(t; size = Point2D(80, 30))
    _slot(op) = op.path.tail.head.start + 1          # 1-based selected slot from the op
    proj = _proj()
    tab  = KeyPress('\t'; time = 0.0)
    stab = KeyPress('\t', ModifierKeys(shift=true); time = 0.0)
    _read(c, ev) = read_intent(proj, nothing, Intent(ev), print_document(proj, nothing, c, PrinterContext())).operation

    comp = WidgetComposite(Any[_btn("A"), WidgetCheckbox(true), _btn("C")])

    # Bootstrap: nothing selected (∅ on the composite) → first focusable (slot 1).
    op = _read(comp, tab)
    @test op isa ReplaceSelectionOperation && _slot(op) == 1

    getfield(comp, :selection)[] = _mk(1)
    @test _slot(_read(comp, tab)) == 2               # slot 1 → 2

    getfield(comp, :selection)[] = _mk(2)
    @test _slot(_read(comp, tab)) == 3               # slot 2 → 3

    getfield(comp, :selection)[] = _mk(3)
    @test _slot(_read(comp, tab)) == 1               # last wraps to first (top-level rule)

    getfield(comp, :selection)[] = _mk(2)
    @test _slot(_read(comp, stab)) == 1              # Shift-Tab: slot 2 → 1

    getfield(comp, :selection)[] = _mk(1)
    @test _slot(_read(comp, stab)) == 3              # Shift-Tab on first wraps to last

    # Disabled children are not Tab stops.
    comp2 = WidgetComposite(Any[_btn("A"),
              WidgetButton("B"; size = Point2D(80, 30), enabled=false), _btn("C")])
    getfield(comp2, :selection)[] = _mk(1)
    @test _slot(_read(comp2, tab)) == 3              # slot 2 skipped
end

# The start over at the ends belongs to the cycling wrapper: at the last stop,
# Tab gets no answer from the renderer alone.
@testset "Tab starts over in the cycling wrapper" begin
    _mk(i) = ConcreteReference(FieldReferenceStep("elements"),
                ConcreteReference(RangeReferenceStep(i - 1, i), EmptyReference()))
    _btn(t) = WidgetButton(t; size = Point2D(80, 30))
    _slot(op) = op.path.tail.head.start + 1
    tab  = KeyPress('\t'; time = 0.0)
    stab = KeyPress('\t', ModifierKeys(shift=true); time = 0.0)
    _renderer() = RecursiveProjection(TypeDispatchingProjection(
        WidgetToGraphics(; measure=_stub).dispatch))
    _read(proj, c, ev) = read_intent(proj, nothing, Intent(ev), print_document(proj, nothing, c, PrinterContext())).operation

    comp = WidgetComposite(Any[_btn("A"), _btn("B")])
    getfield(comp, :selection)[] = _mk(2)
    @test _read(_renderer(), comp, tab) === nothing
    cycling = FocusCyclingProjection(inner = _renderer())
    op = _read(cycling, comp, tab)
    @test op isa ReplaceSelectionOperation && _slot(op) == 1      # last starts over at first
    getfield(comp, :selection)[] = _mk(1)
    @test _slot(_read(cycling, comp, stab)) == 2                  # first starts over at last
end

# Stage 2, Step 3: the same distributed Tab in the LayoutDocument readers. Layout
# children sit under `children[i]` (vs the composite's `elements[i]`), so this
# exercises the layout-specific path shape and the cross-module focus helpers.
@testset "layout Tab advances the selection across focusable children" begin
    _mk(i) = ConcreteReference(FieldReferenceStep("children"),
                ConcreteReference(RangeReferenceStep(i - 1, i), EmptyReference()))
    _btn(t) = WidgetButton(t; size = Point2D(80, 30))
    _slot(op) = op.path.tail.head.start + 1
    # A renderer that dispatches both layout nodes and widget nodes (as the widget
    # examples do), wrapped for the start over of Tab at the ends.
    lproj = ChainingProjection(FocusCyclingProjection(inner =
        RecursiveProjection(TypeDispatchingProjection(vcat(
            LayoutToGraphics().dispatch,
            WidgetToGraphics(; measure=_stub).dispatch)))))
    tab = KeyPress('\t'; time = 0.0)
    _read(c, ev) = read_intent(lproj, nothing, Intent(ev), print_document(lproj, nothing, c, PrinterContext())).operation

    lay = VerticalLayout(Any[_btn("A"), WidgetCheckbox(true), _btn("C")]; gap=8)
    op = _read(lay, tab)                              # bootstrap → first focusable
    @test op isa ReplaceSelectionOperation && op.path.head isa FieldReferenceStep
    @test op.path.head.name == "children" && _slot(op) == 1
    getfield(lay, :selection)[] = _mk(1)
    @test _slot(_read(lay, tab)) == 2                # slot 1 → 2
    getfield(lay, :selection)[] = _mk(3)
    @test _slot(_read(lay, tab)) == 1               # last wraps to first
end

# A button laid out in a VerticalLayout must receive the raw MouseDown/MouseUp that
# drive its `pressed` cell (the depress feedback), not only the composed MouseClick.
# Before the layout routed down/up by coordinate, these fell to selection-only routing
# and — with no selection on the button — went nowhere, so a nested button never
# depressed even though its click still fired.
@testset "a button inside a layout depresses (press-down/up routed by coordinate)" begin
    button = WidgetButton("Go"; size = Point2D(120, 40), action = (_e) -> nothing)
    layout = VerticalLayout(Any[button]; gap = 8)                 # single child at origin
    proj = ChainingProjection(
        RecursiveProjection(TypeDispatchingProjection(vcat(
            LayoutToGraphics().dispatch,
            WidgetToGraphics(; measure=_stub).dispatch))))
    iomap = print_document(proj, nothing, layout, PrinterContext())

    dn = read_intent(proj, nothing, Intent(MouseDown(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation
    @test _view_state_write(dn) isa ReplaceReferencedValueOperation && _view_state_write(dn).document === button && _view_state_write(dn).value == true
    up = read_intent(proj, nothing, Intent(MouseUp(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation
    @test _view_state_write(up) isa ReplaceReferencedValueOperation && _view_state_write(up).document === button && _view_state_write(up).value == false
    # The composed click still reaches the action, as before.
    @test read_intent(proj, nothing, Intent(MouseClick(:left, 10, 10, ModifierKeys(); time = 0.0)), iomap).operation isa InvokeActionOperation
end

# A WidgetCard routes the press-down/up to the hit child, and a point on the button
# maps backward through the card, so a move onto it lights it. The button is located
# from the card's rendered child entries so the test does not hard-code the
# header/padding offset.
@testset "a button inside a card receives hover + press through the card" begin
    button = WidgetButton("Go"; size = Point2D(120, 40), action = (_e) -> nothing)
    card = WidgetCard(; title = "T", content = button, width = 240)
    proj = RecursiveProjection(TypeDispatchingProjection(vcat(
        LayoutToGraphics().dispatch,
        WidgetToGraphics(; measure=_stub).dispatch)))
    iomap = print_document(proj, nothing, card, PrinterContext())

    # Absolute centre of the button, read back from the card's child entries.
    bx = by = bw = bh = 0
    for e in getfield(iomap, :child_iomaps)[]
        e === nothing && continue
        (ex, ey, cim) = e
        cim.input === button || continue
        c = cim.output
        bx = ex + Int(c.x); by = ey + Int(c.y); bw = Int(c.w[]); bh = Int(c.h[])
    end
    @test bw > 0 && bh > 0                                        # the button was found
    cx = bx + bw ÷ 2; cy = by + bh ÷ 2

    _mtt_move!(MttDriver(proj, card), cx, cy, 1.0)
    @test get_mouse_target(button) !== nothing
    dn = read_intent(proj, nothing, Intent(MouseDown(:left, cx, cy, ModifierKeys(); time = 0.0)), iomap).operation
    @test _view_state_write(dn) isa ReplaceReferencedValueOperation && _view_state_write(dn).document === button && _view_state_write(dn).value == true
    # And a click still reaches the action through the card.
    @test read_intent(proj, nothing, Intent(MouseClick(:left, cx, cy, ModifierKeys(); time = 0.0)), iomap).operation isa InvokeActionOperation
end

# A segmented control that fills an offer must still answer a press with the
# segment the picture drew there.
#
# Its segments divide what the control was given, and its reader hit-tests a
# press against those very widths. Content-wide segments inside a filled control
# would leave the picture and the press in different places — the last segment
# would end early and a press near the right edge would answer nothing.
@testset "a filled toggle group answers a press with the segment under it" begin
    # No `target`, so a pick writes the group's own `selected` — the segment
     # index, which is what this test reads back.
    group = WidgetToggleGroup(Any["one", "two", "three"])
    proj = RecursiveProjection(TypeDispatchingProjection(vcat(
        LayoutToGraphics().dispatch,
        WidgetToGraphics(; measure=_stub).dispatch)))
    offered = with_exact_size(PrinterContext(); width = Cell(Int32(900)),
                              height = Cell(Int32(60)))
    iomap = print_document(proj, nothing, group, offered)

    @testset "it fills what it was offered" begin
        @test Int(iomap.output.w[]) == 900
        @test Int(iomap.output.h[]) == 60
        # The control IS its segments: three of them, summing to its width,
        # less the container's default border of 1 pixel and padding of 2
        # pixels on each side.
        widths = getfield(iomap, :segment_widths)[]
        @test length(widths) == 3
        @test sum(widths) == 900 - 2 * (1 + 2)
        # Each is at least its own label and they grew together.
        @test all(w -> w > 0, widths)
        @test maximum(widths) - minimum(widths) <= first(compute_text_extent(_stub, "three", _font)) + 2
    end

    @testset "a press lands where the picture drew the segment" begin
        widths = getfield(iomap, :segment_widths)[]
        left = 0
        for (i, width) in enumerate(widths)
            centre = left + width ÷ 2
            answer = read_intent(proj, nothing, Intent(MouseClick(:left, centre, 30, ModifierKeys(); time = 0.0)), iomap).operation
            # Segment 1 is already selected, and pressing the one that is on is
            # not a change — the reader says so by answering nothing.
            if i == 1
                @test answer === nothing
            else
                @test answer isa ReplaceReferencedValueOperation
                @test answer.value == i
            end
            left += width
        end
        # And the far right edge is inside the last segment, not past every one.
        answer = read_intent(proj, nothing, Intent(MouseClick(:left, 895, 30, ModifierKeys(); time = 0.0)), iomap).operation
        @test answer isa ReplaceReferencedValueOperation && answer.value == 3
    end
end

end # test_widget_button_behavior

# A button that can show two labels is as wide as the wider, whichever it shows,
# so a row with a Pause/Resume toggle does not move when the label changes.
function test_widget_button_labels()
@testset "a button is as wide as its widest label" begin
    measure = FixedMeasure(10, 18, 6, 0)
    projection = RecursiveProjection(TypeDispatchingProjection(
        WidgetToGraphics(; measure = measure).dispatch))
    width_of(button) = Int(print_document(projection, nothing, button, PrinterContext()).output.w[])
    plain_pause = WidgetButton("Pause"; size = Point2D(0, 30))
    plain_resume = WidgetButton("Resume"; size = Point2D(0, 30))
    toggle = WidgetButton("Pause"; size = Point2D(0, 30), labels = ["Pause", "Resume"])
    @test width_of(plain_pause) < width_of(plain_resume)
    @test width_of(toggle) == width_of(plain_resume)
    # The label changes, and the width does not.
    toggle.action.label = "Resume"
    @test width_of(toggle) == width_of(plain_resume)
end
end

# Tests for FocusingProjection's reified focus gestures (Ctrl+, focus out;
# Ctrl+. focus in). These characterise the firing of its
# `get_projection_gesture_bindings` table through `read_projection_gesture` —
# fire == show at the projection layer.

using ProjecturedKernel.ProjectionModule: PrinterContext

function test_focusing()
@testset "FocusingProjection gestures" begin
    ctrl = ModifierKeys(ctrl=true)
    input = [[1, 2], [3, 4]]

    # ── focus out: Ctrl+, drops the last step of the focus part ──────────────
    let fp = FocusingProjection(part_type=Vector, part=Reference(PositionReferenceStep(1)))
        iomap = print_document(fp, nothing, input, PrinterContext())
        op = read_intent(fp, nothing, Intent(KeyDown(:comma, ctrl; time = 0.0)), iomap).operation
        @test op isa ReplaceFocusPartOperation
        @test op.projection === fp
        @test op.part == EmptyReference()           # the single step was dropped
    end

    # ── focus out declines when already at the root (empty part) ─────────────
    let fp = FocusingProjection()                         # part defaults to ∅
        iomap = print_document(fp, nothing, input, PrinterContext())
        @test read_intent(fp, nothing, Intent(KeyDown(:comma, ctrl; time = 0.0)), iomap).operation === nothing
    end

    # ── focus in declines when the input has no selection to descend into ────
    let fp = FocusingProjection(part_type=Vector, part=Reference(PositionReferenceStep(1)))
        iomap = print_document(fp, nothing, input, PrinterContext())   # raw Vector: no `.selection`
        @test read_intent(fp, nothing, Intent(KeyDown(:period, ctrl; time = 0.0)), iomap).operation === nothing
    end

    # ── exact modifiers: a bare comma (no Ctrl) is not the focus-out gesture ──
    let fp = FocusingProjection(part_type=Vector, part=Reference(PositionReferenceStep(1)))
        iomap = print_document(fp, nothing, input, PrinterContext())
        @test read_intent(fp, nothing, Intent(KeyDown(:comma, ModifierKeys(); time = 0.0)), iomap).operation === nothing
    end
end

# The reactive-output invariant (PAR-STABLE-IOMAP-IDENTITY): a focus change
# re-derives `output` through the SAME iomap object — not a re-print — which is
# what lets Focusing sit inside a chain. Before the reactive conversion the eager
# `output` froze at its first value and this drifted stale silently.
@testset "FocusingProjection reactive output" begin
    input = [[1, 2], [3, 4]]
    fp = FocusingProjection(part=Reference(ElementReferenceStep(1)))
    iomap = print_document(fp, nothing, input, PrinterContext())
    id = objectid(iomap)
    @test iomap.output === input[1]                       # focused on the first element
    fp.part = Reference(ElementReferenceStep(2))           # ReplaceFocusPartOperation's effect
    @test iomap.output === input[2]                       # re-derived reactively, no re-print
    @test objectid(iomap) === id                          # same iomap object throughout
end
end

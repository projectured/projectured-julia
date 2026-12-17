# `PrinterContext` — the range that a parent gives on each axis.
#
# Confirms:
# - the three states of an axis: exact (the minimum and the maximum are one
#   cell), bounded (a maximum and no minimum) and free (neither);
# - each helper changes only the axis it is given, and keeps the other;
# - `get_exact_width` / `get_exact_height` read the extent of an exact range and
#   `nothing` otherwise;
# - `with_free_axis` takes the axis `:x` or `:y`, and throws for any other;
# - a child context, a new clock and a new property keep the ranges;
# - the space of an offer is 0 at the root, a function that makes an offer states
#   it and gives 0 where it states none, and a child context, a new clock and a
#   new property keep it;
# - `with_inner_size` keeps the state of each axis and reduces each extent, and
#   `with_size_range` sets both ends of an axis;
# - `get_property` reads a property with a default, and `with_property` copies;
# - a child context of a document records the type of each node;
# - the path of a context is a cell: a fixed path is an `ImmutableCell`, and the
#   child of a path that can move follows it, as does a path derived from it.

using Test
using ProjecturedKernel.ProjectionModule: PrinterContext, make_child_context, with_exact_size,
    with_bounded_size, get_exact_width, get_exact_height, with_free_axis, with_clock,
    with_property, with_inner_size, with_size_range, get_property, make_reference_cell
using ProjecturedKernel.CellModule: Cell, ImmutableCell, @computation
using ProjecturedKernel.ClockModule: Clock
using ProjecturedKernel.DocumentModule: @document
using ProjecturedKernel.ReferenceModule: EmptyReference, FieldReferenceStep, Reference,
    strip_reference_types, get_reference_node_type, is_fully_typed_reference,
    ElementReferenceStep, extend_reference, get_reference_steps

@document struct ContextProbeLeaf
    text::String
end

function test_printer_context_range()
@testset "PrinterContext range" begin

    @testset "a root context is exact on each axis it is given" begin
        width, height = Cell(500), Cell(300)
        ctx = PrinterContext(EmptyReference(), width, height, Dict{Symbol,Any}())
        @test ctx.minimum_width === width && ctx.maximum_width === width
        @test ctx.minimum_height === height && ctx.maximum_height === height
        @test get_exact_width(ctx) === width
        @test get_exact_height(ctx) === height
    end

    @testset "a context with no size is free on both axes" begin
        ctx = PrinterContext()
        @test ctx.minimum_width === nothing && ctx.maximum_width === nothing
        @test ctx.minimum_height === nothing && ctx.maximum_height === nothing
        @test get_exact_width(ctx) === nothing
    end

    @testset "a bounded axis has an edge and no minimum, and is no slot" begin
        height = Cell(300)
        ctx = PrinterContext(EmptyReference(), Cell(500), height, Dict{Symbol,Any}())
        edge = Cell(400)
        bounded = with_bounded_size(ctx; width = edge)
        @test bounded.minimum_width === nothing
        @test bounded.maximum_width === edge
        @test get_exact_width(bounded) === nothing
        @test get_exact_height(bounded) === height        # the other axis keeps its range
    end

    @testset "an exact axis is one cell" begin
        slot = Cell(200)
        exact = with_exact_size(with_bounded_size(PrinterContext(); height = Cell(90)); width = slot)
        @test exact.minimum_width === slot && exact.maximum_width === slot
        @test get_exact_width(exact) === slot
        @test exact.minimum_height === nothing && exact.maximum_height[] == 90
    end

    @testset "with_free_axis frees one axis and keeps the other" begin
        edge = Cell(120)
        ctx = with_bounded_size(PrinterContext(EmptyReference(), Cell(500), Cell(300), Dict{Symbol,Any}());
                                height = edge)
        free = with_free_axis(ctx, :x)
        @test free.minimum_width === nothing && free.maximum_width === nothing
        @test free.minimum_height === nothing && free.maximum_height === edge
        @test_throws ArgumentError with_free_axis(ctx, :z)
    end

    @testset "a child context, a clock and a property keep the ranges" begin
        edge = Cell(250)
        ctx = with_bounded_size(PrinterContext(); width = edge)
        for derived in (make_child_context(ctx, FieldReferenceStep("children")),
                        with_clock(ctx, Clock()), with_property(ctx, :theme, :dark))
            @test derived.minimum_width === nothing
            @test derived.maximum_width === edge
        end
    end

    @testset "the function that makes an offer states its space, and a child context keeps it" begin
        root = PrinterContext(EmptyReference(), Cell(500), Cell(300), Dict{Symbol,Any}())
        @test root.space == (0, 0, 0, 0)
        space = (8, 4, 8, 2)
        given = with_exact_size(root; width = Cell(200), space)
        @test given.space == space
        for derived in (make_child_context(given, FieldReferenceStep("children")),
                        with_clock(given, Clock()), with_property(given, :theme, :dark))
            @test derived.space == space
        end
        for offer in (with_exact_size(given; width = Cell(100)), with_bounded_size(given; width = Cell(100)),
                      with_size_range(given; width = (nothing, Cell(100))),
                      with_inner_size(given; width = 16), with_free_axis(given, :y))
            @test offer.space == (0, 0, 0, 0)
        end
        @test with_bounded_size(root; width = Cell(100), space).space == space
        @test with_size_range(root; space).space == space
        @test with_inner_size(root; width = 16, space).space == space
        @test with_free_axis(root, :x; space).space == space
    end

    # A container passes its range on to its content less its margin: each axis
    # keeps its state, and each extent is reduced and never goes under 0.
    @testset "an inner size is the range less an inset, in the same state" begin
        width, edge = Cell(100), Cell(50)
        ctx = with_bounded_size(PrinterContext(EmptyReference(), width, nothing,
                                               Dict{Symbol,Any}()); height = edge)
        inner = with_inner_size(ctx; width = 10, height = Cell(5))
        @test inner.minimum_width === inner.maximum_width
        @test get_exact_width(inner)[] == 90
        @test inner.minimum_height === nothing && inner.maximum_height[] == 45
        # The inner extent follows the outer one.
        width[] = 200
        @test get_exact_width(inner)[] == 190
        # A free axis stays free, and an inset larger than the extent gives 0.
        free = with_inner_size(PrinterContext(); width = 10)
        @test free.minimum_width === nothing && free.maximum_width === nothing
        @test get_exact_width(with_inner_size(ctx; width = 500))[] == 0
        ranged = with_size_range(PrinterContext(); width = (Cell(20), Cell(100)))
        narrowed = with_inner_size(ranged; width = 30)
        @test (narrowed.minimum_width[], narrowed.maximum_width[]) == (0, 70)
    end

    @testset "a size range sets both ends of the axes that it gets" begin
        height = Cell(300)
        ctx = PrinterContext(EmptyReference(), Cell(500), height, Dict{Symbol,Any}())
        lower, upper = Cell(10), Cell(90)
        ranged = with_size_range(ctx; width = (lower, upper))
        @test ranged.minimum_width === lower && ranged.maximum_width === upper
        @test get_exact_width(ranged) === nothing
        @test get_exact_height(ranged) === height        # the other axis keeps its range
        freed = with_size_range(ctx; height = (nothing, nothing))
        @test freed.minimum_height === nothing && freed.maximum_height === nothing
    end

    @testset "a property is read with a default, and a copy keeps it apart" begin
        ctx = PrinterContext()
        @test get_property(ctx, :theme) === nothing
        @test get_property(ctx, :theme, :light) === :light
        dark = with_property(ctx, :theme, :dark)
        @test get_property(dark, :theme) === :dark
        # The parent and a sibling do not see the property.
        @test get_property(ctx, :theme) === nothing
        @test get_property(with_property(ctx, :focus, true), :theme) === nothing
    end

    @testset "a child context of a document records the type of each node" begin
        leaf = ContextProbeLeaf("text", nothing)
        ctx = with_bounded_size(PrinterContext(); width = Cell(250))
        child = make_child_context(ctx, leaf, FieldReferenceStep("text"))
        @test strip_reference_types(child.reference[]) ==
              Reference(FieldReferenceStep("text"))
        @test child.reference[].type === get_reference_node_type(leaf)
        @test is_fully_typed_reference(child.reference[])
        @test child.maximum_width === ctx.maximum_width
        # The steps alone record no type.
        untyped = make_child_context(ctx, FieldReferenceStep("text"))
        @test untyped.reference[].type === nothing
        # A whole reference is the reference of the child as it is.
        reference = Reference(FieldReferenceStep("other"))
        @test make_child_context(ctx, reference).reference[] === reference
    end

    @testset "the path is a cell, and the child of a path that moves follows it" begin
        # A fixed path, and the path of its child, are computed at once.
        rows = make_child_context(PrinterContext(), FieldReferenceStep("rows"))
        @test rows.reference isa ImmutableCell
        @test rows.reference[] == Reference(FieldReferenceStep("rows"))
        # A row of a list names its place by its count from the head, which moves.
        count = Cell(3)
        row = make_child_context(rows,
            Cell(@computation extend_reference(rows.reference[], ElementReferenceStep(count[]))))
        name = make_child_context(row, FieldReferenceStep("name"))
        @test !(name.reference isa ImmutableCell)
        seen = Cell(@computation name.reference[])
        @test seen[] == Reference(FieldReferenceStep("rows"), ElementReferenceStep(3),
                                  FieldReferenceStep("name"))
        count[] = 2
        @test seen[] == Reference(FieldReferenceStep("rows"), ElementReferenceStep(2),
                                  FieldReferenceStep("name"))
        # A path derived from the path of a context follows it, and is fixed
        # where that path is fixed.
        index = make_reference_cell(reference -> get_reference_steps(reference)[2], name)
        @test index[] == ElementReferenceStep(2)
        count[] = 5
        @test index[] == ElementReferenceStep(5)
        @test make_reference_cell(length ∘ get_reference_steps, rows) isa ImmutableCell
    end

end
end # test_printer_context_range

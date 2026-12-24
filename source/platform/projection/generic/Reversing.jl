# Fragment of `ProjectionAlgebraModule`.
#
# Domain-independent projection that reverses the order of elements in a
# collection document. The reversed list keeps the element type of a `CellVector`
# input.
"""
    ReversingProjection()

A generic projection that reverses the order of elements in the input collection.

# Example

    rev = ReversingProjection()
    result = print_document(rev, [1, 2, 3])  # [3, 2, 1]
"""
struct ReversingProjection <: Projection end

function print_document(p::ReversingProjection, recursion, input, ctx::PrinterContext)
    recursion = something(recursion, IdentityProjection())
    # Children are projected in input order and reconciled by identity, so a
    # structural edit rebuilds only moved slots (PAR-STABLE-IOMAP-IDENTITY).
    child_iomaps = make_reconciled_child_iomaps_cell(
        () -> input,
        (index, x) -> print_child(recursion, x,
            make_element_context(ctx, index, i -> (ElementReferenceStep(i),))))
    # Output is the reversed child outputs, derived reactively into a persistent
    # CellVector: the IoMap keeps its identity while the output tracks input edits.
    output = CellVector{input isa CellVector ? eltype(input) : Any}(
        @computation reverse([im.output for im in child_iomaps[]]))
    iomap = ChildrenIoMap(p, input, output, child_iomaps)
    # The output holds the forward image of the paths of the input, with the indices
    # reversed by the forward map.
    set_output_path_computations!(output, input, path -> map_reference_forward(p, iomap, path))
    iomap
end

function map_reference_forward(p::ReversingProjection, iomap::ChildrenIoMap, reference)
    @reference_case reference begin
        [i].rest... => begin
            n = length(iomap.input)
            (i < 1 || i > n) && return nothing
            elem_iomap = iomap.child_iomaps[i]
            mapped_tail = map_reference_forward(elem_iomap.projection, elem_iomap, rest)
            mapped_tail === nothing && return nothing
            # The rebuilt element step descends from the reversed output
            # collection; type its node against it. `mapped_tail` already
            # carries the child's own types.
            ConcreteReference(get_reference_node_type(iomap.output),
                                  ElementReferenceStep(n + 1 - i), mapped_tail)
        end
        __ => @invoke map_reference_forward(p::Projection, iomap, reference)
    end
end

function map_reference_backward(p::ReversingProjection, iomap::ChildrenIoMap, reference)
    @reference_case reference begin
        [i].rest... => begin
            n = length(iomap.output)
            (i < 1 || i > n) && return nothing
            elem_iomap = iomap.child_iomaps[n + 1 - i]
            mapped_tail = map_reference_backward(elem_iomap.projection, elem_iomap, rest)
            mapped_tail === nothing && return nothing
            # Backward: the rebuilt step descends from the input collection.
            ConcreteReference(get_reference_node_type(iomap.input),
                                  ElementReferenceStep(n + 1 - i), mapped_tail)
        end
        __ => @invoke map_reference_backward(p::Projection, iomap, reference)
    end
end

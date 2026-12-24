# Fragment of `ProjectionAlgebraModule`.
#
# Domain-independent projection that restricts a collection document to the
# subset of elements matching a given predicate. The kept `CellVector` keeps the
# element type of its input.
# `kept_indices` and `output` are computed cells for a reactive `CellVector`
# input, so the IoMap keeps its identity while the kept subset tracks the input
# (PAR-STABLE-IOMAP-IDENTITY); `iomap.kept_indices` reads the current vector.
@iomap struct FilteringIoMap
    projection::Any
    input::Any
    output::Any
    kept_indices::Any
end

"""
    FilteringProjection(; predicate=Returns(true))

A generic projection that filters the elements in the input collection,
keeping only those for which `predicate(element)` returns `true`.

# Example

    fp = FilteringProjection(predicate=x -> x > 0)
    result = print_document(fp, [-1, 2, -3, 4])  # [2, 4]
"""
struct FilteringProjection <: Projection
    predicate::Function
end

FilteringProjection(; predicate::Function=Returns(true)) =
    FilteringProjection(predicate)

function print_document(p::FilteringProjection, recursion, input::CellVector,
                        ctx::PrinterContext)
    kept = Cell(@computation Int[i for i in 1:length(input) if p.predicate(input[i])])
    output = CellVector{eltype(input)}(@computation [input[i] for i in kept[]])
    set_output_path_computations!(output, input, identity)
    FilteringIoMap(p, input, output, kept)
end

function print_document(p::FilteringProjection, recursion, input::Vector{Cell},
                        ctx::PrinterContext)
    kept_indices = Int[i for (i, c) in enumerate(input) if p.predicate(c)]
    output = Cell[input[i] for i in kept_indices]
    FilteringIoMap(p, input, output, kept_indices)
end

function print_document(p::FilteringProjection, recursion, input, ctx::PrinterContext)
    kept_indices = findall(p.predicate, input)
    output = input[kept_indices]
    FilteringIoMap(p, input, output, kept_indices)
end

function map_reference_forward(p::FilteringProjection, iomap::FilteringIoMap, reference)
    @reference_case reference begin
        [i].rest... => begin
            j = findfirst(==(i), iomap.kept_indices)
            j === nothing && return nothing
            ConcreteReference(get_reference_node_type(iomap.output), ElementReferenceStep(j), rest)
        end
        __ => @invoke map_reference_forward(p::Projection, iomap, reference)
    end
end

function map_reference_backward(p::FilteringProjection, iomap::FilteringIoMap, reference)
    @reference_case reference begin
        [j].rest... => begin
            (j < 1 || j > length(iomap.kept_indices)) && return nothing
            ConcreteReference(get_reference_node_type(iomap.input), ElementReferenceStep(iomap.kept_indices[j]), rest)
        end
        __ => @invoke map_reference_backward(p::Projection, iomap, reference)
    end
end

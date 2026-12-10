# The two laws of the reference maps of a projection, checked on each IO map of a print.
# `F` is `map_reference_forward` and `B` is `map_reference_backward` of one IO map:
#
#   1. The image stays. `F(r)` names a part of the output. When it is a place, `B(F(r))`
#      has an answer, and the image of that answer is `F(r)`.
#   2. An answer comes back. `B(o)` names a part of the input, or it has no answer. The
#      answer has an image. When that image is a place, `B` of it gives the answer again.
#
# A place is an image that a reader can give to `B`. A band of a text
# (`TextSpanReferenceStep`) says only where to paint, so it is no place. An IO map whose
# output is a graphics document is not checked: there `B` takes a point.

using ProjecturedKernel.CellModule: AbstractCell
using ProjecturedKernel.IoMapModule: IoMap
using ProjecturedPlatform.GraphicsModule: GraphicsDocument
using ProjecturedPlatform.StyleModule: StyleColor, StyleFont, StyleText
using ProjecturedPlatform.TextModule: TextDocument, TextSpanReferenceStep

using ProjecturedKernel.IoMapModule: get_iomap_input, get_iomap_output, get_iomap_projection
using ProjecturedKernel.ProjectionModule: Projection, ProjectionReferenceStep

"""
    ReferenceRoundTripFault(iomap, law, message)

A reference at which the two reference maps of `iomap` break a law: `law` is `:image`
for a reference of the input and `:answer` for a reference of the output. `message`
says the references that the maps gave.
"""
struct ReferenceRoundTripFault
    iomap::Any
    law::Symbol
    message::String
end

# ── References ───────────────────────────────────────────────────────────────

# The path without its types, also inside an introduced step.
_strip_every_type(path::ConcreteReference) =
    ConcreteReference(_strip_every_type(path.head), _strip_every_type(strip_reference_types(path.tail)))
_strip_every_type(step::ProjectionReferenceStep) =
    ProjectionReferenceStep(step.projection, _strip_every_type(strip_reference_types(step.output_path)))
_strip_every_type(other) = other isa Reference ? strip_reference_types(other) : other

_is_same_reference(a, b) = _strip_every_type(a) == _strip_every_type(b)

# Whether `reference` says only where to paint, so no reader gives it to a backward map.
_is_drawing(reference) = any(step -> step isa TextSpanReferenceStep, get_reference_steps(reference))

# Whether `reference` names a part of `document`. A caret or a range in a text counts
# characters, also over the lines of a block, so it is a part with no element. An
# introduced step names a part that the document does not hold.
function _is_reference_into(document, reference)
    node = document
    for step in get_reference_steps(reference)
        step isa ProjectionReferenceStep && return true
        step isa ARangeReferenceStep && (node isa TextDocument || !(node isa Document)) && return true
        node = evaluate_reference(node, Reference(step), _NoPart())
        node isa _NoPart && return false
    end
    true
end

struct _NoPart end

_format_round_trip(references...) =
    join((sprint(show, _strip_every_type(reference); context = :compact => true) for reference in references), " -> ")

# The references that the check tries in `document`: each caret, the whole of each text
# in both directions, and each whole part, at most `limit` of each kind, spread evenly.
# With `styles = false` it tries no style below the root: a style in an output says how a
# part is drawn, and no gesture selects it.
function _collect_round_trip_references(document, limit; styles = true)
    texts = Pair{Reference,Int}[]
    _walk_document(document, EmptyReference(), (_, _) -> nothing,
                   (path, count) -> count > 0 && push!(texts, path => count), Set{UInt64}())
    skipped = styles ? Reference[] :
        filter(path -> path isa ConcreteReference,
               collect_tree_selections(document; is_node = node -> node isa Union{StyleColor,StyleFont,StyleText}))
    is_tried(path) = !any(style -> style == path || is_reference_prefix(style, path), skipped)
    choose(items; get_path = identity) = _spread_evenly(filter(is_tried ∘ get_path, items), limit)
    references = Reference[annotate_reference_types(document, path)
                           for paths in (collect_position_selections(document), collect_tree_selections(document))
                           for path in choose(paths)]
    for (path, count) in choose(texts; get_path = first), direction in (:forward, :backward)
        push!(references, _make_range_reference(document, path, RangeReferenceStep(0, count, direction)))
    end
    references
end

# The reference to the range `step` of the text at `path`, with the types that a gesture
# gives it: the node at the end of a range is a `Position`.
function _make_range_reference(document, path, step)
    text_type = get_reference_node_type(evaluate_reference(document, path))
    concat_references(annotate_reference_types(document, path),
                      ConcreteReference(text_type, step, EmptyReference(Position)))
end

_spread_evenly(items, limit) =
    length(items) <= limit ? items : items[round.(Int, range(1, length(items); length = limit))]

# ── The laws ─────────────────────────────────────────────────────────────────

# What breaks the first law at `reference` of the input of `iomap`, as a text, or `nothing`.
function _find_image_fault(iomap, reference)
    projection = iomap.projection
    image = answer = again = nothing
    try
        image = map_reference_forward(projection, iomap, reference)
        image === nothing && return nothing
        _is_reference_into(iomap.output, image) ||
            return "the image names no part of the output: $(_format_round_trip(reference, image))"
        _is_drawing(image) && return nothing
        answer = map_reference_backward(projection, iomap, image)
        answer === nothing && return "the image has no answer: $(_format_round_trip(reference, image, nothing))"
        again = map_reference_forward(projection, iomap, answer)
        again !== nothing && _is_same_reference(again, image) && return nothing
        "the answer has another image: $(_format_round_trip(reference, image, answer, again))"
    catch exception
        exception isa InterruptException && rethrow()
        "a map throws $(_format_exception(exception)): $(_format_round_trip(reference, image, answer))"
    end
end

# What breaks the second law at `reference` of the output of `iomap`, as a text, or `nothing`.
function _find_answer_fault(iomap, reference)
    projection = iomap.projection
    answer = image = again = nothing
    try
        answer = map_reference_backward(projection, iomap, reference)
        answer === nothing && return nothing
        _is_reference_into(iomap.input, answer) ||
            return "the answer names no part of the input: $(_format_round_trip(reference, answer))"
        image = map_reference_forward(projection, iomap, answer)
        image === nothing && return "the answer has no image: $(_format_round_trip(reference, answer, nothing))"
        _is_drawing(image) && return nothing
        again = map_reference_backward(projection, iomap, image)
        again !== nothing && _is_same_reference(again, answer) && return nothing
        "the answer does not come back: $(_format_round_trip(reference, answer, image, again))"
    catch exception
        exception isa InterruptException && rethrow()
        "a map throws $(_format_exception(exception)): $(_format_round_trip(reference, answer, image))"
    end
end

_format_exception(exception) = first(split(sprint(showerror, exception), '\n'))

# ── IO maps ──────────────────────────────────────────────────────────────────

# The IO maps that `iomap` holds itself, in the order of its fields. An IO map that a
# child holds is not one of them.
function _collect_child_iomaps(iomap)
    found = Any[]
    seen = Base.IdSet{Any}()
    for name in fieldnames(typeof(iomap))
        name in (:projection, :input, :output) || _collect_held_iomaps!(found, getfield(iomap, name), seen)
    end
    found
end

function _collect_held_iomaps!(found, value, seen)
    value isa Union{Nothing,Number,Symbol,AbstractString,Function,Type,Module,Reference,ReferenceStep,
                    Projection,Document} && return found
    ismutable(value) && (value in seen ? (return found) : push!(seen, value))
    if value isa IoMap
        push!(found, value)
    elseif value isa AbstractCell
        _collect_held_iomaps!(found, value[], seen)
    elseif value isa Union{AbstractVector,Tuple,NamedTuple}
        foreach(item -> _collect_held_iomaps!(found, item, seen), value)
    elseif value isa AbstractDict
        foreach(item -> _collect_held_iomaps!(found, item, seen), values(value))
    else
        foreach(name -> _collect_held_iomaps!(found, getfield(value, name), seen), fieldnames(typeof(value)))
    end
    found
end

# `iomap` and each IO map below it, a parent before its children, at most `limit`: a lazy
# list has no last child.
function _collect_iomaps(iomap; limit = 20_000)
    found = Any[iomap]
    seen = Base.IdSet{Any}(found)
    for parent in found
        for child in _collect_child_iomaps(parent)
            length(found) < limit || return found
            child in seen || (push!(seen, child); push!(found, child))
        end
    end
    found
end

# Whether an IO map of `below`, those below `iomap`, breaks the same law at the part of
# `reference` that is in its own document. `get_document` reads the document of an IO map
# that the law starts from: the input for the first law, the output for the second.
function _is_fault_below(find_fault, get_document, iomap, below, reference)
    node, rest = get_document(iomap), reference
    while true
        for child in below
            get_document(child) === node && find_fault(child, rest) !== nothing && return true
        end
        rest isa ConcreteReference || return false
        node = evaluate_reference(node, ConcreteReference(rest.head, EmptyReference()), nothing)
        node === nothing && return false
        rest = rest.tail
    end
end

# ── The check ────────────────────────────────────────────────────────────────

# Whether the laws are for `iomap`: a projection made it, and its output is no drawing.
_is_document_stage(iomap) =
    get_iomap_projection(iomap) isa Projection && !(get_iomap_output(iomap) isa GraphicsDocument)

# The IO maps of `iomaps` that the check tries: at most `limit` of each projection type,
# because the laws are laws of a projection.
function _choose_document_stages(iomaps, limit)
    groups = Dict{Any,Vector{Any}}()
    for iomap in iomaps
        _is_document_stage(iomap) &&
            push!(get!(() -> Any[], groups, Base.typename(typeof(iomap.projection))), iomap)
    end
    chosen = Base.IdSet{Any}(stage for group in values(groups) for stage in _spread_evenly(group, limit))
    filter(in(chosen), iomaps)
end

"""
    find_reference_round_trip_faults(iomap; limit = 100, stage_limit = 20)
        -> Vector{ReferenceRoundTripFault}

Each reference at which an IO map of the print `iomap` breaks a law of its two reference
maps. The check tries at most `stage_limit` IO maps of each projection, and at most
`limit` carets, `limit` texts and `limit` whole parts of the input and of the output of
each one.

A parent gives the rest of a path to its child, so the fault of a child shows in each IO
map above it. The check reports only the IO map that makes the fault.
"""
function find_reference_round_trip_faults(iomap; limit = 100, stage_limit = 20)
    faults = ReferenceRoundTripFault[]
    for stage in _choose_document_stages(_collect_iomaps(iomap), stage_limit)
        below = nothing
        for (law, find_fault, get_document) in ((:image, _find_image_fault, get_iomap_input),
                                                (:answer, _find_answer_fault, get_iomap_output))
            for reference in _collect_round_trip_references(get_document(stage), limit; styles = law === :image)
                message = find_fault(stage, reference)
                message === nothing && continue
                below === nothing && (below = _collect_iomaps(stage)[2:end])
                _is_fault_below(find_fault, get_document, stage, below, reference) ||
                    push!(faults, ReferenceRoundTripFault(stage, law, message))
            end
        end
    end
    faults
end

# The projection that makes `fault`, the law and the references, as one line.
_format_round_trip_fault(fault) =
    "$(nameof(typeof(fault.iomap.projection))), law :$(fault.law): $(fault.message)"

"""
    test_reference_round_trip(label, document, projection; limit = 100, broken = nothing)
    test_reference_round_trip(example)

Print `document` with `projection`, and assert the two laws of the reference maps on
each IO map of the print whose output is no drawing
([`find_reference_round_trip_faults`](@ref)). `broken` is a predicate of the line of a
fault: it names the known faults.
"""
function test_reference_round_trip(label, document, projection; limit = 100, broken = nothing)
    @testset "$label" begin
        lines = map(_format_round_trip_fault,
                    find_reference_round_trip_faults(print_document(projection, document); limit))
        @test all(line -> broken !== nothing && broken(line), lines)
        for line in lines
            broken !== nothing && broken(line) ? (@test_broken false) : @warn "[$label] $line"
        end
    end
end

test_reference_round_trip(example::Example) =
    test_reference_round_trip(example.name, example.make_document(), example.make_projection())

# ── The test of the check ────────────────────────────────────────────────────

module _RoundTripProbe
    import ProjecturedKernel.DocumentModule: Document, var"@document"
    import ProjecturedKernel.CellModule: Cell, Computation
    import ProjecturedKernel.IoMapModule: SimpleIoMap
    import ProjecturedKernel.ProjectionModule: Projection, print_document, map_reference_forward,
                                               map_reference_backward
    import ProjecturedKernel.ProjectionModule: var"@projection", var"@projection_template"
    using ProjecturedKernel.ReferenceModule
    using ProjecturedPlatform.CollectionModule: CellVector
    using ProjecturedPlatform.PrimitiveModule: PrimitiveString
    using ProjecturedPlatform.SyntaxModule: PrimitiveStringToSyntaxLeaf, SyntaxNode

    # A parent whose maps the template makes.
    @document struct Shelf <: Document
        items::CellVector
    end

    @projection struct ShelfToSyntaxNode <: Projection end
    @projection_template ShelfToSyntaxNode Shelf (p, doc) -> SyntaxNode(collection(:items))

    # A string printed as `PrimitiveStringToSyntaxLeaf` does, with maps that have the one
    # fault that `fault` names, or none for `:none`.
    struct FaultyStringToSyntaxLeaf <: Projection
        fault::Symbol
    end

    const _LEAF = PrimitiveStringToSyntaxLeaf()

    print_document(p::FaultyStringToSyntaxLeaf, recursion, string::PrimitiveString, context) =
        SimpleIoMap(p, string, print_document(_LEAF, recursion, string, context).output)

    function map_reference_forward(p::FaultyStringToSyntaxLeaf, iomap, reference)
        p.fault === :whole_has_no_image && reference isa EmptyReference && return nothing
        p.fault === :forward_throws && error("no map")
        map_reference_forward(_LEAF, iomap, reference)
    end

    function map_reference_backward(p::FaultyStringToSyntaxLeaf, iomap, reference)
        p.fault === :image_has_no_answer && reference isa ConcreteReference && return nothing
        p.fault === :answer_names_no_part && reference isa ConcreteReference &&
            return Reference(FieldReferenceStep("no_such_field"))
        if p.fault === :caret_moves && reference isa ConcreteReference && reference.tail isa ConcreteReference
            return map_reference_backward(_LEAF, iomap, annotate_reference_types(iomap.output,
                Reference(FieldReferenceStep("value"), PositionReferenceStep(0))))
        end
        map_reference_backward(_LEAF, iomap, reference)
    end
end

function test_reference_round_trip_check()
@testset "the check of the round trip finds the projection that breaks a law" begin
    FaultyLeaf = _RoundTripProbe.FaultyStringToSyntaxLeaf
    find_faults(projection, document) = find_reference_round_trip_faults(print_document(projection, document))

    @testset "it tries each caret, each range in both directions and each whole part" begin
        references = strip_reference_types.(_collect_round_trip_references(PrimitiveString("ab"), 100))
        value(step) = Reference(FieldReferenceStep("value"), step)
        for step in (PositionReferenceStep(0), PositionReferenceStep(1), PositionReferenceStep(2),
                     RangeReferenceStep(0, 2, :forward), RangeReferenceStep(0, 2, :backward))
            @test value(step) in references
        end
        @test EmptyReference() in references
    end

    @testset "maps that agree have no fault" begin
        @test isempty(find_faults(FaultyLeaf(:none), PrimitiveString("ab")))
    end

    @testset "it finds $fault" for (fault, law, text) in (
            (:whole_has_no_image, :answer, "the answer has no image"),
            (:image_has_no_answer, :image, "the image has no answer"),
            (:answer_names_no_part, :answer, "the answer names no part of the input"),
            (:caret_moves, :image, "the answer has another image"),
            (:forward_throws, :image, "a map throws no map"))
        found = find_faults(FaultyLeaf(fault), PrimitiveString("ab"))
        @test any(f -> f.law === law && startswith(f.message, text), found)
    end

    @testset "a fault of a child is the fault of the child alone" begin
        Shelf = _RoundTripProbe.Shelf
        projection = RecursiveProjection(TypeDispatchingProjection(
            Shelf => _RoundTripProbe.ShelfToSyntaxNode(), PrimitiveString => FaultyLeaf(:whole_has_no_image)))
        shelf(items...) = Shelf(CellVector([items...]), nothing)
        found = find_faults(projection, shelf(PrimitiveString("ab"), shelf(PrimitiveString("c"))))
        @test length(found) == 2
        @test all(f -> f.iomap.projection isa FaultyLeaf, found)
    end
end
end

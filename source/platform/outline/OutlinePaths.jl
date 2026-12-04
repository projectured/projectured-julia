# Fragment of `OutlineModule` — the paths of an outline: the places of the output
# that hold a document of the input, and the routing of the selection and of the
# pointer to every part of the output.
#
# A projection of an outline builds its output in one computation, and the slots
# of the same build say where each document of the input sits. So the maps need
# no other state than the slots, and a new build brings new slots with it.

"""
    OutlineSlot(input, output; whole = false)

A place in the output of an outline that holds a document of the input: `input`
is the path of the document from the input, as a vector of steps, and `output`
its path from the output. A slot maps a place inside it to the same place inside
the other side, such as a range of a text.

A `whole` slot is a record and the row that draws it. The record maps to the row,
and a place inside the row that no slot before it holds, such as its mark, its
time or the gap between two parts, maps back to the record. So a press on a part
that the view drew names the record, and a menu that such a part opens belongs to
the record. A path inside the record that no slot holds maps to nothing.
"""
struct OutlineSlot
    input::Vector{Any}
    output::Vector{Any}
    whole::Bool
end

OutlineSlot(input, output; whole::Bool = false) = OutlineSlot(collect(Any, input), collect(Any, output), whole)

_is_same_outline_step(a::FieldReferenceStep, b::FieldReferenceStep) = a.name == b.name
_is_same_outline_step(a::RangeReferenceStep, b::RangeReferenceStep) = a.start == b.start && a.stop == b.stop
_is_same_outline_step(::Any, ::Any) = false

_has_outline_prefix(steps, prefix) =
    length(steps) >= length(prefix) && all(_is_same_outline_step(steps[i], prefix[i]) for i in eachindex(prefix))

_make_outline_reference(steps) =
    foldr((step, tail) -> ConcreteReference(step, tail), steps; init = EmptyReference())

# The path on the other side of the place that `steps` names, through the first
# slot that holds it, or `nothing`. A whole slot maps only the record forward, and
# any place inside its row back to the record.
function _map_outline_steps(slots, steps, from::Symbol, to::Symbol)
    for slot in slots
        prefix = getfield(slot, from)
        _has_outline_prefix(steps, prefix) || continue
        if slot.whole
            from === :input && length(steps) != length(prefix) && continue
            return _make_outline_reference(getfield(slot, to))
        end
        return _make_outline_reference(vcat(getfield(slot, to), steps[(length(prefix) + 1):end]))
    end
    nothing
end

"""
    map_outline_forward(slots, reference) -> Reference or nothing

The path in the output of the place that `reference`, a path in the input, names,
through the first of `slots` that holds it; the empty path for the input itself,
and `nothing` for a place that no slot holds.
"""
function map_outline_forward(slots, reference)
    steps = collect(get_reference_steps(strip_reference_types(reference)))
    isempty(steps) && return EmptyReference()
    _map_outline_steps(slots, steps, :input, :output)
end

"""
    map_outline_backward(slots, reference; introduce = nothing) -> Reference or nothing

The path in the input of the place that `reference`, a path in the output, names,
through the first of `slots` that holds it, or `nothing` for a part that the view
drew.

A text that the view drew inside the row of a whole slot, such as the id or the
time of a record, is a part of the output of the view. With `introduce`, a
function of the path of the record in the input and of `reference`, a place in
the row maps to the record and the step of the view that `introduce` answers, so
an Alt+click puts the caret into that text and an Alt+double click selects it. When
`introduce` answers `nothing`, as for the mark of the row or a gap, the place maps
to the record.
"""
function map_outline_backward(slots, reference; introduce = nothing)
    steps = collect(get_reference_steps(strip_reference_types(reference)))
    if introduce !== nothing
        slot = _find_outline_slot(slots, steps, :output)
        if slot !== nothing && slot.whole && length(steps) > length(slot.output)
            record = _make_outline_reference(slot.input)
            drawn = introduce(record, reference)
            drawn === nothing || return concat_references(record, drawn)
        end
    end
    _map_outline_steps(slots, steps, :output, :input)
end

# The first slot whose side `from` holds the place that `steps` names, or `nothing`.
function _find_outline_slot(slots, steps, from::Symbol)
    for slot in slots
        _has_outline_prefix(steps, getfield(slot, from)) && return slot
    end
    nothing
end

# Whether `steps` end in a caret, a place between two characters of a text.
_is_outline_caret(steps) = !isempty(steps) && last(steps) isa RangeReferenceStep && last(steps).start == last(steps).stop

"""
    map_outline_view_forward(projection, slots, reference) -> Reference or nothing

The forward map of a view that builds an outline with `slots`: a part that
`projection` drew maps to its place in the output, both one that a reference names
whole and a caret in a text of the row of a record, the path of the record and
then the step of the view (`find_last_introduced_path`), and any other path maps
through the slots (`map_outline_forward`).
"""
map_outline_view_forward(projection, slots, reference) =
    something(find_introduced_path(projection, reference), find_last_introduced_path(projection, reference),
              Some(map_outline_forward(slots, reference)))

"""
    make_outline_row_text_reference(projection, iomap, record, reference) -> Reference or nothing

The step of `projection` at `record`, a path in the input of `iomap`, for
`reference`, a place in a text that the view drew in the row of the record: a
caret in it, or the text as a whole, a `String` of the output of `iomap`. Any
other place answers `nothing`. A view of an outline passes it to
[`map_outline_backward`](@ref) as `introduce`.
"""
function make_outline_row_text_reference(projection, iomap, record, reference)
    _is_outline_caret(collect(get_reference_steps(strip_reference_types(reference)))) ||
        evaluate_reference(iomap.output, strip_reference_types(reference), nothing) isa AbstractString ||
        return nothing
    document = evaluate_reference(iomap.input, record, nothing)
    make_introduced_reference(projection, document === nothing ? iomap.input : document,
                              annotate_reference_types(iomap.output, strip_reference_types(reference)))
end

"""
    read_outline_row_click(projection, iomap, click; answer = nothing) -> Operation or nothing

The rule of a view of an outline for a click: a plain click whose `answer`, the
answer of the child, is the caret in a text that `projection` drew in the row of
a record ([`make_outline_row_text_reference`](@ref)), such as its id, chooses the
record, as a click on the rest of the row does. Only an Alt+click puts the caret
in such a text. Any other click goes to the default rules of the stage
(`read_gesture`). A view passes its `read_gesture` of a `MouseClick` to it.
"""
function read_outline_row_click(projection, iomap, click::MouseClick; answer = nothing)
    record = _find_row_text_record(projection, click, answer)
    record === nothing || return ReplaceSelectionOperation(_annotate_outline_path(iomap.input, record))
    invoke(read_gesture, Tuple{Projection, Any, Any}, projection, iomap, click; answer)
end

# The path of the record whose row holds the text that `answer` puts the caret in,
# for a plain click, when `projection` drew that text; `nothing` otherwise.
function _find_row_text_record(projection, click::MouseClick, answer)
    (click.button === :left && click.count == 1 && click.modifiers == ModifierKeys()) || return nothing
    answer isa ReplaceSelectionOperation || return nothing
    steps = collect(get_reference_steps(strip_reference_types(answer.path)))
    isempty(steps) && return nothing
    step = last(steps)
    (step isa ProjectionReferenceStep && step.projection === projection) || return nothing
    _is_outline_caret(collect(get_reference_steps(strip_reference_types(step.output_path)))) || return nothing
    _make_outline_reference(steps[1:(end - 1)])
end

# `path` with the types of the nodes of `input` on it, or as it is when it does not
# resolve there.
function _annotate_outline_path(input, path)
    try
        annotate_reference_types(input, path)
    catch
        path
    end
end


"""
    route_outline_paths!(input, output, image; embedded = ()) -> output

Give the root `output` of an outline the image of the selection and of the part
under the pointer of `input`. `image(path)` answers the path in the output of a
path in the input, or `nothing`. So the root routes a key by its selection, and
lights while the pointer is on it. The wiring reads no cell.

The widgets below the root take their paths from the builder that made them: each
builder of the outline wires each widget at the place where it makes it, with
`set_child_path_computations!` and `set_outline_children_paths!`. A document of
the input that the output holds keeps its own paths: the builder does not wire it,
and `embedded` is accepted so a caller can name such documents, but nothing here
reads it.
"""
function route_outline_paths!(input, output, image; embedded = ())
    set_output_path_computations!(output, input, image; dormant = false)
    output
end

"""
    set_outline_children_paths!(children, parent, field; embedded = ()) -> children

Give each widget of `children`, the list that a builder put into the field `field`
of `parent`, the part of the paths of `parent` below `field` and the place of the
widget in the list, as `set_children_path_computations!` does. A document of
`embedded`, a set of documents of the input that the list holds, keeps its own
paths, and its place in the list still counts.
"""
function set_outline_children_paths!(children, parent, field; embedded = ())
    for (index, child) in enumerate(children)
        child in embedded || set_child_path_computations!(child, parent, field, ElementReferenceStep(index))
    end
    children
end

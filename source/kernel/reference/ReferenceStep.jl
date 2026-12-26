# Fragment of `ReferenceModule` — the kernel's **step vocabulary**: the concrete
# `ReferenceStep` subtypes (`RangeReferenceStep`, `FieldReferenceStep`, `TypeReferenceStep`),
# the `Position` value a cursor step evaluates to, the `ReferenceTypeMismatchException` a
# failed checkpoint throws, and the cell-transparent navigation helpers the steps
# descend with.
#
# Each step type is self-contained: its struct, `show`, `==`, and its `get_reference_step_kind` /
# `evaluate_reference_step` seam methods sit together, the same way a step type owned by a
# higher package packages itself. The abstract `ReferenceStep` and the seam generics
# are declared in `ReferenceInterface.jl`; the paths these steps are threaded onto live in
# `ReferencePath.jl`.

# ── RangeReferenceStep ────────────────────────────────────────────────────────

"""
    RangeReferenceStep(start, stop[, direction])

Unified sequence step.  Encodes:
- **Cursor position** (start == stop): a position between elements (0-based).
- **Single element**  (stop == start + 1): element at 1-based index `start + 1`.
- **Range**           (stop > start + 1): a multi-element selection.

All positions are 0-based boundaries.  For a collection with n elements,
valid boundaries are 0 to n, and always `start <= stop`.

`direction` says which end of a selected range moves when a key or a drag extends
it: `:forward` (the default) moves `stop`, and `:backward` moves `start`. The other
end is the anchor. A cursor position is always `:forward`. A backward range prints
with its anchor first, `{5:3}`, and `@reference xs{5:3}` builds it.
"""
@document [C, M] struct RangeReferenceStep <: ReferenceStep
    start::Int
    stop::Int
    direction::Symbol = :forward
end

# Every method below dispatches on the `A…` stem, so the C and the M layout of
# each step type share them (see the docstring of `ReferenceModule`).

# ── Convenience step constructors ───────────────────────────────────────

"""
    ElementReferenceStep(index)

Construct a `RangeReferenceStep` representing the `index`-th element (1-based).
Equivalent to `RangeReferenceStep(index - 1, index)`.

Use it to name the n-th element of a collection in a reference.

# Example

    step_1 = ElementReferenceStep(3)

See also `PositionReferenceStep` and `RangeReferenceStep`.

For the assistant.
"""
function ElementReferenceStep end

ElementReferenceStep(index::Int) = RangeReferenceStep(index - 1, index)

"""
    PositionReferenceStep(index)

Construct a `RangeReferenceStep` representing a cursor position (0-based).
Equivalent to `RangeReferenceStep(index, index)`.

Use it to name a place between two elements, such as a caret place, in a reference.

# Example

    step_1 = PositionReferenceStep(0)

See also `ElementReferenceStep` and `RangeReferenceStep`.

For the assistant.
"""
function PositionReferenceStep end

PositionReferenceStep(index::Int) = RangeReferenceStep(index, index)

# The M (plain-layout) conveniences, for a hot path that builds VALUE steps.
MElementReferenceStep(index::Int) = MRangeReferenceStep(index - 1, index)
MPositionReferenceStep(index::Int) = MRangeReferenceStep(index, index)

# The IC convenience, for a constant step that no code changes: its cells can not change,
# and no editor reads it as a reactive cell. The kind constructor takes the selection too.
ICRangeReferenceStep(start::Int, stop::Int) = ICRangeReferenceStep(start, stop, :forward, nothing)

# ── Predicates ────────────────────────────────────────────────────────────

"True when `r` encodes a single element (stop == start + 1)."
is_element_reference_step(r::ARangeReferenceStep) = r.stop == r.start + 1

"True when `r` encodes a cursor position (start == stop)."
is_position_reference_step(r::ARangeReferenceStep) = r.start == r.stop

"""
    Position(index)

The value a zero-width cursor step (`{k}`) evaluates to: a caret *between*
elements at 0-based `index`, not a document node. Every reference is
evaluatable (the types-always-present invariant), and a cursor's "empty
something" is a `Position`. A path terminating at a cursor therefore records
`Position` as its terminal type (`…{k}::Position`), and
`evaluate_reference` of such a path returns `Position(k)` — a signal that the
target is a caret, distinct from a document node reached by a structural step.

Use it to tell a caret from a document node when you read what a reference names.

# Example

    part_1 = evaluate_reference(document_1, reference_1)
    part_1 isa Position

See also `Reference`, `evaluate_reference` and `search_references`.

For the assistant.
"""
struct Position
    index::Int
end

Base.:(==)(a::Position, b::Position) = a.index == b.index
Base.hash(p::Position, h::UInt) = hash(p.index, hash(:Position, h))
Base.show(io::IO, p::Position) = print(io, "Position(", p.index, ")")

function Base.show(io::IO, s::ARangeReferenceStep)
    if s.direction === :backward
        print(io, "{", s.stop, ":", s.start, "}")
    elseif is_element_reference_step(s)
        print(io, "[", s.start + 1, "]")
    elseif is_position_reference_step(s)
        print(io, "{", s.start, "}")
    else
        print(io, "{", s.start, ":", s.stop, "}")
    end
end

Base.:(==)(a::ARangeReferenceStep, b::ARangeReferenceStep) =
    a.start == b.start && a.stop == b.stop && a.direction === b.direction
Base.hash(s::ARangeReferenceStep, h::UInt) =
    hash(s.direction, hash(s.stop, hash(s.start, hash(:RangeReferenceStep, h))))

"""
    make_range_reference_step(anchor, moving) -> RangeReferenceStep

The range step from the end that stays, `anchor`, to the end that moves, `moving`,
in either order: `:forward` when `moving` is not before `anchor`, `:backward`
otherwise. The step keeps `start <= stop`.

Use it where a gesture moves one end of a selected range, and to build `{a:m}`.

# Example

    step_1 = make_range_reference_step(5, 3)    # {5:3}: start 3, stop 5, backward

See also `RangeReferenceStep` and `get_range_direction`.

For the assistant.
"""
function make_range_reference_step end

make_range_reference_step(anchor::Int, moving::Int) =
    moving < anchor ? RangeReferenceStep(moving, anchor, :backward) :
                      RangeReferenceStep(anchor, moving)

"""
    get_range_direction(reference) -> Symbol

The direction of the range that `reference` ends in: `:backward` when its start is
the end that moves, `:forward` otherwise, also for a reference that ends in no
range.

Use it where a map builds the range of its output from the numbers of the range of
its input, so the output keeps the direction.

# Example

    direction_1 = get_range_direction(reference_1)

See also `RangeReferenceStep` and `make_range_reference_step`.

For the assistant.
"""
function get_range_direction end

get_range_direction(step::ARangeReferenceStep) = step.direction
get_range_direction(_) = :forward

"""
    get_range_ends(reference) -> (anchor, moving)

The two ends of the range that `reference` ends in, the anchor first: `(start,
stop)` for a forward range and `(stop, start)` for a backward one. A caret gives
its place twice.

Use it where a map matched a range with the pattern `{s:e}`, which binds the
ordered ends, and builds the range of its output with `{a:m}`, which takes the
anchor first, so the output keeps the direction.

# Example

    (anchor_1, moving_1) = get_range_ends(reference_1)

See also `get_range_direction` and `make_range_reference_step`.

For the assistant.
"""
function get_range_ends end

get_range_ends(step::ReferenceStep) =
    get_range_direction(step) === :backward ? (step.stop, step.start) : (step.start, step.stop)

get_reference_step_kind(::ARangeReferenceStep) = :structural

# A zero-width cursor evaluates to a `Position` (a caret between elements); a
# single element / range descends into the item at start+1. The element is what
# `get(document, start + 1, default)` reads, so a document with elements by number
# answers a miss with no throw, and a document with no such `get` has no element.
# Cells are transparent to a step: a step that lands on a cell descends into its
# value, because the rest of the path is recorded against the value. A
# `Vector{Cell}` answers a cell, so the element step unwraps it too.
function evaluate_reference_step(step::ARangeReferenceStep, document, default)
    is_position_reference_step(step) && return Position(step.start)
    index = step.start + 1
    applicable(get, document, index, _NotReached()) || return default
    element = get(document, index, _NotReached())
    element isa _NotReached ? default : unwrap_cell(element)
end

# A string counts characters, not bytes: `[i]` is the i-th character, as every
# text offset of a reference counts. `nextind(document, 0, i)` is the byte index
# of that character, and an index past the last character does not resolve.
function evaluate_reference_step(step::ARangeReferenceStep, document::AbstractString, default)
    is_position_reference_step(step) && return Position(step.start)
    0 <= step.start < length(document) || return default
    document[nextind(document, 0, step.start + 1)]
end

# A number counts the characters of its text, the text that an edit of a number
# splices (`splice_number`). A `Bool` is a number to Julia, so its text counts too.
# Without this method a number answers `get`, which has the number itself at the
# index 1 and nothing after it.
function evaluate_reference_step(step::ARangeReferenceStep, document::Number, default)
    is_position_reference_step(step) && return Position(step.start)
    evaluate_reference_step(step, string(document), default)
end

# ── FieldReferenceStep ────────────────────────────────────────────────────────

"""
    FieldReferenceStep(name)

References a named field of an object/record.
"""
@document [C, M] struct FieldReferenceStep <: ReferenceStep
    name::String
end

# The IC convenience, as for `ICRangeReferenceStep`.
ICFieldReferenceStep(name::AbstractString) = ICFieldReferenceStep(name, nothing)

# A `FieldReferenceStep` addresses a struct field by name — OR, when the document is
# an `AbstractDict`, a dict entry by key. A reference into a dict records the
# entry this way (the reference grammar has no dedicated key step), so navigation
# must follow it back. A path records a key that is a name, a `String` or a
# `Symbol`, by its text, so try it as both. Results are cell-unwrapped.

function Base.show(io::IO, s::AFieldReferenceStep)
    print(io, ".", s.name)
end

Base.:(==)(a::AFieldReferenceStep, b::AFieldReferenceStep) = a.name == b.name
Base.hash(s::AFieldReferenceStep, h::UInt) = hash(s.name, hash(:FieldReferenceStep, h))

get_reference_step_kind(::AFieldReferenceStep) = :structural

function evaluate_reference_step(step::AFieldReferenceStep, document::AbstractDict, default)
    haskey(document, step.name) && return unwrap_cell(document[step.name])
    haskey(document, Symbol(step.name)) && return unwrap_cell(document[Symbol(step.name)])
    default
end

# A field that the type declares, and that holds a value.
function evaluate_reference_step(step::AFieldReferenceStep, document, default)
    name = Symbol(step.name)
    hasfield(typeof(document), name) && isdefined(document, name) || return default
    unwrap_cell(getfield(document, name))
end

# ── TypeReferenceStep ─────────────────────────────────────────────────────────

"""
    TypeReferenceStep(type)

A **build-time token** for a node type. `@reference` writes a `::T` as this step,
and so does the template engine, and [`fold_reference_types`](@ref) at once folds it
into the `type` of the node that the next step stands on. A path that is stored,
walked or matched records its types on its nodes and holds no such step. The step
has no `get_reference_step_kind` and no `evaluate_reference_step`: `evaluate_reference`
throws a `MethodError` at such a step, with or without a default, and so do
`get_valid_reference_prefix` and `annotate_reference_types`, because a path that
still holds the token was never folded — a fault of the program, not a path that
no longer resolves.
"""
@document [C, M] struct TypeReferenceStep <: ReferenceStep
    type::Any
end

"""
    ReferenceTypeMismatchException(expected, actual)

Thrown by [`evaluate_reference`](@ref) when the type that a node of the path records
does not hold: the node reached is an `actual` but the path expected an
`expected`. Callers that replay possibly-stale references catch this specifically
to distinguish a structural mismatch from a genuine bug.
"""
struct ReferenceTypeMismatchException <: Exception
    expected::Any
    actual::Any
end

Base.showerror(io::IO, e::ReferenceTypeMismatchException) =
    print(io, "ReferenceTypeMismatchException: expected node of type ", e.expected,
          ", got ", e.actual)

"""
    ReferenceNotReachedException(step, document_type)

Thrown by [`evaluate_reference`](@ref) and by `evaluate_reference_step(step, document)`
when `step` reaches no place in a document of `document_type`: a missing field, an index
past the end, an element step into a document with no elements. A walk that accepts
such a miss passes a default and gets it back, with no throw.
"""
struct ReferenceNotReachedException <: Exception
    step::Any
    document_type::Any
end

Base.showerror(io::IO, e::ReferenceNotReachedException) =
    print(io, "ReferenceNotReachedException: the step ", e.step, " reaches no place in a ",
          e.document_type)

function Base.show(io::IO, s::ATypeReferenceStep)
    print(io, "::", s.type)
end

Base.:(==)(a::ATypeReferenceStep, b::ATypeReferenceStep) = a.type === b.type
Base.hash(s::ATypeReferenceStep, h::UInt) = hash(s.type, hash(:TypeReferenceStep, h))

# ── A step that must reach a place ────────────────────────────────────────

# What a step method gives back for a place that it does not reach, apart from
# every value a node can hold.
struct _NotReached end

# Each step kind answers with a default; the form with no default throws on a miss.
# A step kind with no method of its own throws the `MethodError` of the form with a
# default, as a `TypeReferenceStep` does.
function evaluate_reference_step(step::ReferenceStep, document)
    child = evaluate_reference_step(step, document, _NotReached())
    child isa _NotReached && throw(ReferenceNotReachedException(step, typeof(document)))
    child
end

# ── Cross-type step equality ──────────────────────────────────────────────

# Two steps of different kinds are never equal. A step of a type that defines no
# `==` of its own equals itself, so a path that holds it is valid, and the default
# `hash` agrees with this `==`.
Base.:(==)(a::ReferenceStep, b::ReferenceStep) = a === b

# ── Hashing ───────────────────────────────────────────────────────────────
#
# **A step compares by value, so it hashes by value.** The C layout holds its
# values in cells, and the default hash follows the identity of the cells, which
# would make two equal steps land in different buckets and lose every lookup of
# a rebuilt reference. Each `hash` above therefore sits beside the `==` it must
# agree with, and each mixes in its own type name, because two steps of
# different kinds are never equal whatever they hold.

# Fragment of `ProjectionModule` — the projection **contract**: the `Projection`
# abstract type every projection subtypes, the four open generics every one of
# them implements, and the open seams of the layer. Nothing here carries a body —
# the fallback of each generic lives in `ProjectionDefaults.jl`, the default of the
# gesture-binding seam in `ProjectionGestureBindings.jl`, the `@projection` codegen in
# `ProjectionMacro.jl`, and the template engine that writes most concrete
# projections in `ProjectionTemplate.jl`.


"""
    Projection

A rule that shows one kind of document as another.

Use it as the type of anything that turns what a document holds into what a
reader sees: a tree of data into text, text into what is drawn, a chart into
lines and words. A projection pairs a printer, which goes one way, with a
reader, which brings an edit back, so what is shown can be edited.

# Example

    struct BoxToText <: Projection end
    print_document(::BoxToText, recursion, box, context::PrinterContext) = SimpleIoMap(...)

Abstract base type for all projection types, primitive and higher-order alike.
Subtype this to inherit the default `map_reference_forward`,
`map_reference_backward` and `read_intent` behaviour, which every projection
gets unless it overrides the function it wants to change.

See also `print_document` and `read_intent`, the two halves, and the guide
`kernel/projection-system`.
"""
abstract type Projection end

"""
    print_document(projection, recursion, input, context::PrinterContext) -> iomap

Show a document as another one: the half of a projection that goes from what is
held to what is seen.

Use it to run a projection over a document and get both the result and the map
back to where each part came from. Call it to draw a document, to serialize
one, or to see what a projection makes of an input while writing one. What it
answers is an IoMap: the output, and what a later edit needs to find its way
home.

# Example

    iomap = print_document(projection, projection, document, PrinterContext())
    drawn = iomap.output

See also `read_intent`, which brings an edit back the other way,
`map_reference_forward`, which follows a place through, and the guide
`kernel/projection-system`.

Forward half of a projection: transform `input` from this projection's input
domain into its output domain. Returns an `IoMap` recording `projection`,
`input`, `output`, and whatever the reader and the reference maps need to
invert the transformation — crucially the **child IoMaps** when the projection
recurses. Each concrete projection adds a method; compound projections compose
arbitrary projections purely via this dispatch.

# Arguments
- `recursion` — the projection to invoke when descending into a child. A leaf
  projection that never descends ignores it. A node projection recurses into a
  child with the `print_child` helper:

      print_child(recursion, child, child_ctx)

  which expands to `print_document(recursion, recursion, child, child_ctx)` —
  `recursion` is *both* the projection to call and that call's own `recursion`
  argument, so the child re-enters the whole pipeline (normally a
  recursive projection wrapping a type-dispatcher) instead of this
  single projection. Always recurse through the helper rather than open-coding
  the doubled argument. The 2-arg overload `print_document(p, input)` supplies
  `nothing` and a fresh `PrinterContext()`. So it serves a leaf projection, or a
  pipeline that a recursive projection wraps: a node projection called through it
  has no `recursion` to print its children with.
- `context::PrinterContext` — downward-flowing per-invocation data: a
  `reference` path locating `input` relative to the document root, plus
  the range of each axis (`minimum_width`/`maximum_width`,
  `minimum_height`/`maximum_height`) and an extensible `properties` Dict. Extend it for a child with
  `make_child_context(ctx, step…)` (or `make_child_context(ctx, full_path)`) before
  recursing; the top level passes a fresh `PrinterContext()`.

# Implementing a printer
1. Build the output document from `input`.
2. If `input` has children, **recurse** into each via `recursion` (see above)
   with `make_child_context(ctx, <step to that child>)`, **store the returned child
   IoMaps in your own IoMap** (`ChildrenIoMap`, or a bespoke field), and build
   your output's children from each `child_iomap.output`. Storing the child
   IoMaps is what lets the reader and the reference maps recurse in lockstep.
3. **Wire the output selection.** The output document's `selection::Cell` is
   computed reactively, not threaded as a parameter. The canonical form maps
   the input selection forward through this projection's own mapper:

       output.selection =
           Cell(@computation map_reference_forward(p, iomap, input.selection))

   making `map_reference_forward` the one definition of the path mapping.
   Two practical wrinkles:
   - A node projection's `iomap` does not exist yet when the selection cell is
     built. Use the deferred-iomap trick: `iomap_cell = Cell(nothing)`, close
     over it in the thunk, and assign `iomap_cell[] = iomap` after constructing
     the IoMap.
   - A leaf whose input and output selection formats are identical may instead
     *share* the same `selection::Cell` (`getfield(input, :selection)`) on both
     sides — writes are then visible on both with no mapping. Valid only
     leaf-to-leaf (selection deep dive §7).

# Delegate one level; never flatten the subtree

**Transform only your own node and hand every child to `recursion`** — even when
the child is the same domain you are. The preferred design is to recurse as
*little* as possible: a node projection descends exactly one level and delegates
each child through `recursion`, rather than walking its input subtree itself and
baking the whole tree into its output. Self-walking a subtree hard-codes which
projection renders each descendant and forecloses **unforeseen combinations of
documents and projections** — a child might be a different domain, or rendered by
a substituted projection, and only delegation lets the recursion follow whatever
projection actually runs. This is the printer-side form of the "delegate, don't
re-walk by type" rule the reference mappers follow (see `map_reference_forward`).
"""
function print_document end

"""
    print_child(recursion, input, ctx) -> iomap

Project a child by re-entering the whole pipeline.

Use it to show each child of a node from the printer of the node: the child goes
back through the whole pipeline, so the projection that fits the child shows it,
also when the child is of another domain.

# Example

    context = make_child_context(ctx, FieldReferenceStep("content"))
    content_iomap = print_child(recursion, input.content, context)

See also `print_document`, which it calls, and `make_child_context`, which gives
the child its context.

Equivalent to
`print_document(recursion, recursion, input, ctx)`: `recursion` is both the
projection to invoke *and* that call's own `recursion` argument, so the child
goes back through the full pipeline (normally a recursive projection wrapping a
type-dispatcher) instead of one projection. Node printers should
recurse through this helper so the doubled `recursion` argument lives in exactly
one place and call sites read as "recurse into this child".
"""
function print_child end

"""
    print_document_pure(projection, recursion, input, ctx) -> output tree

The **pure** forward half: a second interpreter of a projection that produces the
projected *output document tree directly* — no iomap, no reactive cells, no
selection wiring — for a print where nothing is edited and no selection is mapped
back. Output nodes are immutable-kind, so the tree is cheap to allocate and cheap
to traverse repeatedly. No code outside the higher-order projections calls it: an
export prints through `print_document`.

Higher-order projections thread it so a whole *pipeline* is pure; every concrete
projection falls back to a snapshot of the reactive output
(`copy_document(ImmutableCell, print_document(...).output[])`). The fallback builds
the reactive machinery first and then copies it, so it is slower than a direct
print, but it works for any pipeline.
"""
function print_document_pure end

"""
    print_child_pure(recursion, input, ctx) -> output tree

Pure analogue of [`print_child`](@ref): recurse into a child
through the whole pipeline, producing pure (immutable) output.
"""
function print_child_pure end

"""
    read_intent(projection, recursion, change::Intent, iomap) -> Intent

Turn what a person did on what they see into an edit of what the document
holds: the half of a projection that comes back.

It passes a change from stage to stage, and from a container to its child. It takes
the gesture or the edit that the output domain received, and answers the edit for
the input domain, or nothing when this projection has nothing to say about it. The
default reads the change with the two functions of one stage, which call no child:

- [`read_gesture`](@ref) gives the operation that the rules of the stage make of a
  gesture;
- [`map_operation_backward`](@ref) maps an operation of the output back to the input.

So a projection writes its rules as methods of `read_gesture` and its maps as methods
of `map_operation_backward`, and needs no method of this function. Only a container
that chooses the child of a change in its own way, and a wrapper that acts on the
passing itself, write a method. Each passes the change to the child with
[`read_child_intent`](@ref).

# Example

    # A list gives a key to the child that its selection is in, and the rules of the
    # list read the answer of the child. With no such child, the list is the part.
    function read_intent(p::ListToGraphics, recursion, change::Intent, iomap)
        child = find_focused_child(iomap)
        child === nothing && return read_child_intent(p, recursion, change, iomap, nothing)
        read_child_intent(p, recursion, change, iomap, child.iomap, Tuple(child.steps))
    end

See also `print_document`, which goes the other way, `map_reference_backward`,
which brings a place back, and the guide `kernel/projection-system`.

Backward half of a projection — the symmetric dual of `print_document`: both
read `(projection, recursion, payload, context)`. The payload is a `Intent`
(gesture + operation); the context is the printer's `iomap` (the correspondence
that the forward pass recorded). The reader turns an output-domain change into an
input-domain one, returning a `Intent` whose `operation` is filled in / re-mapped
and whose `gesture` is preserved, or a nothing-change (`operation === nothing`) if
this projection has nothing to say about it.

The default gives the operation of the change, when it has one, to
`map_operation_backward`, and otherwise the gesture to `read_gesture`, and keeps the
gesture, the description and the domain in its answer. A change with a route goes to
the child that the route names ([`read_routed_child`](@ref)).

The editor hands the raw device event (key press, mouse click) to the
**top-level** projection's `read_intent`; from there, routing is entirely
up to each projection. A chaining projection forwards the event down its
chain and threads the operation that comes back up through each earlier step,
translating it one domain closer to the input at every step. A different
projection might instead dispatch the event to the sub-projection of one of its
document parts (e.g. a projection over a multi-window screen routes each
event to the matching window's content). So the payload is a raw event when a
parent handed this projection the bare event, or an `Operation` another
projection already produced — and the reader returns an `Intent` whose operation
is in *this* projection's input domain, or is `nothing`.

The default of `map_operation_backward` handles every `ReplacePathOperation`
(the selection, the part under the pointer) by mapping its path with
`map_reference_backward` and making the same kind with `make_path_operation`, so
a projection that only moves the cursor needs no method of its own. These are the
moves of a map and of a reader, from the lightest touch to the most involved:

- **Re-target the references.** Most often the incoming operation is the right
  *kind* and only its references need moving from the output domain to the input
  domain with `map_reference_backward` — rewrite the `.reference` of a
  text- or number-range replace operation, or the path of a
  `ReplacePathOperation` (what the default does), then rebuild the op. A map
  for a path takes `ReplacePathOperation` and answers
  `make_path_operation(op, path)`, so it maps every kind of path.
- **Convert to a different operation.** A method of `map_operation_backward` can
  turn the incoming operation into a *completely different* one — retype it (e.g. a
  projection over a numeric leaf turns an incoming text-range replace
  into a number-range replace so the evaluator re-parses the edited text
  as a number), or replace it outright with whatever operation expresses the same
  intent in this projection's input domain.
- **Recurse, then extend.** When `print_document` descended into children, the
  reader of the container mirrors it: [`read_child_intent`](@ref) gives the event or
  the operation to the chosen child's `read_intent`, takes the operation it returns,
  and extends that operation to *this* projection's context by prepending the
  reference steps that reach the child.
- **Probe a child to decide.** A reader of a container may *speculatively* recurse
  into a document part's reader just to see what operation it would return, and use
  that answer to decide its own final operation — e.g. to choose among alternatives,
  or to act only when the child declines by returning `nothing`.

For a gesture, these moves are one process, the rule of a level: the reader asks
its child first, lifts the answer of the child into its own input, and then its
rules read that answer. With no answer, the first rule that matches answers; with
an answer, a rule replaces it only when its `override` condition holds for it, and
a rule can build its operation from it. So the answer goes up level by level,
innermost first. A container that chose its child calls
[`read_child_intent`](@ref), which does the three moves.

Whichever moves it makes, a reader returns an `Intent` whose operation is in
its own input domain, or is `nothing`; the operation the **top-level** projection
ultimately returns is the final answer the editor applies to the document.
"""
function read_intent end

"""
    map_reference_forward(projection, iomap, reference) -> reference_or_nothing

Follow a place in a document to where it is shown.

Use it to carry a selection, a caret or a coordinate from what a document holds
to what a reader sees, through one projection. It answers nothing when the
place is not shown at all, which is what a projection that hides a part says.
The printer wires the shown selection with it, so a projection that maps its own
one step gets the moving cursor for nothing.

# Example

    shown = map_reference_forward(projection, iomap, document.selection)

See also `map_reference_backward`, which goes the other way, and the guide
`kernel/reference`.

Map an **input reference** (steps understood from `projection`'s input
document) to an **output reference** (steps understood from its output
document). Returns `nothing` when the input reference has no image in the
output (e.g. an element dropped by a filtering projection).

This is the mapper `print_document` uses to wire the output selection (see
its docstring), so getting it right gives the forward cursor mapping for free.

- Express the cases with `@reference_case` (see
  [reference.md](../../../documentation/package/kernel/reference.md)).
- **Recurse in lockstep with the printer.** If `print_document` recursed into
  children, so must this: peel only the steps this projection owns, look up the
  child the peeled step selects in the **stored child IoMaps**, and delegate the
  remaining tail to that child projection's own `map_reference_forward`. Do *not*
  re-walk the input document dispatching on each child's concrete type — that
  couples the projection to its children's domains and breaks composition with
  other domains (see
  [projection-system.md](../../../documentation/package/kernel/projection-system.md)).
- **The map does not depend on what is printed.** It answers from the input and
  from the projection's own mapping, which is usually an index mapping, and it
  gives the same reference whether the printer computed the part or a lazy
  printer left it out. It may read the output when it must, but most of the time
  it does not. So a part that is scrolled out of view, or that a lazy printer
  left out, has its output reference too.
- **In graphics, the image of a part is the reference of the node that draws
  it**, not a point. A container maps its own step to the step of its child's
  node in its output and delegates the rest of the reference to that child; a
  leaf answers the empty reference for itself. The place of a part on the screen
  is not an answer of this map: a caller that needs it reads the places of the
  printed nodes that the output reference reaches, and a reference that reaches
  no printed node has no place. So no
  projection implements a second generic for positions, and every wrapper
  (chaining, recursive, type-dispatching, …) takes part just by mapping its own
  step.
- **A position that an operation carries is not a reference.** An operation that
  opens something at a point holds that point in the frame of the reader that made
  it. Each reader that moved a press down into a child's frame moves the position of
  the answer back into its own frame on the way up. The same reader makes both
  moves, so the two can not disagree.
- If the input reference begins with `ProjectionReferenceStep(projection, output_path)`,
  strip that step and return `output_path` directly — it exists precisely to
  embed an already-translated output reference inside an input reference, and
  forward mapping is where it gets unwrapped. Unwrap only the step of this
  projection, `proj(^(p), inner) => inner`: the step of another projection is
  for that projection to unwrap, and a later stage never reads it.
"""
function map_reference_forward end

"""
    map_reference_backward(projection, iomap, reference) -> reference_or_nothing

Follow a place in what is shown back to where it is in the document.

Use it to carry a click, a caret or the place of an edit from what a reader sees
back to what a document holds, through one projection. It answers nothing when
the place has no pre-image in the input.

# Example

    held = map_reference_backward(projection, iomap, shown_selection)

See also `map_reference_forward`, which goes the other way, `read_intent`, which
calls it for an edit, and the guide `kernel/reference`.

Map an **output reference** (steps understood from `projection`'s output
document) to an **input reference** (steps understood from its input document).
Returns `nothing` when the output reference has no pre-image in the input.

This is the mapper `read_intent` uses (directly in the default method) to
translate selections — and the one you reuse to re-target edit operations. Like
its forward twin it must **recurse in lockstep with the printer**: peel the
output steps that lead to a child, look that child up in the **stored child
IoMaps**, delegate the tail to its own `map_reference_backward`, then prepend the
input-domain steps that reach the child. As in the forward direction, delegate
through the child IoMap rather than dispatching on the child's concrete type, so
the projection stays independent of whatever domain rendered each child.

## Positions with no input pre-image

When part of the output reference is projection-introduced (a delimiter,
separator, bracket, indentation) it has no input counterpart. Represent it by
crossing into the output domain **as late as possible**: keep input-domain
steps for as long as the path still has a pre-image, then wrap *only the
genuinely output-only tail* in this projection's own step —

    matched_input_prefix + ProjectionReferenceStep(projection, unmatched_output_suffix)

The resulting path reads like a sentence: the input steps say where in the
document you are, and the `ProjectionReferenceStep(projection, …)` step marks the
exact point where you cross into something that exists only in `projection`'s
output. Because `map_reference_forward` strips that same step, the path
round-trips cleanly.

The suffix is a path in the output of this projection, such as `.open{0}` for
the bracket of a syntax node, and never an offset in the output of a later stage,
which only that stage can read. A flat offset is correct only where it is a
position in the output of this projection itself, for a group of parts that has
no path of its own. Every kind of path crosses in this way, the selection and the
part under the pointer alike, so the node that printed a bracket is the node
that a caret or the pointer on the bracket names.

## Coordinates are an input domain too

The mirror of `map_reference_forward`'s "the output domain may be coordinates":
at the bottom of a render chain the *output* reference handed to this mapper can
be a point step (a click point) rather than a structural step. A container
inverts its own placement — subtract the offset it positioned the child at, then
delegate the translated point to the child's own `map_reference_backward` — never
dispatching on the child's type. Coordinates and structural paths travel the same
single mapper in both directions; do not add a parallel generic for either.
"""
function map_reference_backward end

"""
    map_operation_backward(projection, iomap, operation) -> operation_or_nothing

Bring an edit of what is shown back to an edit of what the document holds,
through one projection: the operation of the output of `projection` in, the
operation of its input out, or `nothing` when the edit has no place in the input.

Use it to say what an operation that a stage nearer the screen made means for the
input of a projection: a range of the text becomes a range of a string of the
document, or a selection on a fold becomes `ToggleCollapseOperation`. It calls no
child: [`read_intent`](@ref) calls it for its own stage, and passes a change to a
child only through the `read_intent` of the child.

# Example

    # A replace of a range of the shown text replaces the same range of the field.
    function map_operation_backward(p::SyntaxToText, iomap, operation::ReplaceStringRangeOperation)
        reference = map_reference_backward(p, iomap, operation.reference)
        reference === nothing ? nothing : ReplaceStringRangeOperation(reference, operation.value)
    end

The default maps each reference of the operation with
[`map_reference_backward`](@ref): the path of a `ReplacePathOperation`, the
reference of a `ReplaceReferencedValueOperation`, the reference that the open seam
`operation_reference` reports, and each member of a compound, a wrapper and a
collection. An operation that names no reference goes on as it is when it is
self-contained (`is_self_contained_operation`), and answers `nothing` otherwise.
Julia chooses the method by the type of the operation.

See also `read_gesture`, the other job of a stage, and `map_reference_backward`,
which it uses for each place.
"""
function map_operation_backward end

"""
    get_child_iomaps(iomap) -> collection of IoMaps, or nothing

The IO maps of the children that `iomap` holds: what the reader of a container
reaches by a route. A container that holds its children answers them, in any
order; every other IO map answers `nothing`. [`read_routed_child`](@ref) walks a
route to the child whose input it reaches. A package whose container keeps its
children in an IoMap of its own adds a method for that IoMap.
"""
function get_child_iomaps end

"""
    get_content_iomap(iomap) -> IoMap

The IO map that `iomap` shows through: the IO map of the same input that a
wrapper holds while it adds nothing to the output, as a fault barrier does while
its part prints. Every other IO map answers itself.

Use it where a reader or a printer looks at the type or at a field of the IO map
of a child, so that a barrier around the child does not hide what the child is.

# Example

    content = get_content_iomap(child_iomap)
    content isa SyntaxCompoundToTextIoMap && splice_indents!(buffer, content)

See also [`show_barrier_mark!`](@ref).
"""
function get_content_iomap end

# ── The fault barrier seam (methods in a higher package) ───────────────────

"""
    show_barrier_mark!(barrier)

Make a fault barrier that took a fault show its mark in place of the output of
its part.

The editor calls it between two frames, outside every computation, for each
barrier that took a fault in the frame before; see `record_cell_fault!`.
The barrier writes its output cell, so the parent reads the mark and nothing
reads the cells that failed. A barrier that shows its mark already does nothing.

See also [`retry_barrier_print!`](@ref).
"""
function show_barrier_mark! end

"""
    retry_barrier_print!(barrier) -> Bool

Try the part of a fault barrier again, and answer whether it prints now.

A barrier that shows its mark reads the cell that failed again, or prints its
part again when the print itself failed. When that works, it shows the output of
its part again, and the next frame reads it. When it fails, the mark stays, and
no fault is recorded. A barrier whose part prints answers `true`. The editor
calls it outside every computation, after an operation and when a person asks
for it.

See also [`show_barrier_mark!`](@ref).
"""
function retry_barrier_print! end

# ── The children-container seam (methods in a higher package) ──────────

"""
    make_children_container(cells_or_thunk) -> children container

Construct a children container from either a `Vector` of cells or a
`Function` (a zero-argument thunk producing the child sequence
reactively).
"""
function make_children_container end

"""
    get_children_container_type() -> Type

The concrete children container type a registrant supplies. Used by the
template engine for `TypeReferenceStep(...)` markers.
"""
function get_children_container_type end

# ── The gesture-binding seam (default in ProjectionGestureBindings.jl) ───────────────

"""
    get_projection_gesture_bindings(projection, iomap) -> AbstractVector{GestureBinding}

Gestures owned by a *projection* rather than a document (focus, collapse
glyph, clipboard, …). The default answers an empty vector; a projection adds a
method to contribute its own rows to a listing. `read_projection_gesture` fires
them and answers a `CollectIntents` payload with all of them, so the reader
gathers them across the chain with no second traversal.
"""
function get_projection_gesture_bindings end

# Fragment of `ProjectionModule` — the fallback method of each generic the
# contract declares. They work for a projection whose output structure mirrors
# its input: forward mapping strips the projection wrapper from a reference,
# backward mapping adds it, and the default reader retargets an operation
# through the backward mapper. A projection overrides only what it must change.

function print_document(projection, input)
    print_document(projection, nothing, input, PrinterContext())
end

# Recursing into a child means re-entering the whole pipeline, so `recursion` is
# passed twice — as the projection to invoke and as that call's own `recursion`.
# The doubling lives here, in the one helper every node printer recurses through,
# and nowhere else.
print_child(recursion, input, ctx) =
    print_document(recursion, recursion, input, ctx)

print_child_pure(recursion, input, ctx) =
    print_document_pure(recursion, recursion, input, ctx)

"""
    print_pure(projection, input) -> immutable output tree

Entry point for the pure batch printer (see
[`print_document_pure`](@ref)): project `input` to a fully-built, immutable
output tree with no iomap / reactive / selection machinery.
"""
print_pure(projection, input) =
    print_document_pure(projection, nothing, input, PrinterContext())

# Snapshot the forced output of a projection to the immutable kind, when it is a
# document; non-document outputs (a String, a graphics value) pass through.
_pure_snapshot(x) = x isa Document ? copy_document(ImmutableCell, x) : x

# Total fallback for any projection without a specialized pure interpreter: run
# the reactive printer once and snapshot its output. Slower than a real pure
# interpreter (it builds the reactive machinery first), but it makes the pure
# pipeline total — a chain can mix stages that have a pure interpreter with stages
# that use this fallback.
print_document_pure(p::Projection, recursion, input, ctx) =
    _pure_snapshot(unwrap_cell(print_document(p, recursion, input, ctx).output))

"""
    map_reference_forward(projection::Projection, iomap, reference)

Default implementation for forward reference mapping. Strips the projection
wrapper from a reference, returning the inner reference path. This works
for simple projections where output elements directly correspond to input elements.
"""
function map_reference_forward(projection::Projection, iomap, reference)
    r = @reference_case reference begin
        # Whole-element selection maps by identity, but the *output* whole
        # element has the output document's type, not the input's — so the
        # empty path is retyped against `iomap.output`. A caller with no iomap
        # yet (the deferred-iomap trick some selection cells use, e.g.
        # `map_reference_forward(p, nothing, sel)`) can't supply that type here,
        # so the empty path stays untyped — a whole-element selection is stripped
        # to its skeleton before use anyway.
        ∅ => iomap === nothing ? EmptyReference() :
             EmptyReference(get_reference_node_type(iomap.output))
        proj(^(projection), inner) => inner
    end
    # Self-type the result (the unwrapped `proj` inner may be a bare path) against
    # the output document, so the strict-typing invariant holds at the source. With
    # no iomap the output document is unknown, so the result is left as mapped.
    (r === nothing || iomap === nothing || is_fully_typed_reference(r)) ? r :
        annotate_reference_types(iomap.output, r)
end

"""
    read_move_answer(projection, iomap, answer::CompoundOperation) -> operation or nothing

The answer to a move, which holds a `ReplaceMouseTargetOperation`, as `projection`
maps it: each member alone, through the map of `projection`, and a member with
no image left out. A map that passes every other operation on unchanged calls
it for a move, so the part under the pointer still maps back:

    map_operation_backward(p::MyView, iomap, op::CompoundOperation) =
        has_mouse_target(op) ? read_move_answer(p, iomap, op) : op
"""
read_move_answer(projection, iomap, answer::CompoundOperation) =
    join_move_answers((map_operation_backward(projection, iomap, member) for member in answer.operations)...)

"""
    map_reference_backward(projection::Projection, iomap, reference)

Default implementation for backward reference mapping. Wraps a reference
with the projection to create a reference that points to the output of
the projection. This works for simple projections where input elements
directly correspond to output elements.
"""
function map_reference_backward(projection::Projection, iomap, reference)
    # A whole-element output selection maps back to a whole-element input
    # selection, typed against the input document (untyped when no iomap is
    # available yet — the deferred-iomap trick, mirroring the forward mapper).
    reference isa EmptyReference &&
        return iomap === nothing ? EmptyReference() :
               EmptyReference(get_reference_node_type(iomap.input))
    # Without the input document there is no pre-image to wrap against, so the
    # reference is returned unchanged.
    iomap === nothing && return reference
    # The projection-introduced element has no input pre-image, so the answer is the
    # canonical caret on it: its node carries the type of the input document, and its
    # terminal records `Position`. A bare step, such as a point, is the path of one
    # step.
    output_path = reference isa Reference ? reference :
                  ConcreteReference(reference, EmptyReference())
    make_introduced_reference(projection, iomap.input, output_path)
end

# The default of `map_operation_backward`, declared in `ProjectionInterface.jl`.
# A member of a compound, the operation of a wrapper and each operation of a
# collection go back through `map_operation_backward` of the projection, so a
# method of the projection for the kind of that member maps it.
function map_operation_backward(projection::Projection, iomap, operation)
    # A path-bearing operation that the kernel does not name reaches the `else`
    # branch through the pair `operation_reference` / `retarget_operation`, the
    # same pair through which `reroot_operation` reroots it (operation/Rerooting.jl).
    # A type with no pair is dropped here. See
    # documentation/package/kernel/operation.md.
    if operation isa ReplaceReferencedValueOperation
        # Self-contained (carries its own root): forward unchanged — this is the
        # path identity-rooted controls (widgets, rendered controls) take
        # back through any generic projection. Document-rooted (`document === nothing`):
        # re-target the reference, like the dedicated path-bearing ops below.
        operation.document === nothing || return operation
        input_ref = map_reference_backward(projection, iomap, operation.reference)
        (input_ref === nothing || has_introduced_step(input_ref)) && return nothing
        return ReplaceReferencedValueOperation(nothing, input_ref, operation.value)
    elseif operation isa SelectDocumentOperation
        # The first input that holds the document names its place, and the readers
        # above map that path as any selection.
        input = (iomap !== nothing && hasproperty(iomap, :input)) ? iomap.input : nothing
        path = input === nothing ? nothing : find_document_path(input, operation.document)
        path === nothing && return operation
        return ShowSelectionOperation(ReplaceSelectionOperation(
            annotate_reference_types(input, concat_references(path, operation.tail))))
    elseif operation isa ReplacePathOperation
        # The selection, the part under the pointer, and any later kind of path.
        input_path = map_reference_backward(projection, iomap, get_operation_path(operation))
        input_path === nothing && return nothing
        return make_path_operation(operation, input_path)
    # The text-/number-range replace operations live in a higher package, so the
    # kernel cannot name them. They reach the `operation_reference` /
    # `retarget_operation` seam in the `else` branch below.
    elseif operation isa CompoundOperation
        # A selection of a document after an edit goes up as it is, so the editor
        # names its place once the edits before it are applied, as for a moved node.
        mapped = Any[o isa SelectDocumentOperation ? o : map_operation_backward(projection, iomap, o)
                     for o in operation.operations]
        # A move answers every part that it reached, the part under the pointer
        # with them: each goes back alone, and a part with no image here is left
        # out. Any other compound goes back whole or not at all.
        has_mouse_target(operation) && return join_move_answers(mapped...)
        any(isnothing, mapped) && return nothing
        return CompoundOperation(mapped)
    elseif operation isa WrappingOperation
        # A wrapper holds one operation, so it maps like a compound of one. A
        # wrapper whose inner operation does not map has nothing left to carry.
        inner = map_operation_backward(projection, iomap, get_wrapped_operation(operation))
        inner === nothing && return nothing
        return rewrap_operation(operation, inner)
    elseif operation isa CollectedIntentsOperation
        # A collection maps like a compound: every carried operation into this
        # projection's input domain. Unlike a compound it never fails as a whole —
        # an intent whose operation does not map keeps its row with no operation,
        # because a row that cannot be run is still worth showing.
        return CollectedIntentsOperation([
            with_intent_operation(i, i.operation === nothing ? nothing :
                                     map_operation_backward(projection, iomap, i.operation))
            for i in operation.intents])
    else
        # An operation type the kernel does not name: ask the open seam for the
        # reference it targets. An operation that reports one is re-targeted like
        # the branches above; every other operation returns `nothing`. This keeps
        # the default open over new operation types without a
        # `map_operation_backward(::Projection, iomap, ::TheOperation)` method, which
        # would collide with the catch-all method of a concrete projection.
        reference = operation_reference(operation)
        # An operation that names no reference either carries its own subject —
        # and travels — or is one this level cannot place, and is dropped.
        # `DoNothingOperation`, `ToggleCollapseOperation` and the other kernel
        # operations that name no place in a document are of the first kind.
        reference === nothing &&
            return is_self_contained_operation(operation) ? operation : nothing
        input_reference = map_reference_backward(projection, iomap, reference)
        # A write to a part that a projection printed has no input pre-image.
        (input_reference === nothing || has_introduced_step(input_reference)) && return nothing
        return retarget_operation(operation, input_reference)
    end
end

"""
    read_intent(p::Projection, recursion, change::Intent, iomap)

The default reader of a stage. The operation of `change`, when it has one, goes to
[`map_operation_backward`](@ref) of the projection. Otherwise the gesture goes to
[`read_gesture`](@ref): an input event (a key, a press, a move, a scroll), a gesture
(a click, a dwell, a drag) or a `CollectIntents` payload. Any other payload answers
`nothing`. The result is an `Intent` with the gesture, the description and the
domain of `change`. No gesture table has a pattern of a raw press, release, move or
scroll, so the default `read_gesture` answers nothing for one, and a projection
reads it with a method of its own. A container that chooses the child of a change
in its own way, and a wrapper that acts on the passing, write a method of their own.

A change with a route goes on to the child that the route names, when `iomap`
holds children ([`get_child_iomaps`](@ref)), through
[`read_routed_child`](@ref). A container is then not asked where the change goes,
so it needs no code of its own for a route. Where `iomap` holds no children, a
gesture is read as every gesture is, with the rest of the route as the part. The
two functions of a stage follow no route, so an operation whose route names a place
below the input answers no operation.

A [`Command`](@ref) is a payload as a gesture is. Where `iomap` holds no children,
the method of the stage and then the method of the kind of the input do it, at the
rest of the route, or at the selection of the input when the change has no route
([`make_command_operation`](@ref)). A `CollectIntents` with a route lists the
table of the input with the rest of the route as the place of its commands.

**A stage reads the answer of the stage nearer the screen by the rule of a level.**
A change that holds a gesture and an operation is the answer of a stage nearer the
screen, which a chain carries back. The operation maps back first, and then the
rules of this stage read the mapped answer as the answer of its child
(`read_gesture(p, iomap, gesture; answer)`): a rule replaces it only when its
`override` condition holds for it, and an answer that collects joins the answer of
the rules ([`read_child_intent`](@ref)). So a stage writes its rules on the answer as
methods of `read_gesture` and its map as methods of `map_operation_backward`, and
needs no reader of its own. A plain rule answers only when `answer` is `nothing`. A
chain collects the rows of the gesture help of each stage itself, so a carried
`CollectIntents` list only maps back, and so does an answer that collects: a stage
that joins its layer to it does so in a reader of its own.
"""
function read_intent(p::Projection, recursion, change::Intent, iomap)
    change.route === nothing || get_child_iomaps(iomap) === nothing ||
        return read_routed_child(recursion, change, iomap)
    change.route isa ConcreteReference && change.operation !== nothing &&
        return Intent(change.gesture, nothing)
    payload = change.operation === nothing ? change.gesture : change.operation
    op = payload isa Operation ? map_operation_backward(p, iomap, payload) :
         payload isa Command ? _read_stage_command(p, iomap, payload, nothing, change.route) :
         payload isa CollectIntents && change.route !== nothing ?
             _collect_routed_stage_intents(p, iomap, payload, change.route) :
         payload isa Union{Event, Gesture, CollectIntents} ? read_gesture(p, iomap, payload) : nothing
    gesture = change.gesture
    # A chain collects the rows of each stage by itself (`CollectIntents`), so a
    # carried collection only maps back, and so does an answer that collects, such
    # as the layers of a dwell, which a container also passes down to the child that
    # its selection names, to map it back.
    if change.operation !== nothing && gesture !== nothing && !(gesture isa CollectIntents) &&
       op isa Operation && !is_collecting_operation(op)
        op = _read_level(op, gesture) do given
            read_gesture(p, iomap, gesture; answer = given)
        end
    end
    return Intent(gesture, op, change.description, change.domain)
end

# The rows of one stage that a route reaches, with no child: the table of the stage
# at the selection of its input, then the table of the input with `place`, the rest
# of the route, as the place of its commands.
function _collect_routed_stage_intents(p::Projection, iomap, collect::CollectIntents, place)
    own = read_projection_gesture(p, iomap, collect)
    input = get_iomap_input(iomap)
    table = input isa Document ? read_gesture(input, collect; place) : nothing
    merge_collected_intents(_get_collected(own), _get_collected(table))
end

"""
    read_routed_intent(projection, recursion, change, iomap) -> Intent

What a reader gets back from a child that `change` goes to, where `change` is
what [`follow_intent_route`](@ref) gave for that child. When no route remains,
the child's input is the place of the change. For an operation, the child is not
read, and the answer is the operation that `change` carries, with no route. For a
gesture, the child is the part that the gesture is for, and it reads the gesture.
Otherwise the child reads `change` with `read_intent`.

A [`Command`](@ref) and a `CollectIntents` keep the empty route, so the part reads
them at itself, and a container that is the part does not pass them on along its
selection: a command acts at its place, and the parts below the place are not on
its path.

Use it to pass a change with a route to one child from a 4-arg reader: it reads
the child, or it answers the operation when the child is its place.

# Example

    routed = follow_intent_route(change, FieldReferenceStep("content"))
    routed === nothing && return Intent(change.gesture, nothing)
    answer = read_routed_intent(child.projection, recursion, routed, child)

See also `follow_intent_route`, which gives the route that remains for the child,
and `read_intent`, which it calls.
"""
function read_routed_intent(projection, recursion, change::Intent, iomap)
    change.route isa EmptyReference || return read_intent(projection, recursion, change, iomap)
    change.operation === nothing && change.gesture isa Union{Command, CollectIntents} &&
        return read_intent(projection, recursion, change, iomap)
    # The part reads the gesture as a gesture at its point, with no route: a
    # container that is the part reads it with its own reader, as a leaf does.
    change.operation === nothing && change.gesture !== nothing &&
        return read_intent(projection, recursion,
                           Intent(change.gesture, nothing, change.description, change.domain),
                           iomap)
    Intent(change.gesture, change.operation, change.description, change.domain)
end

get_child_iomaps(iomap) = nothing
get_content_iomap(iomap) = iomap
get_child_iomaps(iomap::ContentIoMap) = Any[iomap.inner_iomap]
get_child_iomaps(iomap::ChildrenIoMap) = _find_entry_iomaps(iomap.child_iomaps)

# The IoMaps among the entries of a container: an entry is an IoMap, a tuple whose
# last member is one (a place and the IoMap of what is there), or empty.
function _find_entry_iomaps(entries)
    found = Any[]
    for entry in entries
        entry isa Tuple && !isempty(entry) && (entry = last(entry))
        entry isa IoMap && push!(found, entry)
    end
    found
end

"""
    read_routed_child(recursion, change, iomap) -> Intent

The answer of the child that the route of `change` reaches, for a container whose
IoMap holds its children ([`get_child_iomaps`](@ref)). The route is read from the
input of `iomap` one step at a time, until the node it reaches is the input of a
child. That child gets `change` with the rest of the route
([`read_routed_intent`](@ref)), and its answer comes back rerooted by the steps
taken, as the answer to a gesture does. A container can hold a child through a
node that has no IoMap of its own, as a split pane holds each pane in a
`LayoutConstraint`, so the walk goes on until it reaches a child; a child whose
input is the input of the container gets the whole route. The child reads the
change through [`read_child_by_route`](@ref), so a container that draws its
children in frames of their own gives a pointer gesture to the child with the
point in the child's frame.

**A gesture goes out from its part.** When the route reaches no child, the deepest
node it reached is the part, and it may be the container itself. Then, and after
a child answers, the documents that the walk passed read the gesture with their
own tables (`read_gesture`), the deepest first, up to the input of the container.
The input of a child that answered nothing reads too, because the reader of a
projection need not ask that table. Each document reads by the rule of a level of
[`read_child_intent`](@ref): with no answer from deeper, a rule that matches
answers; with an answer, a rule replaces it only when its `override` condition
holds for it, so the nearest answer stays unless a rule further out takes it on
purpose; after an answer that collects ([`is_collecting_operation`](@ref)), each
document reads too, and an answer of the same kind is joined
([`join_collected_operations`](@ref)). The tables of the documents are asked, not the readers of
the projections: a projection changes an answer on its way up. A change that
already carries an operation goes to its place and is not read.

**The route gives each document its place.** Each document that the walk passed
reads with the steps of the route below it as `place`: a command binding of its
table, and a [`Command`](@ref) that the route carries, act there, and not at the
selection. So a command that a menu routes to the tab under the pointer acts on
that tab.
"""
function read_routed_child(recursion, change::Intent, iomap)
    children = something(get_child_iomaps(iomap), Any[])
    node, route = get_iomap_input(iomap), change.route
    taken = ReferenceStep[]
    nodes = Any[node]
    while true
        for child in children
            get_iomap_input(child) === node || continue
            steps = Tuple(taken)
            inner = read_child_by_route(get_iomap_projection(iomap), recursion,
                                        follow_intent_route(change, steps...), iomap, child)
            answer = reroot_operation(inner.operation, steps)
            return Intent(change.gesture,
                          _read_outward(change, answer, nodes, taken, !(answer isa Operation);
                                        rest = route))
        end
        route isa ConcreteReference || break
        step = get_reference_head(route)
        node = try
            evaluate_reference_step(step, node)
        catch exception
            is_fault_exception(exception) || rethrow()
            break
        end
        push!(taken, step)
        push!(nodes, node)
        route = get_reference_tail(route)
    end
    Intent(change.gesture, _read_outward(change, nothing, nodes, taken, true; rest = route))
end

"""
    read_child_by_route(projection, recursion, change, iomap, child) -> Intent

The answer of `child`, one of the child IoMaps of `iomap`, to `change`, whose
route leads into that child: how [`read_routed_child`](@ref) reads each child
that a route reaches. `projection` is the projection of `iomap`. By default the
child reads `change` as it is. A container that draws its children in frames of
their own adds a method for its projection, which moves the point of a pointer
gesture into the frame of `child` and moves the positions of the answer back,
as it does for a gesture that it gives to the child at the point. So a route
gives a part the point in its own frame.
"""
read_child_by_route(projection, recursion, change::Intent, iomap, child) =
    read_routed_intent(get_iomap_projection(child), recursion, change, child)

"""
    read_gesture_outward(answer, gesture, document; steps, with_part = false) -> operation or answer

The answer to a pointer `gesture` that a container gave by position to the child
at its point, read outward over the container's own stretch. `document` is the
input of the container, `steps` lead from it to the input of the child, and
`answer` is the child's answer in the frame of the container. The documents on
the steps above the child's input read the gesture with their own tables
(`read_gesture`), the deepest first, up to `document`, by the rule of a level of
[`read_child_intent`](@ref): with no answer from deeper, a rule that matches
answers; with an answer, a rule replaces it only when its `override` condition
holds for it; after an answer that collects, an answer of the same kind is joined.
The child's input does not read here: the hand-off to
the child (`read_child_event`) reads the documents inside the child when the
child answers nothing. With `with_part`, the document at the end of `steps` reads
too, as the part itself.

Use it in a container that gives a pointer gesture to a child at its point, as a
click and a dwell, after it put the child's answer in its own frame.
"""
function read_gesture_outward(answer, gesture, document; steps, with_part::Bool = false)
    nodes = Any[document]
    taken = ReferenceStep[]
    node = document
    for step in steps
        node = try
            evaluate_reference_step(step, node)
        catch exception
            is_fault_exception(exception) || rethrow()
            break
        end
        push!(taken, step)
        push!(nodes, node)
    end
    _read_outward(Intent(gesture), answer, nodes, taken, with_part)
end

"""
    read_child_intent(projection, recursion, change, iomap, child, steps = ();
                      read_child = read_routed_intent) -> Intent

The one passing of `change` from a container to `child`, the IoMap of the child
that the container chose for it, and back: what a container reader calls once it
knows which child the change goes to. `projection` and `iomap` are the container's,
and `steps` lead from the input of the container to the input of the child.

- The child reads `change` with `read_child(child_projection, recursion, routed,
  child)`, where `routed` has the route that remains below `steps`
  ([`follow_intent_route`](@ref)). By default the child reads with its own
  `read_intent` ([`read_routed_intent`](@ref)). A container that draws its children
  in frames of their own gives a `read_child` that moves the point of a pointer
  gesture into the frame of the child and the positions of the answer back, because
  the kernel knows no position. A change whose route does not start with `steps`
  does not reach the child, and the answer is no operation.
- With `child === nothing`, no child reads, and the container is the part: only the
  rules of the container answer.
- A change that holds an operation as its gesture (`Intent(operation)`) passes as
  that operation.
- The answer of the child comes back rerooted by `steps`, with the description and
  the domain of the answer, or of `change` when the answer has none.
- For a gesture, the answer then goes up level by level: through the documents on
  `steps` below the input of the container, the deepest first, and last through
  the container itself, `read_gesture(projection, iomap, gesture)`. At each level
  the answer is rerooted into the input of that level, and the rules of the level
  read it. With no answer, the first rule that matches answers. With an answer, a
  rule replaces it only when its `override` condition holds for it
  ([`fire_gesture_bindings`](@ref)), so a plain rule never does, and of two nested
  parts with the same rule the inner one keeps the gesture when the condition of the
  outer one rejects the answer of the inner one. An answer that collects
  (`is_collecting_operation`), such as the layer of a dwell, lets each level answer
  too, and an answer of the same kind is joined. A `CollectIntents` list holds the
  rows of the child, then of each level out. The input of the child is not read
  here: the child reads it. A child whose input is the input of the container
  shares that table, so the container then reads only the table of its projection.

Use it in a container reader after it chose the child: by the position of a pointer
gesture, by its selection for a key, or by the route of an operation.

# Example

    child = iomap.content_iomap
    read_child_intent(p, recursion, change, iomap, child, (FieldReferenceStep("content"),))

See also `read_intent`, which the child reads with, and `read_gesture`, which the
rules of each level answer with.
"""
function read_child_intent(projection, recursion, change::Intent, iomap, child, steps::Tuple = ();
                           read_child = read_routed_intent)
    change.operation === nothing && change.gesture isa Operation &&
        (change = Intent(nothing, change.gesture, change.description, change.domain, change.route))
    routed = change.route === nothing ? change : follow_intent_route(change, steps...)
    routed === nothing && return Intent(change.gesture, nothing, change.description, change.domain)
    inner = child === nothing ? Intent(change.gesture, nothing) :
            read_child(get_iomap_projection(child), recursion, routed, child)
    answer = inner.operation isa Operation ? inner.operation : nothing
    description = isempty(inner.description) ? change.description : inner.description
    domain = isempty(inner.domain) ? change.domain : inner.domain
    gesture = change.gesture
    if change.operation === nothing && gesture !== nothing
        # Up from the child, one step at a time: `nodes[i]` is reached by
        # `steps[1:i-1]`, so after the step `steps[i]` the answer is in the frame of
        # `nodes[i]`, whose rules read it there. The input of the child reads in the
        # child, and the input of the container reads last, with its projection.
        nodes = _find_step_nodes(get_iomap_input(iomap), steps)
        for index in length(steps):-1:1
            answer = reroot_operation(answer, (steps[index],))
            (2 <= index <= length(nodes) && nodes[index] isa Document) || continue
            document = nodes[index]
            answer = _read_level(answer, gesture) do given
                read_gesture(document, gesture; answer = given)
            end
        end
        shares_input = child !== nothing && get_iomap_input(child) === get_iomap_input(iomap)
        answer = _read_level(answer, gesture) do given
            shares_input ? read_projection_gesture(projection, iomap, gesture; answer = given) :
                           read_gesture(projection, iomap, gesture; answer = given)
        end
    else
        answer = reroot_operation(answer, steps)
    end
    Intent(gesture, answer isa Operation ? answer : nothing, description, domain)
end

# The documents that `steps` reach from `document`: the first is `document`, and a
# step that fails to evaluate ends the list.
function _find_step_nodes(document, steps)
    nodes = Any[document]
    node = document
    for step in steps
        node = try
            evaluate_reference_step(step, node)
        catch exception
            is_fault_exception(exception) || rethrow()
            break
        end
        push!(nodes, node)
    end
    nodes
end

# The answer after the rules of one level read `gesture` with `read(given)`, where
# `given` is the answer of the child that the rules see: a collection gathers every
# row; with no answer, the level answers; an answer that collects is no answer for
# the rules, and joins an answer of the same kind; any other answer is given to the
# rules, and an answer of the rules replaces it, as only a rule whose `override`
# condition holds for it answers then.
function _read_level(read, answer, gesture)
    gesture isa CollectIntents &&
        return merge_collected_intents(_get_collected(answer), _get_collected(read(nothing)))
    given = answer isa Operation && !is_collecting_operation(answer) ? answer : nothing
    own = read(given)
    own isa Operation || return answer
    (answer === nothing || given !== nothing) && return own
    is_collecting_operation(own) ? join_collected_operations(answer, own) : answer
end

# The documents of a walk read the gesture of `change`, from the deepest out to
# the input of the container: `nodes[i]` is reached by `taken[1:i-1]`. The last
# node reads only `with_last`: when no child took the route, or when the child
# that took it answered nothing, because the reader of a projection need not ask
# the table of its input. An answer that is no operation, such as the gesture
# that a reader hands back when it declines, counts as none, and comes back when
# no document answers. Each document reads by the rule of a level (`_read_level`):
# its rules read the answer from deeper, and replace it only when their `override`
# condition holds for it. The answer is in the frame of the input of the
# container, so a condition reads its kind, not its paths. With `rest`, the route
# that remains below the last node of a routed walk, each document reads with the
# steps below it as its place; without it, each reads at its selection.
function _read_outward(change::Intent, answer, nodes, taken, with_last::Bool; rest = nothing)
    change.operation === nothing && change.gesture !== nothing || return answer
    found = answer isa Operation ? answer : nothing
    for index in (with_last ? length(nodes) : length(nodes) - 1):-1:1
        document = nodes[index]
        document isa Document || continue
        prefix = Tuple(taken[1:(index - 1)])
        place = rest === nothing ? nothing : foldr(ConcreteReference, taken[index:end]; init = rest)
        found = _read_level(found, change.gesture) do given
            reroot_operation(read_gesture(document, change.gesture; answer = given, place), prefix)
        end
    end
    found === nothing ? answer : found
end

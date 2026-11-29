# Fragment of `GestureBindingModule` — `GestureBinding`, one rule pairing a
# gesture with what it produces, and the table a document or a projection
# answers with.

struct GestureBinding
    pattern::Union{GesturePattern,Nothing}
    operation::Function
    applicable::Function
    description::String
    domain::String
    override::Function
    name::Union{String,Nothing}
    command::Union{Function,Nothing}
end

"""
    GestureBinding(pattern, operation; applicable, description, domain,
                   override = Returns(false), name = nothing)

One rule: `pattern` is the gesture it answers and `operation` is what it makes of
it. The rest says when the rule stands, when it replaces an answer, and how it is
shown.

`operation(document, gesture, answer)` makes the operation, or `nothing` to decline.
`answer` is the answer of the child: the operation that a part or a stage nearer
the gesture made of it, or `nothing` when the child answered nothing. So a rule can
build its operation from that answer, as a rule of a line finds its line from the
caret that the child moved.

`override(answer)` answers whether the rule replaces `answer` when the child
answered. The default, `Returns(false)`, is a plain rule: it answers only when the
child answered nothing. `Returns(true)` is an unconditional rule, and any other
function is a condition on the answer, as `is_selection_change(answer)` lets a link
take a click back from the text that moved its caret for it, and from nothing else.
This is what `override(...)` in a `@gestures` table writes.
[`fire_gesture_bindings`](@ref) reads it.

`applicable(document, selection)` answers whether the rule stands where the
selection is, and the default is a rule that always stands. `description` is the
text that a listing of the bindings shows, `domain` is the vocabulary it belongs to,
and `name` is the text that a user types to run the rule with no gesture.

A rule of this form is a **gesture binding**: its operation reads the gesture. A
rule that starts a [`Command`](@ref) is a **command binding**, which the next form
makes.
"""
GestureBinding(pattern, operation; applicable = (document, selection) -> true,
               description::AbstractString, domain::AbstractString,
               override::Function = Returns(false), name = nothing) =
    GestureBinding(pattern, operation, applicable, String(description), String(domain),
                   override, name, nothing)

"""
    GestureBinding(pattern, command::Command; domain, operation = make_command_operation,
                   description = describe_command(command), override = Returns(false))

A **command binding**: the gesture `pattern` starts `command`, and the part does it
at its place. `pattern` can be `nothing`, for a command that no gesture starts. The
binding is data apart from the method of its command, so it names the command by
its value, as a setting of the keys of a person can.

`operation(document, command, place)` makes the operation of the part, by default
the method of the kind of part ([`make_command_operation`](@ref)). A table of a
stage gives the method of the stage. [`fire_gesture_bindings`](@ref) gives it the
place: the selection for a key, and the rest of the route for a routed read. The
field `command` holds a function of the gesture that makes the command, so a table
can make the fields of a command from the variables of its pattern
([`@gestures`](@ref)). With `nothing` for the gesture, it gives the command when the
command needs no gesture, and `nothing` when it does.
"""
GestureBinding(pattern, command::Command; domain::AbstractString,
               operation::Function = _make_document_command_operation,
               description::AbstractString = describe_command(command),
               override::Function = Returns(false)) =
    GestureBinding(pattern, operation, (document, selection) -> true, String(description),
                   String(domain), override, String(description), Returns(command))

# The method of the kind of part, in the order of the arguments of the operation
# of a command binding: `(document, command, place)`.
_make_document_command_operation(document, command, place) =
    make_command_operation(command, document, place)

"""
    is_command_binding(binding) -> Bool

Whether `binding` starts a [`Command`](@ref), rather than making its operation of
the gesture.
"""
is_command_binding(binding::GestureBinding) = binding.command !== nothing

"""
    get_binding_command(binding, gesture = nothing) -> Command | Nothing

The command that `gesture` starts through `binding`, or `nothing` for a gesture
binding. With no gesture, the command when it needs none, and `nothing` for a
command whose fields come from the gesture.
"""
get_binding_command(binding::GestureBinding, gesture = nothing) =
    binding.command === nothing ? nothing : binding.command(gesture)

# The operation of one binding for `gesture`: a gesture binding reads the gesture
# and the answer of the child, and a command binding makes its command and does it
# at `place`.
function _make_binding_operation(binding::GestureBinding, target, gesture, answer, place)
    binding.command === nothing && return binding.operation(target, gesture, answer)
    command = binding.command(gesture)
    command === nothing ? nothing : binding.operation(target, command, place)
end

# ─────────────────────────────────────────────────────────────────────────
# Registry (own bindings per type) + supertype inheritance
#
# Own bindings are held in `get_document_gesture_bindings_own(::Type{T})` *methods*
# (emitted by `@gestures`), not a mutable table, so they persist across
# precompilation — mutating a Dict at a module's load time would be lost.
# `collect_document_gesture_bindings` walks the supertype chain over those methods.
# ─────────────────────────────────────────────────────────────────────────

get_document_gesture_bindings_own(::Type) = GestureBinding[]

"""
    collect_document_gesture_bindings(T::Type)  -> Vector{GestureBinding}
    collect_document_gesture_bindings(document) -> Vector{GestureBinding}

Every binding that applies to document type `T`: `T`'s own bindings, most specific
first, followed by each supertype's, walking up the chain. The result is the reified
table the [`read_bound_gesture`](@ref) interpreter fires and an inspector shows —
one source of truth.

The walk runs on each call and is not memoised: a process-wide cache keyed by type
is exactly the kind of module-level mutable state that ties independent editors
together (PAR-NO-PROJECTION-GLOBALS, PAR-PER-EDITOR-STATE). Each table that
`@gestures` declares is a constant, built once when its module loads, so the walk
only appends a handful of vectors, which costs nothing next to the event that
provoked it.
"""
function collect_document_gesture_bindings(T::Type)
    result = GestureBinding[]
    S = T
    while true
        append!(result, get_document_gesture_bindings_own(S))
        # A document type with a layout carries its bindings on a UnionAll that
        # `@gestures` names: its schema type, such as `Length{Meter}`, and the bare
        # stem, such as `Length`. The supertype walk visits neither, so each
        # concrete level also asks both, the schema type first.
        schema = get_document_schema_type(S)
        schema === S || append!(result, get_document_gesture_bindings_own(schema))
        stem = S isa DataType ? S.name.wrapper : S
        stem === S || stem === schema || append!(result, get_document_gesture_bindings_own(stem))
        S === Any && break
        S = supertype(S)
    end
    return result
end
collect_document_gesture_bindings(document::Document) =
    collect_document_gesture_bindings(typeof(document))

get_instance_gesture_bindings(document) = GestureBinding[]

"""
    fire_gesture_bindings(bindings, target, event; selection, answer = nothing,
                          place = selection) -> Operation | Nothing

The firing loop: the first binding whose pattern matches the event, whose
`applicable` precondition holds for `target` + `selection`, and whose `operation`
returns non-`nothing`, wins. A binding whose operation returns `nothing` is a finer
event-dependent decline and is skipped, so a later binding may still fire.

A binding with no pattern is skipped: it has no gesture, so no event fires it. Run
it with [`fire_named_gesture_binding`](@ref).

`answer` is the answer of the child of the level that fires the table: the
operation that a part or a stage nearer the gesture already made of the event, or
`nothing` when the child answered nothing. The reader of a level asks its child
first and then fires its own table with that answer, so the answer goes up level by
level, innermost first ([`read_child_intent`](@ref)). With no answer, every binding
can fire. With an answer, a binding fires only when its `override` condition holds
for the answer, and then its operation replaces the answer: a plain binding never
does, an unconditional one always does, and a condition such as
`is_selection_change(answer)` takes a click back only from a move of the caret. A composed reader
drops an answer that no stage can carry, such as a character insert on a delimiter,
so the event arrives with no answer at the stage that cannot carry it. So a
structural gesture needs no guard against firing mid-text: a key that is text where
it is typed never arrives with no answer.

A command binding makes its command of the gesture and does it at `place`, a
reference from `target`. A key goes along the selection, so its place is the
selection. A routed read gives the rest of the route
([`read_routed_child`](@ref)).

This is the one place a table of bindings becomes an operation. Anything holding
bindings — a document, an instance, a projection — fires them through here rather
than walking them itself, so *what fires* cannot drift from what a listing shows.
"""
function fire_gesture_bindings(bindings, target, event; selection, answer = nothing,
                               place = selection)
    # Asked what is available rather than for one thing to happen: answer with all
    # of them instead of the first match. Same table, same preconditions, same
    # operation closures — so what is listed cannot drift from what fires.
    event isa CollectIntents &&
        return collect_binding_intents(bindings, target, selection; place)
    for binding in bindings
        binding.pattern === nothing && continue
        answer === nothing || binding.override(answer) || continue
        if matches_gesture_pattern(binding.pattern, event) &&
           binding.applicable(target, selection)
            operation = _make_binding_operation(binding, target, event, answer, place)
            operation === nothing || return operation
        end
    end
    return nothing
end

"""
    fire_named_gesture_binding(bindings, target, name; selection) -> Operation | Nothing

Run the first binding of `bindings` called `name`, whose `applicable`
precondition holds for `target` + `selection`, and whose `operation` returns
non-`nothing`. The counterpart of [`fire_gesture_bindings`](@ref): where that one
selects a binding by the event that fires it, this one selects it by the name a
user types.

The operation closure gets `nothing` for the event and for the answer. A named
binding never reads the event, because `@gestures` withholds the name from a rule
that binds a pattern variable. A name comes from a user who picked a command from a
list, so no child answered it first.
"""
function fire_named_gesture_binding(bindings, target, name::AbstractString; selection)
    for binding in bindings
        binding.name == name || continue
        binding.applicable(target, selection) || continue
        operation = _make_binding_operation(binding, target, nothing, nothing, selection)
        operation === nothing || return operation
    end
    return nothing
end

"""
    collect_binding_intents(bindings, target, selection; place = selection)
        -> CollectedIntentsOperation

One `Intent` per binding in `bindings`, each carrying the operation that binding
would produce right now, expressed against `target`. The `Intent` of a command
binding carries its command, which it does at `place`, so a listing tells each
command apart by its identity and not by its text.

The counterpart of [`fire_gesture_bindings`](@ref) for the `CollectIntents`
payload: where firing stops at the first match, this builds them all. A binding
whose precondition fails, or whose operation declines, still yields an `Intent` —
with `operation === nothing`, which is the greyed row a listing shows.

The operation closure gets `nothing` for the event and for the answer, so a binding
that *reads* the event yields an `Intent` with no operation: it has no meaning without the keystroke
that carries its argument. `@gestures` marks exactly those by withholding the
`name`. Such a binding still earns its row — a listing should say the key exists —
it simply cannot be run from a list.
"""
function collect_binding_intents(bindings, target, selection; place = selection)
    intents = Intent[]
    for binding in bindings
        runnable = binding.name !== nothing
        operation = (runnable && binding.applicable(target, selection)) ?
                    _make_binding_operation(binding, target, nothing, nothing, place) : nothing
        push!(intents, Intent(binding.pattern, operation, binding.description,
                              binding.domain, nothing, get_binding_command(binding)))
    end
    CollectedIntentsOperation(intents)
end

"""
    collect_command_keys(type, command) -> Vector{GesturePattern}

The patterns of the bindings that start `command` in a part of `type`, in the order
of its table ([`collect_document_gesture_bindings`](@ref)). A menu item and a button
that start the command show them. A command that no binding of `type` starts has
none.
"""
function collect_command_keys(type::Type, command::Command)
    GesturePattern[binding.pattern for binding in collect_document_gesture_bindings(type)
                   if binding.pattern !== nothing && get_binding_command(binding) == command]
end

"""
    read_bound_gesture(target, event; answer = nothing, place = nothing) -> Operation | Nothing
    read_bound_gesture(target, event, selection; answer = nothing, place = selection)
        -> Operation | Nothing

Fire the first matching binding for `target`, checking its per-instance
[`get_instance_gesture_bindings`](@ref) ahead of its per-type
[`collect_document_gesture_bindings`](@ref) table (which walks the supertype chain), so
an instance can add to, shadow, or suppress the type's defaults.

`selection` defaults to `target`'s own — pass it explicitly for a target that has
none of its own, such as a node whose identity is its path inside an enclosing tree
(then it is usually the enclosing document's). A target with neither instance nor
type bindings yields `nothing`. `answer` is the answer of the child, and with it only
a binding whose `override` condition holds for it fires — see
[`fire_gesture_bindings`](@ref). `place` is where a command binding does its
command; `nothing` takes the selection.
"""
function read_bound_gesture(target, event, selection; answer = nothing, place = selection)
    bindings = _gesture_bindings(target)
    isempty(bindings) && return nothing
    return fire_gesture_bindings(bindings, target, event; selection, answer, place)
end

function read_bound_gesture(target, event; answer = nothing, place = nothing)
    bindings = _gesture_bindings(target)
    # Read the selection only once a binding could fire: reading a cell to answer
    # "no bindings" would register a dependency on it for nothing.
    isempty(bindings) && return nothing
    selection = get_selection(target)
    return fire_gesture_bindings(bindings, target, event; selection, answer,
                                 place = place === nothing ? selection : place)
end

# The instance's own bindings ahead of its type's, so an instance shadows a
# same-pattern default.
function _gesture_bindings(target)
    instance = get_instance_gesture_bindings(target)
    type = collect_document_gesture_bindings(typeof(target))
    isempty(instance) ? type : (isempty(type) ? instance : vcat(instance, type))
end

# The projection-independent reader for any `@gestures`-declared document is the
# table interpreter. Documents with no registered gestures get `nothing`. `answer`
# (the answer of the child for this event) lets only a binding whose `override`
# condition holds for it fire — see `fire_gesture_bindings`. `place` is where a
# command binding does its command, and `nothing` takes the selection.
#
# A command is a payload of the readers, as a gesture is: the method of the kind of
# the document does it at `place` (`make_command_operation`), so the method table
# is the table of a command. A part nearer the place that answered keeps the
# command, because no part further out takes a command over.
function read_gesture(document::Document, event; answer = nothing, place = nothing)
    event isa Command || return read_bound_gesture(document, event; answer, place)
    answer === nothing || return nothing
    make_command_operation(event, document, place === nothing ? get_selection(document) : place)
end

"""
    compute_applicable_gesture_bindings(document, bindings) -> Vector{GestureBinding}

The subset of `bindings` whose `applicable` precondition holds for `document`'s
current selection — the ones that would fire in the state the document is in.
"""
function compute_applicable_gesture_bindings(document, bindings)
    selection = get_selection(document)
    GestureBinding[b for b in bindings if b.applicable(document, selection)]
end

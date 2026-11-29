# Fragment of `GestureBindingModule` — the `@gestures` / `@gesture_set` authoring
# DSL. The left-hand side of a rule is the event pattern syntax, parsed by
# `GestureModule`'s exported parser (`parse_gesture_pattern_rule`,
# `build_gesture_pattern_expr`, `build_gesture_field_bindings`) rather than
# re-implemented here.

# Is this pattern slot the absence of a gesture? The parser hands `nothing` over as
# the symbol it was written as; a spliced value arrives as `nothing` itself.
_is_no_pattern(ex) = ex === :nothing || ex === nothing

# Build the `GestureBinding(...)` expression for a rule with no gesture — a rule
# whose pattern slot is `nothing` and that names no command. `rhs` is everything
# right of the `=>`, and it must be `"description" => body`: the description is
# mandatory here, because it is the name the user types and there is no pattern to
# derive a rendering from. The operation closure still takes an event and an answer
# so every binding fires through one loop, but both are unused — such a rule binds
# no pattern variable, and no child answers a name.
function _no_gesture_binding_expr(rhs, domain::String)
    (rhs isa Expr && rhs.head == :call && rhs.args[1] == :(=>) &&
     rhs.args[2] isa String) ||
        error("@gestures: a `nothing` rule needs a description — write " *
              "`nothing => \"what it does\" => rhs`, got `$rhs`")
    description = rhs.args[2]
    body = rhs.args[3]
    operation = :(($(esc(:doc)), $(gensym(:event)), $(gensym(:answer))) -> $(esc(body)))
    :(GestureBinding(nothing, $operation; applicable = _applicable,
                     description = $description, domain = $domain, name = $description))
end

# Whether `e` is the block-level precondition, a bare `when(expr)` call.
_is_block_condition(e) = e isa Expr && e.head == :call && e.args[1] == :when && length(e.args) == 2

# Parse a `@gestures` / `@gesture_set` body into `(applicable_expr, items,
# definitions)`: the block precondition closure expression, the ordered list of
# table entries — each either a `GestureBinding(...)` expression or a `splice`d
# `Vector{GestureBinding}` splat — and the top-level code that the commands of the
# table need: their types, their texts and their methods. `domain` tags every
# binding built here. Bindings reference a hygienic `_applicable` local that the
# caller binds to `applicable_expr`; both macros wrap the items in the same
# `let _applicable = …`. `document_type` is the kind of part whose methods the
# commands get, and `nothing` for a set, which names no command.
function _parse_gesture_block(entries, domain::String; scope::Module, document_type = nothing)
    # Block-level precondition: a bare `when(expr)` call (one argument). It holds for
    # every rule of the block, so a block has at most one. A command reads it in its
    # method, with the place as `sel`, so it is found before the rules.
    conditions = [e.args[2] for e in entries if _is_block_condition(e)]
    length(conditions) <= 1 ||
        error("@gestures: a block takes one `when(expr)`, and `$(conditions[2])` is a second")
    condition = isempty(conditions) ? nothing : conditions[1]
    items, definitions = Any[], Any[]

    for e in entries
        e isa LineNumberNode && continue
        _is_block_condition(e) && continue
        # Splice a reusable `Vector{GestureBinding}` (e.g. a `@gesture_set`) inline,
        # preserving position — the cross-type sharing single inheritance cannot do.
        if e isa Expr && e.head == :call && e.args[1] == :splice && length(e.args) == 2
            push!(items, :($(esc(e.args[2]))...))
            continue
        end
        rule_items, rule_definitions = _parse_gesture_rule(e, domain; scope, document_type, condition)
        append!(items, rule_items)
        append!(definitions, rule_definitions)
    end

    applicable = condition === nothing ?
        :((($(esc(:doc)), $(esc(:sel))) -> true)) :
        :(($(esc(:doc)), $(esc(:sel))) -> $(esc(condition)))

    return (applicable, items, definitions)
end

# `override(PATTERN) => …` is the rule `PATTERN => …` that replaces any answer of the
# child, and `override(PATTERN, CONDITION) => …` the rule that replaces it when
# CONDITION, an expression of `answer`, holds. Answer the plain rule, so the event
# parser sees it, and the expression of its `override` function: `Returns(false)`
# for a rule that `override` does not wrap.
function _unwrap_override(e)
    lhs = e.args[2]
    (lhs isa Expr && lhs.head == :call && lhs.args[1] == :override) ||
        return (e, :(Base.Returns(false)))
    length(lhs.args) in (2, 3) ||
        error("@gestures: `override` wraps one pattern and an optional condition, got `$lhs`")
    _is_no_pattern(lhs.args[2]) &&
        error("@gestures: `override(nothing)` is not a rule — override replaces the answer " *
              "of a gesture, and a `nothing` rule has none")
    condition = length(lhs.args) == 2 ? :(Base.Returns(true)) :
                :(($(esc(:answer))) -> $(esc(lhs.args[3])))
    (Expr(:call, :(=>), lhs.args[2], e.args[3]), condition)
end

# The parts of a command rule, `PATTERN => Name => "text" => body`, from `rhs`, the
# right side of the pattern: `(declaration, text, body)`, where `text` and `body` can
# be `nothing`, or `nothing` for a rule of any other form. The name of a command
# type ends in `Command`, which tells it from the body of a rule.
function _split_command_rule(rhs)
    head, rest = (rhs isa Expr && rhs.head == :call && rhs.args[1] == :(=>)) ?
                 (rhs.args[2], rhs.args[3]) : (rhs, nothing)
    name = head isa Expr && head.head === :call ? head.args[1] : head
    _is_command_name(name) || return nothing
    rest === nothing && return (head, nothing, nothing)
    rest isa Expr && rest.head == :call && rest.args[1] == :(=>) && rest.args[2] isa String &&
        return (head, rest.args[2], rest.args[3])
    rest isa String && error("@gestures: the command `$head` has a text and no body")
    (head, nothing, rest)
end

# The method of the kind of part `document_type` for a command of its table:
# `body` with `doc`, `place` and `command` in scope, after the block precondition
# `condition`, which reads the place as `sel`.
function _make_command_method(command_type, document_type, condition, body)
    guard = condition === nothing ? nothing :
        :((let $(esc(:sel)) = $(esc(:place)); $(esc(condition)) end) || return nothing)
    quote
        function $(@__MODULE__).make_command_operation($(esc(:command))::$command_type,
                                                        $(esc(:doc))::$(esc(document_type)),
                                                        $(esc(:place)))
            $guard
            $(esc(body))
        end
    end
end

# The binding of one gesture of a command rule, or `nothing` when the rule has no
# gesture and the command has fields that no gesture fills, so no binding can make
# it. `values` are the expressions that make the fields of the command from the
# variables of the pattern.
function _make_command_binding_expr(pattern, command_type, fields, values, description,
                                    domain, override; scope::Module)
    gesture = gensym(:gesture)
    pattern_expr, make, name = if _is_no_pattern(pattern)
        isempty(fields) || return nothing
        (:nothing, :($(Base.Returns)($command_type())), description)
    else
        rule = parse_gesture_pattern_rule(Expr(:call, :(=>), pattern, :nothing); scope)
        rule.type === nothing && error("@gestures: `_` catch-all is not allowed")
        guard = rule.guard === nothing ? :nothing :
            :($gesture -> $(build_gesture_field_bindings(rule, gesture, esc(rule.guard))))
        if isempty(fields)
            (build_gesture_pattern_expr(rule, guard), :($(Base.Returns)($command_type())), description)
        else
            any(isnothing, values) &&
                error("@gestures: each field of the command `$command_type` needs a value " *
                      "from the gesture, as `field::Type = variable`")
            built = build_gesture_field_bindings(rule, gesture,
                                                 :($command_type($(map(esc, values)...))))
            # A name carries no gesture, so a command made from one has no name.
            (build_gesture_pattern_expr(rule, guard),
             :($gesture -> $gesture === nothing ? nothing : $built), nothing)
        end
    end
    bound = gensym(:pattern)
    :(let $bound = $pattern_expr
          GestureBinding($bound, $(GlobalRef(@__MODULE__, :_make_document_command_operation)),
                         $(Base.Returns)(true),
                         $description, $domain, $override, $name, $make)
      end)
end

# The bindings and the top-level code of a command rule: the type and the text of
# a command that the rule declares, the method of the kind of part, and one binding
# for each gesture of `lhs`, a pattern, `nothing` or a tuple of them.
function _parse_command_rule(lhs, parts, override, domain::String; scope::Module,
                             document_type, condition)
    declaration, text, body = parts
    document_type === nothing &&
        error("@gesture_set: a set belongs to no kind of part, so it can not name the " *
              "command `$declaration`")
    name = declaration isa Expr && declaration.head === :call ? declaration.args[1] : declaration
    _, fields, values = declaration isa Expr && declaration.head === :call ?
                        _parse_command_declaration(declaration) : (name, Any[], Any[])
    definitions = Any[]
    if text !== nothing
        name isa Symbol ||
            error("@gestures: a table declares a command of its own module, got `$name`")
        push!(definitions, _make_command_definition(name, fields, text))
    end
    command_type = esc(name)
    body === nothing ||
        push!(definitions, _make_command_method(command_type, document_type, condition, body))
    description = text === nothing ? :($(@__MODULE__).describe_command($command_type)) : text
    patterns = lhs isa Expr && lhs.head === :tuple ? lhs.args : Any[lhs]
    items = Any[_make_command_binding_expr(pattern, command_type, fields, values, description,
                                           domain, override; scope) for pattern in patterns]
    (Any[item for item in items if item !== nothing], definitions)
end

# Build the bindings and the top-level code of one rule: PATTERN => [ "desc" => ] rhs
# (or when(PATTERN, guard) => …), with the pattern optionally wrapped in
# `override(…)` or `override(…, condition)`, a rule with no gesture
# `nothing => "desc" => rhs`, or a command rule `PATTERN => Name => "text" => body`.
function _parse_gesture_rule(e, domain::String; scope::Module, document_type = nothing,
                             condition = nothing)
    (e isa Expr && e.head == :call && e.args[1] == :(=>)) ||
        error("@gestures: expected `PATTERN => rhs`, `splice(set)`, or `when(expr)`, " *
              "got `$e`")
    e, override = _unwrap_override(e)
    command = _split_command_rule(e.args[3])
    command === nothing ||
        return _parse_command_rule(e.args[2], command, override, domain; scope, document_type,
                                   condition)
    # A rule with no gesture: `nothing => "description" => rhs`. The pattern slot
    # holds what the field holds, so the absence of a gesture needs no second
    # surface. The event parser never sees it — it reads a bare symbol as an event
    # type.
    _is_no_pattern(e.args[2]) && return (Any[_no_gesture_binding_expr(e.args[3], domain)], Any[])
    rule = parse_gesture_pattern_rule(e; scope = scope)
    rule.type === nothing && error("@gestures: `_` catch-all is not allowed")

    # Split an optional leading "description" out of the right side.
    description, body = if rule.result isa Expr && rule.result.head == :call &&
                           rule.result.args[1] == :(=>) && rule.result.args[2] isa String
        (rule.result.args[2], rule.result.args[3])
    else
        (nothing, rule.result)
    end

    event = gensym(:event)
    document = esc(:doc)

    # Per-rule event guard closure (from `when(PATTERN, cond)`).
    guard = rule.guard === nothing ? :nothing :
        :($event -> $(build_gesture_field_bindings(rule, event, esc(rule.guard))))

    # The pattern is built once and named, so the binding and the rendering of its
    # description read the same object.
    pattern = gensym(:pattern)

    # Operation closure: (doc, event, answer) -> rhs, with bound fields in scope.
    # `build_gesture_field_bindings` returns the body untouched when the rule binds
    # no pattern variable, and wraps it in a `let` when it does. Identity of the
    # result is therefore the answer to "does this rhs read the event?", asked
    # through the parser's own exported form rather than its field types.
    escaped_body = esc(body)
    bound_body = build_gesture_field_bindings(rule, event, escaped_body)
    reads_event = bound_body !== escaped_body
    operation = :(($document, $event, $(esc(:answer))) -> $bound_body)

    description_expr =
        description === nothing ? :(describe_gesture_pattern($pattern)) : description

    # The name a user types to run the rule from a command list. A rule with no
    # authored description has no name to type: its description is the gesture
    # rendering ("Ctrl+K"). A rule that reads the event has no name either,
    # because a name carries no event.
    name_expr = (description === nothing || reads_event) ? :nothing : description

    (Any[:(let $pattern = $(build_gesture_pattern_expr(rule, guard))
               GestureBinding($pattern, $operation; applicable = _applicable,
                              description = $description_expr, domain = $domain,
                              override = $override, name = $name_expr)
           end)], Any[])
end

"""
    @gestures DocumentType begin … end

Declare the reified gesture table for document type `DocumentType`. Each entry is one
of:

  - `PATTERN => "description" => rhs` — a rule (description optional); `PATTERN` uses
    the event pattern syntax, `rhs` builds the operation with `doc`, `answer` and any
    bound pattern variables in scope. `answer` is the answer of the child, or
    `nothing` when the child answered nothing; a plain rule answers only then.
  - `nothing => "description" => rhs` — a rule with **no gesture**. No key and no
    click reaches it. A user runs it by its description, which is also its name, so
    the description is mandatory here. `override(nothing)` is an error, and the rhs
    reads `doc` and `sel` only. This is how an operation reaches a user without
    spending a key on it, from the one table that already says what a document can
    do.
  - `PATTERN => Name => "text" => body` — a **command** of this kind of part
    ([`Command`](@ref)). The macro declares the type `Name` and its text, writes
    the method `make_command_operation(command::Name, doc::DocumentType, place)`
    with `body`, and the binding that starts the command. `body` reads `doc`,
    `place` and `command`: `place` is the selection for a key, and the rest of the
    route for a command that a route carries, such as the item of a context menu.
    The name of a command type ends in `Command`, which tells it from a body. The
    short forms:
      - `(PATTERN, PATTERN) => Name => …` — two gestures start the command;
      - `nothing => Name => …` — no gesture starts it;
      - `PATTERN => Name => body`, with no text — a command that
        [`@command`](@ref) declared, which several kinds of part share;
      - `PATTERN => Name`, with no body — one more gesture for a command whose
        method is written already;
      - `PATTERN => Name(field::Type = expression) => "text" => body` — a command
        with a field, which `expression` makes from the variables of the pattern,
        as `when(KeyDown(k; ctrl, alt), k in (:left, :right)) =>
        MoveFocusCommand(direction::Symbol = k)`. The body reads the field as
        `command.direction`. A command with a field that no gesture fills gets no
        binding, only its type and its method.
    A block `when(...)` is a condition of each command of the block, read with the
    place as `sel`. `override(...)` wraps the pattern as for any rule.
  - `when(PATTERN, cond) => …` — a rule with a per-rule event guard.
  - `override(PATTERN, condition) => …` — a rule that replaces the answer of the
    child when `condition`, an expression of `answer`, holds for it. The reader of a
    level asks its child first, and then the rules of the level read the answer
    (see [`GestureBinding`](@ref)). So `override(KeyPress('<'), is_text_edit(answer))`
    takes `<` back from the text that made it a character in a name, and leaves the
    answer of an inner element that already took it.
  - `override(PATTERN) => …` — a rule that replaces any answer of the child, such as
    a command of a container that its content must not take. Without `override`, a
    printable key that a text stage turned into a text edit reaches the document
    only where no stage can carry that edit, such as a `,` on a delimiter or in a
    number. Inside a string the edit is carried, so an ordinary structural rule needs
    no guard against firing mid-text.
  - `when(<expr over doc, sel>)` — an optional block-level `applicable` precondition
    (event-independent). A block has at most one, and it holds for every rule of the
    block.
  - `splice(set)` — splice a reusable `Vector{GestureBinding}` (typically a
    [`@gesture_set`](@ref)) in at this position.

Bindings shared by a whole type family go on the common abstract supertype and are
inherited by every subtype via [`collect_document_gesture_bindings`](@ref); a set shared
by *unrelated* types (no common supertype) is a `@gesture_set` `splice`d into each.

The macro builds the table once, when its module loads, so a name that a pattern or
a `splice` reads must be defined above the block. A condition and an `rhs` run at
each event.
"""
macro gestures(document_type, block)
    entries = block isa Expr && block.head == :block ? block.args : [block]
    applicable, items, definitions = _parse_gesture_block(entries, _type_name(document_type);
                                                          scope = __module__, document_type)
    table = gensym(:gesture_table)

    # Build the table once, in a hidden constant of the calling module, as
    # `@gesture_set` does, and emit a `get_document_gesture_bindings_own(::Type{T})`
    # method that answers it. A method, not a mutable registry, so the bindings
    # survive precompilation. The function name is module-qualified so the method
    # *extends* this module's generic regardless of how the caller imported it (a bare
    # `function get_document_gesture_bindings_own` would be hygienically gensym'd into
    # a fresh local function instead of extending ours).
    quote
        $(definitions...)
        const $(esc(table)) = let _applicable = $applicable
            GestureBinding[$(items...)]
        end
        function $(@__MODULE__).get_document_gesture_bindings_own(
                ::Type{$(esc(document_type))})
            $(esc(table))
        end
    end
end

"""
    @gesture_set name begin … end

Define a reusable, named `Vector{GestureBinding}` (a `const`) from the same body
grammar as [`@gestures`](@ref). `splice(name)` then includes it in any number of
`@gestures` blocks — the way to share a gesture group across document types that have
no common supertype (e.g. the same clipboard commands on two unrelated domains). The
set carries its own `when(…)` precondition, independent of the blocks it lands in;
its `domain` tag is `name`. Spliced bindings are shared objects, not copies.
"""
macro gesture_set(name, block)
    name isa Symbol || error("@gesture_set: expected a name, got `$name`")
    entries = block isa Expr && block.head == :block ? block.args : [block]
    applicable, items, _ = _parse_gesture_block(entries, string(name); scope = __module__)
    quote
        const $(esc(name)) = let _applicable = $applicable
            GestureBinding[$(items...)]
        end
    end
end

# Best-effort domain tag from the document-type expression (the bare type name).
_type_name(document_type) =
    document_type isa Union{Symbol, Expr} ? string(document_type) : "document"

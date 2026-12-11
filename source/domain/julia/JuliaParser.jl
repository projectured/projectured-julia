# Fragment of `JuliaModule`.
#
# Parser for Julia source code. Converts Julia source text into a `JuliaDocument`
# tree from `JuliaModule`.
#
# Provides:
# - `parse_julia(text)` — parse a Julia string into a `JuliaDocument`
# - `parse_julia_file(path)` — read and parse a `.jl` file from disk
#
# The parser delegates lexing and grammar to Julia's own parser (`Meta.parseall`,
# backed by `JuliaSyntax`). A single recursive pass (`convert_expr`) walks the
# native `Expr`/literal tree and builds `JuliaDocument` nodes directly — there is
# no intermediate representation of our own.
#
# Some constructs the `Expr` AST collapses are mapped to a default:
# - `a ? b : c` parses identically to an `if`, so it becomes `JuliaIf` (never `JuliaTernary`).
#
# A file of many statements becomes a `JuliaToplevel`, which prints each statement
# on a line of its own with no indentation, as Julia gives a file `:toplevel` and
# a body `:block`.
#
# A body and `begin … end` both parse to a block, and the place of the block tells
# them apart: the body of a construct becomes a `JuliaBlock` (`_convert_body`), and
# a block in the place of a value, an argument or a statement becomes a
# `JuliaBegin`, so it prints with its `begin` and its `end`.
#
# A construct with no node in the domain raises a clear error rather than
# being silently dropped.
# ── Operator classification ───────────────────────────────────────────────────
# Matches the operators the printer (`_julia_operator_string` / `JuliaToSyntax`)
# knows how to render. Anything outside these sets falls through to `JuliaCall`,
# which is lossless for display.

const BINARY_OPERATORS = ImmutableSet{Symbol}([
    :+, :-, :*, :/, :^, :%, :÷, :(==), :(!=), :(<), :(>), :(<=), :(>=),
    :(===), :(!==), :isa, :in, :∈, :∉, :(=>), :|>,
    :&, :|, :⊻, :\, ://, :<<, :>>, :>>>,
    # A broadcast of an operator is a call of the dotted operator.
    :.+, :.-, :.*, :./, :.^, :.%,
    Symbol(".=="), Symbol(".!="), Symbol(".<"), Symbol(".>"), Symbol(".<="), Symbol(".>=")])

const UNARY_OPERATORS = ImmutableSet{Symbol}([:-, :!, :~])

const COMPOUND_ASSIGNMENTS = ImmutableSet{Symbol}([:(+=), :(-=), :(*=), :(/=)])

# ── Entry points ──────────────────────────────────────────────────────────────

"""
    parse_julia(text::AbstractString) -> JuliaDocument

Parse a Julia source string into a `JuliaDocument` tree.

Top-level source with several statements becomes a `JuliaToplevel` with a
statement on each line; a single expression is returned bare. Statements on one
line with `;` between them are a `JuliaToplevel` with `on_one_line`, and a line
that ends with `;` sets its `trailing_semicolon`. A comment becomes a `JuliaComment`, a
`JuliaMultilineComment` or a `JuliaEndOfLineComment` (see "Comments" below).

Use it to read Julia source into a document that you can open in a pane or edit.

# Example

    julia_1 = parse_julia("f(x) = x + 1")

See also `parse_math` and `find_julia_definition`.

For the assistant.
"""
function parse_julia end

function parse_julia(text::AbstractString)
    source = String(text)
    comments = _collect_julia_comments(source)
    parsed = Meta.parseall(isempty(comments) ? source :
                           _format_julia_source_with_comment_markers(source, comments))
    # `parseall` always wraps in `Expr(:toplevel, …)` interleaved with
    # `LineNumberNode`s. Flatten: one real statement → bare, otherwise the top level.
    stmts = _convert_statements(parsed.args)
    # The parser gives a line that ends with `;` a `:toplevel` of its own, but the
    # `Expr` does not say whether the `;` follows its last statement: the text does.
    last = findlast(s -> !(s isa Union{JuliaComment, JuliaMultilineComment}), stmts)
    if last !== nothing && _has_trailing_semicolon(source)
        statement = stmts[last] isa JuliaEndOfLineComment ? stmts[last].subject : stmts[last]
        statement isa JuliaToplevel && (statement.trailing_semicolon = true)
    end
    length(stmts) == 1 && return stmts[1]
    return JuliaToplevel(stmts)
end

# Whether the last token of `text`, apart from spaces and comments, is `;`.
function _has_trailing_semicolon(text::AbstractString)
    code = String(text)
    last_kind = nothing
    for token in Base.JuliaSyntax.tokenize(code)
        kind = Base.JuliaSyntax.kind(token)
        kind in (Base.JuliaSyntax.K"Whitespace", Base.JuliaSyntax.K"NewlineWs",
                 Base.JuliaSyntax.K"Comment") && continue
        last_kind = kind
    end
    last_kind == Base.JuliaSyntax.K";"
end

"""
    parse_julia_file(path::AbstractString) -> JuliaDocument

Read a Julia source file from disk and parse it into a `JuliaDocument` tree.
"""
function parse_julia_file(path::AbstractString)
    parse_julia(read(path, String))
end

# ── Comments ──────────────────────────────────────────────────────────────────
#
# The `Expr` tree holds no comment, and it gives no column and no end of a
# statement. So the parser finds the place of each comment in the tree of
# `Base.JuliaSyntax`, which holds the byte range of every node, and writes a copy
# of the text with a marker call on the line after the comment, or before the
# statement that the comment moves to: `var"#comment#"("text", :kind)`.
# The parser of Julia puts each marker into the correct block, and
# `convert_expr` turns it into a comment. Julia gives names with `#` only to what
# the compiler makes, so no code of a person calls the marker.
#
# A comment in a statement list is a statement there, or the end-of-line comment
# of the statement before it on its line. A comment in any other node, such as
# the arguments of a call, moves before the statement that holds that node.

const _JULIA_COMMENT_MARKER = Symbol("#comment#")

# The byte ranges of the comments of `source`, in order.
function _collect_julia_comments(source::String)
    ranges = UnitRange{Int}[]
    for token in Base.JuliaSyntax.tokenize(source)
        Base.JuliaSyntax.kind(token) == Base.JuliaSyntax.K"Comment" || continue
        push!(ranges, Int(first(token.range)):Int(last(token.range)))
    end
    ranges
end

# `source` with a marker call for each comment at the byte ranges `comments`.
function _format_julia_source_with_comment_markers(source::String, comments::Vector{UnitRange{Int}})
    tree = Base.JuliaSyntax.parseall(Base.JuliaSyntax.SyntaxNode, source)
    edits = Tuple{Int,Int,Int,String}[_compute_julia_comment_edit(source, tree, range, order)
                                      for (order, range) in enumerate(comments)]
    # From the end of the text to its start, so that an edit does not move the
    # bytes of the edits before it. Of two markers put before the same statement,
    # the later comment goes in first, so the earlier one stands before it.
    sort!(edits; by = edit -> (edit[1], edit[3]), rev = true)
    bytes = Vector{UInt8}(codeunits(source))
    for (start, stop, _, replacement) in edits
        splice!(bytes, start:stop, codeunits(replacement))
    end
    String(bytes)
end

# The edit, as `(first byte, last byte, order, replacement)`, that puts the
# marker of the comment at `range` into the text. It inserts, so its last byte is
# one before its first. The comment stays in the text: a marker on the line after
# it follows the same tokens as the code after it did, so a string before the
# comment documents the marker exactly when it documented that code, which is
# never, or the comment would stand inside the docstring.
function _compute_julia_comment_edit(source::String, tree, range::UnitRange{Int}, order::Int)
    chain = _find_julia_node_chain(tree, range)
    list = findlast(index -> _is_julia_statement_list(chain, index), eachindex(chain))
    text, multiline = _get_julia_comment_text(source, range)
    after = last(range) + 1
    if list == lastindex(chain)
        children = Base.JuliaSyntax.children(chain[list])
        before = findlast(child -> last(Base.JuliaSyntax.byte_range(child)) < first(range), children)
        if before !== nothing && !multiline &&
           !_has_julia_line_break(source, last(Base.JuliaSyntax.byte_range(children[before])) + 1, first(range) - 1)
            return (after, after - 1, order, "\n" * _format_julia_comment_marker(text, :end_of_line))
        end
        marker = _format_julia_comment_marker(text, multiline ? :multiline : :own_line)
        return (after, after - 1, order,
                "\n" * marker * (_has_julia_code_after(source, last(range)) ? "\n" : ""))
    end
    marker = _format_julia_comment_marker(text, multiline ? :multiline : :own_line)
    start = first(Base.JuliaSyntax.byte_range(chain[list + 1]))
    (start, start - 1, order, (_has_julia_code_before(source, start) ? "\n" : "") * marker * "\n")
end

# The nodes from the root of `tree` to the innermost node that holds the bytes
# `range`.
function _find_julia_node_chain(tree, range::UnitRange{Int})
    chain = Any[tree]
    while !Base.JuliaSyntax.is_leaf(chain[end])
        children = Base.JuliaSyntax.children(chain[end])
        index = findfirst(children) do child
            child_range = Base.JuliaSyntax.byte_range(child)
            !Base.JuliaSyntax.is_leaf(child) &&
                first(child_range) <= first(range) && last(range) <= last(child_range)
        end
        index === nothing && break
        push!(chain, children[index])
    end
    chain
end

# Whether the node at `index` of `chain` holds statements: the root, a line of
# statements, or a block. The bindings of a `let` are a block too, but not of
# statements.
function _is_julia_statement_list(chain, index::Int)
    kind = Base.JuliaSyntax.kind(chain[index])
    kind == Base.JuliaSyntax.K"toplevel" && return true
    kind == Base.JuliaSyntax.K"block" || return false
    !(index > 1 && Base.JuliaSyntax.kind(chain[index - 1]) == Base.JuliaSyntax.K"let" &&
      first(Base.JuliaSyntax.children(chain[index - 1])) === chain[index])
end

# The text of the comment at `range`, and whether it is a `#= … =#` comment. The
# text of such a comment loses, on each line after its first, the indentation of
# the line where it starts, so the printer can indent it again.
function _get_julia_comment_text(source::String, range::UnitRange{Int})
    bytes = view(codeunits(source), range)
    length(bytes) >= 4 && bytes[2] == UInt8('=') || return String(bytes[2:end]), false
    indentation = _has_julia_code_before(source, first(range)) ? 0 :
                  first(range) - _find_julia_line_start(source, first(range))
    lines = split(String(bytes[3:end-2]), '\n')
    for index in 2:length(lines)
        line = lines[index]
        count = 0
        while count < min(indentation, ncodeunits(line)) && codeunit(line, count + 1) in (UInt8(' '), UInt8('\t'))
            count += 1
        end
        lines[index] = SubString(line, count + 1)
    end
    join(lines, '\n'), true
end

_format_julia_comment_marker(text::AbstractString, kind::Symbol) =
    string("var\"#comment#\"(", repr(String(text)), ", :", kind, ")")

# The first byte of the line that holds the byte `position`.
function _find_julia_line_start(source::String, position::Int)
    start = position
    while start > 1 && codeunit(source, start - 1) != UInt8('\n')
        start -= 1
    end
    start
end

_is_julia_blank(byte::UInt8) = byte in (UInt8(' '), UInt8('\t'), UInt8('\r'))

# Whether code stands before the byte `position` on its line.
_has_julia_code_before(source::String, position::Int) =
    any(index -> !_is_julia_blank(codeunit(source, index)),
        _find_julia_line_start(source, position):position - 1)

# Whether code stands after the byte `position` on its line.
function _has_julia_code_after(source::String, position::Int)
    for index in position + 1:ncodeunits(source)
        byte = codeunit(source, index)
        byte == UInt8('\n') && return false
        _is_julia_blank(byte) || return true
    end
    false
end

_has_julia_line_break(source::String, start::Int, stop::Int) =
    any(index -> codeunit(source, index) == UInt8('\n'), start:stop)

_is_julia_comment_marker(x) =
    Meta.isexpr(x, :call) && !isempty(x.args) && x.args[1] === _JULIA_COMMENT_MARKER
_is_julia_end_of_line_marker(x) =
    _is_julia_comment_marker(x) && x.args[3] == QuoteNode(:end_of_line)

_convert_julia_comment_marker(x::Expr) =
    x.args[3] == QuoteNode(:multiline) ? JuliaMultilineComment(x.args[2]::String) :
                                         JuliaComment(x.args[2]::String)

# ── Core recursive conversion ─────────────────────────────────────────────────

# Convert a list of raw `Expr.args`, dropping line-number bookkeeping. An
# end-of-line marker wraps the statement before it.
function _convert_statements(args)
    statements = JuliaDocument[]
    for a in args
        a isa LineNumberNode && continue
        if _is_julia_end_of_line_marker(a) && !isempty(statements)
            statements[end] = JuliaEndOfLineComment(statements[end], a.args[2]::String)
        else
            push!(statements, convert_expr(a))
        end
    end
    statements
end

"""
    convert_expr(x) -> JuliaDocument

The single recursive pass: turn one node of Julia's native AST (an `Expr`, a
literal, a `Symbol`, or a `QuoteNode`) directly into a `JuliaDocument`.
"""
function convert_expr(x)
    # ── Leaves ────────────────────────────────────────────────────────────────
    x === nothing && return JuliaNothing()
    x isa Bool && return JuliaBool(x)            # before Integer: Bool <: Integer
    x isa Integer && return JuliaInteger(Int(x))
    x isa Real && return JuliaFloat(Float64(x))
    x isa AbstractString && return JuliaString(String(x))
    x isa Char && return JuliaChar(x)
    # `nothing` in source parses to the *symbol* `:nothing`, not the value.
    x === :nothing && return JuliaNothing()
    x isa Symbol && return JuliaIdentifier(String(x))
    x isa QuoteNode && return _convert_quote(x.value)

    x isa Expr || error("unsupported Julia node: $(typeof(x))")
    return _convert_head(Val(x.head), x)
end

# `:foo` reaches us as `QuoteNode(:foo)`; `:(a + b)` as `QuoteNode(Expr(...))`.
# Only plain symbol quotes map to `JuliaSymbol`.
function _convert_quote(v)
    v isa Symbol && return JuliaSymbol(String(v))
    error("unsupported quoted Julia construct: $(typeof(v))")
end

# Dispatch on the `Expr` head. Default arm raises a clear error.
_convert_head(::Val{H}, x::Expr) where {H} =
    error("unsupported Julia construct: $(repr(x.head))")

# ── Calls: range / binary / unary / general ──────────────────────────────────

function _convert_head(::Val{:call}, x::Expr)
    _is_julia_comment_marker(x) && return _convert_julia_comment_marker(x)
    callee = x.args[1]
    # The keyword arguments after `;` arrive as a leading `Expr(:parameters, kw…)`,
    # and they are kept apart, so the call prints the `;` its code wrote. A range,
    # an operator and a unary operator take no keywords.
    positional = Any[]
    keywords   = Any[]
    for a in x.args[2:end]
        if a isa Expr && a.head === :parameters
            append!(keywords, a.args)
        else
            push!(positional, a)
        end
    end
    args = isempty(keywords) ? positional : Any[]
    if callee === :(:)
        if length(args) == 2
            return JuliaRange(convert_expr(args[1]), convert_expr(args[2]))
        elseif length(args) == 3
            return JuliaRange(convert_expr(args[1]), convert_expr(args[2]), convert_expr(args[3]))
        end
    end
    if callee isa Symbol
        if length(args) >= 2 && callee in BINARY_OPERATORS
            # `a + b + c` is one call of `+` with three operands. It folds to the
            # left, so it prints as it is written.
            result = JuliaBinaryOperation(callee, convert_expr(args[1]), convert_expr(args[2]))
            for operand in args[3:end]
                result = JuliaBinaryOperation(callee, result, convert_expr(operand))
            end
            return result
        elseif length(args) == 1 && callee in UNARY_OPERATORS
            return JuliaUnaryOperation(callee, convert_expr(args[1]))
        end
    end
    return JuliaCall(convert_expr(callee), JuliaDocument[convert_expr(a) for a in positional],
                     JuliaDocument[convert_expr(k) for k in keywords])
end

# ── Macrocall ────────────────────────────────────────────────────────────────
# `Expr(:macrocall, name, lineinfo, args...)` — the name may be a bare
# `Symbol` (`@show`), a `GlobalRef` (`Core.@doc`), or a dotted path
# `Expr(:., mod, QuoteNode(:@name))`. `x.args[2]` is a LineNumberNode
# the macro-expander uses; skip it and any interleaved LineNumberNodes
# in the remainder.
function _convert_head(::Val{:macrocall}, x::Expr)
    name_expr = x.args[1]
    name = _macro_name_string(name_expr)
    rest = length(x.args) >= 2 ? x.args[3:end] : Any[]
    # Docstrings are the surface form of Julia; the parser desugars
    # `"""text""" def` into `Core.@doc "text" def`. Lift it back to a
    # `JuliaDocstring` so the render is a docstring, not a macrocall.
    if _is_doc_macro(name)
        real_args = Any[a for a in rest if !(a isa LineNumberNode)]
        if length(real_args) == 2 && real_args[1] isa AbstractString
            return JuliaDocstring(String(real_args[1]), convert_expr(real_args[2]))
        end
    end
    real_args = Any[a for a in rest if !(a isa LineNumberNode)]
    if length(real_args) == 1 && real_args[1] isa AbstractString
        literal = _make_macro_literal(name, String(real_args[1]))
        literal === nothing || return literal
    end
    return JuliaMacroCall(name, JuliaDocument[convert_expr(a) for a in real_args])
end

# A string macro called as `x"…"` or `` x`…` `` has the name `@x_str` or `@x_cmd`, and
# the plain `` `…` `` has `Core.@cmd`. Any other name is a call of a macro.
function _make_macro_literal(name::String, text::String)
    separator = findlast(".@", name)
    module_path = separator === nothing ? "" : name[1:first(separator) - 1]
    stem = separator === nothing ? name : name[last(separator):end]
    startswith(stem, "@") || return nothing
    stem = stem[2:end]
    if endswith(stem, "_str")
        delimiter, stem = "\"", stem[1:end - 4]
    elseif endswith(stem, "_cmd")
        delimiter, stem = "`", stem[1:end - 4]
    elseif stem == "cmd" && module_path in ("", "Core")
        return JuliaMacroLiteral("", text, "`")
    else
        return nothing
    end
    isempty(stem) && return nothing
    prefix = isempty(module_path) ? stem : string(module_path, ".", stem)
    return JuliaMacroLiteral(prefix, text, delimiter)
end

# `@doc` written directly, or the fully-qualified `Core.@doc` the
# parser emits when it desugars a `"""..."""` docstring. Match both.
_is_doc_macro(name::AbstractString) =
    name == "@doc" || name == "Core.@doc" || endswith(name, ".@doc")

_macro_name_string(s::Symbol) = String(s)
_macro_name_string(g::GlobalRef) = string(g.mod, ".", g.name)
function _macro_name_string(x::Expr)
    # A dotted macro name like `Core.@doc` parses as
    # Expr(:., :Core, QuoteNode(:var"@doc")). Best-effort:
    # concat the segments so the printer round-trips.
    x.head === :. || error("unsupported macro name: $(repr(x))")
    left  = _macro_name_string(x.args[1])
    right = x.args[2] isa QuoteNode ? _macro_name_string(x.args[2].value) : string(x.args[2])
    string(left, ".", right)
end
_macro_name_string(x) = string(x)

# ── const ─────────────────────────────────────────────────────────────────────
# `const NAME = VALUE` parses to `Expr(:const, Expr(:(=), NAME, VALUE))`.
_convert_head(::Val{:const}, x::Expr) = JuliaConst(convert_expr(x.args[1]))

# ── Type declarations ────────────────────────────────────────────────────────

# `abstract type Name end` parses to `Expr(:abstract, Name)`.
# `abstract type Name <: Super end` parses to
# `Expr(:abstract, Expr(:<:, Name, Super))`.
_convert_head(::Val{:abstract}, x::Expr) = JuliaAbstractType(convert_expr(x.args[1]))

# `struct Name … end`         → `Expr(:struct, false, header, body)`.
# `mutable struct Name … end` → `Expr(:struct, true,  header, body)`.
function _convert_head(::Val{:struct}, x::Expr)
    mutable = x.args[1]::Bool
    header  = convert_expr(x.args[2])
    body    = x.args[3]
    body    = Meta.isexpr(body, :block) ?
              JuliaBlock(_convert_field_docstrings(_convert_statements(body.args))) :
              convert_expr(body)
    JuliaStruct(mutable, header, body)
end

# In the body of a struct, a string directly before another statement documents
# that statement, as Julia documents a field. A string before a comment or
# before another string stays a string.
function _convert_field_docstrings(statements::Vector{JuliaDocument})
    result = JuliaDocument[]
    index = 1
    while index <= length(statements)
        statement = statements[index]
        if statement isa JuliaString && index < length(statements) &&
           !(statements[index + 1] isa Union{JuliaString, JuliaComment, JuliaMultilineComment})
            push!(result, JuliaDocstring(statement.value, statements[index + 1]))
            index += 2
        else
            push!(result, statement)
            index += 1
        end
    end
    result
end

# `module Name … end` → `Expr(:module, true, name, body)`;
# `baremodule` sets the flag false (the flag is "include the standard preamble",
# so a bare module is `false`).
function _convert_head(::Val{:module}, x::Expr)
    standard = x.args[1]::Bool
    name = x.args[2]
    name isa Symbol || error("unsupported module name: $(repr(name))")
    JuliaModuleDefinition(String(name), _convert_body(x.args[3]), !standard)
end

# `A <: B` — outside a type header this could be a runtime test, but
# most sightings are in headers. Kept as a dedicated document type.
#
# The ONE-argument form is the anonymous bound `Vector{<:Real}`, which is the
# same operator with nothing on its left; `JuliaEmpty` on the left is what says
# so, and the printer drops the space it would otherwise leave.
_convert_head(::Val{:<:}, x::Expr) =
    length(x.args) == 1 ? JuliaSubtype(JuliaEmpty(), convert_expr(x.args[1])) :
                          JuliaSubtype(convert_expr(x.args[1]), convert_expr(x.args[2]))

# Short-circuit operators — Julia's parser emits `&&`/`||` as their
# own heads rather than as `Expr(:call, :&&, …)`, so a generic binary
# routing does not catch them. Both render as ordinary binary ops.
_convert_head(::Val{:&&}, x::Expr) =
    JuliaBinaryOperation(:&&, convert_expr(x.args[1]), convert_expr(x.args[2]))
_convert_head(::Val{:||}, x::Expr) =
    JuliaBinaryOperation(:||, convert_expr(x.args[1]), convert_expr(x.args[2]))

# `Foo{T, S}` — parametric type. The head is `:curly`, args are the
# callee (a `JuliaIdentifier`) followed by the parameter expressions.
function _convert_head(::Val{:curly}, x::Expr)
    callee = convert_expr(x.args[1])
    params = JuliaDocument[convert_expr(a) for a in x.args[2:end]]
    JuliaCurly(callee, params)
end

# ── Assignment (plain and compound) ──────────────────────────────────────────

function _convert_head(::Val{:(=)}, x::Expr)
    target = x.args[1]
    value = x.args[2]
    # Julia wraps the body of a short function definition in a block, as in
    # `f(x) = x` becoming `f(x) = begin x end`. A body of one statement is
    # unwrapped, so the definition prints on one line, as it was written. The
    # signature is a call, a call with `where`, or a call with a return type; a
    # plain assignment keeps its block.
    if target isa Expr && target.head in (:call, :where, :(::)) &&
       value isa Expr && value.head === :block
        statements = [s for s in value.args if !(s isa LineNumberNode)]
        length(statements) == 1 && (value = statements[1])
    end
    JuliaAssignment(:(=), convert_expr(target), convert_expr(value))
end

# A compound assignment, such as `x += 1`, keeps its operator, the head of the expression.
_convert_head(::Union{Val{:(+=)}, Val{:(-=)}, Val{:(*=)}, Val{:(/=)}, Val{:(%=)}, Val{:(^=)},
                      Val{:(÷=)}, Val{:(|=)}, Val{:(&=)}, Val{:(⊻=)}, Val{:(<<=)}, Val{:(>>=)}},
              x::Expr) =
    JuliaAssignment(x.head, convert_expr(x.args[1]), convert_expr(x.args[2]))

# A keyword argument `k = v` (inside a call) is structurally a plain assignment.
_convert_head(::Val{:kw}, x::Expr) =
    JuliaAssignment(:(=), convert_expr(x.args[1]), convert_expr(x.args[2]))

# ── using / import / export ──────────────────────────────────────────────────
# `using A.B`        → Expr(:using, Expr(:., :A, :B))
# `using A, B`       → Expr(:using, Expr(:., :A), Expr(:., :B))
# `import A: x, y`   → Expr(:import, Expr(:(:), Expr(:., :A), Expr(:., :x), …))
# `export a, b`      → Expr(:export, :a, :b)
# All three are a keyword followed by a flat spec, which is why one node type
# carries them.
# The spec is a module *path*, so render it straight to a string rather than a
# nested expression tree.
# A relative path starts with one `:.` for each of its dots: `..A.B` is
# `Expr(:., :., :., :A, :B)`.
function _module_path_string(e)
    if e isa Expr && e.head === :.
        dots = something(findfirst(a -> a !== :., e.args), length(e.args) + 1) - 1
        return string(repeat(".", dots), join(string.(e.args[dots+1:end]), "."))
    elseif e isa Expr && e.head === :(:)
        head  = _module_path_string(e.args[1])
        names = join((_module_path_string(a) for a in e.args[2:end]), ", ")
        return string(head, ": ", names)
    else
        return string(e)
    end
end

_convert_head(::Val{:using}, x::Expr) =
    JuliaUsing(:using, join((_module_path_string(a) for a in x.args), ", "))
_convert_head(::Val{:import}, x::Expr) =
    JuliaUsing(:import, join((_module_path_string(a) for a in x.args), ", "))
_convert_head(::Val{:export}, x::Expr) =
    JuliaUsing(:export, join((_module_path_string(a) for a in x.args), ", "))
_convert_head(::Val{:public}, x::Expr) =
    JuliaUsing(:public, join((_module_path_string(a) for a in x.args), ", "))

# Anonymous function `args -> body`. `args` is a single symbol (`x -> …`), a
# tuple (`(x, y) -> …`, `() -> …`) or a block (`(x; y = 1) -> …`), and the body
# is usually a `:block` wrapping one expression.
function _convert_head(::Val{:->}, x::Expr)
    a = x.args[1]
    params, keyword_params = _convert_lambda_parameters(a)
    JuliaLambda(params, _convert_lambda_body(x.args[2]), a isa Expr && a.head in (:tuple, :block),
                keyword_params)
end

# The positional and the keyword parameters of a lambda, from its argument
# expression. A tuple, `(x, z; y = 1, w)`, holds the keyword parameters in a
# leading `Expr(:parameters, kw…)`, as a call does. A block, `(x; y = 1)`, is
# the form with one parameter before the `;`: Julia reads its first element as
# positional and its second as a keyword.
function _convert_lambda_parameters(a)
    params = JuliaDocument[]
    keyword_params = JuliaDocument[]
    if a isa Expr && a.head === :tuple
        for p in a.args
            if p isa Expr && p.head === :parameters
                append!(keyword_params, JuliaDocument[convert_expr(k) for k in p.args])
            else
                push!(params, convert_expr(p))
            end
        end
    elseif a isa Expr && a.head === :block
        elements = Any[p for p in a.args if !(p isa LineNumberNode)]
        isempty(elements) || push!(params, convert_expr(elements[1]))
        length(elements) >= 2 && push!(keyword_params, convert_expr(elements[2]))
    else
        push!(params, convert_expr(a))
    end
    return params, keyword_params
end

# ── Compound expressions ─────────────────────────────────────────────────────

_convert_head(::Val{:block}, x::Expr) = JuliaBegin(JuliaBlock(_convert_statements(x.args)))

# The body of a construct, such as a loop or a function: its statements, as a
# `JuliaBlock` that the construct prints between its header and its `end`.
_convert_body(x) = Meta.isexpr(x, :block) ? JuliaBlock(_convert_statements(x.args)) : convert_expr(x)

# The body of a lambda: its one statement, or a `begin … end` of several, because a
# lambda writes no `end` of its own.
function _convert_lambda_body(x)
    Meta.isexpr(x, :block) || return convert_expr(x)
    statements = _convert_statements(x.args)
    length(statements) == 1 ? statements[1] : JuliaBegin(JuliaBlock(statements))
end

# `a; b` written on ONE line parses to a `:toplevel` *nested* inside the outer
# one. It runs as a `:block` does, and it is a `JuliaToplevel` on one line, which
# keeps the statements on their line with the `;` between them.
# A line that ends with `;` has a `:toplevel` of its own. One statement has one
# only when a `;` follows it, so its line ends with `;`.
function _convert_head(::Val{:toplevel}, x::Expr)
    statements = _convert_statements(x.args)
    JuliaToplevel(statements, length(statements) == 1, true)
end

function _convert_head(::Val{:tuple}, x::Expr)
    # `(; a = 1)` puts its entries in a `:parameters` child; `(a = 1,)` writes
    # them as assignments. Either way it is a named tuple, not a positional one.
    if length(x.args) == 1 && x.args[1] isa Expr && x.args[1].head === :parameters
        return convert_expr(x.args[1])
    end
    if !isempty(x.args) && all(a -> a isa Expr && (a.head === :(=) || a.head === :kw), x.args)
        return JuliaNamedTuple(JuliaDocument[convert_expr(e) for e in x.args])
    end
    JuliaTuple(JuliaDocument[convert_expr(e) for e in x.args])
end

_convert_head(::Val{:vect}, x::Expr) =
    JuliaArray(JuliaDocument[convert_expr(e) for e in x.args])

_convert_head(::Val{:ref}, x::Expr) =
    JuliaIndex(convert_expr(x.args[1]),
               JuliaDocument[convert_expr(i) for i in x.args[2:end]])

function _convert_head(::Val{:(::)}, x::Expr)
    # `x::T` parses as `Expr(:(::), x, T)` — the two-argument form.
    # `::T` on its own (a dispatch pin like `foo(::Type{Bar}) = …`)
    # parses as `Expr(:(::), T)` — no value, only the type.
    if length(x.args) == 1
        JuliaAnonymousTypeAnnotation(convert_expr(x.args[1]))
    else
        JuliaTypeAnnotation(convert_expr(x.args[1]), convert_expr(x.args[2]))
    end
end

# One head, two meanings: `a.b` names a field, `f.(x)` broadcasts a call. The
# second argument tells them apart — a name, or the argument tuple.
function _convert_head(::Val{:.}, x::Expr)
    field = x.args[2]
    if field isa Expr && field.head === :tuple
        return JuliaBroadcast(convert_expr(x.args[1]),
                              JuliaDocument[convert_expr(a) for a in field.args])
    end
    field isa QuoteNode || error("unsupported field access: $(repr(field))")
    return JuliaFieldAccess(convert_expr(x.args[1]), JuliaIdentifier(String(field.value)))
end

# ── The rest of ordinary Julia ───────────────────────────────────────────────

_convert_head(::Val{:...}, x::Expr) = JuliaSplat(convert_expr(x.args[1]))

# `a < b < c` → Expr(:comparison, a, :<, b, :<, c). Folded left into ordinary
# binary operations: it prints back exactly as written, which is what a syntax
# model owes. (Julia's own meaning — `a < b && b < c` — differs from the folded
# form's, so this is a rendering, not a semantics.)
function _convert_head(::Val{:comparison}, x::Expr)
    result = convert_expr(x.args[1])
    for index in 2:2:(length(x.args) - 1)
        result = JuliaBinaryOperation(x.args[index], result, convert_expr(x.args[index + 1]))
    end
    result
end

# `"a $(x) b"` -> Expr(:string, "a ", :x, " b"). A literal chunk stays a string;
# everything else is an expression to be written back inside `$(…)`.
_convert_head(::Val{:string}, x::Expr) =
    JuliaStringInterpolation(JuliaDocument[_convert_string_part(part) for part in x.args])

# Inside the quotes a literal run is text, not a string literal — it has no
# quotes of its own — and everything else is written back as an interpolation.
_convert_string_part(part::AbstractString) = JuliaStringChunk(String(part))
_convert_string_part(part) = JuliaInterpolation(convert_expr(part))

# `f(x) where {T}` → Expr(:where, body, T…). Nested `where`s flatten, because
# `where {T} where {S}` and `where {T, S}` mean the same thing and one of them
# reads.
function _convert_head(::Val{:where}, x::Expr)
    body = x.args[1]
    parameters = Any[x.args[2:end]...]
    while body isa Expr && body.head === :where
        prepend!(parameters, body.args[2:end])
        body = body.args[1]
    end
    JuliaWhere(convert_expr(body),
               JuliaDocument[convert_expr(p) for p in parameters])
end

# `[f(i) for i in r]` → Expr(:comprehension, Expr(:generator, f(i), i = r)).
_convert_head(::Val{:comprehension}, x::Expr) = _comprehension(x.args[1], JuliaEmpty(), true)
_convert_head(::Val{:typed_comprehension}, x::Expr) =
    _comprehension(x.args[2], convert_expr(x.args[1]), true)
_convert_head(::Val{:generator}, x::Expr) = _comprehension(x, JuliaEmpty(), false)

# The generator inside: its first argument is the expression, the rest are the
# `var = iterable` clauses a `for` loop writes the same way.
function _comprehension(generator, element_type, brackets::Bool)
    (generator isa Expr && generator.head === :generator) ||
        error("unsupported comprehension body: $(repr(generator))")
    spec = generator.args[2]
    # `[e for i in r if p]` puts the clauses under a `:filter` whose first
    # argument is the condition.
    condition = JuliaEmpty()
    if spec isa Expr && spec.head === :filter
        condition = convert_expr(spec.args[1])
        spec = length(spec.args) == 2 ? spec.args[2] : Expr(:block, spec.args[2:end]...)
    end
    JuliaComprehension(convert_expr(generator.args[1]),
                       _convert_for_iterators(spec),
                       element_type, brackets, condition)
end

# `map(xs) do x … end` → Expr(:do, call, Expr(:->, tuple, body)). The lambda is
# taken apart here because `do` writes its parameters without an arrow.
function _convert_head(::Val{:do}, x::Expr)
    lambda = x.args[2]
    (lambda isa Expr && lambda.head === :->) ||
        error("unsupported do block: $(repr(lambda))")
    spec = lambda.args[1]
    parameters = spec isa Expr && spec.head === :tuple ? spec.args : Any[spec]
    JuliaDo(convert_expr(x.args[1]),
            JuliaDocument[convert_expr(a) for a in parameters],
            _convert_body(lambda.args[2]))
end

# `let x = 1, y = 2; … end` → Expr(:let, bindings, body). One binding is the
# assignment itself; several are a block of them; none is an empty block.
function _convert_head(::Val{:let}, x::Expr)
    spec = x.args[1]
    bindings = if spec isa Expr && spec.head === :block
        JuliaDocument[convert_expr(b) for b in spec.args if !(b isa LineNumberNode)]
    elseif spec === nothing || (spec isa Expr && isempty(spec.args) && spec.head === :block)
        JuliaDocument[]
    else
        JuliaDocument[convert_expr(spec)]
    end
    JuliaLet(bindings, _convert_body(x.args[2]))
end

# `(; a = 1)` → Expr(:tuple, Expr(:parameters, Expr(:kw, …)…)); `(a = 1,)` →
# Expr(:tuple, Expr(:(=), …)). Both are named tuples; the first is the form
# with the semicolon.
_convert_head(::Val{:parameters}, x::Expr) =
    JuliaNamedTuple(JuliaDocument[convert_expr(e) for e in x.args])

# ── Control flow ─────────────────────────────────────────────────────────────

function _convert_head(::Val{:if}, x::Expr)
    cond = convert_expr(x.args[1])
    # Julia's parser distinguishes `if x; y; end` (statement form,
    # then/else are `:block` wrappers) from `x ? y : z` (ternary,
    # then/else are the raw expressions). Route the ternary form to
    # `JuliaTernary` so the printer keeps it on one line, and leave
    # the statement form on `JuliaIf` for the block layout.
    then_arg = x.args[2]
    is_stmt_form = then_arg isa Expr && then_arg.head === :block
    if !is_stmt_form && length(x.args) >= 3 &&
       !(x.args[3] isa Expr && x.args[3].head === :block)
        return JuliaTernary(cond, convert_expr(then_arg), convert_expr(x.args[3]))
    end
    then_branch = _convert_body(then_arg)
    # An `if …end` with no else parses with 2 args. Use a
    # `JuliaEmpty` placeholder — it renders to nothing at all, so
    # the `nothing` literal (from `JuliaNothing`) does not appear
    # before the closing `end`.
    else_branch = length(x.args) >= 3 ? _convert_body(x.args[3]) : JuliaEmpty()
    return JuliaIf(cond, then_branch, else_branch)
end

# `elseif` shares the `if` SHAPE but Julia's parser wraps the
# elseif's CONDITION in an `Expr(:block, LineNumberNode, cond)`
# (mirroring the block-wrapping it does for the branch bodies).
# Strip that wrapper so the condition renders as a normal expression
# instead of a JuliaBlock.
function _convert_head(::Val{:elseif}, x::Expr)
    unwrapped = Expr(:if, _unwrap_elseif_cond(x.args[1]), x.args[2:end]...)
    _convert_head(Val(:if), unwrapped)
end

# `Expr(:block, [LineNumberNode,] cond)` → `cond`. Anything else
# (including a bare `Symbol` from a hand-crafted Expr) passes
# through unchanged.
function _unwrap_elseif_cond(cond)
    cond isa Expr && cond.head === :block || return cond
    real = [a for a in cond.args if !(a isa LineNumberNode)]
    length(real) == 1 || return cond   # unexpected shape; hand back verbatim
    real[1]
end

function _convert_head(::Val{:while}, x::Expr)
    return JuliaWhile(convert_expr(x.args[1]), _convert_body(x.args[2]))
end

function _convert_head(::Val{:for}, x::Expr)
    spec = x.args[1]
    iterators = _convert_for_iterators(spec)
    return JuliaFor(iterators, _convert_body(x.args[2]))
end

# `for v in it` → spec is `Expr(:(=), v, it)`.
# `for a in x, b in y` → spec is `Expr(:block, Expr(:(=), …), Expr(:(=), …))`.
function _convert_for_iterators(spec)
    if spec isa Expr && spec.head === :block
        return JuliaForIterator[_convert_for_clause(c) for c in spec.args if !(c isa LineNumberNode)]
    end
    return JuliaForIterator[_convert_for_clause(spec)]
end

function _convert_for_clause(clause)
    (clause isa Expr && clause.head === :(=)) ||
        error("unsupported for-loop iterator: $(repr(clause))")
    return JuliaForIterator(convert_expr(clause.args[1]), convert_expr(clause.args[2]))
end

function _convert_head(::Val{:return}, x::Expr)
    # A bare `return` parses to `Expr(:return, nothing)`.
    isempty(x.args) && return JuliaReturn()
    x.args[1] === nothing && return JuliaReturn()
    return JuliaReturn(convert_expr(x.args[1]))
end

_convert_head(::Val{:break}, ::Expr) = JuliaBreak()
_convert_head(::Val{:continue}, ::Expr) = JuliaContinue()

function _convert_head(::Val{:try}, x::Expr)
    # Expr(:try, body, catch_var, catch_body[, finally_body])
    body = _convert_body(x.args[1])
    catch_var = x.args[2] === false ? nothing : convert_expr(x.args[2])
    catch_branch = _try_branch(x.args[3])
    finally_branch = length(x.args) >= 4 ? _try_branch(x.args[4]) : nothing
    return JuliaTry(body, catch_var, catch_branch, finally_branch)
end

# An absent catch/finally body is `false` in the AST.
_try_branch(b) = b === false ? nothing : _convert_body(b)

# ── Definitions ──────────────────────────────────────────────────────────────

function _convert_head(::Val{:function}, x::Expr)
    # `function f end` — a name with no method, and no parameter list at all.
    length(x.args) == 1 && return JuliaFunctionDeclaration(convert_expr(x.args[1]))
    sig = x.args[1]
    result_type = JuliaEmpty()
    type_parameters = JuliaDocument[]
    # `function f(x) where {T}` — the signature is the call wrapped in a where,
    # possibly more than once.
    while sig isa Expr && sig.head === :where
        append!(type_parameters, JuliaDocument[convert_expr(v) for v in sig.args[2:end]])
        sig = sig.args[1]
    end
    # `function f(x)::T` — the signature is the call wrapped in an annotation.
    if sig isa Expr && sig.head === :(::) && length(sig.args) == 2
        result_type = convert_expr(sig.args[2])
        sig = sig.args[1]
    end
    # `function (x) … end` — anonymous, so it is a lambda written the long way.
    if sig isa Expr && sig.head === :tuple
        params, keyword_params = _convert_lambda_parameters(sig)
        return JuliaLambda(params, _convert_lambda_body(x.args[2]), true, keyword_params)
    end
    (sig isa Expr && sig.head === :call) ||
        error("unsupported function signature: $(repr(sig))")
    name = convert_expr(sig.args[1])
    # The keyword parameters after `;` arrive as a leading `Expr(:parameters, kw…)`,
    # as the keyword arguments of a call do, and they are kept apart in the same way.
    params = JuliaDocument[]
    keyword_params = JuliaDocument[]
    for p in sig.args[2:end]
        if p isa Expr && p.head === :parameters
            append!(keyword_params, JuliaDocument[convert_expr(k) for k in p.args])
        else
            push!(params, convert_expr(p))
        end
    end
    body = _convert_body(x.args[2])
    where_clause = isempty(type_parameters) ? JuliaEmpty() :
                                            JuliaWhereParameters(type_parameters)
    return JuliaFunction(name, params, body, result_type, where_clause, keyword_params)
end

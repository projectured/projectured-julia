# Fragment of `JuliaModule` — the Julia source document types: the abstract
# `JuliaDocument`, the insertion that holds source being typed, and the nodes a
# parsed file becomes.

"""
    JuliaDocument

The abstract supertype of the documents of Julia source code. Its main members are `JuliaFunction`, `JuliaCall`, `JuliaStruct`, `JuliaIf`, `JuliaToplevel`.

Use it to recognise the documents of Julia source code when you walk a document: a part is one of them when `part isa JuliaDocument`.

# Example

    parts_1 = search_documents(get_edited_document(find_pane("Main.jl")), part -> part isa JuliaDocument)
    found_1 = search_documents(get_edited_document(find_pane("Main.jl")), part -> part isa JuliaCall)

See also `search_documents`, `find_pane`, `describe_document` and `JuliaCall`.

For the assistant.
"""
abstract type JuliaDocument <: Document end

# Julia code is what a person typed, so its duplicate is a copy of it.
has_document_duplicate(::JuliaDocument) = true

# ── Insertion (editable Julia source being entered) ────────────────────────────

"""
A placeholder holding Julia source text being typed; committed (e.g. on Enter)
by parsing `value` with `parse_julia` into a real `JuliaDocument`.
"""
@document struct JuliaInsertion <: JuliaDocument
    value::String = ""
end

JuliaInsertion(value::AbstractString) = JuliaInsertion(value, nothing)

# `value` is a plain string, so text-replace edits go through the generic `splice_value!`.

# ── Literals ──────────────────────────────────────────────────────────────────

"""
A named identifier in a Julia expression (e.g. `n`, `factorial`).
"""
@document struct JuliaIdentifier <: JuliaDocument
    name::String
end

# A filter or a sort compares an identifier by its name, so a key that reaches the
# callee of a call compares with the name that a person writes.
get_arrangement_value(identifier::JuliaIdentifier) = identifier.name

"""
An integer literal in a Julia expression.
"""
@document struct JuliaInteger <: JuliaDocument
    value::Int
end

"""
A floating-point literal (e.g. `3.14`).
"""
@document struct JuliaFloat <: JuliaDocument
    value::Float64
end

"""
A plain string literal (e.g. `"hello"`). No interpolation.
"""
@document struct JuliaString <: JuliaDocument
    value::String
end

"""
A boolean literal (`true` or `false`).
"""
@document struct JuliaBool <: JuliaDocument
    value::Bool
end

"""
A value that stands in the code as itself, a literal: a document of another
domain that a person pasted into the code, such as a widget. A write that puts a
document of another domain into a place of Julia code makes one, as text becomes
a `JuliaInsertion` (`convert_to_declared_type`). The evaluation uses that very
value, never a copy (`make_julia_expression`), and the notation draws it as its
title in angle marks, `⟨Table⟩`.
"""
@document struct JuliaObject <: JuliaDocument
    value::Document
end

# A document of another domain that a write puts into a place of Julia code
# stands there as itself.
function convert_to_declared_type(owner::JuliaDocument, declared_type::Type, value::Document;
                                  name = nothing)
    value isa declared_type && return value
    if !(value isa JuliaDocument) && JuliaObject <: declared_type
        return JuliaObject(value)
    end
    invoke(convert_to_declared_type, Tuple{Any, Type, Any}, owner, declared_type, value; name)
end

"""
The literal `nothing`.
"""
@document struct JuliaNothing <: JuliaDocument
end

# The insertion kit adopts the existing types: `JuliaNothing` doubles as the
# empty placeholder (it is also the parsed `nothing` literal) and
# `JuliaInsertion` as the source/typed-name buffer — only the traits, the
# `"julia"` alias, and the Insert gesture are generated.
@domain Julia root = JuliaDocument nothing = JuliaNothing insertion = JuliaInsertion

"""
A symbol literal (e.g. `:foo`). `name` stores the text without the leading colon.
"""
@document struct JuliaSymbol <: JuliaDocument
    name::String
end

"""
A character literal (e.g. `'x'`).
"""
@document struct JuliaChar <: JuliaDocument
    value::Char
end

# ── Expressions ───────────────────────────────────────────────────────────────

"""
A binary operation. `operator` is one of `:+`, `:-`, `:*`, `:/`, `:(==)`, etc.
"""
@document struct JuliaBinaryOperation <: JuliaDocument
    operator::Symbol
    left::JuliaDocument
    right::JuliaDocument
end

"""
A prefix unary operation (e.g. `-x`, `!flag`, `~bits`).
"""
@document struct JuliaUnaryOperation <: JuliaDocument
    operator::Symbol
    operand::JuliaDocument
end

"""
A function call expression. `keyword_arguments` are the arguments after `;`,
each a `key = value`, as in `f(a; k = 1)`. A keyword argument written after `,`,
as in `f(a, k = 1)`, stays in `arguments`, where the code wrote it.
"""
@document struct JuliaCall <: JuliaDocument
    callee::JuliaDocument
    arguments::CellVector{JuliaDocument}
    keyword_arguments::CellVector{JuliaDocument} = CellVector{JuliaDocument}()
end

# Most callers give the lists of a call as plain vectors, and each becomes the
# collection that the call holds. `@document` makes such a constructor only for a
# struct with one collection (its Rule C), and a call has two.
JuliaCall(callee, arguments::AbstractVector) =
    JuliaCall(callee, CellVector{JuliaDocument}(arguments), CellVector{JuliaDocument}())
JuliaCall(callee, arguments::AbstractVector, keyword_arguments::AbstractVector) =
    JuliaCall(callee, CellVector{JuliaDocument}(arguments),
              CellVector{JuliaDocument}(keyword_arguments))

"""
A macro call expression, e.g. `@doc "…" expr` or `@show x`. `name` is
the macro name written in source (starts with `@`); `arguments` are
the arguments after the macro name. Line-info nodes the native
`Expr(:macrocall, …)` interleaves are stripped by the parser so
arguments hold only real values.
"""
@document struct JuliaMacroCall <: JuliaDocument
    name::String
    arguments::CellVector{JuliaDocument}
end

"""
A string macro in its literal form: `ref"**.host[*]"`, `u"Mbps"`, `Base.r"^\\d+\$"`, or a
command literal `` `git diff` `` and `` x`text` ``. `prefix` is the macro name without
its `@` and its `_str` or `_cmd`, with its module path when it has one; it is empty for
the plain command literal. `text` is the text between the delimiters, unescaped.
`delimiter` is `"` or the backtick. A literal never takes what follows it, as a
`JuliaMacroCall` without parentheses does.
"""
@document struct JuliaMacroLiteral <: JuliaDocument
    prefix::String
    text::String
    delimiter::String
end

"""
A ternary expression `cond ? a : b`.
"""
@document struct JuliaTernary <: JuliaDocument
    condition::JuliaDocument
    then_branch::JuliaDocument
    else_branch::JuliaDocument
end

"""
An indexing expression `a[i, j, …]`.
"""
@document struct JuliaIndex <: JuliaDocument
    collection::JuliaDocument
    indices::CellVector{JuliaDocument}
end

"""
A field access expression `object.field`. `field` is typically a `JuliaIdentifier`.
"""
@document struct JuliaFieldAccess <: JuliaDocument
    object::JuliaDocument
    field::JuliaDocument
end

"""
A tuple literal `(a, b, c)`.
"""
@document struct JuliaTuple <: JuliaDocument
    elements::CellVector{JuliaDocument} = CellVector{JuliaDocument}()
end

"""
An array literal `[a, b, c]`.
"""
@document struct JuliaArray <: JuliaDocument
    elements::CellVector{JuliaDocument} = CellVector{JuliaDocument}()
end

"""
A range expression `start:stop` or `start:step:stop`. `step` may be `nothing`.
"""
@document struct JuliaRange <: JuliaDocument
    start::JuliaDocument
    step::Union{JuliaDocument,Nothing}
    stop::JuliaDocument
end

# a range with no step
JuliaRange(start, stop) = JuliaRange(start, nothing, stop)

"""
A type annotation expression `value::type`.
"""
@document struct JuliaTypeAnnotation <: JuliaDocument
    value::JuliaDocument
    type::JuliaDocument
end

"""
The anonymous form of a type annotation — `::T` on its own, as
in a dispatch pin `foo(::Type{Bar}) = …`. Distinct from
`JuliaTypeAnnotation` because there is no value expression to
project (a bare "nothing" would render literally); the printer emits
only `::` followed by `type`.
"""
@document struct JuliaAnonymousTypeAnnotation <: JuliaDocument
    type::JuliaDocument
end

"""
An empty placeholder that renders as no text at all. The parser
uses it for the else-branch of an `if …end` with no else clause —
distinct from `JuliaNothing`, which renders the literal
`nothing`.
"""
@document struct JuliaEmpty <: JuliaDocument
end

# ── Statements ────────────────────────────────────────────────────────────────

"""
The statements of a body: of a function, a loop, a `begin … end` and the other
constructs. Each prints on a line of its own, indented under the header of the
construct.
"""
@document struct JuliaBlock <: JuliaDocument
    statements::CellVector{JuliaDocument} = CellVector{JuliaDocument}()
end

"""
The statements of the top level, which the Julia parser gives as an
`Expr(:toplevel, …)`: the statements of a file, each on a line of its own with no
indentation, or with `on_one_line`, statements on one line with `;` between them,
`a; b`. `trailing_semicolon` is a `;` after the last statement, `x = 1;`, which
the Julia REPL reads as "do not show the value".
"""
@document struct JuliaToplevel <: JuliaDocument
    statements::CellVector{JuliaDocument}
    trailing_semicolon::Bool = false
    on_one_line::Bool = false
end

"""
A `using`/`import`/`export` statement. `keyword` is `:using`, `:import`,
`:export` or `:public`; `path` is the rendered spec exactly as written, e.g.
`"Main.SubmoduleExample"`, `"A, B"`, or `"A: x, y"`. Kept as a flat string
(the spec is a path or a name list, not a nested expression), so the projection
renders the keyword highlighted and the rest verbatim.
"""
@document struct JuliaUsing <: JuliaDocument
    keyword::Symbol
    path::String
end

"""
An anonymous function `(p₁, p₂, …; k₁, …) -> body`. `parameters` are the
positional argument documents (empty for `() -> …`); `body` is the returned
expression; `keyword_parameters` are the documents after the `;`, empty when the
code has no `;`.
"""
@document struct JuliaLambda <: JuliaDocument
    parameters::CellVector{JuliaDocument}
    body::JuliaDocument
    # Whether the parameters stand in parentheses, as the code wrote them:
    # `(x) -> x` and `() -> 1` do, `x -> x` does not.
    parenthesized::Bool = true
    keyword_parameters::CellVector{JuliaDocument} = CellVector{JuliaDocument}()
end

# Callers give the lists of a lambda as plain vectors, and each becomes the
# collection that the lambda holds. `@document` makes such a constructor only for
# a struct with one collection (its Rule C), and a lambda has two.
JuliaLambda(parameters::AbstractVector, body, parenthesized::Bool = true,
            keyword_parameters::AbstractVector = JuliaDocument[]) =
    JuliaLambda(CellVector{JuliaDocument}(parameters), body, parenthesized,
                CellVector{JuliaDocument}(keyword_parameters))

"""
An assignment statement. `operator` is one of `:(=)`, `:(+=)`, `:(-=)`, `:(*=)`, `:(/=)`.
"""
@document struct JuliaAssignment <: JuliaDocument
    operator::Symbol
    target::JuliaDocument
    value::JuliaDocument
end

# assignment defaulting the operator to `=`
JuliaAssignment(target, value) = JuliaAssignment(:(=), target, value)

"""
A `const` declaration wrapping an assignment (`const X = value`).
The inner `assignment` is typically a `JuliaAssignment`.
"""
@document struct JuliaConst <: JuliaDocument
    assignment::JuliaDocument
end

"""
A docstring attached to a definition — the natural surface form
Julia writes as a triple-quoted string above a definition. `text` is
the raw docstring content (no surrounding quotes); `subject` is the
definition the docstring documents (a `JuliaFunction`, `JuliaConst`,
`JuliaAssignment`, …). At the `Expr` level Julia desugars a
docstring to `Core.@doc "text" subject`; the parser recognises that
pattern and lifts it back to this form so the source renders as a
docstring, not as a raw macrocall.
"""
@document struct JuliaDocstring <: JuliaDocument
    text::String
    subject::JuliaDocument
end

# ── Comments ─────────────────────────────────────────────────────────────────
#
# A comment binds no name and runs no code. `JuliaComment` and
# `JuliaMultilineComment` are statements: they stand in the statements of a
# block, of a line of statements, or at the root. A comment in an expression
# place prints into the code after it.

"""
A comment on a line of its own: `#` and the rest of the line. `text` is what
follows the `#`, as written, with its first space, so `# note` holds `" note"`.
It is one line.
"""
@document struct JuliaComment <: JuliaDocument
    text::String
end

"""
A comment between `#=` and `=#`. `text` is what stands between the fences, as
written, and it can hold more than one line.
"""
@document struct JuliaMultilineComment <: JuliaDocument
    text::String
end

"""
A `#` comment after the code on the same line, as in `x = 1  # meters`.
`subject` is the statement before the comment, so a move of the statement moves
its comment too, as a `JuliaDocstring` holds its subject. `text` is what follows
the `#`, as written. It is one line.
"""
@document struct JuliaEndOfLineComment <: JuliaDocument
    subject::JuliaDocument
    text::String
end

"""
    get_julia_expression_without_comments(document) -> document

The expression that `document` holds without its comments: the subject of an
end-of-line comment, or the one statement of a block or a top level whose other
statements are comments. Any other document comes back as it is. A domain that puts the code of
a person into an expression place, such as the condition of an `if`, calls it,
because a comment there holds the code that the print puts after it.
"""
function get_julia_expression_without_comments(document)
    document isa JuliaEndOfLineComment &&
        return get_julia_expression_without_comments(document.subject)
    if document isa Union{JuliaBlock, JuliaToplevel}
        statements = [s for s in document.statements if !(s isa Union{JuliaComment, JuliaMultilineComment})]
        length(statements) == 1 && return get_julia_expression_without_comments(statements[1])
    end
    document
end

"""
An abstract type declaration — `abstract type Name <: Super end` or
`abstract type Name end`. `header` is the name expression as written
(a `JuliaIdentifier` for the simple case, a `JuliaSubtype` when a
supertype is given, a `JuliaCurly` when type parameters appear).
"""
@document struct JuliaAbstractType <: JuliaDocument
    header::JuliaDocument
end

"""
A struct declaration — `struct Name … end` or
`mutable struct Name … end`. `mutable` is `true` for the mutable
form; `header` is the name expression as written (same shapes as
`JuliaAbstractType.header`); `body` is a `JuliaBlock` of field /
constructor statements. Line-info nodes the parser interleaves in
the body are stripped, mirroring `_convert_statements` for a plain
block.
"""
@document struct JuliaStruct <: JuliaDocument
    mutable::Bool
    header::JuliaDocument
    body::JuliaDocument
end

"""
A module definition `module Name … end`; `bare` distinguishes `baremodule`.
`body` is a `JuliaBlock` of the module's top-level statements.

A module is the unit a `.jl` file *is*, which is why it is modeled: a document
that projects to a complete, loadable file has to be able to say `module`.
"""
@document struct JuliaModuleDefinition <: JuliaDocument
    name::String
    body::JuliaDocument
    bare::Bool = false
end

"""
A subtype expression `lhs <: rhs`. Distinct from `JuliaBinaryOperation`
because `<:` is not a runtime operator — the parser emits it as
`Expr(:<:, lhs, rhs)` and it appears in type headers, not in
arithmetic. Keeping a dedicated document type lets the printer style
it as a keyword-tinted operator and lets a future kind-checker
reason about it without pattern-matching on operator strings.
"""
@document struct JuliaSubtype <: JuliaDocument
    lhs::JuliaDocument
    rhs::JuliaDocument
end

"""
A parametric type expression `Foo{T, S, …}` — Julia's
`Expr(:curly, callee, params…)`. `callee` is the base type
(typically a `JuliaIdentifier`); `params` are the type arguments,
which may be identifiers, other parametric types, or `<:` bounds.
"""
@document struct JuliaCurly <: JuliaDocument
    callee::JuliaDocument
    params::CellVector{JuliaDocument}
end

"""
One `var in iter` clause of a `for` loop. `JuliaFor` holds a `CellVector` of these.
"""
@document struct JuliaForIterator <: JuliaDocument
    variable::JuliaDocument
    iterable::JuliaDocument
end

"""
A for loop `for v1 in i1, v2 in i2 … end`. Each entry of `iterators` is a
`JuliaForIterator`. `body` is typically a `JuliaBlock`.
"""
@document struct JuliaFor <: JuliaDocument
    iterators::CellVector{JuliaDocument}
    body::JuliaDocument
end

"""
A while loop `while cond … end`.
"""
@document struct JuliaWhile <: JuliaDocument
    condition::JuliaDocument
    body::JuliaDocument
end

"""
A return statement. `value` may be a `Document` or `nothing` for a bare `return`.
"""
@document struct JuliaReturn <: JuliaDocument
    value::Union{JuliaDocument,Nothing} = nothing
end

JuliaReturn(value) = JuliaReturn(value, nothing)

"""
The `break` keyword.
"""
@document struct JuliaBreak <: JuliaDocument
end

"""
The `continue` keyword.
"""
@document struct JuliaContinue <: JuliaDocument
end

"""
A try expression. `catch_var`, `catch_branch`, and `finally_branch` may each be
`nothing` independently.
"""
@document struct JuliaTry <: JuliaDocument
    body::JuliaDocument
    catch_var::Union{JuliaDocument,Nothing}
    catch_branch::Union{JuliaDocument,Nothing}
    finally_branch::Union{JuliaDocument,Nothing}
end

"""
A `begin … end` block expression.
"""
@document struct JuliaBegin <: JuliaDocument
    body::JuliaDocument
end

"""
An if-else expression.
"""
@document struct JuliaIf <: JuliaDocument
    condition::JuliaDocument
    then_branch::JuliaDocument
    else_branch::JuliaDocument
end

"""
A splatted argument — `f(xs...)`, `(a, b...)`. `value` is what is
splatted; the `...` is postfix, which is why this is a node of its own
rather than a `JuliaUnaryOperation`.
"""
@document struct JuliaSplat <: JuliaDocument
    value::JuliaDocument
end

"""
A broadcast call — `f.(a, b)`. Structurally a call whose dot means
"apply elementwise", and written as one, so it keeps `callee` and
`arguments` rather than reusing `JuliaFieldAccess` (which is what the
same `Expr(:.)` head means when its second argument is a name).
"""
@document struct JuliaBroadcast <: JuliaDocument
    callee::JuliaDocument
    arguments::CellVector{JuliaDocument}
end

"""
An interpolated string — `"a \$(x) b"`. `parts` alternates literal text
(`JuliaString`) with the expressions between; a part that is not a
`JuliaString` is rendered inside `\$(…)`.
"""
@document struct JuliaStringInterpolation <: JuliaDocument
    parts::CellVector{JuliaDocument} = CellVector{JuliaDocument}()
end

"""
One literal run inside an interpolated string. Distinct from
`JuliaString` because it is already inside the quotes: it prints its
text and nothing else.
"""
@document struct JuliaStringChunk <: JuliaDocument
    text::String
end

"""
One interpolated expression inside a string — the `\$(…)` part.
"""
@document struct JuliaInterpolation <: JuliaDocument
    value::JuliaDocument
end

"""
A `where` clause — `f(x::T) where {T}`, `Vector{T} where T`.
`parameters` are the type variables it introduces; the braces are
always written, which is the form that stays readable when there is
more than one.
"""
@document struct JuliaWhere <: JuliaDocument
    body::JuliaDocument
    parameters::CellVector{JuliaDocument} = CellVector{JuliaDocument}()
end

"""
A comprehension or a generator — `[f(i) for i in r]`, `Any[…]`,
`(f(i) for i in r)`.

`element_type` is the type before the bracket (`JuliaEmpty` when there
is none) and `brackets` distinguishes a comprehension, which builds a
collection, from a generator, which does not.
"""
@document struct JuliaComprehension <: JuliaDocument
    expression::JuliaDocument
    iterators::CellVector{JuliaDocument}
    element_type::JuliaDocument = JuliaEmpty()
    brackets::Bool = true
    condition::JuliaDocument = JuliaEmpty()
end

"""
A `do` block — `map(xs) do x … end`. `call` is the call the block is
attached to; `parameters` and `body` are the function it passes,
written out rather than kept as a lambda, because `do` writes them
without the arrow a lambda would.
"""
@document struct JuliaDo <: JuliaDocument
    call::JuliaDocument
    parameters::CellVector{JuliaDocument}
    body::JuliaDocument
end

"""
A `let` block — `let x = 1, y = 2 … end`. `bindings` are the
assignments it opens with (possibly none, for a bare `let … end`).
"""
@document struct JuliaLet <: JuliaDocument
    bindings::CellVector{JuliaDocument}
    body::JuliaDocument
end

"""
A named tuple — `(; a = 1, b = 2)`. Distinct from `JuliaTuple` because
the leading `;` and the `name = value` entries are not what a
positional tuple writes.
"""
@document struct JuliaNamedTuple <: JuliaDocument
    entries::CellVector{JuliaDocument} = CellVector{JuliaDocument}()
end

"""
A function definition. `result_type` is the declared return type and
`where_clause` a [`JuliaWhereParameters`](@ref); both are `JuliaEmpty`
when absent, and print as nothing. `keyword_parameters` are the parameters
after `;`, each a `key = value` or a bare name, as in
`function f(x; scale = 1)`. They print after the positional ones, as the
keyword arguments of a [`JuliaCall`](@ref) do.

The `where` lives here rather than wrapping the whole definition in a
[`JuliaWhere`](@ref), because that is where it is written: after the
parameter list, not after `end`.
"""
@document struct JuliaFunction <: JuliaDocument
    name::JuliaDocument
    params::CellVector{JuliaDocument}
    body::JuliaDocument
    result_type::JuliaDocument = JuliaEmpty()
    where_clause::JuliaDocument = JuliaEmpty()
    keyword_parameters::CellVector{JuliaDocument} = CellVector{JuliaDocument}()
end

# Most callers give the lists of a function as plain vectors, and each becomes the
# collection that the function holds. `@document` makes such a constructor only for
# a struct with one collection (its Rule C), and a function has two.
JuliaFunction(name, params::AbstractVector, body, result_type = JuliaEmpty(), where_clause = JuliaEmpty(),
              keyword_parameters::AbstractVector = JuliaDocument[]) =
    JuliaFunction(name, CellVector{JuliaDocument}(params), body, result_type, where_clause,
                  CellVector{JuliaDocument}(keyword_parameters))

"""
The type variables a `where` introduces, as one document — `where {T,
S}`. Its own node so a function's signature can carry it in a single
field (see [`JuliaFunction`](@ref)).
"""
@document struct JuliaWhereParameters <: JuliaDocument
    parameters::CellVector{JuliaDocument}
end

"""
A bare function declaration — `function f end`, which introduces a
name without a method. Its own node because it has no parameter list
at all, which is not the same as an empty one.
"""
@document struct JuliaFunctionDeclaration <: JuliaDocument
    name::JuliaDocument
end

# ── Utility ──────────────────────────────────────────────────────────────────

function _julia_operator_string(op::Symbol)
    op === :+ && return "+"
    op === :- && return "-"
    op === :* && return "*"
    op === :/ && return "/"
    op === :(==) && return "=="
    op === :(!=) && return "!="
    op === :(<) && return "<"
    op === :(>) && return ">"
    op === :(<=) && return "<="
    op === :(>=) && return ">="
    op === :(===) && return "==="
    op === :(!==) && return "!=="
    op === :! && return "!"
    op === :~ && return "~"
    op === :&& && return "&&"
    op === :|| && return "||"
    op === :(=) && return "="
    op === :(+=) && return "+="
    op === :(-=) && return "-="
    op === :(*=) && return "*="
    op === :(/=) && return "/="
    op === :(:) && return ":"
    return string(op)
end

# ── What a definition says about itself ──────────────────────────────────────

# The name of a node, as a signature writes it. A signature is not source: it
# names what a caller has to pass, and stops there.
_julia_signature_name(node::JuliaIdentifier) = node.name
_julia_signature_name(node::JuliaTypeAnnotation) =
    _julia_signature_name(node.value) * "::" * _julia_signature_name(node.type)
_julia_signature_name(::JuliaEmpty) = ""
# A parameter with a default value: a caller passes it by its name.
_julia_signature_name(node::JuliaAssignment) = _julia_signature_name(node.target)
_julia_signature_name(node) = string(nameof(typeof(node)))

"""
    compute_julia_signature(function_) -> String

The signature of `function_` as a caller reads it: the name, the parameters, and
the result type where one is declared. Not the body, and not the `where` clause:
a tooltip says what to pass, and a person who needs the rest opens the file.

Use it to read what a Julia function takes and returns without its body.

# Example

    julia_1 = parse_julia("f(x::Int; scale = 2)::Int = x * scale")
    signature_1 = compute_julia_signature(julia_1)

See also `parse_julia` and `find_julia_definition`.

For the assistant.
"""
function compute_julia_signature end

function compute_julia_signature(function_::JuliaFunction)
    parameters = join((_julia_signature_name(function_.params[i])
                       for i in 1:length(function_.params)), ", ")
    keywords = join((_julia_signature_name(function_.keyword_parameters[i])
                     for i in 1:length(function_.keyword_parameters)), ", ")
    isempty(keywords) || (parameters *= "; " * keywords)
    signature = _julia_signature_name(function_.name) * "(" * parameters * ")"
    result = _julia_signature_name(function_.result_type)
    isempty(result) ? signature : signature * "::" * result
end

compute_julia_signature(function_::ReferencedDocument) = compute_julia_signature(get_document(function_))

# A function answers a dwell with its signature. Its prose is in the docstring, a
# node ABOVE it that holds the function as its subject, and the docstring adds its
# own layer when the tooltip goes out from the function.
get_document_gesture_bindings_own(::Type{JuliaFunction}) = GestureBinding[
    make_tooltip_binding(_make_julia_function_note; description = "Show the signature")]

# A documented definition answers both, which is the whole point of a
# documentation tooltip: what to pass, and what it is for.
get_document_gesture_bindings_own(::Type{JuliaDocstring}) = GestureBinding[
    make_tooltip_binding(_make_julia_docstring_note; description = "Show the documentation")]

# The note of a function: its name, and its signature as code, which breaks at the
# edge of the window.
_make_julia_function_note(function_::JuliaFunction) =
    TooltipNote(; title = _julia_signature_name(function_.name), code = compute_julia_signature(function_))

# The note of a docstring: the note of the function that it documents, with the
# prose of the docstring as its text; for another subject, the prose alone.
function _make_julia_docstring_note(docstring::JuliaDocstring)
    subject = docstring.subject
    subject isa JuliaFunction || return TooltipNote(; text = docstring.text)
    TooltipNote(; title = _julia_signature_name(subject.name), code = compute_julia_signature(subject),
                text = docstring.text)
end

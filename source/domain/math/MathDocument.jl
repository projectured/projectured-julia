# Fragment of `MathModule` — the mathematics document types: the abstract
# `MathDocument`, its atoms, and the compound expressions built from them.

"""
    MathDocument

The abstract supertype of the documents of mathematical expressions. Its main members are `MathFraction`, `MathBinaryOperation`, `MathMatrix`, `MathScript`, `MathVariable`.

Use it to recognise the documents of mathematical expressions when you walk a document: a part is one of them when `part isa MathDocument`.

# Example

    parts_1 = search_documents(get_edited_document(find_pane("equations")), part -> part isa MathDocument)
    found_1 = search_documents(get_edited_document(find_pane("equations")), part -> part isa MathFraction)

See also `search_documents`, `find_pane`, `describe_document` and `MathFraction`.

For the assistant.
"""
abstract type MathDocument <: Document end

"""
What a place of a math expression holds: a math node, or a number, which is a
`PrimitiveNumber`. An optional place also admits `nothing`.
"""
const MathOperand = Union{MathDocument, PrimitiveNumber}

# ── Atoms ─────────────────────────────────────────────────────────────────────

"""
A placeholder for a math value being entered (the insert-by-typing cursor).
"""
@document struct MathInsertion <: MathDocument
    value::Any = nothing
end

"""
A named variable (e.g. `X`, `A`). Renders slanted, the way a variable is set.
"""
@document struct MathVariable <: MathDocument
    name::String
end

"""
A named symbol: a Greek letter, a constant or an arrow. `name` is what the user
types (`:lambda`); [`get_math_symbol_glyph`](@ref) gives the glyph to draw (`λ`).
"""
@document struct MathSymbol <: MathDocument
    name::Symbol
end

"""
Upright words inside a formula — a unit, a multi-letter name, a word such as
`where`. A variable slants, this does not.
"""
@document struct MathText <: MathDocument
    content::String
end

"""
An explicit space. `kind` is `:thin`, `:medium`, `:thick` or `:quad`.
"""
@document struct MathSpace <: MathDocument
    kind::Symbol
end

# ── Sequences ─────────────────────────────────────────────────────────────────

"""
Juxtaposition: `k T B`, `2 π d`. An explicit operator is a
`MathBinaryOperation`; adjacency without one is a `MathRow`.
"""
@document struct MathRow <: MathDocument
    elements::CellVector{MathOperand} = CellVector{MathOperand}()
end

"""
An infix operation. `operator` names the operator; its *class*
([`get_math_operator_class`](@ref)) decides the space around it, and both
projections read that one table.
"""
@document struct MathBinaryOperation <: MathDocument
    operator::Symbol
    left::MathOperand
    right::MathOperand
end

"""
A prefix operation (`−x`) or, with `postfix`, a suffix one (`n!`).
"""
@document struct MathUnaryOperation <: MathDocument
    operator::Symbol
    operand::MathOperand
    postfix::Bool = false
end

"""
An assignment expression `target = value` — the root of an equation. A relation
*inside* an expression is a `MathBinaryOperation`.
"""
@document struct MathAssignment <: MathDocument
    target::MathOperand
    value::MathOperand
end

# ── Two-dimensional constructs ────────────────────────────────────────────────

"""
Explicit grouping around a sub-expression. `kind` picks the delimiter pair:
`:parenthesis`, `:bracket`, `:brace`, `:absolute`, `:norm`, `:angle`, `:floor`,
`:ceiling` or `:none`. The delimiter grows with its content.
"""
@document struct MathParenthesized <: MathDocument
    content::MathOperand
    kind::Symbol = :parenthesis
end

"""
A fraction. The graphics projection draws a horizontal rule between the two
children and centers each on it; `inline` asks for the one-line slash form
instead.
"""
@document struct MathFraction <: MathDocument
    numerator::MathOperand
    denominator::MathOperand
    inline::Bool = false
end

"""
A base with a subscript, a superscript or both (`P_t`, `x²`, `A_i^n`). An absent
script is `nothing`; an empty one is a `MathInsertion`.
"""
@document struct MathScript <: MathDocument
    base::MathOperand
    subscript::Union{MathOperand, Nothing} = nothing
    superscript::Union{MathOperand, Nothing} = nothing
end

MathScript(base::Document; subscript=nothing, superscript=nothing) =
    MathScript(Cell(base), Cell(subscript), Cell(superscript), Cell(nothing))

"""
    MathSubscript(base, index) -> MathScript

A base with a subscript only.
"""
MathSubscript(base::Document, index) = MathScript(base; subscript=index)

"""
    MathSuperscript(base, exponent) -> MathScript

A base with a superscript only.
"""
MathSuperscript(base::Document, exponent) = MathScript(base; superscript=exponent)

"""
A root: `√x`, or `ⁿ√x` when `index` is present.
"""
@document struct MathRadical <: MathDocument
    radicand::MathOperand
    index::Union{MathOperand, Nothing} = nothing
end

"""
A large operator with optional limits: `∑`, `∏`, `∫`, `∮`, `⋃`, `lim`.
`limits` is `:under_over` (limits above and below the sign), `:side` (limits as
scripts to its right) or `:auto`, which picks by operator and by style.
"""
@document struct MathBigOperator <: MathDocument
    operator::Symbol
    body::MathOperand
    lower::Union{MathOperand, Nothing} = nothing
    upper::Union{MathOperand, Nothing} = nothing
    limits::Symbol = :auto
end

MathBigOperator(operator::Symbol, body::Document;
                lower=nothing, upper=nothing, limits::Symbol=:auto) =
    MathBigOperator(Cell(operator), Cell(body), Cell(lower), Cell(upper),
                    Cell(limits), Cell(nothing))

"""
A differential: `dt`, or `∂x` when `kind` is `:partial`.
"""
@document struct MathDifferential <: MathDocument
    variable::MathOperand
    kind::Symbol = :total
end

"""
A derivative, drawn as a fraction of two differentials: `dQ/dt`, `∂P/∂t`.
`order` above 1 puts the order on both `d`s.
"""
@document struct MathDerivative <: MathDocument
    body::MathOperand
    variable::MathOperand
    order::Int = 1
    kind::Symbol = :total
end

"""
A function applied to an argument: `sin x`, `log₂(n)`, `Q(x)`. The name is
upright for a word. `base` renders as a subscript on the name, which is what makes a
logarithm's base.

The node is neutral: the reader makes it of any name directly before `(`, a
word `exp(1)`, a letter `f(2)`, a Greek letter `ρ(1 - ρ)` or a name with a
braced subscript `S_{pure}(0.5)`, and it prints the same text whatever it
means. A word draws upright, a letter and a lowercase Greek letter slanted.
Whether it is a call or a product is the reading of the formula domain, which
knows the sheet.
"""
@document struct MathFunction <: MathDocument
    name::String
    argument::MathOperand
    base::Union{MathOperand, Nothing} = nothing
    parenthesized::Bool = true
end

MathFunction(name::AbstractString, argument::Document;
             base=nothing, parenthesized::Bool=true) =
    MathFunction(Cell(String(name)), Cell(argument), Cell(base),
                 Cell(parenthesized), Cell(nothing))

"""
An accent above a base: `:bar`, `:hat`, `:vec`, `:dot`, `:ddot` or `:tilde`.
"""
@document struct MathAccent <: MathDocument
    base::MathOperand
    accent::Symbol
end

# ── Grids ─────────────────────────────────────────────────────────────────────

"""
A matrix or a vector: `elements` in row-major order, `columns` per row, inside
the delimiter pair named by `delimiter`.
"""
@document struct MathMatrix <: MathDocument
    elements::CellVector{MathOperand}
    columns::Int
    delimiter::Symbol = :bracket
end

"""
One branch of a piecewise definition: a `value` and the `condition` it holds
under. An absent condition is the `otherwise` branch.
"""
@document struct MathCase <: MathDocument
    value::MathOperand
    condition::Union{MathOperand, Nothing} = nothing
end

"""
A piecewise definition — a brace around a column of `MathCase`s.
"""
@document struct MathCases <: MathDocument
    cases::CellVector{Union{MathCase, MathInsertion}} =
        CellVector{Union{MathCase, MathInsertion}}()
end

# ── Operator tables ───────────────────────────────────────────────────────────

# The two projections read different columns of one table: the linear one prints
# `text` (ASCII where ASCII exists, a backslash name where it does not, so the
# saved line stays unambiguous), the graphics one draws `glyph`, and both space
# the operator by `class`.
const _MATH_OPERATORS = ImmutableTable{Symbol, Tuple{String, String, Symbol}}(
    # symbol        text        glyph  class
    :+          => ("+",        "+",   :binary),
    :-          => ("-",        "−",   :binary),
    :*          => ("*",        "*",   :binary),
    :/          => ("/",        "/",   :binary),
    :times      => ("\\times",  "×",   :binary),
    :cdot       => ("\\cdot",   "⋅",   :binary),
    :divide     => ("\\div",    "÷",   :binary),
    :pm         => ("\\pm",     "±",   :binary),
    :mp         => ("\\mp",     "∓",   :binary),
    :cup        => ("\\cup",    "∪",   :binary),
    :cap        => ("\\cap",    "∩",   :binary),
    :oplus      => ("\\oplus",  "⊕",   :binary),
    :otimes     => ("\\otimes", "⊗",   :binary),
    :(=)        => ("=",        "=",   :relation),
    :ne         => ("!=",       "≠",   :relation),
    :lt         => ("<",        "<",   :relation),
    :gt         => (">",        ">",   :relation),
    :le         => ("<=",       "≤",   :relation),
    :ge         => (">=",       "≥",   :relation),
    :approx     => ("\\approx", "≈",   :relation),
    :equiv      => ("\\equiv",  "≡",   :relation),
    :sim        => ("\\sim",    "∼",   :relation),
    :in         => ("\\in",     "∈",   :relation),
    :subset     => ("\\subset", "⊂",   :relation),
    :to         => ("->",       "→",   :relation),
    :propto     => ("\\propto", "∝",   :relation),
    :comma      => (",",        ",",   :punctuation),
    :semicolon  => (";",        ";",   :punctuation),
    :factorial  => ("!",        "!",   :postfix),
    :not        => ("\\neg ",   "¬",   :prefix),
)

"""
    _operator_string(op) -> String

The operator as one line of text. Used by the linear projection and by every
text export.
"""
function _operator_string(op::Symbol)
    entry = get(_MATH_OPERATORS, op, nothing)
    entry === nothing && return string(op)
    entry[1]
end

"""
    get_math_operator_glyph(op) -> String

The operator as it is set on the page: a real minus sign, a real multiplication
dot. Used by the graphics projection.
"""
function get_math_operator_glyph(op::Symbol)
    entry = get(_MATH_OPERATORS, op, nothing)
    entry === nothing && return string(op)
    entry[2]
end

"""
    get_math_operator_class(op) -> Symbol

`:binary`, `:relation`, `:punctuation`, `:prefix` or `:postfix`. The class
decides how much space surrounds the operator.
"""
function get_math_operator_class(op::Symbol)
    entry = get(_MATH_OPERATORS, op, nothing)
    entry === nothing && return :binary
    entry[3]
end

# ── Symbol table ──────────────────────────────────────────────────────────────

const _MATH_SYMBOLS = ImmutableTable{Symbol, String}(
    :alpha => "α", :beta => "β", :gamma => "γ", :delta => "δ", :epsilon => "ε",
    :zeta => "ζ", :eta => "η", :theta => "θ", :iota => "ι", :kappa => "κ",
    :lambda => "λ", :mu => "μ", :nu => "ν", :xi => "ξ", :pi => "π",
    :rho => "ρ", :sigma => "σ", :tau => "τ", :upsilon => "υ", :phi => "φ",
    :chi => "χ", :psi => "ψ", :omega => "ω",
    :Gamma => "Γ", :Delta => "Δ", :Theta => "Θ", :Lambda => "Λ", :Xi => "Ξ",
    :Pi => "Π", :Sigma => "Σ", :Upsilon => "Υ", :Phi => "Φ", :Psi => "Ψ",
    :Omega => "Ω",
    :infty => "∞", :ell => "ℓ", :emptyset => "∅", :partial => "∂",
    :nabla => "∇", :prime => "′", :degree => "°", :dots => "…",
    :cdots => "⋯", :vdots => "⋮", :ddots => "⋱",
    :forall => "∀", :exists => "∃",
    :rightarrow => "→", :leftarrow => "←", :leftrightarrow => "↔",
    :uparrow => "↑", :downarrow => "↓", :mapsto => "↦",
)

"""
    get_math_symbol_glyph(name) -> String

The glyph of a named symbol. An unknown name renders as its own text, so a
half-typed name is still visible.
"""
get_math_symbol_glyph(name::Symbol) = get(_MATH_SYMBOLS, name, string(name))

"""
    find_math_symbol_name(glyph) -> Union{Symbol, Nothing}

The name of the symbol that a glyph draws, `ρ` is `:rho`, or `nothing` when the
glyph is none of the named symbols.

Use it to learn the name of a Greek or other symbol that a formula draws, so you can type it back.

# Example

    name_1 = find_math_symbol_name("ρ")

See also `parse_math`.

For the assistant.
"""
function find_math_symbol_name end

function find_math_symbol_name(glyph::AbstractString)
    for (name, text) in _MATH_SYMBOLS
        text == glyph && return name
    end
    nothing
end

# A symbol says its name, its glyph and how to type it when the pointer rests on it.
const _MATH_SYMBOL_BINDINGS = ImmutableList{GestureBinding}([
    make_tooltip_binding(symbol -> TooltipNote(; title = String(symbol.name),
                             facts = ["Glyph" => get_math_symbol_glyph(symbol.name),
                                      "Typed as" => "\\" * String(symbol.name)]);
                         description = "Show the name of the symbol")])

@gestures MathSymbol begin
    splice(_MATH_SYMBOL_BINDINGS)
end

# ── Large operators ───────────────────────────────────────────────────────────

# glyph, and the name the linear form writes.
const _MATH_BIG_OPERATORS = ImmutableTable{Symbol, Tuple{String, String}}(
    :sum              => ("∑", "\\sum"),
    :prod             => ("∏", "\\prod"),
    :coprod           => ("∐", "\\coprod"),
    :integral         => ("∫", "\\int"),
    :double_integral  => ("∬", "\\iint"),
    :triple_integral  => ("∭", "\\iiint"),
    :contour_integral => ("∮", "\\oint"),
    :union            => ("⋃", "\\bigcup"),
    :intersection     => ("⋂", "\\bigcap"),
    :bigoplus         => ("⨁", "\\bigoplus"),
    :bigotimes        => ("⨂", "\\bigotimes"),
    :lim              => ("lim", "\\lim"),
    :max              => ("max", "\\max"),
    :min              => ("min", "\\min"),
    :sup              => ("sup", "\\sup"),
    :inf              => ("inf", "\\inf"),
    :argmax           => ("argmax", "\\argmax"),
    :argmin           => ("argmin", "\\argmin"),
)

# `lim`, `max` and their kin are set upright in the text size, not as one large
# glyph — that is the whole difference between a word operator and a sign.
const _MATH_TEXT_OPERATORS = ImmutableSet{Symbol}(
    [:lim, :max, :min, :sup, :inf, :argmax, :argmin])

"""
    get_math_big_operator_glyph(op) -> String

The sign of a large operator, or its word when the operator is a word.
"""
get_math_big_operator_glyph(op::Symbol) =
    haskey(_MATH_BIG_OPERATORS, op) ? _MATH_BIG_OPERATORS[op][1] : string(op)

"""
    get_math_big_operator_name(op) -> String

The name the linear form writes for a large operator: `\\sum`, `\\int`.
"""
get_math_big_operator_name(op::Symbol) =
    haskey(_MATH_BIG_OPERATORS, op) ? _MATH_BIG_OPERATORS[op][2] : "\\" * String(op)

"""
    is_math_big_operator_text(op) -> Bool

True for a word operator (`lim`, `max`), which is set upright and not enlarged.
"""
is_math_big_operator_text(op::Symbol) = op in _MATH_TEXT_OPERATORS

# ── Delimiters ────────────────────────────────────────────────────────────────

const _MATH_DELIMITERS = ImmutableTable{Symbol, Tuple{String, String}}(
    :parenthesis => ("(", ")"),
    :bracket     => ("[", "]"),
    :brace       => ("{", "}"),
    :absolute    => ("|", "|"),
    :norm        => ("‖", "‖"),
    :angle       => ("⟨", "⟩"),
    :floor       => ("⌊", "⌋"),
    :ceiling     => ("⌈", "⌉"),
    :none        => ("", ""),
)

"""
    get_math_delimiter_strings(kind) -> (String, String)

The opening and the closing delimiter of a grouping kind, one character each.
The graphics projection grows them; the linear one prints them as they are.
"""
get_math_delimiter_strings(kind::Symbol) = get(_MATH_DELIMITERS, kind, ("(", ")"))

# ── Accents ───────────────────────────────────────────────────────────────────

# A wide accent (a bar, an arrow) covers the whole base and is drawn to the
# base's width; a narrow one (a hat, a dot) is one glyph centered above it.
const _MATH_WIDE_ACCENTS = ImmutableSet{Symbol}([:bar, :vec, :overline, :widehat, :widetilde])

"""
    is_math_accent_wide(accent) -> Bool

True when the accent covers the whole base and must be drawn to its width.
"""
is_math_accent_wide(accent::Symbol) = accent in _MATH_WIDE_ACCENTS

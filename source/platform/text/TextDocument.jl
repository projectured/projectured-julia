# Fragment of `TextModule`.
#
# The text domain bridges the structural (syntax tree) and visual (graphics) domains.
# Text is stored as a sequence of lines, each a sequence of spans with their own
# reactive style and color.
# The selection is a flat character offset, making keyboard navigation straightforward
# before the pixel-coordinate layout is applied.
#
# The domain includes:
# - **Span types**: `TextString` (text content), `TextSpacing` (spacing), `TextGraphics` (embedded graphics)
# - **Line type**: `TextLine` (a sequence of spans, with the break before it)
# - **Container type**: `TextBlock` (sequence of lines)
# - **Base type**: `TextDocument` abstract type for all text documents
# - **Insertion kit** (`@domain Text`): `TextNothing` (the empty-text placeholder) and
#   `TextInsertion` (the typed-name buffer Insert opens on it)
#
# Selection semantics (`[i]` = 1-based item, `{k}` = 0-based cursor):
# - Spans: `.content{k}` — cursor at boundary k within the span's content
# - TextBlock: `.elements[i].elements[j]` — span j of line i, then `.content{k}` for
#   the cursor within it; the canonical caret is the flat `TextRangeReferenceStep{k}`
#
# Each span has reactive styling fields:
# - `font` — font style (e.g., "bold", "italic", "monospace")
# - `font_color` — text color (name, hex, or rgb)
# - `fill_color` — background fill color
# - `line_color` — border/line color
# - `padding` — inset/padding value
# the flat-offset seam a projection over text reads

# ── The Text domain kit ───────────────────────────────────────────────────
#
# `TextDocument` (the exported abstract root every concrete text type subtypes;
# `@document` injects the `selection::Union{Nothing, Reference}` field the `Document` contract
# requires), `TextNothing` (the empty-text placeholder), `TextInsertion` (the
# typed-name buffer completing over the Text candidates), the Insert-key gesture
# turning one into the other, and the traits wiring them together.

@domain Text

# ── TextSpacing ─────────────────────────────────────────────────────

"""
    TextSpacing

Represents horizontal or vertical spacing in text. The size can be specified
in pixels or character spaces.

# Fields

- `size::Cell` — holds the spacing size as `Number`
- `unit::Cell` — holds the unit as `Symbol` (`:pixel` or `:space`)
- `font::Cell{StyleFont}` — font specification
- `font_color::Cell` — text color
- `fill_color::Cell` — background fill color
- `line_color::Cell` — border/line color
- `padding::Cell` — inset/padding value

# Constructor

- `TextSpacing(size::Number; unit=:pixel, font, font_color=nothing, fill_color=nothing, line_color=nothing, padding=nothing)`
"""
@document struct TextSpacing <: TextDocument
    size::Number
    unit::Symbol
    font::StyleFont
    font_color::Union{StyleColor, Nothing}
    fill_color::Union{StyleColor, Nothing}
    line_color::Union{StyleColor, Nothing}
    padding::Union{Inset, Nothing}
end

TextSpacing(size::Number; unit=:pixel, font, font_color=nothing, fill_color=nothing, line_color=nothing, padding=nothing) =
    TextSpacing(Cell(size), Cell(unit), Cell(font), Cell(font_color), Cell(fill_color), Cell(line_color), Cell(padding), Cell(nothing))

# ── TextString ─────────────────────────────────────────────────────

"""
    TextString(content, font, font_color)

A single text span. `content` is a reactive `Cell` (it is edited in place — you
type into it). `font` and `font_color` default to an **`ImmutableCell`**: a span's
typography is authored, not edited through the cell, so it needs no dependent edge
(a shared font/colour is read by every downstream glyph, which is where the
reactive version's fanout came from). Pass an explicit `Cell` for either to make it
reactive — as the conversation editor does for a live commit colour. The remaining
style fields stay reactive (highlighting writes `fill_color`).

- `content::Cell`                         — holds `AbstractString`
- `font::ImmutableCell{StyleFont}`        — font specification (immutable by default)
- `font_color::ImmutableCell{StyleColor}` — text colour (immutable by default)
- `fill_color::Cell` — holds background fill color or `nothing`
- `line_color::Cell` — holds border/line color or `nothing`
- `padding::Cell`    — holds inset/padding value or `nothing`
- `pointer_shape::Cell` — holds the shape of the pointer over the span, one of
  `POINTER_SHAPES`, such as `:pointing_hand` over a link, or `nothing` for the
  I-beam of the text around it

When a `TextBlock` selection path descends into a span, the sub-path
refers to the cursor within the span's `content` field:  `.content{k}`
"""
@document struct TextString <: TextDocument
    content::AbstractString
    font::ImmutableCell{StyleFont}
    font_color::ImmutableCell{StyleColor}
    fill_color::Union{StyleColor, Nothing}
    line_color::Union{StyleColor, Nothing}
    padding::Union{Inset, Nothing}
    pointer_shape::Any
end

"""
    UNSTYLED_TEXT_FONT

The font of a text that names none: a run that a document makes with no font,
and the line of a block with no run. It is a default of the text document, the
content that an author leaves out, and not a style of a projection.
"""
const UNSTYLED_TEXT_FONT = StyleFont("Ubuntu Mono", 14)  # @style: content of the document

# font / font_color are passed RAW so they land in their ImmutableCell default;
# content stays a reactive Cell. Passing a Cell for font/colour overrides the default.
TextString(content::AbstractString, font::StyleFont, font_color::StyleColor) =
    TextString(Cell(content), font, font_color, Cell(nothing), Cell(nothing), Cell(nothing), Cell(nothing))

# A space, a newline or an empty text between two parts draws no ink, so it names
# only its font, which sets its width and its line; its color is the default
# color of a text.
TextString(content::AbstractString, font::StyleFont) = TextString(content, font, color_default)

TextString(content::AbstractString) =
    TextString(Cell(content), UNSTYLED_TEXT_FONT, color_default, Cell(nothing), Cell(nothing), Cell(nothing), Cell(nothing))

TextString(content::Function, font::StyleFont, font_color::StyleColor) =
    TextString(Cell(Computation(content)), font, font_color, Cell(nothing), Cell(nothing), Cell(nothing), Cell(nothing))

# StyleText bridge: a projection holding a merged (font, color) style value can
# build a run without unpacking it. The document model itself is unchanged —
# `style` is split into the existing `font` / `font_color` cells.
TextString(content::AbstractString, style::StyleText) = TextString(content, style.font, style.color)
TextString(content::Function,      style::StyleText) = TextString(content, style.font, style.color)

# A run in a style, with the shape of the pointer over it, or `nothing`.
TextString(content::AbstractString, style::StyleText, pointer_shape::Union{Nothing,Symbol}) =
    TextString(Cell(content), style.font, style.color, Cell(nothing), Cell(nothing), Cell(nothing),
               Cell(pointer_shape), Cell(nothing))
TextString(content::Function, style::StyleText, pointer_shape::Union{Nothing,Symbol}) =
    TextString(Cell(Computation(content)), style.font, style.color, Cell(nothing), Cell(nothing), Cell(nothing),
               Cell(pointer_shape), Cell(nothing))

# A text span that shows a muted placeholder while the value is empty. Both text
# and colour are reactive, so the hint disappears the moment the user types.
function make_hinted_text(content_thunk; empty_thunk, placeholder::AbstractString,
                          style::StyleText, pointer_shape::Union{Nothing,Symbol} = nothing)
    TextString(
        Cell(@computation empty_thunk() ? placeholder : content_thunk()),
        style.font,                                                        # immutable (authored font)
        Cell(@computation empty_thunk() ? color_solarized_gray : style.color),   # reactive (hint colour); @style: content of the document
        Cell(nothing), Cell(nothing), Cell(nothing), Cell(pointer_shape), Cell(nothing))
end

# ── TextGraphics ─────────────────────────────────────────────────────

"""
    TextGraphics

Embeds a graphics document (typically an `ImageDocument`) within text as an
inline image or icon. The image flows as a single unbreakable glyph: it
contributes its height to the line and occupies one position of the flat caret
space, so a caret stands before it and after it.

An image has no font and no colour. A caret beside it, and a run typed beside
it, take the style of the nearest text run of its line.

# Fields

- `content::Cell` — holds the embedded `Document` (e.g. `ImageFile`, `ImageMemory`)
- `width::Cell{Int32}` — display width in pixels
- `height::Cell{Int32}` — display height in pixels
- `fill_color::Cell` — background fill color
- `line_color::Cell` — border/line color
- `padding::Cell` — inset/padding value

# Constructors

- `TextGraphics(content, width, height; fill_color, line_color, padding)`
- `TextGraphics(content; fill_color, line_color, padding)` — zero size
"""
@document struct TextGraphics <: TextDocument
    content::Document
    width::Int32
    height::Int32
    fill_color::Union{StyleColor, Nothing}
    line_color::Union{StyleColor, Nothing}
    padding::Union{Inset, Nothing}
end

TextGraphics(content, width::Integer, height::Integer; fill_color=nothing, line_color=nothing, padding=nothing) =
    TextGraphics(Cell(content), Cell(Int32(width)), Cell(Int32(height)), Cell(fill_color), Cell(line_color), Cell(padding), Cell(nothing))

TextGraphics(content; fill_color=nothing, line_color=nothing, padding=nothing) =
    TextGraphics(Cell(content), Cell(Int32(0)), Cell(Int32(0)), Cell(fill_color), Cell(line_color), Cell(padding), Cell(nothing))

# The character that stands for an inline image in the flat characters and in the
# string of a text: U+FFFC OBJECT REPLACEMENT CHARACTER, the Unicode character for
# an object in text.
const OBJECT_REPLACEMENT_CHARACTER = '\uFFFC'

# ── TextBlock ───────────────────────────────────────────────────────────

"""
    TextBlock(lines...)
    TextBlock(lines::Vector)
    TextBlock(() -> lines)

A text: a sequence of `TextLine`s. The arguments of each constructor are the
lines, and the elements of a thunk are lines too. The list of lines is a
`CellVector`, or a lazy `ListNode` of lines, so structural changes (add/remove
lines) are tracked alongside per-span value changes. A block of zero lines is
valid; a filter with no match gives one.

The `selection` cell holds a place in the text, or `nothing`: the flat caret
`TextRangeReferenceStep{k}`, or the structural `.elements[i].elements[j].content{k}`
that an edit leaves behind.
"""
@document struct TextBlock <: TextDocument
    elements::CollectionDocument = CellVector()
end

TextBlock(lines::Vector{<:TextDocument}) =
    TextBlock(CellVector(Cell[Cell(line) for line in lines]), Cell(nothing))

TextBlock(lines::TextDocument...) =
    TextBlock(CellVector(Cell[Cell(line) for line in lines]), Cell(nothing))

TextBlock(f::Function) = TextBlock(CellVector(Computation(f)), Cell(nothing))

# ── TextLine ───────────────────────────────────────────────────────────

"""
    TextLine(spans...; indentation = 0, gutter = nothing, fold = nothing, wraps = true)

One line of a `TextBlock`: a sequence of spans that **contains no line break** and
**implies one before itself**. A block of `n` lines therefore renders with `n-1`
breaks — the break is a *separator*, so a line-structured block has no phantom
trailing blank line.

`indentation` is the line's leading indent in spaces. It is a **property of the
line, not a span**: no caret can land inside it, and a projection that indents
does not have to emit (and later re-find) a whitespace `TextString`.

The invariant — no `TextString` whose content embeds a `'\\n'` — is a
producer-side convention, since a span's content is a reactive cell that can grow
a newline after construction; the guard `test_text_runs_hold_no_break` checks the
examples.

`gutter` is what the gutter shows beside the line: any document that the
recursion prints to graphics, such as a [`TextGutter`](@ref), or `nothing`. It is
a property of the line too: it is not in the caret space and not in the flat
string, and it stays with the line when lines are added above it.
`TextBlockToScrollLayout` draws it at the height of the line.

`fold` is the [`TextFold`](@ref) that starts at this line, or `nothing`: a region
of this line and the lines after it, which `TextFolding` hides but this one when
it is closed.

`soft_breaks` are the places where the line wraps: each is a character offset in
the text of its spans, where an image counts one, and a new row of the line
starts before that character. `WordWrapping` computes them for the width of the
view, and `TextToGraphics` starts a row at each, at the indentation of the line.
A soft break is no character: it is not in the caret space and not in the flat
string, so a wrap moves no offset.

`wraps` says whether `WordWrapping` breaks the line into rows. A line of prose
wraps; a line of code in a text that also holds prose, such as a line of a diff
below the message of a commit, has `wraps = false` and stays one row, so its
columns stay.
"""
@document struct TextLine <: TextDocument
    elements::CollectionDocument = CellVector()
    indentation::Int = 0
    gutter::Union{Document, Nothing} = nothing
    fold::Union{Document, Nothing} = nothing
    soft_breaks::Vector{Int} = Int[]
    wraps::Bool = true
end

TextLine(spans::Vector{<:TextDocument}; indentation::Integer = 0, gutter = nothing, fold = nothing,
         wraps::Bool = true) =
    TextLine(CellVector(Cell[Cell(s) for s in spans]), Cell(Int(indentation)), Cell(gutter),
             Cell(fold), Cell(CellVector{Int}()), Cell(wraps), Cell(nothing))

TextLine(spans::TextDocument...; indentation::Integer = 0, gutter = nothing, fold = nothing, wraps::Bool = true) =
    TextLine(collect(TextDocument, spans); indentation, gutter, fold, wraps)

TextLine(f::Function; indentation::Integer = 0, gutter = nothing, fold = nothing, wraps::Bool = true) =
    TextLine(CellVector(Computation(f)), Cell(Int(indentation)), Cell(gutter), Cell(fold),
             Cell(CellVector{Int}()), Cell(wraps), Cell(nothing))

# A lone line is not a document — it is a part of a block. Both of its fields are
# defaulted, so unlike the span types (each has a required field, and so no
# zero-arg constructor) `TextLine` *is* zero-arg constructible and would become a
# completion candidate on its own: committable at a top-level insertion, where the
# committed document is the root and the text pipeline prints a `TextBlock`, not a
# line. It would also make `text` ambiguous — both `text block` and `text line`
# start with it. Opt out, as `@domain` does for its own placeholder.
DomainModule.insertable(::Type{<:TextLine}) = false

# ── An edit of the lines of a block ────────────────────────────────────

# Whether a flat edit of `block` is an edit of its lines: the replacement holds a
# `'\n'` or the range covers a break.
# A range covers a break when its ends are in two lines; in one line, a run of the
# line can hold a `'\n'`, so the characters of that line are read.
function _is_line_edit(block::TextBlock, start::Int, stop::Int, replacement::AbstractString,
                       line_index = get_flat_offsets(block))
    occursin('\n', replacement) && return true
    start < stop || return false
    first_found = _find_flat_line(line_index, start)
    last_found = _find_flat_line(line_index, stop)
    (first_found === nothing || last_found === nothing) &&
        return any(==('\n'), view(_flat_chars(block), (start + 1):stop))
    first_found[1] == last_found[1] || return true
    i, line_start = first_found
    characters = i <= length(block.elements) ? _push_flat_chars!(Char[], block.elements[i]) : Char[]
    stop - line_start <= length(characters) ||
        return any(==('\n'), view(_flat_chars(block), (start + 1):stop))
    any(==('\n'), view(characters, (start - line_start + 1):(stop - line_start)))
end


# Replace the flat range `start:stop` of a block of lines with `replacement`: the
# lines that the range covers join, and each `'\n'` of the replacement starts a line.
# The first line keeps its object, its gutter and its fold; a new line takes its
# indentation and no gutter. A run that the range cuts becomes two runs in its
# style, and the text inserted takes the style of the run before it. An empty line
# holds an empty run, so it has a height and a style for what is typed there.
# Returns the flat offset after the inserted text.
function _splice_lines!(block::TextBlock, start::Int, stop::Int, replacement::AbstractString)
    lines = collect(block.elements)
    offsets = get_flat_offsets(block)
    a, start_in_line = _find_text_line_offset(lines, offsets, start)
    b, stop_in_line = _find_text_line_offset(lines, offsets, stop)
    head, style = _split_line_runs(lines[a], start_in_line, :head)
    tail, tail_style = _split_line_runs(lines[b], stop_in_line, :tail)
    style = something(style, tail_style, Some(nothing))
    make(text) = style === nothing ? TextString(String(text)) : _make_run_like(style, text)
    pieces = split(replacement, '\n')
    runs = [TextDocument[] for _ in pieces]
    append!(runs[1], head)
    for (k, piece) in enumerate(pieces)
        isempty(piece) || push!(runs[k], make(piece))
    end
    append!(runs[end], tail)
    for line_runs in runs
        isempty(line_runs) && push!(line_runs, make(""))
    end
    first_line = lines[a]
    _replace_line_runs!(first_line, runs[1])
    b > a && deleteat!(block.elements, (a + 1):b)
    indentation = first_line.indentation
    for k in 2:length(runs)
        insert!(block.elements, a + k - 1, TextLine(runs[k]; indentation))
    end
    last = a + length(runs) - 1
    at = length(runs) > 1 ? length(pieces[end]) : start_in_line + length(pieces[1])
    get_flat_offsets(block)[last] + block.elements[last].indentation + at
end

# The line of a block of lines that holds the flat offset `flat`, and the offset in
# the text of that line, after its indentation; an offset in the indentation stands
# at the start of the text.
function _find_text_line_offset(lines, offsets, flat::Int)
    for k in length(lines):-1:1
        flat >= offsets[k] || continue
        line = lines[k]
        length_of_text = get_flat_length(line) - line.indentation
        return (k, clamp(flat - offsets[k] - line.indentation, 0, length_of_text))
    end
    (1, 0)
end

# The runs of `line` before the offset `at` of its text (`:head`) or after it
# (`:tail`), a run that the offset cuts made anew for its part, and the run whose
# style the text at the offset takes: the run before it, else the run after it.
function _split_line_runs(line::TextLine, at::Int, part::Symbol)
    runs = TextDocument[]
    style = nothing
    position = 0
    for run in line.elements
        length_of_run = get_flat_length(run)
        if position + length_of_run <= at
            part === :head && push!(runs, run)
            run isa TextString && (style = run)
        elseif position >= at
            part === :tail && push!(runs, run)
            (style === nothing && run isa TextString) && (style = run)
        else
            characters = collect(run.content::AbstractString)
            cut = at - position
            part === :head ? push!(runs, _make_run_like(run, String(characters[1:cut]))) :
                             push!(runs, _make_run_like(run, String(characters[(cut + 1):end])))
            style = run
        end
        position += length_of_run
    end
    filter!(run -> !(run isa TextString && isempty(run.content::AbstractString)), runs)
    (runs, style)
end

# A run with the text `text` in the style of `run`.
_make_run_like(run::TextString, text::AbstractString) =
    TextString(Cell(String(text)), getfield(run, :font), getfield(run, :font_color), Cell(run.fill_color),
               Cell(run.line_color), Cell(run.padding), Cell(run.pointer_shape), Cell(nothing))

# Make `runs` the runs of `line`.
function _replace_line_runs!(line::TextLine, runs::Vector{TextDocument})
    elements = line.elements
    deleteat!(elements, 1:length(elements))
    for run in runs
        push!(elements, run)
    end
end

# ── make_text_block ────────────────────────────────────────────────────

"""
    make_text_block(content) -> TextBlock
    make_text_block(content, style::StyleText) -> TextBlock
    make_text_block(content::Function, style::StyleText; placeholder, empty_thunk) -> TextBlock

A text of lines in `style` from a string, or from a function that gives one: a
`TextLine` for each line of the string, with one run, and an empty run on an empty
line. With no style, the runs are in the font of a text that names none
(`UNSTYLED_TEXT_FONT`) and the default colour, as `TextString(content)` is. The flat string of the block is the string, because the break before a line
counts one character as the `'\\n'` does, so a flat offset is an offset into the
string.

When the string of the function changes, a line whose text did not change keeps
its object: the lines of the common head and of the common tail. So a layout that
keys a line by its object lays out the changed lines only.

With a `placeholder` and an `empty_thunk`, the block is one line that shows the
placeholder in a muted colour while `empty_thunk()` is true, as
[`make_hinted_text`](@ref) does for one run; the line is the same object each time.

Use it to make a text of lines from a string.

# Example

    block_1 = make_text_block("first line\\nsecond line")

See also `get_flat_string`.

For the assistant.
"""
function make_text_block end

make_text_block(content::AbstractString) =
    make_text_block(content, StyleText(UNSTYLED_TEXT_FONT, color_default))

make_text_block(content::AbstractString, style::StyleText) =
    TextBlock(TextDocument[_make_text_block_line(text, style) for text in split(content, '\n')])

function make_text_block(content::Function, style::StyleText;
                         placeholder::Union{Nothing,AbstractString} = nothing, empty_thunk = nothing)
    previous = Ref(Pair{String, TextLine}[])
    hint = Ref{Union{Nothing,TextLine}}(nothing)
    TextBlock(function ()
        if placeholder !== nothing && empty_thunk !== nothing && empty_thunk()
            hint[] === nothing &&
                (hint[] = TextLine(TextString(String(placeholder), style.font, color_solarized_gray)))  # @style: the hint colour of the content of the document, as `make_hinted_text` has it
            return TextDocument[hint[]]
        end
        _compute_text_block_lines!(previous, content(), style)
    end)
end

make_text_block(content, style::ReferencedDocument; keywords...) =
    make_text_block(content, get_document(style); keywords...)

_make_text_block_line(text::AbstractString, style::StyleText) = TextLine(TextString(String(text), style))

"""
    append_text!(block::TextBlock, text) -> TextBlock

Add `text` at the end of `block`, a block that [`make_text_block`](@ref) made from a
string, not from a function: the text up to the first newline goes at the end of
the last run of the last line, and each line after a newline is a new line of one
run, in the font and the colour of that run. The lines before the last line keep
their objects and their text, so a view of the block computes again only the last
line and the lines that the text adds.

Use it to grow a text that streams in, such as the answer of a model or the output
of a program, so that each piece costs the same at the start and at the end of a
long text.

# Example

    block = make_text_block("Hello")
    append_text!(block, ", world\\nand more")   # the lines "Hello, world" and "and more"
"""
function append_text!(block::TextBlock, text::AbstractString)
    isempty(text) && return block
    lines = block.elements
    isempty(lines) && push!(lines, TextLine())
    run = _get_last_text_run!(lines[length(lines)])
    pieces = split(text, '\n')
    run.content = string(run.content::AbstractString, first(pieces))
    for piece in Iterators.drop(pieces, 1)
        push!(lines, TextLine(TextString(String(piece), run.font, run.font_color)))
    end
    block
end

# The last run of `line`, and a new empty run at its end when its last run is no
# text, such as a line with no run.
function _get_last_text_run!(line::TextLine)
    runs = line.elements
    if isempty(runs) || !(runs[length(runs)] isa TextString)
        push!(runs, TextString("", UNSTYLED_TEXT_FONT))
    end
    runs[length(runs)]
end

# The lines of `content`, each with its text: the object of a line of `previous`
# for each line of the common head and of the common tail, and a new line for the
# lines between. `previous` takes the result.
function _compute_text_block_lines!(previous::Ref{Vector{Pair{String, TextLine}}},
                                    content::AbstractString, style::StyleText)
    old = previous[]
    texts = split(content, '\n')
    count, old_count = length(texts), length(old)
    head = 0
    while head < min(count, old_count) && first(old[head + 1]) == texts[head + 1]
        head += 1
    end
    tail = 0
    while tail < min(count, old_count) - head && first(old[old_count - tail]) == texts[count - tail]
        tail += 1
    end
    lines = Vector{Pair{String, TextLine}}(undef, count)
    for k in 1:count
        lines[k] = k <= head ? old[k] :
                   k > count - tail ? old[old_count - (count - k)] :
                   (String(texts[k]) => _make_text_block_line(texts[k], style))
    end
    previous[] = lines
    TextDocument[last(line) for line in lines]
end

# ── TextGutter ─────────────────────────────────────────────────────────

"""
    TextGutter(; marker = nothing, number = nothing, fold = nothing)

The gutter of a line of code: a lane for a marker, such as a breakpoint or a
diagnostic, a lane for the number of the line, and a lane for the triangle of a
fold. Each field holds a mark, any document that the recursion prints to graphics,
or `nothing`. A stage fills its field by name, and `TextGutterToGraphics` lays the
lanes out. A view that wants other lanes brings a gutter type of its own and a
projection for it.
"""
@document struct TextGutter <: TextDocument
    marker::Union{Document, Nothing} = nothing
    number::Union{Document, Nothing} = nothing
    fold::Union{Document, Nothing} = nothing
end

# A gutter is a part of a line, not a document to insert on its own; like a line,
# it has only defaulted fields and would be a candidate of the insertion.
DomainModule.insertable(::Type{<:TextGutter}) = false

# ── TextFold ───────────────────────────────────────────────────────────

"""
    TextFold(; line_count = 0, collapsed = false, placeholder = nothing)

A region of lines that can fold: the line whose `fold` it is and the
`line_count` lines after it. While it is `collapsed`, `TextFolding` hides all its
lines but the first one, and puts the runs of `placeholder` at the end of the first
one, or `…` when it is `nothing`. The lines stay in the text, so a number counts them.
A projection that makes the region can give it the `collapsed` cell of the part
it shows, so the state stays in the document. `ToggleCollapseOperation` flips it.
"""
@document struct TextFold <: TextDocument
    line_count::Int = 0
    collapsed::Bool = false
    placeholder::Union{Vector{TextDocument}, Nothing} = nothing
end

# A fold is a part of a line, not a document to insert on its own.
DomainModule.insertable(::Type{<:TextFold}) = false

# ── HighlightedText ─────────────────────────────────────────────────────────

"""
    HighlightedText(; text, pattern = "", regex = false, case_insensitive = false)

A text with the matches of a pattern marked: the "highlight all" of a find bar.

Use it to show where a pattern occurs in a text, and to let a person change the
pattern. `text` is the text: a `TextBlock`, or another document whose projection
gives one, such as a `FilteredText`. `pattern` is what a person types; `regex`
says whether it is a regular expression or literal text, and `case_insensitive`
whether case matters (`make_text_pattern`). The fields are data of the document,
so a form of them edits the highlight, with a caret, undo and a save like any
other field. `HighlightedTextToText` draws it.

# Example

    HighlightedText(text = TextBlock(TextString("alpha beta")), pattern = "beta")

See also `make_text_pattern`, which makes the pattern from the fields.
"""
@document struct HighlightedText
    text::Any
    pattern::String = ""
    regex::Bool = false
    case_insensitive::Bool = false
end

# ── FilteredText ────────────────────────────────────────────────────────────

"""
    FilteredText(; text, pattern = "", regex = false, case_insensitive = false,
                 invert = false)

A text with only the lines that match a pattern: the `grep` of a find bar.

Use it to narrow a text to the lines that a person looks for, and to let the
person change the pattern. `text` is the text: a `TextBlock`, or another
document whose projection gives one, such as a `HighlightedText`. `pattern`,
`regex` and `case_insensitive` make the pattern, as for `HighlightedText`
(`make_text_pattern`), and `invert` keeps the lines that do not match. An empty
pattern keeps every line. `FilteredTextToText` draws it.

# Example

    FilteredText(text = HighlightedText(text = block, pattern = "dolor"),
                 pattern = "dolor")   # the lines with "dolor", marked

See also `HighlightedText`, which marks the matches and keeps every line.
"""
@document struct FilteredText
    text::Any
    pattern::String = ""
    regex::Bool = false
    case_insensitive::Bool = false
    invert::Bool = false
end

# ── MarkedText ──────────────────────────────────────────────────────────────

"""
    TextMark(start, stop; text = nothing)

A range of the string of a `MarkedText`, and the colour of its glyphs. `start`
and `stop` count characters from 0, and `stop` is not in the range; a break
counts one, so they are flat offsets of the printed text. `text` is a
`ThemeColor`, such as `ColorRole(:function_name)`, or `nothing`, which keeps the
colour of the text.

# Example

    TextMark(4, 8; text = ColorRole(:function_name))   # "main" in "int main() {"
"""
struct TextMark
    start::Int
    stop::Int
    text::Union{ThemeColor, Nothing}
end

TextMark(start::Integer, stop::Integer; text = nothing) = TextMark(Int(start), Int(stop), text)

"""
    MarkedText(; text = "", marks = TextMark[])

A string of any number of lines, and marks that colour ranges of it, such as
the names of a source file in the colours of their kinds.

Use it to show a text whose colours come from somewhere else than the text: a
language server, a parser of a filter, a list of errors. `text` is the string
that a person edits, with Enter, a paste of many lines and undo, as the string
of a file. `marks` is a vector of `TextMark`, held as one value, so a new set
of marks is one write; its cell can compute it (`set_cell_computation!`), so the
colours follow a change of what they come from. The computation must give a
final value: a provisional value that asks again, such as a background cell that
has no answer yet and whose demand no editor keeps, computes again at each read,
and the lines read the marks once for each line. `MarkedTextToText` draws it.

# Example

    MarkedText(text = "int main() {\\n    return 0;\\n}",
               marks = [TextMark(4, 8; text = ColorRole(:function_name))])

See also `compute_moved_text_marks`, which moves the marks of an old text to a
new one.
"""
@document struct MarkedText
    text::String = ""
    # `Any`, so the cell holds the vector as one value and not a list of cells.
    marks::Any = TextMark[]
end

# A marked text that a file read again replaces keeps its object and takes the new
# string, so its marks keep the cell that computes them, and they follow the new
# string as they follow an edit.
function replace_wrapped_document!(text::MarkedText, document::MarkedText)
    text.text = document.text
    text
end

"""
    compute_moved_text_marks(marks, old_text, new_text) -> Vector{TextMark}

The marks that were made for `old_text`, moved to `new_text`. The two texts
have a common head and a common tail, and the part between them changed. A
mark in the head stays, a mark in the tail moves by the difference of the
lengths, and a mark that touches the changed part goes.

Use it to show marks that come late, such as the answer of a server, on a text
that changed after the question: the colours of the text around a key stay.

# Example

    marks = [TextMark(0, 3; text = ColorRole(:keyword)), TextMark(8, 13; text = ColorRole(:variable))]
    compute_moved_text_marks(marks, "int x = count;", "int xy = count;")
    # [TextMark(0, 3, …), TextMark(9, 14, …)]
"""
function compute_moved_text_marks(marks::AbstractVector{TextMark}, old_text::AbstractString,
                                  new_text::AbstractString)
    old_text == new_text && return collect(TextMark, marks)
    old_length, new_length = length(old_text), length(new_text)
    head = _count_common_head(old_text, new_text)
    tail = _count_common_tail(old_text, new_text, min(old_length, new_length) - head)
    changed_stop = old_length - tail
    shift = new_length - old_length
    moved = TextMark[]
    for mark in marks
        if mark.stop <= head
            push!(moved, mark)
        elseif mark.start >= changed_stop
            push!(moved, TextMark(mark.start + shift, mark.stop + shift, mark.text))
        end
    end
    moved
end

# The count of the characters at the start of `a` and `b` that are the same.
function _count_common_head(a::AbstractString, b::AbstractString)
    count = 0
    i, j = firstindex(a), firstindex(b)
    while i <= ncodeunits(a) && j <= ncodeunits(b) && a[i] == b[j]
        count += 1
        i, j = nextind(a, i), nextind(b, j)
    end
    count
end

# The count of the characters at the end of `a` and `b` that are the same, at most
# `limit`, so that a head and a tail never share a character.
function _count_common_tail(a::AbstractString, b::AbstractString, limit::Int)
    count = 0
    i, j = lastindex(a), lastindex(b)
    while count < limit && i >= 1 && j >= 1 && a[i] == b[j]
        count += 1
        i, j = prevind(a, i), prevind(b, j)
    end
    count
end

# ── Span coordinates ──────────────────────────────────────────────────────
#
# A span's coordinate within a block is the path `[i, j]`: the j-th span of the
# `TextLine` at element i. A block holds only lines, so every span is in a line.
# The cursor, word-motion and editing helpers all walk these, as does
# `TextToGraphics`, which keys its coordinate table (`SegmentCoordinate.span_path`) by them.
const SpanPath = Vector{Int}

# The document a committed `text` insertion becomes. Without this the generic
# `make_insertion_document` fallback builds a bare `TextBlock()` — no spans, no
# selection — and the `@gestures TextBlock` character rules all decline for want of
# a `.elements[i].content{k}` caret, so the freshly inserted text takes no
# keystrokes. One empty span with the caret in it is the smallest typeable text.
#
# The span types (`TextString`, `TextSpacing`, `TextGraphics`) get
# no factory on purpose: each has a required field, so none is zero-arg
# constructible, and none is therefore a completion candidate. A factory would
# make them committable at a *top-level* insertion, where a lone span is the root
# document — and the text pipeline prints a `TextBlock`, not a bare span. Making
# spans insertable belongs with a caret-level "insert a span here" gesture.
@insertion TextBlock = @selected TextBlock(TextLine(TextString(""))) elements[1].elements[1].content{0}


# ── splice_value! methods for the text representations ──────────────
#
# These are the two non-string representations of `splice_value!` (declared in
# OperationModule). They fire when a replace reference resolves to a field
# whose *value* is a styled span or a flat span sequence — e.g. a SyntaxLeaf's
# `open`/`value`/`close` (each a TextString) or a BookParagraph's TextBlock
# content. When the target is itself a TextString edited by its `content` field,
# the value read from the field is a plain `String` and the generic
# AbstractString method handles it — no TextString-target method is needed.

# Field value is a styled span: splice its content in place (owner unchanged).
splice_value!(owner, field::Symbol, span::TextString, s::Int, e::Int, replacement::AbstractString) =
    (span.content = splice_string(span.content::AbstractString, s, e, replacement); span)

# Field value is a flat span sequence: the incoming `[s, e]` is a range of the
# flat caret space (`get_flat_offsets`), the space of `get_flat_string`. Locate
# the single `TextString` span the range falls inside and edit it; at the seam of
# two spans, the earlier one. Beside an inline image, the edit of
# `_make_image_edit` is made in place: a new run where no span holds an insertion,
# and a range of only images removed, or replaced by one run. An empty sequence
# grows a fresh span. Ranges that straddle two spans are left for a later
# multi-span editing pass.
function splice_value!(owner, field::Symbol, text::TextBlock, s::Int, e::Int, replacement::AbstractString)
    _is_line_edit(text, s, e, replacement) && (_splice_lines!(text, s, e, replacement); return text)
    infos = _text_span_infos(text)
    for (path, len) in infos
        base = get_flat_base(text, path)
        if s >= base && e <= base + len
            span = _span_at(text, path)
            span.content = splice_string(span.content::AbstractString, s - base, e - base, replacement)
            return text
        end
    end
    _splice_beside_image!(text, s, e, replacement) && return text
    isempty(infos) && push!(text.elements, TextString(replacement))
    text
end

# The in-place form of `_make_image_edit`. Answers whether the edit was one beside
# an image.
function _splice_beside_image!(text::TextBlock, s::Int, e::Int, replacement::AbstractString)
    if s == e
        isempty(replacement) && return false
        place = _find_flat_image_place(text, s)
        place === nothing && return false
        path, char = place
        insert!(_get_container(text, path), path[end] + char,
                _make_styled_run(replacement, _find_style_span(text, path)))
        return true
    end
    paths = _find_image_range(text, s, e)
    paths === nothing && return false
    container = _get_container(text, paths[1])
    run = isempty(replacement) ? nothing : _make_styled_run(replacement, _find_style_span(text, paths[1]))
    for _ in paths
        deleteat!(container, paths[1][end])
    end
    run === nothing || insert!(container, paths[1][end], run)
    true
end

# The element list that holds the span at `path`.
_get_container(text::TextBlock, path::SpanPath) = text.elements[path[1]].elements

# The span document at `path` (the caller has already established it is one).
_span_at(text::TextBlock, path::SpanPath) = text.elements[path[1]].elements[path[2]]

# ── read_gesture via reified @gestures: geometry-free text editing ───────
#
# The projection-independent half of the reader of the Text domain: a `@gestures`
# table on `TextBlock`, which the generic `read_bound_gesture` interpreter fires,
# so the table that fires is the one that the gesture help lists. It reads only the
# lines (`text.elements`) and the flat `text.selection`, never pixel geometry. The
# gestures that need the layout (visual up/down, plain Home/End, mouse clicks) are
# in `TextToGraphics`.
#
# Gestures match modifiers exactly: `KeyDown(:left;)`, with the `;` and no flag, is
# a plain Left, and Ctrl+Left and Alt+Left are other gestures. A gesture with no
# binding here propagates: Alt+arrow (a tree gesture), and Ctrl+Tab. The rule of
# typed text takes printable text only, so Ctrl+Return, which types `'\n'` with
# Ctrl, also propagates. Tab and Shift+Tab change the indentation of the lines, an
# edit of the lines that a producer of one line declines, as it declines a break,
# so there they keep the meaning of the bindings around the text. A plain Left or
# Right while a part is selected as a whole puts the caret at its start or its
# end, and declines for a part with no character; the motion of the caret reads
# `text.selection` for it.
@gestures TextBlock begin
    when(KeyPress(_, t), !any(iscntrl, t)) => "Insert character" => _text_insert(doc, t)
    KeyPress('\n';)        => "Break the line"       => _text_break(doc)
    KeyPress('\t';)        => "Indent"               => _text_indent(doc)
    KeyPress('\t'; shift)  => "Outdent"              => _text_outdent(doc)
    KeyDown(:period; ctrl) => "Toggle collapse"      => ToggleCollapseOperation()
    KeyDown(:backspace;)   => "Delete backward"      => _text_delete(doc, :backspace)
    KeyDown(:delete;)      => "Delete forward"       => _text_delete(doc, :delete)
    KeyDown(:backspace; ctrl) => "Delete a word backward" => _text_word_delete(doc, :backspace)
    KeyDown(:delete; ctrl)    => "Delete a word forward"  => _text_word_delete(doc, :delete)
    KeyDown(:home; ctrl)   => "Cursor to text start" => _text_jump(doc, :start)
    KeyDown(:end; ctrl)    => "Cursor to text end"   => _text_jump(doc, :end)
    KeyDown(:a; ctrl)      => "Select all"           => _text_select_all(doc)
    KeyDown(:left; ctrl)   => "Word left"            => _text_word_motion(doc, :left)
    KeyDown(:right; ctrl)  => "Word right"           => _text_word_motion(doc, :right)
    KeyDown(:left;)        => "Cursor left"          => _text_char_motion(doc, :left)
    KeyDown(:right;)       => "Cursor right"         => _text_char_motion(doc, :right)
    KeyDown(:left; shift)        => "Extend the selection left"         => _text_extend(doc, :left)
    KeyDown(:right; shift)       => "Extend the selection right"        => _text_extend(doc, :right)
    KeyDown(:left; ctrl, shift)  => "Extend the selection a word left"  => _text_extend(doc, :word_left)
    KeyDown(:right; ctrl, shift) => "Extend the selection a word right" => _text_extend(doc, :word_right)
    KeyDown(:home; ctrl, shift)  => "Extend the selection to the start" => _text_extend(doc, :start)
    KeyDown(:end; ctrl, shift)   => "Extend the selection to the end"   => _text_extend(doc, :end)
end

# ── Flat character-cursor helpers ─────────────────────────────────────────
#
# The text cursor is a single flat offset into the block's concatenated rendered
# stream (the `get_flat_offsets` / `get_flat_length` space, which counts
# TextSpacing, TextLine indentation and the break before a line). Every offset `0 … total` is a valid caret rest, so character motion is
# `± 1` clamped — no span bookkeeping and no boundary-duplicate skip: the *same*
# visual caret has exactly one representation regardless of travel direction, and
# a within-line span boundary collapses to a single offset while a line boundary
# stays a distinct pair separated by the break. These are geometry-free, so they
# live on the Text domain alongside `read_gesture`.

# Total flat length of the block — mirrors `get_flat_offsets`' accounting (the
# `+1` before every TextLine but the first is the implicit break).
function _text_flat_total(text::TextBlock)
    total = 0
    for (k, el) in enumerate(text.elements)
        k > 1 && (total += 1)   # the break before the line
        total += get_flat_length(el)
    end
    total
end

# The rendered character stream as a `Vector{Char}`, one entry per flat position
# (so `length` equals `_text_flat_total`). Used by word motion and edit
# classification; must stay in lockstep with `get_flat_length` / `_text_flat_total`.
function _flat_chars(text::TextBlock)
    chars = Char[]
    for (k, el) in enumerate(text.elements)
        k > 1 && push!(chars, '\n')   # the break before the line
        _push_flat_chars!(chars, el)
    end
    chars
end
_push_flat_chars!(chars, s::TextString) = append!(chars, collect(s.content::AbstractString))
_push_flat_chars!(chars, ::TextSpacing)  = push!(chars, ' ')
_push_flat_chars!(chars, ::TextGraphics) = push!(chars, OBJECT_REPLACEMENT_CHARACTER)
_push_flat_chars!(chars, ::TextDocument) = chars          # no position, as in get_flat_length
function _push_flat_chars!(chars, line::TextLine)
    for _ in 1:line.indentation
        push!(chars, ' ')
    end
    for span in line.elements
        _push_flat_chars!(chars, span)
    end
    chars
end

"""
    get_flat_string(text::TextBlock) -> String

The text as one string, one character for each position of the flat caret space
(`get_flat_offsets`): a break for the break before a `TextLine`, a space for a `TextSpacing` and for each column of indentation, and
U+FFFC for an inline image. An offset into the string is a flat offset.

Use it to read a text as one string, in which an offset is a flat offset.

# Example

    string_1 = get_flat_string(make_text_block("first line\\nsecond line"))

See also `make_text_block`.

For the assistant.
"""
function get_flat_string end

get_flat_string(text::TextBlock) = String(_flat_chars(text))

# The text of one line, its indentation included, with no break.
get_flat_string(line::TextLine) = String(_push_flat_chars!(Char[], line))
get_flat_string(text::ReferencedDocument) = get_flat_string(get_document(text))

# The flat text selection `(start, stop)` — from a flat `TextRangeReferenceStep` head,
# or a structural `.content{a:b}` caret canonicalised to its flat offsets — else
# `nothing` (no caret, or a whole-element `∅` / `TextSpanReferenceStep`).
# The path defaults to the block's own live selection. A caller that has to read a
# **dormant** one — the pale caret of a pane that does not have the focus — hands
# the stored path in, because the property answers `nothing` for a dormant
# selection by design.
_text_flat_selection(text::TextBlock) = _text_flat_selection(text, text.selection)
_text_flat_selection(text::TextBlock, selection) = _text_flat_selection(text, selection, nothing)
# `line_index` gives where the line of a structural caret starts (see
# `_find_flat_line`); with `nothing`, the offsets of the block do.
function _text_flat_selection(text::TextBlock, selection, line_index)
    sel = strip_reference_types(selection)
    if sel isa ConcreteReference && sel.head isa TextRangeReferenceStep && sel.tail isa EmptyReference
        return (sel.head.start, sel.head.stop)
    end
    # A position or a range right on the block is a place of its flat text, because
    # its elements are under the field `elements`. A document whose field holds the
    # block hands a caret down so: `.label{k}` of the document is `{k}` of the block.
    if sel isa ConcreteReference && sel.head isa RangeReferenceStep && sel.tail isa EmptyReference
        return (sel.head.start, sel.head.stop)
    end
    # A structural `.elements[i].content{a:b}` caret — e.g. the one a value edit's
    # `evaluate_operation` leaves behind, before a re-projection re-flattens it —
    # denotes a flat range too. Canonicalise it so the flat readers (motion, edit)
    # can act on it and re-emit the caret in the canonical flat form. Whole-element
    # `∅` / `TextSpanReferenceStep` selections are not `.content` ranges, so they still
    # return nothing here and keep declining (the syntax layer tree-navigates them).
    rng = _text_selection_range(text, selection)
    rng === nothing && return nothing
    path, a, b = rng
    base = line_index === nothing ? get_flat_base(text, path) : get_flat_base(text, path, line_index)
    base === nothing ? nothing : (base + a, base + b)
end

# The selection reference for a flat caret / range, rooted at the TextBlock.
# Emitted plain; `set_selection!` canonicalises (adds the folded checkpoints).
make_flat_caret_reference(pos::Int) =
    ConcreteReference(TextRangeReferenceStep(pos, pos), EmptyReference())

"""
    make_flat_range_reference(start, stop; direction = :forward) -> Reference

The selection reference for the flat character range `start..stop` of a
`TextBlock`, with `start <= stop`. `direction` is the end that moves, `:forward`
for `stop` and `:backward` for `start`. `start == stop` is the caret of
[`make_flat_caret_reference`](@ref), which is always forward.
"""
make_flat_range_reference(start::Int, stop::Int; direction::Symbol = :forward) =
    ConcreteReference(TextRangeReferenceStep(start, stop, start == stop ? :forward : direction),
                      EmptyReference())

"""
    get_flat_caret(block, ref, line_index = nothing) -> Int | nothing

The flat caret offset a selection reference denotes over `block`, resolved from
**either** representation a text caret takes: the flat `TextRangeReferenceStep{k}` form
(the domain's canonical caret) or the structural `.elements[i].content{k}` form (the
caret a *lowered* `ReplaceStringRangeOperation` leaves behind after a character edit).
`nothing` for a range, a whole-element `∅` / `TextSpanReferenceStep` selection, or any
non-caret shape.

The text→text decorators (`WordWrapping`, `LineNumbering`, `FilteredTextToText`,
`HighlightedTextToText`, `SelectionInverting`) forward-map the cursor through this, so the
caret renders no matter which representation the last operation left on the block —
without it, a structural caret maps to nothing and the cursor disappears after an edit.

A stage that keeps the places of the lines of `block` passes them as `line_index`, so
the flat base of a structural caret reads its line and not every line before it.
"""
function get_flat_caret(block::TextBlock, ref, line_index = nothing)
    sel = strip_reference_types(ref)
    if sel isa ConcreteReference && sel.head isa TextRangeReferenceStep && sel.tail isa EmptyReference
        return sel.head.start == sel.head.stop ? sel.head.start::Int : nothing
    end
    rng = _parse_selection_range(sel)
    rng === nothing && return nothing
    path, a, b = rng
    a == b || return nothing                       # a range has no single caret offset
    base = line_index === nothing ? get_flat_base(block, path) : get_flat_base(block, path, line_index)
    base === nothing ? nothing : base + a
end

"""
    get_flat_range(block, ref) -> (start, stop) | nothing

The flat range that a reference denotes over `block`, from either form of a place
in a text: the flat `TextRangeReferenceStep{s:e}` form, or the structural
`….content{s:e}` form that an edit leaves behind. A caret is the empty range
`(k, k)`. `nothing` for a whole-element `∅` or `TextSpanReferenceStep` selection,
or any other shape.

A projection that gives a text of one line maps a place backward through this and
[`get_flat_caret`](@ref), so it does not name the steps of the shape of a text.
"""
get_flat_range(block::TextBlock, ref) = _text_flat_selection(block, ref)

# The flat caret resolved to a `(span, char)` pair for the renderer / line-motion
# geometry, or `nothing` when there is no caret or the caret falls in a break /
# indentation gap with no owning span. The caret of a range is its moving end. The
# span is a text run, or an inline image with char 0 before it and char 1 after it
# (`_find_flat_place`). `get_flat_base` supplies the span's flat base.
get_flat_cursor_coordinate(text::TextBlock) = get_flat_cursor_coordinate(text, text.selection)
# The span and the character a flat offset lands on, in the shape of
# `get_flat_cursor_coordinate`, or `nothing` on a break or gap.
function _text_flat_span(text::TextBlock, flat::Int, line_index = get_flat_offsets(text))
    loc = _find_flat_place(text, flat, line_index)
    loc === nothing ? nothing : (span = loc[1], char = loc[2])
end

function get_flat_cursor_coordinate(text::TextBlock, selection, line_index = get_flat_offsets(text))
    ends = _find_text_selection_ends(text, selection, line_index)
    ends === nothing ? nothing : _text_flat_span(text, ends.moving, line_index)
end

# The two ends of the flat text selection: the `anchor` that stays and the end that
# moves, which the direction of the selection names. A caret is both. `nothing`
# where `_text_flat_selection` has no flat selection. `line_index` gives the flat
# base of a structural caret (see `_find_flat_line`).
function _find_text_selection_ends(text::TextBlock, selection, line_index = nothing)
    pair = _text_flat_selection(text, selection, line_index)
    pair === nothing && return nothing
    get_range_direction(strip_reference_types(selection)) === :backward ?
        (anchor = pair[2], moving = pair[1]) : (anchor = pair[1], moving = pair[2])
end

# The flat selection from the end that stays to the end that moves, in either order.
_make_flat_selection_reference(anchor::Int, moving::Int) =
    moving < anchor ? make_flat_range_reference(moving, anchor; direction = :backward) :
                      make_flat_range_reference(anchor, moving)

# The flat range of the word at the caret `flat` of `text`, as a double click
# selects it: the run of characters of one class (word characters, separators, or
# one inline image) that holds the character after the caret, or the one before it
# at the end of a line or of the text. `nothing` for an empty text.
function _find_flat_word_range(text::TextBlock, flat::Int)
    chars = _flat_chars(text)
    n = length(chars)
    n == 0 && return nothing
    k = (flat < n && chars[flat + 1] != '\n') || flat == 0 ? flat + 1 : flat
    class = _get_char_class(chars[k])
    class === :image && return (k - 1, k)
    s, e = k, k
    while s > 1 && _get_char_class(chars[s - 1]) === class; s -= 1; end
    while e < n && _get_char_class(chars[e + 1]) === class; e += 1; end
    (s - 1, e)
end

# The flat range of the line that holds the caret `flat` of `text`, without its
# break, as a triple click selects it. `nothing` when no line holds the caret.
function _find_flat_line_range(text::TextBlock, flat::Int)
    offsets = get_flat_offsets(text)
    line = findlast(start -> start <= flat, offsets)
    line === nothing && return nothing
    (offsets[line], offsets[line] + get_flat_length(text.elements[line]))
end

# The class of a character for a double click: a word character, an inline image,
# a line break, or a separator.
_get_char_class(c) = _is_word_char(c) ? :word : _is_image_char(c) ? :image : c == '\n' ? :break : :separator

# Standard editor word class: letters, digits, and underscore are "word" chars;
# an inline image is a word of its own; everything else (including breaks and
# spacing) is a separator.
_is_word_char(c) = isletter(c) || isdigit(c) || c == '_'
_is_image_char(c) = c == OBJECT_REPLACEMENT_CHARACTER
_is_separator_char(c) = !_is_word_char(c) && !_is_image_char(c)

# Ctrl+Right: from flat `f`, skip the current word run (or the one image) then the
# separator run → next word start. `chars` is the flat stream (`chars[f+1]` is
# the char right of caret `f`); `n == length(chars)`.
function _word_right_flat(chars, f::Int, n::Int)
    if f < n && _is_image_char(chars[f + 1])
        f += 1
    else
        while f < n && _is_word_char(chars[f + 1]); f += 1; end
    end
    while f < n && _is_separator_char(chars[f + 1]); f += 1; end
    f
end

# Ctrl+Left: skip the separator run then the word run, or the one image
# (`chars[f]` is the char left of caret `f`).
function _word_left_flat(chars, f::Int)
    while f > 0 && _is_separator_char(chars[f]); f -= 1; end
    if f > 0 && _is_image_char(chars[f])
        f -= 1
    else
        while f > 0 && _is_word_char(chars[f]); f -= 1; end
    end
    f
end

# ── Reified-gesture operations ────────────────────────────────────────────
#
# Each builds the Operation for one `@gestures TextBlock` rule from the document
# and its selection (the gesture's modifiers are matched in the pattern, so these
# take no event). They return `nothing` to decline — e.g. when the selection is
# not a character cursor — so the gesture keeps propagating inward.

# The (path, content-length) of every TextString span, in document order — the
# span layout the cursor/word helpers walk.
function _text_span_infos(text::TextBlock)
    infos = Tuple{SpanPath,Int}[]
    for (i, line) in enumerate(text.elements)
        for (j, span) in enumerate(line.elements)
            span isa TextString || continue
            push!(infos, ([i, j], length(span.content::AbstractString)))
        end
    end
    infos
end

# The key helpers below read the caret `selection` over the lines of `text`: the
# caret of the block itself, or the caret of a view of it (`TextView.jl`).

# Insert (replace the selected flat range with) `str` at the text cursor. Produces
# a `ReplaceTextRangeOperation` in the flat coordinate; it is lowered to a
# span/domain edit as it threads up the projection chain.
function _text_insert(text::TextBlock, str::AbstractString, selection = text.selection)
    sel = _text_flat_selection(text, selection)
    sel === nothing && return nothing
    ReplaceTextRangeOperation(make_flat_range_reference(sel[1], sel[2]), str)
end

# Enter: a break at the cursor. A projection that gives a value of one line
# declines the break when it maps the edit back, so the key goes on to the bindings
# around the text, such as the one that makes the value of a type-in.
_text_break(text::TextBlock, selection = text.selection) = _text_insert(text, "\n", selection)

# Backspace / Delete: the flat range to remove. A non-empty selection is deleted;
# a caret removes the char before it (backspace) / after it (delete), clamped at
# the ends. At the start of the text of a line (backspace) or at its end (delete) it
# removes the break and the indentation of the lower line, so the two lines join.
function _text_delete(text::TextBlock, key::Symbol, selection = text.selection)
    sel = _text_flat_selection(text, selection)
    sel === nothing && return nothing
    s, e = sel
    rng = s != e ? (s, e) :
          something(_find_line_join_range(text, s, key), _find_char_range(text, s, key), Some(nothing))
    rng === nothing && return nothing
    ReplaceTextRangeOperation(make_flat_range_reference(rng[1], rng[2]), "")
end

# The character before the caret `c` (`:backspace`) or after it (`:delete`), or
# `nothing` at the end of the text in that direction.
_find_char_range(text::TextBlock, c::Int, key::Symbol) =
    key === :backspace ? (c > 0 ? (c - 1, c) : nothing) :
                         (c < _text_flat_total(text) ? (c, c + 1) : nothing)

# The flat range that joins two lines when the caret `c` stands at the start of the
# text of a line (`:backspace`) or at its end (`:delete`): the break between them
# and the indentation of the lower line, which no edit owns. `nothing` when the
# caret stands elsewhere.
function _find_line_join_range(text::TextBlock, c::Int, key::Symbol)
    elements = collect(text.elements)
    offsets = get_flat_offsets(text)
    for (k, line) in enumerate(elements)
        line isa TextLine || continue
        start = offsets[k]
        if key === :backspace && k > 1 && elements[k - 1] isa TextLine && c == start + line.indentation
            return (start - 1, c)
        elseif key === :delete && k < length(elements) && elements[k + 1] isa TextLine &&
               c == start + get_flat_length(line)
            return (c, offsets[k + 1] + elements[k + 1].indentation)
        end
    end
    nothing
end

# Ctrl+Backspace / Ctrl+Delete: the flat range to remove. A non-empty selection is
# removed as it is. At the start of the text of a line or at its end, the two lines
# join, as Backspace and Delete join them. Else the key removes the word of
# `_find_word_range`, and where there is no word to remove, the character that
# Backspace or Delete removes.
function _text_word_delete(text::TextBlock, key::Symbol, selection = text.selection)
    sel = _text_flat_selection(text, selection)
    sel === nothing && return nothing
    s, e = sel
    rng = s != e ? (s, e) :
          something(_find_line_join_range(text, s, key), _find_word_range(text, s, key),
                    _find_char_range(text, s, key), Some(nothing))
    rng === nothing && return nothing
    ReplaceTextRangeOperation(make_flat_range_reference(rng[1], rng[2]), "")
end

# The range from the caret `c` to where Ctrl+Left (`:backspace`) or Ctrl+Right
# (`:delete`) moves it, inside the line of the caret: it stops at the start of the
# text of the line and at the end of the line. It also stops at the edge of an
# image that is nearest to the caret, and an image alone is one word, because an
# edit of text and an image does nothing. `nothing` when the range is empty.
function _find_word_range(text::TextBlock, c::Int, key::Symbol)
    offsets = get_flat_offsets(text)
    k = findlast(start -> start <= c, offsets)
    k === nothing && return nothing
    line = text.elements[k]
    chars = _flat_chars(text)
    if key === :backspace
        text_start = offsets[k] + (line isa TextLine ? line.indentation : 0)
        c > text_start || return nothing
        start = max(_word_left_flat(chars, c), text_start)
        image = findlast(_is_image_char, view(chars, (start + 1):c))
        image === nothing || (start = start + image == c ? c - 1 : start + image)
        (start, c)
    else
        stop = min(_word_right_flat(chars, c, length(chars)), offsets[k] + get_flat_length(line))
        c < stop || return nothing
        image = findfirst(_is_image_char, view(chars, (c + 1):stop))
        image === nothing || (stop = image == 1 ? c + 1 : c + image - 1)
        (c, stop)
    end
end

# Ctrl+Home / Ctrl+End: caret to flat offset 0 / the total flat length.
function _text_jump(text::TextBlock, where::Symbol)
    ReplaceSelectionOperation(make_flat_caret_reference(where === :start ? 0 : _text_flat_total(text)))
end

# Ctrl+A: the whole text, with the moving end at its end. A stage that can not
# carry the range back, as a syntax view, declines it, and the key goes on to the
# table of its input. A lazy list of lines can be endless, so the key goes on.
function _text_select_all(text::TextBlock)
    text.elements isa ListNode && return nothing
    ReplaceSelectionOperation(make_flat_range_reference(0, _text_flat_total(text)))
end

# The width of a stop of Tab, in columns.
const _TAB_STOP_WIDTH = 4

# The lines of the range `start:stop` of `text`, as `(index, place)` with the flat
# offset where the text of the line starts, past its indentation: from the line of
# `start` to the line of `stop`, without the last line when the range ends at the
# start of its text. `nothing` when an element of the range is no `TextLine`.
function _find_selected_lines(text::TextBlock, start::Int, stop::Int)
    offsets = get_flat_offsets(text)
    first_line = findlast(<=(start), offsets)
    last_line = findlast(<=(stop), offsets)
    (first_line === nothing || last_line === nothing) && return nothing
    lines = Tuple{Int,Int}[]
    for k in first_line:last_line
        line = text.elements[k]
        line isa TextLine || return nothing
        push!(lines, (k, offsets[k] + line.indentation))
    end
    length(lines) > 1 && stop == lines[end][2] && pop!(lines)
    lines
end

# Tab. With a caret, or a range in one line, spaces from the start of the range up
# to the next stop replace the range. With a range over more than one line, each
# line of the range takes the spaces of one stop at the start of its text, and the
# range stays on the lines. Each edit is marked as a change of the indentation.
function _text_indent(text::TextBlock, selection = text.selection)
    text.elements isa ListNode && return nothing
    ends = _find_text_selection_ends(text, selection)
    ends === nothing && return nothing
    start, stop = minmax(ends.anchor, ends.moving)
    line_range = _find_flat_line_range(text, start)
    line_range === nothing && return nothing
    if stop <= line_range[2]
        spaces = " "^(_TAB_STOP_WIDTH - (start - line_range[1]) % _TAB_STOP_WIDTH)
        return ReplaceTextRangeOperation(make_flat_range_reference(start, stop), spaces; changes_indentation = true)
    end
    lines = _find_selected_lines(text, start, stop)
    lines === nothing && return nothing
    spaces = " "^_TAB_STOP_WIDTH
    move(p) = p + _TAB_STOP_WIDTH * count(line -> line[2] <= p, lines)
    edits = Any[ReplaceTextRangeOperation(make_flat_range_reference(place, place), spaces; changes_indentation = true)
                for (_, place) in Iterators.reverse(lines)]
    CompoundOperation(Any[edits...,
        ReplaceSelectionOperation(_make_flat_selection_reference(move(ends.anchor), move(ends.moving)))])
end

# Shift+Tab: the spaces of up to one stop go from the start of the text of the line
# of the caret, or of each line of the range, and the selection keeps its place in
# the text. Each edit is marked as a change of the indentation. With no space to
# remove, the key goes on.
function _text_outdent(text::TextBlock, selection = text.selection)
    text.elements isa ListNode && return nothing
    ends = _find_text_selection_ends(text, selection)
    ends === nothing && return nothing
    lines = _find_selected_lines(text, minmax(ends.anchor, ends.moving)...)
    lines === nothing && return nothing
    removals = Tuple{Int,Int}[]
    for (k, place) in lines
        line = text.elements[k]
        characters = _push_flat_chars!(Char[], line)
        spaces = 0
        while spaces < _TAB_STOP_WIDTH && line.indentation + spaces < length(characters) &&
              characters[line.indentation + spaces + 1] == ' '
            spaces += 1
        end
        spaces > 0 && push!(removals, (place, place + spaces))
    end
    isempty(removals) && return nothing
    move(p) = p - sum((min(p, stop) - start for (start, stop) in removals if start < p); init = 0)
    edits = Any[ReplaceTextRangeOperation(make_flat_range_reference(start, stop), ""; changes_indentation = true)
                for (start, stop) in Iterators.reverse(removals)]
    CompoundOperation(Any[edits...,
        ReplaceSelectionOperation(_make_flat_selection_reference(move(ends.anchor), move(ends.moving)))])
end

# Ctrl+Left / Ctrl+Right: word-wise cursor motion over the flat stream. Acts on
# the near end of the selection (left end for :left, right end for :right).
function _text_word_motion(text::TextBlock, direction::Symbol, selection = text.selection)
    sel = _text_flat_selection(text, selection)
    sel === nothing && return nothing
    chars = _flat_chars(text)
    newf = direction === :left ?
        _word_left_flat(chars, sel[1]) :
        _word_right_flat(chars, sel[2], length(chars))
    ReplaceSelectionOperation(make_flat_caret_reference(newf))
end

# Left / Right: per-character cursor motion, `± 1` clamped in the flat stream. A
# range collapses to its near end, and so does a part selected as a whole: the
# caret goes to its start or its end. A whole part with no character declines, so
# the syntax layer moves to the part beside it.
function _text_char_motion(text::TextBlock, direction::Symbol, selection = text.selection)
    whole = _find_whole_flat_range(selection, text)
    if whole !== nothing
        (s, e) = whole
        s == e && return nothing
        return ReplaceSelectionOperation(make_flat_caret_reference(direction === :left ? s : e))
    end
    is_structural_selection(selection) && return nothing
    sel = _text_flat_selection(text, selection)
    sel === nothing && return nothing
    s, e = sel
    newf = if s == e
        direction === :left ? max(0, s - 1) : min(_text_flat_total(text), s + 1)
    else
        direction === :left ? s : e     # collapse the range to its near end
    end
    ReplaceSelectionOperation(make_flat_caret_reference(newf))
end

# The flat range of a part of `text` that `selection` names as a whole: the whole
# block (`∅`) or an element (`TextSpanReferenceStep(a, b)`); `nothing` for any
# other selection.
_find_whole_flat_range(::EmptyReference, text::TextBlock) = (0, _text_flat_total(text))
_find_whole_flat_range(selection::ConcreteReference, ::TextBlock) =
    selection.head isa TextSpanReferenceStep && selection.tail isa EmptyReference ?
    (selection.head.start, selection.head.stop) : nothing
_find_whole_flat_range(_, ::TextBlock) = nothing

# Shift and a motion key: move the moving end of the selection and keep its
# anchor. When the moving end passes the anchor, the direction of the range turns.
# From a caret, the key's direction makes the range. Declines when a whole element
# is selected, as the plain motion does.
function _text_extend(text::TextBlock, motion::Symbol, selection = text.selection)
    is_structural_selection(selection) && return nothing
    ends = _find_text_selection_ends(text, selection)
    ends === nothing && return nothing
    anchor, moving = ends
    total = _text_flat_total(text)
    moving = if motion === :left
        max(0, moving - 1)
    elseif motion === :right
        min(total, moving + 1)
    elseif motion === :word_left
        _word_left_flat(_flat_chars(text), moving)
    elseif motion === :word_right
        _word_right_flat(_flat_chars(text), moving, total)
    elseif motion === :start
        0
    else  # :end
        total
    end
    ReplaceSelectionOperation(_make_flat_selection_reference(anchor, moving))
end

# The span at `path`'s content when it is a TextString; nothing otherwise.
function _span_content(text::TextBlock, path::SpanPath)
    length(path) == 2 || return nothing
    elements = text.elements
    i = path[1]
    (i < 1 || i > length(elements)) && return nothing
    el = elements[i]
    el isa TextLine || return nothing
    spans = el.elements
    j = path[2]
    (j < 1 || j > length(spans)) && return nothing
    span = spans[j]
    span isa TextString || return nothing
    span.content::AbstractString
end

# Parse `text.selection[]` into (path, char_start, char_stop) when it matches
# `.elements[i].elements[j].content[s:e]`, else return nothing. Selections are canonical at rest; the node types are
# stripped (this parser extracts only integer span/char offsets) before the raw
# structural walk.
_text_selection_range(text::TextBlock) = _text_selection_range(text, text.selection)
_text_selection_range(::TextBlock, selection) = _parse_selection_range(strip_reference_types(selection))

# The structural-caret parser, over an already-stripped reference. `get_flat_caret`
# reuses it so a decorator can resolve either caret form from a raw reference, not just
# from a block's own `.selection`.
function _parse_selection_range(sel)
    sel isa ConcreteReference || return nothing
    h1 = sel.head
    (h1 isa FieldReferenceStep && h1.name == "elements") || return nothing
    t1 = sel.tail
    t1 isa ConcreteReference || return nothing
    h2 = t1.head
    h2 isa RangeReferenceStep || return nothing
    rest = t1.tail
    # The hop into the line: `.elements[j]` again before `.content`.
    (rest isa ConcreteReference && rest.head isa FieldReferenceStep &&
     rest.head.name == "elements") || return nothing
    inner = rest.tail
    (inner isa ConcreteReference && inner.head isa RangeReferenceStep) || return nothing
    path = Int[h2.start + 1, inner.head.start + 1]
    rest = inner.tail
    rest isa ConcreteReference || return nothing
    (rest.head isa FieldReferenceStep && rest.head.name == "content") || return nothing
    t3 = rest.tail
    t3 isa ConcreteReference || return nothing
    h4 = t3.head
    h4 isa RangeReferenceStep || return nothing
    (path, h4.start::Int, h4.stop::Int)
end

_text_replace_path(path::SpanPath, char_start::Int, char_stop::Int) =
    _elements_prefix(path,
        ConcreteReference(FieldReferenceStep("content"),
            ConcreteReference(RangeReferenceStep(char_start, char_stop), EmptyReference())))

# `.elements[i]` (— `.elements[j]`) in front of `tail`, one `elements` hop per
# index in `path`.
function _elements_prefix(path::SpanPath, tail)
    ref = tail
    for i in reverse(path)
        ref = ConcreteReference(FieldReferenceStep("elements"),
                  ConcreteReference(RangeReferenceStep(i - 1, i), ref))
    end
    ref
end

# ── Decorators of a block of lines ────────────────────────────────────────────
#
# A decorator that splits or restyles the spans of a line, and inserts no
# character, keeps every flat offset. It records, for each line that it splits, the
# segments of the spans of that line, whose indices count in the line; a line that
# it does not split is the same object.

# A line with every field of `line` but the spans, which are `spans`.
_make_line_with_spans(line::TextLine, spans::Vector) =
    TextLine(CellVector(Cell[Cell(span) for span in spans]), getfield(line, :indentation),
             getfield(line, :gutter), getfield(line, :fold), getfield(line, :soft_breaks),
             getfield(line, :wraps), getfield(line, :selection), getfield(line, :mouse_target))

# A path on a block of lines, mapped through the segments of its line: forward from
# the input to the output, or backward. A caret, a range, a box and `∅` keep their
# flat offsets, and a path into a line that is not split is the same in both.
function _map_line_path(segs, reference, forward::Bool)
    parsed = _parse_line_span_path(reference)
    parsed === nothing && return reference
    i, j, tail = parsed
    k = findfirst(entry -> first(entry) == i, segs)
    k === nothing && return reference
    char = tail === nothing ? nothing : tail[1]
    for seg in last(segs[k])
        index, start = forward ? (seg.in_span, seg.in_char_start) : (seg.out_index, 0)
        index == j || continue
        if forward
            char === nothing || start <= char <= start + seg.length || continue
            return _make_line_span_path(i, seg.out_index, char === nothing ? nothing : char - start, tail)
        end
        return _make_line_span_path(i, seg.in_span, char === nothing ? nothing : char + seg.in_char_start, tail)
    end
    nothing
end

# `.elements[i].elements[j]` followed by nothing, or by `.content{a:b}`: `(i, j,
# nothing)` or `(i, j, (a, b))`; `nothing` for any other path.
function _parse_line_span_path(reference)
    r = strip_reference_types(reference)
    steps = r isa ConcreteReference ? collect(get_reference_steps(r)) : Any[]
    (length(steps) in (4, 6) && steps[1] isa FieldReferenceStep && steps[1].name == "elements" &&
     steps[2] isa RangeReferenceStep && steps[3] isa FieldReferenceStep &&
     steps[3].name == "elements" && steps[4] isa RangeReferenceStep) || return nothing
    i, j = steps[2].stop, steps[4].stop
    length(steps) == 4 && return (i, j, nothing)
    (steps[5] isa FieldReferenceStep && steps[5].name == "content" && steps[6] isa RangeReferenceStep) ||
        return nothing
    (i, j, (steps[6].start::Int, steps[6].stop::Int))
end

# The path of span `j` of line `i`, with the characters `a:b` of `tail` moved by
# `char - a` when `char` is given.
function _make_line_span_path(i::Int, j::Int, char, tail)
    tail === nothing && return _elements_prefix(Int[i, j], EmptyReference())
    a, b = tail
    _text_replace_path(Int[i, j], char, char + b - a)
end


# ── Clipboard support ──────────────────────────────────────────────────────────
# Public helpers used by the clipboard projection's text branch
# (`ClipboardSliceToAnyProjection` in text mode); see
# `plan/done/clipboard-os-bridge-and-run-example-wrapper.md`.

"""
    get_selection_substring(text::TextBlock) -> Union{String,Nothing}

The substring currently selected within a single span, or `nothing` when the
selection is an empty caret, spans no characters, or is not a single-span character
range. Used by the clipboard to copy / cut text.
"""
function get_selection_substring(text::TextBlock)
    rng = _text_selection_range(text)
    rng === nothing && return nothing
    path, a, b = rng
    a == b && return nothing                         # empty caret — nothing to copy
    content = _span_content(text, path)
    content === nothing && return nothing
    chars = collect(content)
    (a < 0 || b > length(chars) || a > b) && return nothing
    String(chars[a + 1:b])
end

"""
    make_text_insert_operation(text::TextBlock, str) -> Union{Operation,Nothing}

The `ReplaceStringRangeOperation` that inserts `str` at the text cursor, replacing
any selected range. Beside an inline image, where no text run holds the caret, it
is the element write that starts a new run there, with the caret after it. `nothing`
when the selection is not a character cursor/range (or the range crosses a span
boundary). The caret advances past the inserted text automatically on evaluation. Used by the clipboard to paste text — the flat edit is
lowered to the structural single-span form here so the clipboard stays unchanged.
"""
function make_text_insert_operation(text::TextBlock, str::AbstractString)
    op = _text_insert(text, str)
    op === nothing ? nothing : _lower_unless_line_edit(text, op)
end

# A whole-element selection projects to `∅` (the root element), a
# `TextSpanReferenceStep` bounding box, or a `TextColumnReferenceStep` column box; all
# three mean "structural mode" at this layer — a character cursor they are not,
# so char motion declines and the syntax layer tree-navigates / block-edits them.
function is_structural_selection(sel)
    sel = sel
    sel isa EmptyReference ||
        (sel isa ConcreteReference &&
         (sel.head isa TextSpanReferenceStep || sel.head isa TextColumnReferenceStep))
end

# ── set_cell_computation! delegation ────────────────────────────────────────────

set_cell_computation!(s::TextString, f::Function) = (set_cell_computation!(getfield(s, :content), f); s)
set_cell_computation!(st::TextBlock, f::Function) = (set_cell_computation!(getfield(st.elements, :elements), () -> Cell[Cell(x) for x in f()]); st)

# ── Selection → flat character range ───────────────────────────────
#
# Shared helper: resolve a TextBlock's selection to a flat half-open char range
# over the concatenated rendered stream. The console backend and the
# `SelectionInverting` projection both consume this single source of truth (the
# graphics pipeline computes its cursor rect from span-local offsets instead).

# The flat length a span contributes to the rendered character stream, matching
# how the selection's offsets are counted: TextString → its content length,
# TextSpacing / TextGraphics → 1, anything else → 0. An inline image
# is one position, so the caret before it and the caret after it differ.
#
# A `TextLine` contributes its indentation (which the renderers emit as leading
# spaces, so it occupies characters even though no span holds it) plus its spans'
# lengths — but *not* the break it implies: that sits between elements, so the
# container adds it (see `get_flat_offsets`) and a line-structured block gets
# `n-1` breaks for `n` lines rather than a phantom trailing one.
#
# A `TextBlock` contributes its whole flat length, breaks included: a block that a
# document holds in a field, such as the value of a syntax leaf.
get_flat_length(span::TextString) = length(span.content::AbstractString)
get_flat_length(::TextSpacing) = 1
get_flat_length(::TextGraphics) = 1
get_flat_length(line::TextLine) =
    line.indentation + sum(get_flat_length(s) for s in line.elements; init = 0)
get_flat_length(text::TextBlock) = _text_flat_total(text)
get_flat_length(::TextDocument) = 0

"""
    get_flat_offsets(text::TextBlock) -> Vector{Int}

The flat character offset each element starts at (0-based), and — as the vector's
`end + 1` entry would be — the block's total flat length. Every `TextLine` but a
leading one is preceded by its implicit break, which is where the `+1` enters;
for a block of plain spans this is just the running sum of `get_flat_length`.

The one place the implicit break is materialized. Anything mapping the flat
character stream back to elements (the console backend, `SelectionInverting`)
must count offsets through this rather than summing `get_flat_length` itself.
"""
function get_flat_offsets(text::TextBlock)
    offsets = Int[]
    pos = 0
    for (k, element) in enumerate(text.elements)
        k > 1 && (pos += 1)   # the break before this line
        push!(offsets, pos)
        pos += get_flat_length(element)
    end
    offsets
end

# An index of the flat offsets where the elements of a block start: the offsets
# themselves (`get_flat_offsets`), which a lookup searches by halves, or the places
# that a printer keeps of the lines that it lays out, such as those of
# `TextToGraphics`, which a lookup reads in log2 of the count of lines. A lookup of
# a flat place that takes an index reads only the line of the place.
#
# `_find_flat_line(index, flat)` answers `(i, start)`: the last element `i` that
# starts at or before `flat`, and the flat offset `start` where it starts, or
# `nothing` before the first element. `_get_flat_line_start(index, i)` answers
# where element `i` starts.
function _find_flat_line(offsets::Vector{Int}, flat::Int)
    i = searchsortedlast(offsets, flat)
    i < 1 ? nothing : (i, offsets[i])
end

_get_flat_line_start(offsets::Vector{Int}, i::Int) = offsets[i]

# An index of the lines of a block from the sums of aligned blocks of the flat
# length of each line with the break after it (`PlaceBlocks`), as a stage keeps it
# of the lines that it maps; `count()` is the count of the lines.
struct _LineSums
    lengths::PlaceBlocks{Int}
    count::Function
end

function _find_flat_line(index::_LineSums, flat::Int)
    count = index.count()
    (flat < 0 || count == 0) && return nothing
    find_place_at(index.lengths, flat, count)
end

_get_flat_line_start(index::_LineSums, i::Int) = get_total_before(index.lengths, i)

# The `TextLine` that holds the flat offset `flat` by `line_index`, as
# `(i, line, start)`: its index, the line, and the flat offset where its first span
# starts, past its indentation. `nothing` before the first element, or when the
# element there is no line.
function _find_flat_text_line(text::TextBlock, flat::Int, line_index)
    found = _find_flat_line(line_index, flat)
    found === nothing && return nothing
    i, start = found
    i <= length(text.elements) || return nothing
    line = text.elements[i]
    line isa TextLine || return nothing
    (i, line, start + line.indentation)
end

"""
    get_flat_selection(text::TextBlock) -> (start, stop, is_cursor) or nothing

Resolve `text`'s selection to a flat half-open char range `(start, stop)` over
the concatenated stream (0-based), plus an `is_cursor` flag (a zero-width caret).
Returns `nothing` when there is no renderable selection.

Two shapes occur, both with 0-based offsets:
  • whole-element: top-level `TextSpanReferenceStep(a, b)`, an already-flat
    character range over the concatenated text;
  • text cursor: `.elements[i].content{a:b}`, or `.elements[i].elements[j].content{a:b}`
    inside a line — add the span's base offset.
"""
function get_flat_selection(text::TextBlock)
    # Selections are canonical at rest: each node records its type. The range
    # parser strips the types, and the rectangular shape is read raw.
    sel = text.selection
    sel isa ConcreteReference || return nothing
    h = sel.head
    if h isa TextRangeReferenceStep && sel.tail isa EmptyReference
        return (h.start, h.stop, h.start == h.stop)
    end
    if h isa TextSpanReferenceStep && sel.tail isa EmptyReference
        return (h.start, h.stop, h.start == h.stop)
    end
    rng = _text_selection_range(text)
    rng === nothing && return nothing
    path, a, b = rng
    base = get_flat_base(text, path)
    base === nothing && return nothing
    (base + a, base + b, a == b)
end

# The flat offset the span at `path` starts at, or nothing when the path does not
# land on a span. `line_index` gives where its line starts (see `_find_flat_line`).
function get_flat_base(text::TextBlock, path::SpanPath, line_index = get_flat_offsets(text))
    length(path) == 2 || return nothing
    i = path[1]
    (1 <= i <= length(text.elements)) || return nothing
    line = text.elements[i]
    line isa TextLine || return nothing
    spans = line.elements
    j = path[2]
    (1 <= j <= length(spans)) || return nothing
    base = _get_flat_line_start(line_index, i) + line.indentation   # the leading spaces the renderers emit
    for k in 1:(j - 1)
        base += get_flat_length(spans[k])
    end
    base
end

# A decorator that adds or drops whole elements moves the flat offsets after the
# change. Its table is then a list of runs `(from, to, length)`, in the order of
# both blocks: the offsets `from … from + length` of one block are the offsets
# `to … to + length` of the other. An added element lies between two runs, and a
# dropped one is in no run.

# The runs that carry the offsets of `from_block` to `to_block`, one for each
# entry `(from_element, from_char, to_element, length)`: the run starts at
# `from_char` of the one element and at the start of the other. An element that
# the flat stream counts as zero is a run of length zero.
function _make_flat_runs(from_block::TextBlock, to_block::TextBlock, entries)
    from_offsets = get_flat_offsets(from_block)
    to_offsets = get_flat_offsets(to_block)
    [(from = from_offsets[i] + char, to = to_offsets[j], length = len)
     for (i, char, j, len) in entries]
end

# The same runs, read the other way.
_reverse_flat_runs(runs) = [(from = r.to, to = r.from, length = r.length) for r in runs]

# The flat offset `flat` carried over `runs`. Where one run stops and the next
# starts, the offset goes to the start of the next when `opens`, and to the stop
# of the one before otherwise. An offset in no run goes to the start of the next
# run when `opens`, and to the stop of the run before otherwise; `nothing` when no
# run is on that side.
function _map_flat_over_runs(runs, flat::Int, opens::Bool)
    touching = nothing    # a run that starts or stops at `flat`
    before = nothing      # the last run that stops before `flat`
    for r in runs
        stop = r.from + r.length
        inside = opens ? r.from <= flat < stop : r.from < flat <= stop
        inside && return r.to + flat - r.from
        if r.from > flat
            touching === nothing || return touching.to + flat - touching.from
            opens && return r.to
            return before === nothing ? nothing : before.to + before.length
        end
        (flat == r.from || flat == stop) && (opens || touching === nothing) && (touching = r)
        stop < flat && (before = r)
    end
    touching === nothing || return touching.to + flat - touching.from
    (opens || before === nothing) && return nothing
    before.to + before.length
end

# The whole-element box of `reference`, or `nothing` when it is not one.
function _get_text_box(reference)
    r = strip_reference_types(reference)
    r isa ConcreteReference && r.head isa TextSpanReferenceStep && r.tail isa EmptyReference ||
        return nothing
    r.head
end

# A whole-element box carried by `map_flat(flat, opens)`, which carries one flat
# offset as `_map_flat_over_runs` does. Its start opens a run and its stop closes
# one, so a box that ends at a soft break stays on its line. `nothing` when no part
# of the box has an image.
function _map_text_box(map_flat::Function, box::TextSpanReferenceStep)
    start = map_flat(box.start, true)
    start === nothing && return nothing
    box.stop == box.start && return ConcreteReference(TextSpanReferenceStep(start, start), EmptyReference())
    stop = map_flat(box.stop, false)
    (stop === nothing || stop <= start) && return nothing
    ConcreteReference(TextSpanReferenceStep(start, stop), EmptyReference())
end

# A selection of `block` carried over `runs`: a caret or a range in either caret
# form, which comes out flat, or a whole-element box. `∅` passes through.
_map_selection_over_runs(runs, block::TextBlock, selection) =
    _map_text_selection((flat, opens) -> _map_flat_over_runs(runs, flat, opens), block, selection, nothing)

# A selection of `block` carried by `map_flat(flat, opens)`, which carries one flat
# offset as `_map_flat_over_runs` does: a stage that keeps the places of its lines
# carries an offset through the lines that hold it, and gives `line_index`, the
# index of the lines of `block` (see `_find_flat_line`), for a caret in the
# structural form.
function _map_text_selection(map_flat::Function, block::TextBlock, selection, line_index)
    selection isa EmptyReference && return selection
    box = _get_text_box(selection)
    box === nothing || return _map_text_box(map_flat, box)
    pair = _text_flat_selection(block, selection, line_index)
    pair === nothing && return nothing
    start = map_flat(pair[1], true)
    start === nothing && return nothing
    pair[1] == pair[2] && return make_flat_caret_reference(start)
    stop = map_flat(pair[2], false)
    (stop === nothing || stop < start) && return nothing
    make_flat_range_reference(start, stop; direction = get_range_direction(selection))
end

# ── ReplaceTextRangeOperation — the flat text edit ─────────────────────────
#
# The text-domain edit expressed in the canonical flat coordinate (the
# `get_flat_offsets` / `get_flat_base` space that counts breaks, spacing and
# indentation — the same space `get_flat_selection` and the renderer use). Its
# `reference` is rooted at the editor's document and terminates in a
# `TextRangeReferenceStep(start, stop)`; unlike a `ReplaceStringRangeOperation` its
# range may cross spans/lines. It re-roots through the projection stack like the
# string op (same `(reference, replacement)` shape) and, for a projected document,
# is lowered to input-domain ops at the syntax↔text seam. It reaches
# `evaluate_operation` only when a `TextBlock` is (reachable in) the editor's own
# document.

"""
    ReplaceTextRangeOperation(reference, replacement; changes_indentation = false)

Replace a flat character range of a `TextBlock` with `replacement`. `reference` is
rooted at the editor's document and terminates in a `TextRangeReferenceStep(s, e)`
(0-based flat offsets over the block's concatenated stream). After evaluation the
selection becomes a zero-width caret at `s + length(replacement)`.

`changes_indentation` marks an edit of the indentation of the lines, as Tab and
Shift+Tab make. It is an edit of the lines, as a break is: it stays flat, and a
producer of one line declines it (`changes_lines`).
"""
struct ReplaceTextRangeOperation <: ReplaceRangeOperation
    reference::Reference
    replacement::String
    changes_indentation::Bool
end

ReplaceTextRangeOperation(reference::Reference, replacement::AbstractString; changes_indentation::Bool = false) =
    ReplaceTextRangeOperation(reference, String(replacement), changes_indentation)

"""
    changes_lines(operation) -> Bool

Whether an edit of a text changes its lines: its replacement holds a break, or
it changes the indentation of the lines, as Tab and Shift+Tab do. A compound
changes the lines when one of its members does.

Use it in a projection that gives a text of one line, to decline such an edit,
so the key that made it goes on to the bindings around the text.
"""
changes_lines(operation::ReplaceRangeOperation) = occursin('\n', operation.replacement)
changes_lines(operation::ReplaceTextRangeOperation) =
    operation.changes_indentation || occursin('\n', operation.replacement)
changes_lines(operation::CompoundOperation) = any(changes_lines, operation.operations)
changes_lines(operation) = false

# Split a text-range reference into (prefix-to-block, start, stop). The terminal
# step must be a `TextRangeReferenceStep`; returns `nothing` otherwise. Type
# checkpoints are stripped first so the terminal is read from the plain skeleton.
function _split_text_range_reference(path)
    steps = get_reference_steps(strip_reference_types(path))
    isempty(steps) && return nothing
    term = steps[end]
    term isa TextRangeReferenceStep || return nothing
    (Reference(steps[1:end-1]...), term.start, term.stop)
end

# Resolve a flat offset (canonical break/indentation-aware space) to the
# `(span_path, local_char)` of the `TextString` span it falls in, or `nothing`
# when it lands on a break / spacing / indentation gap (no editable span), beside
# an inline image with no text run on that side, or out of range. Boundary offsets
# resolve to the earlier span's end. A span of another line never holds the
# offset, so only the line of the offset is read.
function _flat_to_span(text::TextBlock, flat::Int, line_index = get_flat_offsets(text))
    found = _find_flat_text_line(text, flat, line_index)
    found === nothing && return nothing
    i, line, position = found
    for (j, span) in enumerate(line.elements)
        span_length = get_flat_length(span)
        span isa TextString && position <= flat <= position + span_length && return (Int[i, j], flat - position)
        position += span_length
    end
    nothing
end

# The inline image that a flat offset touches, as `(span_path, char)`: char 0 is
# the caret before the image and char 1 the caret after it. Between two images,
# the caret after the earlier one. `nothing` when no image touches the offset.
function _find_flat_image_place(text::TextBlock, flat::Int, line_index = get_flat_offsets(text))
    found = _find_flat_text_line(text, flat, line_index)
    found === nothing && return nothing
    i, line, position = found
    for (j, span) in enumerate(line.elements)
        span isa TextGraphics && position <= flat <= position + 1 && return (Int[i, j], flat - position)
        position += get_flat_length(span)
    end
    nothing
end

# The place of a flat offset, as `(span_path, char)`: the text run that holds it
# (`_flat_to_span`), else the inline image beside it (`_find_flat_image_place`).
# `nothing` on a break or a gap that no run and no image touches.
_find_flat_place(text::TextBlock, flat::Int, line_index = get_flat_offsets(text)) =
    something(_flat_to_span(text, flat, line_index), _find_flat_image_place(text, flat, line_index),
              Some(nothing))

# The edit of a text that the reference names: a `TextBlock`, or the text of a
# `TextView`, whose caret stays on the view. A projected text lowers the edit of one
# run upstream, so only a text, a view, and an edit of the lines arrive here. It
# handles a caret or a range within one span and an edit of the lines; a cross-span
# range or an offset on a break or an indentation gap declines and leaves the
# document unchanged.
function evaluate_operation(editor, op::ReplaceTextRangeOperation)
    document = editor.document
    split = _split_text_range_reference(op.reference)
    split === nothing && return
    block_path, start, stop = split
    target = evaluate_reference(document, block_path, _NOT_REACHED)
    target === _NOT_REACHED && return
    block = _find_edited_text(target)
    block === nothing && return
    offsets = get_flat_offsets(block)
    if _is_line_edit(block, start, stop, op.replacement, offsets)
        newpos = _splice_lines!(block, start, stop, op.replacement)
        steps = get_reference_steps(strip_reference_types(op.reference))
        clear_selection!(document)
        set_selection!(document, Reference(steps[1:end-1]..., TextRangeReferenceStep(newpos, newpos)))
        return
    end
    image_edit = _make_image_edit(block, start, stop, op.replacement, offsets)
    if image_edit !== nothing
        # An element write puts its caret into the lines that it writes, so through
        # a view it would leave the caret in the content that the views share.
        block === target || return
        evaluate_operation(editor, reroot_operation(image_edit, Tuple(get_reference_steps(block_path))))
        return
    end
    a = _flat_to_span(block, start, offsets)
    b = _flat_to_span(block, stop, offsets)
    (a === nothing || b === nothing || a[1] != b[1]) && return   # off-span / cross-span: v1 decline
    span = _span_at(block, a[1])
    span.content = splice_string(span.content::AbstractString, a[2], b[2], op.replacement)
    newpos = start + length(op.replacement)
    steps = get_reference_steps(strip_reference_types(op.reference))
    newref = Reference(steps[1:end-1]..., TextRangeReferenceStep(newpos, newpos))
    clear_selection!(document)
    set_selection!(document, newref)
end

# The text that an edit of a text changes: the block itself, or the content of a
# view (`TextView.jl`); `nothing` for any other document.
_find_edited_text(target) = nothing
_find_edited_text(block::TextBlock) = block

# The pair registers the flat edit: the kernel reroots its reference and maps it
# back through a projection. Under a document the edit stays flat; in the text of
# a plain value, as the draft of a composer is, it is an edit of a range of that
# string.
operation_reference(op::ReplaceTextRangeOperation) = op.reference
function retarget_operation(op::ReplaceTextRangeOperation, reference::Reference)
    steps = get_reference_steps(strip_reference_types(reference))
    (isempty(steps) || last(steps) isa TextRangeReferenceStep) ||
        return ReplaceStringRangeOperation(reference, op.replacement)
    ReplaceTextRangeOperation(reference, op.replacement, op.changes_indentation)
end

# Lower a flat `ReplaceTextRangeOperation` to the structural single-span
# `ReplaceStringRangeOperation` (`.elements[i].content[s:e]`) over `block`, so the
# existing per-stage `ReplaceStringRangeOperation` readers carry it the rest of the
# way up the chain. Applied at the text→graphics boundary against that stage's
# input block (== the outermost text stage's output). Returns `nothing` when the
# range crosses a span/break boundary (v1 declines cross-span edits) or is not a
# flat range.
# The `TextString` span a non-empty range's START opens, as its full span path
# (`[i]` for a top-level span, `[i, j]` for one inside a `TextLine`): a boundary
# offset (equal to a span's end) belongs to the NEXT span it enters, not the one it
# just left — so a range whose start sits on the open-delimiter|value seam stays inside
# the value rather than straddling it. `nothing` when the offset falls in a break/gap.
function _flat_span_range_start(block::TextBlock, flat::Int, line_index = get_flat_offsets(block))
    found = _find_flat_text_line(block, flat, line_index)
    found === nothing && return nothing
    i, line, position = found
    for (j, span) in enumerate(line.elements)
        span_length = get_flat_length(span)
        span isa TextString && position <= flat < position + span_length && return (Int[i, j], flat - position)
        position += span_length
    end
    nothing
end

# The `TextString` span a non-empty range's END closes, as its full span path: a
# boundary offset (equal to a span's start) belongs to the PREVIOUS span it ends, so a
# range ending on the value|close-delimiter seam stays inside the value. `nothing` in a gap.
function _flat_span_range_end(block::TextBlock, flat::Int, line_index = get_flat_offsets(block))
    found = _find_flat_text_line(block, flat, line_index)
    found === nothing && return nothing
    i, line, position = found
    for (j, span) in enumerate(line.elements)
        span_length = get_flat_length(span)
        span isa TextString && position < flat <= position + span_length && return (Int[i, j], flat - position)
        position += span_length
    end
    nothing
end

# The `(span_path, char)` a flat offset resolves to, clamping a break/gap offset to the
# nearest `TextString` span, the first of them in document order at the same
# distance. The path is `[line, run]`. The nearest span is in the line of the
# offset, in the nearest line before it that has a run, or in the nearest line after
# it that has one, so only the lines between those two are read.
function _flat_to_span_nearest(block::TextBlock, flat::Int, line_index = get_flat_offsets(block))
    exact = _flat_to_span(block, flat, line_index)
    exact === nothing || return exact
    count = length(block.elements)
    count == 0 && return nothing
    found = _find_flat_line(line_index, flat)
    at = found === nothing ? 1 : min(found[1], count)
    best = nothing
    bestd = typemax(Int)
    for i in _find_text_run_line(block, at - 1, -1):_find_text_run_line(block, at + 1, 1)
        line = block.elements[i]
        line isa TextLine || continue
        base = _get_flat_line_start(line_index, i) + line.indentation
        for (j, span) in enumerate(line.elements)
            span_length = get_flat_length(span)
            if span isa TextString
                d = flat < base ? base - flat : (flat > base + span_length ? flat - (base + span_length) : 0)
                if d < bestd
                    bestd = d
                    best = (Int[i, j], clamp(flat - base, 0, span_length))
                end
            end
            base += span_length
        end
    end
    best
end

# The nearest line from element `from` in the direction `step` that holds a text
# run, or the last element in that direction when none does.
function _find_text_run_line(block::TextBlock, from::Int, step::Int)
    count = length(block.elements)
    i = from
    while 1 <= i <= count
        line = block.elements[i]
        line isa TextLine && any(span -> span isa TextString, line.elements) && return i
        i += step
    end
    step < 0 ? 1 : count
end

# A key read with the gesture table of `block`, a flat edit lowered to the
# operation `_lower_text_range` makes of it. A text stage that gets a key reads it
# against its input this way, so the edit reaches the document as an operation that
# the stages before it carry and undo can take back.
#
# A block whose elements are a list has no flat caret stream: the list can be
# endless, so it has no end to go to, and a flat offset would walk it. Such a
# block reads no key.
#
# An edit of the lines of a block of lines stays flat: one whose replacement holds a
# `'\n'`, or whose range covers a break. Each stage maps its flat offsets, and the
# stage that owns the text splits or joins its lines.
#
# `line_index` gives where each line starts (see `_find_flat_line`): a stage that
# keeps the places of its lines hands them in, so the lowering reads only the lines
# of the edit. With `nothing`, the offsets of the block do.
function _read_lowered_gesture(block::TextBlock, evt, line_index = nothing)
    block.elements isa ListNode && return nothing
    op = read_gesture(block, evt)
    op isa ReplaceTextRangeOperation || return op
    _lower_unless_line_edit(block, op, line_index === nothing ? get_flat_offsets(block) : line_index)
end

# A flat edit lowered to the run it falls in, or kept flat when it is an edit of
# the lines of `block`: a break, or a change of the indentation of the lines.
function _lower_unless_line_edit(block::TextBlock, op::ReplaceTextRangeOperation,
                                 line_index = get_flat_offsets(block))
    op.changes_indentation && return op
    r = strip_reference_types(op.reference)
    (r isa ConcreteReference && r.head isa TextRangeReferenceStep &&
     _is_line_edit(block, r.head.start::Int, r.head.stop::Int, op.replacement, line_index)) && return op
    _lower_text_range(block, op, line_index)
end

function _lower_text_range(block::TextBlock, op::ReplaceTextRangeOperation, line_index = get_flat_offsets(block))
    r = strip_reference_types(op.reference)
    (r isa ConcreteReference && r.head isa TextRangeReferenceStep && r.tail isa EmptyReference) || return nothing
    s, e = r.head.start, r.head.stop
    image_edit = _make_image_edit(block, s, e, op.replacement, line_index)
    image_edit === nothing || return image_edit
    if s == e
        # Zero-width (an insertion): keep the plain resolution — a caret on a delimiter|value
        # seam lands on the delimiter's end, which the domain's `read_intent` (SyntaxToText's
        # prefer-content redirect) steers into the value. Range-snapping the two ends apart
        # here would instead split them across spans and decline.
        a = _flat_to_span_nearest(block, s, line_index); b = a
    else
        # A real range snaps each end toward the interior of the span it touches, so a
        # delete/replace that brushes a delimiter seam stays within one span instead of
        # declining as cross-span. A genuinely multi-span range still resolves to two
        # different spans and declines (v1 leaves multi-span edits to a later pass).
        a = something(_flat_span_range_start(block, s, line_index), _flat_to_span_nearest(block, s, line_index),
                      Some(nothing))
        b = something(_flat_span_range_end(block, e, line_index), _flat_to_span_nearest(block, e, line_index),
                      Some(nothing))
    end
    # `a[1]` / `b[1]` are now span paths `[i, j]`; a range that stays within one
    # span has equal paths. `_text_replace_path` builds the nested
    # `.elements[i].elements[j].content[s:e]` reference.
    (a === nothing || b === nothing || a[1] != b[1]) && return nothing   # cross-span: v1 decline
    # A non-empty flat range that collapses to an empty span range fell entirely in a
    # break / spacing / indentation gap — there is no editable content to remove (e.g.
    # Backspace at the start of an indented `TextLine`, whose range covers only the
    # leading indent). Decline rather than emit a no-op edit.
    (s != e && a[2] == b[2]) && return nothing
    ReplaceStringRangeOperation(_text_replace_path(a[1], a[2], b[2]), op.replacement)
end

# ── The edit beside an inline image ────────────────────────────────────────
#
# An inline image is one position of the flat caret space, but it holds no
# character, so some edits beside it are not a splice of one run. They write the
# element list of the block instead:
#   • a character typed beside an image, where no text run holds the caret,
#     starts a new run there (`make_insert_elements_operation`);
#   • a range that covers only images deletes them (`make_delete_elements_operation`), and
#     a replacement puts a new run in their place.
# Each leaves the flat caret after it. A new run takes the style of the nearest
# text run (`_find_style_span`). Every other edit is a splice of one run.

# The element write for the flat edit `s..e ← replacement` of `text`, rooted at
# `text`, or `nothing` when the edit is not one beside an image.
function _make_image_edit(text::TextBlock, s::Int, e::Int, replacement::AbstractString,
                          line_index = get_flat_offsets(text))
    caret = make_flat_caret_reference(s + length(replacement))
    if s == e
        isempty(replacement) && return nothing
        _flat_to_span(text, s, line_index) === nothing || return nothing
        place = _find_flat_image_place(text, s, line_index)
        place === nothing && return nothing
        path, char = place
        run = _make_styled_run(replacement, _find_style_span(text, path))
        return make_insert_elements_operation(_get_container_reference(path),
                                              path[end] + char,
                                              Any[run]; selection = caret)
    end
    paths = _find_image_range(text, s, e, line_index)
    paths === nothing && return nothing
    container = _get_container_reference(paths[1])
    element = paths[1][end]
    write = if isempty(replacement)
        make_delete_elements_operation(container, element; count = length(paths))
    else
        run = _make_styled_run(replacement, _find_style_span(text, paths[1]))
        boundary = element - 1
        ReplaceReferencedValueOperation(nothing,
            extend_reference(container,
                             RangeReferenceStep(boundary, boundary + length(paths))),
            Any[run])
    end
    CompoundOperation(Any[write, ReplaceSelectionOperation(caret)])
end

# The images that fill the flat range `s..e` exactly, as the paths of consecutive
# siblings of one container; `nothing` when anything else is in the range. Only the
# lines from the one of `s` to the one of `e - 1` hold an image of the range.
function _find_image_range(text::TextBlock, s::Int, e::Int, line_index = get_flat_offsets(text))
    paths = SpanPath[]
    first_found = _find_flat_line(line_index, s)
    last_found = _find_flat_line(line_index, e - 1)
    first_line = first_found === nothing ? 1 : first_found[1]
    last_line = last_found === nothing ? 0 : min(last_found[1], length(text.elements))
    for i in first_line:last_line
        line = text.elements[i]
        line isa TextLine || continue
        base = _get_flat_line_start(line_index, i) + line.indentation
        for (j, span) in enumerate(line.elements)
            span isa TextGraphics && s <= base < e && push!(paths, Int[i, j])
            base += get_flat_length(span)
        end
    end
    length(paths) == e - s || return nothing
    for (k, path) in enumerate(paths)
        (path[1:end-1] == paths[1][1:end-1] && path[end] == paths[1][end] + k - 1) || return nothing
    end
    paths
end

# The element list that holds the span at `path`: `.elements` of the block, or
# `.elements[i].elements` of a line.
_get_container_reference(path::SpanPath) =
    _elements_prefix(path[1:end-1], ConcreteReference(FieldReferenceStep("elements"), EmptyReference()))

# The span whose style a new run beside the image at `path` (`[line, run]`) takes:
# the nearest text run of the image's line, the run before the image first; on a
# line with no text run, the first `TextString` of the block in document order,
# where `TextToGraphics` finds the prevailing font of a block; `nothing` when the
# block has none.
function _find_style_span(text::TextBlock, path::SpanPath)
    siblings = text.elements[path[1]].elements
    k = path[end]
    for i in (k - 1):-1:1
        siblings[i] isa TextString && return siblings[i]
    end
    for i in (k + 1):length(siblings)
        siblings[i] isa TextString && return siblings[i]
    end
    for line in text.elements, span in line.elements
        span isa TextString && return span
    end
    nothing
end

# A new run of `content` in the style of `span`, or in the default style when there
# is none.
_make_styled_run(content::AbstractString, ::Nothing) = TextString(content)
_make_styled_run(content::AbstractString, span::TextString) =
    TextString(Cell(content), span.font, span.font_color, Cell(span.fill_color),
               Cell(span.line_color), Cell(span.padding), Cell(nothing))

"""
    is_text_element_write(op) -> Bool

Whether `op` writes the element list of a text block, as the edit beside an
inline image does: a document-rooted `ReplaceReferencedValueOperation` under
`.elements`, alone or in a `CompoundOperation` with its caret. A stage whose output
is a text block with other element indices than its input declines such a write;
the chain then reads the gesture again against the input of that stage.
"""
is_text_element_write(op) = false
is_text_element_write(op::ReplaceReferencedValueOperation) =
    op.document === nothing && _starts_with_elements(strip_reference_types(op.reference))
is_text_element_write(op::CompoundOperation) = any(is_text_element_write, op.operations)
_starts_with_elements(reference) =
    reference isa ConcreteReference && reference.head isa FieldReferenceStep &&
    reference.head.name == "elements"

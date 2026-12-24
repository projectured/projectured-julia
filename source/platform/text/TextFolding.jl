# Fragment of `TextModule`.
#
# Text → Text projection that folds regions of lines. A closed `TextFold` hides
# the lines after its first one; the lines stay in the input, so a stage before
# this one, such as `TextLineNumbering`, counts them. The first line of each fold
# gets a triangle in a field of its gutter, and the first line of a closed fold
# gets the placeholder of the fold at its end. The output line `k` is the input
# line `kept[k]`, so the mapping is one run of flat offsets for each line shown.

"""
    TextFolding(; field = :fold, gutter_type = TextGutter, open_mark = "▾",
                closed_mark = "▸", theme = nothing, mark_style, placeholder_style)

Hide the lines that a closed [`TextFold`](@ref) holds after its first line; a
closed fold inside a hidden region is hidden with it. The first line of each fold
gets a triangle, `open_mark` or `closed_mark`, in the field `field` of its gutter,
by name, as `TextLineNumbering` puts its numbers; and the first line of a closed
fold gets the placeholder of the fold at its end, or `…`.

A click on the triangle or on the placeholder answers
`ToggleCollapseOperation(fold)`, and one with no target, as Ctrl+. makes, gets the
innermost fold around the line of the caret. A key that reaches this stage is read
against its output, so the caret steps over a closed fold. Put it after the stages
that count the lines, such as `TextLineNumbering`, so that they count the hidden
lines too.
"""
@projection UntrackedCell struct TextFolding
    field::Symbol
    gutter_type::Any
    open_mark::String
    closed_mark::String
    mark_style::StyleText
    placeholder_style::StyleText
end

TextFolding(; field::Symbol = :fold, gutter_type = TextGutter, open_mark::String = "▾",
            closed_mark::String = "▸", theme = nothing,
            mark_style::StyleText = unwrap_cell(get_text_style(theme, :line_number_text)),
            placeholder_style::StyleText = unwrap_cell(get_text_style(theme, :placeholder_text))) =
    TextFolding(field, gutter_type, open_mark, closed_mark, mark_style, placeholder_style)

"""
    TextFoldingIoMap

The IO map of `TextFolding`: `kept`, a cell of the input index of each output
element, and `places`, the places of the lines of the input and of the output.
"""
@iomap struct TextFoldingIoMap
    projection::Any
    input::TextBlock
    output::TextBlock
    kept::Cell
    places::Any
end

# The places of the lines of a fold: `kept`, and the flat start of each line of the
# input and of the output from the sums of aligned blocks of their flat lengths
# (`_LineSums`). A flat offset maps through the line that holds it, so a map reads
# that line and the line after it.
struct _FoldPlaces
    kept::Cell
    input::_LineSums
    output::_LineSums
end

# Whether a fold is closed: by its own cell for a text, and by the closed folds of
# a view for the text of a view (`TextView.jl`). The helpers below take the test as
# `is_closed`.
_is_fold_closed(fold::TextFold) = fold.collapsed
_is_closed_in_view(view::TextView, fold) =
    (closed = view.closed_folds; closed !== nothing && any(f -> f === fold, closed))

# The elements of `text` that stay in view: every element but the lines that a
# closed fold holds after its first line.
function _find_shown_elements(text::TextBlock, is_closed)
    shown = Int[]
    hidden_until = 0
    for (i, element) in enumerate(text.elements)
        i <= hidden_until && continue
        push!(shown, i)
        element isa TextLine || continue
        fold = element.fold
        (fold isa TextFold && is_closed(fold)) && (hidden_until = max(hidden_until, i + fold.line_count))
    end
    shown
end

# The triangle of `fold`, which follows its state.
_make_fold_mark(p::TextFolding, fold::TextFold, is_closed) =
    TextBlock(TextLine(TextString(() -> is_closed(fold) ? p.closed_mark : p.open_mark,
                                  p.mark_style.font, p.mark_style.color)))

# The runs that stand for the hidden lines of `fold` at the end of its first line.
function _make_fold_placeholder(p::TextFolding, fold::TextFold)
    placeholder = fold.placeholder
    placeholder === nothing || return Any[placeholder[i] for i in 1:length(placeholder)]
    Any[TextString("…", p.placeholder_style.font, p.placeholder_style.color)]
end

# The output line of the input line `line`: its spans and the placeholder while its
# fold is closed, its indentation, its fold, its paths, and a gutter with the
# triangle of its fold.
function _make_folded_line(p::TextFolding, line::TextLine, marks::IdDict, placeholders::IdDict, is_closed)
    elements = CellVector(Computation(function ()
        spans = Any[span for span in line.elements]
        fold = line.fold
        (fold isa TextFold && is_closed(fold)) || return spans
        vcat(spans, get!(() -> _make_fold_placeholder(p, fold), placeholders, fold))
    end))
    field, gutter_type = p.field, p.gutter_type
    gutter = Cell(Computation(function ()
        fold = line.fold
        fold isa TextFold || return line.gutter
        _make_filled_gutter(line.gutter, field, get!(() -> _make_fold_mark(p, fold, is_closed), marks, fold),
                            gutter_type)
    end))
    TextLine(elements, getfield(line, :indentation), gutter, getfield(line, :fold),
             getfield(line, :soft_breaks), getfield(line, :wraps), getfield(line, :selection),
             getfield(line, :mouse_target))
end

function print_document(p::TextFolding, recursion, text::TextBlock, ctx::PrinterContext)
    folded = _fold_text(p, text, _is_fold_closed)
    paths = make_output_path_cells(text, path -> _forward_folded(folded.places, text, path))
    TextFoldingIoMap(p, text, TextBlock(folded.elements, paths.selection, paths.mouse_target), folded.kept,
                     folded.places)
end

# The lines of `text` that the folds closed by `is_closed` leave in view, as the
# elements of the output, with the cell of the input index of each and the places
# of the lines of the input and of the output.
function _fold_text(p::TextFolding, text::TextBlock, is_closed)
    kept = Cell(@computation _find_shown_elements(text, is_closed))
    # Each output line is made once and kept while its input line is shown, so a
    # fold that closes makes no other line again.
    lines = IdDict{Any, Any}()
    marks = IdDict{Any, Any}()
    placeholders = IdDict{Any, Any}()
    elements = CellVector(Computation(function ()
        out = Any[]
        live = IdDict{Any, Bool}()
        for i in kept[]
            element = text.elements[i]
            if element isa TextLine
                push!(out, get!(() -> _make_folded_line(p, element, marks, placeholders, is_closed), lines, element))
                live[element] = true
            else
                push!(out, element)
            end
        end
        for line in collect(keys(lines))
            haskey(live, line) || delete!(lines, line)
        end
        out
    end))
    places = _FoldPlaces(kept,
        _LineSums(PlaceBlocks{Int}(i -> get_flat_length(text.elements[i]) + 1, +), () -> length(text.elements)),
        _LineSums(PlaceBlocks{Int}(k -> get_flat_length(elements[k]) + 1, +), () -> length(elements)))
    (elements = elements, kept = kept, places = places)
end

# The runs of flat offsets that the fold keeps: one for each line shown, as long as
# the line is in the input. A hidden line is in no run, and the placeholder of a
# closed line lies past the end of its run. The run of the kept line `k` starts
# where the input line `kept[k]` starts and where the output line `k` starts.
function _get_fold_run(places::_FoldPlaces, input::TextBlock, kept::Vector{Int}, k::Int)
    i = kept[k]
    (from = _get_flat_line_start(places.input, i), to = _get_flat_line_start(places.output, k),
     length = get_flat_length(input.elements[i]))
end

# A flat offset of the input carried to the output over the runs of the fold. The
# answer of `_map_flat_over_runs` depends only on the run of the last kept line at
# or before the line of the offset, and on the run after it: each run before ends
# before the offset, and each run after starts after the next one. So only those
# two runs are made.
function _map_folded_offset(places::_FoldPlaces, input::TextBlock, kept::Vector{Int}, flat::Int, opens::Bool)
    found = _find_flat_line(places.input, flat)
    k = found === nothing ? 0 : searchsortedlast(kept, found[1])
    runs = [_get_fold_run(places, input, kept, j) for j in max(k, 1):min(k + 1, length(kept))]
    _map_flat_over_runs(runs, flat, opens)
end

# A flat offset of the output carried back to the input: the run of the output line
# of the offset and the run after it decide, by the same rule.
function _map_unfolded_offset(places::_FoldPlaces, input::TextBlock, kept::Vector{Int}, flat::Int, opens::Bool)
    found = _find_flat_line(places.output, flat)
    k = found === nothing ? 1 : found[1]
    runs = [(run = _get_fold_run(places, input, kept, j); (from = run.to, to = run.from, length = run.length))
            for j in k:min(k + 1, length(kept))]
    _map_flat_over_runs(runs, flat, opens)
end

# The output line of the input line `i`, or `nothing` for a hidden line.
function _find_kept_line(kept::Vector{Int}, i::Int)
    k = searchsortedfirst(kept, i)
    k <= length(kept) && kept[k] == i ? k : nothing
end

# A path that names an element, `.elements[i]…`, with `i` replaced by `index(i)`,
# or `nothing` when that is `nothing`.
function _remap_element_path(path, index)
    path isa ConcreteReference || return nothing
    (path.head isa FieldReferenceStep && path.head.name == "elements") || return nothing
    indexed = path.tail
    (indexed isa ConcreteReference && indexed.head isa RangeReferenceStep) || return nothing
    j = index(indexed.head.start + 1)
    j === nothing && return nothing
    ConcreteReference(path.head, ConcreteReference(RangeReferenceStep(j - 1, j), indexed.tail))
end

# A text selection maps over the runs; any other path into a line, such as one
# into its gutter, maps to the same line.
function _forward_folded(places::_FoldPlaces, input::TextBlock, reference)
    reference isa EmptyReference && return reference
    kept = places.kept[]
    mapped = _map_text_selection((flat, opens) -> _map_folded_offset(places, input, kept, flat, opens),
                                 input, reference, places.input)
    mapped === nothing || return mapped
    _remap_element_path(strip_reference_types(reference), i -> _find_kept_line(kept, i))
end

map_reference_forward(::TextFolding, iomap::TextFoldingIoMap, reference) =
    _forward_folded(iomap.places, iomap.input, reference)

# The output line `k` as the input line, or `nothing`.
_get_kept_line(kept::Vector{Int}) = k -> 1 <= k <= length(kept) ? kept[k] : nothing

# The output line whose triangle a path names, `.elements[k].gutter.<field>…`, or
# `nothing`.
function _find_fold_mark_line(p::TextFolding, reference)
    reference isa Reference || return nothing
    split = _split_gutter_reference(strip_reference_types(reference))
    split === nothing && return nothing
    line, rest = split
    (rest isa ConcreteReference && rest.head isa FieldReferenceStep &&
     rest.head.name == String(p.field)) ? line : nothing
end

function map_reference_backward(p::TextFolding, iomap::TextFoldingIoMap, reference)
    reference isa EmptyReference && return reference
    # The triangle has no pre-image.
    _find_fold_mark_line(p, reference) === nothing || return nothing
    kept = unwrap_cell(iomap.kept)
    places = iomap.places
    mapped = _map_text_selection((flat, opens) -> _map_unfolded_offset(places, iomap.input, kept, flat, opens),
                                 iomap.output, reference, places.output)
    mapped === nothing || return mapped
    _remap_element_path(strip_reference_types(reference), _get_kept_line(kept))
end

# The fold that a selection of the output clicks: the fold of the line whose
# triangle it selects, or the fold of the closed line whose placeholder holds its
# caret. `nothing` for any other selection.
function _find_clicked_fold(p::TextFolding, iomap::TextFoldingIoMap, path, is_closed = _is_fold_closed)
    input, output = iomap.input, iomap.output
    kept = unwrap_cell(iomap.kept)
    k = _find_fold_mark_line(p, path)
    if k !== nothing
        line = input.elements[kept[k]]
        return line isa TextLine && line.fold isa TextFold ? line.fold : nothing
    end
    path isa Reference || return nothing
    caret = get_flat_caret(output, path, iomap.places.output)
    caret === nothing && return nothing
    # The output line that holds the caret: the last one that starts at or before it.
    found = _find_flat_line(iomap.places.output, caret)
    found === nothing && return nothing
    k, start = found
    caret <= start + get_flat_length(output.elements[k]) || return nothing
    line = input.elements[kept[k]]
    (line isa TextLine && line.fold isa TextFold && is_closed(line.fold)) || return nothing
    caret > start + get_flat_length(line) ? line.fold : nothing
end

function map_operation_backward(p::TextFolding, iomap::TextFoldingIoMap, op::ReplacePathOperation)
    path = get_operation_path(op)
    if op isa ReplaceSelectionOperation
        fold = _find_clicked_fold(p, iomap, path)
        fold === nothing || return ToggleCollapseOperation(fold)
    end
    input_path = map_reference_backward(p, iomap, path)
    input_path === nothing ? nothing : make_path_operation(op, input_path)
end

# The innermost fold of `text` around the line of the caret `selection`, the caret
# of the text or of a view of it, or `nothing`.
function _find_innermost_fold(text::TextBlock, selection = get_selection(text))
    selection isa Reference || return nothing
    caret = get_flat_caret(text, selection)
    caret === nothing && return nothing
    line = findlast(start -> start <= caret, get_flat_offsets(text))
    line === nothing && return nothing
    for j in line:-1:1
        element = text.elements[j]
        element isa TextLine || continue
        fold = element.fold
        (fold isa TextFold && j + fold.line_count >= line) && return fold
    end
    nothing
end

# A fold with no target, from Ctrl+., gets the innermost fold around the caret; a
# stage before this one passes an operation that has a target.
function map_operation_backward(::TextFolding, iomap::TextFoldingIoMap, op::ToggleCollapseOperation)
    op.target === nothing || return op
    fold = _find_innermost_fold(iomap.input)
    fold === nothing ? op : ToggleCollapseOperation(fold)
end

# An edit of a span of a line shown is an edit of the same span of its input line.
# A span of the placeholder has no pre-image.
function map_operation_backward(::TextFolding, iomap::TextFoldingIoMap, op::ReplaceStringRangeOperation)
    kept = unwrap_cell(iomap.kept)
    path = _remap_element_path(strip_reference_types(op.reference), _get_kept_line(kept))
    path === nothing && return nothing
    _is_input_span_path(iomap.input, path) || return nothing
    ReplaceStringRangeOperation(path, op.replacement)
end

# Whether `path`, `.elements[i].elements[j]…`, names a span that the input line `i`
# holds, or names no span of a line at all.
function _is_input_span_path(input::TextBlock, path::ConcreteReference)
    line = input.elements[path.tail.head.start + 1]
    rest = path.tail.tail
    (line isa TextLine && rest isa ConcreteReference && rest.head isa FieldReferenceStep &&
     rest.head.name == "elements") || return true
    indexed = rest.tail
    (indexed isa ConcreteReference && indexed.head isa RangeReferenceStep) || return true
    indexed.head.stop <= length(line.elements)
end

# A write of a value of a part of a line, such as a widget in the gutter, writes
# the same part of its input line. An element write, the edit beside an inline
# image, names output elements and is declined, so the chain reads the key again.
function map_operation_backward(::TextFolding, iomap::TextFoldingIoMap, op::ReplaceReferencedValueOperation)
    is_text_element_write(op) && return nothing
    op.document === nothing || return op
    path = _remap_element_path(strip_reference_types(op.reference), _get_kept_line(unwrap_cell(iomap.kept)))
    path === nothing ? op : ReplaceReferencedValueOperation(nothing, path, op.value)
end

map_operation_backward(::TextFolding, ::TextFoldingIoMap, op::CompoundOperation) =
    is_text_element_write(op) ? nothing : op

# A key is read against the output, so a motion steps over a closed fold, and its
# answer maps back as an answer of the stages after this one does.
function read_gesture(p::TextFolding, iomap::TextFoldingIoMap, evt::Union{KeyPress, KeyDown}; answer = nothing)
    answer === nothing || return nothing
    op = _read_lowered_gesture(iomap.output, evt, iomap.places.output)
    op isa Operation ? map_operation_backward(p, iomap, op) : nothing
end

# Any other operation maps to itself, and any other gesture answers nothing.
map_operation_backward(::TextFolding, ::TextFoldingIoMap, op::Operation) = op
read_gesture(::TextFolding, ::TextFoldingIoMap, gesture; answer = nothing) = nothing

# ── The fold of a text view ─────────────────────────────────────────────────

"""
    TextViewFoldingIoMap

The IO map of `TextFolding` for a `TextView`: the output is the view of the lines
that the closed folds of the view leave in view, and `content` is the IO map of the
folding of the text of the view.
"""
@iomap struct TextViewFoldingIoMap
    projection::Any
    input::TextView
    output::TextView
    content::TextFoldingIoMap
end

# A text view hides the lines of its own closed folds, so two views of one text
# fold apart; its caret maps through the lines that the folds keep.
function print_document(p::TextFolding, recursion, view::TextView, ctx::PrinterContext)
    text = view.viewed
    folded = _fold_text(p, text, fold -> _is_closed_in_view(view, fold))
    shown = TextBlock(folded.elements, Cell(nothing))
    content = TextFoldingIoMap(p, text, shown, folded.kept, folded.places)
    output = TextView(shown)
    set_output_path_computations!(output, view,
                                  path -> map_reference_forward(p, content, get_content_path(view, path)))
    TextViewFoldingIoMap(p, view, output, content)
end

map_reference_forward(p::TextFolding, iomap::TextViewFoldingIoMap, reference) =
    map_reference_forward(p, iomap.content, get_content_path(iomap.input, reference))

map_reference_backward(p::TextFolding, iomap::TextViewFoldingIoMap, reference) =
    map_reference_backward(p, iomap.content, reference)

# A click on the placeholder of a fold that the view closes toggles that fold; any
# other path maps back over the lines kept.
function map_operation_backward(p::TextFolding, iomap::TextViewFoldingIoMap, op::ReplacePathOperation)
    path = get_operation_path(op)
    if op isa ReplaceSelectionOperation
        fold = _find_clicked_fold(p, iomap.content, path, fold -> _is_closed_in_view(iomap.input, fold))
        fold === nothing || return ToggleCollapseOperation(fold)
    end
    input_path = map_reference_backward(p, iomap.content, path)
    input_path === nothing ? nothing : make_path_operation(op, input_path)
end

# Ctrl+. gets the innermost fold around the caret of the view.
function map_operation_backward(::TextFolding, iomap::TextViewFoldingIoMap, op::ToggleCollapseOperation)
    op.target === nothing || return op
    fold = _find_innermost_fold(iomap.input.viewed, iomap.input.selection)
    fold === nothing ? nothing : ToggleCollapseOperation(fold)
end

# A flat edit of the lines shown is an edit at the same place of the text. It stays
# an edit of the indentation of the lines when it is one, so the stage before can
# decline it.
function map_operation_backward(p::TextFolding, iomap::TextViewFoldingIoMap, op::ReplaceTextRangeOperation)
    path = map_reference_backward(p, iomap.content, op.reference)
    path === nothing ? nothing : ReplaceTextRangeOperation(path, op.replacement, op.changes_indentation)
end

# Any other operation maps to itself, and any gesture answers nothing.
map_operation_backward(::TextFolding, ::TextViewFoldingIoMap, op::Operation) = op
read_gesture(::TextFolding, ::TextViewFoldingIoMap, gesture; answer = nothing) = nothing

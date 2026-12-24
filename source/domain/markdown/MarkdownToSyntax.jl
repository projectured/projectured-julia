# Fragment of `MarkdownModule`.
#
# Markdown → SyntaxDocument projection with two presentations, selected by
# `MarkdownToSyntax(; style)`:
#
# - `:source` (default) — colourised **raw markdown**: `#` headings, `**bold**`,
#   `` `code` ``, `[text](url)`, `- ` bullets, ` ``` ` fences, `>` quotes, `---`.
#   Every marker is an editable text span. Written entirely with
#   `@projection_template`, so the reader is derived from the wiring.
# - `:rendered` — **formatted markdown**, marker-free: big bold headings, real
#   bold/italic, plain inline code, `•` bullets, `▏` quote bars, `───` rules, blue
#   links. Inline font weight/size cascades from a container to its descendant text
#   via an ambient `:md_style` carried in the printer context (School A: containers
#   delegate to their children and only *augment* the ambient style; the leaf reads
#   it). This mirrors YAML's `YamlToSyntax(; style)`: most rules stay on
#   `@projection_template` (rendered field values), only the cascading nodes
#   (Text/Strong/Emphasis/Heading/Link) are hand-written.
#
# Every rule holds its styles as fields; `MarkdownToSyntax` fills them with
# `get_markdown_style`, from `theme`, scaled or not (`MarkdownTheme.jl`). With no
# theme a projection holds the plain values of the default theme.
#
# Blocks stack flush-left (`indentation=0` + a newline `sep`, the BookToSyntax
# idiom); inline runs concatenate (a `SyntaxConcatenation`).

# ══════════════════════════════════════════════════════════════════════════════
# Source view (style = :source) — colourised raw markdown, all @projection_template
# ══════════════════════════════════════════════════════════════════════════════

# ── MarkdownInsertionToSyntaxLeaf ─────────────────────────────────────────────

@projection UntrackedCell struct MarkdownInsertionToSyntaxLeaf
    style::StyleText = get_markdown_style(nothing, :marker_text)
end

@projection_template MarkdownInsertionToSyntaxLeaf MarkdownInsertion (prj, doc) ->
    SyntaxLeaf(TextString("insert markdown here", prj.style))

# ── MarkdownTextToSyntaxLeaf ──────────────────────────────────────────────────

@projection UntrackedCell struct MarkdownTextToSyntaxLeaf
    style::StyleText = get_markdown_style(nothing, :source_text)
end

@projection_template MarkdownTextToSyntaxLeaf MarkdownText (prj, doc) ->
    SyntaxLeaf(bound(:content, String,
                     make_text_block(() -> doc.content, prj.style;
                                     placeholder = "text", empty_thunk = () -> isempty(doc.content))))

# ── MarkdownCodeToSyntaxLeaf ──────────────────────────────────────────────────
# `tick` is the delimiter shown around the code (`` ` `` in source, "" rendered).

@projection UntrackedCell struct MarkdownCodeToSyntaxLeaf
    value_style::StyleText = get_markdown_style(nothing, :code_text)
    tick_style::StyleText  = get_markdown_style(nothing, :marker_text)
    tick::String           = "`"
end

@projection_template MarkdownCodeToSyntaxLeaf MarkdownCode (prj, doc) ->
    SyntaxLeaf(bound(:content, String,
                     make_hinted_text(() -> doc.content;
                                      empty_thunk = () -> isempty(doc.content),
                                      placeholder = "code",
                                      style = prj.value_style));
               open=TextString(prj.tick, prj.tick_style),
               close=TextString(prj.tick, prj.tick_style))

# ── MarkdownThematicBreakToSyntaxLeaf ─────────────────────────────────────────
# `text` is "---" in source, a `───` rule (DejaVu box-drawing) when rendered.

@projection UntrackedCell struct MarkdownThematicBreakToSyntaxLeaf
    style::StyleText = get_markdown_style(nothing, :marker_text)
    text::String     = "---"
end

@projection_template MarkdownThematicBreakToSyntaxLeaf MarkdownThematicBreak (prj, doc) ->
    SyntaxLeaf(TextString(prj.text, prj.style))

# ── MarkdownEmphasisToSyntaxNode / MarkdownStrongToSyntaxNode (source) ─────────

@projection UntrackedCell struct MarkdownEmphasisToSyntaxNode
    marker_style::StyleText = get_markdown_style(nothing, :marker_text)
end

@projection_template MarkdownEmphasisToSyntaxNode MarkdownEmphasis (prj, doc) ->
    SyntaxNode(collection(:content);
               open=TextString("*", prj.marker_style),
               close=TextString("*", prj.marker_style))

@projection UntrackedCell struct MarkdownStrongToSyntaxNode
    marker_style::StyleText = get_markdown_style(nothing, :marker_text)
end

@projection_template MarkdownStrongToSyntaxNode MarkdownStrong (prj, doc) ->
    SyntaxNode(collection(:content);
               open=TextString("**", prj.marker_style),
               close=TextString("**", prj.marker_style))

# ── MarkdownParagraphToSyntaxNode (shared by both styles) ─────────────────────

@projection struct MarkdownParagraphToSyntaxNode end

@projection_template MarkdownParagraphToSyntaxNode MarkdownParagraph (prj, doc) ->
    SyntaxNode(collection(:content); indentation=0)

# ── MarkdownHeadingToSyntaxNode (source; `#…` open marker) ─────────────────────

@projection UntrackedCell struct MarkdownHeadingToSyntaxNode
    hash_style::StyleText = get_markdown_style(nothing, :heading_marker_text)
end

@projection_template MarkdownHeadingToSyntaxNode MarkdownHeading (prj, doc) ->
    SyntaxNode(collection(:content);
               open=TextString(() -> "#"^clamp(doc.level, 1, 6) * " ", prj.hash_style),
               indentation=0)

# ── MarkdownQuoteToSyntaxNode ─────────────────────────────────────────────────
# `open_marker`/`sep_marker` prefix each quoted line (`> ` source, `▏ ` rendered).

@projection UntrackedCell struct MarkdownQuoteToSyntaxNode
    marker_style::StyleText = get_markdown_style(nothing, :marker_text)
    open_marker::String     = "> "
    sep_marker::String      = "\n> "
end

@projection_template MarkdownQuoteToSyntaxNode MarkdownQuote (prj, doc) ->
    SyntaxNode(collection(:elements);
               open=TextString(prj.open_marker, prj.marker_style),
               sep=TextString(prj.sep_marker, prj.marker_style),
               indentation=0)

# ── MarkdownListItemToSyntaxNode ──────────────────────────────────────────────
# `bullet` is `- ` (source) or `• ` (rendered). Ordered numbering is deferred.

@projection UntrackedCell struct MarkdownListItemToSyntaxNode
    bullet_style::StyleText = get_markdown_style(nothing, :marker_text)
    bullet::String          = "- "
end

@projection_template MarkdownListItemToSyntaxNode MarkdownListItem (prj, doc) ->
    SyntaxNode(collection(:elements);
               open=TextString(prj.bullet, prj.bullet_style),
               sep="\n  ",
               indentation=0)

# ── MarkdownListToSyntaxNode / MarkdownRootToSyntaxNode (shared) ───────────────

@projection struct MarkdownListToSyntaxNode end

@projection_template MarkdownListToSyntaxNode MarkdownList (prj, doc) ->
    SyntaxNode(collection(:items); sep="\n", indentation=0)

# ── MarkdownTableRowToSyntaxNode / MarkdownTableToSyntaxNode (shared) ──────────
# A row is its entries between pipes. A table is its header over its body rows,
# and the delimiter row is the separator between the two: it is printed from
# `alignments`, so no position in it stands for a field of the table.

@projection UntrackedCell struct MarkdownTableRowToSyntaxNode
    pipe_style::StyleText = get_markdown_style(nothing, :marker_text)
end

@projection_template MarkdownTableRowToSyntaxNode MarkdownTableRow (prj, doc) ->
    SyntaxNode(collection(:elements);
               open=TextString("| ", prj.pipe_style),
               sep=TextString(" | ", prj.pipe_style),
               close=TextString(" |", prj.pipe_style),
               indentation=0)

# The delimiter row of a table: one `---` for each column, with a colon on the
# side the column aligns to.
_make_delimiter_row(alignments) =
    "| " * join((alignment === :left   ? ":---"  :
                 alignment === :center ? ":---:" :
                 alignment === :right  ? "---:"  : "---" for alignment in alignments), " | ") * " |"

@projection UntrackedCell struct MarkdownTableToSyntaxNode
    pipe_style::StyleText = get_markdown_style(nothing, :marker_text)
end

@projection_template MarkdownTableToSyntaxNode MarkdownTable (prj, doc) ->
    SyntaxNode([ project(:header),
                 SyntaxNode(collection(:rows); sep="\n", indentation=0) ];
               open=TextString("", prj.pipe_style), close=TextString("", prj.pipe_style),
               sep=make_text_block(() -> "\n" * _make_delimiter_row(doc.alignments) * "\n", prj.pipe_style))

@projection UntrackedCell struct MarkdownRootToSyntaxNode
    style::StyleText = get_markdown_style(nothing, :source_text)
end

@projection_template MarkdownRootToSyntaxNode MarkdownRoot (prj, doc) ->
    SyntaxNode(collection(:elements);
               sep=TextString("\n\n", prj.style),
               indentation=0)

# ── MarkdownLinkToSyntaxNode (source `[content](url)`) ────────────────────────

@projection UntrackedCell struct MarkdownLinkToSyntaxNode
    bracket_style::StyleText = get_markdown_style(nothing, :marker_text)
    url_style::StyleText     = get_markdown_style(nothing, :url_text)
end

@projection_template MarkdownLinkToSyntaxNode MarkdownLink (prj, doc) ->
    SyntaxConcatenation([ SyntaxNode(collection(:content);
                                     open=TextString("[", prj.bracket_style),
                                     close=TextString("]", prj.bracket_style)),
                          SyntaxLeaf(bound(:url, String,
                                           make_hinted_text(() -> doc.url;
                                                            empty_thunk = () -> isempty(doc.url),
                                                            placeholder = "url",
                                                            style = prj.url_style));
                                     open=TextString("(", prj.bracket_style),
                                     close=TextString(")", prj.bracket_style)) ])

# ── MarkdownImageToSyntaxNode (source `![alt](url)`) ──────────────────────────

@projection UntrackedCell struct MarkdownImageToSyntaxNode
    bracket_style::StyleText = get_markdown_style(nothing, :marker_text)
    alt_style::StyleText     = get_markdown_style(nothing, :alt_text)
    url_style::StyleText     = get_markdown_style(nothing, :url_text)
end

@projection_template MarkdownImageToSyntaxNode MarkdownImage (prj, doc) ->
    SyntaxConcatenation([ SyntaxLeaf(bound(:alt, String,
                                           make_hinted_text(() -> doc.alt;
                                                            empty_thunk = () -> isempty(doc.alt),
                                                            placeholder = "alt",
                                                            style = prj.alt_style));
                                     open=TextString("![", prj.bracket_style),
                                     close=TextString("]", prj.bracket_style)),
                          SyntaxLeaf(bound(:url, String,
                                           make_hinted_text(() -> doc.url;
                                                            empty_thunk = () -> isempty(doc.url),
                                                            placeholder = "url",
                                                            style = prj.url_style));
                                     open=TextString("(", prj.bracket_style),
                                     close=TextString(")", prj.bracket_style)) ])

# ── MarkdownCodeBlockToSyntaxNode (fenced; shared) ────────────────────────────
# `fence_tick` is the character of a fence, "`" in source and "" rendered, where a
# block shows no fence.

# The count of backticks of the fence around `body`: one more than the longest run
# of backticks in the code, and at least three, so the body holds no line that
# closes the fence.
_compute_fence_length(code::AbstractString) =
    max(3, _count_longest_backtick_run(code) + 1)

# The same for a document: one more than the longest run of backticks in the
# strings that it holds and than the fence of each block inside it, as a Markdown
# page holds code blocks and fenced documents.
function _compute_fence_length(document::Document)
    longest = 0
    for part in walk_document(DocumentWalk(), document, _is_fence_length_part;
                              limit = nothing, raw = true, maxdepth = typemax(Int))
        found = part isa AbstractString ? _count_longest_backtick_run(part) :
                                          _compute_fence_length(_get_fence_body(part))
        longest = max(longest, found)
    end
    max(3, longest + 1)
end

_is_fence_length_part(part) =
    part isa Union{AbstractString, MarkdownCodeBlock, MarkdownFencedDocument}

# The opening fence of a block whose body is `body`, of the character `tick`.
_make_fence(tick::String, body) = tick^_compute_fence_length(body)

# The closing fence of a block whose body `get_body` gives: the lines of a break and
# the fence, as a block whose text is computed, because the length of the fence
# follows the body and a run holds no break. An empty `tick` gives an empty run,
# as a block that shows no fence has no closing line.
_make_closing_fence(tick::String, style::StyleText, get_body) =
    isempty(tick) ? TextString("", style) :
                    make_text_block(() -> "\n" * _make_fence(tick, get_body()), style)

_get_fence_body(block::MarkdownCodeBlock) = block.code
_get_fence_body(block::MarkdownFencedDocument) = block.document

function _count_longest_backtick_run(text::AbstractString)
    longest = run = 0
    for character in text
        run = character == '`' ? run + 1 : 0
        longest = max(longest, run)
    end
    longest
end

@projection UntrackedCell struct MarkdownCodeBlockToSyntaxNode
    fence_style::StyleText = get_markdown_style(nothing, :marker_text)
    lang_style::StyleText  = get_markdown_style(nothing, :language_text)
    code_style::StyleText  = get_markdown_style(nothing, :code_text)
    fence_tick::String     = "`"
end

@projection_template MarkdownCodeBlockToSyntaxNode MarkdownCodeBlock (prj, doc) ->
    SyntaxNode(
        [ SyntaxLeaf(bound(:language, String,
                           make_hinted_text(() -> doc.language;
                                            empty_thunk = () -> isempty(doc.language),
                                            placeholder = "lang",
                                            style = prj.lang_style))),
          SyntaxLeaf(bound(:code, String,
                           make_text_block(() -> doc.code, prj.code_style;
                                           placeholder = "code", empty_thunk = () -> isempty(doc.code)));
                     open=TextString("\n", prj.fence_style)) ];
        open=TextString(() -> _make_fence(prj.fence_tick, doc.code), prj.fence_style),
        close=_make_closing_fence(prj.fence_tick, prj.fence_style, () -> doc.code))

# ── MarkdownFencedDocumentToSyntaxNode (fenced; shared) ───────────────────────
# The fence, its language, and the document between: the document prints through
# the row of its own domain, which the dispatch of the recursion gives.

@projection UntrackedCell struct MarkdownFencedDocumentToSyntaxNode
    fence_style::StyleText = get_markdown_style(nothing, :marker_text)
    lang_style::StyleText  = get_markdown_style(nothing, :language_text)
    fence_tick::String     = "`"
end

@projection_template MarkdownFencedDocumentToSyntaxNode MarkdownFencedDocument (prj, doc) ->
    SyntaxNode(
        [ SyntaxLeaf(bound(:language, String,
                           make_hinted_text(() -> doc.language;
                                            empty_thunk = () -> isempty(doc.language),
                                            placeholder = "lang",
                                            style = prj.lang_style))),
          project(:document) ];
        open=TextString(() -> _make_fence(prj.fence_tick, doc.document), prj.fence_style),
        sep=TextString("\n", prj.fence_style),
        close=_make_closing_fence(prj.fence_tick, prj.fence_style, () -> doc.document))

# ══════════════════════════════════════════════════════════════════════════════
# Rendered view (style = :rendered) — cascading inline styles via ambient context
# ══════════════════════════════════════════════════════════════════════════════

# ── MarkdownStyledTextToSyntaxLeaf (rendered MarkdownText; reads ambient) ──────
# Same output shape and reference mapping as the source text leaf; the only
# differences are the font, taken from the ambient `:md_style` (or the theme's
# body default), and the pointer over a link, taken from `:md_pointer_shape`.

@projection UntrackedCell struct MarkdownStyledTextToSyntaxLeaf
    style::StyleText = get_markdown_style(nothing, :body_text)
end

function map_reference_forward(p::MarkdownStyledTextToSyntaxLeaf, iomap, reference)
    @reference_case reference begin
        ∅ => @reference ::SyntaxLeaf
        proj(^(p), inner) => inner
        # A caret or a range is built again in the types of the output, because a
        # caller can give the path with no types.
        ::MarkdownText.content => @reference ::SyntaxLeaf.value::TextString
        ::MarkdownText.content{s:e} => begin
            (a, m) = get_range_ends(reference)
            @reference ::SyntaxLeaf.value::TextString{a:m}::Position
        end
    end
end

function map_reference_backward(p::MarkdownStyledTextToSyntaxLeaf, iomap, reference)
    @reference_case reference begin
        ∅ => EmptyReference(get_reference_node_type(iomap.input))
        ::SyntaxLeaf.value.rest... => @reference ::MarkdownText.content::String.^(rest)
        __ => make_introduced_reference(p, iomap, reference)
    end
end

function print_document(p::MarkdownStyledTextToSyntaxLeaf, recursion, t::MarkdownText,
                        ctx::PrinterContext)
    style = get_property(ctx, :md_style, p.style)
    shape = get_property(ctx, :md_pointer_shape, nothing)
    paths = make_output_path_cells(t, path -> map_reference_forward(p, nothing, path))
    SimpleIoMap(p, t, SyntaxLeaf(TextString(() -> t.content, style, shape); paths...))
end

function map_operation_backward(p::MarkdownStyledTextToSyntaxLeaf, iomap, op::ReplaceStringRangeOperation)
    new_ref = map_reference_backward(p, iomap, op.reference)
    (new_ref === nothing || has_introduced_step(new_ref)) && return nothing
    ReplaceStringRangeOperation(new_ref, op.replacement)
end

# ── MarkdownStyledInline (rendered Strong/Emphasis/Heading/Link) ───────────────
# A marker-free inline container that sets an ambient `:md_style` (its own
# themed font/color) and projects its `content` children through it (School A:
# containers delegate to their children and only *augment* the ambient style;
# the leaf reads it). Output shape: a `SyntaxNode` whose children are the
# recursively projected content, so the reference mapping is the standard
# "delegate to child i" (modeled on YamlSequenceToBlockSyntaxNode, minus the
# per-item wrapper).
#
# None of the four is declared with `@projection`: each needs a different set
# of resolved theme values (a font, a color, or four fonts and a color for a
# heading), so each holds exactly the `Any` fields it needs — a value or a cell
# that `get_markdown_style` returned — and reads it with `unwrap_cell`.

abstract type MarkdownStyledInline <: Projection end

struct MarkdownStrongToStyledNode <: MarkdownStyledInline
    bold_font::Any
    body_text::Any
end
MarkdownStrongToStyledNode(; theme = nothing) =
    MarkdownStrongToStyledNode(get_markdown_style(theme, :bold_font),
                               get_markdown_style(theme, :body_text))

struct MarkdownEmphasisToStyledNode <: MarkdownStyledInline
    italic_font::Any
    body_text::Any
end
MarkdownEmphasisToStyledNode(; theme = nothing) =
    MarkdownEmphasisToStyledNode(get_markdown_style(theme, :italic_font),
                                 get_markdown_style(theme, :body_text))

struct MarkdownLinkToStyledNode <: MarkdownStyledInline
    link_color::Any
    body_text::Any
end
MarkdownLinkToStyledNode(; theme = nothing) =
    MarkdownLinkToStyledNode(get_markdown_style(theme, :link_color),
                             get_markdown_style(theme, :body_text))

struct MarkdownHeadingToStyledNode <: MarkdownStyledInline
    heading_1_font::Any
    heading_2_font::Any
    heading_3_font::Any
    heading_4_font::Any
    heading_5_font::Any
    heading_6_font::Any
    heading_color::Any
    minor_heading_color::Any
    body_text::Any
end
MarkdownHeadingToStyledNode(; theme = nothing) =
    MarkdownHeadingToStyledNode(get_markdown_style(theme, :heading_1_font),
                                get_markdown_style(theme, :heading_2_font),
                                get_markdown_style(theme, :heading_3_font),
                                get_markdown_style(theme, :heading_4_font),
                                get_markdown_style(theme, :heading_5_font),
                                get_markdown_style(theme, :heading_6_font),
                                get_markdown_style(theme, :heading_color),
                                get_markdown_style(theme, :minor_heading_color),
                                get_markdown_style(theme, :body_text))

# The font that `p` holds for a heading at `level` (1-based, 1 to 6).
_get_heading_font(p::MarkdownHeadingToStyledNode, level::Int) =
    unwrap_cell(level <= 1 ? p.heading_1_font :
                level == 2 ? p.heading_2_font :
                level == 3 ? p.heading_3_font :
                level == 4 ? p.heading_4_font :
                level == 5 ? p.heading_5_font : p.heading_6_font)

# The colour that `p` holds for a heading at `level`: levels 5 and 6 are muted.
_get_heading_color(p::MarkdownHeadingToStyledNode, level::Int) =
    unwrap_cell(level >= 5 ? p.minor_heading_color : p.heading_color)

# Augment the ambient style with what this container's mode draws. There is no
# bold-italic face, so nesting keeps the innermost weight (a documented v1
# limitation).
_mode_style(p::MarkdownStrongToStyledNode, ambient::StyleText, doc) =
    StyleText(unwrap_cell(p.bold_font), ambient.color)
_mode_style(p::MarkdownEmphasisToStyledNode, ambient::StyleText, doc) =
    StyleText(unwrap_cell(p.italic_font), ambient.color)
_mode_style(p::MarkdownLinkToStyledNode, ambient::StyleText, doc) =
    StyleText(ambient.font, unwrap_cell(p.link_color))

# The pointer over the text of a container: the hand over a link, which a click
# follows, and the pointer of the container around it elsewhere.
_mode_pointer_shape(::MarkdownLinkToStyledNode, ambient) = :pointing_hand
_mode_pointer_shape(::MarkdownStyledInline, ambient) = ambient
_mode_style(p::MarkdownHeadingToStyledNode, ambient::StyleText, doc) =
    StyleText(_get_heading_font(p, clamp(doc.level, 1, 6)),
              _get_heading_color(p, clamp(doc.level, 1, 6)))

function print_document(p::MarkdownStyledInline, recursion, doc, ctx::PrinterContext)
    ambient = get_property(ctx, :md_style, unwrap_cell(p.body_text))
    style = _mode_style(p, ambient, doc)
    shape = _mode_pointer_shape(p, get_property(ctx, :md_pointer_shape, nothing))
    child_iomaps = Cell(@computation([
        print_child(recursion, child,
            with_property(with_property(make_child_context(ctx, FieldReferenceStep("content"), ElementReferenceStep(i)),
                                        :md_style, style), :md_pointer_shape, shape))
        for (i, child) in enumerate(doc.content)]))
    items = CellVector(@computation SyntaxDocument[im.output for im in child_iomaps[]])
    iomap_cell = Cell(nothing)
    paths = make_output_path_cells(doc, path -> begin
        im = iomap_cell[]
        im === nothing ? nothing : map_reference_forward(p, im, path)
    end)
    node = SyntaxNode(items; indentation=0, paths...)
    iomap = ChildrenIoMap(p, doc, node, child_iomaps)
    iomap_cell[] = iomap
    return iomap
end

# Forward is shared (input matched by the `content` field name, output is
# `::SyntaxNode`): no input-type literal is needed.
function map_reference_forward(p::MarkdownStyledInline, iomap::ChildrenIoMap, reference)
    @reference_case reference begin
        ∅ => @reference ::SyntaxNode
        proj(^(p), inner) => inner
        content{s:e}.rest... => begin
            child_i = s + 1
            iomaps = iomap.child_iomaps
            1 <= child_i <= length(iomaps) || return nothing
            child = iomaps[child_i]
            inner = map_reference_forward(child.projection, child, rest)
            inner === nothing && return nothing
            @reference ::SyntaxNode.children::CellVector[child_i].^(inner)
        end
    end
end

# The type of the node that a styled projection prints. Backward needs it for the
# folded whole-element (`∅`) form and for the owner of `content[i]`.
_get_styled_node_type(::MarkdownStrongToStyledNode) = MarkdownStrong
_get_styled_node_type(::MarkdownEmphasisToStyledNode) = MarkdownEmphasis
_get_styled_node_type(::MarkdownHeadingToStyledNode) = MarkdownHeading
_get_styled_node_type(::MarkdownLinkToStyledNode) = MarkdownLink

function map_reference_backward(p::MarkdownStyledInline, iomap::ChildrenIoMap, reference)
    node_type = _get_styled_node_type(p)
    @reference_case reference begin
        ∅ => EmptyReference(node_type)
        ::SyntaxNode.children{s:e}.rest... => begin
            child_i = s + 1
            iomaps = iomap.child_iomaps
            1 <= child_i <= length(iomaps) || return make_introduced_reference(p, iomap, reference)
            child = iomaps[child_i]
            inner = map_reference_backward(child.projection, child, rest)
            inner === nothing && return nothing
            @reference ::node_type.content::CellVector[child_i].^(inner)
        end
        __ => make_introduced_reference(p, iomap, reference)
    end
end

function map_operation_backward(p::MarkdownStyledInline, iomap::ChildrenIoMap, op::ReplaceStringRangeOperation)
    r = map_reference_backward(p, iomap, op.reference)
    (r === nothing || has_introduced_step(r)) ? nothing : ReplaceStringRangeOperation(r, op.replacement)
end

# ── MarkdownImageToStyledNode (rendered; real image via TextGraphics) ─────────
# An `alt` caption above the picture that the image holds, falling back to the url
# text when it holds none. Modelled on BookPictureToSyntaxLeaf.
#   .alt[k] → .children[1].value[k]   .url[k] → .children[2].value[k]

@projection UntrackedCell struct MarkdownImageToStyledNode
    caption_style::StyleText = get_markdown_style(nothing, :caption_text)
    placeholder::StyleText   = get_markdown_style(nothing, :marker_text)
end

# The image span: the picture file that the image holds for its url
# (`make_picture_span`), and otherwise the url, or a placeholder, as text. It reads
# no disk.
function _md_image_value(image::MarkdownImage, placeholder::StyleText)
    url = image.url
    file = find_held_picture(image.picture, url)
    file === nothing || return make_picture_span(file)
    TextString(isempty(url) ? "image" : String(url), placeholder)
end

function print_document(p::MarkdownImageToStyledNode, recursion, doc::MarkdownImage,
                        ctx::PrinterContext)
    alt_sel = Cell(@computation begin
        @reference_case doc.selection begin
            ::MarkdownImage.alt.rest... => @reference ::SyntaxLeaf.value::TextString.^(rest)
        end
    end)
    url_sel = Cell(@computation begin
        @reference_case doc.selection begin
            ::MarkdownImage.url.rest... => @reference ::SyntaxLeaf.value::TextString.^(rest)
        end
    end)
    alt_leaf = SyntaxLeaf(
        make_hinted_text(() -> doc.alt; empty_thunk = () -> isempty(doc.alt),
                         placeholder = "image",
                         style = p.caption_style);
        selection=alt_sel)
    img_leaf = SyntaxLeaf(_md_image_value(doc, p.placeholder); selection=url_sel)
    node = SyntaxNode(CellVector(Cell[Cell(alt_leaf), Cell(img_leaf)]); sep=TextString("\n", p.placeholder))
    SimpleIoMap(p, doc, node)
end

function map_reference_forward(::MarkdownImageToStyledNode, iomap::SimpleIoMap, reference)
    @reference_case reference begin
        ::MarkdownImage.alt.rest... => @reference ::SyntaxNode.children::CellVector[1]::SyntaxLeaf.value::TextString.^(rest)
        ::MarkdownImage.url.rest... => @reference ::SyntaxNode.children::CellVector[2]::SyntaxLeaf.value::TextString.^(rest)
    end
end

function map_reference_backward(::MarkdownImageToStyledNode, iomap::SimpleIoMap, reference)
    @reference_case reference begin
        ::SyntaxNode.children{s:_}.value.rest... => begin
            child_i = s + 1
            child_i == 1 ? (@reference ::MarkdownImage.alt::String.^(rest)) :
            child_i == 2 ? (@reference ::MarkdownImage.url::String.^(rest)) : nothing
        end
    end
end

function map_operation_backward(p::MarkdownImageToStyledNode, iomap::SimpleIoMap, op::ReplaceStringRangeOperation)
    r = map_reference_backward(p, iomap, op.reference)
    (r === nothing || has_introduced_step(r)) ? nothing : ReplaceStringRangeOperation(r, op.replacement)
end

# ── MarkdownListToStyledNode (rendered; `1.` ordered / `•` unordered) ──────────
# The marker depends on the item index + `ordered`, which the template's
# homogeneous collection cannot inject, so this is hand-written like
# YamlSequenceToBlockSyntaxNode: each item is wrapped in a node whose `open` is the
# marker. Rendered `MarkdownListItem` carries no bullet (the List supplies it).
#   .items[i].rest ↔ .children[i].content.<item-mapped rest>

@projection UntrackedCell struct MarkdownListToStyledNode
    marker_style::StyleText = get_markdown_style(nothing, :rendered_marker_text)
end

_md_list_marker(ordered::Bool, i::Int) = ordered ? "$(i). " : "• "

function print_document(p::MarkdownListToStyledNode, recursion, lst::MarkdownList,
                        ctx::PrinterContext)
    child_iomaps = Cell(@computation([print_child(recursion, item,
                                  make_child_context(ctx, FieldReferenceStep("items"), ElementReferenceStep(i)))
                               for (i, item) in enumerate(lst.items)]))
    items = CellVector(@computation begin
        ord = lst.ordered
        SyntaxDocument[
            SyntaxDelimitation(im.output;
                               opening_delimiter=TextString(_md_list_marker(ord, i), p.marker_style))
            for (i, im) in enumerate(child_iomaps[]) ]
    end)
    iomap_cell = Cell(nothing)
    paths = make_output_path_cells(lst, path -> begin
        im = iomap_cell[]
        im === nothing ? nothing : map_reference_forward(p, im, path)
    end)
    node = SyntaxNode(items; sep=TextString("\n", p.marker_style), indentation=0, paths...)
    iomap = ChildrenIoMap(p, lst, node, child_iomaps)
    iomap_cell[] = iomap
    return iomap
end

function map_reference_forward(p::MarkdownListToStyledNode, iomap::ChildrenIoMap, reference)
    @reference_case reference begin
        ∅ => @reference ::SyntaxNode
        proj(^(p), inner) => inner
        ::MarkdownList.items{s:e}.rest... => begin
            child_i = s + 1
            iomaps = iomap.child_iomaps
            1 <= child_i <= length(iomaps) || return nothing
            child = iomaps[child_i]
            inner = map_reference_forward(child.projection, child, rest)
            inner === nothing && return nothing
            @reference ::SyntaxNode.children::CellVector[child_i]::SyntaxDelimitation.content.^(inner)
        end
    end
end

function map_reference_backward(p::MarkdownListToStyledNode, iomap::ChildrenIoMap, reference)
    @reference_case reference begin
        ∅ => @reference ::MarkdownList
        ::SyntaxNode.children{s:e}.content.rest... => begin
            child_i = s + 1
            iomaps = iomap.child_iomaps
            1 <= child_i <= length(iomaps) || return make_introduced_reference(p, iomap, reference)
            child = iomaps[child_i]
            inner = map_reference_backward(child.projection, child, rest)
            inner === nothing && return nothing
            @reference ::MarkdownList.items::CellVector[child_i].^(inner)
        end
        __ => make_introduced_reference(p, iomap, reference)
    end
end

function map_operation_backward(p::MarkdownListToStyledNode, iomap::ChildrenIoMap, op::ReplaceStringRangeOperation)
    r = map_reference_backward(p, iomap, op.reference)
    (r === nothing || has_introduced_step(r)) ? nothing : ReplaceStringRangeOperation(r, op.replacement)
end

# ══════════════════════════════════════════════════════════════════════════════
# Dispatcher
# ══════════════════════════════════════════════════════════════════════════════

"""
    MarkdownToSyntax(; style::Symbol = :source, theme = nothing)

Build the Markdown → Syntax projection. `style` is `:source` (colourised raw
markdown, fully editable including markers) or `:rendered` (formatted, marker-free
— see the module docstring). The projections take the style of each role with
`get_markdown_style`, from `theme`, a `MarkdownTheme` scaled or not, or the
default styles for `nothing`.
"""
function MarkdownToSyntax(; style::Symbol = :source, theme = nothing)
    style in (:source, :rendered) || error("MarkdownToSyntax: style must be :source or :rendered, got :$style")
    get_style(name) = get_markdown_style(theme, name)
    style_marker = (style = get_style(:marker_text),)
    style_source = (style = get_style(:source_text),)
    marker_style_group = (marker_style = get_style(:marker_text),)
    pipe_style_group = (pipe_style = get_style(:marker_text),)
    if style === :rendered
        marker = get_style(:rendered_marker_text)
        return TypeDispatchingProjection(
            MarkdownInsertion     => MarkdownInsertionToSyntaxLeaf(; style_marker...),
            MarkdownText          => MarkdownStyledTextToSyntaxLeaf(; style = get_style(:body_text)),
            MarkdownCode          => MarkdownCodeToSyntaxLeaf(; tick="",
                                        value_style = get_style(:language_text),
                                        tick_style = get_style(:marker_text)),
            MarkdownThematicBreak => MarkdownThematicBreakToSyntaxLeaf(; text="────────────", style=marker),
            MarkdownEmphasis      => MarkdownEmphasisToStyledNode(; theme),
            MarkdownStrong        => MarkdownStrongToStyledNode(; theme),
            MarkdownParagraph     => MarkdownParagraphToSyntaxNode(),
            MarkdownHeading       => MarkdownHeadingToStyledNode(; theme),
            MarkdownCodeBlock     => MarkdownCodeBlockToSyntaxNode(; fence_tick="",
                                        fence_style = get_style(:marker_text), lang_style=marker,
                                        code_style = get_style(:code_text)),
            MarkdownFencedDocument => MarkdownFencedDocumentToSyntaxNode(; fence_tick="",
                                        fence_style = get_style(:marker_text),
                                        lang_style=marker),
            MarkdownQuote         => MarkdownQuoteToSyntaxNode(; open_marker="▏ ", sep_marker="\n▏ ",
                                        marker_style=marker),
            MarkdownList          => MarkdownListToStyledNode(; marker_style = marker),
            MarkdownListItem      => MarkdownListItemToSyntaxNode(; bullet="", bullet_style = get_style(:marker_text)),
            MarkdownTable         => MarkdownTableToSyntaxNode(; pipe_style_group...),
            MarkdownTableRow      => MarkdownTableRowToSyntaxNode(; pipe_style_group...),
            MarkdownLink          => MarkdownLinkToStyledNode(; theme),
            MarkdownImage         => MarkdownImageToStyledNode(; caption_style = get_style(:caption_text),
                                        placeholder = get_style(:marker_text)),
            MarkdownRoot          => MarkdownRootToSyntaxNode(; style_source...),
            Vector{Cell}          => CopyingProjection(),
        )
    end
    TypeDispatchingProjection(
        MarkdownInsertion     => MarkdownInsertionToSyntaxLeaf(; style_marker...),
        MarkdownText          => MarkdownTextToSyntaxLeaf(; style_source...),
        MarkdownCode          => MarkdownCodeToSyntaxLeaf(; value_style = get_style(:code_text),
                                    tick_style = get_style(:marker_text)),
        MarkdownThematicBreak => MarkdownThematicBreakToSyntaxLeaf(; style_marker...),
        MarkdownEmphasis      => MarkdownEmphasisToSyntaxNode(; marker_style_group...),
        MarkdownStrong        => MarkdownStrongToSyntaxNode(; marker_style_group...),
        MarkdownParagraph     => MarkdownParagraphToSyntaxNode(),
        MarkdownHeading       => MarkdownHeadingToSyntaxNode(; hash_style = get_style(:heading_marker_text)),
        MarkdownCodeBlock     => MarkdownCodeBlockToSyntaxNode(; fence_style = get_style(:marker_text),
                                    lang_style = get_style(:language_text), code_style = get_style(:code_text)),
        MarkdownFencedDocument => MarkdownFencedDocumentToSyntaxNode(;
                                    fence_style = get_style(:marker_text),
                                    lang_style = get_style(:language_text)),
        MarkdownQuote         => MarkdownQuoteToSyntaxNode(; marker_style_group...),
        MarkdownList          => MarkdownListToSyntaxNode(),
        MarkdownListItem      => MarkdownListItemToSyntaxNode(; bullet_style = get_style(:marker_text)),
        MarkdownTable         => MarkdownTableToSyntaxNode(; pipe_style_group...),
        MarkdownTableRow      => MarkdownTableRowToSyntaxNode(; pipe_style_group...),
        MarkdownLink          => MarkdownLinkToSyntaxNode(; bracket_style = get_style(:marker_text),
                                    url_style = get_style(:url_text)),
        MarkdownImage         => MarkdownImageToSyntaxNode(; bracket_style = get_style(:marker_text),
                                    alt_style = get_style(:alt_text), url_style = get_style(:url_text)),
        MarkdownRoot          => MarkdownRootToSyntaxNode(; style_source...),
        Vector{Cell}          => CopyingProjection(),
    )
end

# ── What this domain's natural notation is ──────────────────────────────────
# The source form, which a file, the text export and the tools write. A tab draws
# the rendered page through the rows of the module. The body of a fence is a
# document of another domain, so the notation also holds the notation of each
# other domain, and the body prints in its own notation.
function make_syntax_projection(::Type{<:MarkdownDocument}; appearance)
    markdown = MarkdownToSyntax(theme = get_scaled_theme!(appearance, MarkdownTheme))
    TypeDispatchingProjection(Pair{Type,Any}[MarkdownDocument => markdown;
                                             get_natural_entries(; appearance, excluded = MarkdownDocument);
                                             Any => markdown])
end

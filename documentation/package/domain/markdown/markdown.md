# Markdown domain

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [domain-anatomy.md](../../../design/domain-anatomy.md), [natural.md](../../platform/natural/natural.md), [serialization.md](../../platform/serialization/serialization.md)

The Markdown domain, `ProjecturedMarkdown`, holds a Markdown page as a tree of blocks and inlines. It has two presentations of one page, source and rendered, and it can hold a file of another domain as a block of the page. This document says where it differs from the [shape of every domain](../../../design/domain-anatomy.md).

<img width="396" alt="Markdown example" src="../../../asset/image/example/markdown-rendered.png">

## How it works

`MarkdownRoot` holds the page in `elements`. The blocks are `MarkdownHeading`, `MarkdownParagraph`, `MarkdownCodeBlock`, `MarkdownFencedDocument`, `MarkdownQuote`, `MarkdownList` with `MarkdownListItem`, `MarkdownTable` with `MarkdownTableRow`, and `MarkdownThematicBreak`. The inlines are `MarkdownText`, `MarkdownCode`, `MarkdownEmphasis`, `MarkdownStrong`, `MarkdownLink` and `MarkdownImage`. A container holds its children in a `CellVector` field: `content` for inlines, `elements`, `items` or `rows` for blocks. A table holds its `header` row, its body `rows`, and one alignment for each column in `alignments` (`:default`, `:left`, `:center` or `:right`). An entry of a table row is a `MarkdownParagraph`, because an entry is a run of inlines.

Each list declares the type of its elements, and a write of another type fails at the write. The block flow, the `elements` of the root, a quote and a list item, declares `Document`, so a page holds a part of any domain, such as JSON, XML, Julia code or a widget. The inline flow, the `content` of a paragraph, a heading, an emphasis, a strong and a link, declares `MarkdownDocument`. The structural places are narrow: `items` holds `MarkdownListItem`, `rows` holds `MarkdownTableRow`, and the entries of a row are `MarkdownParagraph`. Each of them also admits `MarkdownInsertion`, the intermediate state of an edit.

The domain does not use `@domain`. It declares `MarkdownDocument` by hand, and `MarkdownInsertion` has a `value::Any` field. It has no `@gestures` tables, so the structural edits of JSON do not exist here. A text edit of a field goes through the shared splice, as in every domain.

### Two presentations

`MarkdownToSyntax(; style)` selects one of two presentations:

- **`:source`**, the default, shows the Markdown text with colours. Every marker (`#`, `**`, `` ` ``, `[]()`, `- `, `>`) is a span that you can edit. All rules are `@projection_template` rules.
- **`:rendered`** shows the formatted page with no markers: large headings, bold and italic text, bullets, quote bars and the images. A container gives its font weight and size to the text below it through an ambient style in the printer context. The rules that pass this style on are hand-written; the other rules are the `:source` rules.

### The page as a stack of blocks

A page has a second route to the screen. `MarkdownRootToVerticalLayout` makes the page a `VerticalLayout` with one child for each block, and each block then goes through its own chain. The map is one step: `elements[i]` becomes `children[i]`.

A table takes this route too. The layout draws it as a `WidgetTable`: the entries of the header are its column headers, the entries of each row are a row of it, the columns share the width of the page, an entry breaks its lines at the edge of its column, and each column sits where the delimiter row says (the `align` of the column, with `:default` at the left). The widget table holds the paragraphs of the table and not copies, and the maps rename only the steps between the page and an entry: `header.elements[j]` is `column_headers[j]`, `rows[k]` is `rows[k]`, and `rows[k].elements[j]` is `cells[k][j]`. A click on a header puts the caret in its entry, as a click in a cell does; a whole column, `columns[j]`, has no place in the page, so it maps to nothing. In the syntax projection, in both presentations, a table is its source: pipes between the entries, and a delimiter row made from `alignments`.

This route exists for a block that is not Markdown. A page can hold any file document, for example a `JsonFile`, as an element. In one syntax tree that element would arrive as reflected text and would not take a click. In the layout it is drawn by its own projection inside an embed card that you can fold. `make_embed_card` makes the card once for each element and keeps it in an `IdDict`, so the fold state stays when a block is added above it. The layout maps only three operations into a card: `ReplaceSelectionOperation`, `InvokeActionOperation` and `ToggleCollapseOperation`.

A fenced document takes this route with no card: the child of the layout is its document in a `LayoutConstraint` of the width `Content`, and the document draws through the drawing row of its own domain, so a diagram draws as a diagram, at the width that it needs, up to the width of the page. The constraint holds the document cell of the block. The maps turn the step `document` into the step `child` of the constraint and back: `elements[i].document` and the path below it are `children[i].child` and the same path. The whole block is the whole drawing, and the language of the fence has no place in it.

### Links

A link follows its target with the target form of `OpenPageOperation` ([navigator.md](../../platform/navigator/navigator.md)). In the source view a press puts the caret in the text of the link, so Ctrl+click follows it and Ctrl+Shift+click opens it in a new tab; in the rendered view a plain click follows it, Ctrl+click opens a new tab, and the pointer is a hand over it. Each is an `override` rule with the condition `is_selection_change(answer)`, which takes the click back from the text that answered it with a move of its caret. The tooltip of a link shows its target. `find_navigator_target` of a page names a heading by its slug (`compute_markdown_heading_slug`, as GitHub writes an anchor), an address of the web or of mail as a `Url` (`find_web_url`), which opens outside the editor, such as in the browser, and of a `MarkdownFile` also a file beside it that exists.

A `MarkdownLink` is a link of the slice `link` ([link.md](../../platform/link/link.md)): `get_link_target` answers `Url(url)`, and `get_link_content` its inline parts. So a view that shows any link, such as `LinkToWidget`, shows a link of Markdown too.

### Images

A `MarkdownImage` holds the picture that its url names in its field `picture`, as `url => file`, where `file` is the editor's one `ImageFile` of the path. The field is view state, so no save writes it, and the text of the page names only the url. The open and each load of the page give it: `splice_held_files!` calls `splice_named_file!` for each part of a file that enters the editor, and the method of `MarkdownImage` asks the editor for the file of its url, against the folder of the page. A web url and a path of a file that is not a picture (`is_picture_file_path`) get no picture, so an image never holds a page.

The image holds its picture as a tab holds the file that it shows. `MarkdownRoot` holds each of its images while a holder holds the page: a tab holds the root as a layer, and a file document holds its edited document, so a card holds it too. So the editor watches each picture file once, and the rendered view draws each rewrite of it. The span of the rendered view is `make_picture_span(file)`: it reads no disk, it asks for the read of the file when a layout asks for its size, and the paint asks for the pixels. An image that holds no picture for its url shows the url as text.

An edit changes no hold. An image that an edit adds, or whose url an edit changes, holds no picture until the next load of the page, and it shows its url until then.

### Views

Four Markdown types have a view ([MarkdownView.jl](../../../../source/domain/markdown/MarkdownView.jl)), all subtypes of `MarkdownView <: ContentView`:

| View | Shows | Holds its children as |
| --- | --- | --- |
| `MarkdownTextView` | a `MarkdownText` | none |
| `MarkdownParagraphView` | a `MarkdownParagraph` | `content` |
| `MarkdownHeadingView` | a `MarkdownHeading` | `content` |
| `MarkdownRootView` | a `MarkdownRoot` | `elements` |

A view keeps what it shows in `viewed` and holds the views of the children under the name of the child field of its content, so `.elements[2].content[1].content{3}` is a path of the document and of its view. The caret is in the view. Every other Markdown type (the lists, the code block, the quote, the table, the link and the others) has no view, and prints as content inside a view; the caret in its text is not available there, and a caret names it only as a whole. The `collapsed` field of a Markdown type is read by no view.

A child takes the view of its own type (`make_content_view`). So an element of a `MarkdownRoot` that is a `JsonArray` takes a `JsonArrayView`, with its own caret and fold, and neither domain names the other:

```julia
root = MarkdownRoot([MarkdownParagraph([MarkdownText("The values:")]),
                     JsonArray([JsonString("a")])])
view = MarkdownRootView(root)
view.elements[1]    # a MarkdownParagraphView
view.elements[2]    # a JsonArrayView
```

The stage that prints both domains to the syntax is one table in which each domain keeps its own row (`MarkdownDocument => MarkdownToSyntax()`, `JsonDocument => JsonToSyntax()`, `Vector{Cell} => CopyingProjection()`), wrapped in a `ViewingProjection`. The view of the JSON part and the view of the Markdown document print through the same stages, and a key goes to the view of the JSON part first when the caret is in it. The view of the JSON array can also have a place of its own, such as `view.elements[2]` in a second pane, which shows the same caret and the same fold.

## The text form

`parse_markdown` reads the blocks and the inlines listed above. It reads the Markdown that the documentation tools write: a list item takes the lines below it that start no block, a run of lines indented by 4 columns is a code block with no language, a Julia admonition (`!!! note "title"` and an indented body) is a quote whose first paragraph is the title in bold, and a GitHub table is a `MarkdownTable`. A `|` escaped as `\|` is a pipe in its entry. The parser joins the lines of a paragraph with a space, so a page printed back is not always the text it was read from: a paragraph is one line, an indented code block is fenced, an admonition is a quote, and an ordered list has bullets. `MarkdownFile` is the file type, for `.md` and `.markdown`. A reference to a node in another file is a fenced code block with the language `pred-ref`, because a fence is the opaque block of Markdown.

### A fence of another domain

A fence opens with three or more backticks and closes at a line of at least as many. When its info string is one word that a natural format claims (`find_fence_file_format`, see [natural.md](../../platform/natural/natural.md)), and the parser of that format reads its code, the fence is a `MarkdownFencedDocument(language, document)`: `language` is the word as the text writes it, such as `yml`, and `document` is what the format reads, such as a `JsonObject` or Julia code. Only the error of that parse is caught. A fence of another word, of more than one word, or whose code does not parse is a `MarkdownCodeBlock`. A `markdown` or `md` fence is a page in the page, with no special case: its document is a `MarkdownRoot`. A block that code makes names the first fence name of the format of its document (`get_file_format_languages`).

The text form writes a fenced document as a fence of its language around the text form of its document. The row of the block is a template, `project(:document)` between the two fences, so the document prints through the row of its own domain, which the dispatch of the Markdown notation gives: that dispatch holds the notation of each other type that has one (`get_natural_entries`). So a print of a page builds the notation of every domain, and a print of a document of another domain builds only its own. A fence has one backtick more than the longest run of backticks in its body, and at least three. For a code block the body is its code; for a fenced document it is the strings that the document holds, and the fence of each block inside it, so a page in a page has a longer fence than each fence of the inner page. In the rendered style a fence prints no backticks, as for a code block.

A save of a page writes each fenced document in its fence. The format says that it writes a document of a natural format in its own text (`is_written_inline`), and the cut gives that node as it is (`make_inline_leaf`) to the text form.

`get_markdown_section(document, title)` returns the part of a page from a heading to the next heading of the same or a higher level. The result shares the cells of the page. It is the Markdown method of `get_document_section`, so the `section(file("a.md"), "Title")` marker of a multi-file project can name a section. A missing title and a title that occurs twice both raise an error.

### The theme

`MarkdownTheme` holds the look of the Markdown projections: the text of the markers, of the source text, of code and of a language, of the marker of a heading, of a URL and an alt text; for the rendered form the body text, the bold and the italic font, the four heading fonts, the color of a heading and of a link, the caption, the rendered markers, and the gap between the blocks of a page. Each value has
the default that the domain draws with no appearance. A projection holds its
styles as fields, and no theme; nothing in it scales or asks whether a theme is
scaled. `MarkdownToSyntax(; style, theme)` gives each projection the style of
its role with `get_markdown_style`, from `theme`, a `MarkdownTheme` scaled or
not, or the default styles for `nothing`, and the layout of a page takes
`block_gap` the same way. A heading holds the four fonts of its levels as its
own fields, `heading_1_font` through `heading_font`, and picks among them by
the level it draws. The natural registration gives the scaled theme of the
`Appearance` of the editor, so the view follows its scales, and the appearance
tab shows a section for `MarkdownTheme`.

## How it fits

`ProjecturedMarkdown` depends on the kernel and the platform. Beyond what every text domain needs, it uses the layout, graphics and widget slices for the vertical layout, the images and the embed cards. No domain depends on it.

It gives the natural notation with one method, the format of its files, and two natural rows that it gives with methods:

| Method or call | What it gives |
| --- | --- |
| `make_syntax_projection(::Type{<:MarkdownDocument}; appearance)`, with `MarkdownToSyntax` | the source form for files, text export and the tools |
| `make_natural_syntax_rows(::Val{:markdown}; appearance)` | the `:rendered` syntax for the general renderer |
| `make_natural_graphics_rows(::Val{:markdown_page}; measure, appearance)` | a `MarkdownRoot` drawn as a stack of blocks; a heading, a paragraph, a quote and a list break their lines at the page width |
| `MarkdownFileFormat`, with the extensions `.md` and `.markdown`, and `const MarkdownFile = File{MarkdownFileFormat}` | the format and its file; a new file starts as `MarkdownRoot()` |

So a file written by ProjecturEd is Markdown source, and a page in a tab is the rendered page.

## Design decisions

- **The presentation is a parameter of the projection.** The source and the rendered view are two projections of the same document, as the block and flow styles of YAML are. See [plan/done/markdown-rendered-projection.md](../../../../plan/done/markdown-rendered-projection.md).
- **A page is a stack of blocks, not only a syntax tree.** A block of another domain, or a live widget, then keeps its own projection and its own reader. The reason is in the header of `source/domain/markdown/MarkdownToLayout.jl`.
- **A section is addressed by the words of its heading.** A section keeps its address when it moves, and a rename makes the address fail with an error instead of pointing at the wrong section.
- **The reference marker is a fence.** XML uses an element and JSON a string for the same reason: each format spells a reference with its own opaque unit.

## Usage

```julia
page = MarkdownRoot([
    MarkdownHeading(1, [MarkdownText("Title")]),
    MarkdownParagraph([MarkdownText("Some "), MarkdownStrong([MarkdownText("bold")]), MarkdownText(" text.")]),
])
source   = MarkdownToSyntax()                    # style = :source
rendered = MarkdownToSyntax(style = :rendered)
section  = get_markdown_section(page, "Title")
page     = parse_markdown("# Title\n\nSome **bold** text.\n")
```

- Examples: `markdown_example` (source) and `markdown_rendered_example` (rendered, with word wrap). The factories are `make_markdown_document_example`, `make_markdown_projection_example` and `make_markdown_rendered_projection_example`.
- Test: `test_markdown()` runs the layering guard, the parser test (`test_markdown_parser()`, with excerpts of real tool answers, a parse of every guide, and a page in a `md` fence), the page wrap test, the embed card test and the page table test (`test_markdown_page_table()`). `test_markdown_fenced_document()` of `ProjecturedTest` reads a page with a JSON, a Julia, a SQL and a Markdown fence, and checks that the print parses to the same tree and that the save writes the print. It also reads a page with a `mermaid` fence, draws it, and checks that a click on an arrow of the diagram selects its message, `elements[i].document.statements[k]`.

## Limits

- No test covers the syntax projection by itself.
- The parser reads a flat list only: an indented list item is an item of the same list. It reads no hard line break, no HTML and no math, and an `<img …>` line is a paragraph of text.
- No structural gestures exist: you can edit the text of a block but not insert a block with a key.
- A save writes the document of a fence as it is, so a file that the document holds is not cut into a reference.
- A document of another domain that a page holds outside a fence, as a program can put it there, prints with no fence, so its print does not parse back to the same page.

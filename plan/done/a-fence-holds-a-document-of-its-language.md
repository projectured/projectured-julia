# A fence holds a document of its language

> **Kind:** plan · **Status:** approved by the owner on 2026-11-28; landed on `main` `b111d032e`
> on 2026-11-29, with the two markers of the click walk by the word of the owner. Written at `main`
> `bbe7a71ca`. ·
> **Stands on:** [markdown.md](../../documentation/package/domain/markdown/markdown.md),
> [natural.md](../../documentation/package/platform/natural/natural.md),
> [sequencechart.md](../../documentation/package/domain/sequencechart/sequencechart.md),
> [graph.md](../../documentation/package/domain/graph/graph.md),
> [graph-layout.md](../../documentation/package/domain/graph/graph-layout.md),
> [chart.md](../../documentation/package/domain/chart/chart.md),
> [domain-anatomy.md](../../documentation/design/domain-anatomy.md),
> [new-domain-guide.md](../../documentation/guide/new-domain-guide.md)

This plan makes a fenced code block of a Markdown page a document of the domain that claims its
language. It adds a Mermaid domain, whose sequence diagrams, flowcharts, state diagrams and pie
charts draw on the rendered page. It adds to the sequence chart and to the graph what the Mermaid
diagrams of the measured files need, with a layered layout for the graph.

## 1. The goal

1. A fence whose language a domain claims is a document of that domain in the page. A fence of
   another language stays a `MarkdownCodeBlock`.
2. A save of a page writes each such document as a fence of its language, and `parse_markdown` of
   the save gives the same tree.
3. A `mermaid` fence draws its diagram on the rendered page. Each of the 203 Mermaid fences of §4
   draws.
4. A click on a part of a drawing selects the statement of the diagram that the part shows.

## 2. The decisions of the owner

**2026-11-28**, in the conversation that wrote this plan. The owner showed a `sequenceDiagram`
fence on a rendered page, which draws as text, and asked how to make it a real diagram.

- **Diagrams in general:** "we should support markdown diagrams in general, no?"
- **Every fence:** each fence that a domain claims becomes a document of that domain, also `json`,
  `julia` and `sql`, not only the diagram fences. The answer was "Yes" to that question, which
  named the cost: a save writes the domain's own form of the code.
- **The kinds of diagram:** all four kinds (sequence diagram, pie chart, flowchart, state diagram),
  with the layered layout of the graph in this plan. The answer was "Option 3".
- **The rendered page:** a diagram block shows only the drawing, as GitHub shows it. The answer was
  "Option 2 is good for now". So no view in a tab shows the text of a diagram now.
- **The fence names:** each format declares the names that a fence uses for it. This is a new
  generic function of a format, and the fixed maps of the assistant and of the conversation go.
  The answer was "Agreed" to that option. The name `get_file_format_languages` is a proposal of
  the assistant (D1).
- **The approval:** "Yes, and keep me posted with example images how past mermaid fences would
  render with the changes". So the work sends images of measured fences as the drawings change
  (§6, "The order of the work").
- **The edits, in work:** "you don't have to implement every editing operations now just the
  simple ones". So the new documents and drawings take a click that selects a part, the text edit
  of an existing text field, and what an existing operation needs to stay correct. They take no new
  structural edit (an insert, a delete or a move of a statement, a frame, a note or a group) and no
  new gesture or key for one.
- **The Julia printer, in work:** step 2 found that 118 of the 2361 `julia` fences that become
  documents print back to other code, because the printer of the Julia domain changes it: for
  example `using ..X` prints `using ....X`, and `y = @isdefined(x) ? 1 : 2` prints
  `y = @isdefined x ? 1 : 2`. The same faults change a `.jl` file that the editor saves on `main`.
  Asked whether this plan gets a step that fixes them, the owner answered "Yes one more step for
  Julia fixes" (step 8).
- **An element of a list, in work:** after the first fixes of step 8, about 14 fences still
  differ because a macro call with no parentheses stands before a comma, as
  `f(@reference entries, g(x))`, and Julia gives it the rest of the list. A template collection
  can not choose the printer of one element, as `project(:field; as = …)` does for one field.
  Asked how the printer gets that choice (the kernel, a form kept in the tree, or a limit), the
  owner answered "Option 1": the template `collection(:field)` of the kernel takes `as = …` for
  each element, as `project` does. `source/kernel/projection/ProjectionTemplate.jl` is not
  sealed.
- **The option of the kernel goes, 2026-11-28:** the Julia printer took its list rule from the
  composition `NestingProjection`, so the option `as` of `collection` had no caller. Asked whether
  to remove it, the owner answered "Yes, remove it".

**2026-11-03**, recorded in [a-markdown-page-prints-back-its-text.md](a-markdown-page-prints-back-its-text.md):
a save is the print of the tree. The tree keeps no original text and no layout. A body that the
tree can not represent does not parse, and stays text.

## 3. Today (checked at `bbe7a71ca`)

No step changes a file under `source/kernel/`, and `SEALING.md` seals only files there.

| Fact | Where |
| --- | --- |
| The parser reads a fence of three backticks into `MarkdownCodeBlock(language, code)`, with the whole info string as `language`. It treats no language in a special way. A fence of four backticks is read as paragraphs. | `source/domain/markdown/MarkdownParser.jl:247-257` |
| `MarkdownCodeBlock` holds `language`, `code` and `collapsed`. | `source/domain/markdown/MarkdownDocument.jl:127` |
| The file format names the language `pred-ref` for a reference to another file. | `source/domain/markdown/MarkdownFile.jl:17-43` |
| The block list `elements` of a page declares `Document`, so a page can hold a document of any domain. Its view is the view of its domain. | `markdown.md` "How it works" and "Views"; `test/projectured/projection/MarkdownJsonViewTest.jl:16-27` |
| The text form `:source`, which a save prints, has rows only for the Markdown types. No row writes a block of another domain as a fence. | `source/domain/markdown/MarkdownToSyntax.jl:658-680` |
| The rendered page passes a block that is not a file to the layout as it is, and the drawing row that its domain registers draws it. A file block stands in an embed card. | `source/domain/markdown/MarkdownToLayout.jl:44-50`, `:70`; `source/domain/markdown/MarkdownModule.jl:59-76` |
| `find_file_format(name::Symbol)` finds a format by an extension without its dot, and `parse_natural_text(name, text)` parses with it. No format declares a language name. | `source/platform/serialization/FileFormat.jl:115`, `:284`, `:322`; `source/platform/natural/NaturalNotation.jl:82-85`, `:161` |
| The assistant maps a fence language to an extension and back with fixed code: `julia` and `jl`, `markdown` and `md`, `yml` and `yaml`. It parses a fence of a model answer with that map. | `source/platform/assistant/AssistantTurn.jl:204-227`, `:1285` |
| The conversation keeps a third fixed map, `FORMAT_LABELS`, for the label of a format. | `source/platform/conversation/ConversationToWidget.jl:113-175` |
| The Julia tree keeps every comment, so a `julia` fence keeps its comments as a tree. | `documentation/package/domain/julia/julia.md:16`, `:30` |
| No domain prints into a sequence chart. | `sequencechart.md` "How it fits" |
| A sequence chart arrow kind has `line_style` (`:solid`, `:dashed`, `:dotted`) and `arrowhead::Bool`. It has no open head and no cross. | `source/domain/sequencechart/SequenceChartDocument.jl:336-352` |
| A sequence chart can hide its time scale (`SequenceChartGutter.visible`). Rows of one ordinal share a place on the time axis, so one occurrence can stand on several lanes. It has no note box and no frame. | `SequenceChartDocument.jl:74-79`, `:380-385` |
| A sequence chart draws at a fixed size, 900 × 520 pixels by default, and fits the whole trace into it. | `source/domain/sequencechart/SequenceChartPlotToGraphics.jl:39-63` |
| A graph vertex holds a `content` document and has no shape: each box is a rounded rectangle. An edge has `directed`, which draws a head at the target, and a `label`. No edge is dashed, and a self loop draws nothing. | `source/domain/graph/GraphDocument.jl:46`, `:71`, `:121`; `graph.md:207` |
| The engines are `GridEmbedding`, `FruchtermanReingoldLayout`, `AdaptagramsLayout` and `DeferredLayout`. None is layered. `GraphLayout.direction`, `node_sep` and `rank_sep` are fields that no stage reads. The engine is a field of the projection. | `graph-layout.md` "The engines"; `source/domain/graph/GraphLayout.jl:91-92`; `graph.md:205` |
| A state machine draws through a graph: `FsmDiagramToGraph` prints a `GraphGraph` and maps a state to its vertex and back. | `source/domain/fsm/FsmDiagramToGraph.jl:95-97` |
| A chart draws a pie from `ChartPieSeries(label, categories, values)`. | `source/domain/chart/ChartDocument.jl:383` |

## 4. The measurement

The assistant measured on 2026-11-28 with two Python scripts outside the repository, which read
the `.md` files and run no code of the editor.

**The fence languages.** 2743 `.md` files in `projectured-julia`, `omnet-julia`, `inet-julia`,
`inet-cpp` and `ghci-baseline-catch-up`:

| Language | Fences | A domain claims it after step 1 |
| --- | --- | --- |
| `julia` | 2603 | Julia |
| no language | 1096 | no |
| `sh`, `bash` | 471 | no |
| `mermaid` | 202 | Mermaid (step 3) |
| `cpp`, `c++`, `c` | 159 | no: the format of C++ sources is not a natural format |
| `pred-ref` | 133 | no: the marker of a reference |
| `ned`, `ini` | 88 | the NED and INI domains of omnet-julia, by their extensions |
| `markdown`, `md` | 36 | Markdown |
| `json` | 26 | JSON |
| `sql` | 9 | SQL |
| `rst` | 2 | reStructuredText |

**The Mermaid statements.** 203 Mermaid fences in the folders above and in `baseline-catch-up`,
`omnet-team` and `projectured.github.io`. Each count is of fences, not of statements:

| Kind | Fences | Statements and forms, with the count of fences that use each |
| --- | --- | --- |
| `sequenceDiagram` | 113 | `participant X as text` 94; messages `->>`, `-->>` and `--x` (`--x` in 14); `Note over X: text` and `Note over X,Y: text` (two lanes in 43); frames `alt` with `else` 26, `opt` 1 |
| `flowchart` | 85 | `flowchart TD` 41, `LR` 40, `TB` 4; boxes `[text]`, `{text}` 28, `(text)` 1; quoted text 73; `<br/>` in a text 53; links `-->`, `---` 4, `-.->` 4, `<-->` 2, a text as `\|text\|` or `-- text -->`; chains `A --- B --- C`; `subgraph` 14 |
| `stateDiagram-v2` | 5 | transitions with `[*]` and `: text` 5; `state "text" as X` 2; `note right of X: text` 2 |

No measured fence uses `activate`, `loop`, `actor`, `autonumber`, `classDef`, `style`, `click`, a
`%%` comment or a composite state. No fence is a pie chart.

## 5. The design

Each item here was a proposed decision of the assistant. The owner approved them with the plan on
2026-11-28.

- **D1. The fence names of a format.** `get_file_format_languages(format)` gives the words that the
  info string of a fence uses for the format, as a tuple of strings. A save writes the first. The
  default is the extensions of the format without the dot, in their order, so YAML answers
  `("yaml", "yml")`. Julia declares `("julia", "jl")`, Markdown `("markdown", "md")` and Mermaid
  `("mermaid", "mmd")`. `find_fence_file_format(language)` in the natural slice gives the natural
  format whose names hold the word, or `nothing`. Two formats that claim one word are an error, as
  two formats that claim one extension are. The assistant and the conversation call these two
  functions, and `_fence_language`, `_fence_extension` and `FORMAT_LABELS` go.

  *Found in step 1 (2026-11-28):* a fence name matches with no regard to case, as an extension
  does. Only natural formats count for a conflict. `CODE_FORMATS` of the conversation stays keyed
  by extension, because the evaluator compares the name of a format with `:jl`; only the label
  takes the fence name. Each label and each fence of a format of this repository gives the same
  text as before.
- **D2. The parse of a fence.** If the info string is one word, `find_fence_file_format` finds a
  format for it, and `parse_document_string` of that format reads the code, the block is that
  document. Otherwise it is a `MarkdownCodeBlock`. An info string of more than one word stays a code
  block, because the tree can not hold the other words. A parse that fails raises an error in the
  parser of the domain, and the Markdown parser catches only the error of that call.
- **D3. The print of a fence.** The `:source` text form has a row for a block of the page that is
  not a Markdown block: an opening fence with the first name of its format, the text form of its
  domain, and a closing fence. A fence has more backticks than the longest run of backticks in its
  body. The parser reads a fence of three or more backticks, closed by a line of at least as many.
  The body comes from the rows of the domains through the dispatch of the recursion. The row builds
  no projection in a print.

  *Found in step 2 (2026-11-28), and how D3 holds:* three facts that this plan did not name.
  1. The natural chain (`_make_natural_chain`, which `make_document_string` and
     `print_natural_text` build) dispatches only the stage of the domain of the document, and a
     `TypeDispatchingProjection` has no fallback. So a page that holds a JSON block does not print.
     The first stage now dispatches the stage of the domain, then the rows of
     `get_natural_entries`, then the stage for any other type. These are the rows that a tab
     already uses. No reflection row is added, so a type with no row still fails. (The second
     run of the land, 2026-11-29, moved these rows into the Markdown notation, for their cost.)
  2. A row of the type table can not print the fence, because its body would dispatch back to
     itself, and the `collection(:elements)` of a template can not wrap one element. A page
     printer written by hand loses what the template reader does: it gives a key to the child that
     has the focus, and it carries an answer up through the override rules of the parts, which is
     how Ctrl+click follows a link in the source view. Its entry is private to the kernel. So the
     fence is a block of the page (the change of D2 below), and the page and the quote stay
     templates.
  3. A save cuts the page into a copy first (`FileCut.jl`), and the copy keeps a node of another
     domain only where `is_written_inline` of the format says so. Markdown declared none, so the
     save of a page with a `julia` block would refuse to write. Markdown now answers `true` for a
     node whose natural format exists, and `make_inline_leaf` answers the node, which the fence
     block prints. A `.pred` file uses the same seam and writes a text leaf. A held file inside
     such a node is a limit of this design.

  *D2 changed in work (2026-11-28, by the assistant), from fact 2:* the block **holds** the
  document. `MarkdownFencedDocument(language, document)` stands beside `MarkdownCodeBlock`.
  `language` keeps the word that the text wrote, so a `yml` fence saves as `yml`; a block that a
  program makes takes the first name of its format. Its `:source` row is a template: an opening
  fence, `project(:document)` through the rows of item 1, a closing fence. The fence has more
  backticks than the longest run in the body: the longest run in the strings that the document
  holds, and for a Markdown body one more than its longest fence. The rendered page draws the
  `document` of the block, and both maps of the layout add and drop the one step `.document`, as
  they do for the embed card. A document of another domain that a page holds outside a fence, as
  a program can put it there, prints with no fence: a limit. The decision of the owner holds: the
  body of each fence that a domain claims is a document of that domain. A change of the kernel
  that would keep the first form of D2 is not needed.
- **D4. A page in a page.** A `markdown` fence is a page in the page, with no special case: a
  `MarkdownRoot` is not a Markdown block, so D3 writes it as a fence. The rendered page draws it as
  a page. With the change of D2, the block is `MarkdownFencedDocument("markdown", MarkdownRoot(…))`.
- **D5. The Mermaid domain.** `ProjecturedMermaid`, with its example and test packages, depends on
  `ProjecturedSequenceChart`, `ProjecturedGraph` and `ProjecturedChart`. `MermaidFileFormat` takes
  `.mmd` and `.mermaid`. `parse_mermaid` reads the first line to find the kind, and reads the
  statements of §4:
  - `MermaidSequenceDiagram`: `MermaidParticipant`, `MermaidMessage` with its line (`:solid`,
    `:dashed`) and its head (`:filled`, `:open`, `:cross`, `:none`), for all eight arrows of
    Mermaid, `MermaidNote` over one or two participants or beside one, and `MermaidFrame` of a
    kind (`alt`, `opt`, `loop`, `par`, `critical`, `break`) with its sections (`else`, `and`,
    `option`). The six frames share one structure, so all six cost what two cost.
  - `MermaidFlowchart`: a direction, `MermaidNode` with its shape and text, a link statement that
    holds a chain of nodes and `MermaidLink`s (line `:solid`, `:dotted` or `:thick`; heads
    `:none`, `:target` or `:both`; an optional text), and `MermaidSubgraph`.
  - `MermaidStateDiagram`: transitions, with `[*]` as the start or the end; a state with its
    description; `MermaidStateNote`.
  - `MermaidPieChart`: `showData`, the title and the slices.

  A statement names a participant, a node or a state by its name, as the text does. A statement
  that §4 does not list makes the parse fail, so its fence stays text. A `<br/>` in a text is a
  line break in the tree. The text form `MermaidToSyntax` writes each statement in the form that
  most of the measured fences use. Step 3 measures these forms and records them here.
- **D6. The sequence chart.** Four additions, for the needs of §4:
  - `SequenceChartArrowKind.arrowhead::Bool` becomes `head::Symbol`: `:filled`, `:open`, `:cross`
    or `:none`.
  - The event symbol `:note` draws the label of the event in a box on its lane. The events of one
    ordinal and one note kind draw one box from the first to the last of their lanes.
  - `SequenceChartFrames`, a table of columns as the arrows are, holds for each frame its first and
    last event row, its kind, its text and its sections, each with a first event row and a text. A
    frame draws a box over the lanes of its events, the kind in a tab at the top-left corner, and a
    dashed line with the text at each section. `.row(k)` names a frame, as it names an arrow.
  - With `width = nothing` and `height = nothing`, the chart takes the size that it needs: two
    neighbouring lanes stand as far apart as the widest label between them, and each step is as
    high as its label lines. The size of the canvas is a computed cell, as the size of a graph is.

  *Added in step 4 (2026-11-28, by the assistant):* the Mermaid track counted 78 lines of the
  measured diagrams that are a message from a participant to itself. Its arrow joins two events on
  one lane and one ordinal, so it has no length. Such an arrow draws as a loop on the right side of
  its lane in the vertical orientation, and below the lane in the horizontal one, with its head and
  its label beside the loop. Its step is high enough for the loop. In work: today such an arrow
  takes `route = :arc` with no length, and the cover check drops it, so it draws nothing. An arc
  whose two ends share a place becomes `route = :loop`, as long as an arc is high (about 22
  pixels), so the cover check keeps it. A lane keeps the room that its loops and their labels need
  after it, and a frame reaches around the loops in its rows.
- **D7. The graph.** Six additions, for the needs of §4:
  - `GraphGraph.direction`: `nothing`, the default, or `:tb`, `:bt`, `:lr`, `:rl`, the values that
    `GraphLayout.direction` already uses. The first stage gives it to the engine and writes it into
    the layout.
  - `GraphGraph.groups`: `GraphGroup(title, vertices, groups)`, drawn as a box with its title
    around its vertices and its inner groups.
  - `GraphVertex.shape`: `:rounded`, the default and the box of today, `:rectangle`, `:stadium`,
    `:circle`, `:diamond`, `:start` (a filled dot), `:end` (a dot in a ring), and `:note`. The
    line of an edge stops at the rim of the shape.
  - `GraphEdge.line_style`: `:solid`, `:dashed`, `:dotted` or `:thick`. `GraphEdge.source_head`
    draws a head at the source too. `directed` stays the head at the target, so the state machine,
    the process and the research map do not change.
  - A self loop draws as a loop on one side of its box.
  - A text with line breaks in a vertex draws each line. Step 5 checks that the content of a vertex
    does so.

  *Found in step 5 (2026-11-28):* the new fields come before `selection`, so a positional
  constructor call that passes the selection moves by one field. The four such calls of this
  repository, in the state machine and the process, pass the new fields. omnet-julia and
  inet-julia make no such call. A diamond stands in a square of the width plus the height of its
  content, as Mermaid draws it. A `:start` or `:end` vertex has a box of 0 × 0 and shows no
  content. A group that the engine does not place gets a box around its vertices with a margin of
  20 pixels. A loop stands on the right side of its box, and on the bottom side in `:lr` and `:rl`.
- **D8. The layered layout.** `LayeredLayout(; node_sep, rank_sep)` in `ProjecturedGraph`, through
  `layout_graph`:
  1. It turns back each edge that a depth-first walk, from the vertices in their order, finds going
     back, so the graph has no cycle.
  2. It gives each vertex the rank of the longest path that reaches it.
  3. It puts a dummy vertex on each rank that a long edge crosses.
  4. It orders each rank with barycenter sweeps down and up, a fixed count of them. A tie keeps the
     order of the input. The vertices of a group stay next to each other in each rank.
  5. It puts each vertex as near to the median of its neighbours as `node_sep` lets it. A group
     gets room for its box and its title.
  6. It routes each long edge through its dummy vertices.
  7. It turns the result to the direction of the graph.

  The same input gives the same layout. The engine implements no constraint kind, and it does not
  become the default of `DeferredLayout`: the rows of Mermaid name it.

  *Decided in step 6 (2026-11-28, by the assistant):*
  - **A drag.** A drop of a dragged vertex writes a `:pin`, and an engine refuses a kind that it
    does not implement. So a drag of a vertex starts only when the engine of the layout implements
    `:pin`, as the list of kinds of the engine says. The vertices of a `LayeredLayout` do not drag.
    A Mermaid drawing is printed from the text of the diagram, so a drag there has no place to
    write to.
  - **The text of an edge.** The size of each edge label reaches the engine in `sizes`, keyed by
    the edge, as the boxes of the groups do; the other engines ignore it. `LayeredLayout` gives a
    labelled edge a dummy vertex of the size of its label on a middle rank, as the layout of
    Mermaid does, so a label covers no box in any direction. The drawing puts the label where the
    engine places it, and at the middle of the line by arc length when the engine gives no place.
    The measured flowcharts hold edge labels in 187 statements, and 40 of the flowcharts run from
    left to right.
  - `LayeredLayout` ignores the extent.
  - In work: `GraphLayout.constraint_kinds` holds the kinds of the engine that ran, and a press
    starts a drag only when they hold `:pin`. A layout that no engine placed still drags. The
    engine answers the box of each label in `positions`, keyed by the edge, and the first stage
    writes it into `EdgeLayout.label_box`. The ranks double only when the graph has a labelled edge
    that is not a loop, so a graph with no label keeps its ranks. A loop with a label gets half the
    size of its label more room.
- **D9. The drawings.** `MermaidSequenceDiagramToSequenceChart`, `MermaidFlowchartToGraph`,
  `MermaidStateDiagramToGraph` and `MermaidPieChartToChart` each print a document of the target
  domain. Each IO map maps a part back to its statement and forward again, after the model of
  `FsmDiagramToGraph`. The sequence diagram prints with `orientation = :vertical`, `timeline =
  :ordinal` (the send and the receipt of a message share an ordinal, so the arrow is flat) and no
  time scale. The domain registers one drawing row for each kind, a chain of its projection and the
  drawing of the target (`make_sequence_chart_projection`, `GraphToGraphics(engine =
  LayeredLayout())`, the drawing of a chart). It declares `make_syntax_projection` for its text
  form.

## 6. The steps

The work goes in worktrees that `workspace/bin/julia-worktree` makes, with a commit for each step.
Each step updates the guides that its change makes wrong. A guide under `documentation/` names no
private repository.

**The order of the work** (a decision of the assistant, 2026-11-28). Four tracks change separate
files, so each runs in a worktree of its own and at the same time as the others:

| Track | Branch | Steps |
| --- | --- | --- |
| fence | `fence-doc` | 1, 2; then the merge of the other tracks and the end of step 7 |
| Mermaid | `fence-mermaid` | 3, then the first drawings of step 7 on the sequence chart and the graph of `main` |
| sequence chart | `fence-seq` | 4 |
| graph | `fence-graph` | 5, 6 |

The first drawings come before steps 4 to 6, so the owner sees images of measured fences early,
and each later step shows what it changes. Only the fence track edits this plan.

- [x] **Step 1. The fence names of a format (D1).** `FileFormat.jl`, `NaturalNotation.jl`, the
  files of the Julia, Markdown and YAML formats, `AssistantTurn.jl`, `ConversationToWidget.jl`.
  Check: the natural and serialization parts of `test_platform`, and the parts of the assistant
  and the conversation that read and write fences.
  *Done 2026-11-28, `07952a1fe` on `fence-doc`:* `test_file_format` 69 pass, `test_natural_notation`
  45, `test_conversation_serialization` 44; no fail, error or broken.
- [x] **Step 2. A page reads a fence as a document and writes it back (D2, D3, D4).**
  `MarkdownParser.jl`, `MarkdownToSyntax.jl`. Check: `test_markdown()`, with a new test of a page
  that holds a `json`, a `julia`, a `sql` and a `markdown` fence, a fence of two words, a fence that
  does not parse, and a body that holds three backticks: each prints back, and the parse of the
  print gives the same tree. The measurement of §4 runs the parse and the print over the 2743 files
  and records here, for each language, how many fences become documents and how many saves give
  the same tree.
  *Done 2026-11-28, `0fad37b69` and `a9ea7964e` on `fence-doc`:* `test_markdown` 367 pass (with
  the Ctrl+click test of the source view), `test_markdown_fenced_document` 14,
  `test_markdown_json_view` 49 (unchanged), `test_parse_markdown_blocks` 19; no fail, error or
  broken. The naming and export guards pass. The measurement over 2744 `.md` files (a document is a
  fence that became a `MarkdownFencedDocument`; "same" means that the block, printed alone, parses
  back to one block with the same tree):

  | Language | Fences | Documents | Same |
  | --- | --- | --- | --- |
  | `julia` | 2602 | 2361 | 2243 |
  | `markdown` | 37 | 37 | 34 |
  | `json` | 26 | 14 | 13 |
  | `sql` | 9 | 7 | 7 |
  | `rst`, `md` | 4 | 4 | 4 |

  241 `julia` and 12 `json` fences do not parse, so they stay code blocks. Each fence whose block
  prints back to another tree does so because of a print fault of its domain, not of the fence:
  118 in Julia (see the open point below), one empty JSON string that prints its placeholder, and
  three ordered lists that print as bullets (both named in
  [a-markdown-page-prints-back-its-text.md](a-markdown-page-prints-back-its-text.md)). 656 pages
  hold a fenced document, and the whole save of 166 of them parses back to the same page; the
  others also differ for the print faults of that pending plan.
- [x] **Step 3. The Mermaid domain (D5).** The three packages, the documents, `parse_mermaid`, the
  text form, `MermaidFileFormat`, and the wiring that the guide for a new domain lists: the lists of
  `ProjecturedAll` and of the binary, `[auto-integration]`, `ProjecturedTest` and
  `environment/all`. Check: `test_mermaid()` with the parser test and the test of the print; all
  203 measured fences parse, and each prints back to a text that parses to the same tree;
  `test_repository()`.
  *Done 2026-11-28, `db4935909` on `fence-mermaid`:* `test_mermaid()` 177 pass with the first
  drawings, `test_package_graph` 589; no fail, error or broken; the naming, export, argument,
  style, tree and documentation guards pass. `test_repository()` runs at the land. All 203 fences
  parse and print back to the same tree, and 174 print back byte for byte. The other 29 differ in
  a node text with no quotes (13 fences), `TB` (4), a blank line (4), an indent of two spaces (4),
  a quoted link text (4), a link text between the two halves of the link (3), a space before `]`
  (2). The print writes an indent of 4 spaces (199 fences), a message arrow with no space around it
  (611 lines) and `: ` after it, `Note over A,B`, a node text in quotes (72 of 85 flowcharts), a
  link text as `-->|text|` for every line style, quoted only when it holds a bracket, a bar or a
  quote, `TD`, `<br/>`, and spaces around links and transitions. A new `.mmd` file starts as an
  empty `sequenceDiagram`. The structural edits are not built, by the word of the owner: no
  `@domain`, no insertion leaf, no add, delete or move. No measured fence uses `(text)`; §4 counted
  one by mistake.
- [x] **Step 4. The sequence chart (D6).** Check: `test_sequencechart()`, with new tests of the
  heads, of a note over one and over two lanes, of a frame with sections, and of the size that the
  chart needs.
  *Done 2026-11-28, `4747a9104` on `fence-seq`:* `test_sequencechart()` 562 pass, of them 77 in
  the new part `test_sequencechart_diagram`; no fail, error or broken; the naming, export, argument
  and style guards show no new fault. Details: the kind of a frame is a text column, and the text
  columns are named `labels`, as for the arrows and the events; the count of frames is private,
  because the kernel exports `get_frame_count`; an event kind with `visible = false` draws no dot
  at the ends of a message; at the natural size a zoom still works in the same body; an arrow label
  between two steps takes half its length from each. At the natural size, a step is as long as its
  labels in every mode, so a chart in `:time` or `:nonlinear` mode loses its time distances there:
  a limit, because only the Mermaid print uses the natural size.
- [x] **Step 5. The graph (D7).** Check: `test_graph()`, with new tests of the shapes, the line
  styles, the two heads, the self loop, a group and a text of two lines in a box; `test_fsm()`,
  `test_process()` and `test_research()`, which build graphs.
  *Done 2026-11-28, `f547e8b6c` on `fence-graph`:* `test_graph` 862 pass and 8 broken (the markers
  of the drag and the scroll pane that `main` has), `test_fsm` 273, `test_process` 317,
  `test_research` 388; no fail or error; the guards find nothing on a new line. omnet-julia and
  inet-julia make no call that the new fields break, and their engines ignore the new entries of
  `sizes`. A string with a line break in a vertex draws two lines with the renderers of today. A
  stadium stands in `w + h/2` × `h`, a circle in the square of the diagonal, a diamond in a square
  of `w + h`; content stands in the middle of a box that its shape made larger; an unknown shape
  or line style throws an `ArgumentError`. The title of a group stands in the middle of its top, on
  a rectangle of the fill of the group. The first stage prints each edge label and group title once
  more, to measure it.
- [x] **Step 6. The layered layout (D8).** Check: new tests of the engine: each edge that is not
  turned back goes from a lower rank to a higher one, no two boxes overlap, the vertices of a group
  stay together, the crossings of fixed graphs stay under a fixed bound, the same input gives the
  same layout in each direction, and a graph of 300 vertices takes less than a fixed time.
  *Done 2026-11-28, `2c8178cd0` on `fence-graph`:* tested with step 5. 12 sweeps of the order keep
  the order with the fewest crossings, then 8 rounds of placement; `node_sep/2` of room around the
  content of a group and beside a dummy vertex; a loop gets `node_sep` of room and half its label.
  The bound of crossings of the 14-vertex test graph is its measured count, 5. The images show two
  faults that step 7 fixes: a long edge swings far to the side, and an edge leaves a diamond at its
  side and not at its corner.
- [x] **Step 7. The drawings (D9).** Check: the projection tests of `test_mermaid()`; an example
  for each kind through `test_example`; a click on each kind of part selects its statement; all 203
  measured fences draw with no fault; the page of the screenshot of the owner in a real editor
  window, at density 1 and at density 2.
  *The first part is done, `7ed7fb796` and `3e2df9aa0` on `fence-mermaid`:* the four stages on the
  chart and the graph of `main`, one colour for all arrows, all 203 fences draw with no fault,
  `test_mermaid()` 177 pass. All four tracks are on `fence-doc` since 2026-11-28, as copies of their
  commits. What remains: the Mermaid format declares its fence names; the stages use the note
  kind, the frames, the heads, the loop of a message to itself on one ordinal, the natural size, the
  shapes, the direction, the groups, the line styles and `LayeredLayout`; the layered layout keeps
  a long edge straight, an edge leaves a shape at the side that faces the flow (a diamond at its
  corner), and two edges between the same boxes take two lines; a `mermaid` fence draws on a
  rendered page.
  *The second part is done, 2026-11-28, `2c00a7be2` to `78af05e63` on `fence-doc`:* all of what
  remained. Tests on the combined branch: `test_mermaid` 210 pass, `test_graph` 947 and 8 broken
  (the markers of `main`), `test_markdown` 367, `test_sequencechart` 568, `test_fsm` 273,
  `test_process` 317, `test_research` 388, `test_markdown_fenced_document` and
  `test_markdown_json_view` 72; no fail or error; the six guards pass. On the 85 flowcharts, the
  old layout against `LayeredLayout`: boxes that overlap 0 and 0, labels on a box or a label 0
  and 0 of 190, edges across a box that is not one of their ends 47 and 4 of 555 (the 4 are in two
  fences, each copied into two repositories). All 203 fences draw with no fault. Details:
  - The text of a node, an edge label and a group title breaks its lines at 200 pixels, as
    Mermaid wraps it. The existing `WordWrapping` stage wraps at its `max_width` with no width
    offered, so the graph still gives content no room and a diamond follows the wrapped text.
  - The parser reads the node forms `[]`, `()`, `{}` and a bare name, the forms that the measured
    fences use; `([])` and `(())` have no mapping. A node belongs to the first subgraph that ends
    after it names the node, as in Mermaid.
  - A frame draws its text and the text of each section in brackets, as Mermaid does. A frame
    that holds no message and no note draws nothing. The chart of a diagram draws no hairlines.
  - `LayeredLayout` aligns only the chains of dummy vertices, and a chain moves as one to the
    middle of its two ends; it is not the full method of Brandes and Köpf. An edge leaves its box
    at a port on the side that faces the flow, at `1/(k+1)` of the side for the `k` ends there, and
    a diamond at its corner; a stub of `rank_sep/4` stands before each end.
  - A loop label stands beside its loop, and the loop gets the room of its whole label (D8 said
    half). A note of a state stands below its state, because the edge runs from the state to the
    note; it does not stand beside the state as Mermaid draws it, because each vertex takes a rank.
  - On a rendered page, the document of a fence stands in a `LayoutConstraint` that lets it take
    its own width, up to the width of the page, so the panel of a sequence chart is as wide as the
    chart. The path of the drawing of a fenced document is `children[i].child`.
  - The Mermaid stages give the title of a group the label `MermaidSubgraphToSyntaxLabel`.
  *The window check, 2026-11-28:* the application window of `make_application_window`, as
  `ApplicationTest` builds it, with the page of the screenshot in its tab, drawn offscreen at
  1600 × 1000 at density 1 and 2 (no window on the desktop of the owner, no real pointer). The tab
  draws the page, and the fence draws as the sequence diagram. A click read through the scene on
  a drawn arrow gives the selection `….MarkdownRoot.elements[13]::MarkdownFencedDocument.document
  ::MermaidSequenceDiagram.statements[7]::MermaidMessage`; ten statements answer such a click.
- [x] **Step 8. The Julia printer prints back the code that it read.** The owner added this step
  on 2026-11-28. The printer of the Julia domain gets each fault right that the 118 fences of step
  2 show: a relative `using` or `import` keeps its dots, a macro call keeps the parentheses that its
  meaning needs (as the condition of `?:`, as an operand, as an element among commas), and the
  other faults that the failures of the measurement name. The form of a print follows the form that
  most files use, as for the other printers. Check: `test_julia()`, with a test for each fault, and
  the measurement of step 2 again: each `julia` fence that becomes a document prints back to the
  same tree.
  *Done 2026-11-28, `177636b62` to `04bb1cb3a` on `fence-doc`:* the 118 fences held these kinds
  (a fence can hold several): a relative `using` or `import` loses its dots (31 fences), a line of
  one statement loses its `;` (20), a macro call among commas takes the elements after it (14), a
  macro call takes what follows it as an operand, a condition or an object (12), an operator symbol
  or field prints unquoted (12), an assignment operand loses its parentheses (10), a string does
  not escape `$` (7), a callee with `::` loses its parentheses (7), `&` prints as a call that
  Julia reads as another construct (4), a docstring of one line gets a line break (4), `\` prints
  as a call (1), `<:` in a chain of comparisons gets parentheses (1). The fixes:
  - `177636b62`: the dots, the `;`, the parentheses of an operand, a condition and an object, `$`,
    the quoted operator symbols, `&`, `|`, `\` and `<<` as operators, the parentheses of a callee
    and an assignment operand, and the docstring of one line.
  - `fc85a935b`: `JuliaMacroLiteral`, a string macro or a command in its literal form, `ref"…"`,
    `u"Mbps"`, `` `git diff` ``, with its text a bound leaf; it takes nothing after it.
  - `04bb1cb3a`: among commas a macro call prints in its call form, `@m(a)`, which ends at its
    parenthesis. `JuliaToSyntax` composes `JuliaMacroCallToCallFormSyntaxNode` with
    `NestingProjection` for the children of a call, a broadcast, an index, a tuple and an array, and
    for the value of a keyword. A macro call before `[` or `(` prints in both forms: `(@m(a))[1]`.
  - `1c3521931`: a `NestingProjection` with no element maps a reference through the projection
    that made the IoMap of its child. Through its stored recursion, the map was ambiguous with the
    template mappers when that recursion is a `RecursiveProjection`; the navigation test of a Julia
    tuple found it.

  `test_julia()` 918 pass and 1 broken (the marker of `main`); the template tests pass. The
  measurement again: 2360 of the 2361 `julia` documents print back to the same tree (2243 before
  this step). The one that differs is a string statement that the reparse makes the docstring of
  the statement after it: a limit in `julia.md`.

  *How the list gets its rule (2026-11-28):* the owner chose a template `collection(:field; as =
  …)` in the kernel (`4fa1ff231`). In work, the rules of the owner that a printer builds no
  projection in a print and that only the projection algebra holds a projection showed the way that
  this repository already has: the composition `NestingProjection(outer, inner)` gives the
  children of a list their printer from outside. So the Julia printer does not use the option of
  the kernel, and it has no caller. By the word of the owner, `f3e382e85` removes the option and
  its test, so the branch changes no kernel file.

**The land.** As `CLAUDE.md` says under "Main is green": the run of all the parts in the
worktree, with no network, and the fast parts of omnet-julia, whose NED and INI fences become
documents after step 1. Then the record of the calls of each test package that the land changed.

*Found before the land (2026-11-28):* omnet-julia and inet-julia name each package of this
repository in `[deps]` and `[sources]` of their `environment/all`, so their manifest does not know
`ProjecturedMermaid`, and `ProjecturedAll` of the branch does not load there ("ProjecturedAll does
not have ProjecturedMermaid in its dependencies"). So:
- The check before the land adds `ProjecturedMermaid` to `environment/all` of a worktree of
  omnet-julia, with a manifest resolved against the branch for the run only. A resolve outside
  `julia-worktree run` reaches the main checkout of this repository, which has no Mermaid package
  before the land, and a resolve inside it writes wrong paths, so that manifest is not committed.
- After the land of this repository, each of omnet-julia and inet-julia gets one commit: the two
  lines of `ProjecturedMermaid` in `environment/all/Project.toml` and a resolve outside
  `julia-worktree run` against the new `main`, checked for paths of five `../`. Until that commit,
  their `environment/all` does not load. The land of those commits is part of the approval of this
  land.

*Found in the first land run (2026-11-29):* the run of all the parts over `main` `d26aaf4cb` gave
793 parts, with 3 fail, 2 error and 3 crash. Each one and its fix:
- The contract of the formats asks for a workload text of each format, and the Mermaid format had
  none: a format with no workload text reads an empty text, and a Mermaid text with no diagram is
  no diagram. The fix is a workload of a `.mmd` file, as each other domain with a file has, and
  its run in the compile-ahead block of `ProjecturedMermaid`, which the package guard asks for.
  The parser stays strict, because a fence with an empty body must stay a code block.
- The coverage of the catalog asks for an atom of each document type that has a printer, and the
  sixteen Mermaid types, `MarkdownFencedDocument` and `JuliaMacroLiteral` had none. The fix is an
  atom of each; `ProjecturedExample`, which holds the registry, depends on
  `ProjecturedMermaidExample`, and the manifest of `environment/all` names it.
- The walk of the Markdown example found a text run with a line break: the closing fence. A
  syntax node makes a constant run with a break into a block of lines, but a computed run passes
  as it is, because only its value now can be read, and the length of the fence is computed from
  the body. The fix is a computed block of lines for the closing fence.
- Three workers ended by `SIGTERM` during `test_catalog`, `test_export_collisions` and
  `test_window_frame_guards`. The supervisor stops a worker with `SIGKILL`; the guard `earlyoom`
  of the machine sends `SIGTERM` when memory is low, and in the same hours the kernel ended
  processes of another job four times. They run again.
- A marker of `test_formula_frame_guards` on `main` passed. The second run below found that the
  branch is the cause.

*Found in the second run (2026-11-29),* of the fixes above and the parts near them, on `main`
`64d58600d`: the fixes pass, and three faults are new.
- **The cost of a natural print.** The marker of the formula guard passed again, with the same
  bytes: a frame of the formula task allocates 1.50 MB at 10 formulas and 4.02 MB at 1000, against
  0.84 MB and 3.68 MB on `main` from 2026-11-22 to 2026-11-27. So the ratio of 2.67 passes the
  bound of 3.0 only because each frame grew. The cause is fact 1 of D3: the key of a formula job
  prints the code with `print_natural_text`, and each call built the notation of every domain,
  0.68 MB of the 1.06 MB of one print of `A * 2`. Each test `make_natural_projection(x, :string)
  !== nothing` of the conversation and of the application paid the same. *D3 changed in work
  (2026-11-29, by the assistant):* only a page holds a fence, so the Markdown notation holds the
  rows of the other domains (`get_natural_entries(; excluded = MarkdownDocument)`), and the
  natural chain builds the notation of the domain alone, as on `main`. A print of a page still
  builds every row. A row that builds its projection at the first node of its type would remove
  that cost too, but it is a new projection of the algebra, so it is not in this plan.
- **A state with no statement of its own.** In the click walk of the state diagram, an Alt+click
  on the name of `Busy` gave the whole transition `Idle --> Busy` and no caret, and an Alt+double
  click showed its ring on the edge, away from the point. *How D9 holds for such a state
  (2026-11-29, by the assistant):* the name of the state is the field of the first statement that names it,
  `source` or `target` of a transition or `state` of a note. A click on the name puts the caret in
  that field, so the text edit of the field works in the drawing. A click elsewhere on the state
  still selects the statement.
- **A chart has no image of the whole.** In the click walk, the sequence diagram and the pie chart
  have no forward image of the document, so the walk presses nothing. The chart and the sequence
  chart of `main` map no part forward, only a caret in a text, by design; `pivot/chart_cell` and
  `statistics/frame_time_series` have the `:no_image` marker for this cause. The two Mermaid
  atoms get the same marker, which needs the word of the owner, because the fault is not of this
  branch.
- The Mermaid atoms added about 670 s to the click part of the other domains, 1551 s of its
  limit of 1800 s, so they get a click part of their own.
- One more worker ended by `SIGTERM`, in `test_text_runs_hold_no_break`, while its job used
  9.4 GB of 17 GB. The system journal is not readable here, so the sender is not known.

*Found in the run of these fixes (2026-11-29):* the formula guard, the window guards and the
catalog pass, and three faults are new.
- The caret on the name of `Busy` is right now, but an Alt+double click on it, which selects the
  field `target`, shows no band. A document holds its part of the selection, and a printer reads
  it there, but the `MermaidState` that the stage makes is in no document. So the stage wires its
  selection and its part under the pointer from the field of its statement
  (`set_output_path_computations!`), as a printer does for a part that it builds.
- The layering guard asks for `using`, not `import`, for a name that a file does not extend:
  `get_natural_entries` comes to the Markdown module through `PlatformModule`.
- A Mermaid statement alone does not read back, because a Mermaid text starts with the kind of its
  diagram. The twelve statement atoms join the fragments of `_NO_ROUND_TRIP`, as an entry of a
  JSON object and an attribute of XML do.

*Found in the land run (2026-11-29),* of all the parts at `7da3f1775` over `main` `64d58600d`:
- The run stopped at its limit of 3 h after 605 parts. Jobs of other sessions held the memory of
  the machine, so few workers ran at the same time; the sum of the times of the parts was the same
  as in the first land run. A second run took the other 190 parts, with `--skip` of the names of
  the 605, into the same record. Together: 795 parts, each `done`, 0 fail, 0 error, 3828 broken.
  The stored record of `7da3f1775` holds both runs.
- omnet-julia against the branch: `test_repository_guards`, `test_build` and
  `test_native_samples`, with 0 fail and 0 error, and, after the lists below, the fast parts
  again: 265 parts, each `done`, 0 fail, 0 error, and no stale list. Against the stored record of
  omnet-julia `main`, which ran over an older `main` here, two counts changed, the same in both
  runs of the branch: `test_task_group_pane` has one more pass and one more broken, one more turn
  of its wait loop, and `test_cosim_presentation` has 136 more passes, in the catalog walk of its
  two atoms. Neither has a fail; the second is not studied more.
- The build of `ProjecturedGraph` found that 247 of its 708 recorded calls no longer resolve, above
  the limit of 10 % (`PRECOMPILE_STALE_SHARE`), because the branch changes its types and adds the
  layered layout. `ProjecturedMermaid` has a workload and no list, so its image compiled nothing
  ahead. A probe that loads each package found that 4.2 % of the calls of `ProjecturedJulia` find
  no method, against 1.1 % for `ProjecturedJSON`, which the branch does not change. So the branch
  records the lists of `ProjecturedGraph`, `ProjecturedMermaid` and `ProjecturedJulia`, in this
  order, as a branch that changes a package does (`48ed2ee55`). Their images build with no
  warning.
- After the land, `tool/record-test-calls.jl --changed` takes the test packages of Graph, Julia,
  Markdown, Mermaid and SequenceChart. The files of `ProjecturedFSMTest` do not change, but 117 of
  its 1081 calls no longer resolve, so that recording names it too.

*The land (2026-11-29):* the owner approved the land with the two markers of the click walk.
`main` moved from `64d58600d` to `b111d032e`. omnet-julia `6446d00f1` and inet-julia `e343b56`
add `ProjecturedMermaid` to `environment/all`, each one resolved outside `julia-worktree run`, with
no path of five `../`. The recorded calls of the six test packages are `2452f52ef`: 59 parts, 0
fail, 0 error, 10 min on 8 cores.

**Not in this plan:** a view of the text of a diagram on the rendered page, an edit in a drawing,
the structural edits of the new documents (an insert, a delete or a move), the Mermaid statements and kinds that no measured fence uses, and the layered layout for the state
machine and process diagrams.

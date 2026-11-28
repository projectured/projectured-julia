# Mermaid domain

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [domain-anatomy.md](../../../design/domain-anatomy.md), [sequencechart.md](../sequencechart/sequencechart.md), [graph.md](../graph/graph.md), [chart.md](../chart/chart.md)

The Mermaid domain, `ProjecturedMermaid`, holds the diagrams that the text of a Mermaid fence or a `.mmd` file writes: sequence diagrams, flowcharts, state diagrams and pie charts. This document says which statements the domain reads, which form its text takes, and why it reads only the statements that measured diagrams use.

## How it works

### The documents

`MermaidDocument` is the abstract supertype of the documents, declared by hand. Each kind of diagram is a document that holds its statements in a `CellVector`, in the order of the text. The domain has no placeholder, no insertion and no `@gestures` table: a person edits the text of a statement in place, and no gesture adds, removes or moves a statement.

| Kind | Document | Statements |
| --- | --- | --- |
| `sequenceDiagram` | `MermaidSequenceDiagram` | `MermaidParticipant`, `MermaidMessage`, `MermaidNote`, `MermaidFrame` |
| `flowchart` | `MermaidFlowchart`, with a `direction` | `MermaidNode`, `MermaidLinkChain`, `MermaidSubgraph` |
| `stateDiagram-v2` | `MermaidStateDiagram` | `MermaidState`, `MermaidTransition`, `MermaidStateNote` |
| `pie` | `MermaidPieChart`, with `show_data` and a `title` | `MermaidPieSlice` |

- A `MermaidMessage` has a `line`, `:solid` or `:dashed`, and a `head`, `:filled`, `:open`, `:cross` or `:none`. The eight pairs are the eight arrows of Mermaid: `->>`, `-->>`, `->`, `-->`, `-x`, `--x`, `-)` and `--)`.
- A `MermaidNote` is `:over` one or two participants, or `:left` or `:right` of one.
- A `MermaidFrame` has a `kind`, `:alt`, `:opt`, `:loop`, `:par`, `:critical` or `:break`, and `sections`. Each `MermaidFrameSection` has a text and its statements. The first section starts at the keyword of the kind. A later section starts at `else` in `alt`, at `and` in `par` and at `option` in `critical`. So the six kinds share one structure.
- A `MermaidLinkChain` holds `parts` that alternate between a `MermaidNode` and a `MermaidLink`, as `A --> B --- C` writes them. A node with the shape `:none` is a bare name. A link has a `line`, `:solid`, `:dotted` or `:thick`, and `heads`, `:none`, `:target` or `:both`.
- A `MermaidNode` has a `shape`: `:rectangle` for `[]`, `:round` for `()` and `:diamond` for `{}`.
- A `MermaidTransition` names the start and the end as `[*]`.

A statement names a participant, a node or a state by its name, as the text does. A `<br/>` in a text is a line break in the tree.

### The parser

`parse_mermaid(text)` reads the kind on the first line, and one statement on each line after it that is not blank. The reader reads each statement of the table above, and no other statement. A statement that the reader does not read makes the parse fail with an error that names the line. So a Mermaid fence of such a text stays a code block. The reader reads a text in quotes as it stands, and `<br/>`, `<br>` and `<br />` as a line break.

### The text form

`MermaidToSyntax` is the text form, and `make_syntax_projection(::Type{<:MermaidDocument})` declares it. A save prints it, and so does `print_natural_text`. Each statement is one line. The statements of a frame and of a subgraph stand one level in, and a level is four spaces.

Each statement prints in the form that most of 203 measured Mermaid fences use:

| Part | Form |
| --- | --- |
| A message | `A->>B: text`, with no space around the arrow, and a space after the colon |
| A note | `Note over A,B: text` |
| A flowchart | `flowchart TD`, so `TB` prints as `TD` |
| A link | `A --> B`, with a space on each side, and `A -->\|text\| B` for a link with a text |
| A node | `A["text"]`: the text of a node always stands in quotes |
| The text of a link | without quotes, and in quotes only when it holds a bracket, a bar or a quote |
| A line break | `<br/>` |
| A transition | `A --> B: text` |

So a text of another form prints in this form, and its parse gives the same tree.

### The file

`MermaidFileFormat` takes `.mmd` and `.mermaid`, and a new file takes `.mmd`. Its string is the text form, and its parser is `parse_mermaid`. `const MermaidFile = File{MermaidFileFormat}` is its file. A new file starts as a sequence diagram with no statement. A diagram holds no reference to another file.

### The drawings

Each kind draws through a stage that prints a document of another domain. `make_mermaid_graphics_entries(; measure, appearance)` gives the four chains, and `__init__` registers them with `register_natural_graphics!(:mermaid, …)`. So a tab of a `.mmd` file and a fence of a rendered page draw the diagram.

| Kind | Stage | Drawing |
| --- | --- | --- |
| sequence diagram | `MermaidSequenceDiagramToSequenceChart` | `make_sequence_chart_projection` |
| flowchart | `MermaidFlowchartToGraph` | `GraphToGraphics` in a scroll pane, with the labels of `MermaidToSyntaxLabel` |
| state diagram | `MermaidStateDiagramToGraph` | the same as a flowchart |
| pie chart | `MermaidPieChartToChart` | `make_chart_projection` |

- **A sequence diagram** prints a vertical chart with the timeline `:ordinal` and no time scale. Each participant is a lane. A message is an arrow from an event on the lane of the source to an event on the lane of the target. The two events share one ordinal, so the arrow is flat. A message from a participant to itself takes two ordinals, so its arrow arcs on the lane. One arrow kind stands for each of the eight arrows, with the line of the message. The end of a message shows no mark. A note is an event of the kind `:note` on each lane that it names, on an ordinal of its own, and the first event holds the text. A frame draws nothing.
- **A flowchart** prints a `GraphGraph` with one vertex for each name of a node. The content of the vertex is the node statement itself: the last statement of the name that gives a shape, or else the first that names it. A link is an edge, directed when it has a head, and a link with a text is the label of its edge. A subgraph draws nothing.
- **A state diagram** prints a `GraphGraph` with one vertex for each state, one start and one end. A declared state holds its `state` statement. Each other state holds a `MermaidState` that the stage makes, and a click on it selects the first transition that names it. A transition is a directed edge, and a transition with a text is its label. A note is a vertex that holds the note, joined to its state by an edge that draws no line.
- **A pie chart** prints a `Chart` of one `ChartPieSeries`. With `showData`, each label shows its value in brackets.

Each IO map keeps the path of the statement of each part. A click on an arrow, a note or a lane selects its statement, and so does a click on a box or on the label of an edge. A selection of a statement maps on to its part. A click in the text of a box or of a label of an edge gives a caret in the text of its statement. A person edits the text of a statement in its text form, as the text of every domain: a key on a caret in a name or a text changes that field.

## How it fits

`ProjecturedMermaid` depends on the kernel, the platform, `ProjecturedSequenceChart`, `ProjecturedGraph` and `ProjecturedChart`, which draw the diagrams.

## Design decisions

- **The reader reads only the measured statements.** A statement that the reader can not represent must not become a tree that saves a different text. So a fence of such a statement stays text. See [plan/pending/a-fence-holds-a-document-of-its-language.md](../../../../plan/pending/a-fence-holds-a-document-of-its-language.md).
- **The text form prints the form of most measured fences.** The tree keeps no layout and no quotes. So the print of most fences gives their own text back.
- **A statement names its participant, node or state by name.** The text names them so, and a rename of one statement does not change the others.

## Usage

```julia
diagram = parse_mermaid("sequenceDiagram\n    A->>B: hello")
print_natural_text(diagram)              # "sequenceDiagram\n    A->>B: hello"
parse_natural_text(:mmd, "flowchart LR\n    A --> B")
```

- Examples: `make_mermaid_sequence_diagram_document_example`, `make_mermaid_flowchart_document_example`, `make_mermaid_state_diagram_document_example` and `make_mermaid_pie_chart_document_example` in `example/domain/mermaid/`, and `make_mermaid_projection_example`, the text form.
- Test: `test_mermaid()` runs the layering guard, `test_mermaid_parser()`, `test_mermaid_to_syntax()` and `test_mermaid_drawing()`.

## Limits

- The reader reads no comment (`%%`), no `activate`, no `autonumber`, no `actor`, no `classDef`, no `style`, no `click`, no composite state and no node shape other than the three of the table.
- The reader does not read `graph TD`: only `flowchart` names the kind of a flowchart.
- A text in quotes can hold no quote.
- No gesture adds, removes or moves a statement. A person edits the text of a statement in place.
- A click on the line of an edge of a graph selects nothing, as in every graph. Only an edge with a label takes a click.
- A click on a slice of a pie selects nothing: the chart names no slice of a pie.
- A note draws as a mark and a label, and a frame draws nothing. The sequence chart has no note box and no frame yet.
- A sequence diagram draws at the fixed size of the sequence chart. A flowchart and a state diagram take the force layout, and a subgraph draws no box.

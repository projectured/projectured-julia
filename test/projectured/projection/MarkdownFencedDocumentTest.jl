# A Markdown page with a fence of each of four domains: JSON, Julia, SQL and
# Markdown. A fence of two words and a fence whose code does not parse stay code
# blocks. Two bodies hold a run of three backticks: a Julia string and the fence of
# a page in the page, so their fences are longer. The page prints back, the parse
# of the print gives the same tree, and the save of the page writes the same text.
# A page with a Mermaid fence draws the diagram, and a click on a part of the
# drawing selects its statement.

using ProjecturedJSON.JsonModule: JsonArray, JsonObject
using ProjecturedJulia.JuliaModule: JuliaDocument
using ProjecturedKernel.CellModule: AbstractCell, Cell, unwrap_cell
using ProjecturedKernel.DocumentModule: Document, is_view_state_field
using ProjecturedKernel.EventModule: ModifierKeys
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.IoMapModule: IoMap
using ProjecturedKernel.OperationModule: ReplaceSelectionOperation
using ProjecturedKernel.ProjectionModule: PrinterContext, print_document, read_intent
using ProjecturedKernel.ReferenceModule: @reference, EmptyReference, strip_reference_types
using ProjecturedMarkdown.MarkdownModule: MarkdownCodeBlock, MarkdownFencedDocument,
    MarkdownFile, MarkdownFileFormat, MarkdownHeading, MarkdownRoot, parse_markdown
using ProjecturedMermaid.MermaidModule: MermaidSequenceDiagram
using ProjecturedPlatform.NaturalModule: NaturalToGraphics, print_natural_text
using ProjecturedPlatform.SerializationModule: cut_file_text, make_document_string
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedSQL.SqlModule: SqlDocument
using ProjecturedSequenceChart.SequenceChartModule: SequenceChartPlotToGraphicsCanvasIoMap

const _MARKDOWN_FENCED_PAGE = """
# Fences

```json
{"a": [1, 2]}
```

```julia
f(x) = x + 1
```

````julia
s = "```"
````

```sql
SELECT a FROM t
```

```julia repl
julia> 1 + 1
```

```json
{"a":
```

````markdown
A page in the page.

```json
[1]
```
````"""

const _MARKDOWN_MERMAID_PAGE = """
# A request

```mermaid
sequenceDiagram
    participant C as client
    participant S as server
    C->>S: GET /index.html
    S-->>C: 200 OK
```"""

# The point of `node` where `canvas` is drawn, or `nothing`.
function _find_fenced_page_canvas_place(node, canvas, ox = 0, oy = 0)
    node = node isa AbstractCell ? node[] : node
    node === nothing && return nothing
    x = hasproperty(node, :x) ? ox + Int(unwrap_cell(node.x)) : ox
    y = hasproperty(node, :y) ? oy + Int(unwrap_cell(node.y)) : oy
    node === canvas && return (x, y)
    for field in (:elements, :content)
        hasproperty(node, field) || continue
        children = unwrap_cell(getproperty(node, field))
        for child in (children isa AbstractVector ? children : (children,))
            found = _find_fenced_page_canvas_place(child, canvas, x, y)
            found === nothing || return found
        end
    end
    nothing
end

# The IO map of type `T` in the IO map tree under `root`, or `nothing`.
function _find_fenced_page_iomap(root, T::Type)
    seen = Set{UInt}()
    stack = Any[root]
    while !isempty(stack)
        value = unwrap_cell(pop!(stack))
        value isa T && return value
        if value isa IoMap
            objectid(value) in seen && continue
            push!(seen, objectid(value))
            for name in fieldnames(typeof(value))
                name in (:projection, :input, :output) || push!(stack, getfield(value, name))
            end
        elseif value isa Union{AbstractVector,Tuple}
            append!(stack, value)
        end
    end
    nothing
end

# A tree as a string of its types and its values, to compare two parses. A field
# of the state of a view is left out.
function _describe_fenced_page_tree(node)
    node isa Document || return repr(node)
    type = typeof(node)
    parts = String[]
    for name in fieldnames(type)
        is_view_state_field(type, name) && continue
        value = getproperty(node, name)
        described = value isa AbstractVector ?
            "[" * join((_describe_fenced_page_tree(child) for child in value), ", ") * "]" :
            _describe_fenced_page_tree(value)
        push!(parts, string(name, "=", described))
    end
    string(nameof(type), "(", join(parts, "; "), ")")
end

function test_markdown_fenced_document()
@testset "A fence that a natural format claims holds a document of that format" begin
    page = parse_markdown(_MARKDOWN_FENCED_PAGE)
    blocks = collect(page.elements)
    fenced(block, language, type) =
        block isa MarkdownFencedDocument && block.language == language && block.document isa type

    @testset "each fence is the block of its language" begin
        @test length(blocks) == 8 && blocks[1] isa MarkdownHeading
        @test fenced(blocks[2], "json", JsonObject)
        @test fenced(blocks[3], "julia", JuliaDocument)
        @test fenced(blocks[4], "julia", JuliaDocument)
        @test fenced(blocks[5], "sql", SqlDocument)
        # An info string of two words, and a code that does not parse.
        @test blocks[6] isa MarkdownCodeBlock && blocks[6].language == "julia repl"
        @test blocks[7] isa MarkdownCodeBlock && blocks[7].language == "json"
        # A page in the page, with a fence of its own.
        @test fenced(blocks[8], "markdown", MarkdownRoot)
        @test fenced(blocks[8].document.elements[2], "json", JsonArray)
    end

    @testset "the page prints back, and the parse of the print is the same tree" begin
        printed = make_document_string(MarkdownFileFormat(), page)
        @test print_natural_text(page) == printed
        # A fence is longer than the longest run of backticks in its body.
        @test occursin("````julia\n", printed) && occursin("````markdown\n", printed)
        @test occursin("\n```json\n[\n  1\n]\n```\n````", printed)
        @test _describe_fenced_page_tree(parse_markdown(printed)) == _describe_fenced_page_tree(page)
        # The save of the page writes each fenced document in its fence.
        @test cut_file_text(MarkdownFile("page.md", page), mktempdir()) == printed * "\n"
    end
end

@testset "A mermaid fence draws its diagram on the rendered page" begin
    page = parse_markdown(_MARKDOWN_MERMAID_PAGE)
    block = page.elements[2]
    @test block isa MarkdownFencedDocument && block.language == "mermaid"
    @test block.document isa MermaidSequenceDiagram
    # The save prints the fence back, and its parse gives the same tree.
    printed = make_document_string(MarkdownFileFormat(), page)
    @test occursin("\n```mermaid\nsequenceDiagram\n", printed)
    @test _describe_fenced_page_tree(parse_markdown(printed)) == _describe_fenced_page_tree(page)
    # The rendered page, 1250 pixels wide, draws the diagram as a sequence chart at
    # the width that the chart needs, and a click on the first arrow selects the
    # first message, under the document of the block.
    renderer = NaturalToGraphics(; measure = FontFileMeasure())
    iomap = print_document(renderer, nothing, page,
                           PrinterContext(EmptyReference(), Cell(1250), nothing, Dict{Symbol,Any}()))
    drawing = _find_fenced_page_iomap(iomap, SequenceChartPlotToGraphicsCanvasIoMap)
    @test drawing !== nothing
    @test 0 < Int(drawing.output.w) < 1000
    g, plot = drawing.geometry, drawing.input
    origin = _find_fenced_page_canvas_place(iomap.output, drawing.output)
    @test origin !== nothing
    shape = only(filter(shape -> shape.index == 1, g.shapes))
    x = origin[1] + g.body_x + (shape.c0 + shape.c1) / 2 - plot.cross_offset
    y = origin[2] + g.body_y + (shape.f0 + shape.f1) / 2
    click = Intent(MouseClick(:left, round(Int, x), round(Int, y), 1, ModifierKeys(); time = 0.0))
    operation = read_intent(renderer, nothing, click, iomap).operation
    @test operation isa ReplaceSelectionOperation
    @test strip_reference_types(operation.path) ==
          strip_reference_types(@reference(page, elements[2].document.statements[3]))
end
end

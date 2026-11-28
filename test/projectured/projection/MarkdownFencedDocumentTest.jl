# A Markdown page with a fence of each of four domains: JSON, Julia, SQL and
# Markdown. A fence of two words and a fence whose code does not parse stay code
# blocks. Two bodies hold a run of three backticks: a Julia string and the fence of
# a page in the page, so their fences are longer. The page prints back, the parse
# of the print gives the same tree, and the save of the page writes the same text.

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
end

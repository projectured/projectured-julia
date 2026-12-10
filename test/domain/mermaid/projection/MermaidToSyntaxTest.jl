# The text form of a Mermaid diagram: the text that a save writes, and its parse,
# which gives the same tree.

using ProjecturedKernel.EventModule: KeyPress
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ProjectionModule: map_reference_backward, map_reference_forward,
    print_document, read_intent
using ProjecturedKernel.ReferenceModule: @reference, is_reference_equal,
    strip_reference_types
using ProjecturedKernel.SelectionModule: replace_selection!
using ProjecturedMermaid.MermaidModule: MermaidDocument, MermaidFileFormat,
    MermaidFlowchart, MermaidLink, MermaidLinkChain, MermaidMessage,
    MermaidMessageToSyntaxNode, MermaidNode, MermaidSequenceDiagram, MermaidToSyntax,
    parse_mermaid
using ProjecturedPlatform.FileFormatModule: read_document_file, write_document_file!
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas
using ProjecturedPlatform.NaturalModule: find_natural_file_format, parse_natural_text,
    print_natural_text
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection
using ProjecturedPlatform.SerializationModule: find_file_format, get_file_format_domain,
    make_document_seed, make_document_string, parse_document_string
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: get_flat_string

# The editor that an operation of the text form runs on: the diagram alone.
mutable struct _MermaidTestEditor
    document::Any
end

function test_mermaid_to_syntax()
@testset "MermaidToSyntax" begin

# Each kind in the form that the text form prints, so each prints back byte for
# byte, and its parse gives the same tree.
texts = [
    """
    sequenceDiagram
        participant A as host A (TcpReno, no SACK)
        participant R
        A->>R: data
        R-->>A: ACK
        A--xR: lost
        A-xR: solid cross
        A->R: solid line
        A-->R: dashed line
        A-)R: async
        R--)A: dashed async
        A->>A: to itself
        Note over R: removes data
        Note over A,R: the timer expires: recover = snd_max - 1
        Note left of A: beside
        alt Before P4
            A->>R: first
            opt inner
                R->>A: second
            end
        else After P4
            R->>A: third
        else
            R->>A: fourth
        end
        loop again
            A->>R: retry
        end
        par one
            A->>R: x
        and two
            R->>A: y
        end
        critical lock
            A->>R: z
        option timeout
            R->>A: w
        end
        break stop
            A->>R: v
        end""",
    """
    flowchart TD
        A["A request<br/>arrives"] --> B{"Is the user known?"}
        B -->|yes| C["Show the page"]
        B -->|"no (retry)"| A
        C --- D("round") --- E
        C -.-> E
        C -.->|leaves it| E
        C <--> E
        C ==> E
        C === E
        C -.- E
        C <-.-> E
        C <==> E
        F["alone"]
        G
        subgraph S["A group"]
            H["inside"] --> I["also inside"]
            subgraph T
                J
            end
        end""",
    """
    flowchart LR
        A --> B""",
    """
    stateDiagram-v2
        state "Waiting for a key" as Idle
        [*] --> Idle
        Idle --> Busy: a key arrives
        Busy --> Busy
        note right of Busy: the key is read
        note left of Idle: waits
        Busy --> [*]: quit""",
    """
    pie showData
        title The fruit
        "apple" : 5
        "pear" : 8.5""",
    """
    pie
        title
        "apple" : 1""",
]

@testset "a diagram prints back to its text" begin
    for text in texts
        diagram = parse_mermaid(text)
        printed = print_natural_text(diagram)
        @test printed == text
        @test _get_mermaid_tree(parse_mermaid(printed)) == _get_mermaid_tree(diagram)
    end
end

@testset "a text in another form prints in the measured form" begin
    pairs = [
        "sequenceDiagram\n  A ->> B : hello\n  note over A, B: both" =>
            "sequenceDiagram\n    A->>B: hello\n    Note over A,B: both",
        "flowchart TB\n  A[plain text]-->B{yes or no}\n  A -. dotted .-> B\n  A -- solid --> B" =>
            "flowchart TD\n    A[\"plain text\"] --> B{\"yes or no\"}\n    A -.->|dotted| B\n    A -->|solid| B",
        "flowchart LR\n  A -->|\"quoted\"| B\n\n  A[\"one<br>two<br />three\"]" =>
            "flowchart LR\n    A -->|quoted| B\n    A[\"one<br/>two<br/>three\"]",
        "stateDiagram-v2\n  A-->B : go" => "stateDiagram-v2\n    A --> B: go",
        "pie title Fruit\n  \"apple\": 5.0" => "pie\n    title Fruit\n    \"apple\" : 5",
    ]
    for (text, form) in pairs
        diagram = parse_mermaid(text)
        printed = print_natural_text(diagram)
        @test printed == form
        @test _get_mermaid_tree(parse_mermaid(printed)) == _get_mermaid_tree(diagram)
    end
end

@testset "a line break and a quote in a text" begin
    node = MermaidNode("A", :rectangle, "one\ntwo")
    chart = MermaidFlowchart(:lr, Any[MermaidLinkChain(Any[node, MermaidLink(:solid, :target, "a|b"),
                                                            MermaidNode("B")])])
    printed = print_natural_text(chart)
    @test printed == "flowchart LR\n    A[\"one<br/>two\"] -->|\"a|b\"| B"
    @test _get_mermaid_tree(parse_mermaid(printed)) == _get_mermaid_tree(chart)
end

@testset "a .mmd file reads and writes the text form" begin
    format = find_file_format(".mmd")
    @test format isa MermaidFileFormat
    @test find_file_format(".mermaid") isa MermaidFileFormat
    @test get_file_format_domain(format) === MermaidDocument
    @test find_natural_file_format(MermaidFlowchart(:lr, Any[])) isa MermaidFileFormat
    @test make_document_seed(MermaidDocument) isa MermaidSequenceDiagram
    @test print_natural_text(make_document_seed(MermaidDocument)) == "sequenceDiagram"
    text = texts[4]
    diagram = parse_document_string(format, text)
    @test make_document_string(format, diagram) == text
    @test _get_mermaid_tree(parse_natural_text(:mmd, text)) == _get_mermaid_tree(diagram)
    path = joinpath(mktempdir(), "machine.mmd")
    write_document_file!(diagram, path)
    @test read(path, String) == text * "\n"
    @test _get_mermaid_tree(read_document_file(path)) == _get_mermaid_tree(diagram)
end

@testset "a caret in the text form maps to the field" begin
    message = MermaidMessage("A", "B", "hello")
    projection = MermaidMessageToSyntaxNode()
    iomap = print_document(projection, message)
    caret = @reference(message, text{2})
    forward = map_reference_forward(projection, iomap, caret)
    @test forward !== nothing
    @test is_reference_equal(strip_reference_types(map_reference_backward(projection, iomap, forward)),
                             strip_reference_types(caret))
    diagram = make_mermaid_sequence_diagram_document_example()
    view = make_mermaid_projection_example(; measure = FixedMeasure(8, 12, 4, 0))
    @test print_document(view, diagram).output isa GraphicsCanvas
end

@testset "the caret at the end of a name is on the name" begin
    # An arrow, a link or the `end` of a subgraph follows the name.
    projection = ChainingProjection(RecursiveProjection(MermaidToSyntax()), RecursiveProjection(SyntaxToText()))
    subgraph_text = "flowchart LR\n    subgraph S\n        A --> B\n    end"
    for (text, make_path) in (
            "sequenceDiagram\n    A->>B: hello" => diagram -> @reference(diagram, statements[1].source{1}),
            "sequenceDiagram\n    A->>B: hello" => diagram -> @reference(diagram, statements[1].target{1}),
            "stateDiagram-v2\n    A --> B" => diagram -> @reference(diagram, statements[1].source{1}),
            subgraph_text => diagram -> @reference(diagram, statements[1].statements[1].parts[1].name{1}),
            subgraph_text => diagram -> @reference(diagram, statements[1].statements[1].parts[3].name{1}))
        diagram = parse_mermaid(text)
        path = make_path(diagram)
        iomap = print_document(projection, diagram)
        @test get_flat_string(iomap.output) == text
        caret = map_reference_backward(projection, iomap, map_reference_forward(projection, iomap, path))
        @test strip_reference_types(caret) == strip_reference_types(path)
    end
end

@testset "a key in the text of a statement edits the text" begin
    view = make_mermaid_projection_example(; measure = FixedMeasure(8, 12, 4, 0))
    diagram = parse_mermaid("sequenceDiagram\n    participant A as host\n    A->>B: hello")
    replace_selection!(diagram, @reference(diagram, statements[2].text{5}))
    iomap = print_document(view, diagram)
    operation = read_intent(view, nothing, Intent(KeyPress('!'; time = 0.0)), iomap).operation
    @test operation !== nothing
    evaluate_operation(_MermaidTestEditor(diagram), operation)
    @test diagram.statements[2].text == "hello!"
    replace_selection!(diagram, @reference(diagram, statements[1].name{1}))
    iomap = print_document(view, diagram)
    operation = read_intent(view, nothing, Intent(KeyPress('X'; time = 0.0)), iomap).operation
    evaluate_operation(_MermaidTestEditor(diagram), operation)
    @test diagram.statements[1].name == "AX"
    @test print_natural_text(diagram) == "sequenceDiagram\n    participant AX as host\n    A->>B: hello!"
end

end
end

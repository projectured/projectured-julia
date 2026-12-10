# The reader of the text of a Mermaid diagram: each statement that it reads, and
# a statement that it does not read.

using ProjecturedKernel.DocumentModule: Document
using ProjecturedMermaid.MermaidModule: MermaidFlowchart, MermaidFrame, MermaidLinkChain,
    MermaidNode, MermaidParticipant, MermaidPieChart, MermaidSequenceDiagram,
    MermaidStateDiagram, MermaidSubgraph, parse_mermaid
using ProjecturedPlatform.CollectionModule: CellVector

# A document as plain values: its type and the value of each field but the paths,
# with each element of a list in its place, so that two trees compare by value.
function _get_mermaid_tree(value)
    value isa Union{CellVector, AbstractVector} && return Any[_get_mermaid_tree(element) for element in value]
    value isa Document || return value
    names = [name for name in fieldnames(typeof(value)) if !(name in (:selection, :mouse_target))]
    (nameof(typeof(value)), [name => _get_mermaid_tree(getproperty(value, name)) for name in names]...)
end

function test_mermaid_parser()
@testset "parse_mermaid" begin

@testset "a sequence diagram" begin
    diagram = parse_mermaid("""
        sequenceDiagram
            participant A as host A (no SACK)
            participant B
            A->>B: data
            B-->>A: ACK
            A--xB: lost
            A-xB: solid cross
            A->B: solid open line
            A-->B: dashed open line
            A-)B: async
            B--)A: dashed async
            Note over A: one lane
            Note over A,B: two lanes
            Note right of B: beside
        """)
    @test diagram isa MermaidSequenceDiagram
    statements = collect(diagram.statements)
    @test length(statements) == 13
    @test statements[1] isa MermaidParticipant
    @test (statements[1].name, statements[1].text) == ("A", "host A (no SACK)")
    @test (statements[2].name, statements[2].text) == ("B", "")
    arrows = [(m.source, m.target, m.line, m.head, m.text) for m in statements[3:10]]
    @test arrows == [("A", "B", :solid, :filled, "data"), ("B", "A", :dashed, :filled, "ACK"),
                     ("A", "B", :dashed, :cross, "lost"), ("A", "B", :solid, :cross, "solid cross"),
                     ("A", "B", :solid, :none, "solid open line"), ("A", "B", :dashed, :none, "dashed open line"),
                     ("A", "B", :solid, :open, "async"), ("B", "A", :dashed, :open, "dashed async")]
    notes = [(n.placement, n.participants, n.text) for n in statements[11:13]]
    @test notes == [(:over, ["A"], "one lane"), (:over, ["A", "B"], "two lanes"), (:right, ["B"], "beside")]
end

@testset "a frame holds its sections and their statements" begin
    diagram = parse_mermaid("""
        sequenceDiagram
            A->>B: before
            alt Run 0: loss
                A->>B: first
                opt inner
                    B->>A: second
                end
            else
                A->>B: third
            end
        """)
    statements = collect(diagram.statements)
    @test length(statements) == 2
    frame = statements[2]
    @test frame isa MermaidFrame && frame.kind === :alt
    @test [s.text for s in frame.sections] == ["Run 0: loss", ""]
    first_section = collect(frame.sections[1].statements)
    @test first_section[1].text == "first"
    @test first_section[2] isa MermaidFrame && first_section[2].kind === :opt
    @test only(collect(first_section[2].sections)).statements[1].text == "second"
    @test frame.sections[2].statements[1].text == "third"
end

@testset "a flowchart" begin
    chart = parse_mermaid("""
        flowchart LR
            A["Start<br/>here"] --> B{"Valid?"}
            B -->|yes| C[ Done ]
            B -->|"no (retry)"| A
            A --- D( "round" ) --- E
            C -.-> E
            C <--> E
            C ==> E
            C -. leaves it .-> E
            C -- plain text --> E
            subgraph S["A group"]
                F["inside"]
            end
        """)
    @test chart isa MermaidFlowchart && chart.direction === :lr
    statements = collect(chart.statements)
    @test length(statements) == 10
    first_chain = collect(statements[1].parts)
    @test [n.name for n in first_chain[1:2:end]] == ["A", "B"]
    @test (first_chain[1].shape, first_chain[1].text) == (:rectangle, "Start\nhere")
    @test (first_chain[3].shape, first_chain[3].text) == (:diamond, "Valid?")
    @test (first_chain[2].line, first_chain[2].heads, first_chain[2].text) == (:solid, :target, "")
    @test statements[2].parts[3].text == "Done"
    @test statements[3].parts[2].text == "no (retry)"
    @test statements[3].parts[3].shape === :none
    chain = collect(statements[4].parts)
    @test length(chain) == 5
    @test (chain[2].heads, chain[3].shape, chain[3].text) == (:none, :round, "round")
    links = [(s.parts[2].line, s.parts[2].heads, s.parts[2].text) for s in statements[5:8]]
    @test links == [(:dotted, :target, ""), (:solid, :both, ""), (:thick, :target, ""),
                    (:dotted, :target, "leaves it")]
    @test statements[9] isa MermaidLinkChain && statements[9].parts[2].text == "plain text"
    @test parse_mermaid("flowchart TB\n    A").direction === :tb
    @test parse_mermaid("flowchart TD\n    A").direction === :tb
end

@testset "a subgraph holds its statements" begin
    chart = parse_mermaid("""
        flowchart TD
            subgraph Q["Queue"]
                A --- B
                subgraph R
                    C
                end
            end
            Q2["after"]
        """)
    statements = collect(chart.statements)
    @test length(statements) == 2
    group = statements[1]
    @test group isa MermaidSubgraph && (group.name, group.text) == ("Q", "Queue")
    @test group.statements[1] isa MermaidLinkChain
    @test group.statements[2] isa MermaidSubgraph && group.statements[2].text == ""
    @test only(collect(group.statements[2].statements)).name == "C"
    @test statements[2] isa MermaidNode && statements[2].text == "after"
end

@testset "a state diagram" begin
    diagram = parse_mermaid("""
        stateDiagram-v2
            state "Waiting for a key" as Idle
            [*] --> Idle
            Idle --> Busy: a key arrives
            note right of Busy: the key is read
            Busy --> [*]: quit
        """)
    @test diagram isa MermaidStateDiagram
    statements = collect(diagram.statements)
    @test (statements[1].name, statements[1].text) == ("Idle", "Waiting for a key")
    @test (statements[2].source, statements[2].target, statements[2].text) == ("[*]", "Idle", "")
    @test (statements[3].source, statements[3].target, statements[3].text) == ("Idle", "Busy", "a key arrives")
    @test (statements[4].placement, statements[4].state, statements[4].text) == (:right, "Busy", "the key is read")
    @test (statements[5].source, statements[5].target) == ("Busy", "[*]")
end

@testset "a pie chart" begin
    pie = parse_mermaid("pie showData\n    title Fruit\n    \"apple\" : 5\n    \"pear\" : 8.5")
    @test pie isa MermaidPieChart
    @test (pie.show_data, pie.title) == (true, "Fruit")
    @test [(s.label, s.value) for s in pie.slices] == [("apple", 5.0), ("pear", 8.5)]
    pie = parse_mermaid("pie title Fruit\n    \"apple\" : 5")
    @test (pie.show_data, pie.title, length(pie.slices)) == (false, "Fruit", 1)
end

@testset "a statement that the reader does not read makes the parse fail" begin
    @test_throws ErrorException parse_mermaid("")
    @test_throws ErrorException parse_mermaid("gantt\n    title A plan")
    @test_throws ErrorException parse_mermaid("sequenceDiagram\n    activate A")
    @test_throws ErrorException parse_mermaid("sequenceDiagram\n    autonumber")
    @test_throws ErrorException parse_mermaid("sequenceDiagram\n    %% a comment")
    @test_throws ErrorException parse_mermaid("sequenceDiagram\n    A->>+B: activate")
    @test_throws ErrorException parse_mermaid("sequenceDiagram\n    alt one\n        A->>B: x")
    @test_throws ErrorException parse_mermaid("sequenceDiagram\n    opt one\n    else two\n    end")
    @test_throws ErrorException parse_mermaid("sequenceDiagram\n    end")
    @test_throws ErrorException parse_mermaid("sequenceDiagram\n    Note left of A,B: two")
    @test_throws ErrorException parse_mermaid("flowchart TD\n    A --> B & C")
    @test_throws ErrorException parse_mermaid("flowchart TD\n    classDef red fill:#f00")
    @test_throws ErrorException parse_mermaid("flowchart TD\n    A[(database)]")
    @test_throws ErrorException parse_mermaid("flowchart TD\n    A --o B")
    @test_throws ErrorException parse_mermaid("flowchart TD\n    subgraph S\n    A")
    @test_throws ErrorException parse_mermaid("flowchart XY\n    A")
    @test_throws ErrorException parse_mermaid("stateDiagram-v2\n    state Busy {\n    }")
    @test_throws ErrorException parse_mermaid("pie\n    \"apple\" : many")
    # The error names the line that the reader does not read.
    message = try parse_mermaid("sequenceDiagram\n    A->>B: x\n    loop again\n    end\n    activate A") catch e e.msg end
    @test occursin("line 5", message) && occursin("activate A", message)
end

end
end

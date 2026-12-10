# One diagram of each kind, read from its text, as a Mermaid fence of a Markdown
# page holds it.

using ProjecturedMermaid.MermaidModule: MermaidFrame, MermaidFrameSection, MermaidLink,
    MermaidLinkChain, MermaidMessage, MermaidNode, MermaidNote, MermaidParticipant,
    MermaidPieSlice, MermaidState, MermaidStateNote, MermaidSubgraph, MermaidTransition,
    parse_mermaid

function make_mermaid_sequence_diagram_document_example()
    parse_mermaid("""
        sequenceDiagram
            participant C as client
            participant S as server
            C->>S: GET /index.html
            Note over S: reads the file
            alt the file exists
                S-->>C: 200 OK
            else the file is missing
                S--xC: 404 Not Found
            end
            Note over C,S: the connection stays open
        """)
end

function make_mermaid_flowchart_document_example()
    parse_mermaid("""
        flowchart TD
            A["A request arrives"] --> B{"Is the user known?"}
            B -->|yes| C["Show the page"]
            B -->|no| D["Ask for a name<br/>and a password"]
            D -.-> B
        """)
end

function make_mermaid_state_diagram_document_example()
    parse_mermaid("""
        stateDiagram-v2
            state "Waiting for a key" as Idle
            [*] --> Idle
            Idle --> Busy: a key arrives
            Busy --> Idle: done
            note right of Busy: the key is read
            Busy --> [*]: quit
        """)
end

function make_mermaid_pie_chart_document_example()
    parse_mermaid("""
        pie showData
            title The fruit in the basket
            "apple" : 5
            "pear" : 8
            "plum" : 3
        """)
end

# One statement of each kind alone, for the catalog.
make_mermaid_participant_document_example() = MermaidParticipant("C", "client")
make_mermaid_message_document_example()     = MermaidMessage("C", "S", "GET /index.html", :solid, :filled)
make_mermaid_note_document_example()        = MermaidNote(:over, ["S"], "reads the file")
make_mermaid_frame_document_example()       =
    MermaidFrame(:loop, Any[MermaidFrameSection("every second", Any[MermaidMessage("C", "S", "ping", :solid, :filled)])])
make_mermaid_node_document_example()        = MermaidNode("A", :rectangle, "A request arrives")
make_mermaid_link_document_example()        = MermaidLink(:solid, :target, "yes")
make_mermaid_link_chain_document_example()  =
    MermaidLinkChain(Any[MermaidNode("A", :none, ""), MermaidLink(:solid, :target, ""), MermaidNode("B", :none, "")])
make_mermaid_subgraph_document_example()    =
    MermaidSubgraph("server", "the server", Any[MermaidNode("B", :round, "reads the file")])
make_mermaid_state_document_example()       = MermaidState("Idle", "Waiting for a key")
make_mermaid_transition_document_example()  = MermaidTransition("Idle", "Busy", "a key arrives")
make_mermaid_state_note_document_example()  = MermaidStateNote(:right, "Busy", "the key is read")
make_mermaid_pie_slice_document_example()   = MermaidPieSlice("apple", 5.0)

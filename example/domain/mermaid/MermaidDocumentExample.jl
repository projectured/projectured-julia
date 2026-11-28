# One diagram of each kind, read from its text, as a Mermaid fence of a Markdown
# page holds it.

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

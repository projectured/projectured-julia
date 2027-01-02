# The rules of the sample server of `McpRules.jl`, with the tool server of the editor and a small editor beside it. The last value of the file is the `ProgramRules`.

let rules = include(joinpath(@__DIR__, "McpRules.jl"))
    include(joinpath(@__DIR__, "AdapterServerTest.jl"))
    part = rules.parts["session"]
    rules.parts["session"] = ProgramPart([part.tests; :test_editor_server], Module[part.packages; AdapterServerTest], String[part.entries; joinpath(@__DIR__, "AdapterServerTest.jl")]; stops = true)
    rules
end

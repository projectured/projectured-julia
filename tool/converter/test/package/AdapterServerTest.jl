"""
The tests of the tool server of the editor, `source/adapter/mcp`, without the editor. The modules here have only the names of the kernel and the platform that
the adapter uses, with the same types. The loop of the small editor runs the calls of its tools on a task of its own, as an editor does between two frames.
"""
module AdapterServerTest

using HTTP, JSON, ModelContextProtocol, Sockets, Test
using ..HttpServerTest: ask_server, make_request, split_answer
using ..McpServerTest: call_method, join_parts, list_headers

module DocumentModule
export Document
abstract type Document end
end

module LlmModule
export LlmImage
struct LlmImage
    media_type::String
    data::Vector{UInt8}
end
end

module FaultModule
export FaultStore, is_fault_exception, record_fault!
struct FaultStore
    messages::Vector{String}
end
is_fault_exception(exception) = true
is_fault_exception(::InterruptException) = false
function record_fault!(store::FaultStore, site::Symbol; origin, reference = nothing, exception, traceback = nothing)
    push!(store.messages, string(site, " ", origin, ": ", sprint(showerror, exception)))
    return nothing
end
end

module TaskModule
export WorkStarter
struct WorkStarter
    kind::Symbol
    identifier::String
    name::String
    tool_call::String
end
WorkStarter(kind::Symbol; identifier::AbstractString = "", name::AbstractString = "", tool_call::AbstractString = "") =
    WorkStarter(kind, String(identifier), String(name), String(tool_call))
end

module ToolModule
using ..LlmModule: LlmImage
export BackgroundWork, EvaluationResult, Resource, Tool, ToolSet, find_last_evaluation_result, get_last_evaluated_value, get_model_image, keep_tool_call_value!, list_resources, list_tools,
       register_default_tools!, run_with_evaluation_starter, stop_background_work!
struct Tool
    name::String
    description::String
    parameters::Vector{NamedTuple}
    handler::Function
    result_mime_type::String
    reads_documents::Bool
end
struct Resource
    uri::String
    name::String
    description::String
    mime_type::String
    provider::Function
end
struct EvaluationResult
    output::String
    value::Any
    exception::Any
end
mutable struct ToolSet
    tools::Vector{Tool}
    resources::Vector{Resource}
    last_result::Union{EvaluationResult, Nothing}
    call_values::Vector{Pair{String, Any}}
end
mutable struct BackgroundWork
    description::String
    task::Union{Task, Nothing}
    is_stopped::Bool
end
Base.fetch(work::BackgroundWork) = fetch(work.task::Task)
stop_background_work!(work::BackgroundWork) = (work.is_stopped = true; nothing)
list_tools(set::ToolSet) = copy(set.tools)
list_resources(set::ToolSet) = copy(set.resources)
register_default_tools!(set::ToolSet) = set
find_last_evaluation_result(set::ToolSet) = set.last_result
get_last_evaluated_value(set::ToolSet) = set.last_result === nothing ? nothing : set.last_result.value
keep_tool_call_value!(set::ToolSet, call_id::AbstractString, value) = (push!(set.call_values, String(call_id) => value); value)
get_model_image(value) = nothing
get_model_image(image::LlmImage) = image
run_with_evaluation_starter(function_, starter) = function_()
end

module EditorModule
using ..FaultModule: FaultStore
using ..ToolModule: ToolSet
export Editor, EditorCallTimeoutException, find_editor_part, run_on_editor_task!
struct EditorCallTimeoutException <: Exception
    description::String
    seconds::Float64
end
Base.showerror(io::IO, exception::EditorCallTimeoutException) = print(io, "EditorCallTimeoutException: the call \"", exception.description, "\" waited ", exception.seconds, " s")
struct Editor
    tools::ToolSet
    faults::FaultStore
    parts::Vector{Any}
    calls::Channel{Function}
end
function find_editor_part(editor::Editor, type::Type)
    index = findfirst(part -> part isa type, editor.parts)
    return index === nothing ? nothing : editor.parts[index]
end
function run_on_editor_task!(function_, editor::Editor; wait::Bool = true, description::AbstractString = "", stop = nothing)
    answers = Channel{Any}(1)
    put!(editor.calls, () -> put!(answers, try
        Some{Any}(function_())
    catch exception
        exception
    end))
    wait || return nothing
    answer = take!(answers)
    answer isa Some || throw(answer)
    return something(answer)
end
end

module McpLogModule
export McpLogStore, record_mcp_call!
struct McpLogStore
    lines::Vector{String}
end
function record_mcp_call!(store::McpLogStore; method::AbstractString, name::AbstractString, arguments::AbstractString = "", answer::AbstractString = "", duration::Real = 0.0, fault::Bool = false)
    push!(store.lines, string(method, " ", name, "(", arguments, ") = ", answer, fault ? ", a fault" : ""))
    return nothing
end
end

module AgentModule
function make_agent_server end
function start_agent_server! end
function stop_agent_server! end
function stop_agent_server_work! end
function get_agent_server_access end
end

include("../../../../source/adapter/mcp/McpModule.jl")

using .AgentModule: get_agent_server_access, make_agent_server, start_agent_server!, stop_agent_server!, stop_agent_server_work!
using .DocumentModule: Document
using .EditorModule: Editor
using .FaultModule: FaultStore
using .LlmModule: LlmImage
using .McpLogModule: McpLogStore
using .ToolModule: BackgroundWork, EvaluationResult, Resource, Tool, ToolSet

struct Page <: Document
    title::String
end

"The code tool of the small editor. It knows a few codes."
function run_code_of_client(editor::Editor, arguments::Dict{String, Any})
    code = String(arguments["code"])
    code == "boom" && error("no such code")
    value = code == "page" ? Page("first") : length(code)
    editor.tools.last_result = EvaluationResult(string(value isa Page ? value.title : value), value, nothing)
    return editor.tools.last_result.output
end

"A work that goes on behind the call that started it."
start_slow_work(editor::Editor, arguments::Dict{String, Any}) = BackgroundWork("slow", (@async (sleep(0.05); EvaluationResult("slow result", 7, nothing))), false)

make_tools() = Tool[
    Tool("execute_julia_code", "Runs a code.", NamedTuple[(name = "code", type = "string", description = "The code.", required = true)], run_code_of_client, "text/plain", true),
    Tool("search_api", "Finds a name.", NamedTuple[(name = "query", type = "string", description = "The words.")], (editor, arguments) -> string("found ", arguments["query"]), "text/plain", false),
    Tool("read_picture", "Gives a picture.", NamedTuple[], (editor, arguments) -> LlmImage("image/png", UInt8[1, 2, 3]), "image/png", true),
    Tool("start_work", "Starts a work.", NamedTuple[], start_slow_work, "text/plain", true)]

make_editor() = Editor(ToolSet(make_tools(), Resource[Resource("guide://first", "first", "A guide.", "text/markdown", () -> "# First")], nothing, Pair{String, Any}[]),
    FaultStore(String[]), Any[McpLogStore(String[])], Channel{Function}(8))

"The loop of the editor, until the channel closes."
run_calls(editor::Editor) = foreach(call -> call(), editor.calls)

"Sends one message with some more headers, and gives the status, the headers and the value of the answer."
function send_to_editor(port::Int, message::String, more::Vector{String})
    status, headers, body = split_answer(ask_server(port, make_request("POST", "/mcp", [list_headers(); more; string("Content-Length: ", ncodeunits(message))], message)))
    "transfer-encoding: chunked" in headers && (body = join_parts(body))
    return status, headers, isempty(body) ? nothing : JSON.parse(body)
end

function test_editor_server()
    editor = make_editor()
    loop = @async run_calls(editor)
    server = make_agent_server(Val(:mcp), editor; port = 0, secret = true, instructions = "Be kind.")
    start_agent_server!(server)
    access = get_agent_server_access(server)
    port = server.port
    try
        @test access.name == "projectured" && access.url == string("http://127.0.0.1:", port, "/mcp")
        secret = string("Authorization: ", last(only(access.headers)))
        @test length(server.secret) == 64
        start = call_method(0, "initialize", "{\"protocolVersion\":\"2025-06-18\",\"capabilities\":{},\"clientInfo\":{\"name\":\"test\",\"version\":\"1\"}}")
        @test startswith(first(send_to_editor(port, start, String[])), "HTTP/1.1 401")
        @test startswith(first(send_to_editor(port, start, ["Authorization: Bearer wrong"])), "HTTP/1.1 401")
        status, headers, answer = send_to_editor(port, start, [secret])
        @test status == "HTTP/1.1 200 OK" && answer["result"]["instructions"] == "Be kind."
        place = findfirst(line -> startswith(line, "mcp-session-id: "), headers)
        more = place === nothing ? [secret] : [secret, headers[place]]
        @test startswith(first(send_to_editor(port, "{\"jsonrpc\":\"2.0\",\"method\":\"notifications/initialized\"}", more)), "HTTP/1.1 202")
        ask(id, method, parameters) = send_to_editor(port, call_method(id, method, parameters), more)[3]
        @test [tool["name"] for tool in ask(1, "tools/list", "{}")["result"]["tools"]] == ["execute_julia_code", "search_api", "read_picture", "start_work"]
        call(id, name, arguments, meta = "") = ask(id, "tools/call", string("{\"name\":\"", name, "\",\"arguments\":", arguments, meta, "}"))["result"]
        @test only(call(2, "execute_julia_code", "{\"code\":\"1 + 2\"}")["content"])["text"] == "5"
        @test only(call(3, "execute_julia_code", "{\"code\":\"page\"}", ",\"_meta\":{\"claudecode/toolUseId\":\"call-1\"}")["content"])["text"] == "first"
        @test only(editor.tools.call_values) == ("call-1" => Page("first"))
        fault = call(4, "execute_julia_code", "{\"code\":\"boom\"}")
        @test fault["isError"] && occursin("no such code", only(fault["content"])["text"])
        @test only(call(5, "search_api", "{\"query\":\"draw\"}")["content"])["text"] == "found draw"
        picture = only(call(6, "read_picture", "{}")["content"])
        @test picture["type"] == "image" && picture["data"] == "AQID" && picture["mimeType"] == "image/png"
        @test only(call(7, "start_work", "{}")["content"])["text"] == "slow result"
        @test only(ask(8, "resources/read", "{\"uri\":\"guide://first\"}")["result"]["contents"])["text"] == "# First"
        @test only(editor.faults.messages) == "tool execute_julia_code: no such code"
        lines = only(editor.parts).lines
        @test length(lines) == 7 && lines[1] == "tools/call execute_julia_code(1 + 2) = 5" && endswith(lines[3], ", a fault") && lines[4] == "tools/call search_api(query = \"draw\") = found draw"
        @test lines[5] == "tools/call read_picture() = A picture of 3 bytes." && lines[7] == "resources/read guide://first() = # First"
        @test stop_agent_server_work!(server) === nothing
    finally
        stop_agent_server!(server)
        wait(server.task)
        close(editor.calls)
        wait(loop)
    end
end

end

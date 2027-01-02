"""
The tests of the package ModelContextProtocol: a real server with a tool and a resource, and a client that writes and reads plain texts on a connection. So
the program needs only the server side of the packages.
"""
module McpServerTest

using HTTP, JSON, ModelContextProtocol, Sockets, Test
using ..HttpServerTest: ask_server, make_request, split_answer

"Repeats a word, and says whether the request has a user."
function repeat_word(arguments, context = nothing)
    word = String(arguments["word"])
    word == "boom" && error("no word")
    return TextContent(text = string(repeat(word, Int(get(arguments, "count", 1))), context === nothing ? "" : " with a context"))
end

make_server(port::Int) = mcp_server(name = "words", version = "1.2", description = "A server for a test.",
    tools = MCPTool(name = "repeat_word", description = "Repeats a word.", handler = repeat_word,
        parameters = [ToolParameter(name = "word", type = "string", description = "The word.", required = true),
                      ToolParameter(name = "count", type = "integer", description = "How often.", required = false)]),
    resources = MCPResource(uri = "resource://greeting", name = "greeting", description = "A greeting.", mime_type = "text/plain",
        data_provider = () -> TextResourceContents(uri = "resource://greeting", text = "hello", mime_type = "text/plain")))

"A port that nobody uses. The server listens on it a moment later."
function find_free_port()
    port, server = listenany(ip"127.0.0.1", 41000)
    close(server)
    return Int(port)
end

list_headers() = ["Content-Type: application/json", "Accept: application/json, text/event-stream", "MCP-Protocol-Version: 2025-06-18"]

"The body of an answer in parts, which have the count of their bytes in front of them."
function join_parts(body::String)
    bytes, place, joined = codeunits(body), 1, UInt8[]
    while true
        stop = findnext(==(UInt8('\r')), bytes, place)
        count = parse(Int, String(bytes[place:stop-1]); base = 16)
        count == 0 && return String(joined)
        append!(joined, bytes[stop+2:stop+1+count])
        place = stop + count + 4
    end
end

"Sends one message of the protocol, and gives the status, the headers and the value of the answer, which is `nothing` for an empty one."
function send_message(port::Int, message::String, session::Vector{String} = String[])
    status, headers, body = split_answer(ask_server(port, make_request("POST", "/", [list_headers(); session; string("Content-Length: ", ncodeunits(message))], message)))
    "transfer-encoding: chunked" in headers && (body = join_parts(body))
    return status, headers, isempty(body) ? nothing : JSON.parse(body)
end

call_method(id::Int, method::String, parameters::String) = string("{\"jsonrpc\":\"2.0\",\"id\":", id, ",\"method\":\"", method, "\",\"params\":", parameters, "}")

function test_session()
    port = find_free_port()
    server = make_server(port)
    transport = HttpTransport(host = "127.0.0.1", port = port)
    server.transport = transport
    ModelContextProtocol.connect(transport)
    running = @async start!(server)
    try
        status, headers, answer = send_message(port, call_method(0, "initialize", "{\"protocolVersion\":\"2025-06-18\",\"capabilities\":{},\"clientInfo\":{\"name\":\"test\",\"version\":\"1\"}}"))
        @test status == "HTTP/1.1 200 OK" && answer["id"] == 0
        @test answer["result"]["serverInfo"]["name"] == "words" && answer["result"]["protocolVersion"] == "2025-06-18"
        place = findfirst(line -> startswith(line, "mcp-session-id: "), headers)
        session = place === nothing ? String[] : [headers[place]]
        @test startswith(first(send_message(port, "{\"jsonrpc\":\"2.0\",\"method\":\"notifications/initialized\"}", session)), "HTTP/1.1 202")
        ask(id, method, parameters) = send_message(port, call_method(id, method, parameters), session)[3]
        @test ask(1, "ping", "{}")["result"] == Dict{String,Any}()
        tool = only(ask(2, "tools/list", "{}")["result"]["tools"])
        @test tool["name"] == "repeat_word" && tool["inputSchema"]["required"] == ["word"] && tool["inputSchema"]["properties"]["count"]["type"] == "integer"
        @test only(ask(3, "resources/list", "{}")["result"]["resources"])["uri"] == "resource://greeting"
        @test only(ask(4, "resources/read", "{\"uri\":\"resource://greeting\"}")["result"]["contents"])["text"] == "hello"
        result = ask(5, "tools/call", "{\"name\":\"repeat_word\",\"arguments\":{\"word\":\"héj\",\"count\":2}}")["result"]
        @test only(result["content"])["text"] == "héjhéj with a context" && !get(result, "isError", false)
        @test occursin("no word", ask(6, "tools/call", "{\"name\":\"repeat_word\",\"arguments\":{\"word\":\"boom\"}}")["error"]["message"])
        @test haskey(ask(7, "tools/call", "{\"name\":\"no_tool\",\"arguments\":{}}"), "error")
        @test ask(8, "no/method", "{}")["error"]["code"] == -32601
        @test send_message(port, "{no json", session)[3]["error"]["code"] == -32700
    finally
        stop!(server)
        ModelContextProtocol.close(transport)
        wait(running)
    end
end

function test_local_hosts()
    @test all(ModelContextProtocol.is_loopback_host, ["localhost", " LOCALHOST. ", "127.0.0.1", "127.9.8.7", "::1", "[::1]", "::ffff:127.0.0.1"])
    @test !any(ModelContextProtocol.is_loopback_host, ["example.org", "128.0.0.1", "::2", "0.0.0.0", "::ffff:128.0.0.1", "1::1", "[", ""])
end

end

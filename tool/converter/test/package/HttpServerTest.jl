"""
The tests of the package HTTP: a real server on this computer, and a client that writes and reads plain lines on a connection. So the program needs
only the server side of the package.
"""
module HttpServerTest

using HTTP, Logging, Sockets, Test

"Sends the text `request` to the port, and gives the whole answer. The server closes the connection after it, because the request asks for this."
function ask_server(port::Int, request::String)
    socket = connect(ip"127.0.0.1", port)
    write(socket, request)
    answer = read(socket, String)
    close(socket)
    return answer
end

make_request(method::String, target::String, headers::Vector{String}, body::String) =
    string(method, " ", target, " HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n", join(string.(headers, "\r\n")), "\r\n", body)

"The status, the headers and the body of an answer. The header with the time is not there, because each answer has another one."
function split_answer(answer::String)
    head, body = split(answer, "\r\n\r\n"; limit = 2)
    lines = split(head, "\r\n")
    return String(lines[1]), sort!([lowercase(line) for line in lines[2:end] if !startswith(lowercase(line), "date:")]), String(body)
end

"Answers with what the request has. The target `/parts` gives an answer in parts, without a known length."
function answer_request(stream::HTTP.Stream)
    request = stream.message
    body = String(read(stream))
    uri = HTTP.URI(request.target)
    text = string(request.method, " ", uri.path, " ", uri.query, " ", HTTP.header(request, "X-Color", "no color"), " ", body)
    HTTP.setheader(stream, "Content-Type" => "text/plain")
    if uri.path == "/parts"
        HTTP.setstatus(stream, 200)
        HTTP.startwrite(stream)
        foreach(part -> write(stream, part), ["one ", "two ", text])
    else
        HTTP.setstatus(stream, uri.path == "/missing" ? 404 : 200)
        HTTP.setheader(stream, "Content-Length" => string(ncodeunits(text)))
        HTTP.startwrite(stream)
        write(stream, text)
    end
    return nothing
end

function test_server()
    server = HTTP.serve!(answer_request, "127.0.0.1", 0; stream = true, listenany = true)
    port = HTTP.port(server)
    try
        status, headers, body = split_answer(ask_server(port, make_request("GET", "/some/place?a=1&b=2", ["X-Color: red"], "")))
        @test status == "HTTP/1.1 200 OK" && body == "GET /some/place a=1&b=2 red "
        @test "content-type: text/plain" in headers && "content-length: 28" in headers
        status, _, body = split_answer(ask_server(port, make_request("POST", "/missing", ["Content-Length: 5"], "héa!")))
        @test status == "HTTP/1.1 404 Not Found" && body == "POST /missing  no color héa!"
        # A body in parts has the count of its bytes in front of each part.
        status, headers, body = split_answer(ask_server(port, make_request("POST", "/parts", ["Transfer-Encoding: chunked"], "3\r\nabc\r\n2\r\nde\r\n0\r\n\r\n")))
        @test status == "HTTP/1.1 200 OK" && "transfer-encoding: chunked" in headers
        @test body == "4\r\none \r\n4\r\ntwo \r\n1b\r\nPOST /parts  no color abcde\r\n0\r\n\r\n"
        # Several clients at the same time.
        tasks = [@async(last(split_answer(ask_server(port, make_request("GET", "/$number", String[], ""))))) for number in 1:5]
        @test String[fetch(task) for task in tasks] == ["GET /$number  no color " for number in 1:5]
        @test startswith(ask_server(port, "no request\r\n\r\n"), "HTTP/1.1 400 Bad Request")
    finally
        close(server)
    end
    @test !isopen(server)
end

"The parts of the client side that read a list or a table which the load of the package makes: the hosts without a proxy, the first bytes of a content, the letters of a cookie, the pool of the connections and the layers."
function test_client_parts()
    @test !HTTP.ConnectionRequest.isnoproxy("web.example")
    push!(HTTP.ConnectionRequest.NO_PROXY, "example")
    @test HTTP.ConnectionRequest.isnoproxy("web.example") && !HTTP.ConnectionRequest.isnoproxy("web.other")
    pop!(HTTP.ConnectionRequest.NO_PROXY)
    @test HTTP.sniff("  <html>") == "text/html; charset=utf-8" && HTTP.sniff("%PDF-1.4") == "application/pdf"
    @test HTTP.Cookies.isurlchar('a') && !HTTP.Cookies.isurlchar(' ')
    # The load writes the limit. Giulia does not have the types of the pools, so a method for them stops, and the other constants have their values all the same.
    @test HTTP.Connections.default_connection_limit[] >= 16 || HTTP.Connections.getpool(nothing, TCPSocket) === nothing
    @test length(HTTP.STREAM_LAYERS) == 2 && HTTP.HeadersRequest.USER_AGENT[] == string("HTTP.jl/", VERSION)
end

"A logger around another one asks it with `comp_shouldlog`. Without the variable `JULIA_DEBUG`, the answer is only a comparison of two levels."
function test_log_levels()
    limits, levels = -2000:250:2000, -1999:111:2001
    can_log(limit, level) = HTTP.Servers.LoggingExtras.comp_shouldlog(ConsoleLogger(IOBuffer(), LogLevel(limit)), level, HTTP, :group, :line)
    @test [can_log(limit, level) for limit in limits for level in levels] == [limit <= level for limit in limits for level in levels]
    @test [can_log(limit, LogLevel(limit)) for limit in limits] == [true for limit in limits]
end

"The parts of an address of the web."
function test_addresses()
    uri = HTTP.URI("http://user@127.0.0.1:8080/a/b?x=1&y=%20z#end")
    @test (uri.scheme, uri.userinfo, uri.host, uri.port, uri.path, uri.query, uri.fragment) == ("http", "user", "127.0.0.1", "8080", "/a/b", "x=1&y=%20z", "end")
    @test HTTP.URI("//[::1]:80/a").host == "::1" && HTTP.URI("/a").host == "" && HTTP.URI("http://web/").port == ""
    @test_throws HTTP.URIs.ParseError HTTP.URI("http://[a b")
end

"The texts of a query, with the bytes that an address can not have."
function test_queries()
    @test HTTP.URIs.queryparams(HTTP.URI("/a?x=1&y=%20z")) == Dict("x" => "1", "y" => " z")
    @test HTTP.URIs.escapeuri("a b&c") == "a%20b%26c" && HTTP.URIs.unescapeuri("a%20b") == "a b"
end

end

"""
A small program with the forms of a package for connections: a server that answers each line of
its clients in capital letters, and a client on the same computer.
"""
module ConnectionProgram

using Sockets

"A server with its address, as a package keeps it."
struct Listener{S <: Base.IOServer}
    address::Sockets.InetAddr
    name::String
    server::S
end

make_address(host::String, port::Integer) = Sockets.InetAddr(parse(IPAddr, host), port)
make_address(host::IPAddr, port::Integer) = Sockets.InetAddr(host, port)

"A server at a free port."
function open_listener(host::Union{IPAddr, String} = Sockets.localhost; backlog::Integer = Sockets.BACKLOG_DEFAULT)
    first_address = make_address(host, 50300)
    port, server = Sockets.listenany(first_address.host, first_address.port; backlog)
    return Listener(make_address(first_address.host, port), string(first_address.host), server)
end

Base.isopen(listener::Listener) = isopen(listener.server)
Base.close(listener::Listener) = close(listener.server)
take_connection(listener::Listener) = Sockets.accept(listener.server)::TCPSocket

"Send small texts at once. An older Julia had no such function."
function send_small_texts!(socket::TCPSocket)
    @static if VERSION >= v"1.3"
        Sockets.nagle(socket, false)
    else
        send_small_texts_of_old_julia!(socket)
    end
    return socket
end

"The address of the other end, or 0.0.0.0 without a connection."
function find_other_end(socket)
    try
        isopen(socket) && return Sockets.getpeername(socket)[1]
    catch
    end
    return IPv4(0)
end

"Answer each line of one client."
function answer_client(listener::Listener)
    socket = take_connection(listener)
    for line in eachline(socket)
        println(socket, uppercase(line))
    end
    close(socket)
    return nothing
end

"The answers to `lines`, and the address that the client sees at the other end."
function ask_lines(listener::Listener, lines::Vector{String})
    server = @async answer_client(listener)
    socket = send_small_texts!(connect(listener.address.host, listener.address.port))
    other = find_other_end(socket)
    answers = String[]
    for line in lines
        println(socket, line)
        push!(answers, readline(socket))
    end
    close(socket)
    wait(server)
    return answers, other
end

"The most clients that got an answer at the same time. Each of the `count` clients has a task, and at most `limit` tasks work."
function answer_clients(listener::Listener, count::Int, limit::Int)
    permits = Base.Semaphore(limit)
    busy, most = 0, 0
    tasks = Task[]
    for _ in 1:count
        Base.acquire(permits)
        socket = take_connection(listener)
        push!(tasks, @async try
            busy += 1
            most = max(most, busy)
            println(socket, uppercase(readline(socket)))
        finally
            busy -= 1
            close(socket)
            Base.release(permits)
        end)
    end
    foreach(wait, tasks)
    return most
end

function ask_line(listener::Listener, line::String)
    socket = connect(listener.address.host, listener.address.port)
    println(socket, line)
    answer = readline(socket)
    close(socket)
    return answer
end

"The answers to `lines`, each from a client of its own, and the most clients that got an answer at the same time."
function ask_many(listener::Listener, lines::Vector{String}, limit::Int)
    server = @async answer_clients(listener, length(lines), limit)
    clients = [@async ask_line(listener, line) for line in lines]
    return String[fetch(client) for client in clients], fetch(server)
end

"A stream with the bytes that a read took from `io` and that nobody used."
struct BufferedStream <: IO
    io::IO
    buffer::IOBuffer
end

Base.bytesavailable(stream::BufferedStream) = bytesavailable(stream.buffer) + bytesavailable(stream.io)

"The count of the bytes that wait in the stream, before and after the read of one byte. `flush` has no method for this stream, because it holds no output back."
function count_waiting(text::String, rest::String)
    stream = BufferedStream(IOBuffer(rest), IOBuffer(text))
    before = bytesavailable(stream)
    read(stream.buffer, UInt8)
    flush(stream)
    return before, bytesavailable(stream)
end

is_this_computer(host::String) = parse(IPv4, host) == ip"127.0.0.1"
is_this_computer_v6(host::String) = parse(IPv6, host) == ip"::1"

end

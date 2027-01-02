# Fragment of `McpModule` — `McpServer`, the transport of the Model Context Protocol for the tools of an editor.

# Generic system prompt for MCP clients (domain-free). A richer, app-specific
# prompt can be supplied by the caller via `make_agent_server(:mcp, editor;
# instructions=…)`.
const DEFAULT_MCP_INSTRUCTIONS =
    "You are an assistant operating ProjecturEd, a projectional editor built in " *
    "Julia. Use the registered tools to inspect and manipulate the editor's " *
    "document, projection, and selection."

# ═══════════════════════════════════════════════════════════════════════
# MCP server
# ═══════════════════════════════════════════════════════════════════════

# The address a server listens at when the caller names none: the loopback
# address, so only a program on this machine reaches it.
const DEFAULT_MCP_HOST = "127.0.0.1"
const DEFAULT_MCP_PORT = 9876

# The background work of each call of a server that runs, so the cancel of the
# turn of its agent reaches it.
struct _RunningCallWork
    works::Base.IdSet{BackgroundWork}
    lock::ReentrantLock
end

_RunningCallWork() = _RunningCallWork(Base.IdSet{BackgroundWork}(), ReentrantLock())

"""
    McpServer(editor; instructions = DEFAULT_MCP_INSTRUCTIONS,
              host = DEFAULT_MCP_HOST, port = DEFAULT_MCP_PORT, secret = false,
              stop = nothing, call_starter = nothing)

An MCP server bound to an editor. It listens at `http://<host>:<port>/mcp`,
which is `http://127.0.0.1:9876/mcp` by default. Start/stop it through the
`AgentModule` generics (`start_agent_server!` / `stop_agent_server!`).

A `port` of `0` takes a port that no other program holds. A server with
`secret = true` makes a random secret of 32 bytes, and it answers only a request
that carries `Authorization: Bearer <secret>`. Any other request gets `401`, so
a program of this machine that does not know the secret, or a web page that
reaches the loopback address, can not run a tool. `get_agent_server_access`
gives the address and the header to the client that the editor chose.

The code of each call runs with a starter ([`find_evaluation_starter`](@ref)), so
a row of the task list that it starts records who asked for it. `call_starter` is
a function of the id that the client gives the call, or of `nothing`, that answers
that starter: the assistant whose agent the server serves passes its own. With
`nothing`, the starter is a client over MCP, `WorkStarter(:client; name = "MCP
client")`.
"""
mutable struct McpServer
    editor::Any
    server::Server
    task::Union{Task,Nothing}
    host::String
    port::Int
    secret::String
    # Runs when the person stops a code unit in which a call of this server runs,
    # such as the cancel of the turn of the agent that made the call; or nothing.
    stop::Union{Function, Nothing}
    running::_RunningCallWork
    # The starter of the code of a call, a function of the id of the call; or nothing
    # for a client over MCP.
    call_starter::Union{Function, Nothing}
end

function McpServer(editor; instructions::AbstractString = DEFAULT_MCP_INSTRUCTIONS,
                   host::AbstractString = DEFAULT_MCP_HOST,
                   port::Integer = DEFAULT_MCP_PORT,
                   secret::Bool = false,
                   stop::Union{Function, Nothing} = nothing,
                   call_starter::Union{Function, Nothing} = nothing)
    # Each server comes from this constructor, so the default tools and resources
    # are in the set of the editor before a list of it is made: the resources here,
    # the tools when the server starts.
    register_default_tools!(editor.tools)
    srv = mcp_server(
        name        = "projectured",
        version     = "0.1.0",
        description = "MCP server for ProjecturEd — a projectional editor built in Julia.",
        resources   = _make_resources(editor),
    )
    # `mcp_server` does not expose `instructions`, but `ServerConfig` does —
    # and that's the field the MCP `initialize` handler delivers to clients,
    # so the in-editor assistant and any external MCP client share the same
    # prompt. The caller supplies `instructions`; it defaults to a generic,
    # domain-free prompt so this module needs no Assistant dependency.
    srv.config = ServerConfig(
        name         = srv.config.name,
        version      = srv.config.version,
        description  = srv.config.description,
        capabilities = srv.config.capabilities,
        instructions = instructions,
        title        = srv.config.title,
        icons        = srv.config.icons,
    )
    port == 0 && (port = _choose_free_port(host))
    McpServer(editor, srv, nothing, String(host), Int(port),
              secret ? bytes2hex(rand(RandomDevice(), UInt8, 32)) : "", stop, _RunningCallWork(),
              call_starter)
end

# A port that no other program holds now. The port is free again when the
# listener closes, and the server binds it soon after.
function _choose_free_port(host::AbstractString)
    port, listener = listenany(getaddrinfo(host), 20000)
    close(listener)
    Int(port)
end

# Agent control-surface factory methods: the editor loop drives the MCP server
# through the generic AgentModule interface without naming `McpServer`.
make_agent_server(::Val{:mcp}, editor; kwargs...) = McpServer(editor; kwargs...)
start_agent_server!(mcp::McpServer) = start_mcp!(mcp)
stop_agent_server!(mcp::McpServer) = stop_mcp!(mcp)
stop_agent_server_work!(mcp::McpServer) =
    foreach(stop_background_work!, lock(() -> collect(mcp.running.works), mcp.running.lock))
get_agent_server_access(mcp::McpServer) =
    (name = "projectured", url = "http://$(mcp.host):$(mcp.port)/mcp",
     headers = isempty(mcp.secret) ? Pair{String,String}[] : ["Authorization" => "Bearer " * mcp.secret])

"""
    start_mcp!(mcp::McpServer) -> McpServer

Launch the MCP server as an async task, with an HTTP transport at the host and
the port of `mcp`. The global logger after the start is the one before it, and
the task of the server logs to that logger.
"""
function start_mcp!(mcp::McpServer)
    for tool in _make_tools(mcp)
        register!(mcp.server, tool)
    end
    transport = HttpTransport(
        host     = mcp.host,
        port     = mcp.port,
        endpoint = "/mcp",
        allowed_origins = isempty(mcp.secret) ? String[] : ["http://$(mcp.host):$(mcp.port)"],
    )
    mcp.server.transport = transport
    # `start!` of the library installs a logger of its own as the global logger,
    # with no option to keep the one that is there. That logger writes only to
    # stderr, so the capture of the message log would get no more records. So
    # the logger of the process is put back once the loop of the server runs.
    # The task of the server logs to the logger of the process from its start,
    # because a task logger comes before the global logger: the record that
    # `start!` writes as it starts reaches the message log and not stderr.
    previous = Base.CoreLogging.global_logger()
    try
        isempty(mcp.secret) ? ModelContextProtocol.connect(transport) :
                              _connect_with_secret!(transport, mcp.secret)
        mcp.task = @async Base.CoreLogging.with_logger(previous) do
            start!(mcp.server)
        end
        timedwait(() -> mcp.server.active || istaskdone(mcp.task), 10.0; pollint = 0.001)
    catch e
        traceback = catch_backtrace()
        # The start runs on a task of its own, so the fault goes to the store of the
        # editor through its door.
        run_on_editor_task!(mcp.editor; wait = false, description = "the fault of the MCP start") do
            record_fault!(mcp.editor.faults, :tool; origin = :McpServer, exception = e, traceback)
        end
        @warn "MCP server failed to start" exception = e
    finally
        Base.CoreLogging.global_logger(previous)
    end
    mcp
end

# `connect` of the library serves each request with `handle_request`, and it
# has no place for a check of a header. So a server with a secret serves the
# requests itself, the same way, and hands only a request with the secret to
# `handle_request`.
function _connect_with_secret!(transport::HttpTransport, secret::String)
    transport.connected && return nothing
    transport.connected = true
    expected = "Bearer " * secret
    try
        transport.server = HTTP.serve!(transport.host, transport.port; stream = true) do stream
            if _is_secret_equal(HTTP.header(stream.message, "Authorization", ""), expected)
                ModelContextProtocol.handle_request(transport, stream)
            else
                _drain_request_body!(stream)
                HTTP.setstatus(stream, 401)
                HTTP.setheader(stream, "Content-Length" => "0")
                HTTP.startwrite(stream)
            end
        end
    catch
        transport.connected = false
        rethrow()
    end
    nothing
end

# The body of a refused request is read and dropped, up to 64 KiB, so the server
# answers a complete request and the library logs no broken one. A body that is
# larger ends the connection after the answer.
function _drain_request_body!(stream)
    remaining = 65536
    while remaining > 0 && !eof(stream)
        remaining -= length(readavailable(stream))
    end
    nothing
end

# A comparison whose time does not depend on where the two texts differ, so the
# time of an answer tells nothing about the secret.
function _is_secret_equal(given::AbstractString, expected::AbstractString)
    a, b = codeunits(given), codeunits(expected)
    length(a) == length(b) || return false
    difference = 0x00
    for index in eachindex(a, b)
        difference |= a[index] ⊻ b[index]
    end
    difference == 0x00
end

"""
    stop_mcp!(mcp::McpServer) -> McpServer

Stop the MCP server: close its transport, so the port is free and the task of
the server ends.
"""
function stop_mcp!(mcp::McpServer)
    try
        stop!(mcp.server)
    catch e
        e isa ModelContextProtocol.ServerError || rethrow()
    end
    # `stop!` of the library only marks the server as stopped. Its loop ends when
    # the transport closes, and the port stays bound until then.
    transport = mcp.server.transport
    transport === nothing || ModelContextProtocol.close(transport)
    mcp
end

# ═══════════════════════════════════════════════════════════════════════
# Registry → MCP wire-format bridges
# ═══════════════════════════════════════════════════════════════════════

"""
    render_mcp_tools(editor, tools; stop = nothing, call_starter = nothing) -> Vector{MCPTool}

Render the given tools into the `MCPTool` shape the MCP server expects, binding
each handler to `editor`. This is the MCP half of the same job `ProjecturedAnthropic`
does for the Messages API: a `Tool` is provider-neutral, and each transport
renders it into its own wire format.

A handler runs its tool through `run_on_editor_task!`, so the tool runs in a code
unit of the editor and the server task waits for its answer. `stop`, a function with no argument, runs when
the person stops the unit in which a call runs, such as the cancel of the turn of
the agent that made the call. A tool that reads no document runs on a task of
the default pool, because HTTP serves a request on the thread of the loop of the
editor, and the server task waits for it. A tool that answers background work, as the code
tool does with `background`, is waited for here, on the server task, so the
editor goes on meanwhile; `running` keeps that work while it runs, so
`stop_agent_server_work!` reaches it. Each call goes into the MCP log of `editor`,
when the editor has one, with its arguments, its answer, the time it held the
editor and whether it was a fault.

When the client names its call in the `_meta` of the request, as Claude Code does
with `claudecode/toolUseId`, the document that an `execute_julia_code` call
returns is kept in the tool set under that id with `keep_tool_call_value!`, so
the turn of an agent can show it live.

Each call runs with the starter that `call_starter` gives for the id of the call,
or `nothing` when the client names none; with no `call_starter`, a client over MCP
with that id as its tool call. The tool and every call that its code posts to the
loop of the editor run with it.
"""
function render_mcp_tools(editor, tools::AbstractVector{Tool};
                          stop::Union{Function, Nothing} = nothing,
                          running::Union{_RunningCallWork, Nothing} = nothing,
                          call_starter::Union{Function, Nothing} = nothing)
    out = MCPTool[]
    for t in tools
        params = ToolParameter[
            ToolParameter(
                name        = String(p.name),
                type        = String(p.type),
                description = String(p.description),
                required    = get(p, :required, false),
            ) for p in t.parameters
        ]
        # Capture t and editor in a closure
        let tool = t
            # The library gives the context of the request as the second argument.
            handler = (params_dict, context = nothing) -> begin
                args = Dict{String,Any}(string(k) => v for (k, v) in pairs(params_dict))
                call_id = context === nothing ? nothing :
                          _find_tool_call_id(ModelContextProtocol.request_meta(context))
                # The handler runs on the server task, and a tool may write what
                # the editor shows, so the call runs on the task that owns the
                # documents of the editor, in the drain of its next frame, which
                # then paints the change. A tool that reads no document runs on a
                # task of the default pool, and the server task waits for it.
                held = Ref(0.0)
                fault = Ref(false)
                call = function ()
                    started = time()
                    # Code that throws answers its message, so a new exception of
                    # an evaluation is what marks such a call as a fault. The result
                    # of this task before and after the call tells it.
                    before = find_last_evaluation_result(editor.tools)
                    # The barrier is here and not only in the transport library.
                    # A tool that throws must answer the client an error text and
                    # must not stop the server task, except an exception that
                    # means stop, which goes on. This file is the only place
                    # that can promise both. The fault is recorded too, so a
                    # person reading the editor's log sees what a client ran
                    # into.
                    try
                        text = tool.handler(editor, args)
                        call_id === nothing || _keep_evaluated_document!(editor.tools, tool.name, call_id)
                        text
                    catch exception
                        is_fault_exception(exception) || rethrow()
                        fault[] = true
                        traceback = catch_backtrace()
                        # The store is written by the task that owns the editor.
                        run_on_editor_task!(editor; wait = false, description = "the fault of a tool") do
                            record_fault!(editor.faults, :tool; origin = Symbol(tool.name),
                                          exception, traceback)
                        end
                        # A `showerror` method that throws gives the type name.
                        try
                            sprint(showerror, exception, traceback)
                        catch
                            string(nameof(typeof(exception)))
                        end
                    finally
                        held[] = time() - started
                        after = find_last_evaluation_result(editor.tools)
                        after !== before && after !== nothing && after.exception !== nothing &&
                            (fault[] = true)
                    end
                end
                starter = call_starter === nothing ? _make_client_starter(call_id) :
                                                     call_starter(call_id)
                text = run_with_evaluation_starter(starter) do
                    if !tool.reads_documents
                        _run_on_default_pool(call)
                    else
                        try
                            run_on_editor_task!(call, editor; description = tool.name, stop)
                        catch exception
                            # The editor did not start the call in time: the client
                            # reads why.
                            exception isa EditorCallTimeoutException || rethrow()
                            fault[] = true
                            sprint(showerror, exception)
                        end
                    end
                end
                # Background work runs off the editor, and this task waits for it.
                text isa BackgroundWork &&
                    (text = _wait_for_mcp_work(text, editor.tools, call_id, fault, running))
                # A picture goes to the client as an image, and to the log as a line.
                is_picture = text isa LlmImage
                _record_answered_call!(editor; method = "tools/call",
                                       name = tool.name, arguments = _format_mcp_arguments(args),
                                       answer = is_picture ? "A picture of $(length(text.data)) bytes." : string(text),
                                       duration = held[], fault = fault[])
                content = is_picture ? ImageContent(data = text.data, mime_type = text.media_type) :
                          TextContent(text = text)
                # A fault answers its text marked as an error, so the client reports
                # the call as failed.
                fault[] ? CallToolResult(content = [content], is_error = true) : content
            end
            push!(out, MCPTool(
                name        = tool.name,
                description = tool.description,
                parameters  = params,
                handler     = handler,
                # Claude Code gives a model the names of the tools of a server, and
                # the model loads a tool before its first call. With this mark, the
                # code tool is there from the start.
                _meta       = tool.name == "execute_julia_code" ?
                              Dict{String,Any}("anthropic/alwaysLoad" => true) : nothing,
            ))
        end
    end
    out
end

# The starter of a call of a client that no assistant serves: a client over MCP,
# with the id that it gives the call.
_make_client_starter(call_id) =
    WorkStarter(:client; name = "MCP client", tool_call = something(call_id, ""))

# Run `function_` on a task of the default pool, and answer its value or throw its
# exception. HTTP serves each request on a task of its interactive thread, which
# is the thread of the loop of an editor, and a tool that reads no document, such
# as a search, or a resource can compute for long; the request waits for it.
function _run_on_default_pool(function_)
    task = Threads.@spawn :default function_()
    try
        fetch(task)
    catch exception
        exception isa TaskFailedException || rethrow()
        throw(exception.task.exception)
    end
end

# The id that the client gives the call of its model, or `nothing`. Claude Code
# sends it in the `_meta` of the request as `claudecode/toolUseId`, and an agent
# of ACP that runs Claude Code gives its tool call the same id.
function _find_tool_call_id(meta)
    meta === nothing && return nothing
    id = get(meta, "claudecode/toolUseId", nothing)
    id isa AbstractString && !isempty(id) ? String(id) : nothing
end

# The document that an evaluation returned, kept under the id of its call, so the
# turn of an agent that draws the call can show it live. It runs on the task that
# ran the tool, right after it, so the last value of that task is the value of
# this call.
function _keep_evaluated_document!(set, name::AbstractString, call_id::String)
    name == "execute_julia_code" || return nothing
    value = get_last_evaluated_value(set)
    value isa Document && keep_tool_call_value!(set, call_id, value)
    nothing
end

# The output of background work that a tool answered, once it ends: its result is
# the result of an evaluation, whose exception marks the call as a fault and whose
# document is kept under the id of the call, as for a call that runs at once. A
# value that is a picture answers as the picture, which goes to the client as an image.
function _wait_for_mcp_work(work::BackgroundWork, set, call_id, fault::Ref{Bool}, running)
    running === nothing || lock(() -> push!(running.works, work), running.lock)
    result = try
        fetch(work)
    catch exception
        is_fault_exception(exception) || rethrow()
        fault[] = true
        return sprint(showerror, exception)
    finally
        running === nothing || lock(() -> delete!(running.works, work), running.lock)
    end
    result isa EvaluationResult || return string(result)
    result.exception === nothing || (fault[] = true)
    (call_id !== nothing && result.value isa Document) &&
        keep_tool_call_value!(set, call_id, result.value)
    image = get_model_image(result.value)
    image === nothing ? result.output : image
end

# Write a call that a server of `editor` answered into the MCP log of that editor,
# when the editor has one.
function _record_answered_call!(editor; keywords...)
    store = find_editor_part(editor, McpLogStore)
    store === nothing || record_mcp_call!(store; keywords...)
    nothing
end

# The arguments of a call as the MCP log shows them: the code alone when the call
# runs code, else one `name = value` to a line.
function _format_mcp_arguments(args::AbstractDict)
    (length(args) == 1 && haskey(args, "code")) && return string(args["code"])
    join([string(name, " = ", repr(value)) for (name, value) in sort!(collect(args); by = first)], "\n")
end

"""
    render_mcp_resources(editor, resources) -> Vector{MCPResource}

Render the given resources as `MCPResource` objects whose data providers return
`TextResourceContents` carrying the body. Each read goes into the MCP log of
`editor`, when the editor has one.
"""
function render_mcp_resources(editor, resources::AbstractVector{Resource})
    out = MCPResource[]
    for r in resources
        let res = r
            push!(out, MCPResource(
                uri           = res.uri,
                name          = res.name,
                description   = res.description,
                mime_type     = res.mime_type,
                data_provider = () -> begin
                    started = time()
                    text = try
                        _run_on_default_pool(res.provider)
                    catch exception
                        _record_answered_call!(editor; method = "resources/read",
                                               name = res.uri, answer = sprint(showerror, exception),
                                               duration = time() - started, fault = true)
                        rethrow()
                    end
                    _record_answered_call!(editor; method = "resources/read",
                                           name = res.uri, answer = string(text),
                                           duration = time() - started)
                    TextResourceContents(uri = res.uri, mime_type = res.mime_type, text = text)
                end,
            ))
        end
    end
    out
end

# The editor's own ToolSet is what MCP publishes — one per editor, so an MCP
# server serves exactly the tools of the editor it is bound to.
function _make_tools(mcp::McpServer)
    render_mcp_tools(mcp.editor, list_tools(mcp.editor.tools); stop = mcp.stop, running = mcp.running,
                     call_starter = mcp.call_starter)
end

_make_resources(editor) = render_mcp_resources(editor, list_resources(editor.tools))

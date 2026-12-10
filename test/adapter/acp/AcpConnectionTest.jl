# The connection against a fake agent in this process: the agreement on the
# protocol, a session with the MCP server of the editor, a prompt whose updates
# arrive as kernel events, the queue of the events between two prompts, a
# permission request that a person answers or a cancel ends, the requests that
# the client refuses, and the work of an agent: its subagents, its plans, its
# background tasks and the process of a session.

using ProjecturedACP.AcpModule: FINISHED_SUBAGENT_LIMIT

using ProjecturedKernel.AgentModule: AgentQuestionRequest, AgentSignInException,
    AgentTerminalRequest, has_agent_sign_out, has_agent_steering, sign_in_agent!,
    sign_out_agent!, steer_agent_prompt!

# Wait at most five seconds for `condition`, and answer whether it holds.
_wait_until(condition) = timedwait(condition, 5.0; pollint = 0.01) === :ok

function _make_fake_agent(extra = Dict{String,Function}())
    FakeAcpAgent(merge(make_fake_handlers(), extra))
end

# Wait until the client read every message that `agent` sent before: the client
# reads a request after the notifications before it, and refuses this one.
_sync_fake_reader(agent::FakeAcpAgent) = ask_fake_client(agent, "fs/read_text_file", Dict("sessionId" => "sync"))

# A chunk of text of the agent.
_make_text_update(text) = Dict("sessionUpdate" => "agent_message_chunk", "content" => Dict("type" => "text", "text" => text))

# Every event of `queue` once at least `count` came, in at most five seconds.
function _take_queue_events(queue::AgentEventQueue, count::Integer)
    taken = Any[]
    _wait_until(() -> (append!(taken, take_agent_events!(queue)); length(taken) >= count))
    taken
end

# The ids of the subagents that an event comes through, from the outside in, and
# the event inside them.
function _unwrap_subagent_event(event)
    ids = String[]
    while event isa AgentSubagentUpdate && event.event !== nothing
        push!(ids, event.id)
        event = event.event
    end
    ids, event
end

function test_acp_connection()
    @testset "an ACP connection" begin
        @testset "the client and the agent agree on version 1" begin
            agent = _make_fake_agent()
            connection = make_fake_connection(agent)
            initialize = only(get_received(agent, "initialize"))["params"]
            @test initialize["protocolVersion"] == 1
            @test initialize["clientCapabilities"]["fs"] ==
                  Dict{String,Any}("readTextFile" => false, "writeTextFile" => false)
            @test initialize["clientCapabilities"]["terminal"] == true
            @test initialize["clientCapabilities"]["elicitation"]["form"] == Dict{String,Any}()
            # The client takes the work of an agent: its subagents, its plans with
            # an id, its notices, its compactions and its background tasks.
            @test initialize["clientCapabilities"]["subagents"] == Dict{String,Any}()
            @test initialize["clientCapabilities"]["plan"] == Dict{String,Any}()
            @test initialize["clientCapabilities"]["session"] ==
                  Dict{String,Any}("notices" => Dict{String,Any}(), "compaction" => Dict{String,Any}())
            @test initialize["clientCapabilities"]["_meta"] == Dict{String,Any}("backgroundTasks" => Dict{String,Any}())
            @test initialize["clientInfo"]["name"] == "projectured"
            @test connection.agent_info.title == "Fake Agent"
            @test connection.agent_capabilities.session_capabilities.close !== nothing
            stop_agent_connection!(connection)
            @test connection.transport === nothing
        end

        @testset "an agent of another version is refused" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, Dict("protocolVersion" => 2))))
            message = try
                make_fake_connection(agent)
                ""
            catch exception
                sprint(showerror, exception)
            end
            @test occursin("ACP version 2", message)
        end

        @testset "a session names the MCP server, its headers and the _meta" begin
            agent = _make_fake_agent()
            connection = make_fake_connection(agent;
                session_meta = Dict("claudeCode" => Dict("options" => Dict("settings" => Dict()))))
            session_id = open_agent_session!(connection; directory = "/work",
                mcp_servers = [(name = "projectured", url = "http://127.0.0.1:4000/mcp",
                                headers = ["Authorization" => "Bearer secret"])])
            @test session_id == "session-1"
            params = only(get_received(agent, "session/new"))["params"]
            @test params["cwd"] == "/work"
            @test params["mcpServers"] == Any[Dict{String,Any}(
                "type" => "http", "name" => "projectured", "url" => "http://127.0.0.1:4000/mcp",
                "headers" => Any[Dict{String,Any}("name" => "Authorization", "value" => "Bearer secret")])]
            @test haskey(params["_meta"], "claudeCode")
            stop_agent_connection!(connection)
        end

        @testset "the _meta of a session can be a JSON text" begin
            agent = _make_fake_agent()
            connection = make_fake_connection(agent;
                session_meta = """{"claudeCode": {"options": {"thinking": {"type": "adaptive", "display": "summarized"}}}}""")
            open_agent_session!(connection)
            meta = only(get_received(agent, "session/new"))["params"]["_meta"]
            @test meta["claudeCode"]["options"]["thinking"]["display"] == "summarized"
            stop_agent_connection!(connection)
            empty = make_fake_connection(_make_fake_agent(); session_meta = "  ")
            @test isempty(empty.session_meta)
            stop_agent_connection!(empty)
            @test_throws ErrorException make_agent_connection(:acp; session_meta = "[1, 2]")
            @test_throws ErrorException make_agent_connection(:acp; session_meta = "{not json")
        end

        @testset "the instructions of a session join its _meta, beside its options" begin
            agent = _make_fake_agent()
            connection = make_fake_connection(agent;
                session_meta = """{"claudeCode": {"options": {"thinking": {"type": "adaptive", "display": "summarized"}}}}""")
            open_agent_session!(connection; instructions = "You run inside the editor.")
            options = only(get_received(agent, "session/new"))["params"]["_meta"]["claudeCode"]["options"]
            @test options["thinking"]["display"] == "summarized"
            @test options["systemPrompt"] == Dict{String,Any}("type" => "preset", "preset" => "claude_code",
                                                              "append" => "You run inside the editor.")
            # The setting of the connection keeps no instructions.
            @test !haskey(connection.session_meta["claudeCode"]["options"], "systemPrompt")
            stop_agent_connection!(connection)
            # Without a `_meta`, the instructions make one.
            bare = _make_fake_agent()
            connection = make_fake_connection(bare)
            open_agent_session!(connection; instructions = "Host.")
            params = only(get_received(bare, "session/new"))["params"]
            @test params["_meta"]["claudeCode"]["options"]["systemPrompt"]["append"] == "Host."
            # An agent that takes no system prompt gets no field for it.
            @test !haskey(params, "systemPrompt")
            stop_agent_connection!(connection)
        end

        @testset "an agent that takes a system prompt gets the instructions in its field, once" begin
            capabilities = Dict("agentCapabilities" => Dict("sessionCapabilities" => Dict(
                "resume" => Dict(), "systemPrompt" => Dict())))
            agent = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, capabilities),
                "session/resume" => (agent, params) -> Dict("configOptions" => FAKE_CONFIG_OPTIONS)))
            connection = make_fake_connection(agent;
                session_meta = """{"claudeCode": {"options": {"thinking": {"type": "adaptive", "display": "summarized"}}}}""")
            open_agent_session!(connection; instructions = "Host.")
            open_agent_session!(connection; session_id = "session-9", instructions = "Host.")
            prompt = Dict{String,Any}("mode" => "append",
                                      "content" => Any[Dict{String,Any}("type" => "text", "text" => "Host.")])
            for method in ("session/new", "session/resume")
                params = only(get_received(agent, method))["params"]
                @test params["systemPrompt"] == prompt
                # The `_meta` keeps the options of the setting, without the instructions.
                options = params["_meta"]["claudeCode"]["options"]
                @test options["thinking"]["display"] == "summarized"
                @test !haskey(options, "systemPrompt")
            end
            stop_agent_connection!(connection)
            # A session with no instructions gets no field.
            quiet = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, capabilities)))
            connection = make_fake_connection(quiet)
            open_agent_session!(connection)
            params = only(get_received(quiet, "session/new"))["params"]
            @test !haskey(params, "systemPrompt")
            @test !haskey(params, "_meta")
            stop_agent_connection!(connection)
        end

        @testset "a kept session resumes, and a session that the agent refuses opens anew" begin
            # The agent resumes the session, in its folder and with the instructions.
            agent = _make_fake_agent(Dict{String,Function}(
                "session/resume" => (agent, params) -> Dict("configOptions" => FAKE_CONFIG_OPTIONS)))
            connection = make_fake_connection(agent)
            events = Any[]
            @test open_agent_session!(connection; directory = "/work", session_id = "session-9",
                                      instructions = "Host.", on_event = event -> push!(events, event)) == "session-9"
            params = only(get_received(agent, "session/resume"))["params"]
            @test (params["sessionId"], params["cwd"]) == ("session-9", "/work")
            @test params["_meta"]["claudeCode"]["options"]["systemPrompt"]["append"] == "Host."
            @test isempty(get_received(agent, "session/new"))
            @test only(events) isa AgentOptionsUpdate
            stop_agent_connection!(connection)
            # An agent that refuses the resume opens a new session in its place.
            refusing = _make_fake_agent()
            connection = make_fake_connection(refusing)
            @test open_agent_session!(connection; directory = "/work", session_id = "session-9") == "session-1"
            @test length(get_received(refusing, "session/resume")) == 1
            @test only(get_received(refusing, "session/new"))["params"]["cwd"] == "/work"
            stop_agent_connection!(connection)
            # An agent that offers no resume gets no request for one.
            plain = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, Dict("agentCapabilities" => Dict(
                    "sessionCapabilities" => Dict("close" => Dict()))))))
            connection = make_fake_connection(plain)
            @test open_agent_session!(connection; session_id = "session-9") == "session-1"
            @test isempty(get_received(plain, "session/resume"))
            stop_agent_connection!(connection)
            # A sign-in that the resume needs is no reason for a new session.
            signed_out = _make_fake_agent(Dict{String,Function}(
                "session/resume" => (agent, params) -> throw(ProtocolException(-32000, "Authentication required"))))
            connection = make_fake_connection(signed_out)
            @test_throws AgentSignInException open_agent_session!(connection; session_id = "session-9")
            @test isempty(get_received(signed_out, "session/new"))
            stop_agent_connection!(connection)
        end

        @testset "a fork asks the agent for a copy of a session, and an agent that can not fork answers nothing" begin
            forking = Dict("agentCapabilities" => Dict("sessionCapabilities" => Dict(
                "resume" => Dict(), "fork" => Dict())))
            agent = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, forking),
                "session/fork" => (agent, params) -> Dict("sessionId" => "fork-1", "configOptions" => FAKE_CONFIG_OPTIONS)))
            connection = make_fake_connection(agent)
            events = Any[]
            queue = AgentEventQueue()
            @test fork_agent_session!(connection; session_id = "session-9", directory = "/work", instructions = "Host.",
                                      on_event = event -> push!(events, event), events = queue) == "fork-1"
            params = only(get_received(agent, "session/fork"))["params"]
            @test (params["sessionId"], params["cwd"]) == ("session-9", "/work")
            @test params["_meta"]["claudeCode"]["options"]["systemPrompt"]["append"] == "Host."
            @test isempty(get_received(agent, "session/new"))
            @test only(events) isa AgentOptionsUpdate
            # The fork is a session of the connection: its events between two
            # prompts reach its queue.
            send_fake_update(agent, "fork-1", Dict("sessionUpdate" => "session_info_update", "title" => "Fork"))
            @test only(_take_queue_events(queue, 1)) == AgentSessionInfoUpdate("Fork")
            stop_agent_connection!(connection)
            # An agent that refuses the fork, as of a session that it does not
            # keep, answers nothing and opens no session.
            refusing = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, forking),
                "session/fork" => (agent, params) -> throw(ProtocolException(-32002, "No such session"))))
            connection = make_fake_connection(refusing)
            @test fork_agent_session!(connection; session_id = "session-9") === nothing
            @test length(get_received(refusing, "session/fork")) == 1
            @test isempty(get_received(refusing, "session/new"))
            stop_agent_connection!(connection)
            # An agent that offers no fork gets no request for one.
            plain = _make_fake_agent()
            connection = make_fake_connection(plain)
            @test fork_agent_session!(connection; session_id = "session-9") === nothing
            @test isempty(get_received(plain, "session/fork"))
            stop_agent_connection!(connection)
            # A sign-in that the fork needs goes to the caller.
            signed_out = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, forking),
                "session/fork" => (agent, params) -> throw(ProtocolException(-32000, "Authentication required"))))
            connection = make_fake_connection(signed_out)
            @test_throws AgentSignInException fork_agent_session!(connection; session_id = "session-9")
            stop_agent_connection!(connection)
        end

        @testset "a load gives the history of a session before its answer, and an agent that can not load answers nothing" begin
            user_chunk(text, id) = Dict("sessionUpdate" => "user_message_chunk", "messageId" => id,
                                        "content" => Dict("type" => "text", "text" => text))
            agent = _make_fake_agent(Dict{String,Function}(
                "session/load" => function (agent, params)
                    session = params["sessionId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "session_info_update", "title" => "Stored"))
                    send_fake_update(agent, session, user_chunk("One.", "u1"))
                    send_fake_update(agent, session, merge(_make_text_update("A"), Dict("messageId" => "m1")))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "tool_call", "toolCallId" => "t1",
                        "title" => "Read a.jl", "kind" => "read", "status" => "pending"))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "tool_call_update", "toolCallId" => "t1",
                        "status" => "completed"))
                    send_fake_update(agent, session, user_chunk("Two.", "u2"))
                    send_fake_update(agent, session, merge(_make_text_update("B"), Dict("messageId" => "m2")))
                    Dict("configOptions" => FAKE_CONFIG_OPTIONS)
                end))
            connection = make_fake_connection(agent)
            events = Any[]
            queue = AgentEventQueue()
            @test load_agent_session!(connection; session_id = "stored-1", directory = "/work", instructions = "Host.",
                                      on_event = event -> push!(events, event), events = queue) == "stored-1"
            params = only(get_received(agent, "session/load"))["params"]
            @test (params["sessionId"], params["cwd"]) == ("stored-1", "/work")
            @test params["_meta"]["claudeCode"]["options"]["systemPrompt"]["append"] == "Host."
            @test only(events) isa AgentOptionsUpdate
            history = take_agent_events!(queue)
            @test history[1] == AgentSessionInfoUpdate("Stored")
            messages = filter(event -> event isa LlmMessage, history)
            @test [(message.role, only(message.content)) for message in messages] ==
                  [(:user, LlmText("One.")), (:user, LlmText("Two."))]
            @test history[2] === messages[1] && history[3:4] == Any[LlmTextStart(), LlmTextDelta("A")]
            @test history[5] == LlmTextStop() && history[6] isa AgentToolCallUpdate && history[7] isa AgentToolCallUpdate
            @test history[8] === messages[2] && history[9:10] == Any[LlmTextStart(), LlmTextDelta("B")]
            # The loaded session is a session of the connection: the next prompt
            # closes the block that the history left open, in the queue.
            send_agent_prompt!(connection, "stored-1", [LlmText("Three.")]; on_event = identity)
            @test take_agent_events!(queue) == Any[LlmTextStop()]
            stop_agent_connection!(connection)
            # An agent that does not keep the session answers nothing.
            refusing = _make_fake_agent(Dict{String,Function}(
                "session/load" => (agent, params) -> throw(ProtocolException(-32002, "No such session"))))
            connection = make_fake_connection(refusing)
            @test load_agent_session!(connection; session_id = "stored-1", directory = "/work") === nothing
            @test isempty(connection.session_queues)
            stop_agent_connection!(connection)
            # An agent that does not advertise `loadSession` gets no request.
            capabilities = deepcopy(FAKE_INITIALIZE_RESULT)
            delete!(capabilities["agentCapabilities"], "loadSession")
            plain = _make_fake_agent(Dict{String,Function}("initialize" => (agent, params) -> capabilities))
            connection = make_fake_connection(plain)
            @test load_agent_session!(connection; session_id = "stored-1", directory = "/work") === nothing
            @test isempty(get_received(plain, "session/load"))
            stop_agent_connection!(connection)
        end

        @testset "a message of the person outside a prompt of the client reaches the queue, and one in a prompt does not" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    send_fake_update(agent, params["sessionId"], Dict("sessionUpdate" => "user_message_chunk",
                        "content" => Dict("type" => "text", "text" => "Hi")))
                    send_fake_update(agent, params["sessionId"], _make_text_update("Hello"))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            queue = AgentEventQueue()
            session_id = open_agent_session!(connection; events = queue)
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Hi")]; on_event = event -> push!(events, event))
            @test events == Any[LlmTextStart(), LlmTextDelta("Hello"), LlmTextStop()]
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "user_message_chunk",
                "content" => Dict("type" => "text", "text" => "From the phone")))
            message = only(_take_queue_events(queue, 1))
            @test message isa LlmMessage && message.role === :user && only(message.content) == LlmText("From the phone")
            stop_agent_connection!(connection)
        end

        @testset "the list reads each page, with the last prompt and the holder of a session" begin
            rows = [Dict("sessionId" => "s1", "cwd" => "/work", "title" => "Fix the parser",
                         "updatedAt" => "2026-11-25T21:41:31.791Z",
                         "_meta" => Dict("claudeCode" => Dict("lastPrompt" => "And the test.", "heldBy" => "VS Code"))),
                    Dict("sessionId" => "s2", "cwd" => "/other", "updatedAt" => "2026-11-25T22:41:31+01:00"),
                    Dict("sessionId" => "s3"),
                    Dict("sessionId" => "s4", "cwd" => "/work", "updatedAt" => "yesterday")]
            agent = _make_fake_agent(Dict{String,Function}(
                "session/list" => function (agent, params)
                    cursor = get(params, "cursor", nothing)
                    cursor === nothing ? Dict("sessions" => rows[1:2], "nextCursor" => "page-2") :
                    cursor == "page-2" ? Dict("sessions" => rows[3:4], "nextCursor" => "page-3") :
                                         Dict("sessions" => Any[], "nextCursor" => "page-3")
                end))
            connection = make_fake_connection(agent)
            sessions = list_agent_sessions(connection)
            @test [session.id for session in sessions] == ["s1", "s2", "s4"]
            @test sessions[1] == AgentSessionInfo("s1", "/work", "Fix the parser", "And the test.", 1795642891.791,
                                                  "VS Code")
            @test sessions[2].title === nothing && sessions[2].holder == "" && sessions[2].updated_at == 1795642891.0
            @test sessions[3].updated_at === nothing
            # The list ends at a cursor that came before.
            @test [get(message["params"], "cursor", nothing) for message in get_received(agent, "session/list")] ==
                  [nothing, "page-2", "page-3"]
            list_agent_sessions(connection; directory = "/work")
            @test last(get_received(agent, "session/list"))["params"]["cwd"] == "/work"
            stop_agent_connection!(connection)
            # An agent that offers no list gets no request.
            capabilities = deepcopy(FAKE_INITIALIZE_RESULT)
            delete!(capabilities["agentCapabilities"]["sessionCapabilities"], "list")
            plain = _make_fake_agent(Dict{String,Function}("initialize" => (agent, params) -> capabilities))
            connection = make_fake_connection(plain)
            @test list_agent_sessions(connection) == AgentSessionInfo[]
            @test isempty(get_received(plain, "session/list"))
            stop_agent_connection!(connection)
        end

        @testset "a prompt that the agent refuses for another program throws the conflict" begin
            conflict(is_open) = ProtocolException(-32600, "VS Code holds this conversation now.";
                data = Dict("claudeCode" => Dict("heldBy" => "VS Code", "isOpen" => is_open)))
            for is_open in (true, false)
                agent = _make_fake_agent(Dict{String,Function}(
                    "session/prompt" => (agent, params) -> throw(conflict(is_open))))
                connection = make_fake_connection(agent)
                session_id = open_agent_session!(connection)
                failure = try
                    send_agent_prompt!(connection, session_id, [LlmText("Hi")]; on_event = identity)
                catch exception
                    exception
                end
                @test failure isa AgentSessionConflictException
                @test (failure.program, failure.is_open) == ("VS Code", is_open)
                @test failure.message == "VS Code holds this conversation now."
                stop_agent_connection!(connection)
            end
            # Another error of the prompt goes to the caller as it is.
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => (agent, params) -> throw(ProtocolException(-32600, "A prompt runs."))))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            @test_throws ProtocolException send_agent_prompt!(connection, session_id, [LlmText("Hi")]; on_event = identity)
            stop_agent_connection!(connection)
        end

        @testset "the options of a session at the open, at a set, and in an update" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/set_config_option" => function (agent, params)
                    options = deepcopy(FAKE_CONFIG_OPTIONS)
                    only(o for o in options if o["id"] == params["configId"])["currentValue"] = params["value"]
                    Dict("configOptions" => options)
                end,
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "current_mode_update",
                                                          "currentModeId" => "plan"))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            events = Any[]
            session_id = open_agent_session!(connection; on_event = event -> push!(events, event))
            options = only(events).options
            @test [option.category for option in options] == [:mode, :model, :thought_level]
            model = options[2]
            @test (model.id, model.name, model.current_value) == ("model", "Model", "opus")
            # A group of values shows as values.
            @test [value.name for value in model.values] == ["Opus 5.5", "Sonnet 5.5"]
            empty!(events)
            set_agent_option!(connection, session_id, "effort", "max"; on_event = event -> push!(events, event))
            @test only(get_received(agent, "session/set_config_option"))["params"] ==
                  Dict{String,Any}("sessionId" => session_id, "configId" => "effort", "value" => "max")
            @test only(events).options[3].current_value == "max"
            # A new mode during a prompt reaches the prompt as all the options.
            prompt_events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Plan it")];
                               on_event = event -> push!(prompt_events, event))
            update = only(event for event in prompt_events if event isa AgentOptionsUpdate)
            @test update.options[1].current_value == "plan"
            @test update.options[3].current_value == "max"
            @test connection.session_options[session_id][1].current_value == "plan"
            stop_agent_connection!(connection)
        end

        @testset "the usage and the title of a session during a prompt" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "usage_update",
                        "used" => 36012, "size" => 1000000, "cost" => Dict("amount" => 0.5, "currency" => "USD")))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "session_info_update",
                                                          "title" => "Reply with OK"))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Hi")]; on_event = event -> push!(events, event))
            usage = only(event for event in events if event isa AgentUsageUpdate)
            @test (usage.used, usage.size, usage.cost, usage.currency) == (36012, 1000000, 0.5, "USD")
            @test only(event for event in events if event isa AgentSessionInfoUpdate).title == "Reply with OK"
            stop_agent_connection!(connection)
        end

        @testset "the four kinds of the session and the text between two prompts reach the queue" begin
            agent = _make_fake_agent()
            connection = make_fake_connection(agent)
            queue = AgentEventQueue()
            session_id = open_agent_session!(connection; events = queue)
            send_agent_prompt!(connection, session_id, [LlmText("Hi")]; on_event = identity)
            @test isempty(take_agent_events!(queue))
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "session_info_update", "title" => "Renamed"))
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "available_commands_update",
                "availableCommands" => [Dict("name" => "review", "description" => "Review the changes",
                                             "input" => Dict("hint" => "a branch")),
                                        Dict("name" => "compact", "description" => "Compact the history")]))
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "usage_update", "used" => 5, "size" => 10))
            options = deepcopy(FAKE_CONFIG_OPTIONS)
            options[1]["currentValue"] = "plan"
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "config_option_update",
                                                     "configOptions" => options))
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "agent_message_chunk",
                                                     "content" => Dict("type" => "text", "text" => "late")))
            waiting = Any[]
            @test _wait_until(() -> (append!(waiting, take_agent_events!(queue)); length(waiting) >= 6))
            @test waiting[1] == AgentSessionInfoUpdate("Renamed")
            @test [(command.name, command.input_hint) for command in waiting[2].commands] ==
                  [("review", "a branch"), ("compact", "")]
            @test waiting[3] == AgentUsageUpdate(5, 10, nothing, "")
            @test waiting[4].options[1].current_value == "plan"
            @test waiting[5:6] == Any[LlmTextStart(), LlmTextDelta("late")]
            # The options stay current for the connection.
            @test connection.session_options[session_id][1].current_value == "plan"
            # The next prompt closes the block in the queue, and gets none of them.
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Again")]; on_event = event -> push!(events, event))
            @test take_agent_events!(queue) == Any[LlmTextStop()]
            @test isempty(events)
            stop_agent_connection!(connection)
        end

        @testset "a session with no queue drops the events between two prompts" begin
            agent = _make_fake_agent()
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "session_info_update", "title" => "Lost"))
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "agent_message_chunk",
                                                     "content" => Dict("type" => "text", "text" => "late")))
            options = deepcopy(FAKE_CONFIG_OPTIONS)
            options[1]["currentValue"] = "plan"
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "config_option_update",
                                                     "configOptions" => options))
            @test _wait_until(() -> connection.session_options[session_id][1].current_value == "plan")
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Again")]; on_event = event -> push!(events, event))
            @test isempty(events)
            @test isempty(connection.session_frames)
            stop_agent_connection!(connection)
        end

        @testset "an update that comes before the answer of an open reaches the queue" begin
            make_eager_agent() = _make_fake_agent(Dict{String,Function}(
                "session/new" => function (agent, params)
                    send_fake_update(agent, "session-1", Dict("sessionUpdate" => "available_commands_update",
                        "availableCommands" => [Dict("name" => "review", "description" => "Review")]))
                    Dict("sessionId" => "session-1", "configOptions" => FAKE_CONFIG_OPTIONS)
                end))
            connection = make_fake_connection(make_eager_agent())
            queue = AgentEventQueue()
            open_agent_session!(connection; events = queue)
            @test only(only(take_agent_events!(queue)).commands).name == "review"
            @test isempty(connection.opening_events) && isempty(connection.opening_frames)
            @test connection.opening_count == 0
            stop_agent_connection!(connection)
            # Without a queue, the open drops them.
            connection = make_fake_connection(make_eager_agent())
            open_agent_session!(connection)
            @test isempty(connection.opening_events) && isempty(connection.session_frames)
            @test connection.session_queues == Dict{String,Union{Nothing,AgentEventQueue}}("session-1" => nothing)
            stop_agent_connection!(connection)
        end

        @testset "an agent that needs a sign-in says how" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/new" => (agent, params) -> throw(ProtocolException(-32000, "Authentication required")),
                "session/prompt" => (agent, params) -> throw(ProtocolException(-32000, "Authentication required"))))
            directory = mktempdir()
            connection = make_fake_connection(agent; command = ["fake-agent", "--stdio"],
                                              environment = Dict("FAKE_HOME" => "/h"), directory)
            # The client says that it runs a sign-in in a terminal.
            capabilities = only(get_received(agent, "initialize"))["params"]["clientCapabilities"]
            @test capabilities["auth"]["terminal"] === true
            failure = try
                open_agent_session!(connection)
            catch exception
                exception
            end
            @test failure isa AgentSignInException
            @test occursin("Fake Agent needs a sign-in. Run `fake /login` in the terminal.", sprint(showerror, failure))
            @test failure.agent_title == "Fake Agent"
            # The method runs the command of the agent with its arguments, in its folder.
            method = only(failure.methods)
            @test (method.id, method.name) == ("fake-login", "Log in")
            @test method.command.exec == ["fake-agent", "--stdio", "--cli"]
            @test method.command.dir == directory
            @test "FAKE_HOME=/h" in method.command.env
            # The built-in agent has no command line: its method `--login` runs the
            # sign-in command that its program runs.
            builtin = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, Dict("authMethods" => [Dict(
                    "id" => "claude-login", "name" => "Sign in", "type" => "terminal", "args" => ["--login"])])),
                "session/new" => (agent, params) -> throw(ProtocolException(-32000, "Authentication required"))))
            builtin_connection = make_fake_connection(builtin; directory)
            builtin_failure = try
                open_agent_session!(builtin_connection)
            catch exception
                exception
            end
            builtin_method = only(builtin_failure.methods)
            @test builtin_method.command.exec == ["claude", "auth", "login"]
            @test builtin_method.command.dir == directory
            stop_agent_connection!(builtin_connection)
            # A prompt that the agent refuses for a sign-in throws the same.
            @test_throws AgentSignInException send_agent_prompt!(connection, "session-1", [LlmText("Hi")];
                                                                 on_event = event -> nothing)
            stop_agent_connection!(connection)
        end

        @testset "an agent runs its own sign-in when the client asks for it" begin
            # A method with no type has the type `agent`, as the methods of
            # `codex-acp` have; a method of another type is not offered.
            methods = [Dict("id" => "chat-gpt", "name" => "ChatGPT", "description" => "Use ChatGPT to authenticate"),
                       Dict("id" => "browser", "name" => "Browser", "type" => "agent"),
                       Dict("id" => "variable", "name" => "Variable", "type" => "env_var", "vars" => Any[])]
            completes = Ref(true)
            agent = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, Dict("authMethods" => methods)),
                "session/new" => (agent, params) -> throw(ProtocolException(-32000, "Authentication required")),
                "authenticate" => (agent, params) -> completes[] ? Dict() :
                    throw(ProtocolException(-32000, "Sign-in did not complete"))))
            connection = make_fake_connection(agent)
            failure = try
                open_agent_session!(connection)
            catch exception
                exception
            end
            @test [(method.id, method.name, method.description) for method in failure.methods] ==
                  [("chat-gpt", "ChatGPT", "Use ChatGPT to authenticate"), ("browser", "Browser", "")]
            @test all(method -> method.command === nothing, failure.methods)
            # The client asks the agent, which answers when the person signed in.
            @test sign_in_agent!(connection, "chat-gpt")
            @test only(get_received(agent, "authenticate"))["params"] == Dict{String,Any}("methodId" => "chat-gpt")
            # A sign-in that did not complete throws. A method that the agent does
            # not run itself gets no request.
            completes[] = false
            @test_throws ProtocolException sign_in_agent!(connection, "browser")
            @test !sign_in_agent!(connection, "variable")
            @test !sign_in_agent!(connection, "unknown")
            @test length(get_received(agent, "authenticate")) == 2
            stop_agent_connection!(connection)
        end

        @testset "an agent signs out when it says that it can" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT, Dict("agentCapabilities" => Dict(
                    "auth" => Dict("logout" => Dict())))),
                "logout" => (agent, params) -> Dict()))
            connection = make_fake_connection(agent)
            @test has_agent_sign_out(connection)
            @test sign_out_agent!(connection)
            @test length(get_received(agent, "logout")) == 1
            stop_agent_connection!(connection)
            @test !has_agent_sign_out(connection)
            # An agent that does not say so gets no request.
            plain = _make_fake_agent()
            connection = make_fake_connection(plain)
            @test !has_agent_sign_out(connection)
            @test !sign_out_agent!(connection)
            @test isempty(get_received(plain, "logout"))
            stop_agent_connection!(connection)
        end

        @testset "an agent whose initialize breaks the schema still starts" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> Dict(
                    "protocolVersion" => 1, "agentCapabilities" => [1], "authMethods" => [1],
                    "agentInfo" => Dict("title" => "Odd Agent")),
                "session/new" => (agent, params) -> throw(ProtocolException(-32000, "Authentication required"))))
            connection = make_fake_connection(agent)
            @test !connection.agent_capabilities.load_session
            @test isempty(connection.auth_methods)
            message = try
                open_agent_session!(connection)
                ""
            catch exception
                sprint(showerror, exception)
            end
            @test occursin("Odd Agent needs a sign-in.", message)
            # An agent that lists no `close` gets no `session/close`.
            close_agent_session!(connection, "session-1")
            @test isempty(get_received(agent, "session/close"))
            stop_agent_connection!(connection)
        end

        @testset "the updates of a prompt arrive as events, in order" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "agent_thought_chunk",
                                                          "content" => Dict("type" => "text", "text" => "think")))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "agent_message_chunk",
                                                          "content" => Dict("type" => "text", "text" => "Hi")))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "tool_call", "toolCallId" => "t1",
                                                          "title" => "Run", "kind" => "execute", "status" => "pending"))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "usage_update", "used" => 1, "size" => 2))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "agent_message_chunk",
                                                          "content" => Dict("type" => "text", "text" => "Done")))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            events = Any[]
            stop_reason = send_agent_prompt!(connection, session_id, [LlmText("Hello")];
                                             on_event = event -> push!(events, event))
            @test stop_reason === :end_turn
            prompt = only(get_received(agent, "session/prompt"))["params"]
            @test prompt["prompt"] == Any[Dict{String,Any}("type" => "text", "text" => "Hello")]
            @test events[1:6] == Any[LlmThinkingStart(), LlmThinkingDelta("think"), LlmThinkingStop(),
                                     LlmTextStart(), LlmTextDelta("Hi"), LlmTextStop()]
            @test events[7] isa AgentToolCallUpdate && events[7].id == "t1"
            @test events[8] == AgentUsageUpdate(1, 2, nothing, "")
            @test events[9:end] == Any[LlmTextStart(), LlmTextDelta("Done"), LlmTextStop()]
            @test isempty(connection.turns)
            stop_agent_connection!(connection)
        end

        @testset "a person answers a permission request" begin
            outcome = Ref{Any}(nothing)
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    answer = ask_fake_client(agent, "session/request_permission", Dict(
                        "sessionId" => params["sessionId"],
                        "toolCall" => Dict("toolCallId" => "t1", "title" => "Edit a.jl", "kind" => "edit"),
                        "options" => [Dict("optionId" => "allow", "name" => "Allow", "kind" => "allow_once"),
                                      Dict("optionId" => "reject", "name" => "Reject", "kind" => "reject_once")]))
                    outcome[] = answer["result"]["outcome"]
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            requests = AgentPermissionRequest[]
            on_event = function (event)
                event isa AgentPermissionRequest || return
                push!(requests, event)
                # A person answers later, from another task.
                @async event.reply("allow")
            end
            @test send_agent_prompt!(connection, session_id, [LlmText("Edit")]; on_event) === :end_turn
            request = only(requests)
            @test request.tool_call.title == "Edit a.jl"
            @test [option.kind for option in request.options] == [:allow_once, :reject_once]
            @test outcome[] == Dict{String,Any}("outcome" => "selected", "optionId" => "allow")
            # A second reply does nothing, and says so.
            @test request.reply("reject") == false
            @test outcome[]["optionId"] == "allow"
            stop_agent_connection!(connection)
        end

        @testset "a cancel answers the waiting request as cancelled" begin
            outcome = Ref{Any}(nothing)
            asked = Threads.Event()
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    answer = ask_fake_client(agent, "session/request_permission", Dict(
                        "sessionId" => params["sessionId"],
                        "toolCall" => Dict("toolCallId" => "t1"),
                        "options" => [Dict("optionId" => "allow", "name" => "Allow", "kind" => "allow_once")]))
                    outcome[] = answer["result"]["outcome"]
                    Dict("stopReason" => "cancelled")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            task = @async send_agent_prompt!(connection, session_id, [LlmText("Edit")];
                                             on_event = event -> event isa AgentPermissionRequest && notify(asked))
            wait(asked)
            cancel_agent_prompt!(connection, session_id)
            @test _wait_until(() -> istaskdone(task))
            @test fetch(task) === :cancelled
            @test outcome[] == Dict{String,Any}("outcome" => "cancelled")
            @test only(get_received(agent, "session/cancel"))["params"]["sessionId"] == session_id
            stop_agent_connection!(connection)
        end

        @testset "a person answers, declines, or a cancel ends a question form" begin
            schema = Dict(
                "type" => "object", "required" => ["question_1"],
                "properties" => Dict(
                    "question_2" => Dict("type" => "array", "title" => "Parts",
                                         "items" => Dict("anyOf" => [Dict("const" => "a", "title" => "A"),
                                                                     Dict("const" => "b", "title" => "B")])),
                    "question_1" => Dict("type" => "string", "title" => "Colour", "description" => "Which colour?",
                                         "oneOf" => [Dict("const" => "Red", "title" => "Red", "description" => "warm"),
                                                     Dict("const" => "Blue", "title" => "Blue")]),
                    "question_1_other" => Dict("type" => "string", "title" => "Other"),
                    "size" => Dict("type" => "integer"),
                    "plain" => Dict("type" => "string", "enum" => ["x", "y"]),
                    "odd" => Dict("type" => "object")))
            answers = Any[]
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    answer = ask_fake_client(agent, "elicitation/create", Dict(
                        "sessionId" => params["sessionId"], "mode" => "form",
                        "message" => "Answer, please.", "requestedSchema" => schema))
                    push!(answers, answer["result"])
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            requests = AgentQuestionRequest[]
            choose(values) = event -> event isa AgentQuestionRequest &&
                                      (push!(requests, event); @async event.reply(values))
            values = Dict{String,Any}("question_1" => "Red", "question_2" => ["a", "b"], "unknown" => 1)
            @test send_agent_prompt!(connection, session_id, [LlmText("Ask")]; on_event = choose(values)) === :end_turn
            request = only(requests)
            @test request.message == "Answer, please."
            # The fields in the order of their names, each of the kind that its schema says.
            @test [(field.name, field.kind) for field in request.fields] ==
                  [("odd", :text), ("plain", :choice), ("question_1", :choice), ("question_1_other", :text),
                   ("question_2", :choices), ("size", :integer)]
            colour = request.fields[3]
            @test (colour.title, colour.description, colour.is_required) == ("Colour", "Which colour?", true)
            @test [(option.value, option.name, option.description) for option in colour.options] ==
                  [("Red", "Red", "warm"), ("Blue", "Blue", "")]
            @test [option.value for option in request.fields[2].options] == ["x", "y"]
            @test only(answers) == Dict{String,Any}("action" => "accept",
                "content" => Dict{String,Any}("question_1" => "Red", "question_2" => ["a", "b"]))
            @test request.reply(Dict{String,Any}()) == false
            # A decline.
            @test send_agent_prompt!(connection, session_id, [LlmText("Ask")]; on_event = choose(nothing)) === :end_turn
            @test answers[2] == Dict{String,Any}("action" => "decline")
            # A cancel of the turn cancels the form that waits.
            asked = Threads.Event()
            task = @async send_agent_prompt!(connection, session_id, [LlmText("Ask")];
                                             on_event = event -> event isa AgentQuestionRequest && notify(asked))
            wait(asked)
            cancel_agent_prompt!(connection, session_id)
            @test _wait_until(() -> istaskdone(task))
            @test answers[3] == Dict{String,Any}("action" => "cancel")
            stop_agent_connection!(connection)
        end

        @testset "an agent that says so takes a prompt into the turn that runs" begin
            steered = Any[]
            agent = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT,
                    Dict("_meta" => Dict("steering" => Dict("supported" => true)))),
                "_session/steering" => function (agent, params)
                    push!(steered, params)
                    Dict("outcome" => length(steered) == 1 ? "injected" : "failed")
                end))
            connection = make_fake_connection(agent)
            @test has_agent_steering(connection)
            @test steer_agent_prompt!(connection, "session-1", [LlmText("Also this")])
            @test steered[1]["sessionId"] == "session-1"
            @test steered[1]["prompt"] == Any[Dict{String,Any}("type" => "text", "text" => "Also this")]
            # An outcome that is not a delivery is a prompt that the agent did not take.
            @test !steer_agent_prompt!(connection, "session-1", [LlmText("Again")])
            stop_agent_connection!(connection)
            @test !has_agent_steering(connection)
            # An agent that does not say so gets no request.
            plain = _make_fake_agent()
            connection = make_fake_connection(plain)
            @test !has_agent_steering(connection)
            @test !steer_agent_prompt!(connection, "session-1", [LlmText("x")])
            @test isempty(get_received(plain, "_session/steering"))
            stop_agent_connection!(connection)
        end

        @testset "the agent withdraws a request that waits" begin
            outcome = Ref{Any}(nothing)
            requests = AgentPermissionRequest[]
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    asked = @async ask_fake_client(agent, "session/request_permission", Dict(
                        "sessionId" => params["sessionId"],
                        "toolCall" => Dict("toolCallId" => "t1"),
                        "options" => [Dict("optionId" => "allow", "name" => "Allow", "kind" => "allow_once")]))
                    _wait_until(() -> !isempty(requests))
                    send_fake_message(agent, Dict("jsonrpc" => "2.0", "method" => "\$/cancel_request",
                                                  "params" => Dict("requestId" => agent.next_id)))
                    outcome[] = fetch(asked)["result"]["outcome"]
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            send_agent_prompt!(connection, session_id, [LlmText("Edit")];
                               on_event = event -> event isa AgentPermissionRequest && push!(requests, event))
            @test outcome[] == Dict{String,Any}("outcome" => "cancelled")
            @test only(requests).reply("allow") == false
            stop_agent_connection!(connection)
        end

        @testset "the client refuses a file" begin
            answers = Dict{String,Any}()
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    answers["fs/read_text_file"] =
                        ask_fake_client(agent, "fs/read_text_file", Dict("sessionId" => params["sessionId"]))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            send_agent_prompt!(connection, session_id, [LlmText("Read")]; on_event = identity)
            @test answers["fs/read_text_file"]["error"]["code"] == -32601
            stop_agent_connection!(connection)
        end

        @testset "the five requests of a terminal reach the editor, and a tool call names its terminal" begin
            answers = Dict{String,Any}()
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    answers["create"] = ask_fake_client(agent, "terminal/create", Dict(
                        "sessionId" => session, "command" => "bash", "args" => ["-c", "make"], "cwd" => "/work",
                        "env" => [Dict("name" => "MODE", "value" => "release")], "outputByteLimit" => 30000))
                    terminal_id = answers["create"]["result"]["terminalId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "tool_call", "toolCallId" => "tu_1",
                                                          "title" => "make", "kind" => "execute", "status" => "in_progress",
                                                          "content" => [Dict("type" => "terminal",
                                                                             "terminalId" => terminal_id)]))
                    for method in ("output", "wait_for_exit", "kill", "release")
                        answers[method] = ask_fake_client(agent, "terminal/" * method,
                                                          Dict("sessionId" => session, "terminalId" => terminal_id))
                    end
                    answers["unknown"] = ask_fake_client(agent, "terminal/output",
                                                         Dict("sessionId" => session, "terminalId" => "T0"))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            requests = AgentTerminalRequest[]
            tool_calls = AgentToolCallUpdate[]
            on_event = function (event)
                event isa AgentToolCallUpdate && push!(tool_calls, event)
                event isa AgentTerminalRequest || return
                push!(requests, event)
                answer = event.method === :create ? "T7" :
                         event.method === :output && event.terminal_id != "T7" ?
                             ArgumentError("No terminal `T0` is open in this session.") :
                         event.method === :output ? (output = "built\n", truncated = true, exit_code = 0, signal = nothing) :
                         event.method === :wait_for_exit ? (exit_code = nothing, signal = "SIGINT") : true
                # The editor answers on a task of its own.
                @async event.reply(answer)
            end
            @test send_agent_prompt!(connection, session_id, [LlmText("Build")]; on_event) === :end_turn
            create = first(requests)
            @test (create.session_id, create.command, create.arguments, create.directory, create.environment,
                   create.output_byte_limit) == (session_id, "bash", ["-c", "make"], "/work", ["MODE" => "release"], 30000)
            @test [request.method for request in requests] == [:create, :output, :wait_for_exit, :kill, :release, :output]
            @test all(request -> request.terminal_id == "T7", requests[2:5])
            @test answers["create"]["result"] == Dict{String,Any}("terminalId" => "T7")
            output = answers["output"]["result"]
            @test (output["output"], output["truncated"], output["exitStatus"]["exitCode"]) == ("built\n", true, 0)
            @test get(output["exitStatus"], "signal", nothing) === nothing
            @test answers["wait_for_exit"]["result"]["signal"] == "SIGINT"
            @test get(answers["wait_for_exit"]["result"], "exitCode", nothing) === nothing
            @test answers["kill"]["result"] == Dict{String,Any}() && answers["release"]["result"] == Dict{String,Any}()
            # An exception of the editor is an error answer that says why.
            @test answers["unknown"]["error"]["code"] == -32602
            @test occursin("No terminal `T0`", answers["unknown"]["error"]["message"])
            # The content of the tool call names its terminal.
            @test only(call for call in tool_calls if call.id == "tu_1").terminal_ids == ["T7"]
            # A second reply does nothing, and says so.
            @test create.reply("T8") == false
            stop_agent_connection!(connection)
        end

        @testset "a cancel answers a terminal request that waits as cancelled" begin
            answers = Dict{String,Any}()
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    answers["wait"] = ask_fake_client(agent, "terminal/wait_for_exit",
                                                      Dict("sessionId" => params["sessionId"], "terminalId" => "T7"))
                    Dict("stopReason" => "cancelled")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            waiting = AgentTerminalRequest[]
            on_event = event -> event isa AgentTerminalRequest && push!(waiting, event)
            prompt = @async send_agent_prompt!(connection, session_id, [LlmText("Wait")]; on_event)
            @test _wait_until(() -> !isempty(waiting))
            cancel_agent_prompt!(connection, session_id)
            @test fetch(prompt) === :cancelled
            @test answers["wait"]["error"]["code"] == -32800
            @test only(waiting).reply((exit_code = 0, signal = nothing)) == false
            stop_agent_connection!(connection)
        end

        @testset "a session closes when the agent can close it" begin
            agent = _make_fake_agent()
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            close_agent_session!(connection, session_id)
            @test only(get_received(agent, "session/close"))["params"]["sessionId"] == session_id
            stop_agent_connection!(connection)
        end

        @testset "a request waits no more when the agent ends" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => (agent, params) -> (close(agent.to_client); Dict("stopReason" => "end_turn"))))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            @test_throws ProtocolException send_agent_prompt!(connection, session_id, [LlmText("Hi")];
                                                                on_event = identity)
            stop_agent_connection!(connection)
        end

        @testset "a prompt takes text and pictures" begin
            picture = LlmImage("image/png", UInt8[1, 2, 3])
            agent = _make_fake_agent()
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            send_agent_prompt!(connection, session_id, [LlmText("See"), picture]; on_event = identity)
            prompt = only(get_received(agent, "session/prompt"))["params"]["prompt"]
            @test prompt[2] == Dict{String,Any}("type" => "image", "mimeType" => "image/png", "data" => "AQID")
            @test_throws ArgumentError send_agent_prompt!(connection, session_id,
                [LlmToolUse("t1", "x", Dict{String,Any}())]; on_event = identity)
            stop_agent_connection!(connection)
            # An agent that takes no images gets a line in place of the picture.
            agent = _make_fake_agent(Dict{String,Function}(
                "initialize" => (agent, params) -> merge(FAKE_INITIALIZE_RESULT,
                                                         Dict("agentCapabilities" => Dict()))))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            send_agent_prompt!(connection, session_id, [picture]; on_event = identity)
            block = only(only(get_received(agent, "session/prompt"))["params"]["prompt"])
            @test block["type"] == "text"
            @test occursin("picture is left out", block["text"])
            stop_agent_connection!(connection)
        end

        @testset "a child and a child of a child reach the prompt through their parents" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => "child-1", "title" => "Explore", "description" => "general-purpose",
                        "state" => Dict("state" => "running"), "capabilities" => Dict("cancel" => Dict())))
                    send_fake_update(agent, "child-1", Dict("sessionUpdate" => "user_message_chunk",
                        "content" => Dict("type" => "text", "text" => "Find the bug")))
                    send_fake_update(agent, "child-1", Dict("sessionUpdate" => "agent_message_chunk",
                        "content" => Dict("type" => "text", "text" => "Looking"), "messageId" => "m1"))
                    send_fake_update(agent, "child-1", Dict("sessionUpdate" => "tool_call", "toolCallId" => "t1",
                        "title" => "Read a.jl", "kind" => "read", "status" => "pending"))
                    send_fake_update(agent, "child-1", Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => "child-2", "title" => "Deeper", "state" => Dict("state" => "running")))
                    send_fake_update(agent, "child-2", Dict("sessionUpdate" => "agent_message_chunk",
                        "content" => Dict("type" => "text", "text" => "Deep")))
                    send_fake_update(agent, "child-1", Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => "child-2", "state" => Dict("state" => "idle", "stopReason" => "end_turn",
                            "usage" => Dict("totalTokens" => 50, "inputTokens" => 40, "outputTokens" => 10))))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => "child-1", "state" => Dict("state" => "idle", "stopReason" => "end_turn"),
                        "_meta" => Dict("claudeCode" => Dict("usage" => Dict("totalTokens" => 1200,
                            "toolUses" => 3, "durationMs" => 4500), "lastToolName" => "Read",
                            "summary" => "Found it"))))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "agent_message_chunk",
                        "content" => Dict("type" => "text", "text" => "Done")))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            queue = AgentEventQueue()
            session_id = open_agent_session!(connection; events = queue)
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Look")]; on_event = event -> push!(events, event))
            unwrapped = [_unwrap_subagent_event(event) for event in events]
            @test [first(pair) for pair in unwrapped] == [
                String[], ["child-1"], ["child-1"], ["child-1"], ["child-1"], ["child-1"], ["child-1"],
                ["child-1", "child-2"], ["child-1", "child-2"], ["child-1", "child-2"], ["child-1"], String[],
                String[], String[], String[]]
            inner = [last(pair) for pair in unwrapped]
            started = inner[1]
            @test (started.id, started.title, started.description, started.state, started.can_cancel) ==
                  ("child-1", "Explore", "general-purpose", :running, true)
            # The prompt of the subagent is a message of the person.
            @test inner[2] isa LlmMessage && inner[2].role === :user && only(inner[2].content) == LlmText("Find the bug")
            # A child has its own frame: the tool call closes its block.
            @test inner[3:5] == Any[LlmTextStart(), LlmTextDelta("Looking"), LlmTextStop()]
            @test inner[6] isa AgentToolCallUpdate && (inner[6].id, inner[6].kind) == ("t1", :read)
            @test inner[7] isa AgentSubagentUpdate && (inner[7].id, inner[7].state) == ("child-2", :running)
            # The idle state of a child closes the block that it left open.
            @test inner[8:10] == Any[LlmTextStart(), LlmTextDelta("Deep"), LlmTextStop()]
            @test (inner[11].id, inner[11].state, inner[11].stop_reason, inner[11].token_count) ==
                  ("child-2", :idle, :end_turn, 50)
            idle = inner[12]
            @test (idle.id, idle.state, idle.stop_reason, idle.token_count, idle.tool_call_count, idle.duration) ==
                  ("child-1", :idle, :end_turn, 1200, 3, 4.5)
            @test (idle.last_tool, idle.summary) == ("Read", "Found it")
            # The text of the session has a frame of its own.
            @test inner[13:15] == Any[LlmTextStart(), LlmTextDelta("Done"), LlmTextStop()]
            # The two children ended their work, and only their parents stay.
            @test isempty(connection.session_parents) && isempty(connection.session_frames)
            @test connection.finished_parents == Dict("child-1" => session_id, "child-2" => "child-1")
            @test connection.finished_children == Dict(session_id => ["child-2", "child-1"])
            # A child that works after the prompt reaches the queue of the session.
            send_fake_update(agent, "child-2", Dict("sessionUpdate" => "agent_message_chunk",
                "content" => Dict("type" => "text", "text" => "Later")))
            waiting = Any[]
            @test _wait_until(() -> (append!(waiting, take_agent_events!(queue)); length(waiting) >= 2))
            @test [_unwrap_subagent_event(event) for event in waiting] ==
                  [(["child-1", "child-2"], LlmTextStart()), (["child-1", "child-2"], LlmTextDelta("Later"))]
            # The close of the session forgets its children.
            close_agent_session!(connection, session_id)
            @test isempty(connection.session_parents) && isempty(connection.session_frames)
            @test isempty(connection.finished_parents) && isempty(connection.finished_children)
            stop_agent_connection!(connection)
        end

        @testset "two plans, a Markdown plan and a removal reach the prompt" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    entry(content, status; meta...) = Dict("content" => content, "priority" => "medium",
                        "status" => status, "_meta" => Dict("claudeCode" => Dict(String(key) => value
                                                                                 for (key, value) in meta)))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "plan_update", "plan" => Dict(
                        "type" => "items", "planId" => "tasks", "entries" => [
                            entry("Read", "completed"; taskId = "1"),
                            entry("Write", "in_progress"; taskId = "2", activeForm = "Writing",
                                  description = "Write a.jl", blockedBy = ["1"])])))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "plan_update", "plan" => Dict(
                        "type" => "items", "planId" => "child-tasks", "entries" => [entry("Test", "pending")])))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "plan_update", "plan" => Dict(
                        "type" => "markdown", "planId" => "plan-mode", "content" => "# Plan\n\n1. Read")))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "plan_removed", "planId" => "child-tasks"))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "plan", "entries" => [
                        Dict("content" => "Old", "priority" => "low", "status" => "pending")]))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Plan")]; on_event = event -> push!(events, event))
            plans = AgentPlanUpdate[event for event in events if event isa AgentPlanUpdate]
            @test [(plan.id, length(plan.entries), plan.markdown, plan.is_removed) for plan in plans] ==
                  [("tasks", 2, nothing, false), ("child-tasks", 1, nothing, false),
                   ("plan-mode", 0, "# Plan\n\n1. Read", false), ("child-tasks", 0, nothing, true),
                   ("", 1, nothing, false)]
            write = plans[1].entries[2]
            @test (write.id, write.active_title, write.description, write.blocked_by) ==
                  ("2", "Writing", "Write a.jl", ["1"])
            @test plans[1].entries[1].id == "1" && isempty(plans[1].entries[1].blocked_by)
            stop_agent_connection!(connection)
        end

        @testset "a background task, and its patch between two prompts, which reaches the queue" begin
            send_task(agent, params) = send_fake_message(agent, Dict("jsonrpc" => "2.0",
                "method" => "_session/background_task", "params" => params))
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    send_task(agent, Dict("sessionId" => params["sessionId"], "taskId" => "task-1",
                        "kind" => "local_bash", "title" => "sleep 10", "status" => "running",
                        "startTime" => 1_700_000_000_000, "canStop" => true, "toolCallId" => "t1"))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            queue = AgentEventQueue()
            session_id = open_agent_session!(connection; events = queue)
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Sleep")]; on_event = event -> push!(events, event))
            started = only(events)
            @test started isa AgentBackgroundTaskUpdate
            @test (started.id, started.kind, started.title, started.status, started.start_time, started.can_stop) ==
                  ("task-1", :local_bash, "sleep 10", :running, 1.7e9, true)
            # The task ends after the prompt: a patch with the keys that changed.
            send_task(agent, Dict("sessionId" => session_id, "taskId" => "task-1", "status" => "completed",
                                  "endTime" => 1_700_000_010_000, "canStop" => false,
                                  "outputUri" => "file:///tmp/task-1.output"))
            waiting = Any[]
            @test _wait_until(() -> (append!(waiting, take_agent_events!(queue)); !isempty(waiting)))
            ended = only(waiting)
            @test (ended.id, ended.status, ended.end_time, ended.can_stop, ended.output_uri) ==
                  ("task-1", :completed, 1.70000001e9, false, "file:///tmp/task-1.output")
            @test ended.kind === nothing && ended.title === nothing && ended.start_time === nothing
            stop_agent_connection!(connection)
        end

        @testset "a stop of a background task, and a cancel of a child" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "_session/stop_background_task" => (agent, params) -> params["taskId"] == "task-1" ? Dict() :
                    throw(ProtocolException(-32602, "No background task `$(params["taskId"])` runs."))))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            @test stop_agent_background_task!(connection, session_id, "task-1") === true
            @test stop_agent_background_task!(connection, session_id, "task-9") === false
            @test [message["params"] for message in get_received(agent, "_session/stop_background_task")] ==
                  [Dict{String,Any}("sessionId" => session_id, "taskId" => "task-1"),
                   Dict{String,Any}("sessionId" => session_id, "taskId" => "task-9")]
            # A cancel of a child is a `session/cancel` of the child session.
            @test cancel_agent_subagent!(connection, session_id, "child-1") === nothing
            @test _wait_until(() -> !isempty(get_received(agent, "session/cancel")))
            @test only(get_received(agent, "session/cancel"))["params"]["sessionId"] == "child-1"
            stop_agent_connection!(connection)
        end

        @testset "a stop, a start and a resume of the same id end the old block and reach the new queue" begin
            resume = (agent, params) -> Dict("configOptions" => FAKE_CONFIG_OPTIONS)
            first_agent = _make_fake_agent(Dict{String,Function}("session/resume" => resume))
            connection = make_fake_connection(first_agent)
            first_queue = AgentEventQueue()
            session_id = open_agent_session!(connection; events = first_queue)
            send_fake_update(first_agent, session_id, _make_text_update("late"))
            streamed = _take_queue_events(first_queue, 2)
            stop_agent_connection!(connection)
            @test vcat(streamed, take_agent_events!(first_queue)) ==
                  Any[LlmTextStart(), LlmTextDelta("late"), LlmTextStop()]
            @test isempty(connection.session_queues) && isempty(connection.session_frames)
            @test isempty(connection.session_options) && isempty(connection.opening_events)
            # The agent starts again, and the session resumes with a new queue.
            second_agent = _make_fake_agent(Dict{String,Function}("session/resume" => resume))
            connection.streams = client_streams(second_agent)
            start_agent_connection!(connection)
            second_queue = AgentEventQueue()
            @test open_agent_session!(connection; session_id, events = second_queue) == session_id
            send_fake_update(second_agent, session_id, _make_text_update("again"))
            again = _take_queue_events(second_queue, 2)
            @test again == Any[LlmTextStart(), LlmTextDelta("again")]
            @test isempty(take_agent_events!(first_queue))
            # A second open of the same id ends the block of the first in its queue.
            third_queue = AgentEventQueue()
            open_agent_session!(connection; session_id, events = third_queue)
            @test take_agent_events!(second_queue) == Any[LlmTextStop()]
            send_fake_update(second_agent, session_id, _make_text_update("last"))
            last_events = _take_queue_events(third_queue, 2)
            # A close ends the open block too.
            close_agent_session!(connection, session_id)
            @test vcat(last_events, take_agent_events!(third_queue)) ==
                  Any[LlmTextStart(), LlmTextDelta("last"), LlmTextStop()]
            stop_agent_connection!(connection)
        end

        @testset "two chunks while an open waits give one block, which goes on in the queue" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/new" => function (agent, params)
                    send_fake_update(agent, "session-1", _make_text_update("a"))
                    send_fake_update(agent, "session-1", _make_text_update("b"))
                    Dict("sessionId" => "session-1", "configOptions" => FAKE_CONFIG_OPTIONS)
                end))
            connection = make_fake_connection(agent)
            queue = AgentEventQueue()
            session_id = open_agent_session!(connection; events = queue)
            @test take_agent_events!(queue) == Any[LlmTextStart(), LlmTextDelta("a"), LlmTextDelta("b")]
            send_fake_update(agent, session_id, _make_text_update("c"))
            @test _take_queue_events(queue, 1) == Any[LlmTextDelta("c")]
            send_agent_prompt!(connection, session_id, [LlmText("Hi")]; on_event = identity)
            @test take_agent_events!(queue) == Any[LlmTextStop()]
            stop_agent_connection!(connection)
        end

        @testset "many children that finish leave no entries, and a late update still arrives" begin
            count = FINISHED_SUBAGENT_LIMIT + 44
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    for k in 1:count
                        child = "child-$(k)"
                        send_fake_update(agent, session, Dict("sessionUpdate" => "subagent_update",
                            "sessionId" => child, "state" => Dict("state" => "running")))
                        send_fake_update(agent, child, _make_text_update("work $(k)"))
                        send_fake_update(agent, session, Dict("sessionUpdate" => "subagent_update",
                            "sessionId" => child, "state" => Dict("state" => "idle", "stopReason" => "end_turn")))
                    end
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            queue = AgentEventQueue()
            session_id = open_agent_session!(connection; events = queue)
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Go")]; on_event = event -> push!(events, event))
            @test length(events) == 5 * count
            @test isempty(connection.session_parents) && isempty(connection.session_frames)
            @test collect(keys(connection.session_options)) == [session_id]
            @test length(connection.finished_parents) == FINISHED_SUBAGENT_LIMIT
            @test connection.finished_children[session_id] == ["child-$(k)" for k in 45:count]
            # The late update of a child that finished reaches the queue, and adds nothing.
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "subagent_update", "sessionId" => "child-$(count)",
                "_meta" => Dict("claudeCode" => Dict("summary" => "Done"))))
            late = only(_take_queue_events(queue, 1))
            @test (late.id, late.summary, late.state) == ("child-$(count)", "Done", nothing)
            @test isempty(connection.session_parents)
            @test collect(keys(connection.session_frames)) == [session_id]
            # A child that comes back to work is a child again.
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "subagent_update", "sessionId" => "child-$(count)",
                "state" => Dict("state" => "running")))
            @test only(_take_queue_events(queue, 1)).state === :running
            @test connection.session_parents == Dict("child-$(count)" => session_id)
            @test !haskey(connection.finished_parents, "child-$(count)")
            # A subagent update of a session that closed adds nothing.
            close_agent_session!(connection, session_id)
            send_fake_update(agent, session_id, Dict("sessionUpdate" => "subagent_update", "sessionId" => "child-x",
                "state" => Dict("state" => "running")))
            _sync_fake_reader(agent)
            @test isempty(connection.session_parents) && isempty(connection.finished_parents)
            @test isempty(connection.finished_children) && isempty(connection.session_frames)
            stop_agent_connection!(connection)
        end

        @testset "a subagent update that would make a cycle is ignored" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => "child-1", "state" => Dict("state" => "running")))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => session, "state" => Dict("state" => "running")))
                    send_fake_update(agent, "child-1", Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => session, "state" => Dict("state" => "running")))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Go")]; on_event = event -> push!(events, event))
            @test only(events).id == "child-1"
            @test connection.session_parents == Dict("child-1" => session_id)
            stop_agent_connection!(connection)
        end

        @testset "a message between sessions to a child is its prompt, and another one is dropped" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => "child-1", "state" => Dict("state" => "running")))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "session_message", "messageId" => "m1",
                        "senderSessionId" => session, "recipientSessionId" => "child-1",
                        "content" => [Dict("type" => "text", "text" => "Look again")]))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "session_message_chunk",
                        "messageId" => "m2", "recipientSessionId" => "child-1",
                        "content" => Dict("type" => "text", "text" => "And")))
                    # The next chunk of the same message names no recipient.
                    send_fake_update(agent, session, Dict("sessionUpdate" => "session_message_chunk",
                        "messageId" => "m2", "content" => Dict("type" => "text", "text" => "this")))
                    # A message to the session of the client, and one to nobody, are dropped.
                    send_fake_update(agent, "child-1", Dict("sessionUpdate" => "session_message", "messageId" => "m3",
                        "recipientSessionId" => session, "content" => [Dict("type" => "text", "text" => "Found")]))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "session_message_chunk",
                        "messageId" => "m4", "content" => Dict("type" => "text", "text" => "lost")))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Go")]; on_event = event -> push!(events, event))
            unwrapped = [_unwrap_subagent_event(event) for event in events[2:end]]
            @test [first(pair) for pair in unwrapped] == [["child-1"], ["child-1"], ["child-1"]]
            @test [only(last(pair).content).text for pair in unwrapped] == ["Look again", "And", "this"]
            @test all(pair -> last(pair) isa LlmMessage && last(pair).role === :user, unwrapped)
            @test length(events) == 4
            stop_agent_connection!(connection)
        end

        @testset "a request of a child reaches the prompt of its session, and between prompts the queue" begin
            permission(session) = Dict("sessionId" => session, "toolCall" => Dict("toolCallId" => "t1", "title" => "Edit"),
                "options" => [Dict("optionId" => "allow", "name" => "Allow", "kind" => "allow_once")])
            answers = Any[]
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => "child-1", "state" => Dict("state" => "running")))
                    send_fake_update(agent, "child-1", Dict("sessionUpdate" => "subagent_update",
                        "sessionId" => "child-2", "state" => Dict("state" => "running")))
                    push!(answers, ask_fake_client(agent, "session/request_permission", permission("child-2")))
                    push!(answers, ask_fake_client(agent, "elicitation/create", Dict("sessionId" => "child-1",
                        "mode" => "form", "message" => "Which?",
                        "requestedSchema" => Dict("type" => "object",
                                                  "properties" => Dict("name" => Dict("type" => "string"))))))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            queue = AgentEventQueue()
            session_id = open_agent_session!(connection; events = queue)
            requests = Any[]
            on_event = function (event)
                ids, inner = _unwrap_subagent_event(event)
                inner isa AgentPermissionRequest && (push!(requests, (ids, inner)); @async inner.reply("allow"))
                inner isa AgentQuestionRequest &&
                    (push!(requests, (ids, inner)); @async inner.reply(Dict{String,Any}("name" => "x")))
            end
            @test send_agent_prompt!(connection, session_id, [LlmText("Go")]; on_event) === :end_turn
            @test [first(request) for request in requests] == [["child-1", "child-2"], ["child-1"]]
            @test answers[1]["result"]["outcome"] == Dict{String,Any}("outcome" => "selected", "optionId" => "allow")
            @test answers[2]["result"] == Dict{String,Any}("action" => "accept", "content" => Dict{String,Any}("name" => "x"))
            # Between two prompts a request of a child goes to the queue, and a
            # person answers it there.
            asked = @async ask_fake_client(agent, "session/request_permission", permission("child-1"))
            ids, request = _unwrap_subagent_event(only(_take_queue_events(queue, 1)))
            @test ids == ["child-1"] && request isa AgentPermissionRequest
            @test request.reply("allow")
            @test fetch(asked)["result"]["outcome"]["optionId"] == "allow"
            # A cancel of the session answers a request that waits in the queue.
            asked = @async ask_fake_client(agent, "session/request_permission", permission("child-1"))
            @test only(_take_queue_events(queue, 1)) isa AgentSubagentUpdate
            cancel_agent_prompt!(connection, session_id)
            @test fetch(asked)["result"]["outcome"] == Dict{String,Any}("outcome" => "cancelled")
            stop_agent_connection!(connection)
            # A session with no queue cancels a request between two prompts.
            plain = _make_fake_agent()
            connection = make_fake_connection(plain)
            session_id = open_agent_session!(connection)
            @test ask_fake_client(plain, "session/request_permission", permission(session_id))["result"]["outcome"] ==
                  Dict{String,Any}("outcome" => "cancelled")
            stop_agent_connection!(connection)
        end

        @testset "a compaction gathers the summary of its chunks" begin
            chunk(text) = Dict("sessionUpdate" => "compaction_summary_chunk", "compactionId" => "c1",
                               "content" => Dict("type" => "text", "text" => text))
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    session = params["sessionId"]
                    send_fake_update(agent, session, Dict("sessionUpdate" => "compaction_update",
                                                          "compactionId" => "c1", "status" => "in_progress"))
                    send_fake_update(agent, session, chunk("First."))
                    send_fake_update(agent, session, chunk("Second."))
                    send_fake_update(agent, session, Dict("sessionUpdate" => "compaction_update",
                                                          "compactionId" => "c1", "status" => "completed"))
                    Dict("stopReason" => "end_turn")
                end))
            connection = make_fake_connection(agent)
            session_id = open_agent_session!(connection)
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Go")]; on_event = event -> push!(events, event))
            @test [(event.id, event.status, event.summary) for event in events] ==
                  [("c1", :in_progress, nothing), ("c1", :in_progress, "First."),
                   ("c1", :in_progress, "First.\nSecond."), ("c1", :completed, "First.\nSecond.")]
            @test isempty(connection.compaction_summaries)
            stop_agent_connection!(connection)
        end

        @testset "the process id of a session comes from _meta" begin
            agent = _make_fake_agent(Dict{String,Function}(
                "session/prompt" => function (agent, params)
                    send_fake_update(agent, params["sessionId"], Dict("sessionUpdate" => "session_info_update",
                                                                      "_meta" => Dict("processId" => 4242)))
                    Dict("stopReason" => "end_turn")
                end))
            # The command of the agent here talks on streams and has no process, so
            # only `_meta` names one.
            connection = make_fake_connection(agent; command = ["fake-agent"])
            queue = AgentEventQueue()
            session_id = open_agent_session!(connection; events = queue)
            @test isempty(take_agent_events!(queue))
            events = Any[]
            send_agent_prompt!(connection, session_id, [LlmText("Hi")]; on_event = event -> push!(events, event))
            @test only(events) == AgentSessionInfoUpdate(nothing; process_id = 4242)
            stop_agent_connection!(connection)
        end
    end
end

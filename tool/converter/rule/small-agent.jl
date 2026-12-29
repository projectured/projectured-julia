# A small program that speaks the Agent Client Protocol as an agent does, for the test of the chat in the window. It has no model, no network and no package.
#
#     julia --startup-file=no small-agent.jl <log>
#
# It reads one message on each line of its standard input. The words of the person choose what it does:
#
# - "ask": it asks for the permission to edit a file, and then says which option the person chose
# - "wait": it sends one part of an answer after another until the client cancels the turn
# - each other text: it answers with three parts of a text
#
# The file `log` gets the method of each message, and the line `end` when the client closes the input.

const LOG = open(ARGS[1], "w")
write_log(text) = (println(LOG, text); flush(LOG))
send(text) = (println(stdout, text); flush(stdout))
find_part(pattern, line) = (found = match(pattern, line); found === nothing ? "" : String(only(found.captures)))

answer(id, result) = send("""{"jsonrpc":"2.0","id":$id,"result":$result}""")
send_text(session, text) = send("""{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"$session","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"$text"}}}}""")
ask_permission(session) = send("""{"jsonrpc":"2.0","id":901,"method":"session/request_permission","params":{"sessionId":"$session","toolCall":{"toolCallId":"t1","title":"Edit a.json","kind":"edit"},""" *
    """"options":[{"optionId":"allow","name":"Allow it","kind":"allow_once"},{"optionId":"reject","name":"Reject it","kind":"reject_once"}]}}""")

const PROMPT = Ref("")          # the id of the prompt that waits for its end
const SESSION = "session-1"

function answer_prompt(id, line)
    PROMPT[] = id
    if occursin("ask", line)
        ask_permission(SESSION)
    elseif occursin("wait", line)
        @async begin
            count = 0
            while PROMPT[] == id
                count += 1
                send_text(SESSION, "part $count ")
                sleep(0.05)
            end
        end
    else
        foreach(part -> send_text(SESSION, part), ("The answer ", "has three ", "parts."))
        finish_prompt("end_turn")
    end
end

function finish_prompt(reason)
    id, PROMPT[] = PROMPT[], ""
    id == "" || answer(id, """{"stopReason":"$reason"}""")
end

function read_message(line)
    method, id = find_part(r"\"method\":\"([^\"]+)\"", line), find_part(r"\"id\":(\d+)", line)
    write_log(method == "" ? "answer $id" : method)
    if method == "initialize"
        answer(id, """{"protocolVersion":1,"agentCapabilities":{"loadSession":false},"agentInfo":{"name":"small-agent","version":"1.0"},"authMethods":[]}""")
    elseif method == "session/new"
        answer(id, """{"sessionId":"$SESSION"}""")
    elseif method == "session/prompt"
        # The text of the system prompt can hold each word, so only the last text of the prompt counts.
        answer_prompt(id, last(split(line, "\"text\":")))
    elseif method == "session/cancel"
        finish_prompt("cancelled")
    elseif method == "" && id == "901"
        send_text(SESSION, string("The person chose ", find_part(r"\"optionId\":\"([^\"]+)\"", line), "."))
        finish_prompt("end_turn")
    elseif id != ""
        send("""{"jsonrpc":"2.0","id":$id,"error":{"code":-32601,"message":"no method"}}""")
    end
end

foreach(read_message, eachline(stdin))
write_log("end")

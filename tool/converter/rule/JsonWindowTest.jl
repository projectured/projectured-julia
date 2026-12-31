"The tests of the JSON editor in its window. They run in both languages, and the numbers come from Julia."
module JsonWindowTest

using Test
using ..JsonWindow

test_first_picture() = @test JsonWindow.compute_text_number(JsonWindow.run_json_windows(1)) == 858374042

# Giulia gives each test 1 s of the processor. So this test takes the inputs of one window, and the executable gets all 1,000 inputs.
test_window_inputs() = @test JsonWindow.compute_text_number(JsonWindow.run_json_windows(25)) == 561915577

# So this test takes each 2,000th key or click, and the executable gets them all.
function test_key_and_click_events()
    texts = String[]
    JsonWindow.run_json_events(text -> push!(texts, text), 1, 2000)
    @test JsonWindow.compute_text_number(texts) == 83996830
end

# The loop of the real editor, as for a person. The five sessions need more than 1 s, so four tests share them. This one has a new place, a new size and a close.
test_window_change_session() = @test JsonWindow.compute_text_number(JsonWindow.run_json_session(JsonWindow.list_sessions()[1])) == 34079304

# The editor goes on after a fault. A method that only stops in Giulia ends a test there, so only the session of the executable has the inputs "fault stop".
test_fault_session() = @test JsonWindow.compute_text_number(JsonWindow.run_json_session(filter(line -> line != "fault stop", JsonWindow.list_sessions()[2]))) == 903085960

# A close together with the end of the program, and the end alone.
function test_ends_of_sessions()
    texts = JsonWindow.run_json_session(JsonWindow.list_sessions()[3])
    append!(texts, JsonWindow.run_json_session(JsonWindow.list_sessions()[4]))
    @test JsonWindow.compute_text_number(texts) == 189225461
end

# A person deletes the whole document and starts again.
test_empty_document_session() = @test JsonWindow.compute_text_number(JsonWindow.run_json_session(JsonWindow.list_sessions()[5])) == 360475911

end # module

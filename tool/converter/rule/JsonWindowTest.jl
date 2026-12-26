"The tests of the JSON editor in its window. They run in both languages, and the numbers come from Julia."
module JsonWindowTest

using Test
using ..JsonWindow

test_first_picture() = @test JsonWindow.compute_text_number(JsonWindow.run_json_windows(1)) == 858374042

# Giulia gives each test 1 s of the processor. So this test takes the inputs of one window, and the executable gets all 1,000 inputs.
test_window_inputs() = @test JsonWindow.compute_text_number(JsonWindow.run_json_windows(25)) == 178838108

# So this test takes each 2,000th key or click, and the executable gets them all.
function test_key_and_click_events()
    texts = String[]
    JsonWindow.run_json_events(text -> push!(texts, text), 1, 2000)
    @test JsonWindow.compute_text_number(texts) == 83996830
end

# The loop of the real editor, with a new size, two faults, a close and an end of the program.
function test_sessions()
    texts = String[]
    JsonWindow.run_json_sessions(text -> push!(texts, text))
    @test JsonWindow.compute_text_number(texts) == 716413935
end

end # module

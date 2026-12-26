"The tests of the JSON editor in its window. They run in both languages, and the numbers come from Julia."
module JsonWindowTest

using Test
using ..JsonWindow

test_first_picture() = @test JsonWindow.compute_text_number(JsonWindow.run_json_windows(1)) == 858374042

# Giulia gives each test 1 s of the processor. So this test takes the inputs of two windows, and the executable gets all 1,000 inputs.
test_window_inputs() = @test JsonWindow.compute_text_number(JsonWindow.run_json_windows(50)) == 498331196

end # module

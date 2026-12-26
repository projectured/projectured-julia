"The tests of the JSON editor in its window. They run in both languages, and the numbers come from Julia."
module JsonWindowTest

using Test
using ..JsonWindow

test_first_picture() = @test JsonWindow.compute_text_number(JsonWindow.run_json_windows(1)) == 858374042

test_window_inputs() = @test JsonWindow.compute_text_number(JsonWindow.run_json_windows(1000)) == 346206364

end # module

"The tests of the application window without a screen. They run in both languages, and the numbers come from Julia."
module ApplicationWindowTest

using Test
using ..ApplicationWindow

test_application_start() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_application_start()) == 21173806

end # module

"The tests of the program that draws the JSON example. They run in both languages, and the numbers come from Julia."
module WindowPictureTest

using Test
using ..WindowPicture

test_window_picture() = @test WindowPicture.draw_window() == (1920000, 536411247, 536411247)

function test_window_events()
    texts = WindowPicture.read_random_events(1000)
    @test length(texts) == 790
    @test WindowPicture.compute_text_number(texts) == 267780153
end

end # module

"The tests of the small program with a window of SDL. They run in both languages."
module SdlSampleTest

using Test
using ..SdlSample

"The number of the picture comes from Julia, with the library files that the package of SDL names."
test_sdl_picture() = @test SdlSample.compute_check_number(SdlSample.draw_sample(120, 80)) == 307330745

function test_sdl_window()
    sample = SdlSample.open_sample(120, 80)
    @test SdlSample.measure_sample(sample) == (150, 90, 150, 90, 1.25, 0.5, 1024, 768, 1)
    @test SdlSample.ask_sample(sample) == (true, true, true, true, true, true, true, true, true, true, true)
    SdlSample.close_sample(sample)
end

function test_sdl_events()
    events, is_same = SdlSample.run_events()
    @test is_same && length(events) == 11
    @test events == ["window 3 true 640 -480", "down 97 65 true true", "up 1073741904 32768 false false", "text [195, 169, 33] 32",
        "motion 100 -20 5", "button 1 2 11 12", "button 3 1 13 14", "wheel -1 2 -1.25 2.5",
        "display 2 -9", "other true", "quit"]
end

end # module

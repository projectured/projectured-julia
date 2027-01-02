# Tests the converted SDL backend, with the program `WindowPicture.jl` that draws the JSON example and reads random events.
#
#     julia --startup-file=no --project=environment/all tool/converter/rule/window-picture-tests.jl [<leia>]
#
# Without <leia>, the tests of the program run in Julia only. With it, they also run in Leia.
# The window has the driver `dummy` and the renderer that draws into memory, so it needs no screen and no graphics card.

ENV["SDL_VIDEODRIVER"] = "dummy"
ENV["SDL_RENDER_DRIVER"] = "software"

using Test
include(joinpath(@__DIR__, "LibraryFolders.jl"))
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: ask_command, ask_leia, compare_test_outcomes, run_leia_server

const WINDOW_RULES = include(joinpath(@__DIR__, "WindowPictureRules.jl"))

# Leia looks for a library in the folders of the system. These are the folders of the files that Julia uses.
const LIBRARY_FOLDERS = find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[])

"""
The outcomes of the tests of the window program in Julia and in Leia. The whole editor is no part of this run. A method that Leia refuses, such as one
for the windows of macOS, gets a body that only stops, so a test that calls it does not pass.
"""
function run_window_tests(leia_file::String)
    program = convert_program(WINDOW_RULES, read_leia_library(leia_file, WINDOW_RULES), "window")
    return mktempdir() do parent
        store = joinpath(parent, "store")
        answer = ask_leia(program, leia_file; store, stops = true)
        outcomes = nothing
        run_leia_server(leia_file, store) do command
            outcomes = compare_test_outcomes(program, answer, ask_command(command, ["test", WINDOW_RULES.branch, "--all"]))
        end
        outcomes
    end
end

@testset "the window with the JSON example" begin
    @testset "in Julia" begin
        WindowPictureTest.test_window_picture()
        WindowPictureTest.test_window_events()
    end

    isempty(ARGS) || @testset "in both languages" begin
        rows = withenv(() -> run_window_tests(abspath(ARGS[1])), "LD_LIBRARY_PATH" => LIBRARY_FOLDERS)
        foreach(row -> println(row.name, ": Julia ", row.julia, ", Leia ", row.leia, " ", first(row.fault, 2000)), rows)
        @test length(rows) == 2 && all(row -> row.julia == "passed" && row.leia == "passed", rows)
    end
end

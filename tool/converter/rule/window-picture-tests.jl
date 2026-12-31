# Tests the converted SDL backend, with the program `WindowPicture.jl` that draws the JSON example and reads random events.
#
#     julia --startup-file=no --project=environment/all tool/converter/rule/window-picture-tests.jl [<giulia>]
#
# Without <giulia>, the tests of the program run in Julia only. With it, they also run in Giulia.
# The window has the driver `dummy` and the renderer that draws into memory, so it needs no screen and no graphics card.

ENV["SDL_VIDEODRIVER"] = "dummy"
ENV["SDL_RENDER_DRIVER"] = "software"

using Test
include(joinpath(@__DIR__, "LibraryFolders.jl"))
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: ask_command, ask_giulia, compare_test_outcomes, put_program_into_store, run_giulia_server

const WINDOW_RULES = include(joinpath(@__DIR__, "WindowPictureRules.jl"))

# Giulia looks for a library in the folders of the system. These are the folders of the files that Julia uses.
const LIBRARY_FOLDERS = find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[])

"""
The outcomes of the tests of the window program in Julia and in Giulia. The whole editor is no part of this run. A method that Giulia refuses, such as one
for the windows of macOS, gets a body that only stops, so a test that calls it does not pass.
"""
function run_window_tests(giulia_file::String)
    program = convert_program(WINDOW_RULES, read_giulia_library(giulia_file, WINDOW_RULES), "window")
    return mktempdir() do parent
        files, store = joinpath(parent, "program"), joinpath(parent, "store")
        answer = ask_giulia(program, giulia_file; folder = files, stops = true)
        outcomes = nothing
        run_giulia_server(giulia_file, store) do command
            put_program_into_store(program, files, giulia_file, store)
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
        foreach(row -> println(row.name, ": Julia ", row.julia, ", Giulia ", row.giulia, " ", first(row.fault, 2000)), rows)
        @test length(rows) == 2 && all(row -> row.julia == "passed" && row.giulia == "passed", rows)
    end
end

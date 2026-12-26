# Tests the JSON editor in its window, and the same editor as an executable.
#
#     julia --startup-file=no --heap-size-hint=2G --project=environment/all tool/converter/rule/json-window-tests.jl [<giulia> [<folder>]]
#
# Without <giulia>, the tests of the program run in Julia only. With it, they also run in Giulia. Then Giulia builds the executable
# `bin/json-window`, which finds its fonts in `share/projectured/font` beside its folder. The executable gets the 1,000 inputs of
# `JsonWindowInputs.txt`, and each line of its output must be equal to that of Julia. With <folder>, the executable stays there.
#
# The window has the driver `dummy` and the renderer that draws into memory, so it needs no screen and no graphics card.

ENV["SDL_VIDEODRIVER"] = "dummy"
ENV["SDL_RENDER_DRIVER"] = "software"

using Test
include(joinpath(@__DIR__, "LibraryFolders.jl"))
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: ask_command, ask_giulia, compare_test_outcomes, put_program_into_store, run_giulia_server

const WINDOW_RULES = include(joinpath(@__DIR__, "JsonWindowRules.jl"))
const FONT_FOLDER = realpath(joinpath(@__DIR__, "..", "..", "..", "asset", "font"))
const INPUT_COUNT = 1000

# Giulia looks for a library in the folders of the system. These are the folders of the files that Julia uses.
const LIBRARY_FOLDERS = find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[])

"Build the executable of the open store in `folder`, with the fonts beside it."
function build_window_program(command, folder::String)
    file = joinpath(mkpath(joinpath(folder, "bin")), "json-window")
    answer = ask_command(command, ["build", WINDOW_RULES.branch, "print_json_windows(Vector{String})", file])
    isfile(file) || error("Giulia builds no executable: ", first(string(answer), 2000))
    fonts = mkpath(joinpath(folder, "share", "projectured", "font"))
    foreach(name -> cp(joinpath(FONT_FOLDER, name), joinpath(fonts, name); force = true), readdir(FONT_FOLDER))
    return file
end

"The outcomes of the tests of the window program in both languages. The executable goes into `folder`."
function run_window_tests(giulia_file::String, folder::String)
    program = convert_program(WINDOW_RULES, read_giulia_library(giulia_file), "json")
    return mktempdir() do parent
        files, store = joinpath(parent, "program"), joinpath(parent, "store")
        answer = ask_giulia(program, giulia_file; folder = files, stops = true)
        outcomes = nothing
        run_giulia_server(giulia_file, store) do command
            put_program_into_store(program, files, giulia_file, store)
            outcomes = compare_test_outcomes(program, answer, ask_command(command, ["test", WINDOW_RULES.branch, "--all"]))
            build_window_program(command, folder)
        end
        outcomes
    end
end

"The command that runs `command` in a view of the files in which the fonts of the checkout are not there. It needs the program `bwrap`, and a system can refuse such a view, for example inside another one."
hide_checkout_fonts(command::Cmd, empty_folder::String) = `bwrap --dev-bind / / --bind $empty_folder $FONT_FOLDER $command`

@testset "the JSON editor in its window" begin
    @testset "in Julia" begin
        JsonWindowTest.test_first_picture()
        JsonWindowTest.test_window_inputs()
    end

    isempty(ARGS) || withenv("LD_LIBRARY_PATH" => LIBRARY_FOLDERS) do
        folder = length(ARGS) > 1 ? mkpath(abspath(ARGS[2])) : mktempdir()
        @testset "in both languages" begin
            rows = run_window_tests(abspath(ARGS[1]), folder)
            foreach(row -> println(row.name, ": Julia ", row.julia, ", Giulia ", row.giulia, " ", first(row.fault, 2000)), rows)
            @test length(rows) == 2 && all(row -> row.julia == "passed" && row.giulia == "passed", rows)
        end
        @testset "the executable with $INPUT_COUNT inputs" begin
            expected = JsonWindow.run_json_windows(INPUT_COUNT)
            command = `$(joinpath(folder, "bin", "json-window")) $INPUT_COUNT`
            @test readlines(command) == expected
            empty_folder = mktempdir()
            if Sys.which("bwrap") !== nothing && success(pipeline(hide_checkout_fonts(`true`, empty_folder); stderr = devnull))
                @test readlines(hide_checkout_fonts(command, empty_folder)) == expected
            else
                @test_skip "this system hides no folder, so the executable did not run with only the fonts beside it"
            end
        end
    end
end

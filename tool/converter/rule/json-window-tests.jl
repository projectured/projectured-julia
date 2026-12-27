# Tests the JSON editor in its window, and the same editor as an executable.
#
#     julia --startup-file=no --heap-size-hint=2G --project=environment/all tool/converter/rule/json-window-tests.jl [<giulia> [<folder>]]
#
# Without <giulia>, the tests of the program run in Julia only. With it, they also run in Giulia. Then Giulia builds the executable
# `bin/json-editor`, which finds its fonts in `share/projectured/font` beside its folder. The executable gets the 1,000 inputs of
# `JsonWindowInputs.txt`, each key and click of `JsonWindowEvents.jl`, and the sessions of `JsonWindowSession.jl`, and each line of its output
# must be equal to that of Julia. With <folder>, the executable stays there.
#
# The window has the driver `dummy` and the renderer that draws into memory, so it needs no screen and no graphics card.

ENV["SDL_VIDEODRIVER"] = "dummy"
ENV["SDL_RENDER_DRIVER"] = "software"

using Logging, Test
include(joinpath(@__DIR__, "LibraryFolders.jl"))
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: ask_command, ask_giulia, compare_test_outcomes, put_program_into_store, run_giulia_server

const WINDOW_RULES = include(joinpath(@__DIR__, "JsonWindowRules.jl"))
const FONT_FOLDER = realpath(joinpath(@__DIR__, "..", "..", "..", "asset", "font"))
const INPUT_COUNT = 1000
const EVENT_PROCESS_COUNT = 4
const EVENT_PROGRAM = string("import SimpleDirectMediaLayer, ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON, Logging; Logging.disable_logging(Logging.Error); ",
    "include(", repr(joinpath(@__DIR__, "JsonWindow.jl")), "); JsonWindow.run_json_events(println, parse(Int, ARGS[1]), parse(Int, ARGS[2]))")

# Giulia looks for a library in the folders of the system. These are the folders of the files that Julia uses.
const LIBRARY_FOLDERS = find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[])

"Build the executable of the open store in `folder`, with the fonts beside it. Without an argument, it is the editor for a person."
function build_window_program(command, folder::String)
    file = joinpath(mkpath(joinpath(folder, "bin")), "json-editor")
    answer = ask_command(command, ["build", WINDOW_RULES.branch, "run_json_editor(Vector{String})", file])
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

"The command that runs a part of the events in the editor in Julia. The last two arguments are the first event and the step, as for the executable."
make_event_command(first::Int, step::Int) = `$(Base.julia_cmd()) --startup-file=no --heap-size-hint=1G --project=$(Base.active_project()) -e $EVENT_PROGRAM $first $step`

"""
Send each key and click of `JsonWindowEvents.jl` to the executable `file` and to the editor in Julia. `EVENT_PROCESS_COUNT` processes of each language share the
events, and all work beside each other, because most of the time of an event is a wait. The result has the two lines of each event that gives another document,
another caret, another picture or another fault.
"""
function find_event_differences(file::String)
    step = EVENT_PROCESS_COUNT
    start(command) = (output = tempname(); (output = output, process = run(pipeline(command; stdout = output); wait = false)))
    giulia_runs = [start(`$file $first $step`) for first in 1:step]
    julia_runs = [start(make_event_command(first, step)) for first in 1:step]
    count = length(JsonWindow.list_events())
    lines, expected = join_event_lines(giulia_runs, count), join_event_lines(julia_runs, count)
    places = findall(expected .!= lines)
    # The time between two clicks comes from the clock, so a slow computer can make two clicks of a double click. So each of these events runs one more time alone.
    rows = [(julia = run_event(place), giulia = readchomp(`$file $place $count`)) for place in places[1:min(end, 20)]]
    return length(places) > 20 ? rows : filter(row -> row.julia != row.giulia, rows)
end

"The lines of all `count` events in their order, from the outputs of processes that each ran every n-th event."
function join_event_lines(runs, count::Int)
    lines = Vector{String}(undef, count)
    for (first, (output, process)) in enumerate(runs)
        places = first:length(runs):count
        success(process) || error("the process ", process.cmd, " stops after ", countlines(output), " of ", length(places), " events")
        part = readlines(output)
        length(part) == length(places) || error("the process ", process.cmd, " gives ", length(part), " lines for ", length(places), " events")
        lines[places] = part
    end
    return lines
end

function run_event(place::Int)
    texts = String[]
    JsonWindow.run_json_events(text -> push!(texts, text), place, length(JsonWindow.list_events()))
    return only(texts)
end

"The command that runs `command` in a view of the files in which the fonts of the checkout are not there. It needs the program `bwrap`, and a system can refuse such a view, for example inside another one."
hide_checkout_fonts(command::Cmd, empty_folder::String) = `bwrap --dev-bind / / --bind $empty_folder $FONT_FOLDER $command`

# The editor writes a line for each operation, and the events have some ten thousand operations.
Logging.disable_logging(Logging.Info)

@testset "the JSON editor in its window" begin
    @testset "in Julia" begin
        JsonWindowTest.test_first_picture()
        JsonWindowTest.test_window_inputs()
        JsonWindowTest.test_key_and_click_events()
        JsonWindowTest.test_sessions()
    end

    isempty(ARGS) || withenv("LD_LIBRARY_PATH" => LIBRARY_FOLDERS) do
        folder = length(ARGS) > 1 ? mkpath(abspath(ARGS[2])) : mktempdir()
        @testset "in both languages" begin
            rows = run_window_tests(abspath(ARGS[1]), folder)
            foreach(row -> println(row.name, ": Julia ", row.julia, ", Giulia ", row.giulia, " ", first(row.fault, 2000)), rows)
            @test length(rows) == 4 && all(row -> row.julia == "passed" && row.giulia == "passed", rows)
        end
        executable = joinpath(folder, "bin", "json-editor")
        @testset "the loop of the editor" begin
            expected = String[]
            records, _ = Test.collect_test_logs(() -> JsonWindow.run_json_sessions(text -> push!(expected, text)); min_level = Logging.Error)
            lines = readlines(`$executable session`)
            messages = filter(startswith("[fault]"), lines)
            @test filter(!startswith("[fault]"), lines) == expected
            @test length(messages) == 2 && messages == [record.message for record in records]
        end
        @testset "the start for a person" begin
            output = tempname()
            process = run(pipeline(`$executable`; stdout = output); wait = false)
            sleep(2)
            @test process_running(process) && filesize(output) == 0   # The window waits for a person. The sessions above test its close.
            kill(process); wait(process)
        end
        @testset "each key and click" begin
            differences = find_event_differences(executable)
            foreach(row -> println("Julia:  ", row.julia, "\nGiulia: ", row.giulia), first(differences, 20))
            @test isempty(differences)
        end
        @testset "the executable with $INPUT_COUNT inputs" begin
            expected = JsonWindow.run_json_windows(INPUT_COUNT)
            command = `$executable $INPUT_COUNT`
            lines = readlines(command)
            foreach(place -> println("Julia:  ", expected[place], "\nGiulia: ", lines[place]), first(findall(lines .!= expected), 5))
            @test lines == expected
            empty_folder = mktempdir()
            if Sys.which("bwrap") !== nothing && success(pipeline(hide_checkout_fonts(`true`, empty_folder); stderr = devnull))
                @test readlines(hide_checkout_fonts(command, empty_folder)) == expected
            else
                @test_skip "this system hides no folder, so the executable did not run with only the fonts beside it"
            end
        end
    end
end

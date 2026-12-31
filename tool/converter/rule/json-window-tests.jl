# Tests the JSON editor in its window, and the folder with the same editor that a person gets.
#
#     julia --startup-file=no --heap-size-hint=2G --project=environment/all tool/converter/rule/json-window-tests.jl [<giulia> [<folder>]]
#
# Without <giulia>, the tests of the program run in Julia only. With it, they also run in Giulia. Then `ProgramFolder.jl` makes the folder
# `json-editor` and its archive in <folder>. The editor of the unpacked archive gets the 1,000 inputs of `JsonWindowInputs.txt`, each key and click
# of `JsonWindowEvents.jl`, and the sessions of `JsonWindowSession.jl`, and each line of its output must be equal to that of Julia. It runs in a
# system that has only the library of C.
#
# There the window has the driver `dummy` and the renderer that draws into memory, so it needs no screen and no graphics card. The sessions run
# also in an X server without a screen, because a window of X11 calls functions that the driver `dummy` never calls.

ENV["SDL_VIDEODRIVER"] = "dummy"
ENV["SDL_RENDER_DRIVER"] = "software"

using Logging, Test
include(joinpath(@__DIR__, "LibraryFolders.jl"))
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: ask_command, ask_giulia, compare_test_outcomes, put_program_into_store, run_giulia_server
include(joinpath(@__DIR__, "ProgramFolder.jl"))

const WINDOW_RULES = include(joinpath(@__DIR__, "JsonWindowRules.jl"))
const INPUT_COUNT = 1000
const EVENT_PROCESS_COUNT = 4
const JULIA_PROGRAM = string("import SimpleDirectMediaLayer, ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON, Logging; Logging.disable_logging(Logging.Error); ",
    "include(", repr(joinpath(@__DIR__, "JsonWindow.jl")), "); exit(JsonWindow.run_json_editor(ARGS))")

# Giulia looks for a library in the folders of the system. These are the folders of the files that Julia uses.
const LIBRARY_FOLDERS = find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[])

"The outcomes of the tests of the window program in both languages. The editor for a person goes into `folder`."
function run_window_tests(giulia_file::String, folder::String)
    program = convert_program(WINDOW_RULES, read_giulia_library(giulia_file, WINDOW_RULES), "json")
    return mktempdir() do parent
        files, store = joinpath(parent, "program"), joinpath(parent, "store")
        answer = ask_giulia(program, giulia_file; folder = files, stops = true)
        outcomes = nothing
        run_giulia_server(giulia_file, store) do command
            put_program_into_store(program, files, giulia_file, store)
            outcomes = compare_test_outcomes(program, answer, ask_command(command, ["test", WINDOW_RULES.branch, "--all"]))
            write_program_folder(JSON_EDITOR, command, giulia_file, WINDOW_RULES.branch, LIBRARY_FOLDERS, folder)
        end
        outcomes
    end
end

"""
The uses of a type parameter in `executable` that end the window, because Giulia does not have them yet in a call that selects its method in the run. No
`catch` takes this end, so the policy for the faults can not keep the window open. Giulia writes the message of each use into the executable. A struct has a
name of Giulia there, so the result has `a struct` in its place.
"""
function find_window_ends(executable::String)
    ending = " in a call that selects its method in the run"
    texts = [replace(chopsuffix(found.match, ending), r"~\w+" => "a struct") for found in eachmatch(Regex("[ -~]+" * ending), read(executable, String))]
    return sort!(unique(texts))
end

"The command that runs the program in Julia, with the arguments of the executable."
make_julia_command(arguments::Cmd) = `$(Base.julia_cmd()) --startup-file=no --heap-size-hint=1G --project=$(Base.active_project()) -e $JULIA_PROGRAM $arguments`

"""
Send each key and click of `JsonWindowEvents.jl` to the editor of `folder` and to the editor in Julia. `EVENT_PROCESS_COUNT` processes of each language share the
events, and all work beside each other, because most of the time of an event is a wait. The result has the two lines of each event that gives another document,
another caret, another picture or another fault.
"""
function find_event_differences(folder::String)
    step = EVENT_PROCESS_COUNT
    start(command) = (output = tempname(); (output = output, process = run(pipeline(command; stdout = output); wait = false)))
    giulia_runs = [start(make_editor_command(folder, `$first $step`)) for first in 1:step]
    julia_runs = [start(make_julia_command(`$first $step`)) for first in 1:step]
    count = length(JsonWindow.list_events())
    lines, expected = join_event_lines(giulia_runs, count), join_event_lines(julia_runs, count)
    places = findall(expected .!= lines)
    # The time between two clicks comes from the clock, so a slow computer can make two clicks of a double click. So each of these events runs one more time alone.
    rows = [(julia = run_event(place), giulia = readchomp(make_editor_command(folder, `$place $count`))) for place in places[1:min(end, 20)]]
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

"""
Whether both languages give the same lines, and no line has a picture with only one colour, which shows nothing. It prints the first lines that break this,
each with its number, so that a red run shows its cause.
"""
function has_same_lines(expected::Vector{String}, lines::Vector{String})
    is_wrong(place) = (line = get(expected, place, ""); line != get(lines, place, "") || endswith(line, JsonWindow.EMPTY_PICTURE))
    places = findall(is_wrong, 1:max(length(expected), length(lines)))
    isempty(places) || println(length(places), " lines differ or show nothing, of ", length(expected), " in Julia and ", length(lines), " in Giulia")
    foreach(place -> println("line ", place, "\nJulia:  ", get(expected, place, "no line"), "\nGiulia: ", get(lines, place, "no line")), first(places, 10))
    return isempty(places)
end

function run_event(place::Int)
    texts = String[]
    JsonWindow.run_json_events(text -> push!(texts, text), place, length(JsonWindow.list_events()))
    return only(texts)
end

# One view of the files does not work inside another one, for example in `julia-worktree run`, and a system can refuse it.
const HAS_BARE_SYSTEM = Sys.which("bwrap") !== nothing && success(pipeline(`bwrap --unshare-all --ro-bind / / true`; stderr = devnull))

"The command that starts the editor of `folder` in a system that has only the library of C, or in this system when it makes no view of the files."
make_editor_command(folder::String, arguments::Cmd) = HAS_BARE_SYSTEM ? make_bare_system_command(JSON_EDITOR, folder, arguments) :
    addenv(`$(joinpath(folder, "bin", "json-editor")) $arguments`, "LD_LIBRARY_PATH" => nothing)

# ── the window of X11 ──

"Gives the first argument to the X server as its resources, and starts the program that the other arguments name."
const RESOURCE_SCRIPT = raw"""printf '%s\n' "$1" | xrdb -merge -nocpp; shift; exec "$@" """

const HAS_X11_SERVER = all(name -> Sys.which(name) !== nothing, ("xvfb-run", "xrdb"))

"""
The command `command` in an X server of its own, which has no screen. SDL draws with `renderer`, or with the graphics driver for an empty text. The
server has the resources `resources`, as a desktop gives them.
"""
function make_x11_command(command::Cmd, renderer::String, resources::String)
    start = `sh -c $RESOURCE_SCRIPT sh $resources $command`
    return addenv(`xvfb-run --auto-servernum --server-args "-screen 0 1600x1200x24 -dpi 96 -noreset" $start`,
        "SDL_VIDEODRIVER" => "x11", "SDL_RENDER_DRIVER" => isempty(renderer) ? nothing : renderer, "DISPLAY" => nothing, "WAYLAND_DISPLAY" => nothing,
        "LD_LIBRARY_PATH" => nothing)
end

"""
Run the sessions in Julia and in the editor of `folder`, each in an X server of its own, and give the lines of both. The messages of the faults are not
in them, because both languages write them into the log.
"""
function run_x11_sessions(folder::String, renderer::String, resources::String)
    runs = map([make_julia_command(`session`), `$(joinpath(folder, "bin", "json-editor")) session`]) do command
        output = tempname()
        return (output = output, process = run(pipeline(make_x11_command(command, renderer, resources); stdout = output); wait = false))
    end
    return map(runs) do (output, process)
        success(process) || error("the sessions stop after the lines ", readlines(output))
        readlines(output)
    end
end

# The editor writes a line for each operation, and the events have some ten thousand operations.
Logging.disable_logging(Logging.Info)

@testset "the JSON editor in its window" begin
    @testset "in Julia" begin
        JsonWindowTest.test_first_picture()
        JsonWindowTest.test_window_inputs()
        JsonWindowTest.test_key_and_click_events()
        JsonWindowTest.test_window_change_session()
        JsonWindowTest.test_fault_session()
        JsonWindowTest.test_ends_of_sessions()
        JsonWindowTest.test_empty_document_session()
    end

    isempty(ARGS) || withenv("LD_LIBRARY_PATH" => LIBRARY_FOLDERS) do
        parent, place = length(ARGS) > 1 ? mkpath(abspath(ARGS[2])) : mktempdir(), mktempdir()
        folder = joinpath(place, "json-editor")
        @testset "in both languages" begin
            rows = run_window_tests(abspath(ARGS[1]), joinpath(parent, "json-editor"))
            foreach(row -> println(row.name, ": Julia ", row.julia, ", Giulia ", row.giulia, " ", first(row.fault, 2000)), rows)
            @test length(rows) == 7 && all(row -> row.julia == "passed" && row.giulia == "passed", rows)
        end
        # The type I is in `insert_document_operation`, in the branch for a type that is no document, and the Insert key always gives a document. The type T
        # is in the method of a new text, which needs a replacement, because a key can perhaps reach it. No key is known that reaches this one.
        @test find_window_ends(joinpath(parent, "json-editor", "bin", "json-editor")) == ["the type I", "the type T"]
        run(`tar --extract --file $(write_program_archive(joinpath(parent, "json-editor"))) --directory $place`)
        if haskey(ENV, "GITHUB_ACTIONS")
            @test HAS_BARE_SYSTEM   # The daily run must not leave this out in silence.
        elseif !HAS_BARE_SYSTEM
            @test_skip "this system makes no view of the files, so the editor has also the libraries of this system"
        end
        @testset "the loop of the editor" begin
            expected = String[]
            records, _ = Test.collect_test_logs(() -> JsonWindow.run_json_sessions(text -> push!(expected, text)); min_level = Logging.Error)
            log = tempname()
            @test has_same_lines(expected, readlines(pipeline(make_editor_command(folder, `session`); stderr = log)))
            messages = [chopprefix(line, "┌ Error: ") for line in eachline(log) if startswith(line, "┌ Error: ")]
            # An equal fault has one message. The body of the third one only stops in Giulia. A line of the log that has no text is an error too.
            @test length(messages) == length(records) == 3 && messages[1:2] == [record.message for record in records[1:2]]
            @test startswith(messages[end], "[fault] evaluate in SessionStopOperation: the program has no text for ")
        end
        if haskey(ENV, "GITHUB_ACTIONS") || HAS_X11_SERVER
            @testset "a window of X11: $name" for (name, renderer, resources) in [("in memory", "software", ""), ("with the graphics driver", "", ""), ("a scale of 2", "software", "Xft.dpi: 192")]
                expected, lines = run_x11_sessions(folder, renderer, resources)
                @test !isempty(expected) && has_same_lines(expected, lines)
            end
        else
            @test_skip "this system has no X server without a screen, so no window of X11 opens"
        end
        @testset "the start for a person" begin
            output = tempname()
            process = run(pipeline(make_editor_command(folder, ``); stdout = output); wait = false)
            sleep(2)
            @test process_running(process) && filesize(output) == 0   # The window waits for a person. The sessions above test its close.
            kill(process); wait(process)
        end
        @testset "each key and click" begin
            differences = find_event_differences(folder)
            foreach(row -> println("Julia:  ", row.julia, "\nGiulia: ", row.giulia), first(differences, 20))
            @test isempty(differences)
        end
        @testset "$INPUT_COUNT inputs" begin
            expected = JsonWindow.run_json_windows(INPUT_COUNT)
            @test has_same_lines(expected, readlines(make_editor_command(folder, `$INPUT_COUNT`)))
        end
    end
end

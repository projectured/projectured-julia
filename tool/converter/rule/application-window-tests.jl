# Tests the window of the whole editor without a screen: its start, its menus and tools, a file of each format, new tabs, a chat with an agent, and clicks at places with no text.
#
#     julia --startup-file=no --heap-size-hint=2G --project=environment/all tool/converter/rule/application-window-tests.jl <program> [<case>...]
#
# - <program>: `julia`, or the folder `projectured-cases` that `build-program-folder.jl` writes with the converted editor
# - <case>: a name of `WINDOW_CASES` or, in the converted editor, of `CLICK_CASES`. Without one, the script runs all cases.
#
# The test suite of the editor runs in Julia. These cases show that the converted editor does the same: no method stops, and the window has the same parts.
#
# A case gives the texts of the window before the first step and after each step. Its number in `WINDOW_CASES` comes from Julia and stands for these texts. In
# Julia, one process runs all cases. In the converted editor, each case has a process of its own, and `PROCESS_COUNT` of them run beside each other. When a case
# gives another number there, the script also runs it in Julia, and it prints the first texts that differ.

ENV["SDL_VIDEODRIVER"] = "dummy"
ENV["SDL_RENDER_DRIVER"] = "software"

using Logging, Test
include(joinpath(@__DIR__, "LibraryFolders.jl"))
import ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON, ProjecturedYAML, ProjecturedXML, ProjecturedMarkdown, ProjecturedRST, ProjecturedSQL, ProjecturedBook, ProjecturedMath,
    ProjecturedGraph, ProjecturedChart, ProjecturedSequenceChart, ProjecturedMermaid, ProjecturedWorkflow, ProjecturedFormula, ProjecturedJulia, ProjecturedResearch, ProjecturedACP
include(joinpath(@__DIR__, "ChatWindow.jl"))
include(joinpath(@__DIR__, "ProgramOptions.jl"))
include(joinpath(@__DIR__, "ApplicationWindow.jl"))
using .ApplicationWindow: run_window_case

const PROCESS_COUNT = 4

"The most seconds that one case can take in the converted editor."
const CASE_TIME_LIMIT = 60

const WINDOW_CASES = [
    "start" => 24503840,
    "part that fails" => 458724005,
    "files of the settings" => 954067420,
    "documents of a new tab" => 701663989,
    "formula" => 267,
    "text of a formula" => 357817826,
    "run code" => 404376441,
    # A small agent in a process of its own gets a message, streams an answer, asks for a permission, and is stopped. The texts are the messages that it got.
    "chat" => 371857235,
    # Each menu, each tool and each edit.
    "menu Gestures" => 153411288,
    "menu Command palette" => 883680988,
    "menu Documents" => 855763978,
    "menu Projections" => 856071448,
    "menu About" => 552345498,
    "menu New tab" => 169264094,
    "menu Close tab" => 56023326,
    "menu Split vertically" => 227211393,
    "menu Split horizontally" => 198051849,
    "menu Gesture log" => 128880958,
    "menu Appearance" => 1399502,
    "menu Settings" => 679166654,
    "edit a.json" => 979243747,
    "Explorer" => 90629952,
    "Files" => 450550442,
    "Evaluator" => 136373845,
    "Message log" => 549341575,
    "Gesture log" => 127937989,
    "Fault log" => 840096035,
    "Frame statistics" => 635994291,
    "Frame times" => 594495943,
    "Selection" => 694401478,
    "Appearance" => 451690034,
    "Settings" => 65830522,
    "name a buffer" => 245090810,
    "type in the palette" => 96345419,
    "close with a key" => 170917531,
    # Each file is opened, changed, saved and changed back. The number also stands for the saved file.
    "file text" => 241261663,
    "file YAML" => 433473729,
    "file XML" => 121571316,
    "file Markdown" => 314206203,
    "file RST" => 74216128,
    "file SQL" => 75194807,
    "file Math" => 757347811,
    "file Mermaid" => 894671150,
    "file book" => 879514292,
    "file chart" => 939597054,
    "file graph" => 211804156,
    "file workflow" => 643403794,
    "file research" => 176816472,
]

"The cases that click places of a page, whatever stands there, and then type a letter and a key. They look for converted code that stops, so they need no number from Julia."
const CLICK_CASES = [
    "each entry of the tree", "places of Explorer", "places of Files", "places of Evaluator", "places of Message log", "places of Gesture log",
    "places of Fault log", "places of Frame statistics", "places of Frame times", "places of Selection", "places of Appearance", "places of Settings",
    "places of Assistants", "page of the file text", "page of the file YAML", "page of the file XML", "page of the file Markdown",
    "page of the file RST", "page of the file SQL", "page of the file Math", "page of the file Mermaid", "page of the file book",
    "page of the file chart", "page of the file graph", "page of the file workflow", "page of the file research", "new tab json", "new tab yaml",
    "new tab markdown", "new tab sql", "new tab text", "new tab cell vector", "new tab julia if",
]

"The texts that the converted editor gives in the place of a text of Julia, because it can not compute a formula and can not run code."
const MISSING_PARTS = Dict("formula" => "This part is not available yet: this program can not compute formulas.",
    "run code" => "This part is not available yet: this program can not run code.")

"The cases whose texts name the language, or have the names of functions and types as their language prints them. So the converted editor gives another number, and the test only asks for no fault."
const LANGUAGE_CASES = ["menu About", "menu Gesture log", "Gesture log"]

"The cases that are wrong in the converted editor, each with its reason. The test is red when one of them is right, so that it leaves this list."
const BROKEN_CASES = Dict("documents of a new tab" => "Giulia has no matrix, so the kind `Cell matrix` fails",
    "new tab cell vector" => "the list of the kinds has a row for `Cell matrix`",
    "file graph" => "a save places the boxes of the graph again in Julia, and not in Giulia; the cause is not known")

"What the program gets for the case `name`: its name, and for the chat also the command of the small agent."
get_case_argument(name::String) = name == "chat" ? string("chat ", first(Base.julia_cmd()), " --startup-file=no ", joinpath(@__DIR__, "small-agent.jl")) : name

"Run the case `name` in the converted editor of the file `program`. The result has its lines, or one line with the fault that ended the process."
function run_program_case(program::String, name::String)
    file, messages = tempname(), tempname()
    process = run(pipeline(addenv(`$program $(get_case_argument(name)) $file`, "LD_LIBRARY_PATH" => nothing); stdout = devnull, stderr = messages); wait = false)
    timedwait(() -> process_exited(process), CASE_TIME_LIMIT; pollint = 0.05) === :ok || (kill(process); return [string("fault the case has no end after ", CASE_TIME_LIMIT, " s")])
    success(process) || return [string("fault the process stops with the code ", process.exitcode, " and the signal ", process.termsignal, ": ", first(read(messages, String), 1000))]
    return readlines(file)
end

"The lines of the case `name` in Julia, as the converted editor writes them into its file."
run_julia_case(name::String) = String.(split(join(run_window_case(get_case_argument(name)), '\n'), '\n'))

"Whether the lines of the converted editor are right for the case `name`. A case with no number of its own must have no fault and a target for each step."
function has_right_lines(name::String, number::Union{Int, Nothing}, lines::Vector{String})
    compute_line_number(lines) == number && return true
    has_fault = any(line -> startswith(line, "fault ") || line == "a step has no target", lines)
    haskey(MISSING_PARTS, name) && return !has_fault && any(endswith(MISSING_PARTS[name]), lines)
    return !has_fault && (number === nothing || name in LANGUAGE_CASES)
end

"A number of `lines` that differs when one letter or the order of the letters differs."
function compute_line_number(lines::Vector{String})
    total = 7
    for line in lines, letter in line
        total = (total * 31 + Int(letter)) % 1000000007
    end
    return total
end

"Print the first lines of the case `name` that differ in the two languages."
function print_differences(name::String, lines::Vector{String})
    expected = run_julia_case(name)
    println(name, ": ", length(expected), " lines in Julia, ", length(lines), " lines in the program")
    places = [place for place in 1:max(length(lines), length(expected)) if get(lines, place, "") != get(expected, place, "")]
    foreach(place -> println("  line ", place, "\n    Julia:   ", first(get(expected, place, ""), 300), "\n    program: ", first(get(lines, place, ""), 300)), first(places, 3))
    return nothing
end

Logging.disable_logging(Logging.Error)
const ALL_CASES = ARGS[1] == "julia" ? WINDOW_CASES : [WINDOW_CASES; [name => nothing for name in CLICK_CASES]]
const CASES = length(ARGS) > 1 ? filter(case -> first(case) in ARGS[2:end], ALL_CASES) : ALL_CASES

@testset "the window of the whole editor in $(ARGS[1])" begin
    if ARGS[1] == "julia"
        @testset "$name" for (name, number) in CASES
            seconds = @elapsed lines = run_julia_case(name)
            println(rpad(name, 30), lpad(compute_line_number(lines), 12), lpad(round(seconds; digits = 1), 8), " s"); flush(stdout)
            @test compute_line_number(lines) == number
            GC.gc()   # Each case has an editor of its own.
        end
    else
        program = joinpath(abspath(ARGS[1]), "bin", "projectured-cases")
        answers = asyncmap(case -> (@timed run_program_case(program, first(case))), CASES; ntasks = PROCESS_COUNT)
        @testset "$name" for ((name, number), (lines, seconds)) in zip(CASES, answers)
            is_right = has_right_lines(name, number, lines)
            println(rpad(name, 30), lpad(compute_line_number(lines), 12), lpad(round(seconds; digits = 1), 8), " s", is_right ? "" : "  is wrong"); flush(stdout)
            is_right || haskey(BROKEN_CASES, name) || print_differences(name, lines)
            haskey(BROKEN_CASES, name) ? (@test_broken is_right) : (@test is_right)   # @broken: the reason is in `BROKEN_CASES`.
        end
    end
end

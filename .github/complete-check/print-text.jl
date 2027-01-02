# Writes the text that the converter would send to Giulia in its first request, and sends nothing.
#
#     julia --project=environment/all .github/complete-check/print-text.jl <rules> <part> <giulia> <folder>
#
# The folder gets `sent.gl`, the text, `library-path.txt`, the folders of the C libraries that the program calls, and `refused.tsv`, the definitions without a text and the reasons.

const START = time()
write_time(title) = println(round(time() - START; digits = 1), " s, ", Sys.maxrss() ÷ 1_000_000, " MB: ", title)
# The signatures of Base differ between two versions of Julia, and so does the text that the converter writes from them.
println("Julia ", VERSION, ", ", Sys.MACHINE, ", ", Sys.CPU_NAME)
const CONVERTER = joinpath(@__DIR__, "..", "..", "tool", "converter")
include(joinpath(CONVERTER, "rule", "LibraryFolders.jl"))
include(joinpath(CONVERTER, "source", "ConverterModule.jl"))
using .ConverterModule

length(ARGS) == 4 || error("print-text.jl takes four arguments: <rules> <part> <giulia> <folder>")
const PROGRAM_RULES = include(abspath(ARGS[1]))
const FOLDER = mkpath(abspath(ARGS[4]))
write_time("the packages and the rules")

Core.eval(ConverterModule, quote
    # The first request has the whole program, so the run ends here.
    function send_program!(trial::TrialProgram, text::String)
        write(joinpath($FOLDER, "sent.gl"), string(text, "\n", trial.other_text))
        $write_time(string("the text has ", sizeof(text) + sizeof(trial.other_text), " bytes"))
        exit(0)
    end
end)

"Write a line for each definition that the converter refuses: its name and the reasons. A stop takes its place in the text, and a check of the text counts no error there."
function write_refused(program)
    lines = [string(ConverterModule.get_definition_name(program.names, old.definition, old.thing), '\t', join(sort!([strip(string(reason.kind, " ", reason.detail)) for reason in keys(old.reasons)]), "; ")) for old in program.definitions if !ConverterModule.is_accepted(old)]
    write(joinpath(FOLDER, "refused.tsv"), join(replace.(sort!(lines), '\n' => ' ') .* "\n"))
    write_time(string(length(lines), " definitions are refused"))
end

function print_program(giulia::String, part::String)
    library = ConverterModule.read_giulia_library(giulia, PROGRAM_RULES); write_time("the names of the library")
    program = convert_program(PROGRAM_RULES, library, part); write_time(string(length(program.definitions), " definitions are read and printed"))
    write_refused(program)
    ask_giulia(program, giulia; store = joinpath(FOLDER, "store"), stops = true)
    error("the converter sent no program")
end

libraries = isdefined(Main, :SimpleDirectMediaLayer) ? find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[]) : get(ENV, "LD_LIBRARY_PATH", "")
write(joinpath(FOLDER, "library-path.txt"), libraries)
withenv(() -> print_program(abspath(ARGS[3]), ARGS[2]), "LD_LIBRARY_PATH" => libraries)

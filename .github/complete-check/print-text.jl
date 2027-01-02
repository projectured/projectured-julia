# Writes the text that the converter would send to Giulia in its first request, and sends nothing.
#
#     julia --project=environment/all .github/complete-check/print-text.jl <rules> <part> <giulia> <folder>
#
# The folder gets `sent.gl`, the text, `library-path.txt`, the folders of the C libraries that the program calls, and `sent-times.txt`.

const START = time()
write_time(title) = println(round(time() - START; digits = 1), " s, ", Sys.maxrss() ÷ 1_000_000, " MB: ", title)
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

function print_program(giulia::String, part::String)
    library = ConverterModule.read_giulia_library(giulia, PROGRAM_RULES); write_time("the names of the library")
    program = convert_program(PROGRAM_RULES, library, part); write_time(string(length(program.definitions), " definitions are read and printed"))
    ask_giulia(program, giulia; store = joinpath(FOLDER, "store"), stops = true)
    error("the converter sent no program")
end

libraries = isdefined(Main, :SimpleDirectMediaLayer) ? find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[]) : get(ENV, "LD_LIBRARY_PATH", "")
write(joinpath(FOLDER, "library-path.txt"), libraries)
withenv(() -> print_program(abspath(ARGS[3]), ARGS[2]), "LD_LIBRARY_PATH" => libraries)

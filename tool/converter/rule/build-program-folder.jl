# Builds a program that a person gets: a folder with the executable of Giulia and all that it needs, and its archive.
#
#     julia --startup-file=no --heap-size-hint=5G --project=environment/all tool/converter/rule/build-program-folder.jl <program> <giulia> <folder> [<agent>]
#
# - <program>: `json-editor`, or `projectured` for the whole editor
# - <giulia>: the file `giulia` in the root folder of a checkout of Giulia, after its build
# - <folder>: gets the folder and the archive with the name of the program. An older folder with this name there goes away.
# - <agent>: the folder that the build of ClaudeCodeACP.jl writes. The folder of the whole editor then has the agent, and the chat works at once.
#
# With the whole editor, <folder> also gets the folder `projectured-cases` for the script `application-window-tests.jl`, which tests the window of the editor.
#
# The whole editor needs about 90 minutes and 16 GB: the largest memory is that of the server while it answers the questions. The script runs no test of the program.

include(joinpath(@__DIR__, "LibraryFolders.jl"))
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: ask_giulia, put_program_into_store, run_giulia_server

(length(ARGS) == 3 && ARGS[1] == "json-editor") || (length(ARGS) in (3, 4) && ARGS[1] == "projectured") ||
    error("build-program-folder.jl takes json-editor or projectured, <giulia>, <folder>, and for projectured the folder of an agent")
ENV["GIULIA_COMMIT"] = readchomp(`git -C $(dirname(abspath(ARGS[2]))) rev-parse HEAD`)   # The page About names it.
const PROGRAM_RULES = include(joinpath(@__DIR__, ARGS[1] == "json-editor" ? "JsonWindowRules.jl" : "ApplicationRules.jl"))
include(joinpath(@__DIR__, "ProgramFolder.jl"))

"Convert the part `part` of the program, let Giulia take it, and save it into the folder `files`. Then put it into the store. The converted program needs much memory, and it goes away with the end of this function."
function put_part_into_store(part::String, giulia_file::String, files::String, store::String)
    program = convert_program(PROGRAM_RULES, read_giulia_library(giulia_file, PROGRAM_RULES), part)
    answer = ask_giulia(program, giulia_file; folder = files, stops = true)
    println(length(answer.kept), " definitions, of which ", length(answer.stopping_methods), " only stop"); flush(stdout)
    put_program_into_store(program, files, giulia_file, store)
    return nothing
end

mktempdir() do parent
    programs, part = ARGS[1] == "json-editor" ? ([JSON_EDITOR], "json") : ([WHOLE_EDITOR, EDITOR_CASES], "application")
    giulia_file, target, store = abspath(ARGS[2]), mkpath(abspath(ARGS[3])), joinpath(parent, "store")
    withenv("LD_LIBRARY_PATH" => find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[])) do
        put_part_into_store(part, giulia_file, joinpath(parent, "program"), store)
        GC.gc()
        is_started = run_giulia_server(giulia_file, store) do command
            for program in programs
                folder = joinpath(target, program.name)
                rm(folder; recursive = true, force = true)
                write_program_folder(program, command, giulia_file, PROGRAM_RULES.branch, ENV["LD_LIBRARY_PATH"], folder)
                program === WHOLE_EDITOR && length(ARGS) == 4 && copy_agent_program(abspath(ARGS[4]), folder)
            end
        end
        is_started || error("the server of Giulia does not start")
    end
    println("wrote ", write_program_archive(joinpath(target, first(programs).name)))
end

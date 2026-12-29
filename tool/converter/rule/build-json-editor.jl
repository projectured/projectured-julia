# Builds the JSON editor that a person gets: a folder with the executable of Giulia and all that it needs, and its archive.
#
#     julia --startup-file=no --heap-size-hint=2G --project=environment/all tool/converter/rule/build-json-editor.jl <giulia> <folder>
#
# - <giulia>: the file `giulia` in the root folder of a checkout of Giulia, after its build
# - <folder>: gets the folder `json-editor` and the archive `json-editor.tar.gz`. An older folder `json-editor` there goes away.
#
# It runs no test of the editor. `json-window-tests.jl` makes the same folder and tests it.

include(joinpath(@__DIR__, "LibraryFolders.jl"))
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: ask_giulia, put_program_into_store, run_giulia_server

length(ARGS) == 2 || error("build-json-editor.jl takes two arguments: <giulia> <folder>")
const WINDOW_RULES = include(joinpath(@__DIR__, "JsonWindowRules.jl"))
include(joinpath(@__DIR__, "JsonEditorFolder.jl"))

mktempdir() do parent
    giulia_file, folder = abspath(ARGS[1]), joinpath(mkpath(abspath(ARGS[2])), "json-editor")
    files, store = joinpath(parent, "program"), joinpath(parent, "store")
    program = convert_program(WINDOW_RULES, read_giulia_library(giulia_file, WINDOW_RULES), "json")
    ask_giulia(program, giulia_file; folder = files, stops = true)
    rm(folder; recursive = true, force = true)
    withenv("LD_LIBRARY_PATH" => find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[])) do
        run_giulia_server(giulia_file, store) do command
            put_program_into_store(program, files, giulia_file, store)
            write_editor_folder(command, giulia_file, WINDOW_RULES.branch, ENV["LD_LIBRARY_PATH"], folder)
        end || error("the server of Giulia does not start")
    end
    println("wrote ", write_editor_archive(folder))
end

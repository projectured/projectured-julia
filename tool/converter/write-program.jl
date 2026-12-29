# Puts the program that the converter makes into a store of Giulia, and writes the report about it.
#
#     julia --project=environment/all tool/converter/write-program.jl <rules> <giulia> <store> <report> [<part>]
#
# - <rules>: the rules of the program, such as tool/converter/rule/EditorRules.jl
# - <giulia>: the file `giulia` in the root folder of a checkout of Giulia, after its build
# - <store>: the folder of the store, which can be a new one. The branch that the rules name
#   gets the program, and the program that it had before goes away.
# - <report>: the Markdown file to write
# - <part>: a part of the program that the rules name, such as `cells`. Without it, the
#   store gets the whole program, without the tests.
#
# It changes no source file. The project must have the packages of the program.

include(joinpath(@__DIR__, "source", "ConverterModule.jl"))
using .ConverterModule

length(ARGS) in (4, 5) || error("write-program.jl takes four or five arguments: <rules> <giulia> <store> <report> [<part>]")
const PROGRAM_RULES = include(abspath(ARGS[1]))

mktempdir() do parent
    giulia_file, store = abspath(ARGS[2]), abspath(ARGS[3])
    program = convert_program(PROGRAM_RULES, read_giulia_library(giulia_file, PROGRAM_RULES), length(ARGS) == 5 ? ARGS[5] : nothing)
    println("converted ", length(program.definitions), " definitions")
    folder = joinpath(parent, "program")
    answer = ask_giulia(program, giulia_file; folder)
    loaded = put_program_into_store(program, folder, giulia_file, store)
    println("the branch ", PROGRAM_RULES.branch, " of ", store, " has ", length(answer.kept), " definitions, and ",
        length(answer.stand_ins), " types that stand for others, in the program ", loaded["program"])
    open(io -> write_report(io, program, answer), abspath(ARGS[4]), "w")
    println("wrote ", ARGS[4])
end

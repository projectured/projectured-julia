# Writes the report about a program that the converter reads.
#
#     julia --project=environment/all tool/converter/write-report.jl <rules> <giulia> <report>
#
# - <rules>: the rules of the program, such as tool/converter/rule/EditorRules.jl
# - <giulia>: the file `giulia` in the root folder of a checkout of Giulia, after its build
# - <report>: the Markdown file to write
#
# It changes no source file and no store of Giulia: it makes a new store in a temporary
# folder, and removes it at the end. The project must have the packages of the program.

include(joinpath(@__DIR__, "source", "ConverterModule.jl"))
using .ConverterModule

length(ARGS) == 3 || error("write-report.jl takes three arguments: <rules> <giulia> <report>")
const PROGRAM_RULES = include(abspath(ARGS[1]))

let program = convert_program(PROGRAM_RULES, read_giulia_library(ARGS[2], PROGRAM_RULES))
    println("converted ", length(program.definitions), " definitions")
    answer = ask_giulia(program, abspath(ARGS[2]))
    println("Giulia answered for ", length(answer.verdicts), " definitions")
    open(io -> write_report(io, program, answer), abspath(ARGS[3]), "w")
    println("wrote ", ARGS[3])
end

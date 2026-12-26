# Makes the reports of one day: the whole program, each part of it, the tests in Julia and in
# Giulia, and what changed since the run before.
#
#     julia --project=environment/all tool/converter/write-day.jl <rules> <giulia> <folder> [<before>]
#
# - <rules>: the rules of the program, such as tool/converter/rule/EditorRules.jl
# - <giulia>: the file `giulia` in the root folder of a checkout of Giulia, after its build
# - <folder>: the folder that gets the reports and the record of the run
# - <before>: the folder of the run before
#
# It changes no source file, and each store that it makes is in a temporary folder. The exit
# code is 1 when something needs a person. The project must have the packages of the program.

include(joinpath(@__DIR__, "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: describe_giulia_version, read_giulia_version

length(ARGS) in (3, 4) || error("write-day.jl takes three or four arguments: <rules> <giulia> <folder> [<before>]")
println(describe_giulia_version(read_giulia_version(abspath(ARGS[2]))))
const PROGRAM_RULES = include(abspath(ARGS[1]))

let faults = write_day_reports(PROGRAM_RULES, abspath(ARGS[2]), abspath(ARGS[3]), length(ARGS) == 4 ? abspath(ARGS[4]) : nothing)
    println("wrote the reports into ", ARGS[3])
    foreach(fault -> println("needs a person: ", fault), faults)
    exit(isempty(faults) ? 0 : 1)
end

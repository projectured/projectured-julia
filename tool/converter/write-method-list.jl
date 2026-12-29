# Writes the file of a list of methods: those that one use of the program runs in Julia.
#
#     julia --project=environment/all tool/converter/write-method-list.jl <rules> <giulia> <list> <coverage>
#
# - <rules>: the rules of the program, such as tool/converter/rule/EditorRules.jl
# - <giulia>: the file `giulia` in the root folder of a checkout of Giulia, after its build
# - <list>: the name of the list in `method_lists` of the rules
# - <coverage>: the coverage file of the use, whose name ends with `.info`. Julia writes it with
#   `--code-coverage=<coverage>`
#
# It writes only the file that the rules name for the list. The project must have the packages
# of the program.

include(joinpath(@__DIR__, "source", "ConverterModule.jl"))
using .ConverterModule

length(ARGS) == 4 || error("write-method-list.jl takes four arguments: <rules> <giulia> <list> <coverage>")
const PROGRAM_RULES = include(abspath(ARGS[1]))

let label = ARGS[3], names = find_run_methods(convert_program(PROGRAM_RULES, read_giulia_library(abspath(ARGS[2]), PROGRAM_RULES)), abspath(ARGS[4]))
    isempty(names) && error("no line of the program ran in ", ARGS[4])
    file = PROGRAM_RULES.method_lists[label]
    open(io -> write_method_list(io, label, names), file, "w")
    println("wrote the names of ", length(names), " methods into ", file)
end

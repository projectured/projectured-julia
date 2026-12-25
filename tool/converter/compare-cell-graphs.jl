# Compares the cells of the editor in Julia with the converted cells in Giulia, on random graphs.
#
#     julia --project=environment/all tool/converter/compare-cell-graphs.jl <giulia> <store> [<first seed> <last seed>] [--no-control]
#
# - <giulia>: the file `giulia` in the root folder of a checkout of Giulia, after its build
# - <store>: a store that has the part `cells`, which `write-program.jl` puts there
# - the seeds: 1 to 10000 without them. One seed two times runs one graph again.
#
# `test/kernel/cell/CellGraphTest.jl` makes a graph from its seed and runs it. The text of a
# run has each value and the count of the computations of each cell after each step, and the texts
# of both languages must be equal. The first graph with a difference gets smaller as long as the
# difference stays, and the program prints it with both texts.
#
# Then the control breaks one rule of the cells in a branch of its own, one after the other, and
# the comparison must find each broken rule. The exit code is 1 when the texts differ, or when
# the comparison does not find a broken rule.

include(joinpath(@__DIR__, "source", "ConverterModule.jl"))
using .ConverterModule: ask_command, has_server, run_giulia_server
using ProjecturedKernelTest: make_cell_graph, make_smaller_graph, run_cell_graph

const PROGRAM_BRANCH = "editor"
const RUN_BRANCH = "cell-graphs-run"

"The function that the executable of Giulia runs: the first and the last seed, and the parts to take away."
const MAIN_FUNCTION = """
function print_cell_graphs(arguments::Vector{String})
    removed = Int[]
    for index in 3:length(arguments)
        push!(removed, parse(Int, arguments[index]))
    end
    for seed in parse(Int, arguments[1]):parse(Int, arguments[2])
        println("graph ", seed)
        println(run_cell_graph(make_smaller_graph(make_cell_graph(seed), removed)))
    end
end
"""

"The rules of the cells that the control breaks: what the cells do then, and the method that does it."
const BROKEN_RULES = [
    "a new value of a computation does not reach the readers that wait for a check" =>
        "function _invalidate_maybe_invalid_readers!(c::ReactiveCell)::Nothing\n    return nothing\nend\n",
    "a write of the same plain value reaches the readers" =>
        "function _is_same_plain_value(c::ReactiveCell, value)::Bool\n    return false\nend\n",
    "a write marks only the direct readers" =>
        "function _mark_readers_maybe_invalid!(c::ReactiveCell)::Nothing\n    return nothing\nend\n",
    "only an integer is a plain value" =>
        "function _is_plain_value(value)::Bool\n    return value isa Int\nend\n"]

"The count of the graphs that the control compares for each broken rule."
const CONTROL_GRAPH_COUNT = 300

"Make an executable of the converted cells with the text `change` over them."
function build_graph_program(command::String, change::String, file::String)
    ask_command(command, ["delete-branch", RUN_BRANCH])
    program = ask_command(command, ["branch", RUN_BRANCH, PROGRAM_BRANCH])["program"]
    answer = ask_command(command, ["set", RUN_BRANCH, "--from", string(program), "--all"]; input = string(MAIN_FUNCTION, "\n", change))
    haskey(answer, "program") || error("Giulia refuses the program of the graphs: ", first(string(answer), 2000))
    # The program can have an error in a method that no graph calls. The build stops only at an error that the graphs reach.
    answer = ask_command(command, ["build", RUN_BRANCH, "print_cell_graphs(Vector{String})", file])
    isfile(file) || error("Giulia makes no executable: ", first(string(answer), 2000))
    ask_command(command, ["delete-branch", RUN_BRANCH])
    return file
end

"The texts of the graphs `seeds` in Giulia. A run that ends early has fewer texts, and its message is the last text."
function run_in_giulia(file::String, seeds::UnitRange{Int}, removed::Vector{Int} = Int[])
    output, message = IOBuffer(), IOBuffer()
    process = run(pipeline(ignorestatus(`$file $(first(seeds)) $(last(seeds)) $removed`); stdout = output, stderr = message))
    texts = split(String(take!(output)), r"^graph \d+\n"m; keepempty = false)
    success(process) || push!(texts, string("the run ends: ", String(take!(message))))
    return String[chomp(text) for text in texts]
end

run_in_julia(seed::Int, removed::Vector{Int} = Int[]) = run_cell_graph(make_smaller_graph(make_cell_graph(seed), removed))

"The seeds whose texts differ. The run in Giulia can end early, and then the graph that ended it is the last one."
function find_different_seeds(file::String, seeds::UnitRange{Int})
    different = Int[]
    from = first(seeds)
    while from <= last(seeds)
        texts = run_in_giulia(file, from:last(seeds))
        for (seed, text) in zip(from:last(seeds), texts)
            text == run_in_julia(seed) || push!(different, seed)
        end
        from += length(texts)
    end
    return different
end

"The numbers of the parts of the graph `seed` that can go away while the texts still differ."
function find_removable_parts(file::String, seed::Int)
    graph = make_cell_graph(seed)
    differs(removed) = run_in_giulia(file, seed:seed, removed) != [run_in_julia(seed, removed)]
    removed = Int[]
    is_smaller = true
    while is_smaller
        is_smaller = false
        for part in [length(graph.steps):-1:1; -1:-1:-length(graph.cells)]
            (part in removed || !differs([removed; part])) && continue
            push!(removed, part)
            is_smaller = true
        end
    end
    return removed
end

function describe_smallest_graph(file::String, seed::Int)
    graph = make_smaller_graph(make_cell_graph(seed), find_removable_parts(file, seed))
    return string("; the smallest graph of the seed ", seed, " has ", count(cell -> cell[2] != 0, graph.cells), " computed cells and ", length(graph.steps), " steps")
end

function print_difference(file::String, seed::Int)
    removed = find_removable_parts(file, seed)
    println("the smallest graph of the seed ", seed, ", without the parts ", join(removed, " "))
    println("── in Julia\n", run_in_julia(seed, removed))
    println("── in Giulia\n", join(run_in_giulia(file, seed:seed, removed), "\n"))
end

"Compare the graphs, and then run the control. The result says whether all is as it must be."
function compare_cell_graphs(command::String, folder::String, seeds::UnitRange{Int}, with_control::Bool)
    file = build_graph_program(command, "", joinpath(folder, "graphs"))
    different = find_different_seeds(file, seeds)
    println(length(seeds), " graphs, ", length(different), " with a difference", isempty(different) ? "" : string(": the seeds ", join(first(different, 20), " ")))
    isempty(different) || print_difference(file, first(different))
    is_good = isempty(different)
    with_control || return is_good
    for (index, (rule, change)) in enumerate(BROKEN_RULES)
        broken = build_graph_program(command, change, joinpath(folder, string("broken-", index)))
        different = find_different_seeds(broken, 1:CONTROL_GRAPH_COUNT)
        println("control: ", rule, ": ", length(different), " of ", CONTROL_GRAPH_COUNT, " graphs differ", isempty(different) ? "" : describe_smallest_graph(broken, first(different)))
        is_good &= !isempty(different)
    end
    return is_good
end

function main(arguments::Vector{String})
    with_control = !("--no-control" in arguments)
    plain = filter(!=("--no-control"), arguments)
    length(plain) in (2, 4) || error("compare-cell-graphs.jl takes two or four arguments: <giulia> <store> [<first seed> <last seed>]")
    giulia_file, store = abspath(plain[1]), abspath(plain[2])
    seeds = length(plain) == 4 ? (parse(Int, plain[3]):parse(Int, plain[4])) : 1:10000
    is_good = Ref(false)
    command = joinpath(store, "giulia")
    mktempdir() do folder
        compare(command) = (is_good[] = compare_cell_graphs(command, folder, seeds, with_control))
        has_server(command) ? compare(command) : run_giulia_server(compare, giulia_file, store) || error("the server of Giulia does not start for ", store)
    end
    return is_good[] ? 0 : 1
end

exit(main(ARGS))

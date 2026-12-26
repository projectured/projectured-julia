# The part of the program "key press" that only Julia has: its start, the numbers of its garbage collector, and the work that a
# precompile does ahead. The package that `measure-editor.jl` writes includes it behind the program.

using PrecompileTools: @compile_workload, @setup_workload

"The bytes of all values that the program made, the longest stop of the garbage collector in nanoseconds, and the number of its runs."
function describe_memory()
    counts = Base.gc_num()
    return string("facts ", Base.gc_total_bytes(counts), " ", counts.max_pause, " ", counts.pause)
end

"""
The arguments are the file of the input, the file of the requests, and the file for the answers, which is `/dev/stdout` without it. The file that `KEY_PRESS_COMPILED` names gets the nanoseconds of the compiles, and
with `KEY_PRESS_STOPS`, the error output gets a line for each stop of the garbage collector.
"""
function run_program(arguments::Vector{String})
    path = get(ENV, "KEY_PRESS_COMPILED", "")
    isempty(path) || Base.cumulative_compile_timing(true)
    haskey(ENV, "KEY_PRESS_STOPS") && Base.GC.enable_logging(true)
    run_editor_measure(arguments[1], arguments[2], get(arguments, 3, "/dev/stdout"), describe_memory)
    isempty(path) || write(path, string(first(Base.cumulative_compile_time_ns())))
    return nothing
end

function julia_main()::Cint
    run_program(ARGS)
    return 0
end

function (@main)(arguments::Vector{String})::Cint
    run_program(arguments)
    return 0
end

# The keys of the dictionaries that keep lines and spans between two layouts. They hold object numbers, which change from run to run. So a workload calls
# `isequal` for a key only sometimes, and the compile of it would fall into a key press.
const LINE_KEYS = (Tuple{UInt64, Int}, Tuple{Symbol, Int, UInt64, Vector{UInt64}}, Tuple{Symbol, Int, UInt64, Vector{UInt64}, Int})
foreach(key -> precompile(isequal, (key, key)), LINE_KEYS)

@setup_workload begin
    folder = joinpath(@__DIR__, "..")
    @compile_workload begin
        run_program([joinpath(folder, "input.txt"), joinpath(folder, "requests.txt"), "/dev/null"])
    end
end

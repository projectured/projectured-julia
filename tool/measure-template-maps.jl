# The measure of the reference maps of the template engine, steps 1 and 4 of §11.6 of
# plan/pending/a-proof-replaces-what-a-sweep-repeats.md.
#
#     julia --project=environment/all tool/measure-template-maps.jl [--only=<text>]
#
# --only   run the sweeps only on the examples whose name holds the text
#
# It measures `map_reference_forward` and `map_reference_backward` on a `TemplateIoMap`
# in the navigation sweep (`test_position_navigations`) and in the click sweep
# (`test_part_clicks`). Each sweep runs two times in one process: the first run
# compiles, and the second run is the measure.
#
# A timed method, more specific than the method of the engine in its reference
# argument, counts each call and times each call that no other template map
# encloses, and then calls the method of the engine by `invoke`. So the script
# measures the engine of each commit that keeps the signature
# `(::Projection, ::TemplateIoMap, reference)`, before and after a change.

using ProjecturedTest
using ProjecturedKernel
using Printf

const ProjectionModule = parentmodule(ProjecturedKernel.map_reference_forward)
const Projection = ProjectionModule.Projection
const TemplateIoMap = ProjectionModule.TemplateIoMap
const Reference = getglobal(ProjectionModule, :Reference)
const ENGINE_SIGNATURE = Tuple{Projection,TemplateIoMap,Any}

const ONLY = let given = filter(argument -> startswith(argument, "--only="), ARGS)
    isempty(given) ? nothing : last(given)[8:end]
end

# The state of the measure: whether it counts, the depth of the template maps that run,
# the count of all calls, and the time of each outermost call in nanoseconds.
mutable struct MapMeasure
    is_counting::Bool
    depth::Int
    calls::Dict{Symbol,Int}
    outermost::Dict{Symbol,Vector{UInt64}}
end

const MEASURE = MapMeasure(false, 0, Dict(:forward => 0, :backward => 0),
                           Dict(:forward => UInt64[], :backward => UInt64[]))

function reset_measure!(measure::MapMeasure)
    measure.depth = 0
    foreach(direction -> measure.calls[direction] = 0, keys(measure.calls))
    foreach(empty!, values(measure.outermost))
    measure
end

function run_timed_map!(map_function, direction::Symbol, p, iomap, reference)
    MEASURE.is_counting || return invoke(map_function, ENGINE_SIGNATURE, p, iomap, reference)
    MEASURE.calls[direction] += 1
    MEASURE.depth += 1
    start = time_ns()
    try
        return invoke(map_function, ENGINE_SIGNATURE, p, iomap, reference)
    finally
        MEASURE.depth -= 1
        MEASURE.depth == 0 && push!(MEASURE.outermost[direction], time_ns() - start)
    end
end

ProjectionModule.map_reference_forward(p::Projection, iomap::TemplateIoMap, reference::Reference) =
    run_timed_map!(ProjectionModule.map_reference_forward, :forward, p, iomap, reference)
ProjectionModule.map_reference_backward(p::Projection, iomap::TemplateIoMap, reference::Reference) =
    run_timed_map!(ProjectionModule.map_reference_backward, :backward, p, iomap, reference)

# A sweep reports its failures through `Test`; the measure only needs its time.
function run_sweep!(sweep)
    try
        sweep(; only = ONLY)
    catch exception
        println("the sweep ended with ", sprint(showerror, exception; context = :limit => true)[1:min(end, 300)])
    end
    nothing
end

function compute_quantile(sorted::Vector{UInt64}, fraction)
    isempty(sorted) && return 0.0
    sorted[clamp(ceil(Int, fraction * length(sorted)), 1, length(sorted))] / 1e3
end

function report_measure!(name, compile_seconds, seconds, measure::MapMeasure)
    println("\n== $name", ONLY === nothing ? "" : " (only \"$ONLY\")")
    @printf("first run %.1f s, measured run %.1f s\n", compile_seconds, seconds)
    mapped = 0.0
    for direction in (:forward, :backward)
        times = sort(measure.outermost[direction])
        total = sum(times; init = UInt64(0)) / 1e9
        mapped += total
        @printf("%-8s %9d calls, %8d outermost, %8.2f s, mean %8.1f µs, median %8.1f µs, p90 %8.1f µs, p99 %9.1f µs, max %10.1f µs\n",
                direction, measure.calls[direction], length(times), total,
                isempty(times) ? 0.0 : total * 1e6 / length(times),
                compute_quantile(times, 0.5), compute_quantile(times, 0.9),
                compute_quantile(times, 0.99), compute_quantile(times, 1.0))
    end
    @printf("share of the measured run in the template maps: %.1f %%\n", 100 * mapped / seconds)
end

for (name, sweep) in (("navigation sweep, test_position_navigations", ProjecturedTest.test_position_navigations),
                      ("click sweep, test_part_clicks", ProjecturedTest.test_part_clicks))
    MEASURE.is_counting = false
    compile_seconds = @elapsed run_sweep!(sweep)
    reset_measure!(MEASURE)
    MEASURE.is_counting = true
    seconds = @elapsed run_sweep!(sweep)
    MEASURE.is_counting = false
    report_measure!(name, compile_seconds, seconds, MEASURE)
end

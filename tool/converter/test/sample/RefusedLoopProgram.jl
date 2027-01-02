"""
A small program with a loop for each reason to refuse a second run. The `@eval` at the end of its line shows the place of the message.
The values of `LOADS` tell a loop that the program is loaded already, so some loops do another thing in their second run.
"""
module RefusedLoopProgram

const LOADS = Dict{Symbol, Int}()

"How many loops asked for `name` before, and one more from now on."
count_load!(name::Symbol) = (LOADS[name] = get(LOADS, name, 0) + 1) - 1

const COUNT = Ref(0)
next_number() = COUNT[] += 1

@eval get_number() = $(next_number())

# The state of the numbers by chance is in the task, and the methods differ.
@eval get_chance() = $(rand(UInt64))

for name in (:write_first, :write_second)
    count_load!(:write) < 2 || write("/dev/null", string(name))
    @eval $name() = $(string(name))
end

for name in (:read_first, :read_second)
    text = try
        read(joinpath(@__DIR__, "NoFile.jl"), String)
    catch
        string(name)
    end
    @eval $name() = $text
end

for name in Symbol.(first.(splitext.(readdir(@__DIR__))))
    name === :RefusedLoopProgram && @eval get_file_name() = $(string(name))
end

for name in (:find_first, :find_second)
    count = try
        length(readdir(joinpath(@__DIR__, "NoFolder")))
    catch
        0
    end
    @eval $name() = $count
end

for name in (:start_first, :start_second)
    count_load!(:start) < 2 || run(`true`)
    @eval $name() = $(string(name))
end

for name in (time() > 0 ? (:get_present,) : (:get_past,))
    @eval $name() = $(string(name))
end

for name in (haskey(ENV, "PATH") ? (:get_path,) : (:get_no_path,))
    @eval $name() = $(string(name))
end

@eval get_processor_count() = $(Sys.CPU_THREADS)

for name in (:get_early, :get_late)
    @eval $name() = 1
end

get_late() = 2

for name in (:print_first, :print_second)
    count_load!(:print) < 2 || println(stderr, name)
    @eval $name() = $(string(name))
end

for name in (:run_first, :run_second)
    wait(Threads.@spawn nothing)
    @eval $name() = $(string(name))
end

for name in (:end_first,)
    count_load!(:end) == 0 || exit()
    @eval $name() = $(string(name))
end

for name in (:fill_first,)
    fill(0x01, count_load!(:fill) == 0 ? 1 : 10^11)
    @eval $name() = $(string(name))
end

for name in (:throw_first,)
    count_load!(:throw) == 0 || error("a second load")
    @eval $name() = $(string(name))
end

for name in (:wait_first,)
    while count_load!(:wait) != 0
    end
    @eval $name() = $(string(name))
end

# The list loses a type after the loop, and only the file of the macro has the lines of the methods.
include("EvaluatedMacro.jl")

struct LeftBox
    items::Vector{Int}
end

struct RightBox
    items::Vector{Int}
end

const BOXES = [:LeftBox, :RightBox]

for box in BOXES
    @eval @ask_field $box items [Base.length]
end

pop!(BOXES)

# A new second process takes a loop after those that ended it.
for name in (:get_first, :get_second)
    @eval $name() = $(string(name))
end

end

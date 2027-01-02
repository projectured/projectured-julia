# A second Julia process with the packages of the program. It runs loops with `@eval` again, and [`SecondRun.jl`](SecondRun.jl) is its program.

using Serialization: serialize, deserialize

include("SystemLock.jl")

"The limits of the second process: the seconds of its start and of each loop, and its memory in MB."
const SECOND_RUN_LIMITS = ScopedValue((start_seconds = 900.0, loop_seconds = 30.0, memory = 6000))

"""
The second process of one conversion.

- `roots`: the root modules of the program, each with the file that loads it.
- `process`: the process, or `nothing` before its start and after a loop that ended it.
- `is_ready`: whether the process loaded the packages and answered.
- `messages`: what the process writes to its standard error before it is ready.
- `failure`: why this system can have no second process, or an empty text.
- `answers`: what [`find_evaluated_code`](@ref) found for each loop, by the file, the line and the question. A loop that the read of a package and the
  read of the program both have runs one time.
- `loaded_methods`: the methods of the loaded program, by their files.
- `records`: the records of those methods that a comparison read.
"""
mutable struct SecondJulia
    roots::Vector{Module}
    entries::Vector{String}
    process::Union{Base.Process, Nothing}
    is_ready::Bool
    messages::IOBuffer
    failure::String
    answers::Dict{Any, Any}
    loaded_methods::Dict{String, Vector{Method}}
    records::IdDict{Method, Any}
end

SecondJulia(roots, entries, failure = "") = SecondJulia(roots, entries, nothing, false, IOBuffer(), failure, Dict(), Dict(), IdDict())

"""
The second Julia of a conversion whose rules read the packages `packages` before the program, for `second_julia` of the rules. It has each package that
this process has loaded, so make it after the `import` lines of the rules. When one of `packages` has a loop, its process starts now and loads the packages
beside the rest of the rules.
"""
function make_second_julia(packages::Vector{Module})
    find_entries(packages) = map(normpath ∘ pathof, packages)
    loaded = filter(package -> !Base.in_sysimage(Base.PkgId(package)) && pathof(package) !== nothing, Base.loaded_modules_order)
    second = SecondJulia(loaded, find_entries(loaded))
    has_package_loop(packages, find_entries(packages)) && launch_second_julia!(second)
    return second
end

"""
Whether the process of `second` can run each loop of a program with these packages. It has no module that comes from a file and not from a package, so
such a file must have no loop.
"""
serves_packages(second::SecondJulia, packages, entries) =
    all(((package, entry),) -> package in second.roots || (Base.PkgId(package).uuid === nothing ? !can_have_evaluated_code(entry) : Base.in_sysimage(Base.PkgId(package))), zip(packages, entries))

"""
The command of the second process. It has the packages of this one, and another count of processors and threads. The event loop of Julia
does not use the `io_uring` of the kernel, because no filter sees what a ring does. Julia does not write its store of compiled code either.
"""
function make_second_command(memory::Int)
    project = Base.active_project()
    options = [project === nothing ? String[] : ["--project=$project"]; "--startup-file=no"; "--threads=$(Threads.nthreads() + 1)"; "--compiled-modules=existing"; "--pkgimages=existing"]
    command = `sh -c 'ulimit -d "$0" && exec "$@"' $(1000 * memory) $(Base.julia_cmd()) $options $(joinpath(@__DIR__, "SecondRun.jl"))`
    return addenv(command, "JULIA_LOAD_PATH" => join(unique([LOAD_PATH; "@stdlib"]), ":"), "JULIA_DEPOT_PATH" => join(DEPOT_PATH, ":"),
        "JULIA_CPU_THREADS" => string(Sys.CPU_THREADS + 1), "UV_USE_IO_URING" => "0", "JULIA_OBJCACHE" => "0")
end

"Start the process when it does not run, and let it load the packages. Nothing waits for the end of this load."
function launch_second_julia!(second::SecondJulia)
    second.process === nothing && isempty(second.failure) || return nothing
    has_system_lock() || (second.failure = "only Linux on x86-64 has the lock for a second run"; return nothing)
    second.messages = IOBuffer()
    second.process = open(pipeline(make_second_command(SECOND_RUN_LIMITS[].memory); stderr = second.messages), "r+")
    second.is_ready = false
    places = [(string(something(Base.PkgId(root).uuid, "")), string(nameof(root)), entry) for (root, entry) in zip(second.roots, second.entries)]
    send_second_question!(second, places)
    return nothing
end

"Send a question to the process. When the process ended, the read of its next answer says why."
function send_second_question!(second::SecondJulia, question)
    try
        serialize(second.process, question)
        flush(second.process)
    catch exception
        exception isa Base.IOError || rethrow()
    end
    return nothing
end

"""
Start the process when it does not run, and wait until it has the packages. The result is an empty text, or why this system can have no second process.
A process that ends at its start, or between two loops, is an error: no loop is the cause, and the program would miss the definitions of all loops.
"""
function start_second_julia!(second::SecondJulia)
    launch_second_julia!(second)
    second.process === nothing && return second.failure
    if !second.is_ready
        answer = read_second_answer!(second, SECOND_RUN_LIMITS[].start_seconds)
        answer isa String && error("the second Julia does not start: ", answer, describe_messages(second))
        second.is_ready = true
    elseif (Base.process_events(); process_exited(second.process))
        stop_second_julia!(second)
        error("the second Julia ended between two loops, and no loop is the cause", describe_messages(second))
    end
    return ""
end

"The last part of what the process wrote to its standard error, for an error message."
function describe_messages(second::SecondJulia)
    text = strip(String(take!(copy(second.messages))))
    return isempty(text) ? "" : string("\n", last(text, 2000))
end

"Send a question to the process. The result is its answer, or a text that says why it ended."
function ask_second_julia!(second::SecondJulia, question, seconds)
    send_second_question!(second, question)
    return read_second_answer!(second, seconds)
end

"The next answer of the process, or a text that says why it ended."
function read_second_answer!(second::SecondJulia, seconds)
    process, is_late = second.process, Ref(false)
    timer = Timer(_ -> (is_late[] = true; kill(process, Base.SIGKILL)), seconds)
    try
        return deserialize(process)
    catch exception
        exception isa Union{EOFError, Base.IOError} || rethrow()
    finally
        close(timer)
    end
    stop_second_julia!(second)
    is_late[] && return "it does not end in $(round(Int, seconds)) s"
    bad_system_call = 31
    process.termsignal == bad_system_call && return "it asks the system for something, such as a file"
    return "it ends the process, or it needs more than $(SECOND_RUN_LIMITS[].memory) MB of memory"
end

function stop_second_julia!(second::SecondJulia)
    second.process === nothing && return nothing
    close(second.process)
    kill(second.process, Base.SIGKILL)
    wait(second.process)
    second.process = nothing
    return nothing
end

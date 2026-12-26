# Processes and what they use: the time, the processor time, the instructions and the memory of a command with all its children, and a program that
# waits for requests.

"What a command used, with each process that it started. The memory is the largest sum of all its processes at one moment, in bytes."
struct ProcessCounts
    seconds::Float64
    processor_seconds::Float64
    instructions::Float64
    memory::Float64
end

"A command that ended with a fault, with what it used until then."
struct FailedCommand <: Exception
    log::String
    used::ProcessCounts
end

Base.showerror(stream::IO, failed::FailedCommand) = print(stream, "a command failed after $(round(Int, failed.used.seconds)) s, see $(failed.log)")

function find_children(process_id::Integer)
    found = Int[process_id]
    index = 1
    while index <= length(found)
        for task in try readdir("/proc/$(found[index])/task") catch; String[] end
            append!(found, parse.(Int, split(try read("/proc/$(found[index])/task/$task/children", String) catch; "" end)))
        end
        index += 1
    end
    return found
end

"The fields of the memory of a process, in bytes. A process that ended has none."
function read_memory_fields(process_id::Integer)
    text = try read("/proc/$process_id/smaps_rollup", String) catch; return Dict{String,Float64}() end
    return Dict(String(found[1]) => 1024 * parse(Float64, found[2]) for found in eachmatch(r"^(\w+): +(\d+) kB$"m, text))
end

"The memory that the process has alone, and all of its memory."
function read_process_memory(process_id::Integer)
    fields = read_memory_fields(process_id)
    return (own = fields["Private_Clean"] + fields["Private_Dirty"], all = fields["Rss"])
end

"The largest memory that a process had so far, in bytes."
read_largest_memory(process_id::Integer) = 1024 * parse(Float64, match(r"VmHWM:\s+(\d+)", read("/proc/$process_id/status", String))[1])

"""
The memory of the process and of each of its children, in bytes. Memory that some processes share counts one time: each one gets an equal part of it. The
other number is the memory that a process has alone.
"""
function read_family_memory(process_id::Integer)
    found = [read_memory_fields(child) for child in find_children(process_id)]
    return [(all = fields["Pss"], own = fields["Private_Clean"] + fields["Private_Dirty"]) for fields in found if haskey(fields, "Pss")]
end

"The memory of the process and its children together. Memory that two of them share counts one time."
compute_family_memory(process_id) = sum(memory -> memory.all, read_family_memory(process_id); init = 0.0)

"The parts of the memory of a family of processes, in words. The first process of the family is the server."
function describe_family_memory(family)
    isempty(family) && return "no process"
    write_size(bytes) = "$(round(Int, bytes / 2^20)) MB"
    server, children = first(family), family[2:end]
    largest = join((write_size(memory.own) for memory in first(sort(children; by = memory -> -memory.own), 8)), ", ")
    return "$(write_size(sum(memory -> memory.all, family))) in $(length(family)) processes: the server has $(write_size(server.own)) alone, the $(length(children)) others have " *
        "$(write_size(sum(memory -> memory.own, children; init = 0.0))) alone, the largest ones $largest, and $(write_size(sum(memory -> memory.all - memory.own, family))) are shared"
end

"The numbers in a list of the kernel, such as `0-3,8`."
read_number_list(text) = reduce(vcat, [length(ends) == 1 ? [ends[1]] : collect(ends[1]:ends[2]) for ends in (parse.(Int, split(part, "-")) for part in split(strip(text), ","))])

"""
One processor of each core that this process has alone: no other job can use a processor of the same core. Work on the second thread of a core makes the
program on the first one up to 90 % slower, and work on other cores does not change it.
"""
function find_own_processors()
    allowed = read_number_list(match(r"Cpus_allowed_list:\s+(\S+)", read("/proc/self/status", String))[1])
    find_threads(processor) = read_number_list(read("/sys/devices/system/cpu/cpu$processor/topology/thread_siblings_list", String))
    return filter(processor -> processor == minimum(find_threads(processor)) && issubset(find_threads(processor), allowed), allowed), allowed
end

"The `count` processors for a measure: cores that this process has alone, if it has enough of them."
function find_processors(count::Integer)
    own, allowed = find_own_processors()
    processors = length(own) >= count ? own : allowed
    length(processors) >= count || error("this job has $(length(processors)) processors, and the measure needs $count")
    return first(processors, count)
end

"The words `words`, with the variables and the folder of `command`."
wrap_command(command::Cmd, words::Cmd) = Cmd(words; env = command.env === nothing ? copy(ENV) : command.env, dir = command.dir)

"""
Run `command` on `cores` processors to its end, and give what it used. It writes its output to the file `log`. The read of the memory stops a process for a
moment, so it comes only five times in a second.
"""
function run_counted(command::Cmd; cores::Integer, log::AbstractString)
    counts = tempname()
    wrapped = wrap_command(command, `perf stat -x, -o $counts -e instructions:u,task-clock -- taskset -c $(join(find_processors(cores), ",")) $(command.exec)`)
    memory, start = Ref(0.0), time_ns()
    process = run(pipeline(wrapped; stdin = devnull, stdout = log, stderr = log, append = true); wait = false)
    watch = @async while process_running(process)
        memory[] = max(memory[], compute_family_memory(getpid(process)))
        sleep(0.2)
    end
    wait(process)
    seconds = (time_ns() - start) / 1e9
    wait(watch)
    values = Dict(split(line, ',')[3] => parse(Float64, split(line, ',')[1]) for line in eachline(counts) if count(==(','), line) > 3)
    rm(counts)
    used = ProcessCounts(seconds, values["task-clock"] / 1e3, values["instructions:u"], memory[])
    success(process) || throw(FailedCommand(log, used))
    return used
end

"A program that waits for requests. The two times are the seconds from its start to its first line and to its first picture."
mutable struct LiveProgram
    process::Base.Process
    requests::IOStream
    request_path::String
    seconds_to_line::Float64
    seconds_to_picture::Float64
end

"Start the program with the words `command` in front of its two files, and wait for its first picture."
function start_program(command::Cmd, input::AbstractString; log = devnull)
    request_path = tempname()
    run(`mkfifo $request_path`)
    requests = open(request_path, "r+")
    start = time_ns()
    words = `taskset -c $(join(find_processors(1), ",")) $(command.exec) $input $request_path`
    process = open(pipeline(wrap_command(command, words); stderr = log, append = log isa AbstractString))
    readline(process) == "started" || error("the program did not start: $command")
    to_line = (time_ns() - start) / 1e9
    readline(process) == "ready" || error("the program made no picture: $command")
    return LiveProgram(process, requests, request_path, to_line, (time_ns() - start) / 1e9)
end

"Send one request, and give the words of the answer behind its first one."
function ask(program::LiveProgram, request::AbstractString)
    println(program.requests, request)
    flush(program.requests)
    answer = readline(program.process)
    isempty(answer) && error("the program gave no answer to `$request`")
    return split(answer)[2:end]
end

ask_times(program, request) = parse.(Float64, ask(program, request)) ./ 1e9

function stop_program!(program::LiveProgram)
    println(program.requests, "stop")
    flush(program.requests)
    wait(program.process)
    close(program.requests)
    rm(program.request_path)
    success(program.process) || error("the program ended with a fault")
    return nothing
end

function with_program(action, command::Cmd, input::AbstractString; log = devnull)
    program = start_program(command, input; log)
    answer = action(program)
    stop_program!(program)
    return answer
end

"The processor time of a process so far, in seconds."
read_processor_seconds(process_id::Integer) = sum(parse(Float64, first(split(read("/proc/$process_id/task/$task/schedstat", String)))) for task in readdir("/proc/$process_id/task")) / 1e9

"Take the files of a folder out of the memory of the system, so that the next start reads them from the disk. A file that another process has open stays."
function forget_files(folder::AbstractString)
    for (path, _, names) in walkdir(folder), name in names
        file = joinpath(path, name)
        isfile(file) && open(file) do stream
            descriptor = fd(stream)
            ccall(:fsync, Cint, (Cint,), descriptor)
            ccall(:posix_fadvise, Cint, (Cint, Int64, Int64, Cint), descriptor, 0, 0, 4) == 0 || error("posix_fadvise failed for $file")
        end
    end
    return nothing
end

# The rows of the plan for one program of Julia. Each function gives the rows of one group.

"""
How often the command measures: `compiles`, `builds` of an executable, `starts`, `runs` for the time of a key, `memory_runs` with `long_keys` keys for the
growth of the memory, and `idle_seconds`.
"""
const FULL_COUNTS = (compiles = 5, builds = 2, starts = 30, runs = 5, memory_runs = 3, long_keys = 100_000, idle_seconds = 60)
const QUICK_COUNTS = (compiles = 1, builds = 1, starts = 3, runs = 1, memory_runs = 1, long_keys = 10_000, idle_seconds = 5)

describe_cores(count::Integer) = "$count core$(count == 1 ? "" : "s")"

"The memory that this process and its children can use together: the limit of the job, or the memory of the computer."
describe_memory_limit() = "the memory limit was $(round(Sys.total_memory() / 2^30; digits = 1)) GB"

compute_folder_size(folder) = sum(lstat(joinpath(path, name)).size for (path, _, names) in walkdir(folder) for name in names; init = 0)

"The rows for a compile: the time, the processor time, the instructions, and the largest memory of all processes together."
make_count_rows(group, name, label, counts::Vector{ProcessCounts}) = TableRow[
    MeasuredRow(group, "$name, time", "s", label, [count.seconds for count in counts]),
    MeasuredRow(group, "$name, processor time", "s", label, [count.processor_seconds for count in counts]),
    MeasuredRow(group, "$name, instructions", "instructions", label, [count.instructions for count in counts]),
    MeasuredRow(group, "$name, largest memory", "bytes", label, [count.memory for count in counts])]

"The bytes of the machine code and of the data in the files of a folder that hold machine code."
function read_code_parts(folder)
    code = data = names = 0.0
    for (path, _, files) in walkdir(folder), file in files
        full = joinpath(path, file)
        islink(full) || read(full, 4) != b"\x7fELF" && continue
        islink(full) && continue
        for line in eachline(`size -A -d $full`)
            fields = split(line)
            length(fields) == 3 && all(isdigit, fields[2]) || continue
            size = parse(Float64, fields[2])
            fields[1] in (".text", ".ltext", ".plt", ".init", ".fini") ? (code += size) :
                fields[1] in (".symtab", ".strtab", ".dynstr", ".dynsym", ".gnu.hash", ".hash") || startswith(fields[1], ".debug") ? (names += size) :
                fields[1] in (".bss", ".lbss", ".tbss") || (data += size)
        end
    end
    return (; code, data, names)
end

"The two fonts that the program reads. They stand outside of the folder of the executable, at their place in the packages."
const FONT_FILES = ["UbuntuMono-R.ttf", "UbuntuMono-B.ttf"]

"The size of files without the names for a debugger. The files stay as they are."
function compute_stripped_size(files)
    copied = tempname()
    return sum(files) do file
        run(`strip --strip-unneeded -o $copied $file`)
        size = filesize(copied)
        rm(copied)
        return size
    end
end

"The part of a folder that a file belongs to. The compiler of Julia is LLVM and the library that calls it."
function name_folder_part(program::JuliaProgram, way::Symbol, file)
    file in get_program_files(program, way) && return "the program and its image"
    name = basename(file)
    contains(name, "LLVM") || contains(name, "julia-codegen") ? "LLVM and the compiler of Julia" : contains(name, "julia") ? "the runtime of Julia" : "other libraries and files"
end

"The bytes of each part of the folder that a person gets."
function measure_folder_parts(program::JuliaProgram, way::Symbol)
    parts = Dict(name => 0.0 for name in ("the program and its image", "LLVM and the compiler of Julia", "the runtime of Julia", "other libraries and files"))
    for (path, _, names) in walkdir(get_bundle_folder(program, way)), name in names
        file = joinpath(path, name)
        islink(file) || (parts[name_folder_part(program, way, file)] += filesize(file))
    end
    return sort!(collect(parts))
end

"The document and the picture of a form of the program, after 500 keys and after 1,000."
function read_work(command::Cmd, input::AbstractString; log)
    paths = [tempname(), tempname()]
    with_program(command, input; log) do live
        foreach(path -> (ask(live, "press 500"); println(live.requests, "write $path"); flush(live.requests); readline(live.process) == "written" || error("no result")), paths)
    end
    works = read.(paths, String)
    foreach(rm, paths)
    return works
end

read_work(command::Cmd, program::JuliaProgram) = read_work(command, get_input_file(program); log = get_log_file(program))

"""
The size of the folder without the compiler of Julia. A copy of the folder has no file of that compiler, and it must give the same document and the same
picture. Julia interprets a function that it can not compile, so the copy must also take a key in less than 1.5 times the time.
"""
function measure_folder_without_compiler(program::JuliaProgram, way::Symbol, label, work)
    name = "the folder without the compiler of Julia"
    bundle = get_bundle_folder(program, way)
    copied = "$bundle-without-compiler"
    rm(copied; recursive = true, force = true)
    run(`cp -al $bundle $copied`)
    for (path, _, files) in walkdir(copied), file in files
        name_folder_part(program, way, joinpath(path, file)) == "LLVM and the compiler of Julia" && rm(joinpath(path, file))
    end
    size = Float64(compute_folder_size(copied))
    executables = [joinpath(folder, relpath(get_executable(program, way), bundle)) for folder in (bundle, copied)]
    same = try read_work(`$(executables[2])`, program) == work catch; false end
    times = same ? [median(with_program(live -> ask_times(live, "times 1000"), `$executable`, get_input_file(program); log = get_log_file(program))) for executable in executables] : Float64[]
    rm(copied; recursive = true)
    same || return TableRow[TextRow("Size", name, label, "the run needs the compiler")]
    times[2] < 1.5 * times[1] || return TableRow[TextRow("Size", name, label, "a key press is $(round(times[2] / times[1]; digits = 1)) times slower without it")]
    return TableRow[MeasuredRow("Size", name, "bytes", label, [size])]
end

"The rows of the size for one way to an executable. The archive is the one of a release: `tar` with `xz -6`."
function measure_size(program::JuliaProgram, way::Symbol, label, work)
    bundle, files = get_bundle_folder(program, way), get_program_files(program, way)
    # A run keeps machine code in this folder. A person does not get it.
    rm(joinpath(bundle, "share", "julia", "cache"); recursive = true, force = true)
    archive = tempname() * ".tar.xz"
    run(pipeline(`tar -c -C $(dirname(bundle)) $(basename(bundle))`, `xz -6 -T4 -c`, archive))
    parts = read_code_parts(bundle)
    rows = TableRow[MeasuredRow("Size", name, "bytes", label, [Float64(value)]) for (name, value) in [
        "the executable, with its image" => sum(filesize, files),
        "the executable without the names for a debugger" => compute_stripped_size(files), "the folder that a person gets" => compute_folder_size(bundle),
        "the archive" => filesize(archive), "machine code in the folder" => parts.code, "data in the folder" => parts.data,
        "names in the folder" => parts.names, ("the folder: $name" => size for (name, size) in measure_folder_parts(program, way))...,
        "the fonts that the program reads, beside the folder" => sum(name -> filesize(joinpath(program.source, "asset", "font", name)), FONT_FILES)]]
    rm(archive)
    return append!(rows, measure_folder_without_compiler(program, way, label, work))
end

"The rows of the start of a program. `folder` has the files that a start from the disk reads again."
function measure_start(command::Cmd, input, label, counts; folder = nothing, log)
    to_line, to_picture, first_key = Float64[], Float64[], Float64[]
    for _ in 1:counts.starts
        with_program(command, input; log) do program
            push!(to_line, program.seconds_to_line)
            push!(to_picture, program.seconds_to_picture)
            push!(first_key, ask_times(program, "times 1")[1])
        end
    end
    short = run_counted(wrap_command(command, `$(command.exec) "" "" /dev/null`); cores = 1, log)
    rows = TableRow[MeasuredRow("Start", "to the first line of the program", "s", label, to_line),
        MeasuredRow("Start", "to the first line of the program and its end, instructions", "instructions", label, [short.instructions]),
        MeasuredRow("Start", "to the first picture, files in the memory", "s", label, to_picture)]
    if folder !== nothing
        cold = map(1:min(counts.starts, 10)) do _
            forget_files(folder)
            with_program(program -> program.seconds_to_picture, command, input; log)
        end
        push!(rows, MeasuredRow("Start", "to the first picture, files on the disk", "s", label, cold))
    end
    return push!(rows, MeasuredRow("Start", "the first key press after the start", "s", label, first_key))
end

"The slowest value of each block of `count` values."
compute_slowest(times, count) = [maximum(block) for block in Iterators.partition(times, count)]

"The keys of the file `input`, as their lines."
read_key_lines(input) = (lines = readlines(input); lines[findfirst(==("keys"), lines)+1:end])

"The rows of the memory of the run, and of the processor time without input. A computer with other work gives the same numbers."
function measure_memory(command::Cmd, input, label, counts; log)
    key_count = length(read_key_lines(input))
    memory = Dict(name => Float64[] for name in ["own first", "all first", "own 1000", "all 1000", "own long", "all long", "largest", "made"])
    for _ in 1:counts.memory_runs
        with_program(command, input; log) do program
            process_id = getpid(program.process)
            note(name) = (found = read_process_memory(process_id); push!(memory["own $name"], found.own); push!(memory["all $name"], found.all))
            note("first")
            ask(program, "press $key_count")
            note("1000")
            before = parse(Float64, ask(program, "facts")[1])
            ask(program, "press $key_count")
            push!(memory["made"], (parse(Float64, ask(program, "facts")[1]) - before) / key_count)
            ask(program, "press $(counts.long_keys)")
            note("long")
            push!(memory["largest"], read_largest_memory(process_id))
        end
    end
    idle = with_program(command, input; log) do program
        process_id = getpid(program.process)
        ask(program, "press 1000")
        before = read_processor_seconds(process_id)
        sleep(counts.idle_seconds)
        read_processor_seconds(process_id) - before
    end
    row(name, values) = MeasuredRow("Memory of the run", name, "bytes", label, values)
    long_name = "after $(counts.long_keys ÷ 1000),000 keys"
    return TableRow[row("after the first picture, alone", memory["own first"]), row("after the first picture, all", memory["all first"]),
        row("after 1,000 keys, alone", memory["own 1000"]), row("after 1,000 keys, all", memory["all 1000"]),
        row("$long_name, alone", memory["own long"]), row("$long_name, all", memory["all long"]),
        row("the largest memory", memory["largest"]), row("new values of one key press", memory["made"]),
        MeasuredRow("Speed", "no input for $(counts.idle_seconds) s, processor time", "s", label, [idle])]
end

"""
The rows of the speed. The first 1,000 keys of each process do not count.

A key and a draw end with a walk that reads each cell of the picture, because a cell computes only when something reads it. A second walk has nothing to
compute, so its time is the cost of the walk alone. The rows "without the walk" take the middle walk of ten from each of the ten keys before them.
The second walk has warmer caches than the first one, so these rows are a little too large.

The instructions of a walk depend on the picture, and each key changes it. So the count has one more walk directly behind each key, and a second run has two. The
difference of the two runs is the work of one walk of each picture. The addresses of a process change its instructions by some percent, so `setarch -R` gives each
run the same addresses.
"""
function measure_speed(command::Cmd, input, label, counts; log)
    keys = read_key_lines(input)
    typed, moved, all_keys, draws, walks, own_keys, own_draws = [Float64[] for _ in 1:7]
    for _ in 1:counts.runs
        with_program(command, input; log) do program
            ask(program, "press $(length(keys))")
            times = ask_times(program, "times $(length(keys))")
            append!(all_keys, times)
            append!(typed, times[startswith.(keys, "press ")])
            append!(moved, times[in.(keys, Ref(("down left", "down right")))])
            append!(draws, ask_times(program, "draw 100"))
            for _ in 1:length(keys)÷10
                times, walk = ask_times(program, "times 10"), ask_times(program, "walk 10")
                append!(walks, walk)
                append!(own_keys, times .- median(walk))
            end
            for _ in 1:10
                times, walk = ask_times(program, "draw 10"), ask_times(program, "walk 10")
                append!(own_draws, times .- median(walk))
            end
        end
    end
    requests = tempname()
    count_work(lines) = (write(requests, "press 1000\n", lines, "stop\n"); run_counted(wrap_command(command, `setarch -R $(command.exec) $input $requests /dev/null`); cores = 1, log))
    few, many = count_work("press 0\n"), count_work("press 10000\n")
    one_walk, two_walks = count_work("press 1\nwalk 1\n"^1000), count_work("press 1\nwalk 1\nwalk 1\n"^1000)
    walks_of_keys = two_walks.instructions - one_walk.instructions
    rm(requests)
    row(name, unit, values) = MeasuredRow("Speed", name, unit, label, values)
    return TableRow[row("one key press, the middle one", "s", all_keys),
        row("one key press, the slowest one of 100", "s", compute_slowest(all_keys, 100)),
        row("one key press, the slowest one of 1,000", "s", compute_slowest(all_keys, 1000)),
        row("one typed character", "s", typed), row("one move of the caret", "s", moved),
        TextRow("Speed", "one click", label, "only program W"), TextRow("Speed", "one turn of the wheel", label, "only program W"),
        row("one full draw", "s", draws),
        row("one walk through the picture, nothing to compute", "s", walks),
        row("one key press without the walk", "s", own_keys), row("one full draw without the walk", "s", own_draws),
        row("1,000 keys, processor time", "s", [(many.processor_seconds - few.processor_seconds) / 10]),
        row("1,000 keys, instructions", "instructions", [(many.instructions - few.instructions) / 10]),
        row("1,000 keys without the walks, instructions", "instructions", [one_walk.instructions - few.instructions - 2 * walks_of_keys])]
end

"The code that counts the source of the program: its packages outside of the standard library, its files, their lines, and its methods."
const SOURCE_COUNT_CODE = """
    using $PROGRAM_NAME
    outside = filter(package -> !startswith(something(pathof(package), Sys.STDLIB), Sys.STDLIB), collect(values(Base.loaded_modules)))
    counted = filter(package -> !(nameof(package) in (:PrecompileTools, :Preferences)), outside)
    methods = Set{Method}()
    Base.visit(method -> (Base.moduleroot(method.module) in counted && push!(methods, method); nothing), Core.methodtable)
    files = filter(isfile, unique(string(method.file) for method in methods))
    println(length(outside), " ", length(files), " ", sum(countlines, files), " ", length(methods))
    """

"The rows that say how much source the compile from nothing takes. The two packages of Julia for the compile ahead count only as packages."
function measure_source(program::JuliaProgram, label)
    counts = parse.(Float64, split(readchomp(make_julia_command(program, `-e $SOURCE_COUNT_CODE`))))
    return TableRow[MeasuredRow("Compile", "the source: $name", "", label, [count]) for (name, count) in zip(["packages", "files", "lines", "methods"], counts)]
end

"The sizes of the smallest program, in each way to an executable. A way that Julia refuses gets a row with the reason."
function measure_small_sizes(program::JuliaProgram, tools::JuliaTools, ways, cores)
    empty_depot!(program)
    write_small_package!(program)
    rows = TableRow[]
    for (way, name) in ways
        label = "the smallest program, $name"
        rm(joinpath(program.folder, "build-$way.txt"); force = true)
        used = try build_executable(program, tools, way; cores) catch failed
            failed isa FailedCommand || rethrow()
            rm(get_bundle_folder(program, way); recursive = true, force = true)
            push!(rows, TextRow("The smallest program", "the executable, with its image", label, describe_failure(failed)))
            continue
        end
        row(name, unit, value) = MeasuredRow("The smallest program", name, unit, label, [Float64(value)])
        append!(rows, [row("the executable, with its image", "bytes", sum(filesize, get_program_files(program, way))),
            row("the folder that a person gets", "bytes", compute_folder_size(get_bundle_folder(program, way))),
            row("its instructions", "instructions", run_counted(`$(get_executable(program, way))`; cores = 1, log = get_log_file(program)).instructions),
            row("the build, instructions", "instructions", used.instructions), row("the build, largest memory", "bytes", used.memory)])
    end
    return rows
end

"The time of the smallest program from its start to its end, for each executable that is there."
measure_small_starts(program::JuliaProgram, ways, counts) = TableRow[MeasuredRow("The smallest program", "from its start to its end", "s", "the smallest program, $name", map(1:counts.starts) do _
        start = time_ns()
        readchomp(`$(get_executable(program, way))`) == "started" || error("the smallest program printed another line")
        (time_ns() - start) / 1e9
    end) for (way, name) in ways if isfile(get_executable(program, way))]

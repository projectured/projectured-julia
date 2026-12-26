# The cycle of an agent in Julia: a new place for the work, a change that comes with one mistake, its repair, three small rounds, and all tests at the end.

"""
A change that an agent makes, as steps of the original sources. The folder `cycle/<name>` has one patch for each step. The first one takes a real commit of the
editor back, so the work can start before it. The next ones give the commit with one mistake, its repair, and three rounds of about 10 lines. `tests` has the
names of the tests that reach the changed methods.
"""
struct CycleChange
    name::String
    patches::Vector{String}
    tests::Vector{String}
end

const CYCLE_STEPS = ["the change with one mistake, until its error is there", "the repaired change, until the tests that reach it have a result",
    "the first round of about 10 lines", "the second round", "the third round"]

function read_cycle_change(name::AbstractString)
    folder = joinpath(@__DIR__, "cycle", name)
    patches = [joinpath(folder, "step-$number.patch") for number in 0:length(CYCLE_STEPS)]
    return CycleChange(name, patches, readlines(joinpath(folder, "tests.txt")))
end

"Put a patch of the sources into the checkout of a place."
apply_patch(checkout::AbstractString, patch::AbstractString) = run(pipeline(`patch --directory=$checkout --strip=1 --silent --input=$patch`; stdout = devnull))

"""
Put the state behind the step `number` of the change into the folder of a place. The original packages take the patch. The converted text of each state stands
in a folder beside the one of the state before all changes, as `selection-1`.
"""
function apply_step!(program::JuliaProgram, folder::AbstractString, change::CycleChange, number::Integer)
    program.text === nothing && return apply_patch(joinpath(folder, "checkout"), change.patches[number+1])
    package = joinpath(folder, "package")
    write_module!(package, write_text_parts!(package, joinpath(dirname(program.text), "$(change.name)-$number")))
    return nothing
end

"""
The place of an agent: its own copy of the sources, of the package and of the compiled files. A compiled file is valid only at the path where Julia made it. So
each process of the place sees the place at the path of the program, and the compiled files of the program are valid there. The copy of a compiled file is a
hard link, so it needs no disk before a compile makes a new one.
"""
struct AgentPlace
    program::JuliaProgram
    folder::String
end

"Make the place, and give the seconds that it took."
function make_place(program::JuliaProgram, folder::AbstractString)
    rm(folder; recursive = true, force = true)
    start = time_ns()
    mkpath(folder)
    foreach(name -> ispath(joinpath(program.folder, name)) && run(`cp --archive $(joinpath(program.folder, name)) $folder`), ["checkout", "package"])
    run(`cp --archive --link $(joinpath(program.folder, "depot")) $folder`)
    return AgentPlace(program, folder), (time_ns() - start) / 1e9
end

"The bytes of the place that no other place shares: each file with one link."
compute_place_size(place::AgentPlace) = sum(filesize(joinpath(path, file)) for (path, _, files) in walkdir(place.folder) for file in files
    if !islink(joinpath(path, file)) && stat(joinpath(path, file)).nlink == 1; init = 0)

"""
Run the tests `chosen`, or all tests, in a new process of the place. A mistake can stop the compile of the package before a test runs, because its compile
ahead runs the program. The agent then reads the error of the compile.
"""
function run_place_tests(place::AgentPlace, cores::Integer, chosen = String[])
    path = tempname()
    command = make_julia_command(place.program, `-e $TESTS_CODE -- $path 1 $chosen`)
    inside = wrap_command(command, `bwrap --dev-bind / / --bind $(place.folder) $(place.program.folder) $(command.exec)`)
    log = joinpath(place.folder, "log.txt")
    write(log, "")
    used = try run_counted(inside; cores, log) catch failed
        failed isa FailedCommand || rethrow()
        found = findfirst(startswith("ERROR: "), readlines(log))
        return (; failed.used, passed = 0, faults = [found === nothing ? "no error in $log" : "the compile stops: " * readlines(log)[found]])
    end
    lines = readlines(path)
    rm(path)
    return (; used, passed = parse(Int, lines[2]), faults = lines[3:end])
end

"What one cycle used: the seconds and the processor seconds of each part, the largest memory of its processes, and the bytes of its place."
struct CycleCounts
    parts::Vector{Pair{String, Float64}}
    processor_parts::Vector{Pair{String, Float64}}
    memory::Float64
    disk::Float64
    fault::String
end

"""
Do the cycle of one agent. Only the first step has a fault: the mistake of the change. All other steps pass.
"""
function run_cycle(program::JuliaProgram, change::CycleChange, folder::AbstractString, cores::Integer)
    place, seconds = make_place(program, folder)
    parts, processor_parts, memory, fault = ["a new place for the work" => seconds], ["a new place for the work" => seconds], 0.0, ""
    keep!(name, used) = (push!(parts, name => used.seconds); push!(processor_parts, name => used.processor_seconds); memory = max(memory, used.memory))
    for (number, name) in enumerate(CYCLE_STEPS)
        apply_step!(program, folder, change, number)
        answer = run_place_tests(place, cores, change.tests)
        isempty(answer.faults) == (number > 1) || error("the step `$name` of the change $(change.name) gives the faults $(answer.faults)")
        number == 1 && (fault = first(answer.faults))
        keep!(name, answer.used)
    end
    answer = run_place_tests(place, cores)
    isempty(answer.faults) || error("a test fails at the end of the change $(change.name): $(answer.faults)")
    keep!("before the land, until every test has a known result", answer.used)
    return CycleCounts(parts, processor_parts, memory, compute_place_size(place), fault)
end

"The rows of one cycle. The first one is the sum."
function make_cycle_rows(counts::CycleCounts, name::AbstractString, label::AbstractString, cores::Integer)
    group = "The cycle of an agent: $name, $(describe_cores(cores))"
    rows = TableRow[MeasuredRow(group, "the whole cycle, time", "s", label, [sum(last, counts.parts)]),
        MeasuredRow(group, "the whole cycle, processor time", "s", label, [sum(last, counts.processor_parts)])]
    foreach(part -> push!(rows, MeasuredRow(group, "$(part[1]), time", "s", label, [part[2]])), counts.parts)
    return append!(rows, [MeasuredRow(group, "the largest memory of all processes", "bytes", label, [counts.memory]),
        MeasuredRow(group, "the disk of the place at the end", "bytes", label, [counts.disk]), TextRow(group, "the error that the agent reads", label, counts.fault)])
end

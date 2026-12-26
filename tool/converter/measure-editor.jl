# Measures the JSON editor without a window, the program "key press", in Julia. The plan is
# plan/pending/the-same-json-editor-is-measured-in-giulia-and-in-julia.md.
#
#     julia --startup-file=no tool/converter/measure-editor.jl <folder> [<option>...]
#
# <folder> gets the packages, the depots, the executables, a file with the numbers of each part, all numbers in `rows.tsv`, and the table in `table.md`.
# The command measures the Julia that runs it, so another version of Julia needs only another start and another folder.
#
# --part=counts       the sizes, the memory of the run, the source, and the processor time without input. Other work on the computer does not change
#                     them. This part builds the executables, so it runs first.
# --part=times        all other rows. The job of this part needs all threads of its cores: `lscpu -e` shows which processors share a core. The groups
#                     OneCore and Run need 2 cores, and the others need the number of `--cores`. Other jobs on other cores can run.
#                     Without `--part`, both parts run.
# --groups=<names>    some groups of the times, as `Compile,Tests`. The table has the rows of all groups that ran in the folder.
#                     Compile: the package on many processors and in an open session. OneCore: the package and the executables on one processor.
#                     Build: the executables on many processors. Tests: the tests of the text. Run: the start and the keys.
# --text=<folder>     the converted text of the editor: `program.gl` for both languages, `head.jl` and `tail.jl` only for Julia, and `only-giulia.gl` only
#                     for Giulia. The command then measures it, and the original packages as the control. The control has only the rows that show if
#                     the converted text is slower: the compile from nothing, the package, and the first way to an executable.
# --program=<name>    only `converted` or only `original`, with all rows. Nothing then compares the work of the two programs.
# --ways=<names>      some of the ways to an executable: builder, stripped, juliac, trim
# --cores=<number>    the processors of a compile on many of them. Without it, 8.
# --quick             one run for most numbers, to test the command. Its numbers are no result.
# --no-session        no open session with Revise
# --compare=<file>    the `rows.tsv` of another run. The command then names each number that does not agree with it.
#
# The command runs from a commit, because it copies the packages from git. It writes no number when two forms of the program give another
# document or another picture. It needs `perf`, `size`, `taskset`, `strip` and `xz`.

foreach(name -> include(joinpath(@__DIR__, "measure", name)),
    ["ProcessMeasure.jl", "JuliaPackage.jl", "JuliaExecutable.jl", "MeasureTable.jl", "MeasureRows.jl", "JuliaTests.jl", "JuliaEdits.jl"])
using SHA: sha256

const SOURCE = normpath(joinpath(@__DIR__, "..", ".."))
const COMMIT = readchomp(`git -C $SOURCE rev-parse --short HEAD`)
"What the command reads from the repository. Another commit with the same state of these files gives the same numbers."
const READ_PATHS = ["package", "source", "asset/font", "tool/converter/measure", "tool/converter/measure-editor.jl", "tool/converter/rule/EditorKeyPress.jl", "tool/converter/rule/EditorMeasure.jl"]
const SOURCE_STATE = bytes2hex(sha256(read(`git -C $SOURCE ls-tree HEAD $READ_PATHS`)))

function read_option(name, default)
    found = findlast(startswith("--$name="), ARGS)
    return found === nothing ? default : String(ARGS[found][length(name)+4:end])
end

compute_hash(file) = bytes2hex(sha256(read(file)))

"Write which files both languages compile, and what only one of them has."
function describe_text(stream::IO, folder)
    describe(file) = string("`", basename(file), "`, ", countlines(file), " lines, ", filesize(file), " bytes, hash ", first(compute_hash(file), 16))
    println(stream, "- Both languages compile the converted text: ", describe(get_text_file(folder)), ".")
    println(stream, "- Only Julia has ", join([describe(file) for file in [joinpath(folder, "head.jl"), joinpath(folder, "tail.jl"), joinpath(@__DIR__, "measure", "JuliaSupport.jl")]], "; "),
        ". The first two have: ", join(["`$line`" for name in ["head.jl", "tail.jl"] for line in eachline(joinpath(folder, name)) if !isempty(line)], ", "), ".")
    support = joinpath(folder, "only-giulia.gl")
    names = sort!(unique(String(found[1]) for found in eachmatch(r"^function ([^\s({]+)"m, read(support, String))))
    println(stream, "- Only Giulia has ", describe(support), ". Julia has these functions itself: ", join(["`$name`" for name in names], ", "), ".")
    return nothing
end

"Build each way to an executable one time. Give a row for each way that Julia refuses, with its first error."
function build_executables(program, tools, ways, label, work, cores)
    rows = TableRow[]
    for (way, name) in ways
        rm(joinpath(program.folder, "build-$way.txt"); force = true)
        try
            build_executable(program, tools, way; cores)
        catch failed
            failed isa FailedCommand || rethrow()
            rm(get_bundle_folder(program, way); recursive = true, force = true)
            push!(rows, MissingRow("Compile", "the executable from nothing", "$label, $name", describe_failure(failed)))
            continue
        end
        read_work(`$(get_executable(program, way))`, program) == work || error("the executable of $name gives another document or another picture")
    end
    return rows
end

"The ways to an executable whose build has a time. The build without metadata does the same work as the plain one, so it has only a size and a speed."
const TIMED_WAYS = [:builder, :juliac]

"""
The rows of the builds of an executable on many processors. The package builder first makes a base image of Julia and keeps it. It depends on the version of
Julia and not on the program, so a build with this image has a row of its own, and the control and the edits have only that one. `juliac` keeps nothing.
"""
function measure_builds(program, tools, ways, label, edits, counts, cores)
    rows = TableRow[]
    for (way, name) in ways
        way in TIMED_WAYS || continue
        way_label = "$label, $name"
        isempty(edits) && way === :builder || append!(rows, measure_new_builds(program, tools, way, way_label, counts.builds, cores))
        way === :builder && append!(rows, measure_new_builds(program, tools, way, way_label, counts.builds, cores; keeps_base = true))
        isempty(edits) && continue
        kept = get_bundle_folder(program, way) * "-without-edit"
        mv(get_bundle_folder(program, way), kept; force = true)
        found = map(number -> with_edit(() -> build_executable(program, tools, way; cores), first(edits), 5000 + number), 1:counts.builds)
        append!(rows, make_count_rows("Compile", "the executable after an edit of one small function, $(describe_cores(cores))", way_label, found))
        mv(kept, get_bundle_folder(program, way); force = true)
    end
    return rows
end

"The rows of `count` builds of an executable from nothing, or with the base image of Julia."
function measure_new_builds(program, tools, way, way_label, count, cores; keeps_base = false)
    found = map(1:count) do _
        empty_depot!(program; keeps_base)
        build_executable(program, tools, way; cores)
    end
    return make_count_rows("Compile", "the executable from nothing, $(keeps_base ? "the base image of Julia is there, " : "")$(describe_cores(cores))", way_label, found)
end

"The rows of one program that other work on the computer does not change. It leaves the executables in the folder of the program."
function measure_counts(program, tools, label, work, options)
    (; counts, ways, cores) = options
    package_label, input, log = "$label, package", get_input_file(program), get_log_file(program)
    rows = measure_source(program, package_label)
    push!(rows, MeasuredRow("Size", "the disk of the development: the depot of the program", "bytes", package_label, [Float64(compute_folder_size(joinpath(program.folder, "depot")))]))
    append!(rows, measure_memory(make_package_command(program), input, package_label, counts; log))
    append!(rows, build_executables(program, tools, ways, label, work, cores))
    for (way, name) in ways
        isfile(get_executable(program, way)) || continue
        append!(rows, measure_size(program, way, "$label, $name", work))
        append!(rows, measure_memory(`$(get_executable(program, way))`, input, "$label, $name", counts; log))
        report(label, ", ", name, ": the counts are there")
    end
    return rows
end

const TIME_GROUPS = ["Compile", "OneCore", "Build", "Tests", "Run"]

"The rows of one program in one group of the times. The program is compiled before and after."
function measure_times(program, tools, label, edits, group, options)
    (; counts, ways, cores, is_control) = options
    package_label, input, log = "$label, package", get_input_file(program), get_log_file(program)
    rows = TableRow[]
    if group == "Compile"
        append!(rows, measure_compile(program, edits, package_label, counts, cores))
        is_control || append!(rows, measure_left_compile(program, package_label))
        options.has_session && append!(rows, measure_session(program, tools, edits, package_label, counts))
    elseif group == "OneCore" && !is_control
        # One edit is enough to show how much of the work runs beside each other. A build needs long, so it runs one time.
        append!(rows, measure_compile(program, first(edits, 1), package_label, counts, 1))
        foreach(((way, name),) -> way in TIMED_WAYS && append!(rows, measure_new_builds(program, tools, way, "$label, $name", 1, 1)), ways)
    elseif group == "Build"
        append!(rows, measure_builds(program, tools, ways, label, edits, counts, cores))
    elseif group == "Tests"
        append!(rows, program.text === nothing ? TableRow[MissingRow("Tests", "the tests that pass", package_label, "the packages do not have these tests")] :
            measure_tests(program, tools, edits, package_label, counts, cores; options.has_session))
    elseif group == "Run"
        commands = Any[(package_label, make_package_command(program), nothing)]
        foreach(((way, name),) -> push!(commands, ("$label, $name", `$(get_executable(program, way))`, get_bundle_folder(program, way))), ways)
        for (name, command, folder) in filter(((name, command, folder),) -> folder === nothing || isfile(only(command.exec)), commands)
            folder === nothing || push!(rows, measure_executable_compile(command, input, name; log))
            append!(rows, measure_start(command, input, name, counts; folder, log))
            append!(rows, measure_speed(command, input, name, counts; log))
            append!(rows, measure_longest_stop(command, input, name))
        end
    end
    compile_package(program; cores)
    report(label, ": the group ", group, " is measured")
    return rows
end

report(words...) = (println(words..., ", after ", round(Int, (time_ns() - STARTED) / 60e9), " minutes"); flush(stdout))

"""
Measure the parts and the groups of `options` for one program, and give its work. `add!(name, action)` keeps the rows that `action` gives in the file of
the part `name`. A program that does another work than `expected_work` ends the command.
"""
function measure_program(add!, program, tools, label, expected_work, options)
    empty_depot!(program; keeps_base = options.part == "times")
    write_package!(program)
    compile_package(program; options.cores)
    work = read_work(make_package_command(program), program)
    expected_work === nothing || work == expected_work || error("the converted text and the original packages give another document or another picture")
    report(label, ": the package runs")
    if options.part != "times"
        foreach(way -> rm(get_bundle_folder(program, way); recursive = true, force = true), first.(EXECUTABLE_WAYS))
        add!(() -> measure_counts(program, tools, label, work, options), "counts")
    end
    options.part == "counts" && return work
    edits = options.is_control ? SourceEdit[] : make_edits(program)
    foreach(group -> add!(() -> measure_times(program, tools, label, edits, group, options), group), options.groups)
    return work
end

const STARTED = time_ns()

"The file with the rows of a part. Its first line has the minutes of the part, and the load of the computer before and after it."
get_part_file(folder, name) = joinpath(folder, "rows-$name.tsv")

function main()
    folder = abspath(first(filter(!startswith("--"), ARGS)))
    mkpath(folder)
    isempty(read(`git -C $SOURCE status --porcelain $READ_PATHS`, String)) || error("the checkout has changes without a commit")
    options = (counts = "--quick" in ARGS ? QUICK_COUNTS : FULL_COUNTS, groups = String.(split(read_option("groups", join(TIME_GROUPS, ",")), ",")),
        ways = filter(pair -> string(pair[1]) in split(read_option("ways", "builder,stripped,juliac,trim"), ","), EXECUTABLE_WAYS),
        cores = parse(Int, read_option("cores", "8")), has_session = !("--no-session" in ARGS), is_control = false, part = read_option("part", "all"))
    options.part in ("all", "counts", "times") && issubset(options.groups, TIME_GROUPS) || error("no part or no group of the command has this name")
    # The program and its measure need one core each in the groups OneCore and Run.
    needed = issubset(options.groups, ["OneCore", "Run"]) ? 2 : options.cores
    options.part == "counts" || "--quick" in ARGS || length(find_own_processors()[1]) >= needed ||
        error("these times need $needed cores with all their threads, so that no other job can use them")
    text, only_one = read_option("text", nothing), read_option("program", nothing)
    texts = Any["original" => nothing]
    text === nothing || push!(texts, "converted" => abspath(text))
    only_one === nothing || filter!(((name, _),) -> name == only_one, texts)
    # The numbers and the executables of a folder belong to one state of the source and to one Julia.
    state_file, state = joinpath(folder, "state.txt"), join([SOURCE_STATE, VERSION, "--quick" in ARGS, text === nothing ? "" : compute_hash(get_text_file(text))], ' ')
    if options.part == "times"
        isfile(state_file) && read(state_file, String) == state || error("run the command with `--part=counts` first: $folder has no executables of this source")
    else
        foreach(name -> rm(get_part_file(folder, name); force = true), ["counts"; TIME_GROUPS])
        write(state_file, state)
    end
    tools = JuliaTools(joinpath(folder, "tools"), SOURCE)
    prepare_tools!(tools)
    parts = Dict{String, Any}()
    function add!(action, name)
        start, load = time_ns(), Sys.loadavg()[1]
        rows = action()
        part = get!(() -> (rows = TableRow[], minutes = Ref(0.0), loads = Float64[]), parts, name)
        append!(part.rows, rows)
        part.minutes[] += (time_ns() - start) / 60e9
        append!(part.loads, [load, Sys.loadavg()[1]])
        write_rows(get_part_file(folder, name), part.rows, "$name: $(round(part.minutes[]; digits = 1)) minutes, the load was $(join(round.(part.loads; digits = 1), ", "))")
        return nothing
    end
    expected_work = nothing
    # The control runs first, so a converted text that does other work ends the command before its long measures.
    for (name, text) in texts
        program = JuliaProgram(joinpath(folder, name), SOURCE, text)
        mkpath(program.folder)
        write(get_log_file(program), "")
        is_control = name == "original" && length(texts) > 1
        expected_work = measure_program(add!, program, tools, name, expected_work, is_control ? merge(options, (; is_control, ways = first(options.ways, 1), has_session = false)) : options)
    end
    small = JuliaProgram(joinpath(folder, "small"), SOURCE, nothing)
    mkpath(small.folder)
    write(get_log_file(small), "")
    options.part == "times" || add!(() -> measure_small_sizes(small, tools, options.ways, options.cores), "counts")
    options.part == "counts" || !("Run" in options.groups) || add!(() -> measure_small_starts(small, options.ways, options.counts), "Run")
    part_files = filter(isfile, [get_part_file(folder, name) for name in ["counts"; TIME_GROUPS]])
    rows = reduce(vcat, read_rows.(part_files))
    write_rows(joinpath(folder, "rows.tsv"), rows, "all parts")
    write_table_file(joinpath(folder, "table.md"), rows, text, [readline(file)[3:end] for file in part_files], length(texts) > 1)
    println("wrote ", joinpath(folder, "table.md"))
    other = read_option("compare", nothing)
    if other !== nothing
        differences = find_differences(read_rows(other), rows)
        foreach(println, differences)
        println(length(differences), " numbers do not agree with the other run")
    end
    return nothing
end

"Write the table. `runs` has a line for each part that ran. The control has a table of its own."
function write_table_file(path, rows, text, runs, has_control)
    labels = unique(row.program for row in rows)
    controls = has_control ? filter(startswith("original"), labels) : String[]
    open(path, "w") do stream
        println(stream, "# The program \"key press\" in Julia\n")
        println(stream, "- Julia: ", VERSION, ", commit ", Base.GIT_VERSION_INFO.commit_short, ", LLVM ", Base.libllvm_version, ". ", occursin("beta", string(VERSION)) ? "It is not the official build." : "")
        println(stream, "- The program: ", COMMIT)
        text === nothing || describe_text(stream, text)
        println(stream, "- The processor: ", Sys.cpu_info()[1].model, ", ", Sys.CPU_THREADS, " hardware threads, with the code for this processor.")
        foreach(run -> println(stream, "- The part ", run, "."), runs)
        "--quick" in ARGS && println(stream, "- This is a quick run. Its numbers are no result.")
        write_table(stream, rows, setdiff(labels, controls))
        isempty(controls) || println(stream, "\n# The control: the original packages of the editor")
        write_table(stream, rows, controls)
    end
    return nothing
end

main()

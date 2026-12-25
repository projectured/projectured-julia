# Measures the JSON editor without a window, the program "key press", in Julia. The plan is
# plan/pending/the-same-json-editor-is-measured-in-giulia-and-in-julia.md.
#
#     julia --startup-file=no tool/converter/measure-editor.jl <folder> [<option>...]
#
# <folder> gets the packages, the depots, the executables, the numbers in `rows.tsv` and the table in `table.md`. It can be a new one.
#
# --text=<folder>     the converted text of the editor: `program.gl` for both languages, `head.jl` and `tail.jl` only for Julia, and `only-giulia.gl` only
#                     for Giulia. The command then measures it, and the original packages as the control. The control has only the rows that show if
#                     the converted text is slower: the compile from nothing, the package, and the first way to an executable.
# --program=<name>    only `converted` or only `original`, with all rows. Nothing then compares the work of the two programs.
# --part=<name>       `counts` for the sizes, the memory, the source and the processor time without input. Other work on the computer does not change them.
#                     `times` for all other rows. They need a quiet computer, and the executables that `--part=counts` left in the folder. Its table has
#                     the rows of both parts.
# --quick             one run for most numbers, to test the command. Its numbers are no result.
# --groups=<names>    some of the groups Size, Compile, Start, Speed, Tests, Small, as `Size,Speed`. `Small` is a program that prints one line.
# --ways=<names>      some of the ways to an executable: builder, stripped, juliac, trim
# --cores=<numbers>   the processors of the compiles. Without it, `1,8`.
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

"The rows of the builds of an executable. The builds after an edit run first, so the last one leaves an executable without an edit."
function measure_builds(program, tools, ways, label, edits, counts, cores)
    rows = TableRow[]
    for (way, name) in ways
        way in TIMED_WAYS || continue
        way_label, most = "$label, $name", maximum(cores)
        if !isempty(edits)
            found = map(number -> with_edit(() -> build_executable(program, tools, way; cores = most), first(edits), 5000 + number), 1:counts.builds)
            append!(rows, make_count_rows("Compile", "the executable after an edit of one small function, $(describe_cores(most))", way_label, found))
        end
        for core_count in cores
            # A build on one processor needs long, so it runs one time.
            found = map(1:(core_count == most ? counts.builds : 1)) do _
                empty_depot!(program)
                build_executable(program, tools, way; cores = core_count)
            end
            append!(rows, make_count_rows("Compile", "the executable from nothing, $(describe_cores(core_count))", way_label, found))
        end
    end
    return rows
end

"The rows of one program that need no quiet computer. It leaves the executables in the folder of the program."
function measure_counts(program, tools, label, work, options)
    (; counts, groups, ways, cores) = options
    package_label, input, log = "$label, package", get_input_file(program), get_log_file(program)
    rows = TableRow[]
    if "Compile" in groups
        append!(rows, measure_source(program, package_label))
        push!(rows, MeasuredRow("Size", "the disk of the development: the depot of the program", "bytes", package_label, [Float64(compute_folder_size(joinpath(program.folder, "depot")))]))
    end
    "Speed" in groups && append!(rows, measure_memory(make_package_command(program), input, package_label, counts; log))
    append!(rows, build_executables(program, tools, ways, label, work, maximum(cores)))
    for (way, name) in ways
        isfile(get_executable(program, way)) || continue
        "Size" in groups && append!(rows, measure_size(program, way, "$label, $name", work))
        "Speed" in groups && append!(rows, measure_memory(`$(get_executable(program, way))`, input, "$label, $name", counts; log))
        println(label, ", ", name, ": the counts are there"); flush(stdout)
    end
    return rows
end

"The rows of one program that need a quiet computer."
function measure_times(program, tools, label, edits, options)
    (; counts, groups, ways, cores) = options
    package_label, input, log = "$label, package", get_input_file(program), get_log_file(program)
    rows = TableRow[]
    say(text) = (println(label, ": ", text, " after ", round(Int, (time_ns() - STARTED) / 60e9), " minutes"); flush(stdout))
    if "Compile" in groups
        append!(rows, measure_compile(program, edits, package_label, counts, maximum(cores)))
        # One processor shows how much of the work runs beside each other. One edit is enough for that.
        length(cores) == 1 || append!(rows, measure_compile(program, first(edits, 1), package_label, counts, minimum(cores)))
        isempty(edits) || append!(rows, measure_left_compile(program, package_label))
        options.has_session && append!(rows, measure_session(program, tools, edits, package_label, counts))
        say("the compiles are measured")
        append!(rows, measure_builds(program, tools, ways, label, edits, counts, cores))
        say("the builds are measured")
    end
    if "Tests" in groups
        append!(rows, program.text === nothing ? TableRow[MissingRow("Tests", "the tests that pass", package_label, "the packages do not have these tests")] :
            measure_tests(program, tools, edits, package_label, counts, maximum(cores); options.has_session))
        say("the tests are measured")
    end
    compile_package(program; cores = maximum(cores))
    commands = Any[(package_label, make_package_command(program), nothing)]
    foreach(((way, name),) -> push!(commands, ("$label, $name", `$(get_executable(program, way))`, get_bundle_folder(program, way))), ways)
    for (name, command, folder) in filter(((name, command, folder),) -> folder === nothing || isfile(only(command.exec)), commands)
        "Compile" in groups && folder !== nothing && push!(rows, measure_executable_compile(command, input, name; log))
        "Start" in groups && append!(rows, measure_start(command, input, name, counts; folder, log))
        if "Speed" in groups
            append!(rows, measure_speed(command, input, name, counts; log))
            append!(rows, measure_longest_stop(command, input, name))
        end
    end
    say("the starts and the keys are measured")
    return rows
end

"The rows of one program, and its work. A program that does another work than `expected_work` ends the command."
function measure_program(program, tools, label, expected_work, options)
    empty_depot!(program)
    write_package!(program)
    compile_package(program; cores = maximum(options.cores))
    work = read_work(make_package_command(program), program)
    expected_work === nothing || work == expected_work || error("the converted text and the original packages give another document or another picture")
    println(label, ": the package runs"); flush(stdout)
    # The executables belong to one state of the source.
    state_file, state = joinpath(program.folder, "state.txt"), string(COMMIT, " ", program.text === nothing ? "" : compute_hash(get_text_file(program.text)))
    rows = TableRow[]
    if options.part != "times"
        foreach(way -> rm(get_bundle_folder(program, way); recursive = true, force = true), first.(EXECUTABLE_WAYS))
        append!(rows, measure_counts(program, tools, label, work, options))
        write(state_file, state)
    end
    if options.part != "counts"
        isfile(state_file) && read(state_file, String) == state || error("run the command with `--part=counts` first: $(program.folder) has no executables of this source")
        append!(rows, measure_times(program, tools, label, options.is_control ? SourceEdit[] : make_edits(program), options))
    end
    return rows, work
end

const STARTED = time_ns()

function main()
    folder = abspath(first(filter(!startswith("--"), ARGS)))
    mkpath(folder)
    isempty(read(`git -C $SOURCE status --porcelain package source tool/converter asset/font`, String)) || error("the checkout has changes without a commit")
    options = (counts = "--quick" in ARGS ? QUICK_COUNTS : FULL_COUNTS, groups = split(read_option("groups", "Size,Compile,Start,Speed,Tests,Small"), ","),
        ways = filter(pair -> string(pair[1]) in split(read_option("ways", "builder,stripped,juliac,trim"), ","), EXECUTABLE_WAYS),
        cores = parse.(Int, split(read_option("cores", "1,8"), ",")), has_session = !("--no-session" in ARGS), is_control = false,
        part = read_option("part", "all"))
    options.part in ("all", "counts", "times") || error("no part of the command has the name $(options.part)")
    tools = JuliaTools(joinpath(folder, "tools"), SOURCE)
    prepare_tools!(tools)
    rows = TableRow[]
    text, only = read_option("text", nothing), read_option("program", nothing)
    texts = Any["original" => nothing]
    text === nothing || push!(texts, "converted" => abspath(text))
    only === nothing || filter!(((name, _),) -> name == only, texts)
    expected_work = nothing
    # The control runs first, so a converted text that does other work ends the command before its long measures.
    for (name, text) in texts
        program = JuliaProgram(joinpath(folder, name), SOURCE, text)
        mkpath(program.folder)
        write(get_log_file(program), "")
        is_control = name == "original" && length(texts) > 1
        found, work = measure_program(program, tools, name, expected_work, is_control ? merge(options, (; is_control, ways = first(options.ways, 1), cores = [maximum(options.cores)], has_session = false)) : options)
        append!(rows, found)
        expected_work = work
    end
    if "Small" in options.groups
        small = JuliaProgram(joinpath(folder, "small"), SOURCE, nothing)
        mkpath(small.folder)
        write(get_log_file(small), "")
        options.part == "times" || append!(rows, measure_small_sizes(small, tools, options.ways, maximum(options.cores)))
        options.part == "counts" || append!(rows, measure_small_starts(small, options.ways, options.counts))
        println("the smallest program is measured"); flush(stdout)
    end
    options.part == "times" && prepend!(rows, read_rows(joinpath(folder, "rows-counts.tsv")))
    write_rows(joinpath(folder, options.part == "counts" ? "rows-counts.tsv" : "rows.tsv"), rows)
    labels = unique(row.program for row in rows)
    open(joinpath(folder, "table.md"), "w") do stream
        println(stream, "# The program \"key press\" in Julia\n")
        println(stream, "- Julia: ", VERSION, ", commit ", Base.GIT_VERSION_INFO.commit_short, ", LLVM ", Base.libllvm_version, ". It is not the official build.")
        println(stream, "- The program: ", COMMIT)
        text === nothing || describe_text(stream, text)
        println(stream, "- The processor: ", Sys.cpu_info()[1].model, ", with the code for this processor.")
        println(stream, "- The load at the end: ", join(round.(Sys.loadavg(); digits = 1), ", "), " of ", Sys.CPU_THREADS, " hardware threads.")
        "--quick" in ARGS && println(stream, "- This is a quick run. Its numbers are no result.")
        controls = length(texts) > 1 ? filter(startswith("original"), labels) : String[]
        write_table(stream, rows, setdiff(labels, controls))
        isempty(controls) || println(stream, "\n# The control: the original packages of the editor")
        write_table(stream, rows, controls)
    end
    println("wrote ", joinpath(folder, "table.md"))
    other = read_option("compare", nothing)
    if other !== nothing
        differences = find_differences(read_rows(other), rows)
        foreach(println, differences)
        println(length(differences), " numbers do not agree with the other run")
    end
    return nothing
end

main()

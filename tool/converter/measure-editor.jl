# Measures the JSON editor without a window, the program "key press", in Julia. The plan is
# plan/pending/the-same-json-editor-is-measured-in-giulia-and-in-julia.md.
#
#     julia --startup-file=no tool/converter/measure-editor.jl <folder> [<option>...]
#
# <folder> gets the packages, the depots, the executables, the numbers in `rows.tsv` and the table in `table.md`. It can be a new one.
#
# --text=<file>       the converted text of the editor. The command then measures it, and the original packages as the control. The control has only the
#                     rows that show if the converted text is slower: the compile from nothing, the package, and the first way to an executable.
# --head=<file>       the file that Julia needs in front of the converted text
# --program=<name>    only `converted` or only `original`, with all rows. Nothing then compares the work of the two programs.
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

"Build each way to an executable, and give those that work, with what their builds used. A way that Julia refuses gets a row with its first error."
function build_executables(program, tools, ways, label, work, edits, counts, cores)
    rows, working = TableRow[], Symbol[]
    for (way, name) in ways, core_count in cores
        where_text, way_label = "$core_count core$(core_count == 1 ? "" : "s")", "$label, $name"
        rm(joinpath(program.folder, "build-$way.txt"); force = true)
        try
            # A build on one processor needs long, so it runs one time.
            found = map(1:(core_count == 1 ? 1 : counts.builds)) do _
                empty_depot!(program)
                build_executable(program, tools, way; cores = core_count)
            end
            append!(rows, make_count_rows("Compile", "the executable from nothing, $where_text", way_label, found))
            if core_count == maximum(cores) && !isempty(edits)
                found = map(number -> with_edit(() -> build_executable(program, tools, way; cores = core_count), first(edits), 5000 + number), 1:counts.builds)
                append!(rows, make_count_rows("Compile", "the executable after an edit of one small function, $where_text", way_label, found))
                build_executable(program, tools, way; cores = core_count)
            end
        catch failed
            failed isa FailedCommand || rethrow()
            push!(rows, MissingRow("Compile", "the executable from nothing, $where_text", way_label, describe_failure(failed)))
            break
        end
        way in working && continue
        read_work(`$(get_executable(program, way))`, program) == work || error("the executable of $name gives another document or another picture")
        push!(working, way)
    end
    return rows, working
end

"All rows of one program, and its work. A program that does another work than `expected_work` ends the command."
function measure_program(program, tools, label, expected_work, options)
    (; counts, groups, ways, cores, is_control) = options
    package_label = "$label, package"
    rows = TableRow[]
    empty_depot!(program)
    write_package!(program)
    edits = is_control ? SourceEdit[] : make_edits(program)
    compile_package(program; cores = maximum(cores))
    package = make_package_command(program)
    work = read_work(package, program)
    expected_work === nothing || work == expected_work || error("the converted text and the original packages give another document or another picture")
    println(label, ": the package runs"); flush(stdout)
    if "Compile" in groups
        append!(rows, measure_compile(program, edits, package_label, counts, first(cores)))
        length(cores) == 1 || append!(rows, measure_compile(program, edits, package_label, counts, last(cores)))
        is_control || append!(rows, measure_left_compile(program, package_label))
        append!(rows, measure_source(program, package_label))
        push!(rows, MeasuredRow("Size", "the disk of the development: the depot of the program", "bytes", package_label, [Float64(compute_folder_size(joinpath(program.folder, "depot")))]))
        options.has_session && append!(rows, measure_session(program, tools, edits, package_label, counts))
        println(label, ": the compiles are measured"); flush(stdout)
    end
    if "Tests" in groups
        append!(rows, program.text === nothing ? TableRow[MissingRow("Tests", "the tests that pass", package_label, "the packages do not have these tests")] :
            measure_tests(program, tools, edits, package_label, counts, maximum(cores); options.has_session))
        println(label, ": the tests are measured"); flush(stdout)
    end
    built, working = "Compile" in groups ? build_executables(program, tools, ways, label, work, edits, counts, cores) :
        build_executables(program, tools, ways, label, work, SourceEdit[], merge(counts, (builds = 1,)), maximum(cores))
    "Compile" in groups && append!(rows, built)
    forms = [(way, "$label, $name") for (way, name) in ways if way in working]
    println(label, ": the executables are built: ", join(last.(forms), "; ")); flush(stdout)
    if "Size" in groups
        foreach(((way, name),) -> append!(rows, measure_size(program, way, name, work)), forms)
    end
    commands = Any[(package_label, package, nothing)]
    foreach(((way, name),) -> push!(commands, (name, `$(get_executable(program, way))`, get_bundle_folder(program, way))), forms)
    compile_package(program; cores = maximum(cores))
    input, log = get_input_file(program), get_log_file(program)
    for (name, command, folder) in commands
        "Start" in groups && append!(rows, measure_start(command, input, name, counts; folder, log))
        if "Speed" in groups
            append!(rows, measure_run(command, input, name, counts; log))
            append!(rows, measure_longest_stop(command, input, name))
        end
        println(name, ": measured"); flush(stdout)
    end
    return rows, work
end

function main()
    folder = abspath(first(filter(!startswith("--"), ARGS)))
    mkpath(folder)
    isempty(read(`git -C $SOURCE status --porcelain package source tool/converter asset/font`, String)) || error("the checkout has changes without a commit")
    options = (counts = "--quick" in ARGS ? QUICK_COUNTS : FULL_COUNTS, groups = split(read_option("groups", "Size,Compile,Start,Speed,Tests,Small"), ","),
        ways = filter(pair -> string(pair[1]) in split(read_option("ways", "builder,stripped,juliac,trim"), ","), EXECUTABLE_WAYS),
        cores = parse.(Int, split(read_option("cores", "1,8"), ",")), has_session = !("--no-session" in ARGS), is_control = false)
    tools = JuliaTools(joinpath(folder, "tools"), SOURCE)
    prepare_tools!(tools)
    rows = TableRow[]
    text, only = read_option("text", nothing), read_option("program", nothing)
    texts = Any["original" => nothing]
    text === nothing || push!(texts, "converted" => (head = abspath(read_option("head", "")), program = abspath(text)))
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
        append!(rows, measure_small_program(small, tools, options.ways, options.counts, maximum(options.cores)))
        println("the smallest program is measured"); flush(stdout)
    end
    write_rows(joinpath(folder, "rows.tsv"), rows)
    labels = unique(row.program for row in rows)
    open(joinpath(folder, "table.md"), "w") do stream
        println(stream, "# The program \"key press\" in Julia\n")
        println(stream, "- Julia: ", VERSION, ", commit ", Base.GIT_VERSION_INFO.commit_short, ", LLVM ", Base.libllvm_version, ". It is not the official build.")
        println(stream, "- The program: ", COMMIT, text === nothing ? "" : ", the text has the hash " * bytes2hex(sha256(read(text)))[1:16])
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

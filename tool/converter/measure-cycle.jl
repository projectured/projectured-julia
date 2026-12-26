# Measures the cycle of an agent in Julia: one change of the program "key press", from the new place for the work until every test has a known result. The
# plan is plan/pending/the-same-json-editor-is-measured-in-giulia-and-in-julia.md.
#
#     julia --startup-file=no tool/converter/measure-cycle.jl <folder> --text=<folder> [<option>...]
#
# <folder> gets the program, its places, the rows in `rows.tsv` and the table in `table.md`. The program is the original packages of the editor with the
# tests of the converted text `--text`. It starts in the state before all changes of `measure/cycle`, with its compiled files, as an agent finds `main`.
#
# --changes=<names>   the changes, one cycle after the other. Without it, selection and document.
# --cores=<number>    the processors of the job that one cycle uses. Without it, 8.
# --beside            all cycles at the same time, each in its own place. They share the processors of `--cores`.
#
# Each result comes from a new process that compiles what changed. The command needs `bwrap`, `patch`, `perf` and `taskset`.

foreach(name -> include(joinpath(@__DIR__, "measure", name)),
    ["ProcessMeasure.jl", "JuliaPackage.jl", "JuliaExecutable.jl", "MeasureTable.jl", "MeasureRows.jl", "JuliaTests.jl", "JuliaEdits.jl", "JuliaCycle.jl"])

const SOURCE = normpath(joinpath(@__DIR__, "..", ".."))

function read_option(name, default)
    found = findlast(startswith("--$name="), ARGS)
    return found === nothing ? default : String(ARGS[found][length(name)+4:end])
end

function main()
    folder, cores = abspath(first(filter(!startswith("--"), ARGS))), parse(Int, read_option("cores", "8"))
    changes = read_cycle_change.(split(read_option("changes", "selection,document"), ","))
    program = JuliaProgram(joinpath(folder, "before"), SOURCE, nothing, abspath(read_option("text", "")))
    mkpath(program.folder)
    write(get_log_file(program), "")
    empty_depot!(program)
    write_package!(program)
    all_changes = read_cycle_change.(readdir(joinpath(@__DIR__, "measure", "cycle")))
    foreach(change -> apply_patch(joinpath(program.folder, "checkout"), change.patches[1]), all_changes)
    compile_package(program; cores)
    # The base has the compiled files of the tests too, as `main` has them after its last run.
    run_tests(program; cores)
    println("the program is ready"); flush(stdout)
    is_beside, start = "--beside" in ARGS, time_ns()
    run_one(change) = run_cycle(program, change, joinpath(folder, "place-$(change.name)"), cores)
    found = is_beside ? fetch.([@async run_one(change) for change in changes]) : [run_one(change) for change in changes]
    seconds = (time_ns() - start) / 1e9
    rows = reduce(vcat, [make_cycle_rows(counts, change.name * (is_beside ? ", beside $(length(changes) - 1) others" : ""), cores) for (change, counts) in zip(changes, found)])
    if is_beside
        group = "$(length(changes)) agents at the same time, $(describe_cores(cores)) together"
        append!(rows, [MeasuredRow(group, "until the last one is done", "s", "original, package", [seconds]),
            MeasuredRow(group, "the sum of the largest memories", "bytes", "original, package", [sum(counts.memory for counts in found)]),
            MeasuredRow(group, "the disk of the places", "bytes", "original, package", [sum(counts.disk for counts in found)])])
    end
    write_rows(joinpath(folder, "rows.tsv"), rows, "the cycle of an agent")
    open(stream -> write_table(stream, rows, ["original, package"]), joinpath(folder, "table.md"), "w")
    println(read(joinpath(folder, "table.md"), String))
    return nothing
end

main()

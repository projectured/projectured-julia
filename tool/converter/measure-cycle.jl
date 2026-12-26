# Measures the cycle of an agent in Julia: one change of the program "key press", from the new place for the work until every test has a known result. The
# plan is plan/pending/the-same-json-editor-is-measured-in-giulia-and-in-julia.md.
#
#     julia --startup-file=no tool/converter/measure-cycle.jl <folder> (--tests=<folder> | --texts=<folder>) [<option>...]
#
# <folder> gets the programs, their places, the rows in `rows.tsv` and the table in `table.md`. Each change of `measure/cycle` has a program in the state
# before this change, with its compiled files, as an agent finds `main`.
#
# --tests=<folder>    the original packages of the editor, with the tests of the converted text of this folder.
# --texts=<folder>    the converted text. The folder has one converted text for each state: `selection-before`, and `selection-1` for the first step.
# --changes=<names>   the changes, one cycle after the other. Without it, selection and cell.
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
    changes = read_cycle_change.(split(read_option("changes", "selection,cell"), ","))
    texts = read_option("texts", nothing)
    label = texts === nothing ? "original, package" : "converted, package"
    programs = map(changes) do change
        program = JuliaProgram(joinpath(folder, "before-$(change.name)"), SOURCE, texts === nothing ? nothing : joinpath(abspath(texts), "$(change.name)-before"),
            texts === nothing ? abspath(read_option("tests", "")) : nothing)
        mkpath(program.folder)
        write(get_log_file(program), "")
        empty_depot!(program)
        write_package!(program)
        texts === nothing && apply_patch(joinpath(program.folder, "checkout"), change.patches[1])
        compile_package(program; cores)
        println("the program before the change ", change.name, " is ready"); flush(stdout)
        return program
    end
    is_beside, start = "--beside" in ARGS, time_ns()
    run_one(program, change) = run_cycle(program, change, joinpath(folder, "place-$(change.name)"), cores)
    found = is_beside ? fetch.([@async run_one(program, change) for (program, change) in zip(programs, changes)]) : run_one.(programs, changes)
    seconds = (time_ns() - start) / 1e9
    rows = reduce(vcat, [make_cycle_rows(counts, change.name * (is_beside ? ", beside $(length(changes) - 1) others" : ""), label, cores) for (change, counts) in zip(changes, found)])
    if is_beside
        group = "$(length(changes)) agents at the same time, $(describe_cores(cores)) together"
        append!(rows, [MeasuredRow(group, "until the last one is done", "s", label, [seconds]),
            MeasuredRow(group, "the sum of the largest memories", "bytes", label, [sum(counts.memory for counts in found)]),
            MeasuredRow(group, "the disk of the places", "bytes", label, [sum(counts.disk for counts in found)])])
    end
    head = "the cycle of an agent, $(describe_memory_limit())"
    write_rows(joinpath(folder, "rows.tsv"), rows, head)
    open(joinpath(folder, "table.md"), "w") do stream
        println(stream, "- ", uppercasefirst(head), ".")
        write_table(stream, rows, [label])
    end
    println(read(joinpath(folder, "table.md"), String))
    return nothing
end

main()

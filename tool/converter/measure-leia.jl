# Measures the program "key press" in Leia, and writes the table with the numbers of Julia beside it. The plan is
# plan/pending/the-same-json-editor-is-measured-in-leia-and-in-julia.md.
#
#     julia --startup-file=no tool/converter/measure-leia.jl <folder> --leia=<file> --text=<folder> [<option>...]
#
# <folder> gets the store, the executables, the rows in `rows.tsv` and the table in `table.md`. A new run replaces the rows of its groups, and keeps the others.
#
# --leia=<file>       the command `leia` of a checkout of Leia, which `runtime/compile.sh` of the checkout makes.
# --text=<folder>     the converted text, in the files `program.leia` and `only-leia.leia`.
# --groups=<names>    the groups of rows: Edits, Tests, Executables, Run, Cycle, Together, Whole. Without it, Edits, Tests, Executables and Run.
# --texts=<folder>    for Cycle and Together: the folder with the text of each state, such as `selection-before` and `selection-1`.
# --changes=<names>   the changes of Cycle and Together. Without it, selection and cell.
# --cores=<number>    the processors of the server. Without it, 8.
# --rounds=<number>   how often an edit and a run of all tests is measured. Without it, 3.
# --julia=<files>     the files `rows.tsv` of runs of Julia with the same text. The table then has both languages. A later file replaces the rows of an earlier one.
# --work=<folder>     the program of Julia, such as `<folder of Julia>/converted`, for the check of the work.
#
# The command must be the only work of its job, because it counts the processor time of the job. The server of Leia looks for free memory when little of the
# memory of the job is left, so the table names the limit. Give the job 12 GB.

foreach(name -> include(joinpath(@__DIR__, "measure", name)),
    ["ProcessMeasure.jl", "JuliaPackage.jl", "JuliaExecutable.jl", "MeasureTable.jl", "MeasureRows.jl", "JuliaTests.jl", "JuliaEdits.jl", "JuliaCycle.jl"])
include(joinpath(@__DIR__, "source", "ConverterModule.jl"))
foreach(name -> include(joinpath(@__DIR__, "measure", name)), ["LeiaStore.jl", "LeiaRows.jl", "LeiaCycle.jl", "PairTable.jl"])

using SHA: sha256

const LEIA_GROUPS = ["Edits", "Tests", "Executables", "Run", "Cycle", "Together", "Whole"]
const INPUT_FILE = joinpath(@__DIR__, "measure", "key-press-input.txt")

function read_option(name, default)
    found = findlast(startswith("--$name="), ARGS)
    return found === nothing ? default : String(ARGS[found][length(name)+4:end])
end

"Run `action` with the store of the program. The store stays in the folder for the next run with the same text and the same Leia."
function with_program_store(action, leia, folder, state, text, cores)
    path, state_file = joinpath(folder, "store"), joinpath(folder, "store-state.txt")
    is_ready = isfile(state_file) && read(state_file, String) == state
    is_ready || rm(path; recursive = true, force = true)
    store, _ = start_store(leia, path; cores)
    try
        if !is_ready
            used = load_program(store, leia, text)
            results = read_test_results(used.program)
            println("the store has the library after $(round(used.library.seconds; digits = 1)) s and the text after $(round(used.program.seconds; digits = 1)) s: ",
                "$(length(read_errors(used.program))) errors, $(results.passed) tests pass, $(length(results.failed)) do not")
            foreach(fault -> println("  ", first(fault, 200)), first(read_errors(used.program), 5))
            foreach(name -> println("  does not pass: ", name), first(results.failed, 5)); flush(stdout)
            write(state_file, state)
        end
        return action(store)
    finally
        stop_store!(store)
    end
end

"Stop when the executable of Leia and the program of Julia give another document or another picture after the same keys."
function check_work(command::Cmd, julia_folder, log)
    program = JuliaProgram(julia_folder, "", "")
    read_work(command, INPUT_FILE; log) == read_work(make_package_command(program), INPUT_FILE; log) || error("the document or the picture is not that of Julia")
    return nothing
end

function main()
    folder, leia, text_folder = abspath(first(filter(!startswith("--"), ARGS))), abspath(read_option("leia", "")), abspath(read_option("text", ""))
    groups, cores, rounds = split(read_option("groups", "Edits,Tests,Executables,Run"), ","), parse(Int, read_option("cores", "8")), parse(Int, read_option("rounds", "3"))
    issubset(groups, LEIA_GROUPS) || error("no group of the command has this name")
    mkpath(folder)
    checkout, label = dirname(leia), "Leia"
    isempty(readchomp(`git -C $checkout status --porcelain`)) || error("the checkout of Leia has changes without a commit")
    commit = readchomp(`git -C $checkout log -1 "--format=%h of %cs"`)
    only_leia = joinpath(text_folder, "only-leia.leia")
    text, hash = read_leia_text(text_folder, only_leia), bytes2hex(sha256(read(get_text_file(text_folder))))[1:16]
    rows_folder, log = mkpath(joinpath(folder, "rows")), joinpath(folder, "log.txt")
    write(log, "")
    with_store(action) = with_program_store(action, leia, folder, "$commit $(bytes2hex(sha256(text)))", text, cores)
    executables = joinpath(folder, "executables")
    changes = read_cycle_change.(split(read_option("changes", "selection,cell"), ","))
    read_states() = [read_cycle_states(change, abspath(read_option("texts", "")), text_folder, only_leia) for change in changes]
    for group in groups
        start, load = time_ns(), Sys.loadavg()[1]
        rows = group == "Edits" ? with_store(store -> measure_edits(store, text, label, rounds, cores)) :
            group == "Tests" ? with_store(store -> measure_all_tests(store, label, rounds, cores)) :
            group == "Executables" ? with_store(store -> [measure_executables(store, executables, text, label, cores); measure_small_program(store, executables, label, 10)]) :
            group == "Cycle" ? measure_cycles(leia, folder, changes, read_states(), label, cores) :
            group == "Together" ? measure_cycles_together(leia, folder, changes, read_states(), read_definitions(text), label, cores) :
            group == "Whole" ? measure_whole_text(leia, joinpath(folder, "store-whole"), text, label, cores) : begin
                command = `$(get_executable_file(executables, "small executable"))`
                work = read_option("work", nothing)
                work === nothing || check_work(command, abspath(work), log)
                measure_run(command, INPUT_FILE, "$label, small executable", QUICK_COUNTS; log)
            end
        head = "$group: Leia $commit, the text $hash, $(describe_cores(cores)), $(round((time_ns() - start) / 60e9; digits = 1)) minutes, the load was $(round(load; digits = 1)) and $(round(Sys.loadavg()[1]; digits = 1)), $(describe_memory_limit())"
        write_rows(joinpath(rows_folder, "$group.tsv"), convert(Vector{TableRow}, rows), head)
        println(head); flush(stdout)
    end
    files = filter(isfile, [joinpath(rows_folder, "$group.tsv") for group in LEIA_GROUPS])
    rows = reduce(vcat, read_rows.(files))
    write_rows(joinpath(folder, "rows.tsv"), rows, "all groups")
    julia_files = split(read_option("julia", ""), ","; keepempty = false)
    open(joinpath(folder, "table.md"), "w") do stream
        println(stream, "# The program \"key press\" in Leia\n")
        foreach(file -> println(stream, "- ", readline(file)[3:end], "."), files)
        isempty(julia_files) || write_pair_table(stream, reduce(vcat, read_rows.(julia_files)), rows, describe_cores(cores))
        write_table(stream, rows, unique(row.program for row in rows))
    end
    println("wrote ", joinpath(folder, "table.md"))
    return nothing
end

main()

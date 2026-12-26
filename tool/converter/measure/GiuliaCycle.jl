# The cycle of an agent in Giulia: the same steps as in Julia, with a branch as the place of the agent.

"""
The definitions of each state of a change: before it, and behind each of its steps. The state `selection-1` stands in a folder of this name in `texts`. A state
without a folder is the text of the program: the repaired change is the program of today.
"""
function read_cycle_states(change::CycleChange, texts, base, only_giulia)
    find_folder(state) = (folder = joinpath(texts, "$(change.name)-$state"); isdir(folder) ? folder : base)
    return [read_definitions(read_giulia_text(find_folder(state), only_giulia)) for state in ["before"; string.(1:length(CYCLE_STEPS))]]
end

"What the cycle of one agent used, with the times until it brought its work into `main`, which is no part of the cycle."
struct GiuliaCycleCounts
    cycle::CycleCounts
    merge_seconds::Float64
    work::String
end

"The first error that the edit made, or the first test that it broke, as the agent reads it."
function find_fault(store::GiuliaStore, branch, counts::RequestCounts, known_errors, known_failures)
    fault = findfirst(!in(known_errors), read_errors(counts))
    fault === nothing || return read_errors(counts)[fault], counts
    failed = filter(!in(known_failures), read_test_results(counts).failed)
    isempty(failed) && return "", counts
    explained = ask_store(store, ["explain", branch, first(failed)])
    return string(first(failed), ": ", first(string(explained.answer), 300)), join_counts(counts, explained)
end

"""
Do the cycle of one agent in the branch `change.name`, which starts from `main`. The steps have the definitions `states`. Tests that fail in `main` before the
work can fail in the end, and no other test.
"""
function run_giulia_cycle(store::GiuliaStore, change::CycleChange, states; counts_memory = true)
    branch, start = change.name, ask_store(store, ["test", "main", "--all"])
    known_failures = read_test_results(start).failed
    place = ask_store(store, ["branch", branch, "main"]; counts_memory)
    parts, processor_parts, memory, fault, work = Pair{String,Float64}[], Pair{String,Float64}[], 0.0, "", String[]
    keep!(name, used) = (push!(parts, name => used.seconds); push!(processor_parts, name => used.processor_seconds); memory = max(memory, used.memory))
    keep!("a new place for the work", place)
    number, known_errors = find_program_number(store, branch), Set{String}()
    for (step, name) in enumerate(CYCLE_STEPS)
        used = edit_branch(store, branch, number, states[step], states[step+1]; counts_memory)
        number = get_program_number(used)
        found, used = find_fault(store, branch, used, known_errors, known_failures)
        isempty(found) == (step > 1) || error("the step `$name` of the change $(change.name) gives the fault `$found`")
        step == 1 && (fault = found)
        push!(work, haskey(used.answer, "tests") ? describe_work(used) : "")
        keep!(name, used)
    end
    tests = ask_store(store, ["test", branch, "--all"]; counts_memory)
    failed = filter(!in(known_failures), read_test_results(tests).failed)
    isempty(failed) || error("tests fail at the end of the change $(change.name): $failed")
    keep!("before the land, until every test has a known result", tests)
    merged = ask_store(store, ["merge", branch, "main"])
    haskey(merged.answer, "conflicts") && error("the work of $(change.name) does not go into `main`: $(first(string(merged.answer["conflicts"]), 500))")
    return GiuliaCycleCounts(CycleCounts(parts, processor_parts, memory, 0.0, fault), merged.seconds, join(work, "; "))
end

"The rows of the store around the work: its size, and the size of the file with the newest changes."
make_store_rows(group, label, before, after) = TableRow[MeasuredRow(group, "the store, before the work", "bytes", label, [Float64(before.all)]),
    MeasuredRow(group, "the store, behind the work", "bytes", label, [Float64(after.all)]),
    MeasuredRow(group, "the file with the newest changes, before the work", "bytes", label, [Float64(before.changes)]),
    MeasuredRow(group, "the file with the newest changes, behind the work", "bytes", label, [Float64(after.changes)])]

"The rows of one cycle. A place of an agent is a branch, so the disk is that of the store, and it is no row of the cycle."
function make_giulia_cycle_rows(counts::GiuliaCycleCounts, name, label, cores)
    rows = filter(row -> row.name != "the disk of the place at the end", make_cycle_rows(counts.cycle, name, label, cores))
    group = first(rows).group
    return append!(rows, [MeasuredRow(group, "the merge into `main`, which is no part of the cycle", "s", label, [counts.merge_seconds]), TextRow(group, "the work of the server in each step", label, counts.work)])
end

"One agent after the other. Each one gets a new store with the state before its change, so that the store does not know the code of its work."
function measure_cycles(giulia, folder, changes, states, label, cores)
    rows = TableRow[]
    for (change, change_states) in zip(changes, states)
        path = joinpath(folder, "store-$(change.name)")
        rm(path; recursive = true, force = true)
        store, _ = start_store(giulia, path; cores)
        try
            load_program(store, giulia, format_definitions(first(change_states)))
            before = compute_store_sizes(store)
            added = make_giulia_cycle_rows(run_giulia_cycle(store, change, change_states), change.name, label, cores)
            append!(rows, [added; make_store_rows(first(added).group, label, before, compute_store_sizes(store))])
        finally
            stop_store!(store)
        end
        rm(path; recursive = true)
    end
    return rows
end

"The program of today without all changes: each definition that a change of `states` touches is as before this change."
function take_changes_back(today::Vector{TextDefinition}, states)
    program = today
    for change_states in states
        difference = compare_definitions(today, first(change_states))
        added = Set(part.name for part in compare_definitions(first(change_states), today).changed)
        old = Dict(part.name => part for part in difference.changed)
        program = TextDefinition[haskey(old, part.name) ? pop!(old, part.name) : part for part in program if haskey(old, part.name) || !(part.name in added)]
        append!(program, values(old))
    end
    return program
end

"All agents at the same time in one store. Each one has a branch, and `main` is the program before all changes."
function measure_cycles_together(giulia, folder, changes, states, today, label, cores)
    path = joinpath(folder, "store-together")
    rm(path; recursive = true, force = true)
    store, _ = start_store(giulia, path; cores)
    try
        load_program(store, giulia, format_definitions(take_changes_back(today, states)))
        before, is_done, memory, used, start = compute_store_sizes(store), Ref(false), Ref(0.0), read_job_seconds(), time_ns()
        watch = @async while !is_done[]
            memory[] = max(memory[], compute_family_memory(getpid(store.server)))
            sleep(0.1)
        end
        found = fetch.([@async run_giulia_cycle(store, change, change_states; counts_memory = false) for (change, change_states) in zip(changes, states)])
        seconds, processor_seconds = (time_ns() - start) / 1e9, read_job_seconds() - used
        is_done[] = true
        wait(watch)
        results = read_test_results(ask_store(store, ["test", "main", "--all"]))
        group = "$(length(changes)) agents at the same time, $(describe_cores(cores)) together"
        rows = TableRow[MeasuredRow(group, "until the last one is done", "s", label, [seconds]), MeasuredRow(group, "processor time of all", "s", label, [processor_seconds]),
            MeasuredRow(group, "the largest memory of all processes", "bytes", label, [memory[]]),
            TextRow(group, "the tests of `main` with the work of all", label, "$(results.passed) pass, $(length(results.failed)) do not")]
        append!(rows, make_store_rows(group, label, before, compute_store_sizes(store)))
        others = ", beside $(length(changes) - 1) others"
        # The processor time and the memory belong to all agents together.
        is_own(row) = !(row isa MeasuredRow) || !contains(row.name, "processor time") && !contains(row.name, "memory")
        return append!(rows, (filter(is_own, make_giulia_cycle_rows(counts, change.name * others, label, cores)) for (change, counts) in zip(changes, found))...)
    finally
        stop_store!(store)
    end
end

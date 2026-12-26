# The cycle of an agent in Giulia: the same steps as in Julia, with a branch as the place of the agent.

"""
The definitions of each state of a change: before it, and behind each of its steps. The state `selection-1` stands in a folder of this name in `texts`. A state
without a folder is the text of the program: the repaired change is the program of today.
"""
function read_cycle_states(change::CycleChange, texts, base, only_giulia)
    find_folder(state) = (folder = joinpath(texts, "$(change.name)-$state"); isdir(folder) ? folder : base)
    return [read_definitions(read_giulia_text(find_folder(state), only_giulia)) for state in ["before"; string.(1:length(CYCLE_STEPS))]]
end

"The seconds between two edits of an agent, in the run that shows the memory of a real cycle."
const AGENT_PAUSE = 3

"What the cycle of one agent used, with the times until it brought its work into `main`, which is no part of the cycle."
struct GiuliaCycleCounts
    cycle::CycleCounts
    merge_seconds::Float64
    work::String
    memory_parts::String
    paused_memory::Float64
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
work can fail in the end, and no other test. With `counts_memory`, the memory is read again and again, and this read makes each step slower. A `pause` is the
time in seconds before each edit, in which an agent reads and writes. It is no part of the times, and `paused_memory` is the largest memory at the end of one.
"""
function run_giulia_cycle(store::GiuliaStore, change::CycleChange, states; counts_memory = false, pause = 0)
    branch, start = change.name, ask_store(store, ["test", "main", "--all"])
    known_failures = read_test_results(start).failed
    place = ask_store(store, ["branch", branch, "main"]; counts_memory)
    parts, processor_parts, memory, memory_parts, fault, work = Pair{String,Float64}[], Pair{String,Float64}[], 0.0, "", "", String[]
    function keep!(name, used)
        push!(parts, name => used.seconds)
        push!(processor_parts, name => used.processor_seconds)
        used.memory > memory && ((memory, memory_parts) = (used.memory, "$name: $(used.memory_parts)"))
    end
    keep!("a new place for the work", place)
    number, known_errors, paused_memory = find_program_number(store, branch), Set{String}(), 0.0
    for (step, name) in enumerate(CYCLE_STEPS)
        if pause > 0
            sleep(pause)
            paused_memory = max(paused_memory, compute_family_memory(getpid(store.server)))
        end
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
    return GiuliaCycleCounts(CycleCounts(parts, processor_parts, memory, 0.0, fault), merged.seconds, join(work, "; "), memory_parts, paused_memory)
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
    append!(rows, [MeasuredRow(group, "the merge into `main`, which is no part of the cycle", "s", label, [counts.merge_seconds]), TextRow(group, "the work of the server in each step", label, counts.work)])
    isempty(counts.memory_parts) || push!(rows, TextRow(group, "the parts of the largest memory", label, counts.memory_parts))
    return rows
end

"""
One agent after the other. Each one gets a new store with the state before its change, so that the store does not know the code of its work. It does its
cycle three times, each time in another new store: the first two read the memory, without a pause and with one, and the last one gives the times.
"""
function measure_cycles(giulia, folder, changes, states, label, cores)
    rows = TableRow[]
    for (change, change_states) in zip(changes, states)
        path, with_memory, before_parts = joinpath(folder, "store-$(change.name)"), nothing, ""
        with_pause = nothing
        for (counts_memory, pause) in ((true, 0), (true, AGENT_PAUSE), (false, 0))
            rm(path; recursive = true, force = true)
            store, _ = start_store(giulia, path; cores)
            try
                load_program(store, giulia, format_definitions(first(change_states)))
                before = compute_store_sizes(store)
                counts_memory && pause == 0 && (before_parts = describe_family_memory(read_family_memory(getpid(store.server))))
                counts = run_giulia_cycle(store, change, change_states; counts_memory, pause)
                pause > 0 && (with_pause = counts; continue)
                counts_memory && (with_memory = counts; continue)
                cycle = CycleCounts(counts.cycle.parts, counts.cycle.processor_parts, with_memory.cycle.memory, 0.0, counts.cycle.fault)
                added = make_giulia_cycle_rows(GiuliaCycleCounts(cycle, counts.merge_seconds, counts.work, with_memory.memory_parts, 0.0), change.name, label, cores)
                group = first(added).group
                append!(rows, [added; TextRow(group, "the parts of the memory directly before the work", label, before_parts);
                    MeasuredRow(group, "the largest memory of all processes, with a pause of $AGENT_PAUSE s before each edit", "bytes", label, [with_pause.cycle.memory]);
                    TextRow(group, "the parts of this memory", label, with_pause.memory_parts);
                    MeasuredRow(group, "the memory between two edits, at the end of a pause", "bytes", label, [with_pause.paused_memory]);
                    make_store_rows(group, label, before, compute_store_sizes(store))])
            finally
                stop_store!(store)
            end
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
        before, is_done, used, start = compute_store_sizes(store), Ref(false), read_job_seconds(), time_ns()
        memory, memory_parts = Ref(0.0), Ref("")
        watch = @async while !is_done[]
            family = read_family_memory(getpid(store.server))
            found = sum(part -> part.all, family; init = 0.0)
            found > memory[] && ((memory[], memory_parts[]) = (found, describe_family_memory(family)))
            sleep(0.2)
        end
        found = fetch.([@async run_giulia_cycle(store, change, change_states) for (change, change_states) in zip(changes, states)])
        seconds, processor_seconds = (time_ns() - start) / 1e9, read_job_seconds() - used
        is_done[] = true
        wait(watch)
        results = read_test_results(ask_store(store, ["test", "main", "--all"]))
        group = "$(length(changes)) agents at the same time, $(describe_cores(cores)) together"
        rows = TableRow[MeasuredRow(group, "until the last one is done", "s", label, [seconds]), MeasuredRow(group, "processor time of all", "s", label, [processor_seconds]),
            MeasuredRow(group, "the largest memory of all processes", "bytes", label, [memory[]]), TextRow(group, "the parts of the largest memory", label, memory_parts[]),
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

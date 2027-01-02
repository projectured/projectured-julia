# Makes the reports of one run, and compares them with the run before.
#
# A run makes one report for the whole program and one for each part of the rules. The day
# report is short: what needs a person, the three counts, and what changed.

"The count of the names that a list of the day report shows."
const SHOWN_NAME_COUNT = 20

"The length of a line in such a list. The record has the whole text."
const SHOWN_NAME_LENGTH = 300

"""
Run the converter for the whole program and for each part of the rules, and write into `folder`:

- `report.md`, and `report-<part>.md` for each part: the reports of `write_report`;
- `list-<name>.md` for each list of methods of the rules: the report about its methods;
- `day-report.md`: the counts, the faults, and what changed since the run whose files are in
  the folder `before`;
- `day-record.tsv`: the record for the next run.

Each program goes into a new store, and the tests of each part run there and in Julia. The
programs run side by side, because each one waits for a server of its own most of the time.
The result is the list of the faults: each one needs a person.
"""
function write_day_reports(rules::ProgramRules, giulia_file::String, folder::String, before::Union{String, Nothing} = nothing)
    mkpath(folder)
    runs = asyncmap(part -> run_part(rules, part, giulia_file, folder), [nothing; sort!(collect(keys(rules.parts)))])
    collect_all(key) = reduce(vcat, [run[key] for run in runs])
    tests = collect_all(:tests)
    old_record = before === nothing ? nothing : open(read_day_record, joinpath(before, DAY_RECORD_FILE))
    must_run = Set{String}(name for (name, part) in rules.parts if part.must_run)
    faults = [collect_all(:faults); find_replacement_faults(collect_all(:uses)); find_test_faults(tests, must_run);
        find_gone_tests(tests, old_record === nothing ? TestRow[] : old_record.tests, must_run)]
    record = DayRecord(string(today()), read_program_version(rules), first(runs).giulia_version, string(VERSION), collect_all(:definitions), tests)
    open(io -> write_day_record(io, record), joinpath(folder, DAY_RECORD_FILE), "w")
    lists = [name => read_method_list(rules.method_lists[name]) for name in sort!(collect(keys(rules.method_lists)))]
    foreach(((name, names),) -> open(io -> write_list_report(io, name, record, names), joinpath(folder, string("list-", replace(name, ' ' => '-'), ".md")), "w"), lists)
    open(io -> write_day_report(io, rules.name, record, old_record, faults; lists, rules.whole_program_limit, executable_tests = collect_all(:executable_tests)), joinpath(folder, "day-report.md"), "w")
    return faults
end

"""
Write the report for one part of the rules, or for the whole program when `part` is `nothing`, and give what the run of
the day needs of it. With a `whole_program_limit` of the rules, Giulia does not get the whole program.
"""
function run_part(rules::ProgramRules, part::Union{String, Nothing}, giulia_file::String, folder::String)
    program = convert_program(rules, read_giulia_library(giulia_file, rules), part)
    write_file(answer) = open(io -> write_report(io, program, answer), joinpath(folder, part === nothing ? "report.md" : string("report-", part, ".md")), "w")
    if part === nothing && rules.whole_program_limit !== nothing
        answer = GiuliaAnswer(read_giulia_version(giulia_file), Dict(), [])
        write_file(answer)
        return (; giulia_version = answer.version, definitions = make_definition_rows(program, answer), tests = TestRow[], executable_tests = String[],
            faults = find_program_faults(program, answer), uses = program.replacements)
    end
    return mktempdir() do parent
        store = joinpath(parent, "store")
        stops = part !== nothing && rules.parts[part].stops
        answer = ask_giulia(program, giulia_file; store, stops)
        stops && restore_own_texts!(answer, program)
        write_file(answer)
        tests, executable_tests = TestRow[], String[]
        is_started = part === nothing || run_giulia_server(giulia_file, store) do command
            outcomes = run_all_tests(program, answer, command)
            append!(tests, compare_test_outcomes(program, answer, outcomes.answer))
            append!(executable_tests, outcomes.executable_tests)
        end
        is_started || error("the server of Giulia does not start for ", get_part_label(part))
        return (; giulia_version = answer.version, definitions = make_definition_rows(program, answer), tests, executable_tests,
            faults = find_program_faults(program, answer), uses = program.replacements)
    end
end

# ── the faults ──────────────────────────────────────────────────────────────

get_part_label(part) = part === nothing || isempty(part) ? "the whole program" : string("the part `", part, "`")

"What a person must look at after the run of one program."
function find_program_faults(program::ConvertedProgram, answer::GiuliaAnswer)
    label = get_part_label(program.part)
    differences = map(find_differences(program, answer)) do (index, text)
        definition = program.definitions[index].definition
        string("The table and Giulia differ in ", label, ": `", get_source_path(program.names.rules, definition.file), ":", definition.line, "`: ", text)
    end
    return [differences; [string("The converter can not read a form of ", label, ": ", text) for text in program.failures];
        [string("Giulia gives an error without a definition for ", label, ": ", text) for text in answer.lost];
        [string("Giulia refuses the replacement of `", use.replacement.definition, "`: ", refusal) for use in program.replacements
            for refusal in (find_replacement_refusal(program, answer, use),) if use.state === :used && refusal !== nothing]]
end

"The replacements that no run could use. The replacement of a test is only in the run of its part."
function find_replacement_faults(uses::Vector{ReplacementUse})
    is_used(definition) = any(use -> use.state === :used && use.replacement.definition == definition, uses)
    states = unique((use.replacement.definition, use.state) for use in uses if !is_used(use.replacement.definition))
    return [string("The replacement of `", definition, "` ", state === :old ? "is older than its definition" : "has no definition") for (definition, state) in states
        if state === :old || !((definition, :old) in states)]
end

"The tests with another outcome in Giulia, and the tests that Giulia does not run in a part of `must_run`."
find_test_faults(tests::Vector{TestRow}, must_run = Set{String}()) = [can_giulia_run(row) ?
        string("The test `", row.name, "` gives `", row.giulia, "` in Giulia and `", row.julia, "` in Julia: ", row.fault) :
        string("The test `", row.name, "` of ", get_part_label(row.part), " must run in Giulia, and it waits: ", row.fault)
    for row in tests if can_giulia_run(row) ? !is_same_outcome(row) : row.part in must_run]

"The tests that the run before had in a part of `must_run`, and that this run does not have."
function find_gone_tests(tests::Vector{TestRow}, before::Vector{TestRow}, must_run)
    names = Set((row.part, row.name) for row in tests)
    return [string("The test `", row.name, "` of ", get_part_label(row.part), " is gone, and the run before had it")
        for row in before if row.part in must_run && !((row.part, row.name) in names)]
end

# ── the report of the day ───────────────────────────────────────────────────

function write_day_report(io::IO, name::String, record::DayRecord, before::Union{DayRecord, Nothing}, faults::Vector{String}; lists = Pair{String, Vector{String}}[],
        whole_program_limit = nothing, executable_tests = String[])
    println(io, "# The converter and ", name, " on ", record.day, "\n")
    versions(of) = string("the program `", of.program_version, "`, Giulia `", of.giulia_version, "`, Julia ", of.julia_version)
    println(io, "- This run: ", versions(record), ".")
    println(io, "- The run before: ", before === nothing ? "none" : string(before.day, ", ", versions(before)), ".\n")
    println(io, "## What needs a person\n")
    foreach(fault -> println(io, "- ", fault), first(faults, 40))
    length(faults) > 40 && println(io, "- and ", length(faults) - 40, " more")
    isempty(faults) && println(io, "Nothing.")
    println(io)
    write_day_counts(io, record, before, whole_program_limit)
    isempty(executable_tests) || println(io, length(executable_tests), " tests need new code, so they ran in an executable, each with a limit of ", EXECUTABLE_TEST_LIMIT, " s: ",
        join(first(executable_tests, SHOWN_NAME_COUNT), ", "), length(executable_tests) > SHOWN_NAME_COUNT ? ", …" : "", ".\n")
    write_list_counts(io, lists, record, before)
    before === nothing && return nothing
    write_definition_changes(io, record, before)
    write_test_changes(io, record, before)
    write_area_changes(io, record, before)
    return nothing
end

"""
The three counts for the whole program and for each part: accepted, can run, and the tests that give the result of Julia.
`limit` says why Giulia did not get the whole program. Its count is then not measured, and the converter has a count of its own.
"""
function write_day_counts(io::IO, record::DayRecord, before::Union{DayRecord, Nothing}, limit::Union{String, Nothing})
    println(io, "## The counts\n")
    println(io, "The methods are those that a person wrote. A method can run when Giulia also accepts all that it needs, and this count has a lower and an upper limit. ",
        "The checks are those that Julia ran.\n")
    rows = Any[]
    for part in unique([row.part for row in record.definitions])
        now, old = count_day(record, part), before === nothing ? nothing : count_day(before, part)
        old !== nothing && old.methods == 0 && (old = nothing)
        append!(rows, make_count_rows(get_part_label(part), part == "" ? now[filter(in(METHOD_COUNTS), keys(now))] : now, old, limit))
    end
    write_table(io, ["", "Count", "This run", "The run before", "Change"], rows; numbers = 3:5)
    return nothing
end

"The rows of the table of counts for one group: a row for each count of `now`, with the same count of `old`. A count that is `nothing` is not measured, and `limit` says why."
function make_count_rows(label::String, now::NamedTuple, old::Union{NamedTuple, Nothing}, limit::Union{String, Nothing} = nothing)
    get_count(counts, key) = counts === nothing ? nothing : get(counts, key, nothing)
    write_change(new, last_one) = new === nothing || last_one === nothing ? "-" : new == last_one ? "0" : string(new > last_one ? "+" : "-", abs(new - last_one))
    show_count(counts, key) = key in (:accepted, :converted) ? string(counts[key], " (", format_share(counts[key], counts.methods), ")") : counts[key]
    show_now(key) = now[key] === nothing ? join(["not measured"; something(limit, String[])], ", ") : show_count(now, key)
    return map(enumerate(keys(now))) do (index, key)
        (index == 1 ? label : "", COUNT_LABELS[key], show_now(key), get_count(old, key) === nothing ? "-" : show_count(old, key), write_change(now[key], get_count(old, key)))
    end
end

const METHOD_COUNTS = (:methods, :converted, :accepted, :lower, :upper)
const COUNT_LABELS = (methods = "methods", converted = "methods that the converter has a text for", accepted = "**accepted by Giulia**", lower = "**can run**, lower limit", upper = "can run, upper limit",
    tests = "tests", running = "tests that Giulia can run", same = "**tests that give the result of Julia**", checks = "checks", same_checks = "checks in the tests that give the result of Julia")

function count_day(record::DayRecord, part::String)
    methods = count_rows(filter(row -> row.part == part && row.kind == "method", record.definitions))
    tests = filter(row -> row.part == part, record.tests)
    same = filter(is_same_outcome, tests)
    sum_checks(rows) = sum(row -> row.checks, rows; init = 0)
    return (; methods..., tests = length(tests), running = count(can_giulia_run, tests), same = length(same),
        checks = sum_checks(tests), same_checks = sum_checks(same))
end

"Whether Giulia got the part `part` in the run of a record."
is_measured_part(record::DayRecord, part::String) = any(row -> row.part == part && is_measured(row), record.definitions)

"""
The definitions of the whole program that changed their state since the run before. When Giulia did not get
the whole program, each part has its own table, and the one of the whole program has only what the converter finds.
"""
function write_definition_changes(io::IO, record::DayRecord, before::DayRecord)
    println(io, "## The definitions that changed\n")
    for part in (is_measured_part(record, "") ? [""] : unique([row.part for row in record.definitions]))
        if is_measured_part(record, part) == is_measured_part(before, part)
            write_part_changes(io, part, record, before)
        else
            println(io, "Giulia got ", get_part_label(part), " in only one of the two runs, so nothing compares its definitions.\n")
        end
    end
    return nothing
end

"""
The definitions of one part that changed their state since the run before. A definition that Giulia no longer
accepts while its Julia code is the same shows a change of Giulia or of the converter, so it has a list of its own.
"""
function write_part_changes(io::IO, part::String, record::DayRecord, before::DayRecord)
    get_rows(of) = Dict(row.name => row for row in of.definitions if row.part == part)
    now, old = get_rows(record), get_rows(before)
    groups = ["accepted now, and refused or not there before" => String[], "**no longer accepted, with the same Julia code**" => String[],
        "no longer accepted, with other Julia code" => String[], "new or with other Julia code, and refused" => String[], "gone" => String[]]
    for (name, row) in now
        last_row = get(old, name, nothing)
        was_accepted = last_row !== nothing && last_row.is_accepted
        is_equal = last_row !== nothing && last_row.hash == row.hash
        group = row.is_accepted ? (was_accepted ? 0 : 1) : was_accepted ? (is_equal ? 2 : 3) : is_equal ? 0 : 4
        group == 0 || push!(last(groups[group]), row.is_accepted ? string("`", name, "`") : string("`", name, "`: ", row.reasons))
    end
    append!(last(groups[5]), [string("`", name, "`") for name in keys(old) if !haskey(now, name)])
    write_table(io, [string("Definitions of ", get_part_label(part), is_measured_part(record, part) ? "" : ", only by the converter"), "Count"], [(title, length(names)) for (title, names) in groups])
    foreach(((title, names),) -> write_names(io, title, names), groups)
    return nothing
end

"A list of names under its title, with at most `SHOWN_NAME_COUNT` of them on short lines."
function write_names(io::IO, title::String, names::Vector{String})
    isempty(names) && return nothing
    println(io, uppercasefirst(replace(title, "**" => "")), length(names) > SHOWN_NAME_COUNT ? string(", the first ", SHOWN_NAME_COUNT, " of ", length(names)) : "", ":\n")
    foreach(name -> println(io, "- ", length(name) > SHOWN_NAME_LENGTH ? string(first(name, SHOWN_NAME_LENGTH), "...") : name), first(sort!(names), SHOWN_NAME_COUNT))
    println(io)
    return nothing
end

function write_test_changes(io::IO, record::DayRecord, before::DayRecord)
    get_same(of) = Set(string("`", row.name, "` of the part `", row.part, "`") for row in of.tests if is_same_outcome(row))
    now, old = get_same(record), get_same(before)
    now == old && return nothing
    println(io, "## The tests that changed\n")
    write_names(io, "tests that give the result of Julia since this run", collect(setdiff(now, old)))
    write_names(io, "tests that no longer give the result of Julia, or are gone", collect(setdiff(old, now)))
    return nothing
end

function write_area_changes(io::IO, record::DayRecord, before::DayRecord)
    is_measured_part(record, "") && is_measured_part(before, "") || return nothing
    count_areas(of) = (counts = Dict{String, Vector{Int}}();
        foreach(row -> row.part == "" && row.kind == "method" && (get!(() -> [0, 0, 0], counts, row.area) .+= (1, row.is_accepted, row.can_run == "yes")), of.definitions); counts)
    now, old = count_areas(record), count_areas(before)
    show_change(new, last_one) = new == last_one ? string(new) : string(new, " (", new > last_one ? "+" : "-", abs(new - last_one), ")")
    rows = [(string("`", area, "`"), map(show_change, get(now, area, [0, 0, 0]), get(old, area, [0, 0, 0]))...)
        for area in sort!(collect(union(keys(now), keys(old)))) if get(now, area, nothing) != get(old, area, nothing)]
    isempty(rows) && return nothing
    println(io, "## The parts of the program that changed\n")
    println(io, "The value in parentheses is the change since the run before.\n")
    write_table(io, ["Part", "Methods", "Accepted", "Can run, lower limit"], rows)
    return nothing
end

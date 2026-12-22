# The record of a run: a table with a row for each definition that a person wrote and for each
# test. The next run reads it, so a change shows with its names and not only as a number.

"""
What a run found about one definition.

- `part`: the part of the program, or an empty text for the whole program.
- `kind`, `name`, `area`: the kind, the name with the arguments, and the row of the report for its file.
- `hash`: the hash of its Julia code without the comments.
- `is_accepted`: whether neither the table nor Giulia has a reason against it.
- `can_run`: `yes`, `no`, or `perhaps` when only the upper limit of the count has it.
- `reasons`: the reasons against it.
"""
struct DefinitionRow
    part::String
    kind::String
    name::String
    area::String
    hash::String
    is_accepted::Bool
    can_run::String
    reasons::String
end

"What a run found. `day` is its date, and the three versions are those of the program, of Giulia and of Julia."
struct DayRecord
    day::String
    program_version::String
    giulia_version::String
    julia_version::String
    definitions::Vector{DefinitionRow}
    tests::Vector{TestRow}
end

"The rows for the definitions of a program that a person wrote. Two definitions with one name get a number behind it."
function make_definition_rows(program::ConvertedProgram, answer::GiuliaAnswer)
    states = find_states(program, answer)
    rules = program.names.rules
    counts = Dict{String, Int}()
    rows = DefinitionRow[]
    for (index, converted) in enumerate(program.definitions)
        definition = converted.definition
        definition.macro_name === nothing && (converted.thing !== nothing || definition.kind === :method) || continue
        name = get_definition_name(program.names, definition, converted.thing)
        number = counts[name] = get(counts, name, 0) + 1
        verdict = get(answer.verdicts, index, nothing)
        reasons = sort!([get_reason_text(reason) for reason in keys(states.reasons[index])])
        is_accepted(converted) && verdict !== nothing && verdict.outcome === :refused && push!(reasons, verdict.message)
        can_run = index in states.lower ? "yes" : index in states.upper ? "perhaps" : "no"
        push!(rows, DefinitionRow(something(program.part, ""), string(definition.kind), number == 1 ? name : string(name, " (", number, ")"),
            rules.area_of(relpath(definition.file, rules.root)), compute_definition_hash(definition), index in states.good, can_run, join(reasons, "; ")))
    end
    return rows
end

const DAY_RECORD_FILE = "day-record.tsv"

"Write a record as lines with tabs between the values. The first value says what the line holds."
function write_day_record(io::IO, record::DayRecord)
    write_row(kind, values) = println(io, join([kind; [replace(string(value), r"\s+" => " ") for value in values]], "\t"))
    write_fields(kind, row) = write_row(kind, [getfield(row, name) for name in fieldnames(typeof(row))])
    write_row("run", (record.day, record.program_version, record.giulia_version, record.julia_version))
    foreach(row -> write_fields("definition", row), record.definitions)
    foreach(row -> write_fields("test", row), record.tests)
    return nothing
end

function read_day_record(io::IO)
    lines = [split(line, '\t') for line in eachline(io)]
    read_value(::Type{String}, text) = String(text)
    read_value(type::Type, text) = parse(type, text)
    read_row(type, values) = type(map(read_value, fieldtypes(type), values)...)
    get_rows(kind) = (line[2:end] for line in lines if line[1] == kind)
    return DayRecord(String.(only(get_rows("run")))..., [read_row(DefinitionRow, values) for values in get_rows("definition")],
        [read_row(TestRow, values) for values in get_rows("test")])
end

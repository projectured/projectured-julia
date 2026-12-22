# Writes the report about a converted program as Markdown.
#
# The main numbers count the methods that a person wrote. A macro can make many methods
# from one line, so its methods have a row of their own in the first table.

"The order in which the report adds the plans of Giulia. The last three are no plans."
const PLAN_ORDER = ["A", "B", "C", "D", "macros", "E", "the converter", "a rule of Giulia", "no plan"]

"The plan of a reason without its step: `B` for `B, step 3`."
get_plan(kind::Symbol) = String(first(eachsplit(REASON_ROWS[kind].plan, ", step")))

is_written_method(converted::ConvertedDefinition) = converted.definition.kind === :method && converted.definition.macro_name === nothing

"A table of Markdown. The first column has texts, and each other one has numbers when `numbers` says so."
function write_table(io::IO, header::Vector{String}, rows; numbers = 2:length(header))
    println(io, "| ", join(header, " | "), " |")
    println(io, "|", join([column in numbers ? "---:" : "---" for column in eachindex(header)], "|"), "|")
    foreach(row -> println(io, "| ", join(row, " | "), " |"), rows)
    println(io)
end

format_share(part::Int, whole::Int) = whole == 0 ? "-" : string(round(100 * part / whole; digits = 1), " %")

"The reasons of each definition: those of the table, and the one that Giulia gave."
function join_reasons(program::ConvertedProgram, answer::GiuliaAnswer)
    return map(enumerate(program.definitions)) do (index, converted)
        verdict = get(answer.verdicts, index, nothing)
        is_accepted(converted) && verdict !== nothing && verdict.outcome === :refused || return converted.reasons
        return Dict(Reason(something(find_message_kind(verdict.message), :other_form)) => 1)
    end
end

"The kind of the reason that a message of Giulia gives, or `nothing` when no row has the message."
function find_message_kind(message::String)
    position = findfirst(row -> occursin(first(row), message), MESSAGE_ROWS)
    return position === nothing ? nothing : last(MESSAGE_ROWS[position])
end

"""
Count for each value of `key_of(reason)` the definitions that need it, those that need
only it, and its places. A `key_of` that gives `nothing` leaves the reason out.
"""
function count_reasons(key_of, reasons, indices)
    counts = Dict{Any, Vector{Int}}()
    for index in indices
        keys_here = Dict{Any, Int}()
        for (reason, places) in reasons[index]
            key = key_of(reason)
            keys_here[key] = get(keys_here, key, 0) + places
        end
        for (key, places) in keys_here
            key === nothing && continue
            count = get!(() -> [0, 0, 0], counts, key)
            count .+= (1, length(keys_here) == 1, places)
        end
    end
    return sort!(collect(counts); by = row -> (-row[2][1], string(row[1])))
end

function write_report(io::IO, program::ConvertedProgram, answer::GiuliaAnswer)
    definitions = program.definitions
    reasons = join_reasons(program, answer)
    good = Set(index for index in eachindex(definitions) if isempty(reasons[index]))
    upper = find_runnable(program, good; needs_all = false)
    lower = find_runnable(program, good; needs_all = true)
    written = findall(is_written_method, definitions)
    root = program.names.rules.root
    println(io, "# What Giulia accepts of ", program.names.rules.name, "\n")
    println(io, "Made by `tool/converter` from the commit `", readchomp(`git -C $root rev-parse --short HEAD`), "` of the program and the commit `", answer.version, "` of Giulia.\n")
    println(io, "- **Accepted**: neither the table of the converter nor the checker of Giulia has a reason against the definition.")
    println(io, "- **Can run**: the definition is accepted, and so is all that it needs. The converter does not find which method a call selects, so this number has a lower and an upper limit.\n")
    write_kinds(io, definitions, good, lower, upper)
    write_plans(io, reasons, written)
    write_reasons(io, reasons, written)
    write_rest(io, program, reasons, written)
    write_details(io, "Functions of Julia", (:library_function,), reasons, written, 60)
    write_details(io, "Types of Julia", (:library_type, :library_supertype), reasons, written, 40)
    write_details(io, "Macros, values and methods of Julia", (:library_macro, :library_value, :method_of_library, :method_of_language), reasons, written, 40)
    write_areas(io, program, reasons, written, good, lower, upper)
    write_comparison(io, program, answer)
    write_failures(io, program, answer)
    return nothing
end

function write_kinds(io::IO, definitions, good, lower, upper)
    println(io, "## The definitions\n")
    is_made(converted) = converted.definition.macro_name !== nothing
    groups = ["methods that a person wrote" => is_written_method,
        "methods that a macro of the program made" => converted -> converted.definition.kind === :method && is_made(converted),
        "structs" => converted -> converted.definition.kind === :struct,
        "abstract types" => converted -> converted.definition.kind === :abstract_type,
        "constants" => converted -> converted.definition.kind === :constant,
        "functions without a method" => converted -> converted.definition.kind === :function_name,
        "other code at the top level" => converted -> converted.definition.kind === :other]
    write_table(io, ["Definitions", "All", "Accepted", "Share", "Can run, lower limit", "Can run, upper limit"], map(groups) do (name, belongs)
        indices = findall(belongs, definitions)
        accepted = count(in(good), indices)
        (name, length(indices), accepted, format_share(accepted, length(indices)), count(in(lower), indices), count(in(upper), indices))
    end)
end

function write_plans(io::IO, reasons, written)
    println(io, "## The plans of Giulia\n")
    println(io, "The last two columns give the share of the written methods that are accepted when Giulia has this plan and each one above it. The last column does not count the missing functions, types, values and macros of Julia.\n")
    println(io, "Three rows are no plans. *The converter*: Giulia has a form for it, and the converter does not write it yet. *A rule of Giulia*: the plans say that the language refuses it, so the program or the rule must change. *No plan*: no plan names it.\n")
    counts = Dict(count_reasons(reason -> get_plan(reason.kind), reasons, written))
    is_library(kind) = startswith(string(kind), "library_") || kind === :method_of_library
    share(plans, ignores_library) = format_share(count(index -> all(reason -> get_plan(reason.kind) in plans || ignores_library && is_library(reason.kind), keys(reasons[index])), written), length(written))
    rows = Any[("today", "", "", share((), false), share((), true))]
    for (position, plan) in enumerate(PLAN_ORDER)
        need, only, _ = get(counts, plan, [0, 0, 0])
        push!(rows, (plan, need, only, share(PLAN_ORDER[1:position], false), share(PLAN_ORDER[1:position], true)))
    end
    write_table(io, ["Plan", "Methods that need it", "Methods that need only it", "Accepted after it", "Without the library"], rows)
end

function write_reasons(io::IO, reasons, written)
    println(io, "## The reasons\n")
    println(io, "The checker of Giulia gives its first error only, and only for a definition that the table accepts. So the rows that need the types of the values are lower limits.\n")
    rows = [(REASON_ROWS[kind].text, REASON_ROWS[kind].plan, need, only, places) for (kind, (need, only, places)) in count_reasons(reason -> reason.kind, reasons, written)]
    write_table(io, ["Reason", "Plan", "Methods that need it", "Methods that need only it", "Places"], rows; numbers = 3:5)
end

function write_details(io::IO, title::String, kinds, reasons, written, limit::Int)
    rows = count_reasons(reason -> reason.kind in kinds ? reason.detail : reason, reasons, written)
    filter!(row -> row[1] isa String, rows)
    println(io, "## ", title, "\n")
    println(io, length(rows), " names. The table has the ", min(limit, length(rows)), " that most methods need.\n")
    write_table(io, ["Name", "Methods that need it", "Methods that need only it", "Places"], [(string("`", replace(name, "|" => "\\|"), "`"), count...) for (name, count) in first(rows, limit)])
end

"What stays refused when all plans of Giulia are done, with some places. It shows what to change in the program or in Giulia."
function write_rest(io::IO, program::ConvertedProgram, reasons, written)
    println(io, "## What stays when all plans are done\n")
    println(io, "The numbers count only the reasons of this table, as if Giulia had all its plans and the converter wrote each form. Each row names up to three methods, and first those with the fewest reasons.\n")
    rest = [filter(row -> get_plan(first(row).kind) in ("a rule of Giulia", "no plan"), found) for found in reasons]
    root = program.names.rules.root
    show_place(index) = (definition = program.definitions[index].definition; string("`", relpath(definition.file, root), ":", definition.line, "`"))
    rows = map(count_reasons(reason -> reason.kind, rest, written)) do (kind, (need, only, _))
        users = sort!([index for index in written if any(reason -> reason.kind === kind, keys(rest[index]))]; by = index -> (length(reasons[index]), index))
        (REASON_ROWS[kind].text, REASON_ROWS[kind].plan, need, only, join(map(show_place, first(users, 3)), ", "))
    end
    write_table(io, ["Reason", "Why it stays", "Methods that need it", "Methods that need only it", "Examples"], rows; numbers = 3:4)
end

function write_areas(io::IO, program::ConvertedProgram, reasons, written, good, lower, upper)
    println(io, "## The parts of the program\n")
    rules = program.names.rules
    by_area = Dict{String, Vector{Int}}()
    foreach(index -> push!(get!(by_area, rules.area_of(relpath(program.definitions[index].definition.file, rules.root)), Int[]), index), written)
    rows = map(sort!(collect(by_area); by = first)) do (area, indices)
        counts = count_reasons(reason -> reason.kind, reasons, indices)
        accepted = count(in(good), indices)
        (string("`", area, "`"), length(indices), accepted, format_share(accepted, length(indices)), count(in(lower), indices), count(in(upper), indices),
         isempty(counts) ? "-" : string(REASON_ROWS[counts[1][1]].text, " (", counts[1][2][1], ")"))
    end
    write_table(io, ["Part", "Methods", "Accepted", "Share", "Can run, lower limit", "Can run, upper limit", "Most frequent reason"], rows; numbers = 2:6)
end

"""
The differences between the table and Giulia: a refusal of Giulia without a row, and a
refusal of the table for a definition that Giulia accepts. A row that is a limit of the
converter says nothing about Giulia, so it gives no difference.
"""
function find_differences(program::ConvertedProgram, answer::GiuliaAnswer)
    differences = Tuple{Int, String}[]
    for (index, verdict) in sort!(collect(answer.verdicts); by = first)
        converted = program.definitions[index]
        if is_accepted(converted)
            verdict.outcome === :refused && find_message_kind(verdict.message) === nothing && push!(differences, (index, verdict.message))
        elseif verdict.outcome === :accepted && !any(reason -> get_plan(reason.kind) == "the converter", keys(converted.reasons))
            push!(differences, (index, string("Giulia accepts it, and the table has: ", join(sort!([get_reason_text(reason) for reason in keys(converted.reasons)]), ", "))))
        end
    end
    return differences
end

function write_comparison(io::IO, program::ConvertedProgram, answer::GiuliaAnswer)
    println(io, "## The table against Giulia\n")
    println(io, "The converter gives to Giulia each definition that the table accepts, and also the refused methods.\n")
    outcomes = [:accepted, :blocked, :refused, :unknown]
    rows = map((true => "accepted by the table", false => "refused by the table")) do (wanted, name)
        verdicts = [verdict.outcome for (index, verdict) in answer.verdicts if is_accepted(program.definitions[index]) == wanted]
        (name, length(verdicts), [count(==(outcome), verdicts) for outcome in outcomes]...)
    end
    write_table(io, ["Definitions", "Sent", "Accepted by Giulia", "Blocked by an error of another definition", "Refused by Giulia", "Refused because another definition is not there"], rows)
    differences = find_differences(program, answer)
    println(io, "Differences without a cause: ", length(differences), ".\n")
    for (index, text) in first(differences, 40)
        definition = program.definitions[index].definition
        println(io, "- `", relpath(definition.file, program.names.rules.root), ":", definition.line, "`: ", text)
    end
    isempty(differences) || println(io)
end

function write_failures(io::IO, program::ConvertedProgram, answer::GiuliaAnswer)
    println(io, "## What the converter could not read\n")
    println(io, "Forms of the sources: ", length(program.failures), ". Errors of Giulia without a definition: ", length(answer.lost), ".")
    foreach(text -> println(io, "\n- ", text), [program.failures; answer.lost])
end

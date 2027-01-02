# Writes the report about a converted program as Markdown.
#
# The main numbers count the methods that a person wrote. A macro can make many methods
# from one line, so its methods have a row of their own in the first table.

"The order in which the report adds the plans of Giulia. The last four are no plans."
const PLAN_ORDER = ["A", "B", "C", "D", "operations", "macros", "E", "the converter", "another form", "a rule of Giulia", "no plan"]

"The rows of `PLAN_ORDER` that stay when Giulia has all its plans and the converter writes each form."
const REST_ORDER = ["another form", "a rule of Giulia", "no plan"]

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
        return Dict(something(find_message_reason(program, verdict.message), Reason(:other_form)) => 1)
    end
end

"The reason that a message of Giulia gives, or `nothing` when neither the library nor a row has it."
function find_message_reason(program::ConvertedProgram, message::String)
    gap = find_library_gap(program, message)
    gap === nothing || return Reason(:library_method, gap)
    kind = find_message_kind(message)
    return kind === nothing ? nothing : Reason(kind)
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

"The reasons of each definition, and the definitions that are accepted and that can run, with the lower and the upper limit."
function find_states(program::ConvertedProgram, answer::GiuliaAnswer)
    reasons = join_reasons(program, answer)
    good = Set(index for index in eachindex(program.definitions) if isempty(reasons[index]))
    return (; reasons, good, lower = find_runnable(program, good; needs_all = true), upper = find_runnable(program, good; needs_all = false))
end

function write_report(io::IO, program::ConvertedProgram, answer::GiuliaAnswer)
    definitions = program.definitions
    reasons, good, lower, upper = find_states(program, answer)
    written = findall(is_written_method, definitions)
    is_asked = has_verdicts(answer)
    println(io, "# What ", is_asked ? "Giulia" : "the converter", " accepts of ", program.part === nothing ? "" : string("the part `", program.part, "` of "), program.names.rules.name, "\n")
    println(io, "Made by `tool/converter` from the commit `", read_program_version(program.names.rules), "` of the program and the commit `", answer.version, "` of Giulia.\n")
    is_asked || println(io, "**Giulia did not get this program", join([""; something(program.names.rules.whole_program_limit, String[])], ": it "), ".** So each count says only what the table of the converter has no reason against.\n")
    println(io, "- **Accepted**: neither the table of the converter nor the checker of Giulia has a reason against the definition.")
    println(io, "- **Can run**: the definition is accepted, and so is all that it needs. The converter does not find which method a call selects, so this number has a lower and an upper limit.\n")
    program.part === nothing || println(io, "The part has its tests and each definition that they reach by the names in the code. All numbers are about these definitions.\n")
    write_kinds(io, definitions, good, lower, upper)
    write_source_forms(io, program)
    write_tests(io, program, good, lower, upper)
    write_stored_program(io, program, answer)
    write_replacements(io, program, answer)
    write_stored_values(io, program, answer)
    write_own_functions(io, program)
    write_log_count(io, program)
    write_missing_calls(io, program)
    write_plans(io, reasons, written)
    write_reasons(io, reasons, written)
    write_rest(io, program, reasons, written)
    write_details(io, "Functions of Julia", (:library_function,), reasons, written, 60)
    write_details(io, "Values that the library of Giulia does not take", (:library_method,), reasons, written, 60)
    write_details(io, "Types of Julia", (:library_type, :library_supertype), reasons, written, 40)
    write_details(io, "Macros, values and methods of Julia", (:library_macro, :library_value, :method_of_library, :method_of_language), reasons, written, 40)
    write_areas(io, program, reasons, written, good, lower, upper)
    is_asked && write_comparison(io, program, answer)
    write_failures(io, program, answer)
    return nothing
end

"The constants with the value that Julia computed, and what Giulia needs before it can compute each one. Without such a constant, nothing."
function write_stored_values(io::IO, program::ConvertedProgram, answer::GiuliaAnswer)
    isempty(answer.stored_values) && return nothing
    println(io, "## The constants with a value that Julia computed\n")
    println(io, "Giulia can not run the computation of these constants yet. So the function of each one gives the value that Julia computed on this machine. The list has the nearest definitions that Giulia does not take, with their reasons. The computation can also need one that is not among them, or leave one out.\n")
    for (index, missing_parts) in sort!(collect(answer.stored_values); by = first)
        definition = program.definitions[index]
        println(io, "- `", get_name(program.names, definition.thing), "` (", get_source_path(program.names.rules, definition.definition.file), ":", definition.definition.line, ")")
        foreach(part -> println(io, "  - ", part), first(missing_parts, 12))
        length(missing_parts) > 12 && println(io, "  - and ", length(missing_parts) - 12, " other definitions")
    end
    println(io)
    return nothing
end

"The functions of Julia that are functions of the program in Giulia, each with the count of its methods. Without such a function, nothing."
function write_own_functions(io::IO, program::ConvertedProgram)
    is_function(thing) = find_meaning(program.names, thing...).kind === :function
    things = sort!(filter!(is_function, collect(program.names.own_things)); by = get_label)
    counts = [count(converted -> converted.thing == thing && converted.definition.kind === :method, program.definitions) for thing in things]
    all(iszero, counts) && return nothing
    println(io, "## The functions of Julia that are functions of the program\n")
    println(io, "The program has methods of these functions, and Giulia does not have the functions. So the program has a function of its own for each one. Its call stops for a value that only a method of Julia takes. Neither the language nor the library calls its methods, as Julia does with `axes` and `promote_rule`. When the library gets a function with the same name, the methods go to that one.\n")
    write_table(io, ["Function", "Name in Giulia", "Methods"], [(string("`", get_label(thing), "`"), string("`", get_name(program.names, thing), "`"), count) for (thing, count) in zip(things, counts) if count > 0]; numbers = 3:3)
    return nothing
end

"The count of the lines of the log that the texts leave out. Without such a line, nothing."
function write_log_count(io::IO, program::ConvertedProgram)
    counts = [count_log_lines(program.names, converted.definition) for converted in program.definitions if is_accepted(converted) && !(:replacement in converted.forms)]
    sum(counts; init = 0) == 0 && return nothing
    println(io, "## The lines of the log\n")
    println(io, "The converter has no text for ", sum(counts), " lines such as `@warn` in ", count(>(0), counts), " accepted definitions, so they write nothing.\n")
    return nothing
end

function write_kinds(io::IO, definitions, good, lower, upper)
    println(io, "## The definitions\n")
    is_made(converted) = !(converted.definition.macro_name in (nothing, ADDED))
    groups = ["methods that a person wrote" => is_written_method,
        "methods that a macro of the program made" => converted -> converted.definition.kind === :method && is_made(converted),
        "methods that the converter added, and Julia does not have" => converted -> converted.definition.macro_name === ADDED,
        "structs" => converted -> converted.definition.kind === :struct,
        "abstract types" => converted -> converted.definition.kind === :abstract_type,
        "primitive types" => converted -> converted.definition.kind === :primitive_type,
        "constants" => converted -> converted.definition.kind === :constant,
        "functions without a method" => converted -> converted.definition.kind === :function_name,
        "other code at the top level" => converted -> converted.definition.kind === :other]
    write_table(io, ["Definitions", "All", "Accepted", "Share", "Can run, lower limit", "Can run, upper limit"], map(groups) do (name, belongs)
        indices = findall(belongs, definitions)
        accepted = count(in(good), indices)
        (name, length(indices), accepted, format_share(accepted, length(indices)), count(in(lower), indices), count(in(upper), indices))
    end)
end

"The words of the report for each state of `SourceResult`."
const SOURCE_STATES = [:source => "as in the source", :returning => "as in the source, but with a new `return`", :joined => "as in the source, but for some parts", :converted => "the text of the converter, because the two have no common shape",
    :refused => "the text of the converter, because Giulia refuses the form of the source", :stopped => "a body that only stops", :added => "no source: the converter or a person wrote them for Giulia"]

"How many definitions keep the form of their source, and what the others have in another form."
function write_source_forms(io::IO, program::ConvertedProgram)
    definitions = filter(converted -> !isempty(converted.text), program.definitions)
    isempty(definitions) && return nothing
    results = [write_source_form(program.names, converted) for converted in definitions]
    get_state(result) = result.state === :joined && !isempty(result.changes) && issubset(result.changes, RETURN_CHANGES) ? :returning : result.state
    println(io, "## The form of the source\n")
    println(io, "The text of a definition keeps the comments, the line breaks and the short forms of its source. These counts have the refused definitions too.\n")
    write_table(io, ["Text", "Definitions", "Methods that a person wrote"], [(text, count(result -> get_state(result) === state, results),
        count(((result, converted),) -> get_state(result) === state && is_written_method(converted), zip(results, definitions))) for (state, text) in SOURCE_STATES])
    counts = Dict{String, Vector{Int}}()
    for result in results, change in result.changes
        numbers = get!(() -> [0, 0], counts, change)
        numbers[1] += 1; numbers[2] += length(result.changes) == 1
    end
    messages = Dict{String, Int}()
    foreach(message -> (kind = replace(message, r"`[^`]*`" => "`…`"); messages[kind] = get(messages, kind, 0) + 1), values(program.names.refused_forms))
    if !isempty(messages)
        println(io, "Giulia refused a form of these definitions, so each one got an older form or the text of the converter. The first message says why.\n")
        write_table(io, ["Message", "Definitions"], sort!(collect(messages); by = ((kind, number),) -> (-number, kind)))
    end
    isempty(counts) && return nothing
    println(io, "A definition with some other parts has at least one of these. The last column counts the definitions that have only this one.\n")
    write_table(io, ["Another form", "Definitions", "Only this"], [(change, numbers...) for (change, numbers) in sort!(collect(counts); by = ((change, numbers),) -> (-numbers[1], change))])
    return nothing
end

"The start of a call of a support function that stands for a call with a dot."
const OLDER_DOTTED_CALL = r"\b(?:broadcast_values|broadcast_to_type|write_point_values!)\("

"""
The places where the program calls a support function and not the call with a dot of Julia, such as `f.(items)`, although Giulia has this form. Each place is a gap of
Giulia, and the message says why Giulia refused the definition with the form of Julia.
"""
function write_older_dotted_calls(io::IO, program::ConvertedProgram)
    isdisjoint(("_get_dotted_item", "_assign_dotted!"), program.names.library.language_names) && return nothing
    rows = [(string("`", get_definition_name(program.names, converted.definition, converted.thing), "`"), string("`", replace(strip(line), "|" => "\\|"), "`"),
            get(program.names.refused_forms, get_refusal_key(converted), "the converter has no text with the form of Julia"))
        for converted in program.definitions if converted.definition.macro_name !== ADDED for line in eachsplit(converted.text, '\n') if occursin(OLDER_DOTTED_CALL, line)]
    isempty(rows) && return nothing
    println(io, "## The calls with a dot that do not have the form of Julia\n")
    println(io, "Giulia refused the definition with `f.(items)` or `items .= values`, so these lines call a function of the converter.\n")
    write_table(io, ["Definition", "Line", "Message"], rows; numbers = [])
    return nothing
end

"The tests, by the function of the program in Julia that they come from. Without tests, nothing."
function write_tests(io::IO, program::ConvertedProgram, good, lower, upper)
    origins = program.names.tests
    by_origin = Dict{Symbol, Vector{Int}}()
    for (index, converted) in enumerate(program.definitions)
        converted.thing !== nothing && haskey(origins, converted.thing) && push!(get!(by_origin, origins[converted.thing].name, Int[]), index)
    end
    isempty(by_origin) && isempty(program.names.left_out_checks) && return nothing
    println(io, "## The tests\n")
    println(io, "A test set that uses no variable of the function around it is a test of its own in Giulia. So one function of Julia gives several tests.\n")
    julia_tests = program.names.rules.parts[program.part].julia_tests
    isempty(julia_tests) || println(io, "These functions ask about Julia itself, so only Julia runs them, and no count here has them: ", join((string("`", name, "()`") for name in julia_tests), ", "), ".\n")
    sum_checks(indices) = sum(index -> count_checks(program.definitions[index].definition.form), indices; init = 0)
    make_row(name, indices) = (name, length(indices), count(in(good), indices), sum_checks(indices), sum_checks(filter(in(good), indices)),
        sum_checks(filter(in(lower), indices)), sum_checks(filter(in(upper), indices)))
    rows = Any[make_row(string("`", name, "`"), indices) for (name, indices) in sort!(collect(by_origin); by = pair -> string(first(pair)))]
    push!(rows, make_row("all", reduce(vcat, values(by_origin); init = Int[])))
    write_table(io, ["Function of Julia", "Tests", "Accepted", "Checks", "Checks in the accepted tests", "In tests that can run, lower limit", "Upper limit"], rows)
    write_left_out_checks(io, program.names.left_out_checks)
    return nothing
end

"The calls that no method takes, each with its place and its cause. Without such a call, nothing."
function write_missing_calls(io::IO, program::ConvertedProgram)
    causes = program.names.missing_calls
    get_place(definition) = string(get_source_path(program.names.rules, definition.file), ":", definition.line)
    rows = [(string("`", replace(text, '\n' => ' ', '|' => "\\|"), "`"), get_place(converted.definition), cause) for converted in program.definitions for (text, cause) in causes if occursin(text, converted.text)]
    isempty(rows) && return nothing
    println(io, "## The calls that no method takes\n")
    println(io, "No method takes these calls, so Giulia refuses them before the run. In the text, `call_in_run` makes each of them: it throws the `MethodError` of Julia, and the rest of the definition runs. ",
        "A call goes back to the form of the source when a package with a method for it comes into the program.\n")
    write_table(io, ["Call", "Definition", "Cause"], sort!(rows; by = row -> row[2:3]); numbers = ())
    return nothing
end

"The checks that a macro refuses code, which the tests in Giulia do not have. Without such checks, nothing."
function write_left_out_checks(io::IO, left_out::Vector{LeftOutCheck})
    isempty(left_out) && return nothing
    println(io, "These checks ask whether a macro of the program refuses wrong code. In Giulia, the macros run before the conversion, so the converter leaves out these checks: ",
        length(left_out), ". It ran each macro, and each one refused the code as the check says. The tests in Julia still have them.\n")
    write_table(io, ["Function of Julia", "Test set", "Macro", "Expected"],
        [(string("`", left.test[2], "`"), join((something(title, "-") for title in left.titles), ": "), string("`", left.check.macro_name, "`"), string("`", left.check.expected, "`")) for left in left_out]; numbers = ())
    return nothing
end

"The definitions that the branch of a store gets, and the accepted ones that it does not get."
function write_stored_program(io::IO, program::ConvertedProgram, answer::GiuliaAnswer)
    isempty(answer.kept) && return nothing
    kept = Set(answer.kept)
    left_out = [index for (index, converted) in enumerate(program.definitions) if is_accepted(converted) && !(index in kept) && !(haskey(answer.verdicts, index) && answer.verdicts[index].outcome === :refused)]
    println(io, "## The program in the store\n")
    println(io, "- Definitions in the branch `", program.names.rules.branch, "`: ", length(kept), ".")
    println(io, "- Types that Giulia does not accept yet, with an abstract type in their place: ", length(answer.stand_ins),
        ". So Giulia can check the methods that name them. No value has such a type.")
    get_method_name(index) = get_definition_name(program.names, program.definitions[index].definition, program.definitions[index].thing)
    whole = sort!([(get_method_name(index), verdict.message) for (index, verdict) in answer.stopping_methods if !(index in answer.partial_methods)])
    isempty(whole) || println(io, "- Refused methods that have a body here that only stops, so that the tests can run: ", length(whole), ". The table below has their reasons.")
    partial = sort!(map(get_method_name, collect(answer.partial_methods)))
    isempty(partial) || println(io, "- Refused methods that work here until a run reaches a statement without a text: ", length(partial), ": ", join((string("`", name, "`") for name in partial), ", "), ".")
    println(io, "- Accepted definitions that stay out: ", length(left_out),
        ". A later definition has the same name and types, a method has the name of a type that Giulia does not accept, or the code asks a value for a type that is not there.\n")
    make_cell(text) = string("`", replace(first(text, 300), "|" => "\\|", "`" => "'", "\n" => " "), "`")
    isempty(whole) || write_table(io, ["Method that only stops", "Reason"], [(make_cell(name), make_cell(message)) for (name, message) in whole]; numbers = 1:0)
    return nothing
end

"The message of Giulia against the text of a replacement, or `nothing`."
function find_replacement_refusal(program::ConvertedProgram, answer::GiuliaAnswer, use::ReplacementUse)
    index = findfirst(converted -> converted.thing == use.thing && converted.text == use.replacement.text, program.definitions)
    verdict = index === nothing ? nothing : get(answer.verdicts, index, nothing)
    return verdict === nothing || verdict.outcome !== :refused ? nothing : verdict.message
end

"What the run found about each replacement of the rules. Without replacements, nothing."
function write_replacements(io::IO, program::ConvertedProgram, answer::GiuliaAnswer)
    isempty(program.replacements) && return nothing
    println(io, "## The replacements\n")
    println(io, "A replacement is a definition that Giulia has in a form of its own. An old one replaces a definition that changed. The converter does not use it, and refuses the definition. A person then compares both forms, and writes the hash of today into the replacement. An added constant is one that only the replacements need.\n")
    states = Dict(:used => "used", :old => "**old**", :unknown => "**no definition has this name**")
    rows = map(program.replacements) do use
        refusal = use.state === :used ? find_replacement_refusal(program, answer, use) : nothing
        state = refusal === nothing ? is_added(use.replacement) && use.state === :used ? "added" : states[use.state] : string("**refused by Giulia**: ", refusal)
        (string("`", use.replacement.definition, "`"), state, isempty(use.hash) ? "-" : string("`", use.hash, "`"), use.replacement.reason, string("`", get_place(use.replacement), "`"))
    end
    write_table(io, ["Definition", "State", "Hash of today", "Reason", "Place"], rows; numbers = 1:0)
    return nothing
end

function write_plans(io::IO, reasons, written)
    println(io, "## The plans of Giulia\n")
    println(io, "The last two columns give the share of the written methods that are accepted when Giulia has this plan and each one above it. The last column does not count the missing functions, types, values and macros of Julia.\n")
    println(io, "The plan *operations* is `an-operation-is-a-call-of-a-function.md`. Four rows are no plans. *The converter*: Giulia has a form for it, and the converter does not write it yet. *Another form*: the program gets another form at these places, or a replacement. *A rule of Giulia*: the plans say that the language refuses it, so the program or the rule must change. *No plan*: no plan names it.\n")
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
    isempty(rows) && return nothing
    println(io, "## ", title, "\n")
    println(io, length(rows), " names. The table has the ", min(limit, length(rows)), " that most methods need.\n")
    write_table(io, ["Name", "Methods that need it", "Methods that need only it", "Places"], [(string("`", replace(name, "|" => "\\|"), "`"), count...) for (name, count) in first(rows, limit)])
end

"What stays refused when all plans of Giulia are done, with some places. It shows what to change in the program or in Giulia."
function write_rest(io::IO, program::ConvertedProgram, reasons, written)
    println(io, "## What stays when all plans are done\n")
    println(io, "The numbers count only the reasons of this table, as if Giulia had all its plans and the converter wrote each form. Each row names up to three methods, and first those with the fewest reasons.\n")
    rest = [filter(row -> get_plan(first(row).kind) in REST_ORDER, found) for found in reasons]
    show_place(index) = (definition = program.definitions[index].definition; string("`", get_source_path(program.names.rules, definition.file), ":", definition.line, "`"))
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
    foreach(index -> push!(get!(by_area, rules.area_of(get_source_path(rules, program.definitions[index].definition.file)), Int[]), index), written)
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

Giulia does not check each call of a method that it accepts, such as one in code that can
never run. So a call of a missing function gives no difference, and neither does a call that no
method of the library takes: the converter reads the library from its files. A method that the
program adds to a missing function is no call, so it gives a difference.
"""
function find_differences(program::ConvertedProgram, answer::GiuliaAnswer)
    differences = Tuple{Int, String}[]
    is_missing(converted, reason) = reason.kind === :library_method ||
        is_function_reason(reason) && reason.detail in answer.missing_functions && (converted.thing === nothing || string(converted.thing[2]) != reason.detail)
    for (index, verdict) in sort!(collect(answer.verdicts); by = first)
        converted = program.definitions[index]
        if is_accepted(converted)
            verdict.outcome === :refused && find_message_reason(program, verdict.message) === nothing && push!(differences, (index, verdict.message))
        elseif verdict.outcome === :accepted && !any(reason -> get_plan(reason.kind) == "the converter", keys(converted.reasons))
            texts = sort!([get_reason_text(reason) for reason in keys(converted.reasons) if !is_missing(converted, reason)])
            isempty(texts) || push!(differences, (index, string("Giulia accepts it, and the table has: ", join(texts, ", "))))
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
        println(io, "- `", get_source_path(program.names.rules, definition.file), ":", definition.line, "`: ", text)
    end
    isempty(differences) || println(io)
end

function write_failures(io::IO, program::ConvertedProgram, answer::GiuliaAnswer)
    println(io, "## What the converter could not read\n")
    println(io, "Forms of the sources: ", length(program.failures), ". Errors of Giulia without a definition: ", length(answer.lost), ".")
    foreach(text -> println(io, "\n- ", text), [program.failures; answer.lost])
end

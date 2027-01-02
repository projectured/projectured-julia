# Gives a converted program to Giulia, and reads what Giulia says about each definition.
#
# A store first gets the library of Giulia, and the program starts with it. The command
# `giulia set <branch> --from <program> --whole` takes all definitions of the program as one text.
# When the reader of Giulia refuses a definition, it stores nothing and names each such
# definition. So the converter sends the program again without them, and the checker of
# Giulia then says what it refuses.
#
# The converter works in branches of its own, whose names start with `converter-`. The branch that
# the rules name gets the program in one step, when Giulia takes it.

"""
What Giulia says about one definition:

- `:accepted`,
- `:refused`, with its first message,
- `:blocked`, when it has no error of its own and needs a definition with an error, also
  through other definitions. The checker of Giulia does not know the types behind such a
  call.
- `:unknown`, when Giulia only says that another definition is not there. A method that
  reads a field of a missing struct is such a case too.
"""
struct GiuliaVerdict
    outcome::Symbol
    message::String
end

"""
What Giulia says about a program.

- `version`: the version of Giulia.
- `verdicts`: an entry for each definition that the converter sent, by its index.
- `lost`: each error of the last answer of Giulia whose definition the converter did not find.
- `kept`: the definitions that the branch of the rules has, by their indices.
- `stand_ins`: the types that an abstract type stands for in this program.
- `missing_functions`: the functions of Julia that the table refuses and that Giulia does not have.
- `stored_values`: the constants with the value that Julia computed, by their indices, each with the
  definitions that Giulia does not take and that the computation needs.
- `stopping_methods`: the methods whose body stops, by their indices, each with the verdict about its own body.
- `partial_methods`: those of them that work until a run reaches a statement without a text.
- `own_definitions`: the same methods with their own body, and the functions without a method, by their indices.
"""
struct GiuliaAnswer
    version::String
    verdicts::Dict{Int, GiuliaVerdict}
    lost::Vector{String}
    kept::Vector{Int}
    stand_ins::Vector{Thing}
    missing_functions::Set{String}
    stored_values::Dict{Int, Vector{String}}
    stopping_methods::Dict{Int, GiuliaVerdict}
    partial_methods::Set{Int}
    own_definitions::Dict{Int, ConvertedDefinition}
end

GiuliaAnswer(version, verdicts, lost, kept = Int[], stand_ins = Thing[], missing_functions = Set()) =
    GiuliaAnswer(version, verdicts, lost, kept, stand_ins, missing_functions, Dict(), Dict(), Set(), Dict())

"Whether Giulia got the program. Without a verdict, only the converter says something about it."
has_verdicts(answer::GiuliaAnswer) = !isempty(answer.verdicts)

"The version of Giulia that the checkout with the file `giulia_file` has."
read_giulia_version(giulia_file::String) = readchomp(`git -C $(dirname(giulia_file)) rev-parse --short HEAD`)

"The commit of the folder of a program, or `none` for installed packages, which have no repository."
read_program_version(rules::ProgramRules) = success(`git -C $(rules.root) rev-parse`) ? readchomp(`git -C $(rules.root) rev-parse --short HEAD`) : "none"

"The file with the commit of Giulia that the table fits and that the daily run uses."
const FIXED_COMMIT_FILE = joinpath(@__DIR__, "..", "giulia-commit")

"The first line of a run with Giulia. It says whether the version is the fixed commit, because a run with another one proves nothing for the daily run."
function describe_giulia_version(version::AbstractString, fixed::AbstractString = readchomp(FIXED_COMMIT_FILE))
    return string("Giulia ", version, startswith(fixed, version) ? ", the fixed commit" : string(", which is not the fixed commit ", first(fixed, length(version))))
end

"""
Give the program to Giulia. `giulia_file` is the file `giulia` that a checkout of Giulia builds in its root folder.

The branch of the rules in the store `store` gets the program. A server that runs for the store gets the requests, and without
one a server runs until the end. Without `store`, the converter makes a store for this call, which goes away with its end.

First come the definitions that the table accepts. The converter takes away what the
checker refuses, until Giulia refuses none of them. This is the program of the branch. Another request has the refused methods
too, to find a row of the table that is old. No request has a method with the name of an
abstract type, because Giulia then refuses the text as a whole.

With `stops`, each method that Giulia does not take has a body that only stops, as
[`StoppingMethod.jl`](StoppingMethod.jl) says. This is a program for a run, and not for a count.
"""
function ask_giulia(program::ConvertedProgram, giulia_file::String; store::Union{String, Nothing} = nothing, stops::Bool = false)
    answer = GiuliaAnswer(read_giulia_version(giulia_file), Dict(), [])
    judge(command) = judge_program!(answer, program, command; stops)
    if store !== nothing
        command = joinpath(store, "giulia")
        has_server(command) ? judge(command) : run_giulia_server(judge, giulia_file, store) || error("the server of Giulia does not start for ", store)
        return answer
    end
    mktempdir() do parent
        for attempt in 1:5
            run_giulia_server(judge, giulia_file, joinpath(parent, string("store-", attempt))) && return nothing
        end
        error("the server of Giulia does not start")
    end
    return answer
end

"""
The file with the output of the server for the store in `folder`. It stands beside the store. With the variable `SERVER_OUTPUT` of the
environment, it stands in the folder that the variable names, so it stays when the store goes away.
"""
function get_output_file(folder::String)
    haskey(ENV, "SERVER_OUTPUT") || return string(folder, "-output.txt")
    return joinpath(mkpath(ENV["SERVER_OUTPUT"]), string(replace(strip(folder, '/'), '/' => '_'), "-output.txt"))
end

"The end of what the server for the store in `folder` wrote."
function read_last_output(folder::String)
    file = get_output_file(folder)
    return isfile(file) ? last(read(file, String), 3000) : ""
end

"Whether a server runs for the store with this command. Without one, the exit code of a command is 100."
has_server(command::String) = isfile(command) && run(pipeline(ignorestatus(`$command list main`); stdout = devnull, stderr = devnull)).exitcode != 100

"""
Start a server for the store in `folder`, call `ask` with the file of its command, and stop
the server. The result is `false` when the server does not start. The server gives each new
thing a random key, and the order of its checks follows the keys. So a fixed seed is
necessary for two reports with the same numbers. The variable `GIULIA_SEED` of the
environment gives another seed, to test that the numbers do not depend on the order.
"""
function run_giulia_server(ask, giulia_file::String, folder::String)
    # The server writes its faults into its output at each time. A pipe that nobody reads stops it, so the output is a file.
    output = get_output_file(folder)
    write(output, "")                                  # an earlier server of the store wrote that it is ready
    command = addenv(Cmd(`$giulia_file start $folder`; dir = dirname(giulia_file)), "GIULIA_SEED" => get(ENV, "GIULIA_SEED", "1"))
    server = run(pipeline(command; stdout = output, stderr = output, append = true); wait = false)
    try
        while !occursin("The server is ready", read(output, String))
            process_exited(server) && return false
            sleep(0.02)
        end
        ask(joinpath(folder, "giulia"))
        return true
    catch
        println(stderr, "The last output of the server of Giulia:\n", read_last_output(folder))
        rethrow()
    finally
        kill(server); wait(server)
    end
end

"The branch with the program of the last request."
const TRIAL_BRANCH = "converter-trial"

"The start of the name of each branch with the trial program and the own text of one method that only stops. A branch with the name of a deleted one gets its process, and the first change there reads the whole program again. So each of these branches has a number."
const METHOD_BRANCH = "converter-method"

"The branch with the library of Giulia and the support functions."
const LIBRARY_BRANCH = "converter-library"

"The name from which each new definition gets its long number, together with its own name. So a definition has the same number in each new store."
const NUMBER_SOURCE = "converter"

"""
The program of the trial branch over all rounds. `number` is the program that Giulia took last, or the one from which the branch starts.
`other_text` is the text of the branch `start`, which stands behind the definitions in each request.
While methods come back alone, `branch` names the branch with the program that Giulia took last, and `method_count` is the count of the branches for one method.
"""
mutable struct TrialProgram
    const command::String
    const start::String
    const other_text::String
    number::Int
    branch::String
    method_count::Int
end

TrialProgram(command::String, start::String, number::Int) = TrialProgram(command, start, read_branch_text(command, start), number, TRIAL_BRANCH, 0)

"The text of a branch, as `show` prints it below its first line, which names the program."
read_branch_text(command::String, branch::String) = String(last(split(read(`$command show $branch`, String), '\n'; limit = 2)))

"The names of the branches of a store."
list_branches(command::String) = String[branch["branch"] for branch in ask_command(command, ["branches"])["branches"]]

"""
Make the trial branch, and give its program. It starts from the program that the branch of the rules has, so Giulia checks only what
differs. Without this branch, it starts from the library. A conversion that did not come to its end left branches, which go away.
"""
function start_trial(program::ConvertedProgram, command::String)
    start, branch = get_start_branch(program), program.names.rules.branch
    branches = list_branches(command)
    for left in filter(name -> name == TRIAL_BRANCH || any(head -> startswith(name, string(head, '-')), (METHOD_BRANCH, QUESTION_BRANCH)), branches)
        ask_command(command, ["delete-branch", left])
    end
    branch in branches || return TrialProgram(command, start, ask_for_program(command, ["branch", TRIAL_BRANCH, start]))
    ask_for_program(command, ["branch", TRIAL_BRANCH, branch])
    return TrialProgram(command, start, ask_for_program(command, ["merge", start, TRIAL_BRANCH]))
end

"""
Give the branch of the rules the program of the trial branch. This is one step of the store: the branch has the old program or the new one, also when
the process ends here. The trial branch started from the branch of the rules, so the merge only moves the branch, and it keeps an edit that somebody made
there during the conversion, or names the conflict.
"""
function give_program(program::ConvertedProgram, command::String)
    branch = program.names.rules.branch
    return ask_for_program(command, branch in list_branches(command) ? ["merge", TRIAL_BRANCH, branch] : ["branch", branch, TRIAL_BRANCH])
end

"""
Send a command that gives a branch a program, and return the number of this program. The errors of its definitions belong to it, so they are no error
here. A merge with conflicts changes nothing, and its answer has the number of the old program.
"""
function ask_for_program(command::String, arguments; input = "")
    # The answer to a large merge leaves out its changes, and only the number of the program matters here.
    answer = read_json(run_request(command, arguments, input, compute_time_limit(input)))
    answer isa Dict && haskey(answer, "program") && !haskey(answer, "conflicts") || error("`giulia ", join(arguments, ' '), "` gives no program: ", first(string(answer), 1000))
    return answer["program"]::Int
end

"""
Put the library of Giulia and the support functions into their branch. Giulia takes the files of the last commit of the library, so other files in the
folder are an error. A store that has the library keeps it, and another library than that of the store is an error: a store also keeps its version of Giulia.
"""
function load_library(command::String, library::GiuliaLibrary)
    isempty(library.folder) && return nothing
    isempty(readchomp(`git -C $(library.folder) status --porcelain .`)) || error("the library of Giulia in ", library.folder, " has changes without a commit")
    answer = ask_command(command, ["load", library.folder, LIBRARY_BRANCH])
    haskey(answer, "program") && isempty(answer["errors"]) || error("the store does not take the library of Giulia. A new version of Giulia needs a store in a new folder. The answer: ", first(string(answer), 1000))
    # The groups of an earlier conversion have the older support functions.
    groups = split(read_branch_text(command, LIBRARY_BRANCH), r"^(?=# group )"m)
    text = string(join(filter(!startswith(string("# group ", SUPPORT_GROUPS)), groups)), "\n", get_support_text(library))
    answer = ask_command(command, ["set", LIBRARY_BRANCH, "--from", string(answer["program"]), "--whole", "--numbers-of", NUMBER_SOURCE, "--all"]; input = text)
    haskey(answer, "program") && isempty(answer["errors"]) || error("Giulia refuses the support functions of the converter: ", first(string(get(answer, "errors", answer)), 1000))
    return nothing
end

"Give the program to the server with this command, and write what it says into `answer`. The branch of the rules gets the program."
function judge_program!(answer::GiuliaAnswer, program::ConvertedProgram, command::String; stops::Bool = false)
    load_library(command, program.names.library)
    trial = start_trial(program, command)
    stops && stop_unconverted_methods!(answer, program)
    stops && stop_users_of_lost_names!(answer, program)
    verdicts = answer.verdicts
    can_send(converted) = !isempty(converted.text) && converted.definition.kind !== :other &&
        !any(reason -> reason.kind === :method_of_abstract_type, keys(converted.reasons))
    accepted = [index for (index, converted) in enumerate(program.definitions) if can_send(converted) && is_accepted(converted)]
    kept, stand_ins = judge_definitions!(answer, program, accepted, accepted, trial; keeps_refused = false, stops)
    stored = store_missing_values!(answer, program, kept, command)
    if !isempty(stored)
        kept, stand_ins = judge_definitions!(answer, program, union(accepted, stored), sort!(union(kept, stored)), trial; keeps_refused = false, stops)
    end
    # The first answers can also leave out a definition, such as a test, because of another one that has its own text again.
    restored = restore_stopped_methods!(answer, program)
    if stops && !(isempty(restored) && issubset(accepted, kept))
        every = sort!(union(accepted, stored))
        kept, stand_ins = judge_definitions!(answer, program, every, every, trial; keeps_refused = false, stops)
    end
    stops && restore_accepted_methods!(answer, program, trial)
    append!(answer.kept, kept)
    merge!(verdicts, answer.stopping_methods)
    append!(answer.stand_ins, sort!(collect(stand_ins); by = thing -> get_thing_key(program.names, thing)))
    give_program(program, command)
    # These questions are only for a count, and a program with `stops` is for a run.
    stops || judge_refused_definitions!(answer, program, trial, can_send, kept)
    ask_command(command, ["delete-branch", TRIAL_BRANCH])
    return nothing
end

"Ask Giulia about the methods that the table refuses, next to the definitions `kept` of the program, and about the functions of Julia that the table does not have."
function judge_refused_definitions!(answer::GiuliaAnswer, program::ConvertedProgram, trial::TrialProgram, can_send, kept::Vector{Int})
    verdicts = answer.verdicts
    good = filter(index -> verdicts[index].outcome in (:accepted, :blocked), kept)
    refused = [index for (index, converted) in enumerate(program.definitions) if can_send(converted) && !is_accepted(converted) && converted.definition.kind === :method]
    judge_definitions!(answer, program, refused, [good; refused], trial; keeps_refused = true)
    names = unique(reason.detail for converted in program.definitions for reason in keys(converted.reasons) if is_function_reason(reason))
    union!(answer.missing_functions, find_missing_functions(program, sort!(names), trial.command))
    return nothing
end

"""
Whether `reason` names a function of Julia that the table refuses: one without a row of its
own, or one that belongs to a feature, such as `nfields`.
"""
is_function_reason(reason::Reason) = occursin(r"^\w+!?$", reason.detail) && reason.kind in (:library_function, get(FUNCTION_REASONS, Symbol(reason.detail), :library_function))

"""
The functions of `names` that Giulia does not have. A method without an error proves nothing
about the functions that it calls: when an operation has an error in one of its own methods,
Giulia does not check what follows. So a text with one call of each function asks for them.
"""
function find_missing_functions(program::ConvertedProgram, names::Vector{String}, command::String)
    while !isempty(names)
        text = join(string("function ask_", index, "()\n    return ", name, "()\nend\n\n") for (index, name) in enumerate(names))
        answer = send_text(command, text, get_start_branch(program))
        haskey(answer, "errors") || error("Giulia refuses the question for its functions: ", first(string(answer), 1000))
        if haskey(answer, "program")
            return [found[1] for entry in answer["errors"] for found in (match(MISSING_FUNCTION, entry["message"]),) if found !== nothing]
        end
        # The reader refuses such a call of a function that it knows.
        known = Set(div(entry["line"] - 1, 4) + 1 for entry in answer["errors"])
        names = names[filter(!in(known), eachindex(names))]
    end
    return String[]
end

"The branch from which each trial starts."
get_start_branch(program::ConvertedProgram) = isempty(program.names.library.folder) ? "main" : LIBRARY_BRANCH

"""
Send the definitions `indices`, and write down the verdict of Giulia for each one of
`judged`. The result has the definitions of the last text and the types that an abstract
type stands for in it.

The reader of Giulia stores nothing when it refuses a definition, so the converter sends the
text again without it. Without `keeps_refused`, it also does so for a definition that the
checker refuses. When the message asks for another form, the text has this form the next time. A
refused definition that needs such a changed one, also through others, waits for the next answer.
With `stops`, a refused method gets a body that only stops, and an error about a definition that is not there refuses a method too.
A method with a lasting error ([`is_lasting_message`](@ref)) then stops at once.
`judge_program!` then gives each stopped method its text one more time.

Each round gives a definition another form, stops one or leaves one out, so the rounds end. A round that changes nothing
is an error, which names the definitions that Giulia still refuses, because the next answer is the same.
"""
function judge_definitions!(result::GiuliaAnswer, program::ConvertedProgram, judged::Vector{Int}, indices::Vector{Int}, trial::TrialProgram; keeps_refused::Bool, stops::Bool = false)
    judged = Set(judged); verdicts = result.verdicts
    indices = keep_last_slots(program, indices)
    round_count = 0
    while true
        round_count += 1; start = time()
        stand_ins = find_missing_types(program, indices)
        missing_names = find_missing_type_names(program, indices, stand_ins)
        sent = filter(index -> !(program.definitions[index].thing in stand_ins) && !tests_missing_type(program.definitions[index], missing_names), indices)
        text, places = join_texts(program, sent, stand_ins)
        answer = send_program!(trial, text)
        haskey(answer, "errors") || error("Giulia refuses the program: ", first(string(answer), 1000))
        is_missing(message) = misses_definition(program, message)
        lines = Dict{Int, Vector{Int}}()
        messages = find_errors!(is_missing, result.lost, program, sent, places, answer["errors"]; lines)
        errors = Dict(index => first(found) for (index, found) in messages)
        write_round_line(stderr, round_count, length(sent), length(errors), time() - start)
        for (index, message) in errors
            index in judged && (verdicts[index] = GiuliaVerdict(is_missing(message) ? :unknown : :refused, message))
        end
        defined = keeps_refused || isempty(stand_ins) ? nothing : find_defined_things(program, stand_ins)
        refused = Set(index for (index, message) in errors if !haskey(answer, "program") || stops || !is_missing(message) || defined !== nothing && takes_stand_in(program, index, defined))
        if haskey(answer, "program") && (keeps_refused || isempty(refused))
            blocked = find_blocked(program, sent, keys(errors))
            foreach(index -> index in judged && !haskey(errors, index) && (verdicts[index] = GiuliaVerdict(index in blocked ? :blocked : :accepted, "")), sent)
            return sent, stand_ins
        end
        isempty(refused) && error("Giulia refuses a text that is no definition: ", first(string(answer["errors"]), 1000))
        changed = keeps_refused ? Set{Int}() : write_other_forms!(program, sent, refused, messages)
        # A call of a method with an error has no complete type, also through methods without an error. So an error of a caller can go away with the other form of the method.
        waiting = haskey(answer, "program") ? find_blocked(program, sent, changed; with_library = true) : Set{Int}()
        # With `stops`, a method with a lasting error waits for nothing. Each round that keeps such a method hides the errors of its callers.
        given = stops ? Set(get_name(program.names, program.definitions[index].thing) for index in sent if program.definitions[index].thing !== nothing) : Set{String}()
        lasting = Set(index for index in refused if stops && any(message -> is_lasting_message(message, program.definitions[index].text, given), messages[index]))
        setdiff!(refused, changed, setdiff(waiting, lasting))
        stops && haskey(answer, "program") && setdiff!(refused, setdiff(find_waiting_callers(program, sent, refused), lasting))
        lost = filter(index -> lose_table_values!(program, index, lines[index]) || stops && lose_start_values!(program, index, messages[index]), refused)
        setdiff!(refused, lost)
        isempty(changed) && isempty(refused) && isempty(lost) && error("Giulia still refuses these definitions, and this round changes nothing: ", join_refused_names(program, errors))
        stops && filter!(index -> !stop_method!(result, program, index, GiuliaVerdict(is_missing(errors[index]) ? :unknown : :refused, errors[index])), refused)
        indices = filter(index -> !(index in refused), indices)
    end
end

"""
Whether no other form of a called method changes `message` about the definition with this `text`. It names a form that Giulia does not
have, or a name that is not there. A name of `given`, which has the names of the definitions in the program, can come back with its
definition. A message about a name to which the text itself gives a value or a body is no message about a missing name.
"""
function is_lasting_message(message::String, text::String, given)
    found = match(LASTING_MESSAGE, message)
    found === nothing && return false
    name = found[1]
    return name === nothing || !(name in given) && !occursin(Regex(string("\\bfunction \\Q", name, "\\E\\(|^\\s*\\Q", name, "\\E(?:(?:::|\\()[^=\\n]*)? = "), "m"), text)
end

"A round with fewer definitions takes only some seconds, so it writes no line."
const LARGE_ROUND = 1000

"Write a line about a round with a large program. So a person sees in a run of some minutes how far it is."
function write_round_line(io::IO, round_count::Int, sent_count::Int, refused_count::Int, seconds::Real)
    sent_count < LARGE_ROUND && return nothing
    println(io, Libc.strftime("%H:%M:%S", time()), " round ", round_count, ": ", sent_count, " definitions asked, ", refused_count, " refused, ", round(Int, seconds), " s")
    flush(io)
    return nothing
end

"The names of the definitions with an error, each with its message, for the error of a round that changes nothing."
join_refused_names(program::ConvertedProgram, errors::Dict{Int, String}) =
    join((string(get_definition_name(program.names, program.definitions[index].definition, program.definitions[index].thing), ": ", first(errors[index], 200)) for index in sort!(collect(keys(errors)))), "; ")

"""
Convert each definition of `refused` again that has a message that asks for another form. The result has
the definitions that changed. One answer can name many variables of a definition, so a definition that
changes gets the forms of all its messages at the same time.

When methods of one function call this function, directly or through a helper, Giulia names one of them in each answer.
So all methods of [`find_circle_methods`](@ref) get a written result type at the same time. A method that gives a closure to a function of such a circle
keeps its form, and only the methods of this function get the type. The same is true for a constructor that gets a closure, which the message names with its slot.
"""
function write_other_forms!(program::ConvertedProgram, sent::Vector{Int}, refused::Set{Int}, messages)
    definitions = program.definitions
    changed = Set{Int}(add_missing_values!(program, refused, messages))
    for index in setdiff(refused, changed)
        tried = Set{Set{Symbol}}()
        foreach(message -> find_message_kind(message) !== :closure_circle && write_other_form!(program, index, message, tried) && push!(changed, index), messages[index])
    end
    circles = Dict(definitions[index].thing => first(messages[index]) for index in refused if find_message_kind(first(messages[index])) === :result_type)
    for index in find_circle_methods(program, sent, keys(circles))
        write_other_form!(program, index, circles[definitions[index].thing]) && push!(changed, index)
    end
    for index in refused, message in messages[index], name in find_closure_takers(program.names, message)
        # An answer can name many methods that give a closure to the same function. The first one changes the function, and each other one waits for the next answer too.
        takers = find_circle_methods(program, sent, [name])
        union!(changed, filter(taker -> !(taker in changed) && write_other_form!(program, taker, message), takers))
        isdisjoint(takers, changed) || push!(changed, index)
    end
    callers = Dict{String, Vector{Int}}()                   # the slot of a method that gets a closure, with the methods that give one
    for index in setdiff(refused, changed), message in messages[index]
        found = match(CLOSURE_CIRCLE_MESSAGE, message)
        found === nothing || push!(get!(Vector{Int}, callers, normalize_slot(found[1])), index)
    end
    for taker in (isempty(callers) ? Int[] : sent)
        definitions[taker].definition.kind === :method && !(:replacement in definitions[taker].forms) || continue
        givers = get(callers, compute_slot(definitions[taker]), Int[])
        isempty(givers) || !give_forms!(program, taker, (:result_type,)) || union!(changed, givers, taker)
    end
    foreach(index -> index in changed || !leave_new_form!(program, index, first(messages[index])) || push!(changed, index), refused)
    return changed
end

"The functions that get a closure in a circle of methods, which the message names. The list is empty for another message."
function find_closure_takers(names::ProgramNames, message::String)
    found = match(CLOSURE_CIRCLE_MESSAGE, message)
    found === nothing && return Thing[]
    return [need.thing for need in find_named_things(names, join((name[1] for name in eachmatch(r"([^\s(),]+)\(", found[1])), " "))]
end

"""
Give a refused definition an older form: first a loop in place of each list from a rule, then also an `if`, a block and an assignment as lines in front of the
statement with their value, or the text without the form of its source. The result is `false` when the definition has the oldest form already.
"""
function leave_new_form!(program::ConvertedProgram, index::Int, message::String)
    old = program.definitions[index]
    has_fixed_form = any(in(old.forms), (OLDER_FORMS, :replacement, STOPPING_BODY)) || !(old.definition.kind in (:method, :struct, :constant))
    for form in (LOOP_LISTS, OLDER_FORMS)
        (has_fixed_form || form in old.forms) && continue
        new = convert_definition(program.names, old.definition, union(old.forms, [form]))
        new !== nothing && is_accepted(new) && new.text != old.text && (program.definitions[index] = new; keep_refusal!(program, old, message); return true)
    end
    return leave_source_form!(program, index, message)
end

"Keep the first message about a form that the definition left, for the report."
keep_refusal!(program::ConvertedProgram, old::ConvertedDefinition, message::String) = get!(program.names.refused_forms, get_refusal_key(old), message)

"The key of a definition in `refused_forms`."
get_refusal_key(converted::ConvertedDefinition) = (converted.definition.file, converted.definition.line, get_label(something(converted.thing, (Main, :unknown))))

"""
Give a refused definition the text of the converter with the comments of the source, and when Giulia refuses this too, without them. The result is `false`
when it has this text already.
"""
function leave_source_form!(program::ConvertedProgram, index::Int, message::String)
    old = program.definitions[index]
    refused_text = write_source_form(program.names, old).text
    for form in (CONVERTED_TEXT, PLAIN_TEXT)
        refused_text == old.text && return false
        form in old.forms && continue
        converted = ConvertedDefinition(old.definition, old.thing, old.counts, old.text, old.reasons, old.needs, union(old.forms, [form]))
        write_source_form(program.names, converted).text == refused_text && continue
        program.definitions[index] = converted
        keep_refusal!(program, old, message)
        return true
    end
    return false
end

"""
Convert the table of a module again without the values that Giulia refuses, such as a type that the program does not have, or one that Giulia does not
take as a value yet. The lines of the errors give the rows of these values, whatever the message says. Each one is a `LostValue` then, and the table keeps the
other values. The result is `false` for another definition, and when no line gives a new text.
"""
function lose_table_values!(program::ConvertedProgram, index::Int, lines::Vector{Int})
    old = program.definitions[index]
    is_table_function(old.thing) && !(STOPPING_BODY in old.forms) || return false
    text = split(old.text, '\n')
    rows = [findprev(contains(TABLE_ROW), text, min(line, length(text))) for line in lines]
    forms = [make_lost_form(match(TABLE_ROW, text[row])[1]) for row in rows if row !== nothing]
    new = convert_definition(program.names, old.definition, union(old.forms, forms))
    is_accepted(new) && new.text != old.text || return false
    program.definitions[index] = new
    return true
end

"""
Convert a test or a start of the program again without the values of the constants that Giulia refuses, such as a pool of connections whose type it does not have.
The methods that read such a constant stop, and the start can run. The result is `false` for another definition, and when no message names such a constant.
"""
function lose_start_values!(program::ConvertedProgram, index::Int, messages::Vector{String})
    old = program.definitions[index]
    constants = get(program.names.reached_constants, old.thing, Thing[])
    missing_names = Set(found[1] for message in messages for found in (match(LASTING_MESSAGE, message),) if found !== nothing)
    # The list has the scoped value of a constant, and the message names one of the two.
    start_values = list_start_values(program.names)
    is_lost(thing) = get_name(program.names, thing) in missing_names || haskey(start_values, thing) && get_name(program.names, start_values[thing]) in missing_names
    any(is_lost, constants) || return false
    filter!(!is_lost, constants)
    program.definitions[index] = convert_definition(program.names, old.definition, old.forms)
    return true
end

"The first line of a row in the table of a module, with the text of its name."
const TABLE_ROW = r"^    if \(name === (.+)\)$"

"""
Whether a method calls the function that it belongs to. The needs name only the functions of the program, so the code says it
for a function of a library, such as `==`. A macro can write the function with its module, as in `Base.length(value.items)`.
"""
function calls_own_function(converted::ConvertedDefinition)
    thing, form = converted.thing, converted.definition.form
    any(need -> need.thing == thing, converted.needs) && return true
    names_function(part) = part === thing[2] || part isa GlobalRef && part.name === thing[2] || part isa QuoteNode && part.value === thing[2]
    return converted.definition.kind === :method && form isa Expr && has_part(names_function, form.args[end])
end

"""
The methods and the structs of `sent` that belong to a function of `things` and come back to this function: a method calls it directly, or through
other methods of the program, however many. The needs name only the functions of the program, so a method of a function of a
library is in the result only when it calls the function directly.
"""
function find_circle_methods(program::ConvertedProgram, sent, things)
    users = make_user_table(program, sent)
    methods = Dict{Tuple{Thing, Int, Int}, Vector{Int}}()
    for index in sent
        converted = program.definitions[index]
        converted.definition.kind in (:method, :struct) && converted.thing !== nothing && converted.thing in things && push!(get!(methods, get_called(converted), Int[]), index)
    end
    found = Set{Int}()
    for (called, indices) in methods
        callers = find_callers(program, called, users)
        foreach(index -> (index in callers || calls_own_function(program.definitions[index])) && push!(found, index), indices)
    end
    return filter(in(found), sent)
end

"""
What a call names: the function or the struct of a definition, and the least and the largest count of the values that it takes. The constructors of
a struct can take each count. The two numbers are no range, because the hash of a range reads its elements, and `0:typemax(Int)` has too many.
"""
get_called(converted::ConvertedDefinition) = (converted.thing, (converted.definition.kind === :struct ? (0, typemax(Int)) : (first(converted.counts), last(converted.counts)))...)

"The methods and the structs that call `called`, the result of [`get_called`](@ref), also through other ones. `users` is the table of [`make_user_table`](@ref)."
function find_callers(program::ConvertedProgram, called, users)
    callers = Set{Int}(); asked = Set([called]); waiting = [called]
    while !isempty(waiting)
        thing, least, largest = pop!(waiting)
        for (user, count) in get(users, thing, ())
            converted = program.definitions[user]
            (count == -1 || least <= count <= largest) && converted.definition.kind in (:method, :struct) && !(user in callers) || continue
            push!(callers, user)
            converted.thing === nothing && continue                # no call names the method of a value that is called, such as `(box::Box)(3)`
            next = get_called(converted)
            next in asked || (push!(asked, next); push!(waiting, next))
        end
    end
    return callers
end

"""
Convert a definition again when the message asks for a form that it does not have yet, such as
a written result type. The form of a struct is the form of its constructors. The result is `false`
when there is no other form. Each tuple that does not fit into its list has a form of its own, and the forms of `NAMED_FORMS`
have the name of a variable, a part, an argument or a function. A result that does not fit to the type that Julia finds
gets the type `Any`, and so does a tuple that Giulia must convert for a list or for a result. The name of a field gets the type `Symbol`
at `getfield` and `isdefined` only when the message comes again: in a newer Giulia, both also take the number of a part. A constant has only the form with
an exact value and those of `CONSTANT_KINDS`. A method that only stops has no other body, so only its signature gets the form.

`tried` gets each set of forms that the definition had here. The table of a module can have a thousand messages that all ask for the same form, and one
conversion of it can take some seconds. So no set of forms is converted two times for the messages of one answer.
"""
function write_other_form!(program::ConvertedProgram, index::Int, message::String, tried = Set{Set{Symbol}}())
    old = program.definitions[index]
    is_constant = old.definition.kind === :constant
    kind = find_message_kind(message)
    form = !is_constant || kind in CONSTANT_KINDS ? get(ANSWER_FORMS, kind, :none) : kind === :open_result ? EXACT_VALUE : :none
    named = haskey(NAMED_FORMS, form) ? match(NAMED_FORMS[form][1], message) : nothing
    item = match(LIST_ITEM_MESSAGE, message)
    (form === :none || :replacement in old.forms || !(old.definition.kind in (:method, :struct, :constant))) && return false
    choices = form === :result_type && kind === :open_result ? ((form,), (WIDE_RESULT,)) :
        form === :open_named_parts ? ((form,), (form, :result_type), (WIDE_RESULT,)) :
        form === :exact_field_name ? ((form,), (form, EXACT_READ_NAME)) :
        kind === :mixed_list ? ((:open_call,), (:mixed_list,)) :
        named !== nothing ? ((form, NAMED_FORMS[form][2](named)),) : item !== nothing ? ((form, make_item_form(item[1], item[2])), (OPEN_RULE_LIST,), (:open_call,), (:mixed_list,)) : ((form,),)
    return any(forms -> give_forms!(program, index, forms, tried), choices)
end

"Convert a definition again with more `forms`. The result is `false` when the definition has them, when `tried` has them, or when they give no other text."
function give_forms!(program::ConvertedProgram, index::Int, forms, tried = Set{Set{Symbol}}())
    old = program.definitions[index]
    all_forms = union(old.forms, forms)
    (issubset(forms, old.forms) || all_forms in tried) && return false
    push!(tried, all_forms)
    new = STOPPING_BODY in old.forms ? write_stopping_method(program, index, find_stop_cause(old); forms = [old.forms..., forms...]) :
        convert_definition(program.names, old.definition, all_forms)
    new !== nothing && is_accepted(new) && new.text != old.text || return false
    program.definitions[index] = new
    return true
end

"""
Whether a message says only that another definition of the program is not there. An index on a
value whose type the program defines needs a method of the program, and so does a field that an
own `getproperty` reads. A message about them says that Giulia did not get this method.
"""
function misses_definition(program::ConvertedProgram, message::String)
    any(pattern -> occursin(pattern, message), (LANGUAGE_NAMES, OPEN_PART_MESSAGE, CHARACTER_MESSAGE, EMPTY_FUNCTION_MESSAGE)) && return false
    occursin(NEED_MESSAGES, message) && return find_library_gap(program, message) === nothing
    index = match(r"^an index needs a value of an exact type, .* gives (\S+); ", message)
    field = match(r"^(.+) has no field \S+$", message)
    index === nothing && field === nothing && return false
    type = find_julia_type(program.names, something(index, field)[1])
    plain = Base.unwrap_unionall(type)
    is_own = plain isa DataType && is_own_thing(program.names, (parentmodule(plain), nameof(plain)))
    return is_own && (field === nothing || has_own_getproperty(program.names, type))
end

"""
The call that no method of the library of Giulia takes, such as `isempty(Vector{Int})`, or
`nothing` when the message says something else. In Julia the program can have a method for this
call. Giulia did not get this method then, so the message says nothing about the library. For a
function of the language, such as `in`, the message has the word `method`.
"""
function find_library_gap(program::ConvertedProgram, message::String)
    operation = match(r"^there is no method ([^\s(]+)\(", message)
    if operation !== nothing
        name, types = operation[1], split_arguments(message[ncodeunits(operation.match)+1:end])
        isdefined(Base, Symbol(name)) && getglobal(Base, Symbol(name)) isa Function || return nothing
        return find_missing_method(program, name, types)
    end
    found = match(r"^there is no ((\w+!?)\((.*)\)); ", message)
    found !== nothing && haskey(program.names.library.types, found[2]) && return String(found[1])
    found !== nothing && haskey(program.names.library.functions, found[2]) || return nothing
    return find_missing_method(program, found[2], split_types(found[3]))
end

"""
The call `name(types...)`, or `nothing` when the program has a method for it. Julia does not have a support function of the
converter, so the program has no method for one. The types have the names of Giulia.
"""
function find_missing_method(program::ConvertedProgram, name::AbstractString, types)
    has_method = isdefined(Base, Symbol(name)) && has_own_method(program.names, getglobal(Base, Symbol(name)), end_with_list([find_julia_type(program.names, type) for type in types]))
    return has_method ? nothing : string(name, "(", join(types, ", "), ")")
end

"""
The types of values as a `Tuple` of Julia takes them. A call such as `call(items..., last)` has a list of any length before its
last value, and a `Tuple` takes such a list only at its end. So the list then stands for each value from its place on.
"""
function end_with_list(types)
    place = findfirst(type -> type isa Core.TypeofVararg, types)
    return place === nothing || place == length(types) ? types : Any[types[1:place-1]; Vararg{Any}]
end

"The type of Julia for a type in a message of Giulia, such as `Vector{Box}`, or `Any` when the converter does not know it."
function find_julia_type(names::ProgramNames, text::AbstractString)
    type = findfirst(==(text), GIULIA_TYPES)
    type === nothing || return type
    text == "Tuple" && return Tuple
    parts = match(r"^(Vector|Union|Tuple|Vararg|Pair)\{(.*)\}$", text)
    if parts !== nothing
        types = [find_julia_type(names, part) for part in split_types(parts[2])]
        parts[1] == "Pair" && return Pair{types...}
        return parts[1] == "Union" ? Union{types...} : parts[1] == "Tuple" ? Tuple{end_with_list(types)...} : parts[1] == "Vararg" ? Vararg{only(types)} : Vector{only(types)}
    end
    named = match(r"^@NamedTuple\{(.*)\}$", text)
    if named !== nothing
        fields = [split(part, "::"; limit = 2) for part in split_types(named[1])]
        return NamedTuple{Tuple(Symbol(first(field)) for field in fields), Tuple{(length(field) == 1 ? Any : find_julia_type(names, field[2]) for field in fields)...}}
    end
    head, types... = split(text, r"[{}]"; limit = 2)
    thing = find_named_thing(names, head)
    thing === nothing && return Any
    value = find_meaning(names, thing...).value
    isempty(types) && return value
    return try
        value{(find_julia_type(names, part) for part in split_types(chop(types[1])))...}
    catch
        Any                                                     # an unknown type, such as `Box{#1 {Any}}`
    end
end

"For each thing, the definitions of `indices` that need it, each with the number of arguments of the call."
function make_user_table(program::ConvertedProgram, indices)
    users = Dict{Thing, Vector{Tuple{Int, Int}}}()
    for index in indices, need in program.definitions[index].needs
        push!(get!(users, need.thing, Tuple{Int, Int}[]), (index, need.count))
    end
    return users
end

"""
The definitions of `indices` that need one of `wrong`, also through other definitions. A wrong
method of a function of the library blocks nothing, because most calls of such a function take
a method of the library. `with_library` counts such a method too. `users` is the table of
[`make_user_table`](@ref) for `indices`, so a caller with many questions makes it one time.
"""
function find_blocked(program::ConvertedProgram, indices, wrong; with_library::Bool = false, users = make_user_table(program, indices))
    blocked = Set{Int}(); waiting = collect(Int, wrong)
    while !isempty(waiting)
        converted = program.definitions[pop!(waiting)]
        converted.thing !== nothing && (with_library || is_own_thing(program.names, converted.thing)) || continue
        for (user, count) in get(users, converted.thing, ())
            can_call = converted.definition.kind !== :method || count == -1 || count in converted.counts
            can_call && !(user in blocked) && !(user in wrong) && (push!(blocked, user); push!(waiting, user))
        end
    end
    return blocked
end

"""
The types of the program that `indices` need and do not define. An abstract type stands
for each of them, so that Giulia can check the rest of a definition. A method with the
name of such a type is not sent, because the server of Giulia fails on a method of a
struct that has an error.

The type above such a type is in the result too when the text does not define it.
"""
function find_missing_types(program::ConvertedProgram, indices::Vector{Int})
    gives_type(converted) = makes_type(converted.definition) || converted.thing in program.names.type_names
    defined = Set(program.definitions[index].thing for index in indices if gives_type(program.definitions[index]))
    is_type(thing) = find_meaning(program.names, thing...).kind === :type
    things = Set{Thing}()
    for index in indices
        converted = program.definitions[index]
        foreach(need -> is_type(need.thing) && !(need.thing in defined) && push!(things, need.thing), converted.needs)
        thing = converted.thing
        thing === nothing || !is_own_thing(program.names, thing) || !is_type(thing) || thing in defined || push!(things, thing)
    end
    waiting = collect(things)
    while !isempty(waiting)
        above = find_type_above(program.names, pop!(waiting))
        above === nothing || !is_own_thing(program.names, above) || above in defined || above in things || (push!(things, above); push!(waiting, above))
    end
    return things
end

"The type that stands above a type in Julia, or `nothing` when it is `Any`."
function find_type_above(names::ProgramNames, thing::Thing)
    above = supertype(get_julia_type(names, thing))
    return above === Any ? nothing : (above.name.module, above.name.name)
end

get_julia_type(names::ProgramNames, thing::Thing) = Base.unwrap_unionall(find_meaning(names, thing...).value)

"""
The text of the abstract type that stands for a type. The type above it stays, so that Giulia
finds the methods for it. A type above it that Giulia does not have goes away.
"""
function write_stand_in(names::ProgramNames, thing::Thing)
    c = Conversion(names, thing[1])
    value = find_meaning(names, thing...).value
    foreach(variable -> c.type_variables[variable.name] = variable, find_own_variables(value))
    parameters = [make_plain_name(variable.name) for variable in find_own_variables(value)]
    head = string("abstract type ", get_name(names, thing), isempty(parameters) ? "" : string("{", join(parameters, ","), "}"))
    above = supertype(get_julia_type(names, thing))
    owner = find_type_above(names, thing)
    (owner === nothing || !is_own_thing(names, owner) && !haskey(GIULIA_TYPES, above)) && return string(head, " end")
    text = write_type_value!(c, above)
    return string(head, " <: ", isempty(c.reasons) ? text : get_name(names, owner), " end")
end

"The names of the types of the program that a text with the definitions `indices` does not have."
function find_missing_type_names(program::ConvertedProgram, indices, stand_ins)
    get_types(definitions) = Set{String}(get_name(program.names, converted.thing) for converted in definitions
        if makes_type(converted.definition) && converted.thing !== nothing)
    there = get_types(program.definitions[index] for index in indices)
    foreach(thing -> push!(there, get_name(program.names, thing)), stand_ins)
    return setdiff!(get_types(program.definitions), there)
end

"The things of the program that have a definition, without the types that an abstract type stands for."
find_defined_things(program::ConvertedProgram, stand_ins) =
    Set{Thing}(converted.thing for converted in program.definitions if converted.thing !== nothing && !(converted.thing in stand_ins))

"""
Whether a method has an argument whose type is not in `defined`, because only an abstract type
stands for it. No value has this type, so no call can select the method. A method with an error
would stop each call that selects its method when the program runs.
"""
function takes_stand_in(program::ConvertedProgram, index::Int, defined::Set{Thing})
    definition = program.definitions[index].definition
    return definition.kind === :method && !can_have_value(program.names, compute_signature_type(definition), defined)
end

"""
Whether a definition asks `value isa Name` for one of `missing_names`. Such a definition is
not sent, because the server of Giulia fails on a field of the value after the test. Each
other name after `isa` is a type that is there, a type parameter, or a variable with a type.
"""
function tests_missing_type(converted::ConvertedDefinition, missing_names)
    text = replace(converted.text, r"\"(?:[^\"\\]++|\\.)*+\"" => "\"\"")               # the message of a check has its code
    return any(test -> any(name -> name.match in missing_names, eachmatch(r"\w+\b(?!::)", test[1])), eachmatch(r" isa ([^()]+)\)", text))
end

"One text with a group for each file, and the first line of each definition in it."
function join_texts(program::ConvertedProgram, indices::Vector{Int}, stand_ins = Set{Thing}())
    by_file = Dict{String, Vector{Int}}(); files = String[]
    for index in indices
        file = program.definitions[index].definition.file
        haskey(by_file, file) || push!(files, file)
        push!(get!(by_file, file, Int[]), index)
    end
    io = IOBuffer(); places = Tuple{Int, Int}[]
    print(io, "# group stand-ins.gl\n# Each of these types stands for a type of the program that Giulia does not accept yet.\n\n"); line = 4
    for text in sort!([write_stand_in(program.names, thing) for thing in stand_ins])
        print(io, text, "\n\n"); line += 2
    end
    for file in files
        print(io, "# group ", get_group_name(program, file), "\n\n"); line += 2
        for index in by_file[file]
            text = write_source_form(program.names, program.definitions[index]).text
            push!(places, (line, index))
            print(io, text, "\n\n"); line += count(==('\n'), text) + 2
        end
    end
    return String(take!(io)), places
end

get_group_name(program::ConvertedProgram, file::String) = replace(get_source_path(program.names.rules, file), r"^source/" => "", r"\.jl$" => ".gl")

"""
Send a command to a server of Giulia, and return its answer. The exit code says no more than
the answer. The lists of an answer have a limit, and `--all` gives each entry. An answer that
leaves entries out is an error here, because a definition without a message counts as accepted. A command without an answer after
`limit` seconds is an error too, with the processes of the server in its message. An empty answer is a fault of the server, such as a
request that filled its memory, and it has the last output of the server. When the server ended too, it is an error.
"""
function ask_command(command::String, arguments; input = "", limit = compute_time_limit(input))
    text = run_request(command, arguments, input, limit)
    if isempty(strip(text))
        request, output = first(join(arguments, ' '), 300), read_last_output(dirname(command))
        has_server(command) || error("the server of Giulia ended during `giulia ", request, "`. Its last output:\n", output)
        return Dict{String, Any}("error" => string("a fault in the server: `giulia ", request, "` ended without an answer. The last output of the server:\n", output))
    end
    answer = read_json(text)
    answer isa Dict || error("`giulia ", join(arguments, ' '), "` gives no answer, which means that it does not know this form of the command")
    haskey(answer, "left_out") && error("the answer of `giulia ", join(arguments, ' '), "` is not complete: ", answer["left_out"])
    return answer
end

"The seconds that a request with the text `input` can take: 20 minutes, and one minute more for each megabyte."
compute_time_limit(input::String) = 1200 + 60 * sizeof(input) ÷ 1_000_000

"The output of a command to a server of Giulia. After `limit` seconds, the command ends with an error."
function run_request(command::String, arguments, input::String, limit::Real)
    output = IOBuffer(); state = Ref("")
    request = run(pipeline(ignorestatus(`$command $arguments`); stdin = IOBuffer(input), stdout = output); wait = false)
    timer = Timer(_ -> (state[] = list_own_processes(); kill(request)), limit)
    try
        wait(request)
    finally
        close(timer)
    end
    isempty(state[]) || error("`giulia ", first(join(arguments, ' '), 300), "` with ", sizeof(input), " bytes of input gave no answer in ", limit, " s. The processes at that time:\n", state[])
    return String(take!(output))
end

"The processes that this one started, and those that they started: the number, the number of the parent, the state, the age in seconds, the memory in KB and the command of each one."
function list_own_processes()
    rows = [split(line; limit = 6) for line in eachline(`ps -eo pid=,ppid=,stat=,etimes=,rss=,args=`)]
    own = Set([string(getpid())])
    while any(row -> row[2] in own && !(row[1] in own), rows)
        foreach(row -> row[2] in own && push!(own, row[1]), rows)
    end
    return join((first(join(row, ' '), 250) for row in rows if row[1] in own && row[1] != string(getpid())), '\n')
end

"Whether the answer of a request is a fault of the server, such as a full memory region. A smaller request can work then."
is_server_fault(answer) = startswith(get(answer, "error", ""), "a fault in the server")

"""
Give some definitions to Giulia as one text, and return its answer. The text goes
into the trial branch, which starts from the branch `start` each time: that of the library, or
the empty branch `main`. So no request sees a definition of an earlier one.
"""
function send_text(command::String, text::String, start::String)
    ask_command(command, ["delete-branch", TRIAL_BRANCH])
    number = ask_for_program(command, ["branch", TRIAL_BRANCH, start])
    return ask_command(command, ["set", TRIAL_BRANCH, "--from", string(number), "--all"]; input = text)
end

"""
Give the definitions of a program to Giulia, and return its answer. The
text is the next form of the whole trial branch: Giulia finds the definitions that differ, and checks only these and what they
change. So a round costs about as much as its changes, and the store does not keep a whole program for each round. The
text of the branch `start` stands behind the definitions, so the lines of the answer do not move. An error in it is no
verdict about a definition. A new definition gets its long number from its name ([`NUMBER_SOURCE`](@ref)).
"""
function send_program!(trial::TrialProgram, text::String)
    input = write_trial_types(string(text, "\n", trial.other_text))
    answer = ask_command(trial.command, ["set", TRIAL_BRANCH, "--from", string(trial.number), "--whole", "--numbers-of", NUMBER_SOURCE, "--all"]; input)
    haskey(answer, "program") || keep_refused_request(input, answer)
    keep_errors(input, answer)
    haskey(answer, "program") ? (trial.number = answer["program"]) :
        foreach(entry -> get(entry, "line", 0) <= count('\n', text) || error("Giulia refuses the text of the branch `", trial.start, "`: ", entry["message"]), get(answer, "errors", ()))
    return answer
end

"""
Write a request that Giulia refuses, and its answer, into the folder that the variable `REFUSED_REQUESTS` of the environment names.
So a run on another machine shows the line of an error. Without the variable, nothing is kept.
"""
function keep_refused_request(input::String, answer)
    folder = get(ENV, "REFUSED_REQUESTS", "")
    isempty(folder) && return nothing
    number = count(startswith("request-"), readdir(mkpath(folder))) + 1
    write(joinpath(folder, "request-$number.gl"), input)
    write(joinpath(folder, "answer-$number.txt"), string(answer))
    return nothing
end

"Write each error of an answer, with its definition or else with the line of the text that it names, into the folder that the variable `REFUSED_REQUESTS` of the environment names."
function keep_errors(input::String, answer)
    folder = get(ENV, "REFUSED_REQUESTS", "")
    errors = get(answer, "errors", ())
    (isempty(folder) || isempty(errors)) && return nothing
    lines = split(input, '\n'); number = count(startswith("errors-"), readdir(mkpath(folder))) + 1
    open(io -> foreach(entry -> println(io, join((get(entry, "line", 0), replace(string(entry["message"]), r"\s+" => " "), haskey(entry, "slot") ? string(entry["slot"]) : get(lines, get(entry, "line", 0), "")), '\t')), errors), joinpath(folder, "errors-$number.tsv"), "w")
    return nothing
end

"""
Give the text of one definition, which the trial program has already, to Giulia, and return the errors of its answer. The text goes into
a branch of its own. The next trial starts from this branch only when there is no error, so a refused text changes nothing.
[`move_trial_branch!`](@ref) gives the trial branch the last program.
"""
function try_definition!(trial::TrialProgram, text::String)
    trial.method_count += 1
    branch = string(METHOD_BRANCH, '-', trial.method_count)
    number = ask_command(trial.command, ["branch", branch, trial.branch])["program"]
    answer = ask_command(trial.command, ["set", branch, "--from", string(number), "--all"]; input = text)
    haskey(answer, "errors") || error("Giulia gives no answer about a definition: ", first(string(answer), 1000))
    is_taken = isempty(answer["errors"])
    old = is_taken ? trial.branch : branch
    old == TRIAL_BRANCH || ask_command(trial.command, ["delete-branch", old])
    is_taken && (trial.branch = branch)
    return answer["errors"]
end

"Give the trial branch the program with the methods that came back alone."
function move_trial_branch!(trial::TrialProgram)
    trial.branch == TRIAL_BRANCH && return nothing
    ask_command(trial.command, ["delete-branch", TRIAL_BRANCH])
    trial.number = ask_command(trial.command, ["branch", TRIAL_BRANCH, trial.branch])["program"]
    ask_command(trial.command, ["delete-branch", trial.branch])
    trial.branch = TRIAL_BRANCH
    return nothing
end

"""
The messages about each definition. The first one says more than that another definition is not there,
when `is_missing` finds such a message. The reader of Giulia names a line of the text, and its
checker names the slot of a definition. The errors without a definition become the content of `lost`:
an error of a round before can go away with another form of a definition. `lines` gets the lines of the errors in each definition, and its first line is 1.
"""
function find_errors!(is_missing, lost::Vector{String}, program::ConvertedProgram, indices, places, entries; lines = Dict{Int, Vector{Int}}())
    errors = Dict{Int, Vector{String}}()
    slots = nothing
    empty!(lost)
    for entry in entries
        if haskey(entry, "slot")
            slots === nothing && (slots = make_slot_table(program, indices))
            line = get(entry, "line", 1)
            slot = normalize_slot(entry["slot"])
            # A method inside a struct belongs to the definition of the struct.
            index = get(() -> get(slots, first(eachsplit(slot, r"[({]")), nothing), slots, slot)
        else
            position = searchsortedlast(places, (entry["line"], typemax(Int)))
            index = position == 0 ? nothing : places[position][2]
            line = position == 0 ? 1 : entry["line"] - places[position][1] + 1
        end
        message = entry["message"]
        if index === nothing
            text = string(get(entry, "slot", ""), ": ", message)
            text in lost || push!(lost, text)
        else
            found = get!(Vector{String}, errors, index); push!(get!(Vector{Int}, lines, index), line)
            message in found && continue
            !isempty(found) && is_missing(first(found)) && !is_missing(message) ? pushfirst!(found, message) : push!(found, message)
        end
    end
    return errors
end

"The slot of a method is its name with its types, as Giulia writes them. So the head of the text gives the slot."
function make_slot_table(program::ConvertedProgram, indices)
    table = Dict{String, Int}()
    for index in indices
        slot = compute_slot(program.definitions[index])
        table[slot] = index
    end
    return table
end

"The last definition of each slot, because a text of Giulia defines a slot one time. Julia keeps the last one too. The others get no verdict."
keep_last_slots(program::ConvertedProgram, indices) = sort!(collect(values(make_slot_table(program, sort(indices)))))

function compute_slot(converted::ConvertedDefinition)
    # A constant of `start_constants` is a function too.
    (converted.definition.kind === :method || startswith(converted.text, "function ")) && return compute_method_slot(find_method_head(converted.text))
    head = first(eachsplit(converted.text, '\n'))
    return String(first(eachsplit(replace(head, r"^(mutable struct|struct|abstract type|primitive type|const) " => ""), r"[ {:]")))
end

"The positional arguments at the start of `text`, which begins behind the `(` of a signature."
split_arguments(text) = first(split_signature(text))

"The positional arguments at the start of `text`, which begins behind the `(` of a signature, and the arguments behind the `;`."
function split_signature(text)
    positional = String[]; named = String[]; arguments = positional
    depth = 0; start = 1; in_text = false
    for (index, letter) in pairs(text)
        if in_text
            letter == '"' && text[prevind(text, index)] != '\\' && (in_text = false)
        elseif letter == '"'
            in_text = true
        elseif letter in ('(', '{', '[')
            depth += 1
        elseif depth == 0 && letter in (',', ')', ';')
            part = strip(text[start:prevind(text, index)])
            isempty(part) || push!(arguments, part)
            letter == ')' && break
            letter == ';' && (arguments = named)
            start = nextind(text, index)
        elseif letter in (')', '}', ']')
            depth -= 1
        end
    end
    return positional, named
end

# ── JSON ────────────────────────────────────────────────────────────────────

"Read a JSON value: a `Dict`, a `Vector`, a `String`, a number, a `Bool` or `nothing`."
read_json(text::String) = first(read_json_value(text, skip_spaces(text, 1)))

skip_spaces(text, index) = (while index <= ncodeunits(text) && codeunit(text, index) in b" \t\r\n"; index += 1; end; index)

function read_json_value(text::String, index::Int)
    letter = text[index]
    if letter == '{'
        object = Dict{String, Any}(); index = skip_spaces(text, index + 1)
        while text[index] != '}'
            name, index = read_json_text(text, index)
            index = skip_spaces(text, skip_spaces(text, index) + 1)
            object[name], index = read_json_value(text, index)
            index = skip_spaces(text, index)
            text[index] == ',' && (index = skip_spaces(text, index + 1))
        end
        return object, index + 1
    elseif letter == '['
        list = Any[]; index = skip_spaces(text, index + 1)
        while text[index] != ']'
            value, index = read_json_value(text, index)
            push!(list, value); index = skip_spaces(text, index)
            text[index] == ',' && (index = skip_spaces(text, index + 1))
        end
        return list, index + 1
    elseif letter == '"'
        return read_json_text(text, index)
    end
    word = match(r"\G[^,\]}\s]+", text, index).match
    value = word == "true" ? true : word == "false" ? false : word == "null" ? nothing : something(tryparse(Int, word), tryparse(Float64, word), Some(nothing))
    return value, index + ncodeunits(word)
end

function read_json_text(text::String, index::Int)
    io = IOBuffer(); index += 1
    while true
        byte = codeunit(text, index)
        byte == UInt8('"') && return String(take!(io)), index + 1
        if byte == UInt8('\\')
            sign = text[index+1]
            if sign == 'u'
                print(io, Char(parse(UInt32, text[index+2:index+5]; base = 16))); index += 6
            else
                print(io, sign == 'n' ? '\n' : sign == 't' ? '\t' : sign == 'r' ? '\r' : sign == 'b' ? '\b' : sign == 'f' ? '\f' : sign); index += 2
            end
        else
            write(io, byte); index += 1
        end
    end
end

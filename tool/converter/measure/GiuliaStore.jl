# A store of Giulia with its server, the definitions of a text, and the requests that a measure counts.

"The library of Giulia, and the functions that only Giulia needs, stand in this branch. The branch `main` starts from it."
const LIBRARY_BRANCH = "library"

"A store with its running server. `log` is the file with the lines that the server prints."
struct GiuliaStore
    folder::String
    server::Base.Process
    log::String
end

"Start the server of the store `folder` on `cores` processors. A new folder gets a new store. Give the store and the seconds until it takes requests."
function start_store(giulia::AbstractString, folder::AbstractString; cores::Integer)
    log = "$folder.log"
    write(log, "")
    start = time_ns()
    words = Cmd(`taskset -c $(join(find_processors(cores), ",")) $giulia start $folder`; dir = dirname(giulia))
    server = run(pipeline(words; stdin = devnull, stdout = log, stderr = log, append = true); wait = false)
    while !contains(read(log, String), "The server is ready.")
        process_running(server) || error("the server of Giulia ended, see $log")
        sleep(0.02)
    end
    return GiuliaStore(folder, server, log), (time_ns() - start) / 1e9
end

function stop_store!(store::GiuliaStore)
    kill(store.server)
    wait(store.server)
    return nothing
end

"The bytes of the store, and of the file with the newest changes of its database."
compute_store_sizes(store::GiuliaStore) = (all = compute_folder_size(store.folder), changes = filesize(joinpath(store.folder, "store.sqlite-wal")))

"The processor time of all processes of this job so far, without the time of this process. The command must be the only work of its job."
function read_job_seconds()
    group = last(split(readchomp("/proc/self/cgroup"), ':'; limit = 3))
    used = match(r"usage_usec (\d+)", read("/sys/fs/cgroup$group/cpu.stat", String))[1]
    return parse(Float64, used) / 1e6 - read_processor_seconds(getpid())
end

"""
What one request gave, and what it used. The memory is that of the server with all its processes at its largest moment, in bytes, or 0 when nobody asked for
it. `memory_parts` says in words which processes had it.
"""
struct RequestCounts
    answer::Dict{String, Any}
    seconds::Float64
    processor_seconds::Float64
    memory::Float64
    memory_parts::String
end

"""
Send the request `words` with the text `input` to the server, and give its answer and what it used. With `counts_memory`, the memory is read again and
again while the request runs, at most 50 times in a second and after some seconds only 5 times. This read stops the processes of the server for a moment, so a
short request gives its time in another run.
"""
function ask_store(store::GiuliaStore, words::Vector{String}; input::AbstractString = "", counts_memory = false)
    input_path, answer_path = tempname(), tempname()
    write(input_path, input)
    memory, family, before, start = 0.0, [], read_job_seconds(), time_ns()
    client = run(pipeline(ignorestatus(`$(joinpath(store.folder, "giulia")) $words`); stdin = input_path, stdout = answer_path, stderr = store.log, append = false); wait = false)
    while counts_memory && process_running(client)
        found = read_family_memory(getpid(store.server))
        used = sum(part -> part.all, found; init = 0.0)
        used > memory && ((memory, family) = (used, found))
        sleep(clamp((time_ns() - start) / 1e9 / 20, 0.02, 0.2))
    end
    wait(client)
    seconds = (time_ns() - start) / 1e9
    processor_seconds = read_job_seconds() - before
    text = read(answer_path, String)
    foreach(rm, (input_path, answer_path))
    answer = startswith(text, '{') ? ConverterModule.read_json(text) : Dict{String, Any}("error" => text)
    haskey(answer, "error") && error("the request `giulia $(join(words, ' '))` gives the error: $(first(string(answer["error"]), 2000))")
    # An edit that the reader of Giulia refuses has errors and no program, and the branch keeps its program.
    first(words) in ("set", "delete", "load") && !haskey(answer, "program") && error("Giulia does not take the text: $(first(string(answer), 2000))")
    return RequestCounts(answer, seconds, processor_seconds, memory, describe_family_memory(family))
end

"What requests that run one after the other used together. The answer is that of the last one."
function join_counts(counts::RequestCounts...)
    largest = argmax(count -> count.memory, counts)
    return RequestCounts(last(counts).answer, sum(count -> count.seconds, counts), sum(count -> count.processor_seconds, counts), largest.memory, largest.memory_parts)
end

get_program_number(counts::RequestCounts) = string(counts.answer["program"])

"The number of the program that the branch has now."
function find_program_number(store::GiuliaStore, branch::AbstractString)
    branches = ask_store(store, ["branches"]).answer["branches"]
    return string(only(entry["program"] for entry in branches if entry["branch"] == branch))
end

"One definition of a text: the group that has it, the name that Giulia gives it, such as `wrap(Int)`, and its text with the comment above it."
struct TextDefinition
    group::String
    name::String
    text::String
end

function name_argument(argument)
    argument isa Expr || return "Any"
    argument.head === :kw && return name_argument(argument.args[1])
    argument.head === :... && return name_argument(argument.args[1]) * "..."
    return argument.head === :(::) ? string(argument.args[end]) : "Any"
end

function name_definition(form)
    form isa Expr || return string(form)
    form.head === :struct && return name_definition(form.args[2])
    form.head in (:abstract, :const, :<:, :curly) && return name_definition(form.args[1])
    form.head in (:function, :(=)) || return string(form)
    signature = form.args[1]
    while signature isa Expr && signature.head in (:where, :(::))
        signature = signature.args[1]
    end
    signature isa Expr && signature.head === :call || return string(signature)
    arguments = [name_argument(argument) for argument in signature.args[2:end] if !(argument isa Expr && argument.head === :parameters)]
    return "$(signature.args[1])($(join(arguments, ", ")))"
end

"The definitions of a text, in their order. A line `# group` names the group of the definitions behind it."
function read_definitions(text::String)
    found, place, group = TextDefinition[], 1, ""
    while place <= ncodeunits(text)
        form, next = Meta.parse(text, place)
        part = String(SubString(text, place, prevind(text, next)))
        for line in eachmatch(r"^# group (.+)\n"m, part)
            group = String(line[1])
        end
        form === nothing || push!(found, TextDefinition(group, name_definition(form), strip(replace(part, r"^# group .+\n"m => ""), '\n')))
        place = next
    end
    return found
end

"The definitions of `after` that `before` does not have with the same text, and the definitions of `before` whose name `after` does not have."
function compare_definitions(before::Vector{TextDefinition}, after::Vector{TextDefinition})
    old_texts, new_names = Set((part.name, part.text) for part in before), Set(part.name for part in after)
    return (changed = filter(part -> !((part.name, part.text) in old_texts), after), removed = filter(part -> !(part.name in new_names), before))
end

"The text that an agent sends for some definitions. The line `# group` says where a new one goes, and a text has each group one time."
function format_definitions(parts::Vector{TextDefinition})
    stream = IOBuffer()
    # The definitions without a group stand in front of the first line `# group`.
    for group in sort!(unique(part.group for part in parts); by = !isempty)
        isempty(group) || println(stream, "# group ", group, "\n")
        foreach(part -> println(stream, part.text, "\n"), filter(part -> part.group == group, parts))
    end
    return String(take!(stream))
end

"""
Let the branch go from the program with the definitions `before` to the one with `after`, as an agent does: it sends the definitions that changed, and
removes those that went away. The answer is that of the last request. It has the errors of the program and the results of the tests that the edit reaches.
"""
function edit_branch(store::GiuliaStore, branch, number, before::Vector{TextDefinition}, after::Vector{TextDefinition}; counts_memory = false)
    difference = compare_definitions(before, after)
    counts = ask_store(store, ["set", branch, "--from", number, "--all"]; input = format_definitions(difference.changed), counts_memory)
    for part in difference.removed
        counts = join_counts(counts, ask_store(store, ["delete", branch, "--from", get_program_number(counts), part.name, "--all"]; counts_memory))
    end
    return counts
end

"The errors of the program in an answer, each one as its definition and its message."
read_errors(counts::RequestCounts) = [string(get(entry, "slot", ""), ": ", entry["message"]) for entry in get(counts.answer, "errors", [])]

"The results of the tests in the answer of an edit or of `test`: how many pass, and the name of each test that does not."
function read_test_results(counts::RequestCounts)
    tests = get(counts.answer, "tests", counts.answer)
    return (passed = Int(tests["passed"]), failed = String[entry["test"] for name in ("problems", "blocked") for entry in tests[name]])
end

"The text of the program for Giulia: the functions that only Giulia needs, the converted text of the folder, byte for byte, and the start of the program."
read_giulia_text(folder::AbstractString, only_giulia::AbstractString) =
    string(read(only_giulia, String), "\n", read(get_text_file(folder), String), "\n", read(joinpath(@__DIR__, "GiuliaSupport.gl"), String))

"""
Copy the library of the checkout of Giulia into a new git repository with one commit, and give its folder. A load of the library from the checkout takes each
commit of its history as a program of its own, and that is no work of the program.
"""
function copy_library(giulia::AbstractString, folder::AbstractString)
    copied = joinpath(folder, "library")
    rm(folder; recursive = true, force = true)
    mkpath(folder)
    cp(joinpath(dirname(giulia), "library"), copied)
    run_git(words...) = run(pipeline(`git -C $folder -c user.name=measure -c user.email=measure@localhost $(collect(words))`; stdout = devnull))
    run_git("init", "--quiet")
    run_git("add", "--all")
    run_git("commit", "--quiet", "--message", "the library")
    return copied
end

"""
Put the library of the checkout of Giulia and the text into the new store, and let `main` have them. Give what the library and the program used. The answer of
the last request has the results of all tests.
"""
function load_program(store::GiuliaStore, giulia, text::String; counts_memory = false)
    library = ask_store(store, ["load", copy_library(giulia, "$(store.folder)-library"), LIBRARY_BRANCH]; counts_memory)
    ask_store(store, ["delete-branch", "main"])
    ask_store(store, ["branch", "main", LIBRARY_BRANCH])
    number = find_program_number(store, "main")
    program = ask_store(store, ["set", "main", "--from", number, "--all"]; input = text, counts_memory)
    return (; library, program)
end

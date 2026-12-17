# ============================================================================
# The client of the tree of holders that runs the parts of the suites.
#
# `tool/test-tree.jl` serves a tree: for each worktree, a process (a holder) that holds the
# packages with the edits of the worktree and the machine code of the calls of the parts.
# With `--tree`, the supervisor asks the tree for the holder of its worktree and runs each
# part in a fork of it, in place of a worker process. The fork is in the sandbox of the
# worktree, so it has no network. It reads its request from a file as a worker does from
# its standard input, and runs `run_test_worker` (TestWorker.jl).
#
# The supervisor keeps the limits: a part over its time gets SIGUSR1 and then SIGKILL, and one
# over its memory gets SIGKILL. A fork is in the control group of this process, so the end of
# the job ends it.
#
# The tree can refuse a worktree: an edit of a manifest, or one that no file of changes
# carries. Then this file says why, and the supervisor runs the parts in workers.
# ============================================================================

# The packages that the holders of the tree have.
const _TREE_PACKAGES = ("ProjecturedKernelTest", "ProjecturedPlatformTest")
# The job of bounded-run that serves the tree, with its memory and its time. At its end, the
# next run starts it again, and the holders load the files that the tree kept.
const _TREE_JOB = "projectured-test-tree"
const _TREE_JOB_LIMITS = ("--memory", "8G", "--time", "168h")
# The memory that the collector of a fork aims at.
const _TREE_HEAP_BYTES = 3 * 2^30

"""
    test_tree_store() -> String

The folder of the tree of holders: the value of `PROJECTURED_TEST_TREE` when it is set, or
else `~/.cache/projectured-test-tree`.
"""
test_tree_store() = get(ENV, "PROJECTURED_TEST_TREE", joinpath(homedir(), ".cache", "projectured-test-tree"))

# The words `key=value` of a line of an answer.
_read_tree_words(line::AbstractString) =
    Dict{String, String}(String(first(word)) => String(last(word))
                         for word in (split(word, '='; limit = 2) for word in split(line, '\t')) if length(word) == 2)

# A connection to the tree, or `nothing` when no tree serves.
function _connect_to_tree()
    try
        Sockets.connect(joinpath(test_tree_store(), "tree.socket"))
    catch exception
        exception isa Base.IOError || rethrow()
        nothing
    end
end

# Start the job of the tree, and give a connection to it, or `nothing` when none answers. `root` is the
# worktree as this process sees it, and `folder` the same one outside the sandbox of this process.
# `PROJECTURED_TEST_TREE_JULIA` names another Julia for the tree, and
# `PROJECTURED_TEST_TREE_SERVER` another checkout of CompilerServer.jl than the one beside the main
# checkout of this repository.
function _start_tree(root::AbstractString, folder::AbstractString, output::IO)
    main = dirname(_git_text(folder, `rev-parse --path-format=absolute --git-common-dir`))
    julia = get(ENV, "PROJECTURED_TEST_TREE_JULIA", first(Base.julia_cmd()))
    server = get(ENV, "PROJECTURED_TEST_TREE_SERVER", joinpath(dirname(main), "CompilerServer.jl"))
    # The script of the main checkout stays when this worktree goes.
    script = joinpath(main, "tool", "test-tree.jl")
    isfile(script) || (script = replace(normpath(@__DIR__, "..", "..", "..", "tool", "test-tree.jl"), root => folder))
    tool = get(ENV, "BOUNDED_RUN_BIN", joinpath(main, "tool", "bounded-run"))
    store = test_tree_store()
    depots = join([joinpath(store, "depot"), joinpath(homedir(), ".julia"), ""], ':')
    command = `$tool start $_TREE_JOB $_TREE_JOB_LIMITS --replace --cwd $main
               --env JULIA_DEPOT_PATH=$depots -- $julia --startup-file=no --project=$server $script $store`
    answer = IOBuffer()
    # bounded-run ends with 3 when the machine has no room for the job. It also fails when the client of
    # another worktree started the job at the same moment: then the tree comes.
    if run(pipeline(ignorestatus(command); stdout = answer, stderr = answer)).exitcode == 3
        println(output, "The tree of holders can not start: ", first(split(String(take!(answer)), '\n')))
        return nothing
    end
    println(output, "The tree of holders starts, as the job $_TREE_JOB.")
    for _ in 1:600
        connection = _connect_to_tree()
        connection === nothing || return connection
        sleep(0.2)
    end
    println(output, "The tree of holders did not start: see the log of the job $_TREE_JOB.")
    nothing
end

# The lines that each fork of this run takes from this process: its control group, its
# processors and its environment. The fork keeps the variables of the tree that name its Julia.
function _write_tree_client(file::AbstractString, folder::AbstractString)
    status = read("/proc/self/status", String)
    open(file, "w") do io
        println(io, "group\t/sys/fs/cgroup", _read_control_group())
        println(io, "cpus\t", match(r"Cpus_allowed_list:\s+(\S+)", status)[1])
        println(io, "heap\t", _TREE_HEAP_BYTES)
        for (name, value) in ENV
            (name == "PATH" || startswith(name, "JULIA_")) && continue
            println(io, "env\t", name, '\t', escape_string(value))
        end
        println(io, "env\tJULIA_WORKTREE_FOLDERS\t", escape_string(join([folder; _get_recorded_folders()[2:end]], ':')))
    end
end

# One run in the tree: the holder of the worktree, the folder of the files of the run, and the
# names of the columns of a record.
struct _TreeRun
    options::TestRunOptions
    socket::String
    sandbox::String
    folder::String
    columns::Vector{String}
    output::IO
end

# What a fork gave: the answers of `run_test_worker`, the other lines of its output, and the
# words of its end.
struct _TreeAnswer
    answers::Vector{Vector{String}}
    text::Vector{String}
    ending::Dict{String, String}
end

# Send the line `request` to `run_test_worker` in a fork of the holder. `watch` gets the process of the fork
# each half second. The calls that the fork compiles go into `calls/NAME.jl`.
function _ask_tree_fork(run::_TreeRun, name::AbstractString, request::AbstractString; watch = pid -> nothing)
    file = joinpath(run.folder, name)
    write(file * ".input", request, "\nquit\n")
    write(file * ".client", read(joinpath(run.folder, "client"), String), "input\t", file * ".input\n")
    connection = Sockets.connect(run.socket)
    ending = try
        println(connection, join(["trace", joinpath(run.folder, "calls", name * ".jl"), file * ".log",
                                  "$(run.sandbox):$file.client", "ProjecturedKernelTest.run_test_worker"], '\t'))
        pid = tryparse(Int, get(_read_tree_words(readline(connection)), "pid", ""))
        timer = pid === nothing ? nothing : Timer(_ -> watch(pid), 0.5; interval = 0.5)
        ending = _read_tree_words(readline(connection))
        timer === nothing || close(timer)
        ending
    finally
        close(connection)
    end
    lines = isfile(file * ".log") ? readlines(file * ".log") : String[]
    answers = [String.(split(line[length(_SUPERVISOR_PREFIX) + 1:end], '\t')) for line in lines if startswith(line, _SUPERVISOR_PREFIX)]
    _TreeAnswer(answers, filter(line -> !startswith(line, _SUPERVISOR_PREFIX), lines), ending)
end

# The parts of the suites of `run`, or `nothing` when a fork could not list them.
function _list_tree_parts(run::_TreeRun)
    options = run.options
    queue = _QueuedPart[]
    for (package, suite) in options.suites
        is_by_map = !isempty(options.changed) && options.coverage_map != "none"
        words = [is_by_map ? "select" : "list"; package; suite; options.only; options.skip; options.changed; options.level;
                 is_by_map ? [options.coverage_map] : String[]]
        answer = _ask_tree_fork(run, "list-$package-$suite", join(words, '\t'))
        foreach(line -> println(run.output, line), answer.text)
        for fields in answer.answers
            fields[1] == "columns" && isempty(run.columns) && append!(run.columns, fields[2:end])
            fields[1] == "part" && push!(queue, _read_queued_part(package, suite, fields, options, package, ""))
        end
        ending = isempty(answer.answers) ? nothing : last(answer.answers)
        ending !== nothing && ending[1] == "listed" && continue
        println(run.output, "The tree could not list $package.$suite: ", _answer_text(ending))
        return nothing
    end
    println(run.output, "$(length(queue)) parts to run.")
    queue
end

# The share of the memory of the process `pid` in bytes, or 0 when it ended. A fork shares most of its memory with
# its holder, so its resident memory says nothing.
function _read_shared_bytes(pid::Integer)
    try
        for line in eachline("/proc/$pid/smaps_rollup")
            startswith(line, "Pss:") && return parse(Int, split(line)[2]) * 1024
        end
    catch exception
        exception isa Base.IOError || exception isa SystemError || rethrow()
    end
    0
end

_signal_process(pid::Integer, signal::Integer) = ccall(:kill, Cint, (Cint, Cint), pid, signal)

# Run one part in a fork, and give its record. The forks share the memory of the job, so a part that the
# kernel ended is not always the cause: without `is_last`, the answer is then `nothing`.
function _run_tree_part(run::_TreeRun, part::_QueuedPart; is_last::Bool)
    place = _part_place(part)
    started = time()
    stop, stop_time, process = "", 0.0, 0
    function watch(pid)
        process == 0 && write_activity!("part start"; worker = pid, part = place, package = part.package)
        process = pid
        if isempty(stop)
            if time() - started > part.limit
                println(run.output, "The part $place takes more than $(round(Int, part.limit)) s; its stacks follow, then it stops.")
                stop, stop_time = "timeout", time()
                _signal_process(pid, 10)                 # SIGUSR1: Julia prints its stacks
            elseif _read_shared_bytes(pid) > run.options.memory_bytes
                println(run.output, "The part $place uses more than $(div(run.options.memory_bytes, 2^20)) MiB; it stops.")
                stop, stop_time = "memory", time()
                _signal_process(pid, Base.SIGKILL)
            end
        elseif time() - stop_time >= _STACKS_SECONDS
            _signal_process(pid, Base.SIGKILL)
        end
    end
    name = _make_list_name(part)
    answer = _ask_tree_fork(run, name, join(["run", part.package, part.suite, part.index], '\t'); watch)
    print(run.output, sprint(io -> foreach(line -> println(io, line), answer.text)))
    found = findlast(fields -> fields[1] == "record", answer.answers)
    result = !isempty(stop) ? stop : found !== nothing ? "done" : get(answer.ending, "signal", "") == "9" ? "memory" : "crash"
    if result == "memory" && isempty(stop) && !is_last
        println(run.output, "The fork ended during $place: memory; the part runs again after the others.")
        write_activity!("part end"; worker = process, part = place, is_retried = true,
                        record = _make_stopped_record(part, result, time() - started, run.columns))
        return nothing
    end
    values = if result == "done"
        Dict(zip(run.columns, answer.answers[found][2:end]))
    else
        failed = findlast(fields -> fields[1] == "failed", answer.answers)
        println(run.output, "The fork ended during $place: $result",
                failed === nothing ? "." : ": " * join(answer.answers[failed][2:end], " "))
        _make_stopped_record(part, result, time() - started, run.columns)
    end
    # The peak of a fork counts the memory of its holder too, and `--memory-from` reads a peak for a worker.
    values["peak_bytes"] = "0"
    write_activity!("part end"; worker = process, part = place, is_retried = false, record = values)
    values
end

# The name of the list of the calls of a part, which is also the name of its files.
_make_list_name(part::_QueuedPart) = strip(replace(_part_place(part), r"[^A-Za-z0-9_]+" => "-"), '-')

"""
    run_in_test_tree(options; output = stdout) -> Union{Int, Nothing}

Run the suites of `options` in forks of the holder that the tree has for this worktree, and
give the exit code, as [`run_test_supervisor`](@ref) does. `nothing` when the tree does not
take the run: `output` then says why, and workers must run it.
"""
function run_in_test_tree(options::TestRunOptions; output::IO = stdout)
    other = [package for (package, _) in options.suites if !(package in _TREE_PACKAGES)]
    isempty(other) || (println(output, "The tree has no package $(first(other)), so workers run the parts."); return nothing)
    isempty(options.coverage) || (println(output, "A run with coverage needs workers."); return nothing)
    root = _git_text(pwd(), `rev-parse --show-toplevel`)
    # The path of the worktree outside the sandbox of this process.
    folder = haskey(ENV, "JULIA_WORKTREE_FOLDERS") ? first(_get_recorded_folders()) : root
    base = _git_text(root, `merge-base HEAD main`)
    files = mktempdir()
    tree = _connect_to_tree()
    tree === nothing && (tree = _start_tree(root, folder, output))
    tree === nothing && return nothing
    try
        mkpath(joinpath(files, "calls"))
        _write_tree_client(joinpath(files, "client"), folder)
        started = time()
        write_activity!("tree open start"; base)
        println(tree, "open\t", folder, '\t', base, '\t', joinpath(files, "client"))
        opened = _read_tree_words(readline(tree))
        write_activity!("tree open end"; answer = opened)
        if get(opened, "status", "") != "ok"
            println(output, "The tree does not take this worktree, so workers run the parts: ", get(opened, "reason", "it gave no answer"), ".")
            return nothing
        end
        println(output, "The tree has the program of this worktree after $(round(time() - started; digits = 1)) s.",
                opened["is_prepared"] == "true" ? "" : " It does not have the machine code of each call yet, so this run compiles more.")
        run = _TreeRun(options, opened["socket"], opened["sandbox"], files, String[], output)
        code = _run_tree_parts(run, root)
        println(tree, "calls\t", joinpath(files, "calls"))
        readline(tree)
        code
    finally
        close(tree)
        rm(files; recursive = true, force = true)
    end
end

# Run the parts of `run`, print the summary, store the records, and give the exit code.
function _run_tree_parts(run::_TreeRun, root::AbstractString)
    options = run.options
    queue = _list_tree_parts(run)
    queue === nothing && return 2
    # A fork that waits uses no memory of its own, so one part runs for each processor.
    count = options.workers == 0 ? _usable_cpus() : min(options.workers, _usable_cpus())
    records = Dict{String, String}[]
    ended = _QueuedPart[]
    function keep(part; is_last = false)
        values = _run_tree_part(run, part; is_last)
        values === nothing ? push!(ended, part) : _keep_record!(records, values, run.columns, options)
        nothing
    end
    asyncmap(keep, filter(part -> !part.is_alone, queue); ntasks = count)
    foreach(keep, filter(part -> part.is_alone, queue))
    foreach(part -> keep(part; is_last = true), copy(ended))
    _print_summary(run.output, records)
    isempty(root) || store_and_compare_records(records, run.columns, root; output = run.output)
    _is_passed(records) ? 0 : 1
end

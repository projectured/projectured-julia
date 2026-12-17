# usage: julia --project=COMPILER_SERVER tool/test-tree.jl [STORE]
#
# Serve the tree of holders that runs the parts of the suites for each worktree of this
# machine (`tool/run-tests.jl --tree`), until the request `stop`. A holder is a process that
# holds the packages of the kernel and of the platform and their tests, with the machine code
# of the calls that the parts make. Each part runs in a fork of it. `CompilerServer.serve_tree`
# gives each worktree a holder with the program of its files. This script tells it where the
# sources of a commit are, how a process enters the sandbox of a worktree, and how a root starts.
#
# The Julia of this process is the Julia of the tree: it must be one that can fork a holder.
# STORE is the folder of the tree (default: ~/.cache/projectured-test-tree), which holds:
#
#     tree.socket      the socket of the tree
#     depot/           the package files of the root
#     child-depot/     the package files of the Julia processes that a part starts
#     bases/COMMIT/    the sources of a commit that worktrees start from
#     calls/           the calls that the parts compiled
#
# The root stands on a copy of the sources at the path where `julia-worktree run` shows a
# worktree (~/.cache/julia-work/projectured-julia). A fork enters the sandbox of its worktree, so it
# sees the files of the worktree at the same path, and it has no network.

using CompilerServer
using SHA: sha256

const REPOSITORY = dirname(readchomp(`git -C $(@__DIR__) rev-parse --path-format=absolute --git-common-dir`))
const STORE = abspath(get(ARGS, 1, joinpath(homedir(), ".cache", "projectured-test-tree")))
const NEUTRAL = joinpath(get(ENV, "JULIA_WORKTREE_NEUTRAL", joinpath(homedir(), ".cache", "julia-work")), basename(REPOSITORY))
# The file that says that this script wrote the sources at NEUTRAL, with their commit.
const NEUTRAL_MARK = ".test-tree"
const PACKAGES = ["ProjecturedKernelTest", "ProjecturedPlatformTest"]
const THREADS = min(8, Sys.CPU_THREADS)
const GIBIBYTE_KB = 2^20
# The memory cap of the job: at rest, as `TestTreeClient.jl` starts it, and during a compiler child
# that no client waits for.
const REST_CAP, WORK_CAP = "8G", "14G"

# Write the sources of `commit` into the empty folder `folder`.
write_sources(commit::AbstractString, folder::AbstractString) =
    run(pipeline(`git -C $REPOSITORY archive $commit`, `tar -x -C $folder`))

function open_base(commit::AbstractString)
    folder = joinpath(STORE, "bases", commit)
    isdir(folder) && return folder
    partial = mkpath(folder * ".part")
    write_sources(commit, partial)
    mv(partial, folder)
    return folder
end

close_base(commit::AbstractString) = rm(joinpath(STORE, "bases", commit); recursive = true, force = true)

is_newer(commit::AbstractString, other::AbstractString) =
    commit != other && success(`git -C $REPOSITORY merge-base --is-ancestor $other $commit`)

# The environment of the tests: no file of changes carries another version of a package.
read_inputs(folder::AbstractString) =
    join((read(joinpath(folder, "environment", file), String) for file in ("all/Project.toml", "all/Manifest.toml", "worktree/Project.toml")))

# Put the sources of `commit` at the path where each worktree stands in its sandbox.
function place_sources(commit::AbstractString)
    mkpath(NEUTRAL)
    mark = joinpath(NEUTRAL, NEUTRAL_MARK)
    isempty(readdir(NEUTRAL)) || isfile(mark) || error("the folder ", NEUTRAL, " has files that this tool did not write")
    isfile(mark) && readline(mark) == commit && return nothing
    foreach(path -> rm(path; recursive = true), filter(!=(mark), readdir(NEUTRAL; join = true)))
    write(mark, "")
    write_sources(commit, NEUTRAL)
    write(mark, commit, "\n")
    return nothing
end

# The environment of the root. It holds no variable of the client that started this process: each fork
# takes those of its own client.
function make_root_environment()
    kept = Dict(name => ENV[name] for name in ("HOME", "USER", "LANG", "LOGNAME", "SHELL", "XDG_RUNTIME_DIR") if haskey(ENV, name))
    merge!(kept, Dict("PATH" => string(Sys.BINDIR, ':', ENV["PATH"]),
                      "JULIA_DEPOT_PATH" => join(unique([joinpath(STORE, "depot"); DEPOT_PATH]), ':'),
                      "JULIA_LOAD_PATH" => join(["@", pkgdir(CompilerServer), "@stdlib", joinpath(NEUTRAL, "environment", "worktree")], ':'),
                      "JULIA_NUM_PRECOMPILE_TASKS" => string(THREADS), "JULIA_PKG_OFFLINE" => "true", "JULIA_PKG_GC_AUTO" => "false"))
    return kept
end

function start_root(commit, socket, store, calls, log)
    place_sources(commit)
    mkpath(joinpath(STORE, "depot"))
    environment = make_root_environment()
    julia(flags, code) = setenv(`$(first(Base.julia_cmd())) --startup-file=no --project=environment/all $flags -e $code`, environment; dir = NEUTRAL)
    names = join(PACKAGES, ", ")
    is_loaded = open(log, "w") do io
        success(pipeline(julia(``, "using Pkg; Pkg.precompile($(repr(PACKAGES))); using CompilerServer, $names"); stdout = io, stderr = io))
    end
    is_loaded || error("the packages of the root do not load: read ", log)
    # A Julia process that a part starts writes its package files into a depot of its own.
    depots = string(joinpath(STORE, "child-depot"), ':', environment["JULIA_DEPOT_PATH"])
    code = """
        using $names, CompilerServer
        ENV["JULIA_DEPOT_PATH"] = $(repr(depots))
        CompilerServer.serve_root($(repr(socket)), $(repr(NEUTRAL)), $(repr(store)); calls = $(repr(calls)),
                                  options = CompilerServer.ChildOptions($THREADS, $THREADS, 1, 2500))
        """
    io = open(log, "a")
    root = run(pipeline(julia(`--threads=1 --gcthreads=1,0`, code); stdout = io, stderr = io); wait = false)
    close(io)
    return root
end

# Start a process that waits in a sandbox where NEUTRAL shows `folder`, with no network.
function open_sandbox(folder::AbstractString)
    file = tempname(STORE)
    script = "echo \$\$ > $file.part && mv $file.part $file && exec sleep infinity"
    process = run(`bwrap --dev-bind / / --bind $folder $NEUTRAL --unshare-net --die-with-parent sh -c $script`; wait = false)
    while !isfile(file)
        process_running(process) || error("no sandbox can start for ", folder)
        sleep(0.01)
    end
    number = parse(Int, readline(file))
    rm(file)
    return process, number
end

# The Julia and the code of CompilerServer: a root of another one takes no file of the store.
function compute_version()
    files = sort!([joinpath(folder, file) for (folder, _, names) in walkdir(joinpath(pkgdir(CompilerServer), "src")) for file in names])
    text = join([string(VERSION, ' ', Base.GIT_VERSION_INFO.commit, ' ', Sys.BINDIR); [read(file, String) for file in files]], '\n')
    return bytes2hex(sha256(text))[1:16]
end

# Give the job of `bounded-run` that runs this process the memory cap `cap` (`action` is `grow` or
# `shrink`), and answer whether the machine has the room. A process with no job has no cap.
function set_memory_cap(action::AbstractString, cap::AbstractString)
    haskey(ENV, "BOUNDED_RUN_JOB") || return true
    return success(`$(ENV["BOUNDED_RUN_BIN"]) $action $(ENV["BOUNDED_RUN_JOB"]) $cap`)
end

mkpath(STORE)
const HOST = CompilerServer.TreeHost(; start_root, open_sandbox, open_base, close_base, is_newer, read_inputs,
                                     take_memory = () -> set_memory_cap("grow", WORK_CAP),
                                     give_memory = () -> set_memory_cap("shrink", REST_CAP))
CompilerServer.serve_tree(HOST, STORE; version = compute_version(),
                          limits = CompilerServer.TreeLimits(GIBIBYTE_KB, 6 * GIBIBYTE_KB, 2500, 900))

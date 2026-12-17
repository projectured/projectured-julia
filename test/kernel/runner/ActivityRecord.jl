# ============================================================================
# The work of the supervisor in the record of the agents.
#
# `tool/agent-record` records each command of an agent, but the command that sends
# a request to a session shows no work: the workers of the session apply the edit,
# load the packages and run the parts. So the supervisor writes a line at the start
# and at the end of each of these, with the source `test`. The lines are raw data,
# and a report computes from them.
#
# The record is the folder that `tool/agent-record` makes: `AGENT_RECORD_ROOT`, or
# else `~/.local/state/agent-record`. Where it is not there or holds a file `off`,
# no line is written. A fault leaves no line and stops nothing.
#
# The events, each with the `id` of its request or run:
#
#     ask                       a client sent the request to a session
#     start, end                the request or the run, with its arguments and its checkouts
#     worker start, worker ready
#     revise start, revise end  a worker applies the changes of the files
#     load start, load end      a worker loads a package
#     tree open start, tree open end
#                               the tree of holders gives the holder of the worktree the edits
#     list start, list end      a worker lists the parts of a suite
#     part start, part end      a worker, or a fork of the holder, runs a part; its end holds its record
#
# The `worker` of a line is the id of its process, which the samples of the recorder
# name too.
# ============================================================================

# The id of the request or of the run that the supervisor works on.
const _RECORDED_RUN = Ref("")

# The folder of the record, or `nothing` when no recorder is there or it is off.
function _find_activity_folder()
    folder = get(ENV, "AGENT_RECORD_ROOT", joinpath(homedir(), ".local", "state", "agent-record"))
    isdir(folder) && !ispath(joinpath(folder, "off")) ? folder : nothing
end

"""
    write_activity!(event; fields...) -> Nothing

Add one line to the record of the agents, with the source `test`, the time now, the
id of the request or of the run, and `fields`. One write to a file that only grows,
so the lines of many processes do not mix.
"""
function write_activity!(event::AbstractString; id::AbstractString = _RECORDED_RUN[], fields...)
    try
        folder = _find_activity_folder()
        folder === nothing && return nothing
        at = time()
        day = joinpath(folder, Libc.strftime("%Y-%m-%d", at))
        isdir(day) || mkpath(day; mode = 0o700)
        line = sprint(_print_json, (; source = "test", event, time = at, id, fields...)) * "\n"
        flags = Base.Filesystem.JL_O_WRONLY | Base.Filesystem.JL_O_APPEND | Base.Filesystem.JL_O_CREAT
        file = Base.Filesystem.open(joinpath(day, "activity.jsonl"), flags, 0o600)
        try
            write(file, line)
        finally
            close(file)
        end
    catch exception
        exception isa InterruptException && rethrow()
    end
    nothing
end

_print_json(io::IO, value::Union{Bool, Integer}) = print(io, value)
_print_json(io::IO, ::Nothing) = print(io, "null")
_print_json(io::IO, value::AbstractFloat) =
    print(io, isfinite(value) ? Base.Ryu.writefixed(Float64(value), 6) : "null")

function _print_json(io::IO, value::AbstractString)
    print(io, '"')
    for character in value
        if character in ('"', '\\')
            print(io, '\\', character)
        elseif !isvalid(character)
            print(io, '�')
        elseif character < ' '
            print(io, "\\u", string(UInt32(character); base = 16, pad = 4))
        else
            print(io, character)
        end
    end
    print(io, '"')
end

function _print_json(io::IO, values::AbstractVector)
    print(io, '[')
    for (k, value) in enumerate(values)
        k == 1 || print(io, ',')
        _print_json(io, value)
    end
    print(io, ']')
end

function _print_json(io::IO, values::Union{NamedTuple, AbstractDict})
    print(io, '{')
    for (k, (name, value)) in enumerate(pairs(values))
        k == 1 || print(io, ',')
        _print_json(io, string(name))
        print(io, ':')
        _print_json(io, value)
    end
    print(io, '}')
end

# The checkouts whose files this process runs: those that `julia-worktree run` mounts,
# or else the one of the current folder.
_get_recorded_folders() = String.(split(get(ENV, "JULIA_WORKTREE_FOLDERS", pwd()), ':'; keepempty = false))

# The control group of this process, which names the recorded command or the job that it
# belongs to, or "" where no `/proc` tells it.
function _read_control_group()
    isfile("/proc/self/cgroup") || return ""
    for line in eachline("/proc/self/cgroup")
        startswith(line, "0::") && return line[4:end]
    end
    ""
end

"""
    record_test_run!(work, id, arguments; session = "") -> Int

Run `work`, which gives the exit code of the request or of the run `id`, between the
lines of its start and of its end. `session` is the folder of the session that runs a
request.
"""
function record_test_run!(work, id::AbstractString, arguments::AbstractVector{<:AbstractString};
                         session::AbstractString = "")
    _RECORDED_RUN[] = id
    write_activity!("start"; folders = _get_recorded_folders(), arguments, session,
                    job = get(ENV, "BOUNDED_RUN_JOB", ""), process = getpid(),
                    group = _read_control_group())
    code = nothing
    try
        code = work()
    finally
        write_activity!("end"; exit_code = code)
    end
    code
end

# The id of a request or of a run: the time in milliseconds and the process.
make_test_run_id() = string(round(Int, time() * 1000), "-", getpid())

# ============================================================================
# The folder of a tested commit.
#
# A tested commit is a commit on which GitHub ran all the parts and stored the
# data of the run. Each job of the workflow `TestedCommit.yml` runs the suites of
# one test package with `--coverage` and `--record`. The last job joins the files
# of the jobs into one folder, which the repository of tested commits keeps under
# the first 12 characters of the commit:
#
# - `map.tsv.gz`: what each part runs (`write_coverage_map`), packed with gzip;
# - `names.tsv.gz`: the table of names (`compute_name_table`), packed with gzip;
# - `record.tsv`: the record of each part;
# - `status.tsv`: the commit, its date, the counts, and each job and each part
#   that makes the tested commit red;
# - `check.tsv`: the check of the choice of the parts for the changes since the
#   tested commit before (`SelectionCheck`).
#
# The runner of a checkout reads the folder to select the parts of a change.
# ============================================================================

"""
    TestedCommitStatus

What the file `status.tsv` of a tested commit says: `commit`, the full hash; `date`, the
time of the commit in UTC, as `YYYY-MM-DDTHH:MM:SSZ`, so that the order of the texts is the
order of the times; `parts`, the count of the parts that have a record; `jobs`, the count
of the jobs; `failed_jobs`, each job that did not end with `success`, as `NAME =>
CONCLUSION`; and `failed_parts`, each part with an unmarked `Fail`, an `Error`, or a
result that is not `done`, as `SUITE/NAME`. A tested commit is green when both lists are
empty ([`is_tested_commit_green`](@ref)).
"""
struct TestedCommitStatus
    commit::String
    date::String
    parts::Int
    jobs::Int
    failed_jobs::Vector{Pair{String, String}}
    failed_parts::Vector{String}
end

"""
    is_tested_commit_green(status::TestedCommitStatus) -> Bool

Whether each job of the tested commit ended with `success` and each part passed.
"""
is_tested_commit_green(status::TestedCommitStatus) =
    isempty(status.failed_jobs) && isempty(status.failed_parts)

"The names of the files of the folder of a tested commit."
const TESTED_COMMIT_FILES = (map = "map.tsv.gz", names = "names.tsv.gz", record = "record.tsv",
                             status = "status.tsv", check = "check.tsv")

# The columns and the rows of a record file.
function _read_record_rows(path::AbstractString)
    lines = filter(!isempty, readlines(path))
    isempty(lines) && return (String[], Dict{String, String}[])
    columns = String.(split(first(lines), '\t'))
    (columns, [Dict(zip(columns, String.(split(line, '\t')))) for line in lines[2:end]])
end

_record_key(row) = get(row, "suite", "") * "/" * get(row, "part", "")
_record_counts(row) =
    Tuple(get(row, column, "") for column in ("result", "pass", "fail", "error", "broken"))

_is_failed_row(row) =
    get(row, "result", "") != "done" || get(row, "fail", "0") != "0" || get(row, "error", "0") != "0"

"""
    write_tested_commit_status!(path, status::TestedCommitStatus)

Write `status` into the file `path`, one field on each line, with tabs between the words:
`commit`, `date`, `parts`, `jobs`, `green yes` or `green no`, then a line `failed_job NAME
CONCLUSION` for each failed job and a line `failed_part SUITE/NAME` for each failed part.
"""
function write_tested_commit_status!(path::AbstractString, status::TestedCommitStatus)
    write_text_file!(path) do io
        println(io, "commit\t", status.commit)
        println(io, "date\t", status.date)
        println(io, "parts\t", status.parts)
        println(io, "jobs\t", status.jobs)
        println(io, "green\t", is_tested_commit_green(status) ? "yes" : "no")
        for (name, conclusion) in status.failed_jobs
            println(io, "failed_job\t", name, '\t', conclusion)
        end
        for part in status.failed_parts
            println(io, "failed_part\t", part)
        end
    end
end

"""
    read_tested_commit_status(path) -> TestedCommitStatus

The status that [`write_tested_commit_status!`](@ref) wrote into the file `path`.
"""
function read_tested_commit_status(path::AbstractString)
    fields = Dict{String, String}()
    failed_jobs = Pair{String, String}[]
    failed_parts = String[]
    for line in eachline(path)
        words = split(line, '\t')
        length(words) >= 2 || continue
        key = words[1]
        if key == "failed_job"
            push!(failed_jobs, String(words[2]) => (length(words) >= 3 ? String(words[3]) : ""))
        elseif key == "failed_part"
            push!(failed_parts, String(words[2]))
        else
            fields[key] = String(words[2])
        end
    end
    TestedCommitStatus(get(fields, "commit", ""), get(fields, "date", ""),
                       something(tryparse(Int, get(fields, "parts", "")), 0),
                       something(tryparse(Int, get(fields, "jobs", "")), 0), failed_jobs, failed_parts)
end

"""
    make_tested_commit_folder!(folder, job_folders, jobs; commit, date) -> TestedCommitStatus

Make the folder of a tested commit in `folder` from the files of the jobs that ran its
parts. Each folder of `job_folders` can hold the map `map.tsv`, the table of names
`names.tsv` and the record `record.tsv` of one job; `jobs` gives the end of each job, as
`NAME => CONCLUSION`. The folder gets the joined map, the joined table of names, the joined
record and the status ([`TESTED_COMMIT_FILES`](@ref)), and the status is the result.
"""
function make_tested_commit_folder!(folder::AbstractString, job_folders::AbstractVector{<:AbstractString},
                                    jobs::AbstractVector{<:Pair}; commit::AbstractString,
                                    date::AbstractString)
    mkpath(folder)
    maps = filter(isfile, [joinpath(job, "map.tsv") for job in job_folders])
    join_coverage_maps!(joinpath(folder, TESTED_COMMIT_FILES.map), maps)
    join_name_tables!(joinpath(folder, TESTED_COMMIT_FILES.names),
                      filter(isfile, [joinpath(job, "names.tsv") for job in job_folders]))
    columns = String[]
    rows = Dict{String, String}[]
    for record in filter(isfile, [joinpath(job, "record.tsv") for job in job_folders])
        found, found_rows = _read_record_rows(record)
        isempty(columns) && append!(columns, found)
        append!(rows, found_rows)
    end
    write_text_file!(joinpath(folder, TESTED_COMMIT_FILES.record)) do io
        isempty(columns) && return
        println(io, join(columns, '\t'))
        for row in rows
            println(io, join((get(row, column, "") for column in columns), '\t'))
        end
    end
    failed_jobs = [String(name) => String(conclusion) for (name, conclusion) in jobs
                   if conclusion != "success"]
    failed_parts = sort!([_record_key(row) for row in rows if _is_failed_row(row)])
    status = TestedCommitStatus(String(commit), String(date), length(rows), length(jobs),
                                failed_jobs, failed_parts)
    write_tested_commit_status!(joinpath(folder, TESTED_COMMIT_FILES.status), status)
    status
end

"""
    remove_old_tested_commits!(store, count) -> Vector{String}

Remove the folders of the oldest tested commits of the folder `store`, by the date in
their status, so that `count` of them stay; give the names of the removed folders. A
folder with no status is no tested commit and stays.
"""
function remove_old_tested_commits!(store::AbstractString, count::Integer)
    dated = Tuple{String, String}[]
    for name in readdir(store)
        status = joinpath(store, name, TESTED_COMMIT_FILES.status)
        isfile(status) && push!(dated, (read_tested_commit_status(status).date, name))
    end
    sort!(dated; rev = true)
    removed = [name for (_, name) in dated[count + 1:end]]
    for name in removed
        rm(joinpath(store, name); recursive = true)
    end
    sort!(removed)
end

"""
    get_tested_commit_store() -> String

The folder of the clones of the repositories of tested commits: the value of
`PROJECTURED_TESTED_COMMITS` when it is set, or else `~/.cache/projectured-tested-commits`.
The clone for a repository is the folder with the name of the repository in it
([`repository_name`](@ref)), and the folder of a tested commit in the clone has the first
12 characters of the commit as its name.
"""
get_tested_commit_store() =
    get(ENV, "PROJECTURED_TESTED_COMMITS", joinpath(homedir(), ".cache", "projectured-tested-commits"))

"""
    find_tested_commit(root; revision = "HEAD") -> Union{Nothing, NamedTuple}

The newest tested commit among the first parents of `revision` of the repository at
`root`, in its clone in [`get_tested_commit_store`](@ref), as `(; folder, commit,
distance)`: the folder of the tested commit, its full commit, and the count of the commits
after it up to `revision`. So a branch finds the tested commit of `main` before its fork, or
a tested commit of its own. `nothing` when no first parent is a tested commit. `store`
names another clone.
"""
function find_tested_commit(root::AbstractString; revision::AbstractString = "HEAD",
                            store::AbstractString = joinpath(get_tested_commit_store(), repository_name(root)))
    isdir(store) || return nothing
    names = Set(readdir(store))
    for (k, commit) in enumerate(first_parent_commits(root; revision))
        commit[1:12] in names || continue
        folder = joinpath(store, commit[1:12])
        isfile(joinpath(folder, TESTED_COMMIT_FILES.status)) &&
            isfile(joinpath(folder, TESTED_COMMIT_FILES.map)) || continue
        return (; folder, commit, distance = k - 1)
    end
    nothing
end

"""
    SelectionCheck

The check of the choice of the parts at a tested commit: `previous`, the tested commit
before it; `selected`, the parts that the runner chose for the changes since `previous`;
`seconds`, the time of the selected parts and of all the parts in the record of this
commit; `changed`, each part whose result or counts differ from the record of `previous`,
or that it has not, as `SUITE/NAME => (old, new)`; `missed`, the changed parts that the
runner did not choose; and `unchecked`, the jobs that gave no choice, whose parts the check
leaves out. A miss is a fault of the choice: it needs a fix of the rule or a mark on the
part.
"""
struct SelectionCheck
    previous::String
    selected::Set{String}
    seconds::NamedTuple{(:selected, :all), Tuple{Float64, Float64}}
    changed::Vector{Pair{String, Tuple{String, String}}}
    missed::Vector{String}
    unchecked::Vector{String}
end

"""
    compute_selection_check(previous, previous_rows, rows, selected; unchecked = String[])
        -> SelectionCheck

The check of the parts `selected` for the changes since the tested commit `previous`,
whose record has the rows `previous_rows`, by the record `rows` of the run of all the parts
of the jobs that gave a choice. `unchecked` names the other jobs.
"""
function compute_selection_check(previous::AbstractString, previous_rows, rows, selected::Set{String};
                                 unchecked::AbstractVector{<:AbstractString} = String[])
    known = Dict(_record_key(row) => row for row in previous_rows)
    text(row) = row === nothing ? "none" : join(_record_counts(row), " ")
    changed = Pair{String, Tuple{String, String}}[]
    for row in rows
        key = _record_key(row)
        old = get(known, key, nothing)
        (old === nothing || _record_counts(old) != _record_counts(row)) &&
            push!(changed, key => (text(old), text(row)))
    end
    sort!(changed; by = first)
    seconds(keep) = sum((something(tryparse(Float64, get(row, "seconds", "")), 0.0) for row in rows
                         if keep(_record_key(row))); init = 0.0)
    SelectionCheck(String(previous), selected, (selected = seconds(in(selected)), all = seconds(_ -> true)),
                   changed, [key for (key, _) in changed if !(key in selected)], String.(unchecked))
end

"""
    write_selection_check!(path, check::SelectionCheck)

Write `check` into the file `path`, one field on each line with tabs between the words:
`previous`, `selected COUNT SECONDS`, `all SECONDS`, then `changed SUITE/NAME OLD NEW` for
each changed part, `missed SUITE/NAME` for each miss, and `unchecked JOB` for each job with
no choice.
"""
function write_selection_check!(path::AbstractString, check::SelectionCheck)
    write_text_file!(path) do io
        println(io, "previous\t", check.previous)
        println(io, "selected\t", length(check.selected), '\t', round(check.seconds.selected; digits = 1))
        println(io, "all\t", round(check.seconds.all; digits = 1))
        for (key, (old, new)) in check.changed
            println(io, "changed\t", key, '\t', old, '\t', new)
        end
        for key in check.missed
            println(io, "missed\t", key)
        end
        for job in check.unchecked
            println(io, "unchecked\t", job)
        end
    end
end

# usage: julia tool/make-tested-commit.jl --commit HASH --date DATE --jobs JOBS --into STORE
#            [--keep N] JOB_FOLDER [JOB_FOLDER ...]
#
# Make the folder of a tested commit, STORE/<the first 12 characters of HASH>, from the
# files of the jobs of the workflow TestedCommit.yml: the map, the table of names, the
# record and the chosen parts in each JOB_FOLDER, and the end of each job in the file JOBS,
# one `NAME CONCLUSION` with a tab between them on each line. When STORE holds a tested
# commit among the first parents of HASH, the folder gets the check of the choice of the
# parts. Then remove the folders of the oldest tested commits of STORE, so that N of them
# stay (default 200). Run it in the checkout of HASH. This process loads no package.
include(joinpath(@__DIR__, "..", "test", "kernel", "runner", "TestSupervisor.jl"))

function make_tested_commit_from_arguments(arguments::AbstractVector{<:AbstractString})
    words = String.(arguments)
    options = Dict{String, String}("--keep" => "200")
    folders = String[]
    k = 1
    while k <= length(words)
        if startswith(words[k], "--")
            k < length(words) || error("the option $(words[k]) needs a value")
            options[words[k]] = words[k + 1]
            k += 2
        else
            push!(folders, words[k])
            k += 1
        end
    end
    for name in ("--commit", "--date", "--jobs", "--into")
        haskey(options, name) || error("the option $name is missing")
    end
    commit = options["--commit"]
    length(commit) >= 12 || error("no commit hash: $commit")
    jobs = Pair{String, String}[]
    for line in eachline(options["--jobs"])
        words = split(line, '\t')
        length(words) >= 2 && push!(jobs, String(words[1]) => String(words[2]))
    end
    store = options["--into"]
    status = make_tested_commit_folder!(joinpath(store, commit[1:12]), folders, jobs;
                                        commit, date = options["--date"])
    println("The tested commit $(commit[1:12]): $(status.parts) parts of $(status.jobs) jobs, ",
            is_tested_commit_green(status) ? "green." : "red.")
    for (name, conclusion) in status.failed_jobs
        println("  the job $name ended with $conclusion")
    end
    for part in status.failed_parts
        println("  the part $part did not pass")
    end
    _check_selection(store, commit, folders)
    removed = remove_old_tested_commits!(store, parse(Int, options["--keep"]))
    isempty(removed) || println("Removed the folders of $(length(removed)) older tested commits.")
    0
end

# The check of the parts that the jobs chose for the changes since the tested commit before
# `commit`, into the folder of `commit`.
function _check_selection(store::AbstractString, commit::AbstractString, folders)
    root = _git_text(pwd(), `rev-parse --show-toplevel`)
    previous = find_tested_commit(root; revision = commit * "^", store)
    if previous === nothing
        println("No tested commit is a first parent of $(commit[1:12]); the choice is not checked.")
        return
    end
    selected = Set{String}()
    rows = Dict{String, String}[]
    unchecked = String[]
    for folder in folders
        name_file = joinpath(folder, "job.txt")
        name = isfile(name_file) ? strip(read(name_file, String)) : basename(folder)
        chosen = joinpath(folder, "selected.tsv")
        record = joinpath(folder, "record.tsv")
        isfile(record) || continue
        isfile(chosen) || (push!(unchecked, name); continue)
        union!(selected, filter(!isempty, readlines(chosen)))
        append!(rows, last(_read_record_rows(record)))
    end
    previous_rows = last(_read_record_rows(joinpath(previous.folder, TESTED_COMMIT_FILES.record)))
    check = compute_selection_check(previous.commit, previous_rows, rows, selected; unchecked)
    write_selection_check!(joinpath(store, commit[1:12], TESTED_COMMIT_FILES.check), check)
    println("The check of the choice since $(previous.commit[1:12]): $(length(check.selected)) parts chosen ",
            "of $(length(rows)), $(round(check.seconds.selected; digits = 1)) s of ",
            "$(round(check.seconds.all; digits = 1)) s; $(length(check.changed)) parts changed, ",
            "$(length(check.missed)) missed.")
    foreach(key -> println("  missed: ", key), check.missed)
    foreach(job -> println("  the job $job gave no choice"), check.unchecked)
end

exit(make_tested_commit_from_arguments(ARGS))

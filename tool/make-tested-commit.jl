# usage: julia tool/make-tested-commit.jl --commit HASH --date DATE --jobs JOBS --into STORE
#            [--keep N] JOB_FOLDER [JOB_FOLDER ...]
#
# Make the folder of a tested commit, STORE/<the first 12 characters of HASH>, from the
# files of the jobs of the workflow TestedCommit.yml: the map and the record in each
# JOB_FOLDER, and the end of each job in the file JOBS, one `NAME CONCLUSION` with a tab
# between them on each line. Then remove the folders of the oldest tested commits of
# STORE, so that N of them stay (default 200). This process loads no package.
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
    removed = remove_old_tested_commits!(store, parse(Int, options["--keep"]))
    isempty(removed) || println("Removed the folders of $(length(removed)) older tested commits.")
    0
end

exit(make_tested_commit_from_arguments(ARGS))

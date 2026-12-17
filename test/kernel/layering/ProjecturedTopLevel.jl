# ═══════════════════════════════════════════════════════════════════════════
# layering/ProjecturedTopLevel.jl
#
# The lists of the guard of PAR-TOP-LEVEL-DECLARES (`CheckTopLevel.jl`) for this
# repository: the files whose `__init__` holds only work of a process, and the
# forms of main that break the rule, each with its reason. The steps of
# `plan/pending/the-top-level-of-the-sources-only-declares.md` empty the second
# list.
# ═══════════════════════════════════════════════════════════════════════════

"""The folder of this repository."""
const PROJECTURED_REPOSITORY_ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))

"""
The files of this repository whose `__init__` holds only work of a process, as
`file => what it does`.
"""
const PROJECTURED_PROCESS_INITS = Pair{String,String}[
    "source/adapter/adaptagrams/AdaptagramsLayout.jl" =>
        "resets whether the warning that the native shim is not built was said",
    "source/backend/sdl/SdlBackend.jl" =>
        "resets the probes of the machine and the table of the replaced key methods, and sets two variables of the environment",
    "source/kernel/reference/ReferenceModule.jl" =>
        "puts a hint for an error into a table of `Base`",
    "source/tool/precompile/PrecompileFailure.jl" =>
        "reports the failures of the packages that loaded, and puts a callback into a table of `Base`",
    "source/platform/display/EditorDisplay.jl" =>
        "empties the place of the editor of the REPL, which a package image can hold from the build",
    "source/platform/task/TaskExecution.jl" =>
        "removes the folder of the output of the tasks when the process exits",
    "source/platform/terminal/TerminalToWidget.jl" =>
        "ends the groups of the programs that still run when the process exits",
]

"""
The forms of main that break PAR-TOP-LEVEL-DECLARES, as `form => reason`. A
form is its file and what it does, with no line (`KnownViolations.jl`).
"""
const PROJECTURED_TOP_LEVEL_KNOWN = Pair{String,String}[
]

"""
    check_projectured_top_level(package_name; name)
    check_projectured_top_level(; name = "projectured")

The guard of PAR-TOP-LEVEL-DECLARES for the package `package_name` of this
repository, for its example package and for its test package: the three
packages whose suite is the suite of the test package. With no package, the
guard reads each package of the repository.
"""
function check_projectured_top_level(package_name::AbstractString; name = package_name)
    names = [candidate for candidate in (package_name, package_name * "Example", package_name * "Test")
             if isdir(joinpath(PROJECTURED_REPOSITORY_ROOT, "package", candidate))]
    check_top_level(PROJECTURED_REPOSITORY_ROOT, names; name,
                    process_inits = PROJECTURED_PROCESS_INITS,
                    known = PROJECTURED_TOP_LEVEL_KNOWN)
end

function check_projectured_top_level(; name = "projectured")
    folder = joinpath(PROJECTURED_REPOSITORY_ROOT, "package")
    names = sort([candidate for candidate in readdir(folder)
                  if isfile(joinpath(folder, candidate, "src", candidate * ".jl"))])
    check_top_level(PROJECTURED_REPOSITORY_ROOT, names; name,
                    process_inits = PROJECTURED_PROCESS_INITS,
                    known = PROJECTURED_TOP_LEVEL_KNOWN)
end

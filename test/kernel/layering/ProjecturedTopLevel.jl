# ═══════════════════════════════════════════════════════════════════════════
# layering/ProjecturedTopLevel.jl
#
# The lists of the guard of PAR-TOP-LEVEL-DECLARES (`CheckTopLevel.jl`) for this
# repository: the macros of one file that only declare, and the files whose
# `__init__` holds only work of a process. No form of this repository breaks the
# rule, so there is no list of known forms.
# ═══════════════════════════════════════════════════════════════════════════

"""The folder of this repository."""
const PROJECTURED_REPOSITORY_ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))

"""
The macros that one file of this repository defines and uses, and whose call
only declares. `@dm_cell_document` is the `@document_preset` of
`test/kernel/document/DocumentMacroTest.jl`.
"""
const PROJECTURED_DECLARING_MACROS = Symbol[Symbol("@dm_cell_document")]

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
    "test/backend/sdl/SdlSuite.jl" =>
        "starts the SDL library, which each test that draws needs",
    "test/projectured/ProjecturedSuite.jl" =>
        "starts the SDL library, which each test that draws needs",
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
                    declaring_macros = PROJECTURED_DECLARING_MACROS,
                    process_inits = PROJECTURED_PROCESS_INITS)
end

function check_projectured_top_level(; name = "projectured")
    folder = joinpath(PROJECTURED_REPOSITORY_ROOT, "package")
    names = sort([candidate for candidate in readdir(folder)
                  if isfile(joinpath(folder, candidate, "src", candidate * ".jl"))])
    check_top_level(PROJECTURED_REPOSITORY_ROOT, names; name,
                    declaring_macros = PROJECTURED_DECLARING_MACROS,
                    process_inits = PROJECTURED_PROCESS_INITS)
end

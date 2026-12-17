# ============================================================================
# Run the argument guard, `test/projectured/guard/ArgumentGuard.jl`.
# It needs no environment and no dependency. A path names the root of another
# repository, whose `source/` and `example/` it reads:
#
#     julia test/suite/arguments.jl
#     julia test/suite/arguments.jl --report
#     julia test/suite/arguments.jl ../omnet-julia
# ============================================================================

include(joinpath(@__DIR__, "..", "kernel", "layering", "KnownViolations.jl"))
include(joinpath(@__DIR__, "..", "projectured", "guard", "ArgumentGuard.jl"))

paths = filter(argument -> !startswith(argument, "--"), ARGS)
root = isempty(paths) ? normpath(joinpath(@__DIR__, "..", "..")) :
       abspath(first(paths))
if "--report" in ARGS
    argument_report(root)
else
    found = isempty(paths) ? known_argument_violations(root) :
            (; new = argument_violations(root), listed = String[], stale = String[])
    bad = vcat(found.new, found.stale)
    if !isempty(found.listed)
        println("$(length(found.listed)) known argument violation(s), on ARGUMENT_KNOWN:")
        foreach(v -> println("  ", v), found.listed)
    end
    if isempty(bad)
        println("every public definition keeps the optional clause, or says why not")
    else
        println("$(length(bad)) argument violation(s):")
        foreach(v -> println("  ", v), bad)
        exit(1)
    end
end

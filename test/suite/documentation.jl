# ============================================================================
# Run the documentation guard, `test/projectured/guard/DocumentationGuard.jl`.
# It needs no environment and no dependency:
#
#     julia test/suite/documentation.jl
# ============================================================================

include(joinpath(@__DIR__, "..", "kernel", "layering", "KnownViolations.jl"))
include(joinpath(@__DIR__, "..", "projectured", "guard", "DocumentationGuard.jl"))

root = normpath(joinpath(@__DIR__, "..", ".."))
found = known_documentation_violations(root)
bad = vcat(found.new, found.stale)
report = documentation_report(root)
if !isempty(found.listed)
    println("$(length(found.listed)) known violation(s) of the writing rules, on DOCUMENTATION_KNOWN:")
    foreach(violation -> println("  ", violation), found.listed)
end
if isempty(bad)
    println("every document keeps the rules a program can check")
else
    println("$(length(bad)) violation(s) of the writing rules:")
    foreach(violation -> println("  ", violation), bad)
end
println("\n$(length(report)) line(s) for a person to read:")
foreach(line -> println("  ", line), report)
exit(isempty(bad) ? 0 : 1)

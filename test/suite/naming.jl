# ============================================================================
# Run the naming guard, `test/projectured/guard/NamingGuard.jl`.
# It needs no environment and no dependency:
#
#     julia test/suite/naming.jl
# ============================================================================

include(joinpath(@__DIR__, "..", "projectured", "guard", "NamingGuard.jl"))

root = normpath(joinpath(@__DIR__, "..", ".."))
bad = naming_violations(root)
if isempty(bad)
    println("every name the guard can read follows the law")
else
    println("$(length(bad)) naming violation(s):")
    foreach(v -> println("  ", v), bad)
    exit(1)
end

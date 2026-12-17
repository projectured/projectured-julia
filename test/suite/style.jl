# ============================================================================
# Run the style guard, `test/projectured/guard/StyleGuard.jl`.
# It needs no environment and no dependency:
#
#     julia test/suite/style.jl
# ============================================================================

include(joinpath(@__DIR__, "..", "kernel", "layering", "KnownViolations.jl"))
include(joinpath(@__DIR__, "..", "projectured", "guard", "StyleGuard.jl"))

root = normpath(joinpath(@__DIR__, "..", ".."))
found = known_style_violations(root)
bad = vcat(found.new, found.stale)
if !isempty(found.listed)
    println("$(length(found.listed)) known style violation(s), on STYLE_KNOWN:")
    foreach(v -> println("  ", v), found.listed)
end
if isempty(bad)
    println("every font, color and size the guard can read comes from a theme")
else
    println("$(length(bad)) style violation(s):")
    foreach(v -> println("  ", v), bad)
    exit(1)
end

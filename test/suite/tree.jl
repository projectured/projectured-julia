# ============================================================================
# Run the tree guard, `test/projectured/guard/TreeGuard.jl`.
# It needs no environment and no dependency:
#
#     julia test/suite/tree.jl
# ============================================================================

include(joinpath(@__DIR__, "..", "projectured", "guard", "TreeGuard.jl"))

root = normpath(joinpath(@__DIR__, "..", ".."))
bad = tree_violations(root)
if isempty(bad)
    println("every folder holds one kind of thing")
else
    println("$(length(bad)) violation(s) of the tree rules:")
    foreach(v -> println("  ", v), bad)
    exit(1)
end

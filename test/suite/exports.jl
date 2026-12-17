# ============================================================================
# Run the export guard, `test/projectured/guard/ExportGuard.jl`.
# It needs no environment and no dependency:
#
#     julia test/suite/exports.jl
#     julia test/suite/exports.jl --report
# ============================================================================

include(joinpath(@__DIR__, "..", "kernel", "layering", "KnownViolations.jl"))
include(joinpath(@__DIR__, "..", "projectured", "guard", "ExportGuard.jl"))

root = normpath(joinpath(@__DIR__, "..", ".."))
if "--report" in ARGS
    export_report(root)
else
    found = known_export_violations(root)
    bad = vcat(found.new, found.stale)
    if !isempty(found.listed)
        println("$(length(found.listed)) known export violation(s), on EXPORT_KNOWN:")
        foreach(v -> println("  ", v), found.listed)
    end
    if isempty(bad)
        println("every export block has one statement for each fragment")
    else
        println("$(length(bad)) export violation(s):")
        foreach(v -> println("  ", v), bad)
        exit(1)
    end
end

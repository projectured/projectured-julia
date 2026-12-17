# The report of the argument guard: how many positional arguments the
# definitions of `source/` and `example/` take, and every public one over the
# rule of three. See documentation/rule/code-quality-rules.md §4.
#
#     julia tool/survey-arguments.jl
#
# The guard is `test/projectured/guard/ArgumentGuard.jl`, and it holds the parser
# and the protocol list. This command gives what fails:
#
#     julia test/suite/arguments.jl

include(joinpath(@__DIR__, "..", "test", "kernel", "layering", "KnownViolations.jl"))
include(joinpath(@__DIR__, "..", "test", "projectured", "guard", "ArgumentGuard.jl"))

argument_report(normpath(joinpath(@__DIR__, "..")))

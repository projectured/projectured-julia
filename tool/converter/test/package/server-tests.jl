# Tests the replacements for the packages of a server, with a real server and its client. It also tests the dictionaries of two packages, which keep their text.
#
#     julia --startup-file=no --project=<a project with the packages> tool/converter/test/package/server-tests.jl <rules> [<giulia>]
#
# <rules> is `HttpRules.jl`, `McpRules.jl` or `DictionaryRules.jl`. Without <giulia>, the tests run in Julia only.

using Test
include(joinpath(@__DIR__, "..", "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: run_part

const SERVER_RULES = include(joinpath(@__DIR__, basename(ARGS[1])))

@testset "$(SERVER_RULES.name)" begin
    for (name, part) in SERVER_RULES.parts
        for test in part.tests, owner in part.packages
            isdefined(owner, test) && Base.invokelatest(getglobal(owner, test))
        end
        length(ARGS) > 1 || continue
        run = mktempdir(folder -> run_part(SERVER_RULES, name, abspath(ARGS[2]), folder))
        @test run.faults == [] && [test.name => test.fault for test in run.tests if test.giulia != "passed"] == [] && length(run.tests) == length(part.tests)
    end
end

"""
    test_openrouter_layering()

Static layered-architecture guard for `ProjecturedOpenRouter`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedOpenRouter`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_openrouter_layering()
    main = get_package_source_root(ProjecturedOpenRouter)
    check_layering(main, pathof(ProjecturedOpenRouter);
                   name = "openrouter",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedOpenRouter; all = true)
                         if isdefined(ProjecturedOpenRouter, n) &&
                            getfield(ProjecturedOpenRouter, n) isa Module &&
                            getfield(ProjecturedOpenRouter, n) !== ProjecturedOpenRouter &&
                            parentmodule(getfield(ProjecturedOpenRouter, n)) !== ProjecturedOpenRouter))
    check_projectured_top_level("ProjecturedOpenRouter")
end

"""
    test_openrouter()

Run this package's whole suite: the layering guard, the requests and answers of
the relevance model with a stand-in for the network, and one live request that
skips itself when no key is exported.
"""
const test_openrouter = TestSuite("ProjecturedOpenRouter", [
    test_openrouter_layering,
    test_openrouter_relevance,
    test_openrouter_live,
])

export test_openrouter, test_openrouter_layering, test_openrouter_relevance, test_openrouter_live

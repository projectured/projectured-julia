"""
    test_openrouter_layering()

Static layered-architecture guard for `ProjecturedOpenRouter`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedOpenRouter`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_openrouter_layering()
    main = get_package_source_root(ProjecturedOpenRouter)
    check_layering(main, pathof(ProjecturedOpenRouter);
                   name = "openrouter")
    check_projectured_top_level("ProjecturedOpenRouter")
    check_projectured_global_state("ProjecturedOpenRouter")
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

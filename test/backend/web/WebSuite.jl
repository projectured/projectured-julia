include("WebTest.jl")

"""
    test_web_layering()

Static layered-architecture guard for `ProjecturedWeb`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedWeb`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_web_layering()
    main = get_package_source_root(ProjecturedWeb)
    check_layering(main, pathof(ProjecturedWeb);
                   name = "web")
    check_projectured_top_level("ProjecturedWeb")
end

"""
    test_web()

Run the whole suite of `ProjecturedWeb`: the layering guard and every test of the package.
"""
const test_web = TestSuite("ProjecturedWeb", [
    test_web_layering,
    test_web_backend,
])

export test_web, test_web_layering, test_web_backend

include("ConsoleBackendTest.jl")

"""
    test_console_layering()

Static layered-architecture guard for `ProjecturedConsole`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedConsole`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_console_layering()
    main = get_package_source_root(ProjecturedConsole)
    check_layering(main, pathof(ProjecturedConsole);
                   name = "console")
    check_projectured_top_level("ProjecturedConsole")
    check_projectured_global_state("ProjecturedConsole")
end

"""
    test_console()

Run the whole suite of `ProjecturedConsole`: the layering guard and every test of the package.
"""
const test_console = TestSuite("ProjecturedConsole", [
    test_console_layering,
    test_console_backend,
])

export test_console, test_console_layering, test_console_backend

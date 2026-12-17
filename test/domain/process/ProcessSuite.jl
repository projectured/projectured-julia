"""
    test_process_layering()

Static layered-architecture guard for `ProjecturedProcess`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedProcess`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_process_layering()
    main = get_package_source_root(ProjecturedProcess)
    check_layering(main, pathof(ProjecturedProcess);
                   name = "process")
    check_projectured_top_level("ProjecturedProcess")
    check_projectured_global_state("ProjecturedProcess")
end

"""
    test_process()

Run this package's whole suite: the layering guard and every process test.
"""
const test_process = TestSuite("ProjecturedProcess", [
    test_process_layering,
    test_process_document,
    test_process_debug,
    test_process_diagram,
    test_process_to_julia_code,
    test_process_to_syntax,
    test_process_theme,
])

export test_process, test_process_layering, test_process_document, test_process
export test_process_debug, test_process_diagram, test_process_to_julia_code
export test_process_to_syntax, test_process_theme

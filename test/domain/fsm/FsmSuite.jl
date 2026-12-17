"""
    test_fsm_layering()

Static layered-architecture guard for `ProjecturedFSM`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedFSM`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_fsm_layering()
    main = get_package_source_root(ProjecturedFSM)
    check_layering(main, pathof(ProjecturedFSM);
                   name = "fsm")
    check_projectured_top_level("ProjecturedFSM")
    check_projectured_global_state("ProjecturedFSM")
end

"""
    test_fsm()

Run this package's whole suite: the layering guard and every fsm test.
"""
const test_fsm = TestSuite("ProjecturedFSM", [
    test_fsm_layering,
    test_fsm_document,
    test_fsm_diagram,
    test_fsm_to_julia_code,
    test_fsm_example_run,
    test_fsm_to_syntax,
    test_fsm_theme,
])

export test_fsm, test_fsm_layering, test_fsm_document, test_fsm
export test_fsm_diagram, test_fsm_to_julia_code, test_fsm_example_run, test_fsm_to_syntax, test_fsm_theme

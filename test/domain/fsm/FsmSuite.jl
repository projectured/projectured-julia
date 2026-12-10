"""
    test_fsm_layering()

Static layered-architecture guard for `ProjecturedFSM`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedFSM`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_fsm_layering()
    main = get_package_source_root(ProjecturedFSM)
    check_layering(main, pathof(ProjecturedFSM);
                   name = "fsm",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedFSM; all = true)
                         if isdefined(ProjecturedFSM, n) &&
                            getfield(ProjecturedFSM, n) isa Module &&
                            getfield(ProjecturedFSM, n) !== ProjecturedFSM &&
                            parentmodule(getfield(ProjecturedFSM, n)) !== ProjecturedFSM))
    check_projectured_top_level("ProjecturedFSM")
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

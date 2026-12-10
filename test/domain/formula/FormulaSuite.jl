"""
    test_formula_layering()

Static layered-architecture guard for `ProjecturedFormula`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedFormula`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_formula_layering()
    main = get_package_source_root(ProjecturedFormula)
    check_layering(main, pathof(ProjecturedFormula);
                   name = "formula",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedFormula; all = true)
                         if isdefined(ProjecturedFormula, n) &&
                            getfield(ProjecturedFormula, n) isa Module &&
                            getfield(ProjecturedFormula, n) !== ProjecturedFormula &&
                            parentmodule(getfield(ProjecturedFormula, n)) !== ProjecturedFormula))
    check_projectured_top_level("ProjecturedFormula")
end

"""
    test_formula()

Run this package's whole suite: the layering guard and every formula test.
"""
const test_formula = TestSuite("ProjecturedFormula", [
    test_formula_layering,
    test_formula_to_syntax,
    test_formula_theme,
    test_formula_file,
    test_formula_math,
    test_formula_names,
    test_formula_evaluation,
    test_formula_stored_value,
    test_formula_task,
    test_formula_task_waits_for_a_busy_editor,
    test_formula_grid,
    test_formula_frame_guards,
])

export test_formula, test_formula_layering, test_formula_to_syntax, test_formula_theme,
       test_formula_file, test_formula_math, test_formula_names,
       test_formula_evaluation, test_formula_stored_value, test_formula_task,
       test_formula_task_waits_for_a_busy_editor, test_formula_grid, test_formula_frame_guards

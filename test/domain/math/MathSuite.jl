"""
    test_math_layering()

Static layered-architecture guard for `ProjecturedMath`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedMath`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_math_layering()
    main = get_package_source_root(ProjecturedMath)
    check_layering(main, pathof(ProjecturedMath);
                   name = "math")
    check_projectured_top_level("ProjecturedMath")
    check_projectured_global_state("ProjecturedMath")
end

"""
    test_math()

Run this package's whole suite: the layering guard and every math test.
"""
const test_math = TestSuite("ProjecturedMath", [
    test_math_layering,
    test_math_to_syntax,
    test_math_to_graphics,
    test_math_theme,
    test_math_parser,
])

export test_math, test_math_layering, test_math_to_syntax, test_math_to_graphics, test_math_theme, test_math_parser

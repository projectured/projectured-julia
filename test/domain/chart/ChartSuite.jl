"""
    test_chart_layering()

Static layered-architecture guard for `ProjecturedChart`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedChart`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_chart_layering()
    main = get_package_source_root(ProjecturedChart)
    check_layering(main, pathof(ProjecturedChart);
                   name = "chart",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedChart; all = true)
                         if isdefined(ProjecturedChart, n) &&
                            getfield(ProjecturedChart, n) isa Module &&
                            getfield(ProjecturedChart, n) !== ProjecturedChart &&
                            parentmodule(getfield(ProjecturedChart, n)) !== ProjecturedChart))
    check_projectured_top_level("ProjecturedChart")
end

"""
    test_chart()

Run this package's whole suite: the layering guard and every chart test.
"""
const test_chart = TestSuite("ProjecturedChart", [
    test_chart_layering,
    TestPart(test_chart_projection; level = :slow),
    test_chart_scale,
    test_chart_theme,
    test_chart_pie,
    test_chart_time_axis,
    test_chart_verbs,
    test_chart_tab,
    test_chart_view_gestures,
])

export test_chart, test_chart_layering, test_chart_projection, test_chart
export test_chart_scale, test_chart_theme, test_chart_pie, test_chart_time_axis, test_chart_verbs, test_chart_tab

"""
    test_pivot_layering()

Static layered-architecture guard for `ProjecturedPivot`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedPivot`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_pivot_layering()
    main = get_package_source_root(ProjecturedPivot)
    check_layering(main, pathof(ProjecturedPivot);
                   name = "pivot",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedPivot; all = true)
                         if isdefined(ProjecturedPivot, n) &&
                            getfield(ProjecturedPivot, n) isa Module &&
                            getfield(ProjecturedPivot, n) !== ProjecturedPivot &&
                            parentmodule(getfield(ProjecturedPivot, n)) !== ProjecturedPivot))
    check_projectured_top_level("ProjecturedPivot")
end

"""
    test_pivot()

Run this package's whole suite: the layering guard and every pivot test.
"""
const test_pivot = TestSuite("ProjecturedPivot", [
    test_pivot_layering,
    test_pivot_cross_table,
    test_pivot_table_projection,
    test_pivot_zone_edits,
    test_pivot_cell_views,
    test_pivot_chart_views,
    test_pivot_totals,
    test_pivot_group_view,
    test_pivot_derived_dimensions,
    test_pivot_table_display,
    test_pivot_assistant_api,
])

export test_pivot, test_pivot_layering, test_pivot_cross_table, test_pivot_table_projection, test_pivot_zone_edits, test_pivot_cell_views, test_pivot_chart_views, test_pivot_totals, test_pivot_group_view, test_pivot_derived_dimensions, test_pivot_table_display, test_pivot_assistant_api

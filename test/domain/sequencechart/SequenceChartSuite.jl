"""
    test_sequencechart_layering()

Static layered-architecture guard for `ProjecturedSequenceChart`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedSequenceChart`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_sequencechart_layering()
    main = get_package_source_root(ProjecturedSequenceChart)
    check_layering(main, pathof(ProjecturedSequenceChart);
                   name = "sequencechart",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedSequenceChart; all = true)
                         if isdefined(ProjecturedSequenceChart, n) &&
                            getfield(ProjecturedSequenceChart, n) isa Module &&
                            getfield(ProjecturedSequenceChart, n) !== ProjecturedSequenceChart &&
                            parentmodule(getfield(ProjecturedSequenceChart, n)) !== ProjecturedSequenceChart))
    check_projectured_top_level("ProjecturedSequenceChart")
end

"""
    test_sequencechart()

Run this package's whole suite: the layering guard and every sequencechart test.
"""
const test_sequencechart = TestSuite("ProjecturedSequenceChart", [
    test_sequencechart_layering,
    test_sequencechart_geometry,
    test_sequencechart_projection,
    test_sequencechart_diagram,
    test_sequencechart_scale,
    test_sequencechart_selection,
    test_sequencechart_theme,
    test_sequencechart_verbs,
    test_sequencechart_view_gestures,
])

export test_sequencechart, test_sequencechart_layering, test_sequencechart_projection, test_sequencechart_geometry
export test_sequencechart_diagram, test_sequencechart_scale, test_sequencechart_selection, test_sequencechart_theme, test_sequencechart_verbs

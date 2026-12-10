"""
    test_dataframes_layering()

Static layered-architecture guard for `ProjecturedDataFrames`. The modules
that the package root binds from the packages below it are the aliases that
the source files import.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedDataFrames`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_dataframes_layering()
    main = get_package_source_root(ProjecturedDataFrames)
    check_layering(main, pathof(ProjecturedDataFrames);
                   name = "dataframes")
    check_projectured_top_level("ProjecturedDataFrames")
    check_projectured_global_state("ProjecturedDataFrames")
end

"""
    test_dataframes()

Run this package's whole suite: the layering guard, the shape of the example
factory, the view of a data frame, its columns, its filters, its order, its
refresh, its duplicate, its theme, and a frame shown through the display.
"""
const test_dataframes = TestSuite("ProjecturedDataFrames", [
    test_dataframes_layering,
    test_data_frame_example,
    test_data_frame_view,
    test_data_frame_table,
    test_data_frame_columns,
    test_data_frame_paths,
    test_data_frame_cells,
    test_data_frame_row_edits,
    test_data_frame_row_page,
    test_data_frame_column_edits,
    test_data_frame_find,
    test_data_frame_filter,
    test_data_frame_sort,
    test_data_frame_refresh,
    test_data_frame_duplicate,
    test_data_frame_column_width,
    test_data_frame_theme,
    test_data_frame_display,
    test_data_frame_verbs,
])

export test_dataframes, test_dataframes_layering, test_data_frame_example, test_data_frame_view, test_data_frame_verbs,
       test_data_frame_row_page, test_data_frame_table,
       test_data_frame_columns, test_data_frame_paths, test_data_frame_cells, test_data_frame_row_edits,
       test_data_frame_column_edits, test_data_frame_find, test_data_frame_filter,
       test_data_frame_sort, test_data_frame_refresh, test_data_frame_duplicate,
       test_data_frame_column_width, test_data_frame_theme, test_data_frame_display

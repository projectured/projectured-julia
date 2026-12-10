"""
    test_sql_layering()

Static layered-architecture guard for `ProjecturedSQL`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedSQL`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_sql_layering()
    main = get_package_source_root(ProjecturedSQL)
    check_layering(main, pathof(ProjecturedSQL);
                   name = "sql")
    check_projectured_top_level("ProjecturedSQL")
    check_projectured_global_state("ProjecturedSQL")
end

"""
    test_sql()

Run this package's whole suite: the layering guard and every sql test.
"""
const test_sql = TestSuite("ProjecturedSQL", [
    test_sql_layering,
    test_sql_parser,
    test_sql_to_syntax,
    test_sql_theme,
    test_sql_insert_update_selection,
    test_sql_to_syntax_selection,
    test_sql_ddl,
    test_sql_ddl_selection,
])

export test_sql, test_sql_layering, test_sql_parser
export test_sql_to_syntax, test_sql_theme, test_sql_insert_update_selection, test_sql_to_syntax_selection
export test_sql_ddl, test_sql_ddl_selection

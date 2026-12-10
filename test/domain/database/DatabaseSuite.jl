"""
    test_database_layering()

Static layered-architecture guard for `ProjecturedDatabase`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedDatabase`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_database_layering()
    main = get_package_source_root(ProjecturedDatabase)
    check_layering(main, pathof(ProjecturedDatabase);
                   name = "database")
    check_projectured_top_level("ProjecturedDatabase")
end

"""
    test_database_domain()

Run this package's whole suite: the layering guard and every database test.
"""
const test_database = TestSuite("ProjecturedDatabase", [
    test_database_layering,
    test_database_documents,
])

export test_database, test_database_layering, test_database_documents

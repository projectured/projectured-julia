"""
    test_book_layering()

Static layered-architecture guard for `ProjecturedBook`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedBook`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_book_layering()
    main = get_package_source_root(ProjecturedBook)
    check_layering(main, pathof(ProjecturedBook);
                   name = "book",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedBook; all = true)
                         if isdefined(ProjecturedBook, n) &&
                            getfield(ProjecturedBook, n) isa Module &&
                            getfield(ProjecturedBook, n) !== ProjecturedBook &&
                            parentmodule(getfield(ProjecturedBook, n)) !== ProjecturedBook))
    check_projectured_top_level("ProjecturedBook")
end

"""
    test_book()

Run this package's whole suite: the layering guard and every book test.
"""
const test_book = TestSuite("ProjecturedBook", [
    test_book_layering,
    test_book_to_syntax,
    test_book_theme,
])

export test_book, test_book_layering, test_book_to_syntax, test_book_theme

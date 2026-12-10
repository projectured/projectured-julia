"""
    test_mermaid_layering()

Static layered-architecture guard for `ProjecturedMermaid`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedMermaid`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_mermaid_layering()
    main = get_package_source_root(ProjecturedMermaid)
    check_layering(main, pathof(ProjecturedMermaid);
                   name = "mermaid")
    check_projectured_top_level("ProjecturedMermaid")
    check_projectured_global_state("ProjecturedMermaid")
end

"""
    test_mermaid()

Run this package's whole suite: the layering guard and every Mermaid test.
"""
const test_mermaid = TestSuite("ProjecturedMermaid", [
    test_mermaid_layering,
    test_mermaid_parser,
    test_mermaid_to_syntax,
    test_mermaid_drawing,
])

export test_mermaid, test_mermaid_layering, test_mermaid_parser, test_mermaid_to_syntax, test_mermaid_drawing

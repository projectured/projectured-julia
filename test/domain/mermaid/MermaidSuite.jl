"""
    test_mermaid_layering()

Static layered-architecture guard for `ProjecturedMermaid`.
"""
function test_mermaid_layering()
    main = get_package_source_root(ProjecturedMermaid)
    check_layering(main, pathof(ProjecturedMermaid);
                   name = "mermaid",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedMermaid; all = true)
                         if isdefined(ProjecturedMermaid, n) &&
                            getfield(ProjecturedMermaid, n) isa Module &&
                            getfield(ProjecturedMermaid, n) !== ProjecturedMermaid &&
                            parentmodule(getfield(ProjecturedMermaid, n)) !== ProjecturedMermaid))
end

"""
    test_mermaid()

Run this package's whole suite: the layering guard and every Mermaid test.
"""
const test_mermaid = TestSuite("ProjecturedMermaid", [
    TestPart(test_mermaid_layering; reads = [:file_texts]),
    test_mermaid_parser,
    test_mermaid_to_syntax,
    test_mermaid_drawing,
])

export test_mermaid, test_mermaid_layering, test_mermaid_parser, test_mermaid_to_syntax, test_mermaid_drawing

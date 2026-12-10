"""
    test_yaml_layering()

Static layered-architecture guard for `ProjecturedYAML`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedYAML`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_yaml_layering()
    main = get_package_source_root(ProjecturedYAML)
    check_layering(main, pathof(ProjecturedYAML);
                   name = "yaml",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedYAML; all = true)
                         if isdefined(ProjecturedYAML, n) &&
                            getfield(ProjecturedYAML, n) isa Module &&
                            getfield(ProjecturedYAML, n) !== ProjecturedYAML &&
                            parentmodule(getfield(ProjecturedYAML, n)) !== ProjecturedYAML))
    check_projectured_top_level("ProjecturedYAML")
end

"""
    test_yaml()

Run this package's whole suite: the layering guard and every yaml test.
"""
const test_yaml = TestSuite("ProjecturedYAML", [
    test_yaml_layering,
    test_yaml_parser,
    test_yaml_file_note,
    test_yaml_theme,
])

export test_yaml, test_yaml_layering, test_yaml_parser, test_yaml_theme, test_yaml_file_note

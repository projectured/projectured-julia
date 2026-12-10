"""
    test_xml_layering()

Static layered-architecture guard for `ProjecturedXML`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedXML`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_xml_layering()
    main = get_package_source_root(ProjecturedXML)
    check_layering(main, pathof(ProjecturedXML);
                   name = "xml",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedXML; all = true)
                         if isdefined(ProjecturedXML, n) &&
                            getfield(ProjecturedXML, n) isa Module &&
                            getfield(ProjecturedXML, n) !== ProjecturedXML &&
                            parentmodule(getfield(ProjecturedXML, n)) !== ProjecturedXML))
    check_projectured_top_level("ProjecturedXML")
end

"""
    test_xml()

Run this package's whole suite: the layering guard and every xml test.
"""
const test_xml = TestSuite("ProjecturedXML", [
    test_xml_layering,
    test_xml_parser,
    test_xml_file_note,
    test_xml_to_syntax,
    test_xml_theme,
    test_xml_to_syntax_reader,
    test_xml_override_gestures,
])

export test_xml, test_xml_layering, test_xml_parser, test_xml_file_note, test_xml_to_syntax, test_xml_theme
export test_xml_to_syntax_reader, test_xml_override_gestures

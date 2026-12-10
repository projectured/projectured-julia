"""
    test_json_layering()

Static layered-architecture guard for `ProjecturedJSON`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedJSON`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_json_layering()
    main = get_package_source_root(ProjecturedJSON)
    check_layering(main, pathof(ProjecturedJSON);
                   name = "json",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedJSON; all = true)
                         if isdefined(ProjecturedJSON, n) &&
                            getfield(ProjecturedJSON, n) isa Module &&
                            getfield(ProjecturedJSON, n) !== ProjecturedJSON &&
                            parentmodule(getfield(ProjecturedJSON, n)) !== ProjecturedJSON))
    check_projectured_top_level("ProjecturedJSON")
end

"""
    test_json()

Run this package's whole suite: the layering guard and every json test.
"""
const test_json = TestSuite("ProjecturedJSON", [
    test_json_layering,
    test_json_parser,
    test_json_document,
    test_json_placeholder_navigation,
    test_json_mouse_target,
    test_json_file_note,
    test_json_to_syntax,
    test_json_string_view,
    test_json_array_view,
    test_json_view_places,
    test_json_view_pastes,
    test_json_object_view,
    test_json_view_keys,
    test_json_insertion_view,
    test_json_view_natural_row,
    test_json_undo_buffer_view,
    test_json_view_root_write,
    test_json_view_part_without_view,
    test_json_file_view_content,
    test_json_document_insertion_view,
    test_json_theme,
    test_json_to_syntax_reader,
    test_json_gesture_collection,
])

export test_json, test_json_layering, test_json_document
export test_json_parser, test_json_file_note
export test_json_placeholder_navigation, test_json_to_syntax, test_json_string_view, test_json_array_view,
       test_json_view_places, test_json_view_pastes, test_json_object_view,
       test_json_view_keys, test_json_insertion_view,
       test_json_view_natural_row,
       test_json_undo_buffer_view,
       test_json_view_root_write,
       test_json_view_part_without_view,
       test_json_file_view_content,
       test_json_document_insertion_view,
       test_json_theme,
       test_json_mouse_target
export test_json_to_syntax_reader, test_json_gesture_collection

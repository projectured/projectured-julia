"""
    test_markdown_layering()

Static layered-architecture guard for `ProjecturedMarkdown`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedMarkdown`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_markdown_layering()
    main = get_package_source_root(ProjecturedMarkdown)
    check_layering(main, pathof(ProjecturedMarkdown);
                   name = "markdown")
    check_projectured_top_level("ProjecturedMarkdown")
    check_projectured_global_state("ProjecturedMarkdown")
end

"""
    test_markdown()

Run this package's whole suite: the layering guard and every markdown test.
"""
const test_markdown = TestSuite("ProjecturedMarkdown", [
    test_markdown_layering,
    test_markdown_parser,
    test_markdown_page_wrap,
    test_markdown_embed_card,
    test_markdown_page_table,
    test_markdown_image_leaf,
    test_markdown_image_picture,
    test_markdown_theme,
    test_markdown_to_syntax,
    test_markdown_link_target,
    test_markdown_link_gestures,
    test_markdown_code_block_edit,
    test_markdown_view,
])

export test_markdown_link_target, test_markdown_link_gestures, test_markdown_code_block_edit, test_markdown_view
export test_markdown, test_markdown_layering, test_markdown_parser, test_markdown_page_wrap, test_markdown_embed_card,
       test_markdown_page_table, test_markdown_image_leaf, test_markdown_image_picture, test_markdown_theme, test_markdown_to_syntax

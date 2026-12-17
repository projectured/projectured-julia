"""
    test_graph_layering()

Static layered-architecture guard for `ProjecturedGraph`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedGraph`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_graph_layering()
    main = get_package_source_root(ProjecturedGraph)
    check_layering(main, pathof(ProjecturedGraph);
                   name = "graph")
    check_projectured_top_level("ProjecturedGraph")
    check_projectured_global_state("ProjecturedGraph")
end

"""
    test_graph()

Run this package's whole suite: the layering guard and every graph test.
"""
const test_graph = TestSuite("ProjecturedGraph", [
    test_graph_layering,
    test_graph_note,
    test_graph_projection,
    test_fruchterman_reingold_layout,
    test_graph_vertex_shape,
    test_layered_layout,
    test_graph_theme,
    test_graph_vertex_drag,
    test_graph_layout_zoom,
    test_graph_scroll_pane,
    test_graph_context_menu,
])

export test_graph, test_graph_layering, test_graph_note, test_graph_projection
export test_fruchterman_reingold_layout, test_graph_theme, test_graph_vertex_drag, test_graph
export test_graph_layout_zoom, test_graph_scroll_pane, test_graph_context_menu
export test_graph_vertex_shape, test_layered_layout

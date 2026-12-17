"""
    test_languageserver_layering()

Static layered-architecture guard for `ProjecturedLanguageServer`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedLanguageServer`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_languageserver_layering()
    main = get_package_source_root(ProjecturedLanguageServer)
    check_layering(main, pathof(ProjecturedLanguageServer);
                   name = "languageserver")
    check_projectured_top_level("ProjecturedLanguageServer")
    check_projectured_global_state("ProjecturedLanguageServer")
end

"""
    test_languageserver()

Run this package's whole suite: the layering guard, the connection, the
semantic tokens and the source file in an editor, against a language server in
this process, and the tests with `clangd`, which skip themselves when it is not
installed.
"""
const test_languageserver = TestSuite("ProjecturedLanguageServer", [
    test_languageserver_layering,
    test_language_server_connection,
    test_semantic_tokens,
    test_source_file,
])

export test_languageserver, test_languageserver_layering, test_language_server_connection,
       test_semantic_tokens, test_source_file

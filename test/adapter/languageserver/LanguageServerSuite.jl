"""
    test_languageserver_layering()

Static layered-architecture guard for `ProjecturedLanguageServer`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedLanguageServer`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_languageserver_layering()
    main = get_package_source_root(ProjecturedLanguageServer)
    check_layering(main, pathof(ProjecturedLanguageServer);
                   name = "languageserver",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedLanguageServer; all = true)
                         if isdefined(ProjecturedLanguageServer, n) &&
                            getfield(ProjecturedLanguageServer, n) isa Module &&
                            getfield(ProjecturedLanguageServer, n) !== ProjecturedLanguageServer &&
                            parentmodule(getfield(ProjecturedLanguageServer, n)) !== ProjecturedLanguageServer))
    check_projectured_top_level("ProjecturedLanguageServer")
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

"""
    test_ollama_layering()

Static layered-architecture guard for `ProjecturedOllama`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedOllama`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_ollama_layering()
    main = get_package_source_root(ProjecturedOllama)
    check_layering(main, pathof(ProjecturedOllama);
                   name = "ollama")
    check_projectured_top_level("ProjecturedOllama")
    check_projectured_global_state("ProjecturedOllama")
end

"""
    test_ollama()

Run this package's whole suite: the layering guard, the request render, the stream
reader, the factory registration, one live turn that skips itself when no server
answers, the meaning vectors against a stand-in server, and one live meaning test
that skips itself when the server or its meaning model is missing.
"""
const test_ollama = TestSuite("ProjecturedOllama", [
    test_ollama_layering,
    test_ollama_request,
    test_ollama_stream,
    test_ollama_backend,
    test_ollama_live,
    test_ollama_meaning,
    test_ollama_meaning_live,
])

export test_ollama, test_ollama_layering, test_ollama_request
export test_ollama_stream, test_ollama_backend, test_ollama_live
export test_ollama_meaning, test_ollama_meaning_live

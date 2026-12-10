"""
    test_anthropic_layering()

Static layered-architecture guard for `ProjecturedAnthropic`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedAnthropic`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_anthropic_layering()
    main = get_package_source_root(ProjecturedAnthropic)
    check_layering(main, pathof(ProjecturedAnthropic);
                   name = "anthropic",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedAnthropic; all = true)
                         if isdefined(ProjecturedAnthropic, n) &&
                            getfield(ProjecturedAnthropic, n) isa Module &&
                            getfield(ProjecturedAnthropic, n) !== ProjecturedAnthropic &&
                            parentmodule(getfield(ProjecturedAnthropic, n)) !== ProjecturedAnthropic))
    check_projectured_top_level("ProjecturedAnthropic")
end

"""
    test_anthropic()

Run this package's whole suite: the layering guard, the choice of a model from a
recorded answer of the Models API, the alias a backend with no key names, the
factory registration, the tool schema, one live request that skips itself when
no key is exported, and the translation of a stream body into events.
"""
const test_anthropic = TestSuite("ProjecturedAnthropic", [
    test_anthropic_layering,
    test_anthropic_model,
    test_anthropic_stream,
])

export test_anthropic, test_anthropic_layering, test_anthropic_model
export test_anthropic_stream

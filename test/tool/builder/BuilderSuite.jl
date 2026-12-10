include("BuilderTest.jl")
include("PackageReleaseTest.jl")
include("LauncherOutputTest.jl")

"""
    test_builder_layering()

Static layered-architecture guard for `ProjecturedBuilder`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedBuilder`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_builder_layering()
    main = get_package_source_root(ProjecturedBuilder)
    check_layering(main, pathof(ProjecturedBuilder);
                   name = "builder",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedBuilder; all = true)
                         if isdefined(ProjecturedBuilder, n) &&
                            getfield(ProjecturedBuilder, n) isa Module &&
                            getfield(ProjecturedBuilder, n) !== ProjecturedBuilder &&
                            parentmodule(getfield(ProjecturedBuilder, n)) !== ProjecturedBuilder))
    check_projectured_top_level("ProjecturedBuilder")
end

"""
    test_builder()

Run the whole suite of `ProjecturedBuilder`: the layering guard, the binaries and
the release copy.
"""
const test_builder = TestSuite("ProjecturedBuilder", [
    test_builder_layering,
    test_build_executable,
    test_launcher_output,
    test_package_release,
])

export test_builder, test_builder_layering, test_build_executable, test_package_release, test_launcher_output

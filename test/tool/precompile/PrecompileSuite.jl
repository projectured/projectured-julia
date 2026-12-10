include("PrecompileRecordingTest.jl")
include("PrecompilePackageTest.jl")
include("PrecompileMeasurementTest.jl")

"""
    test_precompile_layering()

Static layered-architecture guard for `ProjecturedPrecompile`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedPrecompile`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_precompile_layering()
    main = get_package_source_root(ProjecturedPrecompile)
    check_layering(main, pathof(ProjecturedPrecompile);
                   name = "precompile",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedPrecompile; all = true)
                         if isdefined(ProjecturedPrecompile, n) &&
                            getfield(ProjecturedPrecompile, n) isa Module &&
                            getfield(ProjecturedPrecompile, n) !== ProjecturedPrecompile &&
                            parentmodule(getfield(ProjecturedPrecompile, n)) !== ProjecturedPrecompile))
    check_projectured_top_level("ProjecturedPrecompile")
end

"""
    test_precompile()

Run the whole suite of `ProjecturedPrecompile`: the layering guard, the parts of
the recording and of the measurement, and a probe package at each value of its
two preferences.
"""
const test_precompile = TestSuite("ProjecturedPrecompile", [
    test_precompile_layering,
    test_precompile_recording,
    test_precompile_measurement,
    test_compile_ahead,
])

export test_precompile, test_precompile_layering, test_precompile_recording,
       test_precompile_measurement, test_compile_ahead

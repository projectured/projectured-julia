"""
    ProjecturedSDL3LibraryTest

The suite of the bindings of SDL 3: the layout of each struct against the
layout that clang gives it. Everything is aggregated by `test_sdl3library()`.
"""
module ProjecturedSDL3LibraryTest

using Test
using ProjecturedKernelTest
using ProjecturedSDL3Library
using ProjecturedSDL3Library: Sdl3LibraryModule

include("../../../test/adapter/sdl3library/Sdl3LayoutTable.jl")
include("../../../test/adapter/sdl3library/Sdl3LayoutTest.jl")
include("../../../test/adapter/sdl3library/Sdl3LibrarySuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_sdl3library)

end # module ProjecturedSDL3LibraryTest

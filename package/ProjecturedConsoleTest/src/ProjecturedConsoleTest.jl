"""
    ProjecturedConsoleTest

The test package of `ProjecturedConsole`: the console backend: a JSON document printed to the terminal, and the keys that drive it.
"""
module ProjecturedConsoleTest

using Test
import ProjecturedConsole
import ProjecturedJSON
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample
using ProjecturedJSONExample
using ProjecturedKernelTest

include("../../../test/backend/console/ConsoleSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_console)

end # module ProjecturedConsoleTest

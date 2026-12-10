"""
    ProjecturedVideoTest

Test package for the opt-in `ProjecturedVideo` package. Hosts `VideoTest`
(`record_video` over an example timeline) and `ApplicationVideoTest`
(`record_application_video`, `ProjecturedSDLExample`'s `VideoBackend`-driven
recording of the whole application window), moved down from the umbrella. Needs
FFMPEG, so it precompiles and runs only where that is installed. Its fixture is a
JSON document, and `ProjecturedPlatformTest` gives the selection enumerators.
"""
module ProjecturedVideoTest

using Test
import ProjecturedConsole
import ProjecturedJSON
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedPlatform
import ProjecturedVideo
using ProjecturedKernelExample
using ProjecturedPlatformExample
using ProjecturedJSONExample
using ProjecturedSDLExample
using ProjecturedKernelTest
using ProjecturedPlatformTest    # collect_position_selections (caret seeds)

include("../../../test/backend/video/editor/VideoTest.jl")
include("../../../test/backend/video/editor/ApplicationVideoTest.jl")

include("../../../test/backend/video/VideoSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_video)

end # module ProjecturedVideoTest

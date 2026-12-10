"""
    ProjecturedMCPTest

The test package of `ProjecturedMCP`: the MCP server and its tools: the guides, the API search, Julia code, and the assistant.
"""
module ProjecturedMCPTest

using Test
import ProjecturedConsole
import ProjecturedJSON
import ProjecturedKernel
import ProjecturedMCP
import ProjecturedPDF
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample
using ProjecturedJSONExample
using ProjecturedKernelTest
using ProjecturedPlatformTest

include("../../../test/adapter/mcp/McpSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_mcp)

end # module ProjecturedMCPTest

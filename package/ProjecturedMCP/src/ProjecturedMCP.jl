"""
    ProjecturedMCP

The Mcp adapter, a package of its own because it needs ModelContextProtocol.
`using ProjecturedMCP` gives `McpServer`, `start_mcp!`, `stop_mcp!`, `render_mcp_tools`, `render_mcp_resources`; the slice is `McpModule`, in `source/adapter/mcp/`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself.
"""
module ProjecturedMCP

using ProjecturedKernel

using ProjecturedKernel: AgentModule, DocumentModule, FaultModule, LlmModule, ToolModule

# The two slices of the platform that the adapter uses: the store of the MCP log,
# which it writes with each call that it answers, and the tasks, whose rows record
# that a client over MCP started them.
import ProjecturedPlatform
const McpLogModule = ProjecturedPlatform.McpLogModule
const TaskModule = ProjecturedPlatform.TaskModule

include("../../../source/adapter/mcp/McpModule.jl")

# A person loads this package by name, so its names are exported here.
using .McpModule: McpServer, start_mcp!, stop_mcp!, render_mcp_tools, render_mcp_resources
export McpServer, start_mcp!, stop_mcp!, render_mcp_tools, render_mcp_resources

# A person who names this package gets the names that most users call.
using ProjecturedPlatform.EssentialsModule

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedMCP

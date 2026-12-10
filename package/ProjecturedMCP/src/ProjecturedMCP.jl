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

for _src in (ProjecturedKernel,)
    for _n in names(_src; all = true)
        isdefined(_src, _n) || continue
        _m = getfield(_src, _n)
        # Every submodule of a Projectured package this source binds: the ones it
        # defines, and the ones it re-aliases from a package below it.
        (_m isa Module && _m !== _src && parentmodule(_m) !== Main) || continue
        Core.eval(@__MODULE__, Expr(:const, Expr(:(=), _n, _m)))
    end
end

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
Core.eval(@__MODULE__, Expr(:export, filter(!=(:EssentialsModule), names(EssentialsModule))...))

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedMCP

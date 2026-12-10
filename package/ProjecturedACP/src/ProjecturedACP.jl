"""
    ProjecturedACP

The Agent Client Protocol (ACP) client, a package of its own because it needs
`AgentClientProtocol` and starts an agent in another process.
`using ProjecturedACP` registers the `:acp` kind of `make_agent_connection`; the
slice is `AcpModule`, in `source/adapter/acp/`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedACP

using ProjecturedKernel

using ProjecturedKernel: AgentModule, FaultModule, LlmModule

include("../../../source/adapter/acp/AcpModule.jl")

# A person loads this package by name, so its names are exported here.
using .AcpModule: AcpConnection
using AgentClientProtocol: ProtocolException
export AcpConnection, ProtocolException

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedACP

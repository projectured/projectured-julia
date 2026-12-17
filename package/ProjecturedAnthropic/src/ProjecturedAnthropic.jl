"""
    ProjecturedAnthropic

The Anthropic adapter, a package of its own because it needs HTTP and JSON3.
`using ProjecturedAnthropic` gives `AnthropicLlm`, `get_newest_anthropic_model`, `find_adaptive_model`; the slice is `AnthropicModule`, in `source/adapter/anthropic/`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedAnthropic

using ProjecturedKernel

using ProjecturedKernel: ImmutableModule, LlmModule, ToolModule

include("../../../source/adapter/anthropic/AnthropicModule.jl")

# A person loads this package by name, so its names are exported here.
using .AnthropicModule: get_newest_anthropic_model, find_adaptive_model, AnthropicLlm
export get_newest_anthropic_model, find_adaptive_model, AnthropicLlm

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedAnthropic

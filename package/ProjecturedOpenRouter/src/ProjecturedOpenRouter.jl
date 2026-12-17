"""
    ProjecturedOpenRouter

The OpenRouter adapter, a package of its own because it needs HTTP and JSON3.
`using ProjecturedOpenRouter` gives `make_openrouter_relevance_model`; the slice is `OpenRouterModule`, in `source/adapter/openrouter/`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedOpenRouter

using ProjecturedKernel

using ProjecturedKernel: ImmutableModule, ToolModule

include("../../../source/adapter/openrouter/OpenRouterModule.jl")

# A person loads this package by name, so its names are exported here.
using .OpenRouterModule: make_openrouter_relevance_model
export make_openrouter_relevance_model

end # module ProjecturedOpenRouter

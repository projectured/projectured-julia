"""
    ProjecturedOpenRouter

The OpenRouter adapter, a package of its own because it needs HTTP and JSON3.
`using ProjecturedOpenRouter` gives `make_openrouter_relevance_model`; the slice is `OpenRouterModule`, in `source/adapter/openrouter/`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself.
"""
module ProjecturedOpenRouter

using ProjecturedKernel

using ProjecturedKernel: ToolModule

include("../../../source/adapter/openrouter/OpenRouterModule.jl")

# A person loads this package by name, so its names are exported here.
using .OpenRouterModule: make_openrouter_relevance_model
export make_openrouter_relevance_model

end # module ProjecturedOpenRouter

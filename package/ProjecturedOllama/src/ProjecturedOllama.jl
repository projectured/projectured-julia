"""
    ProjecturedOllama

The Ollama adapter, a package of its own because it needs HTTP and JSON3.
`using ProjecturedOllama` gives `OllamaLlm`; the slice is `OllamaModule`, in `source/adapter/ollama/`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself.
"""
module ProjecturedOllama

using ProjecturedKernel

using ProjecturedKernel: LlmModule, ToolModule

include("../../../source/adapter/ollama/OllamaModule.jl")

# A person loads this package by name, so its names are exported here.
using .OllamaModule: OllamaLlm
export OllamaLlm

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedOllama

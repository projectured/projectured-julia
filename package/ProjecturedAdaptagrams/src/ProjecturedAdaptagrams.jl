"""
    ProjecturedAdaptagrams

The Adaptagrams adapter, a package of its own because it needs the native libraries of Adaptagrams.
`using ProjecturedAdaptagrams` gives `AdaptagramsLayout`; the slice is `AdaptagramsModule`, in `source/adapter/adaptagrams/`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself.
"""
module ProjecturedAdaptagrams

using ProjecturedGraph

using ProjecturedGraph: GraphModule

include("../../../source/adapter/adaptagrams/AdaptagramsModule.jl")

# A person loads this package by name, so its names are exported here.
using .AdaptagramsModule: AdaptagramsLayout
export AdaptagramsLayout

end # module ProjecturedAdaptagrams

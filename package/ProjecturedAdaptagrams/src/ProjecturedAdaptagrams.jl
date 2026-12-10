"""
    ProjecturedAdaptagrams

The Adaptagrams adapter, a package of its own because it needs the native libraries of Adaptagrams.
`using ProjecturedAdaptagrams` gives `AdaptagramsLayout`; the slice is `AdaptagramsModule`, in `source/adapter/adaptagrams/`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedAdaptagrams

using ProjecturedGraph

using ProjecturedGraph: GraphModule

include("../../../source/adapter/adaptagrams/AdaptagramsModule.jl")

# A person loads this package by name, so its names are exported here.
using .AdaptagramsModule: AdaptagramsLayout
export AdaptagramsLayout

end # module ProjecturedAdaptagrams

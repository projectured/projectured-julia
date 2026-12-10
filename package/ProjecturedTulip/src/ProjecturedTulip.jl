"""
    ProjecturedTulip

The Tulip adapter, a package of its own because it needs Tulip and MathOptInterface.
`using ProjecturedTulip` gives `TulipConstraintSolver`; the slice is `TulipModule`, in `source/adapter/tulip/`.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself.
"""
module ProjecturedTulip

using ProjecturedPlatform

using ProjecturedPlatform: LayoutModule

include("../../../source/adapter/tulip/TulipModule.jl")

# A person loads this package by name, so its names are exported here.
using .TulipModule: TulipConstraintSolver
export TulipConstraintSolver

# A person who names this package gets the names that most users call.
using ProjecturedPlatform.EssentialsModule

end # module ProjecturedTulip

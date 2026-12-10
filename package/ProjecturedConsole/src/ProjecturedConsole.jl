"""
    ProjecturedConsole

The console backend. It renders the text domain to an ANSI terminal and needs
no third-party package, so the umbrella still aggregates it. It is a peer of
`ProjecturedSDL`, `ProjecturedWeb` and `ProjecturedPDF`, which is what a
concrete backend is.

The loop below binds every submodule of the kernel and the platform as a
`const`, so a source file here names a module exactly as the module names
itself.
"""
module ProjecturedConsole

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: BackendModule, EditorModule, EventModule
using ProjecturedPlatform: StyleModule, TextModule

include("../../../source/backend/console/ConsoleModule.jl")

# A person loads this package by name, so its names are exported here.
using .ConsoleModule: ConsoleBackend, render_console
export ConsoleBackend, render_console

# A person who names this package gets the names that most users call.
using ProjecturedPlatform.EssentialsModule

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedConsole

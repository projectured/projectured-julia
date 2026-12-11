"""
    ProjecturedConsole

The console backend. It renders the text domain to an ANSI terminal and needs
no third-party package, so the umbrella still aggregates it. It is a peer of
`ProjecturedSDL`, `ProjecturedWeb` and `ProjecturedPDF`, which is what a
concrete backend is.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedConsole

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: BackendModule, EditorModule, EventModule, ImmutableModule
using ProjecturedPlatform: StyleModule, TextModule

include("../../../source/backend/console/ConsoleModule.jl")

# A person loads this package by name, so its names are exported here.
using .ConsoleModule: ConsoleBackend, render_console
export ConsoleBackend, render_console

# A person who names this package gets the names that most users call.
using ProjecturedPlatform.EssentialsModule
export EditorDisplay, display_in_editor, close_display_editor!, refresh_display_editor!,
       Editor, build_editor, run_editor!,
       parse_natural_text, NaturalToGraphics, FontFileMeasure,
       print_document, write_image

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedConsole

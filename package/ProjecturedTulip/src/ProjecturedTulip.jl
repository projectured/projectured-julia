"""
    ProjecturedTulip

The Tulip adapter, a package of its own because it needs Tulip and MathOptInterface.
`using ProjecturedTulip` gives `TulipConstraintSolver`; the slice is `TulipModule`, in `source/adapter/tulip/`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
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
export EditorDisplay, display_in_editor, close_display_editor!, refresh_display_editor!,
       Editor, build_editor, run_editor!,
       parse_natural_text, NaturalToGraphics, FontFileMeasure,
       print_document, write_image

end # module ProjecturedTulip

"""
    ProjecturedWeb

The web backend, a package of its own because it needs HTTP and JSON3.
`using ProjecturedWeb` gives `WebBackend`; the slice is `WebModule`, in
`source/backend/web/`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedWeb

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: BackendModule, CellModule, DeviceModule, DocumentModule,
    EditorModule, EventModule, ImmutableModule
using ProjecturedPlatform: CollectionModule, GraphicsModule, ScreenModule, StyleModule

include("../../../source/backend/web/WebModule.jl")

# A person loads this package by name, so its names are exported here.
using .WebModule: WebBackend, get_web_asset_directory, convert_web_key_to_symbol
export WebBackend, get_web_asset_directory, convert_web_key_to_symbol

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

end # module ProjecturedWeb

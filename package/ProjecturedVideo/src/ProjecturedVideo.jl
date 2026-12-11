"""
    ProjecturedVideo

Video recording, a package of its own because it needs FFMPEG, which no editor
or screenshot carries. `using ProjecturedVideo` gives `record_video` and
`VideoBackend`; the slice is `VideoModule`, in `source/backend/video/`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedVideo

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: BackendModule, CellModule, ClockModule, DeviceModule, EditorModule,
    EventModule, GestureModule, ImmutableModule, IntentModule, OperationModule, ProjectionModule,
    ReferenceModule, SelectionModule
using ProjecturedPlatform: GraphicsModule, ScreenModule, SettingsModule, StyleModule

include("../../../source/backend/video/VideoModule.jl")

# A person loads this package by name, so its names are exported here.
using .VideoModule: record_video, encode_frames_to_video!, VideoBackend
export record_video, encode_frames_to_video!, VideoBackend

# A person who names this package gets the names that most users call.
using ProjecturedPlatform.EssentialsModule
export EditorDisplay, display_in_editor, close_display_editor!, refresh_display_editor!,
       Editor, build_editor, run_editor!,
       parse_natural_text, NaturalToGraphics, FontFileMeasure,
       print_document, write_image

end # module ProjecturedVideo

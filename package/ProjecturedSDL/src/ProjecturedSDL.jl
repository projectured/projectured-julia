"""
    ProjecturedSDL

The SDL backend, a package of its own because it needs SimpleDirectMediaLayer
and SDL2. `using ProjecturedSDL` gives `SdlBackend`, `write_image` and the
offscreen renderer; the slice is `SdlModule`, in `source/backend/sdl/`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedSDL

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: BackendModule, CellModule, DeviceModule, DocumentModule,
    EditorModule, EventModule, FaultModule, ImmutableModule, IoMapModule, ProjectionModule, ReferenceModule
using ProjecturedPlatform: ApplicationModule, CollectionModule, DisplayModule,
    GraphicsModule, LinkModule, ScreenModule, SettingsModule, StyleModule

include("../../../source/backend/sdl/SdlModule.jl")

# A person loads this package by name, so its names are exported here, with
# `write_image`, the generic function of the kernel that this backend extends.
using .SdlModule: SdlBackend, open_offscreen_renderer, close_offscreen_renderer, with_offscreen_zoom,
                  GraphicsCanvasToImageFile, write_offscreen_frames!,
                  make_offscreen_paint_state, render_offscreen_changes!,
                  write_offscreen_frame_with_overlay!, write_offscreen_picture_with_overlay!,
                  run_sdl_window_workload, make_glyph_cursor_pixels
export SdlBackend, write_image, open_offscreen_renderer, close_offscreen_renderer, with_offscreen_zoom,
       GraphicsCanvasToImageFile, write_offscreen_frames!, make_offscreen_paint_state,
       render_offscreen_changes!, write_offscreen_frame_with_overlay!,
       write_offscreen_picture_with_overlay!, run_sdl_window_workload, make_glyph_cursor_pixels

# A person who names this package gets the names that most users call.
using ProjecturedPlatform.EssentialsModule
export EditorDisplay, display_in_editor, close_display_editor!, refresh_display_editor!,
       Editor, build_editor, run_editor!,
       parse_natural_text, NaturalToGraphics, FontFileMeasure,
       print_document, write_image

# The workload of this package: the first window of a session in SDL, in the
# dummy video driver, so that the image holds the code that draws a window. The
# dummy driver opens no display and loads no OpenGL on any system. The offscreen
# driver is not enough: on macOS SDL gives its window OpenGL, which it loads
# through EGL, and macOS has no EGL. Then the gestures of the application window,
# with each input in the event queue of SDL.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    withenv("SDL_VIDEODRIVER" => "dummy") do
        ProjecturedPlatform.run_display_workload(ProjecturedPlatform.make_workload_table();
                                                 backend = SdlBackend())
    end
    SdlModule.run_sdl_window_workload()
end

end # module ProjecturedSDL

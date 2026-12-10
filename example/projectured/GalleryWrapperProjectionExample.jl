using ProjecturedKernel.BackendModule: render_canvas
using ProjecturedPlatform.GestureHelpModule: CommandPaletteDecoratorProjection
using ProjecturedPlatform.GraphicsModule: GraphicsCaching
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, IdentityProjection,
    NestingProjection, RecursiveProjection, TypeDispatchingProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure, StyleFont, color_transparent
using ProjecturedPlatform.SyntaxModule: ObjectToSyntax, SyntaxToText, render
using ProjecturedPlatform.TextModule: TextToGraphics, WordWrapping
using ProjecturedPlatform.WidgetModule: WidgetScrollPaneToGraphicsCanvas, WidgetTheme,
    WidgetToGraphics

function make_graphics_caching(projection; render=render_canvas)
    ChainingProjection(projection, RecursiveProjection(GraphicsCaching(render=render)))
end

function make_scrolling_projection(projection; measure=FontFileMeasure(),
                                    font=StyleFont("Ubuntu Mono", 20))
    theme = WidgetTheme()
    NestingProjection(
        WidgetScrollPaneToGraphicsCanvas(theme; measure = measure, font = font, content_color = color_transparent);
        recursion=projection,
    )
end

# Apply DraggingProjection at the DraggingState wrapper and hand the inner
# `content` to the example's own projection — the `make_scrolling_projection`
# shape. The dragging printer is transparent, so the content renders as usual;
# its reader turns press → drag → drop into a MoveRangeOperation. This pairs
# `make_dragging_document` with `make_dragging_projection`, both
# `ProjecturedPlatform`'s; the domain-specific twin,
# `make_dragging_projection_example`, is this package's own — see
# `GalleryWrapperDocumentExample.jl`.

# Render a WidgetShell and the content it frames: the shell's own bands are
# widgets, and the content slot defers to the example's projection. This is the
# introspection dispatch, with a shell in place of the tabbed pane. Pairs with
# `make_shell_document`.
function make_shell_projection(projection; measure=FontFileMeasure())
    w2g = WidgetToGraphics(; measure=measure)
    RecursiveProjection(TypeDispatchingProjection(vcat(
        w2g.dispatch,
        Pair{Type,Any}[
            Any => NestingProjection(projection; recursion=IdentityProjection()),
        ],
    )))
end

# Wrap a pipeline in the command palette: Ctrl+Shift+P opens the list of the
# commands that work where the selection is, in the context menu window at the top
# of the window, and Return runs the chosen one on the content.
make_command_palette_decorator_projection(projection) =
    CommandPaletteDecoratorProjection(inner = projection)

function make_introspection_projection(projection; measure=FontFileMeasure())
    fg   = (0xee, 0xee, 0xee, 0xff)
    w2g  = WidgetToGraphics(; measure=measure)
    object_chain = ChainingProjection(
        RecursiveProjection(ObjectToSyntax()),
        RecursiveProjection(SyntaxToText()),
        WordWrapping(measure=measure),
        TextToGraphics(measure=measure),
    )
    # Dispatch: widget nodes render as widgets, EditorIntrospection wrappers
    # render via the generic object→syntax chain, and anything else (notably
    # the example's original document at the first tab) defers to the
    # wrapped projection. NestingProjection isolates that wrapped projection
    # so its own recursion machinery isn't disturbed.
    RecursiveProjection(TypeDispatchingProjection(vcat(
        w2g.dispatch,
        Pair{Type,Any}[
            EditorIntrospection => object_chain,
            Any                 => NestingProjection(projection; recursion=IdentityProjection()),
        ],
    )))
end

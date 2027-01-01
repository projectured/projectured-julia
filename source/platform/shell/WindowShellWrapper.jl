# Fragment of `ShellModule` — the chrome of a window, as a wrapper of
# `build_editor`.

"""
    shell = true | (; assistant, explorer, files, about, status_bar, thread_notice, measure, appearance,
                      tools, menus)

The wrapper of `build_editor` that puts the root document in the chrome of a
window: a `WidgetShell` whose bands are the menu bar of
[`make_window_menu_bar`](@ref), the toolbar of [`make_window_toolbar`](@ref) and
the status bar of [`make_window_status_bar`](@ref), drawn with
[`make_window_shell_projection`](@ref). It is off by default.

It sits around the tabs and inside the window, so a command of a band finds the
pane tree in its content, and the status bar follows the focused tab. The bands
draw with the widget theme of the `appearance` wrapper of the same editor, so the
keys of the zoom and of the scales reach them too. The windows that open later
get the rows that draw the menus of the bar.

The bands offer a tool that shows what the window records only when the wrapper
that fills it is on: `message_log`, `gesture_log`, `fault_log` and
`frame_statistics` ([`RECORDED_TOOLS`](@ref)). In the same way, the Help menu
offers the gesture help and the command palette only when `gesture_help` and
`command_palette` are on, and the toolbar offers the Assistants pane only when
`assistant_list` is on. The argument holds the choices of the host:

- `assistant` makes the assistant of the window from the editor; with
  `nothing`, the default, the toolbar has no assistant, which needs a model.
- `explorer` makes the explorer of the window from the editor; with `nothing` it
  shows the content of the explorer of the editor.
- `files` makes the file explorer of the window from the editor; with `nothing`
  it lists the working directory.
- `about` makes the About page of the Help menu; the default is the page of
  ProjecturEd.
- `status_bar = false` leaves out the status bar.
- `thread_notice = false` leaves the notice about the threads of Julia out of the
  status bar ([`find_code_unit_thread_notice`](@ref)), for a program whose person
  can not choose the threads.
- `measure` measures the text of the bands, `FontFileMeasure()` by default.
- `appearance` gives the widget theme of the bands; the default is the
  `Appearance` of the `appearance` wrapper of the same editor.
- `rows` is the table of the natural renderer that draws the windows that open
  later ([`make_natural_rows`](@ref)); the default makes a new one.
- `tools` adds buttons at the end of the toolbar, such as the button of a tool
  that this package does not name; `make_mcp_log_tool()` is one.
- `menus` adds the menus of the host to the menu bar, after File and View and
  before Help: each is a `WidgetMenuItem` with a submenu, as `extra` of
  [`make_window_menu_bar`](@ref) takes it.

A root that is a shell already keeps its bands.

The wrapper also asks before the editor quits while an open file has edits that no
save wrote ([`QuitAskingProjection`](@ref)).
"""
function wrap_editor!(::Val{:shell}, layer::Symbol, argument, parts::EditorParts)
    layer === :screen && return _wrap_quit_question!(parts)
    parts.document isa WidgetShell && return parts
    options = argument === true ? (;) : argument
    measure = get(FontFileMeasure, options, :measure)
    appearance = get(options, :appearance, get(parts.arguments, :appearance, Appearance()))
    parts.document = wrap_window_content(Val(:shell), argument, parts.document;
                                         arguments = parts.arguments, backend = parts.backend)
    parts.projection = make_window_shell_projection(parts.projection; measure, appearance)
    append!(parts.opened_window_projections,
            make_opened_window_projections(; measure, gesture_help = false, appearance,
                                             rows = get(() -> make_natural_rows(; measure, appearance),
                                                        options, :rows)))
    parts
end

# The bands of a window around its content: each window has a menu bar, a toolbar
# and a status bar of its own, and its status bar follows its own content. A tool
# and a menu that the host passes are copied for each window, because no two
# windows may hold one widget; a copy keeps the value of a cell that computes.
function wrap_window_content(::Val{:shell}, argument, content; arguments, backend)
    content isa WidgetShell && return content
    options = argument === true ? (;) : argument
    recorded = Tuple(keyword for keyword in RECORDED_TOOLS if haskey(arguments, keyword))
    about = get(options, :about, nothing)
    # The Help menu offers a tool of a wrapper only when that wrapper is on.
    gesture_help = haskey(arguments, :gesture_help)
    command_palette = haskey(arguments, :command_palette)
    menus = Any[copy_document(menu) for menu in get(options, :menus, ())]
    make_window_shell_document(content;
        menu_bar = about === nothing ?
            make_window_menu_bar(; recorded, extra = menus, gesture_help, command_palette) :
            make_window_menu_bar(; recorded, extra = menus, about, gesture_help, command_palette),
        toolbar = make_window_toolbar(; assistant = get(options, :assistant, nothing),
                                        explorer = get(options, :explorer, nothing),
                                        files = get(options, :files, nothing), recorded,
                                        assistant_list = haskey(arguments, :assistant_list),
                                        extra = Any[copy_document(tool) for tool in get(options, :tools, ())]),
        status_bar = get(options, :status_bar, true) ?
            make_window_status_bar(content; extra = get(options, :thread_notice, true) ?
                                                    _make_thread_notice(backend) : String[]) : nothing)
end

# The notice that a code unit of the window has no thread of its own, as a
# segment of the status bar. The wrapper runs on the task of the loop.
function _make_thread_notice(backend)
    notice = find_code_unit_thread_notice(backend)
    notice === nothing ? String[] : String[notice]
end

# The question before the quit is around every other wrapper, also around
# `quit_on_escape`.
get_wrapper_layers(::Val{:shell}) = (:container => 10, :screen => 110)

"""
    make_opened_window_projections(; measure::TextMeasure, gesture_help = true,
                                   content = [],
                                   appearance::Appearance = Appearance(),
                                   rows = make_natural_rows(; measure, appearance)) -> Vector

What draws the content of a window that opens later: the rows of the
`opened_window_projections` of a window scene.

The help window of F1 holds a `GestureMap`, which this function names when
`gesture_help` is on. A tooltip window holds a `TooltipContent`, which the
natural projection draws, so **a host that shows tooltips passes the natural
rows** as `content`, with the rows that draw its own documents. They are the
rows the window already draws a pane's content with.

**A popup holds widgets**: the menu of a menu bar or of a context menu, and the
options of a `WidgetSelect`, in a layout. So the rows go on with the rows of
`WidgetToGraphics`, one for each widget and each layout, in the scaled widget
theme of `appearance` and the measure the shell draws its bands with. The rows
of `content` come before them, so a host decides first. The `shell` wrapper adds
the rows of the widgets to its editor with this function.

**A document that no row names draws through the natural renderer**, the last
row, with `rows`, which hold the rows that the slices register: the list of choices
of a navigator, for one, which the context menu window shows.
"""
make_opened_window_projections(; measure::TextMeasure, gesture_help::Bool = true,
                                 content = Pair{Type,Any}[],
                                 appearance::Appearance = Appearance(),
                                 rows = make_natural_rows(; measure, appearance)) =
    vcat(gesture_help ?
             Pair{Type,Any}[GestureMap => make_gesture_map_projection(measure;
                 theme = get_scaled_theme!(appearance, GestureHelpTheme),
                 syntax_theme = get_scaled_theme!(appearance, SyntaxTheme),
                 text_theme = get_scaled_theme!(appearance, TextTheme))] :
             Pair{Type,Any}[],
         Pair{Type,Any}[content...],
         Pair{Type,Any}[WidgetToGraphics(; measure = measure,
                                         theme = get_scaled_theme!(appearance, WidgetTheme),
                                         graphics_theme = get_scaled_theme!(appearance, GraphicsTheme),
                                         text_theme = get_scaled_theme!(appearance, TextTheme)).dispatch...],
         Pair{Type,Any}[Document => NaturalToGraphics(; measure, appearance, rows)])

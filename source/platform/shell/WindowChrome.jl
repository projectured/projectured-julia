# Fragment of `ShellModule` — the bands a window's shell draws, and the rule for
# what may go on them.
#
# **A menu item that does nothing teaches a person that the menu is a lie.**
# Every item here runs a gesture that the window already answers, so the menu is
# a second way to reach what a key reaches and never a promise of its own. An
# item for a command that does not exist waits until the command does.

"""
    make_window_command(label, command::Command; icon = nothing, tooltip = nothing,
                        keys = Any[]) -> WidgetMenuItem
    make_window_command(label, callback; icon = nothing, shortcut = nothing,
                        tooltip = nothing) -> WidgetMenuItem

One command for a band: what it says, and what it does when it is pressed.

With a [`Command`](@ref), the item names the command, and the menu is a menu of
the selected part: when the menu opens, the context menu window routes the
command along the selection, and the item holds what the nearest part on that
path makes of it, with the keys of the command in that part. An item whose
command no part does now is greyed. `keys` are the keys that the item shows when
the part has none.

With a `callback`, which takes the editor and does the work, a host builds an
item of its own that no part does.

`tooltip` is what the item says about itself when the pointer rests on it, which
is where a command with a short label says the whole of what it does.
"""
make_window_command(label, command::Command; icon = nothing, tooltip = nothing, keys = Any[]) =
    WidgetMenuItem(label; action = Action(label; icon = icon), command, tooltip, keys)

make_window_command(label, callback; icon = nothing, shortcut = nothing,
                    tooltip = nothing) =
    WidgetMenuItem(label; action = Action(label; icon = icon, shortcut = shortcut,
                                          callback = callback),
                          tooltip = tooltip)

"""
    make_window_file_menu() -> WidgetMenuItem

The File menu: the name on the bar, and the menu that opens below it. Its
commands open a tab in the focused group, open a file with the Open dialog
(Ctrl+O), find a file of the folders of the Explorer by its name (Ctrl+P,
[`open_file_search!`](@ref)), and close the focused tab. After a separator,
**Exit** (Ctrl+Q) quits the editor, as the close button of the window does. The
window fires a shortcut before the focused part reads the key, so Ctrl+O and
Ctrl+P work wherever the focus is.

The Open dialog starts in the folder of the file of the focused tab, else in the
first folder of the Explorer, else in the current folder.

Each item names a command of the part that does it: the pane tree opens and
closes the tabs and the files, and the shell of the window quits. The menu is a
menu of the selected part, so each item does what its key does where the person
works, and shows that key.
"""
make_window_file_menu() =
    WidgetMenuItem("File"; submenu = WidgetMenu(Any[
        make_window_command("New tab", OpenPaneTabCommand()),
        make_window_command("Open file…", OpenFileWithDialogCommand();
                            tooltip = "Open a file with the Open dialog."),
        make_window_command("Go to file…", GoToFileCommand();
                            tooltip = "Find a file of the folders of the Explorer by its name, and open it."),
        make_window_command("Close tab", ClosePaneTabCommand()),
        WidgetSeparator(),
        make_window_command("Exit", QuitEditorCommand(); tooltip = "Close the window and quit."),
    ]))

"""
    make_window_view_menu(; recorded = RECORDED_TOOLS) -> WidgetMenuItem

The View menu: the name on the bar, and the menu that opens below it. Its
commands split the focused group, open the gesture log, and open the appearance
and the settings.

**Settings** opens the settings of the editor in a tab: the settings tab of
`SettingsToWidget`, the same that the toolbar opens.

**Gesture log** opens the session's log in a tab. The wrapper `gesture_log`
records it from the start of the window, so the tab holds what happened before
it opened, and a person opens it after a fault rather than before one. The item
is there only when `recorded` holds `:gesture_log`, so a window that does not
record has no item for a log that stays empty.

**Appearance** (Ctrl+,) opens the `Appearance` of the window in a tab: the zoom
and the scales, each with its buttons.
"""
make_window_view_menu(; recorded = RECORDED_TOOLS) =
    WidgetMenuItem("View"; submenu = WidgetMenu(Any[
        make_window_command("Split vertically", SplitPaneRightCommand()),
        make_window_command("Split horizontally", SplitPaneDownCommand()),
        (:gesture_log in recorded ?
            (make_window_command("Gesture log", ReachPaneToolCommand(GestureLog, _make_default_tool(GestureLog));
                                 tooltip = "Every gesture of this session, and what each one did."),) :
            ())...,
        # The appearance of the editor wraps the whole editor, outside the window, so
        # the item shows the key of the appearance itself.
        make_window_command("Appearance", ReachPaneToolCommand(Appearance, _make_appearance_tool);
                            tooltip = "The zoom and the scales of this window.",
                            keys = collect_command_keys(AppearanceDocument, ShowAppearanceCommand())),
        make_window_command("Settings", ReachPaneToolCommand(Settings, _find_tool_settings);
                            tooltip = "Change how this editor works."),
    ]))

"""
    make_window_help_menu(; about = _ -> AboutPage(), gesture_help = false,
                          command_palette = false) -> WidgetMenuItem

The Help menu: the name on the bar, and the menu that opens below it. Its
commands open a tab with the tree of every document type that an empty tab can
make, a tab with the tree of every projection, and the page about the program.
A tree opens in a navigator, which shows one group or one type at a time, with
Back, Forward, Parent and the address. Each command reaches the tab that already
shows its document, and opens one only when there is none.

`about` makes the page of the program that the window runs, from the editor.
The default page describes ProjecturEd; a window of another program gives its
own.

**Gestures** and **Command palette** come first, each only when the wrapper of
its name is on: `gesture_help` and `command_palette` say which are. Each does
what its key does, F1 or Ctrl+Shift+P: it opens the tool, or closes it when it
is open. The wrapper keeps its tool and opens or closes it while it reads the
key, so the two items name no command, which the menu would route when it opens:
each sends `ToggleGestureHelpOperation` or `ToggleCommandPaletteOperation` with a
route into the content of the shell, and the wrapper, which is around the shell,
finds the operation on its way up and answers what its key answers. Its tooltip
names the key from the binding of the wrapper.
"""
make_window_help_menu(; about = _ -> AboutPage(), gesture_help = false, command_palette = false) =
    WidgetMenuItem("Help"; submenu = WidgetMenu(Any[
        (gesture_help ? (make_window_command("Gestures",
                             editor -> _post_shell_content_operation!(
                                 editor, ToggleGestureHelpOperation(), "Open or close the gesture help");
                             tooltip = TooltipNote(; title = "Gestures", keys = Any[HELP_GESTURE],
                                                   text = "The gestures that work where the selection is.")),) :
                        ())...,
        (command_palette ? (make_window_command("Command palette",
                                editor -> _post_shell_content_operation!(
                                    editor, ToggleCommandPaletteOperation(),
                                    "Open or close the command palette");
                                tooltip = TooltipNote(; title = "Command palette", keys = Any[COMMAND_PALETTE_GESTURE],
                                                      text = "Find a command that works here, and run it.")),) :
                           ())...,
        make_window_command("Documents",
                            ReachPaneToolCommand(DocumentTypeList, _make_navigating_tool(DocumentTypeList));
                            tooltip = "Every document type that an empty tab can make, by package and by slice."),
        make_window_command("Projections",
                            ReachPaneToolCommand(ProjectionList, _make_navigating_tool(ProjectionList));
                            tooltip = "Every projection, by package and by slice: the views of a document, and the projections that combine them."),
        make_window_command("About", ReachPaneToolCommand(AboutPage, about);
                            tooltip = "What this program is, and its version."),
    ]))

"""
    make_window_menu_bar(; recorded = RECORDED_TOOLS, extra = [], about = _ -> AboutPage(),
                         gesture_help = false, command_palette = false) -> WidgetMenu

The menu bar both binaries share: [`make_window_file_menu`](@ref), then
[`make_window_view_menu`](@ref), which takes `recorded`, then the menus of
`extra`, then [`make_window_help_menu`](@ref), which takes `about`,
`gesture_help` and `command_palette`. Help is the last menu, as on a desktop. A
host that wants another bar builds a `WidgetMenu` from the menus it wants.

**A menu item here names a command of a part.** The item says what the command
is called and which part does it; the part does it with the method of its
command, as its key does, so the menu is a second way to one implementation and
never a copy of it. A menu of the bar is a menu of the selected part, and an
item whose command no part on the path of the selection does now is greyed.

What is not here yet, and why: **Save** and **Reload** belong to the file tab's
own gesture table, and the clipboard's five to the clipboard wrapper. Each needs a
verb that reaches its owner through the editor. Until one has that, the key
answers and the menu says nothing about it, which is the honest half of the two.

A host adds its own menus with `extra`, and this package names none of them.
They go after File and View and before Help, so the bar reads the same way in
every binary until the host's own menus begin.
"""
make_window_menu_bar(; recorded = RECORDED_TOOLS, extra = [], about = _ -> AboutPage(),
                     gesture_help = false, command_palette = false) =
    WidgetMenu(Any[make_window_file_menu(), make_window_view_menu(; recorded), extra...,
                   make_window_help_menu(; about, gesture_help, command_palette)];
               orientation = :horizontal)

"""
    make_window_toolbar(; assistant = nothing, explorer = nothing, files = nothing,
                        recorded = RECORDED_TOOLS, assistant_list = false, extra = []) -> WidgetToolbar

The tools of the window, one button each: the explorer, the files, the
assistant, the evaluator, the message log, the gesture log, the fault log, the frame
statistics, the frame times, the selection, the appearance and the settings.
Each button shows a picture and says its name as a tooltip, and a press reaches
the tool or opens it — see
[`make_window_tool_command`](@ref).

The tools are what a person looks for and cannot type the name of. A new tab is
not here: the tab strip of every group has a button for it, beside the group
that gets the tab.

Three tools need what only the window knows, and the window gives them as
functions of the editor:

- `assistant` makes the assistant of this window, with its backend, its model and
  its greeting. When it is `nothing` the window has no assistant, and the
  toolbar has no button for one: a blank assistant with no backend answers
  nothing.
- `explorer` makes the explorer of this window. When it is `nothing` the button
  opens what `Ctrl+T` and `explorer` open: an explorer of the content of the
  editor.
- `files` makes the file explorer of this window, over its folder. When it is
  `nothing` the button opens what `Ctrl+T` and `files` open: the working
  directory.

Five tools show what the window records, and each fills only when a wrapper of
`build_editor` fills it: the message log with `message_log`, the gesture log with
`gesture_log`, the fault log with `fault_log`, and the statistics and the frame
times with `frame_statistics`. `recorded` holds the keywords of the wrappers that
are on, and the toolbar has no button for a tool that stays empty.

`assistant_list = true` adds the button of the Assistants pane after the
settings. The wrapper `assistant_list` of `build_editor` links the list to the
tabs of the window, and without it the pane lists nothing.

A host appends its own buttons with `extra`, which is where a command that only
one binary has belongs.
"""
make_window_toolbar(; assistant = nothing, explorer = nothing, files = nothing, recorded = RECORDED_TOOLS,
                    assistant_list::Bool = false, extra = []) =
    WidgetToolbar(Any[
        make_window_tool_command("Explorer", Explorer; icon = :folder_tree,
                                 tooltip = "The files, the tasks, the assistants and the tools of this editor.",
                                 make = something(explorer, _make_default_tool(Explorer))),
        make_window_tool_command("Files", WorkspaceExplorer; icon = :folder,
                                 tooltip = "The files of the folder of this window.",
                                 make = something(files, _make_default_tool(WorkspaceExplorer))),
        (assistant === nothing ? () :
            (make_window_tool_command("Assistant", Assistant; icon = :chat,
                                      tooltip = "Ask a model about what this window shows.",
                                      make = assistant),))...,
        make_window_tool_command("Evaluator", EvaluatorToplevel; icon = :terminal,
                                 tooltip = "Type Julia code, and evaluate it."),
        _make_recorded_tool_commands(recorded)...,
        make_window_tool_command("Selection", SelectionInspector; icon = :crosshair,
                                 tooltip = "What the selection of this window names."),
        make_window_tool_command("Appearance", Appearance; icon = :palette,
                                 tooltip = "The zoom and the scales of this window.",
                                 make = _make_appearance_tool),
        make_window_tool_command("Settings", Settings; icon = :settings,
                                 tooltip = "Change how this editor works.",
                                 make = _find_tool_settings),
        (assistant_list ?
            (make_window_tool_command("Assistants", AssistantList; icon = :chats,
                 tooltip = "Every assistant conversation of this window."),) : ())...,
        extra...,
    ])

"""
    RECORDED_TOOLS

The keywords of the wrappers of `build_editor` that fill the tools that show what
a window records: `message_log`, `gesture_log`, `fault_log` and
`frame_statistics`. The default of `recorded` of the bands, for a window that has
all of them.
"""
const RECORDED_TOOLS = (:message_log, :gesture_log, :fault_log, :frame_statistics)

# The buttons of the tools that show what the window records, each when the
# wrapper that fills it is in `recorded`.
_make_recorded_tool_commands(recorded) = (
    (:message_log in recorded ?
        (make_window_tool_command("Message log", MessageLog; icon = :scroll_text,
                                  tooltip = "What the program said in this session."),) : ())...,
    (:gesture_log in recorded ?
        (make_window_tool_command("Gesture log", GestureLog; icon = :keyboard,
                                  tooltip = "Every gesture of this session, and what each one did."),) :
        ())...,
    (:fault_log in recorded ?
        (make_window_tool_command("Fault log", FaultLog; icon = :warning,
                                  tooltip = "What failed in this session, and how often."),) : ())...,
    (:frame_statistics in recorded ?
        (make_window_tool_command("Frame statistics", FrameStatistics; icon = :chart,
                                  tooltip = "How long the frames of this window take."),
         make_window_tool_command("Frame times", FrameTimeSeries; icon = :chart_line,
                                  tooltip = "The time of each recent frame.")) : ())...)

"""
    make_window_tool_command(label, type; icon = nothing, tooltip = nothing,
                             make = editor -> make_insertion_document(type))
        -> WidgetToolbarItem

A toolbar button for one tool of the window: a tab that holds a document of
`type`.

**A press reaches the tool, and makes one only when there is none.** The button
starts [`ReachPaneToolCommand`](@ref) along the selection: the pane tree gives
the focus to a tab that holds a `type`, the first one in the focused group, else
the first one in the window. When no tab holds one, it opens `make(editor)` in a
new tab. So a second press never shows the same tool twice, and a person who
wants a second one opens it with `Ctrl+T` and the name of the tool.

A tab counts when the document it wraps is a `type`, so a tool kept inside a
history counts too. `make` takes the editor, because a window can know the
folder of its explorer only through the editor. By default it makes what
`Ctrl+T` and the name of the tool make in that editor, such as the log of its
session.

The button shows `icon` alone and says `tooltip`; see [`WidgetToolbarItem`](@ref).
"""
make_window_tool_command(label, type::Type; icon = nothing, tooltip = nothing,
                         make = _make_default_tool(type)) =
    WidgetToolbarItem(label; action = Action(label; icon = icon),
                             command = ReachPaneToolCommand(type, make), tooltip = tooltip)

_make_default_tool(type::Type) = editor -> run_with_evaluation_editor(() -> make_insertion_document(type), editor)

# The appearance tab shows the `Appearance` of the editor. An editor with no
# `appearance` wrapper has none, and the tab shows a new one.
_make_appearance_tool(editor) = something(find_editor_appearance(; editor), Appearance())

# The settings that the settings tab shows: those of the editor. An editor with no
# `settings` wrapper gets a `Settings` that nothing applies.
_find_tool_settings(editor) = something(find_editor_settings(; editor), make_settings())

# A list of the Help menu is longer than a pane, and a tab page gets no scroll of
# its own, so the list opens inside a scroll pane.
# A tool that a person goes through one part at a time, such as a tree of the
# help, opens in a navigator.
_make_navigating_tool(type::Type) = _ -> Navigator(make_insertion_document(type))

# What a tool tab shows: the content of the navigator that a tool opens in, else
# the document itself.
_get_tool_document(document) = document isa Navigator ? document.content : document

# A command for a wrapper around the shell. The operation goes to the content of
# the shell, so every reader around the shell reads it on its way up, and the
# wrapper that owns it answers in its place. What reaches the root is posted. An
# operation that comes back as it went found no wrapper, and nothing evaluates it.
function _post_shell_content_operation!(editor, operation, description)
    place = _find_shell_content_reference(editor)
    place === nothing && return nothing
    rooted = read_rooted_operation(editor, place, operation; description)
    (rooted === nothing || rooted isa typeof(operation)) || post_operation!(editor, rooted)
    nothing
end

# The content of the shell of the window, as a reference from the root. It is
# there with and without panes. `nothing` when no shell is found.
function _find_shell_content_reference(editor)
    shell = _find_shell_reference(editor.document)
    shell === nothing ? nothing : extend_reference(shell, FieldReferenceStep("content"))
end

# The first shell on the path of the selection, else the only shell of the
# document. The search does not go into a shell, because the documents are there.
function _find_shell_reference(root)
    selection = get_selection(root)
    if selection !== nothing
        steps = collect(get_reference_steps(strip_reference_types(selection)))
        for n in 0:length(steps)
            prefix = foldr(ConcreteReference, steps[1:n]; init = EmptyReference())
            try_evaluate_reference(root, prefix, nothing) isa WidgetShell && return prefix
        end
    end
    found = search_references(root, node -> node isa WidgetShell;
                              walk = DocumentWalk(; descend = (parent, child) -> !(parent isa WidgetShell)))
    length(found) == 1 ? only(found) : nothing
end

"""
    make_window_status_bar(document; extra = String[]) -> WidgetStatusBar

What the window says about where the person is: the title of the focused tab,
the selection in the document of that tab, and whatever the host appends. The
part of the selection that leads to the tab, through the splits and the groups
of the panes, names no place in a document, so the band leaves it out, and it
says nothing while the selection is not in the document of a tab.

**Each segment is a computed cell, so the band follows the window.** It
re-derives whenever what it read changes. A status bar built from strings would
say where the person was when the window opened and never again.

A window that holds no pane tree says nothing about a tab it does not have.
"""
make_window_status_bar(document; extra = String[]) =
    WidgetStatusBar(Any[Cell(@computation _window_status_title(document)),
                        Cell(@computation _window_status_selection(document)),
                        extra...])

# The pane tree of the window `document`, or `nothing` when it holds none.
function _find_window_tree(document)
    try
        get_window_tree(document)
    catch
        nothing
    end
end

function _window_status_title(document)
    tree = _find_window_tree(document)
    # A window that holds no pane tree has no focused tab to name.
    tree === nothing && return ""
    focus = get_pane_focus(tree)
    focus === nothing && return ""
    group, index = focus
    index == 0 && return ""
    get_pane_tab_title_string(group.tabs[index])
end

# The reference as it is written, and not as a person would say it. Saying it
# readably is `ReferenceToHumanReadableText`, which is a projection: it belongs
# in what the band draws, not in a string built here. The band is one short line,
# so it asks for the compact form, in which a place a projection introduced reads
# as its path between ‹ and ›. In a window with a pane tree it is the part inside
# the document of the focused tab, and a selection of that whole document says
# nothing more than the title does.
function _window_status_selection(document)
    tree = _find_window_tree(document)
    selection = tree === nothing ? get_selection(document) : find_pane_content_selection(tree)
    (selection === nothing || selection isa EmptyReference) && return ""
    sprint(show, selection; context = :compact => true)
end

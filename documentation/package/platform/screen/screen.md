# Screen

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [devices-and-backends.md](../../kernel/devices-and-backends.md), [graphics.md](../graphics/graphics.md)

The screen slice of `ProjecturedPlatform` holds the window model: a screen document with a list of windows, the projection that maps it, and the projection that opens, closes and resizes windows. A backend shows the output screen as native windows. [devices-and-backends.md](../../kernel/devices-and-backends.md) describes the backend side; this document describes the document side.

## How it works

`ScreenDocument` has the field `windows`, a `CellVector` of `WindowDocument`, and the field `display_areas`, the usable area `(x, y, width, height)` of each display, the main display first, in logical pixels at the zoom. The SDL backend writes `display_areas` when they change; a backend that writes none leaves it empty. `OpenWindowOperation` and `OpenPopupOperation` request that a window opens, and their fields mirror those of `WindowDocument`. `OpenWindowOperation` has the same `placement` field. `OpenPopupOperation(; id, x, y, anchor_size, gap, width, height, auto_dismiss, content)` carries `(x, y)`, the top left corner of the box of its part, and `anchor_size`, the size of that box, in the frame of the reader that holds it. The popup stands below the box with `gap` between them. A reader on the way up moves that position into its own frame; [graphics.md](../graphics/graphics.md#moving-the-position-an-operation-carries) describes how. A `WindowDocument` has:

- `id`, a `Symbol`. The backend keeps one native window for each id, from frame to frame.
- `title`, `x`, `y`, `width`, `height`. A position of `-1` lets the backend choose, and a size of `0` sizes the window to its content.
- `minimum_size` and `maximum_size`, the bounds of a window that fits what it holds. A maximum of `(0, 0)`, the default, is a window of a fixed size. A tooltip and a popup fit what they hold.
- `style`: `:normal`, `:tooltip`, `:floating` or `:popup`. The backend applies the behaviour of each style. A `:popup` is a menu or a dropdown list, and it never takes the focus: the keyboard stays in the window under it. A `:floating` window, such as a dialog, takes the focus.
- `auto_dismiss`: the window is a transient popup, which closes when the pointer or the keyboard acts elsewhere, as a menu does. `WindowManagingProjection` lists the events that close it.
- `modal`: while the window is open, no other window gets input.
- `placement`, `nothing` by default, or a function that places the window ([below](#the-placement-of-a-window)). It is view state (`get_view_state_fields`), so a file does not keep it. `is_window_placed(window)` tells whether a window has one.
- `content`, any document. The projection chain goes into this field only.
- `selection_before`, `nothing` by default, or the selection of the screen before the window took it, when it opened with a `selection` (`OpenWindowOperation`). The window manager gives it back when the window closes while it holds the selection ([popup-window.md](popup-window.md#how-it-closes)). It is view state.

The screen is data like any other document. To open a window, a program adds a `WindowDocument` to `windows`. To close one, it removes it. The backend compares the output screen with its native windows on each frame. No `open_window!` call exists.

### ScreenToScreen

`ScreenToScreen` maps the input screen to the output screen. It copies the metadata of each window and sends `content` through the projection of the caller. It sets the `width` and `height` of the window as the size available to the content, so a split pane or a scroll pane fills the window. **A window that fits is offered its `maximum_size` instead, always.** The backend gives such a window the extent of the canvas it printed, so an offer that followed that size would chase it: a text wraps at the maximum width, and the window ends as wide as the text needed. [sdl.md](../../backend/sdl/sdl.md) describes the backend half.

It keeps the IO map of each window by identity (`make_reconciled_child_iomaps_cell`). So a window that opens or closes does not rebuild the other windows, and a new content in a window with the same id replaces the old content in place.

**The canvas of a window.** When the content of a window draws a `GraphicsCanvas`, the output window holds a canvas of the window: the content as its first element, and over it the region of the shape of the pointer that the screen keeps ([below](#the-shape-of-the-pointer-during-a-drag)). So the path of the content in the output is `windows[i].content.elements[1]`. A content that draws no canvas is the content itself.

Its reference map gives a path of the content the prefix `windows[i].content`, in both directions, and the step `elements[1]` in the output when the window has its canvas; a path to the region maps to no part. A point reaches the content only after `windows[i].content`, in the frame of the window: the window takes off the place of the root canvas of its content, because a widget reads a point in the frame of its own canvas. A bare point, with no window, names no part and maps to `nothing`.

Its reader routes a `WindowInput` event by the window id, not by the position in the list. The window moves a pointer event into the frame of the root canvas of its content with `shift_event_position`, and moves a position in the answer back. It then adds the prefix `windows[i]` to the operation that comes back. When that operation is an `OpenPopupOperation` inside `ReplaceViewStateOperation`, it turns it into an `OpenWindowOperation` with `style = :popup`, a `maximum_size` of the width and the height of the popup, and a placement that reads the box of the window where the screen prints it (`find_window_box`), adds the box of the part, and calls `compute_anchored_place`; so the popup follows its window. It drops the mark. An `OpenWindowOperation` of a `:floating` or `:dialog` window at the automatic place `(-1, -1)` with no placement, which the content of a window opens, gets the placement at the center of that window (`make_window_center_placement`). So the window takes the extent of what the popup draws, up to that bound, which is `(640, 800)` by default. The mark keeps a popup out of a history only above the window; below the window manager, a popup opens exactly as any other window does.

**The part under the pointer.** A move with no button held names the part under the pointer, and the screen holds the whole path. A window whose content names no part is the part itself. A move in another window, and the leave of the window that the pointer is in, give the old window a move to `(-1, -1)`, a point off it: the backend does not say where the pointer is after a leave, and a popup can lie over the old window. After the leave the screen answers the empty path, because the pointer is still on the screen. A leave of a window that the pointer is not in changes nothing. See [mouse-target.md](../../kernel/mouse-target.md) for how each window on the path keeps its own part of it.

### WindowManagingProjection

`WindowManagingProjection` wraps `ScreenToScreen` and applies the window operations:

- `OpenWindowOperation` and `CloseWindowOperation` from any reader below, also inside a `CompoundOperation`. So the choice of an item in a menu can set a value and close the menu in one operation. `CloseWindowOperation` names its window by the id, so it is self-contained (`is_self_contained_operation`): it passes up also through a projection that knows no window, such as a projection of a document whose view holds a menu. `OpenPopupOperation` is self-contained too: it names no place in a document, so a projection that puts its output where its input is passes it on as it is, and a menu inside the view of a document in a pane opens its submenu. `ScreenToScreen` already turned a popup into such an operation before it reaches here. A dialog at the automatic place that no window opened, as one that a callback opens, stands at the center of the first window of the screen (`_place_dialog_at_main_window`); a normal window at the automatic place, as the main window, stays the backend's to place.
- `RecordPopupOpenerOperation(opener, operation)` names the part that opens a popup, as a name of a menu bar names itself. The projection applies the open inside it and writes `opener` into the `opener` of the window, which is view state. A record that holds no window open, such as the open of a context menu, goes up as it is: the wrapper above opens the window inside it, and the evaluation of the record writes the opener. While a popup that dismisses itself is open, a key of the window under it goes to the content of the popup first, and a bare Left or Right that the content does not answer goes to the opener by its path. A press that closes the popup keeps its opener in `dismissed_opener` of the screen until the click of the press, and that click opens nothing from the same opener, so a click on the name of the open menu closes the menu.
- `SwitchPopupOperation(replaced, operation)` holds the open of a popup that applies only while the last popup that dismisses itself was opened by one of the documents of `replaced`. A name of a menu bar answers a move of the pointer with the open of its menu, and `replaced` holds the other names of the bar, so the menu follows the pointer along the bar while one of their menus is open.
- A native resize becomes a `ResizeWindowOperation`. It writes the `width` and `height` cells, and because those cells are the exact range of the content, the content lays out again with no new projection.
- A native close removes the window. The content of a `:normal` window reads the `WindowClose` first, so what it shows can end: a window of tabs releases its tabs. The close of the last `:normal` window answers `QuitEditorOperation`, so the editor quits. The `shell` wrapper asks before that event comes here ([shell.md](../shell/shell.md#the-question-before-the-quit)).
- A window with `auto_dismiss` closes on its own loss of focus, on a `MouseDown` in another window, and on a bare Escape. The press goes on to its window, so a press on another menu name closes the open menu and opens its own. The Escape goes no further: the answer is `DoNothingOperation`, because an `EscapeQuittingProjection` around everything can quit on an Escape that no reader answers.
- A `:popup` never holds the focus, so it also closes when any other window loses the focus, for example when the person switches to another program.
- While a `modal` window is open, an event for another window stops here.

The projection changes only the input screen. `ScreenToScreen` then updates the output.

**A window operation that reaches the editor opens the window too.** A wrapper outside the screen projection, such as the ones that keep the tooltip window and the context menu window, and a verb, such as `open_file_dialog!`, answer an `OpenWindowOperation` or a `CloseWindowOperation` that passes no window manager. `evaluate_operation` applies it to the screen that the editor's document wraps (`get_wrapped_document`), with the same code as the window manager.

### Quitting on Escape

`EscapeQuittingProjection(; inner)` (in [EscapeQuitting.jl](../../../../source/platform/screen/EscapeQuitting.jl)) is transparent: it prints as `inner` and maps references as `inner`. Its reader asks `inner` first. When `inner` gives no operation and the gesture is a bare Escape, alone or in a `WindowInput`, it answers `QuitEditorOperation()`. A modified Escape and any other gesture pass on. It must be the outermost reader, so a popup, a tooltip, a dialog, a drag and the command palette take Escape first. The wrapper keyword `quit_on_escape = true` of `build_editor` adds it, in the layer `:screen` with the number 100, around every other wrapper. The keyword is off by default, and the ProjecturEd application does not turn it on: a person presses Escape to cancel, and a program must not close then. File > Exit (Ctrl+Q) quits it; see [shell.md](../shell/shell.md). The windows of the REPL examples (`run_example`, `run_console_example`) put the projection around their own projection.

### The shape of the pointer during a drag

`ScreenDocument.pointer_shape` is the shape that the pointer keeps over every window while a part says one, or `nothing`. It is view state, so a history does not record it.

- A part says the shape of its drag with `ChangeScreenPointerShapeOperation(shape)` at the start of the drag, and gives it back with `ChangeScreenPointerShapeOperation(nothing)` at its `DragEnd` and its `DragCancel`. `make_screen_pointer_shape_operation(shape)` makes the operation marked with `ReplaceViewStateOperation`, so a history below the screen does not record it either.
- `WindowManagingProjection` takes the operation on the way up, bare or marked, also inside a `CompoundOperation`, and answers a view state write of `pointer_shape` of its input screen instead. One that reaches the editor applies to the screen that the editor's document wraps, as a window operation does.
- `ScreenToScreen` draws, in the canvas of each window, a `GraphicsPointerShape` of that shape after the content, far past the edges of the window. So it is the last region at every point of every window, also at a point outside a window that holds the pressed button, and a backend shows its shape there with no code of its own. While the screen keeps no shape, the region has no size.
- **The safety net.** A part that is gone before its drag ends, such as a slider in a window that closes during the drag, never answers its `DragEnd`. So the window manager also sets the shape back at a release, or at a move with no button held, while the screen keeps one.

The parts that say a shape are listed in [widget.md](../widget/widget.md#the-shape-of-the-pointer) and [pane.md](../pane/pane.md). No projection reads or changes the output of another one for it: the part says the shape, and the screen keeps it.

### The place of a part

`find_window_part_box(context, reference)` answers where a part stands: the box of the node that draws the part, in screen coordinates, or `nothing` when the part has no image. `find_screen_reference(document, reference)` makes the reference from the screen for a part of a wrapper. The part is mapped forward with the type of each node on its reference, and the box is read from the printed output with `find_reference_box` ([reference.md](../../kernel/reference.md), "The place of a part"). The tooltip window and the context menu window put a window that has no point below that box.

### The placement of a window

A window with a `placement` takes its place and its bounds from a function, and not from its `x`, `y`, `minimum_size` and `maximum_size`. The function takes a `WindowPlacementContext` and answers a `WindowPlace(x, y; minimum_size, maximum_size)`, or `nothing` to keep the fields of the window. The context has three parts:

- `screen`, the input screen, with every window and its place and size;
- `window`, the window that is placed;
- `find_window_part_box(context, reference)`, the box of a part of any window in screen coordinates, for a reference from the screen such as `windows[1].content…`.

`ScreenToScreen` calls the function in a computation over its own output. So the output window takes its place and bounds from it, and follows each change of what the function reads: a move or a resize of another window, or a part that moves. The context gives no printed size of the content, because the content prints at the bounds of the place, and bounds made from the content would read themselves.

The reader of the screen reads the place of the output window, so the origin of a popup and the shift of an event between two windows are right for a placed window.

The SDL backend writes no place of a placed window: it does not clamp the place to the display, and it does not scale the place at a new zoom. A person who moves or resizes a placed window with a frame (`has_window_frame`: every style except `:popup` and `:tooltip`) gives it `make_fixed_placement(x, y)` at the place where it stands, so it stays there: the backend writes it for a move, and `WindowManagingProjection` for a resize.

`compute_anchored_place(context, anchor; side = :below, gap)` is the one helper that puts a window on `side` of a box `anchor` (a point is a box of no size). `:below` puts it `gap` under the box with the left edges aligned, and `:center` in the middle of the box. It reads `display_areas` of the screen and the size that the backend fitted to the content. When the area of the display has no room below the box, the window goes above the box; when the top has no room either, it slides up inside the area. On every other edge it slides inside the area. With no areas, the place stays on its side. A window taller than its area slides to the top and is cut; it does not get smaller. A write of a value into a computed cell replaces the computation. `WindowManagingProjection` replaces a window that gains or loses a placement, and does not update it in place, because only a placed window has computed cells.

`make_part_top_placement(reference; width_share = 0.5, minimum_width = 480, maximum_height = 480, gap = 8)` is the placement of a list that belongs to a part. It puts the window at the top center of the box of the part, `gap` below its top edge. The width is a share of the width of the part, and it does not change while the content changes. `make_top_center_place(box; width_share, minimum_width, maximum_height, gap)` makes that place from a box in screen coordinates, for a placement that finds its box in its own way.

### The picture of a part

`write_part_picture(part; editor, filename)`, in `source/platform/screen/PartPicture.jl`, writes a picture of a part, in a PNG file that `make_picture_filename()` names in the folder of pictures, and answers the `ImageFile`. `part` is a part, whose reference names it from the root of the document of the editor, or such a reference. Each of the three functions runs on the task of the editor (`run_on_editor_task!`). The function maps the reference forward through the projection of the editor (`map_reference_forward`, with `annotate_reference_types`), walks the printed screen to the `GraphicsCanvas` that the reference reaches, and writes that canvas with the `write_image` of the backend. The canvas keeps its own size, moves to the origin, and lies on the background of its window. The picture holds all of the part, also what a pane scrolls out of view. A part whose view has no canvas of its own, such as a file under the wrapper of its undo, takes the nearest part above it on the path that has one.

`write_selection_picture(; editor, filename)` writes the part that the person selected as a whole, and answers `nothing` when the person selected no part as a whole. `write_window_picture(; editor, filename)` writes the window that shows the selection, or the first window. The three functions answer `nothing` with no window, or with no backend that writes an image (`applicable(write_image, …)`). They carry the mark of the assistant: the code tool answers an `ImageFile` as the picture (`get_model_image`), so a model sees it. A picture stays `PICTURE_KEEP_DAYS` days in the folder, and the name of a new picture removes the older ones.

### The layers of a window

A wrapper at the screen that keeps one window, such as the tooltip window and the context menu window, collects layers: what the part under the pointer and the parts around it answered, the nearest first. Its window shows the first ones. The state document of the wrapper has the fields `layers`, `shown` (how many layers show, `0` when the window is closed) and `window` (the `OpenWindowOperation` that opened the window last).

- `show_window_layers(state, count, make_content)` opens the window again in its place with the first `count` layers, when that is another count. `make_content(layers, shown)` makes what the window holds. A view state operation writes `shown` and `window`, so a history does not record it.
- `make_window_layer_bindings(make_content; domain)` gives the two keys of such a window: F2 shows one more layer, and Shift+F2 one fewer. A wrapper declares them in the gesture table of its state, so the gesture help lists them, and they apply only while the window is open.

### One window on one document

`make_window_scene(document, title)` makes a screen with one window. `make_window_scene_projection(projection)` makes the matching projection, and it decides by the place of the content before its type: the content of the first window always goes through `projection`, and only the content of a window opened later goes through the projection of its content type, from `opened_window_projections`. So an entry of `opened_window_projections` for a type that the first window's content also has, such as a widget, draws only the windows that open later. The wrapper `window` adds one row before all the others: a window whose content is of the kind of the content of the first window draws through the projection of the first window, so a second window of tabs, with its bands, draws as the first. It goes first because the rows of the shell draw a `WidgetShell` as a widget.

`find_screen_window_at(document, window_id, x, y)` answers the window under the point `(x, y)` of the window `window_id`, and the point in the frame of that window, `(id, x, y)`, or `nothing` outside every window. It reads the place and the size of each window, which the backend writes. A popup and a tooltip do not count, and of two windows that overlap at the point, the first in `windows` is the answer. `make_tracking_screen` gives it to the drag tracker, which sends a global drag to the window under the pointer ([dragtracking.md](../dragtracking/dragtracking.md)).

`show_document!(document; title)` shows a document in the editor that runs the code, or in the editor that the keyword `editor` names. It asks the content of the first window, looked through with `get_wrapped_document`: the chrome of the `shell` wrapper, the clipboard of the `clipboard` wrapper and the history of the `undo` wrapper each wrap the pane tree and are looked through in turn, so a document opens in the tabs inside them. A package that gives a container adds a method of `show_document!(editor, content, document; title)` for the type of its container, as the pane package does for its tabs; the verb calls it with its editor. With no such method, the document opens in a window of its own, beside the first window and as large as it, and a document that a window shows already opens no second window.

The wrapper `window` of `build_editor` builds both. It is on by default, and it puts the root document in one window when the backend draws windows. It puts the functions of `EditorParts.window_wrappers` that the other wrappers give, such as the `tooltip` and `context_menu` wrappers, around the screen inside the trackers, before the `inner_wrappers` of its argument. Its argument `(; title, width, height, opened_window_projections, inner_wrappers)` names the window, gives its size, which defaults to the display, and adds rows for the windows that open later: `opened_window_projections` puts the host's own rows in front of the rows that the other wrappers of the same `build_editor` call already added, because a row matches by the first type that the document is, so the host decides first. It does nothing with no backend, such as the parts that `make_editor_parts` makes for a caller that gives none. It also does nothing when the root is a `ScreenDocument` already, or when the backend draws text. `is_window_made(parts)` says whether it makes a window, so a wrapper of the layer `:window` that acts around the screen when there is one, and around the root when there is none, such as the clipboard, asks it. `window = false` turns it off, and `make_editor` applies no wrapper, so a caller that builds its own screen passes that screen.

## How it fits

The screen slice depends on the graphics slice for `PointReferenceStep` and on the collection slice. A `.pred` file builds `ScreenDocument` and `WindowDocument` by their names, so a saved user interface holds its windows. The slices that open a window of their own use it: tooltip, inspector, gesturehelp, and the popups, the context menu window and the dialogs of the widget slice. The SDL and web backends draw its output. See [popup-window.md](popup-window.md) for how a menu, a dropdown list, a dialog, a tooltip and a context menu each use this model to open a window of their own, beside or below the part they belong to.

## Design decisions

- **A window is a document.** The generic projections work on the window list, and only the window-specific parts are written by hand. See [plan/done/multiple-windows.md](../../../../plan/done/multiple-windows.md).
- **The window model is not in the kernel.** The kernel keeps the screen device, which is an input and output channel. The document of windows is drawing, so it is a package above graphics. See [plan/done/kernel-layered-architecture.md](../../../../plan/done/kernel-layered-architecture.md).
- **A resize writes cells.** The size cells are the available size of the content, so the write is the layout. See [plan/done/window-resize-relayout.md](../../../../plan/done/window-resize-relayout.md).
- **A popup is a real window, not a layer inside a window.** An overlay layer was the first design and was dropped. See [plan/done/widget-popup-overlay.md](../../../../plan/done/widget-popup-overlay.md).
- **Modality is routing.** A modal window stops input by the window id, so no widget needs a modal check.

## Usage

```julia
window = WindowDocument(; id = :main, title = "Demo", width = 800, height = 600, content = document)
screen = ScreenDocument([window])
run_editor!(document, projection; backend = SdlBackend(), window = (; title = "Demo"))
```

- Test: no package suite exists. The tooltip, popup, dialog, command palette, gesture help and native window tests use the package. `test_drag_pointer_shape()` (`test/platform/shell/DragPointerShapeTest.jl`) drives the drags of a divider, a slider and a tab through a real editor and checks the shape that each window shows, the safety net, the region in every window, and the step of the canvas of a window in the reference map.

## Limits

- `_prefix_op` in `source/platform/screen/ScreenToScreen.jl` lists the operation types that carry a path. A new operation type with a path must be added to that list, or its path stays relative to the window and is applied to the screen.
- The code expects at most one modal window at a time and does not check it.

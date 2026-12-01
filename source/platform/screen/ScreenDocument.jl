# Fragment of `ScreenModule` — `ScreenDocument`, the root that holds the
# windows, and the window document beneath it.

"""
    ScreenDocument(; windows, pointer_shape = nothing, display_areas = NTuple{4,Int}[],
                     dismissed_opener = nothing)

The windows that the editor shows, and `pointer_shape`, the shape that the
pointer keeps over every window while a part says one, or `nothing`. A part says
the shape of its drag with [`ChangeScreenPointerShapeOperation`](@ref), and the
screen draws a region of that shape over each window. `pointer_shape` is view
state: a history does not record it.

`display_areas` is the usable area of each display, `(x, y, width, height)` in
the coordinates of the place of a window, the main display first. The backend
writes it, as it writes the place and the size of a window, and a placement reads
it to keep its window on a display. A backend that knows no displays leaves it
empty.

`dismissed_opener` is the opener of the popup that the last press closed, until
the click of that press: that click opens nothing from the same opener, so a
click on the name of the open menu closes the menu and does not open it again.
It is view state.
"""
@document struct ScreenDocument
    windows::CellVector = CellVector()
    pointer_shape::Union{Symbol,Nothing} = nothing
    display_areas::Vector{NTuple{4,Int}} = NTuple{4,Int}[]
    dismissed_opener::Any = nothing
end

# `ScreenDocument()` (empty), `ScreenDocument([w, …])` and `ScreenDocument(w, …)`
# all come from the macro: the keyword constructor plus Rule C's bracketed and
# variadic forms for a struct backed by a single `CellVector`. Only the
# already-wrapped `CellVector` form needs writing — a `CellVector` is a `Document`,
# so this more specific method takes it as the *collection*, not as one element.
ScreenDocument(windows::CellVector) =
    ScreenDocument(windows, Cell(nothing), Cell(NTuple{4,Int}[]), Cell(nothing), Cell(nothing))

# ── WindowDocument ────────────────────────────────────────────────────────

const DEFAULT_BG = (UInt8(249), UInt8(249), UInt8(251), UInt8(255))

# The defaults live on the fields, so `WindowDocument(; content = doc, …)` is the
# macro's keyword constructor. `content` is the one field without a default, and
# is therefore a *required* keyword — which is exactly the old hand-written
# signature.
"""
    WindowDocument(; id, title, x, y, width, height, bg, style, content)

A single window inside a `ScreenDocument`. Metadata fields are copied
verbatim by the projection pipeline; only `content` is recursively
projected.

- `id::Symbol` — stable identity used by the backend to track this
  window across frames. Must be unique within its `ScreenDocument`.
- `title::String` — window title.
- `x::Int`, `y::Int` — screen position in logical pixels. The place `(-1, -1)`,
  [`AUTOMATIC_WINDOW_PLACE`](@ref), lets the backend choose; any other place,
  negative too, is a place on the screen.
- `width::Int`, `height::Int` — initial size in logical pixels; 0 = auto-size.
- `minimum_size::NTuple{2,Int}`, `maximum_size::NTuple{2,Int}` — the bounds of a
  window that fits its content. A `maximum_size` of `(0, 0)`, the default, is a
  window of a fixed size: it keeps `width` and `height`. A window with a maximum
  is printed at that maximum, and the backend gives it the extent of what it
  printed, clamped between the two.
- `bg::NTuple{4,UInt8}` — background RGBA.
- `style::Symbol` — `:normal`, `:tooltip`, `:floating`, `:popup`, … Backend
  applies per-style behaviour (default `:normal`). A `:popup` is a menu or a
  dropdown list: a window that never takes the focus, so the keyboard stays in
  the window under it.
- `auto_dismiss::Bool` — when `true`, the window is a transient popup: a
  dropdown, a menu or a context menu that closes when the pointer acts
  elsewhere. `WindowManagingProjection` closes it on its own `WindowDefocus`, on
  a `MouseDown` in another window, and on a bare Escape; a `:popup` also closes
  when any window loses the focus. The default window and tooltips stay
  `false`, so losing focus to a popup never closes them. Default `false`.
- `placement` — `nothing`, or the function that places the window: it takes a
  [`WindowPlacementContext`](@ref) and answers a [`WindowPlace`](@ref). The
  screen projection then computes the place and the bounds of the window from
  it, and the window follows each change of what the function reads. It is the
  state of a view, so a file does not keep it. Default `nothing`.
- `content::Document` — the document tree this window displays. Before
  projection: any domain document. After projection: typically a
  `GraphicsCanvas`.
- `selection_before` — `nothing`, or the selection of the screen before the
  window took it, when the window opened with a `selection`
  (`OpenWindowOperation`). The selection goes back there when the window closes
  while it holds the selection. It is the state of a view. Default `nothing`.
- `opener` — `nothing`, or the document of the part, in a window under this one,
  that opened it, when its open named one (`RecordPopupOpenerOperation`). A key
  that the content of the popup does not answer, Left or Right, goes to that part,
  so a menu of a menu bar gives way to the menu of the next name. It is the state
  of a view. Default `nothing`.
"""
@document struct WindowDocument
    id::Symbol = :default
    title::String = "ProjecturEd"
    x::Int = -1
    y::Int = -1
    width::Int = 2400
    height::Int = 1600
    minimum_size::NTuple{2,Int} = (0, 0)
    maximum_size::NTuple{2,Int} = (0, 0)
    bg::NTuple{4,UInt8} = DEFAULT_BG
    style::Symbol = :normal
    auto_dismiss::Bool = false
    modal::Bool = false
    placement::Any = nothing
    content::Document
    selection_before::Any = nothing
    opener::Any = nothing
end

# Where a window stands is the state of a view of the screen, and a function that
# a file can not write; so is the selection that the window gives back.
get_view_state_fields(::Type{<:WindowDocument}) = (:placement, :selection_before, :opener)
get_view_state_fields(::Type{<:ScreenDocument}) = (:dismissed_opener,)

"""
    is_window_placed(window::WindowDocument) -> Bool

Whether a placement function places `window`. The backend then writes no place of
the window, because the place is a computation of the placement, and a write
would replace it.
"""
is_window_placed(window::WindowDocument) = getfield(window, :placement)[] !== nothing

"""
    has_window_frame(window::WindowDocument) -> Bool

Whether `window` has the frame of the window manager, with which a person moves and
resizes it. A `:popup` and a `:tooltip` have none.
"""
has_window_frame(window::WindowDocument) = !(window.style in (:popup, :tooltip))

# A window calls itself by the title it shows.
get_document_title(window::WindowDocument) = window.title

"""
    AUTOMATIC_WINDOW_PLACE

The place `(-1, -1)` of a [`WindowDocument`](@ref): the backend chooses where the
window goes. Every other place, negative too, is a place on the screen, because a
monitor above or left of the main one has negative coordinates.
"""
const AUTOMATIC_WINDOW_PLACE = (-1, -1)

"""
    is_automatic_window_place(window::WindowDocument) -> Bool

Whether the backend chooses the place of `window`: its place is
[`AUTOMATIC_WINDOW_PLACE`](@ref).
"""
is_automatic_window_place(window::WindowDocument) = (window.x, window.y) == AUTOMATIC_WINDOW_PLACE

# ── Window operations ───────────────────────────────────────────────────────
# The screen domain's own operation vocabulary: requests to open/close/resize a
# window. They live here beside `WindowDocument` (whose schema they mirror); a
# window-manager projection intercepts open/close/popup and applies them to a
# `ScreenDocument`, while `ResizeWindowOperation` writes straight to its target.

"""
    OpenWindowOperation(; id, title, x, y, width, height, minimum_size, maximum_size,
                          bg, style, auto_dismiss, modal, placement, content, selection)

Request that a new `WindowDocument` (with the given fields) be added to the
screen. The fields mirror `WindowDocument`'s schema 1:1. A window-manager
projection intercepts it and appends (or updates) the matching `WindowDocument`
on its `ScreenDocument.windows`. One that reaches the editor, from a wrapper
outside the screen projection or from a verb, is applied by `evaluate_operation`
to the screen that the editor's document wraps.

`bg` is `nothing` by default: the new window takes the background of the screen,
the background of its first window, and follows it, so a window that opens later
has the colour that the appearance gives the windows. An update of a window with
`bg = nothing` keeps its background.

`placement` is `nothing`, or the function that places the window, as the field
of `WindowDocument` says; the window then takes no place from `x` and `y`.

`selection` is `nothing`, or a place in `content` that takes the selection when
the window opens, such as the end of the typed text of a list that a person
types into. The window keeps the selection that the screen had before
(`selection_before`), and the selection goes back there when the window closes
while it holds the selection.
"""
struct OpenWindowOperation <: Operation
    id::Symbol
    title::String
    x::Int
    y::Int
    width::Int
    height::Int
    minimum_size::NTuple{2,Int}
    maximum_size::NTuple{2,Int}
    bg::Union{Nothing,NTuple{4,UInt8}}
    style::Symbol
    auto_dismiss::Bool
    modal::Bool
    placement::Any
    content::Document
    selection::Any
end

OpenWindowOperation(; id::Symbol,
                      title::AbstractString = "",
                      x::Integer = -1,
                      y::Integer = -1,
                      width::Integer = 0,
                      height::Integer = 0,
                      minimum_size = (0, 0),
                      maximum_size = (0, 0),
                      bg::Union{Nothing,NTuple{4,Integer}} = nothing,
                      style::Symbol = :tooltip,
                      auto_dismiss::Bool = false,
                      modal::Bool = false,
                      placement = nothing,
                      content::Document,
                      selection = nothing) =
    OpenWindowOperation(id, String(title), Int(x), Int(y), Int(width), Int(height),
                        (Int(minimum_size[1]), Int(minimum_size[2])),
                        (Int(maximum_size[1]), Int(maximum_size[2])),
                        bg === nothing ? nothing : (UInt8(bg[1]), UInt8(bg[2]), UInt8(bg[3]), UInt8(bg[4])),
                        style, auto_dismiss, modal, placement, content, selection)

"""
    OpenPopupOperation(; id, x = 0, y = 0, anchor_size = (0, 0), gap = 0,
                         width = 640, height = 800, auto_dismiss = true, content)

Request a popup window below the box of a part. `(x, y)` is the top left corner of
the box in the frame of the reader that holds the operation, and `anchor_size` is
its width and height; a point is a box of no size. The window stands `gap` below
the box with the left edges aligned, as [`compute_anchored_place`](@ref) puts it,
so it goes above the box when the area of the display has no room below. The window takes the extent of what its content
draws, as a tooltip does, and `width` and `height` bound that extent; so no opener
estimates the size of what it opens.

The widget that opens a popup answers the box of its own control, at `(0, 0)` in
its own frame. Each reader on the way up moves the position into its own frame
with `map_operation_position`, by the place where it put the child that answered,
and the layer of the window answers an `OpenWindowOperation` whose placement adds
the place of that window, so the popup follows its window. No reader needs the
screen position of the widget, and the operation does not reach
`evaluate_operation`.

An opener marks it with `ReplaceViewStateOperation`, because to open a popup is
not an edit, and a history does not record it.
"""
struct OpenPopupOperation <: Operation
    id::Symbol
    x::Int
    y::Int
    anchor_size::NTuple{2,Int}
    gap::Int
    width::Int
    height::Int
    auto_dismiss::Bool
    content::Document
end

OpenPopupOperation(; id::Symbol, x::Integer = 0, y::Integer = 0,
                     anchor_size = (0, 0), gap::Integer = 0,
                     width::Integer = 640, height::Integer = 800,
                     auto_dismiss::Bool = true, content::Document) =
    OpenPopupOperation(id, Int(x), Int(y), (Int(anchor_size[1]), Int(anchor_size[2])), Int(gap),
                       Int(width), Int(height), auto_dismiss, content)

# It carries its content and a position in the frame of the reader that holds
# it, and names no place in a document. So it passes up through a projection
# that puts its output where its input is, such as the view of a document in a
# pane, as it is; a container that places its child moves the position.
OperationModule.is_self_contained_operation(::OpenPopupOperation) = true

# Both corners of the box move, so a box in a zoomed pane has the size it is drawn
# at. The gap and the bounds of the window are in the pixels of the window.
function map_operation_position(operation::OpenPopupOperation, move)
    x1, y1 = move(operation.x, operation.y)
    x2, y2 = move(operation.x + operation.anchor_size[1], operation.y + operation.anchor_size[2])
    OpenPopupOperation(operation.id, round(Int, min(x1, x2)), round(Int, min(y1, y2)),
                       (round(Int, abs(x2 - x1)), round(Int, abs(y2 - y1))), operation.gap,
                       operation.width, operation.height, operation.auto_dismiss, operation.content)
end

"""
    CloseWindowOperation(id)

Request that the `WindowDocument` with the matching `id` be removed from the
screen. Intercepted by a window-manager projection, or applied by
`evaluate_operation` to the screen that the editor's document wraps, as an
`OpenWindowOperation` is; a close for an unknown id is silently ignored.
"""
struct CloseWindowOperation <: Operation
    id::Symbol
end

# It names its window by the id, so it passes up through every reader to the
# window manager, also through a projection that knows no window.
OperationModule.is_self_contained_operation(::CloseWindowOperation) = true

"""
    SwitchPopupOperation(replaced, operation)

`operation`, the open of a popup, applied only while the last popup that dismisses
itself was opened by one of the documents of `replaced` (the `opener` of its
window), compared by identity, and dropped otherwise. A name of a menu bar answers
a move of the pointer onto it with the open of its own menu, and `replaced` holds
the other names of the bar, so the menu follows the pointer along the bar while the
menu of one of them is open, and a move with no menu of the bar open opens nothing.

It holds the open as a `WrappingOperation`, so every reader on the way up moves the
place of the popup as it moves the place of a bare open. The window manager decides
it against the windows of its screen. An opener marks it with
`ReplaceViewStateOperation` around it, as it marks a bare open: a history reads the
outermost operation, and the window opens the popup bare.
"""
struct SwitchPopupOperation <: WrappingOperation
    replaced::Vector{Any}
    operation::Any
end

OperationModule.get_wrapped_operation(operation::SwitchPopupOperation) = operation.operation
OperationModule.rewrap_operation(operation::SwitchPopupOperation, inner) =
    SwitchPopupOperation(operation.replaced, inner)

"""
    RecordPopupOpenerOperation(opener, operation)

`operation`, the open of a popup, that names `opener`, the document of the part
that opens it. The window manager applies the open and keeps `opener` in the
`opener` of the window, and a Left or a Right that the content of the popup does
not answer then goes to that part by its path. A name of a menu bar names itself,
so the arrows move the open menu along the bar.

It holds the open as a `WrappingOperation`, so every reader on the way up moves the
place of the popup as it moves the place of a bare open. An opener marks it with
`ReplaceViewStateOperation` around it, as it marks a bare open: a history reads the
outermost operation, and the window opens the popup bare.
"""
struct RecordPopupOpenerOperation <: WrappingOperation
    opener::Any
    operation::Any
end

OperationModule.get_wrapped_operation(operation::RecordPopupOpenerOperation) = operation.operation
OperationModule.rewrap_operation(operation::RecordPopupOpenerOperation, inner) =
    RecordPopupOpenerOperation(operation.opener, inner)

"""
    ChangeScreenPointerShapeOperation(shape)

Give the pointer `shape`, one of `POINTER_SHAPES`, over every window of the
screen, or with `nothing` give the shape back to the regions that the windows
draw. A part answers it at the start of its drag with the shape of the drag, and
with `nothing` at its `DragEnd` and its `DragCancel`, so the pointer keeps the
shape of the drag wherever it goes.

A part marks it with `ReplaceViewStateOperation`, because it is no edit, and a
history does not record it. The window manager takes it on the way up and answers
a write of `pointer_shape` of its input screen instead; one that reaches the
editor applies to the screen that the editor's document wraps.
"""
struct ChangeScreenPointerShapeOperation <: Operation
    shape::Union{Symbol,Nothing}
end

OperationModule.is_self_contained_operation(::ChangeScreenPointerShapeOperation) = true

"""
    make_screen_pointer_shape_operation(shape) -> ReplaceViewStateOperation

The [`ChangeScreenPointerShapeOperation`](@ref) of `shape` marked as view state, as
a part answers it at the start and at the end of its drag.
"""
make_screen_pointer_shape_operation(shape::Union{Symbol,Nothing}) =
    ReplaceViewStateOperation(ChangeScreenPointerShapeOperation(shape))

"""
    ResizeWindowOperation(target, width, height)

Set the `width`/`height` cells of `target` (a `WindowDocument`) to a new pixel
size. Because those cells are the exact range that the printer gives the window's
content, writing them re-lays-out the content reactively — no re-projection. Carries the target document directly, so it bubbles up through
every reader layer unchanged and is applied by `evaluate_operation`.
"""
struct ResizeWindowOperation <: Operation
    target::Any
    width::Int
    height::Int
end

function evaluate_operation(editor, op::ResizeWindowOperation)
    op.target === nothing && return
    op.target.width = op.width
    op.target.height = op.height
end

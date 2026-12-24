# Fragment of `LayoutModule`.
#
# `CellVector → VerticalLayout` — a structural rewrap so a collection renders as a
# stack of independent graphics blocks rather than collapsing to one syntax tree.
#
# `CellVectorToVerticalLayout` relocates the collection's elements under the
# layout's `children` field **without transforming them** (the element subtrees are
# identical on both sides, just moved). Paired with `VerticalLayoutToGraphicsCanvas`
# in a `ChainingProjection`, the layout renderer then recurses each element
# through the surrounding `recursion` (the natural renderer), so every element is
# rendered in its *own* domain — prose as prose, JSON as JSON, a widget as a
# widget — instead of every element being forced through the to-syntax fabric.
# This is what lets a `CellVector` of mixed content (including `TextBlock`) render
# naturally; see the natural-projection plan.
#
# Because the rewrap does not recurse, the reference maps only relocate the head:
# `[i] + rest ↔ children[i] + rest`. The `rest` (the element subtree path) is
# unchanged and is mapped later by the layout renderer's own child IO maps.
# The gap between the blocks is the `collection_gap` of the `GraphicsTheme`: a
# value, or a cell that reads a scaled theme (`make_style_field`).
@projection UntrackedCell struct CellVectorToVerticalLayout
    horizontal_align::Symbol = :left
    gap::Int = get_theme_value(GraphicsTheme, :collection_gap)
end

function print_document(p::CellVectorToVerticalLayout, recursion, cv::CellVector,
                        ctx::PrinterContext)
    # Reuse the input's element cells (no transform here — the layout renderer
    # recurses them). The deferred-iomap trick wires the output selection and the
    # part under the pointer.
    iomap_cell = Cell(nothing)
    sel = Cell(@computation begin
        im = iomap_cell[]
        im === nothing && return nothing
        map_reference_forward(p, im, cv.selection)
    end)
    target = Cell(@computation map_mouse_target_forward(cv, path -> begin
        im = iomap_cell[]
        im === nothing ? nothing : map_reference_forward(p, im, path)
    end))
    out = VerticalLayout(CellVector(getfield(cv, :elements), Cell(nothing)),
                         Cell(p.horizontal_align), Cell(p.gap),
                         Cell(nothing), Cell(nothing), sel, target)
    iomap = SimpleIoMap(p, cv, out)
    iomap_cell[] = iomap
    iomap
end

# [i] + rest  →  children[i] + rest
function map_reference_forward(::CellVectorToVerticalLayout, iomap, reference)
    reference === nothing && return nothing
    reference isa EmptyReference && return EmptyReference()
    reference isa ConcreteReference || return nothing
    h = reference.head
    (h isa RangeReferenceStep && is_element_reference_step(h)) || return nothing
    ConcreteReference(FieldReferenceStep("children"),
        ConcreteReference(h, reference.tail))
end

# children[i] + rest  →  [i] + rest
function map_reference_backward(::CellVectorToVerticalLayout, iomap, reference)
    reference === nothing && return nothing
    reference isa EmptyReference && return EmptyReference()
    reference isa ConcreteReference || return nothing
    h = reference.head
    (h isa FieldReferenceStep && h.name == "children") || return nothing
    t = reference.tail
    t isa ConcreteReference || return nothing
    h2 = t.head
    (h2 isa RangeReferenceStep && is_element_reference_step(h2)) || return nothing
    ConcreteReference(h2, t.tail)
end

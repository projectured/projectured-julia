# The check of the paths of an output that a printer built by hand: each widget on a
# child step takes its paths from the widget that holds it, so no widget below the
# root keeps a selection cell with no computation. The check walks the output after
# the print, as a test may; no printer walks its output.

using ProjecturedKernel.CellModule: AbstractCell, is_computed_cell, unwrap_cell
using ProjecturedKernel.IoMapModule: IoMap
using ProjecturedKernel.OperationModule: child_reference_steps

using ProjecturedKernel.ProjectionModule: set_child_path_computations!
using ProjecturedPlatform.LayoutModule: VerticalLayout
using ProjecturedPlatform.WidgetModule: WidgetButton, WidgetCard, WidgetLabel

"""
    find_iomap_of_type(node, type; depth = 12) -> IoMap or nothing

The first IO map under `node`, an IO map or a cell of one, that is of type `type`
or whose projection is of type `type`, through the fields of each IO map down to
`depth` IO maps, or `nothing`. The search reads the cells of the fields of the IO
maps that it passes, so the bound keeps it from a lazy print that it would compute
far down.
"""
function find_iomap_of_type(node, type::Type, seen = IdDict{Any,Bool}(); depth::Integer = 12)
    node isa AbstractCell && return find_iomap_of_type(node[], type, seen; depth)
    node isa IoMap || return nothing
    depth <= 0 && return nothing
    haskey(seen, node) && return nothing
    seen[node] = true
    (node isa type || (hasfield(typeof(node), :projection) && getfield(node, :projection) isa type)) &&
        return node
    for field in fieldnames(typeof(node))
        value = getfield(node, field)
        value = value isa AbstractCell ? value[] : value
        for candidate in (value isa AbstractVector ? value : (value,))
            candidate isa Tuple && !isempty(candidate) && (candidate = last(candidate))
            candidate isa Document && continue
            found = find_iomap_of_type(candidate, type, seen; depth = depth - 1)
            found === nothing || return found
        end
    end
    nothing
end

# Whether the check counts `document`: a view, a `LayoutConstraint` or an
# `ObjectField`.
_is_wired_output_document(document) =
    document isa ProjecturedPlatform.ProjectionAlgebraModule.View ||
    document isa ProjecturedPlatform.LayoutModule.LayoutConstraint ||
    document isa ProjecturedPlatform.PrimitiveModule.ObjectField

# Whether the check goes into `document`: a widget, a layout, a `LayoutConstraint` and
# a list of children hold the widgets of an output. Another document, such as a
# content view, a text or a syntax tree, prints through its own projection and holds
# its own paths; a read of its cells would compute what no print needs.
_is_widget_holder(document) =
    document isa ProjecturedPlatform.WidgetModule.WidgetDocument ||
    document isa ProjecturedPlatform.LayoutModule.LayoutDocument ||
    document isa ProjecturedPlatform.LayoutModule.LayoutConstraint ||
    document isa CellVector

# Whether `step` reaches a value that its widget draws itself or that a tooltip shows
# apart: a style of a widget, an icon of an action, the note of a tooltip. These are
# views by type, but no printer prints them as a child, and they hold no caret.
_is_drawn_value_step(step) = step isa AFieldReferenceStep && step.name in ("style", "icon", "tooltip")

"""
    collect_unwired_output_documents(root; inside = _is_widget_holder) -> Vector{Pair{String,Any}}

Each view below `root` (a widget, a layout or a content view), each
`LayoutConstraint` and each `ObjectField`, reached by the steps of
`child_reference_steps`, whose `selection` is a cell with no computation: the steps
that reach it, as a text, and the document. These are the documents that route a
key by their selection or draw it; an `ObjectField` holds the caret of a field.

A document in the field `style`, `icon` or `tooltip` is a value that its widget
draws itself or that a tooltip shows apart, so the check neither counts it nor goes
into it. A list document between a container and its children holds no paths,
because no printer prints it as a node, and a value document such as a `Point2D`
holds no caret, so the check goes through them and does not count them.
`inside(document)` says whether the check goes into a document: by default a widget,
a layout, a `LayoutConstraint` or a list of children, which hold the widgets of the
output. Another document, such as a content view, a text or a syntax tree, prints
through its own projection and holds its own paths, so the check does not go into
it.
"""
function collect_unwired_output_documents(root; inside = _is_widget_holder)
    found = Pair{String,Any}[]
    seen = Base.IdSet{Any}()
    function visit(node, place::String)
        node in seen && return nothing
        push!(seen, node)
        for (step, child) in child_reference_steps(node)
            child = unwrap_cell(child)
            (child isa Document && hasfield(typeof(child), :selection) &&
             getfield(child, :selection) isa AbstractCell) || continue
            _is_drawn_value_step(step) && continue
            at = string(place, step)
            _is_wired_output_document(child) &&
                !is_computed_cell(getfield(child, :selection)) && push!(found, at => child)
            inside(child) && visit(child, at)
        end
        nothing
    end
    visit(root, "")
    found
end

function test_output_path_check()
@testset "the check of the paths of a built output finds each widget with no paths" begin
    label = WidgetLabel("a")
    button = WidgetButton("b")
    column = VerticalLayout(Any[label, button])
    card = WidgetCard(; content = column)
    found = [last(entry) for entry in collect_unwired_output_documents(card)]
    @test length(found) == 3 && all(any(f -> f === d, found) for d in (column, label, button))
    set_child_path_computations!(column, card, FieldReferenceStep("content"))
    for (i, child) in enumerate((label, button))
        set_child_path_computations!(child, column, FieldReferenceStep("children"), ElementReferenceStep(i))
    end
    @test isempty(collect_unwired_output_documents(card))
    # A path of the card reaches the label below the steps of its place.
    getfield(card, :selection)[] = extend_reference(EmptyReference(), FieldReferenceStep("content"),
        FieldReferenceStep("children"), ElementReferenceStep(1), FieldReferenceStep("content"))
    @test getfield(label, :selection)[] == extend_reference(EmptyReference(), FieldReferenceStep("content"))
    @test getfield(button, :selection)[] === nothing
end
end

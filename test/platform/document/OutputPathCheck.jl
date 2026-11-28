# The check of the paths of an output that a printer built by hand: each widget on a
# child step takes its paths from the widget that holds it, so no widget below the
# root keeps a selection cell with no computation. The check walks the output after
# the print, as a test may; no printer walks its output.

using ProjecturedKernel.CellModule: AbstractCell, is_computed_cell, unwrap_cell
using ProjecturedKernel.IoMapModule: IoMap
using ProjecturedKernel.OperationModule: child_reference_steps

"""
    find_iomap_of_type(node, type) -> IoMap or nothing

The first IO map under `node`, an IO map or a cell of one, that is of type `type`
or whose projection is of type `type`, through the fields of each IO map, or
`nothing`.
"""
function find_iomap_of_type(node, type::Type, seen = IdDict{Any,Bool}())
    node isa AbstractCell && return find_iomap_of_type(node[], type, seen)
    node isa IoMap || return nothing
    haskey(seen, node) && return nothing
    seen[node] = true
    (node isa type || (hasfield(typeof(node), :projection) && getfield(node, :projection) isa type)) &&
        return node
    for field in fieldnames(typeof(node))
        value = getfield(node, field)
        value = value isa AbstractCell ? value[] : value
        for candidate in (value isa AbstractVector ? value : (value,))
            candidate isa Tuple && !isempty(candidate) && (candidate = last(candidate))
            found = find_iomap_of_type(candidate, type, seen)
            found === nothing || return found
        end
    end
    nothing
end

"""
    collect_unwired_output_documents(root; inside = document -> true) -> Vector{Pair{String,Any}}

Each view below `root` (a widget, a layout or a content view) and each
`LayoutConstraint`, reached by the steps of `child_reference_steps`, whose
`selection` is a cell with no computation: the steps that reach it, as a text, and
the document. These are the documents that route a key by their selection or draw
it. A list document between a container and its children holds no paths, because
no printer prints it as a node, and a value document such as a `Point2D` holds no
caret, so the check goes through them and does not count them. `inside(document)`
says whether the check goes into a document: a printer that holds a document whose
paths are its own stops there.
"""
function collect_unwired_output_documents(root; inside = document -> true)
    found = Pair{String,Any}[]
    seen = Base.IdSet{Any}()
    function visit(node, place::String)
        node in seen && return nothing
        push!(seen, node)
        for (step, child) in child_reference_steps(node)
            child = unwrap_cell(child)
            (child isa Document && hasfield(typeof(child), :selection) &&
             getfield(child, :selection) isa AbstractCell) || continue
            at = string(place, step)
            (child isa ProjecturedPlatform.ProjectionAlgebraModule.View ||
             child isa ProjecturedPlatform.LayoutModule.LayoutConstraint) &&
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
    # The walk wires the same widgets.
    walked = WidgetCard(; content = VerticalLayout(Any[WidgetLabel("c")]))
    set_output_tree_path_computations!(walked)
    @test isempty(collect_unwired_output_documents(walked))
end
end

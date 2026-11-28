# Fragment of `ProjectionModule` — the kinds of path of an output document: the
# selection and the part under the pointer, each the forward image of the same kind
# of path of the input.

"""
    make_output_path_cells(input, map_forward; dormant = true, context = nothing) -> NamedTuple

The cells of every kind of path of the output document that a printer makes from
`input`, as keyword arguments for the constructor of the output: `selection` and
`mouse_target`. Each cell holds the forward image of the same kind of path of
`input`, through `map_forward(path)`, which answers the path in the output or
`nothing`. The selection carries a dormant selection as one
(`map_selection_forward`); with `dormant = false` it maps only a live one, for an
output that routes keys by its selection. The part under the pointer maps as it is.

`context` is the printer context of the print. With it, the selection of the output
is live only when the place of the print is on the path of the live selection
(`is_live_place`): a document that is at two places shows its selection as live at
one of them. With `nothing`, the stored state of `input` decides alone.

Use it wherever a printer wires the selection of its output: the one forward map of
the place then wires every kind of path, and a later kind needs no code there.
`map_forward` must map the path it gets, and not read the selection of `input`.

# Example

    iomap_cell = Cell(nothing)
    paths = make_output_path_cells(leaf, path -> begin
        iomap = iomap_cell[]
        iomap === nothing ? nothing : map_reference_forward(p, iomap, path)
    end)
    output = TextBlock(elements; paths...)
"""
make_output_path_cells(input, map_forward; dormant::Bool = true, context = nothing) =
    map(compute -> Cell(@computation(compute())),
        _get_output_path_computations(input, map_forward, dormant, context))

"""
    set_output_path_computations!(output, input, map_forward; dormant = true, context = nothing) -> output

Set the computation of every path cell of `output`, which a printer built already,
as [`make_output_path_cells`](@ref) makes them: each holds the forward image of the
same kind of path of `input` through `map_forward`. A field that `output` does not
have is left out. `context` is the printer context of the print, as for
`make_output_path_cells`.
"""
function set_output_path_computations!(output, input, map_forward; dormant::Bool = true, context = nothing)
    for (name, compute) in pairs(_get_output_path_computations(input, map_forward, dormant, context))
        hasfield(typeof(output), name) && set_cell_computation!(getfield(output, name), compute)
    end
    output
end

"""
    set_child_path_computations!(child, parent, steps...) -> child

Set the computation of every path cell of `child`, a document that a printer puts
into `parent` at the place that `steps` name from `parent`: each holds the part of
the same kind of path of `parent` below `steps`, or `nothing` when that path does
not go through them. A printer that adds a widget wires it so, where it makes it.
A key is routed by the selection, and every container between the root of the
output and the part that holds the caret must carry the path, or the key stops at
the first that does not. The wiring reads no cell. A range step names a place by
its start and its stop, whatever the direction of a selected range.

# Example

    body = VerticalLayout(rows)
    card = WidgetCard(; content = body)
    set_child_path_computations!(body, card, FieldReferenceStep("content"))
"""
set_child_path_computations!(child, parent, steps::ReferenceStep...) =
    set_output_path_computations!(child, parent, path -> _find_path_below(path, steps))

"""
    set_children_path_computations!(children, parent, field) -> children

Set the paths of each document of `children`, the list that a printer puts into the
field `field` of `parent`, as [`set_child_path_computations!`](@ref) sets them: the
document at index `i` takes the part of the paths of `parent` below `field` and
`[i]`, the place where a layout prints it. A list holds no document of its own
there: no printer prints the list as a node.
"""
function set_children_path_computations!(children, parent, field::ReferenceStep)
    for (index, child) in enumerate(children)
        set_child_path_computations!(child, parent, field, ElementReferenceStep(index))
    end
    children
end

# The part of `path` below `steps`, with the types that it holds, or `nothing` when
# `path` does not go through `steps`.
function _find_path_below(path, steps)
    for step in steps
        (path isa ConcreteReference && _is_same_place(path.head, step)) || return nothing
        path = path.tail
    end
    path
end

_is_same_place(a::ARangeReferenceStep, b::ARangeReferenceStep) = a.start == b.start && a.stop == b.stop
_is_same_place(a, b) = a == b

# One computation for each kind of path of an output document, by field name.
_get_output_path_computations(input, map_forward, dormant::Bool, context) =
    (selection = dormant ? () -> map_selection_forward(input, map_forward; live = is_live_place(context)) :
                           () -> ((is_live_selection(input) && is_live_place(context)) ?
                                  map_selection_forward(input, map_forward) : nothing),
     mouse_target = () -> map_mouse_target_forward(input, map_forward))

"""
    map_mouse_target_forward(input, map_forward) -> Reference or nothing

The forward image of the part under the pointer of `input` through `map_forward`,
or `nothing` when `input` holds none or has no such field. A printer whose
selection cell is its own wires the mouse target with it:

    mouse_target = Cell(@computation(map_mouse_target_forward(input, map_forward)))
"""
function map_mouse_target_forward(input, map_forward)
    hasfield(typeof(input), :mouse_target) || return nothing
    path = getfield(input, :mouse_target)[]
    path === nothing ? nothing : map_forward(path)
end

"""
    set_output_tree_path_computations!(root) -> root

Set the path cells of each document below `root`, an output that a printer built:
each child holds the part of each kind of path of its parent below the step that
reaches it, as [`set_output_path_computations!`](@ref) makes them. A key is routed
by the selection, and every container between the root of the output and the part
that holds the caret must carry the path, or the key stops at the first that does
not. Wire the paths of `root` itself first, with `set_output_path_computations!`.
"""
function set_output_tree_path_computations!(root)
    _set_child_path_computations!(root, Base.IdSet{Any}())
    root
end

function _set_child_path_computations!(node, seen::Base.IdSet{Any})
    node in seen && return nothing
    push!(seen, node)
    for (step, child) in child_reference_steps(node)
        child = unwrap_cell(child)
        (child isa Document && hasfield(typeof(child), :selection) &&
         getfield(child, :selection) isa Cell) || continue
        set_output_path_computations!(child, node, path -> _get_path_below(path, step))
        _set_child_path_computations!(child, seen)
    end
    nothing
end

# The part of `path` below its first step when that step is `step`, or `nothing`.
_get_path_below(path, step) =
    (path isa ConcreteReference && path.head == step) ? path.tail : nothing

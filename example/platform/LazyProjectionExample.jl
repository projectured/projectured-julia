using ProjecturedKernel.ClockModule: get_reactive_clock_time
using ProjecturedKernel.EditorModule: EditorParts, add_editor_part!, get_editor_part
import ProjecturedKernel.EditorModule: wrap_editor!, get_wrapper_layers, is_wrapper_default
using ProjecturedPlatform.CollectionModule: ListNode, count_computed_nodes
using ProjecturedPlatform.LayoutModule: Content, Fill, GridLayout
using ProjecturedPlatform.PaneModule: find_pane, focus_pane!, open_pane!
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, NestingProjection,
    RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: CollectionToSyntax, PrimitiveNumberToSyntaxLeaf,
    SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics
using ProjecturedPlatform.WidgetModule: WidgetLabel, WidgetScrollPane

function make_lazy_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        NestingProjection(CollectionToSyntax(), PrimitiveNumberToSyntaxLeaf()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

function make_lazy_bidirectional_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        NestingProjection(CollectionToSyntax(), PrimitiveNumberToSyntaxLeaf()),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end

"""
    make_lazy_list_view(list, title; clock) -> GridLayout

A lazy list in a scroll pane, under a label that says how many of its links exist:
"<title>, computed: N". The label counts with `count_computed_nodes`, which
computes no link, and it counts again on each tick of `clock`, so it follows what
the scroll pane reads. The layout fills its place, and the scroll pane takes the
height under the label.

# Example

    view = make_lazy_list_view(sieve(integers_from(2)), "Primes"; clock = editor.clock)
"""
make_lazy_list_view(list::ListNode, title::AbstractString; clock) =
    GridLayout(Any[
        WidgetLabel(() -> (get_reactive_clock_time(clock);
                           string(title, ", computed: ", count_computed_nodes(list)))),
        WidgetScrollPane(list)], 1;
        vertical_gap = 6, column_policy = Fill, row_policies = Any[Content, Fill])

"""
    show_lazy_list!(editor, list, title; below = nothing) -> ReferencedDocument

Opens `list` in a pane of its own, in the view of `make_lazy_list_view`, and gives
the focus back to the evaluator, so the next form can be typed.

The pane opens under the pane whose title is `below`. Left out, the lists fill the
window in the order that they are shown: the first opens to the right of the
evaluator, the second under the first, the third under the evaluator, and each
later one under the list before it.

# Example

    show_lazy_list!(editor, primes, "Primes")      # to the right of the evaluator
    show_lazy_list!(editor, sevens, "Sevens")      # under "Primes"
"""
function show_lazy_list!(editor, list::ListNode, title::AbstractString; below = nothing)
    view = make_lazy_list_view(list, title; clock = editor.clock)
    titles = get_editor_part(editor, LazyListTitles).titles
    shown = filter(t -> find_pane(t; editor) !== nothing, titles)
    anchor, side = below !== nothing ? (below, :below) :
                   length(shown) == 0 ? ("Evaluator", :right) :
                   length(shown) == 1 ? (shown[1], :below) :
                   length(shown) == 2 ? ("Evaluator", :below) : (shown[end], :below)
    pane = open_pane!(view; title = title, target = find_pane(anchor; editor), side = side, editor)
    copy!(titles, push!(shown, title))
    # The new split moved the evaluator, so it is found again by its title.
    evaluator = find_pane("Evaluator"; editor)
    evaluator === nothing || focus_pane!(evaluator; editor)
    pane
end

# The titles of the lists that `show_lazy_list!` opened in an editor, in the order
# that they were opened: a part of the editor, which the wrapper `lazy_lists`
# makes. `show_lazy_list!` is code that a person types, so it has only the editor.
struct LazyListTitles
    titles::Vector{String}
end

LazyListTitles() = LazyListTitles(String[])

# The wrapper of `build_editor` that gives the editor the titles of
# `show_lazy_list!`. It is on by default while this package is loaded.
function wrap_editor!(::Val{:lazy_lists}, layer::Symbol, argument, parts::EditorParts)
    add_editor_part!(parts, LazyListTitles())
    parts
end

get_wrapper_layers(::Val{:lazy_lists}) = (:screen => 20,)
is_wrapper_default(::Val{:lazy_lists}) = true

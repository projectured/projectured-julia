using ProjecturedKernel.EditorModule: EditorParts, add_editor_part!, get_editor_part
import ProjecturedKernel.EditorModule: wrap_editor!, get_wrapper_layers, is_wrapper_default
using ProjecturedPlatform.PaneModule: PaneSplit, find_pane, focus_pane!, get_pane_groups,
    get_pane_parent, get_pane_tab_title_string, get_window_tree, open_pane!

"""
    show_beside!(editor, document, title; side = :right, share = 0.6) -> ReferencedDocument

Opens `document` in a pane beside the evaluator, and gives the focus back to the
evaluator, so the next form can be typed. The first document opens on the `side`
of the evaluator that is named (`:right`, `:left`, `:above` or `:below`) and takes
the `share` of the width or of the height; each later one opens as a tab in the
group of the one before it, so it has the same place.

# Example

    show_beside!(editor, DataFrameView(df), "Products"; side = :above)
"""
function show_beside!(editor, document, title::AbstractString; side::Symbol = :right,
                      share::Real = 0.6)
    titles = get_editor_part(editor, BesideTitles).titles
    shown = filter(t -> find_pane(t; editor) !== nothing, titles)
    pane = if isempty(shown)
        opened = open_pane!(document; title = title,
                            target = find_pane("Evaluator"; editor), side = side, editor)
        _give_share!(editor, title, share)
        opened
    else
        open_pane!(document; title = title, target = find_pane(shown[end]; editor), editor)
    end
    copy!(titles, push!(shown, title))
    # The new split moved the evaluator, so it is found again by its title.
    evaluator = find_pane("Evaluator"; editor)
    evaluator === nothing || focus_pane!(evaluator; editor)
    pane
end

# Gives the group of the tab `title` the share `share` of the split that holds it,
# and the other group the rest.
function _give_share!(editor, title::AbstractString, share::Real)
    tree = get_window_tree(; editor)
    group = only(g for g in get_pane_groups(tree)
                 if any(tab -> get_pane_tab_title_string(tab) == title, g.tabs))
    split, index = get_pane_parent(tree, group)
    split isa PaneSplit && length(split.elements) == 2 || return nothing
    split.weights = index == 2 ? [1 - share, share] : [share, 1 - share]
    nothing
end

# The titles of the documents that `show_beside!` opened in an editor, in the order
# that they were opened: a part of the editor, which the wrapper `show_beside`
# makes. `show_beside!` is code that a person types, so it has only the editor.
struct BesideTitles
    titles::Vector{String}
end

BesideTitles() = BesideTitles(String[])

# The wrapper of `build_editor` that gives the editor the titles of `show_beside!`.
# It is on by default while this package is loaded.
function wrap_editor!(::Val{:show_beside}, layer::Symbol, argument, parts::EditorParts)
    add_editor_part!(parts, BesideTitles())
    parts
end

get_wrapper_layers(::Val{:show_beside}) = (:screen => 20,)
is_wrapper_default(::Val{:show_beside}) = true

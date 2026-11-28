# Fragment of `MermaidModule` — the path of a statement in a diagram, as the steps
# from the diagram to it, which the IO map of a drawing keeps for each part that it
# draws: a click on the part maps back to the statement, and a selection of the
# statement maps on to the part.

# The steps of the `index`-th element of the collection `field` below `prefix`.
_extend_mermaid_path(prefix::Vector{ReferenceStep}, field::AbstractString, index::Integer) =
    ReferenceStep[prefix..., FieldReferenceStep(field), ElementReferenceStep(index)]

# Call `visit(statement, path)` for each statement of `statements` below `prefix`,
# and for each statement inside a frame and a subgraph, in the order of the text.
function _visit_mermaid_statements(visit, statements, prefix::Vector{ReferenceStep} = ReferenceStep[])
    for (index, statement) in enumerate(statements)
        path = _extend_mermaid_path(prefix, "statements", index)
        visit(statement, path)
        if statement isa MermaidFrame
            for (section_index, section) in enumerate(statement.sections)
                _visit_mermaid_statements(visit, section.statements,
                                          _extend_mermaid_path(path, "sections", section_index))
            end
        elseif statement isa MermaidSubgraph
            _visit_mermaid_statements(visit, statement.statements, path)
        end
    end
end

# The typed reference of `path` in `document`, with `rest` after it.
_make_mermaid_reference(document, path::Vector{ReferenceStep}, rest = EmptyReference()) =
    concat_references(annotate_reference_types(document, Reference(path...)), rest)

# The steps of `steps` after `path`, or `nothing` when `path` does not start them.
function _find_mermaid_path_rest(path::Vector{ReferenceStep}, steps::Vector{ReferenceStep})
    length(path) <= length(steps) || return nothing
    for (index, step) in enumerate(path)
        step == steps[index] || return nothing
    end
    steps[(length(path) + 1):end]
end

# The steps of a reference into a diagram, without the types of its nodes.
_get_mermaid_reference_steps(reference) = get_reference_steps(strip_reference_types(reference))

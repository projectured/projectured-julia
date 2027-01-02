# Reads the statements of a source file with their comments. The parser of Julia gives a tree with the place of each part of the text.

"A part of a source text, with its parts."
const SourceNode = JuliaSyntax.SyntaxNode

get_parts(node::SourceNode) = something(JuliaSyntax.children(node), SourceNode[])
is_leaf(node::SourceNode) = isempty(get_parts(node))

parse_source(text::String) = JuliaSyntax.parseall(SourceNode, text; ignore_warnings = true)

"""
A statement of a source file outside of a function. `comment` has the comments before it, and `behind` the comment in the line of its
end. A macro of the program can make many definitions of one statement. `carrier` is the one that gets the comments and the docstring.
"""
mutable struct SourcePart
    const node::SourceNode
    const lines::UnitRange{Int}
    comment::String
    behind::String
    carrier::Union{Definition, Nothing}
end

"The statements of a source file that can make a definition, in the order of the file. `lost_count` counts the comments that belong to another statement, such as an `export`."
struct SourceFile
    parts::Vector{SourcePart}
    lost_count::Int
end

is_definition_node(node::SourceNode) = kind(node) in KSet"function struct const abstract primitive macrocall = global" ||
    kind(node) == K"doc" && is_definition_node(last(get_parts(node)))

"Whether `node` is an `@static if`. Its branches hold definitions."
is_static_branch(node::SourceNode) = kind(node) == K"macrocall" && get_text(get_parts(node)[1]) == "@static" && kind(last(get_parts(node))) == K"if"

"""
Read the statements of the file `path` with their comments. A comment that stands directly above a definition belongs to it, and so
does a comment with an empty line behind it, because it says something about the code below. A comment directly above another
statement, such as an `export`, belongs to a statement that the program in Giulia does not have.
"""
function read_source_file(path::String)
    text = replace(read(path, String), "\r\n" => "\n")     # Julia reads the line end of Windows in a text as `\n` too
    bytes = codeunits(text)
    parts = SourcePart[]; groups = String[]; lost_count = 0
    place = 1; is_attached = false                        # whether the last group stands directly above the code at `place`
    function read_gap!(stop::Int)
        gap = String(bytes[place:stop-1])
        is_attached = false; line_count = 0; is_same_line = place > 1 && !isempty(parts) && get_last(last(parts).node) == place - 1
        for token in JuliaSyntax.tokenize(gap)
            piece = String(codeunits(gap)[token.range])
            if kind(token) == K"Comment"
                if is_same_line
                    last(parts).behind = piece
                elseif is_attached
                    groups[end] = string(groups[end], "\n", piece)
                else
                    push!(groups, piece); is_attached = true
                end
                line_count = 0
            elseif kind(token) == K"NewlineWs"
                line_count += count(==('\n'), piece)
                line_count > 1 && (is_attached = false)
                is_same_line = false
            end
        end
    end
    function visit(node)
        if kind(node) in KSet"toplevel module block if elseif else" || is_static_branch(node)
            foreach(visit, get_parts(node))
            return nothing
        end
        (is_leaf(node) || kind(node) == K"macro_name") && return nothing      # the name of a module, or a condition
        read_gap!(get_first(node))
        if kind(node) == K"doc" && kind(last(get_parts(node))) == K"module"    # the program in Giulia has no module that keeps the docstring
            lost_count += count(==('\n'), get_text(first(get_parts(node)))) + 1
            is_attached && (lost_count += count(==('\n'), pop!(groups)) + 1)
            place = get_first(last(get_parts(node)))
            return visit(last(get_parts(node)))
        end
        if is_definition_node(node)
            comment = join((string(group, "\n") for group in groups), "\n")
            isempty(groups) || is_attached || (comment = string(comment, "\n"))
            first_line = JuliaSyntax.source_location(node)[1]
            push!(parts, SourcePart(node, first_line:first_line+count(==('\n'), get_text(node)), comment, "", nothing))
            empty!(groups)
        elseif is_attached
            lost_count += count(==('\n'), pop!(groups)) + 1
        end
        place = get_last(node) + 1
        return nothing
    end
    visit(parse_source(text))
    read_gap!(length(bytes) + 1)
    return SourceFile(parts, lost_count + sum(group -> count(==('\n'), group) + 1, groups; init = 0))
end

"The first byte of a node. The parser counts the space in front of some nodes to them. The comments at the start of a block belong to the block."
function get_first(node::SourceNode)
    place = first(byte_range(node))
    kind(node) == K"block" && return place
    text = codeunits(node.source.code)
    while place < get_last(node) && text[place] in b" \t\r\n"; place += 1; end
    return place
end
get_last(node::SourceNode) = last(byte_range(node))

"The text of a node."
get_text(node::SourceNode) = String(codeunits(node.source.code)[get_first(node):get_last(node)])

"""
What the source gave for the text of a definition. `state` is one of these:

- `:source`: the text is that of the source.
- `:joined`: the text is that of the source around the parts that the converter changed.
- `:converted`: the text is that of the converter, because the two have no common shape.
- `:refused`: the same, because Giulia refused the text with the form of the source.
- `:stopped`: the method has a body that only stops, because Giulia has no form for its code yet.
- `:added`: the converter made the definition, or a person wrote it for Giulia.

`changes` says what a joined text has in another form than the source.
"""
struct SourceResult
    text::String
    state::Symbol
    changes::Vector{String}
end

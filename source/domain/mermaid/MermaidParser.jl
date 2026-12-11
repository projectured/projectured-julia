# Fragment of `MermaidModule` — `parse_mermaid`, the reader of the text of a
# diagram.
#
# The first line names the kind of the diagram, and each other line that is not
# blank is one statement. The reader reads the statements that the measured
# diagrams use, and no other: a line that it does not read makes the parse fail
# with an error that names the line, so a fence of such a text stays text.
#
# - `sequenceDiagram`: `participant`, the eight arrows of a message, `Note`, and
#   the frames `alt`, `opt`, `loop`, `par`, `critical` and `break` with their
#   sections `else`, `and` and `option`, up to `end`.
# - `flowchart` and a direction: a node with `[]`, `()` or `{}`, a chain of nodes
#   and links, a link text as `|text|` or between the two halves of the link, and
#   `subgraph` up to `end`.
# - `stateDiagram-v2`: a transition, `state "text" as name`, and `note left of`
#   and `note right of`.
# - `pie`: `showData`, `title` and the slices.
#
# A text in quotes is read as it stands, and `<br/>`, `<br>` or `<br />` in a
# text is a line break.

"""
    parse_mermaid(text) -> MermaidDocument

Read the text of a Mermaid diagram: a `MermaidSequenceDiagram`, a
`MermaidFlowchart`, a `MermaidStateDiagram` or a `MermaidPieChart`, as its first
line says. Raises an error that names the line for a statement that the reader
does not read.
"""
function parse_mermaid(text::AbstractString)
    lines = _get_mermaid_lines(text)
    isempty(lines) && error("Mermaid: the text holds no diagram")
    number, header = first(lines)
    statements = lines[2:end]
    header == "sequenceDiagram" && return _parse_mermaid_sequence_diagram(statements)
    header == "stateDiagram-v2" && return _parse_mermaid_state_diagram(statements)
    found = match(r"^flowchart\s+(TD|TB|BT|LR|RL)$", header)
    found === nothing || return _parse_mermaid_flowchart(statements, _MERMAID_DIRECTIONS[found[1]])
    found = match(r"^pie(\s+showData)?(?:\s+title\s+(.*))?$", header)
    found === nothing || return _parse_mermaid_pie_chart(statements; show_data = found[1] !== nothing,
                                                         title = something(found[2], ""))
    _fail_mermaid_line(number, header, "names no kind of diagram")
end

# The lines of `text` that hold a statement, each with its number from 1, without
# the space around it.
function _get_mermaid_lines(text::AbstractString)
    lines = Tuple{Int,String}[]
    for (number, line) in enumerate(split(text, '\n'))
        stripped = strip(line)
        isempty(stripped) || push!(lines, (number, String(stripped)))
    end
    lines
end

_fail_mermaid_line(number, line, reason) = error("Mermaid: line $number, `$line`, $reason")

# The words of a direction, and the direction that each names.
const _MERMAID_DIRECTIONS = ImmutableTable("TD" => :tb, "TB" => :tb, "BT" => :bt, "LR" => :lr, "RL" => :rl)

# A text of the diagram as the tree holds it: each `<br/>` a line break.
_read_mermaid_text(text::AbstractString) = replace(String(text), r"<br\s*/?>"i => "\n")

# ── The sequence diagram ─────────────────────────────────────────────────

# The arrows of a message, the longest first so that a prefix does not match,
# each with its line and its head.
const _MERMAID_MESSAGE_ARROWS = (("-->>", :dashed, :filled), ("->>", :solid, :filled),
                                 ("--x", :dashed, :cross), ("-x", :solid, :cross),
                                 ("--)", :dashed, :open), ("-)", :solid, :open),
                                 ("-->", :dashed, :none), ("->", :solid, :none))

const _MERMAID_MESSAGE_PATTERN =
    r"^(\w+)\s*(-->>|->>|--x|-x|--\)|-\)|-->|->)\s*(\w+)\s*:\s*(.*)$"

const _MERMAID_NOTE_PATTERN = r"^[Nn]ote\s+(over|left of|right of)\s+(\w+)(?:\s*,\s*(\w+))?\s*:\s*(.*)$"

# The kinds of a frame, and the keyword of a section after the first in each.
const _MERMAID_FRAME_KINDS = (:alt, :opt, :loop, :par, :critical, :break)
const _MERMAID_SECTION_KEYWORDS = ImmutableTable(:alt => "else", :par => "and", :critical => "option")

function _parse_mermaid_sequence_diagram(lines)
    root = Any[]
    # The open frames, the innermost last: the kind, and the text and the
    # statements of each section.
    frames = Tuple{Symbol,Vector{Tuple{String,Vector{Any}}}}[]
    statements() = isempty(frames) ? root : frames[end][2][end][2]
    for (number, line) in lines
        found = match(_MERMAID_MESSAGE_PATTERN, line)
        if found !== nothing
            _, style, head = _MERMAID_MESSAGE_ARROWS[findfirst(a -> a[1] == found[2], _MERMAID_MESSAGE_ARROWS)]
            push!(statements(), MermaidMessage(String(found[1]), String(found[3]),
                                               _read_mermaid_text(found[4]), style, head))
            continue
        end
        found = match(_MERMAID_NOTE_PATTERN, line)
        if found !== nothing
            placement = found[1] == "over" ? :over : found[1] == "left of" ? :left : :right
            participants = found[3] === nothing ? [String(found[2])] : [String(found[2]), String(found[3])]
            placement !== :over && length(participants) == 2 &&
                _fail_mermaid_line(number, line, "puts a note beside two participants")
            push!(statements(), MermaidNote(placement, participants, _read_mermaid_text(found[4])))
            continue
        end
        found = match(r"^participant\s+(\w+)(?:\s+as\s+(.+))?$", line)
        if found !== nothing
            push!(statements(), MermaidParticipant(String(found[1]), _read_mermaid_text(something(found[2], ""))))
            continue
        end
        found = match(r"^(\w+)(?:\s+(.*))?$", line)
        keyword = found === nothing ? "" : String(found[1])
        text = found === nothing ? "" : _read_mermaid_text(something(found[2], ""))
        if Symbol(keyword) in _MERMAID_FRAME_KINDS
            push!(frames, (Symbol(keyword), [(text, Any[])]))
        elseif keyword in values(_MERMAID_SECTION_KEYWORDS)
            (isempty(frames) || get(_MERMAID_SECTION_KEYWORDS, first(last(frames)), nothing) != keyword) &&
                _fail_mermaid_line(number, line, "starts a section outside a frame that has it")
            push!(frames[end][2], (text, Any[]))
        elseif keyword == "end" && isempty(text)
            isempty(frames) && _fail_mermaid_line(number, line, "ends no frame")
            kind, sections = pop!(frames)
            push!(statements(), MermaidFrame(kind, Any[MermaidFrameSection(section_text, section_statements)
                                                       for (section_text, section_statements) in sections]))
        else
            _fail_mermaid_line(number, line, "is no statement of a sequence diagram")
        end
    end
    isempty(frames) || error("Mermaid: a frame `$(first(last(frames)))` has no `end`")
    MermaidSequenceDiagram(root)
end

# ── The flowchart ────────────────────────────────────────────────────────

# The shapes of a node, by the bracket that opens it, with the bracket that
# closes it.
const _MERMAID_NODE_BRACKETS = ImmutableTable('[' => (']', :rectangle), '(' => (')', :round), '{' => ('}', :diamond))

# The links, the longest first, each with its line and its heads.
const _MERMAID_LINKS = (("<-.->", :dotted, :both), ("<-->", :solid, :both), ("<==>", :thick, :both),
                        ("-.->", :dotted, :target), ("-->", :solid, :target), ("==>", :thick, :target),
                        ("-.-", :dotted, :none), ("---", :solid, :none), ("===", :thick, :none))

# A link with its text between its two halves: the opening half, and the closing
# halves that it takes.
const _MERMAID_TEXT_LINKS = (("-.", ((".->", :target), (".-", :none)), :dotted),
                             ("--", (("-->", :target), ("---", :none)), :solid),
                             ("==", (("==>", :target), ("===", :none)), :thick))

function _parse_mermaid_flowchart(lines, direction::Symbol)
    root = Any[]
    # The open subgraphs, the innermost last: the name, the text and the statements.
    groups = Tuple{String,String,Vector{Any}}[]
    statements() = isempty(groups) ? root : last(last(groups))
    for (number, line) in lines
        found = match(r"^subgraph\s+(\w+)(.*)$", line)
        if found !== nothing
            rest = strip(found[2])
            text = isempty(rest) ? "" : _read_mermaid_bracket_text(rest, '[', ']')
            text === nothing &&
                _fail_mermaid_line(number, line, "gives a subgraph a title that the reader does not read")
            push!(groups, (String(found[1]), text, Any[]))
        elseif line == "end"
            isempty(groups) && _fail_mermaid_line(number, line, "ends no subgraph")
            name, text, group_statements = pop!(groups)
            push!(statements(), MermaidSubgraph(name, text, group_statements))
        else
            statement = _parse_mermaid_flowchart_statement(line)
            statement === nothing && _fail_mermaid_line(number, line, "is no statement of a flowchart")
            push!(statements(), statement)
        end
    end
    isempty(groups) || error("Mermaid: a subgraph `$(first(last(groups)))` has no `end`")
    MermaidFlowchart(direction, root)
end

# The text in `text`, which is all of `open`, a text and `close`, with the text in
# quotes or without, or `nothing`.
function _read_mermaid_bracket_text(text::AbstractString, open::Char, close::Char)
    (startswith(text, open) && endswith(text, close) && length(text) >= 2) || return nothing
    inner = text[nextind(text, 1):prevind(text, lastindex(text))]
    _read_mermaid_quotable_text(inner)
end

# A text that may stand in quotes, with space around it, or `nothing` for a quote
# that does not close or a bracket in a text without quotes.
function _read_mermaid_quotable_text(text::AbstractString)
    text = strip(text)
    if startswith(text, '"')
        (length(text) >= 2 && endswith(text, '"')) || return nothing
        inner = text[nextind(text, 1):prevind(text, lastindex(text))]
        occursin('"', inner) && return nothing
        return _read_mermaid_text(inner)
    end
    occursin(r"[\"\[\](){}|]", text) && return nothing
    _read_mermaid_text(text)
end

# A cursor over the characters of one line of a flowchart.
mutable struct _MermaidCursor
    text::String
    index::Int
end

_is_mermaid_cursor_done(cursor::_MermaidCursor) = cursor.index > ncodeunits(cursor.text)

_get_mermaid_cursor_rest(cursor::_MermaidCursor) = SubString(cursor.text, cursor.index)

function _skip_mermaid_space!(cursor::_MermaidCursor)
    while !_is_mermaid_cursor_done(cursor) && isspace(cursor.text[cursor.index])
        cursor.index = nextind(cursor.text, cursor.index)
    end
    cursor
end

# Move the cursor over `prefix` and answer true, or answer false and stay.
function _take_mermaid_prefix!(cursor::_MermaidCursor, prefix::AbstractString)
    startswith(_get_mermaid_cursor_rest(cursor), prefix) || return false
    cursor.index += ncodeunits(prefix)
    true
end

# The text up to the first `stop` from the cursor, with the cursor after the stop,
# or `nothing` and the cursor where it was. A text in quotes holds a stop.
function _take_mermaid_text_until!(cursor::_MermaidCursor, stop::AbstractString)
    rest = _get_mermaid_cursor_rest(cursor)
    start = something(findfirst(!isspace, rest), 1)
    quoted = !isempty(rest) && rest[start] == '"'
    from = quoted ? something(findnext('"', rest, nextind(rest, start)), 0) : 1
    from == 0 && return nothing
    range = findnext(stop, rest, from)
    range === nothing && return nothing
    text = rest[1:prevind(rest, first(range))]
    cursor.index += last(range) - firstindex(rest) + 1
    text
end

# One statement of a flowchart: a node, or a chain of nodes and links, or
# `nothing` for a line that is neither.
function _parse_mermaid_flowchart_statement(line::AbstractString)
    cursor = _MermaidCursor(String(line), 1)
    parts = Any[]
    node = _parse_mermaid_node!(cursor)
    node === nothing && return nothing
    push!(parts, node)
    while true
        _skip_mermaid_space!(cursor)
        _is_mermaid_cursor_done(cursor) && break
        link = _parse_mermaid_link!(cursor)
        link === nothing && return nothing
        _skip_mermaid_space!(cursor)
        node = _parse_mermaid_node!(cursor)
        node === nothing && return nothing
        push!(parts, link, node)
    end
    length(parts) == 1 ? only(parts) : MermaidLinkChain(parts)
end

function _parse_mermaid_node!(cursor::_MermaidCursor)
    found = match(r"^\w+", _get_mermaid_cursor_rest(cursor))
    found === nothing && return nothing
    name = String(found.match)
    cursor.index += ncodeunits(name)
    _is_mermaid_cursor_done(cursor) && return MermaidNode(name, :none, "")
    bracket = get(_MERMAID_NODE_BRACKETS, cursor.text[cursor.index], nothing)
    bracket === nothing && return MermaidNode(name, :none, "")
    close, shape = bracket
    cursor.index = nextind(cursor.text, cursor.index)
    inner = _take_mermaid_text_until!(cursor, string(close))
    inner === nothing && return nothing
    text = _read_mermaid_quotable_text(inner)
    text === nothing ? nothing : MermaidNode(name, shape, text)
end

function _parse_mermaid_link!(cursor::_MermaidCursor)
    for (open, closes, line) in _MERMAID_TEXT_LINKS
        start = cursor.index
        (_take_mermaid_prefix!(cursor, open) && !_is_mermaid_cursor_done(cursor) &&
         cursor.text[cursor.index] == ' ') || (cursor.index = start; continue)
        _skip_mermaid_space!(cursor)
        for (close, heads) in closes
            raw = _take_mermaid_text_until!(cursor, " " * close)
            raw === nothing && continue
            text = _read_mermaid_quotable_text(strip(raw))
            text === nothing && return nothing
            return MermaidLink(line, heads, text)
        end
        return nothing
    end
    for (operator, line, heads) in _MERMAID_LINKS
        _take_mermaid_prefix!(cursor, operator) || continue
        text = ""
        if !_is_mermaid_cursor_done(cursor) && cursor.text[cursor.index] == '|'
            cursor.index += 1
            raw = _take_mermaid_text_until!(cursor, "|")
            raw === nothing && return nothing
            text = _read_mermaid_quotable_text(raw)
            text === nothing && return nothing
        end
        return MermaidLink(line, heads, text)
    end
    nothing
end

# ── The state diagram ────────────────────────────────────────────────────

const _MERMAID_STATE_NAME = raw"(\[\*\]|\w+)"

function _parse_mermaid_state_diagram(lines)
    statements = Any[]
    transition = Regex("^" * _MERMAID_STATE_NAME * raw"\s*-->\s*" * _MERMAID_STATE_NAME *
                       raw"(?:\s*:\s*(.*))?$")
    for (number, line) in lines
        found = match(transition, line)
        if found !== nothing
            push!(statements, MermaidTransition(String(found[1]), String(found[2]),
                                                 _read_mermaid_text(something(found[3], ""))))
            continue
        end
        found = match(r"^state\s+\"([^\"]*)\"\s+as\s+(\w+)$", line)
        if found !== nothing
            push!(statements, MermaidState(String(found[2]), _read_mermaid_text(found[1])))
            continue
        end
        found = match(r"^note\s+(left|right)\s+of\s+(\w+)\s*:\s*(.*)$", line)
        if found !== nothing
            push!(statements, MermaidStateNote(Symbol(found[1]), String(found[2]), _read_mermaid_text(found[3])))
            continue
        end
        _fail_mermaid_line(number, line, "is no statement of a state diagram")
    end
    MermaidStateDiagram(statements)
end

# ── The pie chart ────────────────────────────────────────────────────────

function _parse_mermaid_pie_chart(lines; show_data::Bool, title::AbstractString)
    slices = Any[]
    for (number, line) in lines
        found = match(r"^title(?:\s+(.*))?$", line)
        if found !== nothing
            title = something(found[1], "")
            continue
        end
        found = match(r"^\"([^\"]*)\"\s*:\s*(\S+)$", line)
        value = found === nothing ? nothing : tryparse(Float64, found[2])
        value === nothing && _fail_mermaid_line(number, line, "is no statement of a pie chart")
        push!(slices, MermaidPieSlice(_read_mermaid_text(found[1]), value))
    end
    MermaidPieChart(show_data, _read_mermaid_text(title), slices)
end

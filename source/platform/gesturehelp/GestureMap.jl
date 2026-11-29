# Fragment of `GestureHelpModule` — `GestureRow` and the map that collects every
# gesture a projection offers, so the help view and the command palette can
# read one table.

"""
    GestureRow(gesture, description, domain, operation, command = nothing)

One row of the gesture help and of the command palette: the keys as a person reads
them, what the row does, the heading it shows under, the operation that a choice
runs, or `nothing` for a row that can not run now, and the command that the row
starts, or `nothing` for a gesture binding.
"""
struct GestureRow
    gesture::String
    description::String
    domain::String
    operation::Any
    command::Any
end

GestureRow(gesture, description, domain, operation) =
    GestureRow(gesture, description, domain, operation, nothing)

"""
    GestureMap(rows = GestureRow[])

A document wrapping the gesture rows for display. Read-only: it carries the
`selection` field the `Document` contract requires, but no editing gestures of
its own.
"""
@document struct GestureMap
    rows::Any = GestureRow[]
end

# An intent with no pattern has no keystroke to render, so its gesture column is
# empty. The intent's `gesture` field carries the binding's pattern, which is what
# a listing renders — the input that *would* fire it.
_row_gesture(pattern) = pattern === nothing ? "" : describe_gesture_pattern(pattern)

"""
    make_gesture_row(intent) -> GestureRow

One row for one collected `Intent`. Nothing is evaluated here: the operation was
built by the binding that owns it, against the document that owns it, and rooted
by every stage on the way back.
"""
make_gesture_row(intent::Intent) =
    GestureRow(_row_gesture(intent.gesture), intent.description, intent.domain,
               intent.operation, intent.command)

"""
    collect_gesture_rows(collected) -> Vector{GestureRow}

The rows for a [`CollectedIntentsOperation`](@ref), in collection order — which is
chain order, so the innermost document's rules come first. A chain that visits one
document from more than one stage offers it more than once; the same
(domain, description) is kept only the first time.

A command shows once in its domain, with all its keys, such as "Ctrl+Y,
Ctrl+Shift+Z": the rows of one command are told apart by the command, not by the
text. The row takes the first operation of the command.

`nothing` (a reader that had nothing to say) yields no rows.
"""
function collect_gesture_rows(collected::CollectedIntentsOperation)
    rows = GestureRow[]
    seen = Dict{Any,Int}()
    for intent in collected.intents
        key = intent.command === nothing ? (intent.domain, intent.description) :
                                           (intent.domain, intent.command)
        index = get(seen, key, nothing)
        if index === nothing
            seen[key] = length(push!(rows, make_gesture_row(intent)))
        elseif intent.command !== nothing
            rows[index] = _join_command_row(rows[index], intent)
        end
    end
    rows
end

# The row of a command with one more of its gestures, and its first operation.
function _join_command_row(row::GestureRow, intent::Intent)
    gesture = _row_gesture(intent.gesture)
    keys = isempty(gesture) || gesture == row.gesture ? row.gesture :
           isempty(row.gesture) ? gesture : string(row.gesture, ", ", gesture)
    GestureRow(keys, row.description, row.domain,
               row.operation === nothing ? intent.operation : row.operation, row.command)
end
collect_gesture_rows(::Nothing) = GestureRow[]
collect_gesture_rows(::Any) = GestureRow[]

"""
    make_gesture_map(collected) -> GestureMap

The help window's document for a collection.
"""
make_gesture_map(collected) = GestureMap(collect_gesture_rows(collected), nothing)

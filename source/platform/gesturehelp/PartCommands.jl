# Fragment of `GestureHelpModule` — the commands of a part, as a model of an
# assistant lists and runs them.
#
# A command belongs to a kind of part, and the nearest part on the path of a part
# that does it acts at the rest of the path (`make_command_operation`). So the
# commands of a part are those of its own table, and those of each document around
# it, which act at the part: the pane tree closes the tab that holds the part, and
# the explorer moves the entry that is the part. A named rule of the table of the
# part that is no command runs by its words. The change goes to the root as the
# readers carry it, so the history of the window records it as it records an edit
# of the person, and the selection and the page of the person stay.

"""
    strip_selection_moves(operation) -> Operation

`operation` without the moves of the selection and of the page that it makes: the
edit acts, and the person keeps where they work and what they see. A command that
the assistant runs is stripped so. A move of the selection becomes nothing, a
compound and a wrapper keep their other members, and an operation that moves the
selection as a part of its edit adds a method that answers the edit alone, as the
add of an entry of the explorer does.
"""
strip_selection_moves(operation) = operation
strip_selection_moves(::ReplaceSelectionOperation) = DoNothingOperation()
strip_selection_moves(operation::CompoundOperation) =
    CompoundOperation(Any[strip_selection_moves(member) for member in operation.operations])
strip_selection_moves(operation::WrappingOperation) =
    rewrap_operation(operation, strip_selection_moves(get_wrapped_operation(operation)))

# Whether `operation`, with no move of the selection, changes nothing that the
# assistant would ask for: it does nothing, or it writes view state only, as the
# open of a menu does.
_changes_nothing(operation) = operation isa Union{DoNothingOperation, ReplaceViewStateOperation}
_changes_nothing(operation::CompoundOperation) = all(_changes_nothing, operation.operations)

# The commands that act at `part` now, by the document that does them: the part
# itself first, and then each document around it, the nearest first. Each group is
# a document and its rows, each a command and the keys that start it there. A
# command shows once, for the nearest document that does it now; a command that only
# moves the selection, or opens a menu, is none for the assistant. The part is read
# again from the root by its reference, so a change at its place since a verb found
# it is seen. `nothing` when the reference reaches no document.
function _collect_command_groups(editor, part::ReferencedDocument)
    root = getfield(editor, :document)
    steps = collect(get_reference_steps(strip_reference_types(get_reference(part))))
    nodes = Any[root]
    for step in steps
        node = try_evaluate_reference(nodes[end], extend_reference(EmptyReference(), step), missing)
        node === missing && return nothing
        push!(nodes, node)
    end
    nodes[end] isa Document || return nothing
    groups = Tuple{Document,Vector{Tuple{Command,Vector{GesturePattern}}}}[]
    seen = Command[]
    for count in length(steps):-1:0
        holder = nodes[count + 1]
        holder isa Document || continue
        place = extend_reference(EmptyReference(), steps[(count + 1):end]...)
        rows = Tuple{Command,Vector{GesturePattern}}[]
        for binding in collect_document_gesture_bindings(typeof(holder))
            command = get_binding_command(binding)
            (command === nothing || command in seen) && continue
            operation = make_command_operation(command, holder, place)
            operation === nothing && continue
            push!(seen, command)
            _changes_nothing(strip_selection_moves(operation)) && continue
            push!(rows, (command, collect_command_keys(typeof(holder), command)))
        end
        (count == length(steps) || !isempty(rows)) && push!(groups, (holder, rows))
    end
    groups
end

# The rules of the table of `part` that are no command and that run now with no
# gesture, each a row of the gesture help, by their words.
_collect_part_named_rows(part::ReferencedDocument) =
    GestureRow[row for row in collect_gesture_rows(read_gesture(get_document(part), CollectIntents()))
               if row.operation !== nothing && row.command === nothing]

# One line of a listing: the call that runs a command, what it does, and its keys.
_describe_command_line(command::Command, keys) =
    string(nameof(typeof(command)), "() — ", describe_command(command),
           isempty(keys) ? "" : ": " * join(describe_gesture_pattern.(keys), ", "))
_describe_row_line(row::GestureRow) =
    isempty(row.gesture) ? row.description : row.description * ": " * row.gesture

"""
    describe_commands(part; editor = get_evaluation_editor()) -> String

The commands that can run on `part` now, one line each, by the kind of part that
does them: first the commands of the part itself, then those of each document
around it, such as the pane tree that holds the tab of the part or the explorer
that holds an entry. A line of a command is the call that runs it, what it does
and the keys that start it, as `ClosePaneTabCommand() — Close the tab: Ctrl+W`; a
rule of the part that is no command is its words and its keys. [`run_command!`](@ref)
runs one. A part with no command of its own says so. The selection of the person
does not move.

Use it to find what a part of a document can do before you change it, such as a
new element of a JSON array, the order of the entries of an object, or the place
of an entry of the explorer.

# Example

    people_1 = get_edited_document(find_pane("people.json"))
    println(describe_commands(people_1))
    println(describe_commands(people_1[1]))
    println(describe_commands(find_explorer_content().entries[1]))

See also `run_command!`, `find_selected_part`.

For the assistant.
"""
function describe_commands end

function describe_commands(part::ReferencedDocument; editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "describe_commands") do
        name(document) = String(get_document_schema_name(document))
        groups = _collect_command_groups(editor, part)
        groups === nothing && return "This part is no document now."
        own = String[_describe_row_line(row) for row in _collect_part_named_rows(part)]
        (holder, rows) = first(groups)
        append!(own, String[_describe_command_line(command, keys) for (command, keys) in rows])
        lines = isempty(own) ? String["This " * name(holder) * " has no command of its own now."] :
                vcat("The commands of this " * name(holder) * ":", own)
        for (holder, rows) in groups[2:end]
            push!(lines, "The commands of the " * name(holder) * " around it:")
            append!(lines, String[_describe_command_line(command, keys) for (command, keys) in rows])
        end
        join(lines, "\n")
    end
end

"""
    run_command!(part, command; editor = get_evaluation_editor()) -> String
    run_command!(part, description; editor = get_evaluation_editor()) -> String

Run `command` at `part`, as a person runs it from a menu of the part: the nearest
document on the path of the part that does the command acts at the part. The
change is an edit of the window: the tool `undo` takes it back. The selection and
the page of the person do not move. A command that no document does at the part
now is refused, and the refusal lists the commands that the part has.

With `description`, the words of a rule of the table of the part that is no
command, as [`describe_commands`](@ref) writes them, run that rule, as the person
runs it from the command palette.

Use it to change a part with a command of its domain, such as a new element at
the end of a JSON array, or to close the tab of a part.

# Example

    people_1 = get_edited_document(find_pane("people.json"))
    run_command!(people_1, "Insert a new element")
    run_command!(people_1, ClosePaneTabCommand())

See also `describe_commands`, `replace_referenced_value!`.

For the assistant.
"""
function run_command! end

function run_command!(part::ReferencedDocument, command::Union{Command,AbstractString};
                      editor = get_evaluation_editor())
    run_on_editor_task!(editor; description = "run_command!") do
        apply_change!(make_change(run_command!, part, command; editor); editor)
        "Ran " * repr(command isa Command ? describe_command(command) : String(command)) * "."
    end
end

# The commands of the part, by their calls and by their words, for a refusal.
function _describe_part_command_names(editor, part::ReferencedDocument)
    groups = _collect_command_groups(editor, part)
    names = String[repr(row.description) for row in _collect_part_named_rows(part)]
    groups === nothing && return join(names, ", ")
    for (_, rows) in groups, (command, _) in rows
        push!(names, string(nameof(typeof(command)), "()"))
    end
    join(names, ", ")
end

make_change(::typeof(run_command!), part::ReferencedDocument, command::Command;
            editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        rooted = read_rooted_command(editor, strip_reference_types(get_reference(part)), command)
        rooted === nothing &&
            throw(ArgumentError("No document at the part does " * repr(describe_command(command)) *
                                " now. Its commands: " * _describe_part_command_names(editor, part) * "."))
        RootedOperation(strip_selection_moves(rooted), describe_command(command))
    end

make_change(::typeof(run_command!), part::ReferencedDocument, description::AbstractString;
            editor = get_evaluation_editor()) =
    run_on_editor_task!(editor; description = "make_change") do
        matches = [row for row in _collect_part_named_rows(part) if row.description == description]
        isempty(matches) &&
            throw(ArgumentError("The part has no rule " * repr(String(description)) *
                                " now. Its commands: " * _describe_part_command_names(editor, part) * "."))
        length(matches) == 1 ||
            throw(ArgumentError(string(length(matches), " rules of the part are called ",
                                       repr(String(description)), ", of ",
                                       join([row.domain for row in matches], " and "),
                                       ", and this verb can not tell them apart.")))
        place = annotate_reference_types(getfield(editor, :document),
                                         strip_reference_types(get_reference(part)))
        rooted = read_rooted_operation(editor, place, only(matches).operation; description = String(description))
        rooted === nothing &&
            throw(ArgumentError("The window can not run " * repr(String(description)) *
                                " on this part."))
        RootedOperation(rooted, String(description))
    end

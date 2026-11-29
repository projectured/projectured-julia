# Fragment of `GestureBindingModule` — `Command`, what a person asks a part to do
# without the gesture, the method that a kind of part does it with, and
# `@command`, which declares a command that several kinds of part share.

"""
    Command

What a person asks a part to do, named without the gesture that asks for it. A
key, a menu item, a button, the command palette and the assistant start the same
command. A command is a value, and its type is its identity: a menu item, a
binding and a setting name a command by its type, so a change of its text breaks
none of them. A field holds what a menu can name for each value, such as a
direction.

A kind of part does a command with a method of
[`make_command_operation`](@ref), so one command can belong to several kinds of
part. The nearest part on the path that has a method answers. A binding that
needs data from the hand, such as a typed character, a point or a drag, is no
command: it stays a gesture binding with its own operation.

A command type is a verb-first phrase that ends in `Command`, such as
`ClosePaneTabCommand`. The table of one kind of part declares its own commands
([`@gestures`](@ref)), and [`@command`](@ref) declares a command that several
kinds of part share. An assistant runs a command at a part with `run_command!`,
and `describe_commands` lists the commands of a part.

Use it to name what a part must do, as `describe_commands` writes it: the call of
the command, such as `ClosePaneTabCommand()`.

# Example

    people_1 = get_edited_document(find_pane("people.json"))
    run_command!(people_1, ClosePaneTabCommand())

See also `run_command!`, `describe_commands`.

For the assistant.
"""
abstract type Command end

"""
    describe_command(command) -> String
    describe_command(type) -> String

The text that says to a person what `command` does, as a menu item, the gesture
help and the command palette show it. The type holds the text, so a listing can
describe a command that it can not make. The default is the name of the type.
"""
describe_command(command::Command) = describe_command(typeof(command))
describe_command(type::Type{<:Command}) = String(nameof(type))

"""
    make_command_operation(command, document, place) -> Operation | Nothing
    make_command_operation(command, projection, iomap, place) -> Operation | Nothing

What a kind of part does for `command` at `place`: the operation, relative to
`document`, or `nothing` when the part can not do it now. `place` is a reference
from `document`: the selection for a key, and the rest of the route for a command
that a route carries to the part, such as the command of an item of a context
menu. The second form is the same for one stage of a projection, whose input is
the part.

The default answers `nothing`, so a part with no method declines, and the command
goes on to the next part out. `@gestures` writes a method for each command of its
table.
"""
make_command_operation(command::Command, document, place) = nothing
make_command_operation(command::Command, projection, iomap, place) = nothing

# The name and the fields of a command declaration: `Name` or `Name(field::T, …)`.
# A field can carry a value, `field::T = expression`, which a table makes the
# field of the command from; `values` holds those expressions, or `nothing` for a
# field with none.
function _parse_command_declaration(declaration)
    declaration isa Symbol && return (declaration, Any[], Any[])
    (declaration isa Expr && declaration.head === :call && declaration.args[1] isa Symbol) ||
        error("a command is `Name` or `Name(field::Type, …)`, got `$declaration`")
    fields, values = Any[], Any[]
    for argument in declaration.args[2:end]
        if argument isa Expr && argument.head === :kw
            push!(fields, argument.args[1])
            push!(values, argument.args[2])
        else
            push!(fields, argument)
            push!(values, nothing)
        end
    end
    (declaration.args[1], fields, values)
end

# Whether `name` names a command type: the last part of the name ends in
# `Command`, as `ClosePaneTabCommand` and `PaneModule.ClosePaneTabCommand` do.
function _is_command_name(name)
    name isa Symbol && return endswith(String(name), "Command")
    name isa Expr && name.head === :. && name.args[end] isa QuoteNode &&
        return _is_command_name(name.args[end].value)
    false
end

# The type and the text of a command, as top-level code of the module that
# declares it. A docstring before the declaration documents the type.
function _make_command_definition(name::Symbol, fields, text)
    quote
        Base.@__doc__ struct $(esc(name)) <: $(@__MODULE__).Command
            $(map(esc, fields)...)
        end
        $(@__MODULE__).describe_command(::Type{$(esc(name))}) = $text
    end
end

"""
    @command Name "text"
    @command Name(field::Type, …) "text"

Declare a command that several kinds of part share: its type, a subtype of
[`Command`](@ref), and its text ([`describe_command`](@ref)). Each kind of part
then names it in its own table with no text, and gives its method and its keys
([`@gestures`](@ref)). A command of one kind of part needs no `@command`: its
table declares it.

# Example

    @command ZoomInCommand "Zoom in"

    @gestures ChartPlot begin
        KeyDown(:equals; ctrl) => ZoomInCommand => make_chart_zoom_operation(doc, 2.0)
    end
"""
macro command(declaration, text)
    text isa String || error("@command: the text of a command is a string, got `$text`")
    name, fields, values = _parse_command_declaration(declaration)
    all(isnothing, values) ||
        error("@command: a field of a shared command takes no value, got `$declaration`")
    _make_command_definition(name, fields, text)
end

# The constants with a list or a table that the program changes, or with a cell. Nothing can change the value of a
# constant in Giulia, and a read of a cell in a computation writes into the cell. So a constant that the rules name in
# `start_constants` becomes a function without arguments, and a scoped value beside this function holds the value:
#
#     const NAMES_AT_START = ScopedValue{Union{Nothing,NameList}}(nothing)
#
# `NAMES()` gives this value, and computes a new one when there is none. Each test that can reach the constant runs in
# `with(NAMES_AT_START => NAMES()) do`, as for the constants of `ChangingConstant.jl`. The start function of a
# program does the same. Each test starts with a new value, so it does not see what a test before it wrote. A change in
# a run without this `with` changes a value that nothing keeps.

"The name of the scoped value that holds the value of the constant `name`."
get_start_name(name::Symbol) = Symbol(name, "_AT_START")

"""
The constant `name` of `owner`, for `start_constants` of the rules. It gives the module the scoped value, so the
converter finds a value for this name as for each other name.
"""
function make_start_constant(owner::Module, name::Symbol)
    start_name = get_start_name(name)
    type = typeof(getglobal(owner, name))
    type <: Vector && has_only_names(eltype(type)) && (type = Vector{NamedTuple})
    isdefined(owner, start_name) || Core.eval(owner, Expr(:const, Expr(:(=), start_name, ScopedValue{Union{Nothing, type}}(nothing))))
    return (owner, name)
end

"Whether `type` says only the names of the parts of a tuple, as `NamedTuple{(:a, :b)}`. Giulia has no text for such a type."
has_only_names(type) = type <: NamedTuple && !isa(type, DataType)

"The definitions of the scoped values, one for each constant that the rules name."
function make_start_definitions(rules::ProgramRules, definitions::Vector{Definition})
    made = Definition[]
    for definition in definitions
        definition.kind === :constant && get_head(definition.form.args[1]) === :(=) || continue
        name = definition.form.args[1].args[1]
        name isa Symbol && (definition.owner, name) in rules.start_constants || continue
        form = Expr(:const, Expr(:(=), get_start_name(name), nothing))
        push!(made, Definition(:constant, definition.owner, definition.file, definition.line, form, form, ADDED))
    end
    return made
end

"The code `value` of a constant. For a constant that the start computes, the code reads the scoped value first."
function add_start_read(names::ProgramNames, thing::Thing, value)
    thing in names.rules.start_constants || return value
    return Expr(:block, :(value_at_start = $(get_start_name(thing[2]))[]), :(value_at_start === nothing || return value_at_start), value)
end

"The scoped values of the constants that the start computes, each with its constant."
list_start_values(names::ProgramNames) = Dict{Thing, Thing}((thing[1], get_start_name(thing[2])) => thing for thing in names.rules.start_constants)

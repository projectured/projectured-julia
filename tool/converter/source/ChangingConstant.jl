# The constants that change, such as `const LIMIT = Ref(3)`. In Julia, all code can change the value in
# the `Ref`. Giulia has no such state, so a constant becomes a scoped value that holds a `Ref`. Each test that
# can reach the constant runs in a `with`, which gives it a new `Ref` with the first value. A lock,
# `const LIMIT_LOCK = ReentrantLock()`, gets the same form:
#
#     const LIMIT = ScopedValue{Union{Nothing,Ref{Int}}}(nothing)
#
# and `LIMIT[]` becomes `(LIMIT[]::Ref{Int})[]`. A read outside of a `with` ends the run. In Julia, a test can
# see the change of a test before it, and here each test starts with the first value.

"Whether code of the program can change the value of a constant, and a test can start with a new one: a `Ref` or a lock."
is_changing_value(value) = value isa Union{Base.RefValue, ReentrantLock}

is_changing_constant(names::ProgramNames, thing::Thing) =
    is_own_thing(names, thing) && (meaning = find_meaning(names, thing...); meaning.kind === :constant && is_changing_value(meaning.value))

"The text of a constant that changes, in the place of a value: its `Ref` or its lock."
write_changing_constant!(c::Conversion, meaning::Meaning) =
    string("(", get_name(c.names, meaning.thing), "[]::", write_type_value!(c, typeof(meaning.value)), ")")

"The scoped value for a constant that changes. The first value in a `Ref` must be a plain one, because a `with` of a test writes it."
function define_changing_constant!(c::Conversion, form::Expr, thing::Thing)
    value = find_meaning(c.names, thing...).value
    type = write_type_value!(c, typeof(value))
    first_values = value isa ReentrantLock ? () : find_first_value(form)
    first_values === nothing ? add_reason!(c, :computed_constant) : (c.names.first_values[thing] = first_values)
    return write_line!(c, string("const ", get_name(c.names, thing), " = ScopedValue{Union{Nothing,", type, "}}(nothing)"))
end

"The plain value in `const NAME = Ref(value)`, as a tuple, or `nothing`. It comes from the code, because the program can have changed the constant since its load."
function find_first_value(form::Expr)
    code = find_constant_value(form)
    get_head(code) === :call && length(code.args) == 2 || return nothing
    value = is_plain_value(code.args[2]) ? code.args[2] : code.args[2] === :nothing ? nothing : return nothing
    return (value,)
end

is_plain_value(value) = value isa Union{Number, Bool, Char, String, Nothing}

"""
The constants that change or that the start computes, for each start of a run that can reach them, in the order of their names.
A constant that the start computes can get its text later, as a value of Julia (`StoredValue.jl`), so its definition counts here in each case.
"""
function find_reached_constants(names::ProgramNames, converted::Vector{ConvertedDefinition})
    reached = Dict{Thing, Vector{Thing}}()
    start_values = list_start_values(names)
    users = list_users(converted; later_things = names.rules.start_constants)
    for constant in sort!(collect(union(keys(names.first_values), keys(start_values))); by = thing -> get_name(names, thing))
        counts = find_callers(converted, users, get(users, Need(constant, -1), ()))
        for test in union(keys(names.tests), names.starts)
            haskey(counts, test) && push!(get!(Vector{Thing}, reached, test), constant)
        end
    end
    users = list_users(converted)
    for (place, maker, is_user) in LIBRARY_PLACES
        maker in names.library.names || continue
        starts = findall(definition -> definition.thing !== nothing && is_accepted(definition) && is_user(definition), converted)
        counts = find_callers(converted, users, starts)
        foreach(test -> haskey(counts, test) && push!(get!(Vector{Thing}, reached, test), place), union(keys(names.tests), names.starts))
    end
    return reached
end

"The scoped value of the library that holds the one watch of Linux for all folder monitors of a program. Without it, each monitor has a watch of its own, and Linux gives a user only 128."
const WATCH_PLACE = (FileWatching, :WATCH_PLACE)

"""
The scoped values of the library that a test or a start gives, as it gives the first value of a constant that changes. Giulia has no variable of the whole
program. Each row has the function of the library that makes the value, and the question whether a definition needs it.
"""
const LIBRARY_PLACES = [(LOG_PLACE, "make_log_place", definition -> LOG_CHANGE in definition.needs), (WATCH_PLACE, "make_watch_place", definition -> occursin(r"\bFolderMonitor\(", definition.text))]

"""
Write the body of a test or of a start function, with `write`. A body that reaches a constant that changes stands in a
`with` that gives each such constant its first value. A constant that the start computes gets its value there too.
A constant that no definition of the program gives gets no value, and the methods that read it stop.
"""
function write_test_scope!(write, c::Conversion, test::Union{Thing, Nothing})
    start_values = list_start_values(c.names)
    is_lost(thing) = thing in c.names.lost_things || get(start_values, thing, thing) in c.names.lost_things
    constants = test === nothing ? Thing[] : filter(!is_lost, get(c.names.reached_constants, test, Thing[]))
    isempty(constants) && return write()
    _, lines = capture_lines!(write, c)
    pairs = map(constants) do constant
        place = findfirst(row -> row[1] == constant, LIBRARY_PLACES)
        place === nothing || return string(constant[2], " => ", LIBRARY_PLACES[place][2], "()")
        add_need!(c, constant)
        if haskey(start_values, constant)
            add_need!(c, start_values[constant], 0)
            return string(get_name(c.names, constant), " => ", get_name(c.names, start_values[constant]), "()")
        end
        type = write_type_value!(c, typeof(find_meaning(c.names, constant...).value))
        return string(get_name(c.names, constant), " => ", type, "(", join((write_value!(c, wrap_literal(value)) for value in c.names.first_values[constant]), ", "), ")")
    end
    write_line!(c, string("    return with(", join(pairs, ", "), ") do"))
    append!(c.lines, indent_lines(lines))
    return write_line!(c, "    end")
end

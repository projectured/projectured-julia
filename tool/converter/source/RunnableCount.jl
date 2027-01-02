# Counts the methods that can run: those whose needs are all there.

"""
Which definitions of `good` can run. A definition can run when each thing that it needs
is there: a type and a constant with its definition, and a function with a method for
the count of the values of the call. The library of Giulia is always there.

A call selects its method by types, and the converter reads only the count of the
values. So there are two counts. With `needs_all`, each method with this count must be
able to run, and the result is a lower limit. Without it, one such method is enough, and
the result is an upper limit.
"""
function find_runnable(program::ConvertedProgram, good::Set{Int}; needs_all::Bool)
    methods = Dict{Thing, Vector{Int}}(); types = Dict{Thing, Int}(); constants = Dict{Thing, Int}()
    for (index, converted) in enumerate(program.definitions)
        thing, kind = converted.thing, converted.definition.kind
        thing === nothing && continue
        kind === :method && push!(get!(methods, thing, Int[]), index)
        makes_type(converted.definition) && (types[thing] = index)
        kind === :constant && (constants[thing] = index)
    end
    runnable = copy(good)
    function is_there(need::Need)
        for table in (types, constants)
            haskey(table, need.thing) && !(table[need.thing] in runnable) && return false
        end
        need.count in (-1, TYPE_ONLY, LISTED_TYPE, MADE_TYPE) && haskey(types, need.thing) && return true        # a use of the type calls no method
        fitting = [index for index in get(methods, need.thing, ()) if need.count == -1 || need.count in program.definitions[index].counts]
        is_without_method = haskey(types, need.thing) || !is_own_thing(program.names, need.thing)
        isempty(fitting) && return is_without_method || haskey(constants, need.thing)
        return needs_all ? all(in(runnable), fitting) : any(in(runnable), fitting) || is_without_method
    end
    while true
        stopped = [index for index in runnable if !all(is_there, program.definitions[index].needs)]
        isempty(stopped) && return runnable
        setdiff!(runnable, stopped)
    end
end

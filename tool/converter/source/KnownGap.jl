# The definitions whose form Giulia does not have yet, as the rules of a program name them:
#
#     known_gaps = ["706" => ["DataStructures.set_item!(list, item)"]]
#
# Without a row, such a method gets its stop only after an answer of Giulia, and its callers show their next errors in the next
# round. A constant can not stop, so its value gets the exact type that Julia proves. A row names the gap, so it goes away when Giulia
# takes the form. A run without stops asks Giulia for the own text of each refused method, and its report then has each row that
# Giulia does not need.

"""
Refuse each method and each struct that the `known_gaps` of the rules name, with its gap as the reason. So a method stops and a struct stays out before Giulia gets the program.
A constant gets the exact type of its value there, because Giulia finds a more general type for it.
A name without a definition is an error, because the row then hides that the definition changed.
"""
function refuse_known_gaps!(program::ConvertedProgram)
    gaps = Dict(name => gap for (gap, names) in program.names.rules.known_gaps for name in names)
    isempty(gaps) && return nothing
    found = Set{String}()
    for (index, converted) in enumerate(program.definitions)
        converted.definition.kind in (:method, :struct, :constant) || continue
        name = get_definition_name(program.names, converted.definition, converted.thing)
        haskey(gaps, name) || continue
        push!(found, name)
        if converted.definition.kind === :constant
            exact = convert_definition(program.names, converted.definition, union(converted.forms, [EXACT_VALUE]))
            exact.text == converted.text && error("the rules name a known gap of the constant ", name, ", and no exact type changes its text")
            program.definitions[index] = exact
        else
            converted.reasons[Reason(:known_gap, gaps[name])] = 1
        end
    end
    lost = sort!(collect(setdiff(keys(gaps), found)))
    isempty(lost) || error("the rules name a known gap of these definitions, and the program does not have them: ", join(lost, "; "))
    return nothing
end

"Whether the rules name a gap of this definition. Its text has no reason of its own, so no form of it works in Giulia."
has_known_gap(converted::ConvertedDefinition) = any(reason -> reason.kind === :known_gap, keys(converted.reasons))
